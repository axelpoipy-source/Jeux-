extends SceneTree
## Images du port, des navires et de la pêche (data/marine.json) : le port et sa route, la flotte, la fenêtre.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s tests/capture_marine.gd -- dossier [tactile] [mer]
## « mer » : les voyages et la bataille ; sinon le port, la pêche et la fenêtre. Les deux peuvent tourner en même temps.

const PAS := 1.0 / 360.0

const Chemin := preload("res://tests/aide_port.gd")
const Aide := preload("res://tests/aide_cite.gd")
var _partie: Node
var _dossier := "/tmp"
var _tactile := false
var _graine := 3


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	_tactile = "tactile" in args
	for a in args:
		if a.is_valid_int():
			_graine = int(a)
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_marine_%s_%s.json" % [_tactile, "mer" in args]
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
	print(nom, " ", Time.get_ticks_msec() / 1000, " s")
	if v != null:
		RenderingServer.render_loop_enabled = false      # demande --fixed-fps 60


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
	maitriser(["agriculture", "poterie", "maison_torchis", "hutte_herbes", "grenier", "puits", "bronze", "lance_bronze", "ecriture", "commerce_etain", "armee", "traites", "voile", "port", "navire_marchand", "trireme", "boussole", "cogue", "haut_fourneau", "canons_de_bord", "machine_vapeur", "navire_vapeur"])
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
	print("chemin : ", Chemin.relier(cite, p), " feu ", cite.centre(), " port ", p)
	if "essai" in OS.get_cmdline_user_args():      # cette graine convient-elle ?
		quit()
		return
	for i in 300:
		cite._batir(3.0)
	etat.temps_jeu += 2.0
	var tr: PackedVector2Array = cite.trait_de(cite.routes.toutes()[-1])
	print("route ", cite.routes.toutes()[-1]["fait"], "/", tr.size(), " ", tr[0], " ", tr[-1], " feu ", cite.centre(), " port ", p, " relié ", m.relie())
	for k in 2000:                         # un temps clair, en plein jour
		var t: Dictionary = etat.meteo(cite.carte.biome_a(p))
		if t["id"] == "clair" and absf(etat.heure() - 0.5) < 0.1 and (not "tableau" in OS.get_cmdline_user_args() or etat.saison()["id"] == "ete"):
			break
		etat.temps_jeu += 45.0
	etat.reserve.merge({"voile": 90, "cordelette": 200, "bronze": 90, "fer": 90, "houille": 30}, true)
	for id in ["barque", "barque", "marchand", "triere", "caraque", "galion", "vapeur", "cogue", "barque"]:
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
	if "tableau" in OS.get_cmdline_user_args():
		await _tableau(m, p)
		quit()
		return
	if not "mer" in OS.get_cmdline_user_args():
		await _au_port(hud, cite, p)
		etat.effacer_sauvegarde()
		quit()
		return
	aller(p)
	await images(30)
	# en mer : une flotte marchande, le navire d'un voisin, la bataille devant le port
	var k: Node = d.caravanes
	RenderingServer.render_loop_enabled = false       # rien à voir tant que les chemins se cherchent
	for i in 2000:
		await process_frame
		if d.voisins().keys().all(func(cle): return m.cherchee(cle)):
			break
	var joints: Array = d.voisins().keys().filter(func(cle): return not m.ligne(cle).is_empty())
	RenderingServer.render_loop_enabled = _partie.vue3d == null or not _partie.vue3d.active
	print("par la mer : ", joints)
	if joints.is_empty():
		quit()
		return
	var la: String = joints[0]
	d.voisin(la)["guerre"] = false
	d.voisin(la)["relation"] = 60.0
	etat.cite["population"] = 900.0
	cite.fixer("marin", 80)
	cite._memo.clear()
	hud._ouvrir("voisins", {"v": la, "page": "caravane", "par": "mer", "chars": 3})
	await images(24)
	await prendre("5_preparer")
	hud.fermer_panneau()
	var o := {"par": "mer", "emporte": "bois", "rapporte": k.demandables(d.voisin(la)).filter(func(x): return x != "bois")[0], "chars": 3, "escorte": 0}
	print("départ : ", d.agir(la, "caravane", 0, o), " ", d.refus(la, "caravane"), m.refus(la))
	var x: Dictionary = d.etat()["envois"][-1]
	x.erase("brigands")
	x["t"] = float(x["d"]) * 0.42
	await images(10)
	aller(m.flotte.ou("n:%d" % int(x["navires"][1]))["p"])
	await images(25)
	await prendre("6_en_mer")
	x["brigands"] = {"t": x["t"], "n": 6, "u": 0.5}
	x["assaut"] = true
	x["halte"] = 20.0
	await images(4)
	aller(m.flotte.ou("n:%d" % int(x["navires"][0]))["p"])
	await images(30)
	await prendre("7_pirates")
	d.etat()["envois"].clear()
	for cle in d.voisins():
		d.voisin(cle)["guerre"] = cle == la
		d.voisin(cle)["alliance"] = false
		d.voisin(cle)["treve"] = 0.0
		d.voisin(cle)["perdus"] = 0.0
	d.voisin(la)["guerriers_max"] = 90
	d.voisin(la)["relation"] = -80.0
	load("res://scripts/marine.gd").conf()["guerre"]["part"] = 1.0
	d.etat()["demande"] = {}
	cite.perils.commencer("attaque")
	var a: Dictionary = cite.perils.actif()
	print("attaque par ", a.get("par", "rien"), ", ", a.get("n", 0), " guerriers")
	a["n"] = 60
	a["t"] = 80.0
	await images(10)
	var ancres: Array = m.flotte._ancrages(a)
	print("ancrages ", ancres, " ", Time.get_ticks_msec() / 1000, " s")
	aller(ancres[0][0].lerp(m.quai()["b"], 0.4) + Vector2(0, -20))
	await images(45)
	hud._couper_alerte()
	hud._alertes.clear()
	hud._phrase.visible = false
	m.flotte._salve = 99.0
	for n in m.flotte._vus.values():
		n._bordee = -1.0
	var eux: Array = m.flotte._vus.keys().filter(func(c): return c.begins_with("e:")).map(func(c): return m.flotte._vus[c])
	var nous: Array = m.a_quai().filter(func(n): return n["canons"]).map(func(n): return m.flotte._vus["n:%d" % int(n["k"])])
	eux[0].tirer(nous[-1].position)
	nous[-1].tirer(eux[0].position)
	nous[0].tirer(eux[-1].position)
	for i in 30:
		await process_frame
		if nous[-1]._bordee > 0.3:
			break
	await prendre("8_bataille")
	a["issue"] = "gagne"
	a["fin"] = 80.0
	a["t"] = 83.0
	a["texte"] = m.apres_le_combat(a, true)
	await images(4)
	for i in 3:
		m.epaves()[0]["a"] = etat.temps_jeu - [4.6, 7.4, 10.4][i]
		await images(4)
		await prendre("9_il_coule_%d" % (i + 1))
	etat.effacer_sauvegarde()
	quit()


## « tableau vue3d » : le port et sa flotte, une image par époque, pour la fenêtre du port de la version 3D
## (assets/lisse/ui/marine/gens/tableau_port_<époque>.lisse, voir outils/lisse/marines.gd).
func _tableau(m: Node, p: Vector2) -> void:
	var v: Node = _partie.vue3d
	var prise: Node = load("res://outils/lisse/prise.gd").new()
	prise.vue = v
	root.add_child(prise)
	aller(m.quai()["b"])
	var techno := root.get_node("Technologies")
	var epoques: Array = root.get_node("Donnees").tenues_epoque["epoques"]
	for e in root.get_node("Donnees").marine_naufrages["epoques"]:
		var passe := true
		for x in epoques:
			techno.etats[x["savoir"]]["etat"] = "maitrisee" if passe else "cachee"
			passe = passe and x["id"] != e
		for y in v.find_children("*", "Node3D", true, false):       # l'équipage se rhabille
			if "double" in y and is_instance_valid(y.double) and y.double.has_method("montrer") and "type" in y.double:
				y.set_meta("quoi", "")
		var o: Vector3 = v.vers3(p.lerp(m.quai()["b"], 0.75), 4.0)
		prise.viser(o, Vector3(0.16, 0.30, 0.94), 50.0)
		for i in 40:
			await process_frame
		for i in 900:
			if v.complet():
				break
			await process_frame
		RenderingServer.render_loop_enabled = true
		await images(4)
		await prise.prendre("ui/marine/gens/tableau_port_" + e, Vector2i(1224, 280))
		if e == epoques[0]["id"]:
			await prise.prendre("ui/marine/tableau_port", Vector2i(1224, 280))
		RenderingServer.render_loop_enabled = false


func _au_port(hud: Node, cite: Node, p: Vector2) -> void:
	var etat := root.get_node("Etat")
	var m: Node = cite.marine
	aller(m.quai()["b"].lerp(p, 0.4))
	await images(60)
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
	for d in hud.root.find_children("Liste", "", true, false) if hud.get("root") else hud.find_children("Liste", "", true, false):
		d.scroll_vertical = 760
	await images(6)
	await prendre("4_fenetre_bas")
	hud.fermer_panneau()
