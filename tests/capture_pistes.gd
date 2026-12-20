extends SceneTree
## Captures des pistes « À chercher » (bulle d'aide) et de la fenêtre d'un savoir entrevu.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_pistes.gd -- dossier_sortie [largeur] [hauteur]

var _partie: Node
var _n := 0
var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_pistes.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _sauver(nom: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [_args[0] if _args.size() > 0 else "user://", nom])


func _process(_delta: float) -> bool:
	_n += 1
	var hud = _partie.hud if _partie else null
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 6:
		var t = root.get_node("Technologies")
		var e = root.get_node("Etat")
		for id in ["taille_silex", "maitrise_feu"]:
			t.etats[id]["etat"] = "maitrisee"
		e.ajouter({"bois": 3, "argile": 1})
		t.etats["poterie"]["etat"] = "eclairee"
		hud._sur_piste("poterie")
		t.etats["lit_feuilles"]["etat"] = "eclairee"
		t.commencer("lit_feuilles")
		t.etats["abri_branches"]["etat"] = "eclairee"
		hud._sur_piste("abri_branches")
	if _n == 40:
		hud.basculer("aide")
	if _n == 70:
		_sauver("pistes_aide")
		hud.fermer_panneau()
		hud._ouvrir("savoir", "poterie")
	if _n == 100:
		_sauver("pistes_savoir")
		hud.fermer_panneau()
		hud._ouvrir("savoir", "lit_feuilles")
	if _n == 130:
		_sauver("pistes_savoir_en_cours")
		return true
	return false
