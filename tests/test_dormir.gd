extends SceneTree
## Animation du sommeil (demande d'Axel du 23/12) : dans un lit on s'accroupit, on se
## blottit, on tire la couverture, on ferme les yeux et on respire ; par terre on se blottit ; dans une hutte on ne se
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
			verifier(h.sprite.animation.begins_with("action"), "%s : il plie d'abord les genoux" % id)
			var vues := {}
			var couvert := {}
			for k in range(0, 52):
				s._t = k * 0.1
				s._montrer()
				if h.sprite.animation == "sommeil":
					vues[h.sprite.frame] = true
				if s._couverture and s._couverture.visible:
					couvert[int(s._couverture.region_rect.position.x)] = true
			verifier(h.sprite.flip_h == (lit != null and lit.sprite.flip_h) or h.sprite.animation != "sommeil", "%s : la tête du côté de l'oreiller" % id)
			verifier(vues.size() == 3, "%s : les yeux ouverts, puis fermés, et il respire" % id)
			if D.sommeil["lits"].get(id, {}).has("couverture"):
				verifier(couvert.size() == 4, "%s : la couverture se tire et respire (%d images)" % [id, couvert.size()])
			else:
				verifier(couvert.is_empty(), "%s : blotti sans couverture" % id)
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
	E.effacer_sauvegarde()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
