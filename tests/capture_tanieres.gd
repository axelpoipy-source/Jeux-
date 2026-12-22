extends SceneTree
## Captures des tanières d'ours pour la validation visuelle : chaque dessin là où la graine l'a posé, l'ours
## couché puis dressé devant l'entrée, et l'hiver.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_tanieres.gd -- dossier_de_sortie [graine]

var _partie: Node
var _n := 0
var _dossier := "user://"
var _graine := 2
var _vues: Array = []            # tanières à photographier : [id, position]
var _i := 0
var _phase := 0
var _attente := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	if args.size() > 1:
		_graine = int(args[1])
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_tanieres_%d.json" % _graine
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _capture(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier.path_join("%s_%d.png" % [nom, _graine]))
	print("capture ", nom)


func _heure(saison: String, h: float) -> void:
	var donnees = root.get_node("Donnees")
	var jour := float(donnees.population["tribu"]["duree_jour_s"])
	var liste: Array = donnees.saisons["saisons"]
	for k in liste.size():
		if liste[posmod(k + int(donnees.saisons.get("saison_depart", 0)), liste.size())]["id"] == saison:
			root.get_node("Etat").temps_jeu = (k * float(donnees.saisons["duree_jours"]) + 8.0 + h) * jour


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(_graine)
	if _n == 12:
		var gen = _partie.monde.gen
		var vus := {}
		for my in range(-14, 15):
			for mx in range(-14, 15):
				if not gen.morceau_elu(root.get_node("Donnees").carte["tanieres"], mx, my):
					continue
				for o in gen.morceau(mx, my)["objets"]:
					if str(o["id"]).begins_with("taniere_") and not vus.has(o["id"]):
						vus[o["id"]] = true
						_vues.append([o["id"], o["pos"]])
	if _n < 13 or _n < _attente:
		return false
	if _i >= _vues.size():
		quit()
		return true
	for m in root.get_node("Etat").membres:      # les sauts dans le temps ne l'affament pas
		for b in m["besoins"]:
			m["besoins"][b] = 100.0
	var h: Node2D = _partie.humain
	var v: Array = _vues[_i]
	_partie.hud.fermer_panneau()
	h.annuler()
	match _phase:
		0:
			_heure("ete", 0.3)
			h.position = _partie._place_libre_pres_de(v[1] + Vector2(-62, 62))
			_attente = _n + 90
		1:
			_capture(v[0] + "_1_dort")
			h.position = _partie._place_libre_pres_de(v[1] + Vector2(-42, 38))
			_attente = _n + 30
		2:
			_capture(v[0] + "_2_grogne")
			_heure("hiver", 0.35)
			h.position = _partie._place_libre_pres_de(v[1] + Vector2(-70, 66))
			_attente = _n + 500
		3:
			_capture(v[0] + "_3_hiver")
			_i += 1
	_phase = (_phase + 1) % 4
	return false
