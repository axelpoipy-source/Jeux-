extends SceneTree
## Vérifie la météo : tirage reproductible par la graine, chaque temps apparaît, pas de neige
## l'été ni de pluie l'hiver, fondu entre deux temps, la pluie refroidit hors des zones chaudes.
## Usage : godot --headless --path . -s tests/test_meteo.gd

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
	E.nouvelle_partie(11)
	E.en_cours = false
	var a := []
	for n in 60:
		a.append(E.temps_periode(n))
	var b := []
	for n in 60:
		b.append(E.temps_periode(n))
	verifier(a == b, "même graine, même météo")
	verifier(a[0] == "clair", "la partie commence par un temps clair")
	var vus := {}
	var neige_ete := false
	var pluie_hiver := false
	var d: float = E._duree_periode_meteo()
	for g in [11, 12, 13, 14]:
		E.graine = g
		for n in 400:
			var id: String = E.temps_periode(n)
			vus[id] = true
			var s: String = E._saison_a((n + 0.5) * d)
			if s == "ete" and id == "neige":
				neige_ete = true
			if s == "hiver" and (id == "pluie" or id == "orage"):
				pluie_hiver = true
	for id in D.meteo["temps"]:
		verifier(vus.has(id), "le temps « %s » arrive" % id)
	verifier(not neige_ete, "jamais de neige l'été")
	verifier(not pluie_hiver, "jamais de pluie l'hiver")
	# fondu : au début d'une période dont le temps change, la force part de 0
	E.graine = 11
	var trouve := false
	for n in range(1, 200):
		if E.temps_periode(n) != E.temps_periode(n - 1):
			E.temps_jeu = n * d + 0.001
			verifier(E.meteo()["force"] < 0.05, "le nouveau temps s'installe en douceur")
			E.temps_jeu = (n + 0.5) * d
			verifier(E.meteo()["force"] > 0.99, "puis s'établit")
			trouve = true
			break
	verifier(trouve, "le temps change au fil des périodes")
	# le temps dépend du biome : jamais de neige ni de pluie au désert, la pluie tombe en neige
	# en toundra et en montagne, jamais de neige en savane
	var desert_mouille := false
	var toundra_pluie := false
	var savane_neige := false
	var toundra_neige := false
	for n in 400:
		var t: String = E.temps_periode(n)
		if E.temps_periode(n, "desert") in ["neige", "pluie", "orage"]:
			desert_mouille = true
		if E.temps_periode(n, "toundra") in ["pluie", "orage"]:
			toundra_pluie = true
		if E.temps_periode(n, "montagne") in ["pluie", "orage"]:
			toundra_pluie = true
		if E.temps_periode(n, "savane") == "neige":
			savane_neige = true
		if t == "pluie" and E.temps_periode(n, "toundra") == "neige":
			toundra_neige = true
	verifier(not desert_mouille, "jamais de neige ni de pluie au désert")
	verifier(not toundra_pluie, "en toundra et en montagne, il neige au lieu de pleuvoir")
	verifier(toundra_neige, "la pluie de la plaine tombe en neige en toundra")
	verifier(not savane_neige, "jamais de neige en savane")
	E.temps_jeu = 0.0
	for n in 400:
		if E.temps_periode(n) == "neige":
			E.temps_jeu = (n + 0.5) * d
			break
	E.biome_ici = "desert"
	verifier(not E.meteo().has("precipitation"), "le joueur au désert ne voit pas tomber la neige")
	E.biome_ici = "plaine"
	verifier(E.meteo().get("id", "") == "neige", "au même moment, il neige en plaine")
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
