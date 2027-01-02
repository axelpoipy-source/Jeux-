extends Node3D
## Les fosses de mine à ciel ouvert en 3D (règles et formes : scripts/gisements.gd, data/gisements.json). Le sol se
## creuse pour de vrai : chaque morceau de terrain demande ici ses trous ; quand une fosse avance, il se refait. Au fond,
## le minerai mis au jour ; au bord, les déblais et les bois des mineurs.

const M := 16.0
var vue: Node3D
var _vues: Dictionary = {}            # fosse (instance) -> {"etape", "noeud", "o"}
var _dans := 0.0
var _peint: Dictionary = {}           # fosse (clé) -> l'étape que montre le sol en ce moment


## Les fosses qui creusent le morceau m, dont voici les données : [place, part creusée, graine, minerai].
func trous(m: Vector2i, d: Dictionary) -> Array:
	var carte: Node = vue.carte
	var res := []
	for o in d["objets"]:
		var def: Dictionary = Donnees.objets.get(o["id"], {})
		if def.has("fosse"):
			var us := int((carte.etats.get(o["cle"], {}) as Dictionary).get("usages", 0))
			var la := _connu(def)
			for k in _vues:
				if is_instance_valid(_vues[k]["o"]) and _vues[k]["o"].cle == o["cle"]:
					us = maxi(us, _vues[k]["o"].usages)
					la = _vues[k]["o"].visible
			if us > 0 or la and not carte.retires.has(o["cle"]):
				res.append(_trou(def, o["pos"].round(), us))
				_peint[o["cle"]] = Gisements.etape(def, us)
			else:
				_peint.erase(o["cle"])
	var cadre := Rect2(Vector2(m) * carte.n * M, Vector2.ONE * carte.n * M).grow(Gisements.emprise({"fosse": ""}) + 30.0)
	for o in carte.places:
		if is_instance_valid(o) and o.def.has("fosse") and cadre.has_point(o.position):
			res.append(_trou(o.def, o.position, o.usages))
			_peint[_cle(o)] = Gisements.etape(o.def, o.usages)
	return res


func _cle(o: Node) -> String:
	return o.cle if o.cle != "" else "i%d" % o.get_instance_id()


## Sait-on voir ce minerai ? (bloc « visible_si » de l'objet)
func _connu(def: Dictionary) -> bool:
	var c: Dictionary = def.get("visible_si", {})
	return c.is_empty() or Technologies.etat(str(c["technologie"])) in c.get("etats", ["maitrisee"])


func _trou(def: Dictionary, p: Vector2, usages: int) -> Array:
	var part := float(Gisements.etape(def, usages)) / float(Gisements.conf()["fosse"]["etapes"])
	return [p, part, hash(Vector2i(p)), str(def["fosse"])]


## Ce que les trous ôtent au sol en p : [mètres, nudité, part de paroi].
func creux(l: Array, p: Vector2) -> Vector3:
	var res := Vector3.ZERO
	for t in l:
		var d: Vector2 = (p - t[0]) / M
		if d.length_squared() > 90.0:
			continue
		var c := Gisements.creux(t[1], d, vue.trouble(p.x * 1.3, p.y * 1.3), t[2])
		if c.y > res.y:
			res = c
	return res


## La teinte du sol remué : la terre sur les replats, la roche veinée de minerai sur les marches.
func teinte(l: Array, p: Vector2, c: Vector3) -> Color:
	var t: Array = l[0]
	for x in l:
		if x[0].distance_squared_to(p) < t[0].distance_squared_to(p):
			t = x
	var g: float = vue.trouble(p.x * 2.1 + 300.0, p.y * 2.1)
	var terre := Color(str(Gisements.conf()["fosse"]["terre"])).lightened(0.10 * g)
	var tons: Array = vue.conf["mines"]["teintes"][t[3]]
	var roche := Color(str(tons[0])).lerp(Color(str(tons[1])), smoothstep(0.1, 0.5, g))
	var coeur := 1.0 - smoothstep(0.15, 0.95, p.distance_to(t[0]) / M / maxf(1.0, Gisements.rayon_m(t[1])))
	# la marche montre sa roche ; un replat reste en terre ; et plus on descend, moins il fait clair
	return terre.lerp(roche.darkened(0.12 * c.z), clampf(c.z * 0.9 + coeur * 0.55, 0.0, 1.0)).darkened(clampf(c.x * 0.11, 0.0, 0.3))


func _process(delta: float) -> void:
	_dans -= delta
	if not vue.active or _dans > 0.0 or vue.sous_terre or vue.dedans >= 0:
		return
	_dans = 0.3
	var la := {}
	for o in _gisements_autour(vue.ici(), 900.0):
		if o.visible:
			la[o.get_instance_id()] = o
	for k in _vues.keys():
		if not la.has(k):
			_ranger(k)
	for k in la:
		_suivre(k, la[k])


## Les gisements de chaque morceau, relevés une fois : relire trois fois par seconde tout le décor alentour donnait
## un à-coup à chaque fois.
var _releve: Dictionary = {}           # morceau -> [combien d'objets, le dernier, ses gisements]


func _gisements_autour(p: Vector2, r: float) -> Array:
	var res := []
	var cote: float = vue.carte.case_u * vue.carte.n
	for m in _releve.keys():
		if not vue.carte.morceaux.has(m):
			_releve.erase(m)
	for m in vue.carte.morceaux:
		if not Rect2(p, Vector2.ZERO).grow(r + 48.0).intersects(Rect2(Vector2(m) * cote, Vector2(cote, cote))):
			continue
		var l: Array = vue.carte.morceaux[m]["noeuds"]
		var dernier: int = l[-1].get_instance_id() if not l.is_empty() and is_instance_valid(l[-1]) else 0
		var e: Array = _releve.get(m, [])
		if e.is_empty() or e[0] != l.size() or e[1] != dernier:
			e = [l.size(), dernier, l.filter(func(o): return is_instance_valid(o) and "def" in o and o.def.has("fosse"))]
			_releve[m] = e
		res.append_array(e[2])
	for o in vue.carte.places:
		if is_instance_valid(o) and "def" in o and o.def.has("fosse"):
			res.append(o)
	return res.filter(func(o): return is_instance_valid(o) and p.distance_to(o.position) <= r + 48.0)


func _ranger(k: int) -> void:
	if is_instance_valid(_vues[k]["noeud"]):
		_vues[k]["noeud"].queue_free()
	vue.formes.retirer("mine%d" % k)
	# gommée en créatif : le sol se referme
	if not is_instance_valid(_vues[k]["o"]) and _vues[k]["posee"]:
		_remodeler(_vues[k]["p"])
	_vues.erase(k)


func _suivre(k: int, o: Node) -> void:
	var e := Gisements.etape(o.def, o.usages)
	if not _vues.has(k):
		_vues[k] = {"etape": -1, "noeud": null, "o": o, "p": o.position, "posee": o.cle == "", "y": INF, "fini": false}
	var v: Dictionary = _vues[k]
	if not vue.pret_a(o.position):
		return
	var y: float = vue.hauteur(o.position)
	if e != int(v["etape"]):
		if int(_peint.get(_cle(o), -1)) != e:            # un morceau qui vient de se bâtir a déjà ses trous
			_remodeler(o.position)
		v["etape"] = e
		v["y"] = INF
	if absf(y - float(v["y"])) > 0.01 or o.epuise != v["fini"]:
		v["y"] = y
		v["fini"] = o.epuise
		_habiller(k, o, e)


func _remodeler(p: Vector2) -> void:
	var r := Gisements.emprise({"fosse": ""}) + 24.0
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			vue.a_refaire[vue.carte.morceau_de(p + Vector2(x, y) * r)] = true


## Ce qui se dresse dans la fosse et autour : le minerai au fond, tant qu'il y en a ; les déblais à mesure.
func _habiller(k: int, o: Node, e: int) -> void:
	var v: Dictionary = _vues[k]
	if is_instance_valid(v["noeud"]):
		v["noeud"].queue_free()
	vue.formes.retirer("mine%d" % k)
	var n := Node3D.new()
	add_child(n)
	v["noeud"] = n
	var part := float(e) / float(Gisements.conf()["fosse"]["etapes"])
	var g := absi(hash(Vector2i(o.position)))
	if not o.epuise:
		_poser(n, k, "affleure_%s" % o.def["fosse"], o.position, float(g % 628) / 100.0, lerpf(0.75, 1.1, part) if e > 0 else 0.34)
	var r := (Gisements.rayon_m(part) + 1.1) * M
	var pente := float(absi(hash(Vector2i(o.position))) % 628) / 100.0
	var c: Dictionary = vue.conf["mines"]
	for x in c["bord"]:                # [modèle, à partir de quelle part, angle depuis la pente, en plus du bord (m)]
		if part >= float(x[1]):
			var a := pente + deg_to_rad(float(x[2]))
			var p: Vector2 = o.position + Vector2.from_angle(a) * (r + float(x[3]) * M)
			_poser(n, k, str(x[0]), p, -a + PI / 2.0, lerpf(0.75, 1.1, part))


func _poser(n: Node3D, k: int, nom: String, p: Vector2, tourne: float, ech: float) -> void:
	if not vue.existe(nom) or vue.carte.eau_a(p) != 0:
		return
	var s: Node3D = vue.scene(nom)
	n.add_child(s)
	s.transform = Transform3D(Basis(Vector3.UP, tourne).scaled(Vector3.ONE * ech), vue.vers3(p))
	vue.formes.poser("mine%d" % k, nom, p, s.transform.basis)
