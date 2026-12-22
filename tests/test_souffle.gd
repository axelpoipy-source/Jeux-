extends SceneTree
## Un morceau du monde calculé d'une traite et le même partagé entre des images sont identiques.
## Usage : godot --headless --path . -s tests/test_souffle.gd

var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	await process_frame
	for g in [7, 1234, 77]:
		var a = load("res://scripts/generateur_carte.gd").new(g)
		var b = load("res://scripts/generateur_carte.gd").new(g)
		var pareils := true
		var images := Engine.get_process_frames()
		for k in 9:
			var x := k % 3 - 1
			var y := k / 3 - 1
			var d: Dictionary = a.morceau(x, y)
			Souffle.commencer(1.0)
			var e: Dictionary = await b.morceau_etale(x, y)
			Souffle.finir()
			pareils = pareils and str(d) == str(e)
		verifier(pareils, "graine %d : même monde" % g)
		verifier(Engine.get_process_frames() - images > 9, "graine %d : le travail laisse passer des images (%d)" % [g, Engine.get_process_frames() - images])
	Souffle.commencer(0.0)
	var c = load("res://scripts/generateur_carte.gd").new(7)
	verifier(c.morceau(0, 0) is Dictionary and Souffle.actif, "un appel ordinaire n'attend jamais, même pendant un travail partagé")
	Souffle.finir()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(0 if echecs == 0 else 1)
