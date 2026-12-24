extends Node2D
## Les rues d'un quartier (data/cite.json « rues ») : une allée devant chaque rangée de maisons, les
## ruelles qui les relient et le chemin jusqu'au feu de la tribu. Un seul dessin par quartier, en petits
## bouts de sol nu, puis de dalles quand la cité connaît les voies pavées.

var allees: Dictionary = {}        # y de l'allée -> [x du début, x de la fin]
var ruelles: Array = []            # x des ruelles, de haut en bas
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
	var devant := float(def["allee_u"]) * 0.5
	var demi := float(def["pas_u"][0]) * 0.5
	allees = {}
	for l in lots:
		var y := roundf(float(l["y"]) + devant)
		var a: Array = allees.get(y, [INF, -INF])
		allees[y] = [minf(a[0], float(l["x"]) - demi), maxf(a[1], float(l["x"]) + demi)]
	# une ruelle tous les « rue_tous » bâtiments ; toujours au moins celle du bord
	ruelles = []
	# un quartier tracé avant que les maisons se resserrent garde ses ruelles
	var large := float(q.get("pas", def.get("pas_avant_u", def["pas_u"])[0]))
	var pas := large * int(def["rue_tous"]) + float(_cite.conf()["rues"]["ruelle_u"])
	var x := float(q["x"]) + pas - float(_cite.conf()["rues"]["ruelle_u"]) * 0.5
	while x < float(q["x"]) + float(q["w"]):
		ruelles.append(x)
		x += pas
	if ruelles.is_empty():
		ruelles.append(float(q["x"]) - 4.0)
	for y in allees:
		allees[y] = [minf(allees[y][0], ruelles[0]), maxf(allees[y][1], ruelles[0])]
	_relier()
	_poser()


func _relier() -> void:
	var feu: Vector2 = _cite.centre()
	var depart := Vector2.INF
	for y in allees:
		for x in allees[y]:
			if Vector2(x, y).distance_to(feu) < depart.distance_to(feu):
				depart = Vector2(x, y)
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
	var ys := allees.keys()
	ys.sort()
	for y in ys:
		_semer(points, Vector2(snappedf(allees[y][0], pas), y), Vector2(snappedf(allees[y][1], pas), y), pas)
	for x in ruelles:
		if ys.size() > 1:
			_semer(points, Vector2(x, ys[0]), Vector2(x, ys[-1]), pas)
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
	var res := PackedVector2Array([Vector2(a.x, ya)])
	if ya != yb:
		var x: float = ruelles[0]
		for r in ruelles:
			if absf(r - a.x) + absf(r - b.x) < absf(x - a.x) + absf(x - b.x):
				x = r
		res.append(Vector2(x, ya))
		res.append(Vector2(x, yb))
	res.append(Vector2(b.x, yb))
	res.append(b)
	return res


func _allee_de(p: Vector2) -> float:
	var y := p.y
	var ecart := INF
	for k in allees:
		if absf(k - p.y) < ecart:
			ecart = absf(k - p.y)
			y = k
	return y
