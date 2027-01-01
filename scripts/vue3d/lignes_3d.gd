extends Node3D
## La force qu'on tire du doigt, en 3D (scripts/ligne_energie.gd) : l'arbre de transmission sur ses colonnes de fonte, ses
## poulies et ses courroies qui courent jusqu'aux ateliers ; les pylônes, et leurs fils qui pendent jusqu'aux murs et aux
## réverbères. Tout se lit dans les lignes de la cité ; réglages : data/vue3d.json « lignes », en mètres.

const CLE := 1 << 25                   # clés de leurs appuis dans le décor
const SORTES := ["vapeur", "courant"]

var vue: Node3D
var _faits: Dictionary = {}            # sorte -> signature
var _poses: Dictionary = {}            # sorte -> clés des contours posés
var _noeuds: Dictionary = {}           # sorte -> [nœuds à elle]
var _tournent: Array = []              # [nœud, base, rayon, sens] : poulies et plateaux entraînés
var _cuirs: Array = []                 # la matière de ce qui court, celle de ce qui est arrêté
var _avance := 0.0
var _t := 0.0


func vider() -> void:
	for s in _noeuds:
		_oublier(s)
	_faits.clear()


func _oublier(sorte: String) -> void:
	for n in _noeuds.get(sorte, []):
		n.queue_free()
	_noeuds[sorte] = []
	for c in _poses.get(sorte, []):
		vue.formes.retirer(c)
	_poses[sorte] = []
	if sorte == "vapeur":
		_tournent.clear()


func _process(delta: float) -> void:
	if not vue.active or vue.carte == null or vue.carte.cite == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.4
		for s in SORTES:
			_revoir(s)
	if _tournent.is_empty() or _cuirs.is_empty():
		return
	_avance = fposmod(_avance + delta * float(_conf()["arbre"]["vite_ms"]), 10000.0)
	_cuirs[0].set_shader_parameter("avance", _avance)
	var oeil: Vector3 = vue.camera.global_position
	for e in _tournent:
		if e[0].position.distance_squared_to(oeil) < 6400.0:
			e[0].basis = e[1] * Basis(Vector3.BACK, _avance / e[2] * e[3])


func _conf() -> Dictionary:
	return vue.conf["lignes"]


func _reseau(sorte: String) -> Node2D:
	return vue.carte.cite.vapeur if sorte == "vapeur" else vue.carte.cite.courant


# ------------------------------------------------------------------ ne refaire que ce qui a changé
func _revoir(sorte: String) -> void:
	var r: Node2D = _reseau(sorte)
	var l: Node2D = r.lignes
	var signe := "%s;" % vue.origine
	for k in l._appuis:
		for a in l._appuis[k]:
			if not is_instance_valid(a) or a.is_queued_for_deletion():
				return
			signe += "%s%s;" % [a.position, vue.pret_a(a.position)]
	for x in l._liens:
		signe += "%s%s%s%s;" % [x["cle"], x["de"], x["vers"], _va(r, x)]
	if sorte == "courant":
		signe += str(r._reverberes.size()) + str(r._reverberes.map(func(p): return p.position if is_instance_valid(p) else Vector2.ZERO).hash())
	if _faits.get(sorte, "") == signe:
		return
	_faits[sorte] = signe
	_oublier(sorte)
	var nom := "palier" if sorte == "vapeur" else "pylone"
	var places := []
	for k in l._appuis:
		var suite: Array = l._appuis[k]
		for i in suite.size():
			var p: Vector2 = suite[i].position
			var d := Vector2.ZERO              # entre celui d'avant et celui d'après
			if i > 0:
				d += (p - suite[i - 1].position).normalized()
			if i < suite.size() - 1:
				d += (suite[i + 1].position - p).normalized()
			d = d if d.length() > 0.01 else Vector2(1, 0)
			var base := Basis(Vector3.UP, atan2(d.x, d.y))
			places.append([Transform3D(base, vue.vers3(p)), 0.0])
			var cle := "%s%s" % [nom, p]
			vue.formes.retirer(cle)
			vue.formes.poser(cle, nom, p, base)
			_poses[sorte].append(cle)
	var place := Vector2i(CLE, SORTES.find(sorte))
	if places.is_empty():
		vue.decor.oublier(place)
		return
	vue.decor.poser(place, {nom: places})
	if sorte == "vapeur":
		_monter_les_arbres(r, l)
	else:
		_tendre_les_fils(r, l)


func _va(r: Node2D, x: Dictionary) -> bool:
	return r.sert(x["cle"]) or x["cle"] in r.etat().get("marche", [])


func _ajouter(sorte: String, n: Node3D) -> void:
	add_child(n)
	_noeuds[sorte].append(n)


## Le mur de ce que la ligne sert : on avance du bord de son terrain jusqu'à ce qu'on touche. Rend [point, dehors].
func _mur(r: Node2D, x: Dictionary) -> Array:
	var p: Vector2 = x["vers"]
	var z := Rect2(p, Vector2.ZERO)
	for e in r.clients() + r.sources():
		if e["cle"] == x["cle"]:
			z = e["r"]
	var c := z.get_center()
	var dehors := (x["de"] as Vector2 - p)
	if z.has_area():                        # face au côté le plus proche du bord
		var v := (p - c) / (z.size / 2.0)
		dehors = Vector2(signf(v.x), 0) if absf(v.x) > absf(v.y) else Vector2(0, signf(v.y))
	dehors = dehors.normalized() if dehors != Vector2.ZERO else Vector2(0, 1)
	var fond := absf((c - p).dot(dehors))
	var q := p + dehors * 8.0
	for i in ceili((fond + 8.0) / 2.0):
		if not vue.formes.libre(q - dehors * 2.0, 0.5):
			return [q - dehors, dehors]
		q -= dehors * 2.0
	return [p, dehors]


# ------------------------------------------------------------------ l'arbre et ses courroies
func _cuir(va: bool) -> ShaderMaterial:
	if _cuirs.is_empty():
		for i in 2:
			var mt := ShaderMaterial.new()
			mt.shader = load("res://assets/shaders/relief/courroie.gdshader")
			mt.set_shader_parameter("rayon", float(_conf()["arbre"]["poulie_m"]))
			_cuirs.append(mt)
	return _cuirs[0 if va else 1]


func _monter_les_arbres(r: Node2D, l: Node2D) -> void:
	var c: Dictionary = _conf()["arbre"]
	var haut := Vector3.UP * float(c["haut_m"])
	var st := {true: SurfaceTool.new(), false: SurfaceTool.new()}
	for k in st:
		st[k].begin(Mesh.PRIMITIVE_TRIANGLES)
	var tient := {true: false, false: false}
	var marche: Array = []                 # les lignes qu'une machine entraîne vraiment
	for g in r.groupes():
		if g["sources"].any(func(x): return x["cle"] in r.etat().get("marche", [])):
			marche += g["lignes"].map(func(e): return int(e["k"]))
	var barres := []                       # [de, vers, entraînée]
	for k in l._appuis:
		for a in l._appuis[k]:
			if a.vers == null or not is_instance_valid(a.vers):
				continue
			var va: bool = int(k) in marche
			var p0: Vector3 = vue.vers3(a.vers.position) + haut
			var p1: Vector3 = vue.vers3(a.position) + haut
			barres.append([p0, p1, va])
			_barre(st[va], p0, p1, float(c["rayon_m"]))
			tient[va] = true
			_piece("arbre_accouplement", p0.lerp(p1, minf(0.5, 0.35 / maxf(0.5, p0.distance_to(p1)))), (p1 - p0).normalized(), float(c["poulie_m"]), va)
	for x in l._liens:
		var ou := _sur_l_arbre(barres, vue.vers3(x["de"]) + haut)
		if ou.is_empty():
			continue
		var va := _va(r, x)
		var bout := _bout_de_courroie(r, x, ou)
		_piece("poulie", ou[0], ou[1], float(c["poulie_m"]), va)
		if bout["poulie"]:
			_piece("poulie", bout["p"], bout["axe"], float(c["poulie_m"]), va)
		_courroie(st[va], ou[0], ou[1], float(c["poulie_m"]), bout["p"], bout["axe"], bout["rayon"])
		tient[va] = true
	for va in st:
		if not tient[va]:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = st[va].commit()
		mi.material_override = _cuir(va)
		_ajouter("vapeur", mi)


## Le point de l'arbre le plus proche de p, et son axe.
func _sur_l_arbre(barres: Array, p: Vector3) -> Array:
	var res := []
	var mieux := INF
	for b in barres:
		var q := Geometry3D.get_closest_point_to_segment(p, b[0], b[1])
		if q.distance_to(p) < mieux:
			mieux = q.distance_to(p)
			var d: Vector3 = (b[1] - b[0]).normalized()
			var long: float = b[0].distance_to(b[1])      # jamais dans la colonne
			q = b[0] + d * clampf((q - b[0]).dot(d), minf(0.75, long * 0.5), maxf(long - 0.35, long * 0.5))
			res = [q, d]
	return res


## L'autre poulie : celle du volant quand l'arbre passe devant la machine, sinon une chaise de fonte au mur.
func _bout_de_courroie(r: Node2D, x: Dictionary, ou: Array) -> Dictionary:
	var c: Dictionary = _conf()["arbre"]
	for s in r.sources():
		if s["cle"] == x["cle"]:
			var m: Array = c["machine_m"]
			var p: Vector3 = vue.vers3(s["o"].position) + Vector3(m[0], m[1], m[2])
			if ou[0].z > p.z - 1.2:
				return {"p": p, "axe": Vector3.BACK, "rayon": float(c["machine_rayon_m"]), "poulie": false}
	var w := _mur(r, x)
	var dehors := Vector3(w[1].x, 0, w[1].y)
	var base := Basis(Vector3.UP.cross(dehors), Vector3.UP, dehors)
	var mur: Vector3 = vue.vers3(w[0]) + Vector3.UP * float(c["mur_m"])
	if vue.existe("poulie_console"):
		var n: Node3D = vue.scene("poulie_console")
		n.transform = Transform3D(base, mur)
		_ajouter("vapeur", n)
	return {"p": mur + dehors * float(c["sortie_m"]), "axe": base.x, "rayon": float(c["poulie_m"]), "poulie": true}


## Une pièce ronde, son axe (z) couché sur « axe ».
func _piece(nom: String, p: Vector3, axe: Vector3, rayon: float, va: bool) -> void:
	if not vue.existe(nom):
		return
	var n: Node3D = vue.scene(nom)
	var x := Vector3.UP.cross(axe).normalized()
	var base := Basis(x, axe.cross(x), axe)
	n.transform = Transform3D(base, p)
	_ajouter("vapeur", n)
	if va:
		_tournent.append([n, base, rayon, 1.0])


func _barre(st: SurfaceTool, a: Vector3, b: Vector3, rayon: float) -> void:
	var z := (b - a).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x)
	var n := 12
	st.set_color(Color(1, 0, 0))
	for i in n:
		for q in [[i, 0], [i + 1, 0], [i + 1, 1], [i, 0], [i + 1, 1], [i, 1]]:
			var t: float = TAU * q[0] / n
			var d := x * cos(t) + y * sin(t)
			st.set_normal(d)
			st.set_uv(Vector2(q[1], float(q[0]) / n))
			st.set_uv2(Vector2.ONE)
			st.add_vertex((a if q[1] == 0 else b) + d * rayon)


## La boucle de cuir : un brin, le tour de la seconde poulie, l'autre brin, le tour de la première. Si les deux axes ne
## sont pas dans le même sens, la courroie se vrille en chemin, comme on le faisait.
func _courroie(st: SurfaceTool, a: Vector3, axe_a: Vector3, ra: float, b: Vector3, axe_b: Vector3, rb: float) -> void:
	var c: Dictionary = _conf()["arbre"]
	var d := (b - a).normalized()
	if axe_a.dot(axe_b) < 0.0:
		axe_b = -axe_b
	var na := axe_a.cross(d)
	na = na.normalized() if na.length() > 0.3 else Vector3.UP.cross(d).normalized()
	var nb := axe_b.cross(d)
	nb = nb.normalized() if nb.length() > 0.3 else na
	var tour := []                         # [point, dehors, travers]
	var ventre := a.distance_to(b) * 0.025
	ra += 0.012
	rb += 0.012
	for sens in [1.0, -1.0]:
		for i in 9:
			var t := i / 8.0 if sens > 0.0 else 1.0 - i / 8.0
			var n := na.slerp(nb, t).normalized() if na.dot(nb) > -0.99 else na.lerp(nb, t)
			tour.append([(a + na * ra * sens).lerp(b + nb * rb * sens, t) - Vector3.UP * 4.0 * t * (1.0 - t) * ventre, n * sens, axe_a.lerp(axe_b, t).normalized()])
		var bout := b if sens > 0.0 else a
		var n0 := nb if sens > 0.0 else -na
		var dd := d if sens > 0.0 else -d
		for i in range(1, 10):
			var t := PI * i / 10.0
			var v := n0 * cos(t) + dd * sin(t)
			tour.append([bout + v * (rb if sens > 0.0 else ra), v, axe_b if sens > 0.0 else axe_a])
	var long := 0.0
	for i in tour.size():
		long += tour[i][0].distance_to(tour[(i + 1) % tour.size()][0])
	var pas := long / maxf(1.0, roundf(long / float(c["joint_m"])))
	var demi := float(c["courroie_m"]) / 2.0
	var s := 0.0
	st.set_color(Color(0, 0, 0))
	for i in tour.size():
		var e: Array = tour[i]
		var f: Array = tour[(i + 1) % tour.size()]
		var s1: float = s + e[0].distance_to(f[0])
		for q in [[e, -1, s], [f, -1, s1], [f, 1, s1], [e, -1, s], [f, 1, s1], [e, 1, s]]:
			st.set_normal(q[0][1])
			st.set_uv(Vector2(q[2], q[1] * 0.5 + 0.5))
			st.set_uv2(Vector2(pas, 0))
			st.add_vertex(q[0][0] + q[0][2] * demi * q[1])
		s = s1


# ------------------------------------------------------------------ les fils
func _accroche(a: Node2D, suite: Dictionary, f: Array) -> Vector3:
	var t: Transform3D = suite[a]
	return t * Vector3(f[0], f[1], 0)


func _tendre_les_fils(r: Node2D, l: Node2D) -> void:
	var c: Dictionary = _conf()["fils"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ou := {}                           # pylône -> sa place, le même sens tout au long de la ligne
	for k in l._appuis:
		var suite: Array = l._appuis[k]
		for i in suite.size():
			var d := Vector2.ZERO
			if i > 0:
				d += (suite[i].position - suite[i - 1].position).normalized()
			if i < suite.size() - 1:
				d += (suite[i + 1].position - suite[i].position).normalized()
			d = d if d.length() > 0.01 else Vector2(1, 0)
			ou[suite[i]] = Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), vue.vers3(suite[i].position))
	if ou.is_empty():
		return
	for a in ou:
		if a.vers != null and ou.has(a.vers):
			for f in c["accroches_m"]:
				_fil(st, _accroche(a.vers, ou, f), _accroche(a, ou, f), float(c["creux_m"]))
	var lampes: Array = r._reverberes.filter(func(p): return is_instance_valid(p))
	for x in l._liens:
		var bas: Vector3
		var source: bool = not str(x["cle"]).begins_with("r") and r.sources().any(func(s): return s["cle"] == x["cle"])
		if str(x["cle"]).begins_with("r"):      # une rue : jusqu'à son réverbère le plus proche
			var mieux: Node2D = null
			for p in lampes:
				if mieux == null or p.position.distance_squared_to(x["vers"]) < mieux.position.distance_squared_to(x["vers"]):
					mieux = p
			if mieux == null or mieux.position.distance_to(x["vers"]) > float(c["lampe_loin_u"]):
				continue
			bas = vue.vers3(mieux.position) + Vector3.UP * float(c["lampe_m"])
		else:
			bas = vue.vers3(_mur(r, x)[0]) + Vector3.UP * float(c["centrale_m" if source else "mur_m"])
		var pres: Node2D = null
		for a in ou:
			if pres == null or a.position.distance_squared_to(x["vers"]) < pres.position.distance_squared_to(x["vers"]):
				pres = a
		var cote: float = 1.0 if (ou[pres].affine_inverse() * bas).x > 0.0 else -1.0
		var dir: Vector3 = bas - ou[pres].origin
		var travers := Vector3(-dir.z, 0, dir.x).normalized() * 0.14
		for i in 2:
			var f: Array = c["accroches_m"][i * 2]
			var b := bas + travers * (1.0 if i == 0 else -1.0) if not str(x["cle"]).begins_with("r") else bas
			_fil(st, ou[pres] * Vector3(absf(f[0]) * cote, f[1], 0), b, float(c["creux_m"]) * 0.5)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.10, 0.10, 0.11)
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ajouter("courant", mi)


func _fil(st: SurfaceTool, a: Vector3, b: Vector3, creux: float) -> void:
	var e := float(_conf()["fils"]["epais_m"]) / 2.0
	var cote := (b - a).cross(Vector3.UP).normalized()
	creux *= clampf(a.distance_to(b) / 8.0, 0.2, 2.0)
	var avant := a
	for i in range(1, 11):
		var t := i / 10.0
		var q := a.lerp(b, t) - Vector3.UP * 4.0 * t * (1.0 - t) * creux
		for d in [Vector3.UP * e, cote * e]:
			st.set_normal(Vector3.UP)
			for x in [avant - d, avant + d, q + d, avant - d, q + d, q - d]:
				st.add_vertex(x)
		avant = q
