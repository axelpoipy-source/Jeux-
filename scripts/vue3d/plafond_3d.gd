extends Node3D
## Ce que l'on ne voit qu'en regardant par les yeux du personnage (regard_3d.gd) : le plafond d'une pièce, et le jour
## dans l'ouverture de sa porte. Vue de dehors, la pièce reste ouverte par le haut. Un nouveau logis reçoit le sien tout
## seul : poutres et planches, plâtre, chaume ou peaux, d'après ses murs (piece_<nom>.glb) et son « style ».

const BLANC := ["jardin", "moderne", "ouvrier"]
var _jour: MeshInstance3D = null


## nom : le modèle de la pièce ; style : celui de data/carte/interieurs.json, ou « » pour un étage décrit par son plan.
func batir(vue: Node3D, nom: String, style: String, plan: Dictionary) -> void:
	var modele: Node3D = vue.scene("piece_" + nom)
	var points := PackedVector3Array()
	var teinte := Color(0, 0, 0, 0)
	var bati := false
	for m in modele.find_children("*", "MeshInstance3D", true, false) + ([modele] if modele is MeshInstance3D else []):
		for s in m.mesh.get_surface_count():
			var mt: Material = m.mesh.surface_get_material(s)
			if mt == vue.matiere("sol_dedans") or mt == vue.matiere("vitre"):
				continue
			bati = bati or mt == vue.matiere("bati_mur")
			var l: Array = m.mesh.surface_get_arrays(s)
			for p in l[Mesh.ARRAY_VERTEX]:
				points.append(m.transform * p if m != modele else p)
			if l[Mesh.ARRAY_COLOR] != null:
				for k in range(0, l[Mesh.ARRAY_COLOR].size(), 97):
					teinte += Color(l[Mesh.ARRAY_COLOR][k], 1.0)
	modele.free()
	if points.is_empty():
		return
	teinte = teinte / maxf(teinte.a, 1.0)
	var b := AABB(points[0], Vector3.ZERO)
	for p in points:
		b = b.expand(p)
	if bati or style in ["briques", "colombages"] + BLANC:
		_plat(vue, b, style in BLANC or bati and not plan.has("teinte_lampe") and str(plan.get("marches", "")) != "bois", plan)
	else:
		_rond(vue, points, b, style, teinte)
	if bool(plan.get("sans_porte", false)):
		return
	_jour = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(7.0, 4.0)
	_jour.mesh = q
	var mj := StandardMaterial3D.new()
	mj.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mj.cull_mode = BaseMaterial3D.CULL_DISABLED
	# éblouissant, comme le dehors vu d'une pièce sombre : du ciel, puis le sol
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 0.66, 1.0])
	g.colors = PackedColorArray([Color("e6eef2"), Color("fbf3df"), Color("c9cf9c"), Color("8e9a5e")])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	mj.albedo_texture = gt
	_jour.material_override = mj
	_jour.position = Vector3(0, 1.8, b.end.z + 0.7)
	add_child(_jour)
	for m in get_children():
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## nuit : 0 en plein jour, 1 la nuit.
func suivre(vue: Node3D, nuit: float) -> void:
	visible = vue.regard.regarde_seul()
	if visible and _jour != null:
		var c: Array = vue.conf["interieur"]["porte"]
		_jour.material_override.albedo_color = (Color(str(c[0])) * 1.7).lerp(Color(str(c[1])).darkened(0.82), nuit)


# ------------------------------------------------------------------ formes
## Un quadrilatère vu du côté de n ; mat : numéro de matière de bati.gdshaderinc, ou -1 (argile).
func _quad(st: SurfaceTool, l: Array, n: Vector3, c: Color, mat := -1, sur := Vector2.INF) -> void:
	var endroit: bool = (l[2] - l[0]).cross(l[1] - l[0]).dot(n) > 0.0
	var u: Vector3 = (l[1] - l[0]).normalized()
	var v := n.cross(u)
	for k in ([0, 1, 2, 0, 2, 3] if endroit else [0, 2, 1, 0, 3, 2]):
		st.set_normal(n)
		st.set_color(c)
		st.set_uv(Vector2(0.06, (float(mat) + 0.5) / 64.0) if mat >= 0 else Vector2(0.0, 0.0))
		st.set_uv2(Vector2(l[k].dot(u), l[k].dot(v)) if mat >= 0 else Vector2.ZERO)
		st.add_vertex(l[k])


## Une pièce de bois d'un point à l'autre, à quatre faces.
func _perche(st: SurfaceTool, a: Vector3, b: Vector3, r: float, c: Color, mat := -1) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := x.cross(d)
	for k in 4:
		var n := x.rotated(d, k * PI / 2.0)
		var t := y.rotated(d, k * PI / 2.0)
		_quad(st, [a + (n + t) * r, b + (n + t) * r, b + (n - t) * r, a + (n - t) * r], n, c, mat)


func _poser(st: SurfaceTool, mt: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mt
	add_child(mi)


## Un étage : planches sur poutres, ou plâtre ; l'escalier qui monte y perce sa trémie.
func _plat(vue: Node3D, b: AABB, blanc: bool, plan: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := b.end.y - 0.02
	var bois := Color("7a5a3c")
	var c := Color("d9d2c4") if blanc else Color("8c6a47")
	var mat := 0 if blanc else 7
	var x0 := b.position.x
	var x1 := b.end.x
	var z0 := b.position.z
	var z1 := minf(b.end.z, 0.3)
	var trou := Rect2()
	if plan.has("escalier") and int(plan["escalier"][2]) == 1:
		var e: Array = plan["escalier"]
		var s: Node3D = vue.scene("escalier_" + str(plan["marches"]))
		var es := AABB()
		for m in s.find_children("*", "MeshInstance3D", true, false) + ([s] if s is MeshInstance3D else []):
			es = es.merge(m.get_aabb())
		s.free()
		trou = Rect2(es.position.x + float(e[0]) / vue.U, es.position.z + float(e[1]) / vue.U, es.size.x, es.size.z).intersection(Rect2(x0, z0, x1 - x0, z1 - z0))
	var bandes: Array = [Rect2(x0, z0, x1 - x0, z1 - z0)]
	if trou.has_area():
		bandes = [Rect2(x0, z0, x1 - x0, trou.position.y - z0), Rect2(x0, trou.end.y, x1 - x0, z1 - trou.end.y),
			Rect2(x0, trou.position.y, trou.position.x - x0, trou.size.y), Rect2(trou.end.x, trou.position.y, x1 - trou.end.x, trou.size.y)]
		var h := float(Donnees.plans_interieurs["niveau_m"])
		var coins := [trou.position, Vector2(trou.end.x, trou.position.y), trou.end, Vector2(trou.position.x, trou.end.y)]
		for k in 4:
			var p: Vector2 = coins[k]
			var q: Vector2 = coins[(k + 1) % 4]
			var n := trou.get_center() - (p + q) / 2.0
			_quad(st, [Vector3(p.x, y, p.y), Vector3(q.x, y, q.y), Vector3(q.x, y + h, q.y), Vector3(p.x, y + h, p.y)], Vector3(n.x, 0, n.y).normalized(), Color("cfc6b4"), 0)
		_quad(st, [Vector3(trou.position.x, y + h, trou.position.y), Vector3(trou.end.x, y + h, trou.position.y), Vector3(trou.end.x, y + h, trou.end.y), Vector3(trou.position.x, y + h, trou.end.y)], Vector3.DOWN, c, mat)
	for r in bandes:
		if r.size.x > 0.01 and r.size.y > 0.01:
			_quad(st, [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)], Vector3.DOWN, c, mat)
	# le haut du mur de devant, que la vue de dehors laisse ouvert
	_quad(st, [Vector3(x0, 2.15, z1), Vector3(x1, 2.15, z1), Vector3(x1, y + 0.1, z1), Vector3(x0, y + 0.1, z1)], Vector3.FORWARD, c.darkened(0.1), 0 if blanc else 7)
	# des poutres en travers ; sous le plâtre, seulement leur caisson
	var n := maxi(2, roundi((z1 - z0) / (3.0 if blanc else 1.6)))
	for k in range(1, n):
		var z := lerpf(z0, z1, float(k) / n)
		var l: Array = [[x0, x1]]
		if trou.has_area() and z > trou.position.y - 0.12 and z < trou.end.y + 0.12:
			l = [[x0, trou.position.x], [trou.end.x, x1]]
		for t in l:
			if t[1] - t[0] > 0.1:
				_perche(st, Vector3(t[0], y - 0.05, z), Vector3(t[1], y - 0.05, z), 0.10, c.darkened(0.06) if blanc else bois, 0 if blanc else 6)
	_poser(st, vue.matiere("bati_mur"))


## Une hutte : le toit part du haut de ses murs, tout autour, et se ferme au milieu.
func _rond(vue: Node3D, points: PackedVector3Array, b: AABB, style: String, teinte: Color) -> void:
	const N := 28
	var c0 := Vector2(b.get_center().x, minf(b.get_center().z, -b.size.z * 0.4))
	var haut := PackedFloat32Array()
	var loin := PackedFloat32Array()
	haut.resize(N)
	loin.resize(N)
	var large := PackedFloat32Array()
	large.resize(N)
	for p in points:
		var d := Vector2(p.x, p.z) - c0
		if d.length() < b.size.x * 0.22:
			continue
		var k := posmod(roundi(d.angle() / TAU * N), N)
		large[k] = maxf(large[k], d.length())
		if p.y > haut[k]:
			haut[k] = p.y
			loin[k] = d.length()
	var bord := PackedVector3Array()
	var cime := 0.0
	for k in N:
		# la moyenne des voisins : un brin qui dépasse ne fait pas une pointe
		var h := (haut[k] + haut[(k + 1) % N] + haut[(k + N - 1) % N]) / 3.0
		var r := (loin[k] + loin[(k + 1) % N] + loin[(k + N - 1) % N]) / 3.0
		cime = maxf(cime, h)
		bord.append(Vector3(c0.x, minf(h, haut[k]) - 0.16, c0.y) + Vector3(cos(TAU * k / N), 0, sin(TAU * k / N)) * (r + 0.10))
	var faite := Vector3(c0.x, maxf(cime + 0.5, 2.7), c0.y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var chaume := style in ["chaume", "branches", "torchis", "paille"]
	if not chaume:                           # la même peau tannée que les murs
		teinte = Color("a8683a")
	var fond := teinte.darkened(0.45) if chaume else teinte.darkened(0.12)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(style)                 # toujours le même toit
	for k in N:
		var p := bord[k]
		var q := bord[(k + 1) % N]
		var n := (q - p).cross(faite - p).normalized()
		n = n if n.y < 0.0 else -n
		# derrière le haut des murs, là où ils s'arrêtent trop tôt ; jamais devant la porte
		var bas := 2.05 if p.z > -0.9 and absf(p.x) < 1.3 else 0.6
		if minf(p.y, q.y) > bas:
			var m := Vector3(c0.x - p.x, 0, c0.y - p.z).normalized()
			var dp := Vector3(cos(TAU * k / N), 0, sin(TAU * k / N)) * (large[k] + 0.12)
			var dq := Vector3(cos(TAU * (k + 1) / N), 0, sin(TAU * (k + 1) / N)) * (large[(k + 1) % N] + 0.12)
			_quad(st, [p, q, Vector3(c0.x + dq.x, bas, c0.y + dq.z), Vector3(c0.x + dp.x, bas, c0.y + dp.z)], m, fond, -1)
		_quad(st, [p, q, faite, faite], n, fond.lightened(rng.randf() * 0.05), -1)
		if chaume:                           # des brins couchés dans la pente, qui se chevauchent
			for i in 34:
				var a := rng.randf()
				var t := sqrt(rng.randf()) * 0.96
				var pied := p.lerp(q, a).lerp(faite, 1.0 - t)
				var bout := p.lerp(q, clampf(a + rng.randf_range(-0.15, 0.15), 0.0, 1.0)).lerp(faite, 1.0 - maxf(t - rng.randf_range(0.14, 0.34), 0.0))
				var l := (q - p).normalized() * rng.randf_range(0.012, 0.030)
				var dessous := n * rng.randf_range(0.01, 0.05)
				_quad(st, [pied - l + dessous, pied + l + dessous, bout + dessous * 0.4, bout + dessous * 0.4], n, teinte.lightened(rng.randf_range(0.0, 0.35)) if rng.randf() < 0.7 else teinte.darkened(0.25))
	var bois := Color("5f4329")
	for k in range(0, N, 4):                 # les perches, sauf devant la porte, et les cercles qui les tiennent
		if bord[k].z > -0.9 and absf(bord[k].x) < 1.3:
			continue
		_perche(st, bord[k] + Vector3(0, -0.05, 0), faite + Vector3(0, -0.06, 0), 0.032, bois)
	for t in ([0.34, 0.66] if chaume else [0.5]):
		for k in N:
			_perche(st, bord[k].lerp(faite, t) - Vector3(0, 0.09, 0), bord[(k + 1) % N].lerp(faite, t) - Vector3(0, 0.09, 0), 0.020, bois.lightened(0.1))
	_poser(st, vue.matiere("mur"))
