extends Node3D
## La berge s'adapte au moulin à eau (Axel, 1er janvier 2027) : sous la maison, le sol se met de niveau, un demi-mètre
## au-dessus de l'eau ; sous la roue, le lit se creuse pour qu'elle trempe sans toucher le fond. Comme les fosses de mine,
## le morceau de terrain se refait quand un moulin paraît ou s'en va. Où il se pose : scripts/roue_a_eau.gd.

const M := 16.0
var vue: Node3D
var _vus: Dictionary = {}             # moulin (instance) -> [place, clé]
var _dans := 0.0
var _faits: Dictionary = {}           # clé -> vrai : le sol de ce moulin est déjà modelé


static func cle(o: Node) -> String:
	return "%d_%d_%.2f" % [int(o.position.x), int(o.position.y), o.tour]


## Ce moulin est-il au bord d'une rivière ? Un moulin d'avant, posé à plat loin du courant, ne touche pas au terrain.
func _tient(o: Node) -> bool:
	return is_instance_valid(o) and "tour" in o and not RoueAEau.de(o.def).is_empty() and vue.carte.gen.reseau != null \
		and vue.carte.eau_a(RoueAEau.moyeu(RoueAEau.de(o.def), o.position, o.tour)) != 0


func _tous() -> Array:
	var l: Array = vue.carte.places.filter(_tient)
	if vue.carte.vivant != null:
		l.append_array(vue.carte.vivant.noeuds.filter(_tient))
	return l


## Le niveau de l'eau sous sa roue (m), tel que le terrain le fait.
func niveau(c: Dictionary, p: Vector2, tour: float) -> float:
	var w := RoueAEau.moyeu(c, p, tour)
	return vue.relief(vue.altitude(w.x, w.y)) - float(vue.conf["relief"]["berge_m"])


## Les moulins qui touchent ce morceau : [place, tour, réglage, niveau de l'eau].
func assises(m: Vector2i) -> Array:
	var cadre := Rect2(Vector2(m) * vue.carte.n * M, Vector2.ONE * vue.carte.n * M).grow(150.0)
	var res := []
	for o in _tous():
		if cadre.has_point(o.position):
			var c := RoueAEau.de(o.def)
			res.append([o.position, o.tour, c, niveau(c, o.position, o.tour)])
			_faits[cle(o)] = true
	return res


## Le sol h (m) en p, une fois la berge faite.
func sol(l: Array, p: Vector2, h: float) -> float:
	for a in l:
		var q: Vector2 = (p - a[0]).rotated(-a[1]) / M
		if q.length_squared() > 90.0:
			continue
		var c: Dictionary = a[2]
		var r: Array = c["maison_m"]
		# la maison et son devant, jusqu'au quai
		var bord: float = float(r[0]) + float(r[2])
		var hors := Vector2(maxf(float(r[0]) - 0.3 - q.x, 0.0), maxf(maxf(float(r[1]) - 0.3 - q.y, q.y - 1.3), 0.0)).length()
		var w := (1.0 - smoothstep(0.2, 3.4, hors)) * (1.0 - smoothstep(bord + 0.1, bord + 0.75, q.x))
		h = lerpf(h, float(a[3]) + float(c["sol_m"]), w)
		# le coursier : assez d'eau sous la roue, en entrant et en sortant
		var x := smoothstep(bord + 0.1, bord + 0.65, q.x) * (1.0 - smoothstep(float(c["coursier_m"]) + 0.2, float(c["coursier_m"]) + 1.6, q.x))
		var z := 1.0 - smoothstep(float(c["rayon_m"]) + 0.5, float(c["rayon_m"]) + 2.2, absf(q.y - float(c["axe_m"][1])))
		h = minf(h, lerpf(h, float(a[3]) - float(c["lit_m"]), x * z))
	return h


func _process(delta: float) -> void:
	_dans -= delta
	if not vue.active or _dans > 0.0 or vue.sous_terre or vue.dedans >= 0:
		return
	_dans = 0.4
	var la := {}
	for o in _tous():
		if o.position.distance_squared_to(vue.ici()) < 1200.0 * 1200.0:
			la[o.get_instance_id()] = [o.position, cle(o)]
	for k in _vus.keys():
		if not la.has(k) or la[k][1] != _vus[k][1]:
			_faits.erase(_vus[k][1])
			_refaire(_vus[k][0])
			_vus.erase(k)
	for k in la:
		if not _vus.has(k):
			_vus[k] = la[k]
			if not _faits.has(la[k][1]):
				_refaire(la[k][0])


func _refaire(p: Vector2) -> void:
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			vue.a_refaire[vue.carte.morceau_de(p + Vector2(x, y) * 110.0)] = true
