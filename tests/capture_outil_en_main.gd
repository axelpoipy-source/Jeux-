extends SceneTree
## Captures de l'outil tenu en main pendant les gestes (validation visuelle de la demande d'Axel du
## 20/12) : pour chaque cas (outil, geste, côté visé), toutes les images du geste, recadrées sur
## le personnage. Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_outil_en_main.gd -- dossier_sortie
## Écrit <cas>_<image>.png ; outils/planche_outil_en_main.py en fait une planche et un GIF.

var _partie: Node
var _n := 0
var _dossier := "user://captures_outil"
# [nom, outil, animation de geste, direction visée]
var _cas := [
	["hache_profil", "hache_polie", "abattre", Vector2(20, 0)],
	["hache_face", "hache_polie", "abattre", Vector2(0, 20)],
	["hache_dos", "hache_polie", "abattre", Vector2(0, -20)],
	["biface_profil", "biface", "abattre", Vector2(-20, 0)],
	["pic_profil", "pic_pierre", "miner_pic_pierre", Vector2(20, 0)],
	["lance_face", "lance", "lancer", Vector2(0, 20)],
	["harpon_profil", "harpon", "pecher", Vector2(20, 0)],
	["hache_bronze_dos", "hache_bronze", "abattre", Vector2(0, -20)],
]
var _i := 0
var _image := 0
var _attente := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dossier = a[0]
	DirAccess.make_dir_recursive_absolute(_dossier)
	DisplayServer.window_set_size(Vector2i(960, 540))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_outil.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n < 12:
		return false
	if _n == 12:
		_partie.hud.fermer_panneau()
		var e = root.get_node("Etat")
		for c in _cas:
			e.ajouter({c[1]: 1})
		_lancer()
		return false
	var h = _partie.humain
	if _attente > 0:
		_attente -= 1
		return false
	# capture de l'image en cours, recadrée autour du personnage (écran zoomé x2)
	var img := root.get_texture().get_image()
	var ecran: Vector2 = h.get_global_transform_with_canvas().origin
	var r := Rect2i(int(ecran.x) - 60, int(ecran.y) - 100, 120, 120)
	r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(r).save_png("%s/%s_%d.png" % [_dossier, _cas[_i][0], _image])
	_image += 1
	if _image >= h.sprite.sprite_frames.get_frame_count(h.sprite.animation):
		_i += 1
		if _i >= _cas.size():
			root.get_node("Etat").effacer_sauvegarde()
			quit(0)
			return true
		_lancer()
		return false
	_figer(_image)
	return false


func _lancer() -> void:
	var h = _partie.humain
	var c: Array = _cas[_i]
	root.get_node("Etat").equiper(c[1])
	h._geste_restant = 0.0
	h.geste(1000.0, func(): pass, h.position + c[3], c[2])
	_image = 0
	_figer(0)


func _figer(i: int) -> void:
	var h = _partie.humain
	h.sprite.speed_scale = 0.0
	h.sprite.frame = i
	h._maj_outil_main()
	_attente = 2
