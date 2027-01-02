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
func poser(qui: Variant, nom: String, p: Vector2, base: Basis, noeud: Node = null, leger := 0) -> void:
	var e := de(nom)
	if e.is_empty():
		return
	if noeud != null and "rayon_3d" in noeud:
		noeud.rayon_3d = float(e["r"]) * base.x.length() * vue.U
	var f := {"nom": nom, "p": p, "r": float(e["r"]) * base.x.length() * vue.U, "f": [], "trous": [], "noeud": noeud, "cases": [],
		"h": float(e.get("h", 9.0)) * base.y.length(), "mou": e.has("mou"), "leger": leger, "qui": qui, "n": _numero}
	_numero += 1
	# plus bas, on l'enjambe ou on marche dessus ; seul ce qui est plus haut arrête (data/vue3d.json « decor »)
	f["bas"] = f["h"] < float(vue.conf["decor"]["enjambe_m"]) and not nom in vue.conf["decor"]["arretent"]
	for cle in ["f", "trous"]:
		for l in e.get(cle, []):
			var q := PackedVector2Array()
			for k in range(0, l.size(), 2):
				var v: Vector3 = base * Vector3(l[k], 0, l[k + 1])
				q.append(p + Vector2(v.x, v.z) * vue.U)
			f[cle].append(q)
	if noeud != null and "devant_3d" in noeud:
		var vire: float = noeud.tour if "tour" in noeud else 0.0
		for q in f["f"]:
			for k in q.size():
				for t in [0.0, 0.25, 0.5, 0.75]:
					var v: Vector2 = (q[k].lerp(q[(k + 1) % q.size()], t) - p).rotated(-vire)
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
	_bousculer(f)
	if not f["mou"] and (f["h"] > 0.25 or f["r"] > 0.5 * vue.U):
		vue.herbe_genee(f["p"])


var _numero := 0                       # le rang de chaque forme : comparer deux formes entières coûte cher
var _poussees: Dictionary = {}         # déjà fait : une chose ne fait redisposer son voisinage qu'une fois


## Une chose qui vient après (un bâtiment qu'on monte, un arbre du morceau d'à côté) prend la place d'une plus légère :
## la pierre ou le buisson s'écarte au lieu de rester dans le mur (Axel, 2/1/2027).
func _bousculer(f: Dictionary) -> void:
	if f["leger"] <= 0 and not f["mou"]:     # un bâtiment neuf : les places déjà trouvées autour de lui ne valent plus
		var neuf := "%s%s" % [f["nom"], Vector2i(f["p"])]
		if not _poussees.has(neuf):
			_poussees[neuf] = true
			var large: float = f["r"] + 3.0 * vue.U
			for k in _ecarts.keys():
				if _ecarts[k][1].distance_squared_to(f["p"]) < large * large:
					_ecarts.erase(k)
	if f["leger"] >= 2:                    # rien n'est plus léger qu'une pierre
		return
	for g in _pres_de(f["p"], f["r"]):
		if g["leger"] <= f["leger"] or not (g["qui"] is Vector2i or g["qui"] is int) or is_same(g["qui"], f["qui"]) or f["p"].distance_to(g["p"]) > f["r"] + g["r"]:
			continue
		var cle := "%s/%s%s" % [g["qui"], f["nom"], Vector2i(f["p"])]      # une fois par morceau voisin : sinon deux choses se renvoient la balle
		if _poussees.has(cle) or not f["f"].any(func(q): return g["f"].any(func(t): return not Geometry2D.intersect_polygons(q, t).is_empty())):
			continue
		_poussees[cle] = true
		for k in _ecarts.keys():
			if _ecarts[k][1].distance_squared_to(g["p"]) < 9.0 * vue.U * vue.U:
				_ecarts.erase(k)
		vue.a_ecarter[g["qui"]] = true


func _pres_de(p: Vector2, r: float) -> Array:
	var res := {}
	var a := Vector2i(((p - Vector2.ONE * r) / CASE).floor())
	var b := Vector2i(((p + Vector2.ONE * r) / CASE).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			for f in _cases.get(Vector2i(x, y), []):
				res[f["n"]] = f
	return res.values()


## Ce qui empêche l'herbe de pousser dans ce carré (les choses pleines : roches, troncs, murs).
func pleins(coin: Vector2, cote: float) -> Array:
	return _pres_de(coin + Vector2.ONE * cote * 0.5, cote * 0.5 + 2.0 * vue.U).filter(func(f): return not f["mou"])


## Une touffe large de marge, en p, entrerait-elle dans une de ces choses ?
func perce(l: Array, p: Vector2, marge: float) -> bool:
	for f in l:
		if p.distance_squared_to(f["p"]) > (f["r"] + marge) * (f["r"] + marge):
			continue
		for q in f["f"]:
			if Geometry2D.is_point_in_polygon(p, q) or _bord(p, q).distance_to(p) < marge:
				return true
	return false


var _ecarts: Dictionary = {}           # chose -> son décalage, trouvé une fois pour toutes : rien ne bouge sous nos yeux


## De combien décaler la chose id, posée en p, pour qu'elle n'entre dans rien de ce qui est déjà là (« ecart_max_m »).
func ecart(id: String, nom: String, p: Vector2, base: Basis) -> Vector2:
	var cle := "%s%d,%d" % [id, int(p.x), int(p.y)]
	if _ecarts.has(cle):
		return _ecarts[cle][0]
	var e := de(nom)
	var res := Vector2.ZERO
	if not e.is_empty() and not e.get("f", []).is_empty():
		var l: Array = []
		for c in e["f"]:
			var q := PackedVector2Array()
			for k in range(0, c.size(), 2):
				var v: Vector3 = base * Vector3(c[k], 0, c[k + 1])
				q.append(Vector2(v.x, v.z) * vue.U)
			l.append(q)
		var r: float = float(e["r"]) * base.x.length() * vue.U
		var portee: float = float(vue.conf["decor"]["ecart_max_m"]) * vue.U
		var mieux := _mord(l, p, r)
		if mieux > 1.5:
			var bati := _pres_de(p, r).any(func(f): return f["leger"] <= 0 and p.distance_to(f["p"]) < r + f["r"])
			var a0 := float(absi(hash(cle)) % 628) / 100.0
			for d in [0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 4.0]:
				if d > 1.0 and not bati:          # seul un bâtiment repousse plus loin
					break
				for k in 10:
					var v: Vector2 = Vector2.from_angle(a0 + k * TAU / 10.0) * portee * d
					if vue.eau(p + v) > vue.hauteur(p + v) and vue.eau(p) <= vue.hauteur(p):
						continue
					var m := _mord(l, p + v, r)
					if m < mieux - 0.5:
						mieux = m
						res = v
				if mieux <= 1.5:
					break
	_ecarts[cle] = [res, p]
	return res


## Une plante sans contour (fleur, herbe haute, champignon) sort de la roche ou du mur où la carte l'a semée.
func hors_des_pleins(p: Vector2, nom: String, base: Basis) -> Vector2:
	if not de(nom).is_empty() and not de(nom).get("f", []).is_empty():
		return p
	var marge: float = clampf(vue.maillage(nom).get_aabb().size.x * 0.3 * base.x.length(), 0.05, 0.35) * vue.U
	var q := p
	for tour in 3:
		var pire := Vector2.ZERO
		for f in _pres_de(q, marge):
			if f["mou"] or q.distance_squared_to(f["p"]) > (f["r"] + marge) * (f["r"] + marge):
				continue
			for l in f["f"]:
				var b := _bord(q, l)
				var d := q.distance_to(b)
				var dedans := Geometry2D.is_point_in_polygon(q, l)
				if dedans or d < marge:
					var n: Vector2 = (q - b) / d if d > 0.01 else (q - f["p"]).normalized()
					var s: Vector2 = -n * (d + marge) if dedans else n * (marge - d)
					if s.length_squared() > pire.length_squared():
						pire = s
		if pire == Vector2.ZERO:
			break
		q += pire * 1.02
	return q if q.distance_to(p) < 3.0 * vue.U else p


## Surface partagée entre les contours l, posés en p, et tout ce qui est déjà là.
func _mord(l: Array, p: Vector2, r: float) -> float:
	var s := 0.0
	var vus := {}
	var a := Vector2i(((p - Vector2.ONE * r) / CASE).floor())
	var b := Vector2i(((p + Vector2.ONE * r) / CASE).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			for f in _cases.get(Vector2i(x, y), []):
				if vus.has(f["n"]) or p.distance_squared_to(f["p"]) > (r + f["r"]) * (r + f["r"]):
					continue
				vus[f["n"]] = true
				for c in l:
					var q := PackedVector2Array()
					for v in c:
						q.append(v + p)
					for t in f["f"]:
						for z in Geometry2D.intersect_polygons(q, t):
							var u := 0.0
							for k in z.size():
								u += (z[k] - p).cross(z[(k + 1) % z.size()] - p)
							s += absf(u) * 0.5
	return s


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
	var haut: float = sauf.franchit if sauf != null and "franchit" in sauf else 0.0      # en sautant, on passe par-dessus
	for f in _pres(p, r):
		if f["mou"] or f["bas"] or f["h"] <= haut:       # Axel, 1er janvier : « tout ce qu'il y a par terre me bloque »
			continue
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


## De combien le pied se lève en p, sur une pierre ou un fagot que l'on franchit (m).
func marche(p: Vector2, franchit := 0.0) -> float:
	var h := 0.0
	for f in _cases.get(Vector2i((p / CASE).floor()), []):
		if f["mou"] or not f["bas"] and f["h"] > franchit or p.distance_squared_to(f["p"]) > f["r"] * f["r"]:
			continue
		for q in f["f"]:
			if Geometry2D.is_point_in_polygon(p, q):
				h = maxf(h, f["h"] * 0.85 * smoothstep(0.0, 0.16 * vue.U, p.distance_to(_bord(p, q))))
	return h


## Est-on dans un buisson ? On le traverse, moins vite.
func fourre(p: Vector2) -> bool:
	for f in _cases.get(Vector2i((p / CASE).floor()), []):
		if f["mou"] and p.distance_squared_to(f["p"]) < f["r"] * f["r"]:
			return true
	return false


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
