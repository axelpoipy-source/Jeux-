extends Node2D
## Le monde vivant (demande d'Axel du 21/12) : une fois le premier feu de la tribu allumé, d'autres
## tribus s'installent peu à peu dans le monde, rares au début puis de plus en plus nombreuses.
## Chacune grandit avec les savoirs du joueur, jamais d'un coup : quand le joueur maîtrise un savoir,
## chaque voisin atteint le palier correspondant (data/monde_vivant.json « paliers ») après un délai
## qui lui est propre. Les huttes deviennent des maisons, le campement un hameau, un village, une
## ville ; les ouvriers voisins abattent les arbres avec l'outil de leur temps ; des routes se tracent
## entre les villages et des marchands y vont et viennent.
##
## Tout découle de la graine, des dates de maîtrise des savoirs et de l'heure du jeu : seules ces
## dates (et l'instant de l'éveil) sont sauvegardées. Un établissement ne change jamais sous les yeux
## du joueur : il se refait quand il est hors de vue.

const Habitant := preload("res://scripts/habitant_carte.gd")
const ScriptCarte := preload("res://scripts/carte.gd")

var carte: Node = null
var eveil := 0.0                 # temps de jeu du premier feu de la tribu
var eveille := false             # faux : le monde est encore désert (seuls les rares nomades)
var maitrises: Dictionary = {}   # savoir -> temps de jeu de sa maîtrise
var _vus: Dictionary = {}        # établissement -> stade déjà annoncé au joueur
var _sites: Dictionary = {}      # territoire (Vector2i) -> établissement possible ({} : aucun)
var _construits: Dictionary = {} # clé d'établissement -> {"sig", "noeuds", "zones", "stade"}
var noeuds: Array = []           # tout ce que le monde vivant a posé (vu par carte._tous)
var murs: Array = []             # leurs palissades, à part : seule scripts/enceinte.gd s'en occupe
var _zones: Dictionary = {}      # morceau -> [[position, rayon]] : places prises par les bâtiments
var _routes_dessin: Node2D = null
var routes_connues: Array = []       # routes à la dernière mise à jour (la carte du monde les retient)
var _routes_points: Dictionary = {} # clé de route -> points candidats (sans l'eau), calculés une fois
var _routes_bloquees: Dictionary = {}
var _convois: Dictionary = {}    # clé de convoi -> [noeuds]
var _t := 0.0
var _budget := 1 << 30           # établissements encore calculables à cette mise à jour (étalé)
var _dernier_dessin := Vector2(INF, INF)
var _t_dessin := 0.0


func conf() -> Dictionary:
	return Donnees.monde_vivant


func configurer(k: Node) -> void:
	carte = k
	_routes_dessin = ScriptCarte.Sentiers.new()
	_routes_dessin.z_as_relative = false
	_routes_dessin.z_index = -7
	carte.add_child(_routes_dessin)
	if carte.cycle:
		_routes_dessin.material = carte.cycle.materiau_saison
	Technologies.technologie_maitrisee.connect(_sur_maitrise)


func _sur_maitrise(id: String) -> void:
	if not maitrises.has(id):
		maitrises[id] = Etat.temps_jeu


func jour_s() -> float:
	return float(Donnees.population.get("tribu", {}).get("duree_jour_s", 360.0))


## Le monde s'éveille au premier feu de la tribu : avant, l'humanité n'est faite que de rares nomades.
func _eveiller(t: float) -> void:
	eveil = t
	eveille = true
	_nb_dates = -1
	for tch in Donnees.technologies:
		var id: String = tch["id"]
		if Technologies.etat(id) == Technologies.MAITRISEE and not maitrises.has(id):
			maitrises[id] = t


func _process(delta: float) -> void:
	if carte == null or conf().is_empty():
		return
	if not _murs_dus.is_empty():
		_planter()
	_t += delta
	if _t < 1.0:
		return
	_t = 0.0
	if not eveille:
		var f := _feu()
		if f == null:
			return
		_eveiller(Etat.temps_jeu)
	maj()


func _feu() -> Node:
	var id := str(conf().get("eveil_objet", "feu_tribu"))
	for o in carte.places:
		if is_instance_valid(o) and o.def.get("id", "") == id:
			return o
	return null


# ------------------------------------------------------------------ apparition au fil du temps
var _dates: Array = []           # dates de maîtrise triées (recalculées quand une date change)
var _nb_dates := -1
var _apparitions: Dictionary = {} # établissement -> instant d'apparition (gardé : il ne change plus)


## À appeler quand une date de maîtrise a changé sans qu'un savoir soit ajouté (tests).
func invalider() -> void:
	_nb_dates = -1


func _dates_triees() -> Array:
	if _nb_dates != maitrises.size():
		_dates = []
		for id in maitrises:
			_dates.append(maxf(float(maitrises[id]), eveil))
		_dates.sort()
		_nb_dates = maitrises.size()
		_apparitions.clear()
	return _dates


## Nombre de savoirs maîtrisés à l'instant t (ceux d'avant l'éveil comptent dès l'éveil).
func _savoirs_a(t: float) -> int:
	return _dates_triees().bsearch(t, false)


## Part des territoires habités à l'instant t (data « apparition »).
func part(t: float) -> float:
	if not eveille or t < eveil:
		return 0.0
	var a: Dictionary = conf().get("apparition", {})
	var p := float(a.get("depart", 0.1)) + float(a.get("par_savoir", 0.01)) * _savoirs_a(t) \
		+ float(a.get("par_jour", 0.01)) * (t - eveil) / jour_s()
	return minf(p, float(a.get("max", 0.9)))


## Premier instant où la part atteint u (un territoire de rang u s'habite alors), ou INF.
func instant_apparition(u: float, maintenant: float) -> float:
	if not eveille or part(maintenant) < u:
		return INF
	var a: Dictionary = conf().get("apparition", {})
	var bornes: Array = [eveil]
	for tm in _dates_triees():
		if tm > eveil and tm <= maintenant:
			bornes.append(tm)
	bornes.append(maintenant)
	var pj := float(a.get("par_jour", 0.01)) / jour_s()
	for i in bornes.size() - 1:
		var t0: float = bornes[i]
		var t1: float = bornes[i + 1]
		if part(t0) >= u:
			return t0
		if pj > 0.0:
			var base := float(a.get("depart", 0.1)) + float(a.get("par_savoir", 0.01)) * _savoirs_a(t0)
			var ts := eveil + (u - base) / pj
			if ts >= t0 and ts <= t1:
				return ts
	return maintenant


## Instant d'apparition de l'établissement s (gardé une fois connu : le passé ne change plus).
func _apparition(s: Dictionary, t: float) -> float:
	_dates_triees()
	var c: String = s["cle"]
	if _apparitions.has(c) and float(_apparitions[c]) <= t:
		return _apparitions[c]
	var t0 := instant_apparition(float(s["u"]), t)
	if t0 <= t:
		_apparitions[c] = t0
	return t0


# ------------------------------------------------------------------ établissements possibles
func taille_territoire() -> float:
	return float(conf().get("territoire_morceaux", 5)) * carte.n * carte.case_u


## Terre habitable : pas d'eau, biome permis (une seule case lue : le calcul reste léger).
func _habitable(p: Vector2) -> bool:
	var s: Array = carte.sommet(roundi(p.x / carte.case_u), roundi(p.y / carte.case_u))
	return s[1] == 0 and s[2] in conf().get("biomes", [])


## L'établissement possible du territoire tt (tiré de la graine, gardé) : {} s'il n'y a pas de place.
func site(tt: Vector2i) -> Dictionary:
	if _sites.has(tt):
		return _sites[tt]
	if _budget <= 0:
		return {}       # calculé à une prochaine mise à jour : le jeu ne saccade pas
	_budget -= 1
	var res := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, "monde_vivant", tt.x, tt.y])
	var u := rng.randf()
	var importance := rng.randf()
	var cote := taille_territoire()
	var pl: Dictionary = conf().get("places", {})
	var dmin: Dictionary = conf().get("distance_min_u", {})
	var origine := Vector2(tt) * cote
	for essai in int(pl.get("essais_centre", 12)):
		var c := origine + Vector2(rng.randf_range(0.2, 0.8), rng.randf_range(0.2, 0.8)) * cote
		c = c.round()
		if c.distance_to(carte.gen.depart) < float(dmin.get("depart", 900)):
			continue
		var degage := true
		for d in [Vector2.ZERO, Vector2(90, 0), Vector2(-90, 0), Vector2(0, 70), Vector2(0, -70)]:
			if not _habitable(c + d):
				degage = false
				break
		if not degage:
			continue
		var places := _places_autour(c, rng)
		if places.size() < 8:
			continue
		res = {"cle": "%d:%d" % [tt.x, tt.y], "territoire": tt, "centre": c, "u": u,
			"importance": importance, "places": places, "biome": carte.biome_a(c)}
		break
	_sites[tt] = res
	return res


## Places des bâtiments autour du feu central, anneau par anneau, du plus près au plus loin.
func _places_autour(c: Vector2, rng: RandomNumberGenerator) -> Array:
	var pl: Dictionary = conf().get("places", {})
	var voulu := int(pl.get("nombre", 30))
	var ecart := float(pl.get("ecart_u", 60))
	var r := float(pl.get("premier_rayon_u", 58))
	var mini_u := ecart * 0.9
	var vues := {}
	var res: Array = []
	var anneau := 0
	while res.size() < voulu and anneau < int(pl.get("anneaux", 11)):
		var nb := maxi(4, floori(TAU * r / ecart))
		var a0 := rng.randf() * TAU
		for k in nb:
			var a := a0 + TAU * k / nb + rng.randf_range(-0.12, 0.12)
			var p := (c + Vector2(cos(a), sin(a) * 0.8) * (r + rng.randf_range(-6, 6))).round()
			var ok := true
			for i in range(res.size() - 1, -1, -1):      # les dernières posées sont les plus proches
				var q: Vector2 = res[i]
				if absf(q.x - p.x) < mini_u and Vector2(q.x - p.x, (q.y - p.y) * 1.25).length_squared() < mini_u * mini_u:
					ok = false
					break
			if ok:
				for d in [Vector2.ZERO, Vector2(-24, 0), Vector2(24, 0), Vector2(0, -16)]:
					var cas := Vector2i(((p + d) / carte.case_u).round())
					if not vues.has(cas):      # deux places voisines lisent les mêmes cases
						vues[cas] = _habitable(p + d)
					if not vues[cas]:
						ok = false
						break
			if ok:
				res.append(p)
				if res.size() >= voulu:
					break
		r += float(pl.get("pas_rayon_u", 46))
		anneau += 1
	return res


# ------------------------------------------------------------------ croissance
## Délai propre à un voisin pour un palier (jours), tiré de la graine.
func _delai(s: Dictionary, palier: String) -> float:
	var d: Dictionary = conf().get("delai_jours", {})
	var h := float(absi(hash([Etat.graine, s["cle"], palier])) % 10000) / 10000.0
	return lerpf(float(d.get("min", 0.4)), float(d.get("max", 3.0)), h)


## Ce qu'est l'établissement s à l'instant t : actif, bâtiments par place, habitants, outil des
## ouvriers, routes, marchands, et l'instant où chaque palier a été atteint.
func etat_site(s: Dictionary, t: float) -> Dictionary:
	var e := {"actif": false}
	if s.is_empty():
		return e
	var f := _feu()
	var dmin: Dictionary = conf().get("distance_min_u", {})
	if f != null and f.position.distance_to(s["centre"]) < float(dmin.get("camp", 1100)):
		return e
	var t0 := _apparition(s, t)
	if t0 > t:
		return e
	e = {"actif": true, "depuis": t0, "centre": "", "batiments": [], "habitants": 0, "outil": "",
		"routes": "", "t_routes": INF, "marchands": 0, "t_marchands": INF, "paliers": {}, "enceinte": ""}
	var etal := float(conf().get("delai_jours", {}).get("etalement_jours", 0.3)) * jour_s()
	var k := 0
	var liste: Array = []
	for p in conf().get("paliers", []):
		if float(s["importance"]) < float(p.get("importance_min", 0.0)):
			continue
		var tp := t0 + k * etal
		k += 1
		if p.has("technologie"):
			var tm := float(maitrises.get(p["technologie"], INF))
			if tm == INF:
				continue
			tp = maxf(tp, tm) + _delai(s, p["id"]) * jour_s()
		if tp > t:
			continue
		e["paliers"][p["id"]] = tp
		for b in p.get("batiments", []):
			if float(s["importance"]) < float(b.get("importance_min", 0.0)):
				continue
			if b.get("centre", false):
				e["centre"] = b["id"]
				continue
			var n := int(b.get("nombre", 1))
			if b.has("remplace"):
				for j in liste.size():
					if n > 0 and liste[j] == b["remplace"]:
						liste[j] = b["id"]
						n -= 1
			else:
				for j in n:
					liste.append(b["id"])
		if p.has("enceinte"):
			e["enceinte"] = p["enceinte"]
		e["habitants"] += int(p.get("habitants", 0))
		if p.has("outil"):
			e["outil"] = p["outil"]
		if p.has("routes"):
			e["routes"] = p["routes"]
			if p["routes"] == "piste" or e["t_routes"] == INF:
				e["t_routes"] = tp
			e["t_" + str(p["routes"])] = tp
		if p.has("marchands"):
			e["marchands"] = int(p["marchands"])
			if e["t_marchands"] == INF:
				e["t_marchands"] = tp
	e["batiments"] = liste
	e["habitants"] = mini(int(e["habitants"]), 16)
	e["stade"] = _stade(e["batiments"].size() + 1)
	e["epoque"] = _epoque_habits(s, t)
	return e


## L'époque des habits du village s : celle du joueur, avec un peu de retard (chacun le sien).
func _epoque_habits(s: Dictionary, t: float) -> String:
	var res := ""
	var d: Array = TenuesEpoque.conf()["voisins"]["delai_jours"]
	for ep in TenuesEpoque.conf()["epoques"]:
		var u := float(absi(hash([Etat.graine, s["cle"], "habits", ep["id"]])) % 1000) / 1000.0
		if float(maitrises.get(ep["savoir"], INF)) + lerpf(float(d[0]), float(d[1]), u) * jour_s() <= t:
			res = ep["id"]
	return res


func _stade(n: int) -> Dictionary:
	var res := {}
	for st in conf().get("stades", []):
		if n >= int(st.get("min_batiments", 0)):
			res = st
	return res


# ------------------------------------------------------------------ mise à jour
func _territoires_autour(p: Vector2, r: float) -> Array:
	var c := taille_territoire()
	var res := []
	for ty in range(floori((p.y - r) / c), floori((p.y + r) / c) + 1):
		for tx in range(floori((p.x - r) / c), floori((p.x + r) / c) + 1):
			res.append(Vector2i(tx, ty))
	# les plus proches d'abord : ce sont eux que le calcul étalé fait en premier
	var centre := p / c - Vector2(0.5, 0.5)
	res.sort_custom(func(a, b): return (Vector2(a) - centre).length_squared() < (Vector2(b) - centre).length_squared())
	return res


func _hors_de_vue(centre: Vector2, hp: Vector2) -> bool:
	return absf(centre.x - hp.x) > 560.0 or absf(centre.y - hp.y) > 420.0


## Le village où se joue une bataille (scripts/theatre.gd) : il est bâti même si le joueur est loin, et ne change plus.
var theatre := ""


## Bâtit cet établissement tout de suite, murs compris.
func batir(cle: String) -> void:
	if _construits.get(cle, {}).get("sig", "") == "":              # jamais bâti, ou laissé en ruine par une autre bataille
		var xy := cle.split(":")
		var s := site(Vector2i(int(xy[0]), int(xy[1])))
		var e := etat_site(s, Etat.temps_jeu)
		if e["actif"]:
			_construire(s, e, "theatre")
	while not _murs_dus.is_empty():
		_planter()
	carte.enceinte.a_jour()


## Les habitants se cachent.
func vider_les_rues(cle: String) -> void:
	var b: Dictionary = _construits.get(cle, {})
	for o in b.get("noeuds", []).duplicate():
		if is_instance_valid(o) and o is Habitant:
			b["noeuds"].erase(o)
			noeuds.erase(o)
			o.queue_free()


func batiments(cle: String) -> Array:
	return _construits.get(cle, {}).get("noeuds", []).filter(func(o): return is_instance_valid(o) and not (o is Habitant))


## Les pieux de son rempart.
func pieux(cle: String) -> Array:
	return _construits.get(cle, {}).get("murs", []).filter(func(o): return is_instance_valid(o)).map(func(o): return o.position)


## Où sont ses bâtiments en ce moment, même loin d'ici : [[id, position, place du dessin]], champs exceptés.
func plan(cle: String) -> Array:
	var xy := cle.split(":")
	var s := site(Vector2i(int(xy[0]), int(xy[1])))
	var e := etat_site(s, Etat.temps_jeu)
	if not e["actif"]:
		return []
	return disposer(s, e).filter(func(pz): return pz[0] != "voisin_champ").map(func(pz): return [pz[0], pz[1], _rect(pz[0], pz[1])])


## Jusqu'où s'étendent ses murs, ou ses maisons, dans la direction d ; les champs du dehors ne comptent pas.
func etendue(cle: String, d: Vector2) -> float:
	var b: Dictionary = _construits.get(cle, {})
	var r := 80.0
	for o in b.get("murs", []) if not b.get("murs", []).is_empty() else batiments(cle):
		if is_instance_valid(o) and str(o.def["id"]) != "voisin_champ":
			var v: Vector2 = o.position - b["centre"]
			if absf(v.cross(d)) < 60.0:
				r = maxf(r, v.dot(d) + 10.0)
	return r


## La guerre est finie : il se refera, hors de vue.
func delaisser() -> void:
	if _construits.has(theatre):
		_construits[theatre]["sig"] = ""
	theatre = ""


func maj() -> void:
	var h: Node2D = carte.heros
	if h == null or not eveille or not carte.au_grand_air(h.position):
		return
	var hp := h.position
	var t := Etat.temps_jeu
	_budget = int(conf().get("calculs_par_seconde", 2))
	var actif := float(conf().get("rayon_actif_u", 1150))
	var oubli := float(conf().get("rayon_oubli_u", 1500))
	# établissements oubliés au loin
	for cle in _construits.keys():
		var b: Dictionary = _construits[cle]
		if cle != theatre and b["centre"].distance_to(hp) > oubli:
			_defaire(cle)
	if theatre != "" and not _construits.has(theatre):
		batir(theatre)
	for tt in _territoires_autour(hp, actif):
		var s := site(tt)
		if s.is_empty() or s["cle"] == theatre or s["centre"].distance_to(hp) > actif:
			continue
		var e := etat_site(s, t)
		if not e["actif"]:
			continue
		var sig := str([e["centre"], e["batiments"], e["habitants"], e["outil"], e["epoque"], e["enceinte"], _passages(s).size() if e["enceinte"] != "" and _construits.has(s["cle"]) else 0])
		var deja: Dictionary = _construits.get(s["cle"], {})
		if deja.get("sig", "") != sig and _hors_de_vue(s["centre"], hp) and _hors_de_vue(s["centre"], carte.point_vu()):
			_construire(s, e, sig)
		# le joueur découvre l'établissement (ou le voit changer de stade)
		if _construits.has(s["cle"]) and s["centre"].distance_to(hp) < 300.0:
			var st: Dictionary = _construits[s["cle"]]["stade"]
			if str(_vus.get(s["cle"], "")) != str(st.get("id", "")):
				_vus[s["cle"]] = st.get("id", "")
				if st.has("message"):
					Etat.dire(str(st["message"]))
				# la carte du monde qui se dévoile (autre système, s'il est là) garde le lieu
				if "atlas" in carte and carte.atlas != null and carte.atlas.has_method("marquer"):
					carte.atlas.marquer("voisins:" + str(s["cle"]), str(conf().get("icone_carte", "ui/mises_a_jour/village.png")), s["centre"])
	_maj_routes(hp, t)
	_budget = 1 << 30


## Pose (ou refait) l'établissement s dans l'état e.
func _construire(s: Dictionary, e: Dictionary, sig: String) -> void:
	_defaire(s["cle"])
	var b := {"sig": sig, "noeuds": [], "murs": [], "zones": [], "centre": s["centre"], "stade": e["stade"]}
	_construits[s["cle"]] = b
	var poses := disposer(s, e)
	var mg: Dictionary = conf().get("places", {}).get("degagement_u", {})
	for pz in poses:
		# la place du bâtiment et un dégagement devant lui : aucun arbre ne pousse en travers
		var r := _rect(pz[0], pz[1])
		r = r.grow_individual(float(mg.get("cotes", 10)), float(mg.get("haut", 6)), float(mg.get("cotes", 10)), float(mg.get("devant", 44)))
		_reserver(b, r)
	_faucher(b)
	for pz in poses:
		if not Donnees.objets.has(pz[0]):
			continue
		var o: Node = carte._creer(pz[0], "", pz[1])
		if pz.size() > 2:
			o.tour = pz[2]                        # un moulin à eau, tourné vers sa rivière (3D)
		if pz[0] == e["centre"]:
			o.set_meta("voisins", s["cle"])       # le toucher ouvre nos relations avec eux (partie_carte.gd)
		b["noeuds"].append(o)
		noeuds.append(o)
	if e["enceinte"] != "":
		_clore(s, str(e["enceinte"]), poses, b)
	_poser_habitants(s, e, b)


## La palissade du village fait tout le tour de ses maisons ; une porte s'ouvre où passe chaque route.
func _clore(s: Dictionary, section: String, poses: Array, b: Dictionary) -> void:
	var en: Enceinte = carte.enceinte
	# les champs restent dehors, comme partout alors ; seuls ceux que le mur couperait se retrouvent dedans
	var dedans := poses.filter(func(pz): return pz[0] != "voisin_champ" and pz.size() < 3).map(func(pz): return _rect(pz[0], pz[1]))
	var champs := poses.filter(func(pz): return pz[0] == "voisin_champ" or pz.size() > 2).map(func(pz): return _rect(pz[0], pz[1]))
	var cases := []
	for essai in champs.size() + 1:
		cases = en.tour(dedans, s["centre"], true)
		var coupes := champs.filter(func(r): return cases.any(func(k): return r.grow(14.0).has_point(Enceinte.centre_de(k))))
		if coupes.is_empty():
			break
		dedans.append_array(coupes)
		champs = champs.filter(func(r): return not r in coupes)
	var ens := {}
	for k in cases:
		ens[k] = true
	var existe := func(k): return ens.has(k)
	var portes := en.portes_pour(cases, existe)
	for q in _passages(s):
		var pres := INF
		var k0 := Vector2i.MAX
		for k in cases:
			var d: float = Enceinte.centre_de(k).distance_to(q)
			if d < pres and Enceinte.droite(k, existe) != "" and not portes.any(func(v): return v != k and maxi(absi(v.x - k.x), absi(v.y - k.y)) < 3):
				pres = d
				k0 = k
		if pres < 70.0 and not (k0 in portes):
			portes.append(k0)
	var porte := "voisin_" + str(Enceinte.famille(str(Enceinte.cloture(section)["famille"]))["porte"])
	for k in cases:
		var p := Enceinte.centre_de(k)
		_reserver(b, Rect2(p - Vector2(12, 10), Vector2(24, 20)))
		_murs_dus.append([b, porte if k in portes else section, p])
	# une rivière à gué qui passe sous leur rempart s'y barre d'une grille, comme chez nous (Axel, 27/12)
	for k in en.gues_a_barrer("grille_eau", cases, existe, func(_k): return true):
		var p := Enceinte.centre_de(k)
		_reserver(b, Rect2(p - Vector2(12, 10), Vector2(24, 20)))
		_murs_dus.append([b, "voisin_grille_eau", p])
	_faucher(b)


## Les pieux se plantent quelques-uns par image : tout un village d'un coup ferait sauter des images.
var _murs_dus: Array = []


func _planter() -> void:
	for i in mini(6, _murs_dus.size()):
		var m: Array = _murs_dus.pop_back()
		var o: Node = carte._creer(m[1], "", m[2])
		m[0]["murs"].append(o)
		murs.append(o)
	if _murs_dus.is_empty():
		carte.enceinte.a_refaire()


## Là où les routes connues entrent dans le village : un point à une centaine d'unités du cœur, puis plus
## loin s'il est grand (le tour choisit la section la plus proche).
func _passages(s: Dictionary) -> Array:
	var res := []
	var r := 0.0
	for z in _construits.get(s["cle"], {}).get("zones", []):
		r = maxf(r, z.get_center().distance_to(s["centre"]) + 30.0)
	for route in routes_connues:
		var pts: PackedVector2Array = route["points"][0]
		if pts.size() < 2:
			continue
		for bout in [[0, 1], [pts.size() - 1, -1]]:
			if pts[bout[0]].distance_to(s["centre"]) > 200.0:
				continue
			var i: int = bout[0]
			while i >= 0 and i < pts.size() and pts[i].distance_to(s["centre"]) < r:
				i += bout[1]
			res.append(pts[clampi(i, 0, pts.size() - 1)])
	return res


## Où se pose chaque bâtiment : dans l'ordre de la liste, à la première place libre (du centre vers
## le dehors) où son dessin ne touche aucun autre (règle d'Axel : jamais deux objets qui se
## chevauchent). [[id, position]], le feu central d'abord.
func disposer(s: Dictionary, e: Dictionary) -> Array:
	var poses: Array = []
	var rects: Array = []
	var serres: Array = []         # les mêmes, sans ce que chacun avance devant lui
	if e["centre"] != "":
		poses.append([e["centre"], s["centre"]])
		rects.append(_rect(e["centre"], s["centre"]))
		serres.append(_rect(e["centre"], s["centre"], false))
	var prises := {}
	# les monuments (agora, thermes…) prennent d'abord les places du cœur ; le reste suit son ordre
	var ordre: Array = e["batiments"].filter(func(x): return x in conf().get("monuments", []))
	ordre.append_array(e["batiments"].filter(func(x): return not (x in conf().get("monuments", [])) and x != "voisin_champ"))
	ordre.append_array(e["batiments"].filter(func(x): return x == "voisin_champ"))      # les champs autour, pas au milieu
	var maisons: Array = []        # tout ce qui n'est pas un champ
	for id in ordre:
		if not Donnees.objets.has(id):
			continue
		if carte.en_3d() and carte.gen.reseau != null and not RoueAEau.de(Donnees.objets[id]).is_empty():
			var ou := _rive_du_moulin(s, id, rects)      # pas de rivière au village : pas de moulin à eau
			if not ou.is_empty():
				rects.append(_rect(id, ou["p"]))
				poses.append([id, ou["p"], ou["tour"]])
			continue
		if id == "voisin_champ":
			if maisons.is_empty():
				maisons = rects.duplicate()
			var p := _place_du_champ(s, maisons, rects)
			if p != Vector2.INF:
				rects.append(_rect(id, p))
				poses.append([id, p])
				continue
		for i in s["places"].size():
			if prises.has(i):
				continue
			var p: Vector2 = s["places"][i]
			if serres.any(func(q): return q.intersects(_rect(id, p, false))):
				continue
			var ou := _s_ecarter(id, p, rects, i == s["places"].size() - 1)
			if ou != Vector2.INF:
				prises[i] = true
				serres.append(_rect(id, p, false))
				rects.append(_rect(id, ou))
				poses.append([id, ou])
				break
	return poses


## La place p, ou un pas à côté si le devant d'une hutte ronde y touche : l'étendue du village ne change pas (son rempart
## et ses sièges en dépendent). INF s'il faut chercher ailleurs.
func _s_ecarter(id: String, p: Vector2, rects: Array, derniere: bool) -> Vector2:
	for d in [Vector2.ZERO, Vector2(0, -16), Vector2(0, 16), Vector2(-18, 0), Vector2(18, 0), Vector2(-14, -26), Vector2(14, -26), Vector2(-14, 26), Vector2(14, 26), Vector2(-34, 0), Vector2(34, 0), Vector2(0, -38), Vector2(0, 38)]:
		var r := _rect(id, p + d)
		if rects.any(func(q): return q.intersects(r)):
			continue
		if derniere or not carte.touche_l_eau(r):       # rien ne se bâtit dans l'eau, pas chez eux non plus
			return p + d
	return Vector2.INF


## La rive la plus proche du village où son moulin à eau tient (scripts/roue_a_eau.gd) : {"p", "tour"}, ou {}.
func _rive_du_moulin(s: Dictionary, id: String, rects: Array) -> Dictionary:
	var c := RoueAEau.de(Donnees.objets[id])
	for pas in 9:
		var n := maxi(1, pas * 6)
		for k in n:
			var a := RoueAEau.accrocher(carte, c, s["centre"] + Vector2.from_angle(TAU * k / n) * 80.0 * pas, 60.0)
			if not a.is_empty() and RoueAEau.tient(carte, c, a["p"], a["tour"]) == "" and not rects.any(func(r): return r.grow(20.0).intersects(_rect(id, a["p"]).grow(24.0))):
				return a
	return {}


## Un champ se fait juste au dehors de l'enceinte que demanderaient les maisons : la première terre libre en
## en faisant le tour, de plus en plus loin.
func _place_du_champ(s: Dictionary, maisons: Array, rects: Array) -> Vector2:
	var pts := PackedVector2Array()
	for r in maisons:
		for m in [r.position, r.end, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y)]:
			pts.append(m)
	var tour := Geometry2D.convex_hull(pts)
	var marge := float(conf()["places"]["champs_u"])
	var a0 := float(absi(hash([Etat.graine, s["cle"], "champs"])) % 628) / 100.0
	for k in 32:
		var d := Vector2.from_angle(a0 + k * 0.42) * Vector2(1.0, 0.85)
		for pas in 26:
			var p: Vector2 = (s["centre"] + d * (100.0 + 24.0 * pas)).round()
			var q := _rect("voisin_champ", p)
			var large := q.grow(marge)
			var coins := PackedVector2Array([large.position, Vector2(large.end.x, large.position.y), large.end, Vector2(large.position.x, large.end.y)])
			if rects.any(func(x): return x.intersects(q)) or not Geometry2D.intersect_polygons(coins, tour).is_empty():
				continue
			if [q.position, q.end, Vector2(q.end.x, q.position.y), Vector2(q.position.x, q.end.y), q.get_center()].all(func(c): return _habitable(c)):
				return p
			break                  # de ce côté, l'eau ou la pente : on essaie plus loin sur le tour
	return Vector2.INF


## Rectangle du dessin d'un bâtiment posé en p (pied au milieu du bas), avec une marge et ce qu'il avance « devant ».
func _rect(id: String, p: Vector2, devant := true) -> Rect2:
	var c: Array = carte.def_carte(id).get("sprite", {}).get("cadre", [32, 32])
	var w := float(c[0])
	var h := float(c[1])
	return Rect2(p.x - w * 0.5 - 3.0, p.y - h * 0.9, w + 6.0, h * 0.9 + (maxf(6.0, _devant(id) + 2.0) if devant else 6.0))


## Ce qu'une hutte ronde ou un enclos avance devant son pied, d'après son vrai contour.
static var _devants: Dictionary = {}


func _devant(id: String) -> float:
	if not _devants.has(id):
		var d := 0.0
		for c in Donnees.vue3d_empreintes.get(str(carte.def_carte(id).get("herite_de", id)), {}).get("f", []):
			for i in range(1, c.size(), 2):
				d = maxf(d, float(c[i]) * 16.0)
		_devants[id] = d
	return _devants[id]


func _reserver(b: Dictionary, r: Rect2) -> void:
	b["zones"].append(r)
	var vus := {}
	for q in [r.position, r.position + Vector2(r.size.x, 0), r.position + Vector2(0, r.size.y), r.end]:
		var m: Vector2i = carte.morceau_de(q)
		if vus.has(m):
			continue
		vus[m] = true
		if not _zones.has(m):
			_zones[m] = []
		_zones[m].append(r)


## Vrai si p est dans la place d'un bâtiment voisin : la végétation n'y pousse pas.
func reserve(p: Vector2) -> bool:
	if _zones.is_empty():
		return false
	for z in _zones.get(carte.morceau_de(p), []):
		if z.has_point(p):
			return true
	return false


## Les arbres et buissons déjà posés sur les places des bâtiments disparaissent (hors de vue).
func _faucher(b: Dictionary) -> void:
	var ms := {}
	for z in b["zones"]:
		ms[carte.morceau_de(z.get_center())] = true
	for m in ms:
		for dm in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var e = carte.morceaux.get(m + dm)
			if e == null:
				continue
			for o in e["noeuds"].duplicate():
				if not is_instance_valid(o) or not (o is ScriptCarte.ObjetCarte) or o.cle == "" or o.def.has("comportement"):
					continue
				if reserve(o.position):
					e["noeuds"].erase(o)
					e["solides"].erase(o)
					o.queue_free()


func _defaire(cle: String) -> void:
	if not _construits.has(cle):
		return
	var b: Dictionary = _construits[cle]
	for o in b["noeuds"]:
		noeuds.erase(o)
		if is_instance_valid(o):
			o.queue_free()
	_murs_dus = _murs_dus.filter(func(m): return m[0] != b)
	for o in b["murs"]:
		murs.erase(o)
		if is_instance_valid(o):
			o.queue_free()
	carte.enceinte.a_refaire()
	for z in b["zones"]:
		for m in _zones.keys():
			_zones[m].erase(z)
			if _zones[m].is_empty():
				_zones.erase(m)
	_construits.erase(cle)


## Habitants : ils vont et viennent autour du feu ; une part d'entre eux (adultes) abat les arbres
## proches avec l'outil de leur temps. Leur vêtement suit le climat du lieu.
func _poser_habitants(s: Dictionary, e: Dictionary, b: Dictionary) -> void:
	var hc: Dictionary = conf().get("habitants", {})
	var climat := "tempere"
	for cl in hc.get("climats", {}):
		if s["biome"] in hc["climats"][cl]:
			climat = cl
	var modeles: Array = hc.get("modeles", {}).get(climat, [])
	if modeles.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, s["cle"], "habitants", e["habitants"]])
	var ouv: Dictionary = hc.get("ouvriers", {})
	var adultes := 0
	for i in int(e["habitants"]):
		var enfant := i > 1 and i % maxi(2, int(hc.get("enfants_un_sur", 4))) == 0
		var id: String = modeles[2] if enfant and modeles.size() > 2 else modeles[i % mini(2, modeles.size())]
		var p: Vector2 = s["centre"]
		for essai in 12:
			var q: Vector2 = s["centre"] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(24, float(hc.get("rayon_u", 120)) * 0.8)
			if carte.libre(q, 6.0):
				p = q.round()
				break
		var o: Node2D = Habitant.new()
		carte.objets.add_child(o)
		o.epoque_habit = e["epoque"]
		if e["epoque"] != "" and climat == "tempere":
			o.coupe_habit = "chaud" if i % int(TenuesEpoque.conf()["voisins"]["chaud_un_sur"]) == 1 else "leger"
		o.configurer(carte.def_carte(id), "", p, carte)
		o._origine = s["centre"]
		o.set_meta("voisins", s["cle"])       # parler avec l'un d'eux mène aussi à traiter avec les siens
		carte._teinter(o)
		if not enfant:
			adultes += 1
			if e["outil"] != "" and (adultes - 1) % maxi(1, int(ouv.get("un_sur", 2))) == 0:
				o.devenir_ouvrier(str(e["outil"]), ouv)
		b["noeuds"].append(o)
		noeuds.append(o)


# ------------------------------------------------------------------ routes et marchands
## Bouts de routes : les établissements qui ont atteint un palier « routes », et le camp du joueur
## s'il connaît le savoir de ce palier.
func _bouts(hp: Vector2, t: float) -> Array:
	var rc: Dictionary = conf().get("routes", {})
	var res := []
	for tt in _territoires_autour(hp, float(conf().get("rayon_actif_u", 1150)) + float(rc.get("portee_u", 3000))):
		var s := site(tt)
		if s.is_empty():
			continue
		var e := etat_site(s, t)
		if e["actif"] and e["routes"] != "":
			res.append({"cle": s["cle"], "centre": s["centre"], "rayon": 64.0, "t": e["t_routes"],
				"t_pavee": float(e.get("t_pavee", INF)), "marchands": e["marchands"], "t_marchands": e["t_marchands"]})
	var f := _feu()
	if f != null and rc.get("vers_camp", true):
		var cp := {"cle": "camp", "centre": f.position, "rayon": 90.0, "t": INF, "t_pavee": INF, "marchands": 0, "t_marchands": INF}
		for p in conf().get("paliers", []):
			if not p.has("technologie") or not maitrises.has(p["technologie"]):
				continue
			var tm := float(maitrises[p["technologie"]])
			if p.get("routes", "") == "piste":
				cp["t"] = tm
			elif p.get("routes", "") == "pavee":
				cp["t_pavee"] = tm
			if p.has("marchands"):
				cp["marchands"] = int(p["marchands"])
				cp["t_marchands"] = minf(cp["t_marchands"], tm)
		if cp["t"] != INF:
			res.append(cp)
	return res


## Routes : chaque bout se relie à ses voisins les plus proches (sans traverser lac, mer ni fleuve).
func routes(hp: Vector2, t: float) -> Array:
	var siennes: Array = carte.cite.routes.pour_les_marchands() if carte.cite != null and carte.cite.existe() else []
	var rc: Dictionary = conf().get("routes", {})
	var bouts := _bouts(hp, t)
	var vues := {}
	var res := siennes                     # celles que le joueur a tirées
	for a in bouts:
		var proches := bouts.filter(func(b): return b != a and b["centre"].distance_to(a["centre"]) <= float(rc.get("portee_u", 3000)))
		proches.sort_custom(func(x, y): return x["centre"].distance_to(a["centre"]) < y["centre"].distance_to(a["centre"]))
		for b in proches.slice(0, int(rc.get("voisins", 2))):
			var cle := "%s|%s" % ([a["cle"], b["cle"]] if a["cle"] < b["cle"] else [b["cle"], a["cle"]])
			if vues.has(cle):
				continue
			vues[cle] = true
			var x: Dictionary = a if a["cle"] < b["cle"] else b
			var y: Dictionary = b if x == a else a
			var pts := _points_route(cle, x, y)
			if pts.is_empty():
				continue
			if y["cle"] == "camp":      # « camp » vient toujours en second
				pts = _jusqu_a_la_porte(cle, pts)
			res.append({"cle": cle, "a": x, "b": y, "points": pts,
				"t": maxf(x["t"], y["t"]), "pavee": maxf(x["t_pavee"], y["t_pavee"]),
				"marchands": mini(x["marchands"], y["marchands"]), "t_marchands": maxf(x["t_marchands"], y["t_marchands"])})
	if carte.cite != null and carte.cite.existe():
		res.append_array(carte.cite.diplomatie.caravanes.pistes())      # celles que nos caravanes ont ouvertes
	return res


## Le tracé d'une route (courbe douce tirée de la graine) : [chemin continu, marques hors de l'eau],
## gardé ; [] si elle traverse une eau qu'on ne passe pas à pied.
func _points_route(cle: String, a: Dictionary, b: Dictionary) -> Array:
	if _routes_bloquees.has(cle):
		return []
	if _routes_points.has(cle):
		return _routes_points[cle]
	var rc: Dictionary = conf().get("routes", {})
	var ca: Vector2 = a["centre"]
	var cb: Vector2 = b["centre"]
	var dir := (cb - ca).normalized()
	var p0 := ca + dir * float(a["rayon"])
	var p1 := cb - dir * float(b["rayon"])
	var h := hash([Etat.graine, "route", cle])
	var normale := dir.orthogonal()
	var ctrl := (p0 + p1) * 0.5 + normale * p0.distance_to(p1) * (float(absi(h) % 100) / 100.0 - 0.5) * float(rc.get("courbure", 0.25))
	var pas := float(rc.get("pas_u", 7))
	var nb := maxi(2, int(p0.distance_to(p1) / pas))
	var chemin := PackedVector2Array()
	var marques: Array = []
	for i in nb + 1:
		var tt := float(i) / nb
		var p := p0.lerp(ctrl, tt).lerp(ctrl.lerp(p1, tt), tt)
		p += normale * sin(tt * 17.0 + float(absi(h) % 7)) * 2.0
		chemin.append(p)
		if carte.eau_bloque(p):
			_routes_bloquees[cle] = true
			return []
		if carte.eau_a(p) == 0:
			marques.append([p.round(), tt, absi(hash([h, i]))])
	_routes_points[cle] = [chemin, marques]
	return _routes_points[cle]


## La route du camp mène à la porte de sa palissade : elle s'arrête au mur, le longe et finit devant la porte
## (Axel, 24/12 : le marchand attend devant). Sans enceinte fermée ni porte, elle ne change pas.
var _routes_porte: Dictionary = {}     # clé de route -> {"version", "points"}


func _jusqu_a_la_porte(cle: String, pts: Array) -> Array:
	var en: Enceinte = carte.enceinte
	if en.murs.is_empty():
		return pts
	var fin := en.devant_les_portes(pts[0][pts[0].size() / 2])
	if fin.is_empty():
		return pts
	var signature := [en._version, en._feu_case]
	if _routes_porte.get(cle, {}).get("version", []) == signature:
		return _routes_porte[cle]["points"]
	var chemin: PackedVector2Array = pts[0]
	var n := chemin.size()
	for i in chemin.size():
		if en.protege(chemin[i]) or Enceinte.HUIT.any(func(d): return en.murs.has(Enceinte.case_de(chemin[i]) + d)):
			n = i
			break
	var res := chemin.slice(0, maxi(1, n - 3))
	var devant: Vector2 = fin[0]["devant"]
	var suite := PackedVector2Array([res[-1]])
	if en.traverse(res[-1], devant, 12.0):
		suite.append_array(en.route(res[-1], devant, false).slice(1))
	suite.append(devant)
	for passe in 2:      # les angles du détour s'arrondissent
		var doux := PackedVector2Array([suite[0]])
		for i in suite.size() - 1:
			doux.append(suite[i].lerp(suite[i + 1], 0.25))
			doux.append(suite[i].lerp(suite[i + 1], 0.75))
		doux.append(suite[-1])
		suite = doux
	var pas := float(conf().get("routes", {}).get("pas_u", 7))
	var l := 0.0
	for i in suite.size() - 1:
		l += suite[i].distance_to(suite[i + 1])
	for i in range(1, maxi(1, ceili(l / pas)) + 1):
		res.append(Habitant.point_sur(suite, minf(l, i * pas)))
	var h := hash([Etat.graine, "route", cle])
	var marques := []
	for i in res.size():
		if carte.eau_a(res[i]) == 0:
			marques.append([res[i].round(), float(i) / (res.size() - 1), absi(hash([h, i]))])
	# le sol foulé continue jusque dans la porte
	var porte: Vector2 = fin[0]["porte"]
	for i in range(1, int(devant.distance_to(porte) / pas) + 2):
		marques.append([(devant - fin[0]["dehors"] * pas * i).round(), 1.0, absi(hash([h, res.size() + i]))])
	_routes_porte[cle] = {"version": signature, "points": [res, marques]}
	return _routes_porte[cle]["points"]


## De quel côté de la porte (selon travers) arrivent les convois : 1, -1, ou 0 si aucune route n'y mène.
func cote_des_convois(devant: Vector2, travers: Vector2) -> float:
	for cle in _routes_porte:
		var ch: PackedVector2Array = _routes_porte[cle]["points"][0]
		if ch[-1].distance_to(devant) < 2.0:
			return 1.0 if travers.dot(ch[-1] - ch[maxi(0, ch.size() - 6)]) < 0.0 else -1.0
	return 0.0


## Le trajet des marchands sur cette route : ils s'arrêtent à côté du passage devant la porte du camp, et
## devant celle d'un village voisin clos. [chemin, attend au début, attend à la fin]
func _trajet(r: Dictionary) -> Array:
	var chemin: PackedVector2Array = r["points"][0]
	var c: Dictionary = Donnees.clotures["marchands"]
	var fin := false
	var debut := false
	if _routes_porte.has(r["cle"]) and r["points"] == _routes_porte[r["cle"]]["points"]:
		var avant := chemin[-1] - chemin[maxi(0, chemin.size() - 6)]
		var e: Dictionary = carte.enceinte.devant_les_portes(chemin[-1])[0]
		var travers: Vector2 = e["dehors"].orthogonal()
		# du côté d'où ils viennent, pour ne pas couper le passage
		chemin = chemin.duplicate()
		chemin.append(chemin[-1] + travers * float(c["cote_u"]) * (1.0 if travers.dot(avant) < 0.0 else -1.0))
		fin = true
	var portes: Array = murs.filter(func(o): return is_instance_valid(o) and o.def.get("cloture", {}).get("role", "") == "porte")
	if not portes.is_empty():
		var recul := float(c["recul_u"])
		var i0 := 0
		var i1 := chemin.size() - 1
		for i in mini(60, chemin.size() / 2):
			if portes.any(func(o): return o.position.distance_to(chemin[i]) < recul):
				i0 = i + 1
			if not fin and portes.any(func(o): return o.position.distance_to(chemin[-1 - i]) < recul):
				i1 = chemin.size() - 2 - i
		debut = i0 > 0
		fin = fin or i1 < chemin.size() - 1
		if i1 > i0:
			chemin = chemin.slice(i0, i1 + 1)
	return [chemin, debut, fin]


## Part visible d'une route : elle se trace des deux bouts vers le milieu en croissance_jours.
func avancement_route(r: Dictionary, t: float) -> float:
	var cj := float(conf().get("routes", {}).get("croissance_jours", 2.0)) * jour_s()
	return clampf((t - float(r["t"])) / maxf(1.0, cj), 0.0, 1.0)


func _maj_routes(hp: Vector2, t: float) -> void:
	var rc: Dictionary = conf().get("routes", {})
	_t_dessin += 1.0
	var redessiner := hp.distance_to(_dernier_dessin) > 160.0 or _t_dessin >= 5.0
	var actif := float(conf().get("rayon_actif_u", 1150))
	var liste := routes(hp, t)
	routes_connues = liste
	if redessiner:
		_t_dessin = 0.0
		_dernier_dessin = hp
		var marques := []
		var assises: Dictionary = Donnees.carte.get("assises", {})
		for r in liste:
			var f := avancement_route(r, t)
			if f <= 0.0:
				continue
			var pavee: bool = t >= float(r["pavee"])
			var dc: Dictionary = rc.get("pavees" if pavee else "pistes", {})
			var nv := maxi(1, int(dc.get("variantes", 4)))
			for m in r["points"][1]:
				var p: Vector2 = m[0]
				if p.distance_to(hp) > actif:
					continue
				var tt: float = m[1]
				if tt > f * 0.5 and tt < 1.0 - f * 0.5:
					continue
				var hv: int = m[2]
				var chemin: String
				if pavee:
					chemin = "%s/%s_%d.png" % [dc.get("dossier", "props/carte/routes"), dc.get("prefixe", "pave"), 1 + hv % nv]
				else:
					chemin = "%s/%s_%s_%d.png" % [dc.get("dossier", "props/carte/assises"), dc.get("prefixe", "sentier"),
						carte.terrain_assise(p, assises), 1 + hv % nv]
				marques.append([Donnees.texture(chemin), p, hv & 16 == 16])
		_routes_dessin.marques = marques
		_routes_dessin.queue_redraw()
	_maj_convois(liste, hp, t)


## Convois des routes : un marchand et ses chevaux de bât vont et viennent d'un bout à l'autre.
## Ils naissent et disparaissent hors de vue ; leur place sur la route dépend de l'heure du jeu.
func _maj_convois(liste: Array, hp: Vector2, t: float) -> void:
	var mc: Dictionary = conf().get("routes", {}).get("marchands", {})
	var actif := float(conf().get("rayon_actif_u", 1150))
	var oubli := float(conf().get("rayon_oubli_u", 1500))
	var voulus := {}
	for r in liste:
		if int(r["marchands"]) <= 0 or t < float(r["t_marchands"]) or avancement_route(r, t) < 1.0:
			continue
		var trajet := _trajet(r)
		var chemin: PackedVector2Array = trajet[0]
		var longueur := 0.0
		for i in chemin.size() - 1:
			longueur += chemin[i].distance_to(chemin[i + 1])
		for k in int(r["marchands"]):
			var cle := "%s#%d" % [r["cle"], k]
			voulus[cle] = true
			if _convois.has(cle):
				_changer_de_route(_convois[cle], chemin, longueur, trajet)
				continue
			var v := float(Donnees.objets.get(mc.get("marchand", ""), {}).get("comportement", {}).get("vitesse_px_s", 10))
			var phase := float(absi(hash([Etat.graine, cle])) % 1000) / 1000.0 * 2.0
			var u := fposmod(t * v / maxf(1.0, longueur) + phase, 2.0)
			var s := (u if u < 1.0 else 2.0 - u) * longueur
			var sens := 1.0 if u < 1.0 else -1.0
			var p := Habitant.point_sur(chemin, s)
			if p.distance_to(hp) > actif or not _hors_de_vue(p, hp):
				continue
			_creer_convoi(cle, chemin, longueur, s, sens, mc)
			_changer_de_route(_convois[cle], chemin, longueur, trajet)
	for cle in _convois.keys():
		var grp: Array = _convois[cle]
		var loin: bool = grp.is_empty() or not is_instance_valid(grp[0]) or grp[0].position.distance_to(hp) > oubli
		if not voulus.has(cle) or loin:
			for o in grp:
				noeuds.erase(o)
				if is_instance_valid(o):
					o.queue_free()
			_convois.erase(cle)


## Une palissade s'est fermée (ou ouverte) : le convoi reprend sa marche au plus près sur le nouveau tracé.
func _changer_de_route(grp: Array, chemin: PackedVector2Array, longueur: float, trajet: Array) -> void:
	if grp.is_empty() or not is_instance_valid(grp[0]):
		return
	var c: Dictionary = grp[0].convoi
	c["attend"] = [trajet[1], trajet[2]]
	if c["chemin"] == chemin:
		return
	var mieux := INF
	var s := 0.0
	for i in chemin.size():
		if i > 0:
			s += chemin[i].distance_to(chemin[i - 1])
		var d := chemin[i].distance_squared_to(grp[0].position)
		if d < mieux:
			mieux = d
			c["s"] = s
	c["chemin"] = chemin
	c["longueur"] = longueur


func _creer_convoi(cle: String, chemin: PackedVector2Array, longueur: float, s: float, sens: float, mc: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, cle, "convoi"])
	var ids: Array = [mc.get("marchand", "voisin_marchand")]
	var nc: Array = mc.get("nombre_chevaux", [1, 2])
	var chevaux: Array = mc.get("chevaux", [])
	if not chevaux.is_empty():
		for i in rng.randi_range(int(nc[0]), int(nc[1])):
			ids.append(chevaux[i % chevaux.size()])
	var convoi := {"chemin": chemin, "longueur": longueur, "s": s, "sens": sens, "arret": false, "pause": 0.0}
	var grp: Array = []
	for i in ids.size():
		if not Donnees.objets.has(ids[i]):
			continue
		var o: Node2D = Habitant.new()
		carte.objets.add_child(o)
		var p := Habitant.point_sur(chemin, clampf(s - sens * float(mc.get("ecart_u", 15)) * i, 0.0, longueur))
		o.configurer(carte.def_carte(ids[i]), "", p, carte)
		carte._teinter(o)
		o.suivre_convoi(convoi, i, float(mc.get("ecart_u", 15)))
		grp.append(o)
		noeuds.append(o)
	_convois[cle] = grp


# ------------------------------------------------------------------ sauvegarde
func vers_dict() -> Dictionary:
	return {"eveil": eveil if eveille else -1.0, "maitrises": maitrises.duplicate(), "vus": _vus.duplicate()}


func depuis_dict(d: Dictionary) -> void:
	eveil = float(d.get("eveil", -1.0))
	eveille = eveil >= 0.0
	maitrises = d.get("maitrises", {}).duplicate()
	_nb_dates = -1
	for k in maitrises:
		maitrises[k] = float(maitrises[k])
	_vus = d.get("vus", {}).duplicate()
	if eveille:
		# savoirs maîtrisés sans date (vieille sauvegarde) : comptés depuis l'éveil
		for tch in Donnees.technologies:
			if Technologies.etat(tch["id"]) == Technologies.MAITRISEE and not maitrises.has(tch["id"]):
				maitrises[tch["id"]] = eveil
