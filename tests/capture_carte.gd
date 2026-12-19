extends SceneTree
## Capture d'écran de la carte vue de dessus, pour la validation visuelle.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_carte.gd -- sortie.png [graine] [dx] [dy] [zoom] [heure] [temps]
## dx, dy : déplacement du personnage depuis le départ (unités du monde) ; heure : fraction du jour
## (au-delà de 1 : jours suivants, pour voir une autre saison) ; temps : le premier moment, à partir
## de cette heure, où il fait ce temps-là (pluie, neige, orage, brouillard…), en pleine force.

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
		_partie.hud._taille_bouton_agir(true)      # bouton d'action à sa taille de téléphone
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
		if _args.size() > 6:
			var d: float = e._duree_periode_meteo()
			for k in 2000:
				var m: Dictionary = e.meteo()
				if m["id"] == _args[6] and m["force"] >= 1.0 and absf(e.heure() - fposmod(float(_args[5]), 1.0)) < 0.08:
					break
				e.temps_jeu += d * 0.25
	if _n == 60:
		var img := root.get_texture().get_image()
		img.save_png(_args[0] if _args.size() > 0 else "user://capture.png")
		return true
	return false
