extends SceneTree
## Vérifie le carnet d'astuces : rien n'est dit avant d'avoir essayé ; une tentative ratée
## d'abattre un arbre débloque l'astuce de l'outil tranchant, et seulement elle.
## Usage : godot --headless --path . -s tests/test_astuces.gd

var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	var E: Node = root.get_node("Etat")
	var D: Node = root.get_node("Donnees")
	await process_frame
	E.oublier_astuces()
	var rubriques := {}
	for r in D.astuces["rubriques"]:
		rubriques[r["id"]] = true
	var ok_rub := true
	for a in D.astuces["astuces"]:
		ok_rub = ok_rub and rubriques.has(a["rubrique"]) and not a.get("declencheurs", []).is_empty()
	verifier(ok_rub, "chaque astuce a une rubrique connue et un déclencheur")
	verifier(E.astuces_vues.is_empty(), "au départ, aucune astuce n'est connue")
	var vues := []
	E.astuce_debloquee.connect(func(id): vues.append(id))
	E.essayer("echec:abattre")
	verifier(vues == ["abattre_echec"], "essayer d'abattre sans outil débloque l'astuce de l'outil tranchant")
	E.essayer("echec:abattre")
	verifier(vues.size() == 1, "une astuce ne se débloque qu'une fois")
	E.signaler("bois_ramasse")
	verifier("branches" in vues, "ramasser une branche débloque l'astuce des branches")
	E._astuces_lues = false
	E.astuces_vues.clear()
	E._lire_astuces()
	verifier(E.astuces_vues.has("abattre_echec") and E.astuces_vues.has("branches"), "les astuces découvertes sont gardées")
	E.oublier_astuces()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d échec(s)" % echecs)
	quit(echecs)
