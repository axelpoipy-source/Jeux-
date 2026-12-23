extends SceneTree
## Captures des repères du joueur : le choix d'un symbole, un repère ouvert, l'écran de jeu.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_epingles.gd -- dossier_sortie [largeur] [hauteur] [tactile]

var _partie: Node
var _n := 0
var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_epingles.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _garder(nom: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_args[0], nom])


func _vue() -> Control:
	for c in _partie.hud._panneau.find_children("*", "Control", true, false):
		if c.has_method("epingler_ici"):
			return c
	return null


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		if "tactile" in _args:
			_partie.hud._taille_barre(true)
		_partie.nouvelle_partie(7)
	if _n < 10:
		return false
	var a = _partie.monde.atlas
	var h: Vector2 = _partie.humain.position
	if _n == 30:
		_partie.hud.guide.set_process(false)
		_partie.hud.guide._carte.visible = false
		_partie.hud.guide._arreter.visible = false
	match _n:
		10:
			for k in 160:
				var ang := k / 160.0 * TAU * 1.5
				var r := 40.0 + k * 3.2
				a.decouvrir(h + Vector2(cos(ang) * r * 2.2, sin(ang) * r), true)
			for e in [["eau", 90, -50], ["plante", -120, 30], ["gibier", 900, -300], ["pierre", -1100, -200],
					["danger", 700, 500], ["abri", -40, -70], ["etoile", 1000, -280]]:
				a.epingler(e[0], h + Vector2(e[1], e[2]))
			a.montrer_epingle("e5", false)
		40:
			_garder("ecran")
			_partie.hud.basculer("carte")
		60:
			_vue()._choisir(h + Vector2(300, 60))
		70:
			_garder("choix")
			_vue()._choisir(h + Vector2(-1100, -200), "e4")
		80:
			_garder("repere_ouvert")
			_vue()._choisir(h)
		90:
			_garder("choix_ici")
			return true
	return false
