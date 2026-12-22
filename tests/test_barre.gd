extends SceneTree
## Barre d'inventaire avec de vrais évènements de souris et de doigt, sur la carte : molette au-dessus
## du monde et de la barre, clic pour choisir puis manger, clic droit, Ctrl + molette, glisser d'une
## case à l'autre et du sac vers la barre ; Ctrl + clic et appui long entre sac et barre ; bouton des bâtiments à côté de l'arbre.
## Usage : godot --headless --path . -s tests/test_barre.gd

var p: Node
var E: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _images(n := 2) -> void:
	for i in n:
		await process_frame


func _souris(bouton: int, pos: Vector2, appuye: bool, ctrl := false) -> void:
	var m := InputEventMouseButton.new()
	m.button_index = bouton
	m.pressed = appuye
	m.position = root.get_final_transform() * pos
	m.global_position = m.position
	m.ctrl_pressed = ctrl
	root.push_input(m)
	await _images()


func _clic(bouton: int, pos: Vector2, ctrl := false) -> void:
	if bouton == MOUSE_BUTTON_LEFT:
		await _bouger(pos, 0)
	await _souris(bouton, pos, true, ctrl)
	await _souris(bouton, pos, false, ctrl)
	OS.delay_msec(50)


func _bouger(pos: Vector2, masque: int) -> void:
	var m := InputEventMouseMotion.new()
	m.position = root.get_final_transform() * pos
	m.global_position = m.position
	m.relative = Vector2(20, 0)
	m.button_mask = masque
	root.push_input(m)
	await _images()


func _glisser(de: Vector2, vers: Vector2) -> void:
	await _bouger(de, 0)
	await _souris(MOUSE_BUTTON_LEFT, de, true)
	for q in [de + Vector2(20, 0), vers, vers]:
		await _bouger(q, MOUSE_BUTTON_MASK_LEFT)
	await _souris(MOUSE_BUTTON_LEFT, vers, false)


func _doigt(pos: Vector2) -> void:
	for appuye in [true, false]:
		var t := InputEventScreenTouch.new()
		t.pressed = appuye
		t.position = root.get_final_transform() * pos
		Input.parse_input_event(t)
		Input.flush_buffered_events()
		await _images(4)


func _appui_long(pos: Vector2) -> void:
	for appuye in [true, false]:
		var t := InputEventScreenTouch.new()
		t.pressed = appuye
		t.position = root.get_final_transform() * pos
		Input.parse_input_event(t)
		Input.flush_buffered_events()
		if appuye:
			await create_timer(0.7).timeout
		await _images(4)


## La case du sac ouvert qui montre cette ressource.
func _du_sac(id: String) -> Control:
	for b in p.hud._panneau.find_children("*", "Button", true, false):
		if b.get_meta("ressource", "") == id and not b.is_queued_for_deletion():
			return b
	return null


func _centre(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size / 2)


func _case(e: String) -> Vector2:
	return _centre(p.hud.barre.case_de(e))


func _initialize() -> void:
	E = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_essai_barre.json"
	E.effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_jouer()


func _jouer() -> void:
	await _images()
	p.nouvelle_partie(7)
	await _images(20)
	var h: Node = p.hud
	h.fermer_panneau()
	E.ajouter({"hache_polie": 1, "biface": 1, "mure": 12, "bois": 4})
	E.membres[0]["besoins"]["nourriture"] = 40.0
	await _images(20)
	var monde := Vector2(480, 200)
	await _clic(MOUSE_BUTTON_WHEEL_DOWN, monde)
	verifier(E.case_main == "case2", "molette sur le monde : case suivante")
	await _clic(MOUSE_BUTTON_WHEEL_DOWN, _case("case4"))
	verifier(E.case_main == "case3", "molette au-dessus de la barre : case suivante aussi")
	await _clic(MOUSE_BUTTON_LEFT, _case("case8"))
	verifier(E.en_main() == "mure", "un clic sur la case : les mûres en main")
	await _clic(MOUSE_BUTTON_LEFT, _case("case8"))
	verifier(E.quantite("mure") == 11, "un deuxième clic : on en mange une")
	await _clic(MOUSE_BUTTON_RIGHT, monde)
	verifier(E.quantite("mure") == 10, "clic droit : une autre")
	var zoom: float = p.zoom_actuel()
	await _clic(MOUSE_BUTTON_WHEEL_UP, monde, true)
	await _images(40)
	verifier(p.zoom_actuel() > zoom and E.case_main == "case8", "Ctrl + molette : on zoome, la main ne change pas")
	await _glisser(_case("case1"), _case("case5"))
	verifier(E.equipement.get("case5", "") == "hache_polie" and not E.equipement.has("case1"), "glisser d'une case à l'autre")
	h.basculer("sac")
	await _images(40)
	verifier(h.barre.visible, "le sac ouvert, la barre reste là")
	var bois := _du_sac("bois")
	verifier(not h._panneau.get_global_rect().intersects(h.barre.get_global_rect()), "le sac ne recouvre pas la barre")
	await _glisser(_centre(bois), _case("case4"))
	verifier(E.equipement.get("case4", "") == "bois", "glisser du sac vers la barre")
	# Ctrl + clic et appui long, le sac ouvert (demande d'Axel, 22/12)
	E.ajouter({"silex": 3, "fibre": 6})
	await _images()
	var tenue: String = E.case_main
	Input.action_press("pile")
	await _clic(MOUSE_BUTTON_LEFT, _centre(_du_sac("silex")), true)
	var e_silex: String = E.emplacement_de("silex")
	verifier(e_silex != "" and E.case_main == tenue and E.quantite("silex") == 3, "Ctrl + clic dans le sac : le silex va dans la barre, la main ne change pas")
	await _clic(MOUSE_BUTTON_LEFT, _case("case8"), true)
	verifier(E.emplacement_de("mure") == "" and E.quantite("mure") == 10, "Ctrl + clic sur la case tenue : les mûres rentrent au sac, sans être mangées")
	for id in ["mure", "fibre"]:
		await _clic(MOUSE_BUTTON_LEFT, _centre(_du_sac(id)), true)
	verifier(E.emplacement_de("mure") == "case8" and E.emplacement_de("fibre") != "", "Ctrl + clic : les mûres et les fibres vont dans la barre")
	for i in E.emplacements().size():      # barre pleine
		if not E.equipement.has("case%d" % (i + 1)):
			E.equipement["case%d" % (i + 1)] = "remplissage"
	E.ajouter({"os": 2})
	await _images()
	var refus := []
	E.refus.connect(func(t): refus.append(t))
	var avant: Dictionary = E.equipement.duplicate()
	await _clic(MOUSE_BUTTON_LEFT, _centre(_du_sac("os")), true)
	verifier(E.equipement == avant and refus == ["Ta barre est pleine : libère une case"], "barre pleine : rien n'est chassé, une phrase le dit")
	Input.action_release("pile")
	for e in E.emplacements():
		if E.equipement.get(e, "") == "remplissage":
			E.equipement.erase(e)
	E.equipement_change.emit()
	await _images()
	await _appui_long(_centre(_du_sac("os")))
	verifier(E.emplacement_de("os") != "" and E.case_main == tenue, "appui long du doigt dans le sac : l'os va dans la barre")
	await _appui_long(_case("case8"))
	verifier(E.emplacement_de("mure") == "" and E.quantite("mure") == 10, "appui long sur la case : les mûres rentrent au sac, sans être mangées")
	h.fermer_panneau()
	await _images()
	verifier(h._boutons.get_child(1) == h._bouton_camp and h._bouton_camp.visible, "le bouton des bâtiments est à côté de l'arbre")
	await _doigt(monde)      # premier doigt sur un PC : la barre passe à la taille du pouce
	await _doigt(_case("case5"))
	verifier(E.en_main() == "hache_polie", "au doigt, toucher la case prend la hache en main")
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d échec(s)" % echecs)
	quit(1 if echecs > 0 else 0)
