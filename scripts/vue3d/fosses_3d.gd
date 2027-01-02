extends Node3D
## Fossés et canaux creusés pour de vrai dans le sol en 3D (Axel, 2 janvier 2027 : « les fossés font des segments, ils ne
## creusent pas le sol de la carte »). Le tracé (scripts/fosses.gd, scripts/canaux.gd) devient une seule ligne ; le sol
## s'ouvre selon la distance à cette ligne, donc d'un trait, virages et croisements compris. Là où il passe, le terrain
## (scripts/vue3d/terrain_3d.gd) se découpe plus fin ; gens et bêtes descendent au fond (vue.hauteur).
## Formes et teintes de chaque famille : data/vue3d.json « fosses ».

const M := 16.0
const SUB := 4                         # parts d'un demi-mètre de sol, là où l'on a creusé
const ENTREE := 1.45                  # de combien de cases le canal entre dans la rivière : elle y est à peine profonde au bord
const LOIN := 3                        # cases autour d'un point où chercher la ligne
var vue: Node3D
var _segs: Dictionary = {}             # case -> {"f": famille, "l": [[a, b] en unités du monde], "bras": [...], "rives": les mêmes pour les murets, "eau": l'eau y passe}
var _pres: Dictionary = {}             # case -> [[a, b, réglage]] à portée, retenu d'une fois sur l'autre
var _versions := []
var _prets: Dictionary = {}            # morceau -> son sol (instance), pour raccorder les voisins quand il arrive
var _a_creuser: Dictionary = {}


static func _conf(f: String) -> Dictionary:
	return Donnees.vue3d["fosses"]["familles"].get(f, {})


## Cette famille de clôture se creuse-t-elle dans le sol ?
static func creuse(f: String) -> bool:
	return not _conf(f).is_empty()


func _systemes() -> Array:
	return [vue.carte.canaux, vue.carte.fosses].filter(func(s): return s != null)


func _process(_delta: float) -> void:
	if not vue.active or vue.sous_terre or vue.dedans >= 0:
		return
	relire()
	for m in vue._terrains:                # un sol arrive : ce qu'il partage avec ses voisins se raccorde
		var t = vue._terrains[m]
		if t.pret and _prets.get(m, 0) != t.get_instance_id():
			_prets[m] = t.get_instance_id()
			if not _segs.is_empty():
				for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var w = vue._terrains.get(m + v)
					if w != null and w.pret and "canal" in w and w.canal != null:
						_a_creuser[m + v] = true
	for m in _a_creuser.keys():            # un morceau par image
		var t = vue._terrains.get(m)
		if t != null and not t.pret:
			continue
		_a_creuser.erase(m)
		if t != null and t.has_method("creuser"):
			t.creuser()
			t.a_reherber = not t._herbe.is_empty()
			t.signature = ""               # ce qui est posé au bord suit le sol
			vue.changes[m] = true
			return


## Le tracé a-t-il changé ? On ne refait que les morceaux de sol touchés.
func relire() -> void:
	var v := _systemes().map(func(s): return [s.get_instance_id(), s._version])
	if v == _versions:
		return
	_versions = v
	var avant := _segs
	_segs = {}
	_pres.clear()
	var u: float = Enceinte.pas()
	for s in _systemes():
		for k in s.murs:
			var e: Dictionary = s.murs[k]
			if not creuse(str(e["famille"])) or not is_instance_valid(e["o"]):
				continue
			var c := Enceinte.centre_de(k)
			var bras := []
			var rives := []
			for d in s._bras(k, e["liens"]):      # vers la rivière, le canal va jusqu'à l'eau
				bras.append(Vector2(d) * (0.5 if s.murs.has(k + d) else ENTREE))
				rives.append(Vector2(d) * (0.5 if s.murs.has(k + d) else 1.0))
			_segs[k] = {"f": str(e["famille"]), "bras": bras, "rives": rives, "eau": s is Canaux and s.coule.has(k),
				"l": bras.map(func(d): return [c, c + d * u]) if not bras.is_empty() else [[c, c]]}
	var r := portee() * M
	for k in _segs.keys() + avant.keys():
		if _segs.get(k, {}) == avant.get(k, {}):
			continue
		var c := Enceinte.centre_de(k)
		for x in [-1, 1]:
			for y in [-1, 1]:
				_a_creuser[vue.carte.morceau_de(c + Vector2(x, y) * (r + u))] = true


## Jusqu'où, depuis la ligne, le sol peut changer (m).
static func portee() -> float:
	return float(Donnees.vue3d["fosses"]["portee_m"])


## Les bouts de ligne à portée de la case k.
func _autour(k: Vector2i) -> Array:
	if not _pres.has(k):
		var l := []
		for y in range(-LOIN, LOIN + 1):
			for x in range(-LOIN, LOIN + 1):
				var e: Dictionary = _segs.get(k + Vector2i(x, y), {})
				if not e.is_empty():
					for s in e["l"]:
						l.append([s[0], s[1], _conf(e["f"])])
		_pres[k] = l
	return _pres[k]


## Ce que le creusement fait au sol en p : x, mètres ôtés (moins de zéro : la terre rejetée au bord) ; y, terre à nu (0 à 1) ;
## z et w, la pente de ce creux vers +x et +y.
func creux(p: Vector2) -> Vector4:
	var l := autour(p)
	return creux_de(l, p) if not l.is_empty() else Vector4.ZERO


func autour(p: Vector2) -> Array:
	return _autour(Enceinte.case_de(p)) if not _segs.is_empty() else []


func creux_de(l: Array, p: Vector2) -> Vector4:
	var d := INF
	var vers := Vector2.ZERO
	var c: Dictionary = {}
	for s in l:
		var q := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		var e := q.distance_to(p)
		if e < d:
			d = e
			vers = p - q
			c = s[2]
	d /= M
	if d >= portee():
		return Vector4.ZERO
	var tremble: float = vue.trouble(p.x * 3.1, p.y * 3.1) * float(c["tremble_m"])      # la bêche n'a pas tiré au cordeau
	var x := _profil(c, d + tremble)
	var pente := (_profil(c, d + tremble + 0.03) - _profil(c, d + tremble - 0.03)) / 0.06
	var dir := vers.normalized() * pente
	var nu := 1.0 - smoothstep(float(c["bord_m"]) * 0.9, lerpf(float(c["bord_m"]), float(c["talus_m"]), 0.7), d + tremble * 2.0)
	return Vector4(x, nu, dir.x, dir.y)


## La coupe : un fond plat, deux parois, et la terre qu'on en a tirée, rejetée en bourrelet.
static func _profil(c: Dictionary, d: float) -> float:
	var bord := float(c["bord_m"])
	if d < bord:
		return float(c["fond_m"]) * (1.0 - smoothstep(float(c["pied_m"]), bord, d))
	var t := (d - bord) / (float(c["talus_m"]) - bord)
	return -float(c["talus_haut_m"]) * pow(sin(PI * t), 2.0) if t < 1.0 else 0.0


func teinte(l: Array, p: Vector2, x: float) -> Color:
	var c: Dictionary = l[0][2]
	var part := clampf(x / float(c["fond_m"]), 0.0, 1.0)
	var g: float = vue.trouble(p.x * 2.3 + 70.0, p.y * 2.3)
	var t := Color(str(c["terre"][0])).lerp(Color(str(c["terre"][1])), smoothstep(0.05, 0.45, part + 0.2 * g))
	return t.lightened(maxf(0.0, 0.10 * g)).darkened(0.34 * part * part)      # au fond, le jour n'entre qu'à moitié


# ------------------------------------------------------------------ le ruban : l'eau, les margelles, le tracé pâle
## Les bords d'une case du tracé à r mètres de la ligne : un trait par côté, d'un bras au suivant, arrondi au dehors du
## virage, en angle au dedans. Chaque point : [place en mètres depuis le centre, son bras ou ZERO au milieu].
static func bords(bras: Array, r: float) -> Array:
	var pas: float = Enceinte.pas() / M
	var n := bras.size()
	if n == 0:
		return [range(13).map(func(i): return [Vector2.from_angle(TAU * i / 12.0) * r, Vector2.ZERO])]
	var l := bras.duplicate()
	l.sort_custom(func(a, b): return a.angle() < b.angle())
	var res := []
	for i in n:
		var a: Vector2 = l[i]
		var b: Vector2 = l[(i + 1) % n]
		var ua := a.normalized()
		var ub := b.normalized()
		var tour := fposmod(ub.angle() - ua.angle(), TAU) if n > 1 else TAU
		var trait_ := [[a * pas + ua.rotated(PI / 2.0) * r, a]]
		if tour < PI - 0.01:
			var m := minf(r / tan(tour / 2.0), minf(a.length(), b.length()) * pas)
			trait_.append([ua * m + ua.rotated(PI / 2.0) * r, Vector2.ZERO])
		else:
			var parts := maxi(1, ceili((tour - PI) / 0.4))
			for j in parts + 1:
				trait_.append([Vector2.from_angle(ua.angle() + PI / 2.0 + (tour - PI) * j / parts) * r, Vector2.ZERO])
		trait_.append([b * pas + ub.rotated(-PI / 2.0) * r, b])
		res.append(trait_)
	return res


## Le ruban plein d'une case : des triangles (place au sol, hauteur), d'un seul tenant d'une case à l'autre.
func ruban(c: Vector2, bras: Array, r: float, haut: Callable) -> PackedVector3Array:
	var tour := []
	for t in bords(bras, r):
		tour.append_array(t)
	var res := PackedVector3Array()
	var y0: float = haut.call(c)
	var pts := tour.map(func(q): return Vector3(q[0].x, haut.call(c + q[1] * Enceinte.pas()) if q[1] != Vector2.ZERO else y0, q[0].y))
	for i in pts.size():
		res.append_array([Vector3(0, y0, 0), pts[i], pts[(i + 1) % pts.size()]])
	return res


## Le tracé d'un fossé ou d'un canal à venir, à plat sur le sol.
func tracer(st: SurfaceTool, k: Vector2i, f: String, bras: Array, existe: Callable, eau := false) -> void:
	var c := Enceinte.centre_de(k)
	var conf := _conf(f)
	var l := bras.map(func(d): return Vector2(d) * (0.5 if existe.call(k + d) else 1.0))
	var t := Color(str(Donnees.vue3d["fosses"]["trace_eau" if eau else "trace"]))
	t.a = float(Donnees.vue3d["fosses"]["trace_opacite"])
	var o: Vector3 = vue.vers3(c)
	for v in ruban(c, l, minf(float(conf["bord_m"]), 0.8), func(p): return vue.vers3(p).y + 0.12):
		st.set_color(t)
		st.add_vertex(Vector3(o.x + v.x, v.y, o.z + v.z))


## L'eau et les margelles des canaux du morceau m, prêtes à poser sur son sol ; null s'il n'y en a pas.
func canaux(t: Node3D, m: Vector2i) -> ArrayMesh:
	var cote: float = vue.carte.n * vue.carte.case_u
	var coin := Vector2(m) * cote
	var haut := func(p: Vector2) -> float:
		var v = vue._terrains.get(vue.carte.morceau_de(p))
		return v.plein(p) if v != null and v.pret and v != t else t.plein(p)
	var onde := func(p: Vector2) -> float:          # au bout, l'eau du canal se glisse sous celle de la rivière
		var v = vue._terrains.get(vue.carte.morceau_de(p))
		if v == null or not v.pret:
			v = t
		return minf(haut.call(p), v.eau(p) - 0.16) if v.niveau(p) > -0.4 else haut.call(p)
	var a := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "u": PackedVector2Array(), "w": PackedVector2Array()}
	var n0 := Vector2i((coin / Enceinte.pas()).floor())
	var n1 := Vector2i(((coin + Vector2(cote, cote)) / Enceinte.pas()).ceil())
	for j in range(n0.y, n1.y + 1):
		for i in range(n0.x, n1.x + 1):
			var k := Vector2i(i, j)
			if not _segs.has(k) or vue.carte.morceau_de(Enceinte.centre_de(k)) != m:
				continue
			var e: Dictionary = _segs[k]
			var c := _conf(e["f"])
			var ici := Enceinte.centre_de(k)
			var o := Vector3((ici.x - coin.x) / M, 0, (ici.y - coin.y) / M)
			if e["eau"]:
				for v in ruban(ici, e["bras"], float(c["eau_m"]), onde):
					var loin_ := Vector2(v.x, v.z).length()      # à l'embouchure, le ruban plonge dans le lit : son bout ne se voit pas
					_point(a, o + v - Vector3(0, float(c["eau_bas_m"]) + 0.3 * smoothstep(1.5, 1.8, loin_), 0), Vector3.UP, Color(str(c["eau"])).lerp(Color(str(Donnees.vue3d["fosses"]["lit"])), smoothstep(1.2, 1.7, loin_)), 20, 0.9, Vector2(v.x, v.z))
			if c.has("margelle"):
				_margelles(a, o, ici, e["rives"], c["margelle"], haut)
	if a["v"].is_empty():
		return null
	var l := []
	l.resize(Mesh.ARRAY_MAX)
	l[Mesh.ARRAY_VERTEX] = a["v"]
	l[Mesh.ARRAY_NORMAL] = a["n"]
	l[Mesh.ARRAY_COLOR] = a["c"]
	l[Mesh.ARRAY_TEX_UV] = a["u"]
	l[Mesh.ARRAY_TEX_UV2] = a["w"]
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l)
	me.surface_set_material(0, vue.matiere("bati"))
	return me


## Un point de ce qui est bâti : la matière (outils/modeles3d/architecture.py « MAT ») est dans UV.y.
func _point(a: Dictionary, v: Vector3, n: Vector3, c: Color, mat: int, lustre: float, sur: Vector2, ombre := 1.0) -> void:
	a["v"].append(v)
	a["n"].append(n)
	a["c"].append(Color(c.srgb_to_linear(), ombre))
	a["u"].append(Vector2(lustre, (mat + 0.5) / 64.0))
	a["w"].append(sur)


## Deux murets de pierre de taille qui retiennent la terre et affleurent au bord, suivis d'une case à l'autre.
func _margelles(a: Dictionary, o: Vector3, ici: Vector2, bras: Array, c: Dictionary, haut: Callable) -> void:
	var dedans := bords(bras, float(c["dedans_m"]))
	var dehors := bords(bras, float(c["dehors_m"]))
	var teinte_ := Color(str(c["teinte"]))
	var y0: float = haut.call(ici)
	for i in dedans.size():
		var s := 0.0
		for j in dedans[i].size() - 1:
			var p := [dedans[i][j], dedans[i][j + 1], dehors[i][j + 1], dehors[i][j]]
			var v := p.map(func(q): return o + Vector3(q[0].x, haut.call(ici + q[1] * Enceinte.pas()) if q[1] != Vector2.ZERO else y0, q[0].y))
			var long: float = ((p[0][0] + p[3][0]) * 0.5).distance_to((p[1][0] + p[2][0]) * 0.5) * 0.992      # deux pierres par case, et le joint tombe juste
			var h := Vector3(0, float(c["haut_m"]), 0)
			_face(a, [v[0] + h, v[1] + h, v[2] + h, v[3] + h], Vector3.UP, teinte_, s, s + long, 0.03, 0.03 + float(c["dehors_m"]) - float(c["dedans_m"]), 1.0, 1.0)
			for f in [[0, 1, 1.0, float(c["bas_m"]), 0.45], [3, 2, -1.0, 0.25, 0.8]]:      # la paroi du canal, puis le dos du muret
				var x: Vector3 = v[f[0]]
				var y: Vector3 = v[f[1]]
				var sens: Vector3 = (y - x) * Vector3(1, 0, 1)
				if sens.length() < 0.005:
					continue
				var nn: Vector3 = sens.normalized().cross(Vector3.UP)
				var milieu: Vector3 = (v[3] + v[2] - v[0] - v[1]) * Vector3(1, 0, 1) * -f[2]
				_face(a, [x + h, y + h, y - Vector3(0, f[3], 0), x - Vector3(0, f[3], 0)], nn if nn.dot(milieu) > 0.0 else -nn, teinte_, s, s + long, 0.30, 0.30 - float(c["haut_m"]) - f[3], 1.0, f[4])
			s += long


func _face(a: Dictionary, v: Array, n: Vector3, c: Color, u0: float, u1: float, w0: float, w1: float, clair: float, sombre: float) -> void:
	var sur := [Vector2(u0, w0), Vector2(u1, w0), Vector2(u1, w1), Vector2(u0, w1)]
	var tourne: bool = (v[1] - v[0]).cross(v[2] - v[0]).dot(n) > 0.0 or (v[2] - v[0]).cross(v[3] - v[0]).dot(n) > 0.0
	for i in ([0, 2, 1, 0, 3, 2] if tourne else [0, 1, 2, 0, 2, 3]):      # Godot montre la face qui tourne comme une montre
		_point(a, v[i], n, c, 2, 0.1, sur[i], clair if i < 2 else sombre)
