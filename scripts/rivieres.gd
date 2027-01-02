class_name Rivieres
extends RefCounted
## Réseau des rivières (demande d'Axel, 24/12 : « que les rivières se rejoignent en fleuve et finissent dans
## la mer »). Des points semés sur la terre, à ecart_cases les uns des autres, s'écoulent chacun vers un
## voisin, par le chemin le plus facile jusqu'à la mer : le long des vallées (bruit « riviere »), sans
## remonter les pentes. Les chemins qui se rencontrent ne se quittent plus : c'est un arbre, chaque
## confluent grossit la rivière, et tout finit dans la mer. Réglages : generation.json « rivieres ».
##
## Le monde est sans fin : le réseau se calcule par pans de « pan » x « pan » points, avec une marge plus
## longue que la plus longue rivière. Un point s'écoule donc pareil d'un pan à l'autre, et un monde se
## retrouve le même quel que soit le chemin du joueur. Vérifier : tests/test_rivieres.gd.

var gen: GenerateurCarte
var c: Dictionary
var ecart: float               # entre deux points, en unités
var _pans: Dictionary = {}     # pan -> {carreau -> traits de rivière qui y passent [ax, ay, bx, by, demi-largeur en a, en b, niveau de l'eau en a, en b (m)]}
var _meandre := FastNoiseLite.new()
const HAUT := 0.8660254        # hauteur d'une rangée de triangles
const LOIN := 1 << 29


func _init(g: GenerateurCarte) -> void:
	gen = g
	c = g.conf["rivieres"]
	ecart = float(c["ecart_cases"]) * g.case_u
	_meandre.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_meandre.seed = hash([g.graine, "meandre"]) & 0x7fffffff
	_meandre.frequency = 1.0 / (float(c["meandre"]["longueur_cases"]) * g.case_u)
	_meandre.fractal_octaves = 1


# ------------------------------------------------------------------ lire
## Demi-largeur moins distance au fil de l'eau, en cases (positif : dans la rivière), et demi-largeur ici.
func lire(x: float, y: float) -> Vector2:
	var q := _tordre(x, y)
	var pan := _pan_de(q)
	if not _pans.has(pan):
		Souffle.d_une_traite(_calculer.bind(pan))
	return _lire_dans(pan, q)


## À combien de cases est la berge de la rivière la plus proche (« max » au plus, 0 dans l'eau).
func loin(x: float, y: float, max_: float) -> float:
	var q := _tordre(x, y)
	var pan := _pan_de(q)
	if not _pans.has(pan):
		Souffle.d_une_traite(_calculer.bind(pan))
	var cote := float(c["carreau_cases"]) * gen.case_u
	var ici := Vector2i(floori(q.x / cote), floori(q.y / cote))
	var n := ceili((max_ - 2.5) / float(c["carreau_cases"]))
	var d := max_
	var vus := {}
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var liste = _pans[pan].get(ici + Vector2i(i, j))
			if liste == null:
				continue
			for t: PackedFloat32Array in liste:
				var a := Vector2(t[0], t[1])
				if vus.has(a):
					continue
				vus[a] = true
				d = minf(d, Geometry2D.get_closest_point_to_segment(q, a, Vector2(t[2], t[3])).distance_to(q) / gen.case_u - maxf(t[4], t[5]))
	return maxf(d, 0.0)


func _lire_dans(pan: Vector2i, q: Vector2) -> Vector2:
	var cote := float(c["carreau_cases"]) * gen.case_u
	var liste = _pans[pan].get(Vector2i(floori(q.x / cote), floori(q.y / cote)))
	var mieux := Vector2(-9.0, 0.0)
	if liste == null:
		return mieux
	for t: PackedFloat32Array in liste:
		var dx := t[2] - t[0]
		var dy := t[3] - t[1]
		var k := clampf(((q.x - t[0]) * dx + (q.y - t[1]) * dy) / maxf(dx * dx + dy * dy, 0.001), 0.0, 1.0)
		var ex := q.x - t[0] - dx * k
		var ey := q.y - t[1] - dy * k
		var l := t[4] + (t[5] - t[4]) * k
		var n := l - sqrt(ex * ex + ey * ey) / gen.case_u
		if n > mieux.x:
			mieux = Vector2(n, l)
	return mieux


## Le courant en p : où va l'eau (vecteur unité, vers l'aval) et la demi-largeur du lit en cases ; (0, 0, 0) hors du lit.
## Deux bras qui se rejoignent mêlent leurs sens : l'eau tourne sans à-coup.
func courant(x: float, y: float) -> Vector3:
	var q := _tordre(x, y)
	var pan := _pan_de(q)
	if not _pans.has(pan):
		Souffle.d_une_traite(_calculer.bind(pan))
	var cote := float(c["carreau_cases"]) * gen.case_u
	var liste = _pans[pan].get(Vector2i(floori(q.x / cote), floori(q.y / cote)))
	if liste == null:
		return Vector3.ZERO
	var d := Vector2.ZERO
	var large := 0.0
	var poids := 0.0
	for t: PackedFloat32Array in liste:
		var v := Vector2(t[2] - t[0], t[3] - t[1])
		var k := clampf(((q.x - t[0]) * v.x + (q.y - t[1]) * v.y) / maxf(v.length_squared(), 0.001), 0.0, 1.0)
		var l := t[4] + (t[5] - t[4]) * k
		var n := l + 1.5 - Vector2(q.x - t[0] - v.x * k, q.y - t[1] - v.y * k).length() / gen.case_u
		if n <= 0.0:
			continue
		var w := n * n * n * l
		d += v.normalized() * w
		large += l * w
		poids += w
	if poids <= 0.0 or d.length_squared() < 1e-9:
		return Vector3.ZERO
	# le réseau se lit à travers une eau qui tremble : on redresse la direction
	var e := 8.0
	var a := (_tordre(x + e, y) - q) / e
	var b := (_tordre(x, y + e) - q) / e
	var det := a.x * b.y - b.x * a.y
	if absf(det) > 0.05:
		d = Vector2(b.y * d.x - b.x * d.y, a.x * d.y - a.y * d.x) / det
	d = d.normalized()
	return Vector3(d.x, d.y, large / poids)


## Les méandres : on lit le réseau à travers une eau qui tremble, il ondule.
func _tordre(x: float, y: float) -> Vector2:
	var f := float(c["meandre"]["force_cases"]) * gen.case_u
	return Vector2(x + _meandre.get_noise_2d(x, y) * f, y + _meandre.get_noise_2d(x + 9137.0, y - 5519.0) * f)


func _pan_de(q: Vector2) -> Vector2i:
	var n := float(c["pan"])
	return Vector2i(floori(q.x / (ecart * n)), floori(q.y / (ecart * HAUT * n)))


## Prépare ce qu'il faut autour d'un morceau de carte, en partageant le calcul entre les images.
func preparer(r: Rect2) -> void:
	for p in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		var pan := _pan_de(_tordre(p.x, p.y))
		if not _pans.has(pan):
			await _calculer(pan)


## Les bouts de rivière dont le carreau touche (x, y).
func traits_en(x: float, y: float) -> Array:
	var q := _tordre(x, y)
	var pan := _pan_de(q)
	if not _pans.has(pan):
		Souffle.d_une_traite(_calculer.bind(pan))
	var cote := float(c["carreau_cases"]) * gen.case_u
	return _pans[pan].get(Vector2i(floori(q.x / cote), floori(q.y / cote)), [])


## Les bouts de rivière à moins de Vallees.LARGE cases du cadre r, chacun une fois.
func traits_autour(r: Rect2) -> Array:
	var z := Rect2(_tordre(r.position.x, r.position.y), Vector2.ZERO)
	for i in 5:
		for j in 5:
			var p := r.position + r.size * Vector2(i, j) / 4.0
			z = z.expand(_tordre(p.x, p.y))
	z = z.grow((Vallees.LARGE + 3.0) * gen.case_u)
	var cote := float(c["carreau_cases"]) * gen.case_u
	var pan := _pan_de(z.get_center())
	if not _pans.has(pan):
		Souffle.d_une_traite(_calculer.bind(pan))
	var vus := {}
	for j in range(floori(z.position.y / cote), floori(z.end.y / cote) + 1):
		for i in range(floori(z.position.x / cote), floori(z.end.x / cote) + 1):
			for t: PackedFloat32Array in _pans[pan].get(Vector2i(i, j), []):
				vus[[t[0], t[1], t[2], t[3]]] = t
	return vus.values()


# ------------------------------------------------------------------ calculer
func _point(u: int, v: int) -> Vector2:
	var h := hash([gen.graine, "source", u, v])
	var j := float(c["hasard"])
	return Vector2(u + 0.5 * posmod(v, 2) + (float(h & 1023) / 1023.0 - 0.5) * j,
		(v + (float((h >> 10) & 1023) / 1023.0 - 0.5) * j) * HAUT) * ecart


func _altitude(q: Vector2) -> float:
	var w := _tordre(q.x, q.y)       # l'endroit du monde que ce point du réseau dessine
	return gen.relief(2.0 * q.x - w.x, 2.0 * q.y - w.y)


## Les six voisins d'un point, selon la parité de sa rangée ; k et k + 3 se font face.
const VOISINS := [
	[Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1)],
	[Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)],
]


func _calculer(pan: Vector2i) -> void:
	var np := int(c["pan"])
	var marge := int(c["marge"])
	var n := np + 2 * marge
	var u0 := pan.x * np - marge
	var v0 := pan.y * np - marge
	var mer := float(gen.conf["altitudes"]["mer"])
	var haut := float(gen.conf["bruits"]["riviere"]["altitude_max"])
	var traits := {}
	var pts := PackedVector2Array()
	var alts := PackedFloat32Array()
	var vals := PackedFloat32Array()
	pts.resize(n * n)
	alts.resize(n * n)
	vals.resize(n * n)
	var vallee := float(c["vallee"])
	for v in n:
		if Souffle.trop():
			await Souffle.pause()
		for u in n:
			var k := v * n + u
			var p := _point(u0 + u, v0 + v)
			pts[k] = p
			alts[k] = _altitude(p)
			vals[k] = absf(gen._b("riviere", p.x, p.y))
	# le chemin le plus facile vers la mer, de proche en proche en partant d'elle ; coûts entiers, rangés
	# par casiers, et à égalité le plus petit voisin : le résultat ne dépend pas de l'ordre
	var cout := PackedInt32Array()
	cout.resize(n * n)
	cout.fill(LOIN)
	var aval := PackedInt32Array()         # direction 0 à 5, ou 6 à 11 quand la mer est au bout
	aval.resize(n * n)
	aval.fill(-1)
	var large := await _grandes_mers(alts, mer, n, v0)
	var fin := int(c["cout_max"])
	var casiers: Array = []
	casiers.resize(fin + 1)
	var monte := float(c["montee"])
	for v in range(1, n - 1):
		if Souffle.trop():
			await Souffle.pause()
		for u in range(1, n - 1):
			var k := v * n + u
			if alts[k] < mer or alts[k] > haut:
				continue
			var vois: Array = VOISINS[posmod(v0 + v, 2)]
			for d in 6:
				var k2: int = k + vois[d].x + vois[d].y * n
				if not large[k2]:
					continue
				# une côte n'a pas partout son embouchure : les rivières se cherchent avant d'y arriver
				var e := int(c["cote"][0]) + posmod(hash([gen.graine, "embouchure", u0 + u, v0 + v]), int(c["cote"][1]))
				if e < cout[k]:
					cout[k] = e
					aval[k] = 6 + d
			if cout[k] <= fin:
				if casiers[cout[k]] == null:
					casiers[cout[k]] = PackedInt32Array()
				casiers[cout[k]].append(k)
	for prix in fin + 1:
		if casiers[prix] == null:
			continue
		if Souffle.trop():
			await Souffle.pause()
		for k: int in casiers[prix]:
			if cout[k] != prix:
				continue
			var u := k % n
			var v := k / n
			if u == 0 or v == 0 or u == n - 1 or v == n - 1:
				continue
			var vois: Array = VOISINS[posmod(v0 + v, 2)]
			for d in 6:
				var k2: int = k + vois[d].x + vois[d].y * n      # d'où l'eau viendrait
				if alts[k2] < mer or alts[k2] > haut or cout[k2] <= prix:
					continue
				var e := prix + 1 + int(10.0 * (1.0 + vallee * minf(1.0, (vals[k] + vals[k2]) * 1.5) + monte * maxf(0.0, alts[k] - alts[k2])))
				if e > fin or e > cout[k2]:
					continue
				var vers := posmod(d + 3, 6)
				if e == cout[k2] and aval[k2] <= vers:
					continue
				if e < cout[k2]:
					if casiers[e] == null:
						casiers[e] = PackedInt32Array()
					casiers[e].append(k2)
				cout[k2] = e
				aval[k2] = vers
	# le débit : chaque point ajoute sa source à tout ce qui est en aval, du plus loin au plus près de la mer
	var debit := PackedInt32Array()
	debit.resize(n * n)
	for prix in range(fin, -1, -1):
		if casiers[prix] == null:
			continue
		for k: int in casiers[prix]:
			if cout[k] != prix:
				continue
			debit[k] += 1
			if aval[k] < 6:
				debit[_vers(k, aval[k], n, v0)] += debit[k]
	# le niveau de l'eau (m) : en descendant chaque rivière, le plus bas de ce qu'elle a traversé. Jamais elle ne remonte ;
	# où la terre est plus haute, elle s'y creuse une vallée (scripts/vallees.gd)
	var seuil := int(c["debit_min"])
	var coudes := PackedFloat32Array()
	coudes.resize(n * n)
	coudes.fill(INF)
	var milieux := coudes.duplicate()
	for prix in range(fin, -1, -1):
		if casiers[prix] == null or gen.vallees == null:
			continue
		for k: int in casiers[prix]:
			if cout[k] != prix or debit[k] < seuil:
				continue
			if Souffle.trop():
				await Souffle.pause()
			var k2 := _vers(k, aval[k] % 6, n, v0)
			var l := largeur(debit[k])
			coudes[k] = minf(coudes[k], _bas(pts[k], pts[k2], l))
			milieux[k] = minf(coudes[k], _bas((pts[k] + pts[k2]) * 0.5, pts[k2], l))
			if aval[k] < 6:
				coudes[k2] = minf(coudes[k2], milieux[k])
			else:                                  # elle arrive à la mer à son niveau, par une pente douce, jamais par une bosse
				var d := _jusqu_a_la_cote(pts[k], pts[k2], mer)
				var demi := pts[k].distance_to(pts[k2]) * 0.5 / gen.case_u
				coudes[k] = minf(coudes[k], maxf(d - 5.0, 0.0) * float(c["estuaire_pente"]))
				milieux[k] = minf(milieux[k], maxf(d - demi - 5.0, 0.0) * float(c["estuaire_pente"]))
	# les rivières de ce pan : une courbe par point, du milieu d'un affluent au milieu de l'aval ; tous les
	# affluents d'un point se rejoignent ainsi sans angle
	for v in range(marge - 2, marge + np + 2):
		if Souffle.trop():
			await Souffle.pause()
		for u in range(marge - 2, marge + np + 2):
			var k := v * n + u
			if aval[k] < 0 or debit[k] < seuil:
				continue
			var au_bout := aval[k] >= 6
			var k2 := _vers(k, aval[k] % 6, n, v0)
			var p := pts[k]
			var bout := pts[k2]
			var m := (p + bout) * 0.5
			var l := largeur(debit[k])
			var vois: Array = VOISINS[posmod(v0 + v, 2)]
			var source := true
			for d in 6:
				var ka: int = k + vois[d].x + vois[d].y * n
				if aval[ka] == posmod(d + 3, 6) and debit[ka] >= seuil:
					source = false
					_courbe(traits, (pts[ka] + p) * 0.5, p, m, largeur(debit[ka]), l, milieux[ka], coudes[k], milieux[k])
			if source:
				_courbe(traits, p, (p + m) * 0.5, m, float(c["source"]), l, coudes[k], (coudes[k] + milieux[k]) * 0.5, milieux[k])
			if au_bout:
				_courbe(traits, m, (m + bout) * 0.5, bout, l, l * float(c["embouchure"]), milieux[k], milieux[k] * 0.35, 0.0)
	_pans[pan] = traits


## Combien de cases de a à la ligne d'eau, en allant vers b, un point en pleine mer.
func _jusqu_a_la_cote(a: Vector2, b: Vector2, mer: float) -> float:
	var l := a.distance_to(b) / gen.case_u
	for i in 24:
		var q := a.lerp(b, i / 24.0)
		var p: Vector2 = 2.0 * q - _tordre(q.x, q.y)
		if gen.relief(p.x, p.y) < mer:
			return l * maxf(i - 1, 0) / 24.0
	return l


## Le plus bas de la terre en travers de la rivière, en ce point du réseau ; dans un lac, le niveau du lac.
func _bas(q: Vector2, vers: Vector2, l: float) -> float:
	var t := (vers - q).normalized().orthogonal() * (l + 1.0) * gen.case_u
	var h := INF
	for e in [Vector2.ZERO, t, -t, t * (1.0 + 6.0 / (l + 1.0)), -t * (1.0 + 6.0 / (l + 1.0))]:
		var w := _tordre(q.x + e.x, q.y + e.y)
		var p: Vector2 = 2.0 * (q + e) - w
		h = minf(h, gen.vallees.terre(p.x, p.y))
		if e == Vector2.ZERO:
			h = minf(h, gen.vallees.lac_brut(p.x, p.y))
	return h


## Les points en pleine mer. Un creux d'eau salée de quelques points n'en est pas une : les rivières le
## traversent et vont plus loin. Une mer qui sort de la fenêtre calculée est grande.
func _grandes_mers(alts: PackedFloat32Array, mer: float, n: int, v0: int) -> PackedByteArray:
	var grande := PackedByteArray()
	grande.resize(n * n)
	var vu := PackedByteArray()
	vu.resize(n * n)
	var mini_ := int(c["mer_points"])
	for k0 in n * n:
		if vu[k0] or alts[k0] >= mer:
			continue
		if Souffle.trop():
			await Souffle.pause()
		vu[k0] = 1
		var nappe := PackedInt32Array([k0])
		var ouverte := false
		var i := 0
		while i < nappe.size():
			var k := nappe[i]
			i += 1
			var u := k % n
			var v := k / n
			if u == 0 or v == 0 or u == n - 1 or v == n - 1:
				ouverte = true
				continue
			for d in 6:
				var k2 := _vers(k, d, n, v0)
				if not vu[k2] and alts[k2] < mer:
					vu[k2] = 1
					nappe.append(k2)
		if ouverte or nappe.size() >= mini_:
			for k in nappe:
				grande[k] = 1
	return grande


func _vers(k: int, d: int, n: int, v0: int) -> int:
	var o: Vector2i = VOISINS[posmod(v0 + k / n, 2)][d]
	return k + o.x + o.y * n


## Demi-largeur (en cases) d'une rivière qui reçoit « debit » sources.
func largeur(debit: int) -> float:
	var l: Array = c["largeur"]
	return minf(float(l[1]), float(l[0]) + float(c["grossit"]) * sqrt(float(debit - int(c["debit_min"]))))


## Une courbe de a à b, tirée vers t, rangée en petits traits dans les carreaux qu'elle touche.
func _courbe(traits: Dictionary, a: Vector2, t: Vector2, b: Vector2, la: float, lb: float, na: float, nt: float, nb: float) -> void:
	var cote := float(c["carreau_cases"]) * gen.case_u
	var pas := 5
	var p := a
	for i in pas:
		var s := float(i + 1) / pas
		var q := a.lerp(t, s).lerp(t.lerp(b, s), s)
		var l0 := lerpf(la, lb, s - 1.0 / pas)
		var l1 := lerpf(la, lb, s)
		var r := Rect2(p, Vector2.ZERO).expand(q).grow((maxf(l0, l1) + 2.5) * gen.case_u)
		var s0 := s - 1.0 / pas
		var trait_ := PackedFloat32Array([p.x, p.y, q.x, q.y, l0, l1, lerpf(lerpf(na, nt, s0), lerpf(nt, nb, s0), s0), lerpf(lerpf(na, nt, s), lerpf(nt, nb, s), s)])
		for j in range(floori(r.position.y / cote), floori(r.end.y / cote) + 1):
			for k in range(floori(r.position.x / cote), floori(r.end.x / cote) + 1):
				var ca := Vector2i(k, j)
				if not traits.has(ca):
					traits[ca] = []
				traits[ca].append(trait_)
		p = q
