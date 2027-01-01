extends "res://scripts/routes_cite.gd"
## Une ligne qui porte la force d'une source (scripts/reseau_energie.gd) : arbre de transmission sur ses paliers, ou
## fils sur leurs poteaux. Elle se tire du doigt comme une route, se pose tronçon par tronçon, passe au-dessus des rues
## et des rails ; ses appuis évitent murs et eau. Réglages : « ligne » de data/vapeur.json et data/courant.json ; état :
## Etat.cite[« rangement »], dans la forme des routes. Ce qu'on voit : Appui (les poteaux, les fils, l'arbre, les courroies).

var reseau: Node2D = null
var _appuis: Dictionary = {}           # numéro de ligne -> [Appui]
var _branches: Array = []              # de la ligne à ce qu'elle sert : [Branche]
var _liens: Array = []                 # [{"de", "vers", "cle"}]
var _t := 0.0
var _tourne := 0.0                     # angle de l'arbre, et des courroies


func configurer(c: Node2D) -> void:
	super(c)
	cite.changee.connect(func(): _vu = 0)


func conf() -> Dictionary:
	return reseau.conf()["ligne"]


func cle() -> String:
	return str(conf()["rangement"])


func connue() -> bool:
	return Technologies.etat(str(conf()["technologie"])) == Technologies.MAITRISEE


func pavee() -> bool:
	return connue()


func tourne_t() -> bool:
	return not reseau.etat().get("marche", []).is_empty()


# ------------------------------------------------------------------ tracer
## Le trait du doigt, redressé entre ses angles : un arbre comme un fil va droit. « relie » : ce que la ligne toucherait.
func preparer(brut: PackedVector2Array, gene: Array) -> Dictionary:
	var c := conf()
	var bouts := [_accroche(brut[0]), _accroche(brut[-1])]
	var trait_ := brut.duplicate()
	if bouts[0] != Vector2.INF:
		trait_[0] = bouts[0]
	if bouts[1] != Vector2.INF and trait_.size() > 1:
		trait_[-1] = bouts[1]
	var droit := _redresser(trait_, float(c["raideur_u"]))
	var pts: PackedVector2Array = cite._points_reguliers(droit, float(Donnees.cite["rues"]["trait_pas_u"]), float(c["max_u"]))
	var murs := gene.map(func(g): return g.grow(float(c["demi_u"])))
	# elle va tant que deux appuis ne sont pas trop loin l'un de l'autre
	var arret := ""
	var dernier := -1
	var premier := -1
	var refus := ""
	var saut := float(c["appuis"]["ecart_max_u"]) / float(Donnees.cite["rues"]["trait_pas_u"])
	for i in pts.size():
		var r := _refus(pts[i], murs)
		if r == "":
			premier = i if premier < 0 else premier
			dernier = i
		else:
			refus = r
			if dernier >= 0 and i - dernier > saut:
				arret = refus
				break
	if premier < 0:
		return {"pts": PackedVector2Array(), "accroches": [Vector2.INF, Vector2.INF], "arret": refus if refus != "" else "gene"}
	if arret == "" and dernier < pts.size() - 1:      # le bout du doigt est sur un mur ou dans l'eau
		arret = refus
	var res := pts.slice(premier, dernier + 1)
	return {"pts": res, "accroches": [_bout_relie(res[0]), _bout_relie(res[-1])], "arret": arret}


## Le point lui-même s'il touche une source, un client, une rue ou une autre ligne ; Vector2.INF sinon.
func _bout_relie(p: Vector2) -> Vector2:
	if _accroche(p) != Vector2.INF or touche(PackedVector2Array([p])).size() > 0:
		return p
	return Vector2.INF


## Ce que ces points toucheraient, source comprise : des clés, sans doublon.
func touche(pts: PackedVector2Array) -> Array:
	var l := conf()
	var res := []
	if pts.is_empty():
		return res
	var cadre: Rect2 = reseau._cadre(pts)
	for paire in [[reseau.sources(), float(l["portee_source_u"])], [reseau.clients(), float(l["portee_u"])]]:
		for x in paire[0]:
			if reseau.ecart(cadre, x["r"]) <= paire[1] and Array(pts).any(func(p): return reseau.bord(x["r"], p).distance_to(p) <= paire[1]):
				res.append(x["cle"])
	if reseau._eclaire_les_rues():
		var loin := float(l["portee_rue_u"])
		for q in Etat.cite["quartiers"]:
			var rue: PackedVector2Array = cite.trait_de(q)
			if not rue.is_empty() and reseau.ecart(cadre, reseau._cadre(rue)) <= loin and Array(rue).any(func(a): return Array(pts).any(func(p): return a.distance_to(p) <= loin)):
				res.append("r%d" % int(q["k"]))
	return res


func _refus(p: Vector2, murs: Array) -> String:
	if murs.any(func(g): return g.has_point(p)):
		return "gene"
	return "eau" if cite.carte.eau_a(p) != 0 else ""


## Une autre ligne de la même sorte, tout près : on s'y branche.
func _accroche(p: Vector2) -> Vector2:
	var mieux := Vector2.INF
	for r in toutes():
		for a in cite.trait_de(r):
			if a.distance_to(p) < minf(float(conf()["aimant_u"]), mieux.distance_to(p)):
				mieux = a
	return mieux


## Douglas-Peucker : ne garde que les angles qui s'écartent du droit de plus de e.
static func _redresser(pts: PackedVector2Array, e: float) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var loin := 0.0
	var ou := 0
	for i in range(1, pts.size() - 1):
		var d := Geometry2D.get_closest_point_to_segment(pts[i], pts[0], pts[-1]).distance_to(pts[i])
		if d > loin:
			loin = d
			ou = i
	if loin <= e:
		return PackedVector2Array([pts[0], pts[-1]])
	var res := _redresser(pts.slice(0, ou + 1), e)
	res.append_array(_redresser(pts.slice(ou), e).slice(1))
	return res


func troncons(points: int) -> int:
	return ceili(float(points) / float(conf()["points_par_troncon"]))


## Un tronçon de plus, si la cité a de quoi.
func avancer(puiser: Callable) -> bool:
	for r in toutes():
		if finie(r):
			continue
		var pose: Dictionary = r.get("pose", {})
		for id in conf()["matieres"]:
			while int(pose.get(id, 0)) < int(conf()["matieres"][id]):
				if not puiser.call(id):
					cite.manque[id] = true
					r["pose"] = pose
					return false
				pose[id] = int(pose.get(id, 0)) + 1
		r.erase("pose")
		var pts: PackedVector2Array = cite.trait_de(r)
		var fin := mini(pts.size(), int(r["fait"]) + int(conf()["points_par_troncon"]))
		for i in range(int(r["fait"]), fin):
			_degager(pts[i])
		r["fait"] = fin
		if finie(r):
			Etat.signaler(str(conf()["evenement"]))
		return true
	return false


func retirer(r: Dictionary) -> void:
	if Etat.invite:
		Etat.pour_hote.emit("retirer_lot", [int(r["k"])], false)
		return
	for id in conf()["matieres"]:
		Etat.cite["stock"][id] = float(Etat.cite["stock"].get(id, 0.0)) + troncons(int(r["fait"])) * int(conf()["matieres"][id])
	toutes().erase(r)
	montrer()
	cite._memo.clear()
	cite.changee.emit()


# ------------------------------------------------------------------ ce qu'on voit
func montrer() -> void:
	var e: int = hash([toutes().hash(), cite.carte.places.size() if cite.carte != null else 0])
	if e == _vu or cite.carte == null or cite.carte.objets == null:
		return
	_vu = e
	for k in _appuis:
		for a in _appuis[k]:
			a.queue_free()
	_appuis.clear()
	for r in toutes():
		_appuis[int(r["k"])] = _planter(r)


## Un appui à chaque bout, à chaque angle, et tous les pas_u entre eux, poussé à côté quand la place est prise.
func _planter(r: Dictionary) -> Array:
	var res := []
	var pts: PackedVector2Array = cite.trait_de(r).slice(0, int(r["fait"]))
	if pts.size() < 2:
		return res
	var c: Dictionary = conf()["appuis"]
	var pas := maxi(1, roundi(float(c["pas_u"]) / float(Donnees.cite["rues"]["trait_pas_u"])))
	var voulus := []
	var depuis := 0
	for i in pts.size():
		var angle: bool = i > 0 and i < pts.size() - 1 and absf((pts[i] - pts[i - 1]).angle_to(pts[i + 1] - pts[i])) > 0.12
		if i == 0 or i == pts.size() - 1 or angle or i - depuis >= pas:
			voulus.append(i)
			depuis = i
	var murs: Array = cite.batiments(reseau._cadre(pts), 0, false)
	var au_large: Array = murs.map(func(m): return m.grow(float(c.get("pied_u", 0.0))))
	var avant: Appui = null
	var mis := -1
	for v in voulus:
		var ou := -1
		for essai in [[au_large, true], [murs, true], [murs, false]]:    # le pied entier à l'aise et loin des portes, sinon où il tient
			for d in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
				var i: int = v + d
				if ou < 0 and i > mis and i < pts.size() and _libre(pts[i], essai[0]) and not (essai[1] and _devant_une_porte(pts[i], murs)):
					ou = i
		if ou < 0:
			continue
		var a := Appui.new()
		a.ligne = self
		a.position = pts[ou]
		a.vers = avant
		mis = ou
		cite.carte.objets.add_child(a)
		res.append(a)
		avant = a
	return res


## Devant le milieu d'une façade : c'est par là qu'on entre.
func _devant_une_porte(p: Vector2, murs: Array) -> bool:
	return murs.any(func(m): return Rect2(m.get_center().x - 15.0, m.end.y - 2.0, 30.0, 36.0).has_point(p))


func _libre(p: Vector2, murs: Array) -> bool:
	if conf()["appuis"].get("sur_rue", false):        # une colonne fine, au bord des pavés : on passe à côté
		return _refus(p, murs) == ""
	return _refus(p, murs) == "" and not cite._voies(Rect2(p, Vector2.ZERO)).any(func(v): return v.grow(-3.0).has_point(p)) \
		and not cite.lots().any(func(l): return cite._solide(l).grow(2.0).has_point(p))


func montrer_les_branches(groupes: Array) -> void:
	_liens = []
	for g in groupes:
		for x in g["clients"] + g["rues"]:
			if x["de"] != Vector2.INF and not g["lignes"].is_empty():
				_liens.append({"de": x["de"], "vers": x["vers"], "cle": x.get("cle", "r%d" % int(x.get("k", 0)))})
		for x in g["sources"]:            # de la machine à son arbre, de la centrale à son premier pylône
			var mieux := {}
			var loin := float(conf()["portee_source_u"])
			for b in g["bouts"]:
				if b.has("pts"):
					for p in b["pts"]:
						var d: float = reseau.bord(x["r"], p).distance_to(p)
						if d <= loin and (mieux.is_empty() or d < mieux["d"]):
							mieux = {"de": p, "vers": reseau.bord(x["r"], p), "cle": x["cle"], "d": d}
			if not mieux.is_empty():
				_liens.append(mieux)
	for b in _branches:
		if is_instance_valid(b):
			b.queue_free()
	_branches = []
	if cite.carte == null or cite.carte.objets == null:
		return
	for l in _liens:                      # rangée avec le décor : le bâtiment de devant la cache
		var b := Branche.new()
		b.ligne = self
		b.lien = l
		b.position = l["de"] + Vector2(0, 0.5)
		cite.carte.objets.add_child(b)
		_branches.append(b)


func _process(delta: float) -> void:
	if cite == null or cite.carte == null or not cite.existe() or toutes().is_empty() and _appuis.is_empty():
		return
	_t += delta
	if _t > 1.0:
		_t = 0.0
		montrer()
		if Etat.invite:                   # chez un invité, personne ne compte : il lit seulement ce qui se tient
			reseau.groupes()
	if conf().has("arbre") and tourne_t():
		_tourne = fposmod(_tourne + delta * float(conf()["arbre"]["tours_s"]), 1.0)
		for k in _appuis:
			for a in _appuis[k]:
				if a.vers != null:
					a.queue_redraw()
		for b in _branches:
			b.queue_redraw()


## Une courroie qui court, avec sa couture ; ou un fil qui pend jusqu'au mur.
class Branche extends Node2D:
	var ligne: Node2D = null
	var lien: Dictionary = {}

	func _draw() -> void:
		var c: Dictionary = ligne.conf()
		var a := Vector2(0, -float(c["appuis"]["haut_u"])) - Vector2(0, 0.5)
		var b: Vector2 = lien["vers"] - position + Vector2(0, -float(c["branche_haut_u"]))
		if c.has("fils"):
			draw_polyline(Appui.pendre(a, b, float(c["fils"]["fleche_u"])), Donnees.couleur(str(c["fils"]["couleur"])), 0.5)
			return
		var r: Dictionary = c["arbre"]
		var rayon := float(r["poulie_u"])
		var n := (b - a).normalized().orthogonal() * rayon
		var va: bool = ligne.reseau.sert(lien["cle"]) or lien["cle"] in ligne.reseau.etat().get("marche", [])
		var long := a.distance_to(b)
		for cote in [-1.0, 1.0]:
			draw_line(a + n * cote, b + n * cote, Donnees.couleur(str(r["ombre"])), 2.5)
			draw_line(a + n * cote, b + n * cote, Donnees.couleur(str(r["courroie"])), 1.5)
			var s := fposmod((float(ligne._tourne) if va else 0.0) * 30.0 * cote, 15.0)
			while s < long:
				draw_line((a + n * cote).move_toward(b + n * cote, s), (a + n * cote).move_toward(b + n * cote, minf(long, s + 2.5)), Donnees.couleur(str(r["couture"])), 1.0)
				s += 15.0
		for p in [a, b]:                  # les deux poulies : jante, creux, moyeu, un rayon qui tourne
			draw_circle(p, rayon + 1.0, Donnees.couleur(str(r["ombre"])))
			draw_circle(p, rayon, Donnees.couleur(str(r["couture"])))
			draw_circle(p, rayon - 1.2, Donnees.couleur(str(r["courroie"])))
			var q := Vector2.from_angle((float(ligne._tourne) if va else 0.15) * TAU) * (rayon - 1.0)
			draw_line(p - q, p + q, Donnees.couleur(str(r["couture"])), 1.0)
			draw_circle(p, 1.0, Donnees.couleur(str(r["reflet"])))


## Un poteau et ses fils, ou un palier et l'arbre qu'il porte, jusqu'à l'appui d'avant.
class Appui extends Node2D:
	var ligne: Node2D = null
	var vers: Appui = null

	static func pendre(a: Vector2, b: Vector2, fleche: float) -> PackedVector2Array:
		var res := PackedVector2Array()
		for i in 13:
			var k := i / 12.0
			res.append(a.lerp(b, k) + Vector2(0, fleche * 4.0 * k * (1.0 - k)))
		return res

	func _draw() -> void:
		var c: Dictionary = ligne.conf()
		var t := Donnees.texture(str(c["appuis"]["dessin"]))
		draw_texture(t, Vector2(-t.get_width() / 2.0, 2.0 - t.get_height()))
		if vers == null or not is_instance_valid(vers):
			return
		var d := vers.position - position
		if c.has("fils"):
			for f in c["fils"]["departs_u"]:
				var a := Vector2(float(f[0]), float(f[1]))
				draw_polyline(pendre(a, d + a, float(c["fils"]["fleche_u"])), Donnees.couleur(str(c["fils"]["couleur"])), 0.5)
			return
		# l'arbre de fer : rond, éclairé d'en haut ; ses clavettes passent et repassent quand il tourne
		var r: Dictionary = c["arbre"]
		var haut := Vector2(0, -float(c["appuis"]["haut_u"]))
		var n := d.normalized().orthogonal()
		n = n if n.y < 0.0 else -n
		var ep := float(r["epais_u"])
		draw_line(haut, haut + d, Donnees.couleur(str(r["ombre"])), ep)
		draw_line(haut + n * ep * 0.2, haut + d + n * ep * 0.2, Donnees.couleur(str(r["fonte"])), ep * 0.6)
		draw_line(haut + n * ep * 0.3, haut + d + n * ep * 0.3, Donnees.couleur(str(r["reflet"])), 0.5)
		var s := 9.0
		while s < d.length():
			var u := fposmod(float(ligne._tourne) + s * 0.07, 1.0)
			if u < 0.5:                       # la clavette est de notre côté
				var p := haut + d.normalized() * s + n * ep * (0.5 - u * 2.0) * 0.9
				draw_line(p, p + d.normalized() * 4.0, Donnees.couleur(str(r["reflet"])), 0.8)
			s += 18.0
