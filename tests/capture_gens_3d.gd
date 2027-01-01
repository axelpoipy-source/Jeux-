extends SceneTree
## Le personnage en mouvement, filmé de près (images à assembler) : ses gestes, l'arbre contre lui, l'eau où il entre.
## xvfb-run -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 -s tests/capture_gens_3d.gd -- dossier scène [une image sur n]
## Scènes : arbre (au pied du plus proche arbre), marche, course, saut, nage.

var _p: Node
var _d: String
var _n := 0
var _pas := 6


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_d = a[0]
	_pas = int(a[2]) if a.size() > 2 else 6
	RenderingServer.render_loop_enabled = false
	var etat := root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://capture_gens.json"
	etat.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	_p.forcer_3d = true
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(7)
	_p.hud.fermer_panneau()
	etat.creatif = true
	etat.temps_jeu = 0.45 * float(etat._tribu()["duree_jour_s"])
	if OS.get_environment("PALIER") != "":
		_p.vue3d.regler_la_qualite(int(OS.get_environment("PALIER")))
	await call(a[1])
	quit()


func _attendre() -> void:
	_p.monde.suivre(_p.humain.position, true)
	_p._cadrer()
	var n := 0
	while n < 1500 and (n < 90 or not _p.vue3d.complet()):
		await process_frame
		n += 1


func _filmer(duree: float, chaque := Callable()) -> void:
	for i in int(duree * 60.0):
		if chaque.is_valid():
			chaque.call(i)
		var garde := i % _pas == 0
		RenderingServer.render_loop_enabled = garde
		await process_frame
		if garde:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%04d.png" % [_d, _n])
			_n += 1
	RenderingServer.render_loop_enabled = false


func _camera(lacet: float, plongee: float, zoom: float) -> void:
	_p.vue3d.lacet = deg_to_rad(lacet)
	_p.vue3d.plongee = deg_to_rad(plongee)
	_p._zoom_cible = zoom


func arbre() -> void:
	var mieux: Node = null
	for o in _p.monde.autour(_p.humain.position, 700.0):
		if "def" in o and str(o.def.get("action", "")) == "abattre" and (mieux == null or o.position.distance_to(_p.humain.position) < mieux.position.distance_to(_p.humain.position)):
			mieux = o
	print(mieux.def["id"], " ", mieux.position, " manque ", mieux.outil_manquant())
	for k in 4:
		_p.humain.position = mieux.position + Vector2.from_angle(k * PI / 2.0 - PI / 2.0) * 20.0
		_camera(0, 32, 3)
		await _attendre()
		await _filmer(0.1)


## Les touches du joueur : ce que le jeu en fait.
func _touches(l: Array) -> void:
	for t in ["haut", "bas", "gauche", "droite", "courir", "sauter"]:
		if InputMap.has_action(t):
			if t in l:
				Input.action_press(t)
			else:
				Input.action_release(t)


func marche() -> void:
	_camera(0, 12, 4)
	await _attendre()
	await _filmer(3.5, func(i): _touches(["droite"] if i > 20 and i < 150 else []))


func course() -> void:
	_camera(0, 12, 4)
	await _attendre()
	await _filmer(4.0, func(i): _touches(["droite", "courir"] if i > 20 and i < 120 else (["gauche", "courir"] if i >= 120 and i < 190 else [])))


## Les pierres à côté du personnage : sont-elles à sa taille ?
func pierres() -> void:
	var h: Vector2 = _p.humain.position
	for o in _p.monde.autour(h, 400.0):
		_p.monde.retirer_objet(o)
	var l := ["silex_sol", "pyrite_sol", "galets_1", "galets_2", "galets_3", "ocre_sol", "argile_sol", "craie_petite", "graviers_etain", "roche_plate_1",
		"bloc_gres", "craie_ronde", "craie_eboulee", "rocher_moussu_1", "calcaire_1", "granit_1", "granit_3", "gres_1", "basalte_1", "kopje_1", "bloc_granite", "bloc_basalte", "aiguille_1", "bloc_erratique_1"]
	for k in l.size():
		_p.monde.placer_objet(l[k], h + Vector2((k % 8 - 3.5) * 38.0, -34.0 - 44.0 * (k / 8)))
	_camera(0, 28, 1.6)
	for id in ["silex_sol", "granit_1"]:
		var d: Dictionary = root.get_node("Donnees").objets[id]
		print("dit ", id, " ", _p.vue3d.echelle_de(d), " ", _p.vue3d.pose_de(d, "", h, Vector3.ZERO).basis.get_scale())
	await _attendre()
	await _filmer(0.05)
