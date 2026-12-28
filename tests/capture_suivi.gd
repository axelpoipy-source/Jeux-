extends SceneTree
## Captures de la question des statistiques (avant la première partie) et de sa tuile dans les Réglages.
## Usage : xvfb-run godot --path . -s tests/capture_suivi.gd -- dossier largeur hauteur [doigt]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	DisplayServer.window_set_size(Vector2i(int(a[1]), int(a[2])))
	var E := root.get_node("Etat")
	var S := root.get_node("Suivi")
	await process_frame
	E._lire_reglages()
	E.options.erase("stats")
	S.fichier = "user://suivi_capture.json"
	S.joueur = ""
	S.fiches = {}
	S.attente = []
	root.get_node("Donnees").suivi["adresse"] = "http://127.0.0.1:9"      # rien ne part
	S.forcer = true
	var p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	for i in 5:
		await process_frame
	if a.size() > 3:
		p.hud._barre_tactile = true
	p.accueil = true
	p.ouvrir_creation(11)
	await process_frame
	var c = p.creation
	c._recit.passer()
	while not c._recit._demarrer.visible:
		await process_frame
	c._recit._demarrer.pressed.emit()
	while c._panneau == null:
		await process_frame
	c.commencer()
	await create_timer(1.5).timeout
	await _photo(a[0] + "/question.png")
	c._panneau.find_child("Oui", true, false).pressed.emit()
	while not p.hud.visible or p.creation != null:
		await process_frame
	p.hud._ouvrir("menu")
	await create_timer(1.5).timeout
	await _photo(a[0] + "/reglages.png")
	E.options.erase("stats")
	E._sauver_reglages()
	quit()


func _photo(chemin: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(chemin)
