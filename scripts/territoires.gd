class_name Territoires
extends RefCounted
## Les terres entre les cités (idée 8, Axel, 26/12) : forêts, carrières, argilières et pâturages que l'on tient en y
## plantant sa borne et en y laissant une garde. Elles rapportent chaque jour ; les voisins en prennent aussi, et
## contestent les nôtres. On prend les leurs par les armes (action « terre » de data/diplomatie.json, sur le terrain
## comme toute campagne) ou par la paix (data/campagne.json). Contenu et nombres : data/territoires.json.
##
## État : etat()["terres"] = {"terre:k": {"x", "y", "s" sorte, "nom", "a": "" (à personne), "nous" ou la clé d'un
## voisin, "depuis", "route"}}. La garde est un envoi qui reste là-bas ({"id": "garde", "terre", "escorte", "unites"}) :
## ses hommes et leurs armes se comptent comme ceux de tout envoi (scripts/diplomatie.gd). Le renfort en route a l'id
## « borner », la garde qui rentre « releve ».

var diplo: Node


func _init(d: Node) -> void:
	diplo = d


static func conf() -> Dictionary:
	return Donnees.territoires


func _dire(cle: String, valeurs) -> void:
	diplo.cite.prevenir(Donnees.phrase(str(conf()["messages"][cle]), valeurs))


func etat() -> Dictionary:
	return diplo.etat()


func terres() -> Dictionary:
	return etat().get("terres", {})


func terre(cle: String) -> Dictionary:
	return terres().get(cle, {})


static func est(cle: String) -> bool:
	return cle.begins_with("terre:")


static func lieu(t: Dictionary) -> Vector2:
	return Vector2(float(t["x"]), float(t["y"]))


static func sorte(t: Dictionary) -> Dictionary:
	for s in conf()["sortes"]:
		if s["id"] == t.get("s", ""):
			return s
	return conf()["sortes"][-1]


## Les bornes se connaissent : on peut en planter.
func ouvertes() -> bool:
	return diplo._maitrisee(str(conf()["technologie"]))


## Les terres que tient ce camp : « nous », la clé d'un voisin, ou "" pour les terres libres.
func de(qui: String) -> Array:
	return terres().keys().filter(func(k): return str(terres()[k]["a"]) == qui)


## Le blason planté là : 0 pour nous, -1 pour personne.
func blason(t: Dictionary) -> int:
	return -1 if t["a"] == "" else 0 if t["a"] == "nous" else int(diplo.voisin(str(t["a"])).get("blason", 1))


# ------------------------------------------------------------------ trouver les terres
## Un essai par seconde : la graine dit où, le pays dit quoi.
func _chercher() -> void:
	var c: Dictionary = conf()["lieux"]
	var e := etat()
	var l: Dictionary = e.get_or_add("terres", {})
	var k := int(e.get("terres_essai", 0))
	if l.size() >= int(c["nombre"]) or k >= int(c["essais"]):
		return
	e["terres_essai"] = k + 1
	var rng: RandomNumberGenerator = diplo._hasard(["terre", k])
	var p: Vector2 = (diplo.cite.centre() + Vector2.from_angle(rng.randf() * TAU) * diplo._entre(c["rayon_u"], sqrt(rng.randf()))).round()
	if l.values().any(func(t): return lieu(t).distance_to(p) < float(c["ecart_u"])) \
			or diplo.voisins().values().any(func(v): return Vector2(float(v["x"]), float(v["y"])).distance_to(p) < float(c["ville_u"])):
		return
	var carte: Node = diplo.cite.carte
	for i in 9:                                   # la borne et le hameau, au sec
		if carte.eau_a(p + (Vector2.from_angle(i * TAU / 8.0) * float(c["sec_u"]) if i < 8 else Vector2.ZERO)) != 0:
			return
	var s := _que_donne(p, l)
	if s.is_empty():
		return
	var pris: Array = l.values().map(func(t): return t["nom"])
	var noms: Array = s["lieux"].filter(func(n): return not n in pris)
	l["terre:%d" % k] = {"x": p.x, "y": p.y, "s": s["id"], "nom": noms[rng.randi() % noms.size()], "a": "", "depuis": 0.0}
	diplo.change.emit()


## De l'argile près d'une rive, de la pierre au pied des monts, sinon selon le biome ; jamais trop de la même.
func _que_donne(p: Vector2, deja: Dictionary) -> Dictionary:
	var c: Dictionary = conf()["lieux"]
	var carte: Node = diplo.cite.carte
	var autour := func(r: float) -> Array: return range(12).map(func(i): return p + Vector2.from_angle(i * TAU / 12.0) * r)
	for s in conf()["sortes"]:
		if deja.values().filter(func(t): return t["s"] == s["id"]).size() >= int(c["meme_max"]):
			continue
		if s.get("eau", false) and autour.call(float(c["eau_u"])).any(func(q): return carte.eau_a(q) != 0):
			return s
		if s.get("mont", false) and autour.call(float(c["mont_u"])).any(func(q): return _mont(q)):
			return s
		if carte.biome_a(p) in s.get("biomes", []):
			return s
	return {}


func _mont(p: Vector2) -> bool:
	var carte: Node = diplo.cite.carte
	return str(carte.gen.terrains[carte.sommet(roundi(p.x / carte.case_u), roundi(p.y / carte.case_u))[0]]["id"]) in conf()["lieux"]["monts"]


## Rien ne pousse au pied d'une borne (scripts/caravanes.gd, reserve).
func reserve(p: Vector2) -> bool:
	return terres().values().any(func(t): return t["a"] != "" and _au_pied(t, p))


## La clairière d'une borne : plus longue par devant, où une cime cacherait la garde.
static func _au_pied(t: Dictionary, p: Vector2) -> bool:
	var d := p - lieu(t)
	var r := float(conf()["lieux"]["degage_u"])
	return absf(d.x) < r and d.y > -r * 0.6 and d.y < r * 1.3


func _degager(t: Dictionary) -> void:
	for m in diplo.cite.carte.morceaux.values():
		for o in m["noeuds"].duplicate():
			if is_instance_valid(o) and o.get("def") != null and _au_pied(t, o.position) and diplo.cite.naturel(o):
				m["noeuds"].erase(o)
				m["solides"].erase(o)
				o.queue_free()


# ------------------------------------------------------------------ le temps
func compter(dj: float) -> void:
	_chercher()
	for cle in de("nous"):
		_recolter(cle, dj)
	if not ouvertes() or Etat.creatif:
		return
	var e := etat()
	if not e.has("terres_eux"):
		var rng: RandomNumberGenerator = diplo._hasard(["terres"])
		e["terres_eux"] = diplo.jour() + diplo._entre(conf()["voisins"]["prend_jours"], rng.randf())
		e["terres_litige"] = diplo.jour() + diplo._entre(conf()["litige"]["ecart_jours"], rng.randf())
	if diplo.jour() >= float(e["terres_eux"]):
		var n: int = diplo._numero()
		e["terres_eux"] = diplo.jour() + diplo._entre(conf()["voisins"]["prend_jours"], diplo._hasard(["terres_eux", n]).randf())
		_les_voisins_prennent()
	_disputer(dj * diplo._jour_s())


## Ce qu'une terre rapporte en ce moment, par jour.
func rend(cle: String) -> float:
	var t := terre(cle)
	var c: Dictionary = conf()["tenir"]
	var essor := clampf((diplo.jour() - float(t.get("depuis", 0.0))) / float(c["essor_jours"]), 0.0, 1.0) if t["a"] == "nous" else 1.0
	return float(sorte(t)["par_jour"]) * lerpf(0.5, 1.0, essor) * (1.0 if t["a"] != "nous" or gardes(cle) > 0 else float(c["sans_garde"]))


func _recolter(cle: String, dj: float) -> void:
	var id := str(sorte(terre(cle))["donne"])
	var n := rend(cle) * dj
	if id == "vivres":
		diplo._engranger(n)
		return
	var s: Dictionary = Etat.cite["stock"]
	s[id] = maxf(float(s.get(id, 0.0)), minf(float(diplo.cite.stock_max()), float(s.get(id, 0.0)) + n))


## Les brigands n'aiment pas les routes que nos gardes surveillent (scripts/caravanes.gd, danger).
func routes_sures() -> float:
	return pow(float(conf()["tenir"]["route_sure"]), de("nous").filter(func(k): return gardes(k) > 0).size())


# ------------------------------------------------------------------ la garde
func garde(cle: String) -> Dictionary:
	for x in etat().get("envois", []):
		if x["id"] == "garde" and x["terre"] == cle:
			return x
	return {}


func gardes(cle: String) -> int:
	return int(garde(cle).get("escorte", 0))


## Le renfort en marche, ou {}.
func en_route(cle: String) -> Dictionary:
	for x in etat().get("envois", []):
		if x["id"] == "borner" and x["terre"] == cle and not x.has("fait"):
			return x
	return {}


## Pourquoi l'on ne peut pas y envoyer de monde, ou "".
func refus(cle: String) -> String:
	var t := terre(cle)
	var mots: Dictionary = Donnees.diplomatie["refus"]
	if t.is_empty() or not t["a"] in ["", "nous"]:
		return str(mots["deja"])
	if not ouvertes():
		return str(conf()["textes"]["sans_savoir"]) % str(Donnees.technologies_par_id[conf()["technologie"]]["nom"])
	if not en_route(cle).is_empty():
		return str(mots["route"])
	if diplo.cite.perils.en_cours("attaque"):
		return str(mots["attaque"])
	if places(cle) <= 0:
		return str(conf()["textes"]["plein"])
	if diplo.au_camp() < mini(int(conf()["tenir"]["garde_min"]), places(cle)):
		return str(mots["soldats"]) % int(conf()["tenir"]["garde_min"])
	if t["a"] == "" and not Etat.creatif:
		var cout: Dictionary = conf()["tenir"]["cout"]
		var manque: Array = cout.keys().filter(func(m): return diplo.cite.perils.a_de_quoi(m) < int(cout[m]))
		if not manque.is_empty():
			return str(mots["manque"]) % ", ".join(manque.map(func(m): return Donnees.nom_ressource(m)))
	return diplo.caravanes.refus(cle)


func places(cle: String) -> int:
	return int(conf()["tenir"]["garde_max"]) - gardes(cle)


## Un ordre du joueur : « envoyer » n hommes (la borne avec eux si la terre est libre) ou « rappeler » la garde.
func ordonner(cle: String, id: String, n: int) -> bool:
	if id == "rappeler":
		if garde(cle).is_empty():
			return false
		_relever(garde(cle))
		_dire("rappel", str(terre(cle)["nom"]))
		diplo.change.emit()
		return true
	if id != "envoyer" or refus(cle) != "":
		return false
	n = clampi(n, 1, mini(diplo.au_camp(), places(cle)))
	var t := terre(cle)
	if t["a"] == "" and not Etat.creatif:
		for m in conf()["tenir"]["cout"]:
			for i in int(conf()["tenir"]["cout"][m]):
				diplo.cite._puiser(m)
	var x := {"id": "borner", "k": diplo._numero(), "v": "", "terre": cle, "t": 0.0, "escorte": n, "unites": diplo.armee.partir(n), "attelage": diplo.caravanes._attelage(), "chars": 1 if t["a"] == "" else 0}
	x.merge(diplo.caravanes.voyage(cle, "route"))
	etat()["envois"].append(x)
	_dire("partis" if t["a"] == "" else "renfort", str(t["nom"]))
	diplo.change.emit()
	return true


## Ils y sont : la borne se plante, la garde s'installe ou s'étoffe.
func arriver(x: Dictionary) -> void:
	var cle := str(x["terre"])
	var t := terre(cle)
	if t.is_empty() or not t["a"] in ["", "nous"]:
		if not t.is_empty():
			_dire("trop_tard", str(diplo.voisin(t["a"]).get("nom", "")))
		return
	var libre: bool = t["a"] == ""
	if libre:
		_planter(cle, "nous")
	_dire("tenue" if libre else "arrive_renfort", str(t["nom"]))
	_installer(cle, x)


## Cette troupe devient la garde, ou la rejoint.
func _installer(cle: String, x: Dictionary) -> void:
	var g := garde(cle)
	if g.is_empty():
		for c in ["fait", "par", "attend", "halte"]:
			x.erase(c)
		x["id"] = "garde"
		return
	g["escorte"] = int(g["escorte"]) + int(x["escorte"])
	g["unites"].append_array(x["unites"])
	x["unites"] = []
	x["escorte"] = 0
	x["t"] = float(x["d"]) * 2.0


func _planter(cle: String, qui: String) -> void:
	var t := terre(cle)
	t["a"] = qui
	t["depuis"] = diplo.jour()
	_degager(t)
	if qui == "nous":
		if diplo.cite.carte.atlas != null:            # nos gens y dessinent la carte
			diplo.cite.carte.atlas.decouvrir(lieu(t), true)
		Etat.signaler("borne_posee")


## La garde rentre par où elle est venue.
func _relever(x: Dictionary) -> void:
	x.merge({"id": "releve", "fait": true, "par": "route", "t": float(x["d"]), "chars": 0}, true)


# ------------------------------------------------------------------ les voisins
func _les_voisins_prennent() -> void:
	var c: Dictionary = conf()["voisins"]
	var mieux := []
	var loin := float(c["portee_u"])
	for cle in de(""):
		for v in diplo.voisins():
			var x: Dictionary = diplo.voisin(v)
			var d := Vector2(float(x["x"]), float(x["y"])).distance_to(lieu(terre(cle)))
			if d < loin and not x["vassal"] and de(v).size() < int(c["tant_max"]):
				loin = d
				mieux = [cle, v]
	if mieux.is_empty():
		return
	_planter(mieux[0], mieux[1])
	_dire("eux", [str(diplo.voisin(mieux[1])["nom"]), str(terre(mieux[0])["nom"])])
	diplo.change.emit()


## Le litige en cours : {"terre", "v", "n", "t", "d"}, ou {}.
func litige() -> Dictionary:
	return etat().get("litige", {})


func _disputer(dt: float) -> void:
	var e := etat()
	var l := litige()
	if not l.is_empty():
		l["t"] = float(l["t"]) + dt
		if float(l["t"]) >= float(l["d"]):
			_trancher(l)
		return
	if diplo.jour() < float(e["terres_litige"]):
		return
	var c: Dictionary = conf()["litige"]
	var rng: RandomNumberGenerator = diplo._hasard(["litige", diplo._numero()])
	e["terres_litige"] = diplo.jour() + diplo._entre(c["ecart_jours"], rng.randf())
	if diplo.cite.perils.en_cours("attaque") or not diplo.campagne().is_empty():      # une seule affaire à la fois
		return
	var qui: Array = diplo.voisins().keys().filter(func(v):
		var x: Dictionary = diplo.voisin(v)
		return not x["alliance"] and not x["vassal"] and diplo.jour() >= float(x["treve"]) and (x["guerre"] or float(x["relation"]) <= float(c["relation_max"])))
	var mieux := INF
	for cle in de("nous"):
		for v in qui:
			var d: float = Vector2(float(diplo.voisin(v)["x"]), float(diplo.voisin(v)["y"])).distance_to(lieu(terre(cle)))
			if d < mieux:
				mieux = d
				l = {"terre": cle, "v": v}
	if not l.is_empty():
		contester(l["terre"], l["v"])


## Ce voisin marche sur une de nos terres.
func contester(cle: String, v: String) -> void:
	var c: Dictionary = conf()["litige"]
	var n := clampi(roundi(diplo.guerriers(diplo.voisin(v)) * float(c["part"])), 2, int(c["part_max_garde"]))
	etat()["litige"] = {"terre": cle, "v": v, "n": n, "t": 0.0, "d": maxf(float(c["delai_s"]), diplo.caravanes.duree(cle, "route") * float(c["marge"]))}
	_dire("litige", [str(diplo.voisin(v)["nom"]), str(terre(cle)["nom"]), n])
	diplo.change.emit()


## Chance de garder cette terre contre ceux qui viennent.
func chance(l: Dictionary) -> float:
	var c: Dictionary = conf()["litige"]
	var nous: float = diplo.armee.force(garde(l["terre"]).get("unites", [])) * float(c["place"])
	if nous <= 0.0:
		return 0.0
	var r := pow(nous / maxf(0.5, float(l["n"]) * float(diplo.voisin(l["v"]).get("arme", 1.0))), float(c["nettete"]))
	return clampf(r / (1.0 + r), 0.05, 0.96)


func _trancher(l: Dictionary) -> void:
	etat()["litige"] = {}
	var cle := str(l["terre"])
	var t := terre(cle)
	var v: Dictionary = diplo.voisin(l["v"])
	if t.get("a", "") != "nous" or v.is_empty() or v["vassal"] or v["alliance"]:
		return
	var c: Dictionary = conf()["litige"]
	var g := garde(cle)
	if g.is_empty():
		_planter(cle, l["v"])
		_dire("sans_garde", [str(v["nom"]), str(t["nom"])])
		diplo.change.emit()
		return
	var tenu: bool = diplo._hasard(["litige", cle, diplo._numero()]).randf() < chance(l)
	var tombes := roundi(int(g["escorte"]) * float(c["pertes"][0 if tenu else 1]))
	var blesses: int = diplo._tomber(tombes, g["unites"], tenu)
	g["escorte"] = int(g["escorte"]) - tombes
	v["perdus"] = minf(float(v["guerriers_max"]) - 1.0, float(v["perdus"]) + int(l["n"]) * (float(c["eux"]) if tenu else float(c["pertes"][0])))
	diplo._rapprocher(v, float(c["relation"]))
	diplo.armee._moral(4.0 if tenu else -4.0)
	if tenu:
		_dire("defendue", [str(t["nom"]), tombes - blesses, blesses])
		Etat.signaler("terre_defendue")
	else:
		_relever(g)
		_planter(cle, l["v"])
		_dire("perdue", [str(v["nom"]), str(t["nom"]), tombes - blesses, blesses])
	diplo.change.emit()


# ------------------------------------------------------------------ prendre une terre à un voisin
## Une campagne contre une terre l'a emporté : notre borne remplace la leur, quelques hommes restent.
func conquerir(x: Dictionary) -> void:
	var cle := str(x["terre"])
	_planter(cle, "nous")
	var n := mini(int(conf()["tenir"]["garde"]), int(x["n"]) - 1)
	if n <= 0:
		return
	var g := {"id": "garde", "k": diplo._numero(), "v": "", "terre": cle, "t": float(x["d"]), "d": x["d"], "escorte": n, "unites": diplo.armee.detacher(x["unites"], n),
		"pts": x["pts"], "attelage": 0, "chars": 0}
	x["n"] = int(x["n"]) - n
	etat()["envois"].append(g)


## Ils nous cèdent une terre à la paix : la plus proche de chez nous. Vrai s'il y en avait une.
func ceder(v: String) -> bool:
	var l := de(v)
	if l.is_empty():
		return false
	l.sort_custom(func(a, b): return lieu(terre(a)).distance_to(diplo.cite.centre()) < lieu(terre(b)).distance_to(diplo.cite.centre()))
	_planter(l[0], "nous")
	_dire("cedee", [str(diplo.voisin(v)["nom"]), str(terre(l[0])["nom"])])
	return true


# ------------------------------------------------------------------ l'influence de chacun, pour la carte du monde
## Ce qui pèse sur la carte : [[position, rayon, blason]]. Un peuple soumis se peint à nos couleurs.
func sources() -> Array:
	var c: Dictionary = conf()["influence"]
	if Etat.cite.is_empty() or not diplo.cite.existe():
		return []
	var res := [[diplo.cite.centre(), minf(float(c["cite"][2]), float(c["cite"][0]) + diplo.cite.population() * float(c["cite"][1])), 0]]
	for v in diplo.voisins().values():
		res.append([Vector2(float(v["x"]), float(v["y"])), minf(float(c["voisin"][2]), float(c["voisin"][0]) + float(v.get("habitants", 0)) * float(c["voisin"][1])), 0 if v["vassal"] else int(v["blason"])])
	for t in terres().values():
		if t["a"] != "":
			var b := blason(t)
			res.append([lieu(t), float(c["borne"]), 0 if t["a"] != "nous" and diplo.voisin(t["a"]).get("vassal", false) else b])
	return res.slice(0, int(c["sources_max"]))
