extends SceneTree
## Toute la pile sur la peau de l'atelier, avec de vrais événements de souris et de clavier : un
## clic pose une pièce, Ctrl + clic (ou un appui long, pour le doigt) pose tout ce qui reste de la
## ressource (un clic un peu lent à la souris n'en pose qu'une) ; les mêmes gestes sur une pièce posée la reprennent, elle ou toutes ses semblables.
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


## Appuie au milieu d'un bouton pendant duree secondes, puis relâche ; doigt : le clic
## imité que Godot tire d'un toucher.
func toucher(b: Control, duree := 0.0, doigt := false) -> void:
	var pos: Vector2 = b.get_global_transform_with_canvas() * (b.size / 2)
	for appuye in [true, false]:
		var e := InputEventMouseButton.new()
		e.device = InputEvent.DEVICE_ID_EMULATION if doigt else 0
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appuye
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if appuye else 0
		e.ctrl_pressed = Input.is_key_pressed(KEY_CTRL)
		e.position = pos
		e.global_position = pos
		root.push_input(e, true)
		if appuye and duree > 0.0:
			await create_timer(duree, true, false, true).timeout
	await process_frame
	await process_frame


## Un toucher bref du doigt sur un appareil lent : le relâcher n'est vu qu'après deux images de 0,7 s.
func toucher_quand_ca_rame(b: Control) -> void:
	var pos: Vector2 = b.get_global_transform_with_canvas() * (b.size / 2)
	for appuye in [true, false]:
		var e := InputEventMouseButton.new()
		e.device = InputEvent.DEVICE_ID_EMULATION
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appuye
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if appuye else 0
		e.position = pos
		e.global_position = pos
		root.push_input(e, true)
		if appuye:
			for k in 2:
				OS.delay_msec(700)
				await process_frame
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
	verifier(p.hud.pieces_atelier.size() == 1 and atelier()._piles.get_child(-1).get_node("Nombre").text == "×40", "la pile est un seul dessin qui porte son nombre")
	await toucher(case_stock("silex"))
	verifier(atelier().compte() == {"bois": 40, "silex": 6}, "une deuxième pile s'ajoute à la première")
	var ecart: Vector2 = (atelier()._piles.get_child(-1).position - atelier()._piles.get_child(-2).position).abs()
	verifier(maxf(ecart.x, ecart.y) >= 78, "… sans la chevaucher")
	await toucher(atelier()._piles.get_child(-1))
	verifier(atelier().compte() == {"bois": 40}, "Ctrl + clic sur une pièce reprend toutes ses semblables")
	await touche_ctrl(false)
	await toucher(atelier()._piles.get_child(-1))
	verifier(atelier().compte() == {"bois": 39}, "un clic sur une pile n'en reprend qu'un objet")
	await toucher(case_stock("silex"), 0.9)
	verifier(atelier().compte() == {"bois": 39, "silex": 1}, "à la souris, un clic même très lent ne pose qu'une pièce")
	Engine.time_scale = 2.0
	await toucher(case_stock("silex"), 0.4, true)
	verifier(atelier().compte() == {"bois": 39, "silex": 2}, "en ×2, un toucher un peu lent n'en pose qu'une aussi")
	Engine.time_scale = 1.0
	atelier().reprendre("silex", 1)
	await process_frame
	await toucher_quand_ca_rame(case_stock("silex"))
	verifier(atelier().compte() == {"bois": 39, "silex": 2}, "quand le jeu rame, un toucher bref n'en pose qu'une aussi")
	await toucher(case_stock("silex"), 0.8, true)
	verifier(atelier().compte() == {"bois": 39, "silex": 6}, "un appui long du doigt pose toute la pile")
	await toucher(atelier()._piles.get_child(-1), 0.8, true)
	verifier(atelier().compte() == {"bois": 39}, "un appui long sur une pièce reprend toutes ses semblables")
	# fabriquer une partie de la pile : le reste demeure posé
	atelier().vider()
	atelier().poser_pile("silex")
	verifier(atelier().pieces_prises({"cout": {"silex": 2}}, 2) == {0: 4}, "une recette prend dans la pile ce qu'il lui faut")
	root.get_node("Technologies").etats["taille_silex"]["etat"] = "maitrisee"
	atelier().maj()
	verifier(not atelier().choix.is_empty() and atelier().choix[0]["fois"] == 6, "six silex en pile proposent un lot de six")
	atelier().combiner(0)
	await create_timer(1.0).timeout
	verifier(E.quantite("silex") == 0 and p.hud.pieces_atelier.size() == 1 and p.hud.pieces_atelier[0].get("n", 1) >= 6, "un gros lot fabriqué se pose en une seule pile")
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(echecs)
