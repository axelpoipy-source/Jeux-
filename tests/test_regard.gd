extends SceneTree
## Voir par les yeux du personnage, et la caméra libre du créatif, en 3D (Axel, 1er janvier).
## godot --headless --fixed-fps 60 --path . -s tests/test_regard.gd
var _ko := 0
var p: Node


func _dire(ok: bool, quoi: String) -> void:
	printerr("  ok  " if ok else "  ÉCHEC  ", quoi)
	_ko += 0 if ok else 1


func _passer(n: int) -> void:
	for i in n:
		await process_frame


func _doigt(a: Vector2, b: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.device = InputEvent.DEVICE_ID_EMULATION
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = a
	e.pressed = true
	p.hud._unhandled_input(e)
	if a != b:
		for i in 4:
			var m := InputEventMouseMotion.new()
			m.device = InputEvent.DEVICE_ID_EMULATION
			m.position = a.lerp(b, (i + 1) / 4.0)
			m.relative = (b - a) / 4.0
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
			p.hud._unhandled_input(m)
	var f := e.duplicate()
	f.pressed = false
	f.position = b
	p.hud._unhandled_input(f)


func _initialize() -> void:
	var etat := root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://test_regard.json"
	etat.effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	await _passer(3)
	_dire(not etat.option("yeux"), "on commence vu de dehors")
	await p.nouvelle_partie(7)
	p.hud.fermer_panneau()
	etat.creatif = true
	var v: Node3D = p.vue3d
	var r: Node = v.regard
	var h: Node2D = p.humain
	for o in p.monde.autour(h.position, 300.0):
		p.monde.retirer_objet(o)
	await _passer(60)
	_dire(r.part == 0.0 and v.camera.position.distance_to(v.vers3(h.position, 1.5)) > 2.0, "la caméra le suit de dehors")
	# ------------------------------------------------ par ses yeux
	r.choisir_yeux(true)
	await _passer(60)
	var a: Node3D = v._acteurs[h.get_instance_id()]
	_dire(r.part == 1.0, "on entre dans sa tête")
	_dire(_taille_tete(r) < 0.1, "on ne la voit plus de l'intérieur")
	_dire(v.camera.position.distance_to(a.ou_est_la_tete()) < 0.35, "la caméra est à la place de ses yeux")
	_dire(v.point_vise(root.get_visible_rect().size * Vector2(0.5, 0.95)) != h.rect_clic().get_center(), "on ne se vise pas soi-même")
	for l in [0.0, 1.7, -2.4]:
		v.lacet = l
		var d := h.position
		Input.action_press("haut")
		await _passer(40)
		Input.action_release("haut")
		await _passer(40)
		var vers: Vector3 = -v.camera.global_basis.z
		_dire((h.position - d).normalized().dot(Vector2(vers.x, vers.z).normalized()) > 0.98, "il avance vers où il regarde (%d degrés)" % roundi(rad_to_deg(l)))
		_dire(absf(angle_difference(a._cap, l + PI)) < 0.15, "et son corps y fait face")
	var avant: float = v.lacet
	_doigt(Vector2(500, 200), Vector2(600, 200))
	_dire(angle_difference(avant, v.lacet) < -0.2, "un doigt qui glisse tourne le regard")
	var t: float = r.tangage
	_doigt(Vector2(500, 200), Vector2(500, 120))
	_dire(r.tangage > t + 0.1, "et le lève")
	# ce qu'il a devant lui passe avant ce qui est plus près, derrière
	v.lacet = 0.0
	r.tangage = -0.55
	r._penche = 0.0
	var devant: Node = p.monde.placer_objet("silex_sol", h.position + Vector2(0, -18))
	r.tangage = -atan2(1.55, 18.0 / 16.0)
	await _passer(20)
	_dire(r.sous_les_yeux(h) == devant, "la main va à ce qu'il regarde")
	r._sans_main = 9.0
	h.geste(1.0, Callable(), h.position + Vector2(40, 0), "ramasser")
	await _passer(40)
	_dire(absf(angle_difference(v.lacet, -PI / 2.0)) < 0.35, "il se tourne vers ce qu'il fait")
	await _passer(60)
	p.commencer_placement(load("res://scripts/creatif.gd").a_poser(["hutte_herbes"]))
	await _passer(60)
	_dire(r.part == 0.0, "un plan qu'on tient se pose vu de dehors")
	p.annuler_placement()
	await _passer(60)
	_dire(r.part == 1.0, "puis on revient à ses yeux")
	_dire(v.vers_ecran(h.position + Vector2(-sin(v.lacet), -cos(v.lacet)) * -200.0).length() > 5000.0, "ce qui est derrière lui n'est pas à l'écran")
	p.zoomer(-1)
	await _passer(60)
	_dire(r.part == 0.0 and not etat.option("yeux"), "reculer le montre de dehors")
	await _passer(40)
	_dire(_taille_tete(r) > 0.9, "et sa tête est revenue")
	# ------------------------------------------------ la caméra libre
	etat.creatif = false
	r.ouvrir_libre()
	_dire(not r.libre, "pas de caméra libre en survie")
	etat.creatif = true
	r.ouvrir_libre()
	_dire(r.libre, "en créatif, elle s'envole")
	var reste := h.position
	var ou: Vector2 = r.lieu
	r.tangage = 0.0
	Input.action_press("haut")
	Input.action_press("sauter")
	await _passer(150)
	Input.action_release("haut")
	Input.action_release("sauter")
	_dire(h.position.distance_to(reste) < 1.0, "lui attend")
	_dire(r.lieu.distance_to(ou) > 100.0, "elle avance")
	_dire(r.haut > v.hauteur(r.lieu) + 4.0, "et monte")
	_dire(p.monde.regard.distance_to(r.lieu) < 1.0, "le paysage se charge autour d'elle")
	r.tangage = -1.4
	Input.action_press("haut")
	await _passer(400)
	Input.action_release("haut")
	_dire(r.haut >= maxf(v.hauteur(r.lieu), v.eau(r.lieu)) + 0.3, "elle ne passe pas sous le sol")
	r.fermer_libre()
	await _passer(30)
	_dire(is_nan(p.monde.regard.x) and v.camera.position.distance_to(v.vers3(h.position, 1.5)) < 30.0, "elle revient à lui")
	p.hud.basculer("menu")
	await _passer(3)
	_dire(p.hud.find_child("Yeux", true, false) != null and p.hud.find_child("CameraLibre", true, false) != null, "les Réglages les proposent")
	etat.regler_option("yeux", false)
	printerr("TOUT EST BON" if _ko == 0 else "%d ÉCHEC(S)" % _ko)
	quit(_ko)


func _taille_tete(r: Node) -> float:
	return r._os.get_bone_global_pose(r._os.find_bone("tete")).basis.get_scale().x
