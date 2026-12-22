extends SceneTree
## Capture de l'arbre des savoirs (vue de dessus), pour la validation visuelle.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_arbre.gd -- sortie.png [largeur] [hauteur] [tout] [cran de zoom]
## Avec « tout », l'arbre entier est maîtrisé ; le cran de zoom (-1, 1…) s'ajoute à celui d'ouverture.
## Maîtrise une petite partie de l'arbre (les « ? » suivants s'ouvrent), donne quelques points de
## savoir et un passage d'âge à trouver (fonte du cuivre), puis ouvre le panneau.

var _partie: Node
var _n := 0
var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_arbre.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _tout() -> bool:
	return _args.size() > 3 and _args[3] == "tout"


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 6:
		var t = root.get_node("Technologies")
		for id in (t.etats.keys() if _tout() else ["taille_silex", "maitrise_feu", "travail_peaux", "cordes_fibres", "emmanchement", "abri_branches", "vannerie", "poterie", "broyage_ocre", "moisson_sauvage", "agriculture"]):
			t.etats[id]["etat"] = "eclairee"
			t.maitriser(id)
		t.points = 0
		t.gagner(2)
		_partie.hud.fermer_panneau()
		_partie.hud.basculer("arbre")
		if _args.size() > 4 and int(_args[4]) != 0:
			_partie.hud._arbre.zoomer(int(_args[4]))
	if _n == 40 and _tout():
		_partie.hud._arbre.aller_a_l_age("prehistoire")
	if _n == (400 if _tout() else 50):       # le bandeau du passage d'âge s'en va
		var img := root.get_texture().get_image()
		img.save_png(_args[0] if _args.size() > 0 else "user://capture_arbre.png")
		return true
	return false
