extends SceneTree
## Les gens qui vivent, à plat ou en 3D : images à assembler, ou photos de la fenêtre « parler ».
## xvfb-run -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 -s tests/capture_ames.gd -- dossier scène [une image sur n] [secondes] [plat]
## Scènes : causerie (ceux de la tribu près du feu), veillee, place (le marché de la cité), maison, parler, gestes (tous les
## gestes l'un après l'autre).

const Aide := preload("res://tests/aide_cite.gd")
var _p: Node
var _d: String
var _n := 0
var _pas := 6
var etat: Node
var A: Node


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_d = a[0]
	_pas = int(a[2]) if a.size() > 2 else 6
	RenderingServer.render_loop_enabled = false
	etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://capture_ames.json"
	etat.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	_p.forcer_3d = not "plat" in a
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(7)
	_p.hud.fermer_panneau()
	etat.creatif = true
	etat.monde_creatif["epoque"] = "prehistoire"
	Input.warp_mouse(Vector2(4, 500))
	heure(0.45)
	if OS.get_environment("PALIER") != "" and _p.vue3d != null:      # un film sans carte graphique : plus léger
		_p.vue3d.regler_la_qualite(int(OS.get_environment("PALIER")))
	A = _p.monde.ames
	A.arretees = true
	await call(a[1])
	quit()


func heure(h: float) -> void:
	etat.temps_jeu = h * float(etat._tribu()["duree_jour_s"])


func attendre() -> void:
	if OS.get_environment("ZOOM") != "":
		_p._zoom_cible = OS.get_environment("ZOOM").to_float()
	_p.monde.suivre(_p.humain.position, true)
	_p._cadrer()
	var n := 0
	while n < 1500 and (n < 60 or (_p.vue3d != null and not _p.vue3d.complet())):
		await process_frame
		n += 1


func filmer(s: float) -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 3 and a[3].is_valid_float():
		s = a[3].to_float()
	for i in int(s * 60.0):
		if i % _pas == 0:
			await photo("%05d" % _n)
			_n += 1
		else:
			await process_frame


func photo(nom: String) -> void:
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	if nom.is_valid_int():
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_d, nom], 0.95)
	else:
		root.get_texture().get_image().save_png("%s/%s.png" % [_d, nom])


func tribu(n: int) -> Vector2:
	var c: Vector2 = _p._place_libre_pres_de(_p.humain.position + Vector2(30, -20), 1)
	_p.monde.placer_objet(str(root.get_node("Donnees").population["tribu"]["camp_objet"]), c)
	for k in n:
		etat.ajouter_membre(25.0)
	for i in 5:
		await process_frame
	var k := 0
	for h in _p.humains.values():
		if h != _p.humain:
			h.position = _p._place_libre_pres_de(c + Vector2.from_angle(k * TAU / n) * 34.0, 0)
			h.annuler()
			k += 1
	_p.humain.position = _p._place_libre_pres_de(c + Vector2(6, 46), 0)
	A._relever()
	return c


func membres() -> Array:
	return A.corps.values().filter(func(f): return f.ame.genre == "membre" and not f.n.selectionne)


func causerie() -> void:
	await tribu(5)
	etat.signaler("naissance")
	A.disperser(_p.humain.position, 999.0)
	_p.humain.position = _p._place_libre_pres_de(_p.humain.position + Vector2(-44, 0), 0)
	await attendre()
	var m := membres()
	A.causer(m.slice(0, 3), 3)
	A.causer(m.slice(3, 5), 3)
	for f in m:
		print("habitants : ", f.ame.nom, " va en ", f.place, " ", A._praticable(f.place, f.n), " ", _p.monde.autour(f.place, 30.0).map(func(o): return "%s %d" % [o.def["categorie"], o.position.distance_to(f.place)]))
	for i in 400:                       # ils se sont rejoints et salués
		await process_frame
	await filmer(18.0)


func veillee() -> void:
	await tribu(5)
	etat.signaler("naissance")
	A.disperser(_p.humain.position, 999.0)
	heure(0.0)
	while not etat.est_nuit():
		etat.temps_jeu += 5.0
	await attendre()
	_p.humain.position = _p._place_libre_pres_de(_p.humain.position + Vector2(-52, 0), 0)
	_p._cadrer()
	for i in 20:
		if A._veiller(membres()[0]):
			break
	for i in 420:
		await process_frame
	await filmer(22.0)


func gestes() -> void:
	await tribu(1)
	await attendre()
	var f = membres()[0]
	f.n.position = _p._place_libre_pres_de(_p.humain.position + Vector2(0, -24), 0)
	A._ouvrir("joueur", [f])
	for g in root.get_node("Donnees").ames["mimiques"]:
		if g == "note":
			continue
		A._mimer(f, g, _p.humain.position)
		for i in 50:
			await process_frame
		await photo("geste_" + g)


func maison() -> void:
	etat.creatif = false
	var c: Vector2 = await Aide.ville(_p)
	_p.hud.fermer_panneau()
	etat.creatif = true
	etat.monde_creatif["epoque"] = "antiquite"
	heure(0.45)
	var o: Node = _p.monde.placer_objet("maison_briques", _p._place_libre_pres_de(c + Vector2(260, 0), 0))
	await _p.interieurs.entrer(o)
	await attendre()
	for i in 90:
		await process_frame
	var chez: Array = A.corps.values().filter(func(f): return f.n in A.occupants.gens)
	print("habitants : ", chez.size())
	if chez.size() > 1:
		A.causer(chez.slice(0, 3), 4)
	for i in 420:
		await process_frame
	await filmer(20.0)


func place() -> void:
	etat.creatif = false
	var c: Vector2 = await Aide.ville(_p)
	_p.hud.fermer_panneau()
	print("habitants : ville en ", c, " ", _p.monde.cite.population())
	_p.humain.position = _p._place_libre_pres_de(c + Vector2(0, 46), 1)
	heure(0.45)
	A.arretees = false
	etat.creatif = true                 # ni faim ni conseils pendant qu'on filme
	etat.monde_creatif["epoque"] = "antiquite"
	for o in _p.monde.autour(_p.humain.position + Vector2(0, 30), 110.0):      # un sol dégagé, comme une place qu'on entretient
		if str(o.def.get("categorie", "")) in ["vegetation", "arbre", "buisson", "plante", "decor"] and o.position.y > c.y + 20.0:
			_p.monde.retirer_objet(o)
	await attendre()
	for i in 40:
		_p.monde.cite._suivre_passants()
	for i in 240:
		await process_frame
	print("habitants : ", A.corps.values().map(func(f): return f.ame.genre))
	await filmer(20.0)


func parler() -> void:
	await tribu(3)
	etat.signaler("naissance")
	A.disperser(_p.humain.position, 999.0)
	await attendre()
	_p.hud.ouvrir_causerie(membres()[0].n)
	for i in 90:
		await process_frame
	await photo("parler_0")
	for q in ["humeur", "nouvelles", "vu"]:
		_p.hud._panneau.find_child(q, true, false).pressed.emit()
		for i in 80:
			await process_frame
		await photo("parler_" + q)
