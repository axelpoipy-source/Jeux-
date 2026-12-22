extends SceneTree
## Captures de la résine (validation visuelle, 22/12) : tous les conifères à résine côte à côte,
## entaille fraîche puis perlée ; et le meneur devant un pin, le symbole du prochain geste au-dessus.
## Usage (avec un affichage, ex. xvfb-run) : godot --path . -s tests/capture_resine.gd -- dossier

var _p: Node
var _n := 0
var _dos := "user://captures_resine"
var _arbres := []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dos = a[0]
	DirAccess.make_dir_recursive_absolute(_dos)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_resine.json"
	root.get_node("Etat").effacer_sauvegarde()
	root.get_node("Etat").regler_option("guide", false)
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _process(_d: float) -> bool:
	_n += 1
	var E: Node = root.get_node("Etat")
	var T: Node = root.get_node("Technologies")
	if _n == 3:
		_p.nouvelle_partie(7)
	elif _n == 10:
		_p.hud.fermer_panneau()
		T.etats["taille_silex"]["etat"] = "maitrisee"
		T.etats["emmanchement"]["etat"] = "maitrisee"
		E.ajouter({"biface": 1})
		E.equiper("biface")
		var h: Vector2 = _p.humain.position
		for o in _p.monde.autour(h, 420.0):
			o.visible = false
		var i := 0
		var D: Node = root.get_node("Donnees")
		for id in D.objets:
			if D.objets[id].has("entaille"):
				var o: Node = _p.monde.placer_objet(id, h + Vector2(-200 + (i % 5) * 100, -65 + (i / 5) * 95))
				_arbres.append(o)
				o._entailler()
				i += 1
		_p.humain.position = h + Vector2(-228, -60)
	elif _n == 40:
		_image("fraiche")
		E.temps_jeu += 400.0
	elif _n == 60:
		_image("prete")
		for o in _arbres:
			o.visible = str(o.def["id"]) == "pin_1"
			if o.visible:
				_p.humain.position = o.position + Vector2(-22, 3)
	elif _n == 80:
		_image("symbole_resine")
		for o in _arbres:
			if o.visible:
				_p.agir_sur(o)
	elif _n == 110:
		_image("geste")
	elif _n == 400:
		_image("symbole_bois")
		quit()
		return true
	return false


func _image(nom: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_dos, nom])
