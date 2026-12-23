extends SceneTree
## Capture de l'atelier avec des pièces posées sur la peau (lisibilité, décor), pour la validation visuelle.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_atelier.gd -- fichier.png [largeur] [hauteur] [sol] [choses]
## sol : prairie, foret, desert… (data/ambiance, « atelier.sols ») ; le personnage va à l'endroit le plus proche qui l'a.
## choses : nombre d'objets différents au sac (75 : la liste défile), montrée en bas de course.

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
		if _args.size() > 3:
			_aller(_args[3])
		if _args.size() > 4:
			for id in root.get_node("Donnees").ressources.keys().slice(0, int(_args[4])):
				root.get_node("Etat").inventaire[id] = 2
		_partie.hud.basculer("fabriquer")
	elif _n == 30:
		var atelier := _trouver(_partie.hud)
		for id in PIECES:
			atelier.poser(id)
	elif _n == 40 and _args.size() > 4:
		_trouver(_partie.hud)._stock.scroll_vertical = 100000
	elif _n == 60:
		root.get_texture().get_image().save_png(_args[0] if _args.size() > 0 else "user://atelier.png")
		return true
	return false


func _aller(sol: String) -> void:
	var decor: Dictionary = root.get_node("Donnees").ambiance["atelier"]
	var ici: Vector2 = _partie.humain.position
	for r in range(0, 900, 2):
		for k in 24:
			var q: Vector2 = (ici + Vector2.from_angle(TAU * k / 24.0 + r) * r * _partie.monde.case_u).round()
			if _partie.monde.sol_atelier(q, decor) == sol:
				_partie.humain.position = q
				return
	print("sol introuvable : ", sol)


func _trouver(n: Node) -> Node:
	if n.has_method("poser_pile"):
		return n
	for e in n.get_children():
		var t := _trouver(e)
		if t:
			return t
	return null
