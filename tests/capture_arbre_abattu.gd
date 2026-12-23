extends SceneTree
## Captures d'un arbre qu'on abat (il bascule, touche terre, s'efface ; la souche reste) : une image tous
## les 0,3 s. Usage (avec un affichage) : godot --path . -s tests/capture_arbre_abattu.gd -- dossier [côté x y]

var _partie: Node
var _n := 0
var _t := -1.0
var _i := 0
var _dossier := "user://captures_arbre"
var _cote := Vector2(18, 0)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dossier = a[0]
	if a.size() > 2:
		_cote = Vector2(float(a[1]), float(a[2]))
	DirAccess.make_dir_recursive_absolute(_dossier)
	DisplayServer.window_set_size(Vector2i(960, 540))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_arbre_%d.json" % OS.get_process_id()
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _process(delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n < 12:
		return false
	var h = _partie.humain
	var e = root.get_node("Etat")
	if _n == 12:
		_partie.hud.fermer_panneau()
		_partie.hud.visible = false
		var T: Node = root.get_node("Technologies")
		for t in root.get_node("Donnees").technologies:
			if "abattre" in t.get("effets", {}).get("debloque", []):
				T.etats[t["id"]]["etat"] = "maitrisee"
		var arbre: Node = h.carte.placer_objet("bouleau_1", h.position + _cote)
		e.ajouter({"hache_polie": 1})
		e.equiper("hache_polie")
		h.geste(0.85, func(): arbre.agir(h.membre_id), arbre.position, "abattre")
		_t = 0.0
		return false
	_t += delta
	if _t >= _i * 0.3:
		root.get_texture().get_image().get_region(Rect2i(240, 60, 480, 340)).save_png("%s/%02d.png" % [_dossier, _i])
		_i += 1
	if _t > 6.3:
		print("bois au sac : ", e.inventaire.get("bois", 0))
		e.effacer_sauvegarde()
		quit(0)
		return true
	return false
