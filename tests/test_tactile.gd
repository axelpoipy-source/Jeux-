extends SceneTree
## Le téléphone (Axel, 22/12 : « aucun bouton n'est cliquable, surtout ceux en haut à droite ») :
## les boutons du haut répondent au doigt, seuls ou pendant qu'un pouce tient la manette, et l'image
## suit l'écran quand il s'agrandit (passage en plein écran).
## Usage : godot --headless --path . -s tests/test_tactile.gd

var p: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	root.get_node("Etat").effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_jouer()


func _images(n := 4) -> void:
	for i in n:
		await process_frame


## Un vrai toucher, en pixels de fenêtre : Godot en tire lui-même la souris émulée du premier doigt.
func _doigt(i: int, pos: Vector2, appuye: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = i
	t.pressed = appuye
	t.position = root.get_final_transform() * pos
	Input.parse_input_event(t)
	Input.flush_buffered_events()
	await _images()


func _centre(nom: String) -> Vector2:
	return p.hud._boutons_par_nom[nom].get_global_transform_with_canvas() * (p.hud._boutons_par_nom[nom].size / 2)


func _jouer() -> void:
	await _images(10)
	var h: Node = p.hud
	var j: Control = p.joystick
	j._montre = true
	await _images()
	for nom in ["arbre", "fabriquer", "livre", "sac", "carte", "tribu"]:
		await _doigt(0, _centre(nom), true)
		await _doigt(0, _centre(nom), false)
		verifier(h._panneau_nom == nom, "un doigt sur « %s » ouvre sa fenêtre (%s)" % [nom, h._panneau_nom])
		h.fermer_panneau()
		await _images()

	# un bouton du plan de bâtiment tombé sur la manette garde son toucher (Axel joue au téléphone)
	h._placement.visible = true
	h._placement_boutons["confirmer"].visible = true
	h._placement.global_position = Vector2.ZERO
	var vers: Transform2D = h._placement_boutons["confirmer"].get_global_transform_with_canvas()
	h._placement.global_position = j._centre / vers.get_scale() - h._placement_boutons["confirmer"].size / 2.0
	verifier(j._dans_la_zone(j._centre) and not j._prend(j._centre), "la manette laisse son toucher au bouton qui pose un bâtiment")
	h._placement.visible = false
	verifier(j._prend(j._centre), "sans plan, elle le reprend")

	# un pouce tient la manette, l'autre main touche un bouton
	var bord: Vector2 = j._centre + Vector2(j._rayon * 0.8, 0)
	await _doigt(0, bord, true)
	verifier(j.direction.x > 0.5, "la manette suit le premier doigt")
	await _doigt(1, _centre("sac"), true)
	verifier(j.direction.x > 0.5, "elle le garde quand un autre doigt se pose")
	await _doigt(1, _centre("sac"), false)
	verifier(h._panneau_nom == "sac", "le deuxième doigt ouvre le sac")
	await _doigt(0, bord, false)
	verifier(j.direction == Vector2.ZERO, "manette relâchée")
	h.fermer_panneau()
	await _images()

	# le bouton d'abord, la manette ensuite : lâcher le bouton le relâche vraiment
	await _doigt(0, _centre("livre"), true)
	await _doigt(1, bord, true)
	verifier(j.direction.x > 0.5, "la manette suit aussi un deuxième doigt")
	await _doigt(0, _centre("livre"), false)
	verifier(h._panneau_nom == "livre", "le bouton tenu par le premier doigt répond")
	await _doigt(1, bord, false)
	h.fermer_panneau()
	await _images()
	await _doigt(0, _centre("arbre"), true)
	await _doigt(0, _centre("arbre"), false)
	verifier(h._panneau_nom == "arbre", "tout répond encore ensuite")
	h.fermer_panneau()

	# une fenêtre s'ouvre pendant qu'un doigt tient la manette : le doigt levé en pause est bien vu
	await _doigt(0, Vector2(600, 200), true)
	await _doigt(1, bord, true)
	h.basculer("livre")
	await _images()
	await _doigt(1, bord, false)
	await _doigt(0, Vector2(600, 200), false)
	h.fermer_panneau()
	await _images()
	verifier(j.direction == Vector2.ZERO, "la manette est lâchée après la fenêtre")
	await _doigt(0, _centre("sac"), true)
	await _doigt(0, _centre("sac"), false)
	verifier(h._panneau_nom == "sac", "les boutons répondent après la fenêtre")
	h.fermer_panneau()

	# la page s'agrandit (plein écran du téléphone) : la zone de jeu suit et remplit l'écran
	for t in [Vector2i(1720, 680), Vector2i(1830, 824)]:
		root.size = t
		await _images()
		var pleine: Vector2 = root.get_final_transform() * root.get_visible_rect().size
		verifier(pleine.distance_to(Vector2(t)) < 4.0, "écran de %s : image de %s" % [t, pleine])
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(1 if echecs else 0)
