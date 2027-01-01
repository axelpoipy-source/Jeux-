extends SkeletonModifier3D
## Les gestes de la conversation (Axel, 01/01/2027 : « des bâtons vides ») : saluer, montrer, hausser les épaules, rire,
## se fâcher, hocher la tête… Ils se posent sur n'importe quelle attitude, debout ou assis : on oriente les bras, la
## tête et le buste par-dessus l'animation. Ce qu'ils sont : data/ames.json « mimiques » ; qui les fait : scripts/ames.gd.

const LIES := {"bd": ["bras.d", "avant.d"], "ad": ["avant.d", "main.d"], "bg": ["bras.g", "avant.g"], "ag": ["avant.g", "main.g"]}
const MIROIR := {"bd": "bg", "ad": "ag", "bg": "bd", "ag": "ad"}
var os: Skeleton3D
var miroir := false                    # la main droite tient déjà quelque chose : l'autre fait le geste
var _os: Dictionary = {}
var _geste := ""
var _avant := ""                       # le geste d'avant, qui s'efface
var _t := 0.0
var _t_avant := 0.0
var _part := 0.0
var _decale := 0.0                     # deux personnes ne hochent pas la tête ensemble


func configurer(s: Skeleton3D, graine: float) -> void:
	os = s
	_decale = graine
	s.add_child(self)
	for k in LIES:
		_os[k] = [_trouver(LIES[k][0]), _trouver(LIES[k][1])]
	for k in ["tete", "torse"]:
		_os[k] = os.find_bone(k)
	active = false


func _trouver(n: String) -> int:
	var k := os.find_bone(n)
	return k if k >= 0 else os.find_bone(n.replace(".", "_"))


func jouer(geste: String, delta: float) -> void:
	if not Donnees.ames["mimiques"].has(geste):
		geste = ""
	if geste != _geste:
		_avant = _geste
		_t_avant = _t
		_geste = geste
		_t = 0.0
		_part = 0.0
	_t += delta
	_t_avant += delta
	_part = minf(1.0, _part + delta / 0.28)
	active = _geste != "" or _part < 1.0


## Où en est ce geste à l'instant t : {"bd": [direction, part]…, "tete": [angles, part]}.
func _pose(geste: String, t: float) -> Dictionary:
	var res := {}
	if geste == "":
		return res
	var c: Dictionary = Donnees.ames["mimiques"][geste]
	var cles: Array = c["cles"]
	var fin := float(cles[-1][0])
	if c.get("boucle", false):
		t = fposmod(t + _decale * fin, fin)
	var k := 0
	while k < cles.size() - 2 and t > float(cles[k + 1][0]):
		k += 1
	var a: Dictionary = cles[k][1]
	var b: Dictionary = cles[mini(k + 1, cles.size() - 1)][1]
	var u := smoothstep(0.0, 1.0, clampf(inverse_lerp(float(cles[k][0]), float(cles[mini(k + 1, cles.size() - 1)][0]), t), 0.0, 1.0)) if cles.size() > 1 else 0.0
	for x in ["bd", "ad", "bg", "ag", "tete", "torse"]:
		if not a.has(x) and not b.has(x):
			continue
		var va := _v(a.get(x, b.get(x)))
		var vb := _v(b.get(x, a.get(x)))
		res[x] = [va.lerp(vb, u), lerpf(1.0 if a.has(x) else 0.0, 1.0 if b.has(x) else 0.0, u)]
	if miroir:
		var m := {}
		for x in res:
			m[MIROIR.get(x, x)] = [res[x][0] * (Vector3(-1, 1, 1) if MIROIR.has(x) else Vector3(1, -1, -1)), res[x][1]]
		return m
	return res


static func _v(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _process_modification() -> void:
	var la := _pose(_geste, _t)
	var vieux := _pose(_avant, _t_avant) if _part < 1.0 else {}
	var f := smoothstep(0.0, 1.0, _part)
	for x in ["torse", "tete"]:
		var q := Vector3.ZERO
		if la.has(x):
			q += la[x][0] * float(la[x][1]) * f
		if vieux.has(x):
			q += vieux[x][0] * float(vieux[x][1]) * (1.0 - f)
		if q != Vector3.ZERO and _os[x] >= 0:
			var g := os.get_bone_global_pose(_os[x])
			g.basis = Basis.from_euler(Vector3(deg_to_rad(q.x), deg_to_rad(q.y), deg_to_rad(q.z))) * g.basis
			os.set_bone_global_pose(_os[x], g)
	for x in ["bd", "ad", "bg", "ag"]:
		if _os[x][0] < 0 or _os[x][1] < 0:
			continue
		if vieux.has(x):
			_orienter(x, vieux[x][0], float(vieux[x][1]) * (1.0 - f))
		if la.has(x):
			_orienter(x, la[x][0], float(la[x][1]) * f)


func _orienter(x: String, vers: Vector3, part: float) -> void:
	if part <= 0.001:
		return
	var k: int = _os[x][0]
	var g := os.get_bone_global_pose(k)
	var de := os.get_bone_global_pose(_os[x][1]).origin - g.origin
	g.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(de.normalized(), vers.normalized()), part)) * g.basis
	os.set_bone_global_pose(k, g)
