extends SceneTree
## Vérifie les grottes : toujours au moins une, abri contre le froid et la pluie, exploration qui
## éclaire la peinture pariétale, peinture posée sur la paroi (trace).
## Usage : godot --headless --path . -s tests/test_grottes.gd

var p: Node
var E: Node
var T: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	E.effacer_sauvegarde()
	p = load("res://scenes/partie.tscn").instantiate()
	root.add_child(p)
	_jouer()


func _jouer() -> void:
	await process_frame
	p.nouvelle_partie(42)
	await process_frame
	var grotte: Node = null
	for o in p.monde.objets:
		if o.def["id"] == "grotte":
			grotte = o
	verifier(grotte != null, "le monde a une grotte")
	if grotte == null:
		return _fin()
	var x: float = grotte.position.x
	# en hiver (froid) sous la neige : dehors plus froid que dans la grotte
	var D = root.get_node("Donnees")
	var duree_saison: float = float(E._tribu()["duree_jour_s"]) * float(D.saisons["duree_jours"])
	E.temps_jeu = duree_saison * 2 + 30.0
	# même endroit, même biome et même temps, avec puis sans l'abri de la grotte
	var abri: Dictionary = grotte.def["abri"]
	grotte.def.erase("abri")
	var dehors: Dictionary = p.monde.climat_a(x)
	grotte.def["abri"] = abri
	var dedans: Dictionary = p.monde.climat_a(x)
	verifier(int(dedans.get("froid", 0)) < int(dehors.get("froid", 0)), "la grotte abrite du froid (%s dehors, %s dedans)" % [dehors, dedans])
	E.temps_jeu = 10.0
	T.etats["taille_silex"]["etat"] = "maitrisee"
	T.etats["lit_feuilles"]["etat"] = "maitrisee"
	T.maitriser("maitrise_feu")   # la peinture pariétale suit la maîtrise du feu dans l'arbre
	p.hud.fermer_panneau()        # sa fiche de savoir s'est ouverte (le jeu était en pause)
	p.humain.placer(x + 10)
	p.agir_sur(grotte)
	for i in 100:
		await create_timer(0.05).timeout
		if not p.humain.occupe():
			break
	verifier(T.idee("peinture_rupestre"), "explorer la grotte éclaire la peinture pariétale")
	E.inventaire.erase("ocre")
	E.inventaire.erase("bois")
	E.ajouter({"ocre": 3, "bois": 1})   # comme un ramassage : la recette se découvre
	T.points = T.prix("peinture_rupestre")
	verifier(T.commencer("peinture_rupestre"), "peinture pariétale apprise avec des points de savoir")
	p.hud.fermer_panneau()
	var r: Dictionary = {}
	for rr in D.recettes:
		if rr["id"] == "peindre_paroi":
			r = rr
	verifier(p.verifier_recette(r)["ok"], "on peut peindre près de la grotte")
	var avant: int = p.monde.traces.actives.size()
	p.combiner(r["cout"])
	for i in 200:
		await create_timer(0.05).timeout
		if not p.humain.occupe():
			break
	verifier(p.monde.traces.actives.size() == avant + 1, "la peinture reste sur la paroi")
	_fin()


func _fin() -> void:
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
