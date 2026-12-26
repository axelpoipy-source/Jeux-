extends SceneTree
## Espions et contre-espions (data/espionnage.json, demande d'Axel du 25/12).
## Usage : godot --headless --path . -s tests/test_espions.gd

const PAS := 1.0 / 360.0
const Aide := preload("res://tests/aide_cite.gd")

var C: GDScript
var _partie: Node
var _ok := true
var _cle := ""


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_espions_test.json"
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
	C = load("res://scripts/espions.gd")
	await images(5)
	var etat := root.get_node("Etat")
	var tech := root.get_node("Technologies")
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
	await _les_notres(etat, cite)
	await _les_leurs(etat, cite)
	print("RÉUSSI" if _ok else "ÉCHEC")
	quit(0 if _ok else 1)


func passer(d: Node, jours: float, fin := Callable()) -> void:
	for i in ceili(jours / PAS):
		d.compter(PAS)
		if fin.is_valid() and fin.call():
			return


func _voisin(d: Node) -> String:
	for i in 400:
		d.etat()["messager"] = 0.0
		d.compter(PAS)
		for x in d.voisins():
			if load("res://tests/aide_caravanes.gd").ouvrir_la_route(_partie, x) >= 0:
				d.etat()["messager"] = 1.0e6
				d.armee.accorder()
				return x
	return ""


## Son journal : des bâtiments peu à peu, des hommes comptés (Axel, 26/12).
func _journal(d: Node, e: RefCounted, cle: String) -> void:
	var v: Dictionary = d.voisin(cle)
	v["espion"]["double"] = true
	var plan: Array = _partie.monde.vivant.plan(cle)
	var un: int = v["trouves"].size()
	verifier(un > 0 and un <= 3 and plan.size() > un, "il arrive et note %d bâtiments sur %d" % [un, plan.size()])
	verifier(e.journal(cle).any(func(l): return l.has("n") and int(l["n"]) == d.guerriers(v)), "et compte leurs guerriers")
	verifier(e.places_connues(cle).size() == un, "on sait où ils sont")
	for i in 3:
		e._noter(cle)
	verifier(v["trouves"].size() > un or un == plan.size(), "puis il en trouve d'autres (%d)" % v["trouves"].size())
	v["espion"]["double"] = false
	var hud: Node = _partie.hud
	for arg in [{"page": "journal"}, {"v": cle, "page": "journal"}]:
		hud._ouvrir("voisins", arg)
		await images(4)
		var liste: Node = hud._panneau.find_child("Journal", true, false)
		verifier(liste != null and liste.get_child(0).get_child_count() == e.journal().size(), "le journal se lit (%d notes)" % e.journal().size())
	hud.fermer_panneau()


func _les_notres(etat: Node, cite: Node) -> void:
	var d: Node = cite.diplomatie
	var e: RefCounted = d.guerre.espions
	d.etat()["initiative"] = 1.0e6
	d.etat()["soldats"] = 24.0
	var cle := _voisin(d)
	_partie.monde.vivant.maitrises["palissade"] = 0.0
	d._rafraichir(cle)
	_cle = cle
	var v: Dictionary = d.voisin(cle)
	d.etat()["prochain_intrus"] = 1.0e6
	v.merge({"temperament": "marchand", "guerre": true, "relation": -60.0, "mur": true}, true)
	for m in ["bois", "argile"]:
		etat.cite["stock"][m] = 100.0
	verifier(not d.guerre.connu(v), "on ne sait pas combien ils sont")
	verifier(d.agir(cle, "espion"), "l'espion part : " + d.refus(cle, "espion"))
	passer(d, 2.0, func(): return v.has("espion"))
	verifier(v.has("espion"), "il s'installe")
	verifier(d.etat()["envois"].is_empty(), "personne ne rentre : il reste là-bas")
	verifier(d.guerre.connu(v) and d.guerre.estime(v)[0] == d.guerriers(v), "on sait leur vrai nombre")
	verifier(d.refus(cle, "espion") != "", "un seul espion chez chacun")
	await _journal(d, e, cle)
	# il prévient plus tôt
	var perils: Node = cite.perils
	v.merge({"guerriers_max": 60, "perdus": 0.0, "treve": 0.0}, true)
	verifier(perils.possible("attaque"), "ils peuvent nous attaquer")
	perils.commencer("attaque")
	verifier(float(perils.actif()["t"]) < -20.0, "prévenus plus tôt (%d s)" % int(perils.actif()["t"]))
	perils._finir("")
	v["renseigne"] = false
	# le grenier et la porte : essayés jusqu'à ce que ça prenne
	for id in ["grenier", "porte"]:
		var bien := func(): return d.guerre.affame(v) > 0.2 if id == "grenier" else e.porte_livree(v)
		var pris := 0
		for k in 12:
			if not v.has("espion"):
				pris += 1
				e.installer(cle)
			verifier(d.agir(cle, "espion:" + id), "on lui demande : " + id)
			verifier(e.refus(v, id) != "", "une tâche à la fois")
			passer(d, 0.6, func(): return not v.has("espion") or v["espion"]["geste"] == "")
			if bien.call():
				break
		verifier(bien.call(), "%s : c'est fait (pris %d fois)" % [id, pris])
	verifier(d.guerre.affame(v) > 0.1, "ils ont faim (%.2f)" % d.guerre.affame(v))
	d.compter(PAS)
	verifier(d.agir(cle, "piller", 20, {"jours": 1}), "l'armée part")
	passer(d, 1.0, func(): return d.campagne().has("siege"))
	verifier(d.campagne()["siege"]["trahi"], "la porte leur est ouverte")
	verifier(d.guerre.theatre.rejoindre() and d.campagne()["scene"]["ouvert"], "sur la carte aussi")
	d.guerre.theatre.endormir()
	d.etat()["envois"].clear()
	if not v.has("espion"):
		e.installer(cle)
	await fenetres([{"v": cle}, {"v": cle, "page": "espion"}, {"page": "guet"}, null])
	verifier(d.agir(cle, "espion:rappel") and not v.has("espion"), "il rentre")
	# on finit par le prendre s'il reste trop longtemps
	v["temperament"] = "guerrier"
	e.installer(cle)
	passer(d, 60.0, func(): return not v.has("espion"))
	verifier(not v.has("espion"), "resté trop longtemps, il est pris")
	verifier(d.actions(v).any(func(a): return a["id"] == "espion"), "on peut en renvoyer un")


func _les_leurs(etat: Node, cite: Node) -> void:
	var d: Node = cite.diplomatie
	var e: RefCounted = d.guerre.espions
	var cle := _cle
	var v: Dictionary = d.voisin(cle)
	for autre in d.voisins().values():
		autre.merge({"guerre": false, "relation": 50.0}, true)
	v.merge({"guerre": true, "relation": -60.0}, true)
	d.etat()["envois"].clear()
	etat.cite["vivres"] = 1000.0
	var venir := func():
		d.etat()["intrus"] = {}
		d.etat()["prochain_intrus"] = 0.0
		d.compter(PAS)
	venir.call()
	verifier(not e.intrus().is_empty() and is_instance_valid(e.figure), "un inconnu en ville")
	passer(d, 0.2)
	verifier(e.intrus()["dit"], "on en parle")
	await images(30)
	verifier(e.figure._signe.visible and not e.figure.enfant, "un signe au-dessus de lui")
	verifier(not e.toucher(e.figure.position + Vector2(90, 0)), "toucher à côté ne fait rien")
	verifier(cite.perils.toucher(e.figure.position + Vector2(0, -14)), "le toucher l'arrête")
	verifier(e.prisonnier().get("v", "") == cle and e.intrus().is_empty(), "il est pris")
	await fenetres([{"v": cle, "page": "prisonnier"}])
	var avant := float(v["relation"])
	verifier(d.agir(cle, "espion:renvoyer") and float(v["relation"]) > avant, "renvoyé, l'entente remonte")
	d.etat()["prisonnier"] = {"v": cle, "k": 3, "fin": d.jour() + 1.0}
	etat.cite["vivres"] = 100.0
	verifier(d.agir(cle, "espion:rancon") and float(etat.cite["vivres"]) > 100.0, "une rançon (%d)" % e.rancon(v))
	v.erase("espion")
	var double := false
	for k in 20:
		d.etat()["prisonnier"] = {"v": cle, "k": 100 + k, "fin": d.jour() + 1.0}
		d.agir(cle, "espion:retourner")
		if v.has("espion"):
			double = v["espion"]["double"]
			break
	verifier(double and v["leurre"], "un agent double")
	verifier(e.risque(v) < 0.1, "il risque moins")
	d.etat()["prisonnier"] = {"v": cle, "k": 5, "fin": d.jour() + 0.1}
	passer(d, 0.2)
	verifier(e.prisonnier().is_empty(), "sans décision, il s'enfuit")
	# sans rien faire : il agit, sans jamais ruiner la cité
	etat.cite["vivres"] = 1000.0
	venir.call()
	passer(d, 2.0, func(): return e.intrus().is_empty())
	verifier(e.intrus().is_empty() and e.prisonnier().is_empty() and float(etat.cite["vivres"]) > 850.0, "laissé libre, il vole ou renseigne (%d vivres)" % int(etat.cite["vivres"]))
	# le guet
	verifier(d.agir("", "guet", 9) and e.guet() == 5, "cinq veilleurs au plus")
	var trouves := 0
	for k in 10:
		venir.call()
		passer(d, 2.0, func(): return e.intrus().is_empty())
		trouves += 1 if not e.prisonnier().is_empty() else 0
		d.etat()["prisonnier"] = {}
	verifier(trouves >= 4, "le guet en prend %d sur 10" % trouves)
	d.agir("", "guet", 0)
	# rien de tel en créatif, ni chez des amis
	v.merge({"guerre": false, "relation": 80.0}, true)
	for autre in d.voisins().values():
		autre.merge({"guerre": false, "relation": 50.0}, true)
	venir.call()
	verifier(e.intrus().is_empty(), "des amis n'espionnent pas")
	v["guerre"] = true
	etat.creatif = true
	venir.call()
	verifier(e.intrus().is_empty(), "rien en créatif")
	etat.creatif = false


func fenetres(liste: Array) -> void:
	var hud: Node = _partie.hud
	for arg in liste:
		hud._ouvrir("voisins", arg)
		await images(3)
		var p: Control = hud._panneau
		verifier(p != null and p.size.y <= hud._taille_ecran().y + 1.0 and p.size.x <= hud._taille_ecran().x + 1.0, "la fenêtre %s tient à l'écran" % str(arg))
		hud.fermer_panneau()
		await images(2)
