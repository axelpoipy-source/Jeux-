extends SceneTree
## Jouer à plusieurs : un hôte et un invité (deux programmes sur cette machine, reliés par
## adresse). L'invité reçoit le monde de l'hôte, chacun voit l'autre marcher, une fenêtre n'arrête
## plus le temps, la pause de l'hôte vaut pour tous, ce que l'hôte construit apparaît chez l'invité,
## l'invité fait tout comme d'habitude avec son sac à lui (ramasser, fabriquer, boire, manger, chasser,
## apprendre, bâtir, ranger), meurt et revient, rien ne touche à la sauvegarde de l'invité, et son personnage reste dans la tribu quand il part.
## Usage : godot --headless --path . -s tests/test_ensemble.gd   (lance lui-même l'invité)

const Aide := preload("res://tests/aide_cite.gd")
var hote := true
var partie: Node
var E: Node
var ok := true
var pid := 0


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + ("[hôte] " if hote else "[invité] ") + texte)
	if not cond:
		ok = false


## Attend qu'une condition soit vraie (au plus s secondes).
func jusqua(cond: Callable, s := 15.0) -> bool:
	var fin := Time.get_ticks_msec() + int(s * 1000)
	while Time.get_ticks_msec() < fin:
		if cond.call():
			return true
		await process_frame
	return false


func finir() -> void:
	if hote:
		if pid > 0 and OS.is_process_running(pid):
			OS.kill(pid)
		print("RÉUSSI" if ok else "ÉCHOUÉ")
	quit(0 if ok else 1)


func _initialize() -> void:
	hote = not ("invite" in OS.get_cmdline_user_args())
	E = root.get_node("Etat")
	await process_frame
	partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(partie)
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_ensemble_%s.json" % ("hote" if hote else "invite")
	E.effacer_sauvegarde()
	partie.ensemble.directe = true
	await jusqua(func(): return partie.humain != null)
	partie.nouvelle_partie(7 if hote else 11)
	await process_frame
	await jusqua(func(): return partie.humain != null and E.graine == (7 if hote else 11))
	partie.hud.fermer_panneau()
	if hote:
		await _hote()
	else:
		await _invite()
	finir()


func _hote() -> void:
	var e: Node = partie.ensemble
	_verifier_messager()
	var L: GDScript = load("res://scripts/liaison.gd")
	verifier(L.numero_de("dc_a") == L.numero_de("dc_a") and L.numero_de("dc_a") > 1 and L.numero_de("dc_a") != L.numero_de("dc_b"), "le nom d'une liaison donne le même numéro des deux côtés")
	verifier(int(ProjectSettings.get_setting("network/limits/webrtc/max_channel_in_buffer_kb", 64)) >= 4096, "un monde exploré tient dans la case de réception des navigateurs")
	e.hote_nom = "Axel"
	verifier(e.message("titre_lien") == "Rejoindre la partie d'Axel" and e.nom_propre("<b>Ay{o}</b>") == "bAyob", "l'écran nomme l'hôte, sans rien garder d'autre que des lettres")
	e.hote_nom = ""
	verifier(e.message("introuvable").begins_with("L'hôte"), "sans nom, c'est « l'hôte »")
	e.inviter()
	verifier(await jusqua(func(): return e.etat == "hote"), "la partie est ouverte")
	partie.hud.montrer_ensemble()
	verifier(paused, "seul, une fenêtre arrête encore le temps")
	partie.hud.fermer_panneau()
	pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"-s", "tests/test_ensemble.gd", "--", "invite"])
	verifier(await jusqua(func(): return e.joueurs.size() == 2, 40.0), "un invité rejoint la tribu")
	if e.joueurs.size() < 2:
		return
	var id := int(e.joueurs[1]["id"])
	var h: Node2D = partie.humains[id]
	verifier(h.distant and h.couleur_joueur != "" and E.membres.size() == 2, "il dirige un nouveau membre, avec sa plume")
	verifier(E.membre(id)["nom"] == "Nara" and E.membre(id)["apparence"]["cheveux"] == "roux", "il arrive avec le personnage qu'il a composé")
	partie.hud.montrer_ensemble()
	verifier(not paused, "à plusieurs, une fenêtre n'arrête plus le temps")
	partie.hud.fermer_panneau()
	var avant: Vector2 = h.position
	verifier(await jusqua(func(): return h.position.distance_to(avant) > 15.0, 20.0), "l'hôte voit l'invité marcher")
	await _hote_regarde(id, h)
	id = int(e.joueurs[1]["id"])
	h = partie.humains[id]
	# l'hôte marche, bâtit, puis met en pause
	partie.monde.placer_objet("feu_tribu", partie.humain.position + Vector2(30, 0))
	partie.humain.position += Vector2(24, 0)
	await _hote_batit_sa_cite()
	await create_timer(6.0).timeout
	e.en_pause = true
	await create_timer(2.0).timeout
	verifier(paused, "la pause de l'hôte tient")
	e.en_pause = false
	verifier(await jusqua(func(): return e.joueurs.size() == 1, 25.0), "l'invité parti est retiré des joueurs")
	verifier(not h.distant and partie.humains.has(id) and h.couleur_joueur == "", "son personnage redevient un villageois")
	verifier(e._membre_de("invite-test", {}) == id, "s'il revient, il retrouve son personnage")
	verifier(await jusqua(func(): return not OS.is_process_running(pid), 90.0), "l'invité a fini")
	verifier(OS.get_process_exit_code(pid) == 0, "tout est bon du côté de l'invité")
	e.arreter()
	verifier(e.etat == "seul" and not E.invite, "l'hôte continue seul")
	verifier(e.ma_partie() == "", "la partie fermée est oubliée")
	# l'hôte qui ouvre ou recharge son propre lien (Axel, 22/12) : il retrouve sa partie, jamais invité chez lui
	e._noter_partie("127.0.0.1")
	e.suivre_lien("127.0.0.1")
	verifier(e.rouverte and e.etat in ["ouverture", "hote"], "mon propre lien rouvre ma partie")
	verifier(await jusqua(func(): return e.etat == "hote" and not E.invite, 5.0), "et j'en suis l'hôte")
	e._fermer_liaison()
	e._passer("seul")
	e.suivre_lien("127.0.0.9")
	verifier(e.etat == "connexion", "le lien d'un autre me fait entrer chez lui")
	partie.hud.montrer_ensemble()
	e.arreter()
	verifier(e.etat == "seul" and not E.invite, "et l'attente s'annule")
	partie.hud.fermer_panneau()
	e._noter_partie("")


## Ce qui passe par une messagerie publique n'est lisible qu'avec le code de la partie.
func _verifier_messager() -> void:
	var M: GDScript = load("res://scripts/messager.gd")
	var a = M.new("", "K7RMP2XW")
	var clair := "Aube des Âges".to_utf8_buffer()
	var o: PackedByteArray = a._chiffrer(clair.duplicate())
	verifier(a._dechiffrer(o) == clair and M.new("", "K7RMP2XW")._dechiffrer(o) == clair, "le code du lien ouvre les messages")
	verifier(M.new("", "K7RMP2XX")._dechiffrer(o).is_empty(), "un autre code, non")
	o[50] ^= 1
	verifier(a._dechiffrer(o).is_empty(), "un message abîmé est jeté")


## Prépare de quoi faire, puis regarde ce que l'invité fait vraiment dans le monde de l'hôte.
func _hote_regarde(id: int, h: Node2D) -> void:
	var T: Node = root.get_node("Technologies")
	var m: Dictionary = E.membre(id)
	E.inventaire["os"] = 1
	E.sacs[id]["inventaire"].merge({"silex": 3, "baies": 2, "lance": 1, "bois": 9, "feuilles": 4, "baton_fouir": 1, "arc": 1, "fleche": 3})
	m["besoins"]["eau"] = 40.0
	m["besoins"]["nourriture"] = 40.0
	T.maitriser("taille_silex")
	T.maitriser("abri_branches")
	partie.hud.fermer_panneau()
	T.points = 30
	var silex: Node = partie.monde.placer_objet("silex_sol", h.position + Vector2(14, 0))
	verifier(await jusqua(func(): return not is_instance_valid(silex) or silex.epuise, 25.0), "l'invité a ramassé un silex du monde")
	verifier(E.sacs[id]["inventaire"].get("silex", 0) == 4 and E.quantite("silex") == 0, "il est dans son sac, pas dans le mien")
	verifier(await jusqua(func(): return E.sacs[id]["inventaire"].get("eclat", 0) == 2, 15.0), "il a taillé deux éclats avec ses silex")
	verifier(await jusqua(func(): return float(m["besoins"]["eau"]) > 45.0, 15.0), "il a bu")
	verifier(await jusqua(func(): return float(m["besoins"]["nourriture"]) > 40.0 and E.sacs[id]["inventaire"].get("baies", 0) == 1, 15.0), "il a mangé une de ses baies")
	verifier(await jusqua(func(): return E.sacs[id]["equipement"].values().has("lance") and E.sacs[id]["inventaire"].get("viande_crue", 0) > 0, 25.0), "il a chassé, lance en main")
	var grotte: Node = partie.monde.placer_objet("grotte", partie.humain.position + Vector2(-70, 0))
	verifier(await jusqua(func(): return partie.monde.gen.rang_ouverte(partie.cle_grotte(grotte)) >= 0 and partie.monde.sous_terre(h.position), 40.0), "il est entré dans une grotte")
	verifier(not partie.monde.sous_terre(partie.humain.position), "sans m'y emmener")
	verifier(await jusqua(func(): return T.etats.values().filter(func(x): return x["etat"] == "maitrisee").size() > 2, 15.0), "il a découvert un savoir pour la tribu")
	verifier(partie.hud._panneau == null, "la fiche ne s'ouvre pas chez moi")
	verifier(E.inventaire == {"os": 1}, "mon sac n'a pas bougé : %s" % E.inventaire)
	verifier(await jusqua(func(): return not partie.camp.chantiers().is_empty() or partie.monde.places.any(func(o): return is_instance_valid(o) and o.def["id"] == "abri_branches"), 15.0), "il a posé le plan d'un abri")
	verifier(await jusqua(func(): return partie.monde.places.any(func(o): return is_instance_valid(o) and o.def["id"] == "abri_branches"), 30.0), "il l'a bâti")
	partie.monde.placer_objet("peau_provisions", h.position + Vector2(20, 20))
	verifier(await jusqua(func(): return int(E.reserve.get("silex", 0)) > 0, 15.0), "il a rangé du silex dans la réserve commune")
	verifier(await jusqua(func(): return not partie.monde.places.any(func(o): return is_instance_valid(o) and o.def["id"] == "abri_branches"), 15.0), "il a déconstruit son abri")
	await create_timer(1.0).timeout
	# il meurt : il revient avec un autre personnage, et ce qu'il portait reste par terre
	m["besoins"]["sante"] = 5.0
	E.blesser(id, 100.0, "un loup")
	verifier(E.membre(id).is_empty(), "l'invité peut mourir")
	verifier(await jusqua(func(): return partie.ensemble.joueurs.size() == 2 and int(partie.ensemble.joueurs[1]["id"]) != id, 5.0), "il reçoit un autre personnage")
	verifier(partie.monde.places.any(func(o): return is_instance_valid(o) and not o.contenu.is_empty()), "son sac est resté par terre")
	# une bête qui se chasse à deux : le villageois libre accourt autour de l'invité, pas de l'hôte
	id = int(partie.ensemble.joueurs[1]["id"])
	h = partie.humains[id]
	var v: Node2D = partie.humains[E.ajouter_membre(-1.0)]
	var bete: Node = partie.monde.placer_objet("buffle", h.position + Vector2(40, 0))
	partie.au_nom_de(h, func(): partie.ensemble._executer(partie.ensemble._pairs.keys()[0], h, "appeler", [partie.monde.reference(bete)]))
	verifier(v._renfort > 0.0 and v._appele_par == h, "un villageois accourt à l'appel de l'invité")
	partie.monde.retirer_objet(bete)


## L'invité agit sur un objet comme le ferait le joueur : il s'en approche et le touche.
func _agir_sur(o: Node) -> void:
	partie.humain.annuler()
	partie.humain.position = o.position + Vector2(6, 4)
	partie.agir_sur(o)


func _invite_agit() -> void:
	var T: Node = root.get_node("Technologies")
	var moi: int = partie.humain.membre_id
	verifier(await jusqua(func(): return E.quantite_sac("silex") == 3 and T.points == 30), "mon sac est à moi")
	verifier(E.quantite("os") == 0, "je ne vois pas ce que porte l'hôte")
	var trouve := [null]
	verifier(await jusqua(func():
		for o in partie.monde.places:
			if is_instance_valid(o) and o.def["id"] == "silex_sol":
				trouve[0] = o
		return trouve[0] != null), "je vois le silex posé")
	_agir_sur(trouve[0])
	verifier(await jusqua(func(): return E.quantite_sac("silex") == 4), "je le ramasse")
	await create_timer(0.5).timeout
	partie.hud._ouvrir("fabriquer")
	verifier(partie.hud._panneau != null, "j'ouvre l'atelier")
	partie.hud.fermer_panneau()
	verifier(partie.combiner({"silex": 2}, true)["resultat"] == "reussi" and E.quantite_sac("eclat") == 2, "je taille deux éclats")
	await create_timer(0.8).timeout
	verifier(E.quantite_sac("eclat") == 2 and E.quantite_sac("silex") == 2, "l'hôte est d'accord sur mon sac")
	var eau: Dictionary = partie.monde.eau_proche(partie.humain.position, 1500.0)
	verifier(not eau.is_empty(), "il y a de l'eau")
	if not eau.is_empty():
		var avant: Vector2 = partie.humain.position
		partie.humain.position = eau["pos"]
		await process_frame
		var pe: Node = partie.monde._eau_douce       # un arbre de la berge peut cacher l'eau au toucher
		pe.position = eau["pos"]
		partie.agir_sur(pe)
		verifier(await jusqua(func(): return E.membre(moi)["besoins"]["eau"] > 45.0, 8.0), "je bois")
		partie.humain.position = avant
	partie.manger()
	verifier(await jusqua(func(): return E.membre(moi)["besoins"]["nourriture"] > 40.0 and E.quantite_sac("baies") == 1, 5.0), "je mange")
	E.equiper("lance")
	var bete := [null]
	verifier(await jusqua(func():
		for o in partie.monde._tous():
			if o.get("def") != null and o.def.get("action", "") == "chasser" and o.est_interactif() and o.verifier()["ok"] and o._gain_attendu().has("viande_crue"):
				bete[0] = o
				return true
		return false, 5.0), "il y a du gibier")
	if bete[0] != null:
		# blessée, elle s'enfuit : je la rattrape et je frappe encore
		verifier(await jusqua(func():
			if is_instance_valid(bete[0]) and bete[0].est_interactif() and not partie.humain.occupe() and not partie.humain.evite(bete[0]):
				_agir_sur(bete[0])
			return E.quantite_sac("viande_crue") > 0, 20.0), "je chasse")
	verifier(await jusqua(func(): return partie.monde._tous().any(func(o): return o.get("_reseau_s") != null and o._reseau_s > 0.0), 5.0), "les bêtes d'ici sont celles de l'hôte")
	await _degager_et_tirer()
	# loin de l'hôte : le monde y vit aussi
	var ici: Vector2 = partie.humain.position
	partie.humain.position = ici + Vector2(2600, 0)
	partie._recadrer()
	await create_timer(1.0).timeout
	var loin := [null]
	for o in partie.monde._tous():
		if o.get("def") != null and o.cle != "" and o.def.get("action", "") in ["ramasser", "cueillir"] and int(o.def.get("epuisement", {}).get("apres_usages", 0)) == 1 and o.est_interactif() and o.verifier()["ok"]:
			loin[0] = o
			break
	verifier(loin[0] != null, "il y a quelque chose à ramasser au loin")
	if loin[0] != null:
		var total: int = E.poids_sac() * 100
		_agir_sur(loin[0])
		verifier(await jusqua(func(): return int(E.poids_sac() * 100) > total, 8.0), "je ramasse loin de l'hôte")
		verifier(await jusqua(func(): return not is_instance_valid(loin[0]) or loin[0].epuise or loin[0].usages > 0 or not loin[0].visible, 5.0), "et cela disparaît pour tous (%s)" % (loin[0].def["id"] if is_instance_valid(loin[0]) else ""))
	partie.humain.position = ici
	partie._recadrer()
	# une grotte : j'y entre seul, l'hôte reste dehors
	var entree := [null]
	verifier(await jusqua(func():
		for o in partie.monde.places:
			if is_instance_valid(o) and o.def.get("passage", "") == "interieur":
				entree[0] = o
		return entree[0] != null, 5.0), "je vois l'entrée d'une grotte")
	if entree[0] != null:
		var ou: Vector2 = entree[0].position
		_agir_sur(entree[0])
		verifier(await jusqua(func(): return partie.monde.sous_terre(partie.humain.position), 8.0), "j'entre dans la grotte")
		await create_timer(1.5).timeout
		await partie.sortir_de_grotte()
		verifier(partie.humain.position.distance_to(ou) < 80.0, "j'en ressors au même endroit")
	partie.humain.position = ici
	partie._recadrer()
	await create_timer(1.0).timeout
	var libre := ""
	for t in root.get_node("Donnees").technologies:
		if T.peut_apprendre(t["id"])["ok"]:
			libre = t["id"]
			break
	T.commencer(libre)
	verifier(await jusqua(func(): return T.etat(libre) == "maitrisee" and partie.hud._panneau_nom == "fiche", 5.0), "je découvre un savoir et sa fiche s'ouvre chez moi (%s)" % libre)
	partie.hud.fermer_panneau()
	var r: Dictionary = partie.camp.recette("construire_abri_branches")
	partie.commencer_placement(r)
	verifier(partie.placement.get("ok", false), "je place un abri : %s" % partie.placement.get("raison", ""))
	partie.valider_placement()
	verifier(await jusqua(func(): return not partie.camp.chantiers().is_empty(), 5.0), "son plan apparaît")
	await jusqua(func():
		for o in partie.camp.chantiers():
			if not partie.humain.occupe() and not partie.humain.evite(o):
				_agir_sur(o)
		return partie.camp.chantiers().is_empty(), 25.0)
	verifier(partie.monde.places.any(func(o): return o.def["id"] == "abri_branches"), "je le bâtis de mes mains")
	verifier(await jusqua(func(): return E.au_camp, 8.0), "la réserve du camp est à portée")
	await create_timer(1.5).timeout
	verifier(E.deposer("silex", 1) == 1, "j'y range un silex")
	for o in partie.monde.places.duplicate():
		if is_instance_valid(o) and o.def["id"] == "abri_branches":
			partie.camp.deconstruire(o)
	verifier(await jusqua(func(): return not partie.monde.places.any(func(o): return is_instance_valid(o) and o.def["id"] == "abri_branches"), 8.0), "je déconstruis mon abri")
	verifier(await jusqua(func(): return partie.humain != null and partie.humain.membre_id != moi, 15.0), "mort, je reviens avec un autre personnage")
	verifier(E.inventaire.is_empty() and partie.humain.selectionne and not partie.humain.distant, "je le dirige, les mains vides")


## Nouveautés du 23/12 : le bâton à fouir enlève pour tous, une flèche perdue part du sac et se reprend.
func _degager_et_tirer() -> void:
	var De: GDScript = load("res://scripts/defrichage.gd")
	partie.humain.annuler()
	E.equiper("baton_fouir")
	await create_timer(0.5).timeout
	verifier(De.en_main(), "j'ai le bâton à fouir en main")
	var brin: Node = null
	for o in partie.monde.autour(partie.humain.position, 200.0):
		if o.cle != "" and not o.def.has("action") and De.vise(o) and o.verifier()["ok"]:
			brin = o
			break
	verifier(brin != null, "il y a de quoi dégager")
	if brin != null:
		var cle: String = brin.cle
		var quoi: String = brin.def["id"]
		_agir_sur(brin)
		verifier(await jusqua(func(): return partie.monde.retires.has(cle), 10.0), "ce que je dégage disparaît pour tous (%s)" % quoi)
	E.equiper("arc")
	await create_timer(0.5).timeout
	var avant: int = E.quantite_sac("fleche")
	var cible: Node = null
	for o in partie.monde._tous():
		if o.get("def") != null and o.def.has("chasse") and o.cle != "" and not o.epuise and not o.abattue:
			cible = o
			break
	if avant > 0 and cible != null:
		partie.ensemble.manquer(cible)
		verifier(await jusqua(func(): return E.quantite_sac("fleche") == avant - 1, 5.0), "une flèche qui manque quitte mon sac")
	else:
		verifier(false, "un arc, des flèches et une cible (%d)" % avant)
	E.equiper("lance")


func _invite() -> void:
	var e: Node = partie.ensemble
	e.identite = "invite-test"
	load("res://scripts/apparence.gd").donner(E.membre(partie.humain.membre_id), {"silhouette": "femme", "nom": "Nara", "cheveux": "roux"})
	partie.sauvegarder()
	# personne à cette adresse : on le dit, et on continue d'essayer
	e.rejoindre("nulle-part.invalid", "Axel")
	verifier(await jusqua(func(): return e.raison == "introuvable", 10.0) and e.etat == "connexion", "l'hôte absent est attendu")
	await e.arreter()
	e.rejoindre("127.0.0.1")
	var fichier := FileAccess.get_file_as_string(E.FICHIER_SAUVEGARDE)
	verifier(await jusqua(func(): return e._charge, 25.0), "le monde de l'hôte est chargé")
	if e._charge:
		# la liaison tombe toute seule : elle se rétablit, avec le même personnage
		var moi: int = e._moi
		await create_timer(1.0).timeout
		e._liaison.pair.close()
		e._liaison._sur_parti(1)
		verifier(e.etat == "connexion" and e.raison == "coupure" and E.invite, "une coupure ne me renvoie pas chez moi")
		verifier(await jusqua(func(): return e._charge, 25.0) and e._moi == moi, "je reviens tout seul, même personnage")
		partie.hud.fermer_panneau()
	if not e._charge:
		return
	verifier(E.graine == 7 and E.invite and partie.humain.membre_id == e._moi, "même monde, et je dirige mon personnage")
	var chef: Node2D = partie.humains[int(e.joueurs[0]["id"])]
	verifier(chef.distant and chef != partie.humain, "l'hôte est là aussi")
	# je marche jusqu'à être vu
	var depart: Vector2 = partie.humain.position
	var chef_avant: Vector2 = chef.position
	for k in 8:
		partie.humain.aller_vers(depart + Vector2(40, 0).rotated(TAU * k / 8.0))
		if await jusqua(func(): return partie.humain.position.distance_to(depart) > 25.0, 1.5):
			break
	verifier(partie.humain.position.distance_to(depart) > 25.0, "je marche")
	await _invite_agit()
	verifier(await jusqua(func(): return partie.feu_tribu() != null), "je vois le feu que l'hôte a posé")
	verifier(await jusqua(func(): return chef.position.distance_to(chef_avant) > 10.0), "je vois l'hôte marcher")
	await _invite_dans_la_cite()
	verifier(await jusqua(func(): return paused), "la pause de l'hôte arrête aussi mon monde")
	verifier(await jusqua(func(): return not paused), "et le temps reprend avec lui")
	partie.sauvegarder()
	verifier(FileAccess.get_file_as_string(E.FICHIER_SAUVEGARDE) == fichier, "ma sauvegarde n'a pas bougé")
	await e.arreter()
	verifier(E.graine == 11 and not E.invite and E.membres.size() == 1, "je retrouve mon monde en partant")
	verifier(not partie.monde.cite.existe() and not partie.chez_l_hote, "sans la cité de l'hôte")
	# quelqu'un qui n'a jamais joué, venu par un lien : le monde de l'hôte ne devient pas sa partie
	e.rejoindre("127.0.0.1")
	verifier(await jusqua(func(): return e._charge, 25.0), "je reviens chez l'hôte")
	verifier(partie.monde.cite.lots().size() > 0 and partie.monde.cite._noeuds.size() > 0, "sa cité est là dès l'arrivée")
	E.effacer_sauvegarde()
	DirAccess.remove_absolute(E.FICHIER_SAUVEGARDE)
	partie.accueil = true
	e.arreter()
	verifier(await jusqua(func(): return partie.creation != null, 5.0) and not partie.creation.annulable, "sans partie à moi, j'en commence une")
	partie.sauvegarder()
	verifier(not FileAccess.file_exists(E.FICHIER_SAUVEGARDE), "rien du monde de l'hôte n'est gardé chez moi")
	verifier(await jusqua(func(): return not partie.chez_l_hote, 40.0) and E.graine != 7, "mon monde neuf est à moi")


var _lots_traces := 0


## L'hôte fonde une cité, la bâtit, et voit ce que l'invité y trace et y retire.
func _hote_batit_sa_cite() -> void:
	var c: Node2D = partie.monde.cite
	c.fonder()
	Aide.tracer(c, "maisons", Aide.site(c, "maisons", Vector2(262, 190), [150, 900]))
	verifier(c.lots().size() > 3, "l'hôte a une cité (%d parcelles)" % c.lots().size())
	var l: Dictionary = c.lots().filter(func(x): return x["t"] == "maisons")[0]
	l["r"] = c._mieux(l)
	c._indexer(l)
	c._dessiner(l)
	c._apres_changement()
	var avant: int = c.lots().size()
	verifier(await jusqua(func(): return c.lots().size() > avant, 30.0), "ce que l'invité trace s'ajoute à la cité")
	verifier(await jusqua(func(): return int(E.cite["fixes"].get("bucheron", -1)) == 0, 10.0), "il en règle les métiers")
	var plus: int = c.lots().size()
	verifier(await jusqua(func(): return c.lots().size() < plus, 10.0), "et ce qu'il retire s'en va")
	var pop: float = E.cite["population"]
	E.cite["population"] = pop + 100.0
	c.perils.commencer("maladie")
	verifier(await jusqua(func(): return c.perils.actif().get("quarantaine", false), 15.0), "contre la maladie, l'invité ordonne la quarantaine")


func _invite_dans_la_cite() -> void:
	var c: Node2D = partie.monde.cite
	verifier(await jusqua(func(): return c.existe() and c.lots().any(func(l): return c.bati(l))), "je vois la cité de l'hôte et sa maison")
	if not c.existe():
		return
	var maison: Dictionary = c.lots().filter(func(l): return c.bati(l))[0]
	verifier(c._noeuds.has(int(maison["k"])) and c._noeuds[int(maison["k"])].visible and c.reserve(c._pos(maison)) and c._rues.size() > 0, "sa maison est dessinée, avec sa rue et ses murs")
	verifier(await jusqua(func(): return not c._passants.is_empty(), 5.0), "des habitants y passent")
	partie.hud.fermer_panneau()
	partie.ouvrir_vue_haute()
	verifier(partie.vue_haute and not partie.gouverne(), "je la regarde d'en haut")
	var avant: int = c.lots().size()
	var n := 0
	for k in 60:
		n = c.tracer("champs", PackedVector2Array([(c.centre() + Vector2.from_angle(k * 2.4) * (150.0 + k * 8.0)).round()]))
		if n > 0:
			break
	verifier(n == 1 and await jusqua(func(): return c.lots().size() == avant + 1, 6.0), "je trace un champ : il revient de chez l'hôte")
	c.fixer("bucheron", -1000)
	await create_timer(1.5).timeout
	c.retirer(c.lots()[-1])
	verifier(await jusqua(func(): return c.lots().size() == avant, 6.0), "je le retire")
	verifier(await jusqua(func(): return float(E.cite["population"]) > 100.0, 6.0), "le nombre d'habitants suit")
	verifier(await jusqua(func(): return c.perils.en_cours("maladie"), 6.0), "une maladie y passe : je le sais aussi")
	verifier(c.perils.ordonner("quarantaine") and await jusqua(func(): return c.perils.actif().get("quarantaine", false), 6.0), "j'ordonne la quarantaine")
	partie.fermer_vue_haute()
	verifier(not partie.vue_haute, "et je reprends mon personnage")
