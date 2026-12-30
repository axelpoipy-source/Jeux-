extends Node3D
## Le temps qu'il fait, en 3D : ciel qui se couvre, pluie, gouttes qui s'écrasent, neige, brouillard, éclairs, et le vent
## qui couche l'herbe et secoue les arbres. Le temps est celui du jeu (Etat.meteo()) ; réglages : data/vue3d.json « temps ».

var vue: Node3D
var couvert := 0.0                     # 0 ciel dégagé, 1 plafond d'orage
var brume := 0.0                       # brouillard
var flash := 0.0                       # lumière de l'éclair, 0..1
var _pluie: MultiMeshInstance3D
var _neige: MultiMeshInstance3D
var _impacts: MultiMeshInstance3D
var _trait: MeshInstance3D
var _part := {"pluie": 0.0, "neige": 0.0}
var _chute := {"pluie": Vector3.ZERO, "neige": Vector3.ZERO}
var _souffle := 1.0
var _t := 0.0
var _prochain := 0
var _reste := 0.0
var _depuis := 9.0                     # secondes depuis le dernier éclair
var _frappes := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	var c: Dictionary = vue.conf["temps"]
	_pluie = _averse(int(c["gouttes"]), false)
	_neige = _averse(int(c["flocons"]), true)
	_impacts = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _goutte_ecrasee()
	mm.instance_count = int(c["impacts"])
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -500, 0)))
		mm.set_instance_custom_data(i, Color(-9, 1, 0, 0))
	_poser(_impacts, mm, "impact")
	_trait = MeshInstance3D.new()
	_trait.material_override = vue.matiere("eclair")
	_trait.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trait.visible = false
	add_child(_trait)


## Les nuits douces, des lucioles errent au-dessus de l'herbe, plus nombreuses près de l'eau.
var _lucioles: MultiMeshInstance3D = null
var _allumees := 0.0
var _tour := 0


func _allumer_les_lucioles(delta: float, h: Node2D) -> void:
	var c: Dictionary = vue.conf["temps"]["lucioles"]
	var veut := 1.0 if vue.nuit > 0.6 and str(Etat.saison().get("id", "")) in c["saisons"] and str(Etat.meteo().get("id", "")) in ["clair", "nuageux"] and vue.carte.au_grand_air(h.position) else 0.0
	_allumees = move_toward(_allumees, veut, delta * 0.3)
	if _lucioles == null:
		if veut == 0.0:
			return
		_lucioles = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		mm.mesh = q
		mm.instance_count = int(c["n"])
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -500, 0)))
			mm.set_instance_custom_data(i, Color(_rng.randf(), 0, 0, 0))
		_poser(_lucioles, mm, "luciole")
	_lucioles.visible = _allumees > 0.0
	if not _lucioles.visible:
		return
	_lucioles.material_override.set_shader_parameter("force", _allumees)
	var mm: MultiMesh = _lucioles.multimesh
	var ici: Vector3 = vue.vers3(h.position)
	for k in 4:                                  # quelques-unes par image rejoignent le promeneur
		_tour = (_tour + 1) % mm.instance_count
		if mm.get_instance_transform(_tour).origin.distance_to(ici) < float(c["rayon_m"]):
			continue
		var p: Vector2 = h.position + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * float(c["rayon_m"]) * vue.U
		if vue.pret_a(p) and (_tour % 3 == 0 or vue.eau(p + Vector2(60, 0)) > -50.0 or vue.eau(p - Vector2(60, 0)) > -50.0):
			mm.set_instance_transform(_tour, Transform3D(Basis(), Vector3(0, maxf(vue.eau(p), vue.hauteur(p)) + _rng.randf_range(0.5, 1.7), 0) + vue.vers3(p) * Vector3(1, 0, 1)))


func _poser(n: MultiMeshInstance3D, mm: MultiMesh, matiere: String) -> void:
	n.multimesh = mm
	n.material_override = vue.matiere(matiere).duplicate()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5))
	n.visible = false
	add_child(n)


func _averse(nb: int, neige: bool) -> MultiMeshInstance3D:
	var c: Dictionary = vue.conf["temps"]
	var n := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(2, 1)
	q.center_offset = Vector3(0, 0.5, 0)
	mm.mesh = q
	mm.instance_count = nb
	for i in nb:
		mm.set_instance_transform(i, Transform3D())
	_poser(n, mm, "averse")
	var mt: ShaderMaterial = n.material_override
	mt.set_shader_parameter("neige", neige)
	var t: Array = c["flocon_m" if neige else "goutte_m"]
	mt.set_shader_parameter("taille", Vector2(t[0], t[1]))
	mt.set_shader_parameter("boite", Vector3(c["boite_m"][0], c["boite_m"][1], c["boite_m"][0]))
	return n


## Un rond à plat et une gerbe debout, d'une seule pièce.
func _goutte_ecrasee() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.085
	var plat := [Vector3(-r, 0, -r), Vector3(r, 0, -r), Vector3(r, 0, r), Vector3(-r, 0, r)]
	var debout := [Vector3(-0.045, 0.075, 0), Vector3(0.045, 0.075, 0), Vector3(0.045, 0, 0), Vector3(-0.045, 0, 0)]
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for k in 1:
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_color(Color(k, 0, 0))
			st.set_uv(uv[i])
			st.add_vertex([plat, debout][k][i])
	return st.commit()


## Avance d'une image. « h » : le personnage que la caméra suit.
func avancer(delta: float, h: Node2D) -> void:
	_t += delta
	_allumer_les_lucioles(delta, h)
	var c: Dictionary = vue.conf["temps"]
	var m := Etat.meteo()
	var id := str(m.get("id", "clair"))
	var force := float(m.get("force", 0.0))
	var p: Dictionary = m.get("precipitation", {})
	var doux := 1.0 - exp(-delta * 0.8)
	couvert = lerpf(couvert, float(c["couvert"].get(id, 0.0)) * force, doux)
	brume = lerpf(brume, float(c["brume"].get(id, 0.0)) * force, doux)
	var v: Dictionary = m.get("vent", {})
	_souffle = lerpf(_souffle, 1.0 + (float(v.get("force", 0.0)) * force + absf(_vent())) * float(c["vent"]), doux)
	RenderingServer.global_shader_parameter_set("souffle", _souffle)
	RenderingServer.global_shader_parameter_set("nuages", lerpf(0.45, 1.6, couvert))
	for sorte in _part:
		var vise := 0.0
		if p.get("type", "") == sorte:
			vise = force * clampf(float(p.get("gouttes", 200)) / float(c["plein"][sorte]), 0.0, 1.0)
		_part[sorte] = move_toward(_part[sorte], vise, delta * 0.25)
		var n: MultiMeshInstance3D = _pluie if sorte == "pluie" else _neige
		n.visible = _part[sorte] > 0.01
		if not n.visible:
			_chute[sorte] = Vector3.ZERO
			continue
		n.multimesh.visible_instance_count = maxi(1, int(_part[sorte] * n.multimesh.instance_count * vue.finesse))
		var sens := Vector3(float(p.get("vent", 40)) / float(p.get("vitesse", 200)) * signf(_vent() + 0.001), -1.0, 0.12).normalized()
		_sens[sorte] = (_sens[sorte] as Vector3).lerp(sens, doux).normalized()
		_chute[sorte] += (_sens[sorte] as Vector3) * float(c["vitesse"][sorte]) * delta
		var mt: ShaderMaterial = n.material_override
		var oeil: Vector3 = vue.camera.position
		mt.set_shader_parameter("centre", oeil.lerp(vue.vise_vu, 0.75))
		mt.set_shader_parameter("chute", _chute[sorte])
		mt.set_shader_parameter("sens", _sens[sorte])
		mt.set_shader_parameter("force", float(c["opacite"][sorte]) * (0.5 + 0.5 * _part[sorte]))
		mt.set_shader_parameter("flash", flash)
	_eclabousser(delta, h, c)
	_foudroyer(delta, h)


var _sens := {"pluie": Vector3(0.15, -1, 0), "neige": Vector3(0.3, -1, 0)}


func _vent() -> float:
	return float(vue.partie.meteo._vent) if vue.partie.meteo != null else 0.0


## Quelques gouttes par image s'écrasent autour du personnage, sur la terre, la roche ou l'eau.
func _eclabousser(delta: float, h: Node2D, c: Dictionary) -> void:
	_impacts.visible = _part["pluie"] > 0.05
	if not _impacts.visible:
		return
	var mm := _impacts.multimesh
	(_impacts.material_override as ShaderMaterial).set_shader_parameter("instant", _t)
	_reste += delta * _part["pluie"] * mm.instance_count / 0.34
	while _reste >= 1.0:
		_reste -= 1.0
		var a := _rng.randf() * TAU
		var q: Vector2 = h.position + Vector2(cos(a), sin(a)) * sqrt(_rng.randf()) * float(c["impacts_m"]) * vue.U
		if not vue.pret_a(q):
			continue
		var mouille: float = vue.eau(q)
		if mouille < vue.hauteur(q) and vue.herbe_a(q) > 0.25:      # dans l'herbe, rien ne se voit
			continue
		var y := maxf(vue.hauteur(q), mouille) + 0.02
		var ici: Vector3 = vue.vers3_plat(q)
		ici.y = y
		var g := _rng.randf_range(0.7, 1.3) * (1.7 if mouille > y - 0.05 else 1.0)
		mm.set_instance_transform(_prochain, Transform3D(Basis().rotated(Vector3.UP, vue.lacet).scaled(Vector3.ONE * g), ici))
		mm.set_instance_custom_data(_prochain, Color(_t, 0.30 * g, 0, 0))
		_prochain = (_prochain + 1) % mm.instance_count


## L'éclair : au loin devant soi, ou sur l'arbre que la foudre vient de frapper ; la lumière bat deux fois.
func _foudroyer(delta: float, h: Node2D) -> void:
	var mt: Node = vue.partie.meteo
	if mt != null and mt.frappes != _frappes:
		_frappes = mt.frappes
		_depuis = 0.0
		var ou: Vector3
		if mt.arbre_frappe != Vector2.INF:
			ou = vue.vers3(mt.arbre_frappe)
		else:
			var a: float = vue.lacet + PI + _rng.randf_range(-0.55, 0.55)
			ou = vue.vers3(h.position) + Vector3(sin(a), 0, cos(a)) * _rng.randf_range(45.0, 95.0)
			ou.y -= 2.0
		_trait.mesh = _ligne_brisee(ou)
	_depuis += delta
	flash = maxf(exp(-_depuis * 7.0), 0.75 * exp(-(_depuis - 0.16) * 5.0) if _depuis > 0.16 else 0.0)
	if flash < 0.005:
		flash = 0.0
	_trait.visible = flash > 0.12 and _trait.mesh != null
	if _trait.visible:
		(_trait.material_override as ShaderMaterial).set_shader_parameter("force", minf(1.0, flash * 1.5))


func _ligne_brisee(pied: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var loin := pied.distance_to(vue.camera.position)
	var large := 0.10 + loin * 0.006
	var haut := pied + Vector3(_rng.randf_range(-6, 6), 34.0 + loin * 0.25, 0)
	_branche(st, haut, pied, large, 1.0, 2)
	return st.commit()


func _branche(st: SurfaceTool, de: Vector3, a: Vector3, large: float, clair: float, encore: int) -> void:
	var vers: Vector3 = (vue.camera.position - (de + a) * 0.5).normalized()
	var cote := (a - de).cross(vers).normalized()
	var n := 14
	var points: Array[Vector3] = [de]
	var ecart := (a - de).length() * 0.035
	for i in range(1, n):
		points.append(de.lerp(a, float(i) / n) + cote * _rng.randf_range(-ecart, ecart) * 1.6)
	points.append(a)
	for i in n:
		var l0 := large * (1.0 - 0.6 * float(i) / n)
		var l1 := large * (1.0 - 0.6 * float(i + 1) / n)
		var c0 := Color(clair * (1.0 - 0.5 * float(i) / n), 0, 0)
		var c1 := Color(clair * (1.0 - 0.5 * float(i + 1) / n), 0, 0)
		var s := [[points[i] - cote * l0, 0.0, c0], [points[i] + cote * l0, 1.0, c0], [points[i + 1] + cote * l1, 1.0, c1], [points[i + 1] - cote * l1, 0.0, c1]]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(s[k][2])
			st.set_uv(Vector2(s[k][1], 0))
			st.add_vertex(s[k][0])
		if encore > 0 and i > 2 and _rng.randf() < 0.28:
			var fin := points[i] + (a - de) * _rng.randf_range(0.14, 0.3) + cote * _rng.randf_range(-1.0, 1.0) * (a - de).length() * 0.22
			_branche(st, points[i], fin, large * 0.5, clair * 0.55, encore - 1)
