class_name Vallees
extends RefCounted
## La hauteur de l'eau douce dans le monde en relief, et la vallée qu'elle creuse (Axel, 02/01/2027 : « il y a encore des
## rivières qui montent des flancs de falaise »). Une rivière ne remonte jamais : chaque bout de son réseau porte le
## niveau de ses deux extrémités (scripts/rivieres.gd), le plus bas de tout ce qui est en amont ; un lac est plat, et la
## rivière qui le traverse y entre et en sort à son niveau. Là où la terre est plus haute que l'eau, c'est elle qui se
## creuse. Hauteurs en mètres, celles de data/vue3d.json « relief » ; réglages : « lits ».

const LARGE := 16.0                    # cases : au-delà, l'eau ne façonne plus le terrain
var gen: GenerateurCarte
var c: Dictionary
var _points: Array
var _berge := 0.0
var _lacs: Dictionary = {}             # nœud de la grille des lacs -> le lac : [niveau brut, niveau une fois les rivières passées ou NAN, nœuds]
const LAC := 9.0                       # la même chose pour un lac : plus loin, la distance à sa rive ne se lit plus
var _pres: Dictionary = {}             # nœud -> le lac le plus proche
const PAS := 48.0                      # trois mètres entre deux nœuds

# ce que lire() vient de trouver
var n := -99.0                         # cases dans le lit de la rivière (négatif : à terre)
var niveau := 0.0                      # de l'eau de la rivière (m)
var large := 0.0                       # demi-largeur du lit (cases)
var pente := 0.0                       # de l'eau, mètres par mètre
var n_lac := -99.0
var niveau_lac := 0.0


func _init(g: GenerateurCarte) -> void:
	gen = g
	c = Donnees.vue3d["lits"]
	_points = Donnees.vue3d["relief"]["points"]
	_berge = float(Donnees.vue3d["relief"]["berge_m"])


## Le sol, en mètres, pour une altitude du générateur.
func hauteur(a: float) -> float:
	for k in range(1, _points.size()):
		if a < float(_points[k][0]):
			return lerpf(float(_points[k - 1][1]), float(_points[k][1]), clampf((a - float(_points[k - 1][0])) / (float(_points[k][0]) - float(_points[k - 1][0])), 0.0, 1.0))
	return float(_points[-1][1])


func terre(x: float, y: float) -> float:
	return hauteur(gen._b("altitude", x, y) * float(gen.conf["altitudes"].get("etirement", 1.3)))


# ------------------------------------------------------------------ les lacs
## Cases dans un lac (négatif : à terre) ; même calcul que generateur_carte._rivage.
func dans_un_lac(x: float, y: float) -> float:
	var alt: Dictionary = gen.conf["altitudes"]
	var a := gen.relief(x, y)
	if a > float(alt["collines"]) + 0.5 or a < float(alt["mer"]) - 0.06:
		return -99.0
	var r: Dictionary = gen.conf["rivage"]
	return minf((gen._b("lac", x, y) - float(gen.conf["bruits"]["lac"]["seuil"])) / float(r["pente_lac"]), (float(alt["collines"]) - a) / float(r["pente_mer"]))


## Le lac de ce nœud, ou [] ; il se reconnaît de proche en proche, une fois pour toutes.
func _lac_en(k: Vector2i) -> Array:
	if _lacs.has(k):
		return _lacs[k]
	if dans_un_lac(k.x * PAS, k.y * PAS) < -0.5:
		_lacs[k] = []
		return []
	var lac := [INF, NAN, [k]]
	_lacs[k] = lac
	var i := 0
	while i < lac[2].size() and i < 20000:
		var ici: Vector2i = lac[2][i]
		i += 1
		lac[0] = minf(lac[0], terre(ici.x * PAS, ici.y * PAS))
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var v: Vector2i = ici + d
			if not _lacs.has(v):
				if dans_un_lac(v.x * PAS, v.y * PAS) >= -0.5:
					_lacs[v] = lac
					lac[2].append(v)
				else:
					_lacs[v] = []
	return lac


func _lac_pres(x: float, y: float) -> Array:
	var b := Vector2i(roundi(x / PAS), roundi(y / PAS))
	if not _pres.has(b):
		_pres[b] = _chercher_le_lac(b)
	return _pres[b]


func _chercher_le_lac(b: Vector2i) -> Array:
	for r in range(0, int(LAC * 16.0 / PAS) + 2):
		var mieux := []
		var d := INF
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var l := _lac_en(b + Vector2i(i, j))
				var e := Vector2(b.x + i, b.y + j).distance_squared_to(Vector2(b))
				if not l.is_empty() and e < d:
					d = e
					mieux = l
		if not mieux.is_empty():
			return mieux
	return []


## Le niveau d'un lac avant que les rivières ne le traversent : le plus bas de son bord. INF hors d'un lac.
func lac_brut(x: float, y: float) -> float:
	if dans_un_lac(x, y) < 0.0:
		return INF
	var l := _lac_pres(x, y)
	return l[0] if not l.is_empty() else INF


## Son niveau : celui de la rivière qui en sort, s'il en sort une.
func _niveau_du_lac(l: Array) -> float:
	if is_nan(l[1]):
		l[1] = l[0]
		for k: Vector2i in l[2]:
			var x := k.x * PAS
			var y := k.y * PAS
			if dans_un_lac(x, y) < 0.0:
				continue
			for t in gen.reseau.traits_en(x, y):
				var q := gen.reseau._tordre(x, y)
				if Geometry2D.get_closest_point_to_segment(q, Vector2(t[0], t[1]), Vector2(t[2], t[3])).distance_to(q) < PAS:
					l[1] = minf(l[1], t[7])
	return l[1]


# ------------------------------------------------------------------ lire
## Ce que l'eau douce fait en (x, y). « traits » : ceux de rivieres.traits_autour, pour lire tout un morceau.
func lire(x: float, y: float, traits: Array) -> void:
	n = -99.0
	n_lac = -99.0
	pente = 0.0
	large = 0.0
	var q := gen.reseau._tordre(x, y)
	var somme := 0.0
	var h := 0.0
	var s := 0.0
	var l := 0.0
	for t: PackedFloat32Array in traits:
		var dx := t[2] - t[0]
		var dy := t[3] - t[1]
		var long := maxf(dx * dx + dy * dy, 0.001)
		var k := clampf(((q.x - t[0]) * dx + (q.y - t[1]) * dy) / long, 0.0, 1.0)
		var ex := q.x - t[0] - dx * k
		var ey := q.y - t[1] - dy * k
		var la := t[4] + (t[5] - t[4]) * k
		var d := sqrt(ex * ex + ey * ey) / 16.0
		if d - la > LARGE:
			continue
		n = maxf(n, la - d)
		var w := pow(1.0 / (0.3 + maxf(d - la * 0.5, 0.0)), 4.0) * la      # le bras le plus proche l'emporte, sans couture
		somme += w
		h += w * (t[6] + (t[7] - t[6]) * k)
		s += w * (t[6] - t[7]) / (sqrt(long) / 16.0)
		l += w * la
	if somme > 0.0:
		niveau = h / somme - _berge
		pente = s / somme
		large = l / somme
	n_lac = dans_un_lac(x, y)
	if n_lac <= -LAC:
		n_lac = -99.0
	else:
		var lac := _lac_pres(x, y)
		if lac.is_empty():
			n_lac = -99.0
		else:
			niveau_lac = _niveau_du_lac(lac) - _berge
			if somme > 0.0:                # la rivière y entre et en sort à son niveau
				var w := smoothstep(-5.0, 0.0, n_lac)
				niveau = lerpf(niveau, niveau_lac, w)
				pente *= 1.0 - w


## La terre h (m, avant ses petites bosses) une fois la vallée creusée, d'après ce que lire() a trouvé.
func creuser(h: float) -> float:
	return vallee(vallee(h, n, niveau), n_lac, niveau_lac, LAC)


func vallee(h: float, cases: float, eau: float, portee := LARGE) -> float:
	if cases < -portee:
		return h
	var bord := eau + _berge
	var loin := clampf(absf(h - bord) * float(c["vallee"]), 3.0, portee - 1.0)
	return lerpf(bord, h, smoothstep(0.5, loin, -cases))


## Le niveau de l'eau en p (m), rivière ou lac ; NAN s'il n'y en a pas à portée.
func eau(p: Vector2) -> float:
	lire(p.x, p.y, gen.reseau.traits_en(p.x, p.y))
	if n_lac > n:
		return niveau_lac
	return marche(niveau + _berge, pente, c).x - _berge if n > -LARGE else NAN


## Une eau de pente forte tombe de marche en marche : le niveau (m) une fois les marches taillées, et ce que la pente y gagne.
static func marche(niveau: float, pente: float, c: Dictionary) -> Vector2:
	var l: Array = c["marches_pente"]
	var w := smoothstep(float(l[0]), float(l[1]), pente)
	if w <= 0.0:
		return Vector2(niveau, 1.0)
	var haut := float(c["marche_m"])
	var k := floorf(niveau / haut)
	var f := niveau / haut - k
	var bas := 1.0 - float(c["marche_part"])
	var g := clampf((f - bas) / (1.0 - bas), 0.0, 1.0)
	return Vector2(lerpf(niveau, (k + g * g * (3.0 - 2.0 * g)) * haut, w), lerpf(1.0, 0.25 + 6.0 * g * (1.0 - g) / (1.0 - bas), w))


## Le sol en p, sa vallée creusée (m).
func sol(p: Vector2, h: float) -> float:
	lire(p.x, p.y, gen.reseau.traits_autour(Rect2(p, Vector2.ZERO)))
	return creuser(h)
