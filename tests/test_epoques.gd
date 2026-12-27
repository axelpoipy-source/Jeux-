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


## Tout ce qu'il faut savoir avant « id » : ses parents, et le savoir de chaque geste exigé.
func _exiges(id: String) -> Array:
	var res := []
	var a_voir := [id]
	while not a_voir.is_empty():
		var t: Dictionary = D.technologies_par_id[a_voir.pop_back()]
		var suite: Array = t.get("prerequis", []).duplicate()
		for ev in t.get("decouverte_aussi", []):
			for autre in D.technologies:
				if autre.get("apprentissage", {}).get("objectifs", []).any(func(o): return str(o["evenement"]) == str(ev)):
					suite.append(autre["id"])
		for s in suite:
			if not s in res:
				res.append(s)
				a_voir.append(s)
	return res


## Les savoirs d'une partie menée droit vers « id » avec l'arbre d'avant le 27/12.
func _lignee_d_avant(id: String) -> Array:
	var avant := {"imprimerie": "papier", "houillere": "haut_fourneau", "pile_electrique": "methode_scientifique",
		"moteur_explosion": "puits_petrole", "beton_arme": "acier_bessemer", "antibiotiques": "vaccination",
		"fission_nucleaire": "electricite", "satellite": "aviation", "internet": "beton_arme",
		"circuit_ferme": "engrais_synthese", "villes_jardins": "internet", "propulsion_fusion": "ordinateur",
		"terraformation": "circuit_ferme", "vaisseau_colonie": "base_martienne"}
	var res := []
	while id != "":
		res.append(id)
		var pere: Array = D.technologies_par_id[id].get("prerequis", [])
		id = avant.get(id, str(pere[0]) if not pere.is_empty() else "")
	return res


## Apprend tout ce qui s'ouvre, gestes et trouvailles faits, jusqu'à ce que plus rien ne bouge.
func _tout_s_apprend() -> bool:
	for t in D.technologies:
		var idees = t.get("eclairee_par", [])
		for ev in t.get("decouverte_aussi", []) + (idees if idees is Array else [idees]):
			E.evenements_vus[str(ev)] = true
	var bouge := true
	while bouge:
		bouge = false
		for t in D.technologies:
			T.points = 9999
			if T.peut_apprendre(t["id"])["ok"]:
				T.maitriser(t["id"])
				bouge = true
	var reste: Array = D.technologies.filter(func(t): return T.etat(t["id"]) != "maitrisee").map(func(t): return t["id"])
	if not reste.is_empty():
		print("  reste : ", reste)
	return reste.is_empty()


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

	# une branche inconnue laisse une bulle vide dans l'arbre (27/12 : la vaccination)
	var sans_picto := []
	for t in D.technologies:
		if not D.branches.has(t.get("branche", "")):
			sans_picto.append(t["id"])
	verifier(sans_picto.is_empty(), "chaque savoir a le pictogramme de sa branche %s" % [sans_picto])

	# aucun savoir du Moyen Âge ou d'après sans être passé par l'Antiquité classique, et sans or ni argent
	# (23/12 : la charrue lourde, fille du fer, s'apprenait avant l'alphabet)
	for t in D.technologies:
		if T.epoque(t["id"]) < T.epoque("charrue_lourde"):
			continue
		var lignee := []
		var id: String = t["id"]
		while D.technologies_par_id.has(id):
			lignee.append(id)
			var pere: Array = D.technologies_par_id[id].get("prerequis", [])
			id = str(pere[0]) if not pere.is_empty() else ""
		verifier("alphabet" in lignee and not ("orfevrerie" in lignee or "argent" in lignee), "%s vient après l'alphabet, sans or ni argent" % t["nom"])

	# pas de raccourci : l'électricité passe par toutes les entrées d'âge, dans l'ordre (27/12 : on y arrivait
	# sans imprimerie ni machine à vapeur)
	var chemin := []
	var pas := "electricite"
	while pas != "":
		chemin.push_front(pas)
		var avant: Array = D.technologies_par_id[pas].get("prerequis", [])
		pas = str(avant[0]) if not avant.is_empty() else ""
	var entrees: Array = ["bronze", "imprimerie", "machine_vapeur", "electricite"].map(func(x): return chemin.find(x))
	verifier(not -1 in entrees and entrees[0] < entrees[1] and entrees[1] < entrees[2] and entrees[2] < entrees[3], "l'électricité passe par le bronze, l'imprimerie puis la vapeur %s" % [chemin])

	# ni ensuite (27/12 : satellite, Lune et internet s'apprenaient sans électricité, radio ni ordinateur)
	for t in D.technologies:
		if not t.get("age", "") in ["moderne", "futurisme"]:
			continue
		var exiges := _exiges(t["id"])
		var manque: Array = ["bronze", "imprimerie", "machine_vapeur", "electricite"] + (["fusee_reutilisable"] if t["age"] == "futurisme" else [])
		manque = manque.filter(func(x): return x != t["id"] and not x in exiges)
		verifier(manque.is_empty() and not t["id"] in exiges, "%s ne s'apprend pas sans l'entrée de son âge %s" % [t["nom"], manque])
	for suite in [["electricite", "radio", "transistor", "ordinateur", "internet"], ["moteur_explosion", "aviation", "transistor", "satellite", "alunissage"],
			["ordinateur", "alunissage", "fusee_reutilisable", "base_lunaire", "base_martienne", "vaisseau_colonie"],
			["fission_nucleaire", "fusion", "propulsion_fusion", "vaisseau_colonie"]]:
		var dernier: String = suite[-1]
		verifier(suite.slice(0, -1).all(func(x): return x in _exiges(dernier)), "%s vient après %s" % [dernier, suite.slice(0, -1)])

	# une partie commencée avec l'ancien arbre ne se bloque pas : le savoir acquis reste, la suite se rouvre
	for cas in ["papier", "methode_scientifique", "pile_electrique", "houillere", "electricite", "internet", "alunissage", "villes_jardins", "propulsion_fusion", "vaisseau_colonie"]:
		T.reinitialiser()
		for id in _lignee_d_avant(cas):
			maitriser(id)
		T.depuis_dict(T.vers_dict())
		verifier(T.etat(cas) == "maitrisee", "ancienne partie : « %s » reste acquis" % cas)
		verifier(_tout_s_apprend(), "ancienne partie arrêtée à « %s » : tout l'arbre reste atteignable" % cas)
	T.reinitialiser()
	E.evenements_vus.clear()

	# le pont de rondins (5 800 ans) ne s'apprend pas juste après la taille du silex :
	# il attend son parent, la pierre polie (la hache qui abat les troncs)
	maitriser("taille_silex")
	eclairer("pont_rondins")
	var r: Dictionary = T.peut_apprendre("pont_rondins")
	verifier(not r["ok"] and r["raison"].begins_with("Il faut d'abord"), "pont juste après le silex : il faut d'abord son parent (%s)" % r["raison"])
	maitriser("pierre_polie")
	T.points = T.prix("pont_rondins")
	r = T.peut_apprendre("pont_rondins")
	verifier(r["ok"], "pierre polie maîtrisée : le pont s'apprend, sans autre quota (%s)" % r["raison"])

	# plus de quota d'époque : la maîtrise du feu s'apprend dès le silex, leur parent
	eclairer("maitrise_feu")
	verifier(T.peut_apprendre("maitrise_feu")["ok"], "le feu avec le seul silex : leur parent suffit")

	# points de savoir (21/12) : prix croissant avec l'époque, maîtrise immédiate, enfants ouverts
	verifier(T.prix("taille_silex") <= T.prix("poterie") and T.prix("poterie") <= T.prix("bronze"), "les savoirs coûtent plus cher au fil des époques (%d, %d, %d)" % [T.prix("taille_silex"), T.prix("poterie"), T.prix("bronze")])
	T.reinitialiser()
	verifier(T.etat("taille_silex") == "eclairee" and T.etat("maitrise_feu") == "cachee", "au départ, seul le « ? » des racines se montre")
	T.points = 0
	verifier(not T.peut_apprendre("taille_silex")["ok"], "sans point, rien ne s'apprend")
	E.signaler("silex_ramasse")
	verifier(T.points == 1, "le premier silex ramassé rapporte un point de savoir (%d)" % T.points)
	E.signaler("silex_ramasse")
	verifier(T.points == 1, "le deuxième ne rapporte rien : c'est la découverte qui paie")
	E.signaler("nuit_tombee")
	verifier(T.points == 1, "la nuit qui tombe ne rapporte rien")
	verifier(T.commencer("taille_silex") and T.etat("taille_silex") == "maitrisee" and T.points == 0, "le point dépensé, la taille du silex est maîtrisée tout de suite")
	verifier(T.etat("maitrise_feu") == "eclairee" and T.etat("cordes_fibres") == "cachee", "ses enfants deviennent des « ? », pas leurs petits-enfants")
	# critique du 23/12 : la pratique rapporte plus dans les âges suivants (les savoirs y coûtent plus)
	var pp: Array = D.points_savoir.get("pratique_points_par_age", [1])
	verifier(T.points_de_pratique() == int(pp[0]) and pp.size() > 1 and int(pp[1]) > int(pp[0]), "un point de pratique vaut plus à l'âge du bronze qu'à la préhistoire (%s)" % [pp])
	# Axel, 21/12 au soir (« les savoirs sont trop faciles ») : chaque savoir maîtrisé de l'âge renchérit les suivants
	var p1: int = T.prix("maitrise_feu")
	T.etats["abri_branches"]["etat"] = "maitrisee"
	T.etats["lit_feuilles"]["etat"] = "maitrisee"
	verifier(T.prix("maitrise_feu") > p1, "plus on sait de choses de son âge, plus le savoir suivant coûte (%d puis %d)" % [p1, T.prix("maitrise_feu")])
	T.etats["abri_branches"]["etat"] = "eclairee"
	T.etats["lit_feuilles"]["etat"] = "eclairee"
	T.points = 99
	verifier(not T.peut_apprendre("vannerie")["ok"], "même riche en points, on suit le cours de l'arbre")
	verifier(not T.peut_apprendre("bronze")["ok"], "pas de bronze à la préhistoire, quels que soient les points")
	# 23/12 : les points ne s'entassent plus sans fin en s'exerçant, mais tout « ? » reste à portée
	var cher := 0
	for tt in D.technologies:
		if T.etat(tt["id"]) == "eclairee":
			cher = maxi(cher, T.prix(tt["id"]))
	var fois := float(D.points_savoir["pratique_reserve"])
	verifier(fois >= 1.0, "la réserve permet d'acheter le « ? » le plus cher")
	verifier(T.reserve_pleine(), "99 points en attente : s'exercer ne rapporte plus")
	for i in 40:
		E.signaler("silex_ramasse")
	verifier(T.points == 99, "réserve pleine : la pratique n'ajoute rien (%d)" % T.points)
	T.points = cher - 1
	verifier(not T.reserve_pleine(), "un point manque pour le « ? » le plus cher : on peut encore s'exercer")
	for i in 40:
		E.signaler("silex_ramasse")
	verifier(T.points >= cher, "s'exercer suffit pour s'offrir le « ? » le plus cher (%d pour %d)" % [T.points, cher])
	T.points = 99
	var avant: int = T.points
	E.decouvrir_recette("cordelette_test_inexistante")
	verifier(T.points == avant + int(D.points_savoir.get("par_recette", 1)), "une recette trouvée rapporte « par_recette » points (0 : son geste compte déjà)")
	var sauve: Dictionary = T.vers_dict()
	T.reinitialiser()
	T.depuis_dict(sauve)
	verifier(T.points == avant + int(D.points_savoir.get("par_recette", 1)) and T.etat("taille_silex") == "maitrisee", "les points et l'arbre se gardent dans la sauvegarde")
	# ancienne sauvegarde : un savoir en cours d'apprentissage est rendu en points
	sauve.erase("_points")
	sauve["maitrise_feu"]["etat"] = "en_apprentissage"
	T.depuis_dict(sauve)
	verifier(T.etat("maitrise_feu") == "eclairee" and T.points == T.prix("maitrise_feu"), "ancienne sauvegarde : l'apprentissage en cours est rendu en points")

	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(1 if echecs else 0)
