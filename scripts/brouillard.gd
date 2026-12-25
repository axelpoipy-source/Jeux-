class_name Brouillard
extends RefCounted
## Le brouillard de guerre (Axel, 25/12 : « il faut un brouillard de guerre ») : on ne voit que ce que voient nos hommes,
## notre campement et nos feux ; chez nous, la cité veille. Ce qu'on a déjà vu reste pâle, le reste est noir. Un rempart
## fermé arrête le regard. L'ennemi qu'on ne voit pas ne se montre, ne se vise et ne se compte pas. Rien n'est dessiné
## ici : voir voile_de_guerre.gd. Réglages : data/combat.json « brouillard ».

var origine := Vector2.ZERO
var taille := Vector2i.ZERO
var pas := 24.0
var version := 0                              # change chaque fois que la vue a été refaite
var vus := PackedByteArray()                  # 1 : sous nos yeux
var connus := PackedByteArray()               # 1 : déjà vu
var _toujours := PackedByteArray()            # la cité, pour qui est chez soi
var _derriere := PackedByteArray()            # à l'abri des regards du dehors
var _neufs := PackedByteArray()
var _yeux: Array = []                         # [case, rayon, est-il dedans] encore à regarder
var _t := -9.0


static func conf() -> Dictionary:
	return Donnees.combat["brouillard"]


## chez_nous : [centre, rayon] de la cité qu'on défend, ou []. tout_connu : nos éclaireurs ont vu les lieux.
func _init(sol: SolCombat, garde: String, chez_nous: Array, tout_connu: bool) -> void:
	pas = float(conf()["case_u"])
	var marge := float(conf()["marge_u"])
	origine = (sol.cadre.position - Vector2(marge, marge)).snapped(Vector2(pas, pas))
	taille = Vector2i(((sol.cadre.size + Vector2(marge, marge) * 2.0) / pas).ceil())
	var n := taille.x * taille.y
	for t in [vus, connus, _toujours, _derriere]:
		t.resize(n)
	if garde != "":
		var lu := Marshalls.base64_to_raw(garde).decompress(n, FileAccess.COMPRESSION_DEFLATE)
		if lu.size() == n:
			connus = lu
	if tout_connu or not chez_nous.is_empty():
		connus.fill(1)
	var haut := Vector2(0, float(conf()["mur_u"]))
	for i in n:
		var p := centre(i)
		var ici := sol.cadre.has_point(p) and sol.dedans(p)
		# le pied des murs du sud se voit du dehors, avec les têtes qui dépassent
		_derriere[i] = 1 if ici and sol.cadre.has_point(p + haut) and sol.dedans(p + haut) else 0
		if not chez_nous.is_empty() and (ici or p.distance_to(chez_nous[0]) < float(chez_nous[1])):
			_toujours[i] = 1
	vus = _toujours.duplicate()


func centre(i: int) -> Vector2:
	return origine + (Vector2(i % taille.x, i / taille.x) + Vector2(0.5, 0.5)) * pas


func _case(p: Vector2) -> int:
	var k := Vector2i(((p - origine) / pas).floor())
	return k.y * taille.x + k.x if Rect2i(Vector2i.ZERO, taille).has_point(k) else -1


func voit(p: Vector2) -> bool:
	var i := _case(p)
	return i >= 0 and vus[i] == 1


func connait(p: Vector2) -> bool:
	var i := _case(p)
	return i >= 0 and connus[i] == 1


## Jusqu'où l'on voit : moins loin la nuit et sous la pluie.
static func portee(b: Dictionary) -> float:
	return float(conf()["vue_u"]) * (float(conf()["nuit"]) if Etat.est_nuit() else 1.0) * (float(conf()["pluie"]) if b.get("pluie", false) else 1.0)


## Un tiers du regard à chaque appel, pour que l'image coule ; tout : d'un coup.
func regarder(combat: Combat, tout := false) -> void:
	if tout or _yeux.is_empty():
		_yeux.clear()
		if not tout and absf(float(combat.b["t"]) - _t) < float(conf()["chaque_s"]):
			return
		_t = float(combat.b["t"])
		_ouvrir_les_yeux(combat)
	var part := _yeux.size() if tout else ceili(_yeux.size() / 3.0) if _yeux.size() > 6 else 6
	for j in mini(part, _yeux.size()):
		_balayer(_yeux.pop_back(), combat.sol.perce)
	if not _yeux.is_empty():
		return
	var neuf := false
	for i in _neufs.size():
		if _neufs[i] == 1 and connus[i] == 0:
			connus[i] = 1
			neuf = true
	if neuf:
		combat.b["connu"] = Marshalls.raw_to_base64(connus.compress(FileAccess.COMPRESSION_DEFLATE))
	if _neufs != vus or version == 0:
		vus = _neufs
		version += 1


func _ouvrir_les_yeux(combat: Combat) -> void:
	_neufs = _toujours.duplicate()
	var loin := portee(combat.b)
	var la := {}                                  # ceux qui se tiennent ensemble ne regardent qu'une fois
	for h in combat.b["hommes"]:
		if int(h["c"]) == 0:
			var i := _case(Combat.lieu(h))
			if i >= 0:
				la[i] = combat.sol.dedans(Combat.lieu(h))
	for i in la:
		_yeux.append([i, loin, la[i]])
	var k: Dictionary = combat.b.get("camp", {})
	if not k.is_empty():
		_yeux.append([_case(Vector2(float(k["x"]), float(k["y"]))), loin * float(conf()["camp"]), false])
	for f in combat.b["feux"]:
		var p := Vector2(float(f["x"]), float(f["y"]))
		_yeux.append([_case(p), float(conf()["feu_u"]), combat.sol.dedans(p)])
	_yeux = _yeux.filter(func(y): return int(y[0]) >= 0)


func _balayer(y: Array, perce: bool) -> void:
	var c := Vector2i(int(y[0]) % taille.x, int(y[0]) / taille.x)
	var r := float(y[1]) / pas
	var ici := 1 if y[2] else 0
	for dy in range(-floori(r), floori(r) + 1):
		var ligne := c.y + dy
		if ligne < 0 or ligne >= taille.y:
			continue
		var large := floori(sqrt(r * r - dy * dy))
		for x in range(maxi(0, c.x - large), mini(taille.x - 1, c.x + large) + 1):
			var i := ligne * taille.x + x
			if perce or _derriere[i] == 0 or ici == 1:
				_neufs[i] = 1
