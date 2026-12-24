extends SceneTree
## Devant la porte de chez soi, la touche d'action tenue un peu trop longtemps fait entrer quand même au
## relâché (critique du 24/12) ; si elle a servi à ramasser, on reste dehors. Devant une grotte, un appui
## long ne fait toujours que ramasser. Le temps se compte en secondes de jeu.
## Usage : godot --headless --path . --fixed-fps 60 -s tests/test_appui_porte.gd

var _partie: Node
var _ok := true


func _initialize() -> void:
	var etat := root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://sauvegarde_appui_porte_test.json"
	etat.effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer()


func _verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	_ok = _ok and cond


func _attendre(s: float) -> void:
	var t := 0.0
	while t < s:
		await process_frame
		t += _partie.get_process_delta_time()


## Fait place nette, pose l'objet et met le personnage à sa porte.
func _planter(id: String, ecart := 0.0) -> Node:
	var k: Node = _partie.monde
	var h: Node2D = _partie.humain
	var p: Vector2 = k.gen.depart
	for passe in 3:      # un bâtiment ôté laisse un ballot : on repasse
		for o in k.autour(p, 130.0):
			k.retirer_objet(o)
	var o: Node = k.placer_objet(id, p)
	h.annuler()
	h.position = p + Vector2(0, ecart if ecart > 0.0 else o.rayon_solide + 14.0)
	await _attendre(0.5)
	var vu: Node = _partie.objet_a_portee(h)
	_verifier(vu == o, "%s sous la main%s" % [id, "" if vu == o or vu == null else " (gêné par %s)" % vu.def["id"]])
	return o


func _tenir(s: float) -> void:
	for appuyee in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_SPACE
		e.keycode = KEY_SPACE
		e.pressed = appuyee
		Input.parse_input_event(e)
		await _attendre(s if appuyee else 1.5)


func _jouer() -> void:
	for i in 3:
		await process_frame
	_partie.nouvelle_partie(7)
	for i in 5:
		await process_frame
	_partie.hud.fermer_panneau()
	var k: Node = _partie.monde
	var h: Node2D = _partie.humain
	for duree in [0.1, 0.9, 2.0]:
		await _planter("abri_branches")
		await _tenir(duree)
		_verifier(k.dedans(h.position), "appui de %.1f s à la porte de l'abri : on entre" % duree)
		if k.dedans(h.position):
			_partie.interieurs.sortir()
			await _attendre(1.5)
	await _planter("abri_branches")
	k.placer_objet("silex_sol", h.position + Vector2(24, 12))
	await _tenir(2.5)
	_verifier(not k.dedans(h.position), "appui long qui ramasse : on reste dehors")
	_verifier(root.get_node("Etat").quantite("silex") > 0, "le silex est dans le sac")
	var g: Node = await _planter("grotte", 30.0)
	await _tenir(2.0)
	_verifier(not k.dedans(h.position) and h.position.distance_to(g.position) < 120.0, "appui long devant une grotte : on n'entre pas")
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
