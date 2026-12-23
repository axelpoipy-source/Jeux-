extends SceneTree
## Pistes « À chercher » (data/pistes.json, scripts/pistes.gd ; demande d'Axel du 20/12 : « tout
## est trop compliqué à trouver ») et feuilles faciles à trouver :
##  - chaque ressource demandée par un savoir ou une recette a une piste (objet de la carte ou
##    recette), chaque objectif d'apprentissage un objet ou une recette qui l'émet ;
##  - un savoir entrevu montre ses ressources, en apprentissage ses objectifs, maîtrisé ses recettes ;
##  - les feuilles se ramassent à la main (tas de feuilles, buissons feuillus) ; sur la carte, un
##    buisson donne une brassée de feuilles et disparaît, pour revenir ailleurs (Axel, 23/12).
## Usage : godot --headless --path . -s tests/test_pistes.gd

var echecs := 0
var Pistes
var D: Node
var E: Node
var T: Node
var p: Node
var n := 0


func verifier(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "ÉCHEC ") + msg)
	if not cond:
		echecs += 1


func _initialize() -> void:
	D = root.get_node("Donnees")
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	Pistes = load("res://scripts/pistes.gd")
	await process_frame
	_donnees()
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_pistes.json"
	E.effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)


func _donnees() -> void:
	var sans := {}
	var demandees := {}
	for t in D.technologies:
		for r in t.get("apprentissage", {}).get("cout", {}):
			demandees[r] = t["id"]
	for rec in D.recettes:
		for r in rec.get("cout", {}):
			demandees[r] = rec["id"]
	for r in demandees:
		var membres := 0
		for id in D.ressources:
			if D.famille(id) == r and not Pistes.sources(id).is_empty():
				membres += 1
		if Pistes.sources(r).is_empty() and membres == 0:
			sans[r] = demandees[r]
	print("ressources demandées sans piste : ", sans)
	verifier(sans.is_empty(), "les ressources demandées ont une piste (%d sans)" % sans.size())
	var objectifs_sans := []
	for t in D.technologies:
		for o in t.get("apprentissage", {}).get("objectifs", []):
			if Pistes.source_evenement(str(o["evenement"])).is_empty():
				objectifs_sans.append("%s:%s" % [t["id"], o["evenement"]])
	print("objectifs sans source : ", objectifs_sans)
	verifier(objectifs_sans.is_empty(), "les objectifs d'apprentissage ont une source (%d sans)" % objectifs_sans.size())
	for id in ["feuilles", "peau", "argile", "cassiterite"]:
		var ph := []
		for s in Pistes.sources(id):
			ph.append(Pistes.phrase(s))
		print("  ", id, " : ", ph.slice(0, 3))
	var ss: Array = Pistes.sources("feuilles")
	verifier(not ss.is_empty() and ss[0].get("action", "") in ["ramasser", "cueillir"],
		"les feuilles se trouvent d'abord à la main (tas, buissons), pas en abattant un arbre")
	var buissons := 0
	for s in ss:
		if D.objets[s["objet"]].get("categorie", "") == "buisson":
			buissons += 1
	verifier(buissons >= 2, "plusieurs sortes de buissons donnent des feuilles (%d)" % buissons)
	# états d'un savoir
	T.reinitialiser()
	T.etats["poterie"]["etat"] = "eclairee"
	var e: Array = Pistes.pour_savoir("poterie")
	verifier(e.is_empty(), "savoir entrevu sans condition : rien à chercher, il s'achète avec des points")
	T.etats["bronze"]["etat"] = "eclairee"
	e = Pistes.pour_savoir("bronze")
	verifier(e.size() == 2 and e[0]["objectif"]["evenement"] == "cuivre_fondu" and str(e[0]["source"].get("objet", "")) == "four_fondeur",
		"passage au bronze : d'abord fondre du cuivre au four de fondeur (%s)" % [e])
	e = e.slice(1)
	verifier(not e.is_empty() and e[0].has("objectif") and not e[0]["source"].is_empty() and e[0].get("ressource_a_trouver", "") == "cassiterite",
		"passage d'âge : le matériau à trouver, avec où le chercher (%s)" % [e])
	for t in D.technologies:
		if t.get("decouverte_requise", false):
			T.etats[t["id"]]["etat"] = "eclairee"
			verifier(not Pistes.pour_savoir(t["id"]).is_empty(), "%s : on dit où trouver son matériau" % t["id"])
	T.etats["poterie"]["etat"] = "maitrisee"
	e = Pistes.pour_savoir("poterie")
	verifier(not e.is_empty() and e[0].has("recette"), "maîtrisé : les recettes qu'il ouvre")
	T.reinitialiser()


func _process(_d: float) -> bool:
	n += 1
	if n == 3:
		p.nouvelle_partie(7)
	if n < 30:
		return false
	# le buisson feuillu le plus proche du départ
	var dep: Vector2 = p.humain.position
	var b: Node = null
	for o in p.monde._tous():
		if "def" in o and o.def.get("categorie", "") == "buisson" and o.def.get("evenement", "") == "feuilles_ramassees":
			if b == null or o.position.distance_to(dep) < b.position.distance_to(dep):
				b = o
	verifier(b != null, "un buisson feuillu autour du départ")
	if b:
		var avant: int = E.quantite("feuilles")
		var coups := int(b.def["epuisement"]["apres_usages"])
		for i in coups:
			b.agir(p.humain.membre_id)
		verifier(E.quantite("feuilles") - avant == 2 * coups, "le buisson donne des feuilles à la main (+%d)" % (E.quantite("feuilles") - avant))
		verifier(b.is_queued_for_deletion() and p.monde.repousse.fiches.has(b.cle), "cueilli, le buisson disparaît et reviendra ailleurs (Axel, 23/12)")
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(echecs)
	return true
