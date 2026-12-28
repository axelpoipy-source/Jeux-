extends Node
## Statistiques des parties d'essai (Axel, 28/12 : « voir où est-ce qu'ils abandonnent surtout »).
## Une fiche par partie dit jusqu'où le joueur est allé : étapes passées, temps par âge, moments sans
## rien découvrir, refus, et ce qu'il faisait en dernier. Elle part à chaque étape et chaque minute : la
## dernière reçue montre donc l'endroit où il s'est arrêté, même s'il ferme le jeu sans prévenir.
## Rien sans l'accord du joueur (Etat.option « stats »), jamais son nom. Réglages : data/suivi.json ;
## base : outils/suivi/base.sql. Tests : tests/test_suivi.gd.

const FICHIER := "user://suivi.json"

var fichier := FICHIER
var forcer := false               # un test s'en sert ; sinon, un script de test n'envoie jamais rien
var partie: Node = null           # la partie jouée (partie_carte.gd)
var joueur := ""                  # identifiant tiré au hasard, sans lien avec la personne
var fiches: Dictionary = {}       # mode (« survie », « creatif ») -> la fiche de sa partie en cours
var attente: Array = []           # corps à envoyer, dans l'ordre : [fonction, contenu]
var effacer_joueur := ""          # accord retiré : ce qu'il reste à effacer de la base

var _http: HTTPRequest
var _en_vol := false
var _pause_envoi := 0.0           # après un échec : attendre avant de réessayer
var _depuis_envoi := 0.0
var _a_dire := false              # la fiche a changé depuis le dernier envoi
var _presse := false              # une étape vient d'être passée : envoyer sans attendre la minute
var _dernier_geste := 0.0         # secondes réelles depuis le dernier geste du joueur
var _nb_vus := 0                  # évènements déjà survenus dans la partie : un de plus est une découverte
var _cb_cache                     # rappel du navigateur (gardé, sinon il disparaît)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	_http.request_completed.connect(_sur_reponse)
	add_child(_http)
	_lire()
	Etat.evenement.connect(_sur_evenement)
	Etat.refus.connect(_sur_refus)
	Etat.membre_mort.connect(_sur_deces)
	Etat.mort.connect(_sur_mort)
	Technologies.technologie_maitrisee.connect(func(id): _etape("savoir", id))
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		_cb_cache = JavaScriptBridge.create_callback(_sur_visibilite)
		JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _cb_cache)
		JavaScriptBridge.get_interface("window").addEventListener("pagehide", _cb_cache)


func conf() -> Dictionary:
	return Donnees.suivi


func texte(id: String) -> String:
	return str(conf()["textes"].get(id, ""))


## La base existe, et c'est le vrai jeu (jamais un script de test).
func possible() -> bool:
	return str(conf().get("adresse", "")) != "" and (forcer or Engine.get_main_loop().get_script() == null)


## Le joueur n'a pas encore répondu à la question.
func a_demander() -> bool:
	return possible() and not Etat.a_repondu("stats")


func d_accord() -> bool:
	return possible() and Etat.a_repondu("stats") and Etat.option("stats")


## La réponse du joueur. Un accord retiré efface tout, ici et dans la base.
func repondre(oui: bool) -> void:
	Etat.regler_option("stats", oui)
	if oui:
		effacer_joueur = ""
		if joueur == "":
			joueur = _identifiant()
		if partie != null and partie.monde != null and partie.creation == null:
			reprendre()
	else:
		if joueur != "":
			effacer_joueur = joueur
		joueur = ""
		fiches = {}
		attente = []
	_ecrire()


# ------------------------------------------------------------------ la fiche
func fiche() -> Dictionary:
	return fiches.get(_mode(), {})


func _mode() -> String:
	return "creatif" if Etat.creatif else "survie"


## Une partie neuve commence. Celle qu'elle remplace, si elle vivait encore, a été abandonnée pour recommencer.
func commencer() -> void:
	if not _compte():
		return
	var avant := fiche()
	if not avant.is_empty() and str(avant["fin"]) == "":
		avant["fin"] = "recommence"
		_poster(avant)
	_neuve(false)


## Une partie gardée se rouvre : sa fiche continue. Une partie d'avant les statistiques en reçoit une.
func reprendre() -> void:
	if not _compte():
		return
	var f := fiche()
	if f.is_empty() or int(f["graine"]) != Etat.graine or str(f["fin"]) in ["mort", "recommence"]:
		_neuve(true)
		return
	f["visites"] = int(f["visites"]) + 1
	_nb_vus = Etat.evenements_vus.size()
	_envoyer_vite()


func _neuve(en_route: bool) -> void:
	_nb_vus = Etat.evenements_vus.size()
	fiches[_mode()] = {
		"id": _identifiant(), "graine": Etat.graine, "mode": _mode(), "version": _version(),
		"appareil": _appareil(), "en_route": en_route, "visites": 1,
		"joue_s": 0.0, "inactif_s": 0.0, "progres_s": 0.0, "temps_age": {},
		"chemin": [], "blocages": [], "refus": {}, "derniers": [], "deces": [], "fin": "", "guide": "",
	}
	_envoyer_vite()


## Chez un ami, la partie est la sienne : on ne la compte pas.
func _compte() -> bool:
	return d_accord() and not Etat.invite and partie != null and not partie.chez_l_hote


func _suivie() -> Dictionary:
	if not _compte() or partie.creation != null:
		return {}
	var f := fiche()
	return f if not f.is_empty() and int(f["graine"]) == Etat.graine else {}


func _process(delta: float) -> void:
	var dt := minf(delta / maxf(0.01, Engine.time_scale), 1.0)      # du temps réel, quelle que soit la vitesse du jeu
	_dernier_geste += dt
	_depuis_envoi += dt
	_pause_envoi -= dt
	var f := _suivie()
	if not f.is_empty() and str(f["fin"]) != "mort":
		_compter(f, dt)
	if _a_dire and (_presse or _depuis_envoi >= float(conf()["envoi_s"])) and not f.is_empty():
		_poster(f)
	_envoyer()


func _compter(f: Dictionary, dt: float) -> void:
	if Etat.onglet_cache:
		return
	if _dernier_geste > float(conf()["inactif_s"]):
		f["inactif_s"] = float(f["inactif_s"]) + dt
		_a_dire = true
		return
	f["joue_s"] = float(f["joue_s"]) + dt
	var age := Technologies.age_courant()
	f["temps_age"][age] = float(f["temps_age"].get(age, 0.0)) + dt
	_a_dire = true
	# à la sortie de la grotte, le guide n'a pas encore repris au premier pas
	var guide: String = _etape_du_guide() if partie.hud.visible else str(f.get("guide", ""))
	if guide != str(f.get("guide", "")):
		# l'étape d'avant est faite ; f["guide"] est ce qu'on demande au joueur en ce moment
		if str(f.get("guide", "")) != "":
			_etape("guide", str(f["guide"]))
		f["guide"] = guide
	var sans: float = float(f["joue_s"]) - float(f["progres_s"])
	if sans >= float(conf()["bloque_s"]):
		_noter_blocage(f, sans)


## Le joueur cherche depuis longtemps : un même blocage s'allonge jusqu'à la découverte suivante.
func _noter_blocage(f: Dictionary, duree: float) -> void:
	var b: Array = f["blocages"]
	if b.is_empty() or absf(float(b[-1]["a_s"]) - float(f["progres_s"])) > 0.5:
		b.append({"a_s": f["progres_s"], "age": Technologies.age_courant(), "guide": str(f.get("guide", "")),
			"apres": f["chemin"][-1].slice(1) if not f["chemin"].is_empty() else []})
		if b.size() > int(conf()["blocages_max"]):
			b.pop_front()
		_presse = true
	b[-1]["duree_s"] = roundi(duree)


## Une étape passée : [secondes jouées, sorte, id].
func _etape(sorte: String, id: String) -> void:
	var f := _suivie()
	if f.is_empty():
		return
	f["progres_s"] = f["joue_s"]
	f["chemin"].append([roundi(float(f["joue_s"])), sorte, id])
	if f["chemin"].size() > int(conf()["chemin_max"]):      # les premiers pas et les derniers comptent le plus
		f["chemin"].remove_at(int(conf()["chemin_max"]) / 2)
	_a_dire = true
	_presse = true


func _sur_evenement(id: String) -> void:
	var f := _suivie()
	if f.is_empty():
		return
	f["derniers"].append([roundi(float(f["joue_s"])), id])
	while f["derniers"].size() > int(conf()["derniers_max"]):
		f["derniers"].pop_front()
	if Etat.evenements_vus.size() > _nb_vus:
		_nb_vus = Etat.evenements_vus.size()
		f["progres_s"] = f["joue_s"]
	if id.begins_with("age_atteint_"):
		_etape("age", id.trim_prefix("age_atteint_"))
	elif id == "victoire":
		f["fin"] = "victoire"
		_etape("victoire", id)


func _sur_refus(mots: String) -> void:
	var f := _suivie()
	if f.is_empty():
		return
	mots = _sans_noms(mots)
	if f["refus"].has(mots) or f["refus"].size() < int(conf()["refus_max"]):
		f["refus"][mots] = int(f["refus"].get(mots, 0)) + 1


func _sur_deces(_id: int, cause: String) -> void:
	var f := _suivie()
	if not f.is_empty() and f["deces"].size() < 40:
		f["deces"].append([roundi(float(f["joue_s"])), _sans_noms(cause)])


func _sur_mort(_fin: String) -> void:
	var f := _suivie()
	if f.is_empty():
		return
	f["fin"] = "mort"
	_a_dire = true
	_presse = true


## Le joueur choisit le nom de ses gens : aucun ne sort d'ici.
func _sans_noms(t: String) -> String:
	for m in Etat.membres + [Etat.dernier_deces]:
		var nom := str(m.get("nom", ""))
		if nom != "":
			t = t.replace(nom, "…")
	return t.left(80)


func _etape_du_guide() -> String:
	if Etat.guide.get("fini", false) or not Etat.option("guide"):
		return ""
	var liste: Array = Donnees.tutoriel.get("guide", {}).get("etapes", [])
	var k := int(Etat.guide.get("etape", -1))
	return str(liste[k]["id"]) if k >= 0 and k < liste.size() else ""


## Où en est le joueur à cet instant : si rien ne suit, c'est là qu'il s'est arrêté.
func _instant(f: Dictionary) -> Dictionary:
	var d := f.duplicate(true)
	for c in ["joue_s", "inactif_s", "progres_s"]:
		d[c] = roundi(float(d[c]))
	for a in d["temps_age"]:
		d["temps_age"][a] = roundi(float(d["temps_age"][a]))
	d["version"] = _version()
	d["langue"] = Langue.code
	d["age"] = Technologies.age_courant()
	d["jour"] = Etat.jour
	d["membres"] = Etat.membres.size()
	d["savoirs"] = Donnees.technologies.filter(func(t): return Technologies.etat(t["id"]) == Technologies.MAITRISEE).size()
	d["biome"] = Etat.biome_ici
	d["fenetre"] = str(partie.hud._panneau_nom) if partie != null and partie.hud != null else ""
	if not Etat.cite.is_empty():
		d["habitants"] = int(Etat.cite.get("population", 0))
	var m: Dictionary = Etat.membre(Etat.meneur)
	d["besoins"] = {}
	for b in m.get("besoins", {}):
		d["besoins"][b] = roundi(float(m["besoins"][b]))
	return d


# ------------------------------------------------------------------ l'envoi
func _envoyer_vite() -> void:
	_a_dire = true
	_presse = true


func _poster(f: Dictionary) -> void:
	_a_dire = false
	_presse = false
	_depuis_envoi = 0.0
	# seul le dernier état d'une partie compte : il remplace celui qui n'est pas encore parti
	attente = attente.filter(func(c): return c["p_id"] != f["id"])
	attente.append({"p_id": f["id"], "p_joueur": joueur, "p_fiche": _instant(f)})
	_ecrire()


func _envoyer() -> void:
	if _en_vol or _pause_envoi > 0.0 or not possible():
		return
	if effacer_joueur != "":
		_lancer("oublier_joueur", {"p_joueur": effacer_joueur})
	elif d_accord() and not attente.is_empty():
		_lancer("noter_partie", attente[0])


func _lancer(fonction: String, contenu: Dictionary) -> void:
	_http.set_meta("fonction", fonction)
	_http.set_meta("contenu", contenu)
	_en_vol = _http.request(_url(fonction), _entetes(), HTTPClient.METHOD_POST, JSON.stringify(contenu)) == OK
	if not _en_vol:
		_pause_envoi = 60.0


func _url(fonction: String) -> String:
	return str(conf()["adresse"]).trim_suffix("/") + "/rest/v1/rpc/" + fonction


func _entetes() -> PackedStringArray:
	return ["Content-Type: application/json", "apikey: " + str(conf()["cle"])]


func _sur_reponse(resultat: int, code: int, _h: PackedStringArray, _corps: PackedByteArray) -> void:
	_en_vol = false
	if resultat != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		_pause_envoi = 60.0      # hors ligne, ou base endormie : on garde et on réessaie
		return
	var c: Dictionary = _http.get_meta("contenu")
	if _http.get_meta("fonction") == "oublier_joueur":
		if effacer_joueur == c["p_joueur"]:
			effacer_joueur = ""
	else:
		attente = attente.filter(func(x): return not is_same(x, c))
	_ecrire()


## L'onglet se cache ou se ferme : le navigateur finit cet envoi même si la page disparaît.
func _sur_visibilite(_args) -> void:
	if not bool(JavaScriptBridge.eval("document.hidden", true)):
		return
	var f := _suivie()
	if f.is_empty() or not _a_dire:
		return
	_poster(f)
	JavaScriptBridge.eval("fetch(%s,{method:'POST',keepalive:true,headers:{'Content-Type':'application/json',apikey:%s},body:%s}).catch(function(){})" % [
		JSON.stringify(_url("noter_partie")), JSON.stringify(str(conf()["cle"])), JSON.stringify(JSON.stringify(attente[-1]))], true)


func _notification(quoi: int) -> void:
	if quoi in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED]:
		var f := _suivie()
		if not f.is_empty() and _a_dire:
			_poster(f)      # gardé sur l'appareil, il partira au prochain lancement


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.relative == Vector2.ZERO:
		return
	_dernier_geste = 0.0


# ------------------------------------------------------------------ gardé sur l'appareil
func _lire() -> void:
	if not FileAccess.file_exists(fichier):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(fichier))
	if d is Dictionary:
		joueur = str(d.get("joueur", ""))
		fiches = d.get("fiches", {})
		attente = d.get("attente", [])
		effacer_joueur = str(d.get("effacer", ""))


func _ecrire() -> void:
	var f := FileAccess.open(fichier, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"joueur": joueur, "fiches": fiches, "attente": attente, "effacer": effacer_joueur}))


## Un identifiant au hasard (UUID v4) : il ne vient ni de l'appareil ni de la graine du monde.
static func _identifiant() -> String:
	var o := Crypto.new().generate_random_bytes(16)
	o[6] = (o[6] & 0x0f) | 0x40
	o[8] = (o[8] & 0x3f) | 0x80
	var h := o.hex_encode()
	return "-".join([h.substr(0, 8), h.substr(8, 4), h.substr(12, 4), h.substr(16, 4), h.substr(20)])


func _version() -> String:
	return str(Donnees.mises_a_jour[0]["id"]) if not Donnees.mises_a_jour.is_empty() else ""


func _appareil() -> String:
	var ou := "navigateur" if OS.has_feature("web") else OS.get_name().to_lower()
	return ou + (", doigt" if Donnees.appareil_tactile() else ", souris")
