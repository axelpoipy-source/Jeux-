extends "res://scripts/routes_cite.gd"
## Les voies ferrées (docs/industriel.md, docs/transports.md) : elles se tirent du doigt comme une route, d'un
## arrêt à un autre (gare, houillère, haut fourneau, quai de marchandises, village voisin). Une ligne reliée à une
## gare est en service : un train y fait la navette avec la machine et les wagons choisis par le joueur ; ce qu'il
## porte et rapporte est compté par scripts/transports.gd. On envoie aussi un grand train de commerce chez un
## voisin desservi (le moyen « fer » de scripts/caravanes.gd).
## Réglages : data/cite.json « voie_ferree » ; état : Etat.cite["voies"], dans la forme des routes.
## Dessins : outils/assets_train.py, data/trains_planches.json. La terre est vue de biais : une distance se
## compte au sol (KY), pour que wagons et traverses gardent leur longueur dans tous les sens.

const KY := 0.78

var _pont: Node2D = null               # les rails qui passent sur un pont
var _reseau: Dictionary = {}           # ce que relient les lignes finies (_lire_le_reseau)
var _empreinte := 0
var _t := 0.0
var _navettes: Dictionary = {}         # groupe de lignes -> son train : {"vers", "s", "v", "etape", "halte", "n", "pts", "cumul", "long"}
var _voulus: Dictionary = {}           # où sont les trains, pour qui traverse la voie
var _trains: Dictionary = {}           # clé -> Array de Wagon
var _allures: Dictionary = {}          # clé -> part de la pleine vitesse (0 à quai), pour l'oreille
var _cumuls: Dictionary = {}           # numéro d'envoi -> distances au sol de son chemin
var _envois: Array = []                # les trains de commerce en route
var _vapeur: Vapeur = null
var _poteaux: Array = []               # ceux du télégraphe, le long des voies
var _plantes := 0                      # ce pour quoi ils ont été plantés


func configurer(c: Node2D) -> void:
	super(c)
	z_as_relative = false
	z_index = int(Donnees.carte.get("assises", {}).get("z", -7))
	draw.connect(_dessiner.bind(self, false))
	_pont = Node2D.new()
	_pont.z_as_relative = false
	_pont.z_index = Pont.Z + 1
	_pont.draw.connect(_dessiner.bind(_pont, true))
	add_child(_pont)
	_vapeur = Vapeur.new()
	add_child(_vapeur)
	var porteur := Porteur.new()
	porteur.voies = self
	add_child(porteur)
	cite.diplomatie.caravanes.porteurs["fer"] = porteur


func cle() -> String:
	return "voies"


func conf() -> Dictionary:
	return Donnees.cite["voie_ferree"]


func connue() -> bool:
	return Technologies.etat(conf()["technologie"]) == Technologies.MAITRISEE


func pavee() -> bool:
	return connue()


# ------------------------------------------------------------------ tracer
## Le tracé d'une route, aux virages plus larges : un train ne tourne pas à angle droit.
func preparer(brut: PackedVector2Array, gene: Array) -> Dictionary:
	var r := super(brut, gene)
	var pts: PackedVector2Array = r["pts"]
	var murs := gene.map(func(g): return g.grow(float(conf()["demi_u"]) * 0.6))
	for tour in int(conf()["adoucir"]):
		var doux := pts.duplicate()
		for i in range(1, pts.size() - 1):
			var p := (pts[i - 1] + pts[i] * 2.0 + pts[i + 1]) / 4.0
			if _refus(p, murs) == "":
				doux[i] = p
		pts = doux
	r["pts"] = pts
	return r


## Un arrêt, une autre voie, le bout d'un pont : le plus proche de ce bout de ligne.
func _accroche(p: Vector2) -> Vector2:
	var aimant := float(conf()["aimant_u"])
	var mieux := Vector2.INF
	for a in arrets():
		if p.distance_to(a["p"]) < minf(float(a["aimant"]), mieux.distance_to(p)):
			mieux = a["p"] if a["id"] != "voisin" else a["p"] + (p - a["p"]).limit_length(float(conf()["village_u"]))
	if mieux != Vector2.INF:
		return mieux
	var points := PackedVector2Array()
	for r in toutes():
		points.append_array(cite.trait_de(r))
	for t in cite.carte.ponts:
		points.append_array(PackedVector2Array(t))
	for a in points:
		if a.distance_to(p) < minf(aimant, mieux.distance_to(p)):
			mieux = a
	return mieux


## Où un train peut s'arrêter : {"id", "cle", "p" : devant le quai, "aimant"}.
func arrets() -> Array:
	var res := []
	var c: Dictionary = conf()["arrets"]
	for o in cite.carte.places:
		if is_instance_valid(o) and c.has(o.def["id"]) and o.chantier.is_empty():
			res.append({"id": str(o.def["id"]), "cle": Transports.cle_de(o), "p": o.position + Vector2(0, float(conf()["quai_u"])), "aimant": float(conf()["aimant_u"]) * 2.0})
	var v: Dictionary = cite.diplomatie.voisins()
	for k in v:
		res.append({"id": "voisin", "cle": k, "p": Vector2(float(v[k]["x"]), float(v[k]["y"])), "aimant": float(conf()["village_u"]) + float(conf()["aimant_u"])})
	return res


## Un tronçon de plus, si la cité a de quoi : fer pour les rails, bois pour les traverses.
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
			cite._memo.clear()
		return true
	return false


## Rien ne pousse sur la voie, et rien de haut devant elle : une ramure cacherait le train.
func _degager(p: Vector2) -> void:
	var cote := float(conf()["degage_u"][0])
	var devant := float(conf()["degage_u"][1])
	cite.partie.camp._faucher(Rect2(p, Vector2.ZERO).grow(float(conf()["demi_u"])))
	for o in cite.carte.autour(p, devant + 8.0):
		var d: Vector2 = o.position - p
		if not cite.naturel(o):
			continue
		var cadre: Array = o.def.get("sprite", {}).get("cadre", [0, 0])
		if d.length() < cote or d.y > 0.0 and d.y < minf(devant, float(cadre[1]) * 0.45) and absf(d.x) < float(cadre[0]) * 0.2:
			cite.carte.retirer_objet(o)


func troncons(points: int) -> int:
	return ceili(float(points) / float(conf()["points_par_troncon"]))


func retirer(r: Dictionary) -> void:
	if Etat.invite:
		Etat.pour_hote.emit("retirer_lot", [int(r["k"])], false)
		return
	if cite.diplomatie.caravanes.envois().any(func(x): return x.get("par", "") == "fer"):
		cite.prevenir(str(conf()["textes"]["train_dessus"]))
		return
	for id in conf()["matieres"]:
		Etat.cite["stock"][id] = float(Etat.cite["stock"].get(id, 0.0)) + troncons(int(r["fait"])) * int(conf()["matieres"][id])
	toutes().erase(r)
	montrer()
	cite._memo.clear()
	cite.changee.emit()


# ------------------------------------------------------------------ ce que les lignes relient
## {"chemins" : {clé d'arrêt : points de sa gare jusqu'à lui}, "stops" : {clé : l'arrêt}, "groupes" : [[clés]], les
## lignes qui ont des rails en commun et se partagent un train}. Refait seulement quand une ligne ou un arrêt change.
func reseau() -> Dictionary:
	var finies := toutes().filter(finie)
	var lieux := arrets()
	var e := hash([finies.map(func(r): return r["k"]), lieux.map(func(a): return [a["id"], a["p"]])])
	if e != _empreinte or _reseau.is_empty():
		_empreinte = e
		_reseau = _lire_le_reseau(finies, lieux)
		cite._memo.clear()
	return _reseau


func _lire_le_reseau(finies: Array, lieux: Array) -> Dictionary:
	var res := {"chemins": {}, "stops": {}, "groupes": []}
	if finies.is_empty():
		return res
	var g := AStar2D.new()
	var bouts := []
	var n := 0
	for r in finies:
		var pts: PackedVector2Array = cite.trait_de(r)
		for i in pts.size():
			g.add_point(n + i, pts[i])
			if i > 0:
				g.connect_points(n + i, n + i - 1)
		bouts.append_array([n, n + pts.size() - 1])
		n += pts.size()
	for b in bouts:                       # un aiguillage : le bout d'une ligne au contact d'une autre
		for i in n:
			if i != b and not g.are_points_connected(b, i) and g.get_point_position(b).distance_to(g.get_point_position(i)) < float(conf()["aiguillage_u"]):
				g.connect_points(b, i)
	var stops := []
	for a in lieux:
		var i := g.get_closest_point(a["p"])
		if g.get_point_position(i).distance_to(a["p"]) <= (float(conf()["village_u"]) + 20.0 if a["id"] == "voisin" else float(conf()["aimant_u"])):
			stops.append(a.merged({"i": i}))
	# chaque arrêt dépend de la gare la plus proche par les rails ; deux gares sont reliées par une seule ligne
	var gares := stops.filter(func(a): return a["id"] == str(conf()["depart"]))
	var longs := {}
	for g1 in gares.size():
		for b in stops:
			var g2 := gares.find(b)
			if g2 >= 0 and g2 <= g1:
				continue
			var pts := g.get_point_path(gares[g1]["i"], b["i"])
			if pts.size() <= 3:
				continue
			var k := str(b["cle"])
			var long := au_sol(pts)[-1]
			if long < float(longs.get(k, INF)):
				longs[k] = long
				res["chemins"][k] = pts
				res["stops"][k] = b
	res["groupes"] = _grouper(res["chemins"])
	return res


## Les lignes qui passent par les mêmes rails, hors du quai de la gare : elles se partagent un train.
func _grouper(chemins: Dictionary) -> Array:
	var cases := {}
	var groupe := {}
	var noms := chemins.keys()
	noms.sort()
	for k in noms:
		groupe[k] = k
	for k in noms:
		var pts: PackedVector2Array = chemins[k]
		for i in range(3, pts.size()):
			var c := Vector2i((pts[i] / 20.0).round())
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					var autre = cases.get(c + Vector2i(dx, dy))
					if autre != null and groupe[autre] != groupe[k]:
						var vieux = groupe[autre]
						for m in groupe:
							if groupe[m] == vieux:
								groupe[m] = groupe[k]
			cases[c] = k
	var res := {}
	for k in noms:
		res.get_or_add(groupe[k], []).append(k)
	return res.values()


## Les arrêts où passe un train : {clé : sorte d'arrêt} (scripts/transports.gd).
func desservis() -> Dictionary:
	var res := {}
	if not toutes().is_empty():
		for k in reseau()["stops"]:
			res[k] = str(reseau()["stops"][k]["id"])
	return res


func longueur_de(k: String) -> float:
	return au_sol(reseau()["chemins"][k])[-1] if reseau()["chemins"].has(k) else 0.0


## Le train de cette ligne repart de la gare : on vient de changer sa rame.
func oublier(k: String) -> void:
	for g in _navettes.keys():
		if _navettes[g].get("vers", "") == k:
			_navettes.erase(g)


func en_service() -> bool:
	return not reseau()["chemins"].is_empty()


## Ce que le rail ajoute à la cité, en plus de ce que portent les trains : une fois par sorte d'arrêt desservi.
func apport(quoi: String) -> float:
	if toutes().is_empty():
		return 1.0
	var f := 1.0
	var vus := {}
	for a in reseau()["stops"].values():
		if not vus.has(a["id"]):
			vus[a["id"]] = true
			f *= float(conf()["arrets"].get(a["id"], {}).get("apport", {}).get(quoi, 1.0))
	return f


## Ce qui manque pour qu'un train roule, ou "".
func conseil() -> String:
	if toutes().is_empty() or en_service():
		return ""
	return str(conf()["textes"]["a_relier"])


# ------------------------------------------------------------------ dessin de la voie
func montrer() -> void:
	var e: int = toutes().hash()
	if e == _vu:
		return
	_vu = e
	queue_redraw()
	_pont.queue_redraw()


## Distances au sol le long d'une ligne.
static func au_sol(pts: PackedVector2Array) -> PackedFloat32Array:
	var res := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		res.append(res[-1] + ((pts[i] - pts[i - 1]) / Vector2(1, KY)).length())
	return res


static func place(pts: PackedVector2Array, cumul: PackedFloat32Array, s: float) -> Vector2:
	if s <= 0.0:
		return pts[0]
	if s >= cumul[-1]:
		return pts[-1]
	var i := maxi(1, cumul.bsearch(s))
	return pts[i - 1].lerp(pts[i], (s - cumul[i - 1]) / maxf(0.001, cumul[i] - cumul[i - 1]))


static func cap(pts: PackedVector2Array, cumul: PackedFloat32Array, s: float, large := 4.0) -> float:
	var d := place(pts, cumul, minf(cumul[-1], s + large)) - place(pts, cumul, maxf(0.0, s - large))
	return (d / Vector2(1, KY)).angle()


func _dessiner(sur: Node2D, pont: bool) -> void:
	var c: Dictionary = Donnees.trains["voie"]
	var t := Donnees.texture_du_monde(c["planche"])
	var e := float(Donnees.ECHELLE_ART)
	var cote := float(c["case"]) / e
	var pas := float(c["pas_u"])
	var rails := int(c["variantes"]) + 1
	for r in toutes():
		var pts: PackedVector2Array = cite.trait_de(r).slice(0, maxi(2, int(r["fait"])))
		if int(r["fait"]) < 2:
			continue
		var cumul := au_sol(pts)
		var pose := []
		for k in int(cumul[-1] / pas):
			var p := place(pts, cumul, (k + 0.5) * pas)
			if (cite.carte.eau_a(p) != 0 and cite.carte.sur_pont(p)) == pont:
				pose.append([p, wrapi(roundi(fposmod(cap(pts, cumul, (k + 0.5) * pas), PI) / PI * int(c["caps"])), 0, int(c["caps"])), k])
		for couche in 2:                  # le lit et les traverses, puis les rails d'un trait
			for q in pose:
				var ligne := rails if couche == 1 else rails - 1 if pont else absi(hash([r["k"], q[2]])) % int(c["variantes"])
				var i := int(q[1]) % int(c["colonnes"])
				var j := int(q[1]) / int(c["colonnes"]) * (rails + 1) + ligne
				sur.draw_texture_rect_region(t, Rect2(((q[0] - Vector2.ONE * cote / 2.0) * e).round() / e, Vector2.ONE * cote), Rect2(Vector2(i, j) * cote, Vector2.ONE * cote))


# ------------------------------------------------------------------ le télégraphe
## Un poteau tous les pas_u au nord des voies finies, une fois le bureau bâti.
func _planter() -> void:
	var c: Dictionary = conf()["telegraphe"]
	var bati: bool = cite.carte.places.any(func(o): return is_instance_valid(o) and o.def["id"] == c["bureau"] and o.chantier.is_empty())
	var e := hash([_empreinte, toutes().size()]) if bati else 0
	if e == _plantes:
		return
	_plantes = e
	for p in _poteaux:
		p.queue_free()
	_poteaux.clear()
	if not bati:
		return
	for r in toutes().filter(finie):
		var pts: PackedVector2Array = cite.trait_de(r)
		var cumul := au_sol(pts)
		var avant: Poteau = null
		for i in int(cumul[-1] / float(c["pas_u"])) + 1:
			var s := minf(cumul[-1], (i + 0.5) * float(c["pas_u"]))
			var cote := Vector2.from_angle(cap(pts, cumul, s)).orthogonal()
			var p := (place(pts, cumul, s) + (cote if cote.y < 0.0 else -cote) * float(c["ecart_u"])).round()
			if cite.carte.eau_a(p) != 0 or cite.occupe(Rect2(p, Vector2.ZERO).grow(3.0)) or _refus(p, []) != "":
				continue                       # les fils passent par-dessus
			var n := Poteau.new()
			n.position = p
			n.vers = avant
			cite.carte.objets.add_child(n)
			_poteaux.append(n)
			avant = n


# ------------------------------------------------------------------ les trains
func _process(delta: float) -> void:
	if cite.carte == null or not cite.existe() or cite.partie.humain == null or toutes().is_empty():
		_voulus = {}
		_ranger({})
		if not _poteaux.is_empty() and cite.carte != null:
			_planter()
		return
	if int(_t + delta) != int(_t):
		_planter()
	_t += delta
	var voulus := {}
	_mener_les_navettes(delta, voulus)
	for x in _envois:
		_par_envoi(x, voulus)
	_voulus = voulus
	_ranger(voulus)


## Un train par groupe de lignes : de la gare à chaque arrêt à tour de rôle, avec la rame de cette ligne.
## Ses étapes : 0 en gare, 1 il part, 2 à l'arrêt desservi, 3 il revient en marche arrière.
func _mener_les_navettes(delta: float, voulus: Dictionary) -> void:
	var r := reseau()
	var vus := {}
	for noms in r["groupes"]:
		var g := str(noms[0])
		vus[g] = true
		if _envois.any(func(x): return x["v"] in noms):      # la voie est au train de commerce
			_navettes.erase(g)
			continue
		_mener_la_navette(g, noms, r, delta, voulus)
	for g in _navettes.keys():
		if not vus.has(g):
			_navettes.erase(g)


func _mener_la_navette(g: String, noms: Array, r: Dictionary, delta: float, voulus: Dictionary) -> void:
	var tr: Node = cite.transports
	var c: Dictionary = conf()["train"]
	var n: Dictionary = _navettes.get(g, {})
	if not n.get("vers", "") in noms:
		var tour := int(n.get("n", 0))
		n = {"vers": noms[tour % noms.size()], "s": -1.0, "v": 0.0, "etape": 0, "halte": float(c["halte_s"]), "n": tour}
		_navettes[g] = n
	var k := str(n["vers"])
	var l: Dictionary = tr.ligne("fer", k, str(r["stops"][k]["id"]))
	var e: Dictionary = tr.modele("fer", str(l["engin"]))
	var pts: PackedVector2Array = r["chemins"][k]
	if n.get("pts") != pts:
		n["pts"] = pts
		n["cumul"] = au_sol(pts)
	var rame: Array = tr.rame("fer", l)
	var bout: float = n["cumul"][-1]
	var debut := minf(longueur(rame), bout)
	if n["s"] < 0.0:
		n["s"] = debut
	if n["etape"] == 0:
		n["halte"] -= delta
		if n["halte"] <= 0.0:
			if tr.refus("fer", k, l, "t", bout - debut) == "":
				tr.partir("fer", k, l, "t", bout - debut)
				n["etape"] = 1
			else:                          # il reste à quai ; une autre ligne du groupe prend la voie
				n["halte"] = 2.0
				if noms.size() > 1:
					_navettes[g] = {"n": int(n["n"]) + 1}
	elif n["etape"] == 2:
		n["halte"] -= delta
		if n["halte"] <= 0.0:
			n["etape"] = 3
	else:
		var sens := 1.0 if n["etape"] == 1 else -1.0
		var reste: float = bout - n["s"] if sens > 0.0 else n["s"] - debut
		var frein := float(e["freine_u_s2"])
		var veut := minf(float(e["vitesse_u_s"]), sqrt(2.0 * frein * maxf(0.0, reste)) + 1.0)
		if _quelqu_un_devant(n, sens, longueur(rame)):
			veut = 0.0
		n["v"] = move_toward(n["v"], veut, frein * (2.5 if veut < n["v"] else 0.8) * delta)
		n["s"] += sens * minf(n["v"] * delta, reste)
		if reste < 0.6:
			n["v"] = 0.0
			n["halte"] = float(c["halte_s"])
			if sens > 0.0:
				tr.arriver("fer", k, l, "t")
				n["etape"] = 2
			else:                              # revenu en gare : au suivant
				tr.rentrer("fer", k, l, "t")
				n["etape"] = 0
				if noms.size() > 1:
					_navettes[g] = {"n": int(n["n"]) + 1}
				else:
					n["n"] = int(n["n"]) + 1
			rame = tr.rame("fer", l)
	n["long"] = longueur(rame)
	voulus["navette:%s:%s" % [g, k]] = {"pts": pts, "cumul": n["cumul"], "s": n["s"], "sens": 1.0, "v": n["v"], "rame": rame, "engin": e}


## Un train est sur cette traversée, ou va y passer (scripts/transport_routier.gd).
func passe_a(p: Vector2) -> bool:
	for t in _voulus.values():
		var long := longueur(t["rame"])
		for d in range(-60, int(long) + 90, 20):      # un peu devant lui, tout du long, un peu derrière
			if float(t["v"]) <= 0.5 and (d < -10 or d > long + 10):
				continue
			var s: float = float(t["s"]) - float(t["sens"]) * d
			if s >= 0.0 and s <= float(t["cumul"][-1]) and place(t["pts"], t["cumul"], s).distance_to(p) < 20.0:
				return true
	return false


static func longueur(rame: Array) -> float:
	return rame.reduce(func(s, w): return s + float(Donnees.trains["vehicules"][w.trim_prefix("-")]["long_u"]) + 3.0, 0.0)


## Le mécanicien arrête sa machine devant quelqu'un.
func _quelqu_un_devant(n: Dictionary, sens: float, long: float) -> bool:
	var ici: Vector2 = cite.partie.humain.position
	var tete: float = n["s"] if sens > 0.0 else n["s"] - long
	for d in [14.0, 32.0, 52.0, 74.0]:
		if place(n["pts"], n["cumul"], tete + sens * d).distance_to(ici) < 15.0:
			return true
	return false


## Un train de commerce, à l'aller ou au retour (scripts/convois.gd dit où il en est).
func _par_envoi(x: Dictionary, voulus: Dictionary) -> void:
	var convois: Node2D = cite.diplomatie.caravanes.convois
	var pts: PackedVector2Array = convois.trait_de(x)[0]
	if pts.size() < 3:
		return
	if not _cumuls.has(str(x["k"])):
		_cumuls[str(x["k"])] = au_sol(pts)
	var cumul: PackedFloat32Array = _cumuls[str(x["k"])]
	var part: float = float(convois.tete(x)[0]) / maxf(1.0, float(convois.trait_de(x)[1][-1]))
	var arrete: bool = convois.arrete(x)
	var e: Dictionary = _machine_de_commerce()
	var rame: Array = e["dessins"].duplicate()
	for i in int(x.get("chars", 1)):
		rame.append(_wagon_de_commerce(x))
	voulus["e%s" % str(x["k"])] = {"pts": pts, "cumul": cumul, "s": cumul[-1] * part, "sens": -1.0 if x.get("vient", false) else 1.0, "rame": rame, "engin": e,
		"v": 0.0 if arrete else cumul[-1] / maxf(1.0, float(x["d"]))}


## La plus récente des machines qui tirent des marchandises.
func _machine_de_commerce() -> Dictionary:
	var res: Dictionary = Donnees.transports["moyens"]["fer"]["engins"][0]
	for e in cite.transports.engins("fer"):
		if not e.has("seulement"):
			res = e
	return res


## Le wagon qui porte ce qu'on emmène : des troncs sur un plat, de la houille dans un tombereau.
func _wagon_de_commerce(x: Dictionary) -> String:
	var id := str(x.get("marche", {}).get("emporte", ""))
	for w in Donnees.transports["moyens"]["fer"]["wagons"]:
		if id in w.get("porte", []):
			return cite.transports.dessin(w, {"id": id})
	return str(conf()["train"]["marchandises"])


## Pose les voitures de chaque train, une par une, le long de sa ligne.
func _ranger(voulus: Dictionary) -> void:
	for k in _trains.keys():
		if not voulus.has(k):
			for w in _trains[k]:
				w.partir()
			_trains.erase(k)
			_allures.erase(k)
			_cumuls.erase(str(k).trim_prefix("e"))
	if voulus.is_empty():
		_vapeur.rien()
		return
	var vu: Vector2 = cite.carte.regard if cite.partie.vue_haute else cite.partie.humain.position
	var loin := float(conf()["train"]["autour_u"])
	for k in voulus:
		var v: Dictionary = voulus[k]
		var allure := clampf(float(v["v"]) / float(v["engin"]["vitesse_u_s"]), 0.0, 1.0)
		if allure > 0.0 and float(_allures.get(k, 1.0)) <= 0.0 and v["engin"].get("fumee", false):      # il quitte le quai
			Sons.moment("train_part", place(v["pts"], v["cumul"], v["s"]))
		_allures[k] = allure
		if not _trains.has(k):
			_trains[k] = []
		while _trains[k].size() > v["rame"].size():
			_trains[k].pop_back().partir()
		while _trains[k].size() < v["rame"].size():
			var w := Wagon.new()
			cite.carte.objets.add_child(w)
			_trains[k].append(w)
		var s: float = v["s"]
		for i in v["rame"].size():
			var w: Wagon = _trains[k][i]
			var qui := str(v["rame"][i])
			var tete_beche := qui.begins_with("-")
			qui = qui.trim_prefix("-")
			var long := float(Donnees.trains["vehicules"][qui]["long_u"])
			var ici: float = s - v["sens"] * long / 2.0
			s -= v["sens"] * (long + 3.0)
			var p := place(v["pts"], v["cumul"], ici)
			w.visible = ici > 0.0 and ici < v["cumul"][-1] and p.distance_to(vu) < loin
			if w.visible:
				var a := cap(v["pts"], v["cumul"], ici, long * 0.3) + (0.0 if (v["sens"] > 0.0) != tete_beche else PI)
				w.montrer(qui, p, a, ici * v["sens"] * (-1.0 if tete_beche else 1.0))
				if i == 0 and v["engin"].get("fumee", false):
					_vapeur.souffler(k, w, float(v["v"]))


## Les voitures qui roulent, à l'oreille (scripts/sons.gd) : allure (0 à 1) -> ses voitures à l'écran. Une machine
## électrique ou diesel ne souffle pas comme une locomotive à vapeur.
func en_marche(a_vapeur := true) -> Array:
	return _trains.keys().filter(func(k): return float(_allures.get(k, 0.0)) > 0.02 and _voulus.get(k, {}).get("engin", {}).get("fumee", false) == a_vapeur).map(func(k): return [float(_allures[k]), _trains[k], _voulus[k]["engin"]])


# ------------------------------------------------------------------ commercer par le rail
## Le moyen « fer » de scripts/caravanes.gd.
class Porteur extends Node:
	var voies: Node2D = null

	func conf() -> Dictionary:
		return Donnees.cite["voie_ferree"]

	func propose(voisin: String) -> bool:
		return voies.connue() and voies.reseau()["chemins"].has(voisin)

	func itineraire(voisin: String) -> Dictionary:
		var pts: PackedVector2Array = voies.reseau()["chemins"].get(voisin, PackedVector2Array())
		var l := 0.0
		for i in range(1, pts.size()):
			l += pts[i].distance_to(pts[i - 1])
		return {"etat": "aucun" if pts.is_empty() else "pret", "pts": pts, "longueur": l, "gues": []}

	func refus(voisin: String) -> String:
		return "" if propose(voisin) else str(conf()["textes"]["a_relier"])

	## Aucune armée ne nous attaque par notre propre ligne.
	func peut_venir(_voisin: String) -> bool:
		return false

	func peut_visiter(voisin: String) -> bool:
		return propose(voisin)

	func vitesse(_o := {}) -> float:
		return float(conf()["train"]["commerce_u_s"])

	func charge(n: int) -> int:
		return int(n * float(conf()["train"]["charge"]) * voies.cite.apport("caravane"))

	func nombre_max() -> int:
		return int(conf()["train"]["wagons_max"])

	func troupe_max() -> int:
		return voies.cite.diplomatie.au_camp()

	func equiper(_voisin: String, _o: Dictionary) -> Dictionary:
		return {}

	func charge_de_visite() -> int:
		return charge(2)

	func force(_x: Dictionary) -> float:
		return 0.0

	func force_pour(_n: int) -> float:
		return 0.0

	func montrer(envois: Array) -> void:
		voies._envois = envois


# ------------------------------------------------------------------ un poteau et ses fils jusqu'au précédent
class Poteau extends Node2D:
	var vers: Poteau = null

	func _draw() -> void:
		var c: Dictionary = Donnees.cite["voie_ferree"]["telegraphe"]
		var t := Donnees.texture_du_monde(str(c["dessin"]))
		var e := float(Donnees.ECHELLE_ART)
		draw_texture_rect(t, Rect2(Vector2(-t.get_width() / 2.0, 2.0 * e - t.get_height()) / e, Vector2(t.get_size()) / e), false)
		if vers == null or not is_instance_valid(vers):
			return
		for f in c["fils_u"]:
			var a := Vector2(float(f[0]), float(f[1]))
			var b := vers.position - position + a
			var ligne := PackedVector2Array()
			for i in 13:
				var k := i / 12.0
				ligne.append(a.lerp(b, k) + Vector2(0, float(c["fleche_u"]) * 4.0 * k * (1.0 - k)))
			draw_polyline(ligne, Donnees.couleur(str(c["couleur"])), 0.5)


# ------------------------------------------------------------------ une voiture sur ses rails
class Wagon extends Node2D:
	var _planche: Texture2D = null
	var _case: Array = []
	var _gauche := false
	var a := 0.0
	var _long := 40.0
	var qui := ""
	var large := 8.0                       # demi-largeur de son ombre
	var serre := 0.0                       # ce dont il s'est déjà rangé pour en croiser un autre
	var roule := 0.0                       # le chemin fait par ses roues (vue 3D)

	func _init() -> void:
		modulate.a = 0.0

	func _ready() -> void:
		create_tween().tween_property(self, "modulate:a", 1.0, 0.8)

	## qui : le véhicule ; angle au sol ; s : le chemin fait, qui tourne les roues.
	func montrer(quoi: String, p: Vector2, angle: float, s: float) -> void:
		qui = quoi
		roule = s
		position = p
		a = wrapf(angle, -PI, PI)
		var d: Dictionary = Donnees.trains["vehicules"][qui]
		_long = float(d["long_u"])
		var g := cos(a) < -0.001
		var b := wrapf(PI - a, -PI, PI) if g else a
		var caps: Array = d["caps"][posmod(int(s / float(Donnees.trains["tour_u"]) * d["caps"].size()), d["caps"].size())]
		var n := caps.size() - 1
		var c: Array = caps[clampi(roundi((b + PI / 2.0) / PI * n), 0, n)]
		var t := Donnees.texture_du_monde(str(d["planche"]))
		if c != _case or g != _gauche or t != _planche:
			_case = c
			_gauche = g
			_planche = t
			queue_redraw()

	## La bouche de la cheminée d'une locomotive.
	func cheminee() -> Vector2:
		var c: Array = Donnees.cite["voie_ferree"]["train"]["cheminee_u"]
		return position + Vector2(cos(a) * float(c[0]), sin(a) * float(c[0]) * KY - float(c[1]))

	func partir() -> void:
		var t := create_tween()
		t.tween_property(self, "modulate:a", 0.0, 0.8)
		t.tween_callback(queue_free)

	func _draw() -> void:
		if _case.is_empty():
			return
		var e := float(Donnees.ECHELLE_ART)
		var o := Donnees.couleur("nuit_1")                 # le dessous, dans l'ombre
		o.a = 0.34
		var v := Vector2.from_angle(a)
		var q := v.orthogonal() * large
		var ombre := PackedVector2Array()
		for u in [v * _long * 0.5 + q, v * _long * 0.5 - q, v * _long * -0.5 - q, v * _long * -0.5 + q]:
			ombre.append(Vector2(u.x, u.y * KY) + Vector2(1.5, 1.0))
		draw_colored_polygon(ombre, o)
		if _gauche:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
		draw_texture_rect_region(_planche, Rect2(Vector2(_case[4], _case[5]) / e, Vector2(_case[2], _case[3]) / e), Rect2(Vector2(_case[0], _case[1]) / e, Vector2(_case[2], _case[3]) / e))


# ------------------------------------------------------------------ la vapeur
class Vapeur extends Node2D:
	var _bouffees: Array = []              # [place, âge, dérive]
	var _prochaine: Dictionary = {}
	var _n := 0

	func _init() -> void:
		z_as_relative = false
		z_index = 6

	func rien() -> void:
		if not _bouffees.is_empty():
			_avancer(get_process_delta_time())

	func souffler(k: String, w: Node2D, vitesse: float) -> void:
		var delta := get_process_delta_time()
		_avancer(delta)
		_prochaine[k] = float(_prochaine.get(k, 0.0)) - delta
		if _prochaine[k] <= 0.0:
			var c: Dictionary = Donnees.cite["voie_ferree"]["train"]
			_prochaine[k] = lerpf(float(c["bouffee_s"][0]), float(c["bouffee_s"][1]), clampf(vitesse / float(c["vitesse_u_s"]), 0.0, 1.0))
			_n += 1
			_bouffees.append([w.cheminee(), 0.0, Vector2(4.0 + (_n * 7) % 5, -13.0 - (_n * 5) % 6)])

	func _avancer(delta: float) -> void:
		var vie := float(Donnees.cite["voie_ferree"]["train"]["bouffee_vie_s"])
		for b in _bouffees:
			b[1] += delta
			b[0] += b[2] * delta * (1.0 - 0.6 * b[1] / vie)
		_bouffees = _bouffees.filter(func(b): return b[1] < vie)
		queue_redraw()

	func _draw() -> void:
		var c: Dictionary = Donnees.trains["vapeur"]
		var e := float(Donnees.ECHELLE_ART)
		var cote := float(c["case"]) / e
		var t := Donnees.texture_du_monde(str(c["planche"]))
		var vie := float(Donnees.cite["voie_ferree"]["train"]["bouffee_vie_s"])
		for b in _bouffees:
			var i := mini(int(c["images"]) - 1, int(b[1] / vie * int(c["images"])))
			draw_texture_rect_region(t, Rect2(((b[0] - Vector2.ONE * cote / 2.0) * e).round() / e, Vector2.ONE * cote), Rect2(Vector2(i * cote, 0), Vector2.ONE * cote), Color(1, 1, 1, 0.9))
