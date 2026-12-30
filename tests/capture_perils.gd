extends SceneTree
## Images des dangers de la cité (data/perils.json) : incendie, crue, digue, maladie, hiver, leurs fenêtres.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s tests/capture_perils.gd -- dossier [tactile] [graine] [crue | seaux]
## « film » (avec « crue » et --fixed-fps 30) : l'orage, la montée, le plus haut.
## « seaux » (avec --fixed-fps 30) : la chaîne de seaux, une image par vue, à monter avec ffmpeg.
## « crue » : seulement l'eau et la digue (le reste sinon) ; les deux peuvent tourner en même temps.

const PAS := 1.0 / 360.0

const Aide := preload("res://tests/aide_cite.gd")
var _partie: Node
var _dossier := "/tmp"
var _tactile := false
var _graine := 20


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	_tactile = "tactile" in args
	if args.size() > 2 and args[2].is_valid_int():
		_graine = int(args[2])
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_perils_%s_%s.json" % [_tactile, "crue" in args]
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	if "vue3d" in args:
		RenderingServer.render_loop_enabled = false
	_jouer.call_deferred()


func images(n: int) -> void:
	for i in n:
		await process_frame


func prendre(nom: String) -> void:
	var v = _partie.vue3d if _partie != null else null
	if v != null and v.active:                 # « vue3d » : rien ne se dessine entre deux images ; on attend que le pays soit posé
		for i in 900:
			if v.complet() and v.a_refaire.is_empty():
				break
			await process_frame
		RenderingServer.render_loop_enabled = true
		await images(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [_dossier, "tel_" if _tactile else "", nom])
	print(nom)
	if v != null:
		RenderingServer.render_loop_enabled = false      # demande --fixed-fps 60


func secondes(n: int) -> void:
	for i in n:
		_partie.monde.cite.perils.compter(PAS)


func maitriser(ids: Array) -> void:
	for id in ids:
		root.get_node("Technologies").etats[id]["etat"] = "maitrisee"
	root.get_node("Technologies").progression_changee.emit()


func batir() -> void:
	var cite: Node = _partie.monde.cite
	for l in cite.lots():
		if not cite.bati(l):
			l["r"] = cite._mieux(l)
			l["v"] = ""
			cite._indexer(l)
			cite._raser(cite.zone_de(l))
			cite._dessiner(l)
	cite._apres_changement()


func aller(p: Vector2) -> void:
	_partie.deplacer_regard(p - _partie.monde.regard, true)


func _jouer() -> void:
	Input.warp_mouse(Vector2(4, 400))
	var etat := root.get_node("Etat")
	await images(3)
	await _partie.nouvelle_partie(_graine)
	await images(5)
	var hud: Node = _partie.hud
	if hud.guide:
		hud.guide.visible = false
		hud.guide.process_mode = Node.PROCESS_MODE_DISABLED
	if _tactile:
		hud._taille_bouton_agir(true)
		hud._taille_barre(true)
	var h: Node2D = _partie.humain
	_partie.monde.placer_objet("feu_tribu", (h.position + Vector2(40, 0)).round())
	_partie.monde.placer_objet("puits", (h.position + Vector2(70, 60)).round())
	etat.gestion_tribu = true
	etat.etat_tribu = 100.0
	maitriser(["agriculture", "poterie", "maison_torchis", "hutte_herbes", "grenier", "puits", "bronze"])
	hud._maj_age()
	var cite: Node = _partie.monde.cite
	await images(3)
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.free()
	cite._attente = 2.0
	await images(20)
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.free()
	cite.set_process(false)
	for d in ["champs", "maisons", "maisons", "champs", "maisons"]:
		Aide.tracer(cite, d, Aide.site(cite, d, Vector2(330, 190), [100, 900]))
	batir()
	etat.cite["population"] = 240.0
	etat.cite["vivres"] = 1500.0
	for id in etat.cite["stock"]:
		etat.cite["stock"][id] = 120.0
	cite._memo.clear()
	var perils: Node = cite.perils
	for i in 300:
		perils._mesurer_des_lots()
	hud.basculer("camp")
	for i in 40:
		cite._suivre_passants()
	await images(60)

	if "crue" in OS.get_cmdline_user_args():
		if perils.possible("crue"):
			perils.commencer("crue")
			secondes(40)
			aller(perils.lieu())
			await images(10)
			hud.basculer("perils")
			await images(6)
			await prendre("4_fenetre_crue")
			hud.fermer_panneau()
			if "film" in OS.get_cmdline_user_args():
				await _filmer_la_crue(perils)
				quit()
				return
			secondes(100)
			await images(90)
			await prendre("5_crue")
			_partie.zoomer(1)
			await images(60)
			await prendre("6_crue_pres")
			_partie.zoomer(-1)
			perils.etat()["actif"] = {}
			batir()
			perils.commencer("crue")
			perils.ordonner("digue")
			secondes(140)
			await images(90)
			await prendre("7_digue")
			perils.etat()["actif"] = {}
		else:
			print("pas de rivière près de cette cité")

		quit()
		return
	etat.reserve["seau"] = 16
	perils.commencer("incendie")
	secondes(40)
	aller(perils.lieu())
	if "seaux" in OS.get_cmdline_user_args():
		await _filmer(perils)
		quit()
		return
	await images(90)
	await prendre("1_incendie")
	hud.basculer("perils")
	await images(6)
	await prendre("2_fenetre_incendie")
	hud.fermer_panneau()
	secondes(300)
	await images(60)
	await prendre("3_ruines")

	perils.commencer("maladie")
	secondes(360)
	aller(cite._pos(cite.lots().filter(func(l): return l["t"] == "maisons")[4]))
	await images(60)
	await prendre("8_maladie")
	hud.basculer("perils")
	await images(6)
	await prendre("9_fenetre_maladie")
	hud.fermer_panneau()
	perils.etat()["actif"] = {}
	perils.commencer("hiver")
	secondes(10)
	hud.basculer("perils")
	await images(6)
	await prendre("10_fenetre_hiver")
	hud.fermer_panneau()
	perils.etat()["actif"] = {}
	_partie.fermer_vue_haute()
	perils.commencer("incendie")
	secondes(60)
	var l: Dictionary = perils._lot(int(perils.actif()["feux"][0]["k"]))
	h.position = cite._pos(l) + Vector2(0, 30)
	await images(120)
	await prendre("11_a_pied")
	quit()


func _filmer(perils: Node) -> void:
	_partie.hud._couper_alerte()
	_partie.hud._alertes.clear()
	for f in perils.actif()["feux"]:           # qu'il dure le temps du film
		f["b"] = 0.35
	perils.ordonner("chaine")
	var saut := 60 if "apercu" in OS.get_cmdline_user_args() else 2       # aperçu : une image sur soixante, le reste sans dessiner
	for n in 480:
		perils.compter(PAS / 30.0)
		RenderingServer.render_loop_enabled = saut == 2 or n % saut == 0      # demande --fixed-fps 60
		if not RenderingServer.render_loop_enabled:
			await process_frame
			continue
		await RenderingServer.frame_post_draw
		if n % saut == 0:
			root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [_dossier, n / 2], 0.92)


func _filmer_la_crue(perils: Node) -> void:
	_partie.hud._couper_alerte()
	_partie.hud._alertes.clear()
	_partie.hud.visible = false
	# la maison menacée qui a le plus de voisines menacées
	var ps: Array = perils.actif()["menaces"].map(func(k): return perils.cite._pos(perils._lot(int(k))))
	var note := func(p: Vector2) -> int: return ps.filter(func(q): return q.distance_to(p) < 130.0).size()
	ps.sort_custom(func(a, b): return note.call(a) > note.call(b))
	aller(ps[0])
	var jour := float(root.get_node("Etat")._tribu()["duree_jour_s"])
	root.get_node("Etat").temps_jeu += fposmod(0.3 - root.get_node("Etat").heure(), 1.0) * jour      # en plein jour
	if "apercu" in OS.get_cmdline_user_args():
		for i in 2:
			secondes([44, 50][i])
			await images(60)
			await prendre("apercu_%d" % i)
		return
	await images(40)
	for n in 600:                              # 6 s d'orage, puis la montée en accéléré
		perils.compter(PAS / 30.0 * (1.0 if n < 150 else 5.0))
		await RenderingServer.frame_post_draw
		if n % 2 == 0:
			root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [_dossier, n / 2], 0.92)
