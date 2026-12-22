extends SceneTree
## Capture de l'atelier avec des pièces posées sur la peau (lisibilité, décor), pour la validation visuelle.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_atelier.gd -- fichier.png [largeur] [hauteur]

const PIECES := ["silex", "bois", "os", "peau", "fibres", "pierre"]

var _partie: Node
var _n := 0
var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_atelier.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	elif _n == 20:
		for id in PIECES:
			root.get_node("Etat").ajouter({id: 3})
		_partie.hud.basculer("fabriquer")
	elif _n == 30:
		var atelier := _trouver(_partie.hud)
		for id in PIECES:
			atelier.poser(id)
	elif _n == 60:
		root.get_texture().get_image().save_png(_args[0] if _args.size() > 0 else "user://atelier.png")
		return true
	return false


func _trouver(n: Node) -> Node:
	if n.has_method("poser_pile"):
		return n
	for e in n.get_children():
		var t := _trouver(e)
		if t:
			return t
	return null
