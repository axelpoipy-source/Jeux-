extends SceneTree
## Images de la force à gérer : la machine à vapeur, son arbre et ses courroies le long des usines, puis la centrale et
## ses lignes, de jour et de nuit, le tracé au doigt et les deux fenêtres.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --fixed-fps 60 --path . --resolution 1920x1080 -s tests/capture_energie.gd -- dossier [graine]

const Aide := preload("res://tests/aide_cite.gd")
var _partie: Node
var _dossier := "/tmp"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_energie.json"
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred(int(args[1]) if args.size() > 1 else 7)


func images(n: int) -> void:
	RenderingServer.render_loop_enabled = false        # demande --fixed-fps 60 ; plus rapide sans carte graphique
	for i in n:
		await process_frame
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await process_frame


func prendre(nom: String, annonce := false) -> void:
	if not annonce and is_instance_valid(_partie.hud._bandeau_age):
		_partie.hud._bandeau_age.queue_free()
		await images(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_dossier, nom])
	print(nom)


func a_l_heure(h: float) -> void:
	var etat := root.get_node("Etat")
	etat.temps_jeu += fposmod(h - etat.heure(), 1.0) * float(etat._tribu()["duree_jour_s"])


func _jouer(graine: int) -> void:
	Input.warp_mouse(Vector2(4, 400))
	var etat := root.get_node("Etat")
	var tech := root.get_node("Technologies")
	await images(3)
	await _partie.nouvelle_partie(graine)
	await images(5)
	var hud: Node = _partie.hud
	if hud.guide:
		hud.guide.visible = false
		hud.guide.process_mode = Node.PROCESS_MODE_DISABLED
	var h: Node2D = _partie.humain
	_partie.monde.placer_objet("feu_tribu", (h.position + Vector2(40, 0)).round())
	etat.gestion_tribu = true
	etat.etat_tribu = 100.0
	for id in tech.etats:
		tech.etats[id]["etat"] = "maitrisee"
	tech.progression_changee.emit()
	hud._maj_age()
	var cite: Node = _partie.monde.cite
	cite._attente = 2.0
	await images(40)
	if not cite.existe():
		cite.fonder()
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.queue_free()
	await images(3)
	_partie.camp._rayon_cite = 900.0
	# la rue d'usines et son arbre
	Aide.tracer(cite, "usines", Aide.site(cite, "usines", Vector2(330, 130), [160, 600]))
	for l in cite.lots():
		_batir(cite, l, "batir_filature" if int(l["k"]) % 2 else "batir_atelier_machines")
	cite._apres_changement()
	await images(10)
	var rue: PackedVector2Array = cite.trait_de(etat.cite["quartiers"][0])
	_poser("batir_salle_machine", rue[0] - Vector2(110, 0))
	_poser("batir_salle_machine", rue[0] - Vector2(110, 60))
	etat.reserve["houille"] = 40
	a_l_heure(0.5)
	_partie.ouvrir_vue_haute()
	_partie.deplacer_regard(cite.vapeur.sources()[0]["r"].get_center() + Vector2(150, 0) - _partie.monde.regard, true)
	# l'arbre qu'on tire
	hud.vue_cite.choisir("arbre_transmission")
	await images(60)
	var de: Vector2 = cite.vapeur.bord(cite.vapeur.sources()[0]["r"], rue[0])
	hud.vue_cite._presser(_ecran(de))
	hud.vue_cite._appui = Vector2.INF
	for p in rue:
		hud.vue_cite._tracer_jusqu_a(_ecran(p))
	await images(4)
	await prendre("1_arbre_trace")
	hud.vue_cite.choisir("arbre_transmission")
	Aide.relier(cite, "arbre_transmission")
	cite.vapeur.compter(0.01)
	_partie.zoomer(1)
	await images(150)
	_partie.hud.vue_cite._barre.modulate.a = 0.0
	await prendre("2_arbre")
	hud._ouvrir("vapeur")
	await images(60)
	await prendre("3_fenetre_vapeur")
	hud.fermer_panneau()
	# la ville électrique
	for t in [Vector2(420, 150), Vector2(420, 150)]:
		Aide.tracer(cite, "maisons", Aide.site(cite, "maisons", t, [120, 900]))
	for l in cite.lots():
		if l["t"] == "maisons":
			_batir(cite, l, "batir_immeuble")
	etat.cite["population"] = 1500.0
	cite._apres_changement()
	_partie.camp._rayon_cite = 900.0
	await images(10)
	for r in ["batir_centrale_electrique", "batir_fonderie_aluminium", "batir_laboratoire"]:
		_poser(r)
	cite.courant.compter(0.01)
	Aide.relier(cite, "ligne_electrique")
	cite.courant.compter(0.01)
	_partie.zoomer(-1)
	_partie.deplacer_regard(cite.centre() - _partie.monde.regard, true)
	await images(150)
	await prendre("4_lignes_jour")
	a_l_heure(0.85)
	await images(90)
	await prendre("5_lignes_nuit")
	_partie.zoomer(1)
	_partie.deplacer_regard(cite.courant.sources()[0]["r"].get_center() + Vector2(0, -40) - _partie.monde.regard, true)
	await images(120)
	await prendre("6_centrale_nuit")
	hud._ouvrir("courant")
	await images(60)
	await prendre("7_fenetre_courant")
	hud.fermer_panneau()
	# le soleil et les accumulateurs, de nuit
	etat.cite["courant"] = {"v": 2, "anciennes": []}
	_poser("batir_salle_accumulateurs", cite.centre())
	_poser("batir_champ_solaire")
	Aide.relier(cite, "ligne_electrique")
	var salle: Dictionary = cite.courant.sources().filter(func(x): return x["o"].def["id"] == "salle_accumulateurs")[0]
	cite.courant.compter(0.0)
	cite.courant.etat()["charge"][salle["cle"]] = 420.0
	a_l_heure(0.3)
	cite.courant.compter(0.001)
	_partie.deplacer_regard(salle["r"].get_center() + Vector2(0, -30) - _partie.monde.regard, true)
	await images(120)
	await prendre("8_accumulateurs_jour")
	a_l_heure(0.85)
	await images(90)
	await prendre("9_accumulateurs_nuit")
	hud._ouvrir("courant")
	await images(60)
	await prendre("10_fenetre_accumulateurs")
	quit()


func _ecran(p: Vector2) -> Vector2:
	return _partie.monde.get_canvas_transform() * p


func _batir(cite: Node, l: Dictionary, recette: String) -> void:
	cite._raser(cite.zone_de(l))
	l["r"] = recette
	l["v"] = ""
	cite._indexer(l)
	cite._dessiner(l)


func _poser(r: String, pres := Vector2(NAN, NAN)) -> void:
	var rec: Dictionary = _partie.camp.recette(r)
	var p: Vector2 = _partie.camp.proposer_place(rec, pres)
	print(r, " ", p)
	if not is_nan(p.x):
		_partie.monde.placer_objet(rec["place_objet"], p)
