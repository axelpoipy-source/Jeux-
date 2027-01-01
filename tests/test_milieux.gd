extends SceneTree
## Des forêts avec seulement ce qui vit en forêt, des plaines sans un arbre (Axel, 01/01/2027) : sur plusieurs
## mondes, rien de banni (generation.json « milieux ») dans une prairie, une forêt ou une colline ; la forêt reste
## bien boisée ; le départ a du bois tout près ; une partie commencée avant garde son monde.
## Usage : godot --headless --path . -s tests/test_milieux.gd

const GRAINES := [3, 7, 21]
var _ok := true


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _initialize() -> void:
	await process_frame
	var etat := root.get_node("Etat")
	var D := root.get_node("Donnees")
	var Gen: GDScript = load("res://scripts/generateur_carte.gd")
	var nb := {}              # milieu -> sommets vus
	var arbres := {}
	var hors := {}
	var coincees := 0         # bêtes nées dans une pierre ou un tronc
	var betes := 0
	for g in GRAINES:
		var gen = Gen.new(g)
		for cy in range(-60, 60, 11):
			for cx in range(-60, 60, 11):
				if not gen.sommet_brut(cx * 24 + 12, cy * 24 + 12)[1] in ["plaine", "foret", "collines"]:
					continue
				var m: Dictionary = gen.morceau(cx, cy)
				for j in 24:
					for i in 24:
						var mi: String = gen.milieu_de(gen.sommet_brut(cx * 24 + i, cy * 24 + j))
						nb[mi] = nb.get(mi, 0) + 1
				var durs: Array = m["objets"].filter(func(o): return gen._plan_de(o["id"]) in [Gen.PIERRE, Gen.TRONC]).map(func(o): return gen.base_au_sol(o["id"], o["pos"]))
				for o in m["objets"]:
					if D.objets.get(o["id"], {}).has("comportement") and not o.has("taniere"):
						betes += 1
						coincees += int(durs.any(func(r): return r.has_point(o["pos"])))
					var c := Vector2i((o["pos"] / gen.case_u).floor())
					var mi: String = gen.milieu_de(gen.sommet_brut(c.x, c.y))
					var def: Dictionary = D.objets.get(o["id"], {})
					if def.get("categorie", "") in ["arbre", "fruitier"]:
						arbres[mi] = arbres.get(mi, 0) + 1
					# (les feuilles tombées d'un arbre de la lisière peuvent rouler un peu dans l'herbe)
					if Gen.banni(mi, def) and not str(o["id"]).begins_with("feuilles_"):
						var cle := "%s en %s" % [o["id"], mi]
						hors[cle] = hors.get(cle, 0) + 1
	print("sommets vus : ", nb, " ; arbres : ", arbres)
	for mi in ["plaine", "collines_nues"]:
		verifier(nb.get(mi, 0) > 2000 and arbres.get(mi, 0) == 0, "aucun arbre : %s" % mi)
	for mi in ["foret", "collines_boisees"]:
		verifier(arbres.get(mi, 0) * 576.0 / maxf(1.0, nb.get(mi, 0)) > 18.0, "bien boisé : %s" % mi)
	verifier(hors.is_empty(), "chaque chose dans son milieu %s" % [hors if not hors.is_empty() else ""])
	verifier(betes > 50 and coincees == 0, "aucune bête ne naît dans une pierre (%d sur %d)" % [coincees, betes])
	# une partie d'avant garde ses arbres en plaine
	etat.version_monde = 5
	var vieux := 0
	var gen5 = Gen.new(7)
	for cx in range(-60, 60, 11):
		for o in gen5.morceau(cx, 0)["objets"]:
			var c := Vector2i((o["pos"] / 16.0).floor())
			if D.objets.get(o["id"], {}).get("categorie", "") == "arbre" and gen5.sommet_brut(c.x, c.y)[1] in ["plaine", "collines"]:
				vieux += 1
	verifier(vieux > 0, "un monde commencé avant garde les siens (%d)" % vieux)
	etat.version_monde = etat.VERSION_MONDE
	# le départ : du bois sans marcher longtemps
	etat.FICHIER_SAUVEGARDE = "user://test_milieux.json"
	etat.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	for i in 3:
		await process_frame
	for g in GRAINES:
		await p.nouvelle_partie(g)
		var ici: Vector2 = p.humain.position
		var pres := INF
		for o in p.monde.autour(ici, 700.0):
			if o.def.get("categorie", "") == "arbre":
				pres = minf(pres, o.position.distance_to(ici))
		verifier(pres < 260.0, "monde %d : départ en %s, premier arbre à %d m" % [g, p.monde.biome_a(ici), roundi(pres / 16.0)])
	etat.effacer_sauvegarde()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
