extends SceneTree
## Gouverner la cité (data/regne.json, troisième étape demandée par Axel le 23/12) : le personnage ne se
## dirige plus, un souverain règne, vieillit et passe la main ; décrets, titres, expéditions, sauvegarde.
## Usage : godot --headless --path . -s tests/test_regne.gd

var _partie: Node
var _ok := true
var _etat: Node
var _tech: Node


func _initialize() -> void:
	_etat = root.get_node("Etat")
	_tech = root.get_node("Technologies")
	_etat.FICHIER_SAUVEGARDE = "user://sauvegarde_regne_test.json"
	_etat.effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred()


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func images(n: int) -> void:
	for i in n:
		await process_frame


## Une seconde de cité, écran dégagé.
func seconde() -> void:
	var hud: Node = _partie.hud
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.free()
	if hud._panneau != null:
		hud.fermer_panneau()
	_partie.monde.cite._attente = 1.0
	await images(2)


func avancer(cite: Node, jours: float) -> void:
	for i in int(jours * 60.0):
		_etat.cite["vivres"] = 1000.0
		cite.compter(1.0 / 60.0)


func toucher(p: Vector2) -> void:
	for presse in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = root.get_final_transform() * p
		e.global_position = e.position
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = presse
		root.push_input(e)


func touche(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e)


func _donnees() -> void:
	var d: Node = root.get_node("Donnees")
	var r: Dictionary = d.regne
	verifier(d.technologies_par_id.has(r["savoir"]), "le savoir qui ouvre le règne existe")
	var effets := ["recolte", "chantier", "matieres", "savoir", "arrivees", "rations", "duree", "butin"]
	for x in r["traits"] + r["decrets"]:
		verifier(x["effets"].keys().all(func(k): return k in effets) and FileAccess.file_exists("res://assets/" + x["icone"]), "effets et icône de « %s »" % x["id"])
	var evenements := {}
	for t in d.technologies:
		for ev in t.get("eclairee_par", []):
			evenements[ev] = true
	for e in r["expeditions"]:
		var bon: bool = FileAccess.file_exists("res://assets/" + e["icone"])
		for b in e["butin"]:
			bon = bon and d.ressources.has(b["id"]) and (not b.has("evenement") or evenements.has(b["evenement"]))
		for ev in e.get("evenements", []):
			bon = bon and evenements.has(ev)
		verifier(bon and (not e.has("technologie") or d.technologies_par_id.has(e["technologie"])), "l'expédition « %s » ne nomme que ce qui existe" % e["id"])


## Remarque 13 du 24/12 : le souverain porte les habits de son temps et se promène dans sa ville.
func _promenade(regne: Node) -> void:
	var hud: Node = _partie.hud
	var h: Node2D = _partie.humain
	var tenues: GDScript = load("res://scripts/tenues_epoque.gd")
	var atours: Array = regne.conf()["atours"]
	verifier(atours.all(func(id): return _etat.est_porte(id)), "le souverain est habillé par sa cité (%s)" % _etat.tenue)
	verifier(_etat.coiffe_portee(regne.souverain()) == "chaperon", "un chef porte le chaperon")
	var coiffes := {}
	for i in 60:
		coiffes[tenues.coiffe("moyen_age", i)] = true
	verifier(coiffes.size() >= 4 and coiffes.has("chaperon") and not coiffes.has("lunettes"), "les habitants sont coiffés à la mode du temps, sans lunettes avant l'heure (%s)" % [coiffes.keys()])
	verifier(tenues.coiffe("bronze", 3) == "", "rien de tel avant le Moyen Âge")
	await seconde()
	var textes: Dictionary = root.get_node("Donnees").regne["textes"]
	verifier(str(textes["regne_un"]) % "30" == "30 ans, règne depuis 1 an", "un an de règne s'écrit au singulier")
	hud.basculer("regne")
	await images(3)
	var b: Button = hud._panneau.find_child("Promener", true, false)
	verifier(b != null, "la fenêtre du souverain propose de se promener")
	b.pressed.emit()
	await images(3)
	verifier(not _partie.vue_haute and _partie.gouverne() and regne.promenade, "il descend dans sa ville et gouverne toujours")
	await seconde()
	await seconde()
	verifier(not _partie.vue_haute, "on ne le rappelle pas en haut")
	var ou := h.position
	Input.action_press("droite")
	await images(40)
	Input.action_release("droite")
	verifier(h.position.distance_to(ou) > 5.0, "il marche (%.0f)" % h.position.distance_to(ou))
	var jour: float = regne.etat()["jour"]
	regne.compter(0.01)
	verifier(regne.etat()["jour"] > jour, "le règne continue pendant ce temps")
	hud.basculer("camp")
	await images(3)
	verifier(_partie.vue_haute and not regne.promenade, "« Bâtiments » ramène en haut")
	_partie.fermer_vue_haute()
	verifier(_partie.vue_haute, "et l'on y reste")


func _jouer() -> void:
	await images(5)
	_donnees()
	await _partie.nouvelle_partie(20)
	await images(5)
	var cite: Node = _partie.monde.cite
	var regne: Node = cite.regne
	var hud: Node = _partie.hud
	var h: Node2D = _partie.humain
	_partie.monde.placer_objet("feu_tribu", h.position + Vector2(40, 0))
	_partie.monde.placer_objet("puits", h.position + Vector2(70, 60))
	for o in _partie.monde.autour(h.position + Vector2(-60, 60), 60.0):      # comme à la pose, rien de ce qui poussait là ne reste devant
		if not o.def.has("camp"):
			_partie.monde.retirer_objet(o)
	var four: Node2D = _partie.monde.placer_objet("four_potier", h.position + Vector2(-60, 60))
	_etat.gestion_tribu = true
	_etat.etat_tribu = 100.0
	for i in 3:
		_etat.ajouter_membre(20.0 + i)
	for id in ["agriculture", "poterie", "maison_torchis", "bronze", "hutte_herbes"]:
		_tech.etats[id]["etat"] = "maitrisee"
	await images(60)
	await seconde()
	await seconde()
	verifier(cite.existe() and not regne.en_place(), "à l'Antiquité, on garde son personnage")
	verifier(regne.effet("recolte") == 1.0, "sans souverain, rien n'est multiplié")
	_partie.ouvrir_vue_haute()
	verifier(hud.vue_cite._boutons["retour"].visible and not hud.vue_cite._boutons["regne"].visible, "la barre propose de marcher, pas de gouverner")
	_partie.fermer_vue_haute()
	verifier(not _partie.vue_haute, "on redescend à pied")

	# le Moyen Âge : on gouverne
	h.position += Vector2(700, 0)
	var peuple: float = _etat.cite["population"]
	var vivres: float = _etat.cite["vivres"]
	var savoir: String = regne.conf()["savoir"]
	_tech.etats[savoir]["etat"] = "eclairee"
	verifier(regne.attente() == "", "un village n'attend pas de chef")
	_etat.cite["population"] = 4000.0
	verifier("Charrue" in regne.attente(), "une grande ville sans chef dit quel savoir il lui faut : %s" % regne.attente())
	_etat.cite["population"] = float(maxi(cite.places(), int(regne.conf()["habitants_min"])))
	var etats_avant := {}
	for e in cite.conf()["population"]["plafond_selon_savoirs"]:
		etats_avant[e["technologie"]] = _tech.etats[e["technologie"]]["etat"]
		_tech.etats[e["technologie"]]["etat"] = "maitrisee"
	cite._memo["postes:paysan"] = 100000      # les champs suffisent : seules les maisons manquent
	_etat.cite["vivres"] = 1000000.0
	verifier(cite.parole() == regne.attente(), "même quand les maisons sont pleines, la barre le dit : %s" % cite.parole())
	cite._memo.erase("postes:paysan")
	for id in etats_avant:
		_tech.etats[id]["etat"] = etats_avant[id]
	_etat.cite["vivres"] = vivres
	_etat.cite["population"] = peuple
	_tech.etats[root.get_node("Donnees").regne["savoir"]]["etat"] = "maitrisee"
	await seconde()
	verifier(not regne.en_place(), "le savoir seul ne suffit pas : il faut une vraie ville (%d habitants)" % cite.population())
	_etat.cite["population"] = float(regne.conf()["habitants_min"])
	await seconde()
	verifier(regne.en_place() and _partie.vue_haute, "le savoir acquis, le règne commence, vu d'en haut")
	verifier(_partie.humain.position.distance_to(_partie.feu_tribu().position) < 220.0, "le souverain vit près du feu")
	verifier(_etat.au_camp, "la réserve de la tribu reste à portée")
	verifier(not hud.vue_cite._boutons["retour"].visible and hud.vue_cite._boutons["regne"].visible and hud.vue_cite._boutons["expeditions"].visible, "la barre propose de gouverner")
	verifier(not _partie.hud.guide.actif(), "le guide se tait : il n'y a plus personne à diriger")
	for id in ["briques", "ecriture"]:
		root.get_node("Technologies").etats[id]["etat"] = "maitrisee"
	_partie.hud.basculer("metiers")
	await images(6)
	var fenetre: Control = _partie.hud._panneau
	verifier(cite.metiers_connus().size() == 6 and fenetre.position.y >= 0.0
		and fenetre.position.y + fenetre.size.y * fenetre.scale.y <= _partie.hud._taille_ecran().y, "la fenêtre des métiers tient à l'écran avec six métiers (%s sur %s)" % [fenetre.size, _partie.hud._taille_ecran()])
	_partie.hud.fermer_panneau()
	verifier(not cite.regne.decline(), "un jeune souverain se porte bien")
	var fin_prevue: float = cite.regne.etat()["fin_age"]
	cite.regne.etat()["fin_age"] = _etat.age(cite.regne.souverain()) + 1.0
	verifier(cite.regne.decline(), "ses dernières années se voient")
	cite.regne.etat()["fin_age"] = fin_prevue
	_partie.fermer_vue_haute()
	verifier(_partie.vue_haute, "on ne redescend pas sans le vouloir")
	await _promenade(regne)
	await seconde()
	touche(KEY_ESCAPE)
	await images(3)
	verifier(_partie.vue_haute and hud._panneau_nom == "menu", "Échap ouvre les réglages")
	hud.fermer_panneau()
	var chef: int = _partie.humain.membre_id
	_partie.selectionner_suivant()
	verifier(_partie.humain.membre_id == chef, "la touche « suivant » ne change pas de souverain")
	verifier(regne.titre()["id"] == "chef", "d'abord chef")

	# d'en haut, toucher un bâtiment ouvre sa fenêtre
	await seconde()
	_partie.monde.regard = four.position
	await images(50)
	toucher(_partie.monde.get_canvas_transform() * (four.position - Vector2(0, 12)))
	await images(3)
	verifier(hud._panneau_nom == "poste", "toucher un four ouvre sa fenêtre (%s)" % hud._panneau_nom)
	# ses ateliers se servent aussi chez la cité, et livrent à la réserve où la cité puise (longue partie du 27/12)
	var t: Dictionary = four.offres()[0]
	for id in t["entree"]:
		_etat.inventaire.erase(id)
		_etat.reserve.erase(id)
		_etat.cite["stock"][id] = 50.0
	var produit: String = t["sortie"].keys()[0]
	var dans_le_sac: int = _etat.quantite_sac(produit)
	var garde: int = int(_etat.reserve.get(produit, 0))
	verifier(_etat.possede(t["entree"]) and four.transformer(t), "un four prend l'argile et le bois de la cité")
	verifier(t["entree"].keys().all(func(id): return cite.stock(id) == 50 - int(t["entree"][id])), "et la cité les a donnés")
	verifier(_etat.quantite_sac(produit) == dans_le_sac and int(_etat.reserve.get(produit, 0)) > garde, "ce qui sort va à la réserve")
	hud.fermer_panneau()
	await images(3)
	verifier(not _etat.cite_sert and not _etat.possede(t["entree"]), "la fenêtre fermée, chacun retrouve ses affaires")

	# décrets
	verifier(regne.effet("savoir") >= float(regne.conf()["effets_regne"]["savoir"]) - 0.001, "une cité gouvernée apprend plus vite")
	var avant: float = regne.effet("recolte")
	verifier(regne.decreter("moissons"), "un chef prend un décret")
	verifier(is_equal_approx(regne.effet("recolte"), avant * 1.25), "les récoltes en profitent")
	verifier(not regne.decreter("fetes"), "un seul décret pour un chef")
	regne.decreter("moissons")
	verifier(is_equal_approx(regne.effet("recolte"), avant), "un décret se lève")

	# titres
	_etat.cite["population"] = 2050.0
	regne.compter(0.001)
	verifier(regne.titre()["id"] == "roi", "2 050 habitants : roi ou reine")
	verifier(_etat.coiffe_portee(regne.souverain()) == "couronne", "le roi montre sa couronne")
	_etat.enlever("tete")
	verifier(_etat.coiffe_portee(regne.souverain()) == "couronne", "même tête nue")
	_etat.ajouter({"chapka": 1})
	_etat.porter("chapka")
	verifier(_etat.coiffe_portee(regne.souverain()) == "chapka", "sauf si le joueur lui choisit une autre coiffe")
	_etat.porter("chaperon")
	_etat.cite["population"] = 200.0
	regne.compter(0.001)
	verifier(regne.titre()["id"] == "roi", "le titre ne se perd pas")

	# expéditions
	for id in ["regne", "expeditions"]:
		hud.basculer(id)
		await images(3)
		verifier(hud._panneau_nom == id and hud._panneau.size.y > 80.0, "la fenêtre « %s » s'ouvre" % id)
		hud.fermer_panneau()
	_etat.cite["vivres"] = 1000.0
	var pop: int = cite.population()
	var hematite: int = int(_etat.tout_le_stock().get("hematite", 0))
	verifier(regne.envoyer("mines"), "des mineurs partent")
	verifier(cite.population() == pop - 14, "ils quittent la cité")
	verifier(regne.envoyer("decouverte") and not regne.envoyer("chasse"), "un roi envoie deux expéditions à la fois")
	var gardee: Dictionary = JSON.parse_string(JSON.stringify(_partie._instantane()))
	var cases: int = _partie.monde.atlas.cases_vues()
	var points: int = _tech.points_gagnes_total
	avancer(cite, 2.5)
	verifier(regne.etat()["expeditions"].is_empty(), "tout le monde est rentré")
	verifier(int(_etat.tout_le_stock().get("hematite", 0)) > hematite, "les mineurs rapportent de l'hématite à la réserve")
	verifier(_etat.evenements_vus.has("extrait_hematite"), "leur trouvaille éclaire les savoirs")
	verifier(_partie.monde.atlas.cases_vues() > cases and _tech.points_gagnes_total > points, "les explorateurs dévoilent la carte et rapportent du savoir")

	# le souverain meurt, un héritier règne ; le joueur peut en préférer un autre
	var membres: int = _etat.membres.size()
	regne.etat()["fin_age"] = 0.0
	regne.compter(0.001)
	var suivant: int = int(regne.etat()["membre"])
	verifier(suivant != chef and _etat.membre(chef).is_empty() and _etat.membres.size() == membres - 1, "le souverain meurt de vieillesse")
	verifier(_partie.humain != null and _partie.humain.membre_id == suivant and _etat.vivant, "un héritier règne aussitôt")
	verifier(regne.etat()["fin_age"] >= _etat.age(_etat.membre(suivant)) + 11.9, "il a le temps de régner")
	await seconde()
	verifier(hud._panneau_nom == "succession", "la succession s'annonce (%s)" % hud._panneau_nom)
	var autres: Array = regne.etat()["choix"].filter(func(i): return int(i) != suivant)
	verifier(not autres.is_empty(), "d'autres héritiers se présentent")
	if not autres.is_empty():
		regne.choisir(int(autres[0]))
		verifier(_partie.humain.membre_id == int(autres[0]), "le joueur en choisit un autre")
	hud.fermer_panneau()
	# le dernier de la tribu : un enfant de la cité prend la suite
	for m in _etat.membres.duplicate():
		if int(m["id"]) != int(regne.etat()["membre"]):
			_etat._mourir(m, "test", "s'en va")
	await images(3)
	hud.fermer_panneau()
	await seconde()
	regne._a_annoncer = false
	regne.etat()["fin_age"] = 0.0
	regne.compter(0.001)
	verifier(_etat.vivant and _etat.membres.size() == 1 and not regne.souverain().is_empty(), "sans héritier, la cité en donne un : la lignée continue")

	# sauvegarde
	await seconde()
	hud.fermer_panneau()
	await _partie.charger(gardee)
	await images(5)
	regne = _partie.monde.cite.regne
	verifier(regne.en_place() and int(regne.etat()["membre"]) == chef and regne.etat()["expeditions"].size() == 2, "le règne et les expéditions se retrouvent")
	await seconde()
	await seconde()
	verifier(_partie.vue_haute, "la partie reprend vue d'en haut")
	_etat.cite["vivres"] = 1000.0
	avancer(_partie.monde.cite, 2.5)
	verifier(regne.etat()["expeditions"].is_empty(), "les expéditions rentrent après la reprise")

	await images(5)
	_etat.effacer_sauvegarde()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
