extends SceneTree
## Vérifie les saisons : succession printemps, été, automne, hiver ; froid ajouté en hiver ;
## fruits seulement aux saisons de récolte.
## Usage : godot --headless --path . -s tests/test_saisons.gd

var E: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	var D = root.get_node("Donnees")
	await process_frame
	E.nouvelle_partie(7)
	E.en_cours = false
	var jour := float(E._tribu()["duree_jour_s"])
	var duree := jour * float(D.saisons["duree_jours"])
	var ids := []
	for k in 4:
		E.temps_jeu = duree * k + 1.0
		ids.append(E.saison()["id"])
	verifier(ids == ["ete", "automne", "hiver", "printemps"], "la partie commence en été, puis les saisons se suivent : %s" % [ids])
	E.temps_jeu = duree * 4 + 1.0
	verifier(E.saison()["id"] == "ete", "l'année recommence")
	E.temps_jeu = duree * 2 + 1.0
	verifier(int(E.saison()["climat"].get("froid", 0)) > 0, "l'hiver apporte le froid")
	# le cadran : l'aiguille fait un tour par an et désigne toujours la saison en cours
	var liste: Array = D.saisons["saisons"]
	var juste := true
	var avance := true
	var avant := -1.0
	for k in 48:
		E.temps_jeu = jour * (float(k) + 0.5)
		juste = juste and liste[int(E.avancement_annee() * liste.size())]["id"] == E.saison()["id"]
		var pas: float = fposmod(E.avancement_annee() - avant, 1.0)
		avance = avance and (k == 0 or absf(pas - 1.0 / 48.0) < 0.0001)
		avant = E.avancement_annee()
	verifier(juste, "l'aiguille du cadran désigne la saison en cours, les 48 jours de l'année")
	verifier(avance, "l'aiguille avance du même pas chaque jour")
	E.temps_jeu = jour * 0.5
	verifier(E.saison_suivante()["id"] == "automne" and E.saison_suivante()["dans_jours"] == 12, "au premier jour d'été, l'automne vient dans 12 jours")
	E.temps_jeu = jour * 11.5
	verifier(E.saison_suivante()["dans_jours"] == 1, "au dernier jour d'été, l'automne est pour demain")
	E.temps_jeu = duree * 2 + 1.0
	var pommier: Dictionary = {}
	for id in D.objets:
		if D.objets[id].get("espece", "") == "pommier":
			pommier = D.objets[id]
	verifier(not pommier.is_empty() and not ("hiver" in pommier["saisons_recolte"]), "pas de pommes en hiver")
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
