extends SceneTree
## La grotte d'où sort le personnage au début d'une partie : posée sur la terre ferme, sa porte dégagée,
## avec les premières ressources à portée de main, quelle que soit la graine.
## Usage : godot --headless --path . -s tests/test_grotte_depart.gd

const GRAINES := [1, 7, 42, 1234, 777777, 20261222, 5550123, 86420, 31415926, 99, 2718, 404,
	1465208249, 1295362199, 923096409, 2100436293]      # premier départ possible sur un bout de terre trop petit
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	await process_frame
	var p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_grotte_depart.json"
	for i in 3:
		await process_frame
	var reg: Dictionary = root.get_node("Donnees").carte["depart"]
	for g in GRAINES:
		await p.nouvelle_partie(g)
		var grotte = p._grotte_depart
		if not is_instance_valid(grotte):
			verifier(false, "graine %d : une grotte" % g)
			continue
		var h: Vector2 = p.humain.position
		var porte: Vector2 = grotte.position + Vector2(0, float(reg["grotte"]["sortie_px"]))
		verifier(h.distance_to(porte) < 1.0, "graine %d : le personnage est devant sa grotte" % g)
		verifier(p.monde.libre(h, 6.0, p.humain), "graine %d : la place est libre" % g)
		verifier(p._sol_ferme(p._emprise_grotte(grotte.position, reg["grotte"])), "graine %d : au sec" % g)
		var directions := 0
		for k in 8:
			var q: Vector2 = h + Vector2.from_angle(TAU * k / 8.0) * 24.0
			if p.monde.libre(q, 6.0, p.humain):
				directions += 1
		verifier(directions >= 3, "graine %d : on part dans %d directions sur 8" % [g, directions])
		var pres := {}
		for o in p.monde._tous():
			if is_instance_valid(o) and "def" in o and not o.is_queued_for_deletion() and o.position.distance_to(h) < 220.0:
				pres[str(o.def.get("id", ""))] = true
		var manque: Array = reg["autour"].map(func(e): return e["objet"]).filter(func(id): return not pres.has(id))
		verifier(manque.size() <= 1, "graine %d : les premières ressources sont là %s" % [g, manque])
		print("         à %d px du départ" % roundi(h.distance_to(p.monde.gen.depart)))
	root.get_node("Etat").effacer_sauvegarde()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(0 if echecs == 0 else 1)
