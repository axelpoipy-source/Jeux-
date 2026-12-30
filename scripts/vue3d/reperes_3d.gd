extends Node3D
## Les repères au sol, en 3D : le cercle où un bâtiment peut se poser et le chemin qui y mène, le cercle que l'on dégage,
## et l'anneau rouge autour de ce qui gêne ou de ce que l'on va démonter. Tout vient des ZonePose du jeu à plat.

const HAUT := 0.34                     # juste au-dessus de l'herbe
const PAS := 0.62                      # un tiret tous les tant de mètres
var vue: Node3D
var _traits: Dictionary = {}           # identifiant de la zone -> {"noeud", "signe", "anneau"}


func _process(_delta: float) -> void:
	var vus := {}
	if vue.active and vue.carte != null:
		for z in get_tree().get_nodes_in_group("zones_pose"):
			if z.is_visible_in_tree():
				vus[z.get_instance_id()] = true
				_montrer(z)
	for id in _traits.keys():
		if not vus.has(id):
			_traits[id]["noeud"].queue_free()
			_traits[id]["anneau"].queue_free()
			_traits.erase(id)


func _montrer(z: Node2D) -> void:
	var id := z.get_instance_id()
	if not _traits.has(id):
		var n := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _carre(Vector2(0.34, 0.115))
		n.multimesh = mm
		n.material_override = _matiere(false)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		var a := MeshInstance3D.new()
		a.mesh = _carre(Vector2(2, 2))
		a.material_override = _matiere(true)
		a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(a)
		_traits[id] = {"noeud": n, "signe": "", "anneau": a}
	var e: Dictionary = _traits[id]
	_designer(e["anneau"], z._gene)
	var signe := str(z._zone, z._plan.round(), vue.origine)
	if signe == e["signe"]:
		return
	e["signe"] = signe
	_tracer(e["noeud"].multimesh, z._zone, z._plan)


func _carre(t: Vector2) -> PlaneMesh:
	var m := PlaneMesh.new()
	m.size = t
	return m


func _matiere(anneau: bool) -> ShaderMaterial:
	var mt: ShaderMaterial = vue.matiere("repere").duplicate()
	var pl: Dictionary = Donnees.camp.get("placement", {})
	var c := Donnees.couleur(str(pl.get("gene_couleur", "ocre_rouge_4") if anneau else pl.get("cercle_couleur", "ciel_4")))
	c.a = 0.95 if anneau else 0.85
	mt.set_shader_parameter("teinte", c)
	mt.set_shader_parameter("anneau", anneau)
	return mt


## L'anneau suit le contour vrai de la chose, un peu plus large qu'elle.
func _designer(a: MeshInstance3D, o) -> void:
	a.visible = is_instance_valid(o) and not o.is_queued_for_deletion()
	if not a.visible:
		return
	var r: float = maxf(0.55, maxf(o.rayon_3d if "rayon_3d" in o else 0.0, o.rect_clic().size.x * 0.5) / vue.U * 1.25)
	a.position = _place(o.position + (o.ecart_3d if "ecart_3d" in o else Vector2.ZERO))
	a.scale = Vector3(r, 1.0, r)
	(a.material_override as ShaderMaterial).set_shader_parameter("finesse", clampf(0.07 / r, 0.03, 0.14))


func _place(p: Vector2) -> Vector3:
	var q: Vector3 = vue.vers3_plat(p)
	q.y = maxf(vue.hauteur(p), vue.eau(p)) + HAUT
	return q


func _tracer(mm: MultiMesh, zone: Array, plan: Vector2) -> void:
	var l: Array = []
	if not zone.is_empty() and float(zone[2]) > 0.0:
		var centre: Vector2 = zone[0]
		var rayon: float = zone[2]
		var n := maxi(12, int(TAU * rayon / vue.U / PAS))
		for k in n:
			var a := TAU * k / n
			l.append([centre + Vector2.from_angle(a) * rayon, a + PI / 2.0])
		var vers := centre - plan
		var d: float = PAS * vue.U
		while d < vers.length() - rayon:          # le chemin jusqu'au cercle, quand le plan est dehors
			l.append([plan + vers.normalized() * d, vers.angle()])
			d += PAS * vue.U
	mm.instance_count = l.size()
	for k in l.size():
		mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, -float(l[k][1])), _place(l[k][0])))
