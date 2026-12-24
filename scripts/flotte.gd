extends Node2D
## Ce qu'on voit du port et de la mer (scripts/marine.gd) : le ponton, les navires à quai, en chantier, à la pêche,
## en route vers un voisin ou venus de chez lui, et la bataille devant le port. Rien n'est gardé ici : tout se
## déduit de l'état, chez l'hôte comme chez l'invité.

const Navire := preload("res://scripts/navire.gd")
const LOIN := 1100.0                 # au-delà de ce qu'on regarde, rien n'est dessiné

var marine: Node = null
var _ponton: Pont = null
var _vus: Dictionary = {}            # clé -> Navire
var _attente := 0.0


func configurer(m: Node) -> void:
	marine = m


func regard() -> Vector2:
	var carte: Node = marine.cite.carte
	return carte.regard if marine.partie.vue_haute else marine.partie.humain.position


func _process(delta: float) -> void:
	if marine.cite.carte == null or not marine.cite.existe() or marine.partie.humain == null:
		return
	_attente -= delta
	if _attente <= 0.0:
		_attente = 0.3
		_dresser_le_ponton()
		_trier()
	for cle in _vus:
		var v := ou(cle)
		if not v.is_empty():
			_vus[cle].montrer(v, delta)


func _dresser_le_ponton() -> void:
	var q: Dictionary = marine.quai()
	if q.is_empty():
		if _ponton != null:
			_ponton.queue_free()
			_ponton = null
			marine.cite.carte.quais = []
		return
	if _ponton == null:
		_ponton = Pont.new()
		add_child(_ponton)
	_ponton.tendre(q["a"], q["b"], Vector2.ZERO)


## Les navires qu'il faut montrer autour de ce qu'on regarde : {clé: type}.
func _voulus() -> Dictionary:
	var res := {}
	for n in marine.navires():
		res["n:%d" % int(n["k"])] = str(n["t"])
	return res


func _trier() -> void:
	var voulus := _voulus()
	var ici := regard()
	for cle in voulus.keys():
		var v := ou(cle)
		if v.is_empty() or v["p"].distance_to(ici) > LOIN:
			voulus.erase(cle)
	for cle in _vus.keys():
		if not voulus.has(cle) or _vus[cle].type != voulus[cle]:
			_vus[cle].queue_free()
			_vus.erase(cle)
	for cle in voulus:
		if not _vus.has(cle):
			var b := Navire.new()
			marine.cite.carte.objets.add_child(b)
			b.configurer(voulus[cle], hash([Etat.graine, cle]))
			b.montrer(ou(cle), 0.0, true)
			_vus[cle] = b


## Où est ce navire à cet instant, et comment il se tient ; {} s'il n'est nulle part.
func ou(cle: String) -> Dictionary:
	var n: Dictionary = marine.navire(int(cle.trim_prefix("n:")))
	if n.is_empty():
		return {}
	var v: Dictionary
	var x: Dictionary = marine.en_voyage(n)
	if not x.is_empty():
		v = sur_la_ligne(x, x["navires"].map(func(k): return int(k)).find(int(n["k"])))
	elif Marine.type(n["t"])["genre"] == "peche":
		v = marine.sortie(n)
	else:
		var m: Array = marine.mouillage(n)
		if m.is_empty():
			return {}
		v = {"p": m[0], "cap": m[1], "quai": true}
	if v.is_empty():
		return {}
	v["fait"] = n["fait"]
	v["canons"] = n.get("canons", false)
	return _sous_un_pont(v)


## Le navire de rang i d'un envoi par la mer, quelque part entre le port et le voisin.
func sur_la_ligne(x: Dictionary, i: int) -> Dictionary:
	var pts: PackedVector2Array = marine.ligne(x["v"])
	if pts.size() < 2:
		return {}
	var d := float(x["d"])
	var t: float = float(x["t"]) + minf(1.0, marine.cite._attente)
	var long := Marine.longueur(pts)
	var ecart := i * 190.0                              # en file, chacun derrière l'autre
	if t < d:
		return Marine._en_route(pts, long * t / d - ecart, 1.0)
	return Marine._en_route(pts, long * (2.0 - t / d) + ecart, -1.0)


func _sous_un_pont(v: Dictionary) -> Dictionary:
	if v.get("quai", false):
		return v
	for p in marine.cite.carte.ponts:
		var d: float = Geometry2D.get_closest_point_to_segment(v["p"], p[0], p[1]).distance_to(v["p"])
		if d < 130.0:
			v["pont"] = true
	return v
