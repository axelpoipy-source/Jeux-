extends SceneTree
var p: Node
func _initialize() -> void:
	var E = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_clic2.json"
	E.effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_go()
func _clic(pos: Vector2) -> void:
	var mv := InputEventMouseMotion.new(); mv.position = pos; mv.global_position = pos
	Input.parse_input_event(mv)
	await process_frame
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = pos; e.global_position = pos
	Input.parse_input_event(e)
	await process_frame
	var r := e.duplicate(); r.pressed = false
	Input.parse_input_event(r)
	for i in 5: await process_frame
func ecran(c: Control) -> Vector2:
	return root.get_final_transform() * (c.get_global_transform_with_canvas() * (c.size / 2))
func _go() -> void:
	for i in 3: await process_frame
	print("go")
	p.nouvelle_partie(7)
	for i in 60: await process_frame
	var h = p.hud
	print("depart panneau=", h._panneau_nom)
	var img := root.get_texture().get_image(); img.save_png("/tmp/clic_depart.png")
	# clic sur chaque bouton du haut
	for b in h._boutons.get_children():
		if b is Button and b.is_visible_in_tree():
			h.fermer_panneau(); for i in 3: await process_frame
			await _clic(ecran(b))
			print("bouton ", b.tooltip_text, " -> panneau=", h._panneau_nom, " survol=", root.gui_get_hovered_control())
	# dans le panneau réglages : cliquer chaque bouton
	h.fermer_panneau(); for i in 3: await process_frame
	h.basculer("menu"); for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/clic_menu.png")
	var bs := []
	_boutons(h._panneau, bs)
	print("boutons dans menu: ", bs.size())
	for b in bs:
		print("  essai ", b.name, " ", b.tooltip_text, " ", ecran(b))
		var avant = h._panneau_nom
		var ok := [false]
		b.pressed.connect(func(): ok[0] = true)
		await _clic(ecran(b))
		print("  ", b.name, " ", b.tooltip_text, " presse=", ok[0], " survol=", root.gui_get_hovered_control())
		print("    -> panneau=", h._panneau_nom)
		break
	quit()
func _boutons(n: Node, res: Array) -> void:
	if n == null: return
	if n is BaseButton and n.is_visible_in_tree(): res.append(n)
	for e in n.get_children(): _boutons(e, res)
