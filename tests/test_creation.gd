extends SceneTree
## Début d'une nouvelle partie : cinématique, « Démarrer », création du personnage, puis partie avec
## le personnage choisi, gardé par la sauvegarde.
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

	# renoncer : la partie d'avant reprend où elle en était
	var graine: int = E.graine
	var ou: Vector2 = p.humain.position
	E.inventaire["silex"] = 3
	E.membres[0]["nom"] = "Ancien"
	p.hud._ouvrir("nouvelle")
	p.hud._panneau.find_child("Recommencer", true, false).pressed.emit()
	await process_frame
	verifier(p.creation != null and paused and not p.hud.visible, "nouvelle partie : l'écran s'ouvre, le jeu attend")
	var r = p.creation._recit
	verifier(r != null and r.temps < 1.0 and r._passer.visible and p.creation._panneau == null, "la cinématique commence tout de suite, on peut la passer")
	await _demarrer(p)
	verifier(p.creation._panneau != null and p.creation._croix != null, "« Démarrer » mène au personnage à composer, une croix ramène à la partie en cours")
	p.sauvegarder()
	verifier(E.lire_sauvegarde()["etat"]["membres"][0]["nom"] == "Ancien", "la partie d'avant reste sauvegardée tant que la nouvelle n'a pas commencé")
	p.creation._croix.pressed.emit()
	await _attendre_fin(p)
	verifier(p.creation == null and not paused and p.hud.visible and E.graine == graine, "renoncer rend la main")
	verifier(int(E.inventaire.get("silex", 0)) == 3 and E.membres[0]["nom"] == "Ancien" and p.humain.position.distance_to(ou) < 2.0, "la partie d'avant reprend telle quelle")

	# après une défaite, plus rien derrière : pas de croix
	E.vivant = false
	p.nouvelle_tentative(true)
	await process_frame
	await _demarrer(p)
	var c = p.creation
	verifier(c._croix == null, "après une défaite, pas de partie où revenir")

	# le décor de la cinématique couvre tout l'écran, et le personnage s'y tient sur le chemin
	await process_frame
	var cadre: Rect2 = c._cadre_decor()
	verifier(cadre.grow(0.5).encloses(Rect2(Vector2.ZERO, c._decor.size)), "le décor peint couvre l'écran (%s)" % cadre)
	var decor: Dictionary = c._reg["decor"]
	var pied: Vector2 = cadre.position + Vector2(decor["pieds"][0], decor["pieds"][1]) * cadre.size / (c._peint.get_size() * 2.0)
	verifier(pied.distance_to(c._scene.position) < 12.0, "le personnage est debout sur le chemin du décor (%s)" % (pied - c._scene.position))

	# composer, puis lancer
	c._choisir_silhouette("femme")
	verifier(c.personne["cheveux"] == "brun", "la silhouette apporte ses teintes tant qu'on n'y a pas touché")
	for paire in [["cheveux", "blond"], ["peau", "ebene"], ["vetement", "ocre_rouge"]]:
		c._pastilles[paire[0]][paire[1]].pressed.emit()
	c._choisir_silhouette("homme")
	verifier(c.personne["cheveux"] == "blond" and c.personne["peau"] == "ebene", "les teintes choisies survivent au changement de silhouette")
	c._choisir_silhouette("femme")
	c._nom.text = "Lune"
	c._nom.text_changed.emit("Lune")
	var monde = p.monde
	c.commencer()
	verifier(p.creation == null and not paused and p.monde == monde, "« Commencer » lance aussitôt la partie, sans autre chargement")
	verifier(is_instance_valid(p._grotte_depart) and p.humain.position.distance_to(p._grotte_depart.position) < 6.0, "le personnage est à l'entrée de sa grotte")
	var t0 := Time.get_ticks_msec()
	while not p.humain.is_physics_processing() and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	verifier(p.humain.position.y > p._grotte_depart.position.y + 20.0 and monde.libre(p.humain.position, 6.0, p.humain), "il en sort au jour, la place est libre")
	verifier(p.hud.visible and not E.guide.is_empty(), "l'interface et le guide paraissent ensuite")
	await process_frame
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


## Passe la cinématique, attend le monde et touche « Démarrer ».
func _demarrer(p: Node) -> void:
	var r = p.creation._recit
	r.passer()
	verifier(r.part < 1.0 and not r._passer.visible, "passer mène au titre")
	var t0 := Time.get_ticks_msec()
	while not r._demarrer.visible and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	verifier(r._demarrer.visible, "le monde prêt, « Démarrer » paraît")
	r._demarrer.pressed.emit()
	await process_frame


func _attendre_fin(p: Node) -> void:
	var t0 := Time.get_ticks_msec()
	while p.creation != null and Time.get_ticks_msec() - t0 < 60000:
		await process_frame


func _verifier_donnees(D: Node) -> void:
	var a: Dictionary = D.apparence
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
