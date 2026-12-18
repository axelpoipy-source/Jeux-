extends SceneTree
## Capture d'écran de la carte vue de dessus, pour la validation visuelle.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_carte.gd -- sortie.png [graine] [dx] [dy] [zoom] [heure]
## dx, dy : déplacement du personnage depuis le départ (unités du monde) ; heure : fraction du jour.

var _partie: Node
var _n := 0
var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3 and _args.size() > 1:
		_partie.nouvelle_partie(int(_args[1]))
	if _n == 6:
		_partie.hud.fermer_panneau()
		# la manette virtuelle se montre aussi sur la capture (elle n'apparaît que sur écran tactile)
		_partie.joystick._montre = true
		_partie.joystick.queue_redraw()
	if _n == 8 and _args.size() > 3:
		var h: Node2D = _partie.humain
		h.position += Vector2(float(_args[2]), float(_args[3]))
		_partie.monde.suivre(h.position, true)
		_partie._cadrer()
	if _n == 9 and _args.size() > 4:
		_partie._zoom_cible = float(_args[4])
	if _n == 10 and _args.size() > 5:
		var e = root.get_node("Etat")
		e.temps_jeu = float(_args[5]) * float(e._tribu()["duree_jour_s"])
	if _n == 60:
		var img := root.get_texture().get_image()
		img.save_png(_args[0] if _args.size() > 0 else "user://capture.png")
		return true
	return false
