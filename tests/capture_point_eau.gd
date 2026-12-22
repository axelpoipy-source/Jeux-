extends SceneTree
## Captures de l'eau au camp (demande d'Axel, 22/12) : villageois qui boivent au trou d'eau puis au
## puits, étapes du chantier, fenêtre Bâtiments, page du livre.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_point_eau.gd -- dossier_de_sortie [graine]

var p: Node
var _dossier := "user://"


func _initialize() -> void:
	_jouer()


func _attendre(k: int) -> void:
	for i in k:
		await process_frame


func _capture(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dossier.path_join(nom))
	print("capture ", nom)


func _jouer() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	var E: Node = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_capture_point_eau.json"
	E.effacer_sauvegarde()
	await process_frame
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	await _attendre(3)
	p.nouvelle_partie(int(args[1]) if args.size() > 1 else 7)
	await _attendre(3)
	p.hud.fermer_panneau()
	p.hud.guide.arreter()
	for id in ["taille_silex", "maitrise_feu", "trou_eau"]:
		root.get_node("Technologies").maitriser(id)
	var feu: Vector2 = p.humain.position + Vector2(0, 24)
	p.monde.placer_objet("feu_tribu", feu)
	E.signaler("feu_tribu_allume")
	E.ajouter({"mure": 40, "pierre": 3, "bois": 5})
	for i in 4:
		E.ajouter_membre(-1)
	while p.hud._panneau_nom != "":      # les fiches de savoir mettent le jeu en pause
		p.hud.fermer_panneau()
		await process_frame
	E.temps_jeu = 0.35 * float(E._tribu()["duree_jour_s"])
	p._zoom_cible = 2.0
	await _attendre(30)
	var camp: Node = p.camp
	var r: Dictionary = camp.recette("creuser_trou_eau")
	var plan: Node = camp.poser_chantier(r, camp.proposer_place(r, feu + Vector2(60, 30)))
	camp.avancer(plan)
	camp.avancer(plan)
	await _attendre(40)
	await _capture("chantier.png")
	var q: Vector2 = plan.position
	p.monde.retirer_objet(plan)
	await _boire("trou_eau", q)
	p.hud.basculer("camp")
	await _attendre(20)
	await _capture("batiments.png")
	p.hud.fermer_panneau()
	p.monde.retirer_objet(camp.points_d_eau()[0])
	await _boire("puits", camp.proposer_place(camp.recette("batir_puits"), q))
	quit()


func _boire(id: String, q: Vector2) -> void:
	var o: Node = p.monde.placer_objet(id, q)
	var v: Array = p.humains.values().filter(func(h): return h != p.humain)
	for h in v:
		h._soif = 0.0
	for n in 3000:
		await process_frame
		if v.any(func(h): return h.occupe() and str(h.sprite.animation).begins_with("boire") and h._geste_restant < 0.8 and h.position.distance_to(o.position) < 50.0):
			break
	await _capture(id + ".png")
