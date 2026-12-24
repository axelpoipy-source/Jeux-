extends Node
## Les aqueducs de la carte (demande d'Axel du 24/12 : « il commence avec rien, il finit avec rien ») :
## depuis chaque fontaine d'arrivée (objet « aqueduc » : true, chez le joueur comme chez les voisins), on
## cherche l'eau douce la plus proche, puis on pose les travées, de la grande roue qui puise dans la
## rivière jusqu'à la fontaine de la ville. Le tracé contourne les bâtiments ; on passe sous les arches.
## Un chantier montre d'avance tout son tracé, et les arches se dressent depuis l'eau à mesure qu'on bâtit.
##
## Un tracé : {"pas": "eennn…" (de la fontaine vers l'eau, une lettre par travée), "roue": [x, y] (de la
## dernière travée à la roue)}. Il est gardé avec l'objet (ObjetCarte.trajet) ou avec le chantier.
## Réglages et dessins : data/carte/aqueduc.json.

const COTES := {"n": Vector2(0, -1), "e": Vector2(1, 0), "s": Vector2(0, 1), "o": Vector2(-1, 0)}
const ENVERS := {"n": "s", "e": "o", "s": "n", "o": "e"}
const CASE_INDEX := 128.0

var carte: Node = null
var sauf: Node = null              # chantier qu'on déplace : il ne se gêne pas lui-même
var _groupes: Dictionary = {}      # fontaine, chantier ou plan en main -> {"sig", "noeuds", "places", "piles"}
var _recherches: Dictionary = {}   # fontaine ou plan en main -> Recherche en cours
var _index: Dictionary = {}        # case -> [groupe…] : ce qui passe par là
var _a_degager: Array = []         # places de travées où la végétation reste à couper
var _attente := 0.0


func conf() -> Dictionary:
	return Donnees.aqueduc


func configurer(k: Node) -> void:
	carte = k


static func amene_l_eau(def: Dictionary) -> bool:
	return def.get("aqueduc", false)


## La recette r pose-t-elle une fontaine d'aqueduc ?
static func recette_d_aqueduc(r: Dictionary) -> bool:
	return amene_l_eau(Donnees.objets.get(str(r.get("place_objet", "")), {}))


# ------------------------------------------------------------------ chercher l'eau
## Le chemin le plus court, en travées, d'une fontaine à l'eau douce. Le calcul se partage entre les images.
class Recherche:
	var origine: Vector2
	var trajet := {}               # le tracé trouvé, {} s'il n'y en a pas
	var fini := false
	var _c: Node
	var _t: Dictionary
	var _maille: float
	var _gene: Array = []
	var _files: Array = []         # coût -> [cases] à regarder
	var _cout := 0
	var _limite := 1 << 30         # au-delà, on se contente de la rive proche déjà trouvée
	var _vus: Dictionary = {}      # case -> [coût, lettre d'arrivée, longueur]
	var _faits: Dictionary = {}

	func _init(carte: Node, fontaine: Vector2, conf: Dictionary) -> void:
		_c = carte
		_t = conf["trace"]
		_maille = float(conf["maille_u"])
		origine = fontaine - Vector2(0, float(conf["fontaine"]["pied_u"]))
		var r := _maille * float(_t["travees_max"])
		if carte.cite != null:
			_gene = carte.cite.obstacles(Rect2(origine - Vector2(r, r), Vector2(r, r) * 2.0)).filter(
				func(z): return not z.has_point(fontaine - Vector2(0, 6))).map(_au_sol)
		_vus[Vector2i.ZERO] = [0, "", 0]
		_files = [[Vector2i.ZERO]]
		_departs = str(conf["fontaine"]["depart"])

	var _departs := ""

	## Le haut d'un bâtiment n'est que son toit : une travée peut passer derrière lui, pas sur ses murs.
	func _au_sol(z: Rect2) -> Rect2:
		var toit := maxf(0.0, z.size.y * float(_t["toit"]) - 4.0)
		return Rect2(z.position.x, z.position.y + toit, z.size.x, z.size.y - toit)

	func avancer(budget_us: int) -> void:
		var fin := Time.get_ticks_usec() + budget_us
		while not fini:
			if _cout >= _files.size() or _cout > _limite:
				fini = true
				return
			if _files[_cout].is_empty():
				_cout += 1
				continue
			_regarder(_files[_cout].pop_back())
			if Time.get_ticks_usec() > fin:
				return

	func _regarder(k: Vector2i) -> void:
		if _faits.has(k):
			return
		_faits[k] = true
		var ici: Array = _vus[k]
		if k != Vector2i.ZERO:
			var roue := _eau_en(k)
			if roue != Vector2.INF:
				# trop près, il ne puise pas encore : il enjambe une petite rivière, jamais un lac ni un fleuve
				if ici[2] >= int(_t["travees_min"]) and trajet.is_empty():
					_retenir(k, roue)
				# une rive toute proche se garde en réserve : un peu plus loin, l'ouvrage a plus d'allure
				if ici[2] >= int(_t["travees_voulues"]):
					_retenir(k, roue)
					fini = true
				if ici[2] >= int(_t["travees_min"]) or _c.eau_bloque(origine + Vector2(k) * _maille + roue):
					return
		if ici[2] >= int(_t["travees_max"]):
			return
		for l in COTES:
			if k == Vector2i.ZERO and not l in _departs:
				continue
			var v := k + Vector2i(COTES[l])
			if _faits.has(v) or _barre(v):
				continue
			var cout: int = ici[0] + 2 + (2 * int(_t["virage"]) if ici[1] != "" and ici[1] != l else 0)
			if _vus.has(v) and _vus[v][0] <= cout:
				continue
			_vus[v] = [cout, l, ici[2] + 1]
			while _files.size() <= cout:
				_files.append([])
			_files[cout].append(v)

	func _barre(k: Vector2i) -> bool:
		var e := Vector2(_t["emprise_u"][0], _t["emprise_u"][1])
		var z := Rect2(origine + Vector2(k) * _maille - e, e * 2.0)
		return _gene.any(func(g): return g.intersects(z))

	## L'eau douce sous la travée k ou tout contre elle : où tremper la roue, ou INF.
	func _eau_en(k: Vector2i) -> Vector2:
		var p := origine + Vector2(k) * _maille
		var mieux := Vector2.INF
		var note := INF
		for dy in [12, 4, -4, -14, 20]:
			for dx in [0, -10, 10, -20, 20]:
				var d := Vector2(dx, dy)
				var n: float = absf(dx) + absf(dy - 12.0)
				if n < note and _douce(p + d) and _douce(p + d + Vector2(7, 0)) and _douce(p + d - Vector2(7, 0)):
					note = n
					mieux = d
		return mieux

	func _douce(p: Vector2) -> bool:
		return _c.eau_a(p) in _eaux

	var _eaux: Array:
		get:
			if _eaux.is_empty():
				_eaux = _t["eaux"].map(func(x): return int(x))
			return _eaux

	func _retenir(k: Vector2i, roue: Vector2) -> void:
		var pas := ""
		while k != Vector2i.ZERO:
			pas = _vus[k][1] + pas
			k -= Vector2i(COTES[_vus[k][1]])
		trajet = {"pas": pas, "roue": [roue.x, roue.y]}
		_limite = _cout + 2 * int(_t["detour_max"])


## Le tracé d'un aqueduc dont la fontaine serait en p, tout de suite ; {} si aucune eau n'est à portée.
func chercher(p: Vector2) -> Dictionary:
	var r := Recherche.new(carte, p, conf())
	r.avancer(1 << 40)
	return r.trajet


## Le plan qu'on tient à la main montre d'où viendra l'eau. Renvoie la raison d'un refus, ou "".
func viser(plan: Node2D, p: Vector2) -> String:
	var r: Recherche = _recherches.get(plan)
	var pied := p - Vector2(0, float(conf()["fontaine"]["pied_u"]))
	if r == null or r.origine != pied:
		_defaire(plan)
		r = Recherche.new(carte, p, conf())
		_recherches[plan] = r
	return "" if not r.fini or not r.trajet.is_empty() else str(conf()["refus"])


# ------------------------------------------------------------------ suivre ce qui est posé
func _process(delta: float) -> void:
	for o in _recherches.keys():
		if not is_instance_valid(o) or o.is_queued_for_deletion():
			_recherches.erase(o)
			continue
		var r: Recherche = _recherches[o]
		if not r.fini:
			r.avancer(int(conf()["trace"]["budget_us"]))
			if r.fini:
				_trouve(o, r)
			break          # une seule recherche par image
	if not _a_degager.is_empty():
		_degager(_a_degager.pop_back())
	_attente -= delta
	if _attente > 0.0:
		return
	_attente = 0.3
	maj()


## Regarde les fontaines et les chantiers de la carte, et met leurs travées à jour.
func maj() -> void:
	for o in _groupes.keys():
		if not is_instance_valid(o) or o.is_queued_for_deletion():
			_defaire(o)
	for o in carte.places + (carte.vivant.noeuds if carte.vivant != null else []):
		if not is_instance_valid(o) or o.is_queued_for_deletion() or not "trajet" in o:
			continue
		if amene_l_eau(o.def):
			if not o.trajet.is_empty():
				_montrer(o, o.position, o.trajet, 1.0)
			elif not Etat.invite and not _recherches.has(o):
				# partie d'avant, mode créatif, ville voisine : l'eau reste à trouver
				_recherches[o] = Recherche.new(carte, o.position, conf())
		elif o.chantier.has("trajet"):
			_montrer(o, o.position, o.chantier["trajet"], _part_batie(o))


func _trouve(o: Node2D, r: Recherche) -> void:
	if not "trajet" in o:
		if not r.trajet.is_empty():
			_montrer(o, r.origine + Vector2(0, float(conf()["fontaine"]["pied_u"])), r.trajet, -1.0)
		return
	if not r.trajet.is_empty():
		o.trajet = r.trajet
		_recherches.erase(o)
		maj()
	elif carte.vivant != null and carte.vivant.noeuds.has(o):
		# une ville sans eau proche n'a pas d'aqueduc
		carte.vivant.noeuds.erase(o)
		o.queue_free()


func _part_batie(o: Node) -> float:
	var cout: Dictionary = carte.camp.recette(str(o.chantier.get("recette", ""))).get("cout", {}) if carte.camp != null else {}
	var total := 0
	var fait := 0
	for id in cout:
		total += int(cout[id])
		fait += int(o.chantier.get("depose", {}).get(id, 0))
	return float(fait) / maxf(1.0, total)


# ------------------------------------------------------------------ poser les travées
## Les travées d'un tracé, de la fontaine à l'eau : [{"p": pied, "cotes": "eo", "tour": tournant ou bout}].
func travees(p: Vector2, trajet: Dictionary) -> Array:
	var res := []
	var pas := str(trajet["pas"])
	var q := p - Vector2(0, float(conf()["fontaine"]["pied_u"]))
	for i in pas.length():
		q += COTES[pas[i]] * float(conf()["maille_u"])
		var cotes: String = ENVERS[pas[i]] + (pas[i + 1] if i + 1 < pas.length() else "")
		var ordre := ""
		for l in COTES:
			if l in cotes:
				ordre += l
		res.append({"p": q, "cotes": ordre, "tour": not ordre in ["ns", "eo"]})
	return res


## part : ce qui est bâti, depuis l'eau (1 : tout ; moins de 0 : un plan qu'on tient, qui ne gêne rien).
func _montrer(o: Node2D, p: Vector2, trajet: Dictionary, part: float) -> void:
	var l := travees(p, trajet)
	var baties := int(floor(maxf(part, 0.0) * l.size()))
	var sig := str([p, trajet, baties, part < 0.0])
	if _groupes.get(o, {}).get("sig", "") == sig:
		return
	var neuf: bool = not _groupes.has(o)
	_defaire(o)
	var g := {"sig": sig, "noeuds": [], "places": [], "piles": []}
	_groupes[o] = g
	var d: Dictionary = conf()["dessins"]
	var pale := Color(1, 1, 1, float(d["opacite_plan"]))
	for i in l.size():
		var t: Dictionary = l[i]
		var debout: bool = i >= l.size() - baties
		var teinte := Color.WHITE if debout else pale
		if debout:
			var om := _dessin(g, "ombre_" + t["cotes"], t["p"], Color(1, 1, 1, float(d["opacite_ombre"])))
			om.offset = -om.texture.get_size() * Vector2(0.5, 0.0) - Vector2(0, float(conf()["maille_u"]) * 0.5)
			om.z_as_relative = false
			om.z_index = int(d["z_ombre"])
			var demi: Array = conf()["sol"]["tour_u" if t["tour"] else "pile_u"]
			g["piles"].append(Rect2(t["p"] - Vector2(demi[0], demi[1]), Vector2(demi[0], demi[1]) * 2.0))
		_dessin(g, "travee_" + t["cotes"], t["p"], teinte)
		if part >= 0.0:
			var dg: Array = conf()["sol"]["degage_u"]
			g["places"].append(Rect2(t["p"].x - dg[0], t["p"].y - dg[1], dg[0] * 2.0, dg[1] + dg[2]))
	# la première travée entre dans la tour de la fontaine : juste devant elle, le canal finit au-dessus de l'eau
	var bras := _dessin(g, "bras_" + str(trajet["pas"])[0], p + Vector2(0, 0.1), Color.WHITE if part >= 1.0 else pale)
	bras.offset.y -= float(conf()["fontaine"]["pied_u"])
	var roue := FabriqueSprites.creer(d["noria"]["sprite"])
	roue.position = l[-1]["p"] + Vector2(float(trajet["roue"][0]), float(trajet["roue"][1]) + float(d["noria"]["enfonce_u"]))
	_accrocher(g, roue, Color.WHITE if baties > 0 else pale)
	if part >= 0.0:
		for z in g["places"]:
			for c in _cases(z):
				if not _index.has(c):
					_index[c] = []
				if not g in _index[c]:
					_index[c].append(g)
		if neuf:
			_a_degager.append_array(g["places"])


func _dessin(g: Dictionary, nom: String, p: Vector2, teinte: Color) -> Sprite2D:
	var d: Dictionary = conf()["dessins"]
	var s := Sprite2D.new()
	s.texture = Donnees.texture("%s/%s.png" % [d["dossier"], nom])
	s.centered = false
	s.offset = Vector2(-s.texture.get_size().x * 0.5, -float(d["pied_px"]) / Donnees.ECHELLE_ART)
	s.position = p
	_accrocher(g, s, teinte)
	return s


func _accrocher(g: Dictionary, s: Node2D, teinte: Color) -> void:
	s.modulate = teinte
	if carte.cycle != null:
		s.material = carte.cycle.materiau_saison
	carte.objets.add_child(s)
	g["noeuds"].append(s)


func _defaire(o) -> void:       # non typé : la fontaine a pu disparaître
	if not _groupes.has(o):
		return
	var g: Dictionary = _groupes[o]
	for s in g["noeuds"]:
		if is_instance_valid(s):
			s.queue_free()
	for z in g["places"]:
		for c in _cases(z):
			if _index.has(c):
				_index[c].erase(g)
				if _index[c].is_empty():
					_index.erase(c)
	_groupes.erase(o)


## Arbres, buissons et pierres laissent la place aux travées.
func _degager(z: Rect2) -> void:
	for o in carte.autour(z.get_center(), z.size.length() * 0.5):
		if z.has_point(o.position) and carte.cite != null and carte.cite.naturel(o):
			carte.enlever(o)


# ------------------------------------------------------------------ ce que la carte demande
func _cases(z: Rect2) -> Array:
	var res := []
	var a := Vector2i((z.position / CASE_INDEX).floor())
	var b := Vector2i((z.end / CASE_INDEX).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			res.append(Vector2i(x, y))
	return res


## Rien ne pousse au pied des arches (carte._poser).
func reserve(p: Vector2) -> bool:
	for g in _index.get(Vector2i((p / CASE_INDEX).floor()), []):
		if g["places"].any(func(z): return z.has_point(p)):
			return true
	return false


## Une pile barre-t-elle le passage en p (carte.libre) ? Sous les arches, on passe.
func bloque(p: Vector2, r: float) -> bool:
	for g in _index.get(Vector2i((p / CASE_INDEX).floor()), []):
		if g["piles"].any(func(z): return z.grow(r * 0.6).has_point(p)):
			return true
	return false


## Le sol que tiennent les aqueducs dans une région : on n'y bâtit pas.
func emprises(region: Rect2) -> Array:
	var res := []
	var e := Vector2(conf()["maille_u"], conf()["maille_u"]) * 0.5
	for o in _groupes:
		if o == sauf:
			continue
		for z in _groupes[o]["places"]:
			var pied: Vector2 = z.position + Vector2(conf()["sol"]["degage_u"][0], conf()["sol"]["degage_u"][1])
			var s := Rect2(pied - Vector2(e.x, 14), Vector2(e.x * 2.0, 28))
			if s.intersects(region):
				res.append(s)
	return res


func gene(r: Rect2) -> bool:
	return not emprises(r).is_empty()
