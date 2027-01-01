extends SceneTree
## Captures de l'intérieur des grands bâtiments, étage par étage (scripts/etages.gd).
## xvfb-run -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 --resolution 1280x720 \
##   -s tests/capture_etages.gd -- dossier "tour_jardin:1:0,-8[,zoom,heure,lacet,plongée]" …
## étage, puis place du personnage en mètres depuis la porte (x à droite, y négatif vers le fond). « tous » : chaque plan, à son milieu.
## NU=1 : sans l'interface ; FENETRE=ascenseur : cette fenêtre ouverte ; GENS=1 : avec ceux qui y vivent.
## Le dessin est coupé pendant l'attente (render_loop_enabled) : demande --fixed-fps, et sans particules GPU.

var _p: Node


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://capture_etages.json"
	etat.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	_p.forcer_3d = true
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(7)
	for i in 4:
		await process_frame
	_p.hud.fermer_panneau()
	if OS.get_environment("NU") != "":
		for x in [_p.hud, _p.get("guide")]:
			if x is CanvasLayer or x is CanvasItem:
				x.visible = false
	etat.creatif = OS.get_environment("GENS") != ""
	var depart: Vector2 = _p.humain.position
	var conf: Dictionary = root.get_node("Donnees").plans_interieurs
	var vues := Array(a.slice(1))
	if vues == ["tous"]:
		vues = []
		for b in conf["batiments"]:
			for k in conf["batiments"][b]["etages"].size():
				vues.append("%s:%d" % [b, k])
	var poses := {}
	for v in vues:
		var s: PackedStringArray = v.split(":")
		if not poses.has(s[0]):
			poses[s[0]] = _p.monde.placer_objet(s[0], depart + Vector2(400 + 300 * poses.size(), -200))
			_p.interieurs.ouvrir(poses[s[0]])
		var rang: int = _p.interieurs.etages.niveaux(poses[s[0]].piece)[int(s[1])]
		var c: Dictionary = _p.monde.gen.plan(rang)
		var n := s[2].split_floats(",") if s.size() > 2 else PackedFloat64Array([0, -float(c["hauteur"]) / 32.0])
		_p.humain.position = _p.monde.gen.porte(rang) + Vector2(n[0], n[1]) * 16.0
		_p.monde.arriver(_p.humain.position)
		_p._cadrer()
		_p._zoom_cible = n[2] if n.size() > 2 else 3.0
		_p._zoom = _p._zoom_cible
		etat.temps_jeu = (n[3] if n.size() > 3 else 0.5) * float(etat._tribu()["duree_jour_s"])
		_p.vue3d.lacet = deg_to_rad(n[4] if n.size() > 4 else 0.0)
		_p.vue3d.plongee = deg_to_rad(n[5] if n.size() > 5 else 50.0)
		var t0 := Time.get_ticks_msec()
		for i in (400 if etat.creatif else 40):
			await process_frame
		if OS.get_environment("FENETRE") != "":
			_p.hud._ouvrir(OS.get_environment("FENETRE"))
			for i in 60:
				await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var f := "%s/%s_%s.png" % [a[0], s[0], s[1]]
		var k := 1
		while FileAccess.file_exists(f):
			k += 1
			f = "%s/%s_%s_%d.png" % [a[0], s[0], s[1], k]
		root.get_texture().get_image().save_png(f)
		print("%s : %d ms, triangles %d, tracés %d" % [f.get_file(), Time.get_ticks_msec() - t0, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		RenderingServer.render_loop_enabled = false
	quit()
