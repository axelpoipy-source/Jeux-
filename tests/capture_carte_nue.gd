extends SceneTree
## La carte en 3D à nu (demande d'Axel, 30/12) : le relief, les sols et l'eau seuls, sans rien de posé dessus ni interface.
## xvfb-run -s "-screen 0 1920x1080x24" godot --fixed-fps 60 --resolution 1920x1080 --path . --rendering-driver opengl3 \
##   -s tests/capture_carte_nue.gd -- dossier graine rayon [monts|falaise] [plein] "dx,dy,distance,lacet,plongée" ["…"]
## dx, dy : du départ au point visé (mètres) ; distance : de l'œil au sol (mètres) ; angles en degrés.


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false          # demande --fixed-fps, sans particules GPU
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://capture_carte_nue.json"
	etat.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(int(a[1]))
	p.hud.fermer_panneau()
	for x in [p.hud, p.get("guide")]:
		if x is CanvasLayer or x is CanvasItem:
			x.visible = false
	etat.temps_jeu = 0.40 * float(etat._tribu()["duree_jour_s"])
	var v: Node = p.vue3d
	v.fige_la_qualite = true
	v.conf["rayon_lointain"] = int(a[2])
	if "monts" in a:                                      # auprès de la première montagne
		var ou := Vector2.INF
		for r in range(40, 700, 12):
			for k in 48:
				var q: Vector2 = p.humain.position + Vector2.from_angle(TAU * k / 48.0) * r * 16.0
				if ou == Vector2.INF and v.altitude(q.x, q.y) > 0.5:
					ou = q
		print("montagne ", ou, " départ ", p.humain.position)
		p.humain.position = ou
		p.monde.suivre(ou, true)
		p._cadrer()
	if "falaise" in a:                                    # au pied de la falaise la plus proche
		var ou := Vector2.INF
		for r in range(30, 900, 6):
			for k in 64:
				var q: Vector2 = p.humain.position + Vector2.from_angle(TAU * k / 64.0) * r * 16.0
				if ou == Vector2.INF and v.carte.gen.monts.lire(q.x, q.y).z > 0.15 and v.monts(q.x, q.y).x < v.monts(q.x, q.y + 40.0).x + 9.0:
					ou = q
		print("falaise ", ou)
		p.humain.position = ou
		p.monde.suivre(ou, true)
		p._cadrer()
	var n := 0
	var t0 := Time.get_ticks_msec()
	while n < 6000 and (n < 60 or not v.complet()) and Time.get_ticks_msec() - t0 < 70000:
		await process_frame
		n += 1
	print("morceaux ", v._terrains.size(), " prêts ", v._terrains.values().filter(func(t): return t.pret).size(), " en ", Time.get_ticks_msec() - t0, " ms")
	p.process_mode = Node.PROCESS_MODE_DISABLED
	for x in (v.get_children() if not "plein" in a else []):
		if x is Node3D and not (x is Camera3D or x is Light3D or x is WorldEnvironment) and not x in v._terrains.values():
			x.visible = false
	for t in (v._terrains.values() if not "plein" in a else []):
		for x in t.get_children():
			var sol: bool = x is MeshInstance3D and x.mesh is ArrayMesh and x.mesh.get_surface_count() > 0 and x.mesh.surface_get_material(0) in [v.matiere("sol_monde"), v.matiere("eau")]
			x.visible = sol
	v._env.fog_density *= 0.12
	v.camera.far = 3000.0
	var ici: Vector2 = p.humain.position
	for k in range(3, a.size()):
		if a[k] in ["monts", "falaise", "plein"]:
			continue
		var q := a[k].split_floats(",")
		var but: Vector3 = v.vers3(ici + Vector2(q[0], q[1]) * 16.0)
		var b := Basis(Vector3.UP, deg_to_rad(q[3])) * Basis(Vector3.RIGHT, -deg_to_rad(q[4]))
		v.camera.global_transform = Transform3D(b, but + b.z * q[2])
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(a[0].path_join("nue_%d.png" % (k - 3)))
		RenderingServer.render_loop_enabled = false
	quit()
