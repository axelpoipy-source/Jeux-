extends SceneTree
## Images de l'espace et du futur (docs/moderne.md) : la fenêtre du ciel, la fusée sur son pas de tir, le décollage,
## la ville des tours-jardins de jour et de nuit, l'annonce de la victoire.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --fixed-fps 60 --path . --resolution 1920x1080 -s tests/capture_espace.gd -- dossier [graine]

const Aide := preload("res://tests/aide_cite.gd")
var _partie: Node
var _dossier := "/tmp"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_espace.json"
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred(int(args[1]) if args.size() > 1 else 7)


func images(n: int) -> void:
	RenderingServer.render_loop_enabled = false        # demande --fixed-fps 60 ; plus rapide sans carte graphique
	for i in n:
		await process_frame
	RenderingServer.render_loop_enabled = true
	for i in 4:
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
	_partie.monde.placer_objet("feu_tribu", (_partie.humain.position + Vector2(40, 0)).round())
	etat.gestion_tribu = true
	etat.etat_tribu = 100.0
	for id in tech.etats:
		tech.etats[id]["etat"] = "maitrisee"
	tech.progression_changee.emit()
	hud._maj_age()
	var cite: Node = _partie.monde.cite
	await images(40)
	if not cite.existe():
		cite.fonder()
	for t in [Vector2(420, 290), Vector2(420, 290)]:
		Aide.tracer(cite, "maisons", Aide.site(cite, "maisons", t, [120, 700]))
	for l in cite.lots():
		cite._raser(cite.zone_de(l))
		l["r"] = "batir_tour_jardin"
		l["v"] = ""
		cite._indexer(l)
		cite._dessiner(l)
	etat.cite["population"] = 9000.0
	cite._apres_changement()
	await images(10)
	_partie.camp._rayon_cite = 900.0
	var pas: Node = null
	for r in ["batir_centre_spatial", "batir_centrale_fusion", "batir_centre_calcul", "batir_ferme_verticale", "batir_usine_puces", "batir_champ_solaire", "batir_centrale_nucleaire"]:
		var rec: Dictionary = _partie.camp.recette(r)
		var p: Vector2 = _partie.camp.proposer_place(rec)
		print(r, " ", p)
		if not is_nan(p.x):
			var o: Node = _partie.monde.placer_objet(rec["place_objet"], p)
			pas = o if pas == null else pas
	etat.reserve["roche_lunaire"] = 40
	etat.reserve["uranium"] = 20
	for r in ["module", "puce", "aluminium", "petrole", "cable", "beton_arme"]:
		etat.reserve[r] = 60
	cite.courant.compter(0.01)
	var e: Node = cite.espace
	e.etat()["faites"] = ["satellite_meteo", "telescope", "alunissage", "mine_lune", "base_lunaire", "sonde_mars", "base_martienne"]
	e.etat()["colonies"] = {"lune": 212.0, "mars": 128.0}
	await images(30)
	a_l_heure(0.5)
	for a in ["terre", "mars"]:
		if a == "mars":
			e.etat()["vols"] = [{"id": "serre_martienne", "reste": 0.3, "total": 0.8}]
		hud._ouvrir("espace", a)
		await images(20)
		await prendre("1_ciel_" + a)
	hud.fermer_panneau()
	hud.basculer("expeditions")
	await images(10)
	await prendre("2_expeditions")
	hud.fermer_panneau()
	_partie.ouvrir_vue_haute()
	await images(20)
	_partie.deplacer_regard(cite.centre() - _partie.monde.regard, true)
	await images(60)
	await prendre("3_ville")
	a_l_heure(0.86)
	await images(60)
	await prendre("4_ville_nuit")
	a_l_heure(0.45)
	_partie.zoomer(1)
	_partie.deplacer_regard(pas.position + Vector2(20, -90) - _partie.monde.regard, true)
	await images(100)
	await prendre("5_pas_de_tir")
	print("lancer ", e.refus("constellation"), " ", e.lancer("constellation"))
	await images(100)
	await prendre("6_allumage")
	await images(130)
	await prendre("7_decollage")
	await images(110)
	await prendre("8_envol")
	hud.celebrer(root.get_node("Donnees").espace["victoire"]["celebration"])
	await images(60)
	await prendre("9_victoire", true)
	for a in root.get_node("Donnees").ages:
		if a["id"] == "futurisme":
			hud.celebrer(a["celebration"])
	await images(60)
	await prendre("10_futur", true)
	quit()
