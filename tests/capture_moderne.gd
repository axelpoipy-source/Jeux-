extends SceneTree
## Images de l'ère moderne (docs/moderne.md) : la ville d'immeubles, ses grands bâtiments, de jour, de nuit
## avec le courant, puis en panne ; l'annonce du nouvel âge et la fenêtre des expéditions.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --fixed-fps 60 --path . --resolution 1920x1080 -s tests/capture_moderne.gd -- dossier [graine]

const Aide := preload("res://tests/aide_cite.gd")
var _partie: Node
var _dossier := "/tmp"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_moderne.json"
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
	hud.basculer("camp")
	await images(5)
	if hud._panneau:
		hud.fermer_panneau()
	for t in [Vector2(420, 290), Vector2(420, 290)]:
		Aide.tracer(cite, "maisons", Aide.site(cite, "maisons", t, [120, 700]))
	# tout est bâti d'un coup
	for l in cite.lots():
		cite._raser(cite.zone_de(l))
		l["r"] = "batir_immeuble"
		l["v"] = ""
		cite._indexer(l)
		cite._dessiner(l)
	etat.cite["population"] = 1500.0
	cite._apres_changement()
	await images(10)
	_partie.camp._rayon_cite = 900.0
	for r in ["batir_centrale_electrique", "batir_fonderie_aluminium", "batir_usine_engrais", "batir_laboratoire", "batir_antenne_radio", "batir_aerodrome", "batir_hangar_tracteurs"]:
		var rec: Dictionary = _partie.camp.recette(r)
		var p: Vector2 = _partie.camp.proposer_place(rec)
		print(r, " ", p)
		if not is_nan(p.x):
			_partie.monde.placer_objet(rec["place_objet"], p)
	cite.courant.compter(0.01)
	await images(30)
	a_l_heure(0.5)
	_partie.ouvrir_vue_haute()
	await images(20)
	_partie.deplacer_regard(cite.centre() - _partie.monde.regard, true)
	await images(60)
	await prendre("1_jour_panne")
	etat.reserve["houille"] = 90
	Aide.relier(cite, "ligne_electrique")
	cite._memo.clear()
	cite.courant.compter(0.01)
	print("part ", cite.courant.part())
	a_l_heure(0.85)
	await images(60)
	await prendre("2_nuit")
	print("cheminées ", cite.courant._cheminees)
	_partie.zoomer(1)
	var usine: Array = _partie.camp.batiments().filter(func(o): return o.def["id"] == "centrale_electrique")
	_partie.deplacer_regard(usine[0].position + Vector2(40, -150) - _partie.monde.regard, true)
	await images(120)
	await prendre("3_centrale")
	_partie.deplacer_regard(Vector2(cite.lots()[4]["x"], cite.lots()[4]["y"]) - _partie.monde.regard, true)
	await images(40)
	await prendre("3_nuit_de_pres")
	a_l_heure(0.5)
	await images(60)
	await prendre("4_jour_de_pres")
	_partie.deplacer_regard(usine[0].position + Vector2(40, -150) - _partie.monde.regard, true)
	await images(120)
	await prendre("4_centrale")
	hud.basculer("expeditions")
	await images(10)
	await prendre("5_expeditions")
	hud.fermer_panneau()
	for a in root.get_node("Donnees").ages:
		if a["id"] == "moderne":
			hud.celebrer(a["celebration"])
	await images(20)
	await prendre("6_annonce", true)
	quit()
