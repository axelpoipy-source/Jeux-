extends SceneTree
## Images de la cité (data/cite.json) : sa naissance, la vue d'en haut, un quartier qu'on trace, la
## fenêtre des métiers, puis la ville qui a grandi, vue d'en haut et à pied.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s tests/capture_cite.gd -- dossier [tactile] [graine]

const Aide := preload("res://tests/aide_cite.gd")
var _partie: Node
var _dossier := "/tmp"
var _tactile := false
var _graine := 7


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	_tactile = "tactile" in args
	if args.size() > 2:
		_graine = int(args[2])
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_cite_%s.json" % _tactile
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred()


func images(n: int) -> void:
	for i in n:
		await process_frame


func prendre(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [_dossier, "tel_" if _tactile else "", nom])
	print(nom)


func avancer(jours: float) -> void:
	for i in int(jours * 60.0):
		_partie.monde.cite.compter(1.0 / 60.0)


func maitriser(ids: Array) -> void:
	for id in ids:
		root.get_node("Technologies").etats[id]["etat"] = "maitrisee"
	root.get_node("Technologies").progression_changee.emit()


## Trace les meilleurs terrains autour du feu.
func quartier(type: String, taille: Vector2) -> void:
	var cite: Node = _partie.monde.cite
	Aide.tracer(cite, type, Aide.site(cite, type, taille, [150, 900]))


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
	_partie.camp.zone_de_pose({})
	for r in ["batir_hutte_herbes", "batir_four_potier", "batir_puits", "batir_tas_bois"]:
		var rec: Dictionary = _partie.camp.recette(r)
		var p: Vector2 = _partie.camp.proposer_place(rec)
		if not is_nan(p.x):
			_partie.monde.placer_objet(rec["place_objet"], p)
	etat.gestion_tribu = true
	etat.etat_tribu = 100.0
	maitriser(["agriculture", "poterie", "maison_torchis", "hutte_herbes", "grenier", "puits", "bronze"])
	hud._maj_age()
	var cite: Node = _partie.monde.cite
	await images(3)
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.free()
	cite._attente = 2.0
	await images(45)
	await prendre("1_naissance")
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.queue_free()
	avancer(1.5)
	hud.basculer("camp")
	await images(30)
	await prendre("2_vue_d_en_haut")
	hud.vue_cite.choisir("maisons")
	var z: Rect2 = Aide.site(cite, "maisons", Vector2(420, 290), [150, 900])
	_partie.deplacer_regard(z.get_center() + Vector2(0, 60) - _partie.monde.regard, true)
	await images(30)
	var t: Transform2D = _partie.monde.get_canvas_transform()
	hud.vue_cite._presser(t * (z.position + Vector2(0, z.size.y * 0.7)))
	for i in 40:                       # une rue en arc, au doigt
		hud.vue_cite._glisser(t * (z.position + z.size * Vector2(i / 39.0, 0.7 - 0.45 * sin(PI * i / 39.0))))
	await images(2)
	await prendre("3_tracer")
	hud.vue_cite._relacher(t * z.end)
	hud.vue_cite.choisir("")
	hud.basculer("metiers")
	await images(4)
	await prendre("4_metiers")
	hud.fermer_panneau()
	quartier("champs", Vector2(330, 180))
	avancer(12.0)
	maitriser(["briques", "ecriture", "irrigation", "araire"])
	quartier("ateliers", Vector2(240, 130))
	quartier("maisons", Vector2(420, 290))
	quartier("champs", Vector2(330, 240))
	avancer(8.0)
	await images(30)
	_partie.deplacer_regard(cite.centre() - _partie.monde.regard, true)
	for i in 60:
		cite._suivre_passants()
	await images(90)
	await prendre("5_ville")
	_partie.zoomer(1)
	await images(30)
	await prendre("6_ville_de_pres")
	print(cite.population(), " habitants, ", cite.places(), " places, ", cite.parole())
	_partie.fermer_vue_haute()
	await images(20)
	var maisons: Array = cite.lots().filter(func(l): return l["t"] == "maisons" and cite.bati(l))
	h.position = cite._pos(maisons[maisons.size() / 2]) + Vector2(0, 10)
	_partie._recadrer()
	await images(30)
	await prendre("7_a_pied")
	hud.basculer("camp")
	await images(30)
	hud.basculer("camp")
	await images(5)
	await prendre("8_grands_batiments")
	quit()
