extends SceneTree
## Captures de l'intérieur des grottes pour la validation visuelle : l'arrivée les mains vides, puis
## chaque salle à la torche, la carte de la grotte, et tout le réseau en pleine lumière.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_grottes.gd -- dossier_de_sortie [graine]

var _partie: Node
var _n := 0
var _dossier := "user://"
var _graine := 7
var _vues: Array = []           # [nom, position] à photographier
var _attente := 0
var _etape := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	if args.size() > 1:
		_graine = int(args[1])
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_grottes.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _capture(nom: String) -> void:
	var img := root.get_texture().get_image()
	if img:
		img.save_png(_dossier.path_join(nom + ".png"))
	print("capture ", nom)


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 20000:
		quit(1)
		return true
	if _n == 3:
		_partie.nouvelle_partie(_graine)
	if _n < 12:
		return false
	_attente -= 1
	if _attente > 0:
		return false
	var etat = root.get_node("Etat")
	var k = _partie.monde
	var h: Node2D = _partie.humain
	if _etape != 11:
		_partie.hud.fermer_panneau()
	match _etape:
		0:
			var g: Node = k.placer_objet("grotte", h.position + Vector2(0, -30))
			g.agir(h.membre_id)
			_attente = 140
		1:
			_capture("1_mains_vides")
			etat.inventaire["torche"] = 1
			etat.equiper("torche")
			_attente = 20
		2:
			_capture("2_entree_torche")
			var gal = k.gen.galerie(0)
			for s in gal.salles:
				if s["role"] in ["entree"]:
					continue
				_vues.append([s["role"] if s["role"] != "" else "salle", gal._monde(s["c"])])
			for c in gal.culs:
				_vues.append(["cul_de_sac", gal._monde(c)])
				break
			for o in gal.objets:
				print(o["id"], " ", o["pos"] - Vector2(gal.origine) * 16)
			_attente = 1
		3:
			if _vues.is_empty():
				_etape += 1
				return false
			h.annuler()
			h.position = _partie._place_libre_pres_de(_vues[0][1])
			_partie._recadrer()
			_attente = 40
			_etape = 10
			return false
		10:
			_capture("3_%d_%s" % [_vues.size(), _vues[0][0]])
			_vues.pop_front()
			_etape = 3
			return false
		4:
			_partie.hud.basculer("carte")
			_attente = 40
			_etape = 11
			return false
	if _etape == 11:
		_capture("4_carte")
		quit(0)
		return true
	_etape += 1
	return false
