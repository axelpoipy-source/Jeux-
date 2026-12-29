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
	var suit := ""
	for k in range(3, a.size() - 1):
		if a[k].begins_with("suit="):
			suit = a[k].trim_prefix("suit=")          # la caméra suit la bête de cette sorte la plus proche
		else:
			actes.append(a[k].split_floats(","))
	if v.size() > 5:
		_couloir(p, v[5], actes)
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
	if suit != "":
		var pres := INF
		for o in p.monde._tous():
			if "def" in o and o.def["id"] == suit and o.visible and o.position.distance_to(p.humain.position) < pres:
				pres = o.position.distance_to(p.humain.position)
				p.vue3d.regarde = o
		print("res:// suit ", suit, " à ", pres)
		for k in 40:
			await process_frame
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
				var cap := Vector2.from_angle(deg_to_rad(q[1]))
				if q[1] < -900.0 and p.vue3d.regarde != null:         # -999 : droit sur la bête suivie
					cap = p.humain.position.direction_to(p.vue3d.regarde.position)
				p.humain._marcher(cap, 1.0 / 30.0)
			else:
				p.humain.sprite.play("idle")
			p.vue3d.lacet = lerp_angle(p.vue3d.lacet, deg_to_rad(q[3]), 0.035)
			if i >= de - 2 and DisplayServer.get_name() != "headless":
				RenderingServer.render_loop_enabled = true
			for d in p.vue3d.find_children("*", "Sprite3D", true, false):      # les choses encore sans modèle ne se montrent pas
				d.scale = Vector3.ONE * 0.001
			await process_frame
			if i >= de and DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [a[0], i], 0.92)
			i += 1
			if i % 15 == 0 and p.vue3d.regarde != null:
				var r = p.vue3d.regarde
				var ac = p.vue3d._acteurs.get(r.get_instance_id())
				print("res:// ", i, " héros ", p.humain.position.round(), " bête ", r.position.round(), " ", r.sprite.animation, " peur ", r._peur, " vue ", [ac._ici.round(), snappedf(ac._vit, 0.1), snappedf(ac._tourne, 0.1), ac._joueur.current_animation] if ac != null else null, " caméra ", p.vue3d._suivi.round())
	quit()


## Un couloir dégagé de long unités, sans arbre ni eau, et rien entre lui et la caméra : on y place le héros.
func _couloir(p: Node, long: float, actes: Array) -> void:
	var o: Vector2 = p.humain.position
	var mieux := INF
	var ou := o
	var cap := 0.0
	for k in 260:
		var de: Vector2 = o + Vector2.from_angle(k * 2.4) * sqrt(k) * 26.0
		if p.monde.eau_bloque(de) or p.monde.eau_a(de) != 0:
			continue
		for j in 12:
			var d := Vector2.from_angle(j * TAU / 12)
			var gene := 0.0
			var pas := 0.0
			while pas <= long:
				var q := de + d * pas
				if p.monde.eau_a(q) != 0:
					gene += 50.0
				for x in p.monde.autour(q, 26.0):
					gene += 6.0 if x.emprise() > 0.0 else 0.15
				var cote := q + d.orthogonal() * -70.0
				for x in p.monde.autour(cote, 45.0):
					gene += 3.0 if x.emprise() > 0.0 else 0.05
				pas += 24.0
			if gene < mieux:
				mieux = gene
				ou = de
				cap = j * TAU / 12
	p.humain.position = ou
	p.monde.suivre(ou, true)
	p._cadrer()
	for q in actes:                    # les caps et les vues se comptent à partir du couloir
		q[1] += rad_to_deg(cap)
		q[3] -= rad_to_deg(cap)
	print("res:// couloir ", ou - o, " cap ", rad_to_deg(cap), " gêne ", mieux)
