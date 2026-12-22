extends SceneTree
## De l'eau au camp (demande d'Axel, 22/12 : « un puits pour la tribu, pour qu'elle puisse boire ») :
##  - le trou d'eau s'apprend juste après le feu, bien avant le puits, resté à sa date ;
##  - camp loin de l'eau : la tribu s'affaiblit et le guide mène au trou d'eau, de l'arbre au plan ;
##  - trou d'eau ou puits bâti : l'eau ne manque plus, l'état de la tribu ne baisse plus ;
##  - chaque villageois, quelle que soit sa tâche, va y boire, un à la fois ; sinon à la rive proche.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_point_eau.gd [-- graine]

var echecs := 0
var E: Node
var T: Node
var D: Node
var p: Node


func verifier(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "ÉCHEC ") + msg)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_point_eau.json"
	E.effacer_sauvegarde()
	_jouer()


func _attendre(k: int) -> void:
	for i in k:
		await process_frame


func _jouer() -> void:
	await process_frame
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	await _attendre(3)
	var args := OS.get_cmdline_user_args()
	p.nouvelle_partie(int(args[0]) if args.size() > 0 else 7)
	await _attendre(3)
	p.hud.fermer_panneau()
	var camp: Node = p.camp

	T.maitriser("taille_silex")
	verifier(T.etat("trou_eau") == "cachee", "avant le feu, le trou d'eau reste caché")
	T.maitriser("maitrise_feu")
	verifier(T.etat("trou_eau") == "eclairee" and T.etat("puits") == "cachee", "le feu maîtrisé ouvre le trou d'eau, pas encore le puits")
	verifier(int(D.technologies_par_id["trou_eau"]["il_y_a_ans"]) > int(D.technologies_par_id["puits"]["il_y_a_ans"]), "le trou d'eau vient avant le puits")

	# un camp loin de toute eau
	var feu: Vector2 = p.humain.position + Vector2(0, 24)
	p.monde.placer_objet("feu_tribu", feu)
	E.signaler("feu_tribu_allume")
	for i in 4:
		E.ajouter_membre(-1)
	E.ajouter({"mure": 40})
	await _attendre(5)
	camp._maj_effets()
	camp._eau_proche = false
	E.eau_accessible = false
	verifier("eau" in E.manques_tribu(), "camp trop loin de l'eau : la tribu manque d'eau")
	var avant: float = E.etat_tribu
	E._user_tribu(5.0)
	verifier(E.etat_tribu < avant, "et son état baisse")

	# le guide : l'arbre, la fenêtre Bâtiments, ce qui manque au plan, le plan
	var g = p.hud.guide
	var r: Dictionary = camp.recette("creuser_trou_eau")
	var rappel: Dictionary = g.rappels().filter(func(x): return x["id"] == "tribu_soif")[0]
	verifier(rappel["cible"]["recette"] == r["id"] and g.remplie(rappel["quand"]), "le guide parle du trou d'eau")
	T.points = T.prix("trou_eau")
	verifier(g._cible_recette(r, 0).get("ui", "") == "arbre", "savoir à prendre : la flèche montre l'arbre")
	T.maitriser("trou_eau")
	verifier(g._cible_recette(r, 0).get("ui", "") == "camp", "savoir pris : elle montre les bâtiments")
	for id in r["cout"]:
		E.retirer({id: E.disponible(id)})
	var plan: Node = camp.poser_chantier(r, camp.proposer_place(r))
	verifier(g._cible_recette(r, 0).get("objet") != plan, "plan posé, rien en stock : pas encore le plan")
	E.ajouter(r["cout"])
	verifier(g._cible_recette(r, 0).get("objet") == plan, "de quoi creuser : elle montre le plan")
	var gestes := 0
	while not camp.avancer(plan) and gestes < 20:
		gestes += 1
	verifier(camp.points_d_eau().size() == 1, "creusé pièce par pièce en %d gestes" % (gestes + 1))
	_au_sec("trou d'eau")
	await _boivent("trou_eau")

	# le puits rend le même service
	p.monde.retirer_objet(camp.points_d_eau()[0])
	await _attendre(2)
	camp._maj_effets()
	verifier("eau" in E.manques_tribu(), "sans lui, l'eau manque de nouveau")
	var rp: Dictionary = camp.recette("batir_puits")
	p.monde.placer_objet("puits", camp.proposer_place(rp))
	camp._maj_effets()
	_au_sec("puits")
	await _boivent("puits")

	# pas de point d'eau : la rive, si elle est proche
	p.monde.retirer_objet(camp.points_d_eau()[0])
	await _attendre(2)
	var v: Node2D = p.humains.values()[1]
	var rive: Dictionary = p.monde.eau_proche(v.position, 1500.0)
	v.annuler()
	v._geste_restant = 0.0
	v._soif = 0.0
	verifier(v._aller_boire({"boire_au_camp": D.camp["travail"]["boire_au_camp"], "chercher_eau_px": 1500}) == (not rive.is_empty() and int(rive["type"]) != 2), "sans point d'eau, on va à la rive")
	v.aller_vers(feu)
	verifier(not v._boire_ici, "détourné en chemin, il ne boit pas dans le vide")
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ")
	quit(0 if echecs == 0 else 1)


func _au_sec(nom: String) -> void:
	verifier(E.eau_au_camp() and not ("eau" in E.manques_tribu()), "%s : la tribu a de l'eau" % nom)
	var avant: float = E.etat_tribu
	for i in 10:
		E._user_tribu(1.0)
	verifier(E.etat_tribu >= avant, "%s : l'état de la tribu ne baisse plus" % nom)


## Laisse vivre le camp et regarde qui boit au point d'eau id.
func _boivent(id: String) -> void:
	var o: Node = p.camp.points_d_eau()[0]
	var taches := ["libre", "bois", "cueillette", "pierres"]
	var bu := {}
	var ensemble := 0
	var villageois: Array = p.humains.values().filter(func(h): return h != p.humain)
	for i in villageois.size():
		villageois[i]._geste_restant = 0.0       # une gorgée commencée au point d'eau d'avant
		villageois[i].confier(taches[i % 4])
		villageois[i]._soif = i * 3.0
	while p.hud._panneau_nom != "":      # une fiche de savoir ouverte met le jeu en pause
		p.hud.fermer_panneau()
		await process_frame
	Engine.time_scale = 4.0
	for n in 3600:
		await process_frame
		var ici := 0
		for h in villageois:
			if h.occupe() and str(h.sprite.animation).begins_with("boire") and h.position.distance_to(o.position) < 50.0:
				bu[h.membre_id] = true
				ici += 1
		ensemble = maxi(ensemble, ici)
		if bu.size() == villageois.size():
			break
	Engine.time_scale = 1.0
	verifier(bu.size() == villageois.size(), "%s : %d villageois sur %d vus en train d'y boire" % [id, bu.size(), villageois.size()])
	verifier(ensemble == 1, "%s : un à la fois" % id)
