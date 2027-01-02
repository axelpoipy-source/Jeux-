extends Node3D
## Les oiseaux qui traversent le pays (Axel, 2 janvier 2027 : « le monde fait très vide ») : une bande de passereaux rase
## l'herbe, des étourneaux tournent en nuée, des grues passent en V, un rapace plane en cercle. Rien que du décor : les
## oiseaux qu'on approche et qui s'envolent sont ceux de la carte. Réglages : data/vue3d.json « vols ».

var vue: Node3D
var c: Dictionary
var _rng := RandomNumberGenerator.new()
var _vols: Array = []                  # {noeud, sorte, age, dure, ou (unités du monde), cap, haut, graine}
var _attend := 4.0
var _corps: Mesh
var _horloge := 0.0


func _ready() -> void:
	_rng.seed = 23
	c = vue.conf.get("vols", {})
	_corps = _oiseau()


## Un oiseau de 1 m d'envergure, l'avant vers +z : deux ailes en deux pans, un corps, une queue.
func _oiseau() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pose := func(l: Array, n: Vector3, ventre: float) -> void:
		for p in l:
			st.set_uv(Vector2(clampf(absf(p.x) * 2.0, 0.0, 1.0), ventre))
			st.set_normal(n)
			st.add_vertex(p)
	for s in [-1.0, 1.0]:
		var a := Vector3(s * 0.03, 0, 0.10)
		var b := Vector3(s * 0.03, 0, -0.06)
		var k := Vector3(s * 0.24, 0, 0.14)
		var d := Vector3(s * 0.22, 0, -0.07)
		var e := Vector3(s * 0.5, 0, 0.0)
		pose.call([a, k, b, b, k, d, k, e, d], Vector3.UP, 0.25)
		var av := Vector3(0, 0.0, 0.27)
		var ar := Vector3(0, 0.0, -0.17)
		pose.call([av, Vector3(s * 0.05, 0, 0.06), Vector3(0, 0.045, 0.08), Vector3(0, 0.045, 0.08), Vector3(s * 0.05, 0, 0.06), ar], Vector3(s * 0.6, 0.8, 0).normalized(), 0.0)
		pose.call([av, Vector3(s * 0.05, 0, 0.06), Vector3(0, -0.05, 0.07), Vector3(0, -0.05, 0.07), Vector3(s * 0.05, 0, 0.06), ar], Vector3(s * 0.6, -0.8, 0).normalized(), 1.0)
		pose.call([Vector3(0, 0, -0.13), Vector3(s * 0.065, 0, -0.28), Vector3(0, 0, -0.26)], Vector3.UP, 0.1)
	return st.commit()


func avancer(delta: float, h: Node2D) -> void:
	if c.is_empty():
		return
	_horloge = fposmod(_horloge + delta, 3600.0)
	var clair: bool = vue.carte.au_grand_air(h.position) and vue.dedans < 0 and not vue.sous_terre and vue.nuit < 0.5 and vue.temps.couvert < 0.8
	for v in _vols.duplicate():
		v["age"] += delta
		if v["age"] > v["dure"] or not clair and v["age"] > 2.0 and not vue.carte.au_grand_air(h.position):
			v["noeud"].queue_free()
			_vols.erase(v)
			continue
		_mener(v, delta)
	_attend -= delta
	if _attend > 0.0:
		return
	_attend = _rng.randf_range(float(c["attend_s"][0]), float(c["attend_s"][1]))
	if clair and _vols.size() < int(c["au_plus"] if vue.finesse > 0.5 else 1):
		lancer(_choisir(vue.carte.biome_a(h.position)), h.position)


func _choisir(biome: String) -> Dictionary:
	var saison := str(Etat.saison().get("id", ""))
	var l: Array = c["sortes"].filter(func(s): return (not s.has("biomes") or biome in s["biomes"]) and (not s.has("saisons") or saison in s["saisons"]))
	if l.is_empty():
		return {}
	var somme := 0.0
	for s in l:
		somme += float(s["poids"])
	var t := _rng.randf() * somme
	for s in l:
		t -= float(s["poids"])
		if t <= 0.0:
			return s
	return l[-1]


## Un vol part d'un bord du paysage et le traverse en passant devant la caméra, ou tourne au loin.
func lancer(s: Dictionary, ici: Vector2) -> void:
	if s.is_empty():
		return
	var n := _rng.randi_range(int(s["nombre"][0]), int(s["nombre"][1]))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _corps
	mm.instance_count = n
	for i in n:
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mt := ShaderMaterial.new()
	mt.shader = load("res://assets/shaders/relief/oiseau_vol.gdshader")
	mt.set_shader_parameter("dos", Color(str(s["dos"])))
	mt.set_shader_parameter("ventre", Color(str(s["ventre"])))
	mt.set_shader_parameter("battements", float(s["battements"]))
	mt.set_shader_parameter("plane", float(s["plane"]))
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	add_child(mi)
	var vite := float(s["vitesse"])
	var loin := float(c["part_de_m"])
	# il coupe le regard, devant soi
	var devant := Vector2(-sin(vue.lacet), -cos(vue.lacet))
	var cap := devant.orthogonal() * (1.0 if _rng.randf() < 0.5 else -1.0)
	cap = cap.rotated(_rng.randf_range(-0.5, 0.5))
	var croise = ici + devant * _rng.randf_range(float(s["devant_m"][0]), float(s["devant_m"][1])) * vue.U
	var v := {"noeud": mi, "sorte": s, "age": 0.0, "dure": 2.0 * loin / vite, "ou": croise - cap * loin * vue.U, "cap": cap,
		"haut": _rng.randf_range(float(s["haut_m"][0]), float(s["haut_m"][1])), "graine": _rng.randf() * 100.0, "sol": INF, "centre": croise}
	if s["forme"] == "cercle":
		v["dure"] = float(s["dure_s"])
	_vols.append(v)
	_mener(v, 0.0)


func _mener(v: Dictionary, delta: float) -> void:
	var s: Dictionary = v["sorte"]
	var a: float = v["age"]
	var vite := float(s["vitesse"])
	var ou: Vector2
	var cap: Vector2
	if s["forme"] == "cercle":
		var r := float(s["rayon_m"])
		var w: float = a * vite / r + float(v["graine"])
		ou = v["centre"] + Vector2.from_angle(w) * r * vue.U
		cap = Vector2.from_angle(w + PI / 2.0)
	else:
		cap = v["cap"].rotated(sin(a * 0.45 + v["graine"]) * float(s["sinue"]))
		v["ou"] += cap * vite * delta * vue.U
		ou = v["ou"]
	# ils suivent le relief sans à-coup, même où le pays n'est pas encore bâti
	var sol: float = vue.hauteur(ou) if vue.pret_a(ou) else (v["sol"] if v["sol"] != INF else vue.hauteur(vue.partie.humain.position))
	sol = maxf(sol, vue.eau(ou)) if vue.pret_a(ou) else sol
	v["sol"] = sol if v["sol"] == INF else lerpf(v["sol"], sol, 1.0 - exp(-1.2 * delta))
	var n: MultiMeshInstance3D = v["noeud"]
	n.position = vue.vers3_plat(ou) + Vector3.UP * (v["sol"] + v["haut"])
	n.material_override.set_shader_parameter("horloge", _horloge)
	var env := float(s["envergure_m"])
	var ecart := float(s["ecart_m"])
	var mm := n.multimesh
	var base := Basis(Vector3.UP, atan2(cap.x, cap.y))
	for i in mm.instance_count:
		var h := float(v["graine"]) + i * 12.9898
		var p: Vector3
		var tourne := base
		match str(s["forme"]):
			"v":
				var rang := (i + 1) / 2
				p = base * Vector3((1.0 if i % 2 else -1.0) * rang * ecart, 0.25 * sin(a * 0.9 + i), -rang * ecart * 1.1 + 0.2 * sin(a * 0.6 + i * 2.0))
			"nuee":
				p = Vector3(sin(a * 1.1 + h) + 0.5 * sin(a * 2.3 + h * 1.7), 0.45 * sin(a * 1.4 + h * 2.1), cos(a * 0.9 + h * 1.3) + 0.5 * sin(a * 1.9 + h * 0.7)) * ecart * sqrt(float(mm.instance_count)) * 0.45
				tourne = base.rotated(Vector3.UP, 0.5 * sin(a * 1.2 + h))
			_:
				p = base * (Vector3(sin(h * 3.1), 0.3 * sin(h * 5.3) + 0.22 * sin(a * 2.6 + h), sin(h * 7.7)) * ecart * sqrt(float(mm.instance_count)) * 0.6)
		if s["forme"] == "cercle":
			tourne = base * Basis(Vector3.BACK, 0.28)
		mm.set_instance_transform(i, Transform3D(tourne.scaled(Vector3.ONE * env), p))
