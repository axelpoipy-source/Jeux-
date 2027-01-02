extends Node3D
## Ce qui vole quand on travaille (éclats, copeaux, feuilles, gouttes, poussière, buée, étincelles) et ce qui reste au
## sol (empreintes, flaques, souches, cendres…). Tout vient du jeu à plat : Effets et Traces ; ici, on le montre.
## Réglages : data/vue3d.json « effets ».

const PLACES := 400
var vue: Node3D
var _grains: MultiMesh
var _pas: MultiMesh
var _signe_pas := ""
var _posees: Dictionary = {}           # identifiant du dessin à plat -> le noeud en 3D
var _attente := 0.0
var _origine := Vector2.INF
var _conf: Dictionary


func _ready() -> void:
	_conf = vue.conf["effets"]
	_grains = _nappe(vue.matiere("grain"), QuadMesh.new(), PLACES)
	var pied := PlaneMesh.new()
	pied.size = Vector2(1, 1)
	var mt: ShaderMaterial = vue.matiere("marque").duplicate()
	mt.set_shader_parameter("empreinte", true)
	_pas = _nappe(mt, pied, 600)


func _nappe(mt: Material, me: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = me
	mm.instance_count = n
	mm.visible_instance_count = 0
	var noeud := MultiMeshInstance3D.new()
	noeud.multimesh = mm
	noeud.material_override = mt
	noeud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	noeud.custom_aabb = AABB(Vector3(-500, -60, -500), Vector3(1000, 200, 1000))
	add_child(noeud)
	return mm


func _process(delta: float) -> void:
	if not vue.active or vue.carte == null:
		_grains.visible_instance_count = 0
		return
	_voler()
	if Engine.get_process_frames() % 2 == 0:
		_fouler()
	_attente -= delta
	if _attente <= 0.0:
		_attente = 0.1
		_poser()


# ------------------------------------------------------------------ ce qui vole
func _voler() -> void:
	var l: Array = vue.carte.effets._parts if vue.carte.effets != null else []
	var n := 0
	var formes: Dictionary = _conf["formes"]
	for q in l:
		if n >= PLACES:
			break
		var d: Dictionary = q[8]
		if not d.has("id_3d"):
			d["id_3d"] = _nom(d)
		var f: Array = formes.get(d["id_3d"], _conf["defaut"])
		var vie: float = q[4] / q[5]
		var c: Color = (q[6] as Color).srgb_to_linear()
		c.a = q[6].a * clampf((1.0 - vie) / maxf(0.001, float(d.get("fondu", 0.3))), 0.0, 1.0)
		var p: Vector2 = q[0]
		var bal := float(d.get("balancement", 0))
		if bal > 0.0 and not q[10]:
			p.x += sin(q[4] * 6.0 + q[9]) * bal
		var forme := int(f[0])
		var h: float = fposmod(q[9] * 7.31, 1.0)
		var t: float = float(f[1]) * (0.7 + 0.6 * h)
		if forme == 3:
			t *= 0.45 + 0.9 * sqrt(vie)                    # la bouffée s'ouvre en montant
			c.a *= smoothstep(0.0, 0.18, vie)
		var ici: Vector3 = vue.vers3_plat(p)
		ici.y = maxf(vue.hauteur(p), vue.eau(p)) + float(q[2]) / vue.U + t * 0.3
		var tour: float = q[9] + (0.0 if q[10] or forme >= 2 else q[4] * (4.0 + 7.0 * h) * (1.0 if h > 0.5 else -1.0) * (0.35 if forme == 1 else 1.0))
		_grains.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * t), ici))
		_grains.set_instance_color(n, c)
		_grains.set_instance_custom_data(n, Color(forme, h, vie, tour))
		n += 1
	_grains.visible_instance_count = n


func _nom(d: Dictionary) -> String:
	for id in Donnees.effets.get("effets", {}):
		if is_same(Donnees.effets["effets"][id], d):
			return id
	return ""


# ------------------------------------------------------------------ ce qui reste
func _poser() -> void:
	if _origine != vue.origine:                    # le zéro de la 3D a bougé : tout se repose
		_origine = vue.origine
		for n in _posees.values():
			if n != null:
				n.queue_free()
		_posees.clear()
	var ici: Vector2 = vue.partie.humain.position
	var portee: float = float(_conf["portee_m"]) * vue.U
	var vus := {}
	var pas: Array = []
	for t in vue.carte.traces.actives:
		var s: Sprite2D = t["noeud"]
		var p := Vector2(t["x"], t["y"])
		if not is_instance_valid(s) or absf(p.x - ici.x) > portee or absf(p.y - ici.y) > portee or not vue.pret_a(p):
			continue
		if _conf["empreintes"].has(t["id"]):
			pas.append(t)
			continue
		var id := s.get_instance_id()
		vus[id] = true
		if not _posees.has(id):
			_posees[id] = _faire(t["id"], p, absi(hash([t["id"], Vector2i(p)])))
	for s in vue.carte.traces.get_children():      # celles qui s'effacent encore
		if _posees.has(s.get_instance_id()) and not s.is_queued_for_deletion():
			vus[s.get_instance_id()] = true
			_effacer(_posees[s.get_instance_id()], s.modulate.a)
	for id in _posees.keys():
		if not vus.has(id):
			if _posees[id] != null:
				_posees[id].queue_free()
			_posees.erase(id)
	_empreintes(pas)
	_coucher()


# ------------------------------------------------------------------ l'herbe qui se couche
const COTE_M := 64.0
const COTE_PX := 128
var _couchee: Image = null
var _peinte: ImageTexture = null
var _signe_couchee := ""


## Sous une trace, un foyer ou un bâtiment, l'herbe est couchée : une petite carte vue du ciel, lue par herbe.gdshader.
func _coucher() -> void:
	var ici: Vector3 = vue.vers3_plat(vue.partie.humain.position)
	var centre := Vector2(snappedf(ici.x, 8.0), snappedf(ici.z, 8.0))
	var ronds: Array = []
	for t in vue.carte.traces.actives:
		var l: Array = _conf["couche"].get(t["id"], [])
		var n: Node3D = _posees.get(t["noeud"].get_instance_id()) if not l.is_empty() else null
		if n != null:
			for r in l:
				var q := n.transform * Vector3(float(r[0]), 0, 0)
				ronds.append(Vector3(q.x, q.z, float(r[1])))
	for o in vue.carte.places:
		if is_instance_valid(o) and "def" in o and not o.def.has("cloture") and not o.def.has("comportement"):
			var q: Vector3 = vue.vers3_plat(o.position)
			ronds.append(Vector3(q.x, q.z, clampf(o.rect_clic().size.x * 0.5 / vue.U, 0.4, 5.0)))
	ronds = ronds.filter(func(r): return absf(r.x - centre.x) < COTE_M * 0.5 and absf(r.y - centre.y) < COTE_M * 0.5)
	var signe := str(centre, hash(ronds))
	if signe == _signe_couchee:
		return
	_signe_couchee = signe
	if _couchee == null:
		_couchee = Image.create(COTE_PX, COTE_PX, false, Image.FORMAT_R8)
		_peinte = ImageTexture.create_from_image(_couchee)
	_couchee.fill(Color.BLACK)
	var px := COTE_PX / COTE_M
	for r in ronds:
		var c := Vector2(r.x, r.y) * px
		var ray: float = r.z * px
		for j in range(floori(c.y - ray - 1), ceili(c.y + ray + 1) + 1):
			for i in range(floori(c.x - ray - 1), ceili(c.x + ray + 1) + 1):
				var f := clampf(ray + 0.5 - c.distance_to(Vector2(i + 0.5, j + 0.5)), 0.0, 1.0)
				var u := posmod(i, COTE_PX)
				var v := posmod(j, COTE_PX)
				if f > _couchee.get_pixel(u, v).r:
					_couchee.set_pixel(u, v, Color(f, 0, 0))
	_peinte.update(_couchee)
	for nom in ["herbe", "tapis"]:
		var mt: ShaderMaterial = vue.matiere(nom)
		mt.set_shader_parameter("couchee", _peinte)
		mt.set_shader_parameter("couchee_centre", centre)
		mt.set_shader_parameter("couchee_cote", COTE_M)


## Lui et les trois plus proches foulent l'herbe : elle s'écarte devant eux.
func _fouler() -> void:
	var l: Array = []
	for a in vue._acteurs.values():
		if is_instance_valid(a.double) and a.visible and not a.inerte() and a._ici != Vector2.INF:
			l.append([a.position.distance_squared_to(vue.camera.global_position) if a.double != vue.partie.humain else -1.0, a])
	l.sort_custom(func(x, y): return x[0] < y[0])
	var p := PackedVector4Array()
	for k in 4:
		var a = l[k][1] if k < l.size() else null
		p.append(Vector4(a.position.x, a.position.y, a.position.z, 0.62 if a._bete == false else 0.85) if a != null else Vector4(0, -1000, 0, 0.0))
	vue.matiere("herbe").set_shader_parameter("passants", p)
	vue.matiere("tapis").set_shader_parameter("passants", p)


func _faire(id: String, p: Vector2, h: int) -> Node3D:
	var n: Node3D = null
	var cap := float(h % 6283) / 1000.0
	if id == "flaque":
		var pl: Array = _conf["flaque_m"]
		var cote := lerpf(float(pl[0]), float(pl[1]), float(h % 100) / 100.0)
		n = _tache(p, cap, Vector2(cote * 1.25, cote), h)
	elif vue.existe(str(_conf["modeles"].get(id, ""))):
		n = vue.scene(str(_conf["modeles"][id]))
	if n == null:
		return null
	add_child(n)
	n.transform = _couche(p, cap if id != "corps" else cap * 0.1, 0.03 if id == "flaque" else 0.0)
	var t: Array = _conf["terre"].get(id, [])
	if not t.is_empty():                           # la terre remuée autour, posée sur le sol bosse par bosse
		var m := _tache(p, cap, Vector2(t[1], t[2]), h)
		var mt: ShaderMaterial = m.material_override
		mt.set_shader_parameter("terre", true)
		mt.set_shader_parameter("couleur", Color(str(t[0])))
		m.position.y = 0.025
		m.name = "Terre"
		n.add_child(m)
	return n


func _tache(p: Vector2, cap: float, t: Vector2, h: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _drape(p, cap, t)
	var mt: ShaderMaterial = vue.matiere("marque").duplicate()
	mt.set_shader_parameter("graine", float(h % 97))
	mt.set_shader_parameter("force", 0.0)
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## Un carré qui épouse le sol, bosse par bosse : la flaque n'y est jamais coupée.
func _drape(p: Vector2, cap: float, t: Vector2) -> ArrayMesh:
	var base := _couche(p, cap, 0.0)
	var n := clampi(int(t.x * 4.0), 8, 20)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n + 1:
		for i in n + 1:
			var uv := Vector2(i, j) / n
			var q := base * Vector3((uv.x - 0.5) * t.x, 0, (uv.y - 0.5) * t.y)
			q.y = vue.hauteur(Vector2(q.x, q.z) * vue.U + vue.origine)
			st.set_uv(uv)
			st.set_normal(Vector3.UP)
			st.add_vertex(base.affine_inverse() * q)
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for k in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(k)
	return st.commit()


## Posé à plat sur la pente du sol.
func _couche(p: Vector2, cap: float, haut: float) -> Transform3D:
	var e: float = 0.3 * vue.U
	var gx: float = (vue.hauteur(p + Vector2(e, 0)) - vue.hauteur(p - Vector2(e, 0))) / 0.6
	var gz: float = (vue.hauteur(p + Vector2(0, e)) - vue.hauteur(p - Vector2(0, e))) / 0.6
	var y := Vector3(-gx, 1.0, -gz).normalized()
	var x := Vector3(cos(cap), 0, -sin(cap))
	var z := x.cross(y).normalized()
	x = y.cross(z)
	var ici: Vector3 = vue.vers3_plat(p)
	ici.y = vue.hauteur(p) + haut
	return Transform3D(Basis(x, y, z), ici)


func _effacer(n: Node3D, a: float) -> void:
	if n == null:
		return
	if n is MeshInstance3D and n.material_override is ShaderMaterial:
		n.material_override.set_shader_parameter("force", a)
		n.material_override.set_shader_parameter("instant", vue.horloge)
		n.material_override.set_shader_parameter("pluie", vue.temps.couvert if "temps" in vue and vue.temps != null else 0.0)
		return
	if n.has_node("Terre"):
		(n.get_node("Terre").material_override as ShaderMaterial).set_shader_parameter("force", a)
	n.position.y = vue.hauteur(Vector2(n.position.x, n.position.z) * vue.U + vue.origine) - (1.0 - a) * 0.5      # il s'enfonce doucement dans le sol


func _empreintes(l: Array) -> void:
	var signe := str(l.size(), l[0]["noeud"].get_instance_id() if not l.is_empty() else 0, l[-1]["noeud"].get_instance_id() if not l.is_empty() else 0, vue.origine)
	var n := mini(l.size(), _pas.instance_count)
	var t: Array = _conf["empreinte_m"]
	if signe != _signe_pas:
		_signe_pas = signe
		_pas.visible_instance_count = n
		for k in n:
			var s: Sprite2D = l[k]["noeud"]
			var tr := _couche(Vector2(l[k]["x"], l[k]["y"]), -float(l[k].get("cap", s.rotation)), 0.022)
			_pas.set_instance_transform(k, tr.scaled_local(Vector3(t[0], 1, t[1])))
			_pas.set_instance_custom_data(k, Color(1.0 if l[k].get("pied", 1) > 0 else 0.0, 0, 0, 0))
	for k in n:
		var e: Array = _conf["empreintes"][l[k]["id"]]
		var c := Color(str(e[0])).srgb_to_linear()
		c.a = float(e[1]) * l[k]["noeud"].modulate.a
		_pas.set_instance_color(k, c)
