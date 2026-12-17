extends SceneTree
## Capture d'écran de la scène principale, pour la validation visuelle.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture.gd -- sortie.png [graine] [x] [ouvrir_panneau]

var _partie: Node
var _n := 0
var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	var etat = root.get_node("Etat")
	etat.effacer_sauvegarde()
	_partie = load("res://scenes/partie.tscn").instantiate()
	root.add_child(_partie)


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3 and _args.size() > 1:
		_partie.nouvelle_partie(int(_args[1]))
	if _n == 8 and _args.size() > 2:
		_partie.humain.placer(float(_args[2]))
	if _n == 10 and _args.size() > 3 and _args[3] != "-":
		_partie.hud.basculer(_args[3])
	if _n == 12 and _args.size() > 4:
		root.get_node("Etat").temps_jeu = float(_args[4]) * float(root.get_node("Etat")._tribu()["duree_jour_s"])
	if _n == 40:
		var img := root.get_texture().get_image()
		img.save_png(_args[0] if _args.size() > 0 else "user://capture.png")
		return true
	return false
