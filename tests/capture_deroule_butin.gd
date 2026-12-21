extends SceneTree
## Captures du déroulé des ressources ramassées (demande d'Axel, 21/12).
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --fixed-fps 30 --resolution 1920x1080 -s tests/capture_deroule_butin.gd -- dossier [tactile]

var _partie: Node
var _n := 0
var _dossier := "/tmp"
var _tactile := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	_tactile = args.size() > 1
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _cap(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier.path_join(nom + ("_tactile" if _tactile else "") + ".png"))


func _process(_delta: float) -> bool:
	_n += 1
	var etat = root.get_node("Etat")
	var hud = _partie.hud
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 6:
		hud.fermer_panneau()
		if _tactile:
			hud._taille_barre(true)
			hud._taille_bouton_agir(true)
	if _n == 40:
		etat.ajouter({"bois": 2})
	if _n == 55:
		etat.ajouter({"pierre": 1})
	if _n == 70:
		etat.ajouter({"silex": 3})
	if _n == 80:
		etat.ajouter({"bois": 12})
	if _n == 90:
		_cap("deroule")
		hud._basculer_tiroir()
	if _n == 100:
		_cap("deroule_tiroir")
	if _n == 142:
		_cap("deroule_fondu")
	if _n == 180:
		_cap("deroule_fini")
		return true
	return false
