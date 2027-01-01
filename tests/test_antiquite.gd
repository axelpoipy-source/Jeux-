extends SceneTree
## Suite de l'âge du bronze sur la carte vue de dessus (docs/antiquite.md) : trace du passage d'âge,
## écriture, roue, irrigation, commerce de l'étain avec les caravanes, puis le fer et l'âge du fer.
## Usage : godot --headless --path . -s tests/test_antiquite.gd

var _partie: Node
var _n := 0
var _ok := true
var _vus := {}


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_antiquite_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _maitriser(tech, id: String) -> void:
	tech.etats[id]["etat"] = "eclairee"
	tech.maitriser(id)


func _poste(id: String, pos: Vector2) -> Node:
	var o: Node = _partie.monde.placer_objet(id, pos)
	return o


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 3000:
		print("ÉCHOUÉ (délai)")
		quit(1)
		return true
	var etat = root.get_node("Etat")
	var donnees = root.get_node("Donnees")
	var tech = root.get_node("Technologies")
	if _n == 3:
		etat.evenement.connect(func(id): _vus[id] = true)
		_partie.nouvelle_partie(7)
	if _n != 8:
		return false
	_partie.hud.fermer_panneau()
	tech.points = 999   # points de savoir à volonté : on vérifie ici les savoirs, pas leur prix
	var k: Node = _partie.monde
	var h: Node2D = _partie.humain
	var depart: Vector2 = h.position
	var gen = load("res://scripts/generateur_carte.gd").new(7)
	var mid: int = etat.membres[0]["id"]

	# --- l'ordre réel : tous les savoirs de l'Antiquité après le bronze, le fer dans l'âge du fer
	for id in ["ecriture", "roue", "irrigation", "commerce_etain"]:
		verifier(tech.epoque(id) == tech.epoque("bronze"), "%s appartient à l'âge du bronze" % id)
	verifier(tech.epoque("fer") == tech.epoque("bronze") + 1, "le fer ouvre l'âge du fer")

	# --- une récolte n'éclaire pas l'écriture tant que le bronze n'est pas maîtrisé
	tech.etats["grenier"]["etat"] = "maitrisee"
	etat.signaler("cereales_cultivees")
	verifier(tech.etat("ecriture") == "cachee", "avant le bronze, une récolte n'éclaire pas l'écriture")

	# --- les caravanes de marchands : placées par la graine, invisibles avant le bronze
	var g_car: Dictionary = {}
	for g in donnees.carte["rencontres"]["groupes"]:
		if g["id"] == "caravanes":
			g_car = g
	var car_pos := Vector2(INF, INF)
	var car_id := ""
	for r in range(1, 40):
		for my in range(-r, r + 1):
			for mx in range(-r, r + 1):
				if car_pos.x != INF or (abs(mx) != r and abs(my) != r) or not gen.morceau_elu(g_car, mx, my):
					continue
				for o in gen.morceau(mx, my)["objets"]:
					if str(o["id"]).begins_with("caravane_marchande"):
						car_pos = o["pos"]
						car_id = o["id"]
		if car_pos.x != INF:
			break
	print("caravane à %.0f px du départ" % car_pos.distance_to(depart))
	verifier(car_pos.x != INF and car_pos.distance_to(depart) > 4 * 384 * 0.9, "une caravane de marchands, loin du départ")
	k.suivre(car_pos, true)
	var car: Node = null
	for o in k._tous():
		if is_instance_valid(o) and "def" in o and o.def.get("id", "") == car_id and o.position.distance_to(car_pos) < 4.0:
			car = o
	verifier(car != null and not car.visible and not car.est_interactif(), "avant le bronze, aucune caravane sur la carte")

	# --- bronze maîtrisé : la trace du passage d'âge près du four, les caravanes paraissent
	for t in donnees.technologies:
		if tech.epoque(t["id"]) < tech.epoque("bronze"):
			tech.etats[t["id"]]["etat"] = "maitrisee"
	k.suivre(depart, true)
	var four: Node = _poste("four_fondeur", depart + Vector2(60, 20))
	_maitriser(tech, "bronze")
	verifier(tech.age_courant() == "antiquite", "le bronze maîtrisé : Antiquité")
	var trace: Node = k.objet_place_proche("scories_fondeur", four.position, 60.0)
	verifier(trace != null, "les scories du fondeur restent au pied du four (trace du passage d'âge)")
	verifier(car.visible and car.est_interactif(), "le bronze maîtrisé, les marchands d'étain parcourent la carte")

	# --- les marchands avant le commerce : la rencontre éclaire le savoir
	etat.ajouter({"peau": 10, "pot": 4, "cuir": 4, "viande_sechee": 8, "argile": 10, "herbes": 6, "bois": 60,
		"cordelette": 6, "pierre": 30, "tablette_argile": 0})
	verifier(car.verifier()["ok"], "on peut aborder les marchands sans savoir commercer")
	car.agir(mid)
	verifier(etat.quantite("cassiterite") == 0, "sans le commerce, pas d'échange")
	verifier(_vus.has("marchands_rencontres"), "aborder les marchands sans savoir commercer suffit à découvrir le commerce")

	# --- écriture : une récolte l'éclaire désormais ; elle accélère les apprentissages suivants
	etat.signaler("cereales_cultivees")
	verifier(tech.idee("ecriture"), "le bronze maîtrisé, une récolte éclaire l'écriture")
	verifier(tech.commencer("ecriture"), "l'écriture s'apprend")
	var res: Dictionary = _partie.combiner({"argile": 1, "herbes": 1}, true)
	verifier(res.get("resultat", "") == "reussi" and etat.quantite("tablette_argile") == 1, "graver une tablette d'argile")
	_maitriser(tech, "ecriture")
	verifier(is_equal_approx(tech.modificateur("prix_savoir"), 0.75), "l'écriture : savoirs suivants un quart moins chers")

	# --- roue : tronc abattu -> roue, charrette, tour de potier
	etat.signaler("arbre_abattu")
	verifier(tech.idee("roue"), "un arbre abattu éclaire la roue")
	var base_roue: int = int(donnees.points_savoir["prix_par_epoque"][mini(tech.epoque("roue"), donnees.points_savoir["prix_par_epoque"].size() - 1)])
	verifier(tech.prix("roue") < base_roue, "la roue coûte moins de points grâce à l'écriture (%d au lieu de %d)" % [tech.prix("roue"), base_roue])
	verifier(tech.commencer("roue"), "la roue s'apprend")
	res = _partie.combiner({"bois": 3, "cordelette": 1}, true)
	verifier(etat.quantite("roue") == 1, "tailler une roue pleine")
	_maitriser(tech, "roue")
	var fp: Node = _poste("four_potier", depart + Vector2(-60, 20))
	var pots: int = etat.quantite("pot")
	fp.agir(mid)
	verifier(etat.quantite("pot") == pots + 2, "le tour de potier : deux pots par fournée")

	# --- irrigation : les champs irrigués donnent plus
	etat.signaler("cereales_cultivees")
	verifier(tech.idee("irrigation"), "une récolte éclaire l'irrigation")
	var champs: GDScript = load("res://scripts/champs.gd")
	verifier(champs.rendement() == 2, "sans irrigation, deux grains par case de champ")
	_maitriser(tech, "irrigation")
	verifier(champs.rendement() == 2 and champs.rendement(true) == 4, "seul un canal arrose : quatre grains par case au lieu de deux")

	# --- commerce : les caravanes échangent l'étain, le comptoir au camp
	etat.signaler("marchands_rencontres")
	verifier(tech.idee("commerce_etain"), "la rencontre des marchands éclaire le commerce")
	verifier(tech.commencer("commerce_etain"), "le commerce de l'étain s'apprend (roue et écriture maîtrisées)")
	car.agir(mid)
	verifier(_partie.hud._panneau_nom == "echange", "aborder les marchands ouvre la fenêtre d'échange")
	var prix: Node = _partie.hud._panneau.find_child("Prix", true, false)
	verifier(prix != null and prix.get_child_count() > 0, "la fenêtre du marchand montre ses prix")
	verifier(car.offres().size() >= 4, "les marchands proposent plusieurs échanges (%d)" % car.offres().size())
	var pots_avant: int = etat.quantite("pot")
	verifier(car.echanger(car.offres()[3]) and etat.quantite("cuivre") >= 1 and etat.quantite("pot") == pots_avant - 3,
		"on choisit son échange : des pots contre du cuivre")
	verifier(car.echanger(car.offres()[0]) and etat.quantite("cassiterite") == 2 and _vus.has("echange_conclu"),
		"les marchands échangent de l'étain")
	_partie.hud.fermer_panneau()
	_maitriser(tech, "commerce_etain")
	var cpt: Node = _poste("comptoir", depart + Vector2(-60, -30))
	var cas: int = etat.quantite("cassiterite")
	cpt.agir(-1)      # un villageois au comptoir : la première offre possible
	verifier(etat.quantite("cassiterite") == cas + 1, "le comptoir fait venir l'étain jusqu'au camp")

	# --- convois : marchands en route avec leurs chevaux de bât
	var g_cv: Dictionary = {}
	for g in donnees.carte["rencontres"]["groupes"]:
		if g["id"] == "convois":
			g_cv = g
	var nb_cv := 0
	var groupe_ok := false
	for my in range(-20, 21):
		for mx in range(-20, 21):
			if gen.morceau_elu(g_cv, mx, my):
				var ids: Array = []
				for o in gen.morceau(mx, my)["objets"]:
					if o["id"] in ["marchand_convoi", "cheval_bate"]:
						ids.append(o["id"])
				if ids.size() > 0:
					nb_cv += 1
					if ids.has("marchand_convoi") and ids.has("cheval_bate"):
						groupe_ok = true
	print("%d convois de marchands à moins de 20 morceaux" % nb_cv)
	verifier(nb_cv >= 3 and groupe_ok, "des marchands voyagent avec leurs chevaux de bât")
	var mc: Node = _poste("marchand_convoi", depart + Vector2(-400, 300))
	var p0: Vector2 = mc.position
	for i in 200:
		mc._bouger(0.1)
	verifier(mc.position.distance_to(p0) > 4.0, "le marchand en route se déplace (%.0f px)" % mc.position.distance_to(p0))
	mc.agir(mid)
	verifier(_partie.hud._panneau_nom == "echange", "aborder le marchand en route ouvre l'échange")
	_partie.hud.fermer_panneau()

	# --- une caravane passe au camp un jour sur six, reste un jour, puis repart
	var feu_t: Node = _partie.feu_tribu()
	if feu_t == null:
		feu_t = _poste("feu_tribu" if donnees.objets.has("feu_tribu") else str(donnees.population["tribu"].get("camp_objet", "")), depart + Vector2(0, -40))
	var vue := false
	for j in 8:
		etat.jour += 1
		_partie.camp._sur_aube()
		if _partie.monde.places.any(func(o): return is_instance_valid(o) and str(o.def["id"]).begins_with("caravane_de_passage")):
			vue = true
			break
	verifier(vue, "une caravane de marchands fait halte au camp")

	# --- fer : hématite (visible après le bronze), bas fourneau, outils, célébration
	var g_fer: Dictionary = {}
	for g in donnees.carte["rencontres"]["groupes"]:
		if g["id"] == "filon_fer":
			g_fer = g
	var nb_fer := 0
	for my in range(-20, 21):
		for mx in range(-20, 21):
			if gen.morceau_elu(g_fer, mx, my):
				for o in gen.morceau(mx, my)["objets"]:
					if o["id"] in ["flanc_fer", "galerie_hematite", "fosse_hematite"]:
						nb_fer += 1
	print("%d gisements d'hématite à moins de 20 morceaux" % nb_fer)
	verifier(nb_fer >= 3, "le minerai de fer est commun")
	var r: Dictionary = tech.peut_apprendre("fer")
	etat.signaler("extrait_hematite")
	verifier(tech.idee("fer"), "l'hématite extraite éclaire le fer")
	etat.ajouter({"hematite": 8, "charbon_bois": 8})
	verifier(not tech.commencer("fer"), "pas de fer sans soufflet de forge")
	_maitriser(tech, "soufflet")
	etat.signaler("bronze_allie")      # un premier bronze fondu ouvre la voie du fer (Axel, 26/12)
	verifier(tech.commencer("fer"), "le fer s'apprend après le soufflet")
	var bf: Node = _poste("bas_fourneau", depart + Vector2(80, -30))
	bf.agir(mid)
	verifier(etat.quantite("fer") == 1 and _vus.has("fer_reduit"), "le bas fourneau réduit l'hématite en fer")
	etat.ajouter({"fer": 3, "cuir": 2})
	_partie.faire_au_lieu(bf, "forger_hache_fer")
	verifier(etat.quantite("hache_fer") == 1, "forger une hache de fer")
	_maitriser(tech, "fer")
	verifier(_partie.hud._bandeau_age != null and is_instance_valid(_partie.hud._bandeau_age), "un bandeau célèbre l'âge du fer")
	verifier(_partie.hud._habillage().get("fenetre_panneau", "") == "ui/fer/fenetre_fer.png", "l'âge du fer habille les fenêtres de fer et de garance")
	verifier(_partie.hud._habillage().get("arbre_peau", "") == "ui/fer/arbre_lin_fer.png", "l'arbre des savoirs prend l'habit du fer")
	verifier(donnees.habillage_textures.get("ui/sac_panneau.png", "") == "ui/fer/sac_fer.png", "le sac prend l'habit du fer")
	etat.ajouter({"pic_fer": 1})
	etat.equiper("pic_fer")
	verifier(load("res://scripts/minage.gd").outil().get("ressource", "") == "pic_fer", "le pic de fer est le meilleur outil de mineur")

	# --- voile, verre, orfèvrerie, monnaie (Âge du bronze, dans l'ordre réel)
	etat.signaler("bord_mer")
	verifier(tech.idee("voile"), "la mer éclaire la voile (pirogue, tissage et bronze maîtrisés)")
	verifier(tech.commencer("voile"), "la voile s'apprend")
	etat.ajouter({"fibres": 6, "cordelette": 2, "bois": 2})
	_partie.combiner({"fibres": 6, "cordelette": 2, "bois": 2}, true)
	verifier(etat.quantite("voile") == 1 and _vus.has("voile_tissee"), "tisser une voile")
	var pe: Vector2 = Vector2.ZERO
	var trouve := false
	for yy in range(-60, 61, 2):
		for xx in range(-60, 61, 2):
			var q: Vector2 = depart + Vector2(xx, yy) * float(k.case_u)
			if k.eau_a(q) == 1 or k.eau_a(q) == 2:
				pe = q
				trouve = true
				break
		if trouve:
			break
	if trouve:
		var avec: float = k.vitesse_a(pe)
		verifier(avec > 1.2, "la voile pousse l'embarcation (vitesse %.2f)" % avec)
	etat.signaler("sable_ramasse")
	verifier(tech.idee("verre"), "le sable éclaire le verre")
	etat.ajouter(donnees.technologies_par_id["verre"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("verre"), "le verre s'apprend")
	var four2: Node = _poste("four_fondeur", depart + Vector2(100, 60))
	for rid in ["cuivre", "cassiterite", "malachite"]:
		etat.ajouter({rid: -etat.quantite(rid)})
	etat.ajouter({"sable": 3, "herbes": 2, "bois": 4})
	four2.agir(mid)
	verifier(etat.quantite("perles_verre") == 2 and _vus.has("perles_fondues"), "le four fond le sable en perles de verre")
	# --- argent : galène, coupellation au four
	etat.signaler("extrait_galene")
	verifier(tech.idee("argent"), "la galène éclaire l'argent")
	etat.ajouter(donnees.technologies_par_id["argent"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("argent"), "l'argent s'apprend")
	for rid in ["cuivre", "cassiterite", "malachite", "sable"]:
		etat.ajouter({rid: -etat.quantite(rid)})
	etat.ajouter({"galene": 3, "os": 1, "charbon_bois": 3})
	four2.agir(mid)
	verifier(etat.quantite("argent") == 1 and _vus.has("argent_coupelle"), "le four coupelle la galène en argent")
	verifier(car.offres().any(func(t): return t["entree"].has("argent")), "les marchands prennent l'argent")
	etat.signaler("extrait_or")
	verifier(tech.idee("orfevrerie"), "une pépite d'or éclaire l'orfèvrerie")
	etat.ajouter(donnees.technologies_par_id["orfevrerie"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("orfevrerie"), "l'orfèvrerie s'apprend")
	etat.ajouter({"pepite_or": 3})
	_partie.combiner({"pepite_or": 2}, true)
	verifier(etat.quantite("bijou_or") == 1, "marteler un torque d'or")
	_maitriser(tech, "orfevrerie")
	etat.signaler("echange_conclu")
	verifier(tech.idee("monnaie"), "les échanges éclairent la monnaie (orfèvrerie et commerce maîtrisés)")
	etat.ajouter(donnees.technologies_par_id["monnaie"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("monnaie"), "la monnaie s'apprend")
	etat.ajouter({"bronze": 1})
	_partie.combiner({"pepite_or": 1}, true)
	verifier(etat.quantite("pieces") == 5, "frapper des pièces")
	_maitriser(tech, "monnaie")
	verifier(car.offres().any(func(t): return t["entree"].has("pieces")), "les marchands acceptent les pièces")

	# --- Antiquité classique : alphabet, géométrie, béton, astronomie, eau courante
	etat.signaler("echange_conclu")
	verifier(tech.idee("alphabet"), "les marchands éclairent l'alphabet")
	etat.ajouter(donnees.technologies_par_id["alphabet"]["apprentissage"].get("cout", {}))
	for id in ["poids_mesures", "lois_ecrites"]:
		_maitriser(tech, id)
	verifier(tech.commencer("alphabet"), "l'alphabet s'apprend (lois écrites, et du fer déjà réduit)")
	etat.ajouter({"pot": 1})
	_partie.combiner({"pot": 1}, true)
	verifier(etat.quantite("ostracon") >= 3 and _vus.has("ostracon_ecrit"), "on écrit sur des tessons de poterie")
	_maitriser(tech, "alphabet")
	etat.signaler("canal_creuse")
	verifier(tech.idee("geometrie"), "le canal éclaire la géométrie")
	etat.ajouter(donnees.technologies_par_id["geometrie"]["apprentissage"].get("cout", {}))
	var g_avant: int = _partie.camp.gestes_chantier(_partie.camp.recette("batir_fontaine"))
	verifier(tech.commencer("geometrie"), "la géométrie s'apprend")
	etat.ajouter({"tablette_argile": 1, "cordelette": 1})
	_partie.combiner({"tablette_argile": 1, "cordelette": 1}, true)
	verifier(etat.quantite("plan_geometre") == 1, "tracer un plan de géomètre")
	var g_apres: int = _partie.camp.gestes_chantier(_partie.camp.recette("batir_fontaine"))
	verifier(g_apres < g_avant, "la géométrie fait bâtir plus vite (%d gestes au lieu de %d)" % [g_apres, g_avant])
	etat.signaler("plan_trace")
	verifier(tech.idee("beton") and tech.idee("astronomie"), "le plan éclaire le béton et l'astronomie")
	etat.ajouter(donnees.technologies_par_id["beton"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("beton"), "le béton s'apprend")
	var fc: Node = _poste("four_a_chaux", depart + Vector2(-100, 60))
	etat.ajouter({"pierre": 3, "bois": 3})
	var chaux0: int = etat.quantite("chaux")
	fc.agir(mid)
	verifier(etat.quantite("chaux") == chaux0 + 2, "le four à chaux cuit le calcaire")
	etat.ajouter({"sable": 2})
	_partie.combiner({"chaux": 1, "sable": 2}, true)
	verifier(etat.quantite("mortier") == 2 and _vus.has("mortier_gache"), "gâcher du mortier")
	_maitriser(tech, "beton")
	etat.ajouter(donnees.technologies_par_id["astronomie"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("astronomie"), "l'astronomie s'apprend")
	_maitriser(tech, "astronomie")
	etat.signaler("mortier_gache")
	verifier(tech.idee("eau_courante"), "le mortier éclaire l'eau courante")
	etat.ajouter(donnees.technologies_par_id["eau_courante"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("eau_courante"), "l'eau courante s'apprend")
	_maitriser(tech, "eau_courante")
	var fo: Node = _poste("fontaine", depart + Vector2(-20, 40))
	_partie.camp._maj_effets()
	verifier(k.canaux.assoiffe(fo), "une fontaine sans canal reste à sec")
	verifier(_partie.hud._habillage().get("fenetre_panneau", "") == "ui/classique/fenetre_classique.png", "l'Antiquité classique habille les fenêtres de marbre et de terre cuite")
	verifier(donnees.habillage_textures.get("ui/sac_panneau.png", "") == "ui/classique/sac_classique.png", "le sac prend l'habit de l'Antiquité classique")
	# --- philosophie, médecine, voies pavées, thermes
	etat.signaler("ostracon_ecrit")
	verifier(tech.idee("philosophie") and tech.idee("medecine"), "les tessons écrits éclairent la philosophie et la médecine")
	for tid in ["philosophie", "medecine"]:
		etat.ajouter(donnees.technologies_par_id[tid]["apprentissage"].get("cout", {}))
		verifier(tech.commencer(tid), "%s s'apprend" % tid)
	etat.ajouter({"herbes": 2, "ortie": 1, "pot": 1})
	_partie.combiner({"herbes": 2, "ortie": 1, "pot": 1}, true)
	verifier(etat.quantite("tisane") == 2 and _vus.has("tisane_preparee"), "préparer des tisanes de plantes")
	_maitriser(tech, "philosophie")
	_maitriser(tech, "medecine")
	_poste("agora", depart + Vector2(60, 90))
	etat.signaler("plan_trace")
	verifier(tech.idee("voie_pavee"), "un plan éclaire les voies pavées (roue et géométrie maîtrisées)")
	etat.ajouter(donnees.technologies_par_id["voie_pavee"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("voie_pavee"), "les voies pavées s'apprennent")
	_maitriser(tech, "voie_pavee")
	var pres: Vector2 = feu_t.position + Vector2(30, 30)
	_partie.camp._maj_effets()
	var v_avant: float = k.vitesse_a(pres)
	_poste("voie_pavee", feu_t.position + Vector2(-60, 60))
	_partie.camp._maj_effets()
	verifier(k.vitesse_a(pres) > v_avant * 1.2, "on marche plus vite sur les voies du camp (%.2f -> %.2f)" % [v_avant, k.vitesse_a(pres)])
	etat.signaler("fontaine_construite")
	verifier(tech.idee("thermes"), "la fontaine éclaire les thermes")
	etat.ajouter(donnees.technologies_par_id["thermes"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("thermes"), "les thermes s'apprennent")
	_maitriser(tech, "thermes")
	var th: Node = _poste("thermes", feu_t.position + Vector2(90, -40))
	_partie.monde.placer_objet("puits", th.position + Vector2(56, 0))      # il leur faut de l'eau
	var s0: float = float(etat.membres[0]["besoins"].get("sante", 100.0))
	etat.membres[0]["besoins"]["sante"] = 40.0
	th.agir(mid)
	verifier(float(etat.membres[0]["besoins"]["sante"]) > 40.0, "un bain aux thermes soigne")
	etat.membres[0]["besoins"]["sante"] = s0
	# --- fin de l'Antiquité et Moyen Âge : moulins, charrue lourde, assolement, collier d'épaule
	verifier(tech.etat("moulin_eau") == "cachee" or tech.etat("moulin_eau") == "eclairee", "le moulin à eau attend")
	tech.etats["mouture"]["etat"] = "maitrisee"
	etat.signaler("canal_creuse")
	verifier(tech.idee("moulin_eau"), "le canal éclaire le moulin à eau")
	etat.ajouter(donnees.technologies_par_id["moulin_eau"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("moulin_eau"), "le moulin à eau s'apprend")
	verifier(_partie.camp.recette("batir_moulin_eau").get("pres_d_eau", false), "le moulin à eau se bâtit au bord de l'eau")
	var mo: Node = _poste("moulin_eau", depart + Vector2(-140, -60))
	etat.ajouter({"ble_amidonnier": 4})
	var far0: int = etat.quantite("farine")
	mo.agir(mid)
	verifier(etat.quantite("farine") == far0 + 4, "le moulin moud quatre mesures de grain d'un coup")
	_maitriser(tech, "moulin_eau")
	etat.signaler("cereales_cultivees")
	verifier(tech.idee("charrue_lourde"), "la récolte éclaire la charrue lourde")
	etat.ajouter(donnees.technologies_par_id["charrue_lourde"]["apprentissage"].get("cout", {}))
	var avant_charrue: Dictionary = _partie.hud._habillage()
	verifier(tech.commencer("charrue_lourde"), "la charrue lourde s'apprend (le moulin à eau est maîtrisé)")
	verifier(donnees.technologies_par_id["charrue_lourde"]["age"] == "ages_intermediaires", "la charrue lourde ouvre l'onglet des âges intermédiaires")
	etat.ajouter({"fer": 2, "bois": 2})
	_partie.faire_au_lieu(bf, "forger_soc")
	verifier(etat.quantite("soc") == 1, "forger un soc de charrue")
	_maitriser(tech, "charrue_lourde")
	verifier(not str(avant_charrue.get("fenetre_panneau", "")).begins_with("ui/medieval/")
		and str(_partie.hud._habillage().get("fenetre_panneau", "")).begins_with("ui/medieval/"),
		"la charrue lourde habille l'interface en Moyen Âge, sans attendre l'imprimerie (%s puis %s)" % [avant_charrue.get("fenetre_panneau", ""), _partie.hud._habillage().get("fenetre_panneau", "")])
	verifier(champs.rendement() == 4 and champs.duree("becher") < 1.0, "la charrue lourde : quatre grains par case, et la terre s'ouvre plus vite")
	etat.signaler("cereales_cultivees")
	etat.ajouter(donnees.technologies_par_id["assolement_triennal"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("assolement_triennal"), "l'assolement triennal s'apprend")
	_maitriser(tech, "assolement_triennal")
	verifier(champs.rendement() == 5, "l'assolement : cinq grains par case")
	etat.signaler("soc_forge")
	etat.ajouter(donnees.technologies_par_id["collier_epaule"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("collier_epaule"), "le collier d'épaule s'apprend")
	_maitriser(tech, "collier_epaule")
	etat.signaler("farine_moulue_moulin")
	etat.ajouter(donnees.technologies_par_id["moulin_vent"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("moulin_vent"), "le moulin à vent s'apprend")
	var mv: Node = _poste("moulin_vent", depart + Vector2(-200, 40))
	etat.ajouter({"orge": 4})
	far0 = etat.quantite("farine")
	mv.agir(mid)
	verifier(etat.quantite("farine") == far0 + 5, "le moulin à vent moud loin de toute rivière")
	# --- fin du Moyen Âge : papier, boussole, lunettes, horloge, haut fourneau, imprimerie
	_maitriser(tech, "moulin_vent")
	etat.signaler("farine_moulue_moulin")
	verifier(tech.idee("papier"), "le moulin éclaire le papier")
	etat.ajouter(donnees.technologies_par_id["papier"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("papier"), "le papier s'apprend")
	etat.ajouter({"fibres": 3, "bois": 1})
	_partie.combiner({"fibres": 3, "bois": 1}, true)
	verifier(etat.quantite("papier") >= 3 and _vus.has("papier_fabrique"), "fabriquer du papier de chiffons")
	_maitriser(tech, "papier")
	_maitriser(tech, "voile")
	_maitriser(tech, "verre")
	etat.signaler("bord_mer")
	verifier(tech.idee("boussole"), "la mer éclaire la boussole")
	etat.ajouter(donnees.technologies_par_id["boussole"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("boussole"), "la boussole s'apprend")
	etat.ajouter({"fer": 1, "bois": 1})
	_partie.combiner({"fer": 1, "bois": 1}, true)
	verifier(etat.quantite("aiguille_aimantee") == 1, "aimanter une aiguille")
	_maitriser(tech, "boussole")
	if trouve:
		verifier(k.vitesse_a(pe) > 1.2 * 1.2, "la boussole garde le cap (vitesse %.2f)" % k.vitesse_a(pe))
	etat.signaler("papier_fabrique")
	verifier(tech.idee("lunettes"), "le papier éclaire les lunettes")
	etat.ajouter(donnees.technologies_par_id["lunettes"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("lunettes"), "les lunettes s'apprennent")
	etat.ajouter({"perles_verre": 2, "bois": 1})
	_partie.combiner({"perles_verre": 2, "bois": 1}, true)
	verifier(etat.quantite("lunettes") == 1, "tailler des lunettes")
	_maitriser(tech, "lunettes")
	etat.signaler("moulin_vent_construit")
	etat.ajouter(donnees.technologies_par_id["horloge"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("horloge"), "l'horloge s'apprend")
	verifier(_partie.camp.recette("batir_horloge").get("unique", false), "une seule tour d'horloge au camp")
	_maitriser(tech, "horloge")
	_poste("horloge", feu_t.position + Vector2(-90, -50))
	etat.signaler("fer_reduit")
	verifier(tech.idee("haut_fourneau"), "le fer éclaire le haut fourneau")
	etat.ajouter(donnees.technologies_par_id["haut_fourneau"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("haut_fourneau"), "le haut fourneau s'apprend")
	var hf: Node = _poste("haut_fourneau", depart + Vector2(200, -60))
	etat.ajouter({"hematite": 3, "charbon_bois": 4})
	var fer0: int = etat.quantite("fer")
	hf.agir(mid)
	verifier(etat.quantite("fonte") == 2, "le haut fourneau coule de la fonte")
	for essai in 3:                       # on coule tant qu'il manque de la fonte, puis on l'affine
		if etat.quantite("fer") == fer0:
			hf.agir(mid)
	verifier(etat.quantite("fer") == fer0 + 2, "affinée, elle donne deux fois plus de fer")
	_maitriser(tech, "haut_fourneau")
	verifier(not tech.age_atteint("ages_intermediaires"), "les âges intermédiaires attendent l'imprimerie")
	etat.signaler("papier_fabrique")
	verifier(tech.idee("imprimerie"), "le papier éclaire l'imprimerie (lunettes maîtrisées)")
	etat.ajouter(donnees.technologies_par_id["imprimerie"]["apprentissage"].get("cout", {}))
	verifier(tech.commencer("imprimerie"), "l'imprimerie s'apprend")
	etat.ajouter({"papier": 4, "plomb": 1, "cuir": 1})
	_partie.combiner({"papier": 4, "plomb": 1, "cuir": 1}, true)
	verifier(etat.quantite("livre") == 3, "imprimer un livre")
	_maitriser(tech, "imprimerie")
	verifier(tech.age_atteint("ages_intermediaires"), "l'imprimerie fait entrer dans les âges intermédiaires")
	verifier(_partie.hud._habillage().get("fenetre_panneau", "").begins_with("ui/medieval/"), "les fenêtres prennent le chêne et l'enluminure")
	var images_manquantes: Array = []
	for a in donnees.ages:
		for e in a.get("etapes", []):
			var txt := JSON.stringify(e.get("interface", {}))
			for m in RegEx.create_from_string("\"(ui/[^\"]+\\.png)\"").search_all(txt):
				if not FileAccess.file_exists("res://assets/" + m.get_string(1)):
					images_manquantes.append(m.get_string(1))
	verifier(images_manquantes.is_empty(), "toutes les images des habillages d'étape existent %s" % str(images_manquantes))

	# --- sauvegarde : la trace reste
	_partie.sauvegarder()
	_partie.charger()
	verifier(_partie.monde.places.any(func(o): return is_instance_valid(o) and o.def["id"] == "scories_fondeur"),
		"les scories restent après le chargement")
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true
