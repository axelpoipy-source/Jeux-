extends SceneTree
var p: Node
func _initialize() -> void:
	var E = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_clic.json"
	E.effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_go()
func _clic(pos: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = pos; e.global_position = pos
	Input.parse_input_event(e)
	await process_frame
	var r := e.duplicate(); r.pressed = false
	Input.parse_input_event(r)
	await process_frame
	await process_frame
func _go() -> void:
	for i in 3: await process_frame
	p.nouvelle_partie(7)
	for i in 60: await process_frame
	var h = p.hud
	print("panneau au depart: ", h._panneau_nom)
	h.fermer_panneau()
	await process_frame
	var b: Button = h._bouton_sac
	var c := b.get_global_rect().get_center()
	# position écran : passer par la transformation du canvas
	var ecran: Vector2 = root.get_final_transform() * (b.get_global_transform_with_canvas() * (b.size / 2))
	print("sac rect ", b.get_global_rect(), " ecran ", ecran)
	var sous = root.gui_get_hovered_control() if root.has_method("gui_get_hovered_control") else null
	var mv := InputEventMouseMotion.new(); mv.position = ecran; mv.global_position = ecran
	Input.parse_input_event(mv)
	await process_frame
	print("survol avant: ", root.gui_get_hovered_control())
	_lister(root, ecran)
	await _clic(ecran)
	print("apres clic sac: panneau=", h._panneau_nom)
	# qui est sous la souris ?
	var vp := root
	print("survolé: ", vp.gui_get_hovered_control())
	quit()

func _lister(n: Node, pt: Vector2) -> void:
	if n is Control and n.is_visible_in_tree() and n.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		var r := Rect2(n.get_global_transform_with_canvas().origin, n.size * n.get_global_transform_with_canvas().get_scale())
		if r.has_point(pt):
			print("  sous le point: ", n.get_path(), " filtre=", n.mouse_filter, " r=", r)
	for e in n.get_children():
		_lister(e, pt)
