extends SceneTree
## L'aqueduc relie vraiment l'eau à la ville (Axel, 24/12 : « il commence avec rien, il finit avec rien ») :
## il part d'une eau douce, ses travées se touchent jusqu'à la fontaine, il contourne les bâtiments, on passe
## sous ses arches, il se dresse avec le chantier et se retrouve tel quel après une sauvegarde.
## Usage : godot --headless --path . -s tests/test_aqueduc.gd

var _partie: Node
var _n := 0
var _ok := true


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_aqueduc_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


## Les travées se suivent sans trou et finissent dans l'eau douce.
func _relie(k: Node, p: Vector2, trajet: Dictionary) -> bool:
	var c: Dictionary = root.get_node("Donnees").aqueduc
	var l: Array = k.aqueducs.travees(p, trajet)
	var q := p - Vector2(0, float(c["fontaine"]["pied_u"]))
	for t in l:
		if not is_equal_approx(q.distance_to(t["p"]), float(c["maille_u"])) or t["cotes"].length() > 2:
			return false
		q = t["p"]
	return l.size() >= 3 and l[-1]["cotes"].length() == 1 and k.eau_a(q + Vector2(trajet["roue"][0], trajet["roue"][1])) in [1, 3, 4]


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n != 8:
		return false
	var etat = root.get_node("Etat")
	var donnees = root.get_node("Donnees")
	_partie.hud.fermer_panneau()
	var k: Node = _partie.monde
	var a: Node = k.aqueducs
	var d: Vector2 = _partie.humain.position
	var conf: Dictionary = donnees.aqueduc

	# --- tous les raccords possibles ont leur dessin
	var manque := []
	for cotes in ["eo", "ns", "ne", "no", "es", "so", "n", "e", "s", "o"]:
		for nom in ["travee_", "ombre_"]:
			if not ResourceLoader.exists("res://assets/%s/%s%s.png" % [conf["dessins"]["dossier"], nom, cotes]):
				manque.append(nom + cotes)
	verifier(manque.is_empty(), "chaque raccord a son dessin et son ombre %s" % [manque])

	# --- autour du départ, presque partout l'eau est à portée, et le calcul reste léger
	var trouves := 0
	var pire := 0
	var essais := 0
	for i in 12:
		var p: Vector2 = d + Vector2.from_angle(TAU * i / 12.0) * 150.0
		if k.eau_a(p) != 0:
			continue
		essais += 1
		var t0 := Time.get_ticks_usec()
		var tr: Dictionary = a.chercher(p)
		pire = maxi(pire, Time.get_ticks_usec() - t0)
		if not tr.is_empty() and _relie(k, p, tr):
			trouves += 1
		else:
			print("  rien depuis %s : %s, autour : %s" % [p, tr, [Vector2(48, 0), Vector2(-48, 0), Vector2(0, -48)].map(func(v): return k.eau_a(p + v))])
	print("  %d tracés sur %d, le plus long en %.1f ms" % [trouves, essais, pire / 1000.0])
	verifier(trouves == essais, "de la fontaine à l'eau douce, sans trou")

	# --- le plan qu'on tient à la main montre déjà d'où viendra l'eau
	var plan := Node2D.new()
	k.objets.add_child(plan)
	var pl: Vector2 = d + Vector2(-60, 60)
	verifier(a.viser(plan, pl) == "", "pendant la recherche, le plan n'est pas refusé")
	for i in 200:
		a._process(0.0)
		if a._groupes.has(plan):
			break
	verifier(a._groupes.has(plan) and a._groupes[plan]["piles"].is_empty() and a.emprises(Rect2(pl - Vector2(900, 900), Vector2(1800, 1800))).is_empty(), "le plan montre son tracé, sans rien gêner")
	plan.free()
	a.maj()
	a._process(0.0)
	verifier(a._groupes.is_empty() and a._recherches.is_empty(), "le plan lâché, son tracé s'efface")

	# --- un chantier : le tracé est gardé, les arches montent depuis l'eau
	var camp: Node = _partie.camp
	k.placer_objet("feu_tribu", d + Vector2(30, 0))
	var r: Dictionary = camp.recette("batir_aqueduc")
	var ici: Vector2 = camp.proposer_place(r)
	verifier(not is_nan(ici.x), "il y a une place pour la fontaine au camp")
	var o: Node = camp.poser_chantier(r, ici)
	verifier(o != null and _relie(k, ici, o.chantier.get("trajet", {"pas": "", "roue": [0, 0]})), "le chantier connaît son tracé")
	if o == null:
		_fin()
		return true
	a.maj()
	verifier(a._groupes[o]["piles"].is_empty(), "rien n'est debout tant que rien n'est déposé")
	etat.ajouter(r["cout"])
	camp.avancer(o)
	camp.avancer(o)
	a.maj()
	var travees: Array = a.travees(ici, o.chantier["trajet"])
	var debout: int = a._groupes[o]["piles"].size() if a._groupes.has(o) else -1
	while is_instance_valid(o) and not o.is_queued_for_deletion() and not o.chantier.is_empty() and not camp.avancer(o):
		pass
	var f: Node = k.objet_place_proche("aqueduc", ici, 4.0)
	verifier(f != null and not f.trajet.is_empty(), "fini, la fontaine garde son tracé")
	a.maj()
	verifier(debout < travees.size() and a._groupes[f]["piles"].size() == travees.size(), "les arches se dressent avec le chantier (%d, puis %d)" % [debout, travees.size()])

	# --- on contourne les piles, on passe sous les arches, rien n'y pousse, on n'y bâtit pas
	var t1: Dictionary = travees[1]
	verifier(not k.libre(t1["p"], 3.0), "une pile se contourne")
	var droite := travees.filter(func(t): return t["cotes"] == "eo" and k.eau_a(t["p"] + Vector2(24, 0)) == 0)
	while not a._a_degager.is_empty():
		a._degager(a._a_degager.pop_back())
	verifier(droite.is_empty() or droite.any(func(t): return not a.bloque(t["p"] + Vector2(24, 0), 3.0)), "on passe sous une arche")
	verifier(a.reserve(t1["p"] + Vector2(0, 10)) and k.cite.obstacles(Rect2(t1["p"] - Vector2(5, 5), Vector2(10, 10))).size() > 0, "ni arbre ni maison sur son passage")

	# --- un bâtiment en travers : le nouveau tracé le contourne
	var autre: Vector2 = ici + Vector2(0, 1)
	k.retirer_objet(f)
	a.maj()
	var avant: Dictionary = a.chercher(autre)
	var barre: Vector2 = a.travees(autre, avant)[1]["p"] + Vector2(0, 20)
	var maison: Node = k.placer_objet("maison_briques", barre)
	var apres: Dictionary = a.chercher(autre)
	var z: Rect2 = camp._rect_objet(maison)
	verifier(apres.is_empty() or a.travees(autre, apres).all(func(t): return not z.has_point(t["p"])), "il contourne une maison")
	k.retirer_objet(maison)

	# --- une partie d'avant (fontaine sans tracé) retrouve son eau ; la sauvegarde garde le tracé
	var g: Node = k.placer_objet("aqueduc", ici)
	for i in 400:
		a._process(0.31)
		if not g.trajet.is_empty():
			break
	verifier(_relie(k, ici, g.trajet) if not g.trajet.is_empty() else false, "un aqueduc d'une partie d'avant se relie tout seul")
	var dit = JSON.parse_string(JSON.stringify(g.vers_dict()))
	var h: Node = k.placer_objet("aqueduc", ici)
	h.depuis_dict(dit)
	verifier(str(h.trajet["pas"]) == str(g.trajet["pas"]) and _relie(k, ici, h.trajet), "le tracé survit à la sauvegarde")
	k.retirer_objet(h)
	k.retirer_objet(g)
	a.maj()
	verifier(a._groupes.is_empty() and a._index.is_empty(), "déconstruit, il ne laisse rien derrière lui")

	# --- les villes voisines : même fontaine, même aqueduc
	verifier(a.amene_l_eau(donnees.objets["voisin_aqueduc"]), "l'aqueduc des villes voisines est relié lui aussi")
	_fin()
	return true


func _fin() -> void:
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
