extends SceneTree
## Images du pont qui s'adapte à la largeur de l'eau : son plan et son prix au mètre, le chantier à
## moitié monté, un petit et un grand pont franchis, sa carte dans les Bâtiments, sa page du livre.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s tests/capture_pont.gd -- dossier [tactile] [graine]

var _partie: Node
var _dossier := "/tmp"
var _tactile := false
var _graine := 7
var _pont: GDScript


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	_tactile = "tactile" in args
	for a in args.slice(1):
		if a.is_valid_int():
			_graine = int(a)
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_pont_%s.json" % _tactile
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


## Des points d'eau où un pont se jette, un par plage de longueurs [type d'eau, mini, maxi, en biais ?].
func _passages(voulus: Array) -> Array:
	var k: Node = _partie.monde
	var res := []
	for v in voulus:
		res.append(Vector2.INF)
	for r in range(2, 150):
		for a in 24:
			var q: Vector2 = (k.gen.depart + Vector2.from_angle(TAU * a / 24.0) * r * 24.0).round()
			var type: int = k.eau_a(q)
			if type == 0 or not voulus.any(func(v): return v[0] == type and res[voulus.find(v)] == Vector2.INF):
				continue
			var t: Dictionary = _pont.franchir(k, q)
			if not t.has("a"):
				continue
			var d: Vector2 = t["b"] - t["a"]
			var biais: bool = minf(absf(d.x), absf(d.y)) > d.length() * 0.35
			for i in voulus.size():
				var v: Array = voulus[i]
				if res[i] == Vector2.INF and res.all(func(x): return x.distance_to(q) > 200.0) and v[0] == type and d.length() >= v[1] and d.length() <= v[2] and biais == v[3]:
					res[i] = q
	return res


func _aller(q: Vector2) -> void:
	_partie.humain.annuler()
	_partie.humain.position = q
	_partie.monde.suivre(q, true)
	await images(20)


func _jouer() -> void:
	Input.warp_mouse(Vector2(4, 400))
	_pont = load("res://scripts/pont.gd")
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
	root.get_node("Technologies").etats["pont_rondins"]["etat"] = "maitrisee"
	root.get_node("Technologies").progression_changee.emit()
	var k: Node = _partie.monde
	var camp: Node = _partie.camp
	var r: Dictionary = camp.recette("construire_pont")
	var ou := _passages([[3, 30.0, 100.0, false], [4, 110.0, 260.0, false], [4, 180.0, 480.0, true]])
	print(ou)
	var noms := ["ruisseau", "fleuve", "biais"]
	for i in ou.size():
		if ou[i] == Vector2.INF:
			continue
		var q: Vector2 = ou[i]
		await _aller(q)
		var t: Dictionary = _pont.franchir(k, q)
		if not t.has("a"):
			continue
		await _aller(t["a"])
		if i == 1:
			etat.ajouter({"bois": 9, "fibres": 4})
			_partie.commencer_placement(r)
			Input.warp_mouse(root.get_final_transform() * (k.get_canvas_transform() * q))      # le plan suit le pointeur
			await images(3)
			hud._souris = not _tactile
			_partie.deplacer_placement(q)
			await images(20)
			await prendre("1_plan_prix")
			_partie.deplacer_placement(q)
			_partie.valider_placement()
			Input.warp_mouse(Vector2(4, 400))
			await images(5)
			_partie.humain.annuler()
			var o: Node = camp.chantiers()[0]
			var m: int = _pont.metres(t["a"].distance_to(t["b"]))
			for g in maxi(1, m * 2 / 3):
				etat.ajouter({"bois": 2})
				camp.avancer(o)
				await images(3)
			await images(40)
			await prendre("2_chantier")
			while is_instance_valid(o) and o in camp.chantiers():
				etat.ajouter({"bois": 2, "fibres": 1})
				camp.avancer(o)
			await images(20)
		else:
			k.poser_pont(t["a"], t["b"])
		_partie.humain.aller_vers(t["b"])
		for g in 400:
			await process_frame
			if _partie.humain.position.distance_to(t["a"]) > t["a"].distance_to(t["b"]) * 0.45:
				break
		await prendre("3_" + noms[i])
	hud.ouvrir_batiment("construire_pont")
	await images(40)
	await prendre("4_livre")
	hud.fermer_panneau()
	hud.basculer("camp")
	await images(40)
	await prendre("5_batiments")
	quit()
