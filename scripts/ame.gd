class_name Ame
extends RefCounted
## Ce que quelqu'un a dans la tête (Axel, 01/01/2027 : « ajoute une intelligence artificielle aux gens ») : son
## caractère, son humeur, ce qui lui est arrivé ou ce qu'on lui a raconté, et ce qu'il pense des autres. Il choisit
## de quoi parler et quoi répondre ; scripts/ames.gd dit à qui et où. Réglages : data/ames.json.

var cle := ""
var nom := ""
var genre := ""                  # « membre », « passant », « voisin », « marchand », « habitant »
var femme := false
var enfant := false
var traits: Array = []
var humeur := 55.0               # 0 : au plus mal, 100 : au comble de la joie
var souvenirs: Array = []        # {"s": sujet, "m": de qui ou de quoi, "p": ce qu'il en reste (0..1), "j": jour, "de": qui l'a raconté}
var liens: Dictionary = {}       # {cle: {"v": -100 à 100, "nom": nom}} ; « joueur » : celui qu'on joue
var dits: Dictionary = {}        # {sujet: instant}, pour ne pas radoter
var saluts: Dictionary = {}      # {cle: instant}
var questions := 0.0             # questions posées d'affilée par le joueur
var _hasard := RandomNumberGenerator.new()


static func conf() -> Dictionary:
	return Donnees.ames


func naitre(c: String, g: String, f: bool, e: bool, n := "") -> Ame:
	cle = c
	genre = g
	femme = f
	enfant = e
	_hasard.seed = hash([Etat.graine, "ame", c])
	var tous: Array = conf()["traits"].keys()
	while traits.size() < 2:
		var t: String = tous[_hasard.randi_range(0, tous.size() - 1)]
		if not t in traits and not traits.any(func(x): return trait_(x).get("contraire", "") == t):
			traits.append(t)
	nom = n if n != "" else _prenom()
	humeur = _fond()
	return self


func _prenom() -> String:
	var age := TenuesEpoque.actuelle()
	if age == "":
		return Apparence.nom_au_hasard(_hasard)
	var p: Dictionary = conf()["prenoms"]
	var l: Array = p["moderne" if age in p["ages_modernes"] else "ancien"]["femme" if femme else "homme"]
	return str(l[_hasard.randi_range(0, l.size() - 1)])


static func trait_(id: String) -> Dictionary:
	return conf()["traits"].get(id, {})


func nom_trait(id: String) -> String:
	return str(trait_(id)["nom_f" if femme else "nom"])


## Le produit, ou la somme, de ce que ses traits changent à un réglage.
func _par_traits(quoi: String, depart: float, produit := false) -> float:
	for t in traits:
		if trait_(t).has(quoi):
			depart = depart * float(trait_(t)[quoi]) if produit else depart + float(trait_(t)[quoi])
	return depart


func envie() -> float:
	return _par_traits("envie", 1.0, true) * (1.3 if enfant else 1.0)


# ------------------------------------------------------------------ humeur
## L'humeur où il revient quand rien ne se passe : son caractère, ce qui lui pèse ou le réjouit, ses amis.
func _fond() -> float:
	var h := _par_traits("humeur", 56.0)
	for s in souvenirs:
		h += float(conf()["sujets"].get(s["s"], {}).get("ton", 0)) * float(s["p"]) * 2.5
	for c in liens:
		h += 2.0 if float(liens[c]["v"]) > 35.0 else (-2.0 if float(liens[c]["v"]) < -25.0 else 0.0)
	return clampf(h, 5.0, 95.0)


## dt secondes passent ; besoins : la moyenne de ce dont il a besoin, 0 à 100 (négatif : on ne sait pas).
func vivre(dt: float, besoins := -1.0) -> void:
	var but := _fond()
	if besoins >= 0.0:
		but += (besoins - 65.0) * 0.5
	humeur = clampf(lerpf(humeur, but, 1.0 - exp(-0.02 * dt)), 0.0, 100.0)
	questions = maxf(0.0, questions - dt / float(conf()["parler"]["lassitude_s"]) * 4.0)


func emouvoir(n: float) -> void:
	humeur = clampf(humeur + n, 0.0, 100.0)


## Son visage, de 0 (au plus mal) à 4.
func visage() -> int:
	return clampi(int(humeur / 20.0), 0, 4)


# ------------------------------------------------------------------ ce qu'il pense des autres
func lien(autre: Ame) -> float:
	if not liens.has(autre.cle):
		var v := float(hash([Etat.graine, mini(hash(cle), hash(autre.cle)), maxi(hash(cle), hash(autre.cle))]) % 36) - 10.0
		for t in traits:
			if t in autre.traits:
				v += 14.0
			elif autre.traits.has(trait_(t).get("contraire", "")):
				v -= 20.0
		if genre == autre.genre and genre in ["membre", "habitant"]:
			v += 12.0                # ceux qui vivent ensemble
		liens[autre.cle] = {"v": v, "nom": autre.nom}
	return float(liens[autre.cle]["v"])


func changer_lien(autre: Ame, n: float) -> void:
	lien(autre)
	liens[autre.cle]["v"] = clampf(float(liens[autre.cle]["v"]) + n, -100.0, 100.0)


func lien_joueur() -> float:
	return float(liens.get("joueur", {"v": 0.0})["v"])


func connait_le_joueur() -> bool:
	return liens.has("joueur")


func changer_joueur(n: float) -> void:
	liens["joueur"] = {"v": clampf(lien_joueur() + n, -100.0, 100.0), "nom": ""}


## Le nom de celui qu'il aime le plus (ou le moins), hors de « sauf » (des clés). « » : personne à ce point.
func proche(sauf: Array = [], rival := false) -> String:
	var c := cle_proche(sauf, rival)
	return str(liens[c]["nom"]) if c != "" else ""


func cle_proche(sauf: Array = [], rival := false) -> String:
	var mieux := 26.0 if not rival else 16.0
	var res := ""
	for c in liens:
		var v := float(liens[c]["v"]) * (-1.0 if rival else 1.0)
		if v > mieux and not c in sauf and str(liens[c]["nom"]) not in ["", nom]:
			mieux = v
			res = c
	return res


# ------------------------------------------------------------------ souvenirs
func retenir(s: String, m: String, force: float, de := "") -> void:
	var la := souvenir(s, m)
	if not la.is_empty():
		la["p"] = maxf(float(la["p"]), force)
		return
	souvenirs.append({"s": s, "m": m, "p": force, "j": Etat.temps_jeu, "de": de})
	if souvenirs.size() > int(conf()["reglages"]["memoire"]):
		souvenirs.sort_custom(func(a, b): return float(a["p"]) > float(b["p"]))
		souvenirs.pop_back()


func souvenir(s: String, m: String) -> Dictionary:
	for x in souvenirs:
		if x["s"] == s and x["m"] == m:
			return x
	return {}


func oublier(jours: float) -> void:
	for x in souvenirs:
		x["p"] = float(x["p"]) * pow(1.0 - float(conf()["reglages"]["oubli_jour"]), jours)
	souvenirs = souvenirs.filter(func(x): return float(x["p"]) > 0.08)


# ------------------------------------------------------------------ de quoi parler
## Le sujet dont il a le plus envie de parler avec ces gens, dans ces circonstances (Ames.contexte) :
## {"id", "mot", "souvenir"}, ou {} s'il n'a rien à dire. deja : les sujets dont on vient de parler ici.
func choisir(autres: Array, ctx: Dictionary, deja: Array, rng: RandomNumberGenerator) -> Dictionary:
	var mieux := 0.0
	var res := {}
	for id in conf()["sujets"]:
		if id in deja:
			continue
		var s: Dictionary = conf()["sujets"][id]
		if (enfant and not s.has("enfant")) or (not enfant and s.get("enfant", "") == "seul"):
			continue
		if s.get("avec_enfant", false) and not autres.any(func(a): return a.enfant):
			continue
		var c := {"id": id, "mot": "", "souvenir": {}}
		var v := float(s["poids"]) * rng.randf_range(0.55, 1.45)
		if not _permis(s.get("si", {}), autres, ctx):
			continue
		if s.get("si", {}).get("souvenir", false):
			c["souvenir"] = _a_raconter(id, autres)
			if c["souvenir"].is_empty():
				continue
			v *= 0.35 + float(c["souvenir"]["p"])
		c["mot"] = _mot(str(s.get("mot", "")), c["souvenir"], autres, ctx)
		if s.has("mot") and c["mot"] == "":
			continue
		if traits.any(func(t): return id in trait_(t).get("aime", [])):
			v *= 1.8
		if Etat.temps_jeu - float(dits.get(id, -9999.0)) < 300.0:
			v *= 0.12
		if v > mieux:
			mieux = v
			res = c
	return res


func _mot(quoi: String, souv: Dictionary, autres: Array, ctx: Dictionary) -> String:
	var sauf: Array = autres.map(func(a): return a.cle)
	match quoi:
		"souvenir":
			return str(souv.get("m", ""))
		"ami":
			return proche(sauf)
		"rival":
			return proche(sauf, true)
		"chef", "souverain":
			var n := str(ctx.get(quoi, ""))
			return n if n != nom and not autres.any(func(a): return a.nom == n) else ""
	return ""


## Le souvenir le plus vif de ce sujet, de préférence un que les autres n'ont pas encore entendu.
func _a_raconter(sujet: String, autres: Array) -> Dictionary:
	var mieux := 0.0
	var res := {}
	for x in souvenirs:
		if x["s"] != sujet or autres.any(func(a): return a.nom == x["m"]) or x["m"] == nom:
			continue
		var v := float(x["p"]) * (0.5 if autres.all(func(a): return not a.souvenir(sujet, x["m"]).is_empty()) else 1.0)
		if v > mieux:
			mieux = v
			res = x
	return res


func _permis(si: Dictionary, autres: Array, ctx: Dictionary) -> bool:
	for k in si:
		var x = si[k]
		var ok := true
		match k:
			"saison", "temps", "age":
				ok = ctx[k] in x
			"nuit", "feu", "dedans", "regne", "chantier", "enfants", "voisins":
				ok = bool(ctx[k]) == x
			"habitants":
				ok = int(ctx["habitants"]) >= int(x)
			"vivres_min":
				ok = genre == "membre" and float(ctx["vivres"]) >= float(x)
			"savoir":
				ok = Technologies.etat(str(x)) == Technologies.MAITRISEE
			"besoin":
				ok = genre == "membre" and float(ctx["besoins"].get(cle, {}).get(x[0], 100.0)) < float(x[1])
			"lien_min":
				ok = autres.all(func(a): return lien(a) >= float(x))
			"lien_max":
				ok = autres.any(func(a): return lien(a) <= float(x))
			"genre", "metier":
				ok = genre in x
			"chez":
				ok = autres.any(func(a): return a.genre in x)
		if not ok:
			return false
	return true


## Ce qu'il répond à ce sujet : « oui », « non », « rit », « console », selon son caractère et ce qu'il pense de l'autre.
func repondre(sujet: String, qui: Ame, rng: RandomNumberGenerator) -> String:
	var s: Dictionary = conf()["sujets"][sujet]
	var p: Dictionary = Donnees.paroles["sujets"][sujet]
	if p.has("console") and rng.randf() < 0.55 or not p.has("oui") and p.has("console"):
		return "console"
	var d_accord := clampf(_par_traits("oui", 0.66) + lien(qui) / 220.0 + (humeur - 55.0) / 260.0, 0.12, 0.95)
	if rng.randf() > d_accord and (p.has("non") or float(s.get("ton", 0)) > -2.0):
		return "non"
	return "rit" if p.has("rit") and rng.randf() < (0.6 if "joyeux" in traits else 0.35) else "oui"


## Une réplique de cette liste qui lui ressemble ; « » s'il n'en a pas. redites : celles qu'on vient d'entendre.
func dire(liste: Array, mot: String, redites: Array, rng: RandomNumberGenerator) -> String:
	var mieux := 0.0
	var res := ""
	for r in liste:
		var t := str(r["t"])
		if (t.contains("%s") and mot == "") or (r.has("trait") and not r["trait"] in traits):
			continue
		var v := rng.randf_range(0.2, 1.0) * (2.6 if r.has("trait") else 1.0) * (0.15 if t in redites else 1.0)
		if v > mieux:
			mieux = v
			res = t
	if res != "":
		redites.append(res)
		if redites.size() > 40:
			redites.pop_front()
	return Donnees.phrase(res, [mot]) if res.contains("%s") else res


# ------------------------------------------------------------------ sauvegarde
func vers_dict() -> Dictionary:
	return {"g": genre, "f": femme, "e": enfant, "nom": nom, "t": traits, "h": humeur, "s": souvenirs, "l": liens}


func depuis_dict(c: String, d: Dictionary) -> Ame:
	cle = c
	genre = str(d.get("g", ""))
	femme = bool(d.get("f", false))
	enfant = bool(d.get("e", false))
	nom = str(d.get("nom", ""))
	traits = d.get("t", []).filter(func(t): return conf()["traits"].has(t))
	humeur = float(d.get("h", 55.0))
	souvenirs = d.get("s", []).filter(func(x): return conf()["sujets"].has(x.get("s", "")))
	liens = d.get("l", {})
	return self
