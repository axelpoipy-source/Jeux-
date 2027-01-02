extends Node2D
## Les rues d'un quartier (data/cite.json « rues ») : celle que le joueur a dessinée (un quartier d'avant
## le 24/12 garde ses allées en rangées et leurs ruelles) et le chemin jusqu'au feu de la tribu.
## Un seul dessin par quartier, en petits bouts de sol nu, puis de dalles quand la cité connaît les voies
## pavées. Sert aussi aux routes que le joueur tire (scripts/routes_cite.gd).

var allees: Dictionary = {}        # y de l'allée -> [x du début, x de la fin]
var ruelles: Array = []            # x des ruelles, de haut en bas
var chemin := PackedVector2Array() # du quartier jusqu'au feu
var trait_ := PackedVector2Array()  # la rue que le joueur a dessinée ; vide : quartier d'avant, en rangées
var place := Rect2()               # la place du quartier, s'il en a une
var _bornes := Vector2i.ZERO       # la part de cette rue où l'on s'est déjà installé
var _cite: Node2D = null
var _marques: Array = []
var _connus: Dictionary = {}       # point -> [dessin, place], déjà cherché (rien dans l'eau)
var _pave := false
var _goudron: Array = []           # [place, cap, rang] : une route du temps des camions

const Voies := preload("res://scripts/voies_ferrees.gd")


func configurer(cite: Node2D) -> void:
	_cite = cite
	z_as_relative = false
	z_index = int(Donnees.carte.get("assises", {}).get("z", -7))
	if cite.carte.cycle:
		material = cite.carte.cycle.materiau_saison


## lots : ceux du quartier q qui sont bâtis ou en chantier.
func tracer(q: Dictionary, lots: Array) -> void:
	place = _cite.place_de(q)
	trait_ = _cite.trait_de(q)
	if not trait_.is_empty():
		_bornes = Vector2i(trait_.size(), 0)
		for l in lots:
			var i := _pres_de(Vector2(float(l["s"][0]), float(l["s"][1])))
			_bornes = Vector2i(mini(_bornes.x, maxi(0, i - 4)), maxi(_bornes.y, mini(trait_.size() - 1, i + 4)))
		if place.has_area() and lots.size() > 3:       # autour d'une place, la boucle se ferme
			_bornes = Vector2i(0, trait_.size() - 1)
		_rejoindre(int(q["k"]))
		_poser()
		return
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


## Le point de la rue dessinée le plus proche de p.
func _pres_de(p: Vector2) -> int:
	var mieux := 0
	for i in trait_.size():
		if trait_[i].distance_squared_to(p) < trait_[mieux].distance_squared_to(p):
			mieux = i
	return mieux


## Le chemin d'une rue dessinée jusqu'au feu, ou jusqu'à une rue plus ancienne si elle est plus proche.
func _rejoindre(k: int) -> void:
	var feu: Vector2 = _cite.centre()
	var buts := PackedVector2Array([feu])
	for autre in _cite._rues:
		if autre < k:
			buts.append_array(_cite._rues[autre].trait_)
	var court := INF
	for i in range(_bornes.x, _bornes.y + 1):
		for b in buts:
			var d := trait_[i].distance_squared_to(b)
			if d < court:
				court = d
				chemin = PackedVector2Array([trait_[i], b])
	var a := chemin[0]
	var b := chemin[1]
	if b == feu:
		b += (a - feu).normalized() * 26.0
	chemin = PackedVector2Array([a, a.lerp(b, 0.5) + (b - a).orthogonal() * 0.08, b]) if a.distance_to(b) > 12.0 else PackedVector2Array([a])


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
	var points := []
	var pas := float(c["pas_u"])
	for i in range(_bornes.x, _bornes.y) if not trait_.is_empty() else []:
		_semer(points, trait_[i], trait_[i + 1], pas)
	var y_place := place.position.y
	while pave and place.has_area() and y_place <= place.end.y:
		_semer(points, Vector2(place.position.x, y_place), Vector2(place.end.x, y_place), pas)
		y_place += pas
	var ys := allees.keys()
	ys.sort()
	for y in ys:
		_semer(points, Vector2(snappedf(allees[y][0], pas), y), Vector2(snappedf(allees[y][1], pas), y), pas)
	for x in ruelles:
		if ys.size() > 1:
			_semer(points, Vector2(x, ys[0]), Vector2(x, ys[-1]), pas)
	for i in chemin.size() - 1:
		_semer(points, chemin[i], chemin[i + 1], pas)
	_marques = _dalles(points, pave)
	queue_redraw()


## Un dessin par point : [[dessin, ses places]…].
func _dalles(points: Array, pave: bool) -> Array:
	if pave != _pave:
		_pave = pave
		_connus.clear()
	var c: Dictionary = _cite.conf()["rues"]
	var d: Dictionary = c["pavees" if pave else "pistes"]
	var par_dessin := {}              # dessin -> places : dessiner les mêmes à la suite coûte bien moins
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
	var res := []
	for t in par_dessin:
		res.append([Donnees.texture_du_monde(t), par_dessin[t]])
	return res


## Une route tirée par le joueur : deux files de dalles jusqu'au point « fait », le terrassement ensuite.
## « battue » : un chemin de terre, plein d'un bord à l'autre.
func paver(pts: PackedVector2Array, fait: int, ecart: float, battue := false) -> void:
	trait_ = pts
	_bornes = Vector2i(0, pts.size() - 1)
	var pas := float(_cite.conf()["rues"]["pas_u"])
	var terre := []
	var dalles := []
	for i in pts.size() - 1:
		var n := (pts[mini(i + 2, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal() * ecart
		for cote in [-1.0, 0.0, 1.0] if battue else [-1.0, 1.0]:
			_semer(dalles if i < fait else terre, pts[i] + n * cote, pts[i + 1] + n * cote, pas)
	_marques = _dalles(terre, false) + _dalles(dalles, true)
	queue_redraw()


## La même, goudronnée, au temps des camions : le bas-côté, le goudron, puis le trait du milieu. Une planche peinte
## sous chaque cap (outils/assets_train.py, « route_goudronnee »), posée bout à bout comme les rails.
func goudronner(pts: PackedVector2Array) -> void:
	trait_ = pts
	_bornes = Vector2i(0, pts.size() - 1)
	_marques = []
	_goudron = []
	var c: Dictionary = Donnees.trains["route"]
	var cumul := Voies.au_sol(pts)
	var pas := float(c["pas_u"])
	var n := int(c["caps"])
	for k in ceili(cumul[-1] / pas):
		var s := minf(cumul[-1], (k + 0.5) * pas)
		var p: Vector2 = Voies.place(pts, cumul, s)
		if _cite.carte.eau_a(p) == 0:            # sur un pont, on roule sur ses planches
			_goudron.append([p, wrapi(roundi(fposmod(Voies.cap(pts, cumul, s, 8.0), PI) / PI * n), 0, n), k])
	queue_redraw()


func _dessiner_le_goudron() -> void:
	var c: Dictionary = Donnees.trains["route"]
	var t := Donnees.texture_du_monde(str(c["planche"]))
	var e := float(Donnees.ECHELLE_ART)
	var cote := Vector2.ONE * float(c["case"]) / e
	var v := int(c["variantes"])
	for couche in 3:
		for q in _goudron:
			if couche == 2 and q[2] % 4 > 1:          # un trait, un vide
				continue
			var ligne: int = 0 if couche == 0 else v + 1 if couche == 2 else 1 + absi(hash([trait_[0], q[2]])) % v
			var case := Vector2(int(q[1]) % int(c["colonnes"]), int(q[1]) / int(c["colonnes"]) * (v + 2) + ligne)
			draw_texture_rect_region(t, Rect2(((q[0] - cote / 2.0) * e).round() / e, cote), Rect2(case * cote, cote))


## Tous les points où l'on peut rejoindre ces rues.
func tous_les_points() -> PackedVector2Array:
	if not trait_.is_empty():
		return trait_.slice(_bornes.x, _bornes.y + 1)
	var res := []
	for y in allees:
		_semer(res, Vector2(allees[y][0], y), Vector2(allees[y][1], y), 12.0)
	return PackedVector2Array(res)


func _semer(points: Array, a: Vector2, b: Vector2, pas: float) -> void:
	var n := maxi(1, int(a.distance_to(b) / pas))
	for i in n + 1:
		points.append(a.lerp(b, float(i) / n).round())


func _draw() -> void:
	if not _goudron.is_empty():
		_dessiner_le_goudron()
	for m in _marques:
		var demi: Vector2 = m[0].get_size() * 0.5
		for p in m[1]:
			draw_texture(m[0], p - demi)


## Un trajet par les rues, d'une porte du quartier à une autre.
func trajet(a: Vector2, b: Vector2) -> PackedVector2Array:
	if not trait_.is_empty():
		var i := _pres_de(a)
		var fin := _pres_de(b)
		var par_la := PackedVector2Array([trait_[i]])
		while i != fin:
			i += 1 if fin > i else -1
			par_la.append(trait_[i])
		par_la.append(b)
		return par_la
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
