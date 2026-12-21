extends SceneTree
## Vérifie le sommeil (demande d'Axel du 18/12) : la jauge baisse, l'alerte éclaire le savoir du
## lit de feuilles, la recette du lit s'ouvre avec lui, dormir remonte la jauge, et à zéro
## l'épuisement ronge la santé jusqu'à la mort.
## Usage : godot --headless --path . -s tests/test_sommeil.gd

var E: Node
var T: Node
var D: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func avancer(m: Dictionary, secondes: float) -> void:
	# l'eau, la nourriture et la santé restent pleines : on n'observe que le sommeil
	var pas := 0.5
	var t := 0.0
	while t < secondes and E.membres.has(m):
		m["besoins"]["eau"] = 100.0
		m["besoins"]["nourriture"] = 100.0
		E._process(pas)
		t += pas


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	await process_frame
	E.nouvelle_partie(7)
	T.reinitialiser()
	E.en_cours = true
	var m: Dictionary = E.membres[0]
	var b: Dictionary = D.besoin("sommeil")
	verifier(not b.is_empty() and m["besoins"].get("sommeil", -1.0) == float(b["depart"]), "besoin de sommeil, plein au départ")
	verifier(ResourceLoader.exists("res://assets/" + str(b.get("icone", ""))), "icône de la jauge de sommeil")

	# une journée sans dormir : sous le seuil d'alerte, le savoir du lit s'éclaire
	verifier(T.etat("lit_feuilles") == "eclairee" and not T.idee("lit_feuilles"), "lit de feuilles : un « ? » au départ, sans idée encore")
	var jour := float(D.population["tribu"]["duree_jour_s"])
	avancer(m, jour)
	verifier(m["besoins"]["sommeil"] <= float(b["seuil_alerte"]), "après une journée éveillé, on tombe de sommeil (%.0f)" % m["besoins"]["sommeil"])
	verifier(T.idee("lit_feuilles"), "la fatigue éclaire le lit de feuilles")

	# le lit de feuilles se fait dès le départ (Axel, 18/12) ; le savoir se maîtrise en y dormant
	var r: Dictionary = {}
	for rc in D.recettes:
		if rc["id"] == "etendre_lit_feuilles":
			r = rc
	verifier(not r.is_empty() and r["cout"].has("feuilles") and r["place_objet"] == "lit_feuilles", "recette : des feuilles donnent un lit posé au sol")
	verifier(E.savoir_atteint(r), "le lit de feuilles se fait dès le départ, sans rien apprendre")
	T.points = maxi(T.points, T.prix("lit_feuilles"))
	verifier(T.peut_apprendre("lit_feuilles")["ok"], "le lit s'apprend dès le départ (Paléolithique inférieur, sans prérequis)")
	T.commencer("lit_feuilles")
	verifier(E.savoir_atteint(r), "appris : la recette reste ouverte")

	# dormir dans le lit remplit la jauge
	var lit: Dictionary = D.objets["lit_feuilles"]
	E.appliquer_besoins(lit["effet_besoins"], m["id"])
	verifier(m["besoins"]["sommeil"] >= 99.0, "une nuit dans le lit : sommeil plein")
	for id in ["litiere_herbes", "couche_feuilles", "couche_peaux"]:
		verifier(D.objets[id].get("effet_besoins", {}).has("sommeil"), "%s fait aussi dormir" % id)

	# jamais dormi : l'épuisement ronge la santé, puis tue
	m["besoins"]["sommeil"] = 0.0
	var sante: float = m["besoins"]["sante"]
	avancer(m, 10.0)
	verifier(E.membres.has(m) and m["besoins"]["sante"] < sante, "à bout de sommeil, la santé baisse")
	avancer(m, 2000.0)
	verifier(not E.membres.has(m), "l'épuisement finit par tuer")

	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(echecs)
