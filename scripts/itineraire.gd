class_name Itineraire
extends RefCounted
## Le chemin d'une caravane de la cité à une ville voisine (demande d'Axel du 24/12) : il suit les routes
## quand il y en a, contourne lacs et maisons, et ne passe l'eau que sur un pont. S'il en manque un, il dit où.
## La recherche se fait par petits bouts (avancer) : plusieurs milliers de cases ne se calculent pas en une
## image. Réglages : data/caravanes.json « chemin ».

const VOISINES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var fini := false
var points := PackedVector2Array()    # de la cité au voisin ; vide s'il n'y a pas de passage
var gues: Array = []                  # [{"p": milieu de l'eau à franchir, "large"}] : les ponts qui manquent
var longueur := 0.0

var _carte: Node
var _de: Vector2
var _vers: Vector2
var _pas := 24.0
var _routes: Dictionary = {}          # case -> vrai, là où une route passe déjà
var _ponts: Dictionary = {}           # case d'une rive -> [[case de l'autre rive, bout ici, bout là-bas]]
var _gene: Callable                   # ce qu'on contourne : gene(p) -> bool
var _but: Vector2i
var _cout: Dictionary = {}
var _vient: Dictionary = {}           # case -> [case d'avant, pont emprunté ou []]
var _vus: Dictionary = {}
var _mouille: Dictionary = {}
var _casiers: Dictionary = {}         # coût arrondi -> cases à visiter : une file sans tri
var _rang := 0
var _dernier := 0
var _reste := 0


static func conf() -> Dictionary:
	return Donnees.caravanes["chemin"]


func _init(carte: Node, de: Vector2, vers: Vector2, routes: Array, gene: Callable) -> void:
	_carte = carte
	_de = de
	_vers = vers
	_gene = gene
	_pas = float(conf()["pas_u"])
	_reste = int(conf()["cases_max"])
	for r in routes:
		for p in r:
			_routes[_case(p)] = true
	for t in carte.ponts:
		for k in 2:
			_ponts.get_or_add(_case(t[k]), []).append([_case(t[1 - k]), t[k], t[1 - k]])
	_but = _case(vers)
	var a := _case(de)
	_cout[a] = 0.0
	_ranger(a)
	_rang = _casiers.keys()[0]


func _case(p: Vector2) -> Vector2i:
	return Vector2i((p / _pas).round())


## Demi-case : le milieu de chaque pas se regarde aussi, une rivière étroite ne passe pas entre deux cases.
func _eau(demi: Vector2i) -> bool:
	if not _mouille.has(demi):
		_mouille[demi] = _carte.eau_a(Vector2(demi) * _pas / 2.0) != 0
	return _mouille[demi]


func _ranger(c: Vector2i) -> void:
	var f := int((float(_cout[c]) + Vector2(_but - c).length()) * 2.0)
	f = maxi(f, _rang)
	_casiers.get_or_add(f, []).append(c)
	_dernier = maxi(_dernier, f)


## Regarde n cases de plus ; vrai quand c'est fini.
func avancer(n: int) -> bool:
	while not fini and n > 0:
		var pile: Array = _casiers.get(_rang, [])
		if pile.is_empty():
			_casiers.erase(_rang)
			_rang += 1
			if _rang > _dernier:
				fini = true
			continue
		var c: Vector2i = pile.pop_back()
		if _vus.has(c):
			continue
		_vus[c] = true
		n -= 1
		_reste -= 1
		if c == _but:
			_remonter()
			fini = true
		elif _reste <= 0:
			fini = true
		else:
			_etendre(c)
	if fini:
		_cout.clear()
		_vus.clear()
		_casiers.clear()
		_mouille.clear()
	return fini


func _etendre(c: Vector2i) -> void:
	var k := conf()
	for d in VOISINES:
		var v: Vector2i = c + d
		if _vus.has(v):
			continue
		var pas: float = Vector2(d).length()
		if _eau(v * 2):
			pas *= float(k["eau"])
		elif _eau(c * 2 + d):
			pas *= float(k["eau"]) * 0.6
		else:
			var p := Vector2(v) * _pas
			if _routes.has(v):
				pas *= float(k["route"])
			else:
				pas *= float(k["pays"].get(_carte.biome_a(p), 1.0))
			if _gene.call(p) or _carte.sur_une_paroi(p):
				pas *= float(k["gene"])
			if [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(e): return _eau(v * 2 + e)):
				pas *= float(k["berge"])       # un char ne longe pas l'eau au ras de la rive
		_noter(c, v, pas, [])
	for t in _ponts.get(c, []):
		_noter(c, t[0], t[1].distance_to(t[2]) / _pas, [t[1], t[2]])


func _noter(c: Vector2i, v: Vector2i, pas: float, pont: Array) -> void:
	var n: float = float(_cout[c]) + pas
	if n < float(_cout.get(v, INF)):
		_cout[v] = n
		_vient[v] = [c, pont]
		_ranger(v)


## Le chemin trouvé, du voisin à la cité, remis dans l'ordre : par tronçons entre les ponts, adoucis.
func _remonter() -> void:
	var troncons := [PackedVector2Array([_vers])]
	var c := _but
	while _vient.has(c):
		var pont: Array = _vient[c][1]
		c = _vient[c][0]
		if pont.is_empty():
			if _vient.has(c):
				troncons[-1].append(Vector2(c) * _pas)
		else:
			troncons[-1].append(pont[1])
			troncons.append(PackedVector2Array([pont[0]]))
	troncons[-1].append(_de)
	troncons.reverse()
	for t in troncons:
		t.reverse()
		_noter_les_gues(t)
		points.append_array(_adoucir(t))
	_a_sec()
	_border()
	for i in points.size() - 1:
		longueur += points[i].distance_to(points[i + 1])


## Là où ce tronçon entre dans l'eau : un pont par passage.
func _noter_les_gues(t: PackedVector2Array) -> void:
	var debut := Vector2.INF
	var fin := Vector2.INF
	for i in t.size() - 1:
		var n := maxi(1, ceili(t[i].distance_to(t[i + 1]) / 6.0))
		for j in n:
			var p := t[i].lerp(t[i + 1], float(j) / n)
			if _carte.eau_a(p) != 0 and not _carte.sur_pont(p):
				if debut == Vector2.INF:
					debut = p
				fin = p
			elif debut != Vector2.INF:
				_noter_un_gue(debut, fin)
				debut = Vector2.INF
	if debut != Vector2.INF:
		_noter_un_gue(debut, fin)


## Trop court, c'est qu'on frôle la berge : le chemin s'en écarte tout seul (_a_sec).
func _noter_un_gue(a: Vector2, b: Vector2) -> void:
	var large := a.distance_to(b) + 6.0
	if large >= float(conf()["gue_min_u"]):
		gues.append({"p": (a + b) / 2.0, "large": large})


## La ville commence avant son feu : on s'arrête à ses premières maisons.
func _border() -> void:
	var bord := float(conf()["bord_u"])
	while points.size() > 2 and points[-2].distance_to(_vers) < bord:
		points.remove_at(points.size() - 1)
	var a := points[-2]
	var loin := a.distance_to(_vers)
	if loin > bord:
		points[-1] = _vers + _vers.direction_to(a) * bord


## Un point qui frôle l'eau passe sur la berge, sauf à un gué où le pont manque.
func _a_sec() -> void:
	for i in range(1, points.size() - 1):
		var p := points[i]
		if _carte.eau_a(p) != 0 and not _carte.sur_pont(p) and not gues.any(func(g): return g["p"].distance_to(p) < float(g["large"]) / 2.0 + 10.0):
			var q: Vector2 = _carte.au_sec(p, 24.0)
			points[i] = p if q == Vector2.INF else q


## Coupe les marches d'escalier de la grille sans jamais entrer dans l'eau ni dans ce qu'on contourne, puis
## arrondit les angles.
func _adoucir(t: PackedVector2Array) -> PackedVector2Array:
	if t.size() < 3:
		return t
	var droit := PackedVector2Array([t[0]])
	var i := 0
	while i < t.size() - 1:
		var j := i + 1
		if not _routes.has(_case(t[i])):
			while j + 1 < t.size() and j - i < int(conf()["raccourci"]) and not _routes.has(_case(t[j])) and _degage(t[i], t[j + 1]):
				j += 1
		droit.append(t[j])
		i = j
	for passe in 2:
		var doux := PackedVector2Array([droit[0]])
		for k in droit.size() - 1:
			var a := droit[k].lerp(droit[k + 1], 0.25)
			var b := droit[k].lerp(droit[k + 1], 0.75)
			if k > 0:
				doux.append(a)
			if k < droit.size() - 2:
				doux.append(b)
		doux.append(droit[-1])
		droit = doux
	return droit


func _degage(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 8.0)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if _carte.eau_a(p) != 0 or _gene.call(p) or _carte.sur_une_paroi(p):
			return false
	return true
