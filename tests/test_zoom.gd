extends SceneTree
## Vérifie le zoom de la caméra : niveaux de data/controles.json, molette, touches, pincement à
## deux doigts (zoom libre puis calé sur un niveau), et cadrage (personnage toujours à l'écran).
## Usage : godot --headless --path . -s tests/test_zoom.gd

var p: Node
var E: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	E.effacer_sauvegarde()
	p = load("res://scenes/partie.tscn").instantiate()
	root.add_child(p)
	_jouer()


## Attend n images, et au moins n/60 s (en mode sans affichage les images s'enchaînent très vite).
func _attendre(n: int) -> void:
	await create_timer(n / 60.0).timeout
	for i in 2:
		await process_frame


func _humain_visible() -> bool:
	var vue: Rect2 = p.monde._vue()
	return vue.has_point(p.humain.position + Vector2(0, -2)) and vue.has_point(p.humain.position + Vector2(0, -24))


func _jouer() -> void:
	await process_frame
	p.nouvelle_partie(7)
	await _attendre(5)
	var D: Node = root.get_node("Donnees")
	var niveaux: Array = D.zoom_niveaux()
	verifier(niveaux.size() >= 2 and float(D.ECHELLE_ART) in niveaux, "niveaux de zoom lus : %s" % [niveaux])
	verifier(is_equal_approx(p.camera.zoom.x, D.ECHELLE_ART), "vue normale au départ")
	var haut0: float = p.monde._vue().position.y
	verifier(absf(haut0) < 0.6, "au zoom normal la vue part du haut du ciel (y = %.1f)" % haut0)

	# Ctrl + molette : un cran vers le haut = plus près (la molette seule choisit la case de la barre)
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_WHEEL_UP
	m.pressed = true
	m.ctrl_pressed = true
	p.hud._unhandled_input(m)
	await _attendre(60)
	verifier(p.camera.zoom.x > D.ECHELLE_ART, "molette vers le haut : zoom (%.2f)" % p.camera.zoom.x)
	verifier(_humain_visible(), "personnage à l'écran en gros plan")
	for i in 5:
		p.hud._unhandled_input(m)
	await _attendre(60)
	verifier(is_equal_approx(p.camera.zoom.x, niveaux[-1]), "zoom borné au niveau le plus proche")
	verifier(_humain_visible(), "personnage à l'écran au zoom maximal")

	# touche - : dézoom jusqu'au bout
	for i in 8:
		var k := InputEventKey.new()
		k.keycode = OS.find_keycode_from_string(D.controles["zoom_moins"][0])
		k.pressed = true
		p.hud._unhandled_input(k)
	await _attendre(60)
	verifier(is_equal_approx(p.camera.zoom.x, niveaux[0]), "touche - : dézoom maximal (%.2f)" % p.camera.zoom.x)
	verifier(_humain_visible(), "personnage à l'écran au dézoom")
	var vue: Rect2 = p.monde._vue()
	verifier(vue.end.y <= p.monde.PROFONDEUR_VUE, "le sous-sol dessiné descend sous le bas de l'écran")

	# pincement : deux doigts qui s'écartent = zoom libre, puis calé au relâché
	var t0 := InputEventScreenTouch.new()
	t0.index = 0
	t0.pressed = true
	t0.position = Vector2(400, 300)
	p.hud._unhandled_input(t0)
	var t1 := InputEventScreenTouch.new()
	t1.index = 1
	t1.pressed = true
	t1.position = Vector2(500, 300)
	p.hud._unhandled_input(t1)
	var d := InputEventScreenDrag.new()
	d.index = 1
	d.position = Vector2(560, 300)     # écart 100 -> 160 : zoom x1,6
	p.hud._unhandled_input(d)
	verifier(absf(p.zoom_actuel() - niveaux[0] * 1.6) < 0.01, "pincement : zoom libre (%.2f)" % p.zoom_actuel())
	t1.pressed = false
	p.hud._unhandled_input(t1)
	verifier(p.zoom_actuel() in niveaux, "relâché : calé sur un niveau (%.2f)" % p.zoom_actuel())
	t0.pressed = false
	p.hud._unhandled_input(t0)

	# retour au zoom normal : même cadrage qu'avant
	p._zoom_cible = float(D.ECHELLE_ART)
	await _attendre(60)
	verifier(absf(p.monde._vue().position.y - haut0) < 0.6, "retour au zoom normal : cadrage d'origine")
	_fin()


func _fin() -> void:
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(echecs)
