extends RefCounted
## Les formes de contact de la 3D : le contour vrai de chaque chose au sol, à hauteur de corps (data/vue3d_empreintes.json,
## tiré des modèles par outils/modeles3d/empreintes.py). Ce qu'on voit est ce qu'on touche : rien ne passe à travers rien.
## Tout est en unités du monde.

const CASE := 64.0
var vue: Node3D
var _cases: Dictionary = {}            # case -> [forme, …]
var _par: Dictionary = {}              # à qui (morceau de carte ou chose) -> [forme, …]


static func de(nom: String) -> Dictionary:
	return Donnees.vue3d_empreintes.get(nom, {})


## Pose la forme du modèle nom, tournée et agrandie comme lui. qui : la clé qui sert à la retirer.
func poser(qui: Variant, nom: String, p: Vector2, base: Basis, noeud: Node = null) -> void:
	var e := de(nom)
	if e.is_empty():
		return
	if noeud != null and "rayon_3d" in noeud:
		noeud.rayon_3d = float(e["r"]) * base.x.length() * vue.U
	var f := {"p": p, "r": float(e["r"]) * base.x.length() * vue.U, "f": [], "trous": [], "noeud": noeud, "cases": []}
	for cle in ["f", "trous"]:
		for l in e.get(cle, []):
			var q := PackedVector2Array()
			for k in range(0, l.size(), 2):
				var v: Vector3 = base * Vector3(l[k], 0, l[k + 1])
				q.append(p + Vector2(v.x, v.z) * vue.U)
			f[cle].append(q)
	if noeud != null and "devant_3d" in noeud:
		for q in f["f"]:
			for k in q.size():
				for t in [0.0, 0.25, 0.5, 0.75]:
					var v: Vector2 = q[k].lerp(q[(k + 1) % q.size()], t) - p
					if absf(v.x) < 8.0:
						noeud.devant_3d = maxf(noeud.devant_3d, v.y)
	var a := Vector2i(((p - Vector2.ONE * f["r"]) / CASE).floor())
	var b := Vector2i(((p + Vector2.ONE * f["r"]) / CASE).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var c := Vector2i(x, y)
			if not _cases.has(c):
				_cases[c] = []
			_cases[c].append(f)
			f["cases"].append(c)
	if not _par.has(qui):
		_par[qui] = []
	_par[qui].append(f)


func retirer(qui: Variant) -> void:
	for f in _par.get(qui, []):
		for c in f["cases"]:
			_cases[c].erase(f)
			if _cases[c].is_empty():
				_cases.erase(c)
	_par.erase(qui)


func vider() -> void:
	_cases.clear()
	_par.clear()


func _pres(p: Vector2, r: float) -> Array:
	var res: Array = _cases.get(Vector2i((p / CASE).floor()), [])
	for d in [Vector2(r, r), Vector2(-r, r), Vector2(r, -r), Vector2(-r, -r)]:
		var c := Vector2i(((p + d) / CASE).floor())
		if c != Vector2i((p / CASE).floor()):
			for f in _cases.get(c, []):
				if not f in res:
					res = res + [f]
	return res


## De combien et par où sortir de ce que touche un corps de rayon r en p (nul : il est libre).
func sortie(p: Vector2, r: float, sauf: Node = null) -> Vector2:
	var pire := Vector2.ZERO
	for f in _pres(p, r):
		if f["noeud"] != null and (f["noeud"] == sauf or not is_instance_valid(f["noeud"])):
			continue
		if p.distance_squared_to(f["p"]) > (r + f["r"]) * (r + f["r"]):
			continue
		if f["trous"].any(func(t): return Geometry2D.is_point_in_polygon(p, t) and _bord(p, t).distance_to(p) >= r):
			continue
		for q in f["f"]:
			var b := _bord(p, q)
			var d := p.distance_to(b)
			var dedans := Geometry2D.is_point_in_polygon(p, q)
			if not dedans and d >= r:
				continue
			var n: Vector2 = (p - b) / d if d > 0.001 else (p - f["p"]).normalized()
			var s: Vector2 = -n * (d + r) if dedans else n * (r - d)
			if s.length_squared() > pire.length_squared():
				pire = s
	return pire


func libre(p: Vector2, r: float, sauf: Node = null) -> bool:
	return sortie(p, r, sauf) == Vector2.ZERO


static func _bord(p: Vector2, q: PackedVector2Array) -> Vector2:
	var res := q[0]
	var mieux := INF
	var a := q[q.size() - 1]
	for b in q:
		var c := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := p.distance_squared_to(c)
		if d < mieux:
			mieux = d
			res = c
		a = b
	return res


## Où mène un pas de p vers q : là, ou le long de ce qui gêne.
func glisser(q: Vector2, r: float, sauf: Node = null) -> Vector2:
	for _k in 3:
		var s := sortie(q, r, sauf)
		if s == Vector2.ZERO:
			break
		q += s * 1.02
	return q
