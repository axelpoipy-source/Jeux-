extends SceneTree
## La vue de l'arbre des savoirs (demande d'Axel, 22/12) : zoom à la molette, déplacement en gardant
## le clic appuyé, pincement à deux doigts, et jamais de fiche ouverte par un glissement.
## Vrais évènements de souris et de doigt. Usage : godot --headless --path . -s tests/test_arbre_vue.gd

var p: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_arbre.json"
	root.get_node("Etat").effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_jouer()


func _images(n := 3) -> void:
	for i in n:
		await process_frame


func _arbre() -> Control:
	return p.hud._arbre


## Point de la vue de l'arbre -> pixels de fenêtre.
func _fenetre(q: Vector2) -> Vector2:
	return root.get_final_transform() * (_arbre().get_global_transform_with_canvas() * q)


func _envoyer(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await _images()


func _bouton(q: Vector2, appuye: bool, lequel := MOUSE_BUTTON_LEFT) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = lequel
	b.pressed = appuye
	b.position = _fenetre(q)
	b.global_position = b.position
	await _envoyer(b)


func _bouger(de: Vector2, a: Vector2) -> void:
	for i in 5:
		var m := InputEventMouseMotion.new()
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		m.position = _fenetre(de.lerp(a, (i + 1) / 5.0))
		m.global_position = m.position
		m.relative = (_fenetre(a) - _fenetre(de)) / 5.0
		await _envoyer(m)


func _survoler(q: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = _fenetre(q)
	m.global_position = m.position
	await _envoyer(m)


func _textes(n: Node) -> Array:
	var res := []
	for l in n.find_children("*", "Label", true, false):
		res.append(l.text)
	return res


func _doigt(i: int, q: Vector2, appuye: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = i
	t.pressed = appuye
	t.position = _fenetre(q)
	await _envoyer(t)


func _trainer(i: int, de: Vector2, a: Vector2) -> void:
	for k in 5:
		var d := InputEventScreenDrag.new()
		d.index = i
		d.position = _fenetre(de.lerp(a, (k + 1) / 5.0))
		d.relative = (_fenetre(a) - _fenetre(de)) / 5.0
		await _envoyer(d)


func _jouer() -> void:
	await _images(3)
	p.nouvelle_partie(7)
	await _images(5)
	var t := root.get_node("Technologies")
	var h: Node = p.hud
	for id in ["taille_silex", "maitrise_feu", "cordes_fibres", "vannerie"]:
		t.etats[id]["etat"] = "eclairee"
		t.maitriser(id)
	await _images()
	h.fermer_panneau()
	h.basculer("arbre")
	await _images()

	var a := _arbre()
	var milieu: Vector2 = a.size / 2
	verifier(a.a_l_ecran(a._pos["poterie"]).distance_to(milieu) < 2.0, "à l'ouverture, la vue est sur la suite à découvrir (poterie)")

	# molette : le point sous la souris ne bouge pas
	var q := milieu + Vector2(60, 30)
	var tenu: Vector2 = a.a_l_arbre(q)
	await _bouton(q, true, MOUSE_BUTTON_WHEEL_UP)
	verifier(a._zoom == 1.5 and a.a_l_arbre(q).distance_to(tenu) < 1.0, "molette vers le haut : zoom %s sous la souris" % a._zoom)
	for i in 3:
		await _bouton(q, true, MOUSE_BUTTON_WHEEL_DOWN)
	verifier(a._zoom == 0.5, "molette vers le bas : dézoom jusqu'au plus loin (%s)" % a._zoom)
	h._arbre.zoomer(1)
	h._arbre.recentrer()

	# clic gardé, même parti d'une bulle : la vue suit la souris, aucune fiche ne s'ouvre
	var avant: Vector2 = a._centre
	await _bouton(milieu, true)
	verifier(h._panneau_nom == "arbre", "appuyer sur une bulle n'ouvre rien tant qu'on tient")
	await _bouger(milieu, milieu + Vector2(20, 70))
	await _bouton(milieu + Vector2(20, 70), false)
	verifier((avant - a._centre).distance_to(Vector2(20, 70)) < 1.5, "clic gardé : la vue a suivi la souris (%s)" % (avant - a._centre))
	verifier(h._panneau_nom == "arbre", "le glissement n'ouvre pas de fiche")
	var laisse: Vector2 = a._centre
	await _bouger(milieu, milieu + Vector2(0, 40))
	verifier(a._centre == laisse, "clic relâché : la vue ne suit plus")

	# appui bref : la fiche ; au retour, la vue n'a pas bougé
	await _bouton(a.a_l_ecran(a._pos["poterie"]), true)
	await _bouton(a.a_l_ecran(a._pos["poterie"]), false)
	verifier(h._panneau_nom == "savoir", "un clic bref ouvre le savoir (%s)" % h._panneau_nom)
	h._ouvrir("arbre")
	await _images()
	a = _arbre()
	verifier(a._centre.distance_to(laisse) < 0.1, "au retour, l'arbre est là où on l'avait laissé")

	# survol d'un savoir maîtrisé : la petite fenêtre dit ce qu'il débloque et s'en va avec la souris
	a._viser(a._pos["vannerie"])
	await _survoler(a.a_l_ecran(a._pos["vannerie"]))
	verifier(h._survol != null and "Panier tressé" in _textes(h._survol), "survoler la vannerie montre ce qu'elle débloque")
	await _survoler(a.a_l_ecran(a._pos["poterie"]))
	verifier(h._survol != null and "Débloquera" in _textes(h._survol) and not ("Panier tressé" in _textes(h._survol)),
		"un « ? » nommé dit d'avance ce qu'il débloquera (demande d'Axel, 23/12)")
	await _survoler(a.a_l_ecran(a._pos["poterie"] + Vector2(44, 0)))
	verifier(h._survol == null, "elle s'en va avec la souris")
	var muets := []
	for tech in a._pos:
		if t.etat(tech) == "cachee" and not a._debloque[tech].is_empty():
			muets.append(tech)
		elif t.etat(tech) != "cachee" and a._debloque[tech].is_empty():
			muets.append(tech)
	verifier(muets.is_empty(), "sous chaque nom, les images de ce qu'il débloque ; rien sous un savoir caché %s" % [muets])
	h._ouvrir("savoir", "poterie")
	await _images()
	verifier(_textes(h._panneau).any(func(x): return x.begins_with("Four de potier")), "avant de dépenser ses points, on lit ce que la poterie débloque")
	h.ouvrir_batiment("batir_four_potier")
	await _images(6)
	var livre: Control = h._panneau.find_child("Livre", true, false)
	verifier(livre.choix == "batir_four_potier" and livre.a_venir.has("batir_four_potier"), "le four de potier se lit au livre avant d'être appris")
	h._panneau.find_child("Retour", true, false).pressed.emit()
	await _images()
	verifier(h._panneau_nom == "savoir" and h._panneau_arg == "poterie", "le signet du bas ramène au savoir")
	h._ouvrir("arbre")
	await _images()
	a = _arbre()
	a._viser(a._pos["vannerie"])
	await _survoler(a.a_l_ecran(a._pos["vannerie"]))
	await _bouton(a.a_l_ecran(a._pos["vannerie"]), true)
	await _bouger(milieu, milieu + Vector2(0, 30))
	verifier(h._survol == null, "déplacer l'arbre la range")
	await _bouton(milieu + Vector2(0, 30), false)
	var vides := []
	for tech in root.get_node("Donnees").technologies:
		if load("res://scripts/debloque.gd").pour(tech["id"]).is_empty():
			vides.append(tech["id"])
	verifier(vides.is_empty(), "chaque savoir dit ce qu'il débloque %s" % [vides])

	# un doigt fait glisser, deux doigts zooment
	avant = a._centre
	await _doigt(0, milieu, true)
	await _trainer(0, milieu, milieu + Vector2(0, -40))
	await _doigt(0, milieu + Vector2(0, -40), false)
	verifier(absf(a._centre.y - avant.y - 40.0) < 1.5 and h._panneau_nom == "arbre", "un doigt fait glisser l'arbre (%s)" % (a._centre - avant))
	a.recentrer()
	await _doigt(0, milieu + Vector2(-30, 0), true)
	await _doigt(1, milieu + Vector2(30, 0), true)
	tenu = a.a_l_arbre(milieu)
	await _trainer(1, milieu + Vector2(30, 0), milieu + Vector2(90, 0))
	verifier(a._zoom > 1.8, "écarter deux doigts zoome (%s)" % a._zoom)
	verifier(a.a_l_arbre(milieu + Vector2(30, 0)).distance_to(tenu) < 1.5, "ce qu'on tient entre les doigts y reste")
	await _doigt(1, milieu + Vector2(90, 0), false)
	verifier(a._zoom in a._zooms(), "au relâché, le zoom se cale sur un cran net (%s)" % a._zoom)
	await _doigt(0, milieu + Vector2(-30, 0), false)
	verifier(h._panneau_nom == "arbre", "le pincement n'ouvre pas de fiche")

	# les onglets mènent aux âges, et suivent la vue
	for tech in root.get_node("Donnees").technologies:
		t.etats[tech["id"]]["etat"] = "maitrisee"
	h.fermer_panneau()
	h.basculer("arbre")
	await _images()
	h._onglets["antiquite"].pressed.emit()
	verifier(_arbre()._age_vu == "antiquite" and h._onglets["antiquite"].button_pressed, "l'onglet mène à l'Antiquité")
	_arbre().aller_a_l_age("prehistoire")
	verifier(h._onglets["prehistoire"].button_pressed and not h._onglets["antiquite"].button_pressed, "l'onglet suit la vue")
	h.fermer_panneau()
	root.get_node("Etat").effacer_sauvegarde()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d" % echecs)
	quit(1 if echecs > 0 else 0)
