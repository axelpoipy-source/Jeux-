extends SceneTree
## Ce que l'image demande à la carte graphique : triangles et traits, couche par couche, par ses yeux et vu de haut (Axel, 02/01/2027).
## xvfb-run -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 -s tests/mesure_dessin.gd -- [palier=2] [graine=7] [case=-33,12] [images=dossier] [pareil=1]
## pareil=1 : rien ne manque à l'image ? La même image figée, avec tout ce que touffes_3d.gd et decor_3d.gd laissent de côté.


func _initialize() -> void:
	var a := {"palier": "2", "graine": "7", "case": "-780,300", "images": "", "pareil": ""}
	for x in OS.get_cmdline_user_args():
		a[x.get_slice("=", 0)] = x.get_slice("=", 1)
	RenderingServer.render_loop_enabled = false         # rien à voir pendant l'attente ; demande --fixed-fps
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://mesure_dessin.json"
	etat.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(int(a["graine"]))
	p.hud.fermer_panneau()
	etat.creatif = true
	etat.temps_jeu = 0.5 * float(etat._tribu()["duree_jour_s"])
	var v: Node3D = p.vue3d
	v.regler_la_qualite(int(a["palier"]))
	v.fige_la_qualite = true
	var c: PackedStringArray = a["case"].split(",")
	p.humain.position = Vector2(int(c[0]), int(c[1])) * 16.0
	p.monde.suivre(p.humain.position, true)
	var n := 0
	while n < 2500 and (n < 300 or not v.complet()):
		await process_frame
		n += 1
	for oeil in ["haut", "yeux"]:
		v.regard.choisir_yeux(oeil == "yeux")
		for lacet in [0.0, 1.6, 3.1]:
			v.lacet = lacet
			for i in 150 if a["pareil"] == "" else 3:      # juste après un demi-tour : le moment où quelque chose manquerait
				await process_frame
			if a["pareil"] != "":
				await _comparer(v, "%s %.1f" % [oeil, lacet], a["images"])
				continue
			RenderingServer.render_loop_enabled = true
			paused = true
			var tout := await _compter()
			if a["images"] != "":
				root.get_texture().get_image().save_png("%s/%s_%d.png" % [a["images"], oeil, int(lacet * 10)])
			var dit := "%s %.1f : %7.0f milliers de triangles, %4d traits |" % [oeil, lacet, tout.x / 1000.0, tout.y]
			for g in _couches(v):
				var l: Array = g[1].filter(func(m): return is_instance_valid(m) and m.visible)
				for m in l:
					m.visible = false
				var r := await _compter()
				for m in l:
					m.visible = true
				dit += " %s %.0f/%d" % [g[0], (tout.x - r.x) / 1000.0, tout.y - r.y]
			print(dit)
			paused = false
			RenderingServer.render_loop_enabled = false
	quit()


func _comparer(v: Node3D, quoi: String, dossier: String) -> void:
	RenderingServer.render_loop_enabled = true
	paused = true
	Engine.time_scale = 0.0                 # le vent s'arrête aussi
	var vues := []
	for passe in 3:                         # telle quelle, encore une fois (le bruit), puis avec tout
		if passe == 2:
			v.touffes.visible = false
			for t in v._terrains.values():
				if not is_instance_valid(t.get("tapis")):
					continue
				for loin in [false, true]:
					var part: float = t.tapis.part_de_loin(v.camera.global_position) if loin else lerpf(float(v.conf["tapis"]["part_min"]), 1.0, v.brins)
					for x in t.tapis._loin if loin else t.tapis._fines:
						var mm := MultiMesh.new()
						mm.transform_format = MultiMesh.TRANSFORM_3D
						mm.use_colors = true
						mm.use_custom_data = true
						mm.mesh = v.maillage(x[0])
						mm.instance_count = x[1].size() / 20
						mm.buffer = x[1]
						mm.visible_instance_count = ceili(mm.instance_count * part)
						var mi := MultiMeshInstance3D.new()
						mi.multimesh = mm
						mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						mi.add_to_group("tout_dessiner")
						t.add_child(mi)
			for l in v.decor._traits.values():
				if l[6] != null:
					l[6].visible = l[6].get_meta("combien", 0) > 0
		for i in 4:
			await process_frame
		vues.append(root.get_texture().get_image())
	if dossier != "":
		vues[0].save_png("%s/%s_a.png" % [dossier, quoi.replace(" ", "_")])
		vues[2].save_png("%s/%s_b.png" % [dossier, quoi.replace(" ", "_")])
	var ecarts := []
	for k in [1, 2]:
		var x: PackedByteArray = vues[0].get_data()
		var y: PackedByteArray = vues[k].get_data()
		var n := 0
		var pire := 0
		for i in x.size():
			if x[i] != y[i]:
				n += 1
				pire = maxi(pire, absi(x[i] - y[i]))
		ecarts.append("%.4f %% (au pire %d)" % [100.0 * n / x.size(), pire])
	print("%s : deux fois la même image %s ; contre tout dessiner %s" % [quoi, ecarts[0], ecarts[1]])
	get_nodes_in_group("tout_dessiner").map(func(m): m.free())
	v.touffes.visible = true
	v.decor._tries.clear()
	Engine.time_scale = 1.0
	paused = false
	RenderingServer.render_loop_enabled = false


func _compter() -> Vector2i:
	for i in 3:
		await process_frame
	return Vector2i(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))


func _couches(v: Node3D) -> Array:
	var d := {"herbe": [], "herbe_loin": [], "tapis": [], "tapis_loin": [], "sol": []}
	for t in v._terrains.values():
		for mi in t.get_children():
			if mi.is_in_group("herbe_3d"):
				d["herbe_loin" if mi.has_meta("loin") else "herbe"].append(mi)
			elif mi is MeshInstance3D:
				d["sol"].append(mi)
	for nom in v.touffes._traits:
		d["tapis_loin" if nom.ends_with("_loin") else "tapis"].append(v.touffes._traits[nom])
	var noms := ["près", "moyen", "loin", "ombre", "ombre_loin", "horizon", "autour"]
	for l in v.decor._traits.values():
		for k in l.size():
			if l[k] != null:
				if not d.has("décor " + noms[k]):
					d["décor " + noms[k]] = []
				d["décor " + noms[k]].append(l[k])
	var r := []
	for k in d:
		r.append([k, d[k]])
	return r
