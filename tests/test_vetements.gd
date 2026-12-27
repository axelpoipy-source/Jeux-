extends SceneTree
## De vraies choses à porter à chaque emplacement (demande d'Axel, 24/12) : gourde où l'on boit,
## couvre-chefs qui se voient, vêtements d'époque, effets des parures et des lunettes, métier à tisser.
## Usage : godot --headless --path . -s tests/test_vetements.gd

const TISSES := ["bonnet_laine", "tunique_laine", "tunique_carreaux", "manteau_laine", "chiton", "manteau_drape", "cotte", "chaperon"]

var echecs := 0
var p: Node
var E: Node
var D: Node


func _initialize() -> void:
	_tout.call_deferred()


func verifier(ok: bool, quoi: String) -> void:
	print(("  ok " if ok else "ÉCHEC ") + quoi)
	if not ok:
		echecs += 1


func _images(n := 6) -> void:
	for i in n:
		await process_frame


func _tout() -> void:
	E = root.get_node("Etat")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://test_vetements.json"
	E.effacer_sauvegarde()
	_donnees()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	await _images(3)
	p.nouvelle_partie(7)
	await _images(5)
	p.hud.fermer_panneau()
	_gourde()
	await _barre()
	await _coiffes()
	_parures()
	_sauvegarde()
	_invite()
	E.effacer_sauvegarde()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d échec(s)" % echecs)
	quit(1 if echecs else 0)


func _nu() -> void:
	E.inventaire.clear()
	E.equipement.clear()
	E.tenue.clear()
	E.gourde = {}


## Rien ne se porte pour rien : chaque chose à porter fait quelque chose, et se fabrique.
func _donnees() -> void:
	var faites := {}
	for r in D.recettes:
		for q in r.get("produit", {}):
			faites[q] = r
	for id in D.ressources:
		var r: Dictionary = D.ressources[id]
		if not r.has("se_porte"):
			continue
		verifier(r.has("vetement") or r.has("gourde") or r.has("porte") or r.has("outil"), "%s : le porter sert à quelque chose" % id)
		verifier(faites.has(id), "%s se fabrique" % id)
	for id in TISSES:
		verifier(str(faites.get(id, {}).get("pres_de", "")) == "metier_tisser", "%s se tisse au métier" % id)
	for id in D.coiffes["coiffes"]:
		if D.regne["titres"].any(func(t): return t.get("coiffe", "") == id):      # la couronne ne se fabrique pas
			verifier(D.texture(str(D.coiffes["coiffes"][id])) != null, "%s se voit sur la tête du souverain" % id)
			continue
		if D.espionnage["chez_nous"]["coiffe"] == id:      # celui de l'espion ne se porte pas
			continue
		if id.begins_with("panache_"):      # gagné au feu par une escouade (data/armee.json), jamais fabriqué
			continue
		var tete: bool = str(D.ressources[id].get("se_porte", "")) == "tete" or D.armee["pieces"].get(id, {}).get("place", "") in ["tete", "corps"]
		verifier(tete and D.texture(str(D.coiffes["coiffes"][id])) != null, "%s se voit sur la tête" % id)


func _gourde() -> void:
	_nu()
	var m: Dictionary = E.membres[0]
	verifier(not E.boire_gourde(), "sans gourde, rien à boire")
	E.ajouter({"gourde_peau": 1})
	verifier(E.gourde_portee() == "gourde_peau" and E.gorgees() == 0, "la gourde faite se pend au cou, vide")
	m["besoins"]["eau"] = 20.0
	verifier(not E.boire_gourde() and m["besoins"]["eau"] == 20.0, "vide, elle ne désaltère pas")
	E.remplir_gourde(int(m["id"]))
	verifier(E.gorgees() == 3, "boire à la rivière la remplit")
	verifier(E.boire_gourde() and m["besoins"]["eau"] > 40.0 and E.gorgees() == 2, "une gorgée désaltère et se compte")
	verifier(E.allure_gourde() > 1.0, "désaltéré, le pas est plus vif")
	E.temps_jeu += 1000.0
	verifier(E.allure_gourde() == 1.0, "puis il redevient le pas de tous les jours")
	E.gourde["vif"] = E.temps_jeu + 30.0
	m["besoins"]["eau"] = float(D.besoin("eau")["max"])
	verifier(not E.boire_gourde() and E.gorgees() == 2, "sans soif, l'eau n'est pas gâchée")
	E.ajouter({"gourde_terre": 1})
	E.porter("gourde_terre")
	verifier(E.gorgees() == 2, "l'eau suit quand on change de gourde")
	E.remplir_gourde(int(m["id"]))
	verifier(E.gorgees() == 5, "la gourde de terre cuite en tient davantage")
	E.porter("gourde_peau")
	verifier(E.gorgees() == 3, "la petite n'en garde que ce qu'elle tient")


func _barre() -> void:
	E.membres[0]["besoins"]["eau"] = 20.0
	E.gourde = {"gorgees": 2}
	await _images(4)
	p.hud.boire()
	verifier(E.gorgees() == 1 and E.membres[0]["besoins"]["eau"] > 40.0, "la case de la barre et la touche font boire")
	verifier(InputMap.has_action("boire") and not InputMap.action_get_events("boire").is_empty(), "une touche y est liée")


func _coiffes() -> void:
	while p.monde.heros.occupe():        # il finit sa gorgée avant de se changer
		await process_frame
	for id in D.coiffes["coiffes"]:
		if not D.ressources.has(id):         # la couronne : tests/test_regne.gd
			continue
		if not D.ressources[id].has("se_porte"):
			continue                     # le casque et la cuirasse des soldats (data/armee.json)
		_nu()
		E.ajouter({id: 1})
		E.porter(id)
		await _images(8)
		var c: Node = p.monde.heros.sprite.get_node_or_null("Coiffe")
		verifier(c != null and c.visible, "%s posé sur la tête du héros" % id)
	E.enlever("tete")
	await _images(8)
	verifier(p.monde.heros.sprite.get_node_or_null("Coiffe") == null, "ôté, on ne le voit plus")


func _parures() -> void:
	_nu()
	var avant: float = E.modificateur_porte("prix_savoir")
	E.ajouter({"lunettes": 1})
	E.porter("lunettes")
	verifier(avant == 1.0 and E.modificateur_porte("prix_savoir") < 1.0, "les lunettes portées allègent le prix des savoirs")
	verifier(E.parure_portee() == 0.0, "sans collier, pas de fierté")
	E.ajouter({"collier": 1})
	E.porter("collier")
	verifier(E.parure_portee() == 1.0, "le collier porté compte chaque jour")
	E.enlever("cou")
	verifier(E.parure_portee() == 0.0, "au sac, il ne compte pas")


func _sauvegarde() -> void:
	_nu()
	E.ajouter({"gourde_peau": 1})
	E.gourde = {"gorgees": 2}
	var d: Dictionary = JSON.parse_string(JSON.stringify(E.vers_dict()))
	E.gourde = {}
	E.depuis_dict(d)
	verifier(E.gorgees() == 2, "l'eau de la gourde survit à la sauvegarde")
	d.erase("gourde")
	E.depuis_dict(d)
	verifier(E.gorgees() == 0, "une partie d'avant s'ouvre, gourde vide")


func _invite() -> void:
	E.gourde = {"gorgees": 1}
	E.membres.append(E.membres[0].duplicate(true))
	E.membres[-1]["id"] = 900
	E.au_nom_de(900, false, func():
		E.ajouter({"gourde_terre": 1, "chapeau_tresse": 1})
		E.remplir_gourde(900))
	verifier(E.gorgees() == 1 and int(E.sacs[900]["gourde"]["gorgees"]) == 5, "chacun a l'eau de sa propre gourde")
	verifier(E.coiffe_portee(E.membres[-1]) == "chapeau_tresse" and E.coiffe_portee(E.membres[0]) == "", "chacun son chapeau")
	verifier(int(E.vers_dict_pour(900)["gourde"]["gorgees"]) == 5, "l'hôte envoie à l'invité l'eau de sa gourde")
