extends SceneTree
## Artisanat (20 recettes du 17/12) joué dans une vraie partie : chaque nouvelle recette se fabrique
## à l'atelier une fois son savoir atteint ; les outils équipés accélèrent le geste et augmentent la
## récolte (seulement équipés) ; filet ou hameçon remplacent le harpon pour pêcher ; un buisson
## dépouillé de ses baies donne encore des branches ; un collier offert décide un inconnu ; l'abri
## se dresse avec des branches et des feuilles.
## Usage : godot --headless --path . -s tests/test_artisanat.gd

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


func _jouer() -> void:
	for i in 30:
		await process_frame
	var m: Node = p.monde
	var h: Node = p.humain
	var x: float = h.position.x
	# --- toutes les nouvelles recettes se fabriquent sur la peau, une fois leur savoir atteint
	var f := FileAccess.open("res://data/recettes/artisanat.json", FileAccess.READ)
	var recettes: Array = JSON.parse_string(f.get_as_text())["recettes"]
	m.placer_objet("feu_camp", x + 8.0)
	for r in recettes:
		var req: Dictionary = r.get("requiert", {})
		verifier(p.combiner(r["cout"], true)["resultat"] != "reussi" or req.is_empty(), "%s : introuvable sans son savoir" % r["id"])
		if req.has("technologie"):
			T.etats[req["technologie"]]["etat"] = "maitrisee"
		E.ajouter(r["cout"])
		var res: Dictionary = p.combiner(r["cout"], true)
		verifier(res["resultat"] == "reussi" and res["recette"]["id"] == r["id"], "%s : se fabrique (%s)" % [r["id"], res["resultat"]])
		for id in r.get("produit", {}):
			verifier(E.quantite(id) >= 1, "%s : produit %s reçu" % [r["id"], id])
		if r.has("place_objet"):
			verifier(m.objet_id_proche(r["place_objet"], h.position.x, 60.0) != null, "%s : %s posé au camp" % [r["id"], r["place_objet"]])
	# --- outils équipés : plus vite, plus de récolte ; au sac, ils ne servent à rien
	var chene: Node = m.placer_objet("chene_1", x + 30.0)
	E.equipement.clear()
	var d0: float = chene.duree_usage()
	verifier(is_equal_approx(d0, float(chene.def["duree_usage"])), "outils au sac : abattage normal")
	E.equiper("hache_polie")
	verifier(chene.duree_usage() < d0 * 0.5, "hache polie équipée : abattage bien plus rapide")
	verifier(int(chene._recolte().get("bois", 0)) > int(chene.def["ressource"]["bois"]), "hache polie : plus de bois")
	verifier(int(chene._recolte().get("feuilles", 0)) >= 2, "un feuillu abattu donne des feuilles")
	var lapin: Node = m.placer_objet("lapin", x + 40.0)
	var v0 := int(lapin.def["ressource"]["viande_crue"])
	E.equipement.clear()
	verifier(int(lapin._recolte()["viande_crue"]) == v0, "sans arme équipée : récolte de base")
	E.equiper("lance")
	verifier(int(lapin._recolte()["viande_crue"]) == v0 + 2, "lance équipée : +2 viandes")
	E.equiper("racloir")
	verifier(int(lapin._recolte().get("peau", 0)) == int(lapin.def["ressource"]["peau"]) + 1, "racloir à la ceinture : +1 peau")
	# --- pêcher au filet sans harpon
	T.etats["peche"]["etat"] = "maitrisee"
	var poisson: Node = m.placer_objet("poisson", x + 50.0)
	E.equipement.clear()
	E.inventaire.erase("harpon")
	verifier(not poisson.verifier()["ok"], "sans harpon ni filet, on ne pêche pas")
	E.equiper("filet")
	verifier(poisson.verifier()["ok"], "le filet équipé remplace le harpon")
	verifier(int(poisson._recolte().get("poisson_cru", 0)) == 3 * int(poisson.def["ressource"]["poisson_cru"]), "filet : trois fois plus de poissons")
	# --- buisson dépouillé : des branches
	var ronce: Node = m.placer_objet("ronce_1", x + 60.0)
	ronce._epuiser(true)
	verifier(ronce.est_interactif() and ronce.restes == 1, "buisson sans baies : on peut encore y prendre des branches")
	var bois0: int = E.quantite("bois")
	ronce.agir(0)
	verifier(E.quantite("bois") == bois0 + 1 and not ronce.est_interactif(), "les branches ramassées, il ne reste rien")
	# --- collier offert à un inconnu
	var r_min: float = D.population["rencontre"]["besoins_min"]
	D.population["rencontre"]["besoins_min"] = 1000.0
	var n0: int = E.membres.size()
	var inconnu: Node = m.placer_objet("etranger", x + 70.0)
	E.inventaire.erase("collier")
	inconnu._recruter()
	verifier(E.membres.size() == n0, "camp mal en point, sans cadeau : l'inconnu repart")
	E.ajouter({"collier": 1})
	inconnu._recruter()
	verifier(E.membres.size() == n0 + 1 and E.quantite("collier") == 0, "le collier offert le décide à rejoindre la tribu")
	D.population["rencontre"]["besoins_min"] = r_min
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(echecs)
