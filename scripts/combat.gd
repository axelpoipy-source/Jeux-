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
signal tombe(h: Dictionary)
signal dit(quoi: String, p: Vector2)             # "raid", "feu", "mur", "choc", "camp", "camp_brule", "patrouille"

const DT := 0.1

var b: Dictionary
var sol: SolCombat
var cibles: Callable = func(): return []         # ce qu'on peut brûler : [{"k", "champ", "p"}]
var bruler: Callable = func(_k): pass
var _vif: Dictionary = {}
var _par_id: Dictionary = {}
var _cases: Dictionary = {}
var _mene: Dictionary = {}                       # ce qui peut brûler -> le plus près que les pillards y arrivent
var _vises: Dictionary = {}                      # numéro -> combien le visent
var _rng := RandomNumberGenerator.new()
var _volent: Array = []                          # flèches en l'air : [instant, sur, dégât, de dos]
var _reste := 0.0
var _chemins := 0                                # chemins cherchés à ce pas : on n'en cherche pas trop d'un coup


static func conf() -> Dictionary:
	return Donnees.combat


static func type(id: String) -> Dictionary:
	return conf()["types"].get(id, conf()["types"]["lance"])


static func nouveau(k: int) -> Dictionary:
	return {"k": k, "t": 0.0, "issue": "", "hommes": [], "suivant": 1, "groupes": [], "n0": [0.0, 0.0], "tombes": [0.0, 0.0], "soldats": 0.0,
		"venus": false, "commande": false, "forme": "ligne", "bois": false, "pluie": false, "feux": [], "brules": [0, 0], "murs": {}, "choc": -1.0, "debut": -1.0,
		"chez": 0, "mode": "defense", "mur": 1.0, "sape": 1.0, "camp": {}, "allume": {}, "sortie": false}


func _init(etat: Dictionary, s: SolCombat) -> void:
	b = etat
	sol = s
	_rng.seed = hash([int(b["k"]), "combat", int(float(b["t"]) * 10.0)])
	for h in b["hommes"]:
		_inscrire(h)


func _inscrire(h: Dictionary) -> void:
	_par_id[int(h["i"])] = h
	_vif[int(h["i"])] = {"ch": PackedVector2Array(), "ci": 0, "but": Vector2.INF, "cible": 0, "pense": _rng.randf() * 0.4, "coup": -1.0, "sur": 0,
		"pret": 0.0, "touche": -99.0, "vers": Vector2(float(h["vx"]), float(h["vy"])), "allure": 0.0, "avant": lieu(h), "couru": 0.0, "bloque": 0.0, "arc": false, "porte": false}


## Fait entrer un homme : g = {"ty", "f", "b" (bouclier), "h" (ce qu'il porte), "p" (combien il en représente)}.
func entrer(camp: int, g: Dictionary, p: Vector2, moral: float, groupe := "") -> Dictionary:
	var h := {"i": int(b["suivant"]), "c": camp, "ty": g["ty"], "x": p.x, "y": p.y, "v": 1.0, "m": clampf(moral, 20.0, 100.0), "f": float(g["f"]), "b": g["b"],
		"p": float(g.get("p", 1.0)), "h": g.get("h", {}), "q": "", "ox": p.x, "oy": p.y, "e": 0, "vx": 0.0, "vy": 1.0, "mien": false, "g": groupe, "fo": "ligne",
		"fl": int(type(g["ty"]).get("fleches", 0)), "fuit": false}
	b["suivant"] = int(b["suivant"]) + 1
	b["hommes"].append(h)
	b["n0"][camp] += float(h["p"])
	_inscrire(h)
	return h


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
## (vers p), "bruler" (ce qui a le numéro « sur », en p). du_joueur : ils ne reprennent plus d'initiative.
func ordonner(ids: Array, quoi: String, p := Vector2.INF, sur := 0, du_joueur := true) -> bool:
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
		"aller", "repli", "bruler":
			_ranger(liste, p, str(b["forme"]) if du_joueur else str(liste[0]["fo"]))
	for h in liste:
		h["q"] = quoi
		h["e"] = sur if quoi in ["attaquer", "bruler"] else 0
		h["mien"] = du_joueur
		if du_joueur:
			h["fo"] = b["forme"]
		if quoi in ["tenir", "charger", "attaquer"]:
			h["ox"] = h["x"]
			h["oy"] = h["y"]
		var w: Dictionary = _vif[int(h["i"])]
		w["cible"] = sur if quoi == "attaquer" else 0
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
			q = sol.pres(q if sol.droit(p, q, c0) else p + (q - p) * 0.5, c0)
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
	for h in b["hommes"]:
		var vise := int(_vif[int(h["i"])]["cible"])
		_vises[vise] = int(_vises.get(vise, 0)) + 1
		_cases.get_or_add(Vector2i((lieu(h) / 28.0).floor()), []).append(h)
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
	_suivre_les_feux(t)
	_conclure(t)


func _agir(h: Dictionary, w: Dictionary, t: float) -> void:
	var ici := lieu(h)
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
		_choisir(h, w, ici)
	var c: Dictionary = type(h["ty"])
	var e := homme(int(w["cible"]))
	if not e.is_empty():
		var d := ici.distance_to(lieu(e))
		var tire: bool = c.has("portee") and int(h["fl"]) > 0 and d > float(c["allonge"]) + 4.0
		var portee := float(c["portee"]) if tire else float(c["allonge"])
		# un rempart entre eux : du haut du mur on frappe, d'en bas on l'enfonce
		var dessous: bool = not tire and d <= portee + 4.0 and chez() == 1 and int(h["c"]) == 0 and not sol.droit(ici, lieu(e), 0)
		if dessous and _forcer(h, w, ici):
			return
		if d <= portee + (4.0 if not tire else 0.0):
			w["vers"] = ici.direction_to(lieu(e))
			if t >= float(w["pret"]):
				w.merge({"coup": t, "sur": int(e["i"]), "arc": tire, "porte": false}, true)
				w["pret"] = t + float(c["tir_s"] if tire else c["coup_s"]) * _rng.randf_range(0.88, 1.15)
			_ecarter(h, w, ici, 0.35)
			return
		if h["q"] != "tenir":
			var but := lieu(e) + _biais(h, e) * (float(c["allonge"]) * 0.8)
			_marcher(h, w, ici, but if not tire else lieu(e), float(c["vite"]) * 1.12)
			return
	var place := Vector2(float(h["ox"]), float(h["oy"]))
	if ici.distance_to(place) > 5.0 and h["q"] != "charger":
		_marcher(h, w, ici, place, float(c["vite"]) * (1.15 if h["q"] == "repli" else 1.0))
	else:
		if h["q"] in ["aller", "repli"]:
			h["q"] = ""
		w["couru"] = 0.0
		w["vers"] = Vector2(float(h["vx"]), float(h["vy"]))
		_ecarter(h, w, ici, 0.5)


## De quel côté arriver sur l'ennemi pour ne pas se marcher dessus : chacun le sien.
func _biais(h: Dictionary, e: Dictionary) -> Vector2:
	var d := lieu(e).direction_to(lieu(h))
	return d.rotated((int(h["i"]) % 5 - 2) * 0.32)


## Son adversaire : celui qu'on lui a désigné, sinon le plus à sa portée, et pas tous le même.
func _choisir(h: Dictionary, w: Dictionary, ici: Vector2) -> void:
	var vu: Dictionary = conf()["vue"]
	var c: Dictionary = type(h["ty"])
	if h["q"] == "attaquer":
		if _par_id.has(int(h["e"])) and not homme(int(h["e"]))["fuit"]:
			w["cible"] = int(h["e"])
			# un autre me frappe déjà : je lui réponds, sauf avec un arc
			return
		h["q"] = "charger"
	if h["q"] == "repli":
		w["cible"] = 0
		return
	var loin := float(vu["repos"])
	if h["q"] in ["aller", "bruler"]:
		loin = float(vu["marche"])
	elif h["q"] == "charger":
		loin = float(vu["chasse"])
	elif h["q"] == "tenir":
		loin = float(c["allonge"]) + 14.0
	elif not h["mien"] and int(h["c"]) == 0 and not b["commande"]:
		loin = float(vu["seul"])
	if c.has("portee") and int(h["fl"]) > 0:
		loin = maxf(loin, float(c["portee"]))
	var contre: Dictionary = Bataille.type(h["ty"]).get("contre", {})
	var mieux := 0
	var note := INF
	var garde := int(w["cible"])
	var murs: bool = chez() == 1 and sol.ferme
	var ici_dedans: bool = murs and sol.dedans(ici)
	for e in _autour(ici, loin):
		if int(e["c"]) == int(h["c"]) or e["fuit"] and mieux != 0:
			continue
		var n := ici.distance_to(lieu(e))
		if n > loin:
			continue
		n = n + 24.0 * (int(_vises.get(int(e["i"]), 0)) - (1 if int(e["i"]) == garde else 0)) - 26.0 * (float(contre.get(e["ty"], 1.0)) - 1.0) + (240.0 if e["fuit"] and murs else 90.0 if e["fuit"] else 0.0) - (14.0 if int(e["i"]) == garde else 0.0)
		if h["g"] == "aile" and e["ty"] == "arc":
			n -= 90.0
		if murs and sol.dedans(lieu(e)) != ici_dedans:       # celui qu'un rempart protège attendra : d'abord ceux du dehors
			n += float(conf()["loin"]["du_dehors_u"])
		if n < note:
			note = n
			mieux = int(e["i"])
	if mieux == 0 and h["q"] == "charger" and chez() != int(h["c"]):      # à l'assaut : jusqu'à eux, où qu'ils soient
		mieux = int(_le_plus_proche(ici, 1 - int(h["c"]), 4000.0).get("i", 0))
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


func _le_plus_proche(p: Vector2, c: int, r: float) -> Dictionary:
	var mieux := {}
	for h in b["hommes"]:
		if int(h["c"]) == c and not h["fuit"] and lieu(h).distance_to(p) < r:
			r = lieu(h).distance_to(p)
			mieux = h
	return mieux


# ------------------------------------------------------------------ marcher
func _marcher(h: Dictionary, w: Dictionary, ici: Vector2, but: Vector2, vite: float) -> void:
	var c0 := int(h["c"])
	if (w["but"] as Vector2).distance_to(but) > maxf(12.0, ici.distance_to(but) * 0.2):
		if _chemins < 14 or w["but"] == Vector2.INF:
			w["but"] = but
			w["ci"] = 0
			if sol.droit(ici, but, c0, true):
				w["ch"] = PackedVector2Array([but])
			else:
				w["ch"] = sol.chemin(ici, but, c0)
				_chemins += 1
	var ch: PackedVector2Array = w["ch"]
	var i := int(w["ci"])
	while i < ch.size() and ici.distance_to(ch[i]) < (4.0 if i == ch.size() - 1 else 8.0):
		i += 1
	w["ci"] = i
	var vers := but if i >= ch.size() else ch[i]
	if i >= ch.size() and not sol.droit(ici, but, c0):       # au bout du chemin, et ce n'est pas là : un mur
		w["bloque"] = float(w["bloque"]) + DT
		w["vers"] = ici.direction_to(but)
		if c0 != chez():
			_forcer(h, w, ici)
		if float(w["bloque"]) > 2.5:
			w["bloque"] = 0.0
			w["but"] = Vector2.INF
		return
	var d := ici.direction_to(vers)
	var p := ici + d * minf(vite * DT, ici.distance_to(vers))
	p += _poussee(h, p, 1.0)
	if not sol.passe(p, c0) and sol.passe(ici, c0):
		var trouve := false
		for tour in [0.0, 0.7, -0.7, 1.4, -1.4]:         # un coin d'obstacle : on le longe
			p = ici + d.rotated(tour) * minf(vite * DT, ici.distance_to(vers))
			if sol.passe(p, c0):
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
	var r := float(conf()["place_u"])
	for o in _autour(p, r):
		if int(o["i"]) == int(h["i"]):
			continue
		var d := p - lieu(o)
		var l := d.length()
		if l < r:
			s += (d / l if l > 0.1 else Vector2.from_angle(int(h["i"]) * 2.4)) * (r - l) * 0.28 * force
	return s.limit_length(2.4)


func _ecarter(h: Dictionary, w: Dictionary, ici: Vector2, force: float) -> void:
	var s := _poussee(h, ici, force)
	if s.length() > 0.25 and sol.passe(ici + s, int(h["c"])):
		h["x"] = ici.x + s.x
		h["y"] = ici.y + s.y


func _fuir(h: Dictionary, w: Dictionary, ici: Vector2, t: float) -> void:
	w["coup"] = -1.0
	var ou := Vector2(float(h["ox"]), float(h["oy"]))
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


## Au pied d'un mur, l'assaillant l'abat.
func _forcer(h: Dictionary, w: Dictionary, ici: Vector2) -> bool:
	var m := sol.mur_pres_de(ici, 46.0)
	if m.is_empty():
		return false
	w["vers"] = ici.direction_to(sol.carte.enceinte.centre_de(m["k"]))
	var cle := str(m["k"])
	if not b["murs"].has(cle):
		dit.emit("mur", ici)
	var vaut := float(b.get("mur", 1.0))                 # la sape d'un siège l'a déjà entamé
	b["murs"][cle] = minf(vaut, float(b["murs"].get(cle, vaut))) - float(conf()["ennemi" if c0_chez_nous() else "loin"]["mur"]) * float(b.get("sape", 1.0)) * DT * float(h["p"])
	if float(b["t"]) >= float(w["pret"]):
		w.merge({"coup": float(b["t"]), "sur": 0, "arc": false, "porte": false, "pret": float(b["t"]) + 1.6}, true)
	if float(b["murs"][cle]) <= 0.0:
		b["murs"].erase(cle)
		sol.percer(m)
		w["but"] = Vector2.INF
	return true


func c0_chez_nous() -> bool:
	return chez() == 0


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
		if not e.is_empty():
			if w["arc"]:
				_tirer(h, e, ici, t)
			else:
				_frapper(h, w, e, ici)
	if u >= 1.0:
		w["coup"] = -1.0


func _force(h: Dictionary, e: Dictionary) -> float:
	var fo := Bataille.formation(str(h["fo"]))
	var fe := Bataille.formation(str(e["fo"]))
	var f := pow(float(h["f"]) / maxf(0.1, float(e["f"])), 0.6) * float(Bataille.type(h["ty"]).get("contre", {}).get(e["ty"], 1.0))
	if int(h["c"]) == 1:                        # affamés par un siège
		f *= 1.0 - float(b.get("faim", 0.0)) * float(conf()["loin"]["faim_force"])
	f *= _rng.randf_range(float(c_coup()["hasard"][0]), float(c_coup()["hasard"][1])) * float(fo["attaque"]) / float(fe["defense"])
	if int(h["c"]) == 0:
		f *= float(c_coup()["chez_soi"])
	if e["q"] == "tenir":
		f /= float(Bataille.ordre("tenir")["defense"])
	return f * (0.75 + 0.5 * float(h["m"]) / 100.0)


static func c_coup() -> Dictionary:
	return conf()["coup"]


func _frapper(h: Dictionary, w: Dictionary, e: Dictionary, ici: Vector2) -> void:
	var c := c_coup()
	var ty := type(h["ty"])
	if ici.distance_to(lieu(e)) > float(ty["allonge"]) + 9.0:
		coup.emit(int(h["i"]), int(e["i"]), "vide")
		return
	var we: Dictionary = _vif[int(e["i"])]
	var f := _force(h, e) * float(ty["degat"])
	var angle := (we["vers"] as Vector2).dot(lieu(e).direction_to(ici))       # 1 : il me fait face
	var ailleurs: bool = int(we["cible"]) != int(h["i"])
	var dos: bool = angle < -0.35
	if dos:
		f *= float(c["dos"])
	elif ailleurs and angle < 0.5:
		f *= float(c["flanc"]) * float(Bataille.formation(str(e["fo"]))["flanc"])
	if float(w["couru"]) >= float(c["elan_u"]):
		var attend: bool = type(e["ty"]).get("hampe", false) and angle > 0.5 and float(we["couru"]) < 10.0
		f *= float(c["brise"] if attend else c["elan"])
	w["couru"] = 0.0
	if chez() == 1 and int(h["c"]) == 1 and not sol.droit(ici, lieu(e), 1):
		f *= float(conf()["loin"]["du_mur"])
	if b["choc"] < 0.0:
		b["choc"] = b["t"]
		dit.emit("choc", ici)
	var pare: bool = e["b"] and angle > 0.2 and _rng.randf() < float(c["pare"])
	coup.emit(int(h["i"]), int(e["i"]), "pare" if pare else "touche")
	_blesser(e, h, f * (float(c["pare_reste"]) if pare else 1.0), dos, pare)


func _tirer(h: Dictionary, e: Dictionary, ici: Vector2, t: float) -> void:
	var c := c_coup()
	h["fl"] = int(h["fl"]) - 1
	var porte := float(c["touche"]) * (float(c["bois"]) if b["bois"] else 1.0) * (float(c["pluie"]) if b["pluie"] else 1.0) \
		* float(Bataille.formation(str(e["fo"]))["fleches"]) * (0.8 if e["b"] else 1.0)
	var touche: bool = _rng.randf() < porte
	tir.emit(int(h["i"]), int(e["i"]), touche)
	if touche:
		var dos: bool = (_vif[int(e["i"])]["vers"] as Vector2).dot(lieu(e).direction_to(ici)) < -0.35
		_volent.append([t + ici.distance_to(lieu(e)) / float(c["vol_u_s"]), int(e["i"]), _force(h, e) * float(type("arc")["tir"]), dos, int(h["i"])])


func _blesser(e: Dictionary, par: Dictionary, f: float, dos: bool, pare: bool) -> void:
	var m: Dictionary = conf()["moral"]
	var w: Dictionary = _vif[int(e["i"])]
	w["touche"] = b["t"]
	e["v"] = float(e["v"]) - f
	if not pare:
		_moral(e, float(m["dos"] if dos else m["touche"]))
	if not par.is_empty() and int(w["cible"]) == 0 and not e["q"] in ["repli", "aller"] and not e["fuit"]:
		w["cible"] = int(par["i"]) if e["q"] != "tenir" else 0
	if float(e["v"]) > 0.0:
		return
	b["tombes"][int(e["c"])] += float(e["p"])
	if int(e["c"]) == 0 and e["ty"] in ["lance", "epee", "arc"]:
		b["soldats"] = float(b["soldats"]) + float(e["p"])
	_oter(e)
	tombe.emit(e)
	for h in _autour(lieu(e), float(m["pres_u"])):
		if _par_id.has(int(h["i"])) and lieu(h).distance_to(lieu(e)) < float(m["pres_u"]):
			_moral(h, float(m["mort"]) * float(Bataille.type(e["ty"]).get("effroi", 1.0)) if int(h["c"]) == int(e["c"]) else float(m["abat"]))


func _moral(h: Dictionary, d: float) -> void:
	h["m"] = clampf(float(h["m"]) + d, 0.0, 100.0)
	if not h["fuit"] and float(h["m"]) < float(conf()["moral"]["fuit"]):
		_debander(h)


func _debander(h: Dictionary) -> void:
	h["fuit"] = true
	var ou := abri(int(h["c"]))
	h["ox"] = ou.x + (int(h["i"]) % 7 - 3) * 12.0
	h["oy"] = ou.y + (int(h["i"]) % 5 - 2) * 10.0
	_vif[int(h["i"])].merge({"but": Vector2.INF, "cible": 0, "coup": -1.0}, true)


## Où l'on se sauve : la cité pour les nôtres, d'où ils sont venus pour les autres.
func abri(c: int) -> Vector2:
	return Vector2(float(b["abris"][c][0]), float(b["abris"][c][1]))


# ------------------------------------------------------------------ l'assaillant
## Une fois par seconde : le moral remonte au calme, et l'ennemi revoit son plan.
func _decider() -> void:
	var m: Dictionary = conf()["moral"]
	for h in b["hommes"]:
		if not h["fuit"] and float(b["t"]) - float(_vif[int(h["i"])]["touche"]) > 5.0:
			h["m"] = minf(100.0, maxf(float(h["m"]), minf(70.0, float(h["m"]) + float(m["seconde"]))))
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
	var pres := _le_plus_proche(ici, 0, 4000.0)
	var loin := INF if pres.is_empty() else lieu(pres).distance_to(ici)
	match str(g["id"]):
		"garde", "patrouille":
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
	if loin < float(c["engage_u"]):
		if gens.any(func(h): return h["q"] != "charger"):
			ordonner(ids, "charger", Vector2.INF, 0, false)
		return
	if pres.is_empty() or loin > 700.0:
		if _incendier(g, ids, ici, loin):
			return
	var but := sol.pres(lieu(pres) + lieu(pres).direction_to(ici) * 90.0 if not pres.is_empty() else abri(0), 1)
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
	if b.get("sortie", false) or g["id"] == "patrouille" and g["fait"]:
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
		if not b["feux"].is_empty() or loin < float(c["alerte_u"]) or float(b["t"]) - float(b["entree"]) > float(c["ronde_s"]):
			g["fait"] = true
			dit.emit("patrouille", ici)
		return
	var ou := Vector2(float(g["hx"]), float(g["hy"]))
	if not b["murs"].is_empty():                      # derrière la section qu'on attaque
		var p := Vector2.ZERO
		for cle in b["murs"]:
			p += sol.carte.enceinte.centre_de(str_to_var("Vector2i" + str(cle)))
		p /= b["murs"].size()
		ou = p + p.direction_to(coeur) * float(c["derriere_u"])
	_vers(g, gens, ids, "aller", sol.pres(ou, 1))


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
		if int(h["c"]) == 0 and h["q"] == "bruler" and not h["fuit"] and lieu(h).distance_to(Vector2(float(h["ox"]), float(h["oy"]))) < 30.0:
			la[int(h["e"])] = int(la.get(int(h["e"]), 0)) + 1
	for k in la:
		b["allume"][str(k)] = float(b["allume"].get(str(k), 0.0)) + minf(3.0, la[k]) / 3.0
		if float(b["allume"][str(k)]) < float(conf()["ennemi"]["feu_s"]):
			continue
		for x in cibles.call():
			if int(x["k"]) == k and not b["feux"].any(func(f): return int(f["k"]) == k):
				b["feux"].append({"k": k, "x": x["p"].x, "y": x["p"].y, "t": b["t"], "champ": x["champ"], "fait": false})
				b["brules"][0 if x["champ"] else 1] += 1
		for h in b["hommes"]:
			if h["q"] == "bruler" and int(h["e"]) == k:
				h["q"] = ""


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
	for h in au_calme:
		h["m"] = minf(100.0, maxf(float(h["m"]), minf(float(c["moral_max"]), float(h["m"]) + float(c["moral_s"]))))
		h["v"] = minf(1.0, float(h["v"]) + float(c["vie_s"]))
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
		if not f["fait"] and t - float(f["t"]) > float(conf()["ennemi"]["brule_s"]):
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


## Ce qu'il reste d'un camp, de 0 à 1.
func reste(c: int) -> float:
	return clampf(1.0 - float(b["tombes"][c]) / maxf(1.0, float(b["n0"][c])), 0.0, 1.0)
