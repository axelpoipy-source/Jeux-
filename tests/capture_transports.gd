extends SceneTree
## Images des transports (docs/transports.md) : les trains de chaque époque, les gares et le quai, les camions et
## les bus sur la route, puis la fenêtre où on les compose.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s tests/capture_transports.gd -- dossier fer|route|fenetres [nuit] [tactile] [vue3d] [pres] [n=2] [seul=vapeur] [film] [age=industriel]

var _partie: Node
var _dossier := "/tmp"
var _args: PackedStringArray
var Transports: GDScript
var E: Node
var T: Node
var D: Node
var cite: Node
var c: Vector2


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 0:
		_dossier = _args[0]
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	Transports = load("res://scripts/transports.gd")
	E.FICHIER_SAUVEGARDE = "user://capture_transports_%d.json" % OS.get_process_id()
	_partie = load("res://scenes/carte.tscn").instantiate()
	if "vue3d" in _args:
		_partie.forcer_3d = true
	root.add_child(_partie)
	_jouer.call_deferred()


func images(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		await process_frame
	RenderingServer.render_loop_enabled = true
	await process_frame


func prendre(nom: String) -> void:
	if is_instance_valid(_partie.hud._bandeau_age):
		_partie.hud._bandeau_age.free()
	var v = _partie.get("vue3d")
	if v != null and v.active:                 # « vue3d » (demande --fixed-fps 60 --rendering-driver opengl3) : on attend que le pays soit posé
		RenderingServer.render_loop_enabled = false
		_partie._zoom_cible = 1.15 if v.regarde == null else 1.9
		v.lacet = deg_to_rad(18)
		for tour in 3:                          # le pays d'abord, puis une clairière : la caméra est au ras des arbres
			for i in 900:
				if v.complet() and v.a_refaire.is_empty() and i > (40 if tour == 0 else 260):
					break
				await process_frame
			for o in cite.carte.autour(_partie.humain.position, 460.0) if tour < 2 else []:
				if cite.naturel(o) and not cite.carte.places.has(o):
					cite.carte.retirer_objet(o)
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [_dossier, "tel_" if "tactile" in _args else "", nom])
	print(nom)


func poser(liste: Array, k: int, pts: PackedVector2Array) -> void:
	var plat := []
	for p in pts:
		plat.append_array([p.x, p.y])
		for o in cite.carte.autour(p, 40.0):
			if cite.naturel(o):
				cite.carte.retirer_objet(o)
	liste.append({"k": k, "pts": plat, "fait": pts.size()})
	cite._memo.clear()


func fil(a: Vector2, b: Vector2, creux := 0.0) -> PackedVector2Array:
	var res := PackedVector2Array()
	var n := int(a.distance_to(b) / 11.0)
	for i in n + 1:
		res.append(a.lerp(b, i / float(n)) + Vector2(0, creux * sin(i / float(n) * PI)))
	return res


func bat(id: String, p: Vector2) -> Node:
	for o in cite.carte.autour(p, 110.0):
		if cite.naturel(o):
			cite.carte.retirer_objet(o)
	return cite.carte.placer_objet(id, p.round())


func _jouer() -> void:
	Input.warp_mouse(Vector2(4, 400))
	await images(3)
	await _partie.nouvelle_partie(7)
	await images(5)
	var hud: Node = _partie.hud
	if hud.guide:
		hud.guide.visible = false
		hud.guide.process_mode = Node.PROCESS_MODE_DISABLED
	if "tactile" in _args:
		hud._taille_bouton_agir(true)
		hud._taille_barre(true)
	var ages := ["prehistoire", "antiquite", "ages_intermediaires", "industriel", "moderne", "futurisme"]
	var fin := "moderne"
	for x in _args:
		if x.begins_with("age="):
			fin = x.trim_prefix("age=")
	for id in D.technologies_par_id:
		if not ages.has(D.technologies_par_id[id]["age"]) or ages.find(D.technologies_par_id[id]["age"]) <= ages.find(fin):
			T.etats[id]["etat"] = "maitrisee"
	hud._maj_age()
	var carte: Node = _partie.monde
	carte.placer_objet("feu_tribu", (_partie.humain.position + Vector2(40, 0)).round())
	carte.vivant._eveiller(0.0)
	E.gestion_tribu = true
	E.etat_tribu = 100.0
	E.temps_jeu = 360.0 * 60.0 + (300.0 if "nuit" in _args else 130.0)
	cite = carte.cite
	if not cite.existe():
		cite.fonder()
	E.cite["population"] = 900.0
	for id in E.cite["stock"]:
		E.cite["stock"][id] = 300.0
	for id in ["fer", "acier", "moteur", "aluminium", "cuivre", "petrole"]:
		E.reserve[id] = 60
	await images(80)
	c = cite.centre()
	if "fer" in _args:
		await _trains()
	if "route" in _args:
		await _routes()
	if "fenetres" in _args:
		await _fenetres()
	E.effacer_sauvegarde()
	quit()


func _ligne_de_fer() -> String:
	var gare := bat("gare", c + Vector2(-260, 235))
	var mine := bat("houillere", c + Vector2(520, 270))
	poser(E.cite.get_or_add(cite.voies.cle(), []), 1, fil(gare.position + Vector2(0, 17), mine.position + Vector2(0, 17), 80.0))
	cite.voies.montrer()
	return Transports.cle_de(mine)


func _trains() -> void:
	var cle := _ligne_de_fer()
	var v: Node = cite.voies
	var tr: Node = cite.transports
	await images(5)
	var l: Dictionary = tr.ligne("fer", cle, "houillere")
	E.creatif = true
	var seul := ""
	for a in _args:
		if a.begins_with("seul="):
			seul = a.trim_prefix("seul=")
	for x in [["vapeur", ["tombereau", "plat", "couvert", "bestiaux", "voyageurs"]], ["electrique", ["postal", "voyageurs_acier", "voyageurs_acier", "frigorifique"]],
			["diesel", ["conteneur", "conteneur", "citerne", "citerne", "tombereau", "plat"]], ["rapide", ["voyageurs_rapide", "voyageurs_rapide", "voyageurs_rapide"]]]:
		if seul != "" and seul != x[0]:
			continue
		l["engin"] = x[0]
		l["wagons"] = x[1]
		v._navettes.clear()
		for i in 700:
			v._process(0.05)
			var n: Dictionary = v._navettes.values()[0]
			if n["etape"] == 1 and n["s"] > 430.0:
				break
		l["bord"]["t"] = x[1].map(func(w): return {"id": tr.modele("fer", w).get("porte", [""])[0], "n": 20})
		var n: Dictionary = v._navettes.values()[0]
		_partie.humain.position = v.place(n["pts"], n["cumul"], n["s"] - 110.0) + Vector2(0, 62)
		await images(8)
		if "pres" in _args:                      # chaque voiture de près, le train arrêté (vue 3D)
			await _de_pres(v, v._trains.values()[0], x[0])
			continue
		await prendre("train_" + x[0])
	E.creatif = false


func _de_pres(qui: Node, voitures: Array, nom: String) -> void:
	qui.process_mode = Node.PROCESS_MODE_DISABLED
	for i in voitures.size():
		if not (_args.has("n=%d" % i) or Array(_args).all(func(a): return not a.begins_with("n="))):
			continue
		var w: Node2D = voitures[i]
		_partie.vue3d.regarde = w
		_partie.humain.position = w.position + Vector2(0, 34)
		await images(20)
		await prendre("pres_%s%d_%s" % [nom, i, w.qui.trim_prefix("-")])
	_partie.vue3d.regarde = null
	qui.process_mode = Node.PROCESS_MODE_INHERIT


func _routes() -> void:
	var gare := bat("gare_routiere", c + Vector2(-330, 200))
	var quai := bat("quai_marchandises", c + Vector2(330, 250))
	poser(E.cite.get_or_add(cite.routes.cle(), []), 901, fil(gare.position + Vector2(0, 26), quai.position + Vector2(0, 26), 60.0))
	cite.routes.montrer()
	bat("arret_bus", c + Vector2(-120, 232))
	bat("arret_bus", c + Vector2(120, 262))
	await images(6)
	var tr: Node = cite.transports
	var l: Dictionary = tr.ligne("route", Transports.cle_de(quai), "quai_marchandises")
	E.creatif = true
	tr.quai(Transports.cle_de(quai))["tas"] = {"bois": 90.0, "pierre": 90.0}
	l["wagons"] = ["benne", "plateau", "bache", "camion_citerne", "betaillere", "semi"]
	for i in 420:
		cite.routier._process(0.05)
	print(cite.routier.desservis(), cite.routier._flotte.values().map(func(x): return [x["i"], x["etape"], x["s"], x["v"], x["halte"]]))
	if "pres" in _args:
		await _de_pres(cite.routier, cite.routier._flotte.values().map(func(x): return x["w"]).filter(func(w): return w != null), "")
		return
	for p in [["gare_routiere", gare.position + Vector2(40, 70)], ["route", c + Vector2(0, 300)], ["quai", quai.position + Vector2(-40, 75)]]:
		_partie.humain.position = p[1]
		await images(30)
		print("{", cite.routier._flotte.values().map(func(x): return [x["i"], x["etape"], x["w"].position - p[1] if x["w"] else null, x["w"].visible if x["w"] else null, x["w"].is_visible_in_tree() if x["w"] else null]))
		await prendre(p[0])
	if "film" in _args:
		_partie.humain.position = c + Vector2(0, 310)
		for i in 300:
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/f_%04d.jpg" % [_dossier, i], 0.9)
	E.creatif = false


func _fenetres() -> void:
	var cle := _ligne_de_fer()
	var hud: Node = _partie.hud
	var gare := bat("gare_routiere", c + Vector2(-330, 90))
	var quai := bat("quai_marchandises", c + Vector2(330, 90))
	poser(E.cite.get_or_add(cite.routes.cle(), []), 901, fil(gare.position + Vector2(0, 26), quai.position + Vector2(0, 26)))
	for i in 6:
		cite.diplomatie.etat()["messager"] = 0.0
		for j in 60:
			cite.diplomatie.compter(1.0)
	var chez: String = cite.diplomatie.voisins().keys()[0]
	var x: Dictionary = cite.diplomatie.voisin(chez)
	poser(E.cite[cite.voies.cle()], 2, fil(c + Vector2(-260, 252), Vector2(x["x"], x["y"]), 60.0))
	await images(5)
	var tr: Node = cite.transports
	var l: Dictionary = tr.ligne("fer", chez, "voisin")
	l["wagons"] = ["voyageurs", "couvert", "plat", "tombereau", "citerne"]
	l["vend"] = "bois"
	tr.quai(cle)["tas"]["houille"] = 63.0
	var k2: String = Transports.cle_de(quai)
	if cite.routier.desservis().has(k2):
		tr.ligne("route", k2, "quai_marchandises")["wagons"] = ["benne", "plateau", "camion_frigo", "semi"]
		tr.choix_du_quai(k2)
		tr.compter(0.3)
	for p in [["lignes", {"moyen": "fer"}], ["mine", {"lieu": cle}], ["machine", {"moyen": "fer", "ligne": cle, "choix": "engin"}], ["voisin", {"moyen": "fer", "ligne": chez}],
			["vend", {"moyen": "fer", "ligne": chez, "choix": "vend"}], ["achete", {"moyen": "fer", "ligne": chez, "choix": "achete"}],
			["route", {"moyen": "route"}], ["quai", {"moyen": "route", "ligne": k2, "choix": "quai"}]]:
		hud._ouvrir("transports", p[1])
		await images(12)
		await prendre("fenetre_" + p[0])
