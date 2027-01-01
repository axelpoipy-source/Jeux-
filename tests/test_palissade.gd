extends SceneTree
## La palissade (demande d'Axel du 24/12 : « faut que ça se raccorde, faut qu'on puisse faire le tour,
## faut qu'il y ait une porte, faut que ça serve à quelque chose ») : raccords, tour, porte, bêtes
## arrêtées, villageois qui passent par la porte, maraude, anciennes parties.
## Usage : godot --headless --path . -s tests/test_palissade.gd


## De l'eau profonde ronge le coin sud-est d'un grand tour.
const COIN_NOYE := """extends \"res://scripts/enceinte.gd\"
func posable(k: Vector2i, _partout := false, _f := \"\") -> Dictionary:
	return {\"ok\": k.x < 0 or k.y < 0 or maxi(k.x, k.y) < 11}
"""


var _echecs := 0
var _partie: Node
var _n := 0
var _temps := 0.0


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_palissade.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(ok: bool, texte: String) -> void:
	print(("ok " if ok else "ÉCHEC ") + texte)
	if not ok:
		_echecs += 1


func _process(d: float) -> bool:
	_n += 1
	_temps += d
	if _n == 3:
		_partie.nouvelle_partie(12)
	if _n == 10:
		_essais()
	return false


## Attend s secondes de jeu, ou que cond soit vraie.
func _attendre(s: float, cond := Callable()) -> void:
	var fin := _temps + s
	while _temps < fin and not (cond.is_valid() and cond.call()):
		await process_frame


func _vider(p: Vector2, r: float) -> void:
	for o in _partie.monde.autour(p, r):
		if o.def["id"] != "feu_tribu":
			_partie.monde.retirer_objet(o)


func _bete(id: String, p: Vector2) -> Node:
	var o: Node = _partie.monde._creer(id, "", p)
	_partie.monde.morceaux[_partie.monde.morceau_de(p)]["noeuds"].append(o)
	_partie.monde.morceaux[_partie.monde.morceau_de(p)]["mobiles"].append(o)
	return o


## Le mur longe l'eau, il ne coupe pas à travers la ville (Arune, 27/12 : la moitié des maisons restait dehors).
func _longe_l_eau() -> void:
	var script := GDScript.new()
	script.source_code = COIN_NOYE
	script.reload()
	var en: Node = script.new()
	var tour := []
	for i in 24:
		tour.append(Vector2i(i - 12, -12))
	for i in 24:
		tour.append(Vector2i(12, i - 12))
	for i in 24:
		tour.append(Vector2i(12 - i, 12))
	for i in 24:
		tour.append(Vector2i(-12, 12 - i))
	verifier(en.contourner(tour).any(func(k): return k.x + k.y >= 16), "le mur longe l'eau profonde au lieu de couper la ville")
	en.free()


func _essais() -> void:
	_longe_l_eau()
	var etat = root.get_node("Etat")
	var techno = root.get_node("Technologies")
	var donnees = root.get_node("Donnees")
	var carte: Node = _partie.monde
	var camp: Node = _partie.camp
	var en: Node = carte.enceinte
	var E = load("res://scripts/enceinte.gd")
	for tch in donnees.technologies:
		if tch["id"] in ["torchis", "maison_torchis", "palissade"]:
			techno.maitriser(tch["id"])
	# un coin de terre plate et sèche
	var ici: Vector2 = E.centre_de(E.case_de(_partie.humain.position))
	_vider(ici, 400.0)
	var feu: Node = carte.placer_objet("feu_tribu", ici)
	_partie.humain.position = ici + Vector2(0, 24)
	await process_frame

	_partie.hud.fermer_panneau()      # la fiche du savoir arrête le temps
	paused = false
	# --- raccords
	var existe := func(l: Array) -> Callable: return func(k): return k in l
	var c0 := Vector2i.ZERO + Vector2i(1000, 1000)
	verifier(en.liens(c0, existe.call([c0 + Vector2i(1, 0), c0 + Vector2i(-1, 0)])).size() == 2, "un bout droit se raccorde des deux côtés")
	verifier(en.liens(c0, existe.call([c0 + Vector2i(1, 0), c0 + Vector2i(1, 1)])) == [Vector2i(1, 0)], "pas de biais quand l'angle est déjà fait")
	verifier(en.liens(c0, existe.call([c0 + Vector2i(1, 1), c0 + Vector2i(-1, -1)])).size() == 2, "une diagonale se raccorde")

	# --- le tour proposé
	var tour: Array = en.tour([Rect2(ici.x - 50, ici.y - 90, 100, 60)], ici)
	var ens := {}
	for k in tour:
		ens[k] = true
	var a_lui := func(k): return ens.has(k)
	var bouts := tour.filter(func(k): return en.liens(k, a_lui).size() < 2)
	verifier(tour.size() >= 20 and bouts.is_empty(), "le tour (%d sections) n'a aucun bout libre %s" % [tour.size(), str(bouts)])
	var portes: Array = en.portes_pour(tour, a_lui)
	verifier(portes.size() == 1 and E.droite(portes[0], a_lui) != "", "le tour a une porte, sur un bout droit")

	var gues := 0
	for x in range(-60, 60):
		for y in range(-60, 60):
			var kg: Vector2i = E.case_de(ici) + Vector2i(x, y)
			if carte.eau_a(E.centre_de(kg)) != 0:
				gues += 1
				if en.posable(kg, true)["ok"]:
					verifier(false, "une section dans l'eau en %s" % kg)
	verifier(gues > 0, "rien ne se plante dans l'eau (%d cases d'eau essayées)" % gues)

	# --- bâtir : une section demande un bois et un geste
	etat.ajouter({"bois": 20})
	var r: Dictionary = camp.recette("batir_palissade")
	var o1: Node = camp.poser_chantier(r, E.centre_de(tour[0]))
	en.a_jour()
	verifier(en.plans.has(tour[0]) and not en.murs.has(tour[0]), "un plan ne barre pas la route")
	verifier(camp.avancer(o1), "un geste plante une section")
	en.a_jour()
	verifier(en.murs.has(tour[0]) and not en.fermee, "la section est plantée, l'enceinte n'est pas encore fermée")
	for k in tour:
		if k != tour[0]:
			carte.placer_objet("porte_pieux" if k in portes else "pieux", E.centre_de(k))
	await _attendre(2.5)
	verifier(en.fermee and en.protege(ici) and carte.est_protege(ici), "le tour fini, le feu est à l'abri")
	camp._maj_effets()
	verifier(int(etat.camp_effets["bonus_etat_jour"]) >= 3, "la tribu se porte mieux derrière une enceinte fermée")
	verifier(en.enclos_de(ici)["ferme"] and not en.enclos_de(ici + Vector2(900, 0))["ferme"], "enclos_de dit où l'on est enfermé")

	# --- les marchands attendent devant la porte (Axel, 24/12)
	var fin: Array = en.devant_les_portes(ici)
	verifier(fin.size() == 1 and not en.protege(fin[0]["devant"]) and fin[0]["porte"] == E.centre_de(portes[0]), "devant la porte, c'est dehors")
	var place: Vector2 = camp._devant_la_porte(ici)
	verifier(not is_nan(place.x) and not en.protege(place) and place.distance_to(fin[0]["porte"]) < 100.0 and carte.libre(place, 14.0), "la caravane de passage a sa place devant la porte (%s)" % [place - ici])
	var mv: Node = carte.vivant
	for sens in 8:
		var loin: Vector2 = ici + Vector2.from_angle(TAU * sens / 8.0) * 500.0
		var droit := PackedVector2Array()
		for i in 61:
			droit.append(loin.lerp(ici, i / 60.0 * 0.82))
		var pts: Array = mv._jusqu_a_la_porte("essai%d" % sens, [droit, []])
		var dans := false
		var saut := 0.0
		for i in pts[0].size():
			dans = dans or en.protege(pts[0][i]) or en.murs.has(E.case_de(pts[0][i]))
			if i > 0:
				saut = maxf(saut, pts[0][i].distance_to(pts[0][i - 1]))
		verifier(not dans and saut < 14.0 and pts[0][-1].distance_to(fin[0]["devant"]) < 1.0, "route n°%d : elle contourne les pieux et finit devant la porte (pas le plus long : %.1f)" % [sens, saut])
		if sens == 6:
			var trajet: Array = mv._trajet({"cle": "essai6", "points": pts})
			verifier(trajet[2] and not trajet[1], "le convoi attend du côté du camp")
			var l := 0.0
			for i in trajet[0].size() - 1:
				l += trajet[0][i].distance_to(trajet[0][i + 1])
			mv._creer_convoi("essai6#0", trajet[0], l, maxf(0.0, l - 60.0), 1.0, donnees.monde_vivant["routes"]["marchands"])
			var grp: Array = mv._convois["essai6#0"]
			mv._changer_de_route(grp, trajet[0], l, trajet)
			mv.set_process(false)
			_partie.humain.position = ici + Vector2(0, 24)
			var entre_t := [false]
			await _attendre(30.0, func():
				entre_t[0] = entre_t[0] or grp.any(func(o): return en.protege(o.position))
				return float(grp[0].convoi["pause"]) > 0.0)
			verifier(float(grp[0].convoi["pause"]) > 40.0 and not entre_t[0] and grp[0].position.distance_to(fin[0]["porte"]) < 80.0, "le marchand s'arrête devant la porte et y attend (%.0f s)" % float(grp[0].convoi["pause"]))
			for o in grp:
				mv.noeuds.erase(o)
				o.queue_free()
			mv._convois.erase("essai6#0")
			mv.set_process(true)

	# --- traverser
	var porte: Vector2 = E.centre_de(portes[0])
	var mur: Vector2 = E.centre_de(tour.filter(func(k): return k.y == portes[0].y and absi(k.x - portes[0].x) > 1)[0])
	verifier(not carte.libre(mur, 4.0, _partie.humain) and carte.libre(porte, 4.0, _partie.humain), "on ne traverse pas le mur, on passe la porte")
	var loup := _bete("loup", porte + Vector2(0, 60))
	verifier(not carte.libre(porte, 3.0, loup), "la porte ne s'ouvre pas pour une bête")
	for x in range(-18, 19, 3):
		if carte.libre(porte + Vector2(x, 0), 3.0, loup):
			verifier(false, "un trou dans la porte, à %d" % x)
	carte.retirer_objet(loup)

	# --- le personnage sort par la porte, tout seul
	var h: Node = _partie.humain
	h.position = ici + Vector2(0, 20)
	var but := ici + Vector2(0, -190)
	h.aller_vers(but)
	await _attendre(40.0, func(): return h.position.distance_to(but) < 12.0)
	verifier(h.position.distance_to(but) < 12.0, "du feu à l'autre côté du mur, on passe par la porte (reste %d)" % h.position.distance_to(but))

	# --- dehors, les bêtes : un loup lancé contre le mur reste dehors
	loup = _bete("loup", ici + Vector2(0, -170))
	var entre := false
	for i in 600:
		var d: Vector2 = (ici - loup.position).normalized()
		loup._contourner(d, 2.0, true)
		if en.protege(loup.position):
			entre = true
			break
	verifier(not entre, "un loup qui veut entrer reste dehors")
	carte.retirer_objet(loup)

	# --- une brèche rouvre l'enceinte
	carte.retirer_objet(en.murs[tour[3]]["o"])
	await _attendre(2.5)
	verifier(not en.fermee and not en.protege(ici), "un trou dans le mur : elle ne protège plus")

	# --- la maraude : par la brèche elle vole ; enceinte fermée, elle renonce ; approchée, elle détale
	var m: Node = carte.maraude
	var depot: Node = carte.placer_objet("peau_provisions", ici + Vector2(30, 24)) if donnees.objets.has("peau_provisions") else m._reserve()
	h.position = ici + Vector2(0, -260)
	h.annuler()
	etat.reserve["noisette"] = 40
	verifier(depot != null and m.possible(), "une réserve pleine attire la bête")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	m.venir(rng)
	verifier(m.bete != null, "la bête vient")
	await _attendre(45.0, func(): return m.bete == null)
	verifier(int(etat.reserve["noisette"]) < 40 and int(etat.reserve["noisette"]) >= 32, "par la brèche, elle vole un peu (reste %d)" % int(etat.reserve["noisette"]))
	carte.placer_objet("pieux", E.centre_de(tour[3]))
	await _attendre(2.5)
	etat.reserve["noisette"] = 40
	m.venir(rng)
	await _attendre(45.0, func(): return m.bete == null)
	verifier(en.fermee and m.bete == null and int(etat.reserve["noisette"]) == 40, "l'enceinte refermée, elle repart le ventre vide")
	carte.retirer_objet(en.murs[tour[3]]["o"])
	await _attendre(2.5)
	h.position = ici + Vector2(30, 40)
	m.venir(rng)
	await _attendre(45.0, func(): return m.bete == null)
	verifier(int(etat.reserve["noisette"]) == 40, "quelqu'un veille : elle détale sans rien prendre")
	var avant_dict: Dictionary = m.vers_dict()
	m.depuis_dict({})
	m.depuis_dict(avant_dict)
	verifier(m.dernier == etat.jour, "sa dernière venue est sauvegardée")

	# --- tracer au doigt
	var tr: Control = _partie.hud.trace
	for k in en.murs.keys():
		carte.retirer_objet(en.murs[k]["o"])
	en.a_jour()
	h.position = ici + Vector2(0, 20)
	_partie.commencer_placement(r)
	verifier(tr.actif and tr._etat == "fermee" and tr.neuf.values().has("porte"), "le tour proposé est fermé et a sa porte")
	var n0: int = tr.neuf.size()
	tr._retenir()
	tr._trait = []
	for q in [Vector2(-90, 80), Vector2(90, 80), Vector2(90, -90), Vector2(-90, -90), Vector2(-90, 80)]:
		if tr._propose:
			tr.neuf = {}
			tr._propose = false
		tr._tracer_jusqu_a(ici + q)
	tr._donner_une_porte()
	tr._changer()
	verifier(tr._etat == "fermee" and tr.neuf.size() > 20, "un tour tracé au doigt se ferme et reçoit une porte (%s, %d)" % [tr._etat, tr.neuf.size()])
	tr.reprendre()
	verifier(tr.neuf.size() == n0, "revenir en arrière rend le tour proposé")
	var k_porte: Vector2i = tr.neuf.keys().filter(func(k): return tr.neuf[k] == "porte")[0]
	tr._toucher(E.centre_de(k_porte) + Vector2(0, -14))
	verifier(tr._etat == "sans_porte", "toucher la porte l'enlève, et on le dit")
	tr._toucher(E.centre_de(k_porte) + Vector2(0, -14))
	verifier(tr._etat == "fermee", "toucher un bout droit y met une porte")
	tr.valider()
	await _attendre(0.3)
	verifier(not tr.actif and en.plans.size() == n0 and camp.chantiers().size() >= n0, "valider pose les plans")
	verifier(h.cible_objet != null, "le personnage va planter la première section")
	etat.ajouter({"bois": 12})
	await _attendre(60.0, func(): return en.murs.size() >= 4)
	print("   bois %d, plans %d, héros %s vers %s" % [etat.quantite("bois"), en.plans.size(), h.position - ici, h.cible_objet])
	verifier(en.murs.size() >= 4, "il enchaîne les sections tout seul (%d)" % en.murs.size())

	verifier(carte.vers_dict()["places"].filter(func(e): return e["id"] in ["pieux", "porte_pieux"]).size() == en.murs.size(), "la palissade est sauvegardée")

	# --- mode créatif : le tour se trace pareil, et se plante d'un coup
	tr.lacher()
	h.annuler()
	for o in carte.autour(ici, 400.0):
		if o.def.has("cloture") or not o.chantier.is_empty():
			carte.retirer_objet(o)
	en.a_jour()
	etat.creatif = true
	_partie.commencer_placement(load("res://scripts/creatif.gd").a_poser(["pieux"]))
	verifier(tr.actif and tr._etat == "fermee", "en créatif aussi, la palissade se trace")
	var nc: int = tr.neuf.size()
	tr.valider()
	await _attendre(2.5)
	verifier(en.plans.is_empty() and en.murs.size() == nc and en.fermee, "en créatif, le tour est planté d'un coup (%d sur %d)" % [en.murs.size(), nc])
	verifier(not m.possible(), "en créatif, aucune bête ne vient voler")
	etat.creatif = false
	for k in en.murs.keys():
		carte.retirer_objet(en.murs[k]["o"])
	en.a_jour()

	# --- une partie d'avant
	var vieux: Array = E.renouer([{"id": "palissade", "x": 103.0, "y": 57.0, "etat": {}}, {"id": "feu_tribu", "x": 0.0, "y": 0.0, "etat": {}}])
	verifier(vieux.size() == 4 and vieux.filter(func(e): return e["id"] == "pieux").size() == 3, "l'ancienne palissade devient trois sections raccordées")
	print("%d échec(s)" % _echecs)
	quit(1 if _echecs > 0 else 0)
