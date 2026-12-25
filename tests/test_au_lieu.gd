extends SceneTree
## Ce qui demande un bâtiment ou un feu se fait dans sa fenêtre, plus à l'atelier (demande d'Axel, 23/12) :
## le cuir au cadre à tanner, les repas et les pots au feu, le bronze coulé au four, le fer au bas fourneau.
## Usage : godot --headless --path . -s tests/test_au_lieu.gd

var p: Node
var E: Node
var T: Node
var D: Node
var _echecs := 0


func verifier(ok: bool, texte: String) -> void:
	print(("ok   " if ok else "ÉCHEC ") + texte)
	if not ok:
		_echecs += 1


func _initialize() -> void:
	_jouer.call_deferred()


func _images(n := 3) -> void:
	for i in n:
		await process_frame


func _poste() -> Node:
	return p.hud._panneau.find_child("Poste", true, false) if p.hud._panneau else null


func _choisir(f: Node, recette: String) -> int:
	var o: Array = f._options()
	for i in o.size():
		if o[i].get("recette", "") == recette:
			return i
	return -1


func _toucher(o: Node) -> void:
	p.humain.annuler()
	p.toucher_monde(o.position + Vector2(0, -4))
	for i in 90:
		await process_frame
		if p.hud._panneau != null:
			break


func _jouer() -> void:
	await process_frame
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_au_lieu.json"
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	await _images()
	p.nouvelle_partie(2)
	await _images(5)
	p.hud.fermer_panneau()
	_donnees()
	await _feu()
	await _cadre()
	await _guide()
	print("RÉUSSI" if _echecs == 0 else "ÉCHOUÉ")
	quit(0 if _echecs == 0 else 1)


## Aucune recette d'atelier ne demande un bâtiment ; chacune a un bâtiment qui la montre et une phrase qui y mène.
func _donnees() -> void:
	for r in D.recettes:
		var lieu: String = D.lieu_de_fabrication(r)
		if lieu == "":
			continue
		verifier(p.hors_atelier(r) and r in D.recettes_du_lieu(D.objets[lieu]) and D.ou_fabriquer(r) != "", "%s : %s" % [r["id"], D.ou_fabriquer(r)])
	verifier(not D.recettes.any(func(r): return r.get("produit", {}).has("cuir")), "aucune recette d'atelier ne donne du cuir")
	verifier(not D.recettes.any(func(r): return r["id"] == "batir_cadre_tanner" and (r["cout"].has("cuir") or r.get("camp_seulement", false))),
		"le cadre se dresse sans cuir, et même avant le feu de la tribu")


func _feu() -> void:
	T.maitriser("maitrise_feu")
	p.hud.fermer_panneau()
	E.inventaire.clear()
	E.ajouter({"viande_crue": 2, "bois": 1})
	verifier(p.choix_possibles({"viande_crue": 1}).is_empty(), "la viande ne se cuit plus à l'atelier")
	var r: Dictionary = p.combiner({"viande_crue": 1}, true)
	verifier(r["resultat"] == "lieu" and r["raison"] == "Touche un feu allumé" and E.quantite("viande_crue") == 2, "posée sur la peau, elle dit où aller : « %s »" % r.get("raison", ""))
	var feu: Node = p.monde.placer_objet("feu_camp", p.humain.position + Vector2(22, 4))
	await _images()
	# le bouton main nourrit le feu aussitôt, sans fenêtre
	var vie: float = feu.vie
	p.hud._selection = feu
	p.hud._agir()
	for i in 240:
		await process_frame
		if E.quantite("bois") == 0 and not p.humain.occupe():
			break
	verifier(p.hud._panneau == null and E.quantite("bois") == 0 and feu.vie > vie, "le bouton main met du bois au feu, sans fenêtre")
	# le toucher ouvre sa fenêtre, même sans bois au sac
	await _toucher(feu)
	verifier(p.hud._panneau_nom == "poste" and p.hud._panneau != null, "toucher le feu ouvre sa fenêtre")
	await _images()
	var f := _poste()
	verifier(f != null and _choisir(f, "cuire_viande") >= 0 and _choisir(f, "durcir_epieu") >= 0 and _choisir(f, "cuire_pot") < 0,
		"elle montre ce qu'on sait faire au feu, pas le pot encore inconnu")
	if f:
		f._choix = _choisir(f, "cuire_viande")
		f.lancer(2)
		for i in 600:
			await process_frame
			if not f._en_cours:
				break
		verifier(E.quantite("viande_cuite") == 2 and E.quantite("viande_crue") == 0 and E.recette_connue("cuire_viande"), "deux viandes cuites, la recette notée au livre")
		E.ajouter({"bois": 1})
		vie = feu.vie
		f.find_child("Geste", true, false).pressed.emit()
		verifier(E.quantite("bois") == 0 and feu.vie > vie and p.hud._panneau != null, "« Nourrir » met du bois, la fenêtre reste ouverte")
	p.hud.fermer_panneau()
	# éteint : il se rallume d'abord, d'un toucher
	feu.eteint = true
	feu._maj_eteint()
	verifier(not feu.est_poste(), "un feu éteint ne cuit rien")
	E.ajouter({"bois": 2})
	await _toucher(feu)
	for i in 240:
		await process_frame
		if not feu.eteint:
			break
	verifier(not feu.eteint and p.hud._panneau == null, "éteint, un toucher le rallume")
	p.monde.retirer_objet(feu)
	await _images()


func _cadre() -> void:
	T.maitriser("travail_peaux")
	p.hud.fermer_panneau()
	E.inventaire.clear()
	E.ajouter({"peau": 1, "racloir": 1})
	p.monde.placer_objet("feu_tribu", p.humain.position + Vector2(-30, 0))
	verifier(p.combiner({"peau": 1}, true)["resultat"] == "rate" and E.quantite("cuir") == 0, "près du feu, une peau ne devient plus du cuir")
	var cadre: Node = p.monde.placer_objet("cadre_tanner", p.humain.position + Vector2(24, 4))
	await _images()
	await _toucher(cadre)
	await _images()
	var f := _poste()
	verifier(f != null, "toucher le cadre ouvre sa fenêtre")
	if f:
		f.lancer(1)
		for i in 600:
			await process_frame
			if not f._en_cours:
				break
		verifier(E.quantite("cuir") == 1 and E.quantite("peau") == 0, "au cadre, la peau devient du cuir")
	p.hud.fermer_panneau()
	# sans peau, la fenêtre s'ouvre quand même et dit ce qui manque
	await _toucher(cadre)
	await _images()
	f = _poste()
	verifier(f != null and "peau" in f._etat.text, "sans peau : « %s »" % (f._etat.text if f else ""))
	p.hud.fermer_panneau()
	p.monde.retirer_objet(cadre)
	await _images()


func _guide() -> void:
	var g: Node = p.hud.guide
	E.ajouter({"peau": 3, "bois": 4, "viande_crue": 1})
	verifier(g._cible_ressource("cuir", 0) == {"ui": "camp"}, "il manque du cuir, pas de cadre : la main montre Bâtiments (%s)" % g._cible_ressource("cuir", 0))
	var c: Dictionary = g._cible_evenement("repas_cuisine")
	verifier(c.has("objet") and c["objet"].def["id"] == "feu_tribu", "de la viande au sac : la main montre le feu (%s)" % c)
	p.hud.ouvrir_ressource("cuir")
	await _images(5)
	verifier(load("res://scripts/repertoire.gd").facons("cuir")[0].get("objet", "") == "cadre_tanner", "au livre, le cuir vient du cadre à tanner")
	p.hud.fermer_panneau()
