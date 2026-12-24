extends SceneTree
## Captures des paysages pour la validation visuelle (remarques 2, 3, 5, 7 et 15 de la critique du
## 24/12) : côte, fleuve, rivière et lac, plaine et forêt l'hiver, premier écran, feu la nuit.
## Mêmes lieux d'une version à l'autre pour une même graine (avant et après). Grottes : capture_grottes.gd.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_paysages.gd -- dossier_de_sortie graine [vue,vue…]

const HIVER := 30.0        # journées écoulées depuis le départ, en été
var _p: Node
var _n := 0
var _args: PackedStringArray
var _vues: Array = []       # [nom, position, temps (en journées), feu ?]
var _attente := 0
var _prete := false


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_paysages.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


## Le sommet le plus proche du départ qui convient, cherché en spirale carrée tous les « pas » sommets.
func _chercher(convient: Callable, pas := 3, r_max := 260) -> Vector2:
	var u: float = _p.monde.case_u
	var c := Vector2i((_p.humain.position / u).round())
	for r in range(4, r_max):
		for k in range(-r, r + 1):
			for d in [Vector2i(k, -r), Vector2i(k, r), Vector2i(-r, k), Vector2i(r, k)]:
				if convient.call(c + d * pas):
					return Vector2(c + d * pas) * u
	return Vector2.INF


## Une rive : terre en q, et des eaux de cette sorte tout près.
func _rive(sorte: String) -> Vector2:
	var g = _p.monde.gen
	return _chercher(func(q): return g.sommet_brut(q.x, q.y)[2] == "" \
		and range(8).filter(func(i): var e := Vector2i((Vector2.from_angle(TAU * i / 8) * 7.0).round()); return g.sommet_brut(q.x + e.x, q.y + e.y)[2] == sorte).size() >= 3)


func _coeur(biome: String) -> Vector2:
	var g = _p.monde.gen
	return _chercher(func(q): return range(9).all(func(i): return g.sommet_brut(q.x + (i % 3 - 1) * 10, q.y + (i / 3 - 1) * 6)[1] == biome))


## Un village posé d'un coup : ce que la neige couvre, d'une époque à l'autre.
func _batir(c: Vector2) -> void:
	for o in _p.monde.autour(c, 330.0):
		if "def" in o:
			o.visible = false
	var k := 0
	for id in ["abri_branches", "tente_peaux", "hutte_herbes", "hutte_mammouth", "maison_torchis", "maison_briques", "grenier",
			"four_potier", "puits", "menhir", "moulin_eau", "thermes", "tas_bois", "granit_1", "calcaire_2"]:
		_p.monde.placer_objet(id, c + Vector2(k % 5 * 100 - 200, k / 5 * 95 - 75))
		k += 1


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_p.nouvelle_partie(int(_args[1]))
	if _n < 12:
		return false
	var etat := root.get_node("Etat")
	var jour := float(etat._tribu()["duree_jour_s"])
	if _vues.is_empty() and not _prete:
		_prete = true
		var depart: Vector2 = _p.humain.position
		_vues = [["depart", depart, 0.3, false], ["cote", _rive("mer"), 0.3, false], ["fleuve", _rive("fleuve"), 0.3, false],
			["riviere", _rive("riviere"), 0.3, false], ["lac", _rive("douce"), 0.3, false],
			["hiver_depart", depart, HIVER + 0.3, false],
			["hiver_plaine", _coeur("plaine"), HIVER + 0.3, false], ["hiver_foret", _coeur("foret"), HIVER + 0.3, false],
			["hiver_batiments", _coeur("plaine"), HIVER + 0.3, false],
			["neiges", _coeur("montagne"), 0.3, false], ["savane", _coeur("savane"), 0.3, false],
			["feu_ete", depart, 0.85, true], ["feu_hiver", depart, HIVER + 0.85, true]]
		if _args.size() > 2:
			_vues = _vues.filter(func(v): return v[0] in _args[2].split(","))
	_p.hud.fermer_panneau()
	_attente -= 1
	if _attente > 0:
		return false
	if _attente == 0:
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [_args[0], _args[1], _vues[0][0]])
		print("capture ", _vues[0][0], " ", _vues[0][1])
		_vues.pop_front()
	if _vues.is_empty():
		quit()
		return true
	var v: Array = _vues[0]
	if v[1] == Vector2.INF:
		print("absent : ", v[0])
		_vues.pop_front()
		return false
	etat.temps_jeu = v[2] * jour
	_p.humain.annuler()
	_p.humain.position = v[1]
	_p.monde.suivre(v[1], true)
	_p._recadrer()
	if v[3]:
		_p.monde.placer_objet("feu_tribu", v[1] + Vector2(0, 26))
	if v[0] == "hiver_batiments":
		_batir(v[1])
	_p.hud.visible = false
	_attente = 45
	return false
