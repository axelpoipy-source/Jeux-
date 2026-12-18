extends SceneTree
## Captures de l'onglet « Mises à jour » (validation visuelle) : l'écran de jeu avec le petit
## rouleau allumé, puis les notes ouvertes.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_mises_a_jour.gd -- jeu.png notes.png [graine]

var _partie: Node
var _n := 0
var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte.json"
	root.get_node("Etat").effacer_sauvegarde()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://mise_a_jour_lue"))
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3 and _args.size() > 2:
		_partie.nouvelle_partie(int(_args[2]))
	if _n == 6:
		_partie.hud.fermer_panneau()
	if _n == 50:
		root.get_texture().get_image().save_png(_args[0])
		_partie.hud.basculer("menu" if _args.size() > 3 else "maj")
	if _n == 80:
		root.get_texture().get_image().save_png(_args[1])
		return true
	return false
