extends SceneTree
## Début d'une nouvelle partie : écran de création du personnage, chargement, puis partie avec le
## personnage choisi, gardé par la sauvegarde.
## Usage : godot --headless --path . -s tests/test_creation.gd

var echecs := 0
var A: GDScript            # scripts/apparence.gd, chargé une fois les autoloads prêts


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	var E = root.get_node("Etat")
	var D = root.get_node("Donnees")
	await process_frame
	A = load("res://scripts/apparence.gd")
	# le personnage composé s'enregistre dans les réglages du joueur : on les lui rend à la fin
	var avant: String = FileAccess.get_file_as_string(E.FICHIER_REGLAGES) if FileAccess.file_exists(E.FICHIER_REGLAGES) else ""
	E._lire_reglages()
	E.personnage = {}
	_verifier_donnees(D)

	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_creation.json"
	var p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_creation.json"
	E.effacer_sauvegarde()
	for i in 5:
		await process_frame
	verifier(p.creation == null and p.monde != null, "une scène posée par un test commence aussitôt")
	p.accueil = true

	# renoncer : la partie d'avant est intacte
	var graine: int = E.graine
	var monde = p.monde
	p.nouvelle_tentative(false)
	await process_frame
	verifier(p.creation != null and paused and not p.hud.visible, "nouvelle partie : l'écran de création s'ouvre, le jeu attend")
	verifier(p.creation._croix != null, "une croix ramène à la partie en cours")
	p.creation.annule.emit()
	await process_frame
	verifier(p.creation == null and not paused and p.hud.visible and p.monde == monde and E.graine == graine, "renoncer rend la partie telle quelle")

	# renoncer après une défaite ramène à la fenêtre de défaite
	var rouvert := [false]
	p.nouvelle_tentative(false, func(): rouvert[0] = true)
	await process_frame
	p.creation.annule.emit()
	verifier(rouvert[0], "renoncer après une défaite rouvre ses choix")
	await process_frame

	# composer, puis lancer
	p.nouvelle_tentative(true)
	await process_frame
	var c = p.creation
	c._choisir_silhouette("femme")
	verifier(c.personne["cheveux"] == "brun", "la silhouette apporte ses teintes tant qu'on n'y a pas touché")
	for paire in [["cheveux", "blond"], ["peau", "ebene"], ["vetement", "ocre_rouge"]]:
		c._pastilles[paire[0]][paire[1]].pressed.emit()
	c._choisir_silhouette("homme")
	verifier(c.personne["cheveux"] == "blond" and c.personne["peau"] == "ebene", "les teintes choisies survivent au changement de silhouette")
	c._choisir_silhouette("femme")
	c._nom.text = "Lune"
	c._nom.text_changed.emit("Lune")
	c.commencer()
	var r = c._recit
	verifier(r != null and r._acte == 0 and not r._passer.visible, "le chargement raconte le but, sans pouvoir le passer avant que le monde soit prêt")
	r.passer()
	verifier(r.part < 1.0, "tant que le monde se construit, le récit continue")
	var t0 := Time.get_ticks_msec()
	while not r._passer.visible and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	verifier(r._passer.visible, "le monde prêt, une flèche permet de passer le récit")
	# le récit d'un bout à l'autre : chaque acte vient à son tour, et finit sur la tribu entière au camp
	var actes := []
	for k in 100:
		r.part = k / 100.0
		r._montrer()
		if not actes.has(r._acte):
			actes.append(r._acte)
	verifier(actes == range(D.apparence["chargement"]["actes"].size()), "les actes se suivent %s" % [actes])
	verifier(r._feu.visible and r._camp.all(func(b): return b["sprite"].region_rect.size.y == b["sprite"].texture.get_height()), "le camp est monté à la fin")
	verifier(r._gens.all(func(g): return g["sprite"].modulate.a == 1.0 and absf(g["sprite"].position.x - r.size.x / 2) < 150), "la tribu entière est autour du feu")
	r._passer.pressed.emit()
	t0 = Time.get_ticks_msec()
	while p.creation != null and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	verifier(p.creation == null and not paused and p.hud.visible, "le chargement se termine et la partie commence")
	verifier(E.graine == graine, "rejouer le même monde garde sa graine")
	var m: Dictionary = E.membres[0]
	verifier(m["nom"] == "Lune" and int(m["variante"]) == 2 and m["apparence"] == {"peau": "ebene", "cheveux": "blond", "vetement": "ocre_rouge"}, "le fondateur est le personnage choisi")
	verifier(p.humain.sprite.material is ShaderMaterial, "il porte ses teintes sur la carte")
	for i in 3:
		await process_frame
	verifier(p.humain.sprite.material.shader == A.SHADER, "l'eau ne lui retire pas ses teintes")
	var sauve: Dictionary = E.lire_sauvegarde()
	verifier(not sauve.is_empty() and sauve["etat"]["membres"][0]["apparence"]["peau"] == "ebene", "la sauvegarde garde l'apparence")
	await p.charger()
	verifier(p.humain.sprite.material is ShaderMaterial and E.membres[0]["nom"] == "Lune", "la partie reprise aussi")
	verifier(E.dernier_personnage().get("nom", "") == "Lune", "le personnage est reproposé à la partie suivante")

	E.effacer_sauvegarde()
	if avant == "":
		DirAccess.remove_absolute(E.FICHIER_REGLAGES)
	else:
		FileAccess.open(E.FICHIER_REGLAGES, FileAccess.WRITE).store_string(avant)
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(0 if echecs == 0 else 1)


func _verifier_donnees(D: Node) -> void:
	var a: Dictionary = D.apparence
	var ch: Dictionary = a["chargement"]
	verifier(float(ch["duree_min_s"]) >= 12.0 and float(ch["duree_min_s"]) <= 18.0, "le chargement dure environ 15 s")
	var teintes := {}
	for f in ["prehistoire", "prehistoire_pixellab"]:
		for c in JSON.parse_string(FileAccess.get_file_as_string("res://data/palettes/%s.json" % f))["couleurs"].values():
			teintes[c.to_lower()] = true
	var hors := []
	for r in a["rangees"]:
		for c in r["choix"]:
			if c["teintes"].size() != a["sources"][r["trait"]].size():
				hors.append("%s : %d teintes" % [c["id"], c["teintes"].size()])
			for t in c["teintes"]:
				if not teintes.has(t):
					hors.append("%s : %s" % [c["id"], t])
	verifier(hors.is_empty(), "teintes de la palette, une par palier %s" % [hors])
	var cles := {}
	for c in JSON.parse_string(FileAccess.get_file_as_string("res://data/palettes/apparence.json"))["couleurs"].values():
		cles[c] = true
	var remplacees := {}
	var plus := 0
	for s in a["silhouettes"]:
		var v := int(s["variante"])
		verifier(v < D.population["variantes"].size(), "silhouette %s : variante %d" % [s["id"], v])
		verifier(A.materiau(v, s["defaut"]) == null, "%s d'origine garde les couleurs de son dessin" % s["id"])
		for x in a["rangees"][0]["choix"]:
			for y in a["rangees"][1]["choix"]:
				for z in a["rangees"][2]["choix"]:
					var c: Array = A.couleurs(v, {"peau": x["id"], "cheveux": y["id"], "vetement": z["id"]})
					plus = maxi(plus, c[0].size())
					for q in c[0]:
						remplacees[Color(q.x, q.y, q.z).to_html(false)] = true
	verifier(plus <= 72, "au plus %d couleurs remplacées (72 dans le shader)" % plus)
	var oubliees := cles.keys().filter(func(k): return not remplacees.has(k))
	verifier(oubliees.is_empty(), "chaque teinte de cheveu a son palier %s" % [oubliees])
