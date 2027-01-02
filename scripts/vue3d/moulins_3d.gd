extends Node3D
## La berge s'adapte au moulin à eau (Axel, 1er janvier 2027) : sous la maison, le sol se met de niveau, un demi-mètre
## au-dessus de l'eau ; sous la roue, le lit se creuse pour qu'elle trempe sans toucher le fond. Comme les fosses de mine,
## le morceau de terrain se refait quand un moulin paraît ou s'en va. Où il se pose : scripts/roue_a_eau.gd.

const M := 16.0
const Formes := preload("res://scripts/vue3d/formes_3d.gd")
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
	var v: Vallees = vue.carte.gen.vallees
	var eau := v.eau(w) if v != null else NAN
	if is_nan(eau):
		return vue.relief(vue.altitude(w.x, w.y)) - float(vue.conf["relief"]["berge_m"])
	return eau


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


# ------------------------------------------------------------------ sur une pente, chaque bâtiment a sa terrasse
var _plans: Dictionary = {}           # clé -> [place, tour, cadre des murs (m), niveau (m), talus (m)], ou [] si le sol y est déjà plat


## Ce qui est bâti : [clé, modèle, place, tour].
func _batis() -> Array:
	var l := []
	if vue.carte.gen.monts == null:
		return l
	var ici: Vector2 = vue.ici()
	var tous: Array = vue.carte.places.duplicate()
	if vue.carte.vivant != null:
		tous.append_array(vue.carte.vivant.noeuds)
	for o in tous:
		if not is_instance_valid(o) or not "def" in o or not "tour" in o or o.position.distance_squared_to(ici) > 1200.0 * 1200.0:
			continue
		var def: Dictionary = o.def
		if not o.chantier.is_empty():
			var r: Dictionary = vue.partie.camp.recette(str(o.chantier.get("recette", "")))
			def = Donnees.objets.get(str(r.get("place_objet", "")), {})
		if def.has("camp") and not def.has("roue_a_eau"):
			l.append(["%s%s%.2f" % [def["id"], o.position, o.tour], vue.modele_de(def, o.position), o.position, o.tour])
	var cite: Node = vue.carte.cite
	if cite != null:
		for e in cite.lots():
			if e["t"] == "champs" or not (cite.bati(e) or cite.en_chantier(e)):
				continue
			var p := Vector2(float(e["x"]), float(e["y"]))
			if p.distance_squared_to(ici) > 1200.0 * 1200.0:
				continue
			var nom: String = vue.cite.modele(e, str(e["r"]))
			l.append(["%s%s%.2f" % [nom, p, cite.tour(e)], nom, cite.tourne(e, p), cite.tour(e)])
	return l


## La terrasse de ce bâtiment ; vide là où le sol est assez plat pour le porter tel quel.
func _plan(b: Array) -> Array:
	if _plans.has(b[0]):
		return _plans[b[0]]
	var res := []
	var z := Rect2()
	for f in Formes.de(b[1]).get("f", []):
		for k in range(0, f.size(), 2):
			var v := Vector2(f[k], f[k + 1])
			z = z.expand(v) if z.size != Vector2.ZERO or z.position != Vector2.ZERO else Rect2(v, Vector2(0.01, 0.01))
	if z.size.x > 1.2 and z.size.y > 1.2:
		z = z.grow(0.35)
		z.size.y += 0.6                     # le seuil
		var mi: float = vue.sol_nu(b[2])
		var bas := mi
		var haut := mi
		for c in [z.position, z.end, Vector2(z.position.x, z.end.y), Vector2(z.end.x, z.position.y)]:
			var h: float = vue.sol_nu(b[2] + c.rotated(b[3]) * M)
			bas = minf(bas, h)
			haut = maxf(haut, h)
		if haut - bas > 0.22:
			res = [b[2], b[3], z, (bas + haut) * 0.5, clampf((haut - bas) * 1.1, 0.8, 4.0)]
	_plans[b[0]] = res
	return res


func terrasses(m: Vector2i) -> Array:
	var cadre := Rect2(Vector2(m) * vue.carte.n * M, Vector2.ONE * vue.carte.n * M).grow(260.0)
	var res := []
	for b in _batis():
		if cadre.has_point(b[2]):
			var t := _plan(b)
			_poses[b[0]] = b[2]
			if not t.is_empty():
				res.append(t)
	return res


## Le sol h (m) en p, une fois les terrasses faites. Sous un mur, son niveau seul compte ; entre deux, le talus.
func terrasser(l: Array, p: Vector2, h: float) -> float:
	var somme := 0.0
	var poids := 0.0
	var fort := 0.0
	for t in l:
		var q: Vector2 = (p - t[0]).rotated(-t[1]) / M
		var z: Rect2 = t[2]
		var hors := Vector2(maxf(maxf(z.position.x - q.x, q.x - z.end.x), 0.0), maxf(maxf(z.position.y - q.y, q.y - z.end.y), 0.0)).length()
		if hors >= t[4]:
			continue
		var w := 1.0 - smoothstep(0.0, float(t[4]), hors)
		fort = maxf(fort, w)
		w = w / (1.002 - w)
		somme += w * float(t[3])
		poids += w
	return lerpf(h, somme / poids, fort) if poids > 0.0 else h


var _poses: Dictionary = {}           # clé -> place : les terrasses déjà faites
var _prochaines := 0.0


func _suivre_les_terrasses() -> void:
	var la := {}
	for b in _batis():
		la[b[0]] = b
	for k in la:
		if not _poses.has(k):
			_poses[k] = la[k][2]
			if not _plan(la[k]).is_empty():
				_refaire(la[k][2], 260.0)
	for k in _poses.keys():
		if not la.has(k) and _poses[k].distance_squared_to(vue.ici()) < 1000.0 * 1000.0:
			if not _plans.get(k, []).is_empty():
				_refaire(_poses[k], 260.0)
			_poses.erase(k)
			_plans.erase(k)


func _process(delta: float) -> void:
	_dans -= delta
	if not vue.active or _dans > 0.0 or vue.sous_terre or vue.dedans >= 0:
		return
	_dans = 0.4
	_prochaines -= 1.0
	if _prochaines <= 0.0 and vue.carte.gen.monts != null:
		_prochaines = 3.0
		_suivre_les_terrasses()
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


func _refaire(p: Vector2, r := 110.0) -> void:
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			vue.a_refaire[vue.carte.morceau_de(p + Vector2(x, y) * r)] = true
