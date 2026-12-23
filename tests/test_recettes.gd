extends SceneTree
## Atelier et livre de recettes, joués dans une vraie partie : au départ le livre est vide ;
## poser au sol une mauvaise combinaison ne fait rien et ne coûte rien ; les bonnes ressources en
## mauvaise quantité donnent un indice ; la bonne combinaison fabrique et note la recette ; une
## combinaison juste mais au mauvais endroit (cuire loin du feu) est notée sans être faite ; une
## recette d'un savoir pas encore atteint ne se trouve pas ; le livre tourne ses pages ; tout
## survit à la sauvegarde. Vérifie aussi que chaque aspect « au_sol » des données existe.
## Usage : godot --headless --path . -s tests/test_recettes.gd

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


func ids(liste: Array) -> Array:
	return liste.map(func(r): return r["id"])


func attendre_geste() -> void:
	await process_frame
	await process_frame
	while p.humain.occupe():
		await process_frame


## Un objet = un seul dessin : celui du livre et du sac est tiré de la pièce de la peau. Une pièce redessinée
## sans relancer outils/dessins_objets.py se voit ici (« dessin » n'est plus dans la pièce), et deux objets
## différents ne partagent jamais le même dessin.
func _dessins_accordes() -> void:
	var vus := {}
	for id in D.ressources:
		var r: Dictionary = D.ressources[id]
		if r.get("au_sol", []).is_empty():
			continue
		var peau: Image = D.image_art(r["au_sol"][0])
		var livre: Image = D.image_art(r["dessin"])
		livre = livre.get_region(livre.get_used_rect())
		var coin := peau.get_used_rect().position
		var ecarts := 0
		for y in livre.get_height():
			for x in livre.get_width():
				var c := livre.get_pixel(x, y)
				if c.a > 0.5 and not c.is_equal_approx(peau.get_pixelv(coin + Vector2i(x, y))):
					ecarts += 1
		if ecarts > 0 or not r.has("dessin_sac"):
			verifier(false, "%s : le livre montre le dessin de la peau (relancer outils/dessins_objets.py)" % id)
		var cle := Marshalls.raw_to_base64(livre.get_data()).md5_text()
		if vus.has(cle):
			verifier(false, "%s et %s ont le même dessin" % [id, vus[cle]])
		vus[cle] = id
	verifier(vus.size() > 100, "peau, livre et sac montrent le même dessin (%d objets)" % vus.size())


func _jouer() -> void:
	for i in 30:
		await process_frame
	for id in D.ressources:
		for chemin in D.ressources[id].get("au_sol", []):
			verifier(ResourceLoader.exists("res://assets/" + chemin), "%s : aspect au sol présent (%s)" % [id, chemin])
	_dessins_accordes()
	E.inventaire.clear()
	E.recettes_connues.clear()
	verifier(p.recettes_visibles().is_empty(), "au départ, le livre de recettes est vide")
	E.ajouter({"bois": 5, "silex": 2, "viande_crue": 1, "peau": 1, "allume_feu": 1})
	var notees := []
	E.recette_decouverte.connect(func(id): notees.append(id))
	verifier(p.combiner({"bois": 1, "peau": 1})["resultat"] == "rate", "mauvaise combinaison : rien ne se passe")
	verifier(E.quantite("bois") == 5 and E.quantite("peau") == 1, "… et les ressources restent au joueur")
	verifier(p.combiner({"bois": 3, "allume_feu": 1})["resultat"] == "rate", "sans savoir, pas de feu (tout passe par l'arbre)")
	verifier(E.quantite("bois") == 5, "… rien n'est consommé")
	T.etats["taille_silex"]["etat"] = "en_apprentissage"
	T.etats["maitrise_feu"]["etat"] = "en_apprentissage"
	verifier(p.combiner({"bois": 2, "allume_feu": 1})["resultat"] == "proche", "bonnes ressources, mauvaises quantités : indice")
	verifier(p.combiner({"bois": 9, "allume_feu": 1})["resultat"] == "manque", "on ne pose pas ce qu'on n'a pas")
	var r: Dictionary = p.combiner({"bois": 3, "allume_feu": 1})
	verifier(r["resultat"] == "lieu" and "kit" in str(r.get("raison", "")), "sans kit d'allumage, pas d'étincelle (%s)" % r.get("raison", ""))
	verifier(E.quantite("bois") == 5 and E.quantite("allume_feu") == 1, "… rien n'est consommé")
	E.ajouter({"kit_allumage": 1})
	r = p.combiner({"bois": 3, "allume_feu": 1})
	verifier(r["resultat"] == "reussi" and r["recette"]["id"] == "allumer_feu", "bois ×3 + allume-feu, kit au sac : un feu")
	await attendre_geste()
	verifier(E.quantite("bois") == 2 and E.quantite("allume_feu") == 0 and E.quantite("kit_allumage") == 1, "la réussite consomme bois et allume-feu, pas le kit")
	verifier("allumer_feu" in ids(p.recettes_visibles()) and "allumer_feu" in notees, "le feu est noté dans le livre")
	verifier(E.astuces_vues.has("recettes"), "l'astuce « Recettes » est rangée dans le carnet")
	E.verifier_intuitions()        # la viande crue au sac donne aussi l'idée de la cuire : notée avant
	E.recettes_connues.erase("tailler_eclat")
	E.decouvrir_recette("tailler_eclat")
	var ordre: Array = ids(p.recettes_visibles())
	verifier(ordre[0] == "tailler_eclat" and ordre.find("allumer_feu") > 0, "la dernière recette trouvée ouvre le livre (%s)" % str(ordre))
	verifier(p.hud._double_livre == 0, "… le livre s'ouvrira sur la première double page")
	p.humain.placer(p.humain.position.x + 900.0)
	r = p.combiner({"viande_crue": 1})
	verifier(r["resultat"] == "lieu", "viande loin du feu : bonne idée, mauvais endroit")
	verifier(E.recette_connue("cuire_viande") and E.quantite("viande_crue") == 1, "… notée sans rien consommer")
	E.ajouter({"cuir": 2, "os": 1})
	verifier(p.combiner({"cuir": 2, "os": 1})["resultat"] == "rate", "couture sans le savoir : impossible (chronologie)")
	verifier(p.recette_exacte({"cuir": 2, "os": 1}).is_empty(), "sans le savoir, la peau n'annonce rien")
	T.etats["aiguille_os"]["etat"] = "en_apprentissage"
	verifier(p.recette_exacte({"cuir": 2, "os": 1}).get("id", "") == "coudre_vetement_chaud", "avec le savoir, la peau l'annonce")
	verifier(p.combiner({"cuir": 2, "os": 1})["resultat"] == "reussi", "avec le savoir, la couture se trouve")
	await attendre_geste()
	var d: Dictionary = E.vers_dict()
	E.recettes_connues.clear()
	E.depuis_dict(d)
	verifier(E.recette_connue("allumer_feu") and E.recette_connue("coudre_vetement_chaud"), "le livre survit à la sauvegarde")
	# interface : l'atelier pose au sol, le livre tourne ses pages
	p.hud.basculer("fabriquer")
	await process_frame
	await process_frame
	var at: Node = p.hud._panneau.find_child("Atelier", true, false)
	verifier(at != null, "l'atelier s'ouvre")
	verifier(at._peau.texture != null and at._betes.size() >= 1, "une peau de bête sur la litière, des petites bêtes s'y promènent")
	var pos0: Vector2 = at._betes[0]["pos"]
	at._process(0.5)
	verifier(at._betes[0]["pos"] != pos0 or at._betes[0]["etat"] == "cache", "les petites bêtes bougent")
	at.poser("bois", 1, Vector2(0.2, 0.3))
	at.poser("bois")
	verifier(int(at.compte().get("bois", 0)) == 2 and at.reste("bois") == 0, "deux bois posés sur la peau")
	verifier(p.hud.pieces_atelier[0]["pos"] == Vector2(0.2, 0.3), "le bois est posé là où on l'a lâché")
	at.deplacer(0, Vector2(0.7, 0.6))
	verifier(p.hud.pieces_atelier[-1]["pos"] == Vector2(0.7, 0.6) and at.compte()["bois"] == 2, "on redéplace une pièce librement")
	at.poser("bois")
	verifier(at.compte()["bois"] == 2, "on ne pose pas plus qu'on n'a")
	at.reprendre_piece(0)
	verifier(int(at.compte().get("bois", 0)) == 1, "toucher une pièce la reprend")
	at.vider()
	# la fabrication se fait sur la peau : la fenêtre reste ouverte et le produit y apparaît
	var eclat: Dictionary = {}
	for rr in D.recettes:
		if rr["id"] == "tailler_eclat":
			eclat = rr
	var req: Dictionary = eclat.get("requiert", {})
	if req.has("technologie"):
		T.etats[req["technologie"]]["etat"] = req["etats"][0]
	E.ajouter({"silex": 1})
	var eclats_avant: int = E.quantite("eclat")
	# aperçu : les bonnes pièces sur la peau montrent « ? » avant la découverte, l'icône après
	E.recettes_connues.erase("tailler_eclat")
	at.poser("silex", 1, Vector2(0.4, 0.5))
	var c: Dictionary = {}
	for k in 20:
		c = at._cachette()
		if c["cache"]:
			break
	verifier(c["cache"] and c["cible"].distance_to(at._piles.position + at._piles.get_child(at._piles.get_child_count() - 1).position + at.PIECE / 2) < 1.0, "une petite bête peut aller se cacher sous une pièce posée")
	var case0: Node = at._choix.get_child(0) if at._choix.get_child_count() > 0 else null
	verifier(at._choix.get_child_count() == 1 and case0.has_node("Inconnu") and not case0.has_node("Icone"), "pile la bonne combinaison, pas encore trouvée : un « ? »")
	E.decouvrir_recette("tailler_eclat")
	at.maj()
	case0 = at._choix.get_child(0) if at._choix.get_child_count() > 0 else null
	verifier(case0 != null and not case0.has_node("Inconnu") and case0.has_node("Icone"), "déjà dans le livre : l'icône de l'objet")
	at.poser("bois")
	verifier(at.choix.size() >= 1 and not at.choix[0]["exacte"] and at.choix[0]["recette"]["id"] == "tailler_eclat",
		"une pièce de trop : la recette du livre reste proposée, en case pâle (elle ne prend qu'une partie)")
	at.reprendre("bois")
	at.combiner()
	await create_timer(0.8, true).timeout
	verifier(p.hud._panneau != null and p.hud._panneau.find_child("Atelier", true, false) == at, "fabriquer à l'atelier ne ferme pas la fenêtre")
	verifier(not p.humain.occupe() and E.quantite("eclat") == eclats_avant + 1, "le produit est fait tout de suite, sans geste dans le monde")
	verifier(int(at.compte().get("eclat", 0)) == 1 and int(at.compte().get("silex", 0)) == 0, "l'éclat apparaît sur la peau à la place du silex")
	at.vider()
	# plusieurs d'un coup (Axel, 20/12) : 4 silex bruts posés -> une case « ×4 » qui en taille 4
	E.ajouter({"silex": 4, "bois": 1})
	eclats_avant = E.quantite("eclat")
	at.poser("silex", 4)
	verifier(at.choix.size() >= 1 and at.choix[0]["exacte"] and int(at.choix[0]["fois"]) == 4, "4 silex sur la peau : on propose d'en tailler 4")
	var fois: Node = at._choix.get_child(0).get_node_or_null("Fois")
	verifier(fois != null and fois.text == "×4", "la case affiche ×4")
	at.combiner(0)
	await create_timer(0.8, true).timeout
	verifier(E.quantite("eclat") == eclats_avant + 4, "4 éclats d'un coup")
	if not is_instance_valid(at):
		# quatre éclats peuvent achever l'apprentissage : la fiche de savoir s'ouvre à la place
		print("  (la fiche de savoir s'est ouverte : on rouvre l'atelier)")
		p.hud.fermer_panneau()
		p.hud.basculer("fabriquer")
		await process_frame
		await process_frame
		at = p.hud._panneau.find_child("Atelier", true, false)
	else:
		verifier(int(at.compte().get("eclat", 0)) == 4, "les 4 éclats apparaissent sur la peau")
	at.vider()
	# un choix qui ne prend qu'une partie des pièces : le reste reste sur la peau
	E.ajouter({"silex": 2})
	eclats_avant = E.quantite("eclat")
	at.poser("silex", 2)
	at.poser("bois", 1)
	verifier(at.choix.size() >= 1 and int(at.choix[0]["fois"]) == 2 and not at.choix[0]["exacte"], "2 silex et 1 bois : 2 éclats proposés")
	at.combiner(0)
	await create_timer(0.8, true).timeout
	verifier(E.quantite("eclat") == eclats_avant + 2 and int(at.compte().get("bois", 0)) == 1 and int(at.compte().get("silex", 0)) == 0,
		"les 2 silex deviennent 2 éclats, le bois reste sur la peau")
	at.vider()
	p.hud.ouvrir_livre()
	await process_frame
	await process_frame
	var livre: Node = p.hud._panneau.find_child("Livre", true, false)
	verifier(livre != null and livre.chapitre == "matieres" and "tailler_eclat" in ids(livre.recettes), "le livre s'ouvre au chapitre de la dernière trouvaille (%s)" % livre.chapitre)
	livre.aller_au_chapitre("")
	await create_timer(0.8, true).timeout
	verifier(livre.au_sommaire(), "le sommaire s'ouvre")
	var lignes := []
	for li in livre.find_children("*", "PanelContainer", true, false):
		if li.has_meta("chapitre"):
			lignes.append(li.get_meta("chapitre"))
	verifier(lignes.size() == livre.chapitres.size() and lignes.size() >= 2, "une ligne par chapitre (%s)" % [lignes])
	livre.tourner(1)
	await create_timer(0.8, true).timeout
	verifier(livre.chapitre == lignes[0], "la page se tourne : premier chapitre après le sommaire")
	livre.tourner(-1)
	await create_timer(0.8, true).timeout
	verifier(livre.au_sommaire(), "… et retour au sommaire")
	p.hud.fermer_panneau()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(echecs)
