extends SceneTree
## Les gens qui vivent, à plat ou en 3D : images à assembler, ou photos de la fenêtre « parler ».
## xvfb-run -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 -s tests/capture_ames.gd -- dossier scène [une image sur n] [plat]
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
	heure(0.45)
	A = _p.monde.ames
	A.arretees = true
	await call(a[1])
	quit()


func heure(h: float) -> void:
	etat.temps_jeu = h * float(etat._tribu()["duree_jour_s"])


func attendre() -> void:
	_p.monde.suivre(_p.humain.position, true)
	_p._cadrer()
	var n := 0
	while n < 1500 and (n < 60 or (_p.vue3d != null and not _p.vue3d.complet())):
		await process_frame
		n += 1


func filmer(s: float) -> void:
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
	await attendre()
	var m := membres()
	A.causer(m.slice(0, 3), 3)
	A.causer(m.slice(3, 5), 3)
	await filmer(18.0)


func veillee() -> void:
	await tribu(5)
	etat.signaler("naissance")
	A.disperser(_p.humain.position, 999.0)
	heure(0.95)
	while not etat.est_nuit():
		etat.temps_jeu += 10.0
	await attendre()
	for i in 20:
		if A._veiller(membres()[0]):
			break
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
	_bronze()
	var c: Vector2 = await tribu(3)
	var o: Node = _p.monde.placer_objet("maison_briques", _p._place_libre_pres_de(c + Vector2(120, 30), 0))
	_p.humain.position = o.position + Vector2(0, 20)
	await attendre()
	await _p.interieurs.entrer(o)
	await attendre()
	print("habitants : ", A.occupants.gens.size())
	A.arretees = false
	await filmer(20.0)


func _bronze() -> void:
	var T := root.get_node("Technologies")
	for t in root.get_node("Donnees").technologies:
		if t["id"] in ["bronze", "maitrise_feu", "briques", "ecriture"]:
			T.etats[t["id"]] = {"etat": T.MAITRISEE, "progres": {}}
	etat.cite = {} if etat.cite.is_empty() else etat.cite
	_p.monde.cite.naitre() if _p.monde.cite.has_method("naitre") else null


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
