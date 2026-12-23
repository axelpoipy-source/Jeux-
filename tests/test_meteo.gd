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
	# en toundra et en montagne sauf l'été, jamais de neige en savane
	var desert_mouille := false
	var toundra_pluie := false
	var savane_neige := false
	var toundra_neige := false
	var neige_froide_ete := false
	var pluie_froide_ete := {}
	var sommet_pluie := false
	var sommet_neige_ete := false
	for n in 400:
		var t: String = E.temps_periode(n)
		if E.temps_periode(n, "desert") in ["neige", "pluie", "orage"]:
			desert_mouille = true
		var ete: bool = E._saison_a((n + 0.5) * d) == "ete"
		for bf in ["toundra", "montagne"]:
			var tb: String = E.temps_periode(n, bf)
			if ete and tb == "neige":
				neige_froide_ete = true
			elif ete and tb == "pluie":
				pluie_froide_ete[bf] = true
			elif not ete and tb in ["pluie", "orage"]:
				toundra_pluie = true
		var ts: String = E.temps_periode(n, "neiges_eternelles")
		if ts in ["pluie", "orage"]:
			sommet_pluie = true
		if ete and ts == "neige":
			sommet_neige_ete = true
		if E.temps_periode(n, "savane") == "neige":
			savane_neige = true
		if t == "pluie" and E.temps_periode(n, "toundra") == "neige":
			toundra_neige = true
	verifier(not desert_mouille, "jamais de neige ni de pluie au désert")
	verifier(not toundra_pluie, "en toundra et en montagne, hors de l'été, il neige au lieu de pleuvoir")
	verifier(not neige_froide_ete, "l'été, jamais de neige en toundra ni en montagne")
	verifier(pluie_froide_ete.size() == 2, "l'été, il y pleut")
	verifier(sommet_neige_ete and not sommet_pluie, "sur les neiges éternelles, il neige même l'été, jamais de pluie")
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
	# sur la carte : le terrain « neige » des sommets a son propre temps, le reste celui de son biome
	var suit := {}
	for t in D.carte["terrains"]:
		if t.has("climat_de"):
			suit[t["id"]] = t["climat_de"]
			verifier(D.biomes["biomes"].has(t["climat_de"]), "« %s » suit un climat qui existe" % t["id"])
	verifier(suit == {"neige": "neiges_eternelles"}, "seules les neiges éternelles ont un climat à part")
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
