extends SceneTree
## Captures de la repousse (validation visuelle, 23/12) : un coin avant, juste après avoir tout ramassé, puis
## trois jours plus tard, en revenant.
## Usage (avec un affichage, ex. xvfb-run) : godot --path . -s tests/capture_repousse.gd -- dossier [largeur hauteur]

var _dos := "user://captures_repousse"


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dos = a[0]
	DirAccess.make_dir_recursive_absolute(_dos)
	DisplayServer.window_set_size(Vector2i(int(a[1]), int(a[2])) if a.size() > 2 else Vector2i(1920, 1080))
	var E: Node = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_capture_repousse.json"
	E.effacer_sauvegarde()
	E.regler_option("guide", false)
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	await _images(3)
	p.nouvelle_partie(7)
	await _images(10)
	p.hud.fermer_panneau()
	var ici: Vector2 = p.humain.position + Vector2(150, 60)
	p.humain.position = ici
	await _images(15)
	_image("1_avant")
	var pris := 0
	for o in p.monde.autour(ici, 260.0):
		if o.def.get("action", "") in ["ramasser", "cueillir"] and o.est_interactif():
			E.inventaire.clear()
			o.agir(p.humain.membre_id)
			pris += 1
	E.inventaire.clear()
	await _images(15)
	_image("2_ramasse")
	E.temps_jeu += 3 * 360.0
	p.humain.position = ici + Vector2(900, 0)
	p.monde.suivre(p.humain.position, true)
	await _images(5)
	for i in 8000:
		p.monde.repousse.avancer()
	p.humain.position = ici
	p.monde.suivre(ici, true)
	await _images(15)
	_image("3_trois_jours")
	var revenus := 0
	for h in p.monde.repousse.fiches:
		revenus += 0 if p.monde.repousse.attend(p.monde.repousse.fiches[h]) else 1
	print("ramassés %d, revenus %d" % [pris, revenus])
	quit()


func _images(n: int) -> void:
	for i in n:
		await process_frame


func _image(nom: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_dos, nom])
