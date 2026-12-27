class_name Armee
extends RefCounted
## L'équipement des soldats (Axel, 24/12) : chaque combattant porte ce qu'on a vraiment fabriqué et mis dans la
## réserve. Peu nombreux, on les équipe un par un ; au-delà, par escouades puis par bataillons entiers.
## Contenu : data/armee.json. État : etat()["unites"] pour ceux qui sont là, x["unites"] pour un envoi parti
## (scripts/diplomatie.gd). Une unité : {"k", "n" hommes, "eq": {place: {pièce: combien}}, "veut": {place: pièce}}.
## Les gradés sont comptés dans « rg » : {"1" aguerris, "2" vétérans, "3" vieille garde} ; « surnom » : le nom gagné au feu.
## « veut » reste : une pièce qui manque est prise dès qu'elle arrive dans la réserve.

const MIEUX := "mieux"
const TOUT := "tout"

var diplo: Node
var _tombes: Array = []               # le rang de ceux qui viennent de tomber (tomber, puis soigner)


func _init(d: Node) -> void:
	diplo = d


static func conf() -> Dictionary:
	return Donnees.armee


static func piece(id: String) -> Dictionary:
	return conf()["pieces"].get(id, {})


static func places() -> Array:
	return conf()["places"].map(func(p): return p["id"])


static func force_piece(id: String) -> float:
	return float(piece(id).get("force", 0.0))


## Les pièces d'une place, de la meilleure à la moins bonne.
static func pieces_de(place: String) -> Array:
	var res: Array = conf()["pieces"].keys().filter(func(id): return piece(id)["place"] == place)
	res.sort_custom(func(a, b): return force_piece(a) > force_piece(b))
	return res


## Celles que le joueur connaît : il en a, ou il sait les fabriquer.
func connues(place: String) -> Array:
	return pieces_de(place).filter(func(id): return dispo(id) > 0 or _portees(id) > 0 or commandes().has(id) or recette_connue(id))


static func recette_de(id: String) -> Dictionary:
	for r in Donnees.recettes:
		if r.get("produit", {}).has(id):
			return r
	return {}


static func recette_connue(id: String) -> bool:
	var r := recette_de(id)
	var savoir := str(r.get("requiert", {}).get("technologie", ""))
	return not r.is_empty() and (savoir == "" or Technologies.etat(savoir) == Technologies.MAITRISEE)


func _portees(id: String) -> int:
	return unites().reduce(func(s, u): return s + int(u["eq"].get(str(piece(id)["place"]), {}).get(id, 0)), 0)


# ------------------------------------------------------------------ les unités
func unites() -> Array:
	var e: Dictionary = diplo.etat()
	if e.is_empty():
		return []
	if not e.has("unites"):
		e["unites"] = []
		if not Etat.invite:
			_heriter()
	return e["unites"]


func unite(k: int) -> Dictionary:
	for u in unites():
		if int(u["k"]) == k:
			return u
	return {}


## Une partie d'avant l'équipement : ses soldats gardent la lance qu'on leur voyait.
func _heriter() -> void:
	var lance: String = diplo.outil()
	var n: int = diplo.au_camp()
	accorder()
	for u in unites():
		u["eq"]["arme"] = {lance: int(u["n"])}
	for x in diplo.etat()["envois"]:
		for u in x.get("unites", []):
			u["eq"]["arme"] = {lance: int(u["n"])}
	if n > 0:
		diplo.change.emit()


func _nouvelle(n: int) -> Dictionary:
	var e: Dictionary = diplo.etat()
	e["unite_k"] = int(e.get("unite_k", 0)) + 1
	return {"k": e["unite_k"], "n": n, "eq": {}, "veut": e.get("consigne", {}).duplicate()}


static func hommes(liste: Array) -> int:
	return liste.reduce(func(s, u): return s + int(u["n"]), 0)


## Combien d'hommes par unité, selon la taille de l'armée.
func palier() -> Dictionary:
	var e: Dictionary = diplo.etat()
	var p: Array = conf()["paliers"]
	var n: int = diplo.soldats()
	var i := clampi(int(e.get("palier", 0)), 0, p.size() - 1)
	while i < p.size() - 1 and n > int(p[i]["jusqu_a"]):
		i += 1
	while i > 0 and n <= int(p[i - 1]["jusqu_a"]) * float(conf()["redescend"]):
		i -= 1
	e["palier"] = i
	return p[i]


## Accorde les unités au compte des soldats : les recrues entrent dans une unité incomplète, ceux qui
## retournent travailler rendent leurs armes.
func accorder() -> void:
	if Etat.invite:
		return
	for x in diplo.etat()["envois"]:
		if x.get("vient", false):
			continue
		var veut := int(x.get("n", x.get("escorte", 0)))
		if not x.has("unites"):
			x["unites"] = []
		_au_compte(x["unites"], veut)
	_au_compte(unites(), diplo.au_camp())
	_regrouper()
	_accueillir_les_anciens()


func _au_compte(liste: Array, veut: int) -> void:
	var taille := int(palier()["taille"])
	var manque := veut - hommes(liste)
	if manque < 0:
		_rendre_tout(_retirer(liste, -manque))
	for u in liste if manque > 0 else []:
		var place := mini(manque, taille - int(u["n"]))
		if place > 0:
			u["n"] = int(u["n"]) + place
			manque -= place
	while manque > 0:
		var u := _nouvelle(mini(manque, taille))
		if taille > 1 and not liste.is_empty():
			u["veut"] = liste[-1]["veut"].duplicate()
		liste.append(u)
		manque -= int(u["n"])


## Quand l'armée change de taille, ou qu'il reste trop d'unités à moitié vides : on refait les rangs.
func _regrouper() -> void:
	var liste := unites()
	var taille := int(palier()["taille"])
	var total := hommes(liste)
	var trop: bool = liste.size() > ceili(total / float(taille))
	if not trop and not liste.any(func(u): return int(u["n"]) > taille):
		return
	var rangs := []                       # chaque homme avec ce qu'il porte, la consigne et le surnom de son unité
	for u in liste:
		for i in int(u["n"]):
			rangs.append([homme(u, i), u["veut"], str(u.get("surnom", ""))])
	liste.clear()
	var pris := []
	while not rangs.is_empty():
		var u := _nouvelle(0)
		for r in rangs.slice(0, taille):
			_ajouter_homme(u, r[0])
			u["veut"].merge(r[1])
			if taille > 1 and not u.has("surnom") and r[2] != "" and not r[2] in pris:
				u["surnom"] = r[2]
				pris.append(r[2])
		rangs = rangs.slice(taille)
		liste.append(u)


func _ajouter_homme(u: Dictionary, h: Dictionary) -> void:
	u["n"] = int(u["n"]) + 1
	if int(h["rang"]) > 0:
		_grader(u, int(h["rang"]), 1)
	for place in places():
		if h[place] != "":
			var c: Dictionary = u["eq"].get_or_add(place, {})
			c[h[place]] = int(c.get(h[place], 0)) + 1


## Ce que porte le i-ème homme d'une unité : {"arme", "bouclier", "tete", "corps", "monture"}, "" sans rien, et son
## « rang ». Les premiers sont les mieux servis : aux anciens les meilleures pièces ; un archer n'a pas de bouclier.
static func homme(u: Dictionary, i: int) -> Dictionary:
	var res := {}
	for place in places():
		res[place] = _au_rang(u, place, i)
	res["rang"] = _grade(u, i)
	return res


static func _grade(u: Dictionary, i: int) -> int:
	for r in range(rangs().size() - 1, 0, -1):
		var k := grades(u, r)
		if i < k:
			return r
		i -= k
	return 0


static func _au_rang(u: Dictionary, place: String, i: int) -> String:
	var c: Dictionary = u["eq"].get(place, {})
	var ids := c.keys()
	ids.sort_custom(func(a, b): return _ordre(a) > _ordre(b))
	for id in ids:
		if i < int(c[id]):
			return id
		i -= int(c[id])
	return ""


static func _ordre(id: String) -> float:      # les archers au dernier rang des armés : les boucliers vont aux autres
	return force_piece(id) - (10.0 if piece(id).get("deux_mains", false) else 0.0)


## Retire n hommes, les moins bien équipés d'abord ; renvoie ce qu'ils portaient.
func _retirer(liste: Array, n: int) -> Array:
	var portaient := []
	while n > 0 and not liste.is_empty():
		var u: Dictionary = liste[0]
		for w in liste:
			if valeur(homme(w, int(w["n"]) - 1)) <= valeur(homme(u, int(u["n"]) - 1)):
				u = w
		portaient.append(_oter_le_dernier(u))
		if int(u["n"]) <= 0:
			liste.erase(u)
		n -= 1
	return portaient


func _oter_le_dernier(u: Dictionary) -> Dictionary:
	var h := homme(u, int(u["n"]) - 1)
	u["n"] = int(u["n"]) - 1
	if int(h["rang"]) > 0:
		_grader(u, int(h["rang"]), -1)
	for place in places():
		if h[place] != "":
			_compter(u, place, h[place], -1)
	return h


static func _compter(u: Dictionary, place: String, id: String, d: int) -> void:
	var c: Dictionary = u["eq"].get_or_add(place, {})
	c[id] = int(c.get(id, 0)) + d
	if int(c[id]) <= 0:
		c.erase(id)


func _rendre_tout(portaient: Array) -> void:
	for h in portaient:
		for place in places():
			if h[place] != "":
				_remettre(h[place], 1)


# ------------------------------------------------------------------ la force
## Ce que vaut un homme ainsi équipé.
static func valeur(h: Dictionary) -> float:
	var f := force_piece(h["arme"]) if h["arme"] != "" else float(conf()["mains_nues"])
	for place in places():
		if place != "arme" and h[place] != "":
			f += force_piece(h[place])
	return f + float(rangs()[int(h.get("rang", 0))]["force"])


static func force_unite(u: Dictionary) -> float:
	var n := int(u["n"])
	var armes: Dictionary = u["eq"].get("arme", {})
	var f := float(conf()["mains_nues"]) * n
	for id in armes:
		f += (force_piece(id) - float(conf()["mains_nues"])) * int(armes[id])
	for place in u["eq"]:
		if place != "arme":
			for id in u["eq"][place]:
				f += force_piece(id) * int(u["eq"][place][id])
	return f + _force_des_grades(u)


static func force(liste: Array) -> float:
	return liste.reduce(func(s, u): return s + force_unite(u), 0.0)


## La force des n meilleurs hommes au camp : ceux qui partiraient.
func force_des(n: int) -> float:
	return force(_choisir(n))


func _par_valeur() -> Array:
	var liste := unites().duplicate()
	liste.sort_custom(func(a, b): return force_unite(a) / maxi(1, int(a["n"])) > force_unite(b) / maxi(1, int(b["n"])))
	return liste


## Les n hommes qui partiraient, en unités, sans rien changer.
func _choisir(n: int) -> Array:
	var res := []
	for u in _par_valeur():
		if n <= 0:
			break
		var pris := mini(n, int(u["n"]))
		var part := {"k": u["k"], "n": 0, "eq": {}, "veut": u["veut"].duplicate()}
		if u.has("surnom"):
			part["surnom"] = u["surnom"]
		if pris == int(u["n"]):
			part["n"] = pris
			part["eq"] = u["eq"].duplicate(true)
			part["rg"] = u.get("rg", {}).duplicate()
		else:
			for i in pris:
				_ajouter_homme(part, homme(u, i))
		res.append(part)
		n -= pris
	return res


## La sorte de troupe qu'il fait (data/bataille.json « types ») : sa monture d'abord, puis son arme.
static func sorte(h: Dictionary) -> String:
	return str(piece(str(h.get("monture", ""))).get("sorte", Bataille.conf()["types_des_armes"].get(h["arme"], "lance")))


## Ces unités par sorte de troupe, pour la bataille : {type: {"n", "f" force totale, "b" boucliers}}.
static func gens(liste: Array) -> Dictionary:
	var res := {}
	for u in liste:
		var n := int(u["n"])
		if _porte(u, "monture") > 0:              # des cavaliers dans l'unité : homme par homme
			for i in n:
				var h := homme(u, i)
				var m: Dictionary = res.get_or_add(sorte(h), {"n": 0, "f": 0.0, "b": 0.0})
				m["n"] = int(m["n"]) + 1
				m["f"] = float(m["f"]) + valeur(h)
				m["b"] = float(m["b"]) + (1.0 if h["bouclier"] != "" else 0.0)
			continue
		var armes: Dictionary = u["eq"].get("arme", {})
		var nus: int = n - armes.values().reduce(func(s, x): return s + int(x), 0)
		var bou: int = u["eq"].get("bouclier", {}).values().reduce(func(s, x): return s + int(x), 0)
		var libres := maxi(1, capacite(u, "bouclier"))
		var plus := _force_des_grades(u) / maxi(1, n)      # casques, cuirasses et métier, partagés entre tous
		for place in ["tete", "corps"]:
			for id in u["eq"].get(place, {}):
				plus += force_piece(id) * int(u["eq"][place][id]) / maxi(1, n)
		for id in armes.keys() + ([""] if nus > 0 else []):
			var m := nus if id == "" else int(armes[id])
			var g: Dictionary = res.get_or_add(str(Bataille.conf()["types_des_armes"].get(id, "lance")), {"n": 0, "f": 0.0, "b": 0.0})
			var part := 0.0 if piece(id).get("deux_mains", false) else minf(1.0, float(bou) / libres)
			g["n"] = int(g["n"]) + m
			g["b"] = float(g["b"]) + m * part
			g["f"] = float(g["f"]) + m * ((float(conf()["mains_nues"]) if id == "" else force_piece(id)) + plus + part * force_piece("bouclier"))
	return res


# ------------------------------------------------------------------ les anciens
## Les rangs qu'on gagne au feu (data/armee.json « rangs ») : 0 recrue, 1 aguerri, 2 vétéran, 3 vieille garde.
static func rangs() -> Array:
	return conf()["rangs"]


## Combien d'hommes de ce rang dans l'unité ; r = 0 : de tous les rangs gagnés.
static func grades(u: Dictionary, r := 0) -> int:
	var rg: Dictionary = u.get("rg", {})
	return int(rg.get(str(r), 0)) if r > 0 else rg.values().reduce(func(s, n): return s + int(n), 0)


static func _grader(u: Dictionary, r: int, d: int) -> void:
	var rg: Dictionary = u.get_or_add("rg", {})
	rg[str(r)] = int(rg.get(str(r), 0)) + d
	if int(rg[str(r)]) <= 0:
		rg.erase(str(r))


static func _force_des_grades(u: Dictionary) -> float:
	var f := 0.0
	for r in u.get("rg", {}):
		f += float(rangs()[int(r)]["force"]) * int(u["rg"][r])
	return f


## Ce que les rangs et les surnoms de ces unités ajoutent au moral, en moyenne.
static func cran(liste: Array) -> float:
	var m := 0.0
	for u in liste:
		for r in u.get("rg", {}):
			m += float(rangs()[int(r)]["moral"]) * int(u["rg"][r])
		m += float(conf()["surnom_moral"]) * int(u["n"]) if u.has("surnom") else 0.0
	return m / maxi(1, hommes(liste))


## La part de vétérans restés au camp : à l'exercice, ils apprennent leur métier aux jeunes.
func instructeurs() -> float:
	var n := 0
	for u in unites():
		n += grades(u, 2) + grades(u, 3)
	return minf(1.0, float(n) * float(conf()["instruits_par_veteran"]) / maxi(1, hommes(unites())))


## Ceux qui reviennent du combat montent parfois d'un rang ; une unité de vétérans y gagne un nom.
func _monter_en_grade(liste: Array, gagne: bool) -> void:
	var e: Dictionary = diplo.etat()
	e["batailles"] = int(e.get("batailles", 0)) + 1
	var rng: RandomNumberGenerator = diplo._hasard(["galons", int(e["batailles"])])
	var montes := 0
	for u in liste:
		for r in range(rangs().size() - 2, -1, -1):
			var la := grades(u, r) if r > 0 else int(u["n"]) - grades(u)
			var c := float(rangs()[r]["monte"]) * (1.0 if gagne else float(conf()["monte_defaite"]))
			var k := range(la).filter(func(_i): return rng.randf() < c).size()
			if k > 0:
				montes += k
				_grader(u, r + 1, k)
				if r > 0:
					_grader(u, r, -k)
		if int(palier()["taille"]) > 1 and not u.has("surnom") and (grades(u, 2) + grades(u, 3)) * 2 >= int(u["n"]):
			_surnommer(u, rng)
	if montes > 0:
		diplo.cite.prevenir(str(conf()["textes"]["galon"]) if montes == 1 else str(conf()["textes"]["galons"]) % montes)


func _surnommer(u: Dictionary, rng: RandomNumberGenerator) -> void:
	var pris := unites().map(func(x): return x.get("surnom", ""))
	for x in diplo.etat()["envois"]:
		pris += x.get("unites", []).map(func(y): return y.get("surnom", ""))
	var libres: Array = conf()["surnoms"].filter(func(s): return not s in pris)
	if libres.is_empty():
		return
	u["surnom"] = libres[rng.randi() % libres.size()]
	diplo.cite.prevenir(str(conf()["textes"]["surnom"]) % u["surnom"])


## Les blessés guéris retrouvent leur rang dans l'unité où ils entrent.
func _accueillir_les_anciens() -> void:
	var la: Dictionary = diplo.etat().get("revenus", {})
	for r in la.keys():
		for u in unites():
			var k := mini(int(la[r]), int(u["n"]) - grades(u))
			if k > 0:
				_grader(u, int(r), k)
				la[r] = int(la[r]) - k
	diplo.etat().erase("revenus")


# ------------------------------------------------------------------ tenir une armée : moral, métier, blessés
static func tenue() -> Dictionary:
	return Donnees.bataille["armee"]


func moral() -> float:
	return float(diplo.etat().get("moral", tenue()["moral"]))


## Le moral avec lequel elle entre en bataille.
func ardeur() -> float:
	return float(tenue()["au_combat"][0]) + float(tenue()["au_combat"][1]) * moral()


func metier() -> float:
	return float(diplo.etat().get("metier", 0.0))


## Le nom qui convient à cette valeur dans « moraux » ou « metiers ».
static func rang(liste: String, x: float) -> String:
	var res := ""
	for r in tenue()[liste]:
		if x >= float(r["min"]):
			res = str(r["nom"])
	return res


func blesses() -> int:
	return diplo.etat().get("blesses", []).reduce(func(s, x): return s + int(x["n"]), 0)


func en_exercice() -> bool:
	return diplo.etat().get("exercices", false)


## Ce que l'armée mange chaque jour, en plus de ce que mange tout habitant ; en campagne, elle vit sur son sac.
func rations() -> float:
	var t := tenue()
	return 0.0 if diplo.etat().is_empty() else (diplo.soldats() - int(diplo.campagne().get("n", 0))) * (float(t["rations"]) + (float(t["exercices_rations"]) if en_exercice() else 0.0))


## Les recrues n'ont encore rien appris : l'expérience se partage.
func accueillir(avant: int, apres: int) -> void:
	if apres > avant:
		diplo.etat()["metier"] = metier() * avant / float(apres)


## liste : les unités qui se sont battues ; ceux qui en reviennent prennent parfois du galon.
func apres_bataille(gagne: bool, retraite := false, liste := []) -> void:
	var t := tenue()
	_moral(float(t["victoire" if gagne else "retraite" if retraite else "defaite"]))
	diplo.etat()["metier"] = minf(float(t["metier_max"]), metier() + float(t["bataille"]))
	_monter_en_grade(liste, gagne)


func _moral(d: float) -> void:
	diplo.etat()["moral"] = clampf(moral() + d, 0.0, 100.0)


## Des n tombés, ceux qui guériront ; ils reviennent d'eux-mêmes. Rend combien.
func soigner(n: int, terrain_tenu: bool) -> int:
	var t := tenue()
	var b := floori(n * float(t["blesses"][0 if terrain_tenu else 1]))
	if b > 0:
		_tombes.sort()                         # les anciens savent rester en vie
		var rg := {}
		for r in _tombes.slice(-b):
			if r > 0:
				rg[str(r)] = int(rg.get(str(r), 0)) + 1
		diplo.etat().get_or_add("blesses", []).append({"n": b, "jour": diplo.jour() + float(t["guerison_jours"]), "rg": rg})
	_tombes = []
	return b


func cout_du_festin() -> int:
	return ceili(diplo.au_camp() * float(tenue()["festin"]["rations"]))


## Pourquoi pas de festin (une clé de « refus »), ou "".
func refus_du_festin() -> String:
	if diplo.jour() < float(diplo.etat().get("festin", -9.0)) + float(tenue()["festin"]["attente_jours"]):
		return "deja"
	return "" if Etat.creatif or float(Etat.cite["vivres"]) >= cout_du_festin() else "vivres"


## « festin » ou « exercices » (un oui, un non). Un invité le demande à l'hôte.
func gerer(quoi: String) -> bool:
	if quoi == "chef":
		return diplo.chef.remplacer()
	if diplo.soldats() <= 0 or quoi == "festin" and refus_du_festin() != "" or not quoi in ["festin", "exercices"]:
		return false
	if Etat.invite:
		Etat.pour_hote.emit("armee", [0, "gerer", quoi], false)
		return true
	var e: Dictionary = diplo.etat()
	if quoi == "exercices":
		e["exercices"] = not en_exercice()
	else:
		if not Etat.creatif:
			diplo._engranger(-cout_du_festin())
		e["festin"] = diplo.jour()
		_moral(float(tenue()["festin"]["moral"]))
	diplo.change.emit()
	return true


## Une part de journée : le moral revient vers son naturel, la faim le ronge, les exercices forment, on guérit.
func _tenir(dj: float) -> void:
	var t := tenue()
	var e: Dictionary = diplo.etat()
	var b: Array = e.get("blesses", [])
	for x in b.duplicate():
		if diplo.jour() >= float(x["jour"]):
			b.erase(x)
			var avant: int = diplo.soldats()
			e["soldats"] = float(e["soldats"]) + int(x["n"])
			for r in x.get("rg", {}):               # ils retrouvent leur rang (_accueillir_les_anciens)
				e.get_or_add("revenus", {})[r] = int(e["revenus"].get(r, 0)) + int(x["rg"][r])
			diplo.cite.prevenir(str(Bataille.conf()["textes"]["gueris"]) % (diplo.soldats() - avant))
	if diplo.soldats() <= 0:
		return
	if float(Etat.cite["vivres"]) <= 0.0 and not Etat.creatif:
		_moral(-float(t["faim_jour"]) * dj)
		return
	var repos := float(t["repos"]) - (float(t["nus"]) * clampf(1.0 - diplo.force_au_camp() / maxf(1.0, float(diplo.au_camp())), 0.0, 1.0) if diplo.au_camp() > 0 else 0.0)
	diplo.etat()["moral"] = move_toward(moral(), minf(100.0, repos + diplo.gloire.fierte()), float(t["retour_jour"]) * dj)
	if en_exercice() and metier() < float(t["exercices_max"]):
		e["metier"] = minf(float(t["exercices_max"]), metier() + float(t["exercices_jour"]) * (1.0 + instructeurs()) * dj)


# ------------------------------------------------------------------ partir, tomber, rentrer
## Les n meilleurs partent avec leurs armes.
func partir(n: int) -> Array:
	accorder()
	var partis := _choisir(n)
	for p in partis:
		var u := unite(int(p["k"]))
		u["n"] = int(u["n"]) - int(p["n"])
		for r in p.get("rg", {}):
			_grader(u, int(r), -int(p["rg"][r]))
		for place in p["eq"]:
			for id in p["eq"][place]:
				_compter(u, place, id, -int(p["eq"][place][id]))
		if int(u["n"]) <= 0:
			unites().erase(u)
	return partis


## n hommes quittent cette troupe et forment une unité à eux (la garde d'une terre prise).
func detacher(liste: Array, n: int) -> Array:
	if liste.is_empty() or n <= 0:
		return []
	var u := {"k": liste[0]["k"], "n": 0, "eq": {}, "veut": liste[0].get("veut", {}).duplicate()}
	for h in _retirer(liste, n):
		_ajouter_homme(u, h)
	return [u]


func rentrer(x: Dictionary) -> void:
	for u in x.get("unites", []):
		if unite(int(u["k"])).is_empty():
			unites().append(u)
		else:
			var ici := unite(int(u["k"]))       # le reste de son unité, demeuré au camp
			for i in int(u["n"]):
				_ajouter_homme(ici, homme(u, i))
	x.erase("unites")


## n hommes tombent, les moins protégés d'abord. Maître du terrain, on ramasse leurs armes ; sinon elles sont perdues.
func tomber(liste: Array, n: int, ramasse: bool) -> void:
	var portaient := _retirer(liste, n)
	_tombes = portaient.map(func(h): return int(h["rang"]))
	if ramasse:
		_rendre_tout(portaient)


# ------------------------------------------------------------------ équiper
func dispo(id: String) -> int:
	if Etat.creatif:
		return 9999 if recette_connue(id) else 0
	var n := int(Etat.reserve.get(id, 0))
	for x in piece(id).get("avec", {}):
		n = mini(n, int(Etat.reserve.get(x, 0)) / int(piece(id)["avec"][x]))
	return n


func _prendre(id: String, n: int) -> void:
	if Etat.creatif or n <= 0:
		return
	var cout := {id: n}
	for x in piece(id).get("avec", {}):
		cout[x] = int(piece(id)["avec"][x]) * n
	for x in cout:
		Etat.reserve[x] = int(Etat.reserve[x]) - int(cout[x])
		if int(Etat.reserve[x]) <= 0:
			Etat.reserve.erase(x)
	Etat.inventaire_change.emit()


func _remettre(id: String, n: int) -> void:
	if Etat.creatif or n <= 0:
		return
	var gain := {id: n}
	for x in piece(id).get("avec", {}):
		gain[x] = int(piece(id)["avec"][x]) * n
	_a_l_entrepot(gain)


## Toujours l'entrepôt, jamais le sac du joueur : c'est là que les soldats se servent.
func _a_l_entrepot(gain: Dictionary) -> void:
	for id in gain:
		if not Etat.ressources_connues.has(id):
			Etat.ressources_connues[id] = false
		Etat._entrer(Etat.reserve, id, int(gain[id]))
	Etat.inventaire_change.emit()


## Donne une consigne à l'unité k (0 : toute l'armée) : à cette place (ou TOUT), cette pièce, MIEUX, ou "" pour
## la rendre. Ce que la réserve n'a pas encore est pris quand il arrive. Un invité le demande à l'hôte.
func equiper(k: int, place: String, id: String) -> bool:
	if not (place == TOUT and id in ["", MIEUX] or place in places() and (id in ["", MIEUX] or piece(id).get("place", "") == place)):
		return false
	if Etat.invite:
		Etat.pour_hote.emit("armee", [k, place, id], false)
		return true
	accorder()
	if k == 0:                                # la consigne de toute l'armée vaut aussi pour les recrues à venir
		var c: Dictionary = diplo.etat().get_or_add("consigne", {})
		for p in places() if place == TOUT else [place]:
			c[p] = id
			if id == "":
				c.erase(p)
	var vises := unites().filter(func(u): return k == 0 or int(u["k"]) == k)
	for u in vises:
		for p in places() if place == TOUT else [place]:
			if k == 0 and place == TOUT and id == MIEUX and p == "arme" and piece(str(u["veut"].get(p, ""))).get("deux_mains", false):
				continue                          # on a voulu des archers : ils le restent
			if id == "":
				u["veut"].erase(p)
				_reprendre(u, p, int(u["n"]))
			else:
				u["veut"][p] = id
	for p in places() if place == TOUT else [place]:
		_servir(vises, p)
	if place == "arme":                       # un arc de plus, un bouclier de trop ; un arc de moins, une main libre
		_servir(vises, "bouclier")
		_servir(vises, "monture")
	diplo.change.emit()
	return not vises.is_empty()


## Combien d'hommes de l'unité peuvent porter quelque chose à cette place.
static func capacite(u: Dictionary, place: String) -> int:
	var n := int(u["n"])
	if place in ["bouclier", "monture"]:
		for id in u["eq"].get("arme", {}):
			if piece(id).get("deux_mains", false):
				n -= int(u["eq"]["arme"][id])
	return n


## Sert les unités selon leur consigne, en partageant : d'abord ceux qui n'ont rien, puis ceux qui ont moins bien.
func _servir(liste: Array, place: String) -> void:
	for u in liste:
		var trop := _porte(u, place) - capacite(u, place)
		if trop > 0:
			_reprendre(u, place, trop)
	for u in liste:
		var veut := str(u["veut"].get(place, ""))
		if veut == "":
			continue
		var voulues: Array = [veut] if veut != MIEUX else pieces_de(place).filter(func(id): return not piece(id).get("a_la_main", false))
		for id in voulues:
			var mieux := 0                     # ceux qui ont déjà cela, ou mieux si c'est ce qu'on cherche
			for autre in u["eq"].get(place, {}):
				if autre == id or veut == MIEUX and force_piece(autre) >= force_piece(id):
					mieux += int(u["eq"][place][autre])
			var cap := int(u["n"]) if place == "arme" else capacite(u, place)
			var n := mini(dispo(id), cap - mieux)
			if n <= 0:
				continue
			_prendre(id, n)
			var trop := _porte(u, place) + n - cap
			if trop > 0:
				_reprendre(u, place, trop, id)
			_compter(u, place, id, n)


static func _porte(u: Dictionary, place: String) -> int:
	return u["eq"].get(place, {}).values().reduce(func(s, n): return s + int(n), 0)


## Remet n pièces de cette place à la réserve, les moins bonnes d'abord, en gardant « sauf ».
func _reprendre(u: Dictionary, place: String, n: int, sauf := "") -> void:
	var ids: Array = u["eq"].get(place, {}).keys().filter(func(id): return id != sauf)
	ids.sort_custom(func(a, b): return force_piece(a) < force_piece(b))
	for id in ids:
		var pris := mini(n, int(u["eq"][place][id]))
		_compter(u, place, id, -pris)
		_remettre(id, pris)
		n -= pris


# ------------------------------------------------------------------ les artisans
func commandes() -> Dictionary:
	var e: Dictionary = diplo.etat()
	return {} if e.is_empty() else e.get_or_add("commandes", {})


## Commande n pièces aux artisans de la cité (0 : annuler).
func commander(id: String, n: int) -> bool:
	if piece(id).is_empty() or not recette_connue(id):
		return false
	if Etat.invite:
		Etat.pour_hote.emit("armee", [n, "commande", id], false)
		return true
	n = clampi(n, 0, int(conf()["commandes"]["max"]))
	if n <= 0:
		commandes().erase(id)
	else:
		commandes()[id] = n
	diplo.change.emit()
	return true


## Ce qui empêche les artisans d'avancer sur cette pièce : {"lieu": id} ou {"manque": [ids]}, {} si rien.
func empeche(id: String) -> Dictionary:
	var r := recette_de(id)
	var lieu := str(r.get("pres_de", ""))
	if lieu != "" and lieu != "feu_camp" and not diplo.cite.perils._objet_au_camp(lieu):
		return {"lieu": lieu}
	if Etat.creatif:
		return {}
	var manque: Array = r["cout"].keys().filter(func(m): return diplo.cite.perils.a_de_quoi(m) < int(r["cout"][m]))
	return {} if manque.is_empty() else {"manque": manque}


func _fabriquer(dj: float) -> void:
	var c := commandes()
	if c.is_empty():
		return
	var e: Dictionary = diplo.etat()
	var cc: Dictionary = conf()["commandes"]
	var bras := maxi(int(cc["sans_atelier"]), mini(int(diplo.cite.metiers().get("artisan", 0)), diplo.cite.postes("artisan")))
	e["ouvrage"] = minf(float(bras), float(e.get("ouvrage", 0.0)) + bras * float(cc["par_artisan_jour"]) * diplo.gloire.forge() * dj)
	for id in c.keys():
		var r := recette_de(id)
		var fait := 0
		while float(e["ouvrage"]) >= 1.0 and int(c[id]) > 0 and empeche(id).is_empty():
			if not Etat.creatif:
				for m in r["cout"]:
					for i in int(r["cout"][m]):
						diplo.cite._puiser(m)
			_a_l_entrepot(r["produit"])
			e["ouvrage"] = float(e["ouvrage"]) - 1.0
			c[id] = int(c[id]) - 1
			fait += 1
		if int(c[id]) <= 0:
			c.erase(id)
			diplo.cite.prevenir(str(conf()["textes"]["livre"]) % [Donnees.nom_ressource(id), fait])
		if fait > 0:
			diplo.change.emit()


# ------------------------------------------------------------------ au fil du temps
func compter(dj: float) -> void:
	var avant := hommes(unites())
	_tenir(dj)
	accorder()
	_fabriquer(dj)
	for p in places():
		_servir(unites(), p)
	if avant == 0 and not unites().is_empty() and not Etat.creatif and force(unites()) <= hommes(unites()) * float(conf()["mains_nues"]) + 0.01:
		diplo.cite.prevenir(str(conf()["textes"]["premier"]))


# ------------------------------------------------------------------ ce qu'on voit
## Ce que portent n soldats montrés pour toute la troupe, pris à intervalles réguliers dans ses rangs.
func tenues(n: int, x := {}) -> Array:
	var liste: Array = x.get("unites", []) if not x.is_empty() else unites()
	var total := hommes(liste)
	var res := []
	for i in n if total > 0 else 0:
		var rang := i * total / n
		for u in liste:
			if rang < int(u["n"]):
				var h := homme(u, rang)
				h["cran"] = float(rangs()[int(h["rang"])]["moral"]) + (float(conf()["surnom_moral"]) if u.has("surnom") else 0.0)
				res.append(h)
				break
			rang -= int(u["n"])
	return res


## Le nom d'une unité : un prénom pour un homme seul, un numéro pour un groupe.
func nom(u: Dictionary) -> String:
	var p := palier()
	if int(p["taille"]) == 1:
		var noms: Array = Donnees.population["noms"]
		return str(p["nom"]) % noms[hash([Etat.graine, "soldat", int(u["k"])]) % noms.size()]
	return str(u["surnom"]) if u.has("surnom") else str(p["nom"]) % (unites().find(u) + 1)
