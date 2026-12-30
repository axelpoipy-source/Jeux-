extends Node2D
## Ce qu'on voit du port et de la mer (scripts/marine.gd) : le ponton, les navires à quai, en chantier, à la pêche,
## en route vers un voisin ou venus de chez lui, et la bataille devant le port. Rien n'est gardé ici : tout se
## déduit de l'état, chez l'hôte comme chez l'invité.

const Navire := preload("res://scripts/navire.gd")
const LOIN := 1100.0                 # au-delà de ce qu'on regarde, rien n'est dessiné

var marine: Node = null
var _ponton: Pont = null
var _vus: Dictionary = {}            # clé -> Navire
var _en_file := {}                       # flottes déjà mises en file
var _attente := 0.0
var _salve := 0.0                    # la prochaine bordée
var _tour := 0
var _places: Array = []              # [numéro de l'attaque, [[ancrage, cap]…]]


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
	_salve -= delta
	if _salve <= 0.0:
		_salve = float(Marine.conf()["guerre"]["salve_s"]) / 6.0
		_tirer()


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


## Les navires qu'il faut montrer autour de ce qu'on regarde : {clé: type}. « n » les nôtres, « x » ceux d'un
## voisin qui vient commercer, « p » des pirates, « e » une flotte ennemie, « c » celui qui vient de couler.
func _voulus() -> Dictionary:
	var res := {}
	for n in marine.navires():
		res["n:%d" % int(n["k"])] = str(n["t"])
	for x in marine.cite.diplomatie.etat().get("envois", []):
		if x.get("par", "") != "mer":
			continue
		if x.has("navire"):
			res["x:%d" % int(x["k"])] = str(x["navire"])
		if x.has("assaut"):
			res["p:%d" % int(x["k"])] = str(Marine._selon(Marine.conf()["guerre"]["pirates"])["t"])
	var a := attaque()
	if not a.is_empty():
		for i in _combien(a):
			res["e:%d" % i] = str(Marine._selon(Marine.conf()["guerre"]["types"])["t"])
	for e in marine.epaves():
		res["c:%d" % int(e["k"])] = str(e["t"])
	return res


## L'attaque en cours, si elle vient par la mer.
func attaque() -> Dictionary:
	var a: Dictionary = marine.cite.perils.actif()
	return a if a.get("par", "") == "mer" else {}


func _combien(a: Dictionary) -> int:
	var g: Dictionary = Marine.conf()["guerre"]
	return clampi(ceili(int(a["n"]) / float(g["un_pour"])), 1, int(g["navires_max"]))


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
	var k := int(cle.get_slice(":", 1))
	match cle.get_slice(":", 0):
		"x", "p":
			for x in marine.cite.diplomatie.etat().get("envois", []):
				if int(x["k"]) == k:
					return _visiteur(x) if cle.begins_with("x") else _pirate(x)
			return {}
		"e":
			return _ennemi(k)
		"c":
			return _epave(k)
	var n: Dictionary = marine.navire(k)
	if n.is_empty():
		return {}
	var v: Dictionary
	var x: Dictionary = marine.en_voyage(n)
	if not x.is_empty():
		_mettre_en_file(x)
		v = sur_la_ligne(x, x["navires"].map(func(j): return int(j)).find(int(n["k"])), marine.mouillage(n))
	elif Marine.type(n["t"])["genre"] == "peche":
		v = _contourner(marine.sortie(n))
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


## Le navire de rang i d'un envoi par la mer, de son mouillage à la côte du voisin et retour. Ils avancent en
## file : le premier parti rentre le dernier.
func sur_la_ligne(x: Dictionary, i: int, m: Array) -> Dictionary:
	if m.is_empty() or x["pts"].size() < 4:
		return {}
	var convois: Node = marine.cite.diplomatie.caravanes.convois
	var tr: Array = convois.trait_de(x)
	var tt: Array = convois.tete(x)
	var pts := _route(m, tr[0])
	var long := Marine.longueur(pts)
	var u: float = float(tt[0]) / maxf(1.0, float(tr[1][-1]))
	var s := long * u
	if i > 0:                                 # compté depuis l'arrivée, où leurs routes n'en font qu'une : l'écart y est le vrai
		var tete: Array = marine.mouillage(marine.navire(int(x["navires"][0])))
		var devant := Marine.longueur(_route(tete, tr[0])) if not tete.is_empty() else long
		s = long - devant * (1.0 - u) - _derriere(x, i)
	if s <= 1.0:
		return {"p": m[0], "cap": m[1], "quai": true}
	var v := Marine._en_route(pts, s, float(tt[1]))
	if x.get("halte", 0.0) > 0.0 or x.has("assaut"):
		v["arret"] = true
	return v


## Une barque de pêche glisse le long d'un navire ennemi ou d'un naufrage, jamais dessous.
func _contourner(v: Dictionary) -> Dictionary:
	if v.is_empty():
		return v
	var gros := []                          # [position, cap, sorte]
	if not attaque().is_empty():
		for i in _combien(attaque()):
			var e := _ennemi(i)
			if not e.is_empty():
				gros.append([e["p"], e["cap"], Marine._selon(Marine.conf()["guerre"]["types"])["t"]])
	for x in marine.epaves():
		var e := _epave(int(x["k"]))
		gros.append([e["p"], e["cap"], x["t"]])
	for g in gros:
		var t: Dictionary = Marine.type(g[2])
		var axe := Vector2.from_angle(g[1]) * float(t["long_u"]) * 0.5
		var pres := Geometry2D.get_closest_point_to_segment(v["p"], g[0] - axe, g[0] + axe)
		var large := float(t["large_u"]) * 0.5 + 40.0
		if pres.distance_to(v["p"]) < large:
			v["p"] = pres + (v["p"] - pres).normalized() * large if v["p"] != pres else pres + axe.orthogonal().normalized() * large
	return v


## Le navire quitte sa place tout droit, tant qu'il a de l'eau devant lui, avant de tourner.
func _sortie(m: Array) -> PackedVector2Array:
	var cap := Vector2.from_angle(m[1])
	var r := 26.0
	while r < 220.0 and marine.cite.carte.eau_bloque(m[0] + cap * (r + 110.0)):
		r += 24.0
	return PackedVector2Array([m[0], m[0] + cap * r])


## Les navires d'une flotte partent dans l'ordre où ils sont rangés : le plus près de la route d'abord, pour que
## personne ne traverse celui qui attend encore à quai.
func _mettre_en_file(x: Dictionary) -> void:
	if x["navires"].size() < 2 or _en_file.has(str(x["k"])):
		return
	var route: PackedVector2Array = marine.cite.diplomatie.caravanes.convois.trait_de(x)[0]
	var chemin := {}
	for k in x["navires"]:
		var m: Array = marine.mouillage(marine.navire(int(k)))
		if m.is_empty() or route.size() < 2:
			return
		chemin[int(k)] = Marine.longueur(_route(m, route))
	_en_file[str(x["k"])] = true
	x["navires"].sort_custom(func(a, b): return chemin[int(a)] < chemin[int(b)])


## De sa place au bout de la route : tout droit hors du rang des navires à quai, puis la route.
func _route(m: Array, route: PackedVector2Array) -> PackedVector2Array:
	var pts := _sortie(m)
	var large: float = pts[1].distance_to(m[0]) + 40.0
	for k in route.size():
		if k >= route.size() - 2 or (route[k] - m[0]).dot(Vector2.from_angle(m[1])) > large or route[k].distance_to(m[0]) > 600.0:
			pts.append_array(route.slice(k))
			break
	return pts


## Ce qui sépare le navire de rang i du premier de la file : assez d'eau entre deux coques, si longues soient-elles.
func _derriere(x: Dictionary, i: int) -> float:
	var res := 0.0
	for j in i:
		var l := 0.0
		for k in [x["navires"][j], x["navires"][j + 1]]:
			var n: Dictionary = marine.navire(int(k))
			l += float(Marine.type(n["t"])["long_u"]) / 2.0 if not n.is_empty() else 0.0
		res += maxf(float(Marine.conf()["voyage"]["ecart_u"]), l + 60.0)
	return res


## Un marchand venu de chez eux : il s'amarre à une place libre, ou jette l'ancre devant.
func _visiteur(x: Dictionary) -> Dictionary:
	var grands: Array = marine.quai().get("grands", [])
	var pris: Array = marine.navires().filter(func(n): return Marine.type(n["t"])["genre"] != "peche").map(func(n): return int(n["a"]))
	var m := []
	for i in grands.size():
		if not i in pris:
			m = grands[i]
			break
	if m.is_empty():
		var large: Vector2 = Marine.a_mi_chemin(marine.cite.diplomatie.caravanes.points(x), 260.0)
		m = [large, marine.quai()["d"].angle()] if not marine.quai().is_empty() else []
	var v := sur_la_ligne(x, 0, m)
	if not v.is_empty():
		v["blason"] = int(marine.cite.diplomatie.voisin(x["v"]).get("blason", 0))
	return _sous_un_pont(v) if not v.is_empty() else {}


## Celui qui nous aborde : bord à bord avec le premier de la file, du côté où il y a de l'eau.
func _pirate(x: Dictionary) -> Dictionary:
	var v := {}
	if x.has("navires") and not x["navires"].is_empty():
		v = ou("n:%d" % int(x["navires"][0]))
	if v.is_empty():
		return {}
	var d := Vector2.from_angle(v["cap"])
	var coque := float(Marine.type(Marine._selon(Marine.conf()["guerre"]["pirates"])["t"])["long_u"]) / 2.0
	var autres := []                        # les coques de la flotte qu'il ne doit pas toucher : [un bout, l'autre]
	for k in x["navires"].slice(1) if x.has("navires") else []:
		var o := ou("n:%d" % int(k))
		if not o.is_empty():
			var axe := Vector2.from_angle(o["cap"]) * float(Marine.type(marine.navire(int(k))["t"])["long_u"]) / 2.0
			autres.append([o["p"] - axe, o["p"] + axe])
	for marge in [85.0, 0.0]:
		for avance in [0.0, 60.0, 110.0, 170.0]:
			for r in [150.0, -150.0, 120.0, -120.0, 90.0, -90.0]:
				var p: Vector2 = v["p"] + d.orthogonal() * r + d * avance
				if not range(-1, 2).all(func(k): return marine.cite.carte.eau_bloque(p + d * 60.0 * k)):
					continue
				if marge > 0.0 and autres.any(func(o):
						var g := Geometry2D.get_closest_points_between_segments(p - d * coque, p + d * coque, o[0], o[1])
						return g[0].distance_to(g[1]) < marge):
					continue
				return {"p": p, "cap": v["cap"], "arret": true, "blason": -1, "canons": Marine._selon(Marine.conf()["guerre"]["pirates"]).get("canons", false)}
	return {}


# ------------------------------------------------------------------ la bataille devant le port
## Où leurs navires jettent l'ancre : en eau libre, au large du ponton, flanc tourné vers nous.
func _ancrages(a: Dictionary) -> Array:
	if not _places.is_empty() and _places[0] == int(a["k"]):
		return _places[1]
	var g: Dictionary = Marine.conf()["guerre"]
	var pts: PackedVector2Array = marine.cite.diplomatie.caravanes.points(a)
	var q: Dictionary = marine.quai()
	var res := []
	if q.is_empty() or pts.size() < 2:
		return res
	var base := Marine.a_mi_chemin(pts, float(g["loin_u"]))
	var essais := []
	for i in range(-16, 17):
		for j in range(-16, 17):
			essais.append(base + Vector2(i, j) * 48.0)
	essais.sort_custom(func(p, r): return p.distance_squared_to(base) < r.distance_squared_to(base))
	var long := float(Marine.type(Marine._selon(g["types"])["t"])["long_u"])
	var gene: Array = q["grands"].map(func(m): return m[0]) + [q["b"]]
	# flanc au port, au large ; dans une rivière étroite, dans le sens du courant et plus près de nous
	for serre in [1.0, 0.6]:
		for p in essais:
			if res.size() >= _combien(a):
				break
			if not marine.cite.carte.eau_bloque(p) or gene.any(func(z): return z.distance_to(p) < maxf(200.0, long + 40.0) * serre) \
					or res.any(func(z): return z[0].distance_to(p) < maxf(float(g["ecart_u"]), long + 40.0)):
				continue
			for tour in (1 if serre == 1.0 else 4):
				var cap: float = (q["b"] - p).orthogonal().angle() + tour * PI / 4.0
				var v := Vector2.from_angle(cap)
				if range(-2, 3).all(func(k): return marine.cite.carte.eau_bloque(p + v * k * 52.0)):
					res.append([p, cap])
					break
	if res.is_empty():              # au pire, devant notre ponton
		var devant: Vector2 = q["b"] + q["d"] * 34.0
		res.append([devant, q["d"].orthogonal().angle()])
	_places = [int(a["k"]), res]
	return res


func _instant(a: Dictionary) -> float:
	return float(a["t"]) + clampf(marine.cite._attente, 0.0, 1.0)


## Ils arrivent du large, s'ancrent un peu avant l'assaut, et repartent d'où ils viennent s'ils ne coulent pas.
func _ennemi(i: int) -> Dictionary:
	var a := attaque()
	if a.is_empty():
		return {}
	var places := _ancrages(a)
	if i >= places.size():
		return {}
	var g: Dictionary = Marine.conf()["guerre"]
	var long := float(Marine.type(Marine._selon(g["types"])["t"])["long_u"])
	var t := _instant(a)
	var la := float(marine.cite.perils.decl("attaque")["annonce_s"]) - 12.0
	var v := {"p": places[i][0], "cap": places[i][1], "arret": true}
	var reste := 0.0
	var fuit: bool = str(a["issue"]) != ""
	if fuit and int(a.get("coule", -1)) == i:
		return {}                                      # il sombre : _epave
	elif fuit:
		reste = (t - float(a["fin"])) * float(g["vitesse_u_s"])
	elif t < la:
		reste = (la - t) * float(g["vitesse_u_s"])
	if reste > 0.0:
		var pts: PackedVector2Array = marine.cite.diplomatie.caravanes.points(a)
		var s := float(g["loin_u"]) + reste + i * maxf(120.0, long + 60.0) * clampf(reste / 300.0, 0.0, 1.0)
		if s > Marine.longueur(pts):
			return {}
		var sur := Marine._en_route(pts, s, 1.0 if fuit else -1.0)
		var u := smoothstep(0.0, 1.0, clampf(reste / 260.0, 0.0, 1.0))
		v = {"p": (places[i][0] as Vector2).lerp(sur["p"], u), "cap": lerp_angle(places[i][1], sur["cap"], u)}
	v["blason"] = int(marine.cite.diplomatie.voisin(a["v"]).get("blason", 0))
	v["canons"] = Marine._selon(g["types"]).get("canons", false)
	return _sous_un_pont(v)


## Un navire qui coule, le nôtre ou le leur (scripts/naufrage.gd) : il dérive un peu, et sombre.
func _epave(k: int) -> Dictionary:
	for e in marine.epaves():
		if int(e["k"]) == k:
			var s := maxf(0.0, Etat.temps_jeu - float(e["a"]))
			return {"p": Vector2(float(e["x"]), float(e["y"])) + Vector2(float(e["dx"]), float(e["dy"])) * smoothstep(0.0, float(Naufrage.conf()["derive_s"]), s),
				"cap": float(e["cap"]), "canons": e["canons"], "blason": int(e["b"]), "coule": s,
				"graine": hash([Etat.graine, "naufrage", k]), "eau": marine.cite.carte.eau_bloque}
	return {}


## Les navires qui font voile (scripts/sons.gd).
func en_route() -> Array:
	return _vus.values().filter(func(n): return is_instance_valid(n) and n.avance > 0.2)


## Un navire tire, puis un autre : devant le port, contre les pirates, ou sur la ville que l'on attaque.
func _tirer() -> void:
	_tour += 1
	var duels := []                                     # [clé, but]
	var a := attaque()
	if not a.is_empty() and str(a["issue"]) == "" and _instant(a) > float(marine.cite.perils.decl("attaque")["annonce_s"]) - 10.0:
		var eux: Array = _vus.keys().filter(func(c): return c.begins_with("e:"))
		var nous: Array = marine.a_quai().filter(func(n): return marine._force_de(n) > 0.0 and _vus.has("n:%d" % int(n["k"])))
		for i in maxi(eux.size(), nous.size()):
			if not eux.is_empty():
				var but: Vector2 = _vus["n:%d" % int(nous[i % nous.size()]["k"])].position if not nous.is_empty() else marine.quai()["b"]
				duels.append([eux[i % eux.size()], but])
				if not nous.is_empty():
					duels.append(["n:%d" % int(nous[i % nous.size()]["k"]), _vus[eux[i % eux.size()]].position])
	for x in marine.cite.diplomatie.etat().get("envois", []):
		if x.get("par", "") != "mer":
			continue
		var notres: Array = x.get("navires", []).map(func(k): return "n:%d" % int(k)).filter(func(c): return _vus.has(c))
		var pirate := "p:%d" % int(x["k"])
		if x.has("assaut") and _vus.has(pirate) and not notres.is_empty():
			duels.append([pirate, _vus[notres[0]].position])
			duels.append([notres[0], _vus[pirate].position])
		elif x.has("n") and float(x.get("halte", 0.0)) > 0.0:
			var v: Dictionary = marine.cite.diplomatie.voisin(x["v"])
			var la := Vector2(float(v["x"]), float(v["y"]))
			for c in notres:
				if _vus[c].canons:
					duels.append([c, _vus[c].position + (la - _vus[c].position).limit_length(330.0)])
	if not duels.is_empty():
		for i in mini(2, duels.size()):               # on se répond
			var d: Array = duels[(_tour * 2 + i) % duels.size()]
			_vus[d[0]].tirer(d[1])


func _sous_un_pont(v: Dictionary) -> Dictionary:
	if v.is_empty() or v.get("quai", false) or v.has("coule"):
		return v
	for p in marine.cite.carte.ponts:
		var d: float = Geometry2D.get_closest_point_to_segment(v["p"], p[0], p[1]).distance_to(v["p"])
		if d < 130.0:
			v["pont"] = true
	return v
