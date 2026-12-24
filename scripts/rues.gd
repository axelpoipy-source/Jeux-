extends Node2D
## Les rues d'un quartier (data/cite.json « rues ») : une allée devant chaque rangée de maisons, les
## ruelles qui les relient et le chemin jusqu'au feu de la tribu. Un seul dessin par quartier, en petits
## bouts de sol nu, puis de dalles quand la cité connaît les voies pavées.

var allees: Dictionary = {}        # y de l'allée -> [x du début, x de la fin]
var ruelles: Dictionary = {}       # y d'une allée -> x où traverser sa rangée de maisons, depuis l'allée d'au-dessus
var place := Rect2()               # la place du quartier, s'il en a une
var _ys: Array = []                # les allées, de haut en bas
var _courbe: Array = []            # leur ondulation (cite.onde)
var chemin := PackedVector2Array() # du quartier jusqu'au feu
var _cite: Node2D = null
var _marques: Array = []
var _connus: Dictionary = {}       # point -> [dessin, place], déjà cherché (rien dans l'eau)
var _pave := false


func configurer(cite: Node2D) -> void:
	_cite = cite
	z_as_relative = false
	z_index = int(Donnees.carte.get("assises", {}).get("z", -7))
	if cite.carte.cycle:
		material = cite.carte.cycle.materiau_saison


## lots : ceux du quartier q qui sont bâtis ou en chantier.
func tracer(q: Dictionary, lots: Array) -> void:
	var def: Dictionary = _cite.quartier(q["t"])
	var demi := float(def["pas_u"][0]) * 0.5
	allees = {}
	for l in lots:
		var y := _allee(l, def)
		var a: Array = allees.get(y, [INF, -INF])
		allees[y] = [minf(a[0], float(l["x"]) - demi), maxf(a[1], float(l["x"]) + demi)]
	_ys = allees.keys()
	_ys.sort()
	place = _cite.place_de(q)
	_courbe = q.get("courbe", [])
	_percer(q, def)
	_relier()
	_poser()


static func _allee(l: Dictionary, def: Dictionary) -> float:
	return float(l["a"]) if l.has("a") else roundf(float(l["y"]) + float(def["allee_u"]) * 0.5)


## Les passages à travers chaque rangée : entre deux maisons écartées d'une ruelle, sinon au bout.
func _percer(q: Dictionary, def: Dictionary) -> void:
	# un quartier tracé avant que les maisons se resserrent garde ses ruelles
	var large := float(q.get("pas", def.get("pas_avant_u", def["pas_u"])[0]))
	var ruelle := float(_cite.conf()["rues"]["ruelle_u"])
	var rangees := {}
	for l in _cite.lots():
		if int(l["q"]) == int(q["k"]):
			var y := _allee(l, def)
			if not rangees.has(y):
				rangees[y] = []
			rangees[y].append(l)
	ruelles = {}
	for i in range(1, _ys.size()):
		var y: float = _ys[i]
		var r: Array = rangees[y]
		r.sort_custom(func(a, b): return float(a["x"]) < float(b["x"]))
		var xs := []
		for n in r.size() - 1:
			var libre := float(r[n + 1]["x"]) - float(r[n]["x"]) - large
			if int(r[n].get("c", 0)) == 0 and libre > ruelle * 0.5:
				xs.append(roundf(float(r[n]["x"]) + large * 0.5 + minf(libre, ruelle) * 0.5))
		if xs.is_empty():
			xs.append(roundf(float(r[0]["x"]) - large * 0.5 - 4.0))
		ruelles[y] = xs
		for x in xs:
			for k in [_ys[i - 1], y]:
				allees[k] = [minf(allees[k][0], x), maxf(allees[k][1], x)]


## Le point de l'allée y au droit de x.
func _sur(x: float, y: float) -> Vector2:
	return Vector2(x, roundf(y + _cite.onde(_courbe, x)))


## L'allée y, de x à x, au fil de son ondulation (sans le point de départ).
func _longer(xa: float, xb: float, y: float) -> PackedVector2Array:
	var n := 1 if _courbe.is_empty() else maxi(1, ceili(absf(xb - xa) / 24.0))
	var res := PackedVector2Array()
	for i in range(1, n + 1):
		res.append(_sur(lerpf(xa, xb, float(i) / n), y))
	return res


func _relier() -> void:
	var feu: Vector2 = _cite.centre()
	var depart := Vector2.INF
	for y in allees:
		for x in allees[y]:
			if _sur(x, y).distance_to(feu) < depart.distance_to(feu):
				depart = _sur(x, y)
	chemin = PackedVector2Array([depart, depart.lerp(feu, 0.5) + (feu - depart).orthogonal() * 0.08, feu + (depart - feu).normalized() * 26.0])


func _poser() -> void:
	var c: Dictionary = _cite.conf()["rues"]
	var pave: bool = Technologies.etat(c["pavees_savoir"]) == Technologies.MAITRISEE
	var d: Dictionary = c["pavees" if pave else "pistes"]
	if pave != _pave:
		_pave = pave
		_connus.clear()
	var par_dessin := {}              # dessin -> places : dessiner les mêmes à la suite coûte bien moins
	var points := []
	var pas := float(c["pas_u"])
	for y in _ys:
		var x_ici := snappedf(allees[y][0], pas)
		var a := _sur(x_ici, y)
		for b in _longer(x_ici, snappedf(allees[y][1], pas), y):
			_semer(points, a, b, pas)
			a = b
	for i in range(1, _ys.size()):
		for x in ruelles[_ys[i]]:
			_semer(points, _sur(x, _ys[i - 1]), _sur(x, _ys[i]), pas)
	var y_place := place.position.y
	while pave and place.has_area() and y_place <= place.end.y:
		_semer(points, Vector2(place.position.x, y_place), Vector2(place.end.x, y_place), pas)
		y_place += pas
	for i in chemin.size() - 1:
		_semer(points, chemin[i], chemin[i + 1], pas)
	for p in points:
		if _connus.has(p):
			var deja: Array = _connus[p]
			if not deja.is_empty():
				if not par_dessin.has(deja[0]):
					par_dessin[deja[0]] = []
				par_dessin[deja[0]].append(deja[1])
			continue
		_connus[p] = []
		if _cite.carte.eau_a(p) != 0:
			continue
		var h := hash([Etat.graine, "rue", p])
		var famille := "" if pave else "_" + str(_cite.carte.terrain_assise(p, Donnees.carte["assises"]))
		var t := "%s/%s%s_%d.png" % [d["dossier"], d["prefixe"], famille, 1 + h % int(d["variantes"])]
		if not par_dessin.has(t):
			par_dessin[t] = []
		_connus[p] = [t, (p + Vector2(((h >> 4) % 3) - 1, ((h >> 7) % 3) - 1)).round()]
		par_dessin[t].append(_connus[p][1])
	_marques = []
	for t in par_dessin:
		_marques.append([Donnees.texture(t), par_dessin[t]])
	queue_redraw()


func _semer(points: Array, a: Vector2, b: Vector2, pas: float) -> void:
	var n := maxi(1, int(a.distance_to(b) / pas))
	for i in n + 1:
		points.append(a.lerp(b, float(i) / n).round())


func _draw() -> void:
	for m in _marques:
		var demi: Vector2 = m[0].get_size() * 0.5
		for p in m[1]:
			draw_texture(m[0], p - demi)


## Un trajet par les rues, d'une porte du quartier à une autre.
func trajet(a: Vector2, b: Vector2) -> PackedVector2Array:
	var ya := _allee_de(a)
	var yb := _allee_de(b)
	var res := PackedVector2Array([_sur(a.x, ya)])
	var i := _ys.find(ya)
	var fin := _ys.find(yb)
	var ici := a.x
	while i != fin and i >= 0 and fin >= 0:       # rangée après rangée, par la ruelle qui détourne le moins
		var vers := i + (1 if fin > i else -1)
		var x := INF
		for r in ruelles[_ys[maxi(i, vers)]]:
			if absf(r - ici) + absf(r - b.x) < absf(x - ici) + absf(x - b.x):
				x = r
		res.append_array(_longer(ici, x, _ys[i]))
		res.append(_sur(x, _ys[vers]))
		ici = x
		i = vers
	res.append_array(_longer(ici, b.x, yb))
	res.append(b)
	return res


func _allee_de(p: Vector2) -> float:
	var y := p.y
	var ecart := INF
	for k in allees:
		if absf(_sur(p.x, k).y - p.y) < ecart:
			ecart = absf(_sur(p.x, k).y - p.y)
			y = k
	return y
