extends Node2D
## Les camions et les bus (Axel, 01/01/2027 : « des gares routières pour le transport en camion ou en bus ») : ils
## partent d'une gare routière, suivent les routes et les rues que le joueur a tracées, vont à un arrêt (mine,
## fourneau, puits, quai de marchandises, voisin) et reviennent par l'autre côté de la chaussée. Les bus font le
## tour des arrêts de bus. Ce qu'ils portent est compté par scripts/transports.gd ; réglages : data/transports.json
## « route » ; dessins : outils/assets_vehicules.py. Rien n'est gardé ici : tout repart du dépôt.

const Voies := preload("res://scripts/voies_ferrees.gd")
const KY := 0.78

var cite: Node2D = null
var _reseau: Dictionary = {}           # {"tours" : {clé : tour}, "stops" : {clé : sorte}}
var _empreinte := 0
var _flotte: Dictionary = {}           # "clé:rang" -> {"k", "i", "s", "v", "etape" (0 au dépôt, 1 en route, 2 à l'arrêt), "halte", "but", "attend", "w"}
var _verif := 0.0


func configurer(c: Node2D) -> void:
	cite = c


func conf() -> Dictionary:
	return Donnees.transports["moyens"]["route"]


func connue() -> bool:
	return Technologies.etat(str(conf()["technologie"])) == Technologies.MAITRISEE


# ------------------------------------------------------------------ où l'on peut aller
## Les lieux desservis : {clé : {"id", "p"}}, et les dépôts [points].
func _lieux() -> Dictionary:
	var res := {"depots": [], "arrets": {}}
	for o in cite.carte.places:
		if is_instance_valid(o) and o.chantier.is_empty():
			if o.def["id"] == conf()["depart"]:
				res["depots"].append(o.position)
			elif o.def["id"] in conf()["arrets"]:
				res["arrets"][Transports.cle_de(o)] = {"id": str(o.def["id"]), "p": o.position}
	var v: Dictionary = cite.diplomatie.voisins()
	for k in v:
		res["arrets"][k] = {"id": "voisin", "p": Vector2(float(v[k]["x"]), float(v[k]["y"]))}
	return res


## Refait seulement quand une route, une rue ou un arrêt change.
func reseau() -> Dictionary:
	if not connue():
		return {"tours": {}, "stops": {}}
	var lieux := _lieux()
	var traits := _chaussees()
	var e := hash([lieux, traits.map(func(t): return [t["k"], t["pts"].size()])])
	if e != _empreinte or _reseau.is_empty():
		_empreinte = e
		var avant: Dictionary = _reseau.get("tours", {})
		_reseau = {"tours": {}, "stops": {}} if lieux["depots"].is_empty() or traits.is_empty() else _lire(lieux, traits)
		for cle in _flotte.keys():        # seuls repartent du dépôt ceux dont la route a changé
			var k: String = _flotte[cle]["k"]
			if not _reseau["tours"].has(k) or _reseau["tours"][k]["pts"] != avant.get(k, {}).get("pts"):
				_rentrer_au_depot(cle)
	return _reseau


func desservis() -> Dictionary:
	return reseau()["stops"]


func longueur_de(k: String) -> float:
	return float(reseau()["tours"][k]["fin"]) / 2.0 if reseau()["tours"].has(k) else 0.0


func en_service() -> bool:
	return not desservis().is_empty()


## Les routes finies et les rues bordées de maisons.
func _chaussees() -> Array:
	var res := []
	for r in cite.routes.toutes():
		if cite.routes.finie(r):
			res.append({"k": int(r["k"]), "pts": cite.trait_de(r)})
	for q in Etat.cite.get("quartiers", []):
		if cite.quartier(q["t"]).get("rue", false):
			res.append({"k": int(q["k"]), "pts": cite.trait_de(q)})
	return res.filter(func(t): return t["pts"].size() > 1)


func _lire(lieux: Dictionary, traits: Array) -> Dictionary:
	var c := conf()
	var g := AStar2D.new()
	var cases := {}                        # case de 24 unités -> numéros des points
	var bouts := []
	var n := 0
	for t in traits:
		var pts: PackedVector2Array = t["pts"]
		for i in pts.size():
			g.add_point(n + i, pts[i])
			cases.get_or_add(Vector2i((pts[i] / 24.0).floor()), []).append([n + i, int(t["k"])])
			if i > 0:
				g.connect_points(n + i, n + i - 1)
		bouts.append_array([[n, int(t["k"])], [n + pts.size() - 1, int(t["k"])]])
		n += pts.size()
	# un carrefour : le bout d'une route au contact d'une autre, ou deux routes qui se croisent
	var joindre := func(i: int, k: int, r: float):
		var p := g.get_point_position(i)
		var b := Vector2i((p / 24.0).floor())
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for a in cases.get(b + Vector2i(dx, dy), []):
					if a[1] != k and p.distance_to(g.get_point_position(a[0])) < r:
						g.connect_points(i, a[0])
	for b in bouts:
		joindre.call(b[0], b[1], float(c["jonction_u"]))
	for b in cases:
		for a in cases[b]:
			joindre.call(a[0], a[1], 9.0)
	_contourner_le_feu(g, n)
	var poser := func(p: Vector2, r: float) -> int:
		var i := g.get_closest_point(p)
		return i if g.get_point_position(i).distance_to(p) <= r else -1
	var depots := []
	for p in lieux["depots"]:
		var i: int = poser.call(p, float(c["accroche_u"]))
		if i >= 0:
			depots.append(i)
	var res := {"tours": {}, "stops": {}}
	var bus := []
	for k in lieux["arrets"]:
		var a: Dictionary = lieux["arrets"][k]
		var i: int = poser.call(a["p"], float(c["village_u" if a["id"] == "voisin" else "accroche_u"]))
		if i < 0:
			continue
		if a["id"] == "arret_bus":
			bus.append(i)
			continue
		var mieux := PackedVector2Array()
		for d in depots:
			var pts := g.get_point_path(d, i)
			if pts.size() > 3 and (mieux.is_empty() or pts.size() < mieux.size()):
				mieux = pts
		if not mieux.is_empty():
			res["tours"][k] = _tour([mieux])
			res["stops"][k] = a["id"]
	var ronde := _ronde(g, depots, bus)
	if ronde.size() > 2:                     # un bus va au moins d'un arrêt à un autre
		res["tours"]["bus"] = _tour(ronde)
		res["stops"]["bus"] = "arret_bus"
	return res


## Autour du feu, une petite place : les routes qui y mènent se rejoignent.
func _contourner_le_feu(g: AStar2D, n: int) -> void:
	var feu: Vector2 = cite.centre()
	var proches := []
	for i in g.get_point_ids():
		if g.get_point_position(i).distance_to(feu) < 46.0:
			proches.append(i)
	if proches.size() < 2:
		return
	for j in 12:
		g.add_point(n + j, feu + Vector2.from_angle(j * TAU / 12.0) * Vector2(34.0, 30.0))
	for j in 12:
		g.connect_points(n + j, n + (j + 1) % 12)
		for i in proches:
			if g.get_point_position(i).distance_to(g.get_point_position(n + j)) < 20.0:
				g.connect_points(n + j, i)


## Le tour des bus : du dépôt à l'arrêt le plus proche, puis au suivant le plus proche, et retour au dépôt.
func _ronde(g: AStar2D, depots: Array, bus: Array) -> Array:
	for d in depots:
		var ou: int = d
		var reste := bus.duplicate()
		var parts := []
		while not reste.is_empty():
			var mieux := PackedVector2Array()
			var qui := -1
			for b in reste:
				var pts := g.get_point_path(ou, b)
				if not pts.is_empty() and (qui < 0 or pts.size() < mieux.size()):
					mieux = pts
					qui = b
			if qui < 0:
				break
			reste.erase(qui)
			if mieux.size() > 1:
				parts.append(mieux)
				ou = qui
			elif parts.is_empty():             # l'arrêt est devant la gare routière
				continue
		if parts.size() > 1 or parts.size() == 1 and bus.size() > 1:
			parts.append(g.get_point_path(ou, d))
			return parts.filter(func(p): return p.size() > 1)
	return []


## La boucle que suit un véhicule, à droite de la chaussée : {"pts", "cumul", "arrets" : [distances], "terre"}.
## parts : les chemins successifs, chacun finissant à un arrêt ; un seul : l'aller, le retour se fait en face.
func _tour(parts: Array) -> Dictionary:
	var suite := parts.duplicate()
	if parts.size() == 1:
		var retour: PackedVector2Array = parts[0].duplicate()
		retour.reverse()
		suite.append(retour)
	var voie := float(conf()["voie_u"])
	var pts := PackedVector2Array()
	var marques := []
	for p in suite:
		var fil := _adoucir(p)
		var a_droite := PackedVector2Array()
		for i in fil.size():
			var d := (fil[mini(i + 1, fil.size() - 1)] - fil[maxi(i - 1, 0)]).normalized()
			a_droite.append(fil[i] + Vector2(-d.y, d.x) * voie)
		if not pts.is_empty():
			pts.append_array(_demi_tour(pts, a_droite))
		pts.append_array(a_droite)
		marques.append(pts.size() - 1)
	pts.append_array(_demi_tour(pts, pts.slice(0, 2)))
	pts.append(pts[0])
	var cumul := Voies.au_sol(pts)
	return {"pts": pts, "cumul": cumul, "arrets": marques.slice(0, -1).map(func(i): return cumul[i]), "fin": cumul[marques[-1]]}


static func _adoucir(p: PackedVector2Array) -> PackedVector2Array:
	var pts := p.duplicate()
	for tour in 3:
		var doux := pts.duplicate()
		for i in range(1, pts.size() - 1):
			doux[i] = (pts[i - 1] + pts[i] * 2.0 + pts[i + 1]) / 4.0
		pts = doux
	return pts


## Au bout de la route, une petite boucle pour repartir dans l'autre sens, si la place est libre ; sinon sur place.
func _demi_tour(avant: PackedVector2Array, apres: PackedVector2Array) -> PackedVector2Array:
	var a := avant[-1]
	var b := apres[0]
	var d := (a - avant[maxi(0, avant.size() - 2)]).normalized()
	var e := (apres[mini(1, apres.size() - 1)] - b).normalized()
	if d.dot(e) > -0.3:                       # il continue presque tout droit
		return PackedVector2Array()
	for long in [30.0, 20.0, 10.0]:
		var res := PackedVector2Array()
		var libre := true
		for i in range(1, 12):
			var t := i / 12.0
			# une poire : il s'écarte, tourne et revient dans sa voie
			var p := a.bezier_interpolate(a + d * long * 1.5 - (b - a) * 1.2, b + d * long * 1.5 + (b - a) * 1.2, b, t)
			res.append(p)
			libre = libre and not cite.carte.eau_bloque(p) and not cite.bloque(p, 5.0)
		if libre or long == 10.0:
			return res
	return PackedVector2Array()


# ------------------------------------------------------------------ rouler
func _process(delta: float) -> void:
	if cite.carte == null or not cite.existe() or cite.partie.humain == null or not connue():
		for cle in _flotte.keys():
			_rentrer_au_depot(cle)
		return
	var r := reseau()
	var tr: Node = cite.transports
	var voulus := {}
	for k in r["tours"]:
		var l: Dictionary = tr.ligne("route", k, str(r["stops"][k]))
		if k == "bus" and not Etat.invite:
			l["arrets"] = r["tours"][k]["arrets"].size()
		for i in l["wagons"].size():
			var cle := "%s:%d" % [k, i]
			voulus[cle] = true
			if not _flotte.has(cle):
				_flotte[cle] = {"k": k, "i": i, "s": 0.0, "v": 0.0, "etape": 0, "halte": 1.0 + i * 3.0, "but": 0, "attend": 0.0, "w": null}
			_conduire(_flotte[cle], r["tours"][k], l, delta)
	for cle in _flotte.keys():
		if not voulus.has(cle):
			_rentrer_au_depot(cle)


func _modele(l: Dictionary, i: int) -> Dictionary:
	return cite.transports.modele("route", str(l["wagons"][i]))


func _conduire(x: Dictionary, t: Dictionary, l: Dictionary, delta: float) -> void:
	var c := conf()
	var tr: Node = cite.transports
	var convoi := str(x["i"])
	var fin: float = t["fin"]
	if x["etape"] == 0:
		x["halte"] -= delta
		if x["halte"] > 0.0:
			return
		if not _sortie_libre(t, x):
			x["halte"] = 0.5
			return
		if tr.refus("route", x["k"], l, convoi, fin / 2.0) != "":
			x["halte"] = 2.0
			return
		tr.partir("route", x["k"], l, convoi, fin / 2.0)
		x.merge({"etape": 1, "s": 0.0, "v": 0.0, "but": 0, "attend": 0.0}, true)
		x["w"] = Voies.Wagon.new()
		x["w"].large = 6.5
		cite.carte.objets.add_child(x["w"])
	elif x["etape"] == 2:
		x["halte"] -= delta
		if x["halte"] <= 0.0 and _on_vient(x, t):
			x["halte"] = 0.4
		elif x["halte"] <= 0.0:
			x["etape"] = 1
			x["but"] = int(x["but"]) + 1
	else:
		var but: float = t["arrets"][x["but"]] if int(x["but"]) < t["arrets"].size() else fin
		var reste: float = but - x["s"]
		var frein := float(c["freine_u_s2"])
		var ici: Vector2 = x["w"].position
		var allure := float(c["vitesse_u_s"]) * (1.0 if cite.routes.sur_les_dalles(ici) or cite.dans_un_quartier(ici) else float(c["terre"]))
		var veut := minf(allure, sqrt(2.0 * frein * maxf(0.0, reste)) + 1.0)
		var devant := _ce_qui_barre(x, t)
		if devant == "":
			x["attend"] = maxf(0.0, float(x["attend"]) - delta * 2.0)
		else:
			# quelqu'un devant : il attend ; deux camions face à face finissent par se croiser au pas
			x["attend"] = float(x["attend"]) + delta
			var patience: float = float(c["patience_s"]) * (4.0 if devant == "travers" else 1.0)
			veut = 12.0 if devant in ["vehicule", "travers"] and float(x["attend"]) > patience else 0.0
		x["v"] = move_toward(x["v"], veut, frein * (2.2 if veut < x["v"] else 0.6) * delta)
		x["s"] += minf(x["v"] * delta, reste)
		if reste < 0.6:
			x["v"] = 0.0
			if int(x["but"]) < t["arrets"].size():
				x["etape"] = 2
				x["halte"] = float(c["halte_s"])
				tr.arriver("route", x["k"], l, convoi)
			else:
				tr.rentrer("route", x["k"], l, convoi)
				x["w"].partir()
				x.merge({"etape": 0, "w": null, "halte": float(c["halte_s"])}, true)
				return
	if x["w"] == null:
		return
	var bord: Array = l["bord"].get(convoi, [])
	var m := _modele(l, x["i"])
	var vu: Vector2 = cite.carte.regard if cite.partie.vue_haute else cite.partie.humain.position
	var p: Vector2 = Voies.place(t["pts"], t["cumul"], x["s"])
	x["w"].visible = p.distance_to(vu) < float(c["autour_u"])
	# la caisse vire moins vite que ses roues avant
	var cap: float = Voies.cap(t["pts"], t["cumul"], x["s"], 10.0)
	x["cap"] = rotate_toward(float(x.get("cap", cap)) if x.has("cap") and x["s"] > 1.0 else cap, cap, maxf(0.02, float(x["v"]) * 0.09) * delta)
	# deux véhicules qui se croisent se serrent chacun sur leur bas-côté, sans se frôler
	var serre := 0.0
	for y in _flotte.values():
		if y != x and y["w"] != null and y["w"].position.distance_to(p) < 110.0 and Vector2.from_angle(y["w"].a).dot(Vector2.from_angle(x["cap"])) < 0.3:
			serre = float(c["croise_u"])
	x["serre"] = move_toward(float(x.get("serre", 0.0)), serre, float(x["v"]) * 0.14 * delta)
	p += Vector2(-sin(x["cap"]), cos(x["cap"]) * KY) * float(x["serre"])
	x["p"] = p
	x["w"].serre = x["serre"]
	x["w"].montrer(Transports.dessin(m, bord[0] if not bord.is_empty() else {}), p, x["cap"], x["s"])


func _rentrer_au_depot(cle: String) -> void:
	var w = _flotte[cle]["w"]
	if w != null and is_instance_valid(w):
		w.partir()
	_flotte.erase(cle)


## Les véhicules de cette ligne repartent du dépôt : on vient d'en changer.
func oublier(k: String) -> void:
	for cle in _flotte.keys():
		if _flotte[cle]["k"] == k:
			_rentrer_au_depot(cle)


func _sortie_libre(t: Dictionary, x: Dictionary) -> bool:
	return not _flotte.values().any(func(y): return y != x and y["w"] != null and y["w"].position.distance_to(t["pts"][0]) < float(conf()["ecart_u"]) + y["w"]._long / 2.0)


## Avant de faire demi-tour au milieu de la route, il laisse passer qui arrive en face.
func _on_vient(x: Dictionary, t: Dictionary) -> bool:
	var s := fmod(float(x["s"]) + 70.0, float(t["cumul"][-1]))
	var la: Vector2 = Voies.place(t["pts"], t["cumul"], s)
	var cap := Vector2.from_angle(Voies.cap(t["pts"], t["cumul"], s, 10.0))
	if cap.dot(Vector2.from_angle(x["w"].a)) > 0.0:
		return false
	return _flotte.values().any(func(y):
		if y == x or y["w"] == null or y["etape"] != 1 or float(y["v"]) < 5.0:
			return false
		var d: Vector2 = (la - y["w"].position) / Vector2(1, KY)
		return d.dot(cap) > -50.0 and d.dot(cap) < 190.0 and absf(d.dot(cap.orthogonal())) < 45.0 and cap.dot(Vector2.from_angle(y["w"].a)) > 0.5)


## Qui est devant ce véhicule : « train » à un passage à niveau, « passant », « vehicule », ou "".
func _ce_qui_barre(x: Dictionary, t: Dictionary) -> String:
	var ici: Vector2 = x["w"].position
	var long: float = x["w"]._long
	var nez := PackedVector2Array()
	for d in [10.0, 22.0, 34.0]:
		nez.append(Voies.place(t["pts"], t["cumul"], x["s"] + long / 2.0 + d))
	if nez[0].distance_to(t["pts"][-1]) < 2.0:      # il rentre au dépôt
		return ""
	var h: Vector2 = cite.partie.humain.position
	for p in nez:
		if p.distance_to(h) < 11.0:
			return "passant"
	for y in _flotte.values():
		if y != x and y["w"] != null:
			var q: Vector2 = y["w"].position
			if q.distance_to(ici) < long + 60.0:
				for p in nez:
					var d := (p - q) / Vector2(1, KY)
					var v := Vector2.from_angle(y["w"].a)
					if absf(d.dot(v)) < float(y["w"]._long) / 2.0 + 3.0 and absf(d.dot(v.orthogonal())) < 7.0:
						# dans le même sens, il attend son tour : on ne se double pas ; en face, ils se croisent au pas ; en travers, il laisse finir la manœuvre
						var sens := v.dot(Vector2.from_angle(x["w"].a))
						return "file" if sens > 0.4 else ("vehicule" if sens < -0.7 else "travers")
	if float(x["attend"]) < float(conf()["patience_s"]):
		for q in cite.passants():
			if q.position.distance_to(nez[0]) < 10.0 or q.position.distance_to(nez[1]) < 9.0:
				return "passant"
	if not cite.voies._voulus.is_empty() and not _sur_la_voie(ici):
		for p in nez:
			if cite.voies.passe_a(p):
				return "train"
	return ""


## Déjà engagé sur les rails : il finit de passer.
func _sur_la_voie(p: Vector2) -> bool:
	return not cite.voies.sous(p).is_empty()


# ------------------------------------------------------------------ pour les autres
## Les véhicules qui roulent, à l'oreille (scripts/sons.gd).
func en_marche() -> Array:
	return _flotte.values().filter(func(x): return x["w"] != null and is_instance_valid(x["w"]) and x["w"].visible and float(x["v"]) > 2.0).map(func(x): return x["w"])


## De quel côté se ranger quand un véhicule arrive sur ce piéton, ou ZERO (scripts/passant.gd).
func se_ranger(p: Vector2) -> Vector2:
	for x in _flotte.values():
		if x["w"] == null or not is_instance_valid(x["w"]):
			continue
		var d: Vector2 = (p - x["w"].position) / Vector2(1, KY)
		if d.length() > 70.0:
			continue
		var v := Vector2.from_angle(x["w"].a)
		var cote := v.orthogonal()
		if d.dot(v) > -float(x["w"]._long) / 2.0 - 4.0 and absf(d.dot(cote)) < 12.0:
			return cote * (1.0 if d.dot(cote) >= 0.0 else -1.0)
	return Vector2.ZERO
