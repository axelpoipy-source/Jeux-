extends SceneTree
## Découverte des recettes, jouée dans une vraie partie : au départ Fabriquer est vide ; avoir
## du bois en main fait pressentir le feu (silhouette), avoir aussi du silex le fait découvrir ;
## la cuisson attend un premier feu ; une recette d'un savoir non atteint reste cachée même
## avec ses ingrédients ; une recette inconnue ne se fabrique pas ; tout survit à la sauvegarde.
## Vérifie aussi que chaque bloc « decouverte » des données cite des ressources existantes.
## Usage : godot --headless --path . -s tests/test_recettes.gd

var p: Node
var E: Node
var T: Node
var D: Node
var echecs := 0


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	E.effacer_sauvegarde()
	p = load("res://scenes/partie.tscn").instantiate()
	root.add_child(p)
	_jouer()


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func ids(liste: Array) -> Array:
	return liste.map(func(r): return r["id"])


func recette(id: String) -> Dictionary:
	for r in D.recettes:
		if r["id"] == id:
			return r
	return {}


func _jouer() -> void:
	for i in 30:
		await process_frame
	for r in D.recettes:
		for id in r.get("decouverte", {}).get("ressources", []):
			verifier(D.ressources.has(id), "%s : ingrédient de découverte connu (%s)" % [r["id"], id])
	E.inventaire.clear()
	E.ressources_vues.clear()
	E.recettes_connues.clear()
	E.evenements_vus.clear()
	verifier(p.recettes_visibles().is_empty(), "au départ, aucune recette connue")
	verifier(p.recettes_entrevues().is_empty(), "au départ, aucune recette pressentie")
	var decouvertes := []
	E.recette_decouverte.connect(func(id): decouvertes.append(id))
	E.ajouter({"bois": 3})
	verifier("allumer_feu" in ids(p.recettes_entrevues()), "du bois en main : le feu est pressenti")
	verifier(not ("allumer_feu" in ids(p.recettes_visibles())), "… mais pas encore découvert")
	p.fabriquer(recette("allumer_feu"))
	verifier(E.quantite("bois") == 3, "une recette inconnue ne se fabrique pas")
	E.ajouter({"silex": 1})
	verifier("allumer_feu" in ids(p.recettes_visibles()), "bois et silex eus en main : le feu est découvert")
	verifier("allumer_feu" in decouvertes, "la découverte est signalée")
	verifier(E.astuces_vues.has("recettes"), "l'astuce « Recettes » est rangée dans le carnet")
	E.ajouter({"viande_crue": 1})
	verifier(not ("cuire_viande" in ids(p.recettes_visibles())), "cuire la viande attend un premier feu")
	E.signaler("feu_allume")
	verifier("cuire_viande" in ids(p.recettes_visibles()), "après un feu, la cuisson est découverte")
	E.ajouter({"cuir": 2, "os": 1})
	verifier(not ("coudre_vetement_chaud" in ids(p.recettes_visibles()) + ids(p.recettes_entrevues())),
		"savoir non atteint : la couture reste cachée")
	T.etats["aiguille_os"]["etat"] = "en_apprentissage"
	T.technologie_commencee.emit("aiguille_os")
	verifier("coudre_vetement_chaud" in ids(p.recettes_visibles()), "savoir commencé : la couture est découverte")
	var d: Dictionary = E.vers_dict()
	E.recettes_connues.clear()
	E.ressources_vues.clear()
	E.depuis_dict(d)
	verifier(E.recette_connue("allumer_feu") and E.recette_connue("cuire_viande"), "les recettes survivent à la sauvegarde")
	verifier(E.ressources_vues.has("silex"), "les ingrédients vus survivent à la sauvegarde")
	p.hud.basculer("fabriquer")
	for i in 3:
		await process_frame
	verifier(p.hud._panneau != null, "l'écran Fabriquer s'ouvre")
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(echecs)
