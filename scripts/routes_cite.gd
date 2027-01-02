extends Node2D
## Les routes pavées (demande d'Axel du 24/12 : « il faut pouvoir la tirer d'un point A à un point B », et
## qu'elle vive) : le joueur les tire du doigt depuis la vue d'en haut ; leurs bouts s'accrochent aux rues,
## aux autres routes, au feu et aux villages voisins. Les bâtisseurs les posent dalle après dalle ; on y
## marche plus vite, les habitants s'y promènent et des marchands y passent (convois de monde_vivant.gd).
## Réglages : data/cite.json « route » ; état : Etat.cite["routes"] = [{"k", "pts", "fait": points pavés}].

const Rues := preload("res://scripts/rues.gd")

var cite: Node2D = null
var _dessins: Dictionary = {}      # numéro -> Rues
var _pavees: Dictionary = {}       # case de 16 unités -> vrai, là où l'on marche sur des dalles
var _vu := 0                       # empreinte de ce qui est dessiné


func configurer(c: Node2D) -> void:
	cite = c


func conf() -> Dictionary:
	return Donnees.cite["route"]


## Tirer une route : pavée quand on sait le faire, sinon en terre battue dès qu'il faut relier un port.
func connue() -> bool:
	return pavee() or Technologies.etat(conf()["terre"]["technologie"]) == Technologies.MAITRISEE


func pavee() -> bool:
	return Technologies.etat(conf()["technologie"]) == Technologies.MAITRISEE


## Où elles sont rangées dans Etat.cite.
func cle() -> String:
	return "routes"


func toutes() -> Array:
	return Etat.cite.get(cle(), [])


func finie(r: Dictionary) -> bool:
	return int(r["fait"]) >= int(r["pts"].size() / 2)


# ------------------------------------------------------------------ tracer
## Ce que donnerait ce trait : {"pts": la route, "accroches": [bout de départ relié ?, bout d'arrivée ?],
## "arret": pourquoi elle s'arrête en chemin, "" si elle va au bout}.
func preparer(brut: PackedVector2Array, gene: Array) -> Dictionary:
	var c := conf()
	var bouts := [_accroche(brut[0]), _accroche(brut[-1])]
	var trait_ := brut.duplicate()
	if bouts[0] != Vector2.INF:
		trait_.insert(0, bouts[0])
	if bouts[1] != Vector2.INF and brut[0].distance_to(brut[-1]) > float(c["aimant_u"]):
		trait_.append(bouts[1])
	var pts: PackedVector2Array = cite.adoucir(trait_, float(c["max_u"]))
	var demi := float(c["demi_u"])
	var murs := gene.map(func(g): return g.grow(demi * 0.6))
	var libres := []
	for p in pts:
		libres.append(_refus(p, murs))
	var debut := libres.find("")          # elle peut partir du seuil d'un bâtiment
	if debut < 0:
		return {"pts": PackedVector2Array(), "accroches": [Vector2.INF, Vector2.INF], "arret": libres[0]}
	if debut > 0:
		bouts[0] = Vector2.INF
	var res := PackedVector2Array()
	var arret := ""
	var i := debut
	while i < pts.size():
		if libres[i] == "":
			res.append(pts[i])
			i += 1
			continue
		var j := libres.find("", i)
		var tour := _contourner(pts[i - 1], pts[j], murs) if j > 0 else PackedVector2Array()
		if tour.is_empty():               # rien à contourner : elle s'arrête là
			if pts.size() - i > 3 or j > 0:
				arret = libres[i]
			bouts[1] = Vector2.INF
			break
		res.append_array(tour)
		i = j
	if res.size() != pts.size():           # un détour se lisse à son tour, sans raccourcir la route
		var bout := res[-1]
		res = cite.adoucir(res, float(c["max_u"]))
		if res[-1].distance_to(bout) > 4.0:
			res.append(bout)
	return {"pts": res, "accroches": bouts, "arret": arret}


func _refus(p: Vector2, murs: Array) -> String:
	if murs.any(func(g): return g.has_point(p)):
		return "gene"
	return "eau" if cite.carte.eau_bloque(p) and not cite.carte.sur_pont(p) else ""


## Le plus court détour entre deux points libres du trait, sans s'écarter de plus de « detour_u » ; vide s'il n'y en a pas.
func _contourner(a: Vector2, b: Vector2, murs: Array) -> PackedVector2Array:
	var pas := 12.0
	var zone := Rect2(a, Vector2.ZERO).expand(b).grow(float(conf()["detour_u"]))
	var grille := AStarGrid2D.new()
	grille.region = Rect2i(Vector2i.ZERO, Vector2i((zone.size / pas).ceil()))
	grille.cell_size = Vector2(pas, pas)
	grille.offset = zone.position
	grille.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grille.update()
	var ici := murs.filter(func(m): return m.intersects(zone))
	var de := Vector2i(((a - zone.position) / pas).round())
	var vers := Vector2i(((b - zone.position) / pas).round())
	for y in grille.region.size.y:
		for x in grille.region.size.x:
			var c := Vector2i(x, y)
			if c != de and c != vers and _refus(zone.position + Vector2(c) * pas, ici) != "":
				grille.set_point_solid(c)
	return grille.get_point_path(de, vers)


## Le point où un bout de route se raccorde : la rue, la route, le feu ou le village le plus proche.
func _accroche(p: Vector2) -> Vector2:
	var aimant := float(conf()["aimant_u"])
	var points := PackedVector2Array()
	for r in toutes():
		points.append_array(cite.trait_de(r))
	for k in cite._rues:
		points.append_array(cite._rues[k].tous_les_points())
	for q in Etat.cite["quartiers"]:
		points.append_array(cite.trait_de(q))
	for t in cite.carte.ponts:      # une route se raccorde aux deux bouts d'un pont
		points.append_array(PackedVector2Array(t))
	var mieux := Vector2.INF
	for a in points:
		if a.distance_to(p) < minf(aimant, mieux.distance_to(p)):
			mieux = a
	if mieux != Vector2.INF:
		return mieux
	var feu: Vector2 = cite.centre()
	if p.distance_to(feu) < aimant * 1.5:
		return feu + (p - feu).normalized() * 28.0
	if cite.carte.vivant != null:
		for b in cite.carte.vivant._construits.values():
			var bord := float(conf()["village_u"])
			if p.distance_to(b["centre"]) < bord + aimant:
				return b["centre"] + (p - b["centre"]).normalized() * bord
	return mieux


## Ajoute la route ; renvoie sa longueur en points, 0 si elle est trop courte.
func tracer(brut: PackedVector2Array) -> int:
	if not cite.existe() or not connue() or brut.is_empty():
		return 0
	var pts: PackedVector2Array = preparer(brut, cite.batiments(cite._cadre_de(brut), 0, false))["pts"]
	if pts.size() < int(conf()["points_min"]):
		return 0
	if Etat.invite:
		Etat.pour_hote.emit("tracer", [str(conf()["id"]), brut], false)
		return pts.size()
	var plat := []
	for p in pts:
		plat.append_array([p.x, p.y])
	if not Etat.cite.has(cle()):
		Etat.cite[cle()] = []
	var k := int(Etat.cite["prochain"])
	Etat.cite["prochain"] = k + 1
	Etat.cite[cle()].append({"k": k, "pts": plat, "fait": 0})
	if not pavee():
		Etat.cite[cle()][-1]["terre"] = true
	if Etat.creatif:
		while avancer(func(_id): return true):
			pass
	montrer()
	cite.changee.emit()
	return pts.size()


## Les bâtisseurs posent quelques dalles de plus, s'il y a de la pierre ; faux s'il n'y a rien à faire.
func avancer(puiser: Callable) -> bool:
	for r in toutes():
		if finie(r):
			continue
		if r.get("terre", false):         # la pioche et la pelle suffisent
			var bout := mini(int(r["pts"].size() / 2), int(r["fait"]) + int(conf()["terre"]["points_par_tour"]))
			for i in range(int(r["fait"]), bout):
				_degager(cite.trait_de(r)[i])
			r["fait"] = bout
			return true
		if not puiser.call(str(conf()["matiere"])):
			cite.manque[str(conf()["matiere"])] = true
			return false
		var pts: PackedVector2Array = cite.trait_de(r)
		var fin := mini(pts.size(), int(r["fait"]) + int(conf()["points_par_pierre"]))
		for i in range(int(r["fait"]), fin):
			_degager(pts[i])
		r["fait"] = fin
		if finie(r):
			Etat.signaler(str(conf()["evenement"]))
		return true
	for r in toutes():                    # plus rien à ouvrir : les chemins de terre se pavent, sans cesser de servir
		if r.get("terre", false) and pavee():
			if not puiser.call(str(conf()["matiere"])):
				return false
			r["dalles"] = int(r.get("dalles", 0)) + int(conf()["points_par_pierre"])
			if int(r["dalles"]) >= int(r["pts"].size() / 2):
				r.erase("terre")
				r.erase("dalles")
				Etat.signaler(str(conf()["evenement"]))
			return true
	return false


func _degager(p: Vector2) -> void:
	var demi := float(conf()["demi_u"])
	cite.partie.camp._faucher(Rect2(p, Vector2.ZERO).grow(demi))
	for o in cite.carte.autour(p, demi + 24.0):
		if o.position.distance_to(p) < demi + float(o.rayon_solide) and cite.naturel(o):
			cite.carte.retirer_objet(o)


func sous(p: Vector2) -> Dictionary:
	for r in toutes():
		for a in cite.trait_de(r):
			if a.distance_to(p) < float(conf()["demi_u"]) + 6.0:
				return r
	return {}


## Combien de ses points portent des dalles.
func dalles(r: Dictionary) -> int:
	return int(r.get("dalles", 0)) if r.get("terre", false) else int(r["fait"])


## Les pierres posées retournent au stock.
func retirer(r: Dictionary) -> void:
	if Etat.invite:
		Etat.pour_hote.emit("retirer_lot", [int(r["k"])], false)
		return
	var m := str(conf()["matiere"])
	Etat.cite["stock"][m] = float(Etat.cite["stock"].get(m, 0.0)) + ceili(float(dalles(r)) / float(conf()["points_par_pierre"]))
	toutes().erase(r)
	montrer()
	cite.changee.emit()


## La petite dalle qu'on posait seule, avant les routes : ses pierres sont rendues à la cité.
func reprendre_les_dalles() -> void:
	if Etat.invite or not connue():
		return
	for o in cite.carte._tous():
		if is_instance_valid(o) and "def" in o and o.def.get("id", "") == "voie_pavee":
			var cout: Dictionary = cite.partie.camp.recette(str(conf()["recette"])).get("cout", {})
			for id in cout:
				Etat.cite["stock"][id] = float(Etat.cite["stock"].get(id, 0.0)) + float(cout[id])
			cite.carte.retirer_objet(o)


# ------------------------------------------------------------------ la montrer, y marcher
func montrer() -> void:
	var goudron: bool = cite.routier.connue()
	var empreinte: int = hash([toutes(), goudron])
	if empreinte == _vu:
		return
	_vu = empreinte
	_pavees = {}
	var vus := {}
	for r in toutes():
		var k := int(r["k"])
		vus[k] = true
		if not _dessins.has(k):
			_dessins[k] = Rues.new()
			add_child(_dessins[k])
			_dessins[k].configurer(cite)
		var pts: PackedVector2Array = cite.trait_de(r)
		if goudron and finie(r) and not r.get("terre", false):
			_dessins[k].goudronner(pts)
		elif r.get("terre", false):         # le chemin s'allonge à mesure qu'on l'ouvre
			_dessins[k].paver(pts.slice(0, maxi(2, int(r["fait"]))), dalles(r), float(conf()["demi_u"]) * 0.6, true)
		else:
			_dessins[k].paver(pts, int(r["fait"]), float(conf()["demi_u"]) * 0.5)
		for i in mini(pts.size(), dalles(r)):
			for dx in [-10.0, 0.0, 10.0]:
				for dy in [-8.0, 0.0, 8.0]:
					_pavees[Vector2i(((pts[i] + Vector2(dx, dy)) / 16.0).floor())] = true
	for k in _dessins.keys():
		if not vus.has(k):
			_dessins[k].queue_free()
			_dessins.erase(k)


func sur_les_dalles(p: Vector2) -> bool:
	return _pavees.has(Vector2i((p / 16.0).floor()))


func vitesse(p: Vector2) -> float:
	return float(conf()["vitesse"]) if sur_les_dalles(p) else 1.0


## Les routes finies assez longues pour qu'un marchand les suive, dans la forme de monde_vivant.routes().
func pour_les_marchands() -> Array:
	var res := []
	for r in toutes():
		var pts: PackedVector2Array = cite.trait_de(r)
		if finie(r) and pts.size() * float(Donnees.cite["rues"]["trait_pas_u"]) >= float(conf()["marchands_des_u"]):
			res.append({"cle": "cite_%d" % int(r["k"]), "points": [pts, []], "t": -INF, "pavee": -INF, "marchands": 1, "t_marchands": -INF})
	return res


## L'aller et retour d'un promeneur parti de cette rue ; vide si aucune route n'en part.
func promenade(rue: Node2D, loin: int) -> PackedVector2Array:
	for r in toutes():
		var pts: PackedVector2Array = cite.trait_de(r)
		if not finie(r):
			continue
		for depart in [0, pts.size() - 1]:
			for a in rue.tous_les_points():
				if a.distance_to(pts[depart]) < 14.0:
					var aller := pts.duplicate()
					if depart > 0:
						aller.reverse()
					aller = aller.slice(0, loin)
					var retour := aller.duplicate()
					retour.reverse()
					aller.append_array(retour.slice(1))
					return aller
	return PackedVector2Array()
