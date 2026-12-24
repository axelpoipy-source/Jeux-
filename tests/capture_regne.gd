extends SceneTree
## Images du gouvernement (data/regne.json) : le règne qui commence, la fenêtre du souverain, les
## expéditions, un nouveau titre, la succession.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s tests/capture_regne.gd -- dossier [tactile]

const Aide := preload("res://tests/aide_cite.gd")
var _partie: Node
var _dossier := "/tmp"
var _tactile := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	_tactile = "tactile" in args
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_regne_%s.json" % _tactile
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred()


func images(n: int) -> void:
	for i in n:
		await process_frame


func prendre(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/regne_%s%s.png" % [_dossier, "tel_" if _tactile else "", nom])
	print(nom)


func fenetre(nom: String, image: String) -> void:
	_partie.hud.basculer(nom)
	await images(8)
	await prendre(image)
	_partie.hud.fermer_panneau()


func _jouer() -> void:
	Input.warp_mouse(Vector2(4, 400))
	var etat := root.get_node("Etat")
	var tech := root.get_node("Technologies")
	await images(3)
	await _partie.nouvelle_partie(7)
	await images(5)
	var hud: Node = _partie.hud
	if hud.guide:
		hud.guide.visible = false
		hud.guide.process_mode = Node.PROCESS_MODE_DISABLED
	if _tactile:
		hud._taille_bouton_agir(true)
		hud._taille_barre(true)
	_partie.monde.placer_objet("feu_tribu", (_partie.humain.position + Vector2(40, 0)).round())
	var puits: Vector2 = _partie.camp.proposer_place(_partie.camp.recette("batir_puits"))
	_partie.monde.placer_objet("puits", puits)
	etat.gestion_tribu = true
	etat.etat_tribu = 100.0
	for i in 4:
		etat.ajouter_membre(18.0 + i * 3)
	for id in ["agriculture", "poterie", "maison_torchis", "bronze", "briques", "ecriture", "lois_ecrites", "alphabet", "fer", "irrigation", "commerce_etain"]:
		tech.etats[id]["etat"] = "maitrisee"
	hud._maj_age()
	var cite: Node = _partie.monde.cite
	cite.fonder()
	for q in [["maisons", Vector2(420, 290)], ["champs", Vector2(330, 240)], ["ateliers", Vector2(250, 140)], ["maisons", Vector2(420, 380)], ["champs", Vector2(330, 240)], ["maisons", Vector2(420, 380)], ["champs", Vector2(330, 240)]]:
		Aide.tracer(cite, q[0], Aide.site(cite, q[0], q[1], [150, 1200]))
	for i in 600:
		etat.cite["vivres"] = 900.0
		cite.compter(1.0 / 60.0)
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.free()
	tech.etats[root.get_node("Donnees").regne["savoir"]]["etat"] = "maitrisee"
	etat.cite["population"] = maxf(etat.cite["population"], cite.regne.conf()["habitants_min"])
	cite._attente = 1.0
	await images(60)
	await prendre("1_debut")
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.free()
	await images(30)
	await prendre("2_vue")
	cite.regne.decreter("travaux")
	await fenetre("regne", "3_souverain")
	etat.cite["vivres"] = 900.0
	cite.regne.envoyer("mines")
	await fenetre("expeditions", "4_expeditions")
	etat.cite["population"] = 2050.0
	for i in 100:
		etat.cite["vivres"] = 900.0
		cite.compter(1.0 / 60.0)
	await images(30)
	await prendre("5_titre")
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.free()
	cite.regne.etat()["fin_age"] = 0.0
	cite.regne.compter(0.001)
	cite.regne._a_annoncer = false
	await images(20)
	await fenetre("succession", "6_succession")
	print("%d habitants" % cite.population())
	etat.effacer_sauvegarde()
	quit()
