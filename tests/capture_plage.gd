extends SceneTree
## Plages et vagues de la mer, en relief (Axel, 02/01/2027 : « il faut des vagues sur la mer et des plages »).
## xvfb-run -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 -s tests/capture_plage.gd -- \
##   dossier graine "x,zoom,jour,lacet,plongée[,n,pas]" ["…" …]
## x : mètres de la ligne d'eau (négatif : à terre) ; lacet 0 : face à la mer ; n images, une toutes les « pas » soixantièmes
## de seconde (film). PLAGE=3 : la quatrième plage trouvée depuis le départ, la plus large par défaut. METEO=orage. VIEUX=7 : un
## monde d'avant les plages.

var _p: Node


func _plages(g) -> Array:
	var res := []
	for k in 6000:
		var p: Vector2 = g.depart + Vector2.from_angle(k * 2.4) * sqrt(k) * 260.0
		for e in 4:
			var v: Vector3 = g.au_large(p.x, p.y)
			if absf(v.z) > 60.0:
				break
			p += Vector2(v.x, v.y) * -v.z * g.case_u
			if absf(g.au_large(p.x, p.y).z) < 0.2:
				var loin: Vector3 = g.au_large(p.x + v.x * 480.0, p.y + v.y * 480.0)
				if loin.z > 20.0 and g.reseau.lire(p.x, p.y).x < -6.0 and res.all(func(q): return q[0].distance_to(p) > 1200.0):
					res.append([p, Vector2(v.x, v.y), g.largeur_plage(p.x, p.y) if not g._plage.is_empty() else 0.0])
				break
		if res.size() >= 12:
			break
	return res


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://capture_plage.json"
	etat.effacer_sauvegarde()
	if OS.get_environment("VIEUX") != "":
		etat.version_neuve = int(OS.get_environment("VIEUX"))
	_p = load("res://scenes/carte.tscn").instantiate()
	_p.forcer_3d = true
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(int(a[1]))
	for i in 4:
		await process_frame
	_p.hud.fermer_panneau()
	etat.creatif = true
	for x in [_p.hud, _p.get("guide")]:
		if x is CanvasLayer or x is CanvasItem:
			x.visible = false
	if OS.get_environment("PALIER") != "":
		_p.vue3d.regler_la_qualite(int(OS.get_environment("PALIER")))
	if OS.get_environment("METEO") != "":
		etat.monde_creatif["temps"] = OS.get_environment("METEO")
	var l := _plages(_p.monde.gen)
	if OS.get_environment("PLAGE") == "":
		l.sort_custom(func(x, y): return x[2] > y[2])
	var b: Array = l[int(OS.get_environment("PLAGE"))]
	print("plage en ", b[0], ", large de ", b[2], " m ; ", l.map(func(x): return roundi(x[2])))
	for k in range(2, a.size()):
		var v := a[k].split_floats(",")
		_p.humain.annuler()
		_p.humain.position = b[0] + b[1] * v[0] * 16.0
		_p.monde.suivre(_p.monde.point_vu(), true)
		_p._cadrer()
		_p._zoom_cible = v[1]
		etat.temps_jeu = v[2] * float(etat._tribu()["duree_jour_s"])
		_p.vue3d.lacet = atan2(-b[1].x, -b[1].y) + deg_to_rad(v[3])
		_p.vue3d.plongee = deg_to_rad(v[4])
		RenderingServer.render_loop_enabled = false
		var n := 0
		while n < 1500 and (n < 90 or not _p.vue3d.complet()):
			await process_frame
			n += 1
		var combien := int(v[5]) if v.size() > 5 else 1
		for e in combien:
			for i in (int(v[6]) - 1 if e > 0 else 0):
				await process_frame
			RenderingServer.render_loop_enabled = true
			for i in (4 if e == 0 else 1):
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/plage%d_%03d.png" % [a[0], k - 2, e])
			RenderingServer.render_loop_enabled = false
		print("vue ", k - 2, " : ", n, " images, triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
