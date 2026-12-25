extends SceneTree
## Images des voisins, des casernes et de la guerre (data/diplomatie.json) : caserne et gardes, fenêtres, bataille.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s tests/capture_diplomatie.gd -- dossier [tactile] [guerre] [armee] [ordres] [film]
## « armee » : la fenêtre d'équipement et les gardes équipés.
## « film » (avec « guerre » et --fixed-fps 30) : la bataille entière, une image par vue, à monter avec ffmpeg.
## « campagne » : le départ, le siège, la paix, et la ligne ennemie qu'on ne connaît pas.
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
		ar.commander("bouclier", 4)
		hud.ouvrir_armee()
		await images(24)
		await prendre("a_%s" % noms[n])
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
	_stock(30)                             # chacun ce qu'il y a dans l'entrepôt : lances, épées, arcs, boucliers
	d.armee.accorder()
	d.armee.equiper(d.armee.unites()[-1]["k"], "arme", "arc")
	d.armee.equiper(0, "tout", "mieux")
	if not perils.possible("attaque"):
		print("pas d'attaque possible")
		return
	perils.commencer("attaque")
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
	if not miens.call("epee").is_empty():
		champ.choisis.clear()
		cam.choisir_sorte("epee")
		await _envoyer(hud, perils, front + axe.orthogonal() * 130.0, film)
	await _vivre(perils, 60, film)
	var pris := 0
	for i in 1500:
		if perils.actif().is_empty():
			break
		await _vivre(perils, 1, film)
		if champ.combat == null:
			break
		if i % 20 == 0:
			var f: Vector2 = champ.foyer()
			if f != Vector2.INF:
				var la := f.lerp(front, 0.5)
				_vers = la if champ.au_contact() else front + axe * 60.0
		if i == 330 or i == 480:                       # l'aile prend leurs archers à revers
			var arcs: Array = champ.combat.camp(1).filter(func(h): return h["ty"] == "arc")
			champ.choisis.clear()
			for h in miens.call("epee"):
				champ.choisis[int(h["i"])] = true
			if not arcs.is_empty():
				cam.envoyer(Vector2(arcs[0]["x"], arcs[0]["y"]) + Vector2(0, -12))
		if not film and i in [200, 330, 420, 520, 640]:
			await prendre("8_combat_%d" % i)
		if str(a["issue"]) != "":
			pris += 1
			if pris > (150 if film else 60):
				break
	if not film:
		await prendre("8_fin")
	print("issue ", a["issue"], " ", a.get("bat", {}).get("tombes"), " ", a.get("texte", ""))


var _vers := Vector2.INF

## Le temps passe au rythme du jeu ; la vue suit la mêlée.
func _vivre(perils: Node, n: int, film: bool) -> void:
	for i in n:
		if not perils.actif().is_empty():
			perils.compter(PAS * (1.0 / 30.0 if film else root.get_process_delta_time()))
		if _vers != Vector2.INF:
			_partie.deplacer_regard((_vers - _partie.monde.regard) * 0.02, true)
		if film:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [_dossier, _vues], 0.92)
			_vues += 1
		else:
			await process_frame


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
	_bouton(hud, de, true)
	for i in 16:
		var m := InputEventMouseMotion.new()
		m.device = InputEvent.DEVICE_ID_EMULATION if _tactile else 0
		m.position = de.lerp(a, (i + 1) / 16.0)
		hud._unhandled_input(m)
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
	_bouton(hud, ecran, true, not _tactile)
	_bouton(hud, ecran, false, not _tactile)
	await _vivre(perils, 26, film)


var _vues := 0

