extends SceneTree
## Animation du sommeil (demande d'Axel du 23/12) : dans un lit on plie les
## genoux, on bascule sur le flanc et on respire, sans image sautée ; par terre aussi ; dans une hutte on ne se
## voit plus ; au réveil tout redevient comme avant. Chaque tenue de chaque personnage a son dormeur.
## Usage : godot --headless --path . -s tests/test_dormir.gd

var _ok := true


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _initialize() -> void:
	var D: Node = root.get_node("Donnees")
	var E: Node = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_dormir_test.json"
	E.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	for i in 3:
		await process_frame
	p.nouvelle_partie(7)
	for i in 5:
		await process_frame
	var pop: Dictionary = D.population
	for v in pop["variantes"] + [pop["variante_enfant"]]:
		for t in v["tenues"]:
			var f: String = v["tenues"][t]["feuille"]
			verifier(D.sommeil["gens"].has(f), "un dormeur pour %s" % f)
	for id in D.sommeil["lits"]:
		verifier(D.objets.has(id) and D.objets[id]["effet_besoins"].has("sommeil"), "« %s » fait dormir" % id)

	var h: Node2D = p.humain
	h.set_process(false)
	var debout: Vector2 = h.sprite.offset
	var ou: Vector2 = h.position
	var n := 0
	for id in ["lit_feuilles", "couche_peaux", "litiere_herbes", "hutte_herbes", ""]:
		n += 1
		var lit: Node2D = p.monde.placer_objet(id, ou + Vector2(60 * n, 0)) if id != "" else null
		h.position = ou
		h.geste(6.0, Callable(), lit.position if lit else null, "dormir")
		var s: Node2D = h._sommeil
		s.set_process(false)
		verifier(h.dort(), "%s : il dort" % id)
		if id == "hutte_herbes":
			verifier(not h.sprite.visible and h.position == ou, "dans la hutte, on ne le voit plus")
		else:
			var im: Dictionary = D.sommeil["images"]["colonnes"]
			var suite := []
			for k in range(0, 600):
				s._t = k * 0.01
				s._montrer()
				if suite.is_empty() or suite[-1] != h.sprite.frame:
					suite.append(h.sprite.frame)
			var coucher: Array = D.sommeil["images"]["coucher"].map(func(x): return int(im[x]))
			verifier(suite.slice(0, coucher.size()) == coucher, "%s : il se couche sans sauter une image" % id)
			coucher.reverse()
			verifier(suite.slice(-coucher.size()) == coucher, "%s : il se relève de même" % id)
			verifier(suite.has(int(im["inspire"])), "%s : il respire" % id)
			s._t = 3.0
			s._montrer()
			verifier(s._ombres.size() == 2 and s._ombres[0].visible and s._ombres[0].get_index() < h.sprite.get_index(), "%s : son ombre est sous lui, sur le lit" % id)
			verifier(lit == null or h.sprite.flip_h == lit.sprite.flip_h, "%s : la tête du côté de l'oreiller" % id)
			# il se change pendant son sommeil : il dort toujours
			h._tenue = "autre"
			h.mettre_a_jour_apparence()
			s._t = 3.0
			s._montrer()
			verifier(h.sprite.animation == "sommeil", "%s : changer de tenue ne le réveille pas" % id)
		h._geste_restant = 0.0
		h._lever()
		verifier(not h.dort() and h.sprite.visible and h.sprite.offset == debout and h.sprite.rotation == 0.0
			and String(h.sprite.animation).begins_with("idle"), "%s : réveillé, il est debout" % id)

	# en jeu, sans rien figer : réveillé tôt, tard ou par la manette, il réapparaît et le reste (le
	# dormeur qu'on retire le recachait à l'image d'après ; critique du 23/12, hutte)
	h.set_process(true)
	for id in ["hutte_herbes", "lit_feuilles", ""]:
		for cas in ["il ressort en marchant", "il finit sa nuit"]:
			n += 1
			var lit: Node2D = p.monde.placer_objet(id, ou + Vector2(60 * n, 0)) if id != "" else null
			h.position = ou
			h.geste(6.0 if cas == "il ressort en marchant" else 0.3, Callable(), lit.position if lit else null, "dormir")
			for i in 8:
				await process_frame
			if cas == "il ressort en marchant":
				verifier(h.dort(), "%s : il dort en jeu" % id)
				verifier(h.sprite.visible != (id == "hutte_herbes"), "%s : caché seulement dans la hutte" % id)
				h._geste_restant = 0.0
				h._lever()
			else:
				var fin := Time.get_ticks_msec() + 5000
				while h.dort() and Time.get_ticks_msec() < fin:
					await process_frame
			for i in 4:
				await process_frame
			verifier(not h.dort() and h._sommeil == null, "%s, %s : il est réveillé" % [id, cas])
			verifier(h.sprite.visible and h.visible, "%s, %s : on le revoit" % [id, cas])
			verifier(h.sprite.offset == debout and h.sprite.speed_scale > 0.0 and h.sprite.animation != "sommeil", "%s, %s : debout, il bouge" % [id, cas])

	# l'outil tenu disparaît avec lui dans la hutte et revient avec lui ; une partie enregistrée pendant
	# qu'il y dort le rend debout et visible
	E.ajouter({"hache_polie": 1})
	E.equipement["case1"] = "hache_polie"
	E.case_main = "case1"
	n += 1
	var hutte: Node2D = p.monde.placer_objet("hutte_herbes", ou + Vector2(60 * n, 0))
	h.position = ou
	h.geste(6.0, Callable(), hutte.position, "dormir")
	for i in 8:
		await process_frame
	verifier(not h.sprite.visible and (h._outil_main == null or not h._outil_main.visible), "dans la hutte, pas d'outil qui flotte")
	var c: Dictionary = JSON.parse_string(JSON.stringify(p._instantane()))
	h._geste_restant = 0.0
	h._lever()
	for i in 4:
		await process_frame
	verifier(h.sprite.visible and h._outil_main != null and h._outil_main.visible, "sorti, on le revoit avec son outil")
	await p.charger(c)
	for i in 8:
		await process_frame
	h = p.humain
	verifier(not h.dort() and h.visible and h.sprite.visible and h.sprite.offset == debout, "partie rechargée : il est debout et visible")
	E.effacer_sauvegarde()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
