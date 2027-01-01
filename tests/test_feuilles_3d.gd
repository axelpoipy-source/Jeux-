extends SceneTree
## Dans la version 3D, plus aucun tas de feuilles : les feuilles se cueillent dans les buissons, avec les baies (Axel, 1/1).
var _ko := 0


func _verifier(ok: bool, quoi: String) -> void:
	print("  ", "ok   " if ok else "ÉCHEC", " ", quoi)
	_ko += 0 if ok else 1


func _initialize() -> void:
	var etat = root.get_node("Etat")
	var donnees = root.get_node("Donnees")
	etat.FICHIER_SAUVEGARDE = "user://test_feuilles_3d.json"
	etat.effacer_sauvegarde()
	await process_frame
	_verifier(not donnees.objets["framboisier_1"]["ressource"].has("feuilles"), "le jeu à plat garde ses baies seules")
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	for i in 3:
		await process_frame
	var r: Dictionary = donnees.objets["framboisier_1"]["ressource"]
	_verifier(int(r.get("feuilles", 0)) > 0 and int(r.get("framboise", 0)) > 0, "un framboisier donne ses framboises et des feuilles")
	var menent := true
	for s in load("res://scripts/pistes.gd").sources("feuilles"):
		menent = menent and not donnees.sans_tas(str(s["objet"]))
	_verifier(menent, "les pistes ne mènent plus à un tas")
	var graines := [1, 7, 42, 1234]
	for g in graines:
		await p.nouvelle_partie(g)
		var h: Vector2 = p.humain.position
		var tas := 0
		var pres := 0
		var loin := 0
		for o in p.monde.autour(h, 600.0):
			tas += 1 if donnees.sans_tas(o.def["id"]) else 0
			var n := int(o.def.get("ressource", {}).get("feuilles", 0))
			if n > 0:
				loin += n
				pres += n if o.position.distance_to(h) < 180.0 else 0
		_verifier(tas == 0, "graine %d : aucun tas de feuilles" % g)
		_verifier(pres >= 8, "graine %d : des feuilles près du départ (%d, puis %d plus loin)" % [g, pres, loin])
	etat.effacer_sauvegarde()
	quit(1 if _ko else 0)
