extends Node2D
## Le brouillard de guerre tel qu'on le voit (scripts/brouillard.gd dit ce qui est vu) : une nappe noire aux bords
## effilochés, pâle sur ce qu'on a déjà parcouru. Derrière chaque mur qu'on voit, un rideau de la même nappe se range
## avec les choses de la carte : les pieux se dressent devant, rien ne dépasse au-dessus de leurs pointes. Il ne se
## montre que quand le joueur commande.

var force := 0.0
var objets: Node2D = null                     # là où se rangent les choses de la carte
var _mat := ShaderMaterial.new()
var _mat_rideau: ShaderMaterial
var _rideaux: Dictionary = {}                 # [rang, début, fin] -> Rideau
var _brume: Brouillard = null
var _version := -1
var _mele := 1.0
var _apres: Array = []


func _init() -> void:
	z_index = 45                                  # sur les gens et les arbres, sous les jauges et les ordres
	z_as_relative = false
	visible = false
	_mat.shader = preload("res://assets/shaders/brouillard.gdshader")
	material = _mat
	var c := Brouillard.conf()
	for t in ["ombre", "nappe"]:
		_mat.set_shader_parameter(t, Donnees.couleur(str(c["teintes"][t])))
	_mat.set_shader_parameter("noir", float(c["noir"]))
	_mat.set_shader_parameter("pale", float(c["pale"]))
	_mat_rideau = _mat.duplicate()


func suivre(brume: Brouillard, montre: bool, delta: float) -> void:
	force = move_toward(force, 1.0 if montre and brume != null else 0.0, delta * 1.6)
	visible = force > 0.0 and brume != null
	for k in _rideaux:
		_rideaux[k].visible = visible
	if brume == null:
		_tirer([])
	if not visible:
		return
	if brume != _brume:
		_brume = brume
		_version = -1
		_apres = []
		queue_redraw()
	if _version != brume.version:
		_version = brume.version
		var t := [_image(brume.vus_haut), _image(brume.connus_haut), _image(brume.vus), _image(brume.connus)]
		var avant := t if _apres.is_empty() else _apres
		for q in [[_mat, 0], [_mat_rideau, 2]]:
			q[0].set_shader_parameter("vu_avant", avant[q[1]])
			q[0].set_shader_parameter("vu_apres", t[q[1]])
			q[0].set_shader_parameter("connu_avant", avant[q[1] + 1])
			q[0].set_shader_parameter("connu_apres", t[q[1] + 1])
			q[0].set_shader_parameter("zone", Vector4(brume.origine.x, brume.origine.y, brume.taille.x * brume.pas, brume.taille.y * brume.pas))
		_apres = t
		_mele = 0.0
		_tirer(brume.murs)
	_mele = minf(1.0, _mele + delta / float(Brouillard.conf()["chaque_s"]))
	for m in [_mat, _mat_rideau]:
		m.set_shader_parameter("mele", _mele)
		m.set_shader_parameter("force", force)


func _image(d: PackedByteArray) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(_brume.taille.x, _brume.taille.y, false, Image.FORMAT_L8, d))


## Un rideau par suite de sections sur un même rang.
func _tirer(murs: Array) -> void:
	var voulus := {}
	if not murs.is_empty():
		var cases := murs.map(func(m): return m[0])
		cases.sort_custom(func(a, b): return a.y < b.y or a.y == b.y and a.x < b.x)
		var de: Vector2i = cases[0]
		for i in cases.size():
			if i + 1 == cases.size() or cases[i + 1] != cases[i] + Vector2i(1, 0):
				voulus[[de.y, de.x, cases[i].x]] = true
				if i + 1 < cases.size():
					de = cases[i + 1]
	for k in _rideaux.keys():
		if not voulus.has(k):
			_rideaux[k].queue_free()
			_rideaux.erase(k)
	for k in voulus:
		if _rideaux.has(k) or objets == null:
			continue
		var r := Rideau.new()
		var pas := _brume.pas
		r.position = _brume.origine + Vector2(k[1] * pas, (k[0] + 0.5) * pas - 1.0)      # juste derrière le pied du mur
		r.large = (k[2] - k[1] + 1) * pas
		r.haut = float(Brouillard.conf()["mur_u"]) + pas * 2.0
		r.marge = pas * 1.5
		r.material = _mat_rideau
		objets.add_child(r)
		_rideaux[k] = r


func _draw() -> void:
	if _brume != null:
		draw_rect(Rect2(_brume.origine, Vector2(_brume.taille) * _brume.pas).grow(1500.0), Color.WHITE)


class Rideau extends Node2D:
	var large := 20.0
	var haut := 60.0
	var marge := 30.0

	func _draw() -> void:
		draw_rect(Rect2(-marge, -haut, large + marge * 2.0, haut), Color.WHITE)
