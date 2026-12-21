extends SceneTree
## Le héros commence adulte, et le reste en reprenant une partie sauvegardée avant le changement
## de durée d'une année (96 s puis 360 s) : sinon il se réveille enfant et ne peut rien faire.
## Usage : godot --headless --path . -s tests/test_ages_sauvegarde.gd

var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	var E = root.get_node("Etat")
	await process_frame
	var p: Dictionary = E._pop()
	for g in [1, 7, 42, 1234]:
		E.nouvelle_partie(g)
		verifier(E.est_adulte(E.membres[0]), "graine %d : le héros commence adulte (%.0f ans)" % [g, E.age(E.membres[0])])
	# ancienne sauvegarde, sans durée enregistrée, comptée à 96 s par an
	E.nouvelle_partie(7)
	E.ajouter_membre(3.0)
	var d: Dictionary = E.vers_dict()
	d.erase("duree_annee_s")
	d["temps_jeu"] = 900.0
	d["membres"][0]["naissance"] = 900.0 - 22.0 * 96.0
	d["membres"][1]["naissance"] = 900.0 - 3.0 * 96.0
	E.depuis_dict(d)
	verifier(E.est_adulte(E.membres[0]) and absf(E.age(E.membres[0]) - 22.0) < 0.01, "ancienne sauvegarde : le héros garde ses 22 ans (%.1f)" % E.age(E.membres[0]))
	verifier(absf(E.age(E.membres[1]) - 3.0) < 0.01, "ancienne sauvegarde : l'enfant garde ses 3 ans (%.1f)" % E.age(E.membres[1]))
	# sauvegarde récente sans durée enregistrée (déjà à 360 s) : rien ne bouge
	d["membres"][0]["naissance"] = 900.0 - 30.0 * float(p["duree_annee_s"])
	E.depuis_dict(d)
	verifier(absf(E.age(E.membres[0]) - 30.0) < 0.01, "sauvegarde récente : âge inchangé (%.1f)" % E.age(E.membres[0]))
	# sauvegarde qui enregistre sa durée
	var d2: Dictionary = E.vers_dict()
	verifier(d2.has("duree_annee_s"), "la sauvegarde enregistre la durée d'une année")
	E.depuis_dict(d2)
	verifier(absf(E.age(E.membres[0]) - 30.0) < 0.01, "aller-retour de sauvegarde : âge inchangé")
	d2["duree_annee_s"] = 120.0
	d2["membres"][0]["naissance"] = 900.0 - 20.0 * 120.0
	E.depuis_dict(d2)
	verifier(absf(E.age(E.membres[0]) - 20.0) < 0.01, "durée enregistrée différente : âge recalé (%.1f)" % E.age(E.membres[0]))
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(echecs)
