extends SceneTree
## Captures de la grille d'eau (images à montrer à Axel). Usage : godot --path . --resolution 1600x720
## -s tests/capture_grille_eau.gd -- dossier [graine] ; sans --headless (xvfb-run).

var _dossier := "/tmp"
var _graine := 3
var _p: Node
var _n := 0


func _initialize() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 720))
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dossier = a[0]
	if a.size() > 1:
		_graine = int(a[1])
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_grille.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _process(_d: float) -> bool:
	_n += 1
	if _n == 3:
		_p.nouvelle_partie(_graine)
	if _n == 12:
		_jouer()
	return false


func _attendre(images: int) -> void:
	for i in images:
		await process_frame


func _photo(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_dossier, nom])
	print("photo ", nom)


func _jouer() -> void:
	var techno = root.get_node("Technologies")
	var carte: Node = _p.monde
	for t in ["feu", "hutte", "torchis", "maison_torchis", "palissade"]:
		if techno.etats.has(t):
			techno.maitriser(t)
	_p.hud.fermer_panneau()
	paused = false
	Input.warp_mouse(Vector2(4, 400))
	_p.hud.guide.set_process(false)
	_p.hud.guide._carte.visible = false
	_p.hud.guide._fleche.visible = false
	var aide = load("res://tests/aide_gue.gd")
	var c: Vector2i = aide.gue(carte, _p.humain.position)
	var feu: Node = aide.rempart(_p, c)
	for b in [["maison_torchis", Vector2(-70, 20)], ["maison_torchis", Vector2(72, 30)], ["hutte_herbes", Vector2(-20, -50)]]:
		var q: Vector2 = feu.position + b[1]
		if carte.eau_a(q) == 0 and carte.eau_a(q + Vector2(30, 0)) == 0 and carte.eau_a(q - Vector2(30, 0)) == 0:
			carte.placer_objet(b[0], q)
	root.get_node("Etat").ajouter({"bois": 30})
	await _attendre(60)
	_p.hud._souris = false
	_p.hud.trace.commencer("grille_eau")
	_p.hud._souris = false
	await _attendre(80)
	_p.hud._phrase.visible = false
	await _photo("1_outil")
	var cases: Array = _p.hud.trace.neuf.keys()
	_p.hud.trace.arreter()
	for k in cases:
		carte.placer_objet("grille_eau", carte.enceinte.centre_de(k))
		carte.enceinte.plantee(carte.enceinte.centre_de(k))
	_p._zoom_cible = 1.0
	await _attendre(90)
	_p.hud._phrase.visible = false
	print("fermée : ", carte.enceinte.fermee)
	await _photo("2_village")
	_p.humain.position = carte.au_sec(carte.enceinte.centre_de(cases[0]).lerp(feu.position, 0.25), 90.0)
	_p._zoom_cible = 2.0
	await _attendre(90)
	await _photo("3_de_pres")
	for i in cases.size():
		carte.enceinte.abimer(cases[i], 0.6 if i % 2 else 0.3)
	await _attendre(5)
	await _photo("4_abimee")
	# le rempart d'une ville voisine
	var viv: Node = carte.vivant
	root.get_node("Etat").temps_jeu += 360.0 * 60.0
	viv._eveiller(0.0)
	for id in techno.etats:
		viv.maitrises[id] = 0.0
	viv.invalider()
	_p.humain.position = carte.au_sec(viv.site(Vector2i(2, 0))["centre"], 200.0)
	await _attendre(30)
	viv.batir("2:0")
	_p._zoom_cible = 1.0
	await _attendre(150)
	_p.hud._phrase.visible = false
	_p.hud._couper_alerte()
	_p.hud.fermer_panneau()
	await _attendre(5)
	await _photo("5_voisins")
	quit()
