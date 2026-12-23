extends SceneTree
## Le sol sous la peau de l'atelier est celui du biome où se tient le personnage (demande d'Axel du 23/12) :
## chaque terrain de la carte a le sien, l'hiver met la neige, une grotte sa roche ; aux âges qui ont leur
## propre atelier (laine, chêne…), rien ne change.
## Usage : godot --headless --path . -s tests/test_sol_atelier.gd

const DEHORS := ["prairie", "foret", "marais", "savane", "desert", "plage", "toundra", "montagne", "neige", "rive"]
var _ok := true
var _p: Node


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _atelier() -> Node:
	_p.hud.fermer_panneau()
	await process_frame
	await process_frame
	_p.hud.basculer("fabriquer")
	return _p.hud.find_child("Atelier", true, false)


func _initialize() -> void:
	await process_frame
	var etat := root.get_node("Etat")
	var donnees := root.get_node("Donnees")
	etat.FICHIER_SAUVEGARDE = "user://sauvegarde_test_sol_atelier.json"
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(7)
	var decor: Dictionary = donnees.ambiance["atelier"]
	var sols: Dictionary = decor["sols"]
	for id in sols:
		var peau: Texture2D = donnees.texture(decor["peau"])
		var bord: Texture2D = donnees.texture(sols[id]["bord"])
		verifier(donnees.texture(sols[id]["sol"]) != null and bord != null and bord.get_size() == peau.get_size(), "%s : sol et bord dessinés" % id)
	for cle in decor["sol_par_terrain"]:
		verifier(sols.has(decor["sol_par_terrain"][cle]), "%s mène à un sol déclaré" % cle)
	for t in _p.monde.gen.terrains:
		verifier(t.has("eau") or decor["sol_par_terrain"].has(t["id"]), "terrain %s : son sol d'atelier" % t["id"])

	# en marchant, loin du départ, en été : on trouve chaque sol, et l'atelier le montre
	var vus := {}
	var pas: float = _p.monde.case_u
	for r in range(0, 700, 4):
		for k in 24:
			var q: Vector2 = (_p.humain.position + Vector2.from_angle(TAU * k / 24.0 + r) * r * pas).round()
			var id: String = _p.monde.sol_atelier(q, decor)
			if not vus.has(id):
				vus[id] = q
	for id in DEHORS:
		if id in ["plage", "rive"]:
			continue    # la berge n'est posée que sur les morceaux générés : vérifiée plus bas
		verifier(vus.has(id), "%s : trouvé sur la carte" % id)
	var ici: Vector2 = _p.humain.position
	for id in vus:
		_p.humain.position = vus[id]
		var a := await _atelier()
		verifier(a.get_child(0).texture == donnees.texture(sols[id]["sol"]) and a.get_node("Bord").texture == donnees.texture(sols[id]["bord"]),
			"%s : l'atelier montre ce sol" % id)
	# un sommet de berge, tel que le générateur le pose
	var berges := {}
	var fausses := 0
	for m in _p.monde.morceaux.values():
		var d: Dictionary = m["donnees"]
		for k in d["terrains"].size():
			if d["rive"][k] != 0:
				var q := Vector2(int(d["i0"]) + k % int(d["cote"]), int(d["j0"]) + k / int(d["cote"])) * pas
				var sol: String = _p.monde.sol_atelier(q, decor)
				berges[sol] = true
				if sol == "desert" and _p.monde.biome_a(q) != "desert":
					fausses += 1
	verifier(berges.size() > 1 and fausses == 0, "le sable d'une berge n'est pas pris pour le désert (%s)" % [berges.keys()])

	# l'hiver, une fois la neige tombée : neige sur la prairie, jamais dans le désert
	var jour := float(etat._tribu()["duree_jour_s"])
	for i in 200:
		if etat.saison()["id"] == "hiver" and etat.avancement_saison() >= 1.0:
			break
		etat.temps_jeu += jour * 0.5
	verifier(etat.saison()["id"] == "hiver", "c'est l'hiver")
	verifier(_p.monde.sol_atelier(vus["prairie"], decor) == "neige", "l'hiver, la prairie est sous la neige")
	verifier(_p.monde.sol_atelier(vus["desert"], decor) == "desert", "l'hiver, le désert reste de sable")
	var rang: int = _p.monde.gen.ouvrir_grotte("test_sol_atelier", ici, "foret")
	for i in 400:
		if _p.monde.gen.preparer_galerie(rang):
			break
	_p.humain.position = _p.monde.gen.galerie(rang).arrivee
	verifier(_p.monde.sol_atelier(_p.humain.position, decor) == "grotte", "sous terre : la roche de la grotte, même l'hiver")
	var g := await _atelier()
	verifier(g.get_child(0).texture == donnees.texture(sols["grotte"]["sol"]), "grotte : l'atelier montre ce sol")

	# un âge qui a son propre atelier le garde
	donnees.habillage_textures[decor["sol"]] = "ui/antiquite/laine.png"
	donnees.habillage_textures[decor["peau"]] = "ui/antiquite/atelier_lin.png"
	var b := await _atelier()
	verifier(b.get_child(0).texture == donnees.texture("ui/antiquite/laine.png") and b.get_node_or_null("Bord") == null, "au bronze, la laine et le lin restent")
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
