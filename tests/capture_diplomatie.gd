extends SceneTree
## Images des voisins, des casernes et de la guerre (data/diplomatie.json) : caserne et gardes, fenêtres, bataille.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s tests/capture_diplomatie.gd -- dossier [tactile] [guerre] [armee] [ordres] [film]
## « armee » : la fenêtre d'équipement et les gardes équipés.
## « film » (avec « guerre » et --fixed-fps 30) : la bataille entière, une image par vue, à monter avec ffmpeg.
## « guerre film loin gloire » : une butte, une embuscade, le chef, puis le butin, le triomphe et le trophée.
## « guerre film loin bombarde » : la bombarde assemblée au campement, puis ses coups.
## « campagne » : le départ, le siège, la paix, et la ligne ennemie qu'on ne connaît pas.
## « guerre espions » : le nôtre chez eux, l'inconnu en ville, le guet, le prisonnier.
## « film terres » : la carte, une borne à planter, une autre à prendre.
## « terres » : la carte du monde teintée, les fenêtres des terres, une borne et sa garde, un litige.
## « guerre » : seulement l'attaque (le reste sinon) ; les deux peuvent tourner en même temps.

const PAS := 1.0 / 360.0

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
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_diplomatie_%s_%s.json" % [_tactile, "guerre" in args]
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
	maitriser(["agriculture", "poterie", "maison_torchis", "hutte_herbes", "grenier", "puits", "bronze", "lance_bronze", "ecriture", "commerce_etain", "armee", "traites"])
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
	d.voisin(ami)["relation"] = 72.0
	d.voisin(ami)["commerce"] = true
	d.voisin(ami)["alliance"] = true
	d.voisin(rival)["relation"] = -62.0
	d.voisin(rival)["guerre"] = true

	# la caserne près du centre, ses gardes, ses soldats
	var place := Vector2.INF
	var mieux := INF
	var maisons: Array = cite.lots().filter(func(l): return cite.zone_de(l).size.x > 0 and l["t"] == "maisons")
	for r in range(80, 1000, 40):
		for k in 16:
			var q: Vector2 = (cite.centre() + Vector2.from_angle(k * TAU / 16.0) * r).round()
			if q.distance_to(h.position) < 260.0 or q.distance_to(cite.centre()) > cite.rayon() - 30.0 or cite.occupe(Rect2(q - Vector2(75, 90), Vector2(150, 110))):
				continue
			var sec := true
			for x in range(-90, 91, 30):
				for y in range(-60, 41, 20):
					sec = sec and cite.carte.eau_a(q + Vector2(x, y)) == 0
			var loin := INF
			for l in maisons:
				loin = minf(loin, cite.zone_de(l).get_center().distance_to(q))
			if sec and loin < mieux:
				mieux = loin
				place = q
	for o in cite.carte.autour(place, 130.0):
		if o.def.get("camp") == null:
			cite.carte.retirer_objet(o)
	_partie.monde.placer_objet("caserne", place)
	_partie.camp._maj_rayon_cite()
	cite._memo.clear()
	cite.fixer("soldat", 24 - int(cite.metiers()["soldat"]))
	d.etat()["soldats"] = 24.0
	for k in 2000:                         # un temps clair, en plein jour
		var m: Dictionary = etat.meteo(cite.carte.biome_a(place))
		if m["id"] == "clair" and absf(etat.heure() - 0.5) < 0.1:
			break
		etat.temps_jeu += 45.0
	hud.basculer("camp")
	for i in 40:
		cite._suivre_passants()
	aller(place)
	if "terres" in OS.get_cmdline_user_args():      # avec « film » : la vidéo
		await _terres(hud, cite, d, rival)
		etat.effacer_sauvegarde()
		quit()
		return
	if "guerre" in OS.get_cmdline_user_args():
		await _guerre(hud, cite, rival)
		etat.effacer_sauvegarde()
		quit()
		return
	if "campagne" in OS.get_cmdline_user_args():
		await _campagne(hud, cite, d, rival)
		etat.effacer_sauvegarde()
		quit()
		return
	if "armee" in OS.get_cmdline_user_args():
		await _armee(hud, cite, d)
		etat.effacer_sauvegarde()
		quit()
		return
	await images(110)
	hud._couper_alerte()
	hud._alertes.clear()
	hud._phrase.visible = false
	await images(4)
	await prendre("1_caserne")
	hud.basculer("voisins")
	await images(24)
	await prendre("2_voisins")
	d._prendre_l_initiative(d.initiative("aide"), cles[-1])
	hud._ouvrir("voisins", {"v": cles[-1]})
	await images(24)
	await prendre("3_demande")
	hud._ouvrir("voisins", {"v": ami})
	await images(24)
	await prendre("4_allie")
	_stock(40)
	d.armee.accorder()
	d.armee.equiper(0, "tout", "mieux")
	d.voisin(rival)["guerriers_max"] = 14
	d.voisin(rival)["troupeau"] = "vache"
	hud._ouvrir("voisins", {"v": rival, "campagne": "piller"})
	await images(24)
	await prendre("5_campagne")
	hud.fermer_panneau()
	etat.effacer_sauvegarde()
	quit()


## Une armée à équiper : quelques soldats un par un, puis des escouades, puis des bataillons.
func _stock(n: int) -> void:
	var etat := root.get_node("Etat")
	var parts := {"lance_bronze": 0.5, "epee_bronze": 0.3, "arc": 0.25, "fleche": 2.0, "bouclier": 0.5, "casque_bronze": 0.4, "cuirasse_cuir": 0.4, "cuirasse_bronze": 0.15, "lance": 0.4}
	for id in parts:
		etat.reserve[id] = ceili(n * float(parts[id]))


func _armee(hud: Node, cite: Node, d: Node) -> void:
	d.chef.compter()
	d.etat()["trophees"] = [{"v": d.voisins().keys()[0], "b": 1}, {"v": d.voisins().keys()[1], "b": 3}]
	maitriser(["soufflet"])
	var ar: RefCounted = d.armee
	var noms := {6: "un_par_un", 24: "escouades", 180: "bataillons"}
	for n in noms:
		var casernes := []
		for i in (n - 1) / 30:                 # autant de casernes qu'il en faut pour les loger
			casernes.append(_partie.monde.placer_objet("caserne", cite.centre() + Vector2(20 * i, 20)))
		d.etat()["unites"] = []
		d.etat()["soldats"] = float(n)
		_stock(n)
		ar.accorder()
		if n == 6:
			var ks: Array = ar.unites().map(func(u): return int(u["k"]))
			for e in [[0, "arme", "epee_bronze"], [0, "bouclier", "bouclier"], [0, "tete", "casque_bronze"], [0, "corps", "cuirasse_bronze"], [1, "arme", "lance_bronze"], [1, "bouclier", "bouclier"], [1, "corps", "cuirasse_cuir"], [2, "arme", "arc"], [3, "arme", "lance"]]:
				ar.equiper(ks[e[0]], e[1], e[2])
		else:
			ar.equiper(ar.unites()[-1]["k"], "arme", "arc")
			ar.equiper(0, "tout", "mieux")
		if n > 6:
			for i in 5:                        # quelques batailles derrière eux
				ar.apres_bataille(true, false, ar.unites().slice(0, 1 if i > 2 else 2))
			d.etat().merge({"moral": 60.0, "metier": 0.4}, true)
		ar.commander("bouclier", 4)
		hud.ouvrir_armee()
		await images(24)
		await prendre("a_%s" % noms[n])
		if n > 6:
			hud._ouvrir("voisins", {"page": "armee", "y": 96})
			await images(24)
			await prendre("a_%s_anciens" % noms[n])
		if n != 180:
			hud._ouvrir("voisins", {"page": "armee", "k": ar.unites()[1]["k"], "place": "arme" if n == 6 else "bouclier"})
			await images(24)
			await prendre("a_%s_choix" % noms[n])
		for o in casernes:
			_partie.monde.retirer_objet(o)
	hud.fermer_panneau()
	d.etat()["soldats"] = 24.0
	ar.accorder()
	for i in 90:
		if i % 10 == 0:
			d.compter(PAS)
		await process_frame
	hud._couper_alerte()
	hud._alertes.clear()
	hud._phrase.visible = false
	await images(4)
	await prendre("a_gardes")


func _campagne(hud: Node, cite: Node, d: Node, rival: String) -> void:
	_stock(40)
	d.armee.accorder()
	d.armee.equiper(0, "tout", "mieux")
	var v: Dictionary = d.voisin(rival)
	v.merge({"guerriers_max": 16, "perdus": 0.0, "troupeau": "vache", "metal": "bronze"}, true)
	print("route ", load("res://tests/aide_caravanes.gd").ouvrir_la_route(_partie, rival))
	hud._ouvrir("voisins", {"v": rival, "campagne": "piller", "allies": true, "allure": "nuit", "dit": "De nuit. Plus lente, mais on peut les surprendre portes ouvertes"})
	await images(24)
	await prendre("9_depart")
	hud._ouvrir("voisins", {"v": rival, "page": "paix", "terme": "reparations"})
	await images(24)
	await prendre("9_paix")
	d.agir(rival, "piller", 20, {"allies": true, "jours": 2})
	var x: Dictionary = d.campagne()
	x["surpris"] = false
	for i in 400:
		v["mur"] = true
		if not x.has("siege"):
			d._avancer_les_envois(1.0)
	d.diriger("siege", "", "siege")
	x["siege"].merge({"faim": 0.55, "mur": 0.7, "sortie": -1.0}, true)
	hud._ouvrir("voisins", {"v": rival, "page": "siege"})
	await images(24)
	await prendre("9_siege")
	x.erase("siege")
	v["mur"] = false
	v.erase("vu")
	d._avancer_les_envois(1.0)
	hud._ouvrir("bataille", {"cle": "campagne"})
	await images(40)
	await prendre("9_inconnus")


func _guerre(hud: Node, cite: Node, rival: String) -> void:
	load("res://tests/aide_caravanes.gd").ouvrir_la_route(_partie, rival)      # sans pont, l'ennemi ne passe pas l'eau
	var perils: Node = cite.perils
	var d: Node = cite.diplomatie
	d.etat()["demande"] = {}
	d.voisin(rival)["treve"] = 0.0
	d.voisin(rival)["perdus"] = 0.0
	if "cavalerie" in OS.get_cmdline_user_args():      # chars et cavaliers dans les deux camps
		root.get_node("Etat").reserve.merge({"cheval_selle": 5, "char_guerre": 3}, true)
		for id in ["roue", "char_guerre", "cavalerie"]:
			root.get_node("Technologies").etats[id]["etat"] = "maitrisee"
			cite.carte.vivant.maitrises[id] = 0.0
	_stock(30)                             # chacun ce qu'il y a dans l'entrepôt : lances, épées, arcs, boucliers
	d.armee.accorder()
	d.armee.equiper(d.armee.unites()[-1]["k"], "arme", "arc")
	d.armee.equiper(0, "tout", "mieux")
	if "veterans" in OS.get_cmdline_user_args():
		for i in 4:
			d.armee.apres_bataille(true, false, d.armee.unites().slice(0, 1 + i))
		for v in d.voisins().values():
			v["batailles"] = 3
		d.etat().merge({"moral": 60.0, "metier": 0.4}, true)
	if "espions" in OS.get_cmdline_user_args():
		await _espions(hud, d, rival)
		return
	if "loin" in OS.get_cmdline_user_args():
		await _au_loin(hud, perils, d, rival)
		return
	if not perils.possible("attaque"):
		print("pas d'attaque possible")
		return
	perils.commencer("attaque")
	if "defenses" in OS.get_cmdline_user_args():
		await _fortifier(perils.actif())
	aller(perils.lieu())
	hud._ouvrir("perils", null)
	await images(24)
	await prendre("6_alerte")
	hud.fermer_panneau()
	perils.ordonner("milice")
	if "ordres" in OS.get_cmdline_user_args() or "film" in OS.get_cmdline_user_args():
		await _commander(hud, perils, d)
		return
	while not perils.actif().is_empty() and d.phase(perils.actif()) != "combat":
		perils.compter(PAS)
		if float(perils.actif()["t"]) > 50.0:       # ils marchent : le temps passe au rythme du jeu
			await process_frame
	for i in 40:
		if i % 10 == 0:
			perils.compter(PAS)
		await process_frame
	aller(perils.lieu())
	await images(20)
	hud._couper_alerte()                   # l'annonce a eu le temps d'être lue
	hud._alertes.clear()
	hud._phrase.visible = false
	await images(8)
	await prendre("7_bataille")


## La bataille sur la carte, comme on la joue : on encadre ses hommes, on les envoie, on répond au détour et aux
## pillards. Avec « film », chaque image est gardée.
func _commander(hud: Node, perils: Node, d: Node) -> void:
	var film := "film" in OS.get_cmdline_user_args()
	var champ: Node = d.troupe.bataille
	var a: Dictionary = perils.actif()
	var rapide := "cavalier" if "cavalerie" in OS.get_cmdline_user_args() else "epee"      # qui court après les pillards
	a["n"] = 30
	d.voisin(a["v"]).merge({"arme": 1.5, "temperament": "fier"}, true)
	var debut: float = d._entree(a) - (9.0 if film else 4.0)
	while float(a["t"]) < debut:
		perils.compter(PAS)
		if int(a["t"]) % 6 == 0:
			await process_frame
	hud._couper_alerte()
	hud._alertes.clear()
	Input.warp_mouse(Vector2(root.size) / 2.0)      # au bord de l'écran, le regard glisserait
	hud.commandement.ouvrir()
	await _vivre(perils, 40, false)
	hud._phrase.visible = false
	if not film:
		await prendre("8_avant")
	var cam := hud.commandement as Control
	var miens := func(ty): return champ.combat.camp(0).filter(func(h): return h["ty"] == ty)
	var front := Vector2(float(a["x"]), float(a["y"]))
	var axe := Vector2(float(a["dx"]), float(a["dy"]))
	print("à brûler ", champ._a_bruler().map(func(x): return [x["k"], x["champ"], x["p"], champ.sol.bout(front + axe * 300.0, x["p"], 1)]))
	print("front ", front, " axe ", axe, " l ", a["l"], " nous ", champ.combat.camp(0).size())
	# les archers derrière, les épées sur l'aile, les lances au milieu en mur de boucliers
	await _vivre(perils, 30, film)
	await _toucher(hud, perils, miens.call("lance"), film)
	if not film:
		await prendre("8_choisis")
	cam._former("mur")
	await _envoyer(hud, perils, front + axe * 20.0, film)
	if not miens.call("arc").is_empty():
		cam.choisir_sorte("lance")
		cam.choisir_sorte("arc")
		await _envoyer(hud, perils, front - axe * 45.0, film)
	if not miens.call(rapide).is_empty():
		champ.choisis.clear()
		cam.choisir_sorte(rapide)
		await _envoyer(hud, perils, front + axe.orthogonal() * 130.0, film)
	await _vivre(perils, 60, film)
	var pris := 0
	var garde := -1                                # l'instant où les épées partent arrêter les pillards
	for i in 2600:
		if perils.actif().is_empty() or champ.combat == null:
			break
		await _vivre(perils, 1, film)
		if perils.actif().is_empty() or champ.combat == null:
			break
		var pillards: Array = champ.combat.camp(1).filter(func(h): return h["g"] == "raid")
		var epees: Array = miens.call(rapide)
		if garde < 0 and i > 150 and not pillards.is_empty() and not epees.is_empty() and (_lieu(pillards).distance_to(_lieu(epees)) < 260.0 or i > 420):
			garde = i
			champ.choisis.clear()
			cam.choisir_sorte(rapide)
			_vers = Vector2.INF
			await _regarder(perils, _lieu(pillards).lerp(_lieu(epees), 0.4), film)
			if not pillards.is_empty() and champ.combat.homme(int(pillards[0]["i"])) != {}:
				await _envoyer(hud, perils, Vector2(pillards[0]["x"], pillards[0]["y"] - 12.0), film)
		if i % 12 == 0:
			var f: Vector2 = champ.foyer()
			var la: Vector2 = _lieu(pillards if epees.is_empty() else pillards + epees)
			if garde >= 0 and i - garde < 420 and not pillards.is_empty():
				_vers = la
			elif f != Vector2.INF:
				_vers = f if champ.au_contact() else front + axe * 60.0
		if garde >= 0 and pillards.is_empty() and i % 60 == 0 and not champ.au_contact() and str(a["issue"]) == "":
			for ty in ["lance", rapide, "arc"]:
				champ.choisis.merge(miens.call(ty).reduce(func(s, h): return s.merged({int(h["i"]): true}), {}))
			cam._geste("charger")
		if not film and i in [200, 330, 420, 520, 640]:
			await prendre("8_combat_%d" % i)
		if str(a["issue"]) != "":
			pris += 1
			if pris > (150 if film else 60):
				break
	print("images ", _vues, " garde ", garde)
	RenderingServer.render_loop_enabled = true
	if not film:
		await prendre("8_fin")
	print("issue ", a["issue"], " ", a.get("bat", {}).get("tombes"), " ", a.get("texte", ""))


## Une tour de chaque côté, un fossé en travers de la route avec son passage, et des pieux derrière.
func _fortifier(a: Dictionary) -> void:
	var En: GDScript = load("res://scripts/enceinte.gd")
	var carte: Node = _partie.monde
	var front := Vector2(float(a["x"]), float(a["y"]))
	var axe := Vector2(float(a["dx"]), float(a["dy"]))
	var cote := axe.orthogonal()
	for e in [["fosse_defense", 115.0, 260.0, 30.0], ["pieux_croises", 78.0, 150.0, 44.0]]:
		var vus := {}
		var pas := 12.0 / maxf(absf(cote.x), absf(cote.y))      # une case à la fois sur le grand axe : le tracé file droit
		for n in range(-int(e[2] / pas), int(e[2] / pas) + 1):
			var i := n * pas
			var k: Vector2i = En.case_de(front + axe * float(e[1]) + cote * i)
			if absf(i) < float(e[3]) or vus.has(k) or not carte.fosses.posable(k, true, e[0])["ok"]:
				continue
			vus[k] = true
			carte.placer_objet(e[0], En.centre_de(k))
			carte.fosses.plantee(En.centre_de(k))
	for s in [-1.0, 1.0]:
		var p: Vector2 = (front - axe * 30.0 + cote * s * 120.0).round()
		if carte.eau_a(p) == 0:
			for o in carte.autour(p, 40.0):
				if o.rayon_solide > 0.0 and not o in carte.places:
					carte.retirer_objet(o)
			carte.placer_objet("tour_guet", p)
	await images(6)


func _espions(hud: Node, d: Node, rival: String) -> void:
	var e: RefCounted = d.guerre.espions
	var v: Dictionary = d.voisin(rival)
	_partie.monde.vivant.maitrises["palissade"] = 0.0
	d._rafraichir(rival)
	v["guerre"] = true
	if not "film" in OS.get_cmdline_user_args():
		hud._ouvrir("voisins", {"v": rival})
		await images(24)
		await prendre("10_voisin")
		e.installer(rival)
		d.agir(rival, "espion:grenier")
		hud._ouvrir("voisins", {"v": rival, "page": "espion"})
		await images(24)
		await prendre("10_espion")
		hud.fermer_panneau()
	v["relation"] = -60.0
	for autre in d.voisins():
		if autre != rival:
			d.voisin(autre)["relation"] = 40.0
	d.etat()["prochain_intrus"] = 0.0
	d.compter(PAS)
	await images(40)
	e.intrus()["t"] = 0.12
	d.compter(PAS)
	hud._couper_alerte()
	hud._alertes.clear()
	e.aller_voir()
	if "film" in OS.get_cmdline_user_args():
		var perils: Node = d.cite.perils
		await _vivre(perils, 130, true)
		var ou: Vector2 = _partie.monde.get_canvas_transform() * (e.figure.position + Vector2(0, -16))
		await _mener_la_main(perils, ou, true)
		ou = _partie.monde.get_canvas_transform() * (e.figure.position + Vector2(0, -16))
		_pointer(ou, true)
		_bouton(hud, ou, true, false)
		_bouton(hud, ou, false, false)
		await _vivre(perils, 60, true)
		_pointer(ou, false)
		hud._ouvrir("voisins", {"v": rival, "page": "prisonnier"})
		await _vivre(perils, 90, true)
		print("prisonnier ", e.prisonnier())
		return
	await images(60)
	await prendre("10_inconnu")
	d.agir("", "guet", 3)
	hud._ouvrir("voisins", {"page": "guet"})
	await images(24)
	await prendre("10_guet")
	hud.fermer_panneau()
	d.agir(rival, "espion:arreter")
	hud._ouvrir("voisins", {"v": rival, "page": "prisonnier"})
	await images(24)
	await prendre("10_prisonnier")
	hud.fermer_panneau()
	hud._ouvrir("voisins", null)
	await images(24)
	await prendre("10_liste")


var _loin := false
var _allure := 1                       # le temps accéléré d'un film


## Les territoires (« terres ») : la carte teintée, les fenêtres, une borne et sa garde, un litige.
func _terres(hud: Node, cite: Node, d: Node, rival: String) -> void:
	var t: RefCounted = d.terres
	maitriser(["bornes"])
	d.voisin(rival).merge({"guerre": false, "treve": 0.0, "guerriers_max": 16}, true)
	_stock(30)
	d.armee.accorder()
	d.armee.equiper(0, "tout", "mieux")
	d.etat()["terres_litige"] = 1.0e6
	for i in 60:
		t.compter(0.0)
	var l: Array = t.de("")
	l.sort_custom(func(a, b): return t.lieu(t.terre(a)).distance_to(cite.centre()) < t.lieu(t.terre(b)).distance_to(cite.centre()))
	if "film" in OS.get_cmdline_user_args():
		await _film_terres(hud, cite, d, rival, l)
		return
	for i in l.size():
		d.caravanes.finir(l[i])
		if i in [0, 1]:
			t._planter(l[i], "nous")
		elif i in [2, 4]:
			t._planter(l[i], rival if i == 2 else d.voisins().keys()[-1])
		print(l[i], " ", t.terre(l[i])["nom"], " ", t.terre(l[i])["a"], " ", d.caravanes.refus(l[i]))
	var g := {"id": "garde", "v": "", "terre": l[0], "escorte": 6, "unites": d.armee.detacher(d.armee.unites(), 6), "pts": [cite.centre(), t.lieu(t.terre(l[0]))], "d": 40.0, "t": 40.0, "k": 9001, "attelage": 0, "chars": 0}
	d.etat()["envois"].append(g)
	d.etat()["jour"] = d.jour() + 6.0
	hud._couper_alerte()
	hud._alertes.clear()
	hud._phrase.visible = false
	for a in [["1_liste", {"page": "terres"}], ["2_libre", {"page": "terres", "terre": l[3]}], ["3_nous", {"page": "terres", "terre": l[0]}], ["4_eux", {"page": "terres", "terre": l[2]}]]:
		if "bornes" in OS.get_cmdline_user_args():      # seulement les bornes sur le terrain
			break
		hud._ouvrir("voisins", a[1])
		await images(24)
		await prendre("t" + a[0])
	hud._ouvrir("carte", null)
	await images(40)
	await prendre("t5_carte")
	var vue: Control = hud._panneau.find_children("*", "Control", true, false).filter(func(c): return c.get_script() == load("res://scripts/vue_atlas.gd"))[0]
	vue.zoomer(-1)
	vue.zoomer(-1)
	await images(40)
	await prendre("t6_carte_loin")
	hud.fermer_panneau()
	d.etat()["jour"] = d.jour() + 6.0
	t.contester(l[0], rival)
	d.voisin(rival)["guerriers_max"] = 9
	for k in [l[0], l[2]]:
		_partie.regarder_terre(k)
		_partie.zoom_libre(1.4 if not "bornes" in OS.get_cmdline_user_args() else 3.0)
		secondes(20)
		await images(60)
		hud._phrase.visible = false
		await prendre("t7_borne_%s" % ("nous" if k == l[0] else "eux"))
	hud._ouvrir("voisins", {"page": "terres", "terre": l[0]})
	await images(24)
	await prendre("t8_litige")


## « guerre film terres » : la carte du monde, une borne qu'on va planter, puis une autre qu'on prend à un voisin.
func _film_terres(hud: Node, cite: Node, d: Node, rival: String, l: Array) -> void:
	var t: RefCounted = d.terres
	var perils: Node = cite.perils
	var atlas: Object = cite.carte.atlas
	for x in range(-7, 8):                            # un pays déjà parcouru
		for y in range(-6, 7):
			atlas.decouvrir(cite.centre() + Vector2(x, y) * 300.0, true)
			if y == 0:
				await process_frame
	var a_pied: Array = l.filter(func(k): return load("res://tests/aide_caravanes.gd").ouvrir_la_route(_partie, k) >= 0)
	print("à pied sec : ", a_pied)
	var mienne: String = a_pied[0]
	var leur: String = a_pied[1]
	t._planter(leur, rival)
	t._planter(l.filter(func(k): return not k in [mienne, leur])[0], d.voisins().keys()[-1])
	hud._couper_alerte()
	hud._alertes.clear()
	d.chef.compter()
	hud._phrase.visible = false
	for k in [mienne, leur]:
		d.caravanes.finir(k)
	# --- la carte, puis la terre qu'on y touche
	hud._ouvrir("carte", null)
	await images(20)
	var vue: Control = hud._panneau.find_children("*", "Control", true, false).filter(func(c): return c.get_script() == load("res://scripts/vue_atlas.gd"))[0]
	vue.zoomer(-1)
	await _vivre(perils, 70, true)
	var q: Vector2 = vue.get_global_transform_with_canvas() * vue._a_l_ecran(t.lieu(t.terre(mienne)) / vue.atlas.case_u)
	await _mener_la_main(perils, q, true)
	_pointer(q, true)
	await _vivre(perils, 5, true)
	vue._toucher(vue._a_l_ecran(t.lieu(t.terre(mienne)) / vue.atlas.case_u))
	_pointer(q, false)
	await _vivre(perils, 50, true)
	await _presser_sur(null, perils, hud._panneau.find_child("Plus", true, false))
	await _presser_sur(null, perils, hud._panneau.find_child("Envoyer", true, false))
	_loin = true
	await _vivre(perils, 30, true)
	hud.fermer_panneau()
	_pointeur.hide()
	var x: Dictionary = t.en_route(mienne)
	while float(x["t"]) < float(x["d"]) - 5.0:         # la route, plus vite
		d.compter(PAS)
	hud._phrase.visible = false
	_partie.regarder_terre(mienne)
	_partie.zoom_libre(2.0)
	await _vivre(perils, 300, true)
	# --- la borne du voisin
	d.voisin(rival).merge({"guerriers_max": 16, "mur": false}, true)
	print("départ ", d.agir(rival, "terre", mini(14, d.au_camp()), {"jours": 2, "terre": leur}), " ", d.refus(rival, "terre"))
	var c: Dictionary = d.campagne()
	c["piege"] = false
	while not c.has("siege"):
		d.compter(PAS)
	c["siege"]["sortie"] = -1.0
	hud._couper_alerte()
	hud._alertes.clear()
	hud.commandement.ouvrir()
	while d.troupe.bataille.combat == null:
		d.compter(PAS)
		await process_frame
	hud._phrase.visible = false
	_partie.zoom_libre(1.7)
	await _vivre(perils, 60, true)
	var b: RefCounted = d.troupe.bataille.combat
	b.ordonner(b.camp(0).map(func(h): return h["i"]), "charger")
	_vers = t.lieu(t.terre(leur))
	for i in 60:
		if c["scene"]["issue"] != "":
			break
		await _vivre(perils, 15, true)
	print("issue ", c["scene"]["issue"], " ", t.terre(leur)["a"])
	await _vivre(perils, 60, true)
	_vers = Vector2.INF
	hud.commandement.quitter()
	hud._ouvrir("carte", null)
	await _vivre(perils, 90, true)


## Chez l'ennemi (« guerre loin ») : on campe, on brûle un champ, on enfonce le rempart.
func _au_loin(hud: Node, perils: Node, d: Node, rival: String) -> void:
	var film := "film" in OS.get_cmdline_user_args()
	var petite := "escarmouche" in OS.get_cmdline_user_args()
	var v: Dictionary = d.voisin(rival)
	v.merge({"temperament": "marchand", "vu": d.jour()}, true)
	_loin = true
	d.chef.compter()
	_partie.monde.vivant.maitrises["palissade"] = 0.0
	print("départ ", d.agir(rival, "escarmouche" if petite else "piller", 8 if petite else 24, {"jours": 2, "allies": film and not petite}), " ", d.refus(rival, "piller"))
	var x: Dictionary = d.campagne()
	x["surpris"] = petite
	x["piege"] = false
	while not x.has("siege"):
		d.compter(PAS)
	x["siege"]["sortie"] = -1.0
	if "brouillard" in OS.get_cmdline_user_args():      # personne n'est allé voir
		v.erase("vu")
		v["guerriers_max"] = 14
		d.guerre.espions.installer(rival)               # sauf un espion, la veille
		for note in d.guerre.espions.journal():
			note["j"] = d.jour() - 1.2
		v.erase("espion")
	await images(30)
	hud._couper_alerte()
	hud._alertes.clear()
	hud._phrase.visible = false
	if not film:
		await prendre("9_alerte")
	Input.warp_mouse(Vector2(root.size) / 2.0)
	hud.commandement.ouvrir()
	var champ: Node = d.troupe.bataille
	while champ.combat == null:
		if film and not petite:
			v["guerriers_max"] = 14                  # de quoi voir la place tomber en un court film
		d.compter(PAS)
		await process_frame
	await _loin_s(d, 8)
	hud._phrase.visible = false
	var s: Dictionary = x["scene"]
	var c: RefCounted = champ.combat
	if film:
		await _film_loin(hud, perils, d, x, petite)
		return
	print("scène ", s["x"], " ", s["y"], " village ", s["vx"], " ", s["vy"], " r ", s["r"], " eux ", s["n"], " champs ", d.guerre.theatre.a_bruler().filter(func(q): return q["champ"]).map(func(q): return q["p"]))
	await prendre("9_arrivee")
	var cam := hud.commandement as Control
	var camp := Vector2(s["x"], s["y"]) + Vector2(s["dx"], s["dy"]) * 30.0
	if not petite:
		cam._geste_loin("camp")
		await images(8)
		await _envoyer(hud, perils, camp, film)
		await _loin_s(d, 26)
		await prendre("9_campement")
	var champs: Array = d.guerre.theatre.a_bruler().filter(func(q): return q["champ"] and not c.sol.dedans(q["p"]))
	champs.sort_custom(func(p, q): return p["p"].distance_to(camp) < q["p"].distance_to(camp))
	if not champs.is_empty():
		champ.choisis.clear()
		for h in c.camp(0):
			if petite or h["ty"] == "epee":
				champ.choisis[int(h["i"])] = true
		_partie.deplacer_regard(champs[0]["p"] - _partie.monde.regard, true)
		await images(3)
		await _envoyer(hud, perils, champs[0]["p"], film)
		for i in 60:
			if int(c.b["brules"][0]) > 0:
				break
			await _loin_s(d, 1)
		await _loin_s(d, 5)
		await images(25)
		await prendre("9_champ")
	if petite:
		await _loin_s(d, 12)
		await images(10)
		await prendre("9_patrouille")
		return
	champ.choisis.clear()
	for h in c.camp(0):
		champ.choisis[int(h["i"])] = true
	cam._geste("charger")
	_partie.deplacer_regard(Vector2(s["vx"], s["vy"]).lerp(Vector2(s["x"], s["y"]), 0.45) - _partie.monde.regard, true)
	for i in 12:
		await _loin_s(d, 8)
		if i in [1, 3, 5, 8]:
			await images(6)
			await prendre("9_assaut_%d" % i)
		if s["issue"] != "":
			break
	await prendre("9_fin")
	print("issue ", s["issue"], " ", c.b["tombes"], " ", s["texte"])


## Le même, filmé : quelques plans, le temps accéléré pendant qu'on monte le camp.
func _film_loin(hud: Node, perils: Node, d: Node, x: Dictionary, petite: bool) -> void:
	var champ: Node = d.troupe.bataille
	var c: RefCounted = champ.combat
	var s: Dictionary = x["scene"]
	var cam := hud.commandement as Control
	var ici := Vector2(s["x"], s["y"])
	var vers := Vector2(s["dx"], s["dy"])
	champ.choisis.clear()
	await _vivre(perils, 30, true)
	if "brouillard" in OS.get_cmdline_user_args():
		await _film_brouillard(hud, perils, c, champ, s)
		return
	if "siege" in OS.get_cmdline_user_args():
		await _film_siege(hud, perils, d, x)
		return
	if "bombarde" in OS.get_cmdline_user_args():
		await _film_bombarde(hud, perils, d, x)
		return
	if "gloire" in OS.get_cmdline_user_args():
		await _film_gloire(hud, perils, d, x)
		return
	if petite:
		var champs: Array = d.guerre.theatre.a_bruler().filter(func(q): return q["champ"] and not c.sol.dedans(q["p"]))
		champs.sort_custom(func(p, q): return p["p"].distance_to(ici) < q["p"].distance_to(ici))
		var but: Vector2 = champs[0]["p"]
		_vers = ici.lerp(but, 0.6)
		await _presser(cam, perils, "discret")
		await _vivre(perils, 60, true)
		for i in 120:                                # on attend qu'ils regardent ailleurs
			if c.guetteurs().all(func(g): return Vector2(g["x"], g["y"]).distance_to(but.lerp(ici, 0.3)) > c.vue_du_guetteur(g, but.lerp(ici, 0.3)) * 0.6):
				break
			await _vivre(perils, 4, true)
		await _envoyer(hud, perils, c.sol.pres(but + but.direction_to(ici) * 60.0, 0), true)
		for i in 60:                                 # à pas de loup jusqu'au champ
			if not c.a_portee_de_torche(c.camp(0).map(func(h): return h["i"])).is_empty() or not c.a_couvert():
				break
			_allure = 2 if i > 4 else 1
			await _vivre(perils, 15, true)
		_allure = 1
		await _vivre(perils, 20, true)
		_vers = but
		await _presser(cam, perils, "feu")
		for i in 40:
			if int(c.b["brules"][0]) > 0:
				break
			await _vivre(perils, 15, true)
		for i in 40:
			if c.b["vu"]:
				break
			await _vivre(perils, 8, true)
		await _vivre(perils, 50, true)
		cam._geste("repli")
		await _vivre(perils, 25, true)
		_vers = _porte(c, but)["p"] + Vector2(0, 30)                 # leur patrouille sort par la porte
		_glisse = 0.06
		await _vivre(perils, 130, true)
		_vers = but.lerp(ici, 0.5)
		await _vivre(perils, 200, true)
		print("issue vu ", c.b["vu"], " ", c.b["tombes"], " ", c.b["brules"])
		return
	# --- camper, et charpenter un bélier
	await _presser(cam, perils, "camp")
	await _envoyer(hud, perils, ici - vers * 10.0, true)
	_allure = 4
	while not c.campe():
		await _vivre(perils, 5, true)
	_allure = 1
	await _vivre(perils, 20, true)
	await _presser(cam, perils, "belier")
	await _vivre(perils, 30, true)
	_allure = 4
	while c.beliers() == 0:
		await _vivre(perils, 5, true)
	_allure = 1
	await _vivre(perils, 40, true)
	# --- le bélier à la porte, les hommes derrière lui
	var porte: String = _porte(c, ici)["cle"]
	var pied: Vector2 = c.ouvrage(porte)["p"]
	var dehors: Vector2 = pied + Vector2(s["vx"], s["vy"]).direction_to(pied) * 85.0
	var belier: Dictionary = c.b["hommes"].filter(func(h): return h["ty"] == "belier")[0]
	champ.choisis.clear()
	champ.choisis[int(belier["i"])] = true
	_vers = Vector2(belier["x"], belier["y"]).lerp(pied, 0.6)
	await _vivre(perils, 60, true)
	await _envoyer(hud, perils, pied + Vector2(0, -16), true)
	_allure = 3
	for i in 200:
		_vers = Vector2(belier["x"], belier["y"]).lerp(pied, 0.6)
		await _vivre(perils, 5, true)
		if c.pv(porte) < 0.99:
			break
	_allure = 1
	_vers = pied + Vector2(20, 45)
	champ.choisis.clear()
	for h in c.camp(0):
		if h["ty"] != "belier":
			champ.choisis[int(h["i"])] = true
	d.diriger("cite", ",".join(champ.choisis.keys().map(func(i): return str(i))), "aller:%f:%f" % [dehors.x, dehors.y])
	await _vivre(perils, 150, true)
	for i in 80:
		if c.ouvrage(porte).is_empty():
			break
		_allure = 2 if c.pv(porte) > 0.25 else 1
		await _vivre(perils, 15, true)
	_allure = 1
	await _vivre(perils, 45, true)
	# --- par la brèche
	cam._geste("charger")
	for i in 140:
		var nous: Array = c.camp(0).filter(func(h): return not h["fuit"] and h["ty"] != "belier")
		_vers = pied + Vector2(20, 35) if i < 14 else _lieu(nous)
		_allure = 1 if i < 34 else 3
		await _vivre(perils, 15, true)
		if s["issue"] != "":
			break
	_allure = 1
	await _vivre(perils, 60, true)
	print("issue ", s["issue"], " ", c.b["tombes"], " ", s["texte"])


## Le brouillard de guerre (« guerre film loin brouillard ») : trois hommes partent voir, puis tous avancent.
func _film_brouillard(hud: Node, perils: Node, c: RefCounted, champ: Node, s: Dictionary) -> void:
	var ici := Vector2(s["x"], s["y"])
	var coeur := Vector2(s["vx"], s["vy"])
	var porte: Vector2 = _porte(c, ici)["p"]
	var dehors: Vector2 = porte + coeur.direction_to(porte) * 70.0
	_glisse = 0.035
	await _presser(hud.commandement, perils, "journal")      # ce que l'espion a noté
	await _vivre(perils, 95, true)
	hud.fermer_panneau()
	_vers = coeur                                   # et ce qu'il a trouvé, dans le noir
	await _vivre(perils, 130, true)
	_vers = ici
	await _vivre(perils, 60, true)
	for h in c.camp(0).filter(func(h): return h["ty"] == "epee").slice(0, 3):
		champ.choisis[int(h["i"])] = true
	var trois: Array = champ.choisis.keys()
	await _envoyer(hud, perils, c.sol.pres(ici.lerp(dehors, 0.35), 0), true)
	c.ordonner(trois, "aller", c.sol.pres(dehors, 0))
	_allure = 2
	for i in 50:
		var la := _lieu(trois.map(func(k): return c.homme(int(k))).filter(func(h): return not h.is_empty()))
		_vers = la.lerp(porte, 0.25)
		await _vivre(perils, 10, true)
		if la.distance_to(dehors) < 40.0:
			break
	_allure = 1
	_vers = porte + Vector2(0, 25)
	await _vivre(perils, 100, true)
	champ.choisis.clear()
	for h in c.camp(0):
		champ.choisis[int(h["i"])] = true
	c.ordonner(champ.choisis.keys(), "aller", c.sol.pres(dehors + coeur.direction_to(porte) * 20.0, 0))
	_allure = 3
	_vers = ici.lerp(dehors, 0.5)
	await _vivre(perils, 90, true)
	_vers = porte + Vector2(0, 30)
	await _vivre(perils, 100, true)
	_allure = 1
	hud.commandement._geste("charger")
	await _vivre(perils, 60, true)
	_allure = 5
	for i in 120:                                   # la brèche ouverte, on voit enfin dedans
		if c.sol.perce:
			break
		await _vivre(perils, 10, true)
	_allure = 1
	_vers = porte + porte.direction_to(coeur) * 40.0
	await _vivre(perils, 260, true)


## Le terrain, le chef et la récompense (idées 1 à 3, Axel, 26/12).
func _film_gloire(hud: Node, perils: Node, d: Node, x: Dictionary) -> void:
	var champ: Node = d.troupe.bataille
	var c: RefCounted = champ.combat
	var s: Dictionary = x["scene"]
	var cam := hud.commandement as Control
	var ici := Vector2(s["x"], s["y"])
	var coeur := Vector2(s["vx"], s["vy"])
	var porte: Vector2 = _porte(c, ici)["p"]
	var devant := coeur.direction_to(porte)
	var butte := Vector2.INF
	for q in c.sol.tertres:
		if butte == Vector2.INF or q.distance_to(porte) < butte.distance_to(porte):
			butte = q
	var note := func(q): return absf(q.distance_to(porte) - 170.0) + range(16).filter(func(k): return _partie.monde.eau_a(q + Vector2.from_angle(k * TAU / 16.0) * 90.0) != 0).size() * 30.0
	var bois := Vector2.INF                          # le bois le plus proche de leur chemin
	for r in range(90, 420, 14):
		for k in 24:
			var q := porte + devant.rotated((k - 12) * 0.12) * r
			if c.sol.bois(q) and c.sol.passe(q, 0) and c.sol.hauteur(q) == 0.0 and not c.sol.dedans(q) and [Vector2(18, 0), Vector2(-18, 0), Vector2(0, 16), Vector2(0, -16)].all(func(e): return c.sol.bois(q + e) and _partie.monde.eau_a(q + e * 3.0) == 0):
				if bois == Vector2.INF or note.call(q) < note.call(bois):
					bois = q
	print("porte ", porte, " butte ", butte, " bois ", bois, " ici ", ici, " chef ", d.chef.nom())
	_glisse = 0.05
	# --- les archers sur la butte
	cam.choisir_sorte("arc")
	_vers = ici.lerp(butte, 0.5)
	await _vivre(perils, 30, true)
	await _envoyer(hud, perils, butte, true)
	_allure = 4
	for i in 60:
		if c.camp(0).filter(func(h): return h["ty"] == "arc").all(func(h): return Vector2(h["x"], h["y"]).distance_to(butte) < 60.0):
			break
		_vers = _lieu(c.camp(0).filter(func(h): return h["ty"] == "arc")).lerp(butte, 0.5)
		await _vivre(perils, 10, true)
	_allure = 1
	_vers = butte
	await _vivre(perils, 70, true)
	# --- les lances dans le bois
	champ.choisis.clear()
	cam.choisir_sorte("lance")
	_vers = ici.lerp(bois, 0.6)
	await _vivre(perils, 30, true)
	await _envoyer(hud, perils, bois, true)
	_allure = 4
	for i in 70:
		var la: Array = c.camp(0).filter(func(h): return h["ty"] == "lance")
		if la.filter(func(h): return c.tapi(h)).size() >= la.size() * 0.3 and i > 14:
			break
		_vers = _lieu(la).lerp(bois, 0.4)
		await _vivre(perils, 10, true)
	_allure = 1
	_vers = bois
	await _vivre(perils, 60, true)
	# --- le chef et les épées servent d'appât : ils sortent
	champ.choisis.clear()
	var appat: Vector2 = c.sol.pres(bois + devant * 95.0, 0)
	c.ordonner(c.camp(0).filter(func(h): return h["ty"] in ["chef", "epee", "allie"]).map(func(h): return h["i"]), "aller", appat)
	x["sortie"] = true
	for g in c.camp(1):
		g["m"] = 85.0
	_vers = bois.lerp(porte, 0.4)
	var crie := false
	var charge := false
	for i in 260:
		var eux: Array = c.camp(1).filter(func(h): return c.visible(h) and not c.sol.dedans(Vector2(h["x"], h["y"])))
		_allure = 3 if not c.au_contact() and i < 60 else 1 if i < 110 else 3
		if not eux.is_empty():
			_vers = bois.lerp(_lieu(eux), 0.5)
		if c.au_contact() and not crie and i > 10:
			crie = true
			await _vivre(perils, 45, true)
			await _presser_sur(cam, perils, cam._pouvoirs["cri"])
		if crie and not charge and (c.camp(1).size() < 9 or i > 90):
			charge = true
			for h in c.camp(0):
				champ.choisis[int(h["i"])] = true
			cam._geste("charger")
		if charge:
			_vers = _lieu(c.camp(0).filter(func(h): return not h["ty"] == "arc"))
		await _vivre(perils, 10, true)
		if s["issue"] != "":
			break
	_allure = 1
	print("issue ", s["issue"], " ", c.b["tombes"], " ", s["texte"], " ", x.get("pris"))
	await _vivre(perils, 60, true)
	_allure = 4
	for i in 40:                                     # la vue rentre chez nous, et la question se pose
		if not cam.actif:
			break
		await _vivre(perils, 5, true)
	_allure = 1
	_vers = Vector2.INF
	await _vivre(perils, 70, true)
	var b: Array = hud.find_children("Choix_artisan", "Button", true, false)
	if not b.is_empty():
		await _presser_sur(cam, perils, b[0])
	await _vivre(perils, 60, true)
	hud.fermer_panneau()
	while not d.campagne().is_empty():
		d.compter(PAS)
	hud._phrase.visible = false
	await _vivre(perils, 110, true)
	if is_instance_valid(hud._bandeau_age):          # l'annonce lue, on la ferme
		hud._bandeau_age.queue_free()
	var caserne: Vector2 = d.troupe.casernes()[0].position
	_vers = caserne + Vector2(40, 0)
	_glisse = 0.12
	await _vivre(perils, 120, true)


func _presser_sur(_cam: Control, perils: Node, q: Control) -> void:
	var p: Vector2 = q.get_global_transform_with_canvas() * (q.size / 2.0)
	await _mener_la_main(perils, p, true)
	_pointer(p, true)
	await _vivre(perils, 4, true)
	(q as Button).pressed.emit()
	await _vivre(perils, 6, true)
	_pointer(p, false)


## Le siège plus riche (« guerre film loin siege », idée 7) : échelles dressées, grimpées, renversées ; la catapulte.
func _film_siege(hud: Node, perils: Node, d: Node, x: Dictionary) -> void:
	var champ: Node = d.troupe.bataille
	var c: RefCounted = champ.combat
	var s: Dictionary = x["scene"]
	var cam := hud.commandement as Control
	var ici := Vector2(s["x"], s["y"])
	var coeur := Vector2(s["vx"], s["vy"])
	c.b["engins"] = ["echelles", "belier", "catapulte", "bombarde"]
	x["siege"]["pense"] = 1.0e6
	_glisse = 0.05
	c.poser_le_camp(c.sol.pres(ici, 0))
	_vers = ici
	while not c.campe():
		_allure = 4
		await vivre_vite(perils)
	cam._signature = ""
	_allure = 1
	await _vivre(perils, 20, true)
	await _presser(cam, perils, "echelles")
	await _vivre(perils, 30, true)
	_allure = 5
	while int(c.b["stock"]) == 0:
		await _vivre(perils, 4, true)
	_allure = 1
	c.charpenter("catapulte")
	c.b["chantier"]["u"] = 0.7
	await _vivre(perils, 30, true)
	# --- deux pans, à l'écart de la porte
	var murs: Dictionary = _partie.monde.enceinte.murs
	var pans := []
	var liste: Array = murs.keys().filter(func(k): return not murs[k]["porte"] and not c.appui("m:" + str(k)).is_empty())
	var note := func(k):                             # bien visible : on monte vers le haut de l'écran, sans arbres devant
		var p: Vector2 = c.sol.carte.enceinte.centre_de(k)
		return p.distance_to(ici) * 0.5 + (0.0 if c.appui("m:" + str(k))["n"].y > 0.5 else 260.0) + 25.0 * _partie.monde.autour(p + Vector2(0, 30), 70.0).filter(func(o): return str(o.def.get("categorie", "")) == "arbre").size()
	liste.sort_custom(func(p, q): return note.call(p) < note.call(q))
	for k in liste:
		var p: Vector2 = c.sol.carte.enceinte.centre_de(k)
		if pans.size() < 2 and pans.all(func(q): return q[1].distance_to(p) > 60.0 and q[1].distance_to(p) < 170.0):
			pans.append(["m:" + str(k), p])
	print("pans ", pans, " coeur ", coeur, " ici ", ici)
	# on s'en approche d'abord, pour voir le mur
	var restent: Array = c.camp(0).filter(func(h): return h["ty"] == "allie").slice(0, 6)      # de quoi finir la catapulte
	var troupe: Array = c.camp(0).filter(func(h): return not h in restent)
	c.ordonner(restent.map(func(h): return h["i"]), "tenir")
	c.ordonner(troupe.map(func(h): return h["i"]), "aller", c.sol.pres(pans[0][1].lerp(pans[1][1], 0.5) + Vector2(0, 75), 0))
	_allure = 4
	for i in 60:
		_vers = _lieu(troupe).lerp(pans[0][1], 0.5)
		await _vivre(perils, 6, true)
		if champ.connu(pans[0][1]) and _lieu(troupe).distance_to(pans[0][1]) < 120.0:
			break
	_allure = 1
	var moities := [troupe.filter(func(h): return int(h["i"]) % 2 == 0), troupe.filter(func(h): return int(h["i"]) % 2 == 1)]
	for q in pans:                                   # une échelle et la moitié des hommes à chaque pan
		_vers = q[1] + Vector2(30, 45)
		champ.choisis.clear()
		for h in moities[pans.find(q)]:
			champ.choisis[int(h["i"])] = true
		await _vivre(perils, 30, true)
		await _presser(cam, perils, "echelles")
		await _vivre(perils, 12, true)
		await _envoyer(hud, perils, q[1] + Vector2(0, -16), true)
	_pointeur.hide()
	_vers = pans[0][1].lerp(pans[1][1], 0.5) + Vector2(40, 45)
	for i in 160:
		_allure = 3 if c.b["echelles"].all(func(e): return float(e["u"]) <= 0.0) and i < 40 else 1
		await _vivre(perils, 10, true)
		if s["issue"] != "" or i > 45 and c.camp(0).filter(func(h): return c.sol.dedans(Vector2(h["x"], h["y"]))).size() >= 6:
			break
	print("dedans ", c.camp(0).filter(func(h): return c.sol.dedans(Vector2(h["x"], h["y"]))).size(), " ", c.b["tombes"], " échelles ", c.b["echelles"].size())
	# --- la catapulte
	var engin: Array = c.b["hommes"].filter(func(h): return h["ty"] == "catapulte")
	if not engin.is_empty():
		var m: Dictionary = c.sol.mur_pres_de(Vector2(engin[0]["x"], engin[0]["y"]), 900.0)
		var p: Vector2 = c.sol.carte.enceinte.centre_de(m["k"])
		c.ordonner([engin[0]["i"]], "abattre", Vector2.INF, 0, true, "m:" + str(m["k"]))
		_vers = Vector2(engin[0]["x"], engin[0]["y"]).lerp(p, 0.35)
		await _vivre(perils, 260, true)
		_vers = p
		await _vivre(perils, 260, true)
	for h in c.camp(0):
		champ.choisis[int(h["i"])] = true
	cam._geste("charger")
	for i in 100:
		_vers = _lieu(c.camp(0).filter(func(h): return h["ty"] in ["lance", "epee", "allie"] and not h["fuit"]))
		_allure = 3 if i > 12 else 1
		await _vivre(perils, 8, true)
		if s["issue"] != "":
			break
	_allure = 1
	await _vivre(perils, 60, true)
	print("issue ", s["issue"], " ", c.b["tombes"], " ", s["texte"])


## La bombarde (« guerre film loin bombarde ») : on l'assemble au campement, puis deux coups contre leur rempart.
func _film_bombarde(hud: Node, perils: Node, d: Node, x: Dictionary) -> void:
	var c: RefCounted = d.troupe.bataille.combat
	var s: Dictionary = x["scene"]
	var ici := Vector2(s["x"], s["y"])
	c.b["engins"] = ["echelles", "belier", "catapulte", "bombarde"]
	x["siege"]["pense"] = 1.0e6
	_glisse = 0.1
	c.poser_le_camp(c.sol.pres(ici, 0))
	_vers = ici
	while not c.campe():
		_allure = 4
		await vivre_vite(perils)
	hud.commandement._signature = ""
	_allure = 1
	await _vivre(perils, 30, true)
	c.charpenter("bombarde")
	c.b["chantier"]["u"] = 0.9
	while c.engins("bombarde") == 0:
		await _vivre(perils, 10, true)
	await _vivre(perils, 60, true)
	var engin: Dictionary = c.b["hommes"].filter(func(h): return h["ty"] == "bombarde")[0]
	var m: Dictionary = c.sol.mur_pres_de(Vector2(engin["x"], engin["y"]), 900.0)
	var p: Vector2 = c.sol.carte.enceinte.centre_de(m["k"])
	c.ordonner([engin["i"]], "abattre", Vector2.INF, 0, true, "m:" + str(m["k"]))
	_allure = 4
	for i in 60:
		_vers = Vector2(engin["x"], engin["y"]).lerp(p, 0.3)
		if float(c.vif(int(engin["i"]))["coup"]) >= 0.0:
			break
		await _vivre(perils, 4, true)
	_allure = 1
	await _vivre(perils, 110, true)
	_vers = p.lerp(Vector2(engin["x"], engin["y"]), 0.2)
	await _vivre(perils, 420, true)


## Le temps passe sans qu'on le filme.
func vivre_vite(perils: Node) -> void:
	for i in 30:
		perils.cite.diplomatie.compter(PAS / 30.0 * _allure)
	await process_frame


## Leur porte la plus proche de p.
func _porte(c: RefCounted, p: Vector2) -> Dictionary:
	var murs: Dictionary = _partie.monde.enceinte.murs
	var res := {}
	for k in murs:
		if murs[k]["porte"]:
			var q: Vector2 = c.ouvrage("m:" + str(k))["p"]
			if res.is_empty() or q.distance_to(p) < res["p"].distance_to(p):
				res = {"cle": "m:" + str(k), "p": q}
	return res


var _glisse := 0.02

## La main appuie sur un bouton de la barre du siège.
func _presser(cam: Control, perils: Node, id: String) -> void:
	await _vivre(perils, 3, true)
	var q: Control = cam._boutons_loin[id]
	var p: Vector2 = q.get_global_transform_with_canvas() * (q.size / 2.0)
	await _mener_la_main(perils, p, true)
	_pointer(p, true)
	await _vivre(perils, 5, true)
	cam._geste_loin(id)
	await _vivre(perils, 6, true)
	_pointer(p, false)


func _loin_s(d: Node, n: int) -> void:
	for i in n:
		for k in 5:
			d.compter(PAS / 5.0)
			await process_frame


var _vers := Vector2.INF
var _pointeur: Node2D = null


func _lieu(gens: Array) -> Vector2:
	return gens.reduce(func(s, h): return s + Vector2(h["x"], h["y"]), Vector2.ZERO) / maxi(1, gens.size())


## La vue glisse jusqu'à p.
func _regarder(perils: Node, p: Vector2, film: bool) -> void:
	for i in 45:
		_partie.deplacer_regard((p - _partie.monde.regard) * 0.1, true)
		await _vivre(perils, 1, film)


## Ce que montre la main du joueur, pour qu'on voie d'où vient l'ordre : une flèche, ou la trace d'un doigt.
func _pointer(p: Vector2, appui: bool) -> void:
	if _pointeur == null:
		var c := CanvasLayer.new()
		c.layer = 120
		root.add_child(c)
		_pointeur = Node2D.new()
		c.add_child(_pointeur)
		_pointeur.draw.connect(func():
			if _tactile:
				_pointeur.draw_circle(Vector2.ZERO, 17.0, Color(1, 1, 1, 0.55 if _pointeur.get_meta("appui") else 0.22))
				_pointeur.draw_arc(Vector2.ZERO, 17.0, 0, TAU, 40, Color(1, 1, 1, 0.8), 2.0)
			else:
				var f := PackedVector2Array([Vector2.ZERO, Vector2(0, 17), Vector2(4, 13), Vector2(7, 19), Vector2(10, 18), Vector2(7, 12), Vector2(12, 12)])
				_pointeur.draw_colored_polygon(f, Color.WHITE)
				_pointeur.draw_polyline(f + PackedVector2Array([Vector2.ZERO]), Color.BLACK, 1.5)
				if _pointeur.get_meta("appui"):
					_pointeur.draw_arc(Vector2.ZERO, 12.0, 0, TAU, 30, Color(1, 1, 1, 0.9), 2.0))
	_pointeur.show()
	_pointeur.set_meta("appui", appui)
	_pointeur.position = p
	_pointeur.queue_redraw()


## La main va jusqu'à p (de l'écran), sans sauter.
func _mener_la_main(perils: Node, p: Vector2, film: bool) -> void:
	if not film:
		return
	var de: Vector2 = _main_a
	for i in 12:
		_pointer(de.lerp(p, smoothstep(0.0, 1.0, (i + 1) / 12.0)), false)
		await _vivre(perils, 1, film)
	_main_a = p


var _main_a := Vector2(300, 200)

## Le temps passe au rythme du jeu ; la vue suit la mêlée.
func _vivre(perils: Node, n: int, film: bool) -> void:
	for i in n:
		if not perils.actif().is_empty():
			perils.compter(PAS / 30.0)
		elif _loin:
			for k in _allure:
				perils.cite.diplomatie.compter(PAS / 30.0)
		if _vers != Vector2.INF:
			_partie.deplacer_regard((_vers - _partie.monde.regard) * _glisse, true)
		if not film:
			await process_frame
			continue
		var saut := 20 if "apercu" in OS.get_cmdline_user_args() else 1       # aperçu : une image sur vingt, le reste sans dessiner
		RenderingServer.render_loop_enabled = _vues % saut == 0
		if _vues % saut == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/f%05d.jpg" % [_dossier, _vues], 0.92)
		else:
			await process_frame
		_vues += 1


## Un toucher (ou un cadre à la souris) sur ces hommes, avec de vrais évènements.
func _toucher(hud: Node, perils: Node, gens: Array, film: bool) -> void:
	if gens.is_empty():
		return
	var cadre := Rect2(Vector2(gens[0]["x"], gens[0]["y"]), Vector2.ZERO)
	for h in gens:
		cadre = cadre.expand(Vector2(h["x"], h["y"]))
	cadre = cadre.grow(16.0)
	var t: Transform2D = _partie.monde.get_canvas_transform()
	if _tactile:
		hud.commandement._cadrer = true
	var de := t * cadre.position
	var a := t * cadre.end
	await _mener_la_main(perils, de, film)
	_bouton(hud, de, true)
	for i in 16:
		var m := InputEventMouseMotion.new()
		m.device = InputEvent.DEVICE_ID_EMULATION if _tactile else 0
		m.position = de.lerp(a, (i + 1) / 16.0)
		hud._unhandled_input(m)
		if film:
			_pointer(m.position, true)
			_main_a = m.position
		await _vivre(perils, 2, film)
		if i == 12 and not film:
			await prendre("8_cadre")
	_bouton(hud, a, false)
	await _vivre(perils, 14, film)


func _bouton(hud: Node, p: Vector2, appui: bool, droit := false) -> void:
	var e := InputEventMouseButton.new()
	e.device = InputEvent.DEVICE_ID_EMULATION if _tactile else 0
	e.button_index = MOUSE_BUTTON_RIGHT if droit else MOUSE_BUTTON_LEFT
	e.pressed = appui
	e.position = p
	hud._unhandled_input(e)


func _envoyer(hud: Node, perils: Node, p: Vector2, film: bool) -> void:
	var ecran: Vector2 = _partie.monde.get_canvas_transform() * p
	await _mener_la_main(perils, ecran, film)
	if film:
		_pointer(ecran, true)
	_bouton(hud, ecran, true, not _tactile)
	_bouton(hud, ecran, false, not _tactile)
	await _vivre(perils, 6, film)
	if film:
		_pointer(ecran, false)
	await _vivre(perils, 26, film)


var _vues := 0

