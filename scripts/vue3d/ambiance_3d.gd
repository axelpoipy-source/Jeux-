extends Node3D
## La lumière qui vit et les petits détails de l'air (Axel, 1er janvier 2027 : « rajoute de l'éclairage dynamique et du
## détail ») : l'ombre des nuages passe sur le pays, le soleil bas perce entre les arbres, des papillons volent au-dessus
## de l'herbe, des feuilles tombent en automne. Réglages : data/vue3d.json « ambiance ».

var vue: Node3D
var c: Dictionary
var _rng := RandomNumberGenerator.new()
var _derive := Vector2.ZERO
var _origine := Vector2.INF             # celle de la 3D quand les places ont été posées
var _bandes: Dictionary = {}           # « faisceaux », « papillons », « feuilles » -> [MultiMeshInstance3D, force, tour]


func _ready() -> void:
	_rng.seed = 11
	c = vue.conf["ambiance"]
	for id in ["faisceaux", "papillons", "feuilles"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _ailes() if id == "papillons" else _carre()
		mm.instance_count = int(c[id]["n"])
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -500, 0)))
			mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = vue.matiere(str(c[id]["matiere"])).duplicate()
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5))
		n.visible = false
		add_child(n)
		_bandes[id] = [n, 0.0, 0]


func _carre() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	return q


## Deux ailes, de part et d'autre du corps : UV.x dit à quelle distance on est du corps.
func _ailes() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1.0, 1.0]:
		var l := [Vector3(0, 0, -0.35), Vector3(s, 0, -0.85), Vector3(s * 0.9, 0, 0.05), Vector3(0, 0, 0.1), Vector3(s * 0.66, 0, 0.72), Vector3(0, 0, 0.35)]
		for k in [0, 1, 2, 0, 2, 3, 3, 2, 4, 3, 4, 5]:
			st.set_uv(Vector2(absf(l[k].x), l[k].z * 0.5 + 0.5))
			st.set_normal(Vector3.UP)
			st.add_vertex(l[k])
	return st.commit()


func avancer(delta: float, h: Node2D) -> void:
	var temps: Node3D = vue.temps
	var dehors: bool = vue.carte.au_grand_air(h.position) and vue.dedans < 0 and not vue.sous_terre
	var jour: float = (1.0 - vue.nuit) * (1.0 - temps.couvert)
	if _origine != vue.origine:            # le zéro de la 3D a suivi le promeneur : tout reste où c'était sur la carte
		if _origine != Vector2.INF:
			var e: Vector2 = (_origine - vue.origine) / vue.U
			position += Vector3(e.x, 0.0, e.y)
		_origine = vue.origine
	# l'ombre des nuages, qui suit le vent
	var n: Dictionary = c["nuages"]
	_derive += Vector2(0.9, 0.35) * float(n["m_par_s"]) * (0.5 + 0.5 * temps._souffle) * delta
	var ech := 1.0 / float(n["large_m"])
	var ou: Vector2 = (vue.origine / vue.U - _derive) * ech
	RenderingServer.global_shader_parameter_set("nuee", Vector4(fposmod(ou.x, 1.0), fposmod(ou.y, 1.0), float(n["force"]) * jour if dehors else 0.0, ech))
	var saison := str(Etat.saison().get("id", ""))
	var haut: float = vue._soleil.basis.z.y          # 0 à l'horizon, 1 au zénith
	var bas: float = smoothstep(0.08, 0.25, haut) * (1.0 - smoothstep(0.55, 0.85, haut))
	_bande("faisceaux", delta, h, bas * jour if dehors else 0.0, func(p: Vector2) -> bool: return vue.eau(p) < vue.hauteur(p) and _sous_bois(p, c["faisceaux"]))
	_bande("papillons", delta, h, jour * (1.0 - smoothstep(0.02, 0.15, vue._saison().z)) if dehors and saison in c["papillons"]["saisons"] else 0.0, func(p: Vector2) -> bool: return vue.herbe_a(p) > 0.4)
	_bande("feuilles", delta, h, smoothstep(0.1, 0.4, vue._saison().x) if dehors and saison in c["feuilles"]["saisons"] else 0.0, func(p: Vector2) -> bool: return _sous_bois(p, c["feuilles"]))
	_bandes["faisceaux"][0].material_override.set_shader_parameter("vers_soleil", vue._soleil.basis.z)


## Une bande suit le promeneur : ce qui est trop loin revient près de lui, hors de sa vue, un peu par image.
func _bande(id: String, delta: float, h: Node2D, veut: float, bon: Callable) -> void:
	var b: Array = _bandes[id]
	b[1] = move_toward(b[1], clampf(veut, 0.0, 1.0), delta * 0.4)
	var n: MultiMeshInstance3D = b[0]
	n.visible = b[1] > 0.01 and vue.finesse >= float(c[id].get("finesse", 0.0))
	if not n.visible:
		return
	n.material_override.set_shader_parameter("force", b[1])
	var mm := n.multimesh
	var r := float(c[id]["rayon_m"])
	var ici: Vector3 = vue.vers3(h.position)
	for k in 3:
		b[2] = (b[2] + 1) % mm.instance_count
		var o := mm.get_instance_transform(b[2]).origin + position
		if Vector2(o.x - ici.x, o.z - ici.z).length() < r:
			continue
		var p: Vector2 = h.position + Vector2.from_angle(_rng.randf() * TAU) * lerpf(0.55, 0.97, _rng.randf()) * r * vue.U
		if vue.pret_a(p) and bon.call(p):
			mm.set_instance_transform(b[2], Transform3D(Basis(), vue.vers3(p) - position))


func _sous_bois(p: Vector2, r: Dictionary) -> bool:
	var n := 0
	for o in vue.carte.autour(p, float(r["bois_m"]) * vue.U):
		if "def" in o and str(o.def.get("espece", "")) != "" and not o.epuise:
			n += 1
	return n >= int(r["arbres"])
