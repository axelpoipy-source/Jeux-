extends SceneTree
## Captures des vrais usages (27/12) : rizière au bord de l'eau, pressoir et sa fenêtre.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --resolution 1920x1080 -s tests/capture_vrais_usages.gd -- dossier

var _p: Node
var _n := 0
var _press: Node
var _dossier := "user://"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		_dossier = OS.get_cmdline_user_args()[0]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_vrais_usages.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _image(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier.path_join(nom + ".png"))
	print("capture ", nom)


func _rive() -> Vector2:
	for d in range(100, 6000, 40):
		for k in 24:
			var q := Vector2.from_angle(TAU * k / 24.0) * d
			if _p.monde.eau_a(q) == 0 and _p.monde.eau_proche(q, 30.0).get("type", 2) != 2:
				return q
	return Vector2.ZERO


var _garage: Node
var _poser_dans := -1
var _four: Node


## Une clairière au sec, dégagée, pour photographier ce qu'on y pose.
func _clairiere() -> Vector2:
	var m: Node = _p.monde
	for d in range(300, 3000, 60):
		for k in 16:
			var q: Vector2 = _p.humain.position + Vector2.from_angle(TAU * k / 16.0) * d
			if m.eau_a(q) == 0 and m.eau_proche(q, 330.0).is_empty():
				return q
	return _p.humain.position


func _suite() -> void:
	_p.humain.position = _clairiere()
	_poser_dans = 25


func _poser() -> void:
	var m: Node = _p.monde
	var c: Vector2 = _p.humain.position
	for o in m.autour(c, 260.0):
		if o.position.distance_to(c) < 260.0:
			m.retirer_objet(o)
	m.placer_objet("poulailler", c + Vector2(-60, -6))
	_garage = m.placer_objet("garage", c + Vector2(110, -20))
	_four = m.placer_objet("haut_fourneau", c + Vector2(20, -80))
	for k in 3:
		m.placer_objet("chien", c + Vector2(22 + k * 24, 22 + (k % 2) * 14))
	root.get_node("Etat").ajouter({"hematite": 6, "charbon_bois": 6, "fonte": 2})


func _process(_d: float) -> bool:
	_n += 1
	if _poser_dans > 0:
		_poser_dans -= 1
		if _poser_dans == 0:
			_poser()
	var E: Node = root.get_node("Etat")
	if _n == 3:
		_p.nouvelle_partie(7)
	if _n == 8:
		_p.hud.fermer_panneau()
		var T: Node = root.get_node("Technologies")
		for id in T.etats:
			T.etats[id]["etat"] = "maitrisee"
		_p.humain.position = _rive()
		E.temps_jeu = 360.0 * 4.0 + 0.4 * float(E._tribu()["duree_jour_s"])
	if _n == 40:
		var c: Node = _p.monde.champs
		var m: Vector2i = c.case_de(_p.humain.position)
		for y in range(-9, 10):
			for x in range(-9, 10):
				var q := m + Vector2i(x, y)
				if Vector2(x, y).length() < 5.5 + 1.2 * sin(x * 0.9) and c.bechable(q)["ok"] and c.au_bord("riz", q):
					c.becher(q)
					c._poser(q, {"c": "riz", "t": E.temps_jeu - 540.0 * (1.6 if x < 0 else 0.6), "av": ""})
		for k in 60:
			var q: Vector2 = _p.humain.position + Vector2.from_angle(k * 0.7) * (70.0 + k * 3)
			if not _p.camp.dans_l_eau(_p.camp.recette("batir_pressoir"), q) and c.zones(Rect2(q - Vector2(40, 40), Vector2(80, 60))).is_empty():
				_press = _p.monde.placer_objet("pressoir", q)
				break
		E.ajouter({"olive": 6, "raisin_sauvage": 3, "huile": 1})
	if _n == 100:
		_image("riziere")
		_p.humain.position = _press.position + Vector2(0, 20)
	if _n == 160:
		_image("pressoir")
		_p.hud.ouvrir_poste(_press)
	if _n == 190:
		_image("pressoir_fenetre")
		_p.hud.fermer_panneau()
		_suite()
	if _n == 250:
		_image("chien_poules")
		_p.hud.ouvrir_poste(_four)
	if _n == 280:
		_image("haut_fourneau")
		return true
	return false
