extends SceneTree
## Mener une campagne (data/campagne.json, demande d'Axel du 25/12) : éclaireurs, marches, vivres, siège, paix.
## Usage : godot --headless --path . -s tests/test_campagne.gd

const PAS := 1.0 / 360.0
const Aide := preload("res://tests/aide_cite.gd")

var C: GDScript
var _partie: Node
var _ok := true


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_campagne_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred()


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func images(n: int) -> void:
	for i in n:
		await process_frame


func _jouer() -> void:
	C = load("res://scripts/campagne.gd")
	await images(5)
	var etat := root.get_node("Etat")
	var tech := root.get_node("Technologies")
	root.get_node("Etat").version_neuve = 5      # ce test suit les lieux d'un monde précis (rempart, champs, fossés)
	await _partie.nouvelle_partie(7)
	await images(5)
	for id in ["agriculture", "poterie", "bronze", "lance_bronze", "armee", "traites"]:
		tech.etats[id]["etat"] = "maitrisee"
	var cite: Node = _partie.monde.cite
	etat.gestion_tribu = true
	etat.temps_jeu = 360.0 * 60.0
	_partie.monde.placer_objet("feu_tribu", (_partie.humain.position + Vector2(40, 0)).round())
	_partie.monde.vivant._eveiller(0.0)
	cite.set_process(false)
	cite.fonder()
	Aide.tracer(cite, "maisons", Aide.site(cite, "maisons", Vector2(330, 190), [100, 900]))
	for l in cite.lots():
		l["r"] = cite._mieux(l)
		cite._indexer(l)
	cite._apres_changement(-1)
	etat.cite["population"] = 240.0
	etat.cite["vivres"] = 1400.0
	_partie.monde.placer_objet("caserne", (cite.centre() + Vector2(0, 150)).round())
	cite.fixer("soldat", 24)
	cite._memo.clear()
	await _campagnes(etat, tech, cite)
	print("RÉUSSI" if _ok else "ÉCHEC")
	quit(0 if _ok else 1)


## Une campagne menée jusqu'au rempart ; rend l'envoi.
func _jusqu_au_rempart(d: Node, cle: String, n: int, o := {}) -> Dictionary:
	var v: Dictionary = d.voisin(cle)
	v.merge({"treve": 0.0, "perdus": 0.0, "guerriers_max": 12, "mur": true, "stade": "village", "vassal": false, "alliance": false, "guerre": true}, true)
	d.etat()["soldats"] = 24.0
	d.etat()["moral"] = 60.0
	d.armee.accorder()
	verifier(d.agir(cle, "piller", n, o), "l'armée part")
	var x: Dictionary = d.campagne()
	x["surpris"] = false
	for i in 300:
		v["mur"] = true                    # le vrai pays n'en a peut-être pas : on n'avance que l'armée
		d._avancer_les_envois(1.0)
		if x.has("siege"):
			break
	return x


func _finir(d: Node) -> void:
	for i in 1200:
		if d.campagne().is_empty():
			return
		d.compter(PAS)


func _campagnes(etat: Node, tech: Node, cite: Node) -> void:
	var d: Node = cite.diplomatie
	var g: RefCounted = d.guerre
	var hud: Node = _partie.hud
	root.size = Vector2i(1920, 1080)
	var e: Dictionary = d.etat()
	e["initiative"] = 1.0e6
	e["visite"] = 1.0e6
	e["soldats"] = 24.0
	etat.reserve["lance_bronze"] = 24
	etat.reserve["bouclier"] = 24
	d.armee.accorder()
	d.armee.equiper(0, "tout", "mieux")
	var cle := ""
	while cle == "":
		e["messager"] = 0.0
		d.compter(PAS)
		for x in d.voisins():
			if cle == "" and load("res://tests/aide_caravanes.gd").ouvrir_la_route(_partie, x) >= 0:
				cle = x
	e["messager"] = 1.0e6
	var v: Dictionary = d.voisin(cle)
	v.merge({"relation": -20.0, "guerre": false, "treve": 0.0, "perdus": 0.0, "guerriers_max": 20, "temperament": "marchand", "alliance": false, "vassal": false}, true)

	# --- éclaireurs
	var flou: Array = g.estime(v)
	verifier(flou[0] < 20 and flou[1] > 20 and flou == g.estime(v), "sans éclaireurs, on ne les connaît qu'à peu près (%s)" % str(flou))
	var ch: Array = g.chances(v, "piller", 20, 0.0)
	verifier(ch[0] < ch[1], "et les chances restent floues %s" % str(ch))
	# ce qu'on annonce suit le rempart et les engins (27/12)
	var rapports := []
	for cas in [[false, []], [true, []], [true, ["fer"]], [true, ["fer", "catapulte"]]]:
		var avant := {}
		v["mur"] = cas[0]
		for id in cas[1]:
			avant[id] = tech.etats[id]["etat"]
			tech.etats[id]["etat"] = "maitrisee"
		rapports.append(d.rapport(v, "piller", 20))
		for id in avant:
			tech.etats[id]["etat"] = avant[id]
	v["mur"] = false
	verifier(rapports[1] < rapports[2] and rapports[2] < rapports[3] and rapports[3] < rapports[0], "bélier et catapulte relèvent les chances devant un rempart %s" % str(rapports))
	var vus := 0
	v["temperament"] = "guerrier"
	for k in 40:
		v.erase("vu")
		g.observer({"k": k}, v)
		vus += 1 if g.connu(v) else 0
	verifier(vus >= 22 and vus < 40, "les éclaireurs sont parfois pris (%d sur 40)" % vus)
	v.erase("vu")
	v["temperament"] = "marchand"
	v["relation"] = -20.0
	verifier(d.actions(v).any(func(a): return a["id"] == "eclaireurs") and d.agir(cle, "eclaireurs"), "on les envoie")
	for i in 300:
		d.compter(PAS)
	v["vu"] = d.jour()
	verifier(g.estime(v) == [20, 20] and not d.actions(v).any(func(a): return a["id"] == "eclaireurs"), "on sait alors combien ils sont")

	# --- les marches et les vivres
	verifier(g.duree(100.0, "nuit", 1) > 150.0 and g.duree(100.0, "forcee", 1) < 70.0 and g.duree(100.0, "jour", 4) > g.duree(100.0, "jour", 1), "la nuit ralentit, la marche forcée abrège, les vivres pèsent")
	var surpris := 0
	var pieges := 0
	for k in 100:
		var x := {"id": "piller", "k": k, "v": cle, "d": 30.0, "n": 0, "par": "route"}
		g.partir(x, {"allure": "nuit"})
		surpris += 1 if x["surpris"] else 0
		v.erase("vu")
		x = {"id": "piller", "k": k, "v": cle, "d": 30.0, "n": 0, "par": "route"}
		g.partir(x, {})
		pieges += 1 if x["piege"] else 0
		verifier(not x["surpris"], "en plein jour, pas de surprise") if x["surpris"] else null
		v["vu"] = d.jour()
	verifier(surpris > 45 and surpris < 85, "de nuit, on les surprend souvent (%d sur 100)" % surpris)
	verifier(pieges > 15 and pieges < 45, "sans éclaireurs, on tombe dans des pièges (%d sur 100)" % pieges)

	# --- le siège
	etat.cite["vivres"] = 1400.0
	var x := _jusqu_au_rempart(d, cle, 20, {"jours": 2})
	verifier(x.has("siege") and absf(float(etat.cite["vivres"]) - 1360.0) < 25.0 and float(x["sac"]) < 40.0, "deux jours de vivres partent avec eux, l'armée s'arrête devant le rempart")
	verifier(d.batailles().is_empty() and not g.siege().is_empty(), "elle attend un ordre")
	hud._ouvrir("voisins", {"v": cle, "page": "siege"})
	await images(5)
	verifier(hud._panneau.find_child("Ordre_assaut", true, false) != null and hud._panneau.size.y <= hud._taille_ecran().y, "la fenêtre du siège tient à l'écran %s" % str(hud._panneau.size))
	x["siege"]["sortie"] = -1.0
	hud._panneau.find_child("Ordre_siege", true, false).pressed.emit()
	verifier(x["siege"]["ordre"] == "siege", "on assiège")
	var avant: float = g.reddition(x)
	for i in 100:
		if not x.has("fait"):
			d.compter(PAS)
	verifier(x.has("fait") or float(x["siege"]["faim"]) > 0.2 and float(x["siege"]["mur"]) < 0.95 and g.reddition(x) > avant, "la faim et la sape font leur œuvre")
	x = JSON.parse_string(JSON.stringify(x))                     # une partie rouverte en plein siège
	e["envois"] = [x]
	for i in 400:
		if not x.has("fait"):
			d.compter(PAS)
	verifier(x.has("fait") and x.has("pris") and int(x["n"]) == 20, "affamés, ils se rendent sans qu'on perde un homme")
	_finir(d)
	verifier(d.campagne().is_empty() and d.au_camp() >= 24, "tous rentrent (%d)" % d.au_camp())

	# --- renoncer, sommer, donner l'assaut
	x = _jusqu_au_rempart(d, cle, 20)
	verifier(d.diriger("siege", "", "sommer") and (x.has("fait") or g.refus("sommer") != ""), "on ne les somme pas deux fois de suite")
	if not x.has("fait"):
		verifier(d.diriger("siege", "", "lever") and x.has("fait") and not x.has("pris"), "lever le camp")
	_finir(d)
	x = _jusqu_au_rempart(d, cle, 20)
	x["siege"]["faim"] = 1.0
	x["siege"]["mur"] = 0.5
	verifier(d.diriger("siege", "", "assaut"), "l'assaut")
	d.compter(PAS)
	var b: Dictionary = x["bat"]
	verifier(is_equal_approx(b["rempart"], 0.5 * g.tient_encore()) and b["camps"][1]["corps"].all(func(c): return float(c["moral"]) < 45.0), "un siège les a affaiblis")
	_finir(d)
	x = _jusqu_au_rempart(d, cle, 20)
	for i in 62:
		d.compter(PAS)
	verifier(x.has("bat"), "sans ordre, elle donne l'assaut d'elle-même")
	_finir(d)
	x = _jusqu_au_rempart(d, cle, 20)
	x["siege"].merge({"sortie": 0.05}, true)
	d.diriger("siege", "", "siege")
	for i in 40:
		if not x.has("bat"):
			d.compter(PAS)
	verifier(x.has("bat") and int(x["bat"]["mur"]) == -1, "une sortie : on se bat hors de leurs murs")
	_finir(d)

	# --- la faim de nos soldats
	x = _jusqu_au_rempart(d, cle, 20)
	x["sac"] = 0.0
	x["siege"]["sortie"] = -1.0
	d.diriger("siege", "", "siege")
	var moral: float = d.armee.moral()
	for i in 60:
		if not x.has("fait"):
			d.compter(PAS)
	verifier(d.armee.moral() < moral - 3.0, "le sac vide, le moral tombe")

	# --- la paix
	v.merge({"perdus": 0.0, "temperament": "prudent"}, true)
	if not x.has("fait"):
		d.diriger("siege", "", "lever")
	_finir(d)
	v["guerre"] = true
	var facile: float = g.accord(v, cle, "offrir")
	var dur: float = g.accord(v, cle, "soumission")
	v["perdus"] = 10.0
	verifier(facile > 0.7 and dur < 0.35 and g.accord(v, cle, "soumission") > dur + 0.2, "plus on demande, moins ils acceptent ; battus, ils cèdent davantage (%.2f, %.2f)" % [facile, dur])
	hud._ouvrir("voisins", {"v": cle, "page": "paix"})
	await images(5)
	verifier(hud._panneau.find_child("Terme_soumission", true, false) != null and hud._panneau.size.y <= hud._taille_ecran().y, "la fenêtre de la paix tient à l'écran %s" % str(hud._panneau.size))
	etat.cite["vivres"] = 0.0
	verifier(not d.agir(cle, "paix", 0, {"terme": "offrir"}), "on n'offre pas ce qu'on n'a pas")
	etat.cite["vivres"] = 1400.0
	var vus_termes := {}
	for id in ["treve", "blanche", "offrir", "reparations", "soumission"]:
		for k in 400:
			v.merge({"guerre": true, "vassal": false, "treve": 0.0, "perdus": float(v["guerriers_max"]) - 1.0}, true)
			var vivres := float(etat.cite["vivres"])
			g.negocier({"v": cle, "k": k, "terme": id, "offre": 0}, v)
			if id == "treve" and float(v["treve"]) > d.jour() and v["guerre"] or id != "treve" and not v["guerre"]:
				vus_termes[id] = [v["vassal"], float(etat.cite["vivres"]) - vivres]
				break
	verifier(vus_termes.size() == 5 and vus_termes["soumission"][0] and vus_termes["reparations"][1] >= 0.0 and not vus_termes["blanche"][0], "les cinq conditions s'obtiennent : %s" % str(vus_termes))
	v.merge({"guerre": true, "vassal": false, "treve": 0.0, "perdus": 8.0}, true)
	d._prendre_l_initiative(d.initiative("paix"), cle)
	verifier(d.demande()["id"] == "paix" and d.agir(cle, "oui") and not v["guerre"], "las de la guerre, ils demandent la paix")
	x = _jusqu_au_rempart(d, cle, 20)
	d._faire_la_paix(v)
	verifier(x.has("fait"), "la paix faite, l'armée rentre")
	_finir(d)

	# --- la fenêtre du départ, PC et téléphone
	v.merge({"guerre": false, "vassal": false, "treve": 0.0}, true)
	v.erase("vu")
	for taille in [Vector2i(1920, 1080), Vector2i(1600, 720)]:
		root.size = taille
		hud._ouvrir("voisins", {"v": cle, "campagne": "soumettre", "allure": "nuit", "jours": 4, "n": 12})
		await images(6)
		verifier(hud._panneau.size.y <= hud._taille_ecran().y and hud._panneau.size.x <= hud._taille_ecran().x, "le départ tient à l'écran %s dans %s" % [str(hud._panneau.size), str(hud._taille_ecran())])
	hud._panneau.find_child("Partir", true, false).pressed.emit()
	x = d.campagne()
	verifier(x.get("n", 0) == 12 and x["allure"] == "nuit" and float(x["sac"]) == 48.0, "on part comme on l'a choisi")
