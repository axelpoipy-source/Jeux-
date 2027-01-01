extends Node2D
## Une force que la cité produit et distribue (demande d'Axel du 01/01 : « l'électricité à gérer », puis « des moteurs
## à charbon pour entraîner des arbres et transmettre le mouvement ») : des sources brûlent leur combustible, des
## lignes tirées du doigt (scripts/ligne_energie.gd) la portent, et ce qu'elles touchent est servi dans l'ordre que le
## joueur a choisi. Deux sortes : scripts/vapeur.gd (data/vapeur.json) et scripts/courant.gd (data/courant.json).
##
## Tout ce qui se tient forme un réseau : une source, les lignes qui en partent, celles qui s'y accrochent. Chaque
## réseau compte pour lui : une centrale ne sert que ce qui lui est relié.
## État, Etat.cite[cle()] : {"marche", "eteints", "servis" : [clés de bâtiments], "ordre" : {clé : 0 d'abord, 1 ensuite},
## "rues" : {numéro : part servie}, "part" : habitants servis 0..1, "bilan" : {"donne", "peut", "veut"}, "du" : {ressource : fraction
## due}, "anciennes" : centrales d'avant les lignes, qui servent toute la cité comme avant, "charge" : {clé : foyers
## servis une journée}, "recharge" : [clés], "jour_et_nuit" : champs solaires d'avant les accumulateurs}.

signal change

const Ligne := preload("res://scripts/ligne_energie.gd")
const DABORD := 0
const ENSUITE := 1
const ETEINT := 2

var cite: Node2D = null
var partie: Node = null
var lignes: Node2D = null
var _groupes: Array = []               # les réseaux : [{"sources", "lignes", "clients", "rues", "long"}]
var _empreinte := 0
var _donnaient: Array = []             # ce qui donnait au compte d'avant


func configurer(c: Node2D, p: Node) -> void:
	cite = c
	partie = p
	lignes = Ligne.new()
	lignes.reseau = self
	add_child(lignes)
	lignes.configurer(c)


## À dire par chaque sorte : ses réglages, où l'état est rangé, et le bloc « camp » qu'elle lit.
func conf() -> Dictionary:
	return {}


func cle() -> String:
	return ""


func connu() -> bool:
	return cite.existe() and Technologies.etat(str(conf()["savoir"])) == Technologies.MAITRISEE


func etat() -> Dictionary:
	return Etat.cite.get(cle(), {})


func bloc(o: Node) -> Dictionary:
	var c = o.def.get("camp", {})
	return c.get(cle(), {}) if c is Dictionary else {}


static func cle_de(o: Node) -> String:
	return "%d,%d" % [roundi(o.position.x), roundi(o.position.y)]


# ------------------------------------------------------------------ ce qui produit, ce qui demande
## Les bâtiments finis qui produisent : [{"cle", "o", "b", "r" : sa place au sol}].
func sources() -> Array:
	return partie.camp.batiments().filter(func(o): return bloc(o).has("produit") and o.chantier.is_empty()).map(_fiche)


## Ce qui demande de la force : [{"cle", "o" ou "lot", "b", "r"}].
func clients() -> Array:
	return partie.camp.batiments().filter(func(o): return bloc(o).has("demande") and o.chantier.is_empty()).map(_fiche)


func _fiche(o: Node) -> Dictionary:
	return {"cle": cle_de(o), "o": o, "id": str(o.def["id"]), "b": bloc(o), "r": partie.camp._rect_objet(o)}


## Les rues d'habitations que la force éclaire ; aucune pour la vapeur.
func _eclaire_les_rues() -> bool:
	return false


## Habitants par rue, d'après les places de ses maisons finies : {numéro : habitants}.
func _gens_des_rues() -> Dictionary:
	var places := {}
	var n := 0.0
	for l in cite.lots():
		if l["t"] == "maisons" and cite.bati(l):
			var p := float(cite.places_de(cite._batiment("maisons", l["r"])))
			places[int(l["q"])] = float(places.get(int(l["q"]), 0.0)) + p
			n += p
	for k in places:
		places[k] = places[k] / n * cite.population()
	return places


# ------------------------------------------------------------------ ce qui se tient
func groupes() -> Array:
	var s := sources()
	var c := clients()
	var finies: Array = lignes.toutes().filter(func(r): return int(r["fait"]) > 1)
	var e := hash([s.map(func(x): return x["cle"]), c.map(func(x): return x["cle"]), finies.map(func(r): return [r["k"], r["fait"]]),
		Etat.cite.get("quartiers", []).map(func(q): return q["k"]) if _eclaire_les_rues() else [], etat().get("anciennes", []), Etat.creatif])
	if e != _empreinte or _groupes.any(func(g): return g["sources"].any(func(x): return not is_instance_valid(x["o"])) or g["clients"].any(func(x): return x.has("o") and not is_instance_valid(x["o"]))):
		_empreinte = e
		_groupes = _relier(s, c, finies)
		lignes.montrer_les_branches(_groupes)
	return _groupes


func _relier(s: Array, c: Array, finies: Array) -> Array:
	var l: Dictionary = conf()["ligne"]
	var bouts := []                       # tout ce qui peut se tenir : sources, puis lignes
	for x in s:
		bouts.append({"source": x, "r": x["r"]})
	for r in finies:
		var pts: PackedVector2Array = cite.trait_de(r).slice(0, int(r["fait"]))
		bouts.append({"ligne": r, "pts": pts, "r": _cadre(pts)})
	var de := range(bouts.size())         # à quel réseau chacun appartient
	for i in bouts.size():
		for j in i:
			if de[i] != de[j] and _se_touchent(bouts[i], bouts[j], l):
				var garde: int = de[j]
				var part: int = de[i]
				for k in de.size():
					if de[k] == part:
						de[k] = garde
	var par := {}
	for i in bouts.size():
		if not par.has(de[i]):
			par[de[i]] = {"sources": [], "lignes": [], "bouts": [], "clients": [], "rues": [], "long": 0.0, "partout": false}
		var g: Dictionary = par[de[i]]
		g["bouts"].append(bouts[i])
		if bouts[i].has("source"):
			g["sources"].append(bouts[i]["source"])
			g["partout"] = g["partout"] or Etat.creatif or bouts[i]["source"]["cle"] in etat().get("anciennes", [])
		else:
			g["lignes"].append(bouts[i]["ligne"])
			g["long"] += float(bouts[i]["pts"].size() - 1) * float(Donnees.cite["rues"]["trait_pas_u"])
	var res: Array = par.values()
	# d'abord les réseaux qui ont une source : un bâtiment touché par deux lignes va à celle qui peut le servir
	res.sort_custom(func(a, b): return int(a["sources"].is_empty()) < int(b["sources"].is_empty()))
	for x in c:
		var a := _le_plus_pres(res, [x["r"]], float(l["portee_u"]), float(l["portee_source_u"]))
		if not a.is_empty():
			a["g"]["clients"].append(x.merged({"de": a["de"], "vers": a["vers"]}))
	if _eclaire_les_rues():
		for q in Etat.cite["quartiers"]:
			var places := []
			for p in cite.trait_de(q):
				places.append(Rect2(p, Vector2.ZERO))
			if places.is_empty() and q.has("w"):
				places.append(Rect2(float(q["x"]), float(q["y"]), float(q["w"]), float(q["h"])))
			var a := _le_plus_pres(res, places, float(l["portee_rue_u"]), float(l["portee_rue_u"]))
			if not a.is_empty():
				a["g"]["rues"].append({"k": int(q["k"]), "de": a["de"], "vers": a["vers"]})
	return res


static func _cadre(pts: PackedVector2Array) -> Rect2:
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return r


## Le point du rectangle le plus proche de p.
static func bord(r: Rect2, p: Vector2) -> Vector2:
	return p.clamp(r.position, r.end)


static func ecart(a: Rect2, b: Rect2) -> float:
	return Vector2(maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x)), maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))).length()


func _se_touchent(a: Dictionary, b: Dictionary, l: Dictionary) -> bool:
	if ecart(a["r"], b["r"]) > float(l["portee_source_u"]):
		return false
	if a.has("source") and b.has("source"):
		return true
	if a.has("source") or b.has("source"):
		var r: Rect2 = a["r"] if a.has("source") else b["r"]
		return Array(b["pts"] if a.has("source") else a["pts"]).any(func(p): return bord(r, p).distance_to(p) <= float(l["portee_source_u"]))
	var pres := float(l["jointure_u"])    # le bout de l'une contre l'autre
	for paire in [[a, b], [b, a]]:
		for bout in [paire[0]["pts"][0], paire[0]["pts"][-1]]:
			for p in paire[1]["pts"]:
				if p.distance_to(bout) <= pres:
					return true
	return false


## Le réseau qui passe le plus près de ces places : {"g", "de" : son point, "vers" : le bord touché}, ou {}.
func _le_plus_pres(res: Array, places: Array, portee: float, portee_source: float) -> Dictionary:
	if places.is_empty():
		return {}
	var tout: Rect2 = places[0]
	for r in places:
		tout = tout.merge(r)
	for avec in [true, false]:            # un réseau sans source ne sert que de dernier recours
		var mieux := {}
		var d := INF
		for g in res:
			if g["sources"].is_empty() == avec:
				continue
			for b in g["bouts"]:
				var loin := portee_source if b.has("source") else portee
				if ecart(b["r"], tout) > minf(loin, d):
					continue
				for r in places:
					if b.has("source"):
						var e := ecart(b["r"], r)
						if e <= loin and e < d:
							var vers := bord(r, b["r"].get_center())
							d = e
							mieux = {"g": g, "de": bord(b["r"], vers), "vers": vers}
					else:
						for p in b["pts"]:
							var q := bord(r, p)
							var e := q.distance_to(p)
							if e <= loin and e < d:
								d = e
								mieux = {"g": g, "de": p, "vers": q}
		if not mieux.is_empty():
			return mieux
		if avec:
			for g in res:
				if g["partout"]:
					return {"g": g, "de": Vector2.INF, "vers": Vector2.INF}
	return {}


# ------------------------------------------------------------------ le compte de la journée
func compter(dj: float) -> void:
	if not connu():
		return
	var e := _etat_neuf()
	var dit: Dictionary = conf()["textes"]
	var avant := [e["servis"].duplicate(), e["rues"].duplicate(), e["marche"].duplicate()]
	var bilan := {"donne": 0.0, "peut": 0.0, "veut": 0.0}
	var gens := _gens_des_rues() if _eclaire_les_rues() else {}
	e["servis"] = []
	e["rues"] = {}
	e["marche"] = []
	e["recharge"] = []
	_donnaient = avant[2]
	for k in e["charge"].keys():          # une salle démolie ne garde plus rien
		if not sources().any(func(x): return x["cle"] == k):
			e["charge"].erase(k)
	var servis := 0.0
	var relies := {}
	for g in groupes():
		servis += _servir(g, dj, e, gens, bilan)
		for x in g["clients"]:
			relies[x["cle"]] = not g["sources"].is_empty()
		for r in g["rues"]:
			relies["r%d" % r["k"]] = not g["sources"].is_empty()
	for x in clients():                   # ce qui n'est relié à rien demande quand même
		if not relies.has(x["cle"]) and ordre(x["cle"]) != ETEINT:
			bilan["veut"] += float(x["b"]["demande"])
	for k in gens:
		if not relies.has("r%d" % k) and ordre("rues") != ETEINT:
			bilan["veut"] += gens[k] * float(conf().get("par_habitant", 0.0))
	e["bilan"] = bilan
	e["part"] = clampf(servis / maxf(1.0, cite.population()), 0.0, 1.0) if _eclaire_les_rues() else 0.0
	var change_t: bool = avant != [e["servis"], e["rues"], e["marche"]]
	if not sources().is_empty() and avant[2].is_empty() != e["marche"].is_empty() and e.get("vu", false):
		# une source qu'on éteint soi-même, qui attend le matin, ou dont plus rien n'a besoin, n'est pas une panne
		if not e["marche"].is_empty():
			if not e.get("nuit", false):
				cite.prevenir(str(dit["retour"]))
			e["nuit"] = false
		elif sources().any(attend_le_jour):
			e["nuit"] = true
			if not e.get("nuit_dite", false):      # une seule fois : ensuite, on le sait
				e["nuit_dite"] = true
				cite.prevenir(str(dit["nuit"]))
		elif not _de_plein_gre(e):
			cite.prevenir(str(dit["panne"]))
	e["vu"] = true
	_prevenir_du_combustible(e)
	if change_t:
		cite._memo.clear()
		_servis_changes()
		change.emit()


func _etat_neuf() -> Dictionary:
	if not Etat.cite.has(cle()):
		Etat.cite[cle()] = {"v": 2}
	var e: Dictionary = Etat.cite[cle()]
	if not e.has("v"):                    # une partie d'avant les lignes : ses centrales servent encore toute la ville
		e["v"] = 1
		e["anciennes"] = sources().map(func(x): return x["cle"])
	if int(e["v"]) < 2:                   # d'avant les accumulateurs : ses champs solaires donnent aussi la nuit
		e["v"] = 2
		e["jour_et_nuit"] = sources().filter(func(x): return x["b"].get("jour", false)).map(func(x): return x["cle"])
	for paire in [["marche", []], ["eteints", []], ["servis", []], ["ordre", {}], ["rues", {}], ["part", 0.0], ["du", {}], ["anciennes", []], ["charge", {}], ["recharge", []], ["jour_et_nuit", []]]:
		if not e.has(paire[0]):
			e[paire[0]] = paire[1]
	return e


## Un réseau, ce qu'il peut et ce qu'on lui demande. Les sources s'allument une par une, d'abord celles qui ne brûlent
## rien : ce dont on n'a pas besoin ne brûle rien. Renvoie les habitants servis.
func _servir(g: Dictionary, dj: float, e: Dictionary, gens: Dictionary, bilan: Dictionary) -> float:
	var demandes := []                    # [ordre, 0 bâtiment ou 1 rue, clé, ce qu'il faut]
	for x in g["clients"]:
		demandes.append([ordre(x["cle"]), 0, x["cle"], float(x["b"]["demande"])])
	var par := float(conf().get("par_habitant", 0.0))
	if g["partout"] and g["bouts"].size() > 0 and gens.is_empty() and _eclaire_les_rues():
		gens[-1] = float(cite.population())      # des gens, et pas encore de rue : la centrale les éclaire au milieu du camp
		g["rues"] = g["rues"].filter(func(r): return r["k"] >= 0) + [{"k": -1, "de": Vector2.INF, "vers": Vector2.INF}]
	for r in g["rues"]:
		demandes.append([ordre("rues"), 1, r["k"], float(gens.get(r["k"], 0.0)) * par])
	demandes = demandes.filter(func(d): return d[0] != ETEINT)
	demandes.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1] if a[1] != b[1] else str(a[2]) < str(b[2]))
	var veut: float = demandes.reduce(func(s, d): return s + d[3], 0.0)
	var frotte: float = g["long"] / 100.0 * float(conf()["ligne"].get("perte_par_100_u", 0.0))
	var besoin: float = veut + frotte if veut > 0.0 else 0.0
	var donne := 0.0
	var pretes: Array = g["sources"].filter(func(x): return not x["cle"] in e["eteints"])
	var gardes: Array = pretes.filter(func(x): return x["b"].has("garde"))
	pretes.sort_custom(func(a, b): return _rang(a) < _rang(b))
	for x in pretes:
		if x["b"].has("garde"):           # les accumulateurs : ce qui leur manque au départ, pour finir la nuit avant de rallumer une chaudière
			var p := minf(_debit(x, e, dj), maxf(0.0, besoin - donne))
			bilan["peut"] += _debit(x, e, dj)
			if Etat.creatif or p > 0.0:
				donne += p
				e["marche"].append(x["cle"])
				if not Etat.creatif:
					e["charge"][x["cle"]] = maxf(0.0, charge(x) - p * dj)
			continue
		var peut := _a_de_quoi(x["b"].get("brule", []), dj, e["du"])
		var produit := produit_de(x, dj)
		bilan["peut"] += produit if peut >= 0 else 0.0
		# ce qui ne brûle rien travaille aussi pour remplir les accumulateurs
		var a_remplir: bool = x["b"].get("brule", []).is_empty() and gardes.any(func(a): return charge(a) < float(a["b"]["garde"]))
		if peut >= 0 and produit > 0.0 and (donne < besoin or a_remplir or Etat.creatif):
			_bruler(x["b"].get("brule", []), peut, dj, e["du"])
			donne += produit
			e["marche"].append(x["cle"])
	var surplus := maxf(0.0, donne - besoin)
	for x in gardes:                      # ce dont personne n'a besoin se garde, avec un peu de perte
		if surplus > 0.0 and not x["cle"] in e["marche"]:
			var place := (float(x["b"]["garde"]) - charge(x)) / maxf(0.0001, dj * float(x["b"]["rendement"]))
			var prend := minf(minf(surplus, float(x["b"]["produit"])), place)
			if prend > 0.0:
				surplus -= prend
				e["charge"][x["cle"]] = charge(x) + prend * dj * float(x["b"]["rendement"])
				e["recharge"].append(x["cle"])
	bilan["donne"] += donne
	bilan["veut"] += besoin
	var reste := INF if Etat.creatif and donne > 0.0 else donne - frotte
	var servis := 0.0
	for d in demandes:
		if reste <= 0.0:
			break
		if d[1] == 0:
			if reste >= d[3]:             # une machine tourne ou ne tourne pas
				reste -= d[3]
				e["servis"].append(d[2])
		else:
			var part := minf(1.0, reste / d[3]) if d[3] > 0.0 else 1.0
			reste -= d[3] * part
			e["rues"][str(d[2])] = part
			servis += float(gens.get(d[2], 0.0)) * part
	return servis


## Dans quel ordre les sources s'allument : celles qui ne brûlent rien, puis les accumulateurs bien remplis, puis les
## plus puissantes, et en dernier recours les accumulateurs presque vides. Ceux qui donnaient déjà continuent jusqu'au
## bout : sinon la chaudière et eux se relaieraient sans cesse.
func _rang(x: Dictionary) -> float:
	if x["b"].has("garde"):
		return -1e12 if x["cle"] in _donnaient or charge(x) >= float(x["b"]["garde"]) * float(x["b"]["reprise"]) else 1e12
	return -INF if x["b"].get("brule", []).is_empty() else -float(x["b"]["produit"])


# ------------------------------------------------------------------ le soleil et les accumulateurs
## Ce que garde un bâtiment à accumulateurs (« garde »), en foyers servis une journée entière.
func charge(x: Dictionary) -> float:
	return clampf(float(etat().get("charge", {}).get(x["cle"], 0.0)), 0.0, float(x["b"].get("garde", 0.0)))


## Ce qu'il peut donner pendant dj.
func _debit(x: Dictionary, _e: Dictionary, dj: float) -> float:
	return minf(float(x["b"]["produit"]), charge(x) / dj) if dj > 0.0 else float(x["b"]["produit"]) if charge(x) > 0.0 else 0.0


## Ce que donne une source pendant dj : tout, sauf celles qui vivent du soleil (« jour »), muettes la nuit. Les champs
## solaires d'une partie d'avant les accumulateurs donnent comme alors, jour et nuit.
func produit_de(x: Dictionary, dj := 0.0) -> float:
	var p := float(x["b"]["produit"])
	if not x["b"].get("jour", false) or Etat.creatif:
		return p
	if x["cle"] in etat().get("jour_et_nuit", []):
		return float(x["b"]["avant"])
	return p * _part_de_jour(dj)


## La part de jour dans les dj journées qui viennent de passer ; pour un instant, 1 ou 0.
func _part_de_jour(dj: float) -> float:
	var j: Array = conf()["jour"]
	var n := 1 if dj < 0.02 else 20
	var clair := 0
	for i in n:
		var h := fposmod(Etat.heure() - dj * i / n, 1.0)
		clair += int(h >= float(j[0]) and h < float(j[1]))
	return float(clair) / n


## Une source qui attend seulement le matin.
func attend_le_jour(x: Dictionary) -> bool:
	return x["b"].get("jour", false) and produit_de(x) <= 0.0


## La première façon dont on a la matière pour dj : son rang, 0 s'il n'y a rien à brûler, -1 s'il en manque.
func _a_de_quoi(facons: Array, dj: float, du: Dictionary) -> int:
	if facons.is_empty() or Etat.creatif:
		return 0
	for i in facons.size():
		var f: Dictionary = facons[i]
		if f.keys().all(func(id): return en_stock(id) >= ceili(float(du.get(id, 0.0)) + float(f[id]) * dj)):
			return i
	return -1


func _bruler(facons: Array, i: int, dj: float, du: Dictionary) -> void:
	if facons.is_empty() or Etat.creatif:
		return
	for id in facons[i]:
		du[id] = float(du.get(id, 0.0)) + float(facons[i][id]) * dj
		var n := int(du[id])
		if n > 0:
			du[id] = float(du[id]) - n
			_prendre(id, n)


func en_stock(id: String) -> int:
	return cite.stock(id) + int(Etat.reserve.get(id, 0))


## Dans les matières de la cité d'abord, puis dans la réserve de la tribu.
func _prendre(id: String, n: int) -> void:
	var ici: int = mini(n, cite.stock(id))
	if ici > 0:
		Etat.cite["stock"][id] = float(Etat.cite["stock"][id]) - ici
	if n > ici:
		var avant: String = Etat.portee_stock
		Etat.portee_stock = "tout"
		Etat.retirer({id: n - ici})
		Etat.portee_stock = avant


func _de_plein_gre(e: Dictionary) -> bool:
	return sources().all(func(x): return x["cle"] in e["eteints"] or _a_de_quoi(x["b"].get("brule", []), 0.01, e["du"]) >= 0)


# ------------------------------------------------------------------ le combustible qui reste
## Ce que brûlent par journée les sources allumées : {ressource : quantité}.
func brule_par_jour() -> Dictionary:
	var res := {}
	for x in sources():
		if x["cle"] in etat().get("marche", []):
			var facons: Array = x["b"].get("brule", [])
			var i := _a_de_quoi(facons, 0.01, etat()["du"])
			if i >= 0 and not facons.is_empty():
				for id in facons[i]:
					res[id] = float(res.get(id, 0.0)) + float(facons[i][id])
	return res


## Combien de journées tiendra cette source : INF si elle ne brûle rien. Toutes celles qui brûlent la même chose se la partagent.
func autonomie(x: Dictionary) -> float:
	var facons: Array = x["b"].get("brule", [])
	if facons.is_empty() or Etat.creatif:
		return INF
	var j := 0.0
	var par := brule_par_jour()
	for f in facons:                      # quand la première matière est finie, la suivante prend le relais
		j += f.keys().reduce(func(m, id): return minf(m, en_stock(id) / maxf(float(f[id]), float(par.get(id, 0.0)))), INF)
	return j


func _prevenir_du_combustible(e: Dictionary) -> void:
	var courte := INF
	for x in sources():
		if x["cle"] in e["marche"]:
			courte = minf(courte, autonomie(x))
	var seuil := float(conf()["alerte_jours"])
	if courte < seuil and not e.get("alerte", false):
		e["alerte"] = true
		cite.prevenir(str(conf()["textes"]["bientot"]))
	elif courte > seuil * 1.5 and courte < INF:
		e["alerte"] = false


# ------------------------------------------------------------------ ce que décide le joueur
func ordre(quoi: String) -> int:
	return int(etat().get("ordre", {}).get(quoi, ENSUITE if quoi == "rues" else DABORD))


func allumee(x: Dictionary) -> bool:
	return not x["cle"] in etat().get("eteints", [])


func sert(cle_: String) -> bool:
	return cle_ in etat().get("servis", [])


## « quoi » : la clé d'une source (valeur 0 éteinte, 1 allumée), d'un bâtiment ou « rues » (valeur : son ordre).
func regler(quoi: String, valeur: int) -> void:
	if Etat.invite:
		Etat.pour_hote.emit("energie", [cle(), quoi, valeur], false)
		return
	var e := _etat_neuf()
	if sources().any(func(x): return x["cle"] == quoi):
		e["eteints"].erase(quoi)
		if valeur == 0:
			e["eteints"].append(quoi)
	elif quoi == "rues" or clients().any(func(x): return x["cle"] == quoi):
		e["ordre"][quoi] = clampi(valeur, DABORD, ETEINT)
	compter(0.0)
	change.emit()


## Un bâtiment qui demande et que rien ne sert.
func coupe(o: Node) -> bool:
	return bloc(o).has("demande") and not Etat.creatif and not sert(cle_de(o))


## Ce bâtiment est-il touché par une ligne qui mène à une source ? (pour dire s'il manque une ligne, ou de la force)
func relie(cle_: String) -> bool:
	return groupes().any(func(g): return not g["sources"].is_empty() and g["clients"].any(func(x): return x["cle"] == cle_))


## Un point que la force atteint : une source qui marche, ou une ligne qui en vient, passe tout près.
func sous_tension(p: Vector2) -> bool:
	if Etat.creatif:
		return connu()
	var marche: Array = etat().get("marche", [])
	for g in groupes():
		if g["sources"].any(func(x): return x["cle"] in marche) and (g["partout"] or not _le_plus_pres([g], [Rect2(p, Vector2.ZERO)],
				float(conf()["ligne"]["portee_rue_u"]), float(conf()["ligne"]["portee_rue_u"])).is_empty()):
			return true
	return false


func _servis_changes() -> void:
	pass
