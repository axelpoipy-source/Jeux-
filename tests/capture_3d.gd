extends SceneTree
## Captures du vrai jeu en 3D (scripts/vue3d/).
## xvfb-run -s "-screen 0 1920x1080x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 -s tests/capture_3d.gd -- \
##   sortie.png graine "dx,dy,zoom,heure,lacet,plongée[,marche_s]" ["…" …]
## dx, dy : écart au départ (unités du monde) ; angles en degrés ; marche_s : le personnage marche ce temps-là vers la droite.
## Le dessin est coupé pendant l'attente (render_loop_enabled) : demande --fixed-fps, et sans particules GPU.

var _p: Node
var _depart: Vector2


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://capture_3d.json"
	etat.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	_p.forcer_3d = true
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(int(a[1]))
	for i in 4:
		await process_frame
	_p.hud.fermer_panneau()
	if a[0].contains("nu"):                    # sans interface
		for x in [_p.hud, _p.get("guide")]:
			if x is CanvasLayer or x is CanvasItem:
				x.visible = false
	_depart = _p.humain.position
	for k in range(2, a.size()):
		var v := a[k].split_floats(",")
		_p.humain.position = _depart + Vector2(v[0], v[1])
		_p.monde.suivre(_p.humain.position, true)
		_p._cadrer()
		_p._zoom_cible = v[2]
		etat.temps_jeu = v[3] * float(etat._tribu()["duree_jour_s"])
		_p.vue3d.lacet = deg_to_rad(v[4])
		_p.vue3d.plongee = deg_to_rad(v[5])
		var t0 := Time.get_ticks_msec()
		var n := 0
		while n < 1500 and (n < 90 or not _p.vue3d.complet()):
			await process_frame
			n += 1
		if v.size() > 6:
			for i in int(v[6] * 60):
				_p.humain._marcher(Vector2.RIGHT, 1.0 / 60.0)
				await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(a[0].replace(".png", "%d.png" % (k - 2)))
		print("vue ", k - 2, " : ", n, " images, ", Time.get_ticks_msec() - t0, " ms, triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), ", tracés ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		RenderingServer.render_loop_enabled = false
	quit()
