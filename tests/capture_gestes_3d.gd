extends SceneTree
## Les gestes et les outils en main dans le vrai jeu en 3D : une planche, une ligne par outil, quatre instants du geste.
## xvfb-run -s "-screen 0 960x540x24" godot --fixed-fps 60 --resolution 960x540 --path . --rendering-driver opengl3 \
##   -s tests/capture_gestes_3d.gd -- planche.png [graine] [mots…]
## Le dessin est coupé entre les images (demande --fixed-fps, sans particules GPU).

const CAS := [["hache_polie", "abattre", 0], ["pic_andouiller", "miner_pic_pierre", 40], ["percuteur", "miner_pic_pierre", 200], ["biface", "abattre", 0], ["lance", "lancer", 30],
	["arc", "lancer", 60], ["propulseur", "lancer", 60], ["harpon", "pecher", 30], ["filet", "pecher", 60], ["batee", "laver", 20], ["faucille", "cueillir", 0], ["panier", "cueillir", 40],
	["baton_fouir", "degager", 20], ["houe", "becher", 20], ["", "cueillir_haut", 0], ["", "action", 40], ["", "boire", 40], ["", "tailler", 40], ["", "batir", 0], ["", "dormir", 0], ["torche", "", 0], ["torche", "marche", 0], ["hotte", "", 180], ["lance", "", 40]]
const COTE := 300


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://capture_gestes_3d.json"
	etat.effacer_sauvegarde()
	root.get_node("Donnees").vue3d["rayon_lointain"] = 1       # le paysage du fond ne sert pas ici
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(int(a[1]) if a.size() > 1 else 42)
	for i in 4:
		await process_frame
	p.hud.fermer_panneau()
	for x in [p.hud, p.get("guide")]:
		if x is CanvasLayer or x is CanvasItem:
			x.visible = false
	var h: Node = p.humain
	h.position += Vector2(0, 150)
	for x in p.monde.autour(h.position, 60.0):
		p.monde.retirer_objet(x)
	p.monde.suivre(h.position, true)
	p._zoom_cible = 3.0
	etat.temps_jeu = 0.42 * float(etat._tribu()["duree_jour_s"])
	p.vue3d.plongee = deg_to_rad(16)
	p.vue3d.lacet = 0.0
	var n := 0
	while n < 900 and (n < 90 or not p.vue3d.complet()):
		await process_frame
		n += 1
	var cas := CAS.filter(func(c): return a.size() < 3 or Array(a.slice(2)).any(func(m): return m in str(c[0]) + "_" + str(c[1])))
	var im := Image.create(COTE * 8, COTE * ceili(cas.size() / 2.0), false, Image.FORMAT_RGB8)
	for k in cas.size():
		var c: Array = cas[k]
		for e in etat.equipement.keys():
			etat.desequiper(e)
		if c[0] != "":
			etat.ajouter({c[0]: 1})
			etat.equipement[etat.case_main] = c[0]
		var cap := Vector2.from_angle(deg_to_rad(c[2]))
		Input.action_release("droite")
		h.annuler()
		for i in 40:
			await process_frame
		var duree := 3.2
		if c[1] == "marche":
			Input.action_press("droite")
		elif c[1] != "":
			h.geste(duree, func(): pass, h.position + cap * 22.0, c[1])
		for q in 4:
			for i in 26 + 9 * q:
				await process_frame
			RenderingServer.render_loop_enabled = true
			await process_frame
			await RenderingServer.frame_post_draw
			var t := root.get_texture().get_image()
			t.convert(Image.FORMAT_RGB8)
			im.blit_rect(t, Rect2i(t.get_width() / 2 - COTE / 2, t.get_height() / 2 - COTE / 2 - 10, COTE, COTE), Vector2i(COTE * (q + 4 * (k % 2)), COTE * (k / 2)))
			RenderingServer.render_loop_enabled = false
	im.save_png(a[0])
	quit()
