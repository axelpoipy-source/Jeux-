extends SceneTree
## Les sons de la crue, de l'incendie et des combats partent au bon moment (demande d'Axel du 24/12 : « cohérents
## avec ce qui se passe à l'écran »). Les moments joués sont ceux d'outils/sons_cc0/plan_dangers.json, avec un son
## du jeu à la place de ceux qu'Axel n'a pas encore choisis : on vérifie l'instant, pas l'enregistrement.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_sons_dangers.gd

const PAS := 1.0 / 360.0              # une seconde de jeu
const Aide := preload("res://tests/aide_cite.gd")

var _partie: Node
var _ok := true
var _s: Node
var _perils: Node
var _vus: Dictionary = {}             # moment -> phase du danger quand il a sonné la première fois
var _boucles: Dictionary = {}         # boucle -> niveau le plus fort


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_sons_dangers_test.json"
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


## n secondes de jeu, le danger et l'image du même pas ; vite : secondes du danger par seconde d'image.
func jouer(n: float, vite := 1.0) -> void:
	for i in int(n * 60.0 / vite):
		if _perils.actif().is_empty():
			return
		_perils.compter(PAS / 60.0 * vite)
		await process_frame
		noter()


func noter() -> void:
	var a: Dictionary = _perils.actif()
	for m in _s._moments:
		if not _vus.has(m):
			_vus[m] = [_perils.cite.diplomatie.phase(a) if a.has("dx") else str(a.get("id", "")), float(a.get("t", 0.0))]
	for b in _s._mesures:
		_boucles[b] = maxf(float(_boucles.get(b, 0.0)), float(_s._mesures[b]))


func recommencer() -> void:
	_vus.clear()
	_boucles.clear()
	_s._moments.clear()


func quand(m: String) -> String:
	return str(_vus.get(m, ["jamais"])[0])


func aller(p: Vector2) -> void:
	_partie.deplacer_regard(p - _partie.monde.regard, true)


func _jouer() -> void:
	var etat := root.get_node("Etat")
	var tech := root.get_node("Technologies")
	_s = root.get_node("Sons")
	var jeu: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://outils/sons_cc0/plan_dangers.json"))["jeu"]
	_s.donnees["moments"] = jeu["moments"].duplicate(true)
	for m in _s.donnees["moments"].values():
		m["sons"] = ["valider"]
		m.erase("par_outil")
	_s.donnees["sons"]["valider"]["portee_px"] = 2000
	for a in jeu["ambiances"]:                 # leur niveau suffit
		if not _s.donnees["ambiances"].any(func(x): return x["id"] == a["id"]):
			_s.donnees["ambiances"].append(a)
	await images(3)
	await _partie.nouvelle_partie(7)
	await images(5)
	var h: Node2D = _partie.humain
	_partie.monde.placer_objet("feu_tribu", (h.position + Vector2(40, 0)).round())
	_partie.monde.placer_objet("puits", (h.position + Vector2(70, 60)).round())
	etat.gestion_tribu = true
	etat.temps_jeu = 360.0 * 60.0 + 100.0
	etat.etat_tribu = 100.0
	for id in ["agriculture", "poterie", "maison_torchis", "hutte_herbes", "grenier", "puits", "bronze", "lance_bronze", "ecriture", "commerce_etain", "armee", "traites"]:
		tech.etats[id]["etat"] = "maitrisee"
	var cite: Node = _partie.monde.cite
	await images(3)
	cite._attente = 2.0
	await images(20)
	cite.set_process(false)
	for d in ["champs", "maisons", "maisons", "champs", "maisons"]:
		Aide.tracer(cite, d, Aide.site(cite, d, Vector2(330, 190), [100, 900]))
	for l in cite.lots():
		if not cite.bati(l):
			l["r"] = cite._mieux(l)
			cite._indexer(l)
			cite._dessiner(l)
	cite._apres_changement()
	etat.cite["population"] = 240.0
	etat.cite["vivres"] = 1500.0
	for id in etat.cite["stock"]:
		etat.cite["stock"][id] = 120.0
	cite._memo.clear()
	_perils = cite.perils
	for i in 300:
		_perils._mesurer_des_lots()
	_partie.hud.basculer("camp")
	for i in 40:
		cite._suivre_passants()
	await images(30)
	noter()
	verifier(_vus.is_empty(), "rien de tout cela ne s'entend quand la cité est tranquille %s" % str(_vus))
	if not "crue" in OS.get_cmdline_user_args():   # « -- crue » : la crue seule, pour aller vite
		await _guerre(cite, tech)
		await _incendie(etat)
	await _crue(cite)
	etat.effacer_sauvegarde()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)


func _guerre(cite: Node, tech: Node) -> void:
	var d: Node = cite.diplomatie
	_partie.monde.vivant._eveiller(0.0)
	for id in tech.etats:
		if tech.etats[id]["etat"] == "maitrisee":
			_partie.monde.vivant.maitrises[id] = 0.0
	_partie.monde.vivant.invalider()
	for i in 3:
		d.etat()["messager"] = 0.0
		for j in 60:
			d.compter(PAS)
	d.etat()["initiative"] = 1.0e6
	d.etat()["messager"] = 1.0e6
	d.etat()["demande"] = {}
	var rival: String = d.voisins().keys()[0]
	d.voisin(rival).merge({"relation": -62.0, "guerre": true, "treve": 0.0, "perdus": 0.0}, true)
	d.etat()["soldats"] = 24.0
	load("res://tests/aide_caravanes.gd").ouvrir_la_route(_partie, rival)
	recommencer()
	verifier(_perils.possible("attaque"), "l'attaque est possible")
	_perils.commencer("attaque")
	aller(_perils.lieu())
	_perils.ordonner("milice")
	await jouer(1.5)
	verifier(quand("attaque_annoncee") == "arrive", "le cor sonne à l'annonce (%s)" % quand("attaque_annoncee"))
	var annonce := float(_perils.decl("attaque")["annonce_s"])
	while float(_perils.actif()["t"]) < annonce - 14.0:
		_perils.compter(PAS)
		await process_frame
	await jouer(12.0)
	verifier(not _vus.has("charge") and not _vus.has("coup_pare"), "pas de coup ni de cri avant le combat")
	verifier(float(_boucles.get("marche_troupe", 0.0)) > 0.0, "la troupe s'entend marcher (%.2f)" % float(_boucles.get("marche_troupe", 0.0)))
	for i in 200:                              # jusqu'au bout, à allure réelle : les coups suivent l'horloge des duels
		if _perils.actif().is_empty():
			break
		await jouer(1.0)
	for m in ["charge", "elan", "coup_pare", "coup_porte", "coup_vide", "guerrier_tombe"]:
		verifier(quand(m) == "combat", "« %s » s'entend pendant le combat (%s)" % [m, quand(m)])
	verifier(quand("fuite") == "fuite", "la fuite s'entend quand ils fuient (%s)" % quand("fuite"))
	verifier(quand("victoire") == "fuite", "puis le cri de victoire (%s)" % quand("victoire"))
	verifier(float(_boucles.get("bataille_loin", 0.0)) > 0.5, "la rumeur du combat")


func _incendie(etat: Node) -> void:
	etat.reserve["seau"] = 16
	recommencer()
	_perils.commencer("incendie")
	noter()
	aller(_perils.lieu())
	_perils.ordonner("chaine")
	for f in _perils.actif()["feux"]:
		f["b"] = 0.2
	await jouer(25.0)
	for m in ["seau_remplir", "seau_jeter", "feu_siffle"]:
		verifier(quand(m) == "incendie", "« %s » s'entend (%s)" % [m, quand(m)])
	verifier(_vus.has("seau_jeter") and _vus.has("feu_siffle") and float(_vus["feu_siffle"][1]) > float(_vus["seau_jeter"][1]), "le feu siffle après le jet d'eau")
	if not _perils.actif().is_empty() and not _perils.actif()["feux"].is_empty():
		_perils._abattre()
		verifier(_s._moments.has("maison_brisee"), "une maison abattue s'entend")
	_perils.etat()["actif"] = {}


func _crue(cite: Node) -> void:
	recommencer()
	if not _perils.possible("crue"):
		verifier(false, "une crue est possible dans ce monde")
		return
	_perils.commencer("crue")
	var a: Dictionary = _perils.actif()
	var c: Dictionary = _perils.decl("crue")
	aller(_perils._lot(int(a["menaces"][0]))["p"] if _perils._lot(int(a["menaces"][0])).has("p") else cite._pos(_perils._lot(int(a["menaces"][0]))))
	await jouer(20.0)
	verifier(float(_boucles.get("crue_gronde", 0.0)) > 0.1, "la rivière gronde dès l'annonce (%.2f)" % float(_boucles.get("crue_gronde", 0.0)))
	verifier(not _vus.has("crue_deborde"), "l'eau n'a pas encore débordé")
	var avant := float(_boucles.get("crue_gronde", 0.0))
	await jouer(float(c["annonce_s"]) - 18.0, 2.0)
	await jouer(8.0)
	verifier(quand("crue_deborde") == "crue" and float(_vus["crue_deborde"][1]) >= float(c["annonce_s"]), "l'eau sort du lit et s'entend")
	for i in 60:                               # puis on va voir la première maison que l'eau prend
		await jouer(2.0, 2.0)
		var murs: Array = _perils.crue._murs_noyes()
		if not murs.is_empty():
			aller(murs[0])
			await jouer(8.0)
			break
	verifier(float(_boucles.get("crue_gronde", 0.0)) > avant, "elle gronde plus fort en montant (%.2f)" % float(_boucles.get("crue_gronde", 0.0)))
	verifier(float(_boucles.get("remous_mur", 0.0)) > 0.0, "l'eau clapote contre les murs (%.2f)" % float(_boucles.get("remous_mur", 0.0)))
	verifier(_vus.has("bois_craque"), "le bois craque")
	print("  débris : ", _vus.get("debris", "aucun contre un mur"), "  boucles : ", _boucles)
	verifier(float(_boucles.get("pluie_forte", 0.0)) > 0.0 and quand("foudre") == "crue", "l'averse d'orage et la foudre (%s)" % str(_vus.get("foudre")))
