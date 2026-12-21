extends SceneTree
## Feuilles par terre (demande d'Axel, 21/12) : les arbres feuillus ont des tas de leur essence au
## pied, sur la terre ferme, ramassables ; même graine, même monde.
## Usage : godot --headless --path . -s tests/test_feuilles_sol.gd

var _ok := true


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	_ok = _ok and cond


func _process(_delta: float) -> bool:
	var D: Node = root.get_node("Donnees")
	var f: Dictionary = D.carte["feuilles_au_pied"]
	var especes := {}
	for id in D.objets:
		especes[D.objets[id].get("espece", "")] = true
	for e in f["par_espece"]:
		var o: Dictionary = D.objets.get(f["par_espece"][e], {})
		if not especes.has(e) or int(o.get("ressource", {}).get("feuilles", 0)) < 1 \
				or o["sprite"]["variantes"].size() < 5:
			verifier(false, "%s : espèce connue, tas ramassable en 5 dessins au moins" % e)
	for g in [7, 42]:
		var gen = load("res://scripts/generateur_carte.gd").new(g)
		var m0 := Vector2i((gen.depart / gen.case_u / gen.n_morceau).floor())
		var arbres := 0
		var tas := 0
		var mouilles := 0
		var loin := 0
		var cles := {}
		for i in range(-2, 3):
			for j in range(-2, 3):
				var objets: Array = gen.morceau(m0.x + i, m0.y + j)["objets"]
				for o in objets:
					if f["par_espece"].has(D.objets.get(o["id"], {}).get("espece", "")):
						arbres += 1
					if not (":f" in o["cle"]):
						continue
					tas += 1
					cles[o["cle"]] = true
					var c := Vector2i((o["pos"] / gen.case_u).floor())
					if gen.sommet_brut(c.x, c.y)[2] != "":
						mouilles += 1
					var au_pied := false
					for q in objets:
						if f["par_espece"].get(D.objets.get(q["id"], {}).get("espece", ""), "") == o["id"] \
								and q["pos"].distance_to(o["pos"]) < 40.0:
							au_pied = true
					if not au_pied:
						loin += 1
		verifier(tas >= arbres / 4 and tas > 10, "graine %d : %d tas pour %d arbres feuillus" % [g, tas, arbres])
		verifier(mouilles == 0, "graine %d : aucun tas dans l'eau" % g)
		verifier(loin <= tas / 10, "graine %d : chaque tas au pied d'un arbre de son essence (%d écarts)" % [g, loin])
		verifier(cles.size() == tas, "graine %d : une clé par tas" % g)
		var gen2 = load("res://scripts/generateur_carte.gd").new(g)
		verifier(str(gen2.morceau(m0.x, m0.y)["objets"]) == str(gen.morceau(m0.x, m0.y)["objets"]), "graine %d : même monde" % g)
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true
