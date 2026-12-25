extends Node2D
## Le brouillard de guerre tel qu'on le voit (scripts/brouillard.gd dit ce qui est vu) : une nappe sombre aux bords
## effilochés, pâle sur ce qu'on a déjà parcouru. Elle ne se montre que quand le joueur commande.

var force := 0.0
var _mat := ShaderMaterial.new()
var _brume: Brouillard = null
var _version := -1
var _mele := 1.0
var _apres: ImageTexture = null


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


func suivre(brume: Brouillard, montre: bool, delta: float) -> void:
	force = move_toward(force, 1.0 if montre and brume != null else 0.0, delta * 1.6)
	visible = force > 0.0 and brume != null
	if not visible:
		return
	if brume != _brume:
		_brume = brume
		_version = -1
		_apres = null
		queue_redraw()
	if _version != brume.version:
		_version = brume.version
		var d := PackedByteArray()
		d.resize(brume.vus.size() * 2)
		for i in brume.vus.size():
			d[i * 2] = 255 * brume.vus[i]
			d[i * 2 + 1] = 255 * brume.connus[i]
		var t := ImageTexture.create_from_image(Image.create_from_data(brume.taille.x, brume.taille.y, false, Image.FORMAT_RG8, d))
		_mat.set_shader_parameter("avant", _apres if _apres != null else t)
		_mat.set_shader_parameter("apres", t)
		_mat.set_shader_parameter("zone", Vector4(brume.origine.x, brume.origine.y, brume.taille.x * brume.pas, brume.taille.y * brume.pas))
		_apres = t
		_mele = 0.0
	_mele = minf(1.0, _mele + delta / float(Brouillard.conf()["chaque_s"]))
	_mat.set_shader_parameter("mele", _mele)
	_mat.set_shader_parameter("force", force)


func _draw() -> void:
	if _brume != null:
		draw_rect(Rect2(_brume.origine, Vector2(_brume.taille) * _brume.pas).grow(1500.0), Color.WHITE)
