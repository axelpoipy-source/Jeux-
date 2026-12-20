extends SceneTree
## Vérifie la règle « on ne brûle pas les étapes » : chaque savoir n'a qu'un parent, plus ancien
## que lui ; il s'apprend dès que ce parent est maîtrisé (plus de quota d'époque, 20/12), et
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

	# un seul prérequis par savoir : suivre l'arbre suffit (demande d'Axel, 20/12)
	var multiples := []
	for t in D.technologies:
		if t.get("prerequis", []).size() > 1:
			multiples.append(t["id"])
	verifier(multiples.is_empty(), "chaque savoir n'a qu'un savoir parent %s" % [multiples])

	# le pont de rondins (5 800 ans) ne s'apprend pas juste après la taille du silex :
	# il attend son parent, la pierre polie (la hache qui abat les troncs)
	maitriser("taille_silex")
	eclairer("pont_rondins")
	var r: Dictionary = T.peut_apprendre("pont_rondins")
	verifier(not r["ok"] and r["raison"].begins_with("Il faut d'abord"), "pont juste après le silex : il faut d'abord son parent (%s)" % r["raison"])
	maitriser("pierre_polie")
	E.ajouter({"bois": 10})
	r = T.peut_apprendre("pont_rondins")
	verifier(r["ok"], "pierre polie maîtrisée : le pont s'apprend, sans autre quota (%s)" % r["raison"])

	# plus de quota d'époque : les cordes s'apprennent dès le silex, leur parent
	eclairer("cordes_fibres")
	verifier(T.peut_apprendre("cordes_fibres")["ok"], "cordes avec le seul silex : leur parent suffit")

	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(1 if echecs else 0)
