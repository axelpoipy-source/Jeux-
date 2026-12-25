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
	_stock(24)                             # chacun ce qu'il y a dans l'entrepôt : lances, épées, arcs, boucliers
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
	if "ordres" in OS.get_cmdline_user_args():
		await _ordonner(hud, perils, d)
		return
	if "film" in OS.get_cmdline_user_args():
		await _filmer(hud, perils, d)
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


## La fenêtre de bataille : on se range, on place une troupe, on ordonne, on se bat.
func _ordonner(hud: Node, perils: Node, d: Node) -> void:
	d.voisin(perils.actif()["v"])["mur"] = false
	perils.actif()["n"] = 26
	perils.compter(PAS)
	hud._ouvrir("bataille", {"cle": "cite"})
	await images(40)
	await prendre("8_ranger")
	var b: Dictionary = perils.actif()["bat"]
	print(b["camps"][0]["corps"].map(func(x): return [x["id"], x["n"], x["ou"]]), b["plan"], b["lieu"], b["eau"])
	var id: String = b["camps"][0]["corps"].filter(func(x): return x["type"] in ["epee", "lance"])[-1]["id"]
	d.diriger("cite", id, "p0")
	d.diriger("cite", id, "contourner")
	await images(60)
	for x in hud._panneau.find_children("*", "Control", true, false):
		if x.name == "Plateau":
			x.fen.choisir(id)
	await images(20)
	await prendre("8_ordres")
	while d.phase(perils.actif()) != "combat":
		perils.compter(PAS)
	for i in 34:
		perils.compter(PAS)
		await images(4)
		if i in [8, 20]:
			await prendre("8_combat_%d" % i)
	hud._ouvrir("voisins", {"page": "armee"})
	await images(20)
	await prendre("8_armee")


## La ligne se range dans la fenêtre, puis la même bataille se voit sur la carte.
func _filmer(hud: Node, perils: Node, d: Node) -> void:
	var debut := float(perils.decl("attaque")["annonce_s"])
	while float(perils.actif()["t"]) < debut - 9.0:
		perils.compter(PAS)
		if float(perils.actif()["t"]) > 45.0:
			if Engine.get_process_frames() % 30 == 0:
				aller(d.troupe._champ)                # la carte s'y dessine : le terrain se choisit sur ce qui y pousse
			await process_frame
	await images(20)
	aller(d.troupe._champ - Vector2(0, 14))
	hud._couper_alerte()
	hud._alertes.clear()
	var a: Dictionary = perils.actif()              # un adversaire à notre taille
	a["n"] = int(a["n"] * d.rapport_de_defense(a) / 1.1)
	a.erase("bat")
	d.voisin(a["v"])["mur"] = false
	perils.compter(PAS / 30.0)
	hud._ouvrir("bataille", {"cle": "cite"})
	await images(30)
	await _tourner(30)
	var corps: Array = a["bat"]["camps"][0]["corps"]
	var geste := {}
	for t in ["epee", "arc", "lance"]:
		for x in corps:
			if x["type"] == t and not t in geste:
				geste[t] = x["id"]
	var aile := "p2" if a["bat"]["eau"][0] else "p0"      # par où l'on peut passer
	for g in [["lance", ["p1"]], ["epee", [aile, "contourner"]], ["arc", ["p3"]]]:
		if not g[0] in geste:
			continue
		hud._panneau.find_child("Plateau", true, false).fen.choisir(geste[g[0]])
		await _tourner(18)
		for quoi in g[1]:
			d.diriger("cite", geste[g[0]], quoi)
			await _tourner(24)
	print("ligne ", corps.map(func(x): return [x["id"], x["n"], x["ou"], x["ordre"]]), " eux ", a["n"], " rapport ", d.rapport_de_defense(a))
	if "trace" in OS.get_cmdline_user_args():
		while perils.actif().get("issue", "x") == "":
			perils.compter(PAS)
			var b: Dictionary = a["bat"]
			print(b["t"], " ", b["camps"].map(func(c): return " ".join(c["corps"].map(func(x): return "%s@%d %s%.0f m%.0f" % [x["id"], x["ou"], "FUIT " if x["fuit"] else "", x["n"], x["moral"]]))))
		return
	hud.fermer_panneau()
	hud.visible = false
	await images(10)
	await _tourner(1700, perils)


var _vues := 0

func _tourner(n: int, perils: Node = null) -> void:
	for i in n:
		if perils != null:
			if perils.actif().is_empty():
				break
			perils.compter(PAS / 30.0)
		await RenderingServer.frame_post_draw
		if i % 2 == 0:
			root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [_dossier, _vues], 0.92)
			_vues += 1
	print("images ", _vues)
