extends SceneTree
## Images du port, des navires et de la pêche (data/marine.json) : le port et sa route, la flotte, la fenêtre.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s tests/capture_marine.gd -- dossier [tactile]

const PAS := 1.0 / 360.0

const Chemin := preload("res://tests/aide_port.gd")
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
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_marine_%s.json" % _tactile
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


func secondes(n: int) -> void:
	for i in n:
		_partie.monde.cite.perils.compter(PAS)
		_partie.monde.cite.diplomatie.compter(PAS)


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
	etat.temps_jeu = 360.0 * 60.0 + 100.0
	etat.etat_tribu = 100.0
	maitriser(["agriculture", "poterie", "maison_torchis", "hutte_herbes", "grenier", "puits", "bronze", "lance_bronze", "ecriture", "commerce_etain", "armee", "traites", "voile", "port", "navire_marchand", "trireme", "boussole", "cogue", "haut_fourneau", "canons_de_bord"])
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
	for d in ["maisons", "champs", "maisons"]:
		Aide.tracer(cite, d, Aide.site(cite, d, Vector2(330, 190), [100, 900]))
	batir()
	etat.cite["population"] = 240.0
	etat.cite["vivres"] = 1500.0
	for id in etat.cite["stock"]:
		etat.cite["stock"][id] = 120.0
	cite._memo.clear()
	var perils: Node = cite.perils
	var d: Node = cite.diplomatie
	for i in 300:
		perils._mesurer_des_lots()
	_partie.monde.vivant._eveiller(0.0)          # des voisins déjà grands
	for id in root.get_node("Technologies").etats:
		if root.get_node("Technologies").etats[id]["etat"] == "maitrisee":
			_partie.monde.vivant.maitrises[id] = 0.0
	_partie.monde.vivant.invalider()
	d.etat()["messager"] = 0.0
	for i in 3:
		for j in 60:
			d.compter(PAS)
		d.etat()["messager"] = 0.0
	d.etat()["initiative"] = 1.0e6
	d.etat()["messager"] = 1.0e6
	var cles: Array = d.voisins().keys()
	var ami: String = cles[0]
	var rival: String = cles[1]
	d.voisin(ami)["relation"] = 72.0
	d.voisin(ami)["commerce"] = true
	d.voisin(ami)["alliance"] = true
	d.voisin(rival)["relation"] = -62.0
	d.voisin(rival)["guerre"] = true

	d.etat()["demande"] = {}
	# le port sur sa rive, son chemin, sa flotte
	var m: Node = cite.marine
	var camp: Node = _partie.camp
	var r: Dictionary = camp.recette("batir_port")
	for id in ["bois", "brique", "pierre", "argile", "herbes"]:
		etat.cite["stock"][id] = 900.0
	var p: Vector2 = camp.proposer_place(r)
	camp.poser_chantier(r, p)
	for i in 60:
		cite._batir(3.0)
	print("chemin : ", Chemin.relier(cite, p))
	for i in 300:
		cite._batir(3.0)
	etat.temps_jeu += 2.0
	var tr: PackedVector2Array = cite.trait_de(cite.routes.toutes()[-1])
	print("route ", cite.routes.toutes()[-1]["fait"], "/", tr.size(), " ", tr[0], " ", tr[-1], " feu ", cite.centre(), " port ", p, " relié ", m.relie())
	for k in 2000:                         # un temps clair, en plein jour
		var t: Dictionary = etat.meteo(cite.carte.biome_a(p))
		if t["id"] == "clair" and absf(etat.heure() - 0.5) < 0.1:
			break
		etat.temps_jeu += 45.0
	etat.reserve.merge({"voile": 90, "cordelette": 200, "bronze": 90, "fer": 90}, true)
	for id in ["barque", "barque", "marchand", "triere", "caraque", "galion", "cogue", "barque"]:
		if not m.ordonner("construire", 0, id):
			print("refus ", id, " : ", m.refus(id))
	for n in m.navires().slice(0, -1):
		n["fait"] = 1.0
	for n in m.navires():
		if n["t"] in ["caraque", "galion"]:
			n["canons"] = true
	hud.basculer("camp")
	for i in 40:
		cite._suivre_passants()
	aller(m.quai()["b"].lerp(p, 0.4))
	await images(100)
	hud._couper_alerte()
	hud._alertes.clear()
	hud._phrase.visible = false
	await images(4)
	await prendre("1_port")
	aller(p.lerp(cite.centre(), 0.5))
	await images(20)
	await prendre("2_chemin")
	for i in 400:
		etat.temps_jeu += 0.5
		if m.sortie(m.navires()[0])["peche"]:
			break
	aller(m.sortie(m.navires()[0])["p"])
	await images(20)
	await prendre("3_peche")
	hud._ouvrir("port")
	await images(24)
	await prendre("4_fenetre")
	hud.fermer_panneau()
	etat.effacer_sauvegarde()
	quit()
