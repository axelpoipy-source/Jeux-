extends SceneTree
## Captures des canaux de pierre (images à montrer à Axel). Usage : godot --path . --resolution 960x540
## -s tests/capture_canaux.gd -- dossier [suffixe] [doigt] ; sans --headless (xvfb-run).

var Aide: GDScript
var En: GDScript
var _dossier := "/tmp"
var _suffixe := ""
var _p: Node
var _n := 0


func _initialize() -> void:
	Aide = load("res://tests/aide_canaux.gd")
	En = load("res://scripts/enceinte.gd")
	var a := OS.get_cmdline_user_args()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720) if "vue3d" in a else Vector2i(1920, 1080) if not "doigt" in a else Vector2i(1600, 720))
	if a.size() > 0:
		_dossier = a[0]
	if a.size() > 1:
		_suffixe = a[1]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_canaux.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	if "vue3d" in a:
		RenderingServer.render_loop_enabled = false


func _process(_d: float) -> bool:
	_n += 1
	if _n == 3:
		_p.nouvelle_partie(7)
	if _n == 12:
		_jouer()
	return false


func _attendre(images: int) -> void:
	for i in images:
		await process_frame


func _photo(nom: String) -> void:
	_p.hud._phrase.visible = false
	var v = _p.vue3d if _p != null else null
	if v != null and v.active:                 # « vue3d » : rien ne se dessine entre deux images ; on attend que le pays soit posé
		for i in 900:
			if v.complet() and v.a_refaire.is_empty():
				break
			await process_frame
		RenderingServer.render_loop_enabled = true
		await _attendre(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [_dossier, nom, _suffixe])
	print("photo ", nom)
	if v != null:
		RenderingServer.render_loop_enabled = false      # demande --fixed-fps 60


func _batir(id: String, p: Vector2) -> void:
	_p.camp._faucher(_p.camp.rect_de(id, p))
	for o in _p.monde.autour(p, 55.0):
		if o.rayon_solide > 0.0 and o.def.get("action", "") == "abattre":
			_p.monde.retirer_objet(o)
	_p.monde.placer_objet(id, p)


func _jouer() -> void:
	var etat = root.get_node("Etat")
	var techno = root.get_node("Technologies")
	var carte: Node = _p.monde
	for t in ["agriculture", "poterie", "irrigation", "beton", "eau_courante", "bains"]:
		techno.maitriser(t)
	_p.hud.fermer_panneau()
	paused = false
	Input.warp_mouse(Vector2(4, 400))
	_p.hud.guide.set_process(false)
	_p.hud.guide.visible = false
	_p.hud.guide._carte.visible = false
	_p.hud.guide._fleche.visible = false
	var site: Dictionary = Aide.rive(carte, _p.humain.position, 15, 6, [Vector2i(1, 0), Vector2i(-1, 0)])
	var t: Vector2i = site["tete"]
	var d: Vector2i = site["dir"]
	var au := func(i: float, j: float) -> Vector2: return En.centre_de(t) + Vector2(d.x * i, j) * 20.0
	var ici: Vector2 = au.call(8, 0)
	_p.humain.position = ici
	await _attendre(60)
	for o in carte.autour(ici, 260.0):
		if o.position.distance_to(ici) < 170.0 or o.def.get("action", "") == "abattre":
			if o.def["id"] != "feu_tribu" and carte.eau_a(o.position) == 0:
				carte.retirer_objet(o)
	carte.placer_objet("feu_tribu", au.call(11, -3))
	_batir("four_potier", au.call(7.5, -1.6))
	_batir("bains", au.call(4.5, -2.0))
	_batir("fontaine", au.call(14, -1.4))
	_batir("maison_torchis", au.call(14, -5))
	_batir("maison_torchis", au.call(8, -5))
	var ch: Node = carte.champs
	var graines: Array = ch.conf()["cultures"].keys()
	for i in range(0, 11):
		for j in 5:
			var c: Vector2i = ch.case_de(au.call(5, 1.4)) + Vector2i(i * d.x, j)
			if (i + j * 2) % 13 == 12 and j == 4 or i > 8 + j % 2:
				continue
			ch._ouvrir(c, {"c": graines[0] if i < 6 else graines[1 % graines.size()], "t": etat.temps_jeu - 60.0 * (5 - j), "av": ""})
	_p.humain.position = au.call(10, 0.4)
	etat.ajouter({"pierre": 80})
	_p._zoom_cible = 1.5
	await _attendre(80)
	await _photo("1_avant")
	_p.commencer_placement(_p.camp.recette("batir_canal"))
	_p.hud._souris = not ("doigt" in OS.get_cmdline_user_args())
	var tr: Node = _p.hud.trace
	var cases := []
	for i in 14:
		cases.append(t + Vector2i(d.x * i, 0))
	for k in cases:
		tr._ajouter(k)
	tr._changer()
	await _attendre(70)
	await _photo("2_trace")
	tr.arreter()
	Aide.creuser(carte, cases)
	_p.humain.annuler()
	_p.humain.position = au.call(10, -0.6)
	_p._zoom_cible = 1.5
	await _attendre(90)
	await _photo("3_eau")
	_p._zoom_cible = 2.5
	_p.humain.position = au.call(2, -0.8)
	await _attendre(90)
	await _photo("4_prise")
	_p.humain.position = au.call(12.6, 0.6)
	await _attendre(90)
	await _photo("5_fontaine")
	# l'hiver : la neige alentour, l'eau qui court toujours
	etat.temps_jeu = etat._tribu()["duree_jour_s"] * float(root.get_node("Donnees").saisons["duree_jours"]) * 2.5
	_p._zoom_cible = 1.5
	_p.humain.position = au.call(10, -0.6)
	await _attendre(150)
	await _photo("6_hiver")
	quit()
