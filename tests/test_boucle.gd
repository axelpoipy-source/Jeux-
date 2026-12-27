extends SceneTree
## Joue automatiquement la boucle de la tranche 0 sur une graine et vérifie chaque étape :
## silex → taille du silex maîtrisée → bois → feu → maîtrise du feu (feu + repas cuisiné)
## → manger, boire → sauvegarde et rechargement identiques.
## Usage : godot --headless --path . -s tests/test_boucle.gd -- [graine]

var p: Node
var E: Node
var T: Node
var echecs := 0


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	E.effacer_sauvegarde()
	p = load("res://scenes/partie.tscn").instantiate()
	root.add_child(p)
	_jouer()


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func attendre(n := 1) -> void:
	for i in n:
		await process_frame


func attendre_geste() -> void:
	await attendre(2)
	while p.humain.occupe():
		await process_frame
	await attendre(1)


func agir_sur_type(id: String) -> bool:
	var meilleur: Node = null
	for o in p.monde.tous_les_objets():
		if is_instance_valid(o) and (o.def["id"] == id or o.def.get("categorie", "") == id) and o.est_interactif():
			if meilleur == null or abs(o.position.x - p.humain.position.x) < abs(meilleur.position.x - p.humain.position.x):
				meilleur = o
	if meilleur == null:
		return false
	p.humain.placer(meilleur.position.x - (50 if meilleur.portee() > 0.0 else 6))
	p.agir_sur(meilleur)
	await attendre_geste()
	return true


func recette(id: String) -> void:
	for r in root.get_node("Donnees").recettes:
		if r["id"] == id:
			p.combiner(r["cout"])
	await attendre_geste()


func _jouer() -> void:
	var args := OS.get_cmdline_user_args()
	var graine := int(args[0]) if args.size() > 0 else 7
	await attendre(3)
	await p.nouvelle_partie(graine)
	await attendre(3)
	Engine.time_scale = 8.0
	print("Graine %d" % graine)
	# la boucle de base se teste sans prédateurs (vérifiés à part, dans test_predateurs)
	for o in p.monde.objets.duplicate():
		if o.def.get("comportement", {}).has("predateur"):
			p.monde.objets.erase(o)
			o.free()

	for i in 11:
		await agir_sur_type("silex_sol")
	verifier(E.quantite("silex") >= 11, "11 silex ramassés (%d)" % E.quantite("silex"))
	verifier(T.idee("taille_silex"), "taille du silex éclairée par le premier silex")
	verifier(not T.est_debloque("abattre"), "abattre impossible avant la taille du silex")
	verifier(T.commencer("taille_silex"), "le premier point de savoir dépensé : taille du silex apprise")
	await attendre(1)
	p.hud.fermer_panneau()   # sa fiche de savoir s'est ouverte
	for i in 3:
		await recette("tailler_eclat")
	verifier(E.quantite("eclat") == 3, "3 éclats taillés")
	while T.etat("taille_silex") != "maitrisee":
		await process_frame
	verifier(T.est_debloque("abattre") and T.est_debloque("chasser"), "taille du silex maîtrisée : abattre et chasser débloqués")
	await attendre(2)
	p.hud.fermer_panneau()
	# chaque geste veut son outil : le biface sert à abattre et à chasser
	for i in 2:
		for g in ["galets_1", "galets_2", "galets_3"]:
			if await agir_sur_type(g):
				break
	verifier(E.quantite("pierre") >= 1, "pierres ramassées à la main (%d)" % E.quantite("pierre"))
	await recette("tailler_biface")
	verifier(E.outil_equipe_pour("abattre") == "biface", "biface taillé, pris en main pour abattre et chasser")

	var garde := 0
	while E.quantite("bois") < 16 and garde < 30:
		garde += 1
		if not await agir_sur_type("branches_sol"):
			await agir_sur_type("arbre")
	verifier(E.quantite("bois") >= 16, "16 bois réunis (%d)" % E.quantite("bois"))

	# allumer : un kit d'allumage (silex, pyrite, amadou) et un allume-feu (feuilles + amadou) par feu
	E.ajouter({"amadou": 3, "feuilles": 4, "silex": 1, "pyrite": 1})
	await recette("monter_kit_allumage")
	verifier(E.quantite("kit_allumage") == 1, "kit d'allumage monté")
	await recette("preparer_allume_feu")
	await recette("preparer_allume_feu")
	verifier(E.quantite("allume_feu") == 2, "deux allume-feu préparés")
	await recette("allumer_feu")
	verifier(p.monde.places.size() == 1, "un feu de camp posé")
	verifier(E.quantite("kit_allumage") == 1, "le kit ne s'use pas")
	verifier(T.idee("maitrise_feu"), "maîtrise du feu éclairée par le premier feu")
	verifier(T.commencer("maitrise_feu"), "les points du premier feu dépensés : maîtrise du feu apprise")
	await attendre(1)
	p.hud.fermer_panneau()
	await recette("allumer_feu")
	await agir_sur_type("lapin")
	verifier(E.quantite("viande_crue") >= 1, "lapin chassé")
	p.humain.placer(p.monde.places[-1].position.x)
	await recette("cuire_viande")
	verifier(E.quantite("viande_cuite") == 1, "viande cuite au feu")
	while T.etat("maitrise_feu") != "maitrisee":
		await process_frame
	verifier(true, "maîtrise du feu maîtrisée")
	await attendre(2)
	p.hud.fermer_panneau()

	var avant: float = E.membres[0]["besoins"]["nourriture"]
	p.manger()
	verifier(E.membres[0]["besoins"]["nourriture"] > avant, "manger la viande cuite nourrit")
	await agir_sur_type("point_eau")
	verifier(E.membres[0]["besoins"]["eau"] >= 99.0, "boire à la rivière")
	verifier(E.vivant, "l'humain a survécu (%d s de jeu)" % int(E.temps_jeu))

	p.sauvegarder()
	var inv: Dictionary = E.inventaire.duplicate()
	var techs: String = JSON.stringify(T.vers_dict())
	var traces: int = p.monde.traces.actives.size()
	await p.charger()
	await attendre(3)
	verifier(E.inventaire == inv, "stock identique après rechargement")
	verifier(JSON.stringify(T.vers_dict()) == techs, "technologies identiques après rechargement")
	verifier(p.monde.traces.actives.size() == traces, "traces identiques après rechargement (%d)" % traces)
	verifier(E.graine == graine, "même graine après rechargement")

	E.effacer_sauvegarde()
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs > 0 else 0)
