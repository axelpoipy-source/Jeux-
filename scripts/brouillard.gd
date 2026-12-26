class_name Brouillard
extends RefCounted
## Le brouillard de guerre (Axel, 25/12 : « il faut un brouillard de guerre » ; 26/12 : « ce qu'il y a derrière les
## murailles, laisse le brouillard noir ») : on ne voit que ce que voient nos hommes, notre campement et nos feux ;
## chez nous, la cité veille. Un rempart arrête le regard : par une brèche, on ne voit que ce qu'elle découvre. Ce
## qu'on a déjà vu reste pâle, le reste est noir ; les bâtiments qu'un espion a trouvés y paraissent, jamais les
## hommes (ils sont dans son journal, scripts/espions.gd). Rien n'est dessiné ici : voir voile_de_guerre.gd.
## Réglages : data/combat.json « brouillard ». Une case est celle des clôtures, 0 ou 255.

const VU := 255

var origine := Vector2.ZERO
var taille := Vector2i.ZERO
var pas := 20.0
var version := 0                              # change chaque fois que la vue a été refaite
var vus := PackedByteArray()                  # sous nos yeux
var connus := PackedByteArray()               # déjà vu, ou découvert par un espion
var vus_haut := PackedByteArray()             # les mêmes, plus la hauteur des murs qu'on voit : ce que montre la nappe
var connus_haut := PackedByteArray()
var murs: Array = []                          # [case, porte] des remparts debout, en cases d'ici
var _mur := PackedByteArray()                 # ils arrêtent le regard
var _murs_cadre := Rect2i()
var _toujours := PackedByteArray()            # la cité, pour qui est chez soi
var _derriere := PackedByteArray()            # ce qu'entoure un rempart encore fermé
var _neufs := PackedByteArray()
var _neuf := false                            # du terrain vient d'être découvert
var _yeux: Array = []                         # [case, rayon, est-il dedans] encore à regarder
var _t := -9.0


static func conf() -> Dictionary:
	return Donnees.combat["brouillard"]


## chez_nous : [centre, rayon] de la cité qu'on défend, ou []. dehors_connu : nos éclaireurs ont fait le tour des murs.
## decouverts : la place des bâtiments qu'un espion a trouvés.
func _init(sol: SolCombat, garde: String, chez_nous: Array, dehors_connu: bool, decouverts: Array = []) -> void:
	pas = Enceinte.pas()
	var marge := float(conf()["marge_u"])
	origine = ((sol.cadre.position - Vector2(marge, marge)) / pas).round() * pas - Vector2(pas, pas) / 2.0
	taille = Vector2i(((sol.cadre.size + Vector2(marge, marge) * 2.0) / pas).ceil())
	var n := taille.x * taille.y
	for t in [vus, connus, _toujours, _derriere, _mur]:
		t.resize(n)
	if garde != "":
		var lu := Marshalls.base64_to_raw(garde).decompress(n, FileAccess.COMPRESSION_DEFLATE)
		if lu.size() == n:
			connus = lu
	for i in n:
		var p := centre(i)
		var ici := sol.cadre.has_point(p) and sol.dedans(p)
		_derriere[i] = 1 if ici else 0
		if dehors_connu and not ici or not chez_nous.is_empty():
			connus[i] = VU
		if not chez_nous.is_empty() and (ici or p.distance_to(chez_nous[0]) < float(chez_nous[1])):
			_toujours[i] = VU
	for r in decouverts:
		for y in range(floori((r.position.y - origine.y) / pas), ceili((r.end.y - origine.y) / pas)):
			for x in range(floori((r.position.x - origine.x) / pas), ceili((r.end.x - origine.x) / pas)):
				if Rect2i(Vector2i.ZERO, taille).has_point(Vector2i(x, y)):
					connus[y * taille.x + x] = VU
	vus = _toujours.duplicate()
	vus_haut = vus.duplicate()
	connus_haut = connus.duplicate()


func centre(i: int) -> Vector2:
	return origine + (Vector2(i % taille.x, i / taille.x) + Vector2(0.5, 0.5)) * pas


func _case(p: Vector2) -> int:
	var k := Vector2i(((p - origine) / pas).floor())
	return k.y * taille.x + k.x if Rect2i(Vector2i.ZERO, taille).has_point(k) else -1


func voit(p: Vector2) -> bool:
	var i := _case(p)
	return i >= 0 and vus[i] == VU


func connait(p: Vector2) -> bool:
	var i := _case(p)
	return i >= 0 and connus[i] == VU


## Jusqu'où l'on voit : moins loin la nuit et sous la pluie.
static func portee(b: Dictionary) -> float:
	return float(conf()["vue_u"]) * (float(conf()["nuit"]) if Etat.est_nuit() else 1.0) * (float(conf()["pluie"]) if b.get("pluie", false) else 1.0)


## Une part du regard à chaque appel, pour que l'image coule ; tout : d'un coup.
func regarder(combat: Combat, tout := false) -> void:
	if tout or _yeux.is_empty():
		_yeux.clear()
		if not tout and absf(float(combat.b["t"]) - _t) < float(conf()["chaque_s"]):
			return
		_t = float(combat.b["t"])
		_relever_les_murs(combat)
		_ouvrir_les_yeux(combat)
	for j in _yeux.size() if tout else mini(int(conf()["yeux_par_image"]), _yeux.size()):
		_balayer(_yeux.pop_back(), combat.sol.perce)
	if not _yeux.is_empty():
		return
	if _neuf:
		_neuf = false
		combat.b["connu"] = Marshalls.raw_to_base64(connus.compress(FileAccess.COMPRESSION_DEFLATE))
	var haut := _neufs.duplicate()
	for m in murs:                                # un mur qu'on voit se voit jusqu'à ses pointes
		var i: int = m[0].y * taille.x + m[0].x
		if connus[i] == VU:
			_dresser(m, connus_haut)
			if _neufs[i] == VU:
				_dresser(m, haut)
	if haut != vus_haut or _neufs != vus or version == 0:
		vus = _neufs
		vus_haut = haut
		version += 1


## Ce que cache le mur derrière sa hauteur : la nappe s'y ouvre, et un rideau y ferme la vue (voile_de_guerre.gd).
func _dresser(m: Array, sur: PackedByteArray) -> void:
	for y in range(maxi(0, m[0].y - ceili(float(conf()["mur_u"]) / pas)), m[0].y):
		for x in range(maxi(0, m[0].x - 1), mini(taille.x - 1, m[0].x + 1) + 1):
			sur[y * taille.x + x] = VU


## Les remparts debout. Chez nous, on voit par-dessus : nos hommes sont aux créneaux.
func _relever_les_murs(combat: Combat) -> void:
	murs.clear()
	_mur.fill(0)
	_murs_cadre = Rect2i()
	if combat.chez() == 0:
		return
	var ici := Rect2i(Vector2i.ZERO, taille)
	var coin := Vector2i(((origine + Vector2(pas, pas) / 2.0) / pas).round())
	var debout: Dictionary = combat.sol.carte.enceinte.murs
	for k in debout:
		var e: Dictionary = debout[k]
		var c: Vector2i = k - coin
		if not ici.has_point(c) or not Enceinte.famille(e["famille"]).get("defense", false):
			continue
		murs.append([c, e["porte"]])
		_murs_cadre = _murs_cadre.expand(c) if _murs_cadre.has_area() else Rect2i(c, Vector2i.ONE)
		if e["porte"] and not combat.sol.ferme:
			continue                                 # ses portes nous sont ouvertes
		_mur[c.y * taille.x + c.x] = 1
		for d in e["liens"]:                        # deux sections de biais ne laissent pas de jour entre elles
			var v: Vector2i = d - k
			if v.x != 0 and v.y != 0 and ici.has_point(c + Vector2i(v.x, 0)):
				_mur[c.y * taille.x + c.x + v.x] = 1


func _ouvrir_les_yeux(combat: Combat) -> void:
	_neufs = _toujours.duplicate()
	var loin := portee(combat.b)
	var la := {}                                  # ceux qui se tiennent ensemble ne regardent qu'une fois
	for h in combat.b["hommes"]:
		if int(h["c"]) == 0:
			var p := Combat.lieu(h)
			var dedans: bool = combat.sol.dedans(p)
			la[[Vector2i(p / pas / 2.0), dedans]] = [_case(p), loin * lerpf(1.0, float(combat.conf()["terrain"]["tertre"]["vue"]), combat.sol.hauteur(p)), dedans]
	_yeux = la.values()
	var k: Dictionary = combat.b.get("camp", {})
	if not k.is_empty():
		_yeux.append([_case(Vector2(float(k["x"]), float(k["y"]))), loin * float(conf()["camp"]), false])
	for q in combat.b["tours"]:                   # le guet, tout en haut de sa tour
		if combat.chez() == 0:
			_yeux.append([_case(Vector2(float(q["x"]), float(q["y"]))), loin * float(combat.conf()["tours"]["vue"]), true])
	for f in combat.b["feux"]:
		var p := Vector2(float(f["x"]), float(f["y"]))
		_yeux.append([_case(p), float(conf()["feu_u"]), combat.sol.dedans(p)])
	_yeux = _yeux.filter(func(y): return int(y[0]) >= 0)


func _voir(i: int) -> void:
	_neufs[i] = VU
	if connus[i] == 0:
		connus[i] = VU
		connus_haut[i] = VU
		_neuf = true


func _balayer(y: Array, perce: bool) -> void:
	var c := Vector2i(int(y[0]) % taille.x, int(y[0]) / taille.x)
	var r := float(y[1]) / pas
	var libre: bool = perce or y[2]               # un rempart fermé ne montre rien, pas même par une porte qui s'entrouvre
	if _murs_cadre.has_area() and _murs_cadre.grow(ceili(r)).has_point(c):
		_voir(int(y[0]))
		for o in [[1, 0, 0, 1], [0, 1, 1, 0], [0, -1, 1, 0], [-1, 0, 0, 1], [-1, 0, 0, -1], [0, -1, -1, 0], [0, 1, -1, 0], [1, 0, 0, -1]]:
			_huitieme(c, 1, 1.0, 0.0, r, o, libre)
		return
	for dy in range(maxi(-floori(r), -c.y), mini(floori(r), taille.y - 1 - c.y) + 1):
		var large := floori(sqrt(r * r - dy * dy))
		for x in range(maxi(0, c.x - large), mini(taille.x - 1, c.x + large) + 1):
			_voir((c.y + dy) * taille.x + x)


## Un huitième du regard, rang après rang, entre deux pentes que les murs resserrent.
func _huitieme(c: Vector2i, rang: int, debut: float, fin: float, r: float, o: Array, libre: bool) -> void:
	if debut < fin:
		return
	var suite := debut
	for j in range(rang, floori(r) + 1):
		var barre := false
		for dx in range(-j, 1):
			var gauche := (dx - 0.5) / (-j + 0.5)
			var droite := (dx + 0.5) / (-j - 0.5)
			if suite < droite:
				continue
			if fin > gauche:
				break
			var x: int = c.x + dx * o[0] - j * o[1]
			var y: int = c.y + dx * o[2] - j * o[3]
			if x < 0 or y < 0 or x >= taille.x or y >= taille.y:
				continue
			var i := y * taille.x + x
			var mur := _mur[i] == 1
			if dx * dx + j * j <= r * r and (libre or mur or _derriere[i] == 0):
				_voir(i)
			if barre:
				if mur:
					suite = droite
				else:
					barre = false
					debut = suite
			elif mur and j < r:
				barre = true
				_huitieme(c, j + 1, debut, gauche, r, o, libre)
				suite = droite
		if barre:
			return
