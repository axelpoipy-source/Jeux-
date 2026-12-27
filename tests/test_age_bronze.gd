extends SceneTree
## L'âge du bronze se vit avant l'Antiquité classique (docs/antiquite.md, 23/12) : briques et maison de
## briques, lance de bronze, poids et mesures, lois écrites, soufflet ; pas de fer sans soufflet, pas
## d'alphabet sans avoir réduit du fer.
## Usage : godot --headless --path . -s tests/test_age_bronze.gd

var _partie: Node
var _n := 0
var _ok := true
var _vus := {}


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_age_bronze_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		root.get_node("Etat").evenement.connect(func(id): _vus[id] = true)
		_partie.nouvelle_partie(7)
	if _n != 8:
		return false
	_controler()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true


func _vider(etat, ids: Array) -> void:
	for id in ids:
		etat.ajouter({id: -etat.quantite(id)})


func _controler() -> void:
	var etat = root.get_node("Etat")
	var donnees = root.get_node("Donnees")
	var tech = root.get_node("Technologies")
	_partie.hud.fermer_panneau()
	tech.points = 999
	var mid: int = etat.membres[0]["id"]
	var ici: Vector2 = _partie.humain.position
	for t in donnees.technologies:
		if tech.epoque(t["id"]) < tech.epoque("bronze"):
			tech.etats[t["id"]]["etat"] = "maitrisee"
	tech.etats["bronze"]["etat"] = "eclairee"
	tech.maitriser("bronze")

	# --- la chaîne : combien de savoirs entre le bronze et l'Antiquité classique
	var chaine := []
	var id := "alphabet"
	while id != "bronze":
		chaine.push_front(id)
		id = donnees.technologies_par_id[id]["prerequis"][0]
	print("du bronze à l'alphabet : ", chaine)
	verifier(chaine.size() >= 4, "on traverse l'âge du bronze avant l'alphabet")
	var bronze: int = tech.epoque("bronze")
	var nb := 0
	for t in donnees.technologies:
		if tech.epoque(t["id"]) == bronze:
			nb += 1
	verifier(nb >= 13, "l'âge du bronze compte %d savoirs" % nb)

	# --- les minerais des passages d'âge sont marqués sur la carte ; l'or et l'argent jamais (Axel, 23/12 :
	# « l'or et l'argent ne seront pas marqué sur la carte », « des ressources très rare et c'est normal »)
	var marques: Array = load("res://scripts/reperes.gd").groupes().map(func(g): return str(g["repere"]["ressource"]))
	for t in donnees.technologies:
		var r := str(t.get("a_trouver_ressource", ""))
		if r != "" and donnees.minage["minerais"].has(r):      # la chalcopyrite vient d'une expédition
			var rare: bool = r in ["pepite_or", "galene"]
			verifier((r in marques) != rare, "%s : %s %s sur la carte" % [t["nom"], r, "jamais marqué" if rare else "marqué"])

	# --- rien d'obligatoire ne se devine à l'aveugle : le geste exigé par un savoir (« decouverte_aussi ») demande
	# un poste, ce poste des objets fabriqués ; leur recette vient d'elle-même (23/12 : le soufflet, qu'il faut pour
	# le fer donc pour l'alphabet, se cherchait des heures)
	for t in donnees.technologies:
		for ev in t.get("decouverte_aussi", []):
			for b in donnees.recettes:
				var poste: Dictionary = donnees.objets.get(str(b.get("place_objet", "")), {}).get("camp", {}) if b.get("camp", false) else {}
				if not poste.get("transformations", []).any(func(x): return str(x.get("evenement", "")) == ev):
					continue
				for res in b["cout"]:
					var fabrique: Array = donnees.recettes.filter(func(r): return r.get("produit", {}).has(res))
					if not fabrique.is_empty():
						verifier(fabrique.any(func(r): return r.has("decouverte")), "%s, il faut « %s » : la recette vient d'elle-même" % [
							t["nom"], donnees.nom_ressource(res)])

	# --- briques : le four de potier les cuit, la maison loge dix personnes
	var four: Node = _partie.monde.placer_objet("four_potier", ici + Vector2(-70, 20))
	etat.ajouter({"argile": 20, "bois": 60, "charbon_bois": 8})
	verifier(not four.offres().any(func(t): return t["sortie"].has("brique")), "avant le savoir, le four ne cuit pas de briques")
	verifier(tech.commencer("briques"), "les briques cuites suivent le bronze")
	var cuisson: Array = four.offres().filter(func(t): return t["sortie"].has("brique"))
	verifier(cuisson.size() == 1, "le four de potier propose des briques")
	four.transformer(cuisson[0])
	verifier(etat.quantite("brique") == 6 and _vus.has("briques_cuites"), "une fournée de six briques")
	_vider(etat, ["pot", "brique"])
	four.agir(-1)
	verifier(etat.quantite("pot") >= 1 and etat.quantite("brique") == 0, "sans pots au camp, un geste au four cuit un pot")
	etat.ajouter({"pot": 4})
	four.agir(-1)
	verifier(etat.quantite("brique") == 6, "quand il y a assez de pots, le four cuit des briques")
	verifier(int(donnees.objets["maison_briques"]["camp"]["places"]) > int(donnees.objets["maison_torchis"]["camp"]["places"]),
		"la maison de briques loge plus de monde que celle de torchis")
	var maison: Node = _partie.monde.placer_objet("maison_briques", ici + Vector2(90, 60))
	verifier(maison != null and maison.est_interactif(), "la maison de briques est sur la carte, on y entre")

	# --- lance de bronze : la meilleure arme de main
	verifier(tech.commencer("lance_bronze"), "la lance de bronze suit le bronze")
	etat.ajouter({"bronze": 6, "cuir": 12, "cordelette": 4, "pierre": 40, "peau": 8})
	_partie.faire_au_lieu(_partie.monde.placer_objet("four_fondeur", ici + Vector2(-90, 60)), "couler_lance_bronze")
	verifier(etat.quantite("lance_bronze") == 1, "couler une lance de bronze")
	var neuve: Dictionary = donnees.ressources["lance_bronze"]["outil"]["chasse"]
	var vieille: Dictionary = donnees.ressources["lance"]["outil"]["chasse"]
	verifier(neuve["degats"] > vieille["degats"] and neuve["puissance"] >= vieille["puissance"], "elle blesse plus que la lance de silex")

	# --- écriture, poids et mesures, lois : l'un après l'autre
	verifier(not tech.commencer("lois_ecrites"), "pas de lois écrites avant l'écriture et les mesures")
	verifier(tech.commencer("ecriture") and tech.commencer("poids_mesures"), "l'écriture puis les poids et mesures")
	_partie.combiner({"bronze": 1, "bois": 1, "cordelette": 1, "pierre": 2}, true)
	verifier(etat.quantite("balance") == 1 and _vus.has("balance_fabriquee"), "fabriquer une balance")
	var marchands: Node = _partie.monde.placer_objet("caravane_marchande_1", ici + Vector2(0, -70))
	verifier(marchands.offres().is_empty(), "sans le commerce, rien à échanger même avec une balance")
	marchands.agir(mid)
	verifier(_vus.has("marchands_rencontres"), "la rencontre des marchands ouvre toujours la voie du commerce")
	verifier(tech.commencer("roue") and tech.commencer("commerce_etain"), "la roue, puis le commerce de l'étain")
	verifier(marchands.offres().any(func(t): return t["entree"].size() == 1 and int(t["entree"].get("peau", 0)) == 2), "pesé juste, l'étain coûte moins de peaux")
	verifier(tech.commencer("lois_ecrites"), "les lois écrites suivent les mesures")
	verifier(tech.etat("alphabet") == "eclairee" and not tech.commencer("alphabet"), "pas d'alphabet sans avoir réduit du fer")
	verifier(tech.peut_apprendre("alphabet")["raison"].contains("fer"), "le jeu dit ce qui manque : %s" % tech.peut_apprendre("alphabet")["raison"])

	# --- soufflet : le four rend deux fois plus, le bas fourneau devient possible
	etat.signaler("extrait_hematite")
	verifier(tech.etat("fer") == "cachee", "le fer reste dans l'ombre sans soufflet")
	verifier(tech.commencer("soufflet"), "le soufflet suit le bronze")
	_partie.combiner({"cuir": 2, "bois": 2, "argile": 1}, true)
	verifier(etat.quantite("soufflet") == 1, "coudre un soufflet")
	etat.evenements_vus.erase("bronze_allie")
	verifier(not tech.commencer("fer") and tech.peut_apprendre("fer")["raison"].contains("bronze"), "pas de fer avant un premier bronze fondu : %s" % tech.peut_apprendre("fer")["raison"])
	var fondeur: Node = _partie.monde.placer_objet("four_fondeur", ici + Vector2(70, -30))
	_vider(etat, ["cuivre", "cassiterite", "malachite", "bronze"])
	etat.ajouter({"malachite": 2})
	fondeur.agir(-1)
	verifier(etat.quantite("cuivre") == 2, "avec le soufflet, deux cuivres par fournée")
	etat.ajouter({"cassiterite": 1})
	fondeur.agir(-1)
	verifier(etat.quantite("bronze") == 2, "et deux bronzes")
	verifier(tech.commencer("fer"), "le fer suit le soufflet")
	var bas: Node = _partie.monde.placer_objet("bas_fourneau", ici + Vector2(-20, 80))
	etat.ajouter({"hematite": 3})
	bas.agir(-1)
	verifier(etat.quantite("fer") >= 1, "le bas fourneau réduit le fer")
	verifier(tech.commencer("alphabet"), "du fer réduit : l'alphabet et l'Antiquité classique s'ouvrent")

	# --- la vie quotidienne : araire, pain au levain, grand bain, disque du ciel
	verifier(not tech.commencer("pain_levain"), "pas de pain au levain avant l'araire")
	verifier(tech.commencer("irrigation"), "l'irrigation suit le bronze")
	var champs: GDScript = load("res://scripts/champs.gd")
	verifier(champs.rendement(true) == champs.rendement() + 2, "un canal donne deux grains de plus par case")
	verifier(tech.commencer("araire"), "l'araire suit l'irrigation")
	verifier(champs.rendement() == 3, "avec l'araire, trois grains")
	etat.ajouter({"bronze": 4, "bois": 10, "cordelette": 4, "farine": 2, "pepite_or": 2})
	_partie.combiner({"bois": 4, "bronze": 1, "cordelette": 2}, true)
	verifier(etat.quantite("araire") == 1, "fabriquer un araire")
	verifier(tech.commencer("pain_levain"), "le pain au levain suit l'araire")
	var fournil: Node = _partie.monde.placer_objet("four_pain", ici + Vector2(130, -40))
	fournil.agir(-1)
	verifier(etat.quantite("pain") == 3 and _vus.has("pain_cuit"), "deux farines donnent trois pains")
	verifier(donnees.ressources["pain"]["aliment"]["nourriture"] * 3 > donnees.ressources["galette"]["aliment"]["nourriture"] * 2,
		"la farine nourrit mieux en pain qu'en galette")
	verifier(tech.commencer("bains"), "les bains suivent les briques")
	var bain: Node = _partie.monde.placer_objet("bains", ici + Vector2(0, 130))
	_partie.monde.placer_objet("puits", bain.position + Vector2(48, 0))      # il leur faut de l'eau
	etat.membres[0]["besoins"]["sante"] = 40.0
	bain.agir(mid)
	verifier(etat.membres[0]["besoins"]["sante"] >= 55.0, "se baigner rend de la santé")
	tech.commencer("orfevrerie")
	if tech.etat("orfevrerie") != "maitrisee":
		tech.etats["orfevrerie"]["etat"] = "eclairee"
		tech.maitriser("orfevrerie")
	var avant: float = tech.modificateur("prix_savoir")
	verifier(tech.commencer("disque_ciel") and tech.modificateur("prix_savoir") < avant, "le disque du ciel allège le prix des savoirs")
	_partie.combiner({"bronze": 2, "pepite_or": 1}, true)
	verifier(etat.quantite("disque_ciel") == 1, "incruster le disque du ciel")
