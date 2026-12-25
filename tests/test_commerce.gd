extends SceneTree
## Prix au poids (data/commerce.json ; Axel, 23/12 : « Les prix seront fixés en poids en or argent et bronze ») :
## toute offre vaut son prix, on n'enrichit personne en tournant en rond, l'or et l'argent s'obtiennent par le
## troc, et rien de rare n'est exigé sur le chemin des savoirs obligatoires.
## Usage : godot --headless --path . -s tests/test_commerce.gd

var _erreurs := 0
var _fait := false


func verifier(ok: bool, quoi: String) -> void:
	print(("ok " if ok else "ÉCHEC ") + quoi)
	if not ok:
		_erreurs += 1


func _process(_delta: float) -> bool:
	if _fait:
		return true
	_fait = true
	var d = root.get_node("Donnees")
	var c: Dictionary = d.commerce
	var valeurs: Dictionary = c["valeurs"]
	var poids: Dictionary = d.inventaire["portage"]["poids"]
	var somme := func(q: Dictionary) -> float:
		var s := 0.0
		for id in q:
			verifier(valeurs.has(id), "%s a un prix" % id)
			s += float(valeurs.get(id, 0)) * int(q[id])
		return s
	for nom in c["etals"]:
		var tire := {}
		for t in c["etals"][nom]:
			var donne: float = somme.call(t["entree"])
			var recu: float = somme.call(t["sortie"])
			verifier(donne >= recu and donne <= recu * 6.0, "%s : %s contre %s (%d g d'argent pour %d)" % [
				nom, d.texte_cout(t["entree"]), d.texte_cout(t["sortie"]), int(donne), int(recu)])
			for id in t["sortie"]:
				tire[id] = true
		verifier(tire.has("pepite_or") and tire.has("argent"), "%s : l'or et l'argent s'obtiennent par le troc" % nom)

	# le rapport des métaux vient de leur poids : 10 g d'or = 100 g d'argent = 5 kg de bronze
	var or_g: float = float(valeurs["pepite_or"]) / (float(poids["pepite_or"]) * 1000.0)
	var argent_g: float = float(valeurs["argent"]) / (float(poids["argent"]) * 1000.0)
	verifier(is_equal_approx(or_g, 10.0) and is_equal_approx(argent_g, 1.0), "l'or vaut dix fois son poids d'argent")
	for p in [["pieces", "pepite_or"], ["pieces_argent", "argent"], ["pieces_bronze", "bronze"]]:
		verifier(is_equal_approx(float(valeurs[p[0]]) / float(poids[p[0]]), float(valeurs[p[1]]) / float(poids[p[1]])),
			"%s : une pièce vaut son poids de métal" % p[0])
		for r in d.recettes:
			if r.get("produit", {}).has(p[0]):
				verifier(is_equal_approx(float(poids[p[0]]) * int(r["produit"][p[0]]), float(poids[p[1]]) * int(r["cout"][p[1]])),
					"%s : aucun métal perdu à la frappe" % r["nom"])
	verifier(d.texte_pese("pepite_or", 1) == "10 g" and d.texte_pese("bronze", 3) == "1,5 kg" and d.texte_pese("bronze", 4) == "2 kg"
		and d.texte_pese("peau", 2) == "", "le métal s'annonce au poids : %s, %s" % [d.texte_pese("pepite_or", 1), d.texte_pese("bronze", 3)])

	# la rareté de l'or et de l'argent ne ferme jamais la route : aucun savoir obligatoire n'en descend
	var rares := ["orfevrerie", "argent"]
	for but in ["alphabet", "fer", "monnaie"]:
		var id: String = but
		var libre := true
		while id != "":
			libre = libre and not (id in rares)
			var pre: Array = d.technologies_par_id[id].get("prerequis", [])
			id = str(pre[0]) if not pre.is_empty() else ""
		verifier(libre, "%s s'atteint sans or ni argent" % but)

	# le métal troqué fait découvrir comme le métal trouvé ; un villageois ne dépense pas l'or de la tribu
	for ev in [["orfevrerie", "or_troque"], ["argent", "galene_troquee"]]:
		verifier(ev[1] in d.technologies_par_id[ev[0]]["eclairee_par"], "%s se découvre aussi par le troc" % ev[0])
	for id in ["pepite_or", "argent", "bronze", "pieces"]:
		verifier(id in c["reserves_au_joueur"], "%s : dépensé par le joueur seulement" % id)

	# la fenêtre range les offres par marchandise : rien de vendu ne disparaît, un prix battu ne s'affiche plus
	var fen := load("res://scripts/fenetre_echange.gd")
	for nom in c["etals"]:
		var toutes: Array = c["etals"][nom]
		var montrees: Array = fen.sans_les_moins_bonnes(toutes)
		verifier(fen.en_vente(toutes).all(func(id): return id in fen.en_vente(montrees)), "%s : chaque marchandise garde un prix (%d offres sur %d)" % [nom, montrees.size(), toutes.size()])
	var deux_peaux := {"entree": {"peau": 2}, "sortie": {"cassiterite": 2}}
	var trois_peaux := {"entree": {"peau": 3, "pot": 1}, "sortie": {"cassiterite": 2}}
	verifier(fen.sans_les_moins_bonnes([trois_peaux, deux_peaux]) == [deux_peaux], "un prix plus cher pour la même chose est caché")
	verifier(fen.sans_les_moins_bonnes([deux_peaux, deux_peaux.duplicate(true)]).size() == 2, "deux prix égaux ne se cachent pas l'un l'autre")
	for id in ["caravane_marchande_1", "caravane_de_passage_1", "marchand_convoi", "voisin_marchand"]:
		verifier(d.objets[id]["nom"] == "marchand", "%s s'appelle « marchand » tout court (Axel, 24/12)" % id)

	print("RÉSULTAT : %d échec(s)" % _erreurs)
	quit(1 if _erreurs > 0 else 0)
	return true
