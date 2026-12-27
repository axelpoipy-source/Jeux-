extends SceneTree
## Rien ne se bâtit dans l'eau (Axel, 24/12), ni au camp, ni en mode créatif, ni dans la cité : le long
## de vraies rives, tout ce que le jeu accepte est sondé au plus fin.
## Usage : godot --headless --path . -s tests/test_hors_de_l_eau.gd

var p: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_hors_de_l_eau.json"
	root.get_node("Etat").effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_jouer()


## Des points de rive de toutes les eaux (lac, mer, rivière, fleuve), autour du départ.
func _rives(combien: int) -> Dictionary:
	var res := {}
	var ici: Vector2 = p.humain.position
	for d in range(48, 6000, 48):
		for a in maxi(8, d / 40):
			var q := (ici + Vector2.from_angle(TAU * a / maxi(8, d / 40)) * d).round()
			var e: int = p.monde.eau_a(q)
			if e == 0 or res.get(e, []).size() >= combien:
				continue
			for dir in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
				if p.monde.eau_a(q + dir * 16.0) == 0:
					if not res.has(e):
						res[e] = []
					res[e].append(q)
					break
		if range(1, 5).all(func(e): return res.get(e, []).size() >= combien):
			break
	return res


var _sondes := {}      # les bâtiments se posent aux mêmes endroits : chaque point ne se sonde qu'une fois


## Sondé tous les deux pas, bien plus fin que la règle : la part de ce rectangle dans l'eau.
func _part_mouillee(r: Rect2) -> float:
	var n := 0
	var eau := 0
	var y := ceilf(r.position.y / 2.0) * 2.0      # jamais un point hors du rectangle
	while y <= r.end.y:
		var x := ceilf(r.position.x / 2.0) * 2.0
		while x <= r.end.x:
			n += 1
			var q := Vector2(x, y)
			if not _sondes.has(q):
				_sondes[q] = p.monde.eau_a(q) != 0
			eau += 1 if _sondes[q] else 0
			x += 2.0
		y += 2.0
	return float(eau) / maxf(1.0, n)


func _jouer() -> void:
	for i in 5:
		await process_frame
	paused = true
	var rives := _rives(5)
	print("rives : ", rives.keys())
	verifier(rives.has(3) and (rives.has(1) or rives.has(2)), "il y a une rivière et une eau calme à sonder")
	var recettes: Array = Donnees_().recettes.filter(func(r): return r.get("camp", false) and r.has("place_objet") and not r.has("remplace") \
			and not Donnees_().objets[r["place_objet"]].get("traverse", false))      # le pont, lui, enjambe l'eau
	var acceptes := 0
	var mouilles := {}
	var creatifs := {}
	var refuses := 0
	var creatif = load("res://scripts/creatif.gd")       # chargé ici : il se sert des autoloads
	var poses_creatif := 0
	for r in recettes:
		var libre_devant: bool = r.get("pres_d_eau", false)
		for e in rives:
			for q in rives[e]:
				for dy in range(-40, 72, 16):
					for dx in range(-48, 64, 32):
						var ou: Vector2 = q + Vector2(dx, dy)
						var sol: Rect2 = p.camp._assise(p.camp.rect_de(r["place_objet"], ou)).grow_individual(-2, 0, -2, 0)
						if libre_devant:
							sol.size.y -= 5.0
						var part := _part_mouillee(sol)
						if posmod(dx + dy, 64) == 8 and creatif.place_valide(p, {"place_objet": r["place_objet"]}, ou)["ok"]:
							poses_creatif += 1
							if part > 0.03:      # un seul point de sonde sur un petit foyer en fait 0,026
								creatifs[r["id"]] = part
						if p.camp.dans_l_eau(r, ou):
							refuses += 1
							continue
						acceptes += 1
						if part > 0.03:      # un seul point de sonde sur un petit foyer en fait 0,026
							mouilles[r["id"]] = maxf(part, mouilles.get(r["id"], 0.0))
	print("%d places acceptées, %d refusées" % [acceptes, refuses])
	verifier(acceptes > 500 and refuses > 500, "on bâtit au bord de l'eau, pas dedans")
	verifier(mouilles.is_empty(), "aucun bâtiment du camp n'a un bout dans l'eau %s" % str(mouilles))
	verifier(poses_creatif > 50 and creatifs.is_empty(), "ni en mode créatif %s" % str(creatifs))
	_au_camp(rives)
	_cite(rives)
	_a_terre(rives)
	print("ÉCHECS : %d" % echecs)
	quit(1 if echecs > 0 else 0)


func Donnees_() -> Node:
	return root.get_node("Donnees")


## Le vrai refus, avec sa phrase : le feu au bord de l'eau, une hutte posée à cheval sur la rive.
func _au_camp(rives: Dictionary) -> void:
	var r: Dictionary = p.camp.recette("batir_hutte_herbes")
	var haut: float = p.camp.rect_de(r["place_objet"], Vector2.ZERO).size.y
	var vus := 0
	var bons := 0
	for e in rives:
		for q in rives[e]:
			# l'eau est juste derrière la façade : le devant est au sec, l'arrière non
			for dy in [haut * 0.25, haut * 0.35, haut * 0.45]:
				var ou: Vector2 = q + Vector2(0, dy)
				if p.monde.eau_a(ou) != 0 or p.monde.eau_a(ou - Vector2(0, 8)) != 0:
					continue
				vus += 1
				p.humain.position = ou + Vector2(0, 60)
				var v: Dictionary = p.camp.place_valide(r, ou)
				bons += 1 if not v["ok"] else 0
	verifier(vus > 0 and bons == vus, "une hutte dont l'arrière tombe dans l'eau est refusée (%d sur %d)" % [bons, vus])


func _cite(rives: Dictionary) -> void:
	var cite: Node = p.monde.cite
	var fautes := 0
	var vus := 0
	for e in rives:
		for q in rives[e]:
			for dx in range(-60, 70, 20):
				for dy in range(-60, 100, 20):
					var z := Rect2(q + Vector2(dx, dy), Vector2(72, 66))
					if cite._parcelle_libre(z, []):
						vus += 1
						fautes += 1 if _part_mouillee(z) > 0.02 else 0
	verifier(vus > 0 and fautes == 0, "aucun terrain de la cité n'a un coin dans l'eau (%d sur %d)" % [fautes, vus])


## Feu, lit de feuilles… : posés à côté du personnage, jamais dans l'eau, même s'il a les pieds dedans.
func _a_terre(rives: Dictionary) -> void:
	for id in ["allumer_feu", "allumer_feu_tribu", "etendre_lit_feuilles", "etendre_litiere"]:
		var r: Dictionary = Donnees_().recettes.filter(func(x): return x["id"] == id)[0]
		var fautes := 0
		var vus := 0
		for q in rives.get(3, []):
			p.humain.position = q
			var ou: Vector2 = p._point_de_pose(r)
			if ou != Vector2.INF:
				vus += 1
				fautes += 1 if p.camp.dans_l_eau(r, ou) else 0
		verifier(vus > 0 and fautes == 0, "%s : au sec, depuis %d gués" % [id, vus])
