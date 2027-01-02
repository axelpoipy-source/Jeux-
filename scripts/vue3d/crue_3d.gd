extends Node3D
## La crue et la digue en 3D (scripts/crue.gd dit jusqu'où va l'eau) : une nappe boueuse qui monte et court autour des murs,
## et le talus de terre et de sacs qu'on lève devant elle. La nappe suit la caméra et se refait par petits bouts.

const PAS := 14.0                      # unités entre deux points de la nappe
const COTE := 92
var vue: Node3D
var _nappe: MeshInstance3D
var _mat: ShaderMaterial
var _signe := ""
var _travail: Souffle.Travail = null
var _coin := Vector2.ZERO
var _y := PackedFloat32Array()         # niveau de l'eau, en mètres, -99 au sec
var _talus: MultiMeshInstance3D
var _signe_talus := ""


func _eau_du_jeu() -> Node:
	var c = vue.carte.cite if vue.carte != null and is_instance_valid(vue.carte) else null
	return c.perils.crue if c != null and not Etat.cite.is_empty() else null


func _process(_delta: float) -> void:
	if not vue.active:
		return
	var c := _eau_du_jeu()
	var monte: bool = c != null and c._eau > 6.0 and c._image != null
	if _nappe != null:
		_nappe.visible = monte
	_suivre_le_talus(c)
	if not monte:
		_travail = null
		_signe = ""
		_y.clear()
		return
	if _travail != null:
		if _travail.avancer(2.5):
			_travail = null
		return
	var ou: Vector2 = (vue.ici() / (PAS * 10.0)).round() * PAS * 10.0
	var signe := "%s%d%s%s" % [ou, int(c._eau / 1.5), c._zone, vue.origine]
	if signe != _signe:
		_signe = signe
		_travail = Souffle.Travail.new(_tendre.bind(c, ou - Vector2.ONE * PAS * COTE / 2.0))


## À quelle hauteur est l'eau de la crue en p, ou -99 s'il est au sec.
func niveau(p: Vector2) -> float:
	if _y.is_empty():
		return -99.0
	var g := Vector2i(((p - _coin) / PAS).round())
	return _y[g.y * COTE + g.x] if g.x >= 0 and g.y >= 0 and g.x < COTE and g.y < COTE else -99.0


func _tendre(c: Node, coin: Vector2) -> void:
	var fond := PackedFloat32Array()
	var prof := PackedVector2Array()
	fond.resize(COTE * COTE)
	prof.resize(COTE * COTE)
	for j in COTE:
		for i in COTE:
			var p := coin + Vector2(i, j) * PAS
			var k := j * COTE + i
			# le bord de l'eau serpente, il n'est pas tiré à la règle
			prof[k] = c.nappe(p + Vector2(sin(p.y * 0.043) + sin(p.y * 0.017 + p.x * 0.021), sin(p.x * 0.039 + 1.7) + sin(p.x * 0.019 - p.y * 0.023)) * 9.0)
			fond[k] = maxf(vue.hauteur(p), vue.eau(p)) if prof[k].x > 0.0 or prof[k].y > 0.0 or (i + j) % 2 == 0 else vue.hauteur(p)
		if Souffle.trop():
			await Souffle.pause()
	for tour in 6:                         # et la boue gagne toute l'eau claire qu'elle touche
		for j in range(1, COTE - 1):
			for i in range(1, COTE - 1):
				var k := j * COTE + i
				if prof[k].x <= 0.05:
					var v := prof[k + 1].max(prof[k - 1]).max(prof[k + COTE]).max(prof[k - COTE])
					if v.x > 0.05 and vue.profondeur(coin + Vector2(i, j) * PAS) > 0.0:
						prof[k] = v
						fond[k] = vue.eau(coin + Vector2(i, j) * PAS)
			if Souffle.trop():
				await Souffle.pause()
	# la surface de l'eau est lisse, le terrain ne l'est pas : elle suit la pente, jamais les bosses
	for sens in [0, 1, 0, 1, 0, 1]:
		var neuf := fond.duplicate()
		for j in COTE:
			for i in COTE:
				var s := 0.0
				for d in [-2, -1, 0, 1, 2]:
					s += fond[j * COTE + clampi(i + d, 0, COTE - 1)] if sens == 0 else fond[clampi(j + d, 0, COTE - 1) * COTE + i]
				neuf[j * COTE + i] = s / 5.0
			if Souffle.trop():
				await Souffle.pause()
		fond = neuf
	var haut: float = float(c.perils.decl("crue")["dessin"]["mur_u"]) / vue.U * 0.62
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	vs.resize(COTE * COTE)
	ns.resize(COTE * COTE)
	cs.resize(COTE * COTE)
	var y := PackedFloat32Array()
	y.resize(COTE * COTE)
	for j in COTE:
		for i in COTE:
			var k := j * COTE + i
			var p := coin + Vector2(i, j) * PAS
			var h := fond[k] + haut * prof[k].x - 0.12
			h = maxf(h, vue.hauteur(p) + 0.34 * prof[k].x * prof[k].x - 0.12)       # au large, aucune butte ni aucun champ ne reste au sec
			if prof[k].x > 0.0:
				h = maxf(h, vue.eau(p) + 0.06)         # la boue couvre aussi l'eau claire de la rivière
			y[k] = h if prof[k].x > 0.05 else -99.0
			vs[k] = Vector3((p.x - vue.origine.x) / vue.U, h, (p.y - vue.origine.y) / vue.U)
			ns[k] = Vector3.UP
			var creux: float = h - vue.hauteur(p)              # une bosse qui affleure a son liseré d'écume
			# la couleur dit les mètres d'eau comme dans eau.gdshader, mais ni le débit de la rivière ni la houle ne la touchent
			cs[k] = Color((1.6 * clampf(creux * 0.75, 0.0, 0.9) * smoothstep(0.0, 0.2, prof[k].x) + 0.4) / 2.4, (clampf(minf(prof[k].y / 48.0, maxf(creux, 0.0) * 0.8), 0.0, 1.0) * 3.0 + 0.6) / 3.6, 0.0, 0.0)
		if Souffle.trop():
			await Souffle.pause()
	var idx := PackedInt32Array()
	for j in COTE - 1:
		for i in COTE - 1:
			var k := j * COTE + i
			if prof[k].x > 0.0 or prof[k + 1].x > 0.0 or prof[k + COTE].x > 0.0 or prof[k + COTE + 1].x > 0.0:
				idx.append_array([k, k + 1, k + COTE + 1, k, k + COTE + 1, k + COTE])
		if Souffle.trop():
			await Souffle.pause()
	if _nappe == null:
		_nappe = MeshInstance3D.new()
		_mat = vue.matiere("eau").duplicate()
		_mat.set_shader_parameter("claire", Color("a98654"))
		_mat.set_shader_parameter("sombre", Color("70502f"))
		_mat.render_priority = 1               # par-dessus l'eau claire de la rivière
		_nappe.material_override = _mat
		_nappe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_nappe)
	_mat.set_shader_parameter("courant", c._courant * 2.6)
	_coin = coin
	_y = y
	if idx.is_empty():
		_nappe.mesh = null
		return
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_NORMAL] = ns
	a[Mesh.ARRAY_COLOR] = cs
	a[Mesh.ARRAY_INDEX] = idx
	var calme := PackedFloat32Array()      # sans ces zéros, la carte graphique y lirait une vague de la mer
	calme.resize(COTE * COTE * 4)
	a[Mesh.ARRAY_CUSTOM0] = calme
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_nappe.mesh = me


## Le talus se lève d'un bloc à l'autre à mesure que les gens y travaillent.
func _suivre_le_talus(c: Node) -> void:
	var digue: Dictionary = c.perils.etat()["digue"] if c != null else {}
	if digue.is_empty() or c._image == null:
		if _talus != null:
			_talus.visible = false
		_signe_talus = ""
		return
	var ici: Vector2 = vue.ici()
	var signe := "%s%d%s%s%s" % [digue.get("k", []), int(float(digue.get("n", 0.0)) * 20.0), vue.origine, c._zone, (ici / 300.0).round()]
	if signe == _signe_talus:
		return
	_signe_talus = signe
	if _talus == null:
		_talus = MultiMeshInstance3D.new()
		_talus.multimesh = MultiMesh.new()
		_talus.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_talus.multimesh.mesh = vue.maillage("digue_talus")
		add_child(_talus)
	_talus.visible = true
	var pts: Array = c.talus(17.0).filter(func(x): return x[0].distance_to(ici) < 900.0 and vue.pret_a(x[0]))
	var n := clampf(float(digue.get("n", 0.0)), 0.0, 1.0)
	_talus.multimesh.instance_count = pts.size()
	for i in pts.size():
		var p: Vector2 = pts[i][0]
		var part := clampf(n * 1.6 - 0.6 * float(absi(hash(Vector2i(p))) % 100) / 100.0, 0.02, 1.0)
		var cap := -float(pts[i][1])
		# le côté des sacs regarde l'eau
		var devant := Vector2.from_angle(float(pts[i][1]) + PI / 2.0)
		if c.nappe(p + devant * 24.0).y < c.nappe(p - devant * 24.0).y and c._eau > 6.0 or c._eau <= 6.0 and _loin(c, p + devant * 24.0) > _loin(c, p - devant * 24.0):
			cap += PI
		_talus.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, cap) * Basis.from_scale(Vector3(float(pts[i][2]) / vue.U * 1.08, part, 1.0)), vue.vers3(p)))


func _loin(c: Node, p: Vector2) -> float:
	var q := Vector2i(((p - c._zone.position) / float(c.perils.decl("crue")["dessin"]["pas_u"])).round()).clamp(Vector2i.ZERO, c._image.get_size() - Vector2i.ONE)
	return c._image.get_pixelv(q).r8
