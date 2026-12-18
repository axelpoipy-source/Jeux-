extends SceneTree
## Vérifie la règle « on ne brûle pas les étapes » : un savoir ne s'apprend que si l'époque
## précédente (data/technologies/branches.json « epoques ») est assez maîtrisée, et que
## chaque recette dépend d'un savoir (rien n'est accessible hors de l'arbre).
## Usage : godot --headless --path . -s tests/test_epoques.gd

var E: Node
var T: Node
var D: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func maitriser(id: String) -> void:
	T.etats[id]["etat"] = "maitrisee"


func eclairer(id: String) -> void:
	T.etats[id]["etat"] = "eclairee"


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	await process_frame
	E.nouvelle_partie(7)
	T.reinitialiser()
	E.ajouter({"bois": 50, "silex": 20, "pierre": 20, "peau": 5, "fibres": 20})

	# chaque recette passe par un savoir
	var libres := []
	for r in D.recettes:
		if not r.get("requiert", {}).has("technologie"):
			libres.append(r["id"])
	verifier(libres.is_empty(), "toutes les recettes dépendent d'un savoir %s" % [libres])

	verifier(T.epoque("taille_silex") == 0 and T.epoque("pont_rondins") == 3, "silex au Paléolithique inférieur, pont au Néolithique")

	# le pont de rondins (5 800 ans) ne s'apprend pas juste après la taille du silex
	maitriser("taille_silex")
	eclairer("pont_rondins")
	var r: Dictionary = T.peut_apprendre("pont_rondins")
	verifier(not r["ok"] and r["raison"].begins_with("Trop tôt"), "pont juste après le silex : trop tôt (%s)" % r["raison"])

	# la corde (100 000 ans) attend la moitié du Paléolithique inférieur (5 savoirs : il en faut 3)
	eclairer("cordes_fibres")
	verifier(not T.peut_apprendre("cordes_fibres")["ok"], "cordes avec le seul silex : trop tôt")
	maitriser("maitrise_feu")
	verifier(not T.peut_apprendre("cordes_fibres")["ok"], "silex et feu seuls : encore trop tôt (3 savoirs sur 5)")
	maitriser("lit_feuilles")
	verifier(T.peut_apprendre("cordes_fibres")["ok"], "silex, feu et lit de feuilles maîtrisés : les cordes s'apprennent")

	# toute l'époque précédente à moitié, puis le Néolithique s'ouvre
	for rang in [1, 2]:
		for t in D.technologies:
			if T.epoque(t["id"]) == rang:
				maitriser(t["id"])
	verifier(T.peut_apprendre("pont_rondins")["ok"], "époques précédentes maîtrisées : le pont s'apprend")

	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(1 if echecs else 0)
