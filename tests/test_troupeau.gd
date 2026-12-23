extends SceneTree
## Une harde ne s'entasse pas (fil critique, 23/12) : au repos, en fuite et une fois reformée, chaque bête
## garde autour d'elle un écart irrégulier, et la harde reste groupée.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_troupeau.gd [-- dossier] (avec un
## dossier et un affichage : captures).
var _p: Node
var _ok := true
var _dossier := ""


func _initialize() -> void:
	var e := root.get_node("Etat")
	e.FICHIER_SAUVEGARDE = "user://sauvegarde_troupeau_test.json"
	e.effacer_sauvegarde()
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dossier = a[0]
		DirAccess.make_dir_recursive_absolute(_dossier)
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	_jouer.call_deferred()


func _v(c: bool, t: String) -> void:
	print(("ok " if c else "ÉCHEC ") + t)
	_ok = _ok and c


func _attendre(s: float) -> void:
	var t := 0.0
	while t < s:
		await process_frame
		if paused:
			_p.hud.fermer_panneau()
		t += root.get_process_delta_time()


func _photo(nom: String, ou: Vector2) -> void:
	if _dossier != "":
		# le meneur se cache dans la harde, sans l'effrayer : la caméra le suit
		var avant: Vector2 = _p.humain.position
		_p.humain.position = ou
		paused = true
		_p.process_mode = Node.PROCESS_MODE_ALWAYS
		_p.monde.process_mode = Node.PROCESS_MODE_PAUSABLE
		for i in 90:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_dossier + "/" + nom + ".png")
		_p.process_mode = Node.PROCESS_MODE_INHERIT
		paused = false
		_p.humain.position = avant


## Paires de bêtes dessinées presque l'une sur l'autre.
func _entassees(l: Array) -> int:
	var n := 0
	for i in l.size():
		for j in i:
			var d: Vector2 = l[i].position - l[j].position
			if absf(d.x) < l[i]._largeur * 0.4 and absf(d.y) < l[i]._largeur * 0.2:
				n += 1
	return n


func _milieu(l: Array) -> Vector2:
	var c := Vector2.ZERO
	for o in l:
		c += o.position / l.size()
	return c


func _etendue(l: Array) -> float:
	var c := _milieu(l)
	return l.map(func(o): return o.position.distance_to(c)).max()


func _jouer() -> void:
	for i in 3:
		await process_frame
	_p.nouvelle_partie(7)
	await _attendre(2.0)
	if _p.hud.guide:
		_p.hud.guide.visible = false
	var lieu: Vector2 = _p.humain.position
	for r in range(0, 1500, 60):
		for k in 12:
			var q: Vector2 = _p.humain.position + Vector2.from_angle(TAU * k / 12.0) * r
			if lieu == _p.humain.position and range(12).all(func(j): return [60.0, 160.0, 260.0].all(func(d): return not _p.monde.eau_bloque(q + Vector2.from_angle(TAU * j / 12.0) * d))):
				lieu = q
	for id in ["renne", "mammouth"]:
		_p.humain.position = lieu + Vector2(0, 200)
		await _attendre(1.5)
		for o in _p.monde.autour(lieu, 400.0):
			if o.def.has("comportement"):
				o.visible = false
				o.process_mode = Node.PROCESS_MODE_DISABLED
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		# posées comme par le générateur, dans un mouchoir
		var t := {"centre": lieu, "cible": lieu, "membres": [], "fuite": -1.0, "menace": Vector2.ZERO, "pause": 0.0}
		var l: Array = t["membres"]
		while l.size() < 12:
			var q: Vector2 = lieu + Vector2(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.6)) * 60.0
			if not _p.monde.libre(q, 3.0):
				continue
			var o = _p.monde.placer_objet(id, q)
			o.cle = "harde:%d" % l.size()
			o.troupeau = t
			l.append(o)
		var debut := _entassees(l)
		await _attendre(6.0)
		_v(_entassees(l) <= 1 and debut > 2, "%s : au repos, la harde s'aère (%d paires entassées, puis %d)" % [id, debut, _entassees(l)])
		var ecarts: Array = l.map(func(o): return o._espace)
		_v(ecarts.max() > ecarts.min() * 1.2, "%s : les écarts sont irréguliers (%.0f à %.0f)" % [id, ecarts.min(), ecarts.max()])
		await _photo(id + "_repos", _milieu(l))
		_p.humain.position = l[0].position + Vector2(0, 25)
		var pire := 0
		for k in 8:
			await _attendre(0.5)
			if k > 0:
				pire = maxi(pire, _entassees(l))
		_v(l[0]._peur == "fuite" and pire <= 1, "%s : en fuite, elles ne se confondent pas (%d)" % [id, pire])
		_p.humain.position = _milieu(l) + Vector2(0, 700)
		await _attendre(15.0)
		_v(_entassees(l) <= 1, "%s : reformée après la fuite sans s'entasser (%d)" % [id, _entassees(l)])
		_v(_etendue(l) < 420.0, "%s : et toujours ensemble (%.0f)" % [id, _etendue(l)])
		for o in l.duplicate():
			_p.monde.retirer_objet(o)
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
