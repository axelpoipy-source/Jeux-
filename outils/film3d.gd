extends SceneTree
## Un petit film du vrai jeu en 3D : le héros part au pas, trottine, court, s'arrête. À lancer en plusieurs parts à la fois :
## chacune rejoue tout et n'enregistre que ses images. Le dessin est coupé entre-temps (demande --fixed-fps 30).
##   … -s outils/film3d.gd -- dossier graine "dx,dy,zoom,heure,plongée" "duree,cap,court[,lacet voulu]" … part/parts

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://film_3d.json"
	etat.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(int(a[1]))
	for i in 4:
		await process_frame
	p.hud.fermer_panneau()
	for x in [p.hud, p.get("guide")]:
		if x is CanvasLayer or x is CanvasItem:
			x.visible = false
	var v := a[2].split_floats(",")
	p.humain.position += Vector2(v[0], v[1])
	p.monde.suivre(p.humain.position, true)
	p._cadrer()
	p._zoom_cible = v[2]
	etat.temps_jeu = v[3] * float(etat._tribu()["duree_jour_s"])
	p.vue3d.plongee = deg_to_rad(v[4])
	var actes: Array = []
	for k in range(3, a.size() - 1):
		actes.append(a[k].split_floats(","))
	p.vue3d.lacet = deg_to_rad(actes[0][3])
	var part := a[a.size() - 1].split("/")
	var n := 0
	while n < 900 and (n < 90 or not p.vue3d.complet()):
		await process_frame
		n += 1
	var total := 0
	for q in actes:
		total += int(q[0] * 30)
	var de := total * int(part[0]) / int(part[1])
	var fin := total * (int(part[0]) + 1) / int(part[1])
	var i := 0
	var t := 0.0
	for q in actes:
		for _k in int(q[0] * 30):
			if i >= fin:
				quit()
				return
			if q[2] >= 0.0:
				p.humain.court = q[2] > 0.5
				p.humain._dernier_pas = Time.get_ticks_msec()
				p.humain._marcher(Vector2.from_angle(deg_to_rad(q[1])), 1.0 / 30.0)
			else:
				p.humain.sprite.play("idle")
			p.vue3d.lacet = lerp_angle(p.vue3d.lacet, deg_to_rad(q[3]), 0.035)
			if i >= de - 2:
				RenderingServer.render_loop_enabled = true
			for d in p.vue3d.find_children("*", "Sprite3D", true, false):      # les choses encore sans modèle ne se montrent pas
				d.scale = Vector3.ONE * 0.001
			await process_frame
			if i >= de:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [a[0], i], 0.92)
			i += 1
	quit()
