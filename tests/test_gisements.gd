extends SceneTree
## Gisements et mines (Axel, 1/1/2027) : data/gisements.json, scripts/gisements.gd, scripts/generateur_mine.gd.
## Des morceaux à ramasser au-dessus d'un gisement caché, une fosse qui se creuse en plaine, une galerie où l'on entre
## en montagne et qui avance quand son filon est vidé ; les mondes d'avant gardent leurs falaises à minerai.

var _echecs := 0
var _p: Node
var _m: Node
var _G: GDScript


func _ok(c: bool, quoi: String) -> void:
	print(("ok    " if c else "ÉCHEC ") + quoi)
	if not c:
		_echecs += 1


func _initialize() -> void:
	await process_frame
	_G = load("res://scripts/gisements.gd")
	_mondes()
	await _en_jeu()
	print("gisements : ", "tout va bien" if _echecs == 0 else "%d échec(s)" % _echecs)
	quit(mini(_echecs, 1))


## Ce que pose la génération, monde neuf et monde d'avant.
func _mondes() -> void:
	var etat = root.get_node("Etat")
	var n := {}
	var morceaux := 0
	var seuls := 0
	var hors := 0
	var fosse_mont := 0
	var gal_plaine := 0
	for graine in [7, 21]:
		etat.version_monde = etat.VERSION_MONDE
		var gen = load("res://scripts/generateur_carte.gd").new(graine)
		for cx in range(-9, 9):
			for cy in range(-9, 9):
				var d: Dictionary = gen.morceau(cx, cy)
				var coeurs: Array = d["objets"].filter(func(o): return _G.est(_def(o["id"])))
				var eclats: Array = d["objets"].filter(func(o): return str(o["cle"]).begins_with("m"))
				for c in coeurs:
					var def := _def(c["id"])
					var biome: String = d["biomes"][(floori(c["pos"].y / 16.0) - d["j0"]) * d["cote"] + floori(c["pos"].x / 16.0) - d["i0"]]
					var s: String = str(def.get("fosse", def.get("galerie", "")))
					n[c["id"]] = int(n.get(c["id"], 0)) + 1
					if def.has("fosse") and biome == "montagne":
						fosse_mont += 1
					if def.has("galerie") and biome != "montagne":
						gal_plaine += 1
					if def.has("fosse"):
						var la: Vector2 = c["pos"] / gen.case_u - Vector2(cx, cy) * gen.n_morceau
						if minf(minf(la.x, la.y), minf(gen.n_morceau - la.x, gen.n_morceau - la.y)) < 7.5:
							hors += 1
					var siens := eclats.filter(func(e): return e["id"] == _G.conf()["sortes"][s]["eclat"])
					morceaux += siens.size()
					if siens.size() < 2:
						seuls += 1
	print("gisements : ", n, " morceaux ", morceaux)
	_ok(n.size() >= 5, "plusieurs sortes de gisements")
	_ok(fosse_mont == 0 and gal_plaine == 0, "galerie en montagne, fosse ailleurs")
	_ok(hors == 0, "une fosse tient dans son morceau de carte")
	_ok(seuls == 0, "chaque gisement a ses morceaux à la surface")
	etat.version_monde = 5
	var vieux = load("res://scripts/generateur_carte.gd").new(7)
	var trouves := 0
	for cx in range(-9, 9):
		for cy in range(-9, 9):
			for o in vieux.morceau(cx, cy)["objets"]:
				trouves += int(_G.est(_def(o["id"])) or str(o["cle"]).begins_with("m"))
	_ok(trouves == 0, "un monde d'avant ne change pas")
	etat.version_monde = etat.VERSION_MONDE


func _def(id: String) -> Dictionary:
	return root.get_node("Donnees").objets.get(id, {})


func _en_jeu() -> void:
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://test_gisements.json"
	etat.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(7)
	_m = _p.monde
	var tech = root.get_node("Technologies")
	# un gisement de chaque genre, le plus près
	var fosse := await _trouver("fosse")
	_ok(fosse != null, "une fosse à creuser")
	if fosse:
		_ok(not fosse.visible or not fosse.def.has("visible_si"), "le gisement reste caché tant qu'on ne sait pas le voir")
		if fosse.def.has("visible_si"):
			tech.etats[fosse.def["visible_si"]["technologie"]] = {"etat": "maitrisee"}
			fosse._maj_visible_si()
		_ok(fosse.visible, "le gisement se voit une fois son savoir maîtrisé")
		var r := Rect2(fosse.position - Vector2(20, 20), Vector2(40, 20))
		_ok(_G.sous(_m, r) == fosse, "on ne bâtit pas sur un gisement")
		etat.inventaire.clear()
		etat.ajouter({"percuteur": 1})
		etat.equiper("percuteur")
		_ok(not fosse._verifier(true)["ok"], "le percuteur ne creuse pas la terre")
		etat.ajouter({"pic_andouiller": 1})
		etat.equiper("pic_andouiller")
		_ok(fosse._verifier(true)["ok"], "le pic creuse")
		var total := int(fosse.def["epuisement"]["apres_usages"])
		var minerai: String = fosse.def["minage"]["gisements"][0]["minerai"]
		fosse._agir(_p.humain.membre_id, true)
		_ok(etat.quantite(minerai) > 0, "le premier coup donne du minerai (%d %s)" % [etat.quantite(minerai), minerai])
		_ok(fosse.sprite.frame > 0, "le trou se voit dès le premier coup")
		for k in total - 1:
			etat.inventaire["pic_andouiller"] = 1
			fosse._agir(_p.humain.membre_id, true)
		_ok(fosse.epuise and fosse.visible, "la fosse finie reste là (%d coups, %d %s)" % [total, etat.quantite(minerai), minerai])
		_ok(_m.etats.has(fosse.cle), "la fosse est gardée avec la partie")
	var gal := await _trouver("galerie")
	_ok(gal != null, "une galerie à percer")
	if gal:
		if gal.def.has("visible_si"):
			tech.etats[gal.def["visible_si"]["technologie"]] = {"etat": "maitrisee"}
			gal._maj_visible_si()
		for k in int(gal.def["ouvert"]["apres_usages"]):
			if k == 0:
				_ok(str(gal.def["action"]) == "miner", "on perce d'abord la roche")
			gal._agir(_p.humain.membre_id, true)
		_ok(str(gal.def["action"]) == "explorer" and not gal.def.has("minage"), "la galerie percée, on y entre")
		var d: Dictionary = gal.vers_dict()
		_ok(int(d["usages"]) >= 10, "et elle reste ouverte au retour")
		var sorte: String = gal.def["galerie"]
		_p.passer(gal)
		for i in 240:
			await process_frame
		var gen = _m.gen
		_ok(gen.sous_terre(_p.humain.position), "on est dans la montagne")
		var rang: int = gen.rang_grotte(_p.humain.position)
		_ok(gen.est_mine(rang), "et c'est une mine")
		var tours: int = load("res://scripts/generateur_mine.gd").troncons(sorte)
		for t in tours:
			var front: Node = null
			for o in _m.objets.get_children():
				if "cle" in o and str(o.cle).ends_with(":%d:front" % t) and not o.is_queued_for_deletion():
					front = o
			_ok(front != null, "tronçon %d : le filon est au bout" % (t + 1))
			if front == null:
				break
			_p.humain.position = front.position + Vector2(0, 26)
			for i in 30:
				await process_frame
			_ok(not _m.roche_bloque(_p.humain.position), "on atteint le filon")
			var n := 0
			while is_instance_valid(front) and not front.epuise and n < 400:
				front._agir(_p.humain.membre_id, true)
				n += 1
			for i in 60:
				await process_frame
			_ok(int(gen.grottes[rang]["creuse"]) == mini(t + 2, tours), "vidé en %d coups, la galerie avance" % n)
	await process_frame
	_p.queue_free()


func _trouver(genre: String) -> Node:
	for r in range(0, 40):
		for a in 8 * maxi(1, r):
			var c: Vector2i = _m.morceau_de(_p.humain.position) + Vector2i((Vector2.from_angle(TAU * a / (8.0 * maxi(1, r))) * r).round())
			for o in _m.gen.morceau(c.x, c.y)["objets"]:
				if _def(o["id"]).has(genre):
					_p.humain.position = o["pos"] + Vector2(0, 50)
					_m.suivre(_p.humain.position, true)
					for i in 60:
						await process_frame
					for q in _m.autour(o["pos"], 60.0):
						if q.cle == o["cle"]:
							return q
	return null
