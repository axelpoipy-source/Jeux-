class_name Combat
extends RefCounted
## La bataille en temps réel (Axel, 25/12 : « le même style de jeu pour mes batailles que Age of Empires ») :
## chaque homme marche, choisit son adversaire et frappe, sur la vraie carte. Le joueur envoie ses hommes où il
## veut (ordonner) ; sans ordre, ils défendent la cité d'eux-mêmes. L'assaillant a son plan : un gros, une aile qui
## contourne, un parti qui va brûler champs et maisons. « b » est tout l'état, gardé dans la partie ; ce qui ne
## dure qu'un instant est dans « _vif ». Réglages : data/combat.json. Rien n'est dessiné ici : voir
## scripts/champ_de_bataille.gd.
## Chez l'ennemi (scripts/theatre.gd), les rôles s'inversent : « chez » vaut 1, c'est lui qui a les murs. On y pose un
## campement (« camp »), on y brûle des champs (ordre « bruler »), on y perce un rempart (« mur », ce qu'il en reste).

signal coup(qui: int, sur: int, issue: String)   # "touche", "pare" ou "vide"
signal tir(qui: int, sur: int, porte: bool)
signal tir_de(de: Vector2, sur: int, porte: bool)     # les archers d'une tour
signal charge(qui: int, brisee: bool)              # un cheval ou un char enfonce une ligne, ou s'y brise
signal tombe(h: Dictionary)
signal ouvrage_touche(cle: String, p: Vector2, reste: float, lourd: bool)   # un mur, une porte, un toit prend un coup
signal ouvrage_tombe(cle: String, p: Vector2)
signal pierre(qui: int, vers: Vector2, vol_s: float)   # une catapulte ou une bombarde tire
signal pouvoir(qui: int, quoi: String)           # un chef pousse son cri, ou lève l'étendard
signal dit(quoi: String, p: Vector2)             # "raid", "feu", "mur", "choc", "camp", "camp_brule", "patrouille"

const SOLDATS := ["lance", "epee", "arc", "cavalier", "char"]      # ceux de la caserne ; les autres sont des habitants ou des alliés
const DT := 0.1

var b: Dictionary
var sol: SolCombat
var cibles: Callable = func(): return []         # ce qu'on peut brûler : [{"k", "champ", "p"}]
var bruler: Callable = func(_k): pass
var brume: Brouillard = null                     # ce que voient les nôtres ; rien : on voit tout
var detruire: Callable = func(_k): pass          # un bâtiment est à terre
var _vif: Dictionary = {}
var _par_id: Dictionary = {}
var _cases: Dictionary = {}
var _mene: Dictionary = {}                       # ce qui peut brûler -> le plus près que les pillards y arrivent
var _vises: Dictionary = {}                      # numéro -> combien le visent
var _rng := RandomNumberGenerator.new()
var _pierres: Array = []                         # pierres en l'air : [instant, ouvrage, qui, où]
var _volent: Array = []                          # flèches en l'air : [instant, sur, dégât, de dos]
var _reste := 0.0
var _ouvrent: Dictionary = {}                    # ce qu'on abat -> combien s'y emploient
var _brulables: Array = []                       # cibles, relevées une fois par seconde
var _t_brulables := -9.0
var _t_arbres := -99.0
var _t_embuscade := -99.0
var _large: float = conf()["types"].values().reduce(func(s, t): return maxf(s, float(t.get("place_u", 0.0))) if t is Dictionary else s, 0.0)      # la plus grosse bête
var _chemins := 0                                # chemins cherchés à ce pas : on n'en cherche pas trop d'un coup


static func conf() -> Dictionary:
	return Donnees.combat


static func type(id: String) -> Dictionary:
	return conf()["types"].get(id, conf()["types"]["lance"])


static func nouveau(k: int) -> Dictionary:
	return {"k": k, "t": 0.0, "issue": "", "hommes": [], "suivant": 1, "groupes": [], "n0": [0.0, 0.0], "tombes": [0.0, 0.0], "soldats": 0.0,
		"venus": false, "commande": false, "forme": "ligne", "pluie": false, "feux": [], "brules": [0, 0], "murs": {}, "choc": -1.0, "debut": -1.0,
		"chez": 0, "mode": "defense", "mur": 1.0, "sape": 1.0, "camp": {}, "allume": {}, "sortie": false,
		"toits": {}, "abattus": [], "chantier": {}, "a_relever": [], "discret": false, "repere": 0.0, "vu": false, "connu": "",
		"echelles": [], "stock": 0, "engins": ["echelles", "belier"], "vise_echelle": 0,
		"tertres": [], "tours": [], "chefs": [{}, {}], "chef_tombe": [false, false], "metier": 0.0}


func _init(etat: Dictionary, s: SolCombat) -> void:
	b = etat
	b.merge(nouveau(int(b["k"])))                    # une partie d'avant n'a pas tout
	sol = s
	sol.tertres = b["tertres"].map(func(q): return Vector2(float(q[0]), float(q[1])))
	_rng.seed = hash([int(b["k"]), "combat", int(float(b["t"]) * 10.0)])
	for h in b["hommes"]:
		h.merge({"o": ""})
		_inscrire(h)


func _inscrire(h: Dictionary) -> void:
	_par_id[int(h["i"])] = h
	_vif[int(h["i"])] = {"ch": PackedVector2Array(), "ci": 0, "but": Vector2.INF, "cible": 0, "pense": _rng.randf() * 0.4, "coup": -1.0, "sur": 0,
		"pret": 0.0, "touche": -99.0, "vers": Vector2(float(h["vx"]), float(h["vy"])), "allure": 0.0, "avant": lieu(h), "couru": 0.0, "bloque": 0.0, "arc": false, "porte": false, "o": "", "cogne": "", "torche": false, "bois": 1.0, "tetu": 0.0, "trahi": -99.0,
		"terrain": "", "haut": 0.0, "bouge": -99.0, "cache": false, "tapi": -99.0, "pique": -99.0, "aura": false, "crie": -99.0, "monte": {}, "leve": 0.0, "leve_avant": 0.0}


## Fait entrer un homme : g = {"ty", "f", "b" (bouclier), "h" (ce qu'il porte), "p" (combien il en représente), "v" et "cran" (ce que son
## rang ajoute à sa vie et à son moral)}.
func entrer(camp: int, g: Dictionary, p: Vector2, moral: float, groupe := "") -> Dictionary:
	if type(g["ty"]).get("monte", false) and sol.piege_a(p):      # une bête ne sort pas d'un fossé
		p = sol.pres(p, camp + SolCombat.MONTE)
	var h := {"i": int(b["suivant"]), "c": camp, "ty": g["ty"], "x": p.x, "y": p.y, "v": float(g.get("v", 1.0)), "m": clampf(moral + float(g.get("cran", 0.0)), 20.0, 100.0), "f": float(g["f"]), "b": g["b"],
		"p": float(g.get("p", 1.0)), "h": g.get("h", {}), "q": "", "ox": p.x, "oy": p.y, "e": 0, "o": "", "vx": 0.0, "vy": 1.0, "mien": false, "g": groupe, "fo": "ligne",
		"fl": int(type(g["ty"]).get("fleches", 0)), "fuit": false}
	b["suivant"] = int(b["suivant"]) + 1
	b["hommes"].append(h)
	b["n0"][camp] += float(h["p"])
	_inscrire(h)
	return h


## Par où il passe : la grille de son camp, à pied ou à cheval (sol_combat.gd).
static func voie(h: Dictionary) -> int:
	return int(h["c"]) + (SolCombat.MONTE if type(h["ty"]).get("monte", false) else 0)


static func lieu(h: Dictionary) -> Vector2:
	return Vector2(float(h["x"]), float(h["y"]))


func homme(i: int) -> Dictionary:
	return _par_id.get(i, {})


func vif(i: int) -> Dictionary:
	return _vif.get(i, {})


## Le camp qui est chez lui : ses portes s'ouvrent, l'autre doit forcer les murs.
func chez() -> int:
	return int(b.get("chez", 0))


func camp(c: int, debout := true) -> Array:
	return b["hommes"].filter(func(h): return int(h["c"]) == c and not (debout and h["fuit"]))


## Où l'on se bat : au milieu de ceux qui ont un adversaire à portée ; sinon l'ennemi ; Vector2.INF sans ennemi.
func foyer() -> Vector2:
	var s := Vector2.ZERO
	var n := 0
	for h in b["hommes"]:
		if float(b["t"]) - float(_vif[int(h["i"])]["touche"]) < 4.0:
			s += lieu(h)
			n += 1
	if n < 3:
		s = Vector2.ZERO
		n = 0
		for h in b["hommes"]:
			if int(h["c"]) == 1:
				s += lieu(h)
				n += 1
	return s / n if n > 0 else Vector2.INF


func au_contact() -> bool:
	return b["hommes"].any(func(h): return float(b["t"]) - float(_vif[int(h["i"])]["touche"]) < 4.0)


# ------------------------------------------------------------------ les ordres
## quoi : "aller" (à p, en formation), "attaquer" (l'homme « sur »), "charger" (le plus proche), "tenir", "repli"
## (vers p), "bruler" (ce qui a le numéro « sur », en p), "abattre" (le mur, la porte ou le toit « ouvrage_ »). du_joueur : ils ne reprennent plus d'initiative.
func ordonner(ids: Array, quoi: String, p := Vector2.INF, sur := 0, du_joueur := true, ouvrage_ := "") -> bool:
	var liste := []
	for i in ids:
		var h := homme(int(i))
		if not h.is_empty() and not h["fuit"]:
			liste.append(h)
	if liste.is_empty() or b["issue"] != "":
		return false
	if du_joueur:
		b["commande"] = true
	match quoi:
		"bruler":
			_entourer(liste, p)
		"aller", "repli":
			_ranger(liste, p, str(b["forme"]) if du_joueur else str(liste[0]["fo"]))
	for h in liste:
		h["q"] = quoi
		h["e"] = sur if quoi in ["attaquer", "bruler"] else 0
		h["o"] = ouvrage_
		h["mien"] = du_joueur
		if du_joueur:
			h["fo"] = b["forme"]
		if quoi in ["tenir", "charger", "attaquer"]:
			h["ox"] = h["x"]
			h["oy"] = h["y"]
		var w: Dictionary = _vif[int(h["i"])]
		w["cible"] = sur if quoi == "attaquer" else 0
		w["o"] = ouvrage_
		w["torche"] = false
		w["tetu"] = 0.0
		w["pense"] = 0.0
		w["but"] = Vector2.INF
		if quoi in ["aller", "repli", "bruler"] and float(w["coup"]) < 0.0:
			w["couru"] = 0.0
	return true


## Change la formation de ces hommes ; ceux qui n'ont pas d'adversaire se rangent aussitôt.
func former(ids: Array, forme: String) -> void:
	b["forme"] = forme
	var liste := ids.map(func(i): return homme(int(i))).filter(func(h): return not h.is_empty() and not h["fuit"])
	if liste.is_empty():
		return
	for h in liste:
		h["fo"] = forme
	if liste.all(func(h): return _vif[int(h["i"])]["cible"] == 0 and h["q"] in ["", "aller", "tenir"]):
		var c: Vector2 = liste.reduce(func(s, h): return s + Vector2(float(h["ox"]), float(h["oy"])), Vector2.ZERO) / liste.size()
		ordonner(ids, "aller", c)


## Autour d'un champ, chacun face à lui, la torche à la main.
func _entourer(liste: Array, p: Vector2) -> void:
	var r: Array = conf()["discretion"]["autour_u"]
	liste.sort_custom(func(x, y): return p.angle_to_point(lieu(x)) < p.angle_to_point(lieu(y)))
	var de := p.angle_to_point(lieu(liste[0]))
	for i in liste.size():
		var v := Vector2.from_angle(de + TAU * i / liste.size())
		var q := sol.pres(p + v * Vector2(float(r[0]), float(r[1])), voie(liste[i]))
		var vers := q.direction_to(p)
		liste[i].merge({"ox": q.x, "oy": q.y, "vx": vers.x, "vy": vers.y}, true)


## Donne à chacun sa place autour de p, face à l'ennemi, sans que les files se croisent.
func _ranger(liste: Array, p: Vector2, forme: String) -> void:
	var c0: int = int(liste[0]["c"])
	var c: Vector2 = liste.reduce(func(s, h): return s + lieu(h), Vector2.ZERO) / liste.size()
	var vers := c.direction_to(p)
	var eux := _le_plus_proche(p, 1 - c0, 330.0)
	if not eux.is_empty() and lieu(eux).distance_to(p) > 20.0:
		vers = p.direction_to(lieu(eux))
	elif c.distance_to(p) < 40.0:
		vers = Vector2(float(liste[0]["vx"]), float(liste[0]["vy"]))
	if vers == Vector2.ZERO:
		vers = Vector2.DOWN
	var cote := vers.orthogonal()
	var places := places_de(liste.size(), forme)
	var devant := liste.duplicate()
	devant.sort_custom(func(x, y): return [int(type(x["ty"])["premier"]), int(x["i"])] < [int(type(y["ty"])["premier"]), int(y["i"])])
	var i := 0
	while i < devant.size():                      # rang par rang, chacun du côté où il est déjà
		var j := i
		while j < places.size() and places[j].y == places[i].y:
			j += 1
		var rang := devant.slice(i, j)
		rang.sort_custom(func(x, y): return lieu(x).dot(cote) < lieu(y).dot(cote))
		var la := places.slice(i, j)
		la.sort_custom(func(x, y): return x.x < y.x)
		for k in rang.size():
			var q: Vector2 = p + cote * la[k].x - vers * la[k].y
			var par := voie(rang[k])
			q = sol.pres(q if sol.droit(p, q, par) else p + (q - p) * 0.5, par)
			rang[k].merge({"ox": q.x, "oy": q.y, "vx": vers.x, "vy": vers.y}, true)
		i = j


## Les places d'une formation de n hommes : x de côté, y vers l'arrière, rang par rang.
static func places_de(n: int, forme: String) -> Array:
	var f: Dictionary = conf()["formations"].get(forme, conf()["formations"]["ligne"])
	var res := []
	var files := maxi(1, ceili(float(f["large"]) * sqrt(n)))
	var rang := 0
	while res.size() < n:
		var m := mini(rang + 1 if float(f["large"]) <= 0.0 else files, n - res.size())
		for k in m:
			res.append(Vector2((k - (m - 1) / 2.0) * float(f["pas"][0]), rang * float(f["pas"][1])))
		rang += 1
	return res


# ------------------------------------------------------------------ le temps
## Avance jusqu'à l'instant t.
func jusqu_a(t: float) -> void:
	while float(b["t"]) + DT <= t + 0.0001 and float(b["t"]) < 3600.0:
		_pas()


## Part du pas en cours, pour que l'image coule d'un pas à l'autre.
func _pas() -> void:
	b["t"] = float(b["t"]) + DT
	var t := float(b["t"])
	_chemins = 0
	_cases.clear()
	_vises.clear()
	_ouvrent.clear()
	for h in b["hommes"]:
		var o_ := str(_vif[int(h["i"])]["o"])
		if o_ != "":
			_ouvrent[o_] = int(_ouvrent.get(o_, 0)) + 1
		var vise := int(_vif[int(h["i"])]["cible"])
		_vises[vise] = int(_vises.get(vise, 0)) + 1
		_cases.get_or_add(Vector2i((lieu(h) / 28.0).floor()), []).append(h)
	if t - _t_arbres > 12.0:
		_t_arbres = t
		sol.compter_les_arbres()
	if fmod(t, 1.0) < DT:
		_decider()
	for f in _volent.duplicate():
		if t >= float(f[0]):
			_volent.erase(f)
			var qui := homme(f[1])
			if not qui.is_empty():
				_blesser(qui, homme(f[4]), f[2], f[3], false)
	for h in b["hommes"].duplicate():
		if _par_id.has(int(h["i"])):
			_agir(h, _vif[int(h["i"])], t)
	_tirer_des_tours(t)
	_tenir_les_echelles()
	_suivre_les_pierres(t)
	_suivre_les_feux(t)
	_guetter()
	if brume != null:
		brume.regarder(self)
	_conclure(t)


func _agir(h: Dictionary, w: Dictionary, t: float) -> void:
	var ici := lieu(h)
	w["leve_avant"] = w["leve"]
	if not w["monte"].is_empty():                 # sur l'échelle, on ne fait que grimper
		_sur_l_echelle(h, w, ici, t)
		return
	w["leve"] = 0.0
	w["avant"] = ici
	w["allure"] = 0.0
	if b["issue"] != "" and int(h["c"]) == (0 if b["issue"] == "gagne" else 1):
		w["coup"] = -1.0                          # vainqueurs : ils restent là
		return
	if h["fuit"]:
		_fuir(h, w, ici, t)
		return
	if float(w["coup"]) >= 0.0:                   # le geste commencé se finit
		_finir_le_coup(h, w, ici, t)
		return
	if t >= float(w["pense"]):
		w["pense"] = t + 0.35 + _rng.randf() * 0.15
		_se_reperer(h, w, ici, t)
		_choisir(h, w, ici)
	var c: Dictionary = type(h["ty"])
	var e := homme(int(w["cible"]))
	if not e.is_empty():
		var d := ici.distance_to(lieu(e))
		var tire: bool = c.has("portee") and int(h["fl"]) > 0 and d > float(c["allonge"]) + 4.0
		var portee := portee_de(h, w) if tire else float(c["allonge"])
		if not tire and d <= portee + 4.0 and sol.mur_entre(ici, lieu(e)):      # rien ne se frappe à travers un rempart
			if not sol.separes(ici, lieu(e)):         # la brèche est faite : il passe par là
				_marcher(h, w, ici, lieu(e), float(c["vite"]) * 1.12)
				return
			w["cible"] = 0
			w["pense"] = t + 0.8
			if int(h["c"]) != chez():
				w["o"] = _a_abattre(h, ici)
			return
		if d <= portee + (4.0 if not tire else 0.0):
			w["vers"] = ici.direction_to(lieu(e))
			if t >= float(w["pret"]):
				w.merge({"coup": t, "sur": int(e["i"]), "arc": tire, "porte": false, "cogne": ""}, true)
				_surgir(w, t)
				w["pret"] = t + float(c["tir_s"] if tire else c["coup_s"]) * _rng.randf_range(0.88, 1.15)
			_ecarter(h, w, ici, 0.35)
			return
		if h["q"] != "tenir":
			var but := lieu(e) + _biais(h, e) * (float(c["allonge"]) * 0.8)
			_marcher(h, w, ici, but if not tire else lieu(e), float(c["vite"]) * 1.12)
			return
	elif w["o"] != "":
		if _abattre(h, w, ici, t):
			return
		w["o"] = ""
	var place := Vector2(float(h["ox"]), float(h["oy"]))
	w["torche"] = h["q"] == "bruler" and ici.distance_to(place) < 14.0
	if ici.distance_to(place) > 5.0 and h["q"] != "charger":
		_marcher(h, w, ici, place, float(c["vite"]) * _allure(h))
	else:
		if h["q"] in ["aller", "repli"]:
			h["q"] = ""
		w["couru"] = 0.0
		w["vers"] = Vector2(float(h["vx"]), float(h["vy"]))
		_ecarter(h, w, ici, 0.5)


## Il court pour se replier ; à pas de loup, ou en faisant sa ronde, il va lentement.
func _allure(h: Dictionary) -> float:
	if a_couvert() and (h["g"] == "guet" or int(h["c"]) == 0 and b["discret"]):
		return float(conf()["discretion"]["ronde" if h["g"] == "guet" else "pas"])
	return 1.15 if h["q"] == "repli" else 1.0


## De quel côté arriver sur l'ennemi pour ne pas se marcher dessus : chacun le sien.
func _biais(h: Dictionary, e: Dictionary) -> Vector2:
	var d := lieu(e).direction_to(lieu(h))
	return d.rotated((int(h["i"]) % 5 - 2) * 0.32)


## Son adversaire : celui qu'on lui a désigné, sinon le plus à sa portée, et pas tous le même.
func _choisir(h: Dictionary, w: Dictionary, ici: Vector2) -> void:
	var vu: Dictionary = conf()["vue"]
	var c: Dictionary = type(h["ty"])
	var garde_o := str(w["o"])
	if garde_o != "" and float(w["tetu"]) > float(b["t"]) and not h["q"] in ["repli", "tenir"] and not ouvrage(garde_o).is_empty():
		return
	w["o"] = ""
	if h["q"] == "dresser":                       # il porte une échelle : rien d'autre ne compte
		w["cible"] = 0
		w["o"] = h["o"]
		return
	if engin(h) or h["q"] == "abattre":           # d'abord ce qu'on lui a désigné
		if h["q"] == "abattre" and not ouvrage(str(h["o"])).is_empty():
			w["o"] = h["o"]
		elif h["q"] == "abattre":
			h["q"] = "charger"
		if engin(h):
			w["cible"] = 0
			if w["o"] == "" and h["q"] in ["charger", "attaquer"] and sol.separes(ici, abri(1 - int(h["c"]))):
				w["o"] = _a_abattre(h, ici)
			return
	if a_couvert() and (h["g"] in ["guet", "patrouille"] or int(h["c"]) == 0 and not h["q"] in ["attaquer", "charger"]):
		w["cible"] = 0                            # personne ne sait encore que l'autre est là
		return
	if h["q"] == "attaquer":
		if _par_id.has(int(h["e"])) and not homme(int(h["e"]))["fuit"]:
			w["cible"] = int(h["e"])
			if int(h["c"]) != chez() and int(h["fl"]) <= 0 and sol.separes(ici, lieu(homme(int(h["e"])))):
				w["cible"] = 0
				w["o"] = _a_abattre(h, ici)
			# un autre me frappe déjà : je lui réponds, sauf avec un arc
			return
		h["q"] = "charger"
	if h["q"] == "repli":
		w["cible"] = 0
		if garde_o.begins_with("e:") and sol.separes(ici, Vector2(float(h["ox"]), float(h["oy"]))):
			w["o"] = garde_o                      # on ressort par où l'on est entré
		return
	var loin := float(vu["repos"]) if not w["cache"] else float(conf()["terrain"]["bois"]["bond_u"])      # tapi, il attend qu'ils approchent
	if h["q"] in ["aller", "bruler"]:
		loin = float(vu["marche"])
	elif h["q"] == "charger":
		loin = float(vu["chasse"])
	elif h["q"] in ["tenir", "abattre"]:
		loin = float(c["allonge"]) + 14.0
	elif not h["mien"] and int(h["c"]) == 0 and not b["commande"] and not w["cache"]:
		loin = float(vu["seul"])
	if c.has("portee") and int(h["fl"]) > 0:
		loin = maxf(loin, portee_de(h, w))
	var contre: Dictionary = Bataille.type(h["ty"]).get("contre", {})
	var mieux := 0
	var note := INF
	var garde := int(w["cible"])
	var melee: bool = not (c.has("portee") and int(h["fl"]) > 0)
	var sort: bool = int(h["c"]) == chez() and (h["q"] == "charger" or b["sortie"])      # sa porte à lui s'ouvre
	for e in _autour(ici, loin):
		if int(e["c"]) == int(h["c"]) or e["fuit"] and mieux != 0 or int(h["c"]) == 0 and not repere(e) or tapi(e):
			continue
		var n := ici.distance_to(lieu(e))
		if n > loin:
			continue
		var mur: bool = sol.separes(ici, lieu(e))
		if mur and melee and not sort:
			continue
		n = n + 24.0 * (int(_vises.get(int(e["i"]), 0)) - (1 if int(e["i"]) == garde else 0)) - 26.0 * (float(contre.get(e["ty"], 1.0)) - 1.0) + (240.0 if e["fuit"] and chez() == 1 else 90.0 if e["fuit"] else 0.0) - (14.0 if int(e["i"]) == garde else 0.0)
		if h["g"] == "aile" and e["ty"] == "arc":
			n -= 90.0
		if mur:                                      # celui qu'un rempart protège attendra : d'abord ceux du dehors
			n += float(conf()["loin"]["du_dehors_u"])
		if n < note:
			note = n
			mieux = int(e["i"])
	if mieux == 0 and h["q"] == "charger" and chez() != int(h["c"]):      # à l'assaut : jusqu'à eux, où qu'ils soient
		var la := _le_plus_proche(ici, 1 - int(h["c"]), 4000.0, true)
		if not la.is_empty() and melee and sol.separes(ici, lieu(la)):
			w["o"] = _a_abattre(h, ici, garde_o)          # un rempart d'abord
		else:
			mieux = int(la.get("i", 0))
	if mieux != 0:
		w["o"] = ""
	elif w["o"] == "" and garde_o != "" and h["q"] == "aller" and sol.separes(ici, Vector2(float(h["ox"]), float(h["oy"]))):
		w["o"] = garde_o
	w["cible"] = mieux


func _autour(p: Vector2, r: float) -> Array:
	var res := []
	var a := Vector2i(((p - Vector2(r, r)) / 28.0).floor())
	var z := Vector2i(((p + Vector2(r, r)) / 28.0).floor())
	if (z.x - a.x) * (z.y - a.y) > _cases.size():        # très loin : autant lire tout le monde
		return b["hommes"]
	for y in range(a.y, z.y + 1):
		for x in range(a.x, z.x + 1):
			res.append_array(_cases.get(Vector2i(x, y), []))
	return res


## vus : ceux qui se cachent dans les bois ne comptent pas.
func _le_plus_proche(p: Vector2, c: int, r: float, vus := false) -> Dictionary:
	var mieux := {}
	for h in b["hommes"]:
		if int(h["c"]) == c and not h["fuit"] and not (vus and tapi(h)) and lieu(h).distance_to(p) < r:
			r = lieu(h).distance_to(p)
			mieux = h
	return mieux


# ------------------------------------------------------------------ le terrain
## Où il est, et s'il s'y cache : dans les bois, immobile, sans avoir combattu, tant que personne n'est sur lui.
func _se_reperer(h: Dictionary, w: Dictionary, ici: Vector2, t: float) -> void:
	w["terrain"] = sol.lieu(ici, int(h["c"]))
	w["haut"] = sol.hauteur(ici)
	var c: Dictionary = conf()["terrain"]["bois"]
	w["cache"] = w["terrain"] == "bois" and not engin(h) and not type(h["ty"]).get("monte", false) and not w["torche"] and t - float(w["bouge"]) > float(c["immobile_s"]) and t - float(w["touche"]) > 4.0 and t - float(w["trahi"]) > 4.0 \
		and float(w["coup"]) < 0.0 and _le_plus_proche(ici, 1 - int(h["c"]), float(c["cache_u"])).is_empty()
	if w["cache"]:
		w["tapi"] = t


func tapi(h: Dictionary) -> bool:
	return _vif[int(h["i"])]["cache"]


## Il frappe ou tire : on le voit ; et s'il se cachait à l'instant, c'est une embuscade.
func _surgir(w: Dictionary, t: float) -> void:
	w["cache"] = false
	w["surprise"] = t - float(w["tapi"]) < float(conf()["terrain"]["bois"]["memoire_s"])
	w["tapi"] = -99.0


## Ce que vaut en plus le premier coup d'une embuscade ; ceux qui l'essuient prennent peur.
func _embuscade(h: Dictionary, w: Dictionary, e: Dictionary) -> float:
	if not w.get("surprise", false):
		return 1.0
	w["surprise"] = false
	var c: Dictionary = conf()["terrain"]["bois"]
	if float(b["t"]) - _t_embuscade > 15.0:
		_t_embuscade = float(b["t"])
		dit.emit("embuscade" if int(h["c"]) == 0 else "embuscade_eux", lieu(e))
		for x in _autour(lieu(e), float(c["peur_u"])):
			if int(x["c"]) == int(e["c"]):
				_moral(x, float(c["moral"]))
	return float(c["embuscade"]) * float(b["chefs"][int(h["c"])].get("embuscade", 1.0))


func portee_de(h: Dictionary, w: Dictionary) -> float:
	return float(type(h["ty"])["portee"]) * lerpf(1.0, float(conf()["terrain"]["tertre"]["portee"]), float(w["haut"]))


## Le fossé où il descend, les pieux où il s'empale : cela n'attend pas qu'il réfléchisse.
func _au_piege(h: Dictionary, w: Dictionary, ici: Vector2) -> void:
	var piege := sol.piege(ici, int(h["c"]))
	if piege == "":
		if w["terrain"] in ["fosse", "pointes"]:
			w["terrain"] = ""
		return
	w["terrain"] = piege
	var c: Dictionary = conf()["terrain"][piege]
	if not c.has("blesse") or engin(h) or float(b["t"]) - float(w["pique"]) < float(c["repit_s"]):
		return
	w["pique"] = b["t"]
	if float(b.get("pique", -99.0)) < 0.0:
		b["pique"] = b["t"]
		dit.emit("pointes", ici)
	coup.emit(0, int(h["i"]), "touche")
	_blesser(h, {}, float(c["blesse"]), false, false)


## Les archers des tours de guet : chacun vise l'assaillant le plus proche à sa portée.
func _tirer_des_tours(t: float) -> void:
	var c: Dictionary = conf()["tours"]
	for q in b["tours"]:
		if t < float(q["pret"]) or b["issue"] != "":
			continue
		q["pret"] = t + float(c["coup_s"]) * _rng.randf_range(0.85, 1.2)
		var p := Vector2(float(q["x"]), float(q["y"]))
		var e := _le_plus_proche(p, 1 - chez(), float(q["portee"]), true)
		if e.is_empty():
			continue
		var porte: bool = _rng.randf() < float(c_coup()["touche"]) * (float(c_coup()["pluie"]) if b["pluie"] else 1.0) * float(Bataille.formation(str(e["fo"]))["fleches"]) * (0.8 if e["b"] else 1.0)
		var de := p - Vector2(0, float(q["haut"]))
		tir_de.emit(de, int(e["i"]), porte)
		if porte:
			_volent.append([t + de.distance_to(lieu(e)) / float(c_coup()["vol_u_s"]), int(e["i"]), float(c["degat"]), false, 0])


# ------------------------------------------------------------------ marcher
func _marcher(h: Dictionary, w: Dictionary, ici: Vector2, but: Vector2, vite: float) -> void:
	var c0 := int(h["c"])
	var par := voie(h)
	if (w["but"] as Vector2).distance_to(but) > maxf(12.0, ici.distance_to(but) * 0.2):
		if _chemins < 14 or w["but"] == Vector2.INF:
			w["but"] = but
			w["ci"] = 0
			if sol.droit(ici, but, par, true):
				w["ch"] = PackedVector2Array([but])
			else:
				w["ch"] = sol.chemin(ici, but, par)
				_chemins += 1
	var ch: PackedVector2Array = w["ch"]
	var i := int(w["ci"])
	while i < ch.size() and ici.distance_to(ch[i]) < (4.0 if i == ch.size() - 1 else 8.0):
		i += 1
	w["ci"] = i
	if ici.distance_to(but) > 14.0:              # se remettre à sa place ne le trahit pas
		w["bouge"] = float(b["t"])
		w["cache"] = false
	if c0 != chez():
		_au_piege(h, w, ici)
		if not _par_id.has(int(h["i"])):
			return
	if w["terrain"] != "":
		vite *= float(conf()["terrain"][w["terrain"]]["vite"])
		if w["terrain"] == "bois" and type(h["ty"]).get("monte", false):      # entre les troncs, une bête ne court pas
			vite *= float(conf()["montures"]["bois"])
			w["couru"] = 0.0
	if w["terrain"] in ["gue", "fosse", "pointes"]:
		w["couru"] = 0.0                          # pas d'élan dans l'eau ni dans un trou
	if float(b["t"]) < float(w["crie"]):
		vite *= float(pouvoir_de("cri")["vite"])
	var vers := but if i >= ch.size() else ch[i]
	if i >= ch.size() and not sol.droit(ici, but, par):       # au bout du chemin, et ce n'est pas là : un mur
		w["bloque"] = float(w["bloque"]) + DT
		w["vers"] = ici.direction_to(but)
		if c0 != chez() and w["o"] == "" and not (par != c0 and sol.au_bord(ici)):      # devant un fossé, le cavalier attend
			w["o"] = _a_abattre(h, ici)
			w["cible"] = 0
			w["tetu"] = float(b["t"]) + 10.0          # aucun chemin : il s'y tient jusqu'à ce que ça cède
		if float(w["bloque"]) > 2.5:
			w["bloque"] = 0.0
			w["but"] = Vector2.INF
		return
	var d := ici.direction_to(vers)
	var p := ici + d * minf(vite * DT, ici.distance_to(vers))
	p += _poussee(h, p, 1.0)
	if not sol.passe(p, par) and sol.passe(ici, par):
		var trouve := false
		for tour in [0.0, 0.7, -0.7, 1.4, -1.4]:         # un coin d'obstacle : on le longe
			p = ici + d.rotated(tour) * minf(vite * DT, ici.distance_to(vers))
			if sol.passe(p, par):
				trouve = true
				break
		if not trouve:
			w["but"] = Vector2.INF                  # le terrain a changé : autre chemin
			return
	h["x"] = p.x
	h["y"] = p.y
	w["allure"] = ici.distance_to(p) / DT
	w["couru"] = float(w["couru"]) + ici.distance_to(p)
	w["vers"] = (w["vers"] as Vector2).lerp(d, 0.45).normalized() if (w["vers"] as Vector2).dot(d) > -0.9 else d


## Chacun garde sa place autour de lui.
func _poussee(h: Dictionary, p: Vector2, force: float) -> Vector2:
	var s := Vector2.ZERO
	var r0 := float(conf()["place_u"])
	var moi := float(type(h["ty"]).get("place_u", r0))
	for o in _autour(p, (moi + _large) / 2.0):
		if int(o["i"]) == int(h["i"]) or engin(h) and o["c"] == h["c"] and not engin(o):      # devant un engin, les siens s'écartent
			continue
		var d := p - lieu(o)
		var l := d.length()
		var r := (moi + float(type(o["ty"]).get("place_u", r0))) / 2.0 if o["c"] == h["c"] else r0      # l'ennemi, lui, vient au contact
		if l < r:
			s += (d / l if l > 0.1 else Vector2.from_angle(int(h["i"]) * 2.4)) * (r - l) * 0.28 * force
	return s.limit_length(2.4)


func _ecarter(h: Dictionary, w: Dictionary, ici: Vector2, force: float) -> void:
	var s := _poussee(h, ici, force)
	if s.length() > 0.25 and sol.passe(ici + s, voie(h)):
		h["x"] = ici.x + s.x
		h["y"] = ici.y + s.y


func _fuir(h: Dictionary, w: Dictionary, ici: Vector2, t: float) -> void:
	w["coup"] = -1.0
	var ou := Vector2(float(h["ox"]), float(h["oy"]))
	if int(h["c"]) != chez() and grimpe(h) and sol.separes(ici, ou) and sol.dedans(ici):      # pris dans la place : l'échelle
		w["o"] = _a_abattre(h, ici, str(w["o"]))
		if w["o"] != "" and _grimper(h, w, ici, t):
			return
	if ici.distance_to(ou) > 14.0:
		_marcher(h, w, ici, ou, float(type(h["ty"])["vite"]) * 1.25)
	elif int(h["c"]) == 1:
		_oter(h)
		return
	if int(h["c"]) == 0 and b["issue"] == "" and not b.get("leve", false):
		if _le_plus_proche(ici, 1, 130.0).is_empty():
			h["m"] = float(h["m"]) + (8.0 if au_campement(ici) else 4.0) * DT
		if float(h["m"]) >= float(conf()["moral"]["revient"]):
			h.merge({"fuit": false, "q": "", "mien": false, "ox": h["x"], "oy": h["y"]}, true)


func _oter(h: Dictionary) -> void:
	b["hommes"].erase(h)
	for liste in _cases.values():                # il est dans une seule case, mais laquelle ?
		if liste.has(h):
			liste.erase(h)
			break
	_par_id.erase(int(h["i"]))
	_vif.erase(int(h["i"]))


# ------------------------------------------------------------------ murs, portes et toits
## Nos hommes voient-ils celui-ci ? Les leurs connaissent leur monde : ils ne cherchent pas.
func visible(h: Dictionary) -> bool:
	return brume == null or int(h["c"]) == 0 or brume.voit(lieu(h)) and not tapi(h)


## Qui tire se trahit : on lui répond, même sans le voir.
func repere(h: Dictionary) -> bool:
	return visible(h) or float(b["t"]) - float(_vif[int(h["i"])]["trahi"]) < float(Brouillard.conf()["tir_s"])


## Ce qu'on peut abattre. « m:(x, y) » : une section ou une porte ; « t:n » : un bâtiment. {"a", "z" (ses deux bouts),
## "p" (son milieu), "max" (ses points de vie), "nom"}, ou {} s'il n'est plus là.
func ouvrage(cle: String) -> Dictionary:
	var c: Dictionary = conf()["ouvrages"]
	if cle.begins_with("m:"):
		var k: Vector2i = str_to_var("Vector2i" + cle.substr(2))
		var e: Dictionary = sol.carte.enceinte.murs.get(k, {})
		if e.is_empty():
			return {}
		var m: Vector2 = sol.carte.enceinte.centre_de(k)
		var d := Vector2(16, 0) if e["axe"] == "face" else Vector2(0, 16)
		if not e["porte"]:
			var l: Array = e["liens"]
			var v: Vector2 = Vector2(l[0] - l[-1]) if l.size() > 1 else Vector2(l[0]) if l.size() == 1 else Vector2(1, 0)
			d = (v if v != Vector2.ZERO else Vector2(1, 0)).normalized() * 10.0
		var genre: String = "porte" if e["porte"] else e["famille"] if c.has(e["famille"]) else "section"
		return {"a": m - d, "z": m + d, "p": m, "max": float(c[genre]["pv"]), "nom": c[genre]["nom"]}
	if cle.begins_with("t:") and not abattu(int(cle.substr(2))):
		for q in brulables():
			if int(q["k"]) == int(cle.substr(2)) and not q["champ"]:
				var l := Vector2(float(c["toit"]["demi_u"]), 0)
				return {"a": q["p"] - l, "z": q["p"] + l, "p": q["p"], "max": float(c["toit"]["pv"]), "nom": c["toit"]["nom"]}
	return {}


func abattu(n: int) -> bool:
	return b["abattus"].any(func(x): return int(x) == n)


## Champs et toits d'ici, relevés une fois par seconde.
func brulables() -> Array:
	if float(b["t"]) - _t_brulables >= 1.0 or _brulables.is_empty():
		_t_brulables = float(b["t"])
		_brulables = cibles.call()
	return _brulables


## Ce qu'il en reste, de 0 à 1.
func pv(cle: String) -> float:
	if cle.begins_with("m:"):
		var vaut := float(b.get("mur", 1.0))           # la sape d'un siège les a tous entamés
		return minf(vaut, float(b["murs"].get(cle.substr(2), vaut)))
	return float(b.get("toits", {}).get(cle.substr(2), 1.0))


## Par où entrer : la porte si elle n'est pas loin, une section déjà entamée, et pas tous au même endroit.
func _a_abattre(h: Dictionary, ici: Vector2, garde := "") -> String:
	var c: Dictionary = conf()["ouvrages"]
	var murs: Dictionary = sol.carte.enceinte.murs
	var mieux := ""
	var note := float(c["cherche_u"])
	var place := 1 if engin(h) else int(c["place"])
	if grimpe(h):                                 # une échelle dressée vaut mieux qu'un mur à défoncer
		var e_ := conf()["echelles"] as Dictionary
		var loin := INF if sol.dedans(ici) else float(e_["attire_u"])
		for e in b["echelles"]:
			var cle := "e:%d" % int(e["i"])
			var n: float = (_en_bas_dedans(e) if sol.dedans(ici) else _pied(e)).distance_to(ici)
			if float(e["u"]) >= 1.0 and n < loin and int(_ouvrent.get(cle, 0)) - (1 if cle == garde else 0) < int(e_["file"]):
				loin = n
				mieux = cle
		if mieux != "" or sol.dedans(ici):
			return mieux
	for k in murs:
		var e: Dictionary = murs[k]
		var d: float = sol.carte.enceinte.centre_de(k).distance_to(ici)
		if d > note + float(c["porte"]["attire_u"]) + 80.0 or d > 60.0 and not Enceinte.famille(e["famille"]).get("defense", false):
			continue
		var cle := "m:" + str(k)
		var n := d + float(c["foule_u"]) * maxi(0, int(_ouvrent.get(cle, 0)) - (1 if cle == garde else 0) - place + 1) - 80.0 * (1.0 - pv(cle))
		if e["porte"]:
			n -= float(c["porte"]["attire_u"])
		if cle == garde:
			n -= 40.0
		if n < note:
			note = n
			mieux = cle
	return mieux


## Il s'approche de l'ouvrage, du côté où il est, et cogne dessus. Faux si l'ouvrage n'est plus là.
func _abattre(h: Dictionary, w: Dictionary, ici: Vector2, t: float) -> bool:
	if str(w["o"]).begins_with("d:"):
		return _dresser(h, w, ici)
	if str(w["o"]).begins_with("e:"):
		return _grimper(h, w, ici, t)
	var q := ouvrage(str(w["o"]))
	if q.is_empty():
		return false
	var c := type(h["ty"])
	if lance_pierre(h):                           # elle s'arrête dès qu'elle peut l'atteindre
		if ici.distance_to(q["p"]) > float(c["allonge"]):
			_marcher(h, w, ici, sol.pres(q["p"], voie(h)), float(c["vite"]))
			return true
		w["vers"] = ici.direction_to(q["p"])
		w["bloque"] = 0.0
		if t >= float(w["pret"]):
			w.merge({"coup": t, "sur": 0, "arc": false, "porte": false, "cogne": w["o"], "pret": t + float(c["coup_s"]) * _rng.randf_range(0.95, 1.1)}, true)
		return true
	var allonge := float(c["allonge"]) if h["ty"] != "arc" else 20.0
	var la := Geometry2D.get_closest_point_to_segment(ici, q["a"], q["z"])
	var long: Vector2 = q["z"] - q["a"]
	var n := long.orthogonal().normalized()
	if str(w["o"]).begins_with("m:"):
		if sol.dedans(q["p"] + n * 22.0) != sol.dedans(ici):
			n = -n
	elif n.dot(ici - q["p"]) < 0.0:
		n = -n
	var part := ((int(h["i"]) * 3) % 5 - 2) * 0.22
	var pret := ici.distance_to(la) <= allonge + 5.0
	var ou: Vector2 = sol.pres(q["p"] + long * part + n * allonge * 0.8, voie(h))
	if h["ty"] == "belier":                       # lui, bien en face, le tronc vers l'ouvrage
		ou = sol.pres(q["p"] + n * (allonge if absf(n.x) > absf(n.y) else float(c["de_face_u"])), int(h["c"]))
		pret = pret and ici.distance_to(ou) < 7.0
		la = ici - n
	if pret:
		w["vers"] = ici.direction_to(la)
		w["bloque"] = 0.0
		if t >= float(w["pret"]):
			w.merge({"coup": t, "sur": 0, "arc": false, "porte": false, "cogne": w["o"], "pret": t + float(c["coup_s"]) * _rng.randf_range(0.9, 1.2)}, true)
		if h["ty"] != "belier":
			_ecarter(h, w, ici, 0.35)
		return true
	_marcher(h, w, ici, ou, float(c["vite"]))
	return true


## Un coup porte sur un mur, une porte, un toit.
func _cogner(h: Dictionary, cle: String, ici: Vector2) -> void:
	var q := ouvrage(cle)
	if q.is_empty():
		return
	var lourd := engin(h)
	var barre: bool = cle.begins_with("m:") and not lourd and sol.dedans(ici) and sol.carte.enceinte.murs[str_to_var("Vector2i" + cle.substr(2))]["porte"]
	var f := float(type(h["ty"])["batir"]) * maxf(1.0, float(h["p"])) * (1.0 if lourd else float(b.get("sape", 1.0))) * _rng.randf_range(0.85, 1.15) * (float(conf()["ouvrages"]["barre"]) if barre else 1.0)
	var reste := pv(cle) - f / float(q["max"])
	var n := cle.substr(2)
	if cle.begins_with("m:"):
		if b["murs"].is_empty():
			dit.emit("mur", ici)
		b["murs"][n] = reste
	else:
		b["toits"][n] = reste
	ouvrage_touche.emit(cle, Geometry2D.get_closest_point_to_segment(ici, q["a"], q["z"]), maxf(0.0, reste), lourd)
	if reste > 0.0:
		return
	ouvrage_tombe.emit(cle, q["p"])
	if cle.begins_with("m:"):
		var k: Vector2i = str_to_var("Vector2i" + n)
		b["murs"].erase(n)
		b["a_relever"].append([k.x, k.y, sol.carte.enceinte.murs[k]["porte"], sol.carte.enceinte.murs[k]["famille"]])
		sol.percer({"k": k, "e": sol.carte.enceinte.murs[k]})
		b["echelles"] = b["echelles"].filter(func(e): return str(e["m"]) != cle)
		if barre:
			dit.emit("barre", q["p"])
	else:
		b["toits"].erase(n)
		b["abattus"].append(int(n))
		detruire.call(int(n))
	for x in _vif.values():
		x["but"] = Vector2.INF
		if x["o"] == cle:
			x["o"] = ""


## Un engin roule et ne se bat pas : ni peur, ni cachette, ni torche.
static func engin(h: Dictionary) -> bool:
	return type(h["ty"]).get("engin", false)


## La catapulte et la bombarde : elles restent loin et envoient leur pierre.
static func lance_pierre(h: Dictionary) -> bool:
	return type(h["ty"]).get("tire", false)


## Peut-on encore en construire un au campement ? quoi : « belier », « catapulte », « bombarde » ou « echelles ».
func constructible(quoi: String) -> bool:
	var c: Dictionary = conf()[quoi]
	var n: int = int(b["stock"]) + b["echelles"].size() + int(c["lot"]) - 1 if quoi == "echelles" else engins(quoi)
	return quoi in b["engins"] and campe() and b["chantier"].is_empty() and b["issue"] == "" and n < int(c["max"])


## On construit un engin de siège au campement. Faux si l'on ne peut pas.
func charpenter(quoi := "belier") -> bool:
	if not constructible(quoi):
		return false
	var c: Dictionary = conf()[quoi]
	b["chantier"] = {"u": 0.0, "quoi": quoi}
	var p := Vector2(float(b["camp"]["x"]), float(b["camp"]["y"]))
	var libres := camp(0).filter(func(h): return not engin(h) and int(_vif[int(h["i"])]["cible"]) == 0 and h["q"] in ["", "aller", "tenir"])
	libres.sort_custom(func(x, y): return lieu(x).distance_to(p) < lieu(y).distance_to(p))
	libres = libres.slice(0, int(c["ouvriers"])).filter(func(h): return lieu(h).distance_to(p) > float(conf()["campement"]["repos_u"]) * 0.8)
	if not libres.is_empty():                      # les plus proches viennent y travailler
		ordonner(libres.map(func(h): return h["i"]), "aller", sol.pres(p + Vector2(0, 34), 0), 0, false)
	dit.emit("chantier" if quoi == "belier" else "chantier_" + quoi, Vector2(float(b["camp"]["x"]), float(b["camp"]["y"])))
	return true


func engins(quoi: String) -> int:
	return b["hommes"].filter(func(h): return h["ty"] == quoi).size()


func beliers() -> int:
	return engins("belier")


func _batir_l_engin(bras: int, p: Vector2) -> void:
	if b["chantier"].is_empty():
		return
	var quoi := str(b["chantier"].get("quoi", "belier"))
	var c: Dictionary = conf()[quoi]
	b["chantier"]["u"] = float(b["chantier"]["u"]) + minf(float(c["ouvriers"]), bras) / float(c["ouvriers"]) / float(c["pose_s"])
	if float(b["chantier"]["u"]) < 1.0:
		return
	b["chantier"] = {}
	if quoi == "echelles":
		b["stock"] = int(b["stock"]) + int(c["lot"])
		dit.emit("echelles", p)
		return
	var h := entrer(0, {"ty": quoi, "f": 1.0, "b": false, "p": 0.0}, sol.pres(p + Vector2(0, 74), 0), 100.0)
	h["vx"] = 1.0
	h["vy"] = 0.0
	dit.emit(quoi, lieu(h))


# ------------------------------------------------------------------ les échelles
## Une échelle : {"i", "m" (l'ouvrage), "n" (vers le dehors), "u" (dressée à 1), "pousse" (renversée à 1), "par" (ses deux porteurs),
## "suite" (ceux qui monteront derrière eux), "libre" (quand le suivant peut s'élancer)}.
func echelle(cle: String) -> Dictionary:
	for e in b["echelles"]:
		if int(e["i"]) == int(cle.substr(2)):
			return e
	return {}


## Les gens à pied montent ; ni les chevaux ni les engins.
static func grimpe(h: Dictionary) -> bool:
	return not engin(h) and not type(h["ty"]).get("monte", false)


func _pied(e: Dictionary) -> Vector2:
	return Vector2(float(e["x"]), float(e["y"])) + Vector2(float(e["n"][0]), float(e["n"][1])) * float(conf()["echelles"]["pied_u"])


func _en_bas_dedans(e: Dictionary) -> Vector2:
	return Vector2(float(e["x"]), float(e["y"])) - Vector2(float(e["n"][0]), float(e["n"][1])) * float(conf()["echelles"]["dedans_u"])


## Où une échelle tiendrait contre ce pan : {"p", "n" (vers le dehors)}, ou {} (une porte, un pan sans pied, une échelle déjà là).
func appui(cle: String) -> Dictionary:
	var q := ouvrage(cle)
	if q.is_empty() or not cle.begins_with("m:") or sol.carte.enceinte.murs[str_to_var("Vector2i" + cle.substr(2))]["porte"]:
		return {}
	var c: Dictionary = conf()["echelles"]
	for v in [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT]:
		var dehors: Vector2 = q["p"] + v * float(c["pied_u"])
		var dedans: Vector2 = q["p"] - v * float(c["dedans_u"])
		if absf(v.dot((q["z"] - q["a"]).normalized())) < 0.8 and not sol.dedans(dehors) and sol.dedans(dedans) and sol.passe(dehors, 0) and sol.passe(dedans, 0) \
				and not b["echelles"].any(func(e): return _pied(e).distance_to(dehors) < 14.0):
			return {"p": q["p"], "n": v, "m": cle}
	return {}


## Le pan le plus proche de celui qu'on a touché où elle tiendrait.
func appui_pres_de(cle: String) -> Dictionary:
	var ici := appui(cle)
	if not ici.is_empty() or not cle.begins_with("m:"):
		return ici
	var k: Vector2i = str_to_var("Vector2i" + cle.substr(2))
	if sol.carte.enceinte.a(k).is_empty() or sol.carte.enceinte.murs[k]["porte"]:
		return {}
	for r in range(1, 5):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) == r and sol.carte.enceinte.murs.has(k + Vector2i(x, y)):
					ici = appui("m:" + str(k + Vector2i(x, y)))
					if not ici.is_empty():
						return ici
	return {}


## Deux des plus proches portent une échelle au pied de ce pan ; les autres se rangent derrière et montent ensuite.
func dresser(ids: Array, cle: String) -> bool:
	var ou := appui_pres_de(cle)
	var gens := ids.map(func(i): return homme(int(i))).filter(func(h): return not h.is_empty() and not h["fuit"] and grimpe(h) and _vif[int(h["i"])]["monte"].is_empty() and h["q"] != "dresser")
	if ou.is_empty() or gens.is_empty() or int(b["stock"]) < 1 or b["issue"] != "":
		return false
	var c: Dictionary = conf()["echelles"]
	b["stock"] = int(b["stock"]) - 1
	b["vise_echelle"] = int(b["vise_echelle"]) + 1
	var e := {"i": b["vise_echelle"], "m": ou["m"], "x": ou["p"].x, "y": ou["p"].y, "n": [ou["n"].x, ou["n"].y], "u": 0.0, "pousse": 0.0, "libre": 0.0}
	var pied := _pied(e)
	gens.sort_custom(func(x, y): return [1 if x["ty"] in ["chef", "arc"] else 0, lieu(x).distance_to(pied)] < [1 if y["ty"] in ["chef", "arc"] else 0, lieu(y).distance_to(pied)])
	var porteurs := gens.slice(0, 2).map(func(h): return int(h["i"]))
	e["par"] = porteurs
	e["suite"] = gens.slice(2).filter(func(h): return not h["ty"] in ["chef", "arc"]).map(func(h): return int(h["i"]))
	b["echelles"].append(e)
	ordonner(porteurs, "dresser", Vector2.INF, 0, true, "d:%d" % int(e["i"]))
	if not e["suite"].is_empty():
		ordonner(e["suite"], "aller", sol.pres(pied + ou["n"] * float(c["suite_u"]), 0))
	return true


## Un porteur : il va au pied du mur, puis la redresse avec l'autre.
func _dresser(h: Dictionary, w: Dictionary, ici: Vector2) -> bool:
	var e := echelle(str(w["o"]))
	if e.is_empty() or float(e["u"]) >= 1.0:
		h["q"] = "charger"
		return false
	var n := Vector2(float(e["n"][0]), float(e["n"][1]))
	var ou := _pied(e) + n * 4.0 + n.orthogonal() * (5.0 if int(e["par"][0]) == int(h["i"]) else -5.0)
	if ici.distance_to(ou) > 8.0:
		_marcher(h, w, ici, sol.pres(ou, int(h["c"])), float(type(h["ty"])["vite"]) * 0.8)
		return true
	w["vers"] = -n
	w["bloque"] = 0.0
	e["u"] = minf(1.0, float(e["u"]) + DT / float(conf()["echelles"]["dresse_s"]) / 2.0)
	if float(e["u"]) >= 1.0:
		dit.emit("echelle_mise", _pied(e))
		for i in e["par"] + e["suite"]:           # les voilà qui montent, sauf qui a reçu un autre ordre
			var x := homme(int(i))
			if not x.is_empty() and not x["fuit"] and x["q"] in ["dresser", "aller", ""]:
				ordonner([i], "charger", Vector2.INF, 0, x["mien"])
				_vif[int(i)].merge({"o": "e:%d" % int(e["i"]), "tetu": float(b["t"]) + 30.0}, true)
	return true


## À son tour, il s'élance sur les barreaux ; de l'intérieur aussi, pour ressortir.
func _grimper(h: Dictionary, w: Dictionary, ici: Vector2, t: float) -> bool:
	var e := echelle(str(w["o"]))
	if e.is_empty() or float(e["u"]) < 1.0:
		return false
	var c: Dictionary = conf()["echelles"]
	var entre := not sol.dedans(ici)
	if entre and h["q"] == "repli":
		return false
	var de := _pied(e) if entre else _en_bas_dedans(e)
	if ici.distance_to(de) > 9.0:
		_marcher(h, w, ici, de, float(type(h["ty"])["vite"]))
		return true
	w["bloque"] = 0.0
	w["vers"] = ici.direction_to(_en_bas_dedans(e) if entre else _pied(e))
	if t >= float(e["libre"]):
		e["libre"] = t + float(c["suit_s"])
		w["monte"] = {"e": int(e["i"]), "t": t, "de": ici, "a": _en_bas_dedans(e) if entre else _pied(e), "entre": entre}
		w["but"] = Vector2.INF
	return true


func _sur_l_echelle(h: Dictionary, w: Dictionary, ici: Vector2, t: float) -> void:
	var m: Dictionary = w["monte"]
	var c: Dictionary = conf()["echelles"]
	var u := minf(1.0, (t - float(m["t"])) / float(c["grimpe_s"]))
	var a: Vector2 = m["a"]
	w["avant"] = ici
	w["vers"] = (m["de"] as Vector2).direction_to(a)
	w["allure"] = 16.0
	w["coup"] = -1.0
	w["couru"] = 0.0
	# il monte longtemps, passe les pointes, et se laisse tomber de l'autre côté
	var p: Vector2 = (m["de"] as Vector2).lerp(a, 0.42 * u / 0.74 if u < 0.74 else lerpf(0.42, 1.0, (u - 0.74) / 0.26))
	w["leve"] = float(c["haut_u"]) * (u / 0.74 if u < 0.74 else 1.0 - pow((u - 0.74) / 0.26, 1.6))
	h["x"] = p.x
	h["y"] = p.y
	if u < 1.0:
		return
	w["monte"] = {}
	w["leve"] = 0.0
	w["o"] = ""
	w["tetu"] = 0.0
	w["pense"] = 0.0
	h.merge({"ox": p.x, "oy": p.y} if h["q"] in ["", "tenir", "charger"] else {}, true)
	if m["entre"] and not b.get("dedans", false):
		b["dedans"] = true
		dit.emit("dedans", p)


## Chaque pas : une échelle que plus personne ne porte revient au campement ; ceux d'en face renversent celles qu'ils atteignent.
func _tenir_les_echelles() -> void:
	var c: Dictionary = conf()["echelles"]
	for e in b["echelles"].duplicate():
		if float(e["u"]) < 1.0:
			if not e["par"].any(func(i): return homme(int(i)).get("q", "") == "dresser" and not homme(int(i))["fuit"]):
				b["echelles"].erase(e)
				b["stock"] = int(b["stock"]) + 1
			continue
		var la := _en_bas_dedans(e)
		var eux := 0
		var nous := false
		for h in _autour(la, maxf(float(c["pousse_u"]), float(c["garde_u"]))):
			var d := lieu(h).distance_to(la)
			if h["fuit"] or not sol.dedans(lieu(h)) or not _vif[int(h["i"])]["monte"].is_empty():
				continue
			if int(h["c"]) == chez():
				eux += 1 if d < float(c["pousse_u"]) else 0
			else:
				nous = nous or d < float(c["garde_u"])
		var dessus: Array = b["hommes"].filter(func(h): return int(_vif[int(h["i"])]["monte"].get("e", 0)) == int(e["i"]))
		if eux == 0 or nous:
			e["pousse"] = maxf(0.0, float(e["pousse"]) - DT * 0.2)
			continue
		e["pousse"] = float(e["pousse"]) + DT / float(c["pousse_s"]) * minf(2.0, eux) / 2.0 * (float(c["grimpeur"]) if not dessus.is_empty() else 1.0)
		if float(e["pousse"]) < 1.0:
			continue
		b["echelles"].erase(e)
		dit.emit("echelle_tombe", _pied(e))
		for h in dessus:                              # ceux qui grimpaient tombent avec elle
			var w: Dictionary = _vif[int(h["i"])]
			var bas := sol.pres(_pied(e) + Vector2(float(e["n"][0]), float(e["n"][1])) * 10.0, int(h["c"]))
			w.merge({"monte": {}, "leve": 0.0, "o": "", "tetu": 0.0}, true)
			h.merge({"x": bas.x, "y": bas.y, "ox": bas.x, "oy": bas.y}, true)
			_blesser(h, {}, float(c["chute"]), false, false)


# ------------------------------------------------------------------ la catapulte et la bombarde
## La pierre part ; elle frappera au bout de son vol.
func _lancer(h: Dictionary, cle: String, ici: Vector2, t: float) -> void:
	var q := ouvrage(cle)
	if q.is_empty():
		return
	var vol: float = ici.distance_to(q["p"]) / float(conf()[h["ty"]]["vol_u_s"])
	_pierres.append([t + vol, cle, int(h["i"]), q["p"]])
	pierre.emit(int(h["i"]), q["p"], vol)


func _suivre_les_pierres(t: float) -> void:
	for x in _pierres.duplicate():
		if t < float(x[0]):
			continue
		_pierres.erase(x)
		var h := homme(int(x[2]))
		if h.is_empty():
			continue
		_cogner(h, str(x[1]), x[3])
		var c: Dictionary = conf()[h["ty"]]
		for e in _autour(x[3], float(c["eclat_u"])):      # amis ou ennemis, elle ne choisit pas
			if _par_id.has(int(e["i"])) and lieu(e).distance_to(x[3]) < float(c["eclat_u"]):
				coup.emit(int(h["i"]), int(e["i"]), "touche")
				_blesser(e, {}, float(c["eclat"]), false, false)


# ------------------------------------------------------------------ une escarmouche : voir sans être vu
## Personne n'a encore donné l'alarme.
func a_couvert() -> bool:
	return b["mode"] == "escarmouche" and not b.get("vu", true)


## Jusqu'où ce guetteur voit dans la direction de p : loin devant lui, à peine dans son dos.
func vue_du_guetteur(g: Dictionary, p: Vector2) -> float:
	var c: Dictionary = conf()["discretion"]
	return float(c["vue_u"]) * (1.0 if lieu(g).direction_to(p).dot(_vif[int(g["i"])]["vers"]) > cos(deg_to_rad(float(c["angle"]) / 2.0)) else float(c["dos"]))


## Ce qui le cache : son pas, les arbres, la nuit ; une torche se voit de loin.
func se_voit(h: Dictionary) -> float:
	var c: Dictionary = conf()["discretion"]
	var w: Dictionary = _vif[int(h["i"])]
	return (float(c["accroupi"]) if b["discret"] else 1.0) * float(w["bois"]) * (float(c["nuit"]) if b.get("nuit", false) else 1.0) * (float(c["torche"]) if w["torche"] else 1.0)


func guetteurs() -> Array:
	return b["hommes"].filter(func(h): return h["g"] == "guet")


func _guetter() -> void:
	if not a_couvert() or b["issue"] != "":
		return
	var c: Dictionary = conf()["discretion"]
	var vus := 0.0
	var nous := camp(0)
	if fmod(float(b["t"]), 1.0) < DT:
		for h in nous:
			_vif[int(h["i"])]["bois"] = float(c["bois"]) if sol.sous_bois(lieu(h)) else 1.0
	for g in guetteurs():
		for h in nous:
			var r := vue_du_guetteur(g, lieu(h)) * se_voit(h)
			var d := lieu(g).distance_to(lieu(h))
			if d < r and not sol.mur_entre(lieu(g), lieu(h)):
				vus = maxf(vus, 1.2 - d / r)
	b["repere"] = clampf(float(b["repere"]) + (vus / float(c["alerte_s"]) if vus > 0.0 else -1.0 / float(c["oubli_s"])) * DT, 0.0, 1.0)
	if float(b["repere"]) >= 1.0:
		donner_l_alarme("patrouille")
	elif b["feux"].any(func(f): return float(b["t"]) - float(f["t"]) > float(c["fumee_s"])):
		donner_l_alarme("fumee")


func donner_l_alarme(pourquoi: String) -> void:
	if not a_couvert():
		return
	b["vu"] = true
	b["repere"] = 1.0
	for g in b["groupes"]:
		if g["id"] in ["guet", "patrouille"]:
			g["fait"] = true
	var g := guetteurs()
	dit.emit(pourquoi, lieu(g[0]) if not g.is_empty() else abri(1))


## Chacun sa ronde, autour des champs et le long du mur ; il s'arrête un instant et regarde.
func _rondes(gens: Array) -> void:
	for h in gens:
		if lieu(h).distance_to(Vector2(float(h["ox"]), float(h["oy"]))) > 9.0:
			h["halte"] = 0.0
			continue
		h["halte"] = float(h.get("halte", 0.0)) + 1.0
		if float(h["halte"]) < float(conf()["discretion"]["halte_s"]) or h.get("ronde", []).is_empty():
			continue
		h["halte"] = 0.0
		h["ri"] = (int(h.get("ri", 0)) + 1) % h["ronde"].size()
		var q: Array = h["ronde"][int(h["ri"])]
		var vers := lieu(h).direction_to(Vector2(float(q[0]), float(q[1])))
		h.merge({"ox": q[0], "oy": q[1], "vx": vers.x, "vy": vers.y, "q": ""}, true)


## Le champ ou le toit le plus proche de ces hommes, s'ils peuvent y mettre le feu : {} sinon.
func a_portee_de_torche(ids: Array) -> Dictionary:
	var gens := ids.map(func(i): return homme(int(i))).filter(func(h): return not h.is_empty() and not h["fuit"] and not engin(h))
	if gens.is_empty() or chez() == 0:
		return {}
	var ici: Vector2 = gens.reduce(func(s, h): return s + lieu(h), Vector2.ZERO) / gens.size()
	var mieux := {}
	var r := float(conf()["discretion"]["feu_u"])
	for q in brulables():
		var d := ici.distance_to(q["p"])
		if d < r and (brume == null or brume.connait(q["p"])) and not sol.separes(ici, q["p"]) and not b["feux"].any(func(f): return int(f["k"]) == int(q["k"])) and not abattu(int(q["k"])):
			r = d
			mieux = q
	return mieux


# ------------------------------------------------------------------ frapper
func _finir_le_coup(h: Dictionary, w: Dictionary, ici: Vector2, t: float) -> void:
	if float(b["debut"]) < 0.0 and int(w["sur"]) != 0:
		b["debut"] = t
	var c: Dictionary = conf()["coup"]
	var u := (t - float(w["coup"])) / float(c["geste_s"])
	var e := homme(int(w["sur"]))
	if not e.is_empty():
		w["vers"] = ici.direction_to(lieu(e))
	if u >= float(c["impact"]) and not w["porte"]:
		w["porte"] = true
		if w["cogne"] != "" and int(w["sur"]) == 0:
			if lance_pierre(h):
				_lancer(h, str(w["cogne"]), ici, t)
			else:
				_cogner(h, str(w["cogne"]), ici)
		elif not e.is_empty():
			if w["arc"]:
				w["trahi"] = t
				_tirer(h, e, ici, t)
			else:
				_frapper(h, w, e, ici)
	if u >= 1.0:
		w["coup"] = -1.0


func _force(h: Dictionary, e: Dictionary) -> float:
	var fo := Bataille.formation(str(h["fo"]))
	var fe := Bataille.formation(str(e["fo"]))
	var r := float(h["f"]) * maxf(1.0, float(h["p"])) / maxf(0.1, float(e["f"]) * maxf(1.0, float(e["p"])))      # chacun vaut tous ceux qu'il représente
	if int(h["c"]) != int(e["c"]):              # château fort et tours soutiennent les nôtres, chez eux (cite.apport « defense »)
		r *= pow(float(b.get("rempart", 1.0)), 1.0 if int(h["c"]) == 0 else -1.0)
	var f := pow(r, 0.6) * float(Bataille.type(h["ty"]).get("contre", {}).get(e["ty"], 1.0))
	if int(h["c"]) == 1:                        # affamés par un siège
		f *= 1.0 - float(b.get("faim", 0.0)) * float(conf()["loin"]["faim_force"])
	if chez() == 1 and sol.dedans(lieu(h)):     # dans la place : ils la connaissent, et une monture n'a plus de champ
		if int(h["c"]) == 1:
			f *= float(conf()["loin"]["chez_eux"])
		elif type(h["ty"]).get("monte", false):
			f *= float(conf()["montures"]["ruelles"])
	f *= _rng.randf_range(float(c_coup()["hasard"][0]), float(c_coup()["hasard"][1])) * float(fo["attaque"]) / float(fe["defense"])
	if int(h["c"]) == 0:
		f *= float(c_coup()["chez_soi"])
		if h["ty"] in SOLDATS:                  # ce qu'ils ont appris à l'exercice
			f *= 1.0 + float(b["metier"]) * float(Bataille.conf()["combat"]["metier"])
	var t: Dictionary = conf()["terrain"]
	var w: Dictionary = _vif[int(h["i"])]
	f *= 1.0 + float(t["tertre"]["force"]) * (float(w["haut"]) - float(_vif[int(e["i"])]["haut"]))
	if w["terrain"] in ["gue", "fosse", "pointes"]:
		f *= float(t[w["terrain"]]["force"])
	if float(b["t"]) < float(w["crie"]):
		f *= float(pouvoir_de("cri")["force"])
	if e["q"] == "tenir":
		f /= float(Bataille.ordre("tenir")["defense"])
	return f * (0.75 + 0.5 * float(h["m"]) / 100.0)


static func c_coup() -> Dictionary:
	return conf()["coup"]


func _frapper(h: Dictionary, w: Dictionary, e: Dictionary, ici: Vector2) -> void:
	var c := c_coup()
	var ty := type(h["ty"])
	if ici.distance_to(lieu(e)) > float(ty["allonge"]) + 9.0 or sol.mur_entre(ici, lieu(e)):
		coup.emit(int(h["i"]), int(e["i"]), "vide")
		return
	var we: Dictionary = _vif[int(e["i"])]
	var f := _force(h, e) * float(ty["degat"]) * _embuscade(h, w, e)
	var angle := (we["vers"] as Vector2).dot(lieu(e).direction_to(ici))       # 1 : il me fait face
	var ailleurs: bool = int(we["cible"]) != int(h["i"])
	var dos: bool = angle < -0.35
	if dos:
		f *= float(c["dos"])
	elif ailleurs and angle < 0.5:
		f *= float(c["flanc"]) * float(Bataille.formation(str(e["fo"]))["flanc"])
	if float(w["couru"]) >= float(ty.get("elan_u", c["elan_u"])):
		var attend: bool = type(e["ty"]).get("hampe", false) and angle > 0.5 and float(we["couru"]) < 10.0
		f *= float(c["brise"] if attend else ty.get("elan", c["elan"]))
		if ty.get("monte", false):
			_charger(h, e, f, attend)
	w["couru"] = 0.0
	if e["g"] == "guet" and a_couvert():           # un guetteur surpris n'a pas le temps de crier
		if angle < float(conf()["discretion"]["surprend"]):
			f = 99.0
		else:
			donner_l_alarme("patrouille")
	if b["choc"] < 0.0:
		b["choc"] = b["t"]
		dit.emit("choc", ici)
	var pare: bool = e["b"] and angle > 0.2 and _rng.randf() < float(c["pare"])
	coup.emit(int(h["i"]), int(e["i"]), "pare" if pare else "touche")
	_blesser(e, h, f * (float(c["pare_reste"]) if pare else 1.0), dos, pare)


## Une charge à cheval : elle bouscule aussi les voisins ; sur des lances qui attendent, c'est la bête qui s'y blesse.
func _charger(h: Dictionary, e: Dictionary, f: float, attend: bool) -> void:
	var c: Dictionary = conf()["montures"]
	charge.emit(int(h["i"]), attend)
	if attend:
		_blesser(h, e, float(c["heurt"]) * _force(e, h), false, false)
		return
	var n := int(c["percee"]["n"])
	for x in _autour(lieu(e), float(c["percee"]["u"])):
		if n > 0 and int(x["i"]) != int(e["i"]) and int(x["c"]) == int(e["c"]) and not x["fuit"] and lieu(x).distance_to(lieu(e)) < float(c["percee"]["u"]):
			n -= 1
			coup.emit(int(h["i"]), int(x["i"]), "touche")
			_blesser(x, h, f * float(c["percee"]["part"]), false, false)


func _tirer(h: Dictionary, e: Dictionary, ici: Vector2, t: float) -> void:
	var c := c_coup()
	h["fl"] = int(h["fl"]) - 1
	var porte := float(c["touche"]) * (float(conf()["terrain"]["bois"]["fleches"]) if _vif[int(e["i"])]["terrain"] == "bois" else 1.0) * (float(c["pluie"]) if b["pluie"] else 1.0) \
		* float(Bataille.formation(str(e["fo"]))["fleches"]) * (0.8 if e["b"] else 1.0)
	if int(h["c"]) != chez() and sol.mur_entre(ici, lieu(e)):      # d'en bas, le rempart arrête presque tout
		porte *= float(conf()["ouvrages"]["fleches"]) * lerpf(1.0, float(conf()["terrain"]["tertre"]["mur"]), float(_vif[int(h["i"])]["haut"]))
	var touche: bool = _rng.randf() < porte
	tir.emit(int(h["i"]), int(e["i"]), touche)
	if touche:
		var dos: bool = (_vif[int(e["i"])]["vers"] as Vector2).dot(lieu(e).direction_to(ici)) < -0.35
		_volent.append([t + ici.distance_to(lieu(e)) / float(c["vol_u_s"]), int(e["i"]), _force(h, e) * float(type(h["ty"])["tir"]) * _embuscade(h, _vif[int(h["i"])], e), dos, int(h["i"])])


func _blesser(e: Dictionary, par: Dictionary, f: float, dos: bool, pare: bool) -> void:
	var m: Dictionary = conf()["moral"]
	var w: Dictionary = _vif[int(e["i"])]
	w["touche"] = b["t"]
	e["v"] = float(e["v"]) - f * float(conf()["pv_type"]) / float(type(e["ty"])["pv"]) * (float(type(e["ty"]).get("fleches_u", 1.0)) if not par.is_empty() and par["ty"] == "arc" else 1.0)
	if not pare:
		_moral(e, float(m["dos"] if dos else m["touche"]))
	if not par.is_empty() and int(w["cible"]) == 0 and not e["q"] in ["repli", "aller"] and not e["fuit"]:
		w["cible"] = int(par["i"]) if e["q"] != "tenir" else 0
	if float(e["v"]) > 0.0:
		return
	b["tombes"][int(e["c"])] += float(e["p"])
	if int(e["c"]) == 0 and e["ty"] in SOLDATS:
		b["soldats"] = float(b["soldats"]) + float(e["p"])
	_oter(e)
	tombe.emit(e)
	if e["ty"] == "chef":
		_chef_tombe(e)
	for h in _autour(lieu(e), float(m["pres_u"])):
		if _par_id.has(int(h["i"])) and lieu(h).distance_to(lieu(e)) < float(m["pres_u"]):
			_moral(h, float(m["mort"]) * float(Bataille.type(e["ty"]).get("effroi", 1.0)) if int(h["c"]) == int(e["c"]) else float(m["abat"]))


func _moral(h: Dictionary, d: float) -> void:
	if engin(h):
		return
	if d < 0.0 and _vif[int(h["i"])]["aura"]:         # l'étendard est tout près : on tient
		d *= float(conf()["chef"]["tient"])
	if d < 0.0 and int(h["c"]) == 1 and chez() == 1 and sol.dedans(lieu(h)):      # le dos à sa maison, on ne se sauve pas si vite
		d *= float(conf()["loin"]["tenace"])
	h["m"] = clampf(float(h["m"]) + d, 0.0, 100.0)
	if not h["fuit"] and float(h["m"]) < float(conf()["moral"]["fuit"]):
		_debander(h)


func _debander(h: Dictionary) -> void:
	if engin(h):                                  # il reste là où on l'a laissé
		return
	h["fuit"] = true
	var ou := abri(int(h["c"]))
	h["ox"] = ou.x + (int(h["i"]) % 7 - 3) * 12.0
	h["oy"] = ou.y + (int(h["i"]) % 5 - 2) * 10.0
	_vif[int(h["i"])].merge({"but": Vector2.INF, "cible": 0, "coup": -1.0}, true)


## Où l'on se sauve : la cité pour les nôtres, d'où ils sont venus pour les autres.
func abri(c: int) -> Vector2:
	return Vector2(float(b["abris"][c][0]), float(b["abris"][c][1]))


# ------------------------------------------------------------------ les chefs de guerre
static func pouvoir_de(id: String) -> Dictionary:
	for p in conf()["chef"]["pouvoirs"]:
		if p["id"] == id:
			return p
	return {}


## Le chef de ce camp, debout sur le champ, ou {}.
func chef(c: int) -> Dictionary:
	return homme(int(b["chefs"][c].get("i", 0)))


## Son chef entre dans la bataille : q = {"nom", "aura", "cri", "embuscade", "vie"} (scripts/chef_de_guerre.gd).
func entrer_le_chef(c: int, g: Dictionary, p: Vector2, moral: float, q: Dictionary, groupe := "") -> Dictionary:
	var h := entrer(c, g.merged({"ty": "chef", "p": 0.0}, true), p, moral, groupe)
	h["v"] = float(q.get("vie", 1.0))
	b["chefs"][c] = q.merged({"i": h["i"], "cri": q.get("cri", 1.0), "pret": {"cri": 0.0, "rallier": 0.0}}, true)
	return h


func aura(c: int) -> float:
	return float(conf()["chef"]["aura_u"]) * float(b["chefs"][c].get("aura", 1.0))


## Une fois par seconde : qui est près de son étendard ; et ce que font d'eux-mêmes les chefs qu'on ne commande pas.
func _suivre_les_chefs() -> void:
	for c in 2:
		var x := chef(c)
		var r := aura(c)
		for h in b["hommes"]:
			if int(h["c"]) != c:
				continue
			var w: Dictionary = _vif[int(h["i"])]
			w["aura"] = not x.is_empty() and not x["fuit"] and lieu(x).distance_to(lieu(h)) < r
			if w["aura"] and not h["fuit"]:
				h["m"] = minf(100.0, maxf(float(h["m"]), minf(85.0, float(h["m"]) + float(conf()["chef"]["moral_s"]))))
		if x.is_empty() or c == 0 and b["commande"] or b["issue"] != "":
			continue
		var au_choc := camp(c).filter(func(h): return float(b["t"]) - float(_vif[int(h["i"])]["touche"]) < 3.0 and lieu(h).distance_to(lieu(x)) < r * 1.5).size()
		if au_choc >= 4:
			user_du_pouvoir(c, "cri")
		elif b["hommes"].filter(func(h): return int(h["c"]) == c and h["fuit"]).size() >= 4:
			user_du_pouvoir(c, "rallier")


## Dans combien de secondes il pourra recommencer.
func attente(c: int, id: String) -> float:
	return maxf(0.0, float(b["chefs"][c].get("pret", {}).get(id, 0.0)) - float(b["t"]))


## Son cri de guerre, ou l'appel à l'étendard. Faux s'il ne peut pas.
func user_du_pouvoir(c: int, id: String) -> bool:
	var x := chef(c)
	var p := pouvoir_de(id)
	if p.is_empty() or x.is_empty() or x["fuit"] or attente(c, id) > 0.0 or b["issue"] != "" or a_couvert() or b.get("leve", false):
		return false
	b["chefs"][c]["pret"][id] = float(b["t"]) + float(p["attente_s"])
	if id == "cri":
		var fort := float(b["chefs"][c]["cri"])
		for h in b["hommes"]:
			if int(h["c"]) == c and not h["fuit"] and lieu(h).distance_to(lieu(x)) < aura(c) * float(p["rayon"]):
				_vif[int(h["i"])]["crie"] = float(b["t"]) + float(p["duree_s"]) * fort
				_moral(h, float(p["moral"]) * fort)
	else:
		var tous := []
		for h in b["hommes"]:
			if int(h["c"]) != c or engin(h):
				continue
			if h["fuit"]:
				h.merge({"fuit": false, "m": maxf(float(h["m"]), float(p["moral"]))}, true)
				tous.append(int(h["i"]))
			elif int(_vif[int(h["i"])]["cible"]) == 0 and not h["q"] in ["bruler", "abattre", "dresser"]:
				tous.append(int(h["i"]))
		tous.erase(int(x["i"]))
		ordonner(tous, "aller", sol.pres(lieu(x), c), 0, c == 0 and b["commande"])
	pouvoir.emit(int(x["i"]), id)
	return true


## Un chef tombe : les siens perdent courage, les autres en gagnent.
func _chef_tombe(e: Dictionary) -> void:
	var c := int(e["c"])
	b["chef_tombe"][c] = true
	for h in b["hommes"].duplicate():
		if _par_id.has(int(h["i"])) and not h["fuit"]:
			_vif[int(h["i"])]["aura"] = _vif[int(h["i"])]["aura"] and int(h["c"]) != c
			_moral(h, float(conf()["chef"]["chute" if int(h["c"]) == c else "abattu"]))
	dit.emit("chef_tombe" if c == 0 else "chef_tombe_eux", lieu(e))


# ------------------------------------------------------------------ l'assaillant
## Une fois par seconde : le moral remonte au calme, et l'ennemi revoit son plan.
func _decider() -> void:
	var m: Dictionary = conf()["moral"]
	for h in b["hommes"]:
		if not h["fuit"] and float(b["t"]) - float(_vif[int(h["i"])]["touche"]) > 5.0:
			h["m"] = minf(100.0, maxf(float(h["m"]), minf(70.0, float(h["m"]) + float(m["seconde"]))))
	_suivre_les_chefs()
	if b["issue"] != "" or not b["venus"]:
		return
	_allumer()
	_camper()
	for g in b["groupes"]:
		var gens: Array = b["hommes"].filter(func(h): return int(h["c"]) == 1 and h["g"] == g["id"] and not h["fuit"])
		if not gens.is_empty():
			_mener(g, gens)


func _mener(g: Dictionary, gens: Array) -> void:
	var c: Dictionary = conf()["ennemi"]
	var ids := gens.map(func(h): return int(h["i"]))
	var ici: Vector2 = gens.reduce(func(s, h): return s + lieu(h), Vector2.ZERO) / gens.size()
	var pres := _le_plus_proche(ici, 0, 4000.0, true)
	var caches := pres.is_empty()                 # plus personne en vue : ils s'avancent, sans savoir
	if caches:
		pres = _le_plus_proche(ici, 0, 4000.0)
	var loin := INF if pres.is_empty() else lieu(pres).distance_to(ici)
	match str(g["id"]):
		"guet" when a_couvert():
			_rondes(gens)
			return
		"garde", "patrouille", "guet":
			_garder(g, gens, ids, ici, pres, loin)
			return
		"raid":
			if not g["fait"]:                         # d'abord au large, du côté de ce qu'ils veulent brûler
				var large := Vector2(float(g["x"]), float(g["y"]))
				if gens_arretes(ids) and float(b["t"]) - float(b["entree"]) < 2.0:
					var axe := Vector2(float(g["ax"]), float(g["ay"]))
					var pres_d_ici := cibles.call() as Array
					pres_d_ici.sort_custom(func(x, y): return ici.distance_to(x["p"]) < ici.distance_to(y["p"]))
					if not pres_d_ici.is_empty():
						g["cote"] = 1.0 if (pres_d_ici[0]["p"] - ici).dot(axe.orthogonal()) > 0.0 else -1.0
					large = sol.pres(ici + axe.orthogonal() * float(g["cote"]) * float(c["large_u"]) - axe * float(c["large_u"]) * 0.6, 1)
					g.merge({"x": large.x, "y": large.y}, true)
					ordonner(ids, "aller", large, 0, false)
				if ici.distance_to(large) < 60.0 or loin < 70.0 or float(b["t"]) - float(b["entree"]) > 25.0:
					g["fait"] = true
				else:
					return
			if _incendier(g, ids, ici, loin):
				return
		"aile":
			if not g["fait"]:
				var eux := camp(0)
				if eux.is_empty():
					g["fait"] = true
				else:
					var nous: Vector2 = eux.reduce(func(s, h): return s + lieu(h), Vector2.ZERO) / eux.size()
					var axe := Vector2(float(g["ax"]), float(g["ay"]))
					var ou := sol.pres(nous + axe.orthogonal() * float(g["cote"]) * float(c["detour_u"]) + axe * 20.0, 1)
					if ici.distance_to(ou) < 60.0 or loin < 70.0 or float(b["t"]) - float(g["t"]) > 45.0:
						g["fait"] = true
					elif (Vector2(float(g["x"]), float(g["y"])) - ou).length() > 60.0:
						g.merge({"x": ou.x, "y": ou.y}, true)
						ordonner(ids, "aller", ou, 0, false)
					if not g["fait"]:
						return
	if loin < float(c["engage_u"]) and not caches:
		if gens.any(func(h): return h["q"] != "charger"):
			ordonner(ids, "charger", Vector2.INF, 0, false)
		return
	if pres.is_empty() or loin > 700.0:
		if _incendier(g, ids, ici, loin):
			return
	var but := sol.pres(lieu(pres) + lieu(pres).direction_to(ici) * (20.0 if caches else 90.0) if not pres.is_empty() else abri(0), 1)
	if Vector2(float(g["x"]), float(g["y"])).distance_to(but) > 70.0 or gens.all(func(h): return h["q"] == ""):
		g.merge({"x": but.x, "y": but.y}, true)
		ordonner(ids, "aller", but, 0, false)


## Mettre le feu à ce qui est le plus près et le moins gardé. Faux s'il n'y a plus rien à brûler, ou si l'on doit se battre.
func _incendier(g: Dictionary, ids: Array, ici: Vector2, loin: float) -> bool:
	var c: Dictionary = conf()["ennemi"]
	if loin < 62.0:
		return false
	var mieux := {}
	var note := INF
	for x in cibles.call():
		if b["feux"].any(func(f): return int(f["k"]) == int(x["k"])) or int(b["brules"][0 if x["champ"] else 1]) >= int(b["brules_max"][0 if x["champ"] else 1]):
			continue
		var garde := _le_plus_proche(x["p"], 0, 160.0)
		var n: float = ici.distance_to(x["p"]) + (0.0 if garde.is_empty() else 260.0) - (60.0 if x["champ"] else 0.0)
		if n >= note:
			continue
		if not _mene.has(int(x["k"])):
			_mene[int(x["k"])] = sol.bout(ici, x["p"], 1)
		if _mene[int(x["k"])].distance_to(x["p"]) < float(c["feu_u"]):
			note = n
			mieux = x
	if mieux.is_empty():
		return false
	var p: Vector2 = _mene[int(mieux["k"])]
	if int(g.get("vise", -1)) != int(mieux["k"]) and note + 120.0 < float(g.get("note", INF)) or not g.has("vise"):
		g.merge({"vise": int(mieux["k"]), "note": note, "feu": 0.0, "x": p.x, "y": p.y}, true)
		ordonner(ids, "aller", p, 0, false)
		return true
	var but := Vector2(float(g["x"]), float(g["y"]))
	if ici.distance_to(but) >= 55.0 and gens_arretes(ids):       # une escarmouche les a détournés : ils repartent
		ordonner(ids, "aller", but, 0, false)
	if ici.distance_to(but) < 55.0:
		g["feu"] = float(g["feu"]) + 1.0
		if float(g["feu"]) >= float(c["feu_s"]):
			for x in cibles.call():
				if int(x["k"]) == int(g["vise"]):
					b["feux"].append({"k": int(x["k"]), "x": x["p"].x, "y": x["p"].y, "t": b["t"], "champ": x["champ"], "fait": false})
					b["brules"][0 if x["champ"] else 1] += 1
					dit.emit("feu", x["p"])
			g.erase("vise")
			g.erase("note")
	return true


## Plus personne de ces hommes n'est en chemin.
func gens_arretes(ids: Array) -> bool:
	return not b["hommes"].any(func(h): return int(h["i"]) in ids and h["q"] == "aller")


# ------------------------------------------------------------------ chez l'ennemi
## Ceux qui gardent le village : ils restent derrière leur mur, courent là où on l'enfonce, et se jettent sur qui entre.
## Une sortie, ou une patrouille qui a vu l'intrus, va au-devant de nous.
func _garder(g: Dictionary, gens: Array, ids: Array, ici: Vector2, pres: Dictionary, loin: float) -> void:
	var c: Dictionary = conf()["loin"]
	var coeur := abri(1)
	if pres.is_empty():
		return
	if b.get("sortie", false) or g["id"] in ["patrouille", "guet"] and g["fait"]:
		if loin < float(conf()["ennemi"]["engage_u"]):
			_vers(g, gens, ids, "charger", Vector2.INF)
		else:
			_vers(g, gens, ids, "aller", sol.pres(lieu(pres), 1))
		return
	var dedans := _le_plus_proche(coeur, 0, float(b.get("rayon", 200.0)))
	if not dedans.is_empty():
		if g["id"] == "patrouille" or not sol.ferme or sol.dedans(lieu(dedans)):
			g["fait"] = true
			_vers(g, gens, ids, "charger", Vector2.INF)
			return
	if g["id"] == "patrouille":                       # elle dort tant que rien ne brûle et que personne n'approche
		if float(b["t"]) - float(b["entree"]) > float(c["ronde_s"]):
			donner_l_alarme("patrouille")
		return
	var ou := Vector2(float(g["hx"]), float(g["hy"]))
	if not b["murs"].is_empty():                      # derrière la section qu'on attaque
		var p := Vector2.ZERO
		for cle in b["murs"]:
			p += sol.carte.enceinte.centre_de(str_to_var("Vector2i" + str(cle)))
		p /= b["murs"].size()
		ou = p + p.direction_to(coeur) * float(c["derriere_u"])
	var archers := gens.filter(func(h): return h["ty"] == "arc" and int(h["fl"]) > 0)
	var aux_echelles := _aux_echelles(gens.filter(func(h): return not h in archers))
	gens = gens.filter(func(h): return not int(h["i"]) in aux_echelles)
	ids = ids.filter(func(i): return not i in aux_echelles)
	_vers(g, gens.filter(func(h): return not h in archers), ids.filter(func(i): return not archers.any(func(h): return int(h["i"]) == i)), "aller", sol.pres(ou, 1))
	if archers.is_empty() or loin > float(c["archers_u"]):
		return
	# eux tirent par-dessus le rempart, au plus près de l'assaillant
	var m := sol.mur_pres_de(lieu(pres), 600.0)
	if m.is_empty():
		return
	var pied: Vector2 = sol.carte.enceinte.centre_de(m["k"])
	pied = sol.pres(pied + pied.direction_to(coeur) * 24.0, 1)
	if lieu(archers[0]).distance_to(pied) > 60.0 and archers.all(func(h): return Vector2(float(h["ox"]), float(h["oy"])).distance_to(pied) > 50.0):
		ordonner(archers.map(func(h): return int(h["i"])), "aller", pied, 0, false)




## Quelques-uns courent à chaque échelle dressée pour la renverser. Leurs numéros.
func _aux_echelles(gens: Array) -> Array:
	var res := []
	for e in b["echelles"]:
		if float(e["u"]) < 1.0:
			continue
		var la := sol.pres(_en_bas_dedans(e), 1)
		var libres := gens.filter(func(h): return not int(h["i"]) in res and h["ty"] != "chef")
		libres.sort_custom(func(x, y): return lieu(x).distance_to(la) < lieu(y).distance_to(la))
		for h in libres.slice(0, int(conf()["echelles"]["repousseurs"])):
			res.append(int(h["i"]))
			if Vector2(float(h["ox"]), float(h["oy"])).distance_to(la) > 24.0 or h["q"] == "charger":
				ordonner([h["i"]], "aller", la, 0, false)
	return res


## Un ordre au groupe, seulement s'il change quelque chose.
func _vers(g: Dictionary, gens: Array, ids: Array, quoi: String, p: Vector2) -> void:
	if quoi == "charger":
		if gens.any(func(h): return h["q"] != "charger"):
			ordonner(ids, "charger", Vector2.INF, 0, false)
		return
	if Vector2(float(g["x"]), float(g["y"])).distance_to(p) > 50.0 or gens.any(func(h): return h["q"] == "charger"):
		g.merge({"x": p.x, "y": p.y}, true)
		ordonner(ids, "aller", p, 0, false)


## Nos hommes mettent le feu à ce qu'on leur a désigné.
func _allumer() -> void:
	var la := {}
	for h in b["hommes"]:
		if int(h["c"]) == 0 and h["q"] == "bruler" and not h["fuit"] and _vif[int(h["i"])]["torche"]:
			la[int(h["e"])] = int(la.get(int(h["e"]), 0)) + 1
	for k in la:
		b["allume"][str(k)] = float(b["allume"].get(str(k), 0.0)) + minf(3.0, la[k]) / 3.0
		if float(b["allume"][str(k)]) < float(conf()["discretion"]["feu_s"]):
			continue
		for x in cibles.call():
			if int(x["k"]) == k and not b["feux"].any(func(f): return int(f["k"]) == k):
				b["feux"].append({"k": k, "x": x["p"].x, "y": x["p"].y, "t": b["t"], "champ": x["champ"], "fait": false,
					"pts": b["hommes"].filter(func(h): return h["q"] == "bruler" and int(h["e"]) == k and _vif[int(h["i"])]["torche"]).map(func(h): return [h["x"], h["y"]])})
				b["brules"][0 if x["champ"] else 1] += 1
				dit.emit("feu_pris", x["p"])
		for h in b["hommes"]:
			if h["q"] == "bruler" and int(h["e"]) == k:
				h["q"] = ""
				_vif[int(h["i"])]["torche"] = false


## Dresser le campement en p : les plus proches s'y mettent.
func poser_le_camp(p: Vector2, ids := []) -> bool:
	if b["issue"] != "" or chez() == 0:
		return false
	p = sol.au_sec(p, Vector2(conf()["campement"]["place_u"][0], conf()["campement"]["place_u"][1]))
	if p == Vector2.INF:
		return false
	b["camp"] = {"x": p.x, "y": p.y, "u": 0.0, "feu": 0.0}
	var gens: Array = camp(0).filter(func(h): return ids.is_empty() or int(h["i"]) in ids)
	gens.sort_custom(func(x, y): return lieu(x).distance_to(p) < lieu(y).distance_to(p))
	return ordonner(gens.slice(0, int(conf()["campement"]["ouvriers"])).map(func(h): return int(h["i"])), "aller", sol.pres(p + Vector2(0, 66), 0), 0, b["commande"])


func campe() -> bool:
	return not b.get("camp", {}).is_empty() and float(b["camp"]["u"]) >= 1.0


func au_campement(p: Vector2) -> bool:
	return campe() and p.distance_to(Vector2(float(b["camp"]["x"]), float(b["camp"]["y"]))) < float(conf()["campement"]["repos_u"])


## Une fois par seconde : le campement se monte, repose ceux qui s'y tiennent, ou brûle si on l'abandonne.
func _camper() -> void:
	var k: Dictionary = b.get("camp", {})
	if k.is_empty():
		return
	var c: Dictionary = conf()["campement"]
	var p := Vector2(float(k["x"]), float(k["y"]))
	var la := camp(0).filter(func(h): return lieu(h).distance_to(p) < float(c["repos_u"]))
	var au_calme := la.filter(func(h): return float(b["t"]) - float(_vif[int(h["i"])]["touche"]) > 5.0)
	if float(k["u"]) < 1.0:
		k["u"] = minf(1.0, float(k["u"]) + minf(float(c["ouvriers"]), au_calme.size()) / float(c["ouvriers"]) / float(c["pose_s"]))
		if float(k["u"]) >= 1.0:
			b["abris"][0] = [p.x, p.y + 30.0]
			dit.emit("camp", p)
		return
	_batir_l_engin(au_calme.size(), p)
	for h in au_calme:
		h["m"] = minf(100.0, maxf(float(h["m"]), minf(float(c["moral_max"]), float(h["m"]) + float(c["moral_s"]))))
		h["v"] = maxf(float(h["v"]), minf(1.0, float(h["v"]) + float(c["vie_s"])))
	if la.is_empty() and not _le_plus_proche(p, 1, float(c["brule_u"])).is_empty():
		k["feu"] = float(k["feu"]) + 1.0
		if float(k["feu"]) >= float(c["brule_s"]):
			b["camp"] = {}
			b["abris"][0] = b["venue"].duplicate()
			dit.emit("camp_brule", p)
	else:
		k["feu"] = 0.0


func _suivre_les_feux(t: float) -> void:
	for f in b["feux"]:
		if not f["fait"] and t - float(f["t"]) > float(conf()["loin" if chez() == 1 else "ennemi"]["brule_s"]):
			f["fait"] = true
			bruler.call(int(f["k"]))
			sol.revoir(Vector2(float(f["x"]), float(f["y"])), 60.0)


func _conclure(t: float) -> void:
	if b["issue"] != "" or not b["venus"]:
		return
	var eux := 0.0
	var nous := 0.0
	for h in b["hommes"]:
		if not h["fuit"]:
			if int(h["c"]) == 1:
				eux += float(h["p"])
			else:
				nous += float(h["p"])
	if chez() == 1:
		_conclure_au_loin(eux, nous)
		return
	var las: bool = t - float(b["entree"]) > float(conf()["ennemi"]["duree_s"])
	if eux <= float(b["n0"][1]) * (1.0 - float(conf()["moral"]["rompt"])) or las:
		_finir("gagne", 1)
	elif nous <= 0.0:
		_finir("perdu", 0)


## Chez eux : la place tombe quand sa garde est rompue ; une escarmouche ne s'arrête que si l'on n'a plus personne.
func _conclure_au_loin(eux: float, nous: float) -> void:
	if nous <= 0.0:
		_finir("perdu", 0)
	elif b["mode"] == "campagne" and eux <= float(b["n0"][1]) * (1.0 - float(conf()["moral"]["rompt"])):
		_finir("gagne", 1)


func _finir(issue: String, battus: int) -> void:
	b["issue"] = issue
	for h in b["hommes"]:
		if int(h["c"]) == battus and not h["fuit"]:
			_debander(h)


## Ce que la bataille coûte vraiment à un camp : ceux qui sont tombés, et une part de ceux qui tiennent debout mais
## ont pris des coups (une figure vaut jusqu'à dix hommes : elle ne tombe qu'entière). Les engins ne comptent pas.
func pertes(c: int) -> float:
	var n: float = float(b["soldats"]) if c == 0 else float(b["tombes"][1])
	for h in b["hommes"]:
		if int(h["c"]) == c and h["ty"] in SOLDATS:
			n += float(h["p"]) * clampf(1.0 - float(h["v"]), 0.0, 1.0) * float(conf()["coup"]["usure"])
	return n


## Ce qu'il reste d'un camp, de 0 à 1.
func reste(c: int) -> float:
	return clampf(1.0 - float(b["tombes"][c]) / maxf(1.0, float(b["n0"][c])), 0.0, 1.0)
