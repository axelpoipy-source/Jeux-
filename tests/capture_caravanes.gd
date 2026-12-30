extends SceneTree
## Images des caravanes (data/caravanes.json) : la fenêtre du départ, le pont qui manque, la caravane sur la route
## et sur un pont, la colonne de guerre, les brigands, une caravane qui nous arrive.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s tests/capture_caravanes.gd -- dossier [tactile] [fenetres [savoir=imprimerie] | route | guerre | traversee [graine=n]]
## Chaque partie peut tourner seule, les trois en même temps.

const PAS := 1.0 / 360.0

const Aide := preload("res://tests/aide_cite.gd")
const AideCaravanes := preload("res://tests/aide_caravanes.gd")
var _partie: Node
var _dossier := "/tmp"
var _tactile := false
var _graine := 7
var _figer := Callable()                 # ce qu'on tient immobile pendant qu'on attend l'image


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	_tactile = "tactile" in args
	for a in args:
		if a.begins_with("graine="):
			_graine = int(a.trim_prefix("graine="))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_caravanes_%s.json" % "_".join(args.slice(1))
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	RenderingServer.render_loop_enabled = not "vue3d" in args
	_jouer.call_deferred()


func images(n: int) -> void:
	for i in n:
		await process_frame


func prendre(nom: String) -> void:
	var v = _partie.vue3d
	if v != null and v.active:                 # « vue3d » : rien ne se dessine entre deux images ; on attend que le pays soit posé
		RenderingServer.render_loop_enabled = false
		for i in 900:
			if v.complet() and v.a_refaire.is_empty():
				break
			await process_frame
		for i in 60:
			if _figer.is_valid():
				_figer.call()
			await process_frame
		RenderingServer.render_loop_enabled = true
		await images(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [_dossier, "tel_" if _tactile else "", nom])
	RenderingServer.render_loop_enabled = v == null or not v.active      # demande --fixed-fps 60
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
	maitriser(["agriculture", "poterie", "maison_torchis", "hutte_herbes", "grenier", "puits", "bronze", "lance_bronze", "ecriture", "commerce_etain", "armee", "traites", "roue"] + (["fer"] if "guerre" in OS.get_cmdline_user_args() else []))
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
	d.etat()["visite"] = 1.0e6
	d.voisin(ami)["relation"] = 42.0
	d.voisin(rival)["relation"] = -20.0

	d.etat()["soldats"] = 24.0
	_partie.monde.placer_objet("caserne", (cite.centre() + Vector2(0, 170)).round())
	cite._memo.clear()
	cite.fixer("soldat", 24 - int(cite.metiers()["soldat"]))
	for k in 2000:                         # un temps clair, en plein jour
		var m: Dictionary = etat.meteo(cite.carte.biome_a(h.position))
		if m["id"] == "clair" and absf(etat.heure() - 0.5) < 0.1:
			break
		etat.temps_jeu += 45.0
	# d'abord celui chez qui il manque un pont
	var c: Node = d.caravanes
	c.set_process(false)
	for cle in cles:
		c.finir(cle)
		print(d.voisin(cle)["nom"], " ", c.itineraire(cle)["etat"], " ", int(c.itineraire(cle)["longueur"]), " u, ponts à bâtir : ", c.itineraire(cle)["gues"])
	cles.sort_custom(func(a, b): return c.itineraire(a)["gues"].size() > c.itineraire(b)["gues"].size())
	var par_l_eau: String = cles[0]
	var args := OS.get_cmdline_user_args()
	if "fenetres" in args:
		await _fenetres(hud, d, par_l_eau)
	elif "route" in args:
		await _route(hud, d, par_l_eau)
	elif "guerre" in args:
		await _en_guerre(hud, d, par_l_eau)
	elif "traversee" in args:
		await _sans_pont(hud, d)
	etat.effacer_sauvegarde()
	quit()


func _calme(hud: Node) -> void:
	hud._couper_alerte()
	hud._alertes.clear()
	hud._phrase.visible = false


func _fenetres(hud: Node, d: Node, cle: String) -> void:
	for a in OS.get_cmdline_user_args():       # l'habillage d'une autre époque : savoir=fer, alphabet, imprimerie
		if a.begins_with("savoir="):
			maitriser([a.trim_prefix("savoir=")])
	hud._ouvrir("voisins", {"v": cle})
	await images(24)
	_calme(hud)
	await images(4)
	await prendre("1_voisin")
	hud._ouvrir("voisins", {"v": cle, "page": "caravane"})
	await images(24)
	await prendre("2_pont_manquant")
	AideCaravanes.ouvrir_la_route(_partie, cle)
	hud._ouvrir("voisins", {"v": cle, "page": "caravane", "chars": 2, "escorte": 4})
	await images(24)
	_calme(hud)
	await images(4)
	await prendre("3_depart")
	hud._ouvrir("voisins", {"v": cle, "campagne": "piller"})
	await images(24)
	await prendre("4_campagne")
	d.caravanes.faire_venir(cle, d._hasard(["capture"]))
	var x: Dictionary = d.caravanes.envois()[-1]
	x["t"] = float(x["d"])
	d.caravanes.proposer(x)
	hud._ouvrir("voisins", {"v": cle})
	await images(24)
	_calme(hud)
	await images(4)
	await prendre("5_offre")


## Met le convoi à cette distance de la cité (à l'aller) et le regarde.
func _voir(hud: Node, d: Node, x: Dictionary, s: float, nom: String, recul := 60.0) -> void:
	var tr: Array = d.caravanes.convois.trait_de(x)
	x["t"] = s / float(tr[1][-1]) * float(x["d"])
	var p: Vector2 = d.caravanes.point_a(tr[0], tr[1], s - recul)
	hud.fermer_panneau()
	if _partie.vue_haute:
		_partie.fermer_vue_haute()
	# on y est à pied, un peu à l'écart du chemin
	var h: Node2D = _partie.humain
	for e in [Vector2(-70, 30), Vector2(70, 30), Vector2(-60, -40), Vector2(60, -40), Vector2(0, 60), Vector2(-110, 40), Vector2(110, 40)]:
		if _partie.monde.eau_a(p + e) == 0:
			h.position = p + e
			break
	await images(90)
	_calme(hud)
	await images(4)
	await prendre(nom)


## La distance, le long du chemin, où l'on est au milieu du premier pont.
func _pont(d: Node, x: Dictionary) -> float:
	var tr: Array = d.caravanes.convois.trait_de(x)
	var s := 0.0
	while s < float(tr[1][-1]):
		if _partie.monde.sur_pont(d.caravanes.point_a(tr[0], tr[1], s)):
			return s + 25.0
		s += 8.0
	return 300.0


func _route(hud: Node, d: Node, cle: String) -> void:
	print("ponts bâtis : ", AideCaravanes.ouvrir_la_route(_partie, cle))
	var c: Node = d.caravanes
	d.voisin(cle)["route"] = true
	print("départ : ", d.agir(cle, "caravane", 0, {"emporte": "bois", "rapporte": "cuivre", "chars": 2, "escorte": 8}))
	var x: Dictionary = c.envois()[-1]
	x.erase("brigands")
	await _voir(hud, d, x, _pont(d, x) + 120.0, "6_caravane_pont")
	await _voir(hud, d, x, float(c.itineraire(cle)["longueur"]) * 0.7, "7_caravane_route")
	x["brigands"] = {"t": x["t"], "n": 5, "u": 0.5}
	x["assaut"] = true
	x["halte"] = 60.0
	await images(60)
	_calme(hud)
	await prendre("8_brigands")


func _en_guerre(hud: Node, d: Node, cle: String) -> void:
	print("ponts bâtis : ", AideCaravanes.ouvrir_la_route(_partie, cle))
	print("départ : ", d.agir(cle, "piller", 20))
	var x: Dictionary = d.caravanes.envois()[-1]
	await _voir(hud, d, x, float(d.caravanes.itineraire(cle)["longueur"]) * 0.6, "9_guerre", 25.0)
	await _voir(hud, d, x, _pont(d, x) + 150.0, "10_guerre_pont")


## Un voisin sans pont vient quand même (Axel, 27/12) : à gué, et sur des radeaux si l'eau est profonde.
func _sans_pont(hud: Node, d: Node) -> void:
	var c: Node = d.caravanes
	var eau: Node = c.porteurs["eau"]
	var faits := {}
	for cle in d.voisins():
		if not eau.peut_venir(cle):
			continue
		for x in d.voisins():
			d.voisin(x)["relation"] = -60.0 if x == cle else 30.0
		d.voisin(cle).merge({"treve": 0.0, "perdus": 0.0, "guerriers_max": 60, "alliance": false}, true)
		var a := {"id": "attaque", "k": 900 + faits.size() + c.get_child_count(), "t": 0.0, "issue": ""}
		d.preparer_attaque(a)
		c.convois._traits.clear()
		var x: Dictionary = c.convois._troupe_ennemie(a)
		var tr: Array = c.convois.trait_de(x)
		var long := float(tr[1][-1])
		for genre in (["radeau"] if "radeau" in OS.get_cmdline_user_args() else ["gue", "radeau"]):
			var s := 60.0
			while not faits.has(genre) and s < long:
				var ou: Vector2 = c.point_a(tr[0], tr[1], s)
				var dedans: bool = _partie.monde.eau_a(ou) != 0 and not _partie.monde.sur_pont(ou)
				if dedans and eau.profond(ou) == (genre == "radeau"):
					# le milieu de cette eau
					var fin := s
					while fin < long and _partie.monde.eau_a(c.point_a(tr[0], tr[1], fin)) != 0:
						fin += 8.0
					if genre == "gue" or fin - s > 60.0:
						faits[genre] = true
						_partie.monde.cite.perils.etat()["actif"] = {}
						var vu := x.duplicate(true)
						vu["k"] = "photo_" + genre
						vu["id"] = "essai"
						d.etat()["envois"].append(vu)
						vu["t"] = float(vu["d"]) * (1.0 - maxf(0.0, (s + fin) / 2.0 - 50.0) / long)
						c.convois._traits[vu["k"]] = tr
						var milieu: Vector2 = c.point_a(tr[0], tr[1], (s + fin) / 2.0)
						var place: Vector2 = _partie.monde.au_sec(milieu + Vector2(-50, 40), 260.0)
						print(genre, " ", milieu, " vu de ", place)
						hud.fermer_panneau()
						_partie._zoom_cible = 1.5
						for i in 900 if _partie.vue3d != null and _partie.vue3d.active else 60:
							c.convois._temps[vu["k"]] = vu["t"]
							_partie.humain.position = place
							await process_frame
							_figer = func(): c.convois._temps[vu["k"]] = vu["t"]
							if i > 60 and _partie.vue3d != null and _partie.vue3d.complet():
								break
						_calme(hud)
						await images(4)
						await prendre("11_" + genre)
						d.etat()["envois"].erase(vu)
					break
				s += 8.0
	print("vus : ", faits.keys())
