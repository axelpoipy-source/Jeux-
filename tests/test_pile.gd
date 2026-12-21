extends SceneTree
## Toute la pile sur la peau de l'atelier, avec de vrais événements de souris et de clavier : un
## clic pose une pièce, Ctrl + clic (ou un appui long, pour le doigt) pose tout ce qui reste de la
## ressource ; les mêmes gestes sur une pièce posée la reprennent, elle ou toutes ses semblables.
## (Le lâcher d'une pile glissée se vérifie dans test_glisser.gd, qui demande un affichage.)
## Usage : godot --headless --path . -s tests/test_pile.gd

var p: Node
var E: Node
var echecs := 0


func _initialize() -> void:
	E = root.get_node("Etat")
	E.effacer_sauvegarde()
	p = load("res://scenes/partie.tscn").instantiate()
	root.add_child(p)
	_jouer()


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func atelier() -> Node:
	return p.hud._panneau.find_child("Atelier", true, false)


func case_stock(id: String) -> Control:
	for b in atelier()._stock.get_child(-1).get_children():
		if b.has_meta("ressource") and b.get_meta("ressource") == id:
			return b
	return null


func touche_ctrl(appuyee: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_CTRL
	e.pressed = appuyee
	e.ctrl_pressed = appuyee
	Input.parse_input_event(e)
	await process_frame


## Appuie au milieu d'un bouton pendant duree secondes, puis relâche.
func toucher(b: Control, duree := 0.0) -> void:
	var pos: Vector2 = b.get_global_transform_with_canvas() * (b.size / 2)
	for appuye in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appuye
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if appuye else 0
		e.ctrl_pressed = Input.is_key_pressed(KEY_CTRL)
		e.position = pos
		e.global_position = pos
		root.push_input(e, true)
		if appuye and duree > 0.0:
			await create_timer(duree).timeout
	await process_frame
	await process_frame


func _jouer() -> void:
	for i in 30:
		await process_frame
	E.inventaire.clear()
	E.ajouter({"bois": 40, "silex": 6})
	p.hud.pieces_atelier.clear()
	p.hud.basculer("fabriquer")
	for i in 5:
		await process_frame
	await toucher(case_stock("bois"))
	verifier(atelier().compte() == {"bois": 1}, "un clic pose une seule pièce")
	await touche_ctrl(true)
	await toucher(case_stock("bois"))
	verifier(atelier().compte() == {"bois": 40}, "Ctrl + clic pose toute la pile")
	verifier(case_stock("bois") == null and E.quantite("bois") == 40, "… le stock n'en montre plus, rien n'est dépensé")
	var bords: Array = p.hud.pieces_atelier.filter(func(pc): return pc["pos"].x <= 0.05 or pc["pos"].x >= 0.95)
	verifier(bords.is_empty(), "le tas tient sur la peau sans s'écraser contre ses bords")
	await toucher(case_stock("silex"))
	verifier(atelier().compte() == {"bois": 40, "silex": 6}, "une deuxième pile s'ajoute à la première")
	await toucher(atelier()._piles.get_child(-1))
	verifier(atelier().compte() == {"bois": 40}, "Ctrl + clic sur une pièce reprend toutes ses semblables")
	await touche_ctrl(false)
	await toucher(atelier()._piles.get_child(-1))
	verifier(atelier().compte() == {"bois": 39}, "un clic sur une pièce n'en reprend qu'une")
	await toucher(case_stock("silex"), 0.7)
	verifier(atelier().compte() == {"bois": 39, "silex": 6}, "un appui long pose toute la pile")
	await toucher(atelier()._piles.get_child(-1), 0.7)
	verifier(atelier().compte() == {"bois": 39}, "un appui long sur une pièce reprend toutes ses semblables")
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(echecs)
