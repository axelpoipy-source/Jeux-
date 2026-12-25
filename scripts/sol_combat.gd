class_name SolCombat
extends RefCounted
## Le terrain d'une bataille (scripts/combat.gd) : où l'on passe, où l'on ne passe pas, et par quel chemin. Une
## grille autour du front, relevée peu à peu sur la vraie carte et sans cesse revue : un arbre abattu, une
## palissade enfoncée ou une maison brûlée ouvrent le passage. Une grille par camp : nos portes ne s'ouvrent
## qu'aux nôtres.

var carte: Node
var cadre := Rect2()
var pas := 12.0
var taille := Vector2i.ZERO
var _g: Array[AStarGrid2D] = []
var _i := 0                                   # la prochaine case à relever
var chez := 0                                 # le camp qui est chez lui : les portes ne s'ouvrent qu'à lui
var ferme := true                             # ses portes sont closes à l'autre
var _dedans: Dictionary = {}                  # chez l'ennemi : les cases que ses murs entourent
var releve := false                           # tout a été vu au moins une fois


func _init(c: Node, milieu: Vector2, demi: float) -> void:
	carte = c
	pas = float(Donnees.combat["cases_u"])
	cadre = Rect2((milieu - Vector2(demi, demi) * Vector2(1.0, 0.85)).snapped(Vector2(pas, pas)), Vector2(demi * 2.0, demi * 1.7).snapped(Vector2(pas, pas)))
	taille = Vector2i(cadre.size / pas)
	for camp in 2:
		var g := AStarGrid2D.new()
		g.region = Rect2i(Vector2i.ZERO, taille)
		g.cell_size = Vector2(pas, pas)
		g.offset = cadre.position + Vector2(pas, pas) / 2.0
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.update()
		_g.append(g)


func case_de(p: Vector2) -> Vector2i:
	return Vector2i(((p - cadre.position) / pas).floor()).clamp(Vector2i.ZERO, taille - Vector2i.ONE)


func centre(k: Vector2i) -> Vector2:
	return cadre.position + (Vector2(k) + Vector2(0.5, 0.5)) * pas


## Relève n cases de plus sur la carte.
func relever(n: int) -> void:
	var tout := taille.x * taille.y
	for j in n:
		var k := Vector2i(_i % taille.x, _i / taille.x)
		var p := centre(k)
		var plein: bool = not carte.libre(p, 4.0)
		_g[chez].set_point_solid(k, plein)
		_g[1 - chez].set_point_solid(k, plein or ferme and carte.enceinte.bloque(p, 4.0, null, true))
		var mouille := 5.0 if carte.eau_a(p) != 0 and not carte.sur_pont(p) else 1.0      # on passe à gué s'il le faut, pas par plaisir
		_g[0].set_point_weight_scale(k, mouille)
		_g[1].set_point_weight_scale(k, mouille)
		_i += 1
		if _i >= tout:
			_i = 0
			releve = true


func finir() -> void:
	if not releve:
		relever(taille.x * taille.y - _i)


func passe(p: Vector2, camp: int) -> bool:
	return cadre.has_point(p) and not _g[camp].is_point_solid(case_de(p))


## Va-t-on tout droit de a à b ? sec : sans se mouiller en chemin.
func droit(a: Vector2, b: Vector2, camp: int, sec := false) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / (pas * 0.7)))
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		if not passe(p, camp) or sec and _g[camp].get_point_weight_scale(case_de(p)) > 1.0:
			return false
	return true


## La case libre la plus proche de p.
func pres(p: Vector2, camp: int) -> Vector2:
	if passe(p, camp):
		return p
	var c := case_de(p)
	for r in range(1, 26):
		var mieux := Vector2.INF
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var k := c + Vector2i(x, y)
				if Rect2i(Vector2i.ZERO, taille).has_point(k) and not _g[camp].is_point_solid(k) and centre(k).distance_to(p) < mieux.distance_to(p):
					mieux = centre(k)
		if mieux != Vector2.INF:
			return mieux
	return p


## Près de p, de quoi dresser un campement les pieds au sec (r : la moitié de ce qu'il occupe). Vector2.INF : nulle part.
func au_sec(p: Vector2, r: Vector2) -> Vector2:
	for k in 90:
		var q := p + Vector2.from_angle(k * 2.4) * 11.0 * sqrt(float(k))      # en spirale, du plus près au plus loin
		var sec := passe(q, 0)
		for y in 3:
			for x in 5:
				sec = sec and carte.eau_a(q + r * Vector2(x / 2.0 - 1.0, y - 1.0)) == 0
		if sec:
			return q
	return Vector2.INF


## Le chemin de a à b, adouci. S'il n'y en a pas, il mène au plus près.
func chemin(a: Vector2, b: Vector2, camp: int) -> PackedVector2Array:
	var brut := _g[camp].get_point_path(case_de(pres(a, camp)), case_de(pres(b, camp)), true)
	if brut.is_empty():
		return PackedVector2Array()
	var res := PackedVector2Array()
	var ici := a
	var i := 0
	while i < brut.size():
		var j := mini(i + 14, brut.size() - 1)
		while j > i and not droit(ici, brut[j], camp, true):
			j -= 1
		ici = brut[j]
		res.append(ici)
		i = j + 1
	if brut[-1].distance_to(b) < pas * 1.5 and passe(b, camp):
		res[-1] = b
	return res


## Le point le plus près de b où l'on arrive depuis a sans rien enfoncer.
func bout(a: Vector2, b: Vector2, camp: int) -> Vector2:
	var k := _g[camp].get_id_path(case_de(pres(a, camp)), case_de(pres(b, camp)), true)
	return a if k.is_empty() else centre(k[-1])


## Le mur le plus proche de p : {"k", "e"} (scripts/enceinte.gd), ou rien.
func mur_pres_de(p: Vector2, r: float) -> Dictionary:
	var mieux := {}
	var loin := r
	for k in carte.enceinte.murs:
		var d: float = carte.enceinte.centre_de(k).distance_to(p)
		if d < loin:
			loin = d
			mieux = {"k": k, "e": carte.enceinte.murs[k]}
	return mieux


## Une section cède : on passe.
func percer(m: Dictionary) -> void:
	var la: Vector2 = carte.enceinte.centre_de(m["k"])
	carte.retirer_objet(m["e"]["o"])
	carte.enceinte.a_jour()
	revoir(la, 40.0)


## Ce que les murs entourent autour de c, tels qu'ils sont maintenant : une brèche n'y change rien ensuite.
func entourer(c: Vector2) -> void:
	_dedans.clear()
	var file := [case_de(c)]
	_dedans[file[0]] = true
	while not file.is_empty():
		var k: Vector2i = file.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = k + d
			if _dedans.has(q) or carte.enceinte.bloque(centre(q), 4.0, null, true):
				continue
			if not Rect2i(Vector2i.ZERO, taille).has_point(q):
				_dedans.clear()                       # le mur est ouvert : il n'entoure rien
				return
			_dedans[q] = true
			file.append(q)


func dedans(p: Vector2) -> bool:
	return _dedans.has(case_de(p))


## Quelque chose vient de changer là : on revoit ces cases tout de suite.
func revoir(p: Vector2, r: float) -> void:
	var a := case_de(p - Vector2(r, r))
	var z := case_de(p + Vector2(r, r))
	for y in range(a.y, z.y + 1):
		for x in range(a.x, z.x + 1):
			var garde := _i
			_i = y * taille.x + x
			var vu := releve
			relever(1)
			_i = garde
			releve = vu
