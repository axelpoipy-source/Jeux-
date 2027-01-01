extends Node
## Jouer à plusieurs (demandes d'Axel du 21/12) : 2 à 4 joueurs indépendants dans le même monde et la
## même tribu. Chacun a son personnage, son sac, ses outils et ses besoins ; le camp, ses réserves et
## les savoirs sont communs. L'hôte fait vivre la partie et la sauvegarde : ce que fait un invité part
## chez lui (Etat.pour_hote), il le refait avec le sac de cet invité (partie_carte.au_nom_de) et lui
## répond. Réglages et messages : data/ensemble.json ; transport : scripts/liaison.gd.

signal change                           # la fenêtre « Jouer ensemble » doit se redessiner

const Liaison := preload("res://scripts/liaison.gd")
const Voisinage := preload("res://scripts/voisinage.gd")
const CitePartagee := preload("res://scripts/cite_partagee.gd")
const FICHIER_JOUEUR := "user://joueur.json"
const FICHIER_HOTE := "user://partie_ouverte.json"      # le code de la partie que cet appareil a ouverte

var partie: Node = null
var directe := false                    # tests : liaison par adresse plutôt que par le web
var identite := ""                      # nom secret de cet appareil : on retrouve son personnage en revenant
var etat := "seul"                      # seul, recherche, voisins, demande, ouverture, hote, connexion, invite, echec
var raison := ""                        # pourquoi la liaison a échoué (clé des messages)
var code := ""
var rouverte := false                   # hôte : partie rouverte par son propre lien
var en_pause := false                   # la pause voulue par l'hôte, la même pour tous
var joueurs: Array = []                 # [{id: membre, rang}] : qui dirige qui, l'hôte d'abord
var demandes: Array = []                # hôte : [{src, nom}] ceux d'à côté qui attendent une réponse
var _liaison: Node = null
var _voisins: Node = null
var _pairs: Dictionary = {}             # numéro de liaison -> {membre, rang}
var hote_nom := ""                       # invité : le nom de l'hôte, porté par le lien
var a_recharger := false                # ce jeu-ci n'est plus à jour : un autre joueur en a un plus récent
var _a_rejoindre := ""
var _a_rouvrir := ""                     # hôte : la partie qu'il avait ouverte juste avant ce rechargement
var _auto := false                      # hôte : rouverte d'elle-même, un échec ne le dérange pas
var _t_vue := 0.0
var _entree := false                    # invité : le monde de l'hôte est en train de se charger
var _personne: Dictionary = {}          # invité : le personnage qu'il a composé, il l'emmène chez l'hôte
var _moi := 0                           # invité : le membre qu'il dirige
var _charge := false                    # invité : le monde de l'hôte est prêt
var _t_accueil := 0.0                    # invité relié : temps passé à attendre la réponse de l'hôte
var _t_pos := 0.0
var _t_etat := 0.0
var _t_betes := 0.0
var _signature_savoirs := 0
var _cite_vue: Dictionary = {}          # hôte : les parcelles déjà envoyées (scripts/cite_partagee.gd)
var _etats_en_attente: Array = []       # invité : ce que l'hôte a changé pendant que son monde se charge ici
var _envoyees := 0                      # invité : actions envoyées à l'hôte
var _faites := 0                        # invité : la dernière dont il a répondu
var _en_cours: Array = []               # invité : [numéro, objet] visé par une action pas encore confirmée


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Etat.mort.connect(func(_c): if etat == "hote": arreter())
	Etat.membre_mort.connect(func(id, _c): if etat == "hote": _remplacer.call_deferred(int(id)))
	Etat.pour_hote.connect(demander_hote)
	Etat.pour_un_joueur.connect(_montrer_a)
	_a_rejoindre = code_du_lien()
	if _a_rejoindre == "" and OS.has_feature("web"):
		_a_rouvrir = _partie_recente()


func conf() -> Dictionary:
	return Donnees.ensemble


## {hote} et {de_hote} : son nom, quand le lien le donne.
func message(cle: String) -> String:
	var m := str(conf().get("messages", {}).get(cle, cle))
	if not ("hote}" in m):
		return m
	var elide := "d'%s" if hote_nom.left(1).to_lower() in "aeiouyhéèêàâîô" else "de %s"
	var de := Langue.t("de l'hôte") if hote_nom == "" else (elide if Langue.code == "fr" else Langue.t("de %s")) % hote_nom
	m = m.format({"hote": Langue.t("l'hôte") if hote_nom == "" else hote_nom, "de_hote": de})
	return m.left(1).to_upper() + m.substr(1)


func possible() -> bool:
	return directe or OS.has_feature("web")


## Plusieurs joueurs partagent le temps : une fenêtre ouverte ne l'arrête plus.
func actif() -> bool:
	return etat == "invite" or (etat == "hote" and not _pairs.is_empty())


func est_invite() -> bool:
	return etat == "invite"


# ------------------------------------------------------------------ lien
static func code_du_lien() -> String:
	if not OS.has_feature("web"):
		return ""
	var c := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('rejoindre') || ''", true)).to_upper()
	for l in c:
		if not (l in Liaison.ALPHABET):
			return ""
	return c


## Le nom de l'hôte que porte le lien : écrit par quelqu'un d'autre, on n'en garde que des lettres.
static func nom_du_lien() -> String:
	if not OS.has_feature("web"):
		return ""
	return nom_propre(str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('chez') || ''", true)))


static func nom_propre(n: String) -> String:
	var r := RegEx.new()
	r.compile("[^\\p{L} '-]")
	return r.sub(n, "", true).strip_edges().left(16)


## Le lien reçu d'un ami : on entre chez lui (partie_carte.ouvrir_invitation). [code, nom] ou [].
func invitation() -> Array:
	return [_a_rejoindre, nom_du_lien()] if _a_rejoindre != "" and _a_rejoindre != ma_partie() else []


func lien() -> String:
	if not OS.has_feature("web"):
		return code
	var nom := nom_propre(str(Etat.membre(partie.humain.membre_id).get("nom", ""))) if partie.humain else ""
	return str(JavaScriptBridge.eval("location.origin + location.pathname", true)) + "?rejoindre=" + code \
		+ ("&chez=" + nom.uri_encode() if nom != "" else "")


func copier() -> void:
	DisplayServer.clipboard_set(lien())
	Etat.dire(message("copie"))


## Le partage du téléphone (messages, etc.), quand le navigateur le propose.
func peut_partager() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("!!navigator.share", true))


func partager() -> void:
	JavaScriptBridge.eval("navigator.share({url: %s}).catch(function(){})" % JSON.stringify(lien()), true)


## Recharge la page avec la dernière version du jeu : ses fichiers sont relus chez le serveur, sinon le
## navigateur peut ressortir les anciens. Le lien reste dans l'adresse, l'hôte rouvre sa partie.
func recharger() -> void:
	partie.sauvegarder()
	if etat == "hote":
		_noter_partie(code)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""(function() {
			var f = performance.getEntriesByType('resource').map(function(e) { return e.name })
				.filter(function(n) { return n.indexOf(location.origin) === 0 && /\\.(js|pck|wasm)(\\?|$)/.test(n) });
			f.push(location.origin + location.pathname);
			var fin = function() { location.reload() };
			setTimeout(fin, 60000);
			Promise.all(f.map(function(n) { return fetch(n, {cache: 'no-cache'}).then(function(r) { return r.blob() }) })).then(fin, fin);
		})()""", true)


func _oublier_lien() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("history.replaceState(null, '', location.pathname)", true)


# ------------------------------------------------------------------ ouvrir, rejoindre, quitter
func _nouvelle_liaison() -> void:
	_fermer_liaison()
	_liaison = Liaison.new()
	_liaison.directe = directe
	add_child(_liaison)
	_liaison.prete.connect(_sur_prete)
	_liaison.arrive.connect(_sur_relie)
	_liaison.parti.connect(_sur_parti)
	_liaison.recu.connect(_sur_message)
	_liaison.echec.connect(_sur_echec)
	_liaison.attend.connect(_sur_attente)


func _fermer_liaison() -> void:
	if _liaison != null:
		_liaison.fermer()
		_liaison.queue_free()
	_liaison = null


func _passer(e: String) -> void:
	etat = e
	change.emit()
	# fenêtre fermée pendant l'attente : un échec se montre quand même
	if e == "echec" and partie != null and partie.humain != null and partie.hud._panneau == null:
		partie.hud.montrer_ensemble()


func _libre() -> bool:
	return etat in ["seul", "echec", "recherche", "voisins", "demande"]


# ------------------------------------------------------------------ le même wifi
func voisins() -> Array:
	return _voisins.parties if _voisins != null else []


func _nouveau_voisinage() -> void:
	_fermer_voisinage()
	_voisins = Voisinage.new()
	add_child(_voisins)


func _fermer_voisinage() -> void:
	demandes = []
	if _voisins != null:
		_voisins.fermer()
		_voisins.queue_free()
	_voisins = null


func chercher() -> void:
	if not _libre():
		return
	_nouveau_voisinage()
	_voisins.trouve.connect(func(): change.emit())
	_voisins.fini.connect(func(r: String):
		if etat == "recherche":
			raison = r
			_passer("voisins" if r == "" else "echec"))
	_voisins.reponse.connect(func(c: String):
		if etat != "demande":
			return
		if c == "":
			raison = "refuse"
			_fermer_voisinage()
			_passer("echec")
		else:
			rejoindre(c, _nom_choisi))
	_passer("recherche")
	_voisins.chercher()


var _nom_choisi := ""


func demander(src: String) -> void:
	for v in voisins():
		if v["src"] == src:
			_nom_choisi = nom_propre(str(v["nom"]))
	_voisins.demander(src, str(Etat.membre(partie.humain.membre_id).get("nom", "")))
	_passer("demande")


## L'hôte accepte ou refuse quelqu'un du même wifi : accepté, il reçoit le code de la partie.
func repondre(d: Dictionary, oui: bool) -> void:
	demandes.erase(d)
	if _voisins != null:
		_voisins.repondre(d["src"], code if oui else "")
	change.emit()


func _se_montrer() -> void:
	_nouveau_voisinage()
	_voisins.presenter = func(): return {"nom": str(Etat.membre(partie.humain.membre_id).get("nom", "")) if partie.humain else "", "joueurs": _pairs.size() + 1}
	_voisins.demande.connect(func(src: String, nom: String):
		if demandes.size() >= 3 or demandes.any(func(d): return d["src"] == src):
			return
		demandes.append({"src": src, "nom": nom})
		Etat.dire(message("demande") % nom)
		change.emit()
		if partie.hud._panneau == null:
			partie.hud.montrer_ensemble())
	_voisins.annoncer()


func annuler_recherche() -> void:
	if etat in ["recherche", "voisins", "demande"]:
		_fermer_voisinage()
		_passer("seul")


## c : le code d'une partie que cet appareil avait déjà ouverte, pour que le lien envoyé marche encore.
func inviter(c := "") -> void:
	if not _libre():
		return
	_fermer_voisinage()
	en_pause = false
	_nouvelle_liaison()
	rouverte = c != ""
	a_recharger = false
	raison = ""
	_passer("ouverture")
	_liaison.ouvrir(c)


## Le code de la partie ouverte par cet appareil, "" s'il l'a refermée : l'hôte qui ouvre ou recharge
## son propre lien retrouve sa partie, il n'attend pas un hôte qui serait lui-même.
func ma_partie() -> String:
	return str(_carnet().get("code", ""))


## La même, si le jeu tournait encore il y a peu : un téléphone ferme la page quand on va envoyer le
## lien ; en revenant, la partie se rouvre d'elle-même et les amis qui attendent entrent.
func _partie_recente() -> String:
	var c := _carnet()
	var age := Time.get_unix_time_from_system() - float(c.get("vue", 0.0))
	return str(c.get("code", "")) if age < float(conf().get("reouverture_auto_s", 3600.0)) else ""


func _carnet() -> Dictionary:
	var t := ""
	if OS.has_feature("web"):
		t = str(JavaScriptBridge.eval("(function() { try { return localStorage.getItem('aube_partie_ouverte') || '' } catch (e) { return '' } })()", true))
		if t != "" and not t.begins_with("{"):
			return {"code": t}        # noté par une version d'avant le 23/12
	else:
		var f := FileAccess.open(FICHIER_HOTE, FileAccess.READ)
		t = f.get_as_text() if f else ""
	var d = JSON.parse_string(t) if t != "" else null
	return d if d is Dictionary else {}


func _noter_partie(c: String) -> void:
	_t_vue = 0.0
	var t := JSON.stringify({"code": c, "vue": Time.get_unix_time_from_system()}) if c != "" else ""
	if OS.has_feature("web"):
		# écrit sur-le-champ et vu par les autres onglets, au contraire des fichiers du jeu
		JavaScriptBridge.eval("try { localStorage.setItem('aube_partie_ouverte', %s) } catch (e) {}" % JSON.stringify(t), true)
		return
	var f := FileAccess.open(FICHIER_HOTE, FileAccess.WRITE)
	if f:
		f.store_string(t)


## Un lien a été ouvert : chez l'hôte qui l'a envoyé, sa partie se rouvre ; chez un ami, il entre.
func suivre_lien(c: String) -> void:
	if c == ma_partie():
		_oublier_lien()
		inviter(c)
	else:
		rejoindre(c)


## nom : celui de l'hôte, s'il est connu ; personne : le personnage composé sur l'écran d'arrivée.
func rejoindre(c: String, nom := "", personne := {}) -> void:
	if not _libre():
		return
	_fermer_voisinage()
	code = c
	hote_nom = nom
	raison = ""
	a_recharger = false
	partie.sauvegarder()
	_personne = personne
	if personne.is_empty() and partie.humain:
		_personne = Apparence.de_membre(Etat.membre(partie.humain.membre_id))
	_t_accueil = 0.0
	_nouvelle_liaison()
	_passer("connexion")
	_liaison.rejoindre(c)


func oublier_invitation() -> void:
	_a_rejoindre = ""
	hote_nom = ""
	_oublier_lien()
	arreter()


## Fin du jeu à plusieurs, des deux côtés : l'hôte continue seul, l'invité retrouve son monde.
func arreter() -> void:
	if etat in ["seul"]:
		return
	_fermer_voisinage()
	var etait_invite := Etat.invite
	if etat == "hote":
		_noter_partie("")
		for id in _pairs.keys():
			_liaison.envoyer(id, {"t": "adieu"})
			_rendre(id)
		if _liaison.pair != null:
			_liaison.pair.poll()
	_fermer_liaison()
	_pairs.clear()
	joueurs = []
	en_pause = false
	_charge = false
	_moi = 0
	raison = ""
	a_recharger = false
	Etat.invite = false
	Etat.diriges.clear()
	_oublier_lien()
	_passer("seul")
	if etait_invite:
		partie.fermer_invitation()
		get_tree().paused = false
		Engine.time_scale = 1.0
		partie.vitesse_index = 0
		if Etat.lire_sauvegarde().is_empty():
			partie._premiere_partie()
		else:
			await partie.charger()


func _sur_echec(cle: String) -> void:
	raison = cle
	if Etat.invite and _charge:
		return
	if etat == "hote":           # la partie a été reprise dans un autre onglet
		for id in _pairs.keys():
			_rendre(id)
		joueurs = []
		en_pause = false
	_fermer_liaison()
	_fermer_voisinage()
	if _auto:
		_auto = false
		_passer("seul")       # rouverte d'elle-même : le joueur n'a rien demandé, il peut inviter à nouveau
		return
	_passer("echec")


## Invité pas encore entré, hôte dont le lien n'est pas prêt : on dit pourquoi, la liaison réessaie seule.
func _sur_attente(cle: String) -> void:
	if etat in ["connexion", "ouverture"] and cle != raison:
		raison = cle
		change.emit()


## Ce que l'invité lit pendant qu'il attend : où l'on en est, sinon ce qui manque et qui doit agir.
func ou_en_est_on() -> String:
	if etat == "invite" or _entree:
		return message("monde")
	if etat == "echec" or raison != "":
		return message(raison)
	if _liaison != null and _liaison.relies().has(1):
		return message("trouve")
	return message("connexion")


func _sur_prete(c: String) -> void:
	code = c
	if etat == "ouverture":
		_noter_partie(c)
		if _auto:
			_auto = false
			Etat.dire(message("rouverte"))
		_passer("hote")
		if not directe:
			_se_montrer()


func _sur_relie(id: int) -> void:
	if etat == "connexion" and id == 1:
		_t_accueil = 0.0
		if raison != "version_hote":
			raison = ""
		change.emit()
		_liaison.envoyer(1, {"t": "bonjour", "version": version(), "joueur": _identite(), "personne": _personne})


func _sur_parti(id: int) -> void:
	if etat == "hote" and _pairs.has(id):
		var m := Etat.membre(int(_pairs[id]["membre"]))
		_rendre(id)
		if not m.is_empty():
			Etat.dire(message("depart") % m["nom"])
		change.emit()
	elif id == 1 and etat in ["invite", "connexion"] and _liaison != null:
		_reprendre()


## Invité : la liaison est tombée sans que l'hôte ait fermé sa partie. On la rétablit tout seul ; en
## revenant, il retrouve le même personnage. Le monde reste figé en attendant.
func _reprendre() -> void:
	_liaison.relancer.call_deferred()
	if _entree:
		return                # le monde finit de se charger ; _entrer reprendra ensuite
	var jouait := _charge
	_charge = false
	joueurs = []
	raison = "coupure"
	_passer("connexion")
	if jouait:
		partie.hud.montrer_ensemble()


## Le personnage d'un invité parti redevient un villageois comme les autres.
func _rendre(id: int) -> void:
	var membre := int(_pairs[id]["membre"])
	_pairs.erase(id)
	var h = partie.humains.get(membre)
	if h != null and is_instance_valid(h):
		h.rendre()
	_lister()


## Même contenu et même protocole : la dernière note de mise à jour sert de version.
func version() -> String:
	return "1-" + (str(Donnees.mises_a_jour[0].get("id", "")) if not Donnees.mises_a_jour.is_empty() else "")


func _identite() -> String:
	if identite == "":
		var f := FileAccess.open(FICHIER_JOUEUR, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f else null
		if d is Dictionary and str(d.get("joueur", "")) != "":
			identite = str(d["joueur"])
		else:
			identite = Liaison.tirer(16)
			f = FileAccess.open(FICHIER_JOUEUR, FileAccess.WRITE)
			if f:
				f.store_string(JSON.stringify({"joueur": identite}))
	return identite


# ------------------------------------------------------------------ messages
func _sur_message(id: int, m: Dictionary) -> void:
	if etat == "hote":
		match str(m.get("t", "")):
			"bonjour":
				_accueillir(id, m)
			"moi":
				if _pairs.has(id):
					var h = partie.humains.get(int(_pairs[id]["membre"]))
					if h != null and is_instance_valid(h):
						h.suivre_joueur(m.get("p"))
			"fait":
				if _pairs.has(id):
					_faire(id, m)
		return
	if id != 1:
		return
	match str(m.get("t", "")):
		"refus":
			_refuse(str(m.get("raison", "complet")), str(m.get("version", "")))
		"monde":
			if etat == "connexion":
				_entrer(m)
		"adieu" when not _entree:
			Etat.dire(message("hote_parti"))
			arreter()
		"p":
			if _charge:
				_placer(m)
		"etat":
			if _charge:
				_actualiser(m)
			elif _entree:
				_etats_en_attente.append(m)
		"betes":
			if _charge and m.get("b") is Dictionary:
				partie.monde.placer_betes(m["b"])
		"sac":
			if _charge:
				_sac_recu(m)
		"voir":
			if _charge:
				_voir(str(m.get("quoi", "")), m.get("v"))


## L'hôte n'a pas voulu : complet, ou deux versions différentes. C'est à celui dont le jeu est le plus
## ancien de recharger sa page ; si c'est l'hôte, on l'attend.
func _refuse(cle: String, sa_version: String) -> void:
	if cle == "version" and sa_version < version():
		raison = "version_hote"
		_liaison.relancer.call_deferred()
		change.emit()
		return
	_fermer_liaison()
	raison = cle
	a_recharger = cle == "version"
	_passer("echec")


# ------------------------------------------------------------------ côté hôte
func _accueillir(id: int, m: Dictionary) -> void:
	if _pairs.has(id):
		return
	var refus := ""
	if str(m.get("version", "")) != version():
		refus = "version"
		if str(m.get("version", "")) > version() and not a_recharger:
			a_recharger = true
			Etat.dire(message("a_recharger"))
			change.emit()
			if partie.hud._panneau == null:
				partie.hud.montrer_ensemble()
	else:
		_congedier_double(str(m.get("joueur", "")).left(32))
	if refus == "" and (_pairs.size() + 1 >= int(conf().get("joueurs_max", 4)) or partie.humain == null or not Etat.vivant):
		refus = "complet"
	if refus != "":
		_liaison.envoyer(id, {"t": "refus", "raison": refus, "version": version()})
		return
	var personne = m.get("personne")
	var membre := _membre_de(str(m.get("joueur", "")).left(32), personne if personne is Dictionary else {})
	var rang := 1
	while _pairs.values().any(func(p): return p["rang"] == rang):
		rang += 1
	_pairs[id] = {"membre": membre, "rang": rang, "joueur": str(m.get("joueur", "")).left(32)}
	_equiper_invite(membre)
	_lister()
	partie.monde.vers_dict()      # les objets proches notent leur état avant l'envoi
	partie.monde.changements()    # rien à redire de ce que contient cet envoi
	if _pairs.size() == 1:
		CitePartagee.paquet(partie.monde.cite, _cite_vue)
	var c := {"etat": Etat.vers_dict_pour(membre, true), "technologies": Technologies.vers_dict(), "monde": partie.monde.vers_dict(),
		"positions": partie.positions(), "selection": membre}
	# un aller-retour par le format des sauvegardes : l'invité lit exactement ce que lirait un chargement
	_liaison.envoyer(id, {"t": "monde", "c": JSON.stringify(c), "membre": membre, "joueurs": joueurs})
	Etat.dire(message("arrivee") % Etat.membre(membre)["nom"])
	change.emit()


## Le même joueur revient avant que sa liaison d'avant soit tenue pour morte : elle est fermée.
func _congedier_double(joueur: String) -> void:
	for id in _pairs.keys():
		if joueur != "" and _pairs[id].get("joueur", "") == joueur:
			_liaison.envoyer(id, {"t": "adieu"})
			_rendre(id)


## Le membre d'un joueur : le sien s'il revient, sinon un nouveau venu près de l'hôte.
func _membre_de(joueur: String, personne: Dictionary) -> int:
	var connu := int(Etat.joueurs.get(joueur, 0))
	var m := Etat.membre(connu)
	if not m.is_empty() and partie.humains.has(connu) and not Etat.diriges.has(connu) \
			and partie.humain.membre_id != connu:
		return connu
	var id: int = Etat.ajouter_membre(-1.0)
	if not partie.humains.has(id):
		partie._creer_humain(id, partie.humain.position + Vector2(10, 4))
	if not personne.is_empty():
		Apparence.donner(Etat.membre(id), personne)
		partie.humains[id].mettre_a_jour_apparence()
	if joueur != "" and connu == 0 or m.is_empty():
		Etat.joueurs[joueur] = id
	return id


func _lister() -> void:
	joueurs = []
	if partie.humain != null and is_instance_valid(partie.humain):
		joueurs.append({"id": partie.humain.membre_id, "rang": 0})
	for p in _pairs.values():
		joueurs.append({"id": p["membre"], "rang": p["rang"]})
	_marquer()


## Hôte : un joueur a perdu son personnage. Il reprend un villageois libre, sinon un nouveau venu.
func _remplacer(mort: int) -> void:
	if etat != "hote" or not Etat.vivant or partie.monde == null:
		return
	if partie.humain == null:
		# l'hôte lui-même, sans villageois à diriger : un nouveau venu arrive près d'un invité
		var pres := Vector2.ZERO
		for j in _pairs.values():
			if partie.humains.has(int(j["membre"])):
				pres = partie.humains[int(j["membre"])].position
		var id: int = Etat.ajouter_membre(-1.0)
		var h: Node2D = partie._creer_humain(id, partie._place_libre_pres_de(pres + Vector2(10, 4)))
		partie.selectionner(h)
		partie._recadrer()
		Etat.alerter(id, message("nouveau_corps") % Etat.membre(id)["nom"])
	_lister()
	for lien in _pairs:
		if int(_pairs[lien]["membre"]) != mort:
			continue
		var pris := 0
		for x in Etat.membres:
			if not Etat.diriges.has(int(x["id"])) and Etat.est_adulte(x) and partie.humains.has(int(x["id"])):
				pris = int(x["id"])
				break
		if pris == 0:
			pris = Etat.ajouter_membre(-1.0)
			if not partie.humains.has(pris):
				partie._creer_humain(pris, partie.humain.position + Vector2(10, 4))
		_pairs[lien]["membre"] = pris
		for cle in Etat.joueurs:
			if int(Etat.joueurs[cle]) == mort:
				Etat.joueurs[cle] = pris
		_equiper_invite(pris)
		_lister()
		_emettre_etat()
		_montrer_a(pris, "alerte", message("nouveau_corps") % Etat.membre(pris)["nom"])


func _equiper_invite(membre: int) -> void:
	if not Etat.sacs.has(membre):
		Etat.sacs[membre] = {"inventaire": {}, "equipement": {}, "tenue": {}}
	partie.humains[membre].confier_a_un_joueur()


## La plume de couleur au-dessus de chaque joueur.
func _marquer() -> void:
	var c: Array = conf().get("couleurs", ["sable_3"])
	var rangs := {}
	Etat.diriges.clear()
	if joueurs.size() > 1:
		for j in joueurs:
			Etat.diriges[int(j["id"])] = true
	if joueurs.size() > 1:
		for j in joueurs:
			rangs[int(j["id"])] = int(j["rang"])
	for id in partie.humains:
		var h = partie.humains[id]
		if is_instance_valid(h):
			h.marquer_joueur(str(c[rangs[int(id)] % c.size()]) if rangs.has(int(id)) else "",
				str(Etat.membre(int(id)).get("nom", "")))


func _envoyer_a_tous(m: Dictionary, fiable: bool) -> void:
	for id in _pairs:
		_liaison.envoyer(id, m, fiable)


func _emettre_positions() -> void:
	var h := {}
	for id in partie.humains:
		if is_instance_valid(partie.humains[id]):
			h[int(id)] = partie.humains[id].pour_reseau()
	_envoyer_a_tous({"t": "p", "h": h, "temps": Etat.temps_jeu, "pause": en_pause, "v": partie.vitesse_index}, false)


func _emettre_etat() -> void:
	# l'hôte a pu prendre un autre personnage
	if joueurs.is_empty() or partie.humain != null and int(joueurs[0]["id"]) != partie.humain.membre_id:
		_lister()
	var m := {"t": "etat", "joueurs": joueurs}
	var savoirs := Technologies.vers_dict()
	if savoirs.hash() != _signature_savoirs:
		_signature_savoirs = savoirs.hash()
		m["technologies"] = savoirs
	var monde: Dictionary = partie.monde.changements()
	if not monde.is_empty():
		m["monde"] = monde
	var cite := CitePartagee.paquet(partie.monde.cite, _cite_vue)
	if not cite.is_empty():
		m["cite"] = cite
	for id in _pairs:
		m["vous"] = int(_pairs[id]["membre"])
		m["n"] = int(_pairs[id].get("n", 0))
		m["etat"] = Etat.vers_dict_pour(m["vous"])
		_liaison.envoyer(id, m)


## Les bêtes autour de chaque invité : il voit les mêmes que l'hôte, au même endroit.
func _emettre_betes() -> void:
	for id in _pairs:
		var h = partie.humains.get(int(_pairs[id]["membre"]))
		if h != null and is_instance_valid(h):
			_liaison.envoyer(id, {"t": "betes", "b": partie.monde.betes_autour(h.position, float(conf().get("betes_rayon_u", 360.0)))}, false)


## Ce que l'action d'un invité doit lui montrer, à lui seul (message, butin, astuce, fiche).
func _montrer_a(membre: int, quoi: String, valeur) -> void:
	if _muet and quoi != "fiche":
		return                    # il l'a déjà vu : il a fait le même geste sur son sac
	for id in _pairs:
		if int(_pairs[id]["membre"]) == membre:
			_liaison.envoyer(id, {"t": "voir", "quoi": quoi, "v": valeur})


## Ce qui arrive à la cité de tous (scripts/cite.gd).
func alerter_les_invites(texte: String) -> void:
	if etat == "hote":
		_envoyer_a_tous({"t": "voir", "quoi": "alerte", "v": texte}, true)


var _muet := false


## Une action d'un invité, refaite ici avec son personnage et son sac. Rien n'est supposé de ce qu'il
## envoie : un nom inconnu ou un argument de travers est ignoré.
func _faire(id: int, m: Dictionary) -> void:
	var a = m.get("a")
	var h = partie.humains.get(int(_pairs[id]["membre"]))
	_pairs[id]["n"] = int(m.get("n", 0))
	if a is Array and h != null and is_instance_valid(h) and Etat.vivant:
		_muet = m.get("muet") == true
		partie.au_nom_de(h, func(): _executer(id, h, str(m.get("nom", "")), a))
		_muet = false
	var s := Etat.sac_de(int(_pairs[id]["membre"]))
	s.merge({"t": "sac", "n": _pairs[id]["n"]})
	_liaison.envoyer(id, s)
	if m.get("muet") != true:
		_t_etat = INF             # le monde a pu changer : tout le monde le voit à l'image suivante


## Les arguments attendus de chaque action.
const FORMES := {
	"agir": [TYPE_DICTIONARY], "manquer": [TYPE_DICTIONARY], "transformer": [TYPE_DICTIONARY, TYPE_INT], "echanger": [TYPE_DICTIONARY, TYPE_INT],
	"combiner": [TYPE_DICTIONARY, TYPE_STRING, TYPE_INT], "apprendre": [TYPE_STRING], "manger": [TYPE_STRING],
	"equiper": [TYPE_STRING], "choisir_case": [TYPE_STRING], "ranger_en_case": [TYPE_STRING, TYPE_STRING], "desequiper": [TYPE_STRING],
	"boire_gourde": [], "porter": [TYPE_STRING], "enlever": [TYPE_STRING], "deposer": [TYPE_STRING, TYPE_INT, TYPE_BOOL],
	"reprendre": [TYPE_STRING, TYPE_INT], "au_lieu": [TYPE_DICTIONARY, TYPE_STRING], "poser_a_terre": [TYPE_STRING, TYPE_INT], "jeter": [TYPE_STRING, TYPE_INT],
	"evenement": [TYPE_STRING],
	"appeler": [TYPE_DICTIONARY], "poser_chantier": [TYPE_STRING, TYPE_VECTOR2, TYPE_FLOAT], "poser_enceinte": [TYPE_STRING, TYPE_ARRAY], "demonter": [TYPE_DICTIONARY],
	"deplacer_chantier": [TYPE_DICTIONARY, TYPE_VECTOR2, TYPE_FLOAT], "deconstruire": [TYPE_DICTIONARY], "tache": [TYPE_INT, TYPE_STRING],
	"mettre": [TYPE_STRING], "poser_creatif": [TYPE_STRING, TYPE_VECTOR2, TYPE_FLOAT], "gommer": [TYPE_DICTIONARY],
	"finir_cercle": [TYPE_VECTOR2],
	"tracer": [TYPE_STRING, TYPE_PACKED_VECTOR2_ARRAY], "retirer_lot": [TYPE_INT], "deplacer_lot": [TYPE_INT, TYPE_VECTOR2], "tourner_lot": [TYPE_INT, TYPE_INT], "fixer": [TYPE_STRING, TYPE_INT], "rendre_auto": [TYPE_STRING],
	"ordonner": [TYPE_STRING], "diplomatie": [TYPE_STRING, TYPE_STRING, TYPE_INT], "envoyer": [TYPE_STRING, TYPE_STRING, TYPE_INT, TYPE_DICTIONARY], "marine": [TYPE_STRING, TYPE_INT, TYPE_STRING], "espace": [TYPE_STRING], "energie": [TYPE_STRING, TYPE_STRING, TYPE_INT], "transport": [TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_STRING], "armee": [TYPE_INT, TYPE_STRING, TYPE_STRING], "bataille": [TYPE_STRING, TYPE_STRING, TYPE_STRING], "elever": [TYPE_DICTIONARY, TYPE_STRING],
	"meubler": [TYPE_STRING, TYPE_VECTOR2], "deplacer_meuble": [TYPE_DICTIONARY, TYPE_VECTOR2], "reprendre_meuble": [TYPE_DICTIONARY],
}


func _executer(id: int, h: Node2D, nom: String, a: Array) -> void:
	if not FORMES.has(nom) or a.map(func(x): return typeof(x)) != FORMES[nom]:
		return
	var camp: Node = partie.camp
	match nom:
		"agir":
			var o: Node = partie.monde.trouver(a[0])
			if o == null:
				return
			var passage := str(o.def.get("passage", ""))
			if o.def.has("comportement") and o._peur != "calme":
				o._peur = "calme"         # il l'a frappée là où il la voyait : elle n'a pas eu le temps de fuir
			var ok: bool = o.est_interactif() and o.verifier()["ok"]
			if ok and o.def.has("chasse") and not o.abattue and not Elevage.nourrissable(o):
				Chasse.accompagner(o, h, Chasse.coup(Chasse.arme(o.def))["duree"])
			o.agir(h.membre_id)
			if ok and o.est_habitation():
				partie.interieurs.ouvrir(o)
				passage = "habitation"
			if ok and passage != "":
				if passage == "interieur":
					partie.monde.gen.ouvrir_grotte(partie.cle_grotte(o), o.position, partie.monde.biome_a(o.position), o.habitee, str(o.def.get("galerie", "")))
				_emettre_etat()
				_liaison.envoyer(id, {"t": "voir", "quoi": "passer", "v": a[0]})
			_oublier_passager(o)
		"manquer":
			var o: Node = partie.monde.trouver(a[0])
			if o != null and o.def.has("chasse"):
				Chasse.perdre_trait(o, h)
		"appeler":
			var o: Node = partie.monde.trouver(a[0])
			if o != null and o.def.has("chasse"):
				Etat.dire(Chasse.appeler(o))
		"transformer", "echanger":
			var o: Node = partie.monde.trouver(a[0])
			if o == null:
				return
			var tr: Array = o.def.get("camp", {}).get("transformations", [])
			if a[1] >= 0 and a[1] < tr.size():
				o.call(nom, tr[a[1]])
			_oublier_passager(o)
		"elever":
			var o: Node = partie.monde.trouver(a[0])
			if o != null:
				Elevage.faire(o, a[1], h.membre_id)
		"au_lieu":
			var o: Node = partie.monde.trouver(a[0])
			if o != null:
				partie.faire_au_lieu(o, a[1])
				_oublier_passager(o)
		"combiner":
			var r: Dictionary = camp.recette(a[1])
			if not r.is_empty():
				partie.combiner(a[0], true, {"recette": r, "fois": a[2]})
		"apprendre":
			if Donnees.technologies_par_id.has(a[0]):
				Technologies.commencer(a[0])
		"manger":
			Etat.manger(h.membre_id, a[0])
		"boire_gourde":
			Etat.boire_gourde()
		"evenement":
			Etat.signaler(a[0])
		"equiper", "desequiper", "choisir_case", "ranger_en_case", "porter", "enlever", "deposer", "reprendre", "jeter", "mettre":
			Etat.callv(nom, a)
		"poser_creatif":
			if Etat.creatif and Donnees.objets.has(a[0]) and a[1].is_finite():
				Creatif.poser(partie, Creatif.a_poser([a[0]]), a[1], a[2])
		"gommer":
			var o: Node = partie.monde.trouver(a[0])
			if Etat.creatif and o != null:
				Creatif.gommer(partie, o)
		"poser_a_terre":
			camp.poser_a_terre(a[0], a[1])
		"poser_chantier":
			var r: Dictionary = camp.recette(a[0])
			if not r.is_empty() and Etat.savoir_atteint(r) and a[1].is_finite() \
					and (camp.sur_place(r) or camp.place_valide(r, a[1], null, a[2])["ok"]):
				camp.poser_chantier(r, a[1], a[2])
		"poser_enceinte":
			camp.poser_enceinte(a[0], a[1])
		"demonter", "deconstruire":
			var o: Node = partie.monde.trouver(a[0])
			if o != null:
				camp.call(nom, o)
		"deplacer_chantier":
			var o: Node = partie.monde.trouver(a[0])
			if o != null and a[1].is_finite():
				camp.deplacer_chantier(o, a[1], a[2])
		"finir_cercle":
			Defrichage.finir_cercle(partie.monde, a[0], h)
		"meubler":
			var r: Dictionary = camp.recette(a[0])
			if not r.is_empty() and a[1].is_finite() and _chez_lui(h, a[1]):
				partie.interieurs.poser(r, a[1])
		"deplacer_meuble":
			var o: Node = partie.monde.trouver(a[0])
			if o != null and a[1].is_finite() and _chez_lui(h, o.position):
				partie.interieurs.deplacer(o, a[1])
		"reprendre_meuble":
			var o: Node = partie.monde.trouver(a[0])
			if o != null and _chez_lui(h, o.position):
				partie.interieurs.reprendre(o)
		"pendre", "decrocher":
			var o: Node = partie.monde.trouver(a[0])
			if o != null and _chez_lui(h, o.position):
				partie.interieurs.call(nom, o, a[1])
		"tracer", "retirer_lot", "deplacer_lot", "tourner_lot", "fixer", "rendre_auto", "ordonner", "diplomatie", "envoyer", "marine", "espace", "energie", "transport", "armee", "bataille":
			_dans_la_cite(nom, a)
		"tache":
			var v = partie.humains.get(a[0])
			if v != null and not Etat.diriges.has(a[0]) and (a[1] == "libre" or not camp.tache_def(a[1]).is_empty()):
				v.confier(a[1])


## Ce qu'un invité demande à la cité depuis la vue d'en haut.
func _dans_la_cite(nom: String, a: Array) -> void:
	var cite: Node2D = partie.monde.cite
	if cite == null or not cite.existe():
		return
	match nom:
		"tracer":
			var rue: PackedVector2Array = a[1]
			var regle: Dictionary = cite.conf()["rues"]
			var route: bool = cite.lignes().has(a[0])
			var long: float = float(cite.ligne(a[0]).conf()["max_u"] if route else regle["trait_max_u"])
			# seulement une rue comme on en dessine : pas trop longue, sans saut
			var juste: bool = not rue.is_empty() and rue.size() <= int(long / float(regle["trait_pas_u"])) + 2
			for i in rue.size():
				juste = juste and rue[i].is_finite() and (i == 0 or rue[i].distance_to(rue[i - 1]) <= float(regle["trait_pas_u"]) * 2.0)
			if juste and (route or cite.quartiers_connus().any(func(q): return q["id"] == a[0])):
				cite.tracer(a[0], rue)
		"deplacer_lot":
			for l in cite.lots():
				if int(l["k"]) == a[0] and a[1].is_finite():
					cite.deplacer(l, a[1])
					break
		"tourner_lot":
			for l in cite.lots():
				if int(l["k"]) == a[0]:
					cite.tourner(l, clampi(a[1], -1, 1))
					break
		"retirer_lot":
			for t in cite.lignes().values():
				for r in t.toutes():
					if int(r["k"]) == a[0]:
						t.retirer(r)
						return
			for l in cite.lots():
				if int(l["k"]) == a[0]:
					cite.retirer(l)
					break
		"fixer":
			if cite.metiers_connus().any(func(d): return d["id"] == a[0]):
				cite.fixer(a[0], a[1])
		"rendre_auto":
			cite.rendre_auto(a[0])
		"ordonner":                 # contre une crue, un incendie, une maladie (scripts/perils.gd)
			if cite.get("perils") != null:
				cite.perils.ordonner(a[0])
		"diplomatie":               # un messager, une campagne, une réponse (scripts/diplomatie.gd)
			cite.diplomatie.agir(a[0], a[1], a[2])
		"marine":                   # un navire à construire, à armer ou à retirer (scripts/marine.gd)
			cite.marine.ordonner(a[0], a[1], a[2])
		"espace":                   # une fusée à lancer (scripts/espace.gd)
			cite.espace.lancer(a[0])
		"transport":                # une rame à composer, un marché à changer (scripts/transports.gd)
			cite.transports.ordonner(a[0], a[1], a[2], a[3])
		"energie":                  # une centrale à allumer, qui servir d'abord (scripts/reseau_energie.gd)
			if a[0] in ["vapeur", "courant"]:
				cite.get(a[0]).regler(a[1], a[2])
		"envoyer":                  # une caravane, ou une campagne par la mer
			cite.diplomatie.agir(a[0], a[1], a[2], a[3])
		"armee":                    # équiper des soldats, ou commander des armes (scripts/armee.gd)
			if a[1] == "commande":
				cite.diplomatie.armee.commander(a[2], a[0])
			elif a[1] == "gerer":
				cite.diplomatie.armee.gerer(a[2])
			else:
				cite.diplomatie.armee.equiper(a[0], a[1], a[2])
		"bataille":                 # placer une troupe, donner un ordre (scripts/diplomatie.gd)
			cite.diplomatie.diriger(a[0], a[1], a[2])


## Un invité n'aménage que la pièce où il se tient.
func _chez_lui(h: Node2D, p: Vector2) -> bool:
	return partie.monde.dedans(p) and partie.monde.lieu(p) == partie.monde.lieu(h.position)


func _oublier_passager(o: Node) -> void:
	if is_instance_valid(o) and o.has_meta("passager"):
		o.queue_free()


# ------------------------------------------------------------------ côté invité
## Une action à faire dans le monde de l'hôte. muet : son effet est déjà visible ici, dans le sac.
func demander_hote(nom: String, a: Array, muet: bool) -> void:
	if etat != "invite" or not _charge:
		return
	_envoyees += 1
	_liaison.envoyer(1, {"t": "fait", "n": _envoyees, "nom": nom, "a": a, "muet": muet})


## Fin d'un geste sur un objet. Tant que l'hôte n'a pas répondu, le ramassage continu passe au suivant.
func agir(o: Node) -> void:
	demander_hote("agir", [partie.monde.reference(o)], false)
	partie.humain.inaccessibles[o] = Etat.temps_jeu + 3.0
	_en_cours.append([_envoyees, o])


## Sa flèche a manqué la bête : l'hôte l'ôte de son sac et la plante dans le monde de tous.
func manquer(o: Node) -> void:
	demander_hote("manquer", [partie.monde.reference(o)], false)


## Une grosse bête, trop peu de chasseurs : les villageois de l'hôte accourent autour de cet invité.
func appeler(o: Node) -> void:
	demander_hote("appeler", [partie.monde.reference(o)], false)


func _sac_recu(m: Dictionary) -> void:
	_repondu(int(m.get("n", 0)))
	if _faites >= _envoyees:
		Etat.recevoir_sac(m)


func _repondu(n: int) -> void:
	_faites = maxi(_faites, n)
	for e in _en_cours.duplicate():
		if e[0] <= _faites:
			_en_cours.erase(e)
			partie.humain.inaccessibles.erase(e[1])


func _voir(quoi: String, v) -> void:
	match quoi:
		"dire":
			Etat.dire(str(v))
		"alerte":
			Etat.alerter(0, str(v))
		"refus":
			Etat.refuser(str(v))
		"essai":
			Etat.essayer(str(v))
		"gain":
			if v is Dictionary:
				Etat.ressources_gagnees.emit(v)
		"fiche":
			if Donnees.technologies_par_id.has(str(v)):
				partie.hud.ouvrir_fiche(str(v))
		"passer":
			if v is Dictionary:
				var o: Node = partie.monde.trouver(v)
				if o != null:
					partie.passer(o)


func _entrer(m: Dictionary) -> void:
	var c = JSON.parse_string(str(m.get("c", "")))
	if not (c is Dictionary) or not c.has_all(["etat", "technologies", "monde", "positions"]):
		_sur_echec("version")
		return
	_moi = int(m.get("membre", 0))
	_envoyees = 0
	_faites = 0
	_en_cours = []
	c["selection"] = _moi
	Etat.invite = true           # à partir d'ici plus rien ne touche à la sauvegarde de ce joueur
	partie.chez_l_hote = true
	_etats_en_attente.clear()
	_entree = true
	_passer("invite")
	partie.hud.fermer_panneau()
	await partie.charger(c)
	_entree = false
	if etat != "invite":
		return
	if _liaison == null or not _liaison.relies().has(1):
		_reprendre()             # coupé pendant le chargement
		return
	joueurs = m.get("joueurs", [])
	for id in partie.humains:
		if int(id) != _moi:
			partie.humains[id].confier_a_un_joueur()
	_charge = true
	for e in _etats_en_attente:
		_actualiser(e)
	_etats_en_attente.clear()
	_marquer()
	partie.fermer_invitation()
	Etat.dire(message("rejoint"))
	change.emit()


func _placer(m: Dictionary) -> void:
	var h = m.get("h")
	if not (h is Dictionary):
		return
	en_pause = bool(m.get("pause", false))
	var v := clampi(int(m.get("v", 0)), 0, partie.VITESSES.size() - 1)
	if v != partie.vitesse_index:
		partie.vitesse_index = v
		Engine.time_scale = partie.VITESSES[v]
	var t := float(m.get("temps", Etat.temps_jeu))
	if absf(t - Etat.temps_jeu) > 0.5:
		Etat.temps_jeu = t
	for id in h:
		if int(id) != _moi and partie.humains.has(int(id)):
			partie.humains[int(id)].suivre_joueur(h[id])


func _actualiser(m: Dictionary) -> void:
	if not (m.get("etat") is Dictionary):
		return
	_repondu(int(m.get("n", 0)))
	Etat.recevoir(m["etat"], _faites < _envoyees)
	if m.get("technologies") is Dictionary:
		Technologies.depuis_dict(m["technologies"])
	if m.get("monde") is Dictionary:
		partie.monde.appliquer_changements(m["monde"])
	if m.get("cite") is Dictionary:
		CitePartagee.recevoir(partie.monde.cite, m["cite"])
	# naissances, rencontres et morts vues par l'hôte
	for id in partie.humains.keys():
		if Etat.membre(int(id)).is_empty():
			if partie.humains[id] == partie.humain:
				partie.humain = null
				partie.monde.heros = null
			partie.humains[id].queue_free()
			partie.humains.erase(id)
	for x in Etat.membres:
		if not partie.humains.has(x["id"]):
			var pres := Vector2.ZERO
			for autre in partie.humains.values():
				pres = autre.position
			if not joueurs.is_empty() and partie.humains.has(int(joueurs[0]["id"])):
				pres = partie.humains[int(joueurs[0]["id"])].position
			partie._creer_humain(x["id"], pres).confier_a_un_joueur()
	var moi := int(m.get("vous", _moi))
	if moi != _moi and partie.humains.has(moi):
		# mon personnage est mort : l'hôte m'en a donné un autre
		_moi = moi
		partie.humains[moi].rendre()
		partie.selectionner(partie.humains[moi])
		partie._recadrer()
	if m.get("joueurs") is Array and m["joueurs"] != joueurs:
		joueurs = m["joueurs"]
		change.emit()
	_marquer()


func _process(delta: float) -> void:
	if partie == null:
		return
	if etat == "connexion":
		if Etat.invite:
			get_tree().paused = true
		if _liaison != null and _liaison.relies().has(1) and not _liaison.recoit():
			# relié, mais l'hôte ne répond pas : son jeu est caché, donc arrêté ; il répondra en revenant
			_t_accueil += delta / maxf(0.01, Engine.time_scale)
			if _t_accueil > float(conf().get("delai_accueil_s", 8.0)):
				_t_accueil = 0.0
				_sur_attente("hote_cache")
	if partie.monde == null or partie.humain == null:
		return
	# par un lien, l'arrivant compose d'abord son personnage : on attend que son écran se soit effacé
	if _a_rejoindre != "" and partie.get("creation") == null and partie.hud.visible:
		var c := _a_rejoindre
		_a_rejoindre = ""
		suivre_lien(c)
		partie.hud.montrer_ensemble()
		return
	if _a_rouvrir != "" and partie.get("creation") == null and partie.hud.visible:
		var c := _a_rouvrir
		_a_rouvrir = ""
		if etat == "seul":
			_auto = true
			inviter(c)
	if etat == "hote":
		_t_vue += delta
		if _t_vue > 30.0:
			_noter_partie(code)
	if not actif():
		return
	if get_tree().paused != en_pause:
		get_tree().paused = en_pause
	if etat == "invite" and not _charge:
		return
	var d := delta / maxf(0.01, Engine.time_scale)
	_t_pos += d
	if _t_pos >= 1.0 / float(conf().get("positions_par_s", 12.0)):
		_t_pos = 0.0
		if etat == "hote":
			_emettre_positions()
		else:
			_liaison.envoyer(1, {"t": "moi", "p": partie.humain.pour_reseau()}, false)
	if etat == "hote":
		_t_etat += d
		if _t_etat >= float(conf().get("etat_toutes_les_s", 2.0)):
			_t_etat = 0.0
			_emettre_etat()
		_t_betes += d
		if _t_betes >= 1.0 / float(conf().get("betes_par_s", 6.0)):
			_t_betes = 0.0
			_emettre_betes()
