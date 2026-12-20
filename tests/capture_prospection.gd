extends SceneTree
## Capture de la prospection de l'étain (20/12) : les bancs de graviers d'un torrent de montagne,
## d'abord ordinaires, puis, la fonte du cuivre maîtrisée, avec leurs grains noirs de cassitérite ;
## le personnage lave le gravier, batée en main.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_prospection.gd -- dossier_sortie [largeur] [hauteur]

var _partie: Node
var _n := 0
var _args: PackedStringArray
var _dossier := "user://"
var _banc := Vector2.ZERO


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 0:
		_dossier = _args[0].trim_suffix("/") + "/"
	DisplayServer.window_set_size(Vector2i(int(_args[1]) if _args.size() > 2 else 1920, int(_args[2]) if _args.size() > 2 else 1080))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_prospection.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _photo(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier + nom)


func _process(_delta: float) -> bool:
	_n += 1
	var t = root.get_node("Technologies")
	var e = root.get_node("Etat")
	var d = root.get_node("Donnees")
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 8:
		_partie.hud.fermer_panneau()
		var gen = load("res://scripts/generateur_carte.gd").new(7)
		var g: Dictionary = {}
		for x in d.carte["rencontres"]["groupes"]:
			if x["id"] == "filon_etain":
				g = x
		var elus := []
		for my in range(-30, 31):
			for mx in range(-30, 31):
				if gen.morceau_elu(g, mx, my):
					elus.append(Vector2i(mx, my))
		elus.sort_custom(func(a, b): return Vector2(a).length() < Vector2(b).length())
		for o in gen.morceau(elus[0].x, elus[0].y)["objets"]:
			if o["id"] == "graviers_etain":
				_banc = o["pos"]
				break
		_partie.humain.position = _banc + Vector2(-26, 14)
		_partie.monde.suivre(_partie.humain.position, true)
	if _n == 40:
		_photo("prospection_avant.png")
		t.etats["poterie"]["etat"] = "maitrisee"
		t.etats["fonte_cuivre"]["etat"] = "maitrisee"
		t.technologie_maitrisee.emit("fonte_cuivre")
		e.ajouter({"batee": 1, "cassiterite": 3})
		e.equiper("batee")
	if _n == 50:
		_partie.hud.fermer_panneau()
	if _n == 60:
		_photo("prospection_cuivre_fondu.png")
		var fe: Node = _partie.monde.objet_id_proche("graviers_etain", _banc, 4.0)
		if fe:
			_partie.humain.aller_agir(fe)
	if _n == 130:
		_photo("prospection_lavage.png")
		quit(0)
	return false
