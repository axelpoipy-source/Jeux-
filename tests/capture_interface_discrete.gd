extends SceneTree
## Captures de l'interface discrète (demande d'Axel du 21/12) : l'écran de jeu (petites icônes,
## réservoirs des besoins), le tiroir ouvert, la fenêtre « Tribu », le petit nom au survol.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --resolution 1920x1080 -s tests/capture_interface_discrete.gd -- dossier [tactile]

var _partie: Node
var _n := 0
var _dossier := ""
var _tactile := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_dossier = args[0] if args.size() > 0 else "/tmp"
	_tactile = args.size() > 1
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _cap(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier.path_join(nom + ".png"))
	print("capture ", nom)


func _process(_delta: float) -> bool:
	_n += 1
	var etat = root.get_node("Etat")
	var hud = _partie.hud
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 6:
		hud.fermer_panneau()
		if hud.guide:
			hud.guide.visible = false
		if _tactile:
			hud._taille_barre(true)
			hud._taille_bouton_agir(true)
		for i in 3:
			etat.ajouter_membre(-1 if i < 2 else 6.0)
		var m: Dictionary = etat.membre(_partie.humain.membre_id)
		m["besoins"]["eau"] = 55.0
		m["besoins"]["nourriture"] = 25.0
		m["besoins"]["sommeil"] = 80.0
	if _n == 40:
		_cap("jeu")
		hud._basculer_tiroir()
	if _n == 55:
		_cap("tiroir")
		hud.basculer("tribu")
	if _n == 75:
		_cap("tribu")
		hud.fermer_panneau()
		# le petit nom au survol de l'icône des savoirs
		var b: Control = hud._boutons_par_nom["arbre"]
		var p: Vector2 = root.get_final_transform() * (hud.transform * b.get_global_rect().get_center())
		Input.warp_mouse(p)
		var ev := InputEventMouseMotion.new()
		ev.position = p
		ev.global_position = p
		root.push_input(ev)
	if _n == 85:
		_cap("survol")
		# tiroir ouvert, la souris sur une de ses icônes : le nom se pose à gauche
		hud._basculer_tiroir()
	if _n == 88:
		var b2: Control = hud._boutons_par_nom["tribu"]
		var p2: Vector2 = root.get_final_transform() * (hud.transform * b2.get_global_rect().get_center())
		Input.warp_mouse(p2)
		var ev2 := InputEventMouseMotion.new()
		ev2.position = p2
		ev2.global_position = p2
		root.push_input(ev2)
	if _n == 90:
		_cap("survol_tiroir")
		hud._basculer_tiroir()
		# une fois la tribu installée au feu : foyer, panier de vivres, gourde
		etat.gestion_tribu = true
		etat.etat_tribu = 60.0
	if _n == 100:
		_cap("tribu_installee")
		hud.basculer("livre")
	if _n == 120:
		_cap("livre")
		return true
	return false
