extends SceneTree
## Un monde plein de vie (Axel, 02/01/2027 : « le monde fait très vide ») : sur un monde neuf, prairies et collines nues
## portent nettement plus de choses et de bêtes qu'avant (data/peuplement/vivant.json), toujours sans un arbre ; une partie
## commencée garde son monde ; le tapis de fleurs et d'herbes (data/vue3d.json « tapis ») pousse dru dans la prairie et
## laisse nus l'eau, les chemins, la place des choses posées ; les oiseaux passent et s'en vont.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_monde_plein.gd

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
	etat.FICHIER_SAUVEGARDE = "user://test_monde_plein.json"
	etat.effacer_sauvegarde()
	var choses := {7: 0, 8: 0}
	var betes := {7: 0, 8: 0}
	var morceaux := {7: 0, 8: 0}
	var arbres := 0
	for version in [7, 8]:
		etat.version_monde = version
		for g in [7, 21]:
			var gen = Gen.new(g)
			for cy in range(-60, 60, 10):
				for cx in range(-60, 60, 10):
					if not gen.milieu_de(gen.sommet_brut(cx * 24 + 12, cy * 24 + 12)) in ["plaine", "collines_nues"]:
						continue
					morceaux[version] += 1
					for o in gen.morceau(cx, cy)["objets"]:
						var def: Dictionary = D.objets.get(o["id"], {})
						choses[version] += 1
						betes[version] += int(def.has("comportement"))
						var c := Vector2i((o["pos"] / gen.case_u).floor())
						if version == 8 and def.get("categorie", "") in ["arbre", "fruitier"] and gen.milieu_de(gen.sommet_brut(c.x, c.y)) in ["plaine", "collines_nues"]:
							arbres += 1
	# par morceau de prairie : les plages en ont pris quelques-uns
	var plein: float = float(choses[8]) / morceaux[8]
	var avant: float = float(choses[7]) / morceaux[7]
	verifier(plein > avant * 1.1 and plein < avant * 1.6, "la prairie est plus remplie, sans étouffer le jeu (%.1f choses par morceau, avant %.1f)" % [plein, avant])
	verifier(betes[8] > betes[7] * 1.1 and betes[8] < betes[7] * 2.2, "plus de bêtes (%d, avant %d)" % [betes[8], betes[7]])
	verifier(arbres == 0, "toujours aucun arbre en plaine")

	# le tapis, dans le vrai jeu en 3D
	etat.version_monde = etat.VERSION_MONDE
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(7)
	p.hud.fermer_panneau()
	etat.creatif = true
	p.humain.position = Vector2(-33 * 24 + 12, 12 * 24 + 12) * 16.0
	p.monde.suivre(p.humain.position, true)
	var n := 0
	while n < 2500 and (n < 90 or not p.vue3d.complet()):
		await process_frame
		n += 1
	verifier(p.vue3d.complet(), "le pays est monté")
	var touffes := 0
	var mal := {}
	for t in p.vue3d._terrains.values():
		if t.tapis == null or not is_instance_valid(t.tapis):
			continue
		var prises := {}
		for o in t.donnees["objets"]:
			var def: Dictionary = D.objets.get(o["id"], {})
			if not def.has("comportement") and not str(def.get("categorie", "")) in D.vue3d["tapis"]["par_dessus"] and not p.monde.retires.has(o["cle"]) and not str(o["id"]).begins_with("_"):
				prises[Vector2i((o["pos"] / 16.0).floor())] = true
		for mi in t.tapis.get_children():
			if not mi.get_meta("loin"):
				continue
			var b: PackedFloat32Array = mi.multimesh.buffer
			for k in range(0, b.size(), 20):
				var q: Vector2 = (Vector2(t.m * t.n) + Vector2(b[k + 3], b[k + 11])) * 16.0
				touffes += 1
				if p.monde.eau_bloque(q):
					mal["dans l'eau"] = mal.get("dans l'eau", 0) + 1
				if prises.has(Vector2i((q / 16.0).floor())):
					mal["sur une chose posée"] = mal.get("sur une chose posée", 0) + 1
	verifier(touffes > 3000 and touffes < 90000, "le tapis est dru (%d touffes)" % touffes)
	verifier(mal.is_empty(), "il laisse nus l'eau et la place des choses %s" % [mal if not mal.is_empty() else ""])
	# défricher enlève aussi le tapis
	var c0 := Vector2i((p.humain.position / 16.0).floor())
	var cases := []
	for j in range(-3, 4):
		for i in range(-3, 4):
			cases.append(c0 + Vector2i(i, j))
			p.monde.nus[c0 + Vector2i(i, j)] = true
	p.vue3d.reherber(Vector2(c0 - Vector2i(3, 3)) * 16.0, 7 * 16.0)
	n = 0
	while n < 900 and (n < 5 or not p.vue3d.complet()):
		await process_frame
		n += 1
	var restes := 0
	for t in p.vue3d._terrains.values():
		for mi in t.tapis.get_children() if is_instance_valid(t.tapis) else []:
			var b: PackedFloat32Array = mi.multimesh.buffer
			for k in range(0, b.size(), 20):
				restes += int(Vector2i((Vector2(t.m * t.n) + Vector2(b[k + 3], b[k + 11])).floor()) in cases)
	verifier(restes == 0, "la terre dégagée reste nue (%d touffes)" % restes)
	# les oiseaux
	var vu := 0
	var trop := 0
	for i in 60 * 50:
		await process_frame
		vu = maxi(vu, p.vue3d.vols._vols.size())
		trop = maxi(trop, p.vue3d.vols.get_child_count())
	verifier(vu >= 1 and vu <= int(D.vue3d["vols"]["au_plus"]) and trop <= 4, "des oiseaux passent, jamais trop (%d à la fois)" % vu)
	etat.effacer_sauvegarde()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
