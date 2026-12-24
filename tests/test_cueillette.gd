extends SceneTree
## Cueillette (demande d'Axel du 18/12) : chaque baie, fruit, grain et légume a sa ressource,
## attribuée à sa plante ; aucun doublon ; chaque ressource sert (aliment ou fibres) et a son
## icône ; les formes cultivées ne viennent que des champs, après l'agriculture ; un coût qui
## nomme une famille (« cereales ») se paie avec ses membres ; les repas variés aident la tribu.
## Usage : godot --headless --path . -s tests/test_cueillette.gd

var E: Node
var D: Node
var echecs := 0

const CULTIVEES := ["ble_amidonnier", "orge", "lentille", "pois"]


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	D = root.get_node("Donnees")
	await process_frame
	verifier(D.erreurs.is_empty(), "données chargées sans erreur %s" % [D.erreurs])

	# --- chaque plante donne SA ressource
	var produites := {}       # ressource -> espèces qui la donnent
	var generiques := 0
	for id in D.objets:
		var o: Dictionary = D.objets[id]
		if not (o.get("categorie", "") in ["baies", "fruitier", "grain", "legume"]):
			continue
		for r in o.get("ressource", {}):
			if r in ["baies", "fruits", "noix", "cereales", "legumes", "legumineuses"]:
				generiques += 1
			if D.ressources.has(r) and D.ressources[r].has("aliment"):
				if not produites.has(r):
					produites[r] = {}
				produites[r][o.get("espece", id)] = true
	verifier(generiques == 0, "aucune plante ne donne plus de « baies » ou de « fruits » génériques")
	var partagees := []
	for r in produites:
		if produites[r].size() > 1:
			partagees.append(r)
	verifier(partagees.is_empty(), "chaque aliment vient d'une seule espèce de plante %s" % [partagees])
	verifier(produites.size() >= 50, "%d aliments différents à cueillir" % produites.size())

	# --- utilité, icône, famille ; noms sans doublon
	var noms := {}
	var sans_usage := []
	var sans_icone := []
	for r in D.ressources:
		var nom: String = D.ressources[r].get("nom", r)
		if noms.has(nom):
			verifier(false, "nom en double : %s" % nom)
		noms[nom] = true
	for r in produites:
		if int(D.ressources[r]["aliment"].get("nourriture", 0)) <= 0:
			sans_usage.append(r)
		if not ResourceLoader.exists("res://assets/" + D.icone_ressource(r)):
			sans_icone.append(r)
		if D.famille(r) == "" or not D.ressources.has(D.famille(r)):
			verifier(false, "%s : famille « %s » inconnue" % [r, D.famille(r)])
	verifier(sans_usage.is_empty(), "chaque aliment nourrit %s" % [sans_usage])
	verifier(sans_icone.is_empty(), "chaque aliment a son icône %s" % [sans_icone])

	# --- ordre chronologique : le cultivé ne pousse pas dans la nature
	var sauvage_cultive := []
	for id in D.objets:
		for r in D.objets[id].get("ressource", {}):
			if r in CULTIVEES:
				sauvage_cultive.append(id)
	verifier(sauvage_cultive.is_empty(), "aucune plante sauvage ne donne de blé, d'orge, de lentilles ou de pois cultivés %s" % [sauvage_cultive])
	var champ: Dictionary = D.objets["champ"]["camp"]["transformations"][0]["sortie"]
	verifier(champ.has("ble_amidonnier") and champ.has("orge"), "le champ donne du blé amidonnier et de l'orge")
	verifier(D.objets.has("champ_legumes"), "champ de lentilles et de pois")
	var t: Dictionary = D.technologies_par_id["legumineuses"]
	verifier("agriculture" in t["prerequis"] and int(t["il_y_a_ans"]) < int(D.technologies_par_id["agriculture"]["il_y_a_ans"]),
		"les légumineuses se cultivent après l'agriculture (%d ans)" % int(t["il_y_a_ans"]))

	# --- biomes réalistes : la carte en a pour chacun de ses biomes
	for b in ["plaine", "foret", "savane", "desert", "marais", "toundra"]:
		var n := 0
		for id in D.objets:
			var o: Dictionary = D.objets[id]
			if o.get("categorie", "") in ["baies", "fruitier", "grain", "legume"] and b in o.get("biomes", []):
				n += 1
		verifier(n >= 2, "%s : %d plantes à cueillir" % [b, n])

	# --- familles dans les coûts
	E.nouvelle_partie(3)
	E.en_cours = false
	E.inventaire.clear()
	E.ajouter({"orge_sauvage": 3, "engrain_sauvage": 2})
	verifier(E.possede({"cereales": 4}), "4 céréales : l'orge et l'engrain sauvages comptent")
	E.retirer({"cereales": 4})
	verifier(E.disponible("cereales") == 1, "payées avec les membres de la famille (reste %d)" % E.disponible("cereales"))
	verifier(not E.possede({"cereales": 2}), "on ne paie pas plus que le stock")

	# --- repas variés
	var tr: Dictionary = E._tribu()
	while E.membres.size() < 3:
		E.ajouter_membre(25.0)
	E.eau_accessible = true
	E.signaler(tr["evenement_camp"])
	E.temps_jeu = float(tr["duree_jour_s"])
	E._journee()
	E.inventaire.clear()
	E.ajouter({"mure": 40})
	E.temps_jeu = float(tr["duree_jour_s"]) * 2
	E._journee()
	verifier(float(E.dernier_bilan.get("bonus_varie", 0)) == 0.0, "une seule sorte d'aliment : pas de bonus de variété")
	E.ajouter({"pomme": 10, "noisette": 10, "racine_massette": 10, "myrtille": 10})
	E.temps_jeu = float(tr["duree_jour_s"]) * 3
	E._journee()
	verifier(int(E.dernier_bilan.get("sortes", 0)) >= 3 and float(E.dernier_bilan.get("bonus_varie", 0)) > 0.0,
		"repas variés (%d sortes) : la tribu va mieux (+%.0f)" % [int(E.dernier_bilan.get("sortes", 0)), float(E.dernier_bilan.get("bonus_varie", 0))])
	# conservation : les noisettes ne se gâtent pas en trois jours, les mûres si
	E.inventaire.clear()
	E.ajouter({"noisette": 20, "mure": 20})
	E.camp_effets = {"places": 10, "conserve": []}
	E.vieillir_vivres(load("res://scripts/conservation.gd").jours("mure") + 0.1)
	verifier(E.quantite("noisette") == 20 and E.quantite("mure") < 20, "les mûres se gâtent, pas les noisettes")

	# --- repas d'une autre sorte avant le feu
	E.nouvelle_partie(4)
	E.inventaire.clear()
	E.ajouter({"chataigne": 3, "noisette": 3})
	var id0: int = E.membres[0]["id"]
	var a: String = E.manger(id0)
	var b: String = E.manger(id0)
	verifier(a != b, "deux repas de suite : on change de sorte (%s puis %s)" % [a, b])

	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
