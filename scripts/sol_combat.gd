class_name SolCombat
extends RefCounted
## Le terrain d'une bataille (scripts/combat.gd) : où l'on passe, où l'on ne passe pas, et par quel chemin. Une
## grille autour du front, relevée peu à peu sur la vraie carte et sans cesse revue : un arbre abattu, une
## palissade enfoncée ou une maison brûlée ouvrent le passage. Une grille par camp : nos portes ne s'ouvrent
## qu'aux nôtres. Et une autre pour ses bêtes : fossés et pieux croisés arrêtent tout cheval (Axel, 27/12). Partout
## ici, « camp » est donc une voie : 0 ou 1 à pied, MONTE de plus à cheval ou sur un char (Combat.voie).

const MONTE := 2
const COINS := [Vector2(-0.49, -0.49), Vector2(0.49, -0.49), Vector2(-0.49, 0.49), Vector2(0.49, 0.49)]

var carte: Node
var cadre := Rect2()
var pas := 12.0
var taille := Vector2i.ZERO
var _g: Array[AStarGrid2D] = []
var _i := 0                                   # la prochaine case à relever
var chez := 0                                 # le camp qui est chez lui : les portes ne s'ouvrent qu'à lui
var ferme := true                             # ses portes sont closes à l'autre
var _dedans: Dictionary = {}                  # les cases qu'entourent les murs de qui est chez lui
var perce := false                            # une brèche mène de dehors au cœur de la place
var gue_ouvert := Vector2.INF                 # le gué par où une rivière traverse leur rempart, s'il y en a un
var _coeur := Vector2.INF
var _venue := Vector2.ZERO                    # d'où l'on vient : le gué le plus proche est le bon
var releve := false                           # tout a été vu au moins une fois
var tertres: Array = []                       # les buttes : [leur milieu]
var _bois := PackedByteArray()                # combien d'arbres ombragent chaque case


func _init(c: Node, milieu: Vector2, demi: float) -> void:
	carte = c
	_venue = milieu
	pas = float(Donnees.combat["cases_u"])
	cadre = Rect2((milieu - Vector2(demi, demi) * Vector2(1.0, 0.85)).snapped(Vector2(pas, pas)), Vector2(demi * 2.0, demi * 1.7).snapped(Vector2(pas, pas)))
	taille = Vector2i(cadre.size / pas)
	for voie in 2 * MONTE:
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
		var clos: bool = plein or ferme and carte.enceinte.bloque(p, 4.0, null, true)
		var piege_: String = carte.fosses.piege(p)
		_g[chez].set_point_solid(k, plein)
		_g[1 - chez].set_point_solid(k, clos)
		var creux: bool = piege_ != "" or not carte.fosses.murs.is_empty() and COINS.any(func(c): return piege_a(p + c * pas))      # même un bord de case
		_g[chez + MONTE].set_point_solid(k, plein or creux)
		_g[1 - chez + MONTE].set_point_solid(k, clos or creux)
		var mouille := 5.0 if carte.eau_a(p) != 0 and not carte.sur_pont(p) else 1.0      # on passe à gué s'il le faut, pas par plaisir
		for g in _g:
			g.set_point_weight_scale(k, mouille)
		if piege_ != "":                       # l'assaillant préfère le passage laissé libre
			_g[1 - chez].set_point_weight_scale(k, float(Donnees.combat["terrain"][piege_]["detour"]))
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


## Où paraît celui qui vient de p pour se battre en front : au plus près de chez lui, mais là d'où l'on peut y aller. Une
## caserne hors du champ de bataille, ou de l'autre côté de l'eau, y laisserait ses hommes plantés toute la bataille.
func d_ou_venir(p: Vector2, front: Vector2, camp: int) -> Vector2:
	finir()
	return bout(front, p, camp)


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
	perce = perce or _entame(la)


## Ce que les murs entourent autour de c, tels qu'ils sont maintenant : une brèche n'y change rien ensuite. pieux : les
## sections du rempart d'un village, qu'une rivière à gué laisse ouvert (rien ne se plante dans l'eau) ; il entoure
## quand même la place, et l'on y entre par ce gué.
func entourer(c: Vector2, pieux := []) -> void:
	_coeur = c
	perce = false
	gue_ouvert = Vector2.INF
	if not ferme:
		_dedans.clear()
		return
	var sur: bool = carte.enceinte.enclos_de(c, true).get("ferme", false)      # il se ferme peut-être hors de cette grille
	if _remplir(c, sur, PackedVector2Array()) or pieux.size() < 12:
		return
	var tour := Geometry2D.convex_hull(PackedVector2Array(pieux))
	if Geometry2D.is_point_in_polygon(c, tour):
		_remplir(c, true, tour)
		perce = gue_ouvert != Vector2.INF


## Emplit _dedans depuis c. tour : ne pas en sortir, et noter le gué par où l'on serait sorti. Faux si le mur est ouvert.
func _remplir(c: Vector2, sur: bool, tour: PackedVector2Array) -> bool:
	_dedans.clear()
	var file := [case_de(c)]
	_dedans[file[0]] = true
	while not file.is_empty():
		var k: Vector2i = file.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = k + d
			if _dedans.has(q) or carte.enceinte.bloque(centre(q), 4.0, null, true) or carte.eau_bloque(centre(q)) or carte.roche_bloque(centre(q)):
				continue
			if not Rect2i(Vector2i.ZERO, taille).has_point(q):
				if sur:
					continue
				_dedans.clear()                       # le mur est ouvert : il n'entoure rien
				return false
			if not tour.is_empty() and not Geometry2D.is_point_in_polygon(centre(q), tour):
				if carte.eau_a(centre(q)) != 0 and (gue_ouvert == Vector2.INF or centre(q).distance_to(_venue) < gue_ouvert.distance_to(_venue)):
					gue_ouvert = centre(q)
				continue
			_dedans[q] = true
			file.append(q)
	return true


func dedans(p: Vector2) -> bool:
	return _dedans.has(case_de(p))


## Le trou en p joint-il le dedans au dehors ? (abattre un mur mitoyen n'ouvre rien)
func _entame(p: Vector2) -> bool:
	if _dedans.is_empty():
		return false
	var vus := {case_de(pres(p, 1 - chez)): true}
	var file: Array = vus.keys()
	var ici := false
	var dehors := false
	while not file.is_empty() and vus.size() < 500 and not (ici and dehors):
		var k: Vector2i = file.pop_front()
		if _dedans.has(k):
			ici = true
		elif not carte.enceinte.bloque(centre(k), 14.0, null, true):
			dehors = true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = k + d
			if not vus.has(q) and Rect2i(Vector2i.ZERO, taille).has_point(q) and not _g[1 - chez].is_point_solid(q):
				vus[q] = true
				file.append(q)
	return ici and dehors


## Un rempart encore debout les sépare : l'un ne peut pas rejoindre l'autre.
func separes(a: Vector2, z: Vector2) -> bool:
	return not perce and not _dedans.is_empty() and dedans(a) != dedans(z)


## Une clôture passe entre ces deux points, porte comprise : aucun coup ne la traverse.
func mur_entre(a: Vector2, z: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(z) / 5.0))
	for i in range(1, n):
		if carte.enceinte.bloque(a.lerp(z, float(i) / n), 0.5, null, true):
			return true
	return false


## Des arbres ou des buissons tout près : on s'y cache.
func sous_bois(p: Vector2) -> bool:
	return carte.autour(p, 30.0).any(func(o): return str(o.def.get("categorie", "")) in ["arbre", "fruitier", "buisson", "baies"])


# ------------------------------------------------------------------ ce que vaut le terrain
## Relève les arbres, une fois en place puis de temps en temps : on en abat, il en brûle.
func compter_les_arbres() -> void:
	_bois.resize(taille.x * taille.y)
	_bois.fill(0)
	var r := float(Donnees.combat["terrain"]["bois"]["arbre_u"])
	for o in carte.autour(cadre.get_center(), cadre.size.length() / 2.0):
		if not str(o.def.get("categorie", "")) in ["arbre", "fruitier"] or not cadre.has_point(o.position):
			continue
		var a := case_de(o.position - Vector2(r, r))
		var z := case_de(o.position + Vector2(r, r))
		for y in range(a.y, z.y + 1):
			for x in range(a.x, z.x + 1):
				if centre(Vector2i(x, y)).distance_to(o.position) <= r:
					_bois[y * taille.x + x] = mini(255, _bois[y * taille.x + x] + 1)


## Assez d'arbres pour s'y cacher.
func bois(p: Vector2) -> bool:
	var k := case_de(p)
	return not _bois.is_empty() and cadre.has_point(p) and _bois[k.y * taille.x + k.x] >= int(Donnees.combat["terrain"]["bois"]["arbres"])


## De l'eau où l'on a pied.
func gue(p: Vector2) -> bool:
	return cadre.has_point(p) and _g[chez].get_point_weight_scale(case_de(p)) > 1.0


## Sur une butte : 0 en bas, 1 en haut, et la pente entre les deux.
func hauteur(p: Vector2) -> float:
	var r: Array = Donnees.combat["terrain"]["tertre"]["rayon"]
	var h := 0.0
	for c in tertres:
		h = maxf(h, clampf((1.0 - ((p - c) / Vector2(float(r[0]), float(r[1]))).length()) * 2.6, 0.0, 1.0))
	return h


## Un fossé ou des pieux, à qui que ce soit.
func piege_a(p: Vector2) -> bool:
	return carte.fosses.piege(p) != ""


## Un fossé ou des pieux à deux pas : c'est là que la bête s'arrête.
func au_bord(p: Vector2) -> bool:
	for i in 16:
		if piege_a(p + Vector2.from_angle(i * TAU / 8.0) * (18.0 if i < 8 else 34.0)):
			return true
	return false


## « fosse » ou « pointes » sous les pieds de qui n'est pas chez lui, sinon « ».
func piege(p: Vector2, camp: int) -> String:
	return "" if camp == chez else carte.fosses.piege(p)


## « bois », « tertre », « gue », « fosse », « pointes » ou « » : ce que ce lieu a de particulier pour qui s'y bat.
func lieu(p: Vector2, camp := -1) -> String:
	var trou := piege(p, camp) if camp >= 0 else ""
	return trou if trou != "" else "gue" if gue(p) else "tertre" if hauteur(p) > 0.4 else "bois" if bois(p) else ""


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
