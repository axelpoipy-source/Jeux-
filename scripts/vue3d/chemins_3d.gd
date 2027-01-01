extends RefCounted
## Les rues, routes et sentiers de la 3D, peints dans le sol lui-même : chaque morceau de terrain reçoit la distance au
## bord du chemin le plus proche (terre battue, pavés), et l'herbe s'y arrête. Les points sont ceux des dessins plats
## (scripts/rues.gd, routes des voisins, sentiers) : rien n'est gardé ici.

const HORS := -1.0                     # mètres : loin de tout chemin
var vue: Node3D
var _sources: Dictionary = {}          # nœud -> [ses marques, ses points par morceau]
var _par: Dictionary = {}              # morceau -> {source: PackedVector3Array (x, y, rayon ; négatif : pavé ; sous -1000 : goudron)}
var _t := 0.0


func vider() -> void:
	_sources.clear()
	_par.clear()


func suivre(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.4
	var l := []                          # [clé, liste à comparer, ses marques, rayon de la terre, rayon des pavés]
	var c: Node = vue.carte
	if c.cite != null:
		for r in c.cite._rues.values():
			l.append([r.get_instance_id(), r._marques, r._marques, 11.0, 15.0])
		for r in c.cite.routes._dessins.values():
			if r._goudron.is_empty():
				l.append([r.get_instance_id(), r._marques, r._marques, 10.0, 11.0])
			else:                              # une route du temps des camions
				l.append([r.get_instance_id(), r._goudron, r._goudron, 0.0, 0.0])
		for q in vue.cite.parvis():
			l.append([q[0], q[1], q[2], 0.0, 0.0])
	for s in [c._sentiers, c.vivant._routes_dessin if c.vivant != null else null]:
		if s != null and is_instance_valid(s):
			l.append([s.get_instance_id(), s.marques, s.marques, 9.0, 11.0])
	var vus := {}
	for e in l:
		vus[e[0]] = true
		if _sources.has(e[0]) and is_same(_sources[e[0]], e[1]):
			continue
		_sources[e[0]] = e[1]
		_poser(e[0], e[2], e[3], e[4])
	for k in _sources.keys():
		if not vus.has(k):
			_sources.erase(k)
			_poser(k, [], 0.0, 0.0)
	# un seul morceau de sol se repeint par image
	for m in vue._terrains:
		var t = vue._terrains[m]
		if t.pret and "chemins" in t and t.chemins != _signe(m):
			t.chemins = _signe(m)
			t.battre(points(m))
			_t = 0.0
			return


func _poser(cle: Variant, marques: Array, terre: float, pave: float) -> void:
	for m in _par:
		_par[m].erase(cle)
	var cote: float = vue.carte.case_u * vue.carte.n
	var ici := {}
	for q in marques:
		var pts: Array = []
		var r := 0.0
		if q is Vector3:                     # un point tout prêt, avec son rayon
			pts = [Vector2(q.x, q.y)]
			r = q.z
		elif q[0] is Vector2:
			pts = [q[0]]
			r = -1000.0 - float(vue.conf["route"]["demi_u"])
		else:
			var dur := _pave(q[0])
			r = -pave if dur else terre
			pts = q[1] if q[1] is Array else [q[1]]
		var g := fmod(absf(r), 1000.0) + 18.0                # le dégradé déborde sur le morceau d'à côté
		for p in pts:
			var a := Vector2i(((p - Vector2(g, g)) / cote).floor())
			var b := Vector2i(((p + Vector2(g, g)) / cote).floor())
			for y in range(a.y, b.y + 1):
				for x in range(a.x, b.x + 1):
					var m := Vector2i(x, y)
					if not ici.has(m):
						ici[m] = PackedVector3Array()
					ici[m].append(Vector3(p.x, p.y, r))
	for m in ici:
		if not _par.has(m):
			_par[m] = {}
		_par[m][cle] = ici[m]


func points(m: Vector2i) -> PackedVector3Array:
	var res := PackedVector3Array()
	for l in _par.get(m, {}).values():
		res.append_array(l)
	return res


func _signe(m: Vector2i) -> int:
	return hash(_par[m]) if _par.has(m) and not _par[m].is_empty() else 0


var _paves: Dictionary = {}


func _pave(t: Texture2D) -> bool:
	if not _paves.has(t):
		var ch = Donnees._textures.find_key(t)
		_paves[t] = ch != null and "pave" in str(ch)
	return _paves[t]
