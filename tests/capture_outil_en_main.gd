extends SceneTree
## Captures du geste de chaque outil (demandes d'Axel des 20/12 et 23/12) : pour chaque cas (outil,
## geste, côté visé), une image toutes les PAS du mouvement, recadrée sur le personnage.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_outil_en_main.gd -- dossier_sortie [apparence] [mots du nom…]
## apparence : variante du personnage (0 héros, 1 homme, 2 femme). Écrit <cas>_<image>.png ;
## outils/planche_outil_en_main.py en fait une planche et un GIF par cas.

const GESTES := {"abattre": ["hache_polie", "hache_bronze", "hache_fer", "biface"],
	"miner_pic_pierre": ["pic_pierre", "pic_andouiller", "pic_bronze", "pic_fer", "percuteur"],
	"lancer": ["lance", "lance_bronze", "epieu", "arc", "propulseur", "racloir", "biface"],
	"pecher": ["harpon", "filet", "hamecon"], "laver": ["batee"],
	"cueillir": ["faucille", "faucille_bronze", "panier"], "cueillir_haut": ["faucille", "panier"]}
const COTES := {"profil": Vector2(1, 0), "face": Vector2(0, 1), "dos": Vector2(0, -1)}
const PAS := 0.05

var _partie: Node
var _n := 0
var _dossier := "user://captures_outil"
var _variante := 0
var _cas := []
var _i := 0
var _t := 0.0
var _image := 0
var _cible: Node = null              # l'arbre ou le rocher frappé


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dossier = a[0]
	if a.size() > 1:
		_variante = int(a[1])
	for g in GESTES:
		for o in GESTES[g]:
			for c in COTES:
				var nom := "%s_%s_%s" % [o, g, c]
				if a.size() < 3 or Array(a.slice(2)).any(func(m): return m in nom):
					_cas.append([nom, o, g, COTES[c]])
	DirAccess.make_dir_recursive_absolute(_dossier)
	DisplayServer.window_set_size(Vector2i(960, 540))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_outil_%d.json" % OS.get_process_id()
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
	if _n == 12:
		_partie.hud.fermer_panneau()
		_partie.hud.visible = false
		root.get_node("Etat").membre(h.membre_id)["variante"] = _variante
		h._tenue = "?"
		h.mettre_a_jour_apparence()
		_lancer()
		return false
	if not h.occupe():
		_i += 1
		if _i >= _cas.size():
			root.get_node("Etat").effacer_sauvegarde()
			quit(0)
			return true
		_lancer()
		return false
	_t += delta
	if _t >= PAS * _image:
		var img := root.get_texture().get_image()
		var ecran: Vector2 = h.get_global_transform_with_canvas().origin
		var r := Rect2i(int(ecran.x) - 100, int(ecran.y) - 116, 200, 200)
		img.get_region(r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))).save_png("%s/%s_%02d.png" % [_dossier, _cas[_i][0], _image])
		_image += 1
	return false


func _lancer() -> void:
	var h = _partie.humain
	var c: Array = _cas[_i]
	if is_instance_valid(_cible):
		h.carte.places.erase(_cible)
		_cible.queue_free()
	var but: Vector2 = h.position + c[3] * (34.0 if c[2] in ["lancer", "pecher"] else 16.0)
	if c[2] in ["abattre", "miner_pic_pierre"]:
		but += Vector2(0 if c[3].x != 0.0 else -5, 0)      # rarement droit devant
		_cible = h.carte.placer_objet("bouleau_1" if c[2] == "abattre" else "bloc_granite", but)
	var e = root.get_node("Etat")
	for k in e.equipement.keys():
		e.desequiper(k)
	e.ajouter({c[1]: 1})
	e.equiper(c[1])
	var ou = load("res://scripts/outillage.gd")          # à l'exécution : les singletons existent
	var m: Dictionary = ou.reglages(ou.mouvement(c[2], c[1]))
	h.geste(float(m["duree"]), func(): pass, but, c[2])
	_t = 0.0
	_image = 0
