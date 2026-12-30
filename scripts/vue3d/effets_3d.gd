extends Node3D
## Ce qui jaillit et se dissipe en 3D : fumée d'une cheminée qui roule, souffle d'un canon, poussière d'une charge,
## éclats de bois, gerbes d'eau, pierres des catapultes, seaux jetés sur le feu. Les effets du jeu à plat sont reconnus
## à leur entrée sur la carte et montrés à leur manière. Réglages : data/vue3d.json « bouffees ».

const Troupe := preload("res://scripts/troupe.gd")
const Ouvrages_ := preload("res://scripts/ouvrages.gd")
const Echelle := preload("res://scripts/echelle_de_siege.gd")
const Seau := preload("res://scripts/porteur_de_seau.gd")

var vue: Node3D
var _suivis: Array = []                # [double, modèle, sorte]
var _objets: Node = null
var _matieres: Dictionary = {}
var _anneau: Mesh = null


## La carte montrée a changé : on guette ce qui y paraît.
func guetter(objets: Node) -> void:
	if _objets == objets:
		return
	_objets = objets
	objets.child_entered_tree.connect(_arrive)


func _arrive(n: Node) -> void:
	if n is Troupe.Eclat or n is Ouvrages_.Copeaux or n is Echelle.Pierre or n is Echelle.Fumee or n is Seau.EauJetee:
		_montrer.call_deferred(n)


func _montrer(n: Node2D) -> void:
	if not is_instance_valid(n) or not vue.active:
		return
	var p: Vector3 = vue.vers3(n.position)
	if p.distance_squared_to(vue.camera.global_position) > 14400.0:
		return
	if n is Troupe.Eclat:
		if n._vie > 0.5:
			souffle("poussiere", p + Vector3.UP * 0.15, Vector3.UP)
		else:                                # sur un bouclier, à hauteur de poitrine
			var q: Vector3 = vue.vers3(n.position + Vector2(0, 14))
			souffle("etincelles", q + Vector3.UP * 1.15, Vector3.UP)
	elif n is Ouvrages_.Copeaux:
		souffle("copeaux", vue.vers3(n.position + Vector2(0, 14)) + Vector3.UP * 1.2, Vector3.UP, clampf(n._grains.size() / 9.0, 0.4, 1.8))
	elif n is Echelle.Fumee:
		var d: Vector3 = Vector3(n._elan.x, 0, n._elan.y).normalized()
		souffle("bombarde", vue.vers3(n.position + Vector2(0, 13)) + Vector3.UP * 1.3, d + Vector3.UP * 0.12)
	elif n is Echelle.Pierre:
		var m: Node3D = vue.scene("boulet_pierre", true)
		add_child(m)
		_suivis.append([n, m, "pierre"])
	elif n is Seau.EauJetee:
		var a: Vector3 = vue.vers3(n.position + n._a + Vector2(0, 14)) + Vector3.UP * 1.1
		var b: Vector3 = vue.vers3(Vector2(n.position.x + n._b.x, n.position.y)) + Vector3.UP * 1.6
		souffle("seau", a, (b - a).normalized() + Vector3.UP * 0.75, a.distance_to(b) / 2.6)
		souffle("vapeur_seau", b, Vector3.UP)


func _process(_delta: float) -> void:
	for x in _suivis.duplicate():
		if not is_instance_valid(x[0]):
			var fin: Vector3 = x[1].position
			souffle("poussiere", fin, Vector3.UP, 1.6)
			x[1].queue_free()
			_suivis.erase(x)
			continue
		var n: Node2D = x[0]
		var u := clampf(n._t / n.vol_s, 0.0, 1.0)
		var a: Vector3 = vue.vers3(n.de + Vector2(0, 24)) + Vector3.UP * 1.9
		var b: Vector3 = vue.vers3(n.vers + Vector2(0, 14)) + Vector3.UP * 0.4
		x[1].position = a.lerp(b, u) + Vector3.UP * a.distance_to(b) * n.arc * 4.0 * u * (1.0 - u)
		x[1].rotation = Vector3(n._t * 7.0, n._t * 3.0, 0)


func _matiere(sorte: String) -> ShaderMaterial:
	if not _matieres.has(sorte):
		var mt := ShaderMaterial.new()
		var c: Dictionary = vue.conf["bouffees"][sorte]
		mt.shader = load("res://assets/shaders/relief/%s.gdshader" % ("eclat" if c.has("grain") else "bouffee"))
		if not c.has("grain"):
			mt.set_shader_parameter("clair", float(c.get("clair", 1.0)))
			mt.set_shader_parameter("plein", float(c.get("plein", 0.3)))
		_matieres[sorte] = mt
	return _matieres[sorte]


## Une source de bouffées (« bouffees » de data/vue3d.json) : elles restent en arrière quand elle avance.
func bouffees(sorte: String, n := 0, large := 1.0) -> CPUParticles3D:
	var c: Dictionary = vue.conf["bouffees"][sorte]
	var e := CPUParticles3D.new()
	e.amount = n if n > 0 else int(c["n"])
	e.lifetime = float(c["vie_s"])
	e.local_coords = false
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	e.emission_sphere_radius = float(c["rayon"]) * large
	e.direction = Vector3.UP
	e.spread = float(c["ouvre"])
	var v: Array = c["vitesse"]
	e.initial_velocity_min = float(v[0])
	e.initial_velocity_max = float(v[1])
	var g: Array = c.get("pousse", [0, 0, 0])
	e.gravity = Vector3(g[0], g[1], g[2])
	e.damping_min = float(c.get("freine", 0.0))
	e.damping_max = float(c.get("freine", 0.0))
	e.angle_max = 360.0
	var t: Array = c["taille"]               # au départ, à la fin
	e.scale_amount_min = float(t[1]) * 0.75
	e.scale_amount_max = float(t[1]) * 1.2
	var k := Curve.new()
	k.add_point(Vector2(0, float(t[0]) / float(t[1])))
	k.add_point(Vector2(0.35, lerpf(float(t[0]) / float(t[1]), 1.0, 0.6)))
	k.add_point(Vector2(1, 1))
	e.scale_amount_curve = k
	var col := Color(str(c["teinte"]))
	var r := Gradient.new()
	r.offsets = PackedFloat32Array([0.0, 0.08, 0.45, 1.0])
	r.colors = PackedColorArray([Color(col, 0.0) if c.get("doux", true) else Color(col, float(c["force"])), Color(col, float(c["force"])), Color(col, float(c["force"]) * 0.6), Color(col, 0.0)])
	e.color_ramp = r
	if c.has("grain"):
		var b := BoxMesh.new()
		b.size = Vector3(c["grain"][0], c["grain"][1], c["grain"][2])
		e.mesh = b
		e.particle_flag_align_y = true
	else:
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		e.mesh = q
	e.material_override = _matiere(sorte)
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.visibility_aabb = AABB(Vector3(-20, -4, -20), Vector3(40, 24, 40))
	return e


## Un seul souffle, en p, vers d.
func souffle(sorte: String, p: Vector3, d: Vector3, fort := 1.0) -> void:
	var e := bouffees(sorte)
	e.one_shot = true
	e.explosiveness = float(vue.conf["bouffees"][sorte].get("coup", 0.92))
	e.direction = d.normalized()
	e.initial_velocity_min *= sqrt(fort)
	e.initial_velocity_max *= sqrt(fort)
	e.amount = maxi(3, int(e.amount * minf(fort, 1.6)))
	add_child(e)
	e.position = p
	e.emitting = true
	get_tree().create_timer(e.lifetime * 2.0 + 0.3).timeout.connect(e.queue_free)
	if sorte in ["canon", "bombarde"]:       # l'éclair du coup
		var l := OmniLight3D.new()
		l.light_color = Color("ffb060")
		l.omni_range = 7.0
		l.light_energy = 5.0
		add_child(l)
		l.position = p + d.normalized() * 0.4
		var t := l.create_tween()
		t.tween_property(l, "light_energy", 0.0, 0.16)
		t.tween_callback(l.queue_free)


## Un anneau au sol, autour des pieds de quelqu'un.
func anneau(couleur: String, rayon: float, large: float) -> MeshInstance3D:
	var l := PackedVector2Array()
	for i in 40:
		l.append(Vector2.from_angle(TAU * i / 40.0) * rayon)
	return ruban(couleur, l, large)


## Un trait clair au sol, le long de ce contour fermé.
func ruban(couleur: String, l: PackedVector2Array, large: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := l.size()
	var sens := -1.0 if Geometry2D.is_polygon_clockwise(l) else 1.0
	var dedans: Array = range(n).map(func(i): return l[i] + ((l[(i + 1) % n] - l[i]).normalized() + (l[i] - l[i - 1]).normalized()).normalized().orthogonal() * -large * sens)
	for i in n:
		var k := (i + 1) % n
		for q in [l[i], l[k], dedans[k], l[i], dedans[k], dedans[i]]:
			st.add_vertex(Vector3(q.x, 0, q.y))
	m.mesh = st.commit()
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.albedo_color = Color(Donnees.couleur(couleur), 0.85)
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position.y = 0.30
	return m


## Quelqu'un d'ici et de ce temps, sans double sur la carte (l'équipage d'un navire).
func figurant(qui: String, n: int, geste: String) -> Node3D:
	var c: Node3D = vue.scene(qui, true)
	vue.robes.vetir(c, vue.robes.quelconque(qui, n))
	var j: AnimationPlayer = c.find_children("*", "AnimationPlayer", true, false)[0]
	j.get_animation(geste).loop_mode = Animation.LOOP_LINEAR
	j.play(geste)
	j.seek(float(absi(n) % 100) / 100.0 * j.current_animation_length)
	return c
