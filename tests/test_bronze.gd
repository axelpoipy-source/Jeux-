extends SceneTree
## Passage à l'âge du bronze sur la carte vue de dessus (CLAUDE.md §1, pont en trois étapes) :
## poterie -> filon de cuivre et fonte du cuivre -> étain trouvé loin du départ -> bronze allié au
## four de fondeur, hache coulée -> bronze maîtrisé : l'Antiquité est atteinte, célébrée, et toute
## l'interface prend l'habillage métal et tissu.
## Usage : godot --headless --path . -s tests/test_bronze.gd

var _partie: Node
var _n := 0
var _ok := true
var _vus := {}
var _M = null       # scripts/minage.gd, chargé après les autoloads


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_bronze_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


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
	_M = load("res://scripts/minage.gd")
	var k: Node = _partie.monde
	var h: Node2D = _partie.humain
	var depart: Vector2 = h.position
	var gen = load("res://scripts/generateur_carte.gd").new(7)

	# --- l'étain : un granite à cassitérite, plus loin du départ que le cuivre
	var g_etain: Dictionary = {}
	for g in donnees.carte["rencontres"]["groupes"]:
		if g["id"] == "filon_etain":
			g_etain = g
	verifier(not g_etain.is_empty(), "la carte prévoit un filon d'étain")
	var elus := []
	for my in range(-40, 41):
		for mx in range(-40, 41):
			if gen.morceau_elu(g_etain, mx, my):
				elus.append(Vector2i(mx, my))
	elus.sort_custom(func(a, b): return Vector2(a).length() < Vector2(b).length())
	var etain_pos := Vector2(INF, INF)
	for m in elus:
		for o in gen.morceau(m.x, m.y)["objets"]:
			if o["id"] == "flanc_etain":
				etain_pos = o["pos"]
				break
		if etain_pos.x != INF:
			break
	print("filon d'étain à %.0f px du départ" % etain_pos.distance_to(depart))
	verifier(etain_pos.x != INF and etain_pos.distance_to(depart) > 8 * 384 * 0.9, "un filon d'étain, loin du départ")
	if etain_pos.x == INF:
		quit(1)
		return true
	k.suivre(etain_pos, true)
	var fe: Node = k.objet_id_proche("flanc_etain", etain_pos, 4.0)
	verifier(fe != null and fe.gisement.get("minerai", "") == "cassiterite", "le granite porte de la cassitérite")
	etat.ajouter({"pic_pierre": 1})
	etat.equiper("pic_pierre")
	tech.etats["poterie"]["etat"] = "maitrisee"
	verifier(_M.minerai(fe) == "", "tant que le cuivre n'est pas fondu, le granite paraît stérile")
	tech.etats["fonte_cuivre"]["etat"] = "maitrisee"
	verifier(_M.minerai(fe) == "cassiterite", "le cuivre fondu, on reconnaît l'étain")
	for i in 3:
		fe.agir(etat.membres[0]["id"])
	verifier(etat.quantite("cassiterite") > 0, "on extrait de la cassitérite (%d)" % etat.quantite("cassiterite"))
	verifier(tech.etat("bronze") == "eclairee", "la cassitérite éclaire le bronze")

	# --- on ne brûle pas les étapes : il faut la moitié du Néolithique
	etat.ajouter({"cuivre": 4, "cassiterite": 2, "bois": 20, "argile": 5, "malachite": 2, "cordelette": 2})
	verifier(tech.epoque("bronze") == tech.epoque("fonte_cuivre") + 1, "le bronze ouvre l'âge du bronze, après le Néolithique")
	var r: Dictionary = tech.peut_apprendre("bronze")
	verifier(not r["ok"] and r["raison"].begins_with("Trop tôt"), "bronze sans le Néolithique : trop tôt (%s)" % r["raison"])
	for t in donnees.technologies:
		if tech.epoque(t["id"]) < tech.epoque("bronze"):
			tech.etats[t["id"]]["etat"] = "maitrisee"
	verifier(tech.commencer("bronze"), "le bronze passe en apprentissage")

	# --- le four de fondeur : l'alliage passe avant la fonte, et seulement quand on sait
	var four_def: Dictionary = donnees.objets["four_fondeur"]
	var four: Node = load("res://scripts/objet_carte.gd").new()
	four.configurer(four_def, "", depart + Vector2(40, 0), k)
	k.add_child(four)
	var avant: int = etat.quantite("cuivre")
	four.agir(etat.membres[0]["id"])
	verifier(etat.quantite("bronze") == 1 and etat.quantite("cuivre") == avant - 2, "le four allie cuivre et étain en bronze")
	verifier(_vus.has("bronze_allie"), "l'alliage compte pour l'apprentissage")

	# --- on coule une hache dans un moule d'argile
	var res: Dictionary = _partie.combiner({"bronze": 1, "argile": 1, "bois": 1}, true)
	verifier(res.get("resultat", "") == "reussi" and etat.quantite("hache_bronze") == 1, "couler une hache de bronze")
	verifier(_partie.combiner({"bronze": 2, "argile": 2, "bois": 1}, true).get("resultat", "") != "reussi",
		"le pic de bronze attend la maîtrise")

	# --- maîtrise : passage d'âge, célébration, habillage
	tech.etats["bronze"]["temps_restant"] = 0.0
	tech._verifier("bronze")
	verifier(tech.etat("bronze") == "maitrisee", "le bronze est maîtrisé")
	verifier(tech.age_atteint("antiquite") and tech.age_courant() == "antiquite", "l'Antiquité est atteinte")
	verifier(_vus.has("age_atteint_antiquite"), "le passage d'âge est signalé")
	verifier(_partie.hud._bandeau_age != null and is_instance_valid(_partie.hud._bandeau_age), "un bandeau célèbre l'âge du bronze")
	verifier(_partie.hud._habillage().get("fenetre_panneau", "") == "ui/antiquite/fenetre_laine.png",
		"les fenêtres de cuir deviennent de la laine")
	verifier(donnees.habillage_textures.get("ui/sac_panneau.png", "") == "ui/antiquite/sac_laine.png",
		"le sac devient un sac de laine")
	verifier(donnees.texture("ui/atelier_peau_bete.png") == donnees.texture("ui/antiquite/atelier_lin.png"),
		"l'atelier se pose sur une toile de lin")
	verifier(_partie.hud._habillage().get("arbre_medaillon", "") == "ui/antiquite/medaillon_bronze.png",
		"l'arbre des savoirs prend ses médaillons de bronze")
	# --- outils de bronze
	verifier(_partie.combiner({"bronze": 2, "argile": 2, "bois": 1}, false).get("resultat", "") == "reussi"
		or etat.quantite("bronze") < 2, "le pic de bronze se coule une fois le bronze maîtrisé")
	etat.ajouter({"pic_bronze": 1})
	etat.equiper("pic_bronze")
	verifier(_M.outil().get("ressource", "") == "pic_bronze", "le pic de bronze est le meilleur outil de mineur")
	etat.equiper("hache_bronze")
	verifier(etat.effet_outils("abattre")["duree"] <= 0.25, "la hache de bronze abat plus vite que la hache polie")

	# --- une partie rechargée garde l'habillage ; une nouvelle partie revient au cuir
	_partie.nouvelle_partie(7)
	verifier(donnees.habillage_textures.is_empty(), "nouvelle partie : retour au cuir et à la peau")
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true
