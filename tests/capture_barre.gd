extends SceneTree
## Captures de la barre d'inventaire (demande d'Axel du 22/12) : l'outil ou le vivre en main, le sac
## ouvert au-dessus de la barre, le bouton d'action qui propose de manger.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --resolution 1920x1080 -s tests/capture_barre.gd -- dossier [tactile]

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
	var h = _partie.humain
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 6:
		hud.fermer_panneau()
		if hud.guide:
			hud.guide.visible = false
		if _tactile:
			hud._taille_barre(true)
			hud._taille_bouton_agir(true)
			_partie.joystick._montre = true
			_partie.joystick.queue_redraw()
		etat.ajouter({"hache_polie": 1, "biface": 1, "lance": 1, "torche": 1, "mure": 12, "pomme": 3, "bois": 5, "silex": 7, "feuilles": 9})
		etat.membre(h.membre_id)["besoins"]["nourriture"] = 40.0
	if _n == 40:
		_cap("hache")
		h.sprite.play(h.sprite.animation)
		etat.equiper("lance")
		h._marcher(Vector2(1, 0), 0.016)
	if _n > 40 and _n < 60:
		h._marcher(Vector2(1, 0), 0.016)
	if _n == 60:
		_cap("lance_profil")
		etat.equiper("torche")
	if _n > 60 and _n < 75:
		h._marcher(Vector2(0, -1), 0.016)
	if _n == 75:
		_cap("torche_dos")
		etat.equiper("mure")
	if _n == 90:
		_cap("mure")
		hud.basculer("sac")
	if _n == 130:
		_cap("sac")
		return true
	return false
