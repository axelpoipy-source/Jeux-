extends SceneTree
## Capture de la fenêtre d'échange : prix en métal pesé au bronze, puis avec les pièces (validation visuelle).
## Usage : xvfb-run godot --path . -s tests/capture_commerce.gd -- dossier_sortie [largeur] [hauteur]

var _partie: Node
var _n := 0
var _args: PackedStringArray
var _dossier := "user://"
var _car: Node = null
var _h := Vector2.ZERO


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 0:
		_dossier = _args[0].trim_suffix("/") + "/"
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_commerce.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _photo(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier + nom)


## Un endroit libre (ni eau, ni arbre) près de p, pour poser un bâtiment de la capture.
func _libre(k: Node, p: Vector2, r := 22.0) -> Vector2:
	for i in 200:
		var q := p + Vector2.from_angle(i * 2.4) * (i * 1.5)
		if k.libre(q, r) and k.eau_a(q) == 0 and k.eau_a(q + Vector2(r, 0)) == 0 and k.eau_a(q - Vector2(r, 0)) == 0:
			return q.round()
	return p


func _process(_delta: float) -> bool:
	_n += 1
	var t = root.get_node("Technologies")
	var e = root.get_node("Etat")
	var k: Node = _partie.monde if _partie else null
	if _n == 3:
		_partie.nouvelle_partie(12345)
		_partie.hud.fermer_panneau()
		e.ajouter({"bronze": 25, "pepite_or": 2, "argent": 2, "peau": 9, "cuir": 2, "viande_sechee": 6, "pieces": 4,
			"pieces_argent": 6, "pieces_bronze": 20})
	if _n == 30:
		_h = _partie.monde.heros.position
		if _args.size() > 3: _partie.hud._taille_barre(true)
		_car = k.placer_objet("caravane_marchande_2", _libre(k, _h + Vector2(20, 60), 30.0))
		t.etats["commerce_etain"]["etat"] = "maitrisee"
		_partie.hud.ouvrir_echange(_car)
	if _n == 60:
		_photo("echange_bronze.png")
		t.etats["poids_mesures"]["etat"] = "maitrisee"
		t.etats["monnaie"]["etat"] = "maitrisee"
		_partie.hud.ouvrir_echange(_car)
	if _n == 90:
		_photo("echange_monnaie.png")
		_car.set_meta("marchandise", "cuivre")
		_partie.hud.ouvrir_echange(_car)
	if _n == 105:
		_photo("echange_cuivre.png")
		_partie.hud.ouvrir_ressource("pieces_argent")
	if _n == 120:
		_photo("page_pieces.png")
		root.get_node("Etat").effacer_sauvegarde()
		return true
	return false
