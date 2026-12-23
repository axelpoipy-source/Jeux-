extends SceneTree
## Captures des grottes d'ours pour la validation visuelle : l'entrée le jour (l'ours dort au fond), le
## soir (il rôde devant), sa salle le jour (couché, puis dressé), et vide le soir.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_tanieres.gd -- dossier_de_sortie [graine]

var _partie: Node
var _n := 0
var _dossier := "user://"
var _graine := 2
var _vues: Array = []            # grottes habitées à photographier (objets de generateur_carte)
var _pistes: Array = []          # leurs traces de pas
var _salle := Vector2.ZERO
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
		for my in range(-12, 13):
			for mx in range(-12, 13):
				if _vues.size() < 3 and gen.morceau_elu(root.get_node("Donnees").carte["tanieres"], mx, my):
					_vues.append_array(gen.morceau(mx, my)["objets"].filter(func(o): return o.has("habitee")))
		for v in _vues:
			for o in gen.morceau(floori(v["pos"].x / (gen.n_morceau * gen.case_u)), floori(v["pos"].y / (gen.n_morceau * gen.case_u)))["objets"]:
				if o["id"] == "ours" and o.get("chez", "") == v["cle"]:
					_pistes.append(o["piste"])
		print(_vues.map(func(o): return "%d m du départ" % (o["pos"].distance_to(gen.depart) / 16.0)))
	if _n < 13 or _n < _attente:
		return false
	if _i >= _vues.size():
		quit()
		return true
	for m in root.get_node("Etat").membres:      # les sauts dans le temps ne l'affament pas
		for b in m["besoins"]:
			m["besoins"][b] = 100.0
	var h: Node2D = _partie.humain
	var v: Dictionary = _vues[_i]
	var nom := "grotte%d" % (_i + 1)
	_partie.hud.fermer_panneau()
	h.annuler()
	match _phase:
		7:
			_capture(nom + "_0_piste")
		0:
			_heure("ete", 0.3)
			h.position = _partie._place_libre_pres_de(v["pos"] + Vector2(-62, 62))
			_attente = _n + 90
		1:
			_capture(nom + "_1_jour")
			_heure("ete", 0.58)
			_attente = _n + 60
		2:
			_capture(nom + "_2_soir")
			_heure("ete", 0.3)
			h.position = v["pos"] + Vector2(0, 40)
			_attente = _n + 40
		3:
			for o in _partie.monde.autour(v["pos"], 60.0):
				if o.cle == v["cle"]:
					_partie.entrer_dans_grotte(o)
			root.get_node("Etat").ajouter({"torche": 1})
			root.get_node("Etat").equiper("torche")
			_attente = _n + 120
		4:
			var g = _partie.monde.gen.galerie(_partie.monde.gen.rang_grotte(h.position))
			_salle = g._monde(g.salles.filter(func(q): return q["role"] == "tanniere")[0]["c"])
			h.position = _partie._place_libre_pres_de(_salle + Vector2(-48, 10))
			_partie.monde.suivre(h.position, true)
			_attente = _n + 120
		5:
			_capture(nom + "_3_salle")
			root.get_node("Etat").retirer({"torche": 1})
			_attente = _n + 45
		6:
			_capture(nom + "_4_grogne")
			h.position = _partie._place_libre_pres_de(v["pos"] + Vector2(-62, 62))
			_partie.monde.suivre(h.position, true)
			_attente = _n + 60
			if not _pistes[_i].is_empty():
				h.position = _partie._place_libre_pres_de(_pistes[_i][-1] + Vector2(-20, 20))
				_partie.monde.suivre(h.position, true)
	if _phase == 7:
		_i += 1
	_phase = (_phase + 1) % 8
	return false
