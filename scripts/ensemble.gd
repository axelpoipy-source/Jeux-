extends Node
## Jouer à plusieurs, étape 1 (demande d'Axel du 21/12) : 2 à 4 joueurs dans le même monde et la même
## tribu. L'hôte fait vivre la partie et la sauvegarde ; chaque invité reçoit son monde, y dirige un
## membre de la tribu, et tous se voient marcher. Réglages et messages : data/ensemble.json ; le
## transport est dans scripts/liaison.gd. Pour l'instant un invité marche et explore, sans agir.

signal change                           # la fenêtre « Jouer ensemble » doit se redessiner

const Liaison := preload("res://scripts/liaison.gd")
const Voisinage := preload("res://scripts/voisinage.gd")
const FICHIER_JOUEUR := "user://joueur.json"

var partie: Node = null
var directe := false                    # tests : liaison par adresse plutôt que par le web
var identite := ""                      # nom secret de cet appareil : on retrouve son personnage en revenant
var etat := "seul"                      # seul, recherche, voisins, demande, ouverture, hote, connexion, invite, echec
var raison := ""                        # pourquoi la liaison a échoué (clé des messages)
var code := ""
var en_pause := false                   # la pause voulue par l'hôte, la même pour tous
var joueurs: Array = []                 # [{id: membre, rang}] : qui dirige qui, l'hôte d'abord
var demandes: Array = []                # hôte : [{src, nom}] ceux d'à côté qui attendent une réponse
var _liaison: Node = null
var _voisins: Node = null
var _pairs: Dictionary = {}             # numéro de liaison -> {membre, rang}
var _a_rejoindre := ""
var _moi := 0                           # invité : le membre qu'il dirige
var _charge := false                    # invité : le monde de l'hôte est prêt
var _t_pos := 0.0
var _t_etat := 0.0
var _signature := 0
var _signature_savoirs := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Etat.mort.connect(func(_c): if etat == "hote": arreter())
	_a_rejoindre = code_du_lien()


func conf() -> Dictionary:
	return Donnees.ensemble


func message(cle: String) -> String:
	return str(conf().get("messages", {}).get(cle, cle))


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


func lien() -> String:
	if not OS.has_feature("web"):
		return code
	return str(JavaScriptBridge.eval("location.origin + location.pathname", true)) + "?rejoindre=" + code


func copier() -> void:
	DisplayServer.clipboard_set(lien())
	Etat.dire(message("copie"))


## Le partage du téléphone (messages, etc.), quand le navigateur le propose.
func peut_partager() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("!!navigator.share", true))


func partager() -> void:
	JavaScriptBridge.eval("navigator.share({url: %s}).catch(function(){})" % JSON.stringify(lien()), true)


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


func _fermer_liaison() -> void:
	if _liaison != null:
		_liaison.fermer()
		_liaison.queue_free()
	_liaison = null


func _passer(e: String) -> void:
	etat = e
	change.emit()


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
			rejoindre(c))
	_passer("recherche")
	_voisins.chercher()


func demander(src: String) -> void:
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


func inviter() -> void:
	if not _libre():
		return
	_fermer_voisinage()
	en_pause = false
	_nouvelle_liaison()
	_passer("ouverture")
	_liaison.ouvrir()


func rejoindre(c: String) -> void:
	if not _libre():
		return
	_fermer_voisinage()
	code = c
	partie.sauvegarder()
	_nouvelle_liaison()
	_passer("connexion")
	_liaison.rejoindre(c)


## Fin du jeu à plusieurs, des deux côtés : l'hôte continue seul, l'invité retrouve son monde.
func arreter() -> void:
	if etat in ["seul"]:
		return
	_fermer_voisinage()
	var etait_invite := Etat.invite
	if etat == "hote":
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
	Etat.invite = false
	Etat.proteges.clear()
	_passer("seul")
	if etait_invite:
		_oublier_lien()
		get_tree().paused = false
		Engine.time_scale = 1.0
		partie.vitesse_index = 0
		if Etat.lire_sauvegarde().is_empty():
			await partie.nouvelle_partie(Etat.graine_neuve())
		else:
			await partie.charger()


func _sur_echec(cle: String) -> void:
	raison = cle
	if etat == "invite":
		return
	_fermer_liaison()
	_fermer_voisinage()
	_oublier_lien()
	_passer("echec")


func _sur_prete(c: String) -> void:
	code = c
	if etat == "ouverture":
		_passer("hote")
		if not directe:
			_se_montrer()


func _sur_relie(id: int) -> void:
	if etat == "connexion" and id == 1:
		_liaison.envoyer(1, {"t": "bonjour", "version": version(), "joueur": _identite()})


func _sur_parti(id: int) -> void:
	if etat == "hote" and _pairs.has(id):
		var m := Etat.membre(int(_pairs[id]["membre"]))
		_rendre(id)
		if not m.is_empty():
			Etat.dire(message("depart") % m["nom"])
		change.emit()
	elif id == 1 and etat in ["invite", "connexion"]:
		Etat.dire(message("hote_parti"))
		arreter()


## Le personnage d'un invité parti redevient un villageois comme les autres.
func _rendre(id: int) -> void:
	var membre := int(_pairs[id]["membre"])
	_pairs.erase(id)
	Etat.proteges.erase(membre)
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
		return
	if id != 1:
		return
	match str(m.get("t", "")):
		"refus":
			raison = str(m.get("raison", "liaison"))
			_fermer_liaison()
			_oublier_lien()
			_passer("echec")
		"monde":
			if etat == "connexion":
				_entrer(m)
		"adieu":
			_sur_parti(1)
		"p":
			if _charge:
				_placer(m)
		"etat":
			if _charge:
				_actualiser(m)


# ------------------------------------------------------------------ côté hôte
func _accueillir(id: int, m: Dictionary) -> void:
	if _pairs.has(id):
		return
	var refus := ""
	if str(m.get("version", "")) != version():
		refus = "version"
	elif _pairs.size() + 1 >= int(conf().get("joueurs_max", 4)) or partie.humain == null or not Etat.vivant:
		refus = "complet"
	if refus != "":
		_liaison.envoyer(id, {"t": "refus", "raison": refus})
		return
	var membre := _membre_de(str(m.get("joueur", "")).left(32))
	var rang := 1
	while _pairs.values().any(func(p): return p["rang"] == rang):
		rang += 1
	_pairs[id] = {"membre": membre, "rang": rang}
	Etat.proteges[membre] = true
	var h: Node2D = partie.humains[membre]
	h.confier_a_un_joueur()
	_lister()
	partie.monde.vers_dict()      # les objets proches notent leur état avant l'envoi
	var c := {"etat": Etat.vers_dict(), "technologies": Technologies.vers_dict(), "monde": partie.monde.vers_dict(),
		"positions": partie.positions(), "selection": membre}
	# un aller-retour par le format des sauvegardes : l'invité lit exactement ce que lirait un chargement
	_liaison.envoyer(id, {"t": "monde", "c": JSON.stringify(c), "membre": membre, "joueurs": joueurs})
	Etat.dire(message("arrivee") % Etat.membre(membre)["nom"])
	change.emit()


## Le membre d'un joueur : le sien s'il revient, sinon un nouveau venu près de l'hôte.
func _membre_de(joueur: String) -> int:
	var connu := int(Etat.joueurs.get(joueur, 0))
	var m := Etat.membre(connu)
	if not m.is_empty() and partie.humains.has(connu) and not Etat.proteges.has(connu) \
			and partie.humain.membre_id != connu:
		return connu
	var id: int = Etat.ajouter_membre(-1.0)
	if not partie.humains.has(id):
		partie._creer_humain(id, partie.humain.position + Vector2(10, 4))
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


## La plume de couleur au-dessus de chaque joueur.
func _marquer() -> void:
	var c: Array = conf().get("couleurs", ["sable_3"])
	var rangs := {}
	if joueurs.size() > 1:
		for j in joueurs:
			rangs[int(j["id"])] = int(j["rang"])
	for id in partie.humains:
		var h = partie.humains[id]
		if is_instance_valid(h):
			h.marquer_joueur(str(c[rangs[int(id)] % c.size()]) if rangs.has(int(id)) else "")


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
	var m := {"t": "etat", "etat": Etat.vers_dict(), "joueurs": joueurs}
	var savoirs := Technologies.vers_dict()
	if savoirs.hash() != _signature_savoirs:
		_signature_savoirs = savoirs.hash()
		m["technologies"] = savoirs
	var monde: Dictionary = partie.monde.changements()
	var s := hash([monde["signature"]])
	if s != _signature:
		_signature = s
		m["monde"] = monde
	_envoyer_a_tous(m, true)


# ------------------------------------------------------------------ côté invité
func _entrer(m: Dictionary) -> void:
	var c = JSON.parse_string(str(m.get("c", "")))
	if not (c is Dictionary) or not c.has_all(["etat", "technologies", "monde", "positions"]):
		_sur_echec("version")
		return
	_moi = int(m.get("membre", 0))
	c["selection"] = _moi
	Etat.invite = true           # à partir d'ici plus rien ne touche à la sauvegarde de ce joueur
	_passer("invite")
	partie.hud.fermer_panneau()
	await partie.charger(c)
	if etat != "invite":
		return
	joueurs = m.get("joueurs", [])
	for id in partie.humains:
		if int(id) != _moi:
			partie.humains[id].confier_a_un_joueur()
	_charge = true
	_marquer()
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
	Etat.depuis_dict(m["etat"])
	if m.get("technologies") is Dictionary:
		Technologies.depuis_dict(m["technologies"])
	if m.get("monde") is Dictionary:
		partie.monde.appliquer_changements(m["monde"])
	# naissances, rencontres et morts vues par l'hôte
	for id in partie.humains.keys():
		if Etat.membre(int(id)).is_empty():
			partie.humains[id].queue_free()
			partie.humains.erase(id)
			if int(id) == _moi:
				_sur_parti(1)
				return
	for x in Etat.membres:
		if not partie.humains.has(x["id"]):
			var pres: Vector2 = partie.humains[int(joueurs[0]["id"])].position if not joueurs.is_empty() \
					and partie.humains.has(int(joueurs[0]["id"])) else partie.humain.position
			partie._creer_humain(x["id"], pres).confier_a_un_joueur()
	if m.get("joueurs") is Array and m["joueurs"] != joueurs:
		joueurs = m["joueurs"]
		change.emit()
	_marquer()


func _process(delta: float) -> void:
	if partie == null or partie.monde == null or partie.humain == null:
		return
	if _a_rejoindre != "":
		var c := _a_rejoindre
		_a_rejoindre = ""
		rejoindre(c)
		partie.hud.montrer_ensemble()
		return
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
