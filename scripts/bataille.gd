class_name Bataille
extends RefCounted
## Une bataille rangée (Axel, 25/12 : « plus stratégique ») : deux armées, chacune en corps de troupe répartis
## entre l'aile du haut (0), le centre (1), l'aile du bas (2) et l'arrière (3). Chaque corps tient, charge,
## contourne ou se replie ; il s'enfuit quand son moral est brisé, et une aile enfoncée découvre le centre.
## Tout tient dans un dictionnaire « b », avancé seconde par seconde et sans autre hasard que la graine : la
## même bataille se joue chez l'hôte, se sauvegarde, et se lit chez l'invité. Contenu : data/bataille.json.
## Qui se bat, et ce que coûte l'issue : scripts/diplomatie.gd.
##
## b : {"k", "t" secondes jouées, "camps": [nous, eux], "lieu", "eau": [aile 0, aile 2], "mur": camp abrité ou -1,
##      "pluie", "issue": "", "gagne" ou "perdu", "dits": [[t, clé, type]]}
## camp : {"corps": [...], "formation", "metier", "canons"}
## corps : {"id", "type", "n", "n0", "f" force d'un homme, "b" part de boucliers, "moral", "ou", "ordre",
##      "marche" secondes avant d'être en place, "tour" secondes de détour, "choc", "fleches", "fuit", "mien"}

const ARRIERE := 3


static func conf() -> Dictionary:
	return Donnees.bataille


static func type(id: String) -> Dictionary:
	return conf()["types"].get(id, {})


static func ordre(id: String) -> Dictionary:
	return _dans(conf()["ordres"], id)


static func formation(id: String) -> Dictionary:
	return _dans(conf()["formations"], id)


static func _dans(liste: Array, id: String) -> Dictionary:
	for x in liste:
		if x["id"] == id:
			return x
	return liste[0]


# ------------------------------------------------------------------ ranger une armée
static func nouvelle(k: int, lieu := "plaine", eau := [false, false], mur := -1, pluie := false) -> Dictionary:
	return {"k": k, "t": 0.0, "camps": [_camp(), _camp()], "lieu": lieu, "eau": eau, "mur": mur, "pluie": pluie, "issue": "", "dits": []}


static func _camp() -> Dictionary:
	return {"corps": [], "formation": "ligne", "metier": 0.0, "canons": 0.0}


## Range des hommes en corps. « gens » : {type: {"n", "f" force totale, "b" boucliers}}. Un corps déjà placé garde
## sa place et son ordre quand l'armée change avant le combat.
static func ranger(camp: Dictionary, gens: Dictionary, moral: float) -> void:
	var c: Dictionary = conf()["corps"]
	var parts := {}                             # type -> combien de corps
	for t in gens:
		if int(gens[t]["n"]) > 0:
			parts[t] = 1
	while parts.values().reduce(func(s, x): return s + x, 0) < int(c["max"]) and not parts.is_empty():
		var gros := ""                          # la sorte dont les corps sont les plus gros se partage
		for t in parts:
			if parts[t] < (2 if t in ["arc", "peuple"] else 3) and int(gens[t]["n"]) >= int(c["min_pour_deux"]) * (parts[t] + 1) / 2 \
					and (gros == "" or float(gens[t]["n"]) / parts[t] > float(gens[gros]["n"]) / parts[gros]):
				gros = t
		if gros == "":
			break
		parts[gros] += 1
	var avant := {}
	for x in camp["corps"]:
		avant[x["id"]] = x
	var res := []
	for t in parts:
		var n := int(gens[t]["n"])
		for i in parts[t]:
			var id := "%s:%d" % [t, i]
			var hommes := n / int(parts[t]) + (1 if i < n % int(parts[t]) else 0)
			var x := {"id": id, "type": t, "n": float(hommes), "n0": hommes, "f": float(gens[t]["f"]) / n, "b": float(gens[t]["b"]) / n,
				"moral": clampf(moral + float(type(t).get("moral", 0.0)), float(c["moral_min"]), 100.0), "ou": ARRIERE if t in ["arc", "peuple"] else -1, "ordre": "tenir",
				"marche": 0.0, "tour": 0.0, "choc": 0.0, "fleches": float(type(t).get("fleches_s", 0.0)), "fuit": false, "mien": false}
			if avant.has(id) and avant[id]["mien"]:
				for cle in ["ou", "ordre", "choc", "mien"]:
					x[cle] = avant[id][cle]
			res.append(x)
	# ceux qui n'ont pas de place : le centre, puis les ailes, là où il y a le moins de monde
	for x in res:
		if int(x["ou"]) < 0:
			var mieux := 1
			for p in [0, 2]:
				if _hommes_en(res, p) < _hommes_en(res, mieux):
					mieux = p
			x["ou"] = mieux
	if not res.is_empty() and res.all(func(x): return int(x["ou"]) == ARRIERE):      # rien que des archers ou des fourches
		for i in mini(3, res.size()):
			if not res[i]["mien"]:
				res[i]["ou"] = [1, 0, 2][i]
	camp["corps"] = res


static func _hommes_en(liste: Array, p: int) -> float:
	return liste.reduce(func(s, x): return s + (float(x["n"]) if int(x["ou"]) == p else 0.0), 0.0)


## Comment se range un voisin : le plan, la formation et les ordres viennent de la graine et de son tempérament.
static func ranger_l_ennemi(b: Dictionary, n: int, f: float, temperament: String, metal: bool, rng: RandomNumberGenerator, montures := []) -> void:
	var e: Dictionary = conf()["ennemi"]
	var t: Dictionary = e["temperaments"].get(temperament, e["temperaments"]["prudent"])
	var camp: Dictionary = b["camps"][1]
	var arcs := roundi(n * float(e["arcs"]) * rng.randf_range(0.6, 1.4)) if n >= 6 else 0
	var epees := roundi(n * float(e["epees"]) * rng.randf_range(0.7, 1.3)) if metal and n >= 6 else 0
	var chars := roundi(n * float(e["chars"])) if montures.has("char") and n >= 6 else 0
	var cavaliers := roundi(n * float(e["cavaliers"])) if montures.has("cavalier") and n >= 6 else 0
	var gens := {"lance": {"n": n - arcs - epees - chars - cavaliers}, "epee": {"n": epees}, "arc": {"n": arcs}, "char": {"n": chars}, "cavalier": {"n": cavaliers}}
	for id in gens:
		gens[id].merge({"f": gens[id]["n"] * f, "b": gens[id]["n"] * (0.0 if id == "arc" else 0.8)})
	camp["formation"] = str(t["formations"][rng.randi() % t["formations"].size()])
	camp["metier"] = float(t["metier"])
	ranger(camp, gens, 58.0 + 12.0 * rng.randf())
	var plan: Dictionary = e["plans"][rng.randi() % e["plans"].size()]
	b["plan"] = plan["id"]
	var a_pied: Array = camp["corps"].filter(func(x): return x["type"] != "arc")
	a_pied.sort_custom(func(x, y): return float(x["n"]) > float(y["n"]))
	var total: float = a_pied.reduce(func(s, x): return s + float(x["n"]), 0.0)
	var reste: Array = plan["places"].map(func(p): return float(p) * total)
	for x in a_pied:                              # chaque corps va où il manque le plus de monde
		var ou := 0
		for p in 4:
			if reste[p] > reste[ou]:
				ou = p
		x["ou"] = ou
		reste[ou] -= float(x["n"])
		if ou in [0, 2] and rng.randf() < float(t["detour"]) and x["type"] in ["epee", "cavalier"] and not b["eau"][ou / 2]:
			x["ordre"] = "contourner"
		elif ou != ARRIERE and rng.randf() < float(t["charge"]):
			x["ordre"] = "charger"


# ------------------------------------------------------------------ ce qu'on ordonne
static func corps(b: Dictionary, id: String, camp := 0) -> Dictionary:
	for x in b["camps"][camp]["corps"]:
		if x["id"] == id:
			return x
	return {}


## Pourquoi cet ordre n'a pas de sens pour ce corps (une clé de « textes »), ou "".
static func refus(b: Dictionary, x: Dictionary, id: String) -> String:
	if x.is_empty() or x["fuit"]:
		return "fuite"
	if id == "contourner":
		if not int(x["ou"]) in [0, 2]:
			return "detour_centre"
		if b["eau"][int(x["ou"]) / 2]:
			return "detour_eau"
	return ""


static func commander(b: Dictionary, x: Dictionary, id: String) -> bool:
	if b["issue"] != "" or refus(b, x, id) != "":
		return false
	x["mien"] = true
	if id == "charger" and x["ordre"] == "charger":
		return true
	if id == "replier":
		return placer(b, x, ARRIERE)
	x["ordre"] = id
	x["tour"] = 0.0
	x["choc"] = float(conf()["combat"]["choc_s"]) if id == "charger" else 0.0
	return true


## Un ordre à toute la ligne ; « retraite », loin de chez nous seulement : perdue, mais sans déroute.
static func commander_tous(b: Dictionary, id: String, retraite: bool) -> bool:
	if b["issue"] != "":
		return false
	if id == "retraite":
		if not retraite or float(b["t"]) <= 0.0:
			return false
		b["issue"] = "perdu"
		b["retraite"] = true
		return true
	var fait := false
	for x in debout(b["camps"][0]):
		if int(x["ou"]) != ARRIERE and not en_detour(x) and id in ["tenir", "charger"]:
			fait = commander(b, x, id) or fait
	return fait


static func placer(b: Dictionary, x: Dictionary, ou: int) -> bool:
	if b["issue"] != "" or x.is_empty() or x["fuit"] or not ou in [0, 1, 2, ARRIERE]:
		return false
	x["mien"] = true
	if int(x["ou"]) == ou:
		return true
	x["ou"] = ou
	x["tour"] = 0.0
	x["ordre"] = "tenir"
	if float(b["t"]) > 0.0:
		x["marche"] = float(conf()["combat"]["marche_s"]) / float(type(x["type"])["vite"])
	return true


static func peut_former(camp: Dictionary, id: String) -> bool:
	var veut := float(formation(id).get("boucliers", 0.0))
	if veut <= 0.0:
		return true
	var n := 0.0
	var bou := 0.0
	for x in camp["corps"]:
		if x["type"] in ["lance", "epee"]:
			n += float(x["n0"])
			bou += float(x["n0"]) * float(x["b"])
	return n > 0.0 and bou / n >= veut


# ------------------------------------------------------------------ le combat
## Joue la bataille jusqu'à sa t-ième seconde (INF : jusqu'au bout).
static func jouer(b: Dictionary, t := INF) -> void:
	while b["issue"] == "" and float(b["t"]) + 1.0 <= t:
		_seconde(b)


static func debout(camp: Dictionary) -> Array:
	return camp["corps"].filter(func(x): return not x["fuit"])


## Ceux qui tiennent cette place, arrivés et prêts à se battre.
static func en_place(camp: Dictionary, p: int) -> Array:
	return camp["corps"].filter(func(x): return not x["fuit"] and int(x["ou"]) == p and float(x["marche"]) <= 0.0 and not en_detour(x))


static func en_detour(x: Dictionary) -> bool:
	return x["ordre"] == "contourner" and not x["fuit"]


static func duree_du_detour(b: Dictionary, x: Dictionary) -> float:
	return float(conf()["combat"]["tour_s"]) * float(conf()["terrains"][b["lieu"]]["tour"]) / float(type(x["type"])["vite"])


## Qui ce corps frappe-t-il ? {"sur": [corps], "par": "face", "flanc", "dos", "passage" ou "tir"}.
static func cible(b: Dictionary, camp: int, x: Dictionary) -> Dictionary:
	var eux: Dictionary = b["camps"][1 - camp]
	var rien := {"sur": [], "par": ""}
	if x["fuit"] or float(x["marche"]) > 0.0:
		return rien
	var ou := int(x["ou"])
	if en_detour(x):
		if float(x["tour"]) < duree_du_detour(b, x):
			return rien
		for p in [ARRIERE, 1, 2 - ou, ou]:                # les archers sans garde d'abord, puis le dos de la ligne
			var la := en_place(eux, p)
			if not la.is_empty():                             # surpris d'abord ; puis ils se retournent
				var surpris: bool = float(x["tour"]) < duree_du_detour(b, x) + float(conf()["combat"]["surprise_s"])
				return {"sur": la, "par": "dos" if surpris else "face"}
		return rien
	var face := en_place(eux, ou) if ou != ARRIERE else []
	if x["type"] == "arc" and (ou == ARRIERE or face.is_empty()):
		if float(x["fleches"]) <= 0.0:
			return rien
		var mieux := []
		for p in 3:
			var la := en_place(eux, p)
			if _somme(la) > _somme(mieux):
				mieux = la
		return {"sur": mieux, "par": "tir"}
	if not face.is_empty():
		return {"sur": face, "par": "face"}
	var derriere_nous: Array = debout(eux).filter(func(y): return en_detour(y))
	var venus: Array = derriere_nous.filter(func(y): return float(y["tour"]) >= duree_du_detour(b, y))
	if not venus.is_empty():                              # personne devant : on fait face à ceux qui nous ont tournés
		return {"sur": venus, "par": "face"}
	if ou == ARRIERE:
		return rien
	var passent: Array = derriere_nous.filter(func(y): return int(y["ou"]) == ou)
	if not passent.is_empty() and x["ordre"] == "tenir":  # une aile libre les accroche au passage
		return {"sur": passent, "par": "passage"}
	if x["ordre"] == "charger":                           # plus personne en face : on se rabat sur le voisin
		for p in ([1, 2 - ou] if ou != 1 else ([0, 2] if _somme(en_place(eux, 0)) >= _somme(en_place(eux, 2)) else [2, 0])):
			var la := en_place(eux, p)
			if not la.is_empty():
				return {"sur": la, "par": "flanc"}
		var derriere := en_place(eux, ARRIERE)
		return {"sur": derriere, "par": "face"} if not derriere.is_empty() else rien
	return rien


static func _somme(liste: Array) -> float:
	return liste.reduce(func(s, x): return s + float(x["n"]), 0.0)


static func _seconde(b: Dictionary) -> void:
	var c: Dictionary = conf()["combat"]
	var lieu: Dictionary = conf()["terrains"][b["lieu"]]
	b["t"] = float(b["t"]) + 1.0
	for camp in 2:
		_decider(b, camp)
	var coups := []                                       # [corps touché, hommes perdus, moral perdu]
	for camp in 2:
		var moi: Dictionary = b["camps"][camp]
		for x in debout(moi):
			x["marche"] = maxf(0.0, float(x["marche"]) - 1.0)
			if en_detour(x):
				x["tour"] = float(x["tour"]) + 1.0
			var q := cible(b, camp, x)
			if q["sur"].is_empty():
				if int(x["ou"]) == ARRIERE:
					x["moral"] = minf(maxf(float(x["moral"]), 70.0), float(x["moral"]) + float(c["moral_repos"]))
				continue
			if x["type"] == "arc" and q["par"] == "tir":
				x["fleches"] = float(x["fleches"]) - 1.0
				if float(x["fleches"]) <= 0.0 and camp == 0:
					_dire(b, "fleches", x)
			_frapper(b, camp, x, q, coups, lieu)
			x["choc"] = maxf(0.0, float(x["choc"]) - 1.0)
		if float(moi["canons"]) > 0.0:                     # les navires, au-dessus des lignes
			var gros := []
			for p in 3:
				var la := en_place(b["camps"][1 - camp], p)
				if _somme(la) > _somme(gros):
					gros = la
			for y in gros:
				coups.append([y, float(c["mordant"]) * float(moi["canons"]) * float(c["canons"]) * float(y["n"]) / maxf(1.0, _somme(gros)), 0.0])
	for x in coups:
		var y: Dictionary = x[0]
		y["n"] = maxf(0.0, float(y["n"]) - x[1])
		y["moral"] = float(y["moral"]) - float(c["moral_perte"]) * x[1] / float(y["n0"]) - x[2]
	for camp in 2:
		for x in debout(b["camps"][camp]):
			if float(x["moral"]) <= float(c["rompt"]) or float(x["n"]) < float(x["n0"]) * float(c["reste"]) or float(x["n"]) < 0.6:
				x["fuit"] = true
				x["fuit_t"] = b["t"]
				_dire(b, "nous_fuit" if camp == 0 else "eux_fuit", x)
				for y in debout(b["camps"][camp]):
					y["moral"] = float(y["moral"]) - float(c["moral_fuite"]) * float(type(x["type"]).get("effroi", 1.0)) * (1.0 + float(x["n0"]) / maxf(1.0, _somme(b["camps"][camp]["corps"])))
				for y in debout(b["camps"][1 - camp]):
					y["moral"] = minf(100.0, float(y["moral"]) + float(c["moral_elan"]))
	_conclure(b)


## Un corps en frappe d'autres : ce qu'ils y perdent, partagé entre eux.
static func _frapper(b: Dictionary, camp: int, x: Dictionary, q: Dictionary, coups: Array, lieu: Dictionary) -> void:
	var c: Dictionary = conf()["combat"]
	var moi: Dictionary = b["camps"][camp]
	var eux: Dictionary = b["camps"][1 - camp]
	var fm := formation(moi["formation"])
	var fe := formation(eux["formation"])
	var t := type(x["type"])
	var o := ordre(x["ordre"])
	var face := _somme(q["sur"])
	var tir: bool = q["par"] == "tir"
	var n: float = float(x["n"]) if tir else minf(float(x["n"]), face * float(c["front"]) + float(c["front_plus"]))
	var a := n * float(x["f"]) * (0.55 + 0.45 * clampf(float(x["moral"]) / 60.0, 0.0, 1.3)) * (1.0 + float(moi["metier"]) * float(c["metier"]))
	a *= 1.0 + float(c["hasard"]) * (float(absi(hash([int(b["k"]), int(b["t"]), camp, x["id"]])) % 2001) / 1000.0 - 1.0)
	if tir:
		a *= float(t["tir"]) * float(lieu["fleches"]) * (float(conf()["terrains"]["pluie"]) if b["pluie"] else 1.0) * float(fe["fleches"])
	else:
		a *= float(t.get("melee", 1.0)) * float(o["attaque"]) * float(fm["attaque"]) * float(fm.get("centre" if int(x["ou"]) == 1 else "ailes", 1.0))
		if q["par"] == "passage":
			a *= float(c["passage"])
		elif q["par"] != "face":
			a *= float(c[q["par"]]) * float(fe["flanc"])
			if q["par"] == "dos" and float(x["tour"]) < duree_du_detour(b, x) + 1.0:
				_dire(b, "nous_dos" if camp == 0 else "eux_dos", x)
	for y in q["sur"]:
		var part := float(y["n"]) / maxf(0.1, face)
		var d := 1.0
		if tir:
			d = 1.0 + 0.7 * float(y["b"])
		else:
			d = float(ordre(y["ordre"])["defense"]) if q["par"] == "face" else 1.0
			d *= float(fe["defense"]) if q["par"] == "face" else 1.0
			d *= 1.0 / float(t["contre"].get(y["type"], 1.0))
			if float(x["choc"]) > 0.0:                    # le choc, qui se brise sur des lances qui tiennent
				d /= float(c["brise"]) if q["par"] == "face" and type(y["type"]).get("hampe", false) and y["ordre"] == "tenir" else float(c["choc"])
			if int(b["mur"]) == 1 - camp:
				d *= lerpf(1.0, float(Donnees.diplomatie["armee"]["palissade"]), float(b.get("rempart", 1.0)))      # un siège l'a pu entamer
			if lieu.has("haut") and camp == int(b.get("monte", 1)):
				d *= float(lieu["haut"])
		var perte := float(c["mordant"]) * a * part / (d * sqrt(maxf(0.2, float(y["f"]))))
		coups.append([y, perte, 0.0 if not q["par"] in ["flanc", "dos"] else float(c["moral_flanc"]) * (1.6 if q["par"] == "dos" else 1.0)])


## Ceux à qui personne n'a rien dit font au mieux : boucher un trou, se rabattre quand la voie est libre.
static func _decider(b: Dictionary, camp: int) -> void:
	if int(b["t"]) % int(conf()["combat"]["reaction_s"]) != 0:
		return
	var moi: Dictionary = b["camps"][camp]
	var eux: Dictionary = b["camps"][1 - camp]
	for x in debout(moi):
		if x["mien"] or float(x["marche"]) > 0.0 or en_detour(x):
			continue
		var ou := int(x["ou"])
		if ou == ARRIERE and x["type"] != "arc":
			for p in [1, 0, 2]:
				if en_place(moi, p).is_empty() and not en_place(eux, p).is_empty():
					x["ou"] = p
					x["marche"] = float(conf()["combat"]["marche_s"]) / float(type(x["type"])["vite"])
					break
		elif ou != ARRIERE and x["type"] != "arc" and en_place(eux, ou).is_empty() and x["ordre"] != "charger":
			x["ordre"] = "charger"
		elif ou != ARRIERE and x["type"] == "arc" and debout(moi).any(func(y): return y["type"] != "arc" and int(y["ou"]) != ARRIERE):
			x["ou"] = ARRIERE


static func force_restante(camp: Dictionary) -> float:
	return debout(camp).reduce(func(s, x): return s + float(x["n"]) * float(x["f"]) * (0.3 + float(x["moral"]) / 100.0), 0.0)


static func _conclure(b: Dictionary) -> void:
	var tient: Array = b["camps"].map(func(c): return debout(c).any(func(x): return x["type"] != "arc") or debout(c).size() > 0 and c["corps"].all(func(x): return x["type"] == "arc"))
	if tient[0] and tient[1] and float(b["t"]) < float(conf()["combat"]["duree_s"]):
		return
	var gagne: bool = tient[0] and (not tient[1] or force_restante(b["camps"][0]) >= force_restante(b["camps"][1]))
	b["issue"] = "gagne" if gagne else "perdu"


static func _dire(b: Dictionary, cle: String, x: Dictionary) -> void:
	b["dits"].append([b["t"], cle, x["type"]])
	if b["dits"].size() > 6:
		b["dits"].pop_front()


## Ce qu'il reste d'un camp encore debout, de 0 à 1.
static func reste(camp: Dictionary) -> float:
	var avant: float = camp["corps"].reduce(func(s, x): return s + float(x["n0"]) * float(x["f"]), 0.0)
	return debout(camp).reduce(func(s, x): return s + float(x["n"]) * float(x["f"]), 0.0) / maxf(0.1, avant)


## Combien d'hommes de ces sortes sont tombés dans ce camp.
static func tombes(camp: Dictionary, types := Combat.SOLDATS) -> int:
	return roundi(camp["corps"].reduce(func(s, x): return s + (float(x["n0"]) - float(x["n"]) if x["type"] in types else 0.0), 0.0))
