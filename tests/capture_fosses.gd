extends SceneTree
## Images des fossés et des canaux creusés dans le sol en 3D (Axel, 2 janvier 2027), dans le vrai jeu :
## xvfb-run -s "-screen 0 1280x720x24" godot --fixed-fps 60 --resolution 1280x720 --path . --rendering-driver opengl3 \
##   -s tests/capture_fosses.gd -- dossier [fosse] [trace] [dedans] [canal] [canal_terre]

var _p: Node
var En: GDScript                       # chargé une fois le jeu lancé : il lui faut ses données
var _d: String


func _initialize() -> void:
	En = load("res://scripts/enceinte.gd")
	var a := OS.get_cmdline_user_args()
	_d = a[0]
	RenderingServer.render_loop_enabled = false
	var etat := root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://capture_fosses_%d.json" % OS.get_process_id()
	etat.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	_p.forcer_3d = true
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(7)
	_p.hud.fermer_panneau()
	etat.creatif = true
	etat.temps_jeu = 0.42 * float(etat._tribu()["duree_jour_s"])
	for x in [_p.hud, _p.get("guide")]:
		if x is CanvasLayer or x is CanvasItem:
			x.visible = false
	var carte: Node = _p.monde
	var aide: GDScript = load("res://tests/aide_canaux.gd")
	var c: Vector2 = _p.humain.position
	for i in 4000:                         # une prairie au sec
		var q: Vector2 = c + Vector2.from_angle(i * 2.39996) * sqrt(float(i)) * 24.0
		if carte.gen.reseau.loin(q.x, q.y, 20.0) > 16.0 and not carte.touche_l_eau(Rect2(q - Vector2(200, 150), Vector2(400, 300))):
			c = En.centre_de(En.case_de(q))
			break
	if "fosse" in a or "trace" in a or "dedans" in a:
		aide.vider(carte, c, 260.0)
		var k0: Vector2i = En.case_de(c)
		var l := []                       # un tour avec son passage, un pan en biais, un embranchement
		for i in range(-7, 8):
			l.append(Vector2i(i, -4))
			if absi(i) > 1:
				l.append(Vector2i(i, 4))
		for j in range(-3, 4):
			l.append_array([Vector2i(-7, j), Vector2i(7, j)])
		for i in range(1, 6):
			l.append(Vector2i(7 + i, 4 + i))
		for i in range(1, 5):
			l.append(Vector2i(0, -4 - i))
		if "trace" in a:
			_p.humain.position = c
			_p.monde.suivre(c, true)
			for i in 400:
				await process_frame
			aide.vider(carte, c, 260.0)
			_p.hud.visible = true
			_p.commencer_placement(_p.camp.recette("creuser_fosse_defense"))
			_p.hud.trace._passe.append([{}])
			for q in l.slice(0, 24):
				_p.hud.trace._ajouter(k0 + q)
			_p.hud.trace._changer()
			_p.humain.position = c
			await _photo("trace", c, 1.5, 20, 48)
			_p.hud.trace.arreter()
			_p.hud.visible = false
		for q in l:
			carte.placer_objet("fosse_defense", En.centre_de(k0 + q))
		carte.fosses.a_refaire()
		_p.humain.position = c
		await _photo("fosse", c, 1.5, 20, 48)
		await _photo("fosse_pres", c + Vector2(-110, 50), 3.2, -35, 28)
		_p.humain.position = c + Vector2(60, 80)
		await _photo("fosse_dedans", c + Vector2(60, 80), 3.2, 10, 30)
	for f in ["canal", "canal_terre"]:
		if f in a:
			var s: Dictionary = aide.rive(carte, _p.humain.position, 12, 4, [Vector2i(1, 0), Vector2i(-1, 0)])
			var t: Vector2i = s["tete"]
			var v: Vector2i = s["dir"]
			aide.vider(carte, En.centre_de(t + v * 6), 200.0)
			var l := range(10).map(func(i): return t + v * i)
			l.append_array([t + v * 6 + Vector2i(0, 1), t + v * 6 + Vector2i(0, 2), t + v * 6 + Vector2i(0, 3), t + v * 7 + Vector2i(0, 4), t + v * 9 + Vector2i(0, -1), t + v * 9 + Vector2i(0, -2)])
			_p.humain.position = En.centre_de(t + v * 6)
			carte.suivre(_p.humain.position, true)
			for i in 300:
				await process_frame
			aide.vider(carte, _p.humain.position, 200.0)
			for k in l:
				carte.placer_objet(f, En.centre_de(k))
			carte.canaux.a_refaire()
			var ici: Vector2 = En.centre_de(t + v * 6)
			_p.humain.position = ici + Vector2(-20, -30)
			await _photo(f, ici, 1.9, 15, 45)
			await _photo(f + "_prise", En.centre_de(t + v), 3.0, -20, 32)
			for k in l:
				for o in carte.autour(En.centre_de(k), 8.0):
					if o.def.has("cloture"):
						carte.retirer_objet(o)
	quit()


func _photo(nom: String, p: Vector2, zoom: float, lacet: float, plongee: float) -> void:
	_p.humain.annuler()
	_p.humain.position = p if nom.ends_with("pres") or nom.ends_with("prise") else _p.humain.position
	_p.monde.suivre(_p.humain.position, true)
	_p._cadrer()
	_p._zoom_cible = zoom
	_p.vue3d.lacet = deg_to_rad(lacet)
	_p.vue3d.plongee = deg_to_rad(plongee)
	var n := 0
	while n < 1500 and (n < 400 or not _p.vue3d.complet() or not _p.vue3d.fosses._a_creuser.is_empty()):
		await process_frame
		n += 1
	RenderingServer.render_loop_enabled = true
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_d, nom])
	RenderingServer.render_loop_enabled = false
	print("image ", nom, " au fond : ", _p.vue3d.hauteur(_p.humain.position))
