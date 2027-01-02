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
	# en pleine partie : des calculs par petites parts, coupés par des appels ordinaires ou abandonnés
	var d1 = load("res://scripts/generateur_carte.gd").new(77)
	var d2 = load("res://scripts/generateur_carte.gd").new(77)
	var memes := true
	var parts := 0
	for k in 6:
		var oublie := Souffle.Travail.new(d2.morceau_etale.bind(9 + k, 3))
		for i in 12:
			oublie.avancer(0.2)
		oublie.abandonner()
		var t := Souffle.Travail.new(d2.morceau_etale.bind(k, 4))
		while not t.avancer(0.5):
			parts += 1
			if parts % 5 == 0:
				d2.morceau(k, 5)
			memes = memes and not Souffle.actif
		memes = memes and str(t.resultat) == str(d1.morceau(k, 4))
	verifier(memes, "calculé par petites parts, coupé ou abandonné : même monde, et rien ne reste en cours")
	verifier(parts > 20, "le calcul se partage bien (%d parts)" % parts)
	# un morceau de carte libéré pendant qu'on le bâtit (on est parti en courant) : le travail finit, il ne bloque pas les suivants
	var gd := GDScript.new()
	gd.source_code = "extends Node\nfunc batir() -> void:\n\tfor i in 50:\n\t\tawait Souffle.pause()\n"
	gd.reload()
	var chantier := Node.new()
	chantier.set_script(gd)
	var perdu := Souffle.Travail.new(chantier.batir)
	perdu.avancer(1.0)
	chantier.free()
	var essais := 0
	while essais < 20 and not perdu.avancer(1.0):
		essais += 1
	verifier(essais < 20, "ce qu'on abandonne en route ne bloque pas la suite")
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(0 if echecs == 0 else 1)
