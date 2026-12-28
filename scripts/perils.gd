extends Node
## Les dangers de la cité (demande d'Axel du 24/12) : crues au bord d'une eau qui coule, incendies,
## maladies, hivers durs. Un seul à la fois, toujours annoncé, et toujours un geste pour s'en défendre.
## Contenu et nombres : data/perils.json. État : Etat.cite["perils"], sauvegardé avec la partie. Dessin :
## scripts/crue.gd (l'eau, la digue) et scripts/feux_cite.gd (flammes, ruines, malades).

signal change                         # un danger commence, évolue ou finit

const Crue := preload("res://scripts/crue.gd")
const Feux := preload("res://scripts/feux_cite.gd")

var cite: Node2D = null
var partie: Node = null
var crue: Node2D = null
var feux: Node2D = null
var _cotes: Dictionary = {}           # numéro de lot -> distance à l'eau qui coule (INF : loin)
var _porteurs: Array = []              # passants qui ont pris un seau
var _effets: Dictionary = {}          # effets additionnés depuis le dernier compte


func configurer(c: Node2D, p: Node) -> void:
	cite = c
	partie = p
	crue = Crue.new()
	cite.add_child(crue)
	crue.configurer(self)
	feux = Feux.new()
	cite.add_child(feux)
	feux.configurer(self)


static func conf() -> Dictionary:
	return Donnees.perils


static func decl(id: String) -> Dictionary:
	for p in conf()["perils"]:
		if p["id"] == id:
			return p
	return {}


func etat() -> Dictionary:
	if Etat.cite.is_empty():
		return {}
	if not Etat.cite.has("perils"):
		Etat.cite["perils"] = {"jour": 0.0, "prochain": float(conf()["calendrier"]["repit_jours"]), "numero": 0,
			"dernier": "", "actif": {}, "immunite": 0.0, "limon": [], "ruines": [], "digue": {}}
	return Etat.cite["perils"]


## Le danger en cours : {"id", "k" (son numéro), "t" (secondes depuis l'annonce)…}, ou {}.
func actif() -> Dictionary:
	return etat().get("actif", {})


func en_cours(id: String) -> bool:
	return actif().get("id", "") == id


func _hasard(sel: Array) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, "perils"] + sel)
	return rng


static func _jour_s() -> float:
	return float(Donnees.population["tribu"]["duree_jour_s"])


func _maitrisee(id: String) -> bool:
	return Technologies.etat(id) == Technologies.MAITRISEE


func _lot(k: int) -> Dictionary:
	for l in cite.lots():
		if int(l["k"]) == k:
			return l
	return {}


# ------------------------------------------------------------------ le temps
## Avance de dj journées ; appelé par la cité avant son propre compte.
func compter(dj: float) -> void:
	var e := etat()
	_effets.clear()
	if Etat.creatif:                      # aucun danger en mode créatif
		if not e["actif"].is_empty():
			e["actif"] = {}
			change.emit()
		return
	e["jour"] = float(e["jour"]) + dj
	var mesures := _mesurer_des_lots(en_cours("crue"))
	var jour := float(e["jour"])
	e["limon"] = e["limon"].filter(func(x): return float(x[1]) > jour)
	if e["actif"].is_empty():
		if jour >= float(e["prochain"]) and mesures:   # au retour dans une partie, on attend de savoir ce que borde la rivière
			_tirer()
		return
	var a: Dictionary = e["actif"]
	a["t"] = float(a["t"]) + dj * _jour_s()
	match str(a["id"]):
		"crue":
			if not a.has("noyes"):        # crue écrite à la main dans une sauvegarde d'essai
				_preparer_crue(a, _hasard(["crue", int(a["k"])]))
			_suivre_crue(a, dj * _jour_s())
		"incendie":
			_suivre_incendie(a, dj * _jour_s())
		"maladie":
			_suivre_maladie(a, dj)
		"hiver":
			_suivre_hiver(a, dj)
		"attaque":
			cite.diplomatie.suivre_attaque(a)
		_:
			e["actif"] = {}               # danger retiré des données depuis la sauvegarde
	_effets.clear()
	change.emit()


## Quel danger maintenant ? La saison compte, et le même ne revient guère deux fois de suite.
func _tirer() -> void:
	var e := etat()
	var c: Dictionary = conf()["calendrier"]
	e["prochain"] = float(e["jour"]) + float(c["retente_jours"])
	if cite.population() < int(c["habitants_min"]):
		return
	var rng := _hasard(["tirage", int(e["numero"]), int(float(e["jour"]) * 10.0)])
	var saison := str(Etat.saison().get("id", ""))
	var poids := {}
	var total := 0.0
	for p in conf()["perils"]:
		var w := float(p["poids"].get(saison, 0.0)) * (0.3 if p["id"] == e["dernier"] else 1.0)
		if w > 0.0 and possible(p["id"]):
			if p["id"] == "attaque":
				w *= cite.diplomatie.envie()
			poids[p["id"]] = w
			total += w
	var x := rng.randf() * total
	for id in poids:
		x -= poids[id]
		if x <= 0.0:
			commencer(id)
			return


func possible(id: String) -> bool:
	var p := decl(id)
	match id:
		"crue":
			return _menaces(float(p["portee_u"])).size() >= int(p["lots_min"])
		"incendie":
			return _inflammables().size() >= int(p["batis_min"]) and not str(Etat.meteo().get("id", "")) in ["pluie", "neige"]
		"maladie":
			return cite.population() >= int(p["habitants_min"]) and float(etat()["jour"]) >= float(etat()["immunite"])
		"attaque":
			return not cite.diplomatie.hostiles().is_empty()
	return true


func commencer(id: String) -> void:
	var e := etat()
	var p := decl(id)
	e["numero"] = int(e["numero"]) + 1
	e["dernier"] = id
	var a := {"id": id, "k": int(e["numero"]), "t": 0.0}
	var rng := _hasard([id, a["k"]])
	var texte := str(p["alerte"])
	match id:
		"crue":
			_preparer_crue(a, rng)
			if Etat.saison().get("id", "") == "printemps":
				texte = str(p["alerte_printemps"])
		"incendie":
			a.merge({"feux": [], "perdus": 0, "chaine": false})
			var bois := _inflammables()
			_allumer(a, bois[rng.randi_range(0, bois.size() - 1)])
		"maladie":
			a.merge({"m": 0.0, "morts": 0.0, "quarantaine": false, "soins": false})
		"hiver":
			a.merge({"dette": 0.0, "froid": false, "morts": 0.0, "rations": false})
		"attaque":
			cite.diplomatie.preparer_attaque(a)
			if a["par"] == "mer":
				texte = str(Marine.conf()["guerre"]["alerte"])
			elif a["par"] == "eau":
				texte = cite.diplomatie.caravanes.porteurs["eau"].alerte(a["v"])
	e["actif"] = a
	_effets.clear()
	cite.prevenir(texte)
	Etat.essayer("signal:peril_" + id)
	change.emit()


## Jusqu'où cette crue ira et qui elle menace.
func _preparer_crue(a: Dictionary, rng: RandomNumberGenerator) -> void:
	var p := decl("crue")
	_mesurer_des_lots(true)
	var etendue := rng.randf_range(float(p["etendue_u"][0]), float(p["etendue_u"][1]))
	for t in p["etendue_selon_savoirs"]:
		if _maitrisee(t):
			etendue *= float(p["etendue_selon_savoirs"][t])
	# une crue annoncée atteint toujours quelque chose, sinon l'alerte serait pour rien
	var proches := _menaces(float(p["portee_u"])).map(func(l): return cote(l))
	proches.sort()
	if not proches.is_empty():
		etendue = maxf(etendue, float(proches[mini(proches.size(), int(p["lots_min"])) - 1]) + 12.0)
	a.merge({"e": etendue, "menaces": _menaces(etendue).map(func(l): return int(l["k"])), "noyes": []})


func _finir(texte: String) -> void:
	var e := etat()
	var ecart: Array = conf()["calendrier"]["ecart_jours"]
	e["prochain"] = float(e["jour"]) + _hasard(["ecart", int(e["numero"])]).randf_range(float(ecart[0]), float(ecart[1]))
	e["actif"] = {}
	_effets.clear()
	cite.prevenir(texte)
	change.emit()


# ------------------------------------------------------------------ ce que la cité en ressent
## Ce que multiplie le danger en cours (1 : rien) : recolte, rations, chantier, bras, arrivees.
func effet(cle: String) -> float:
	if etat().is_empty():
		return 1.0
	if not _effets.has(cle):
		_effets[cle] = _calculer(cle)
	return _effets[cle]


func _calculer(cle: String) -> float:
	var a := actif()
	var p := decl(str(a.get("id", "")))
	var f := _recolte_des_champs() if cle == "recolte" else 1.0
	match str(a.get("id", "")):
		"crue":
			if cle == "chantier" and niveau() > 0.0:
				f *= float(p["chantier"])
		"incendie":
			if cle == "chantier" and a["chaine"]:
				f *= float(p["chaine"]["chantier"])
		"maladie":
			if cle == "bras":
				f *= 1.0 - float(a["m"])
			elif cle == "chantier" and a["quarantaine"]:
				f *= float(p["quarantaine"]["chantier"])
			elif cle == "arrivees":
				f *= 0.0 if a["quarantaine"] else 1.0 - float(a["m"])
		"hiver":
			if cle == "recolte":
				f *= float(p["recolte"])
			elif cle == "rations" and a["rations"]:
				f *= float(p["rations"]["rations"])
			elif cle == "arrivees" and a["rations"]:
				f = 0.0
		"attaque":
			if cle == "chantier" and a["milice"]:
				f *= float(p["milice"]["chantier"])
	return f


## Un champ sous l'eau ne donne rien ; le limon le rend ensuite plus fertile.
func _recolte_des_champs() -> float:
	var noyes: Array = actif().get("noyes", []) if en_cours("crue") else []
	var limon := {}
	for x in etat()["limon"]:
		limon[int(x[0])] = true
	if noyes.is_empty() and limon.is_empty():
		return 1.0
	var bonus := float(decl("crue")["limon"]["recolte"])
	var n := 0
	var total := 0.0
	for l in cite.lots():
		if l["t"] == "champs" and cite.bati(l):
			n += 1
			if not noyes.any(func(k): return int(k) == int(l["k"])):
				total += bonus if limon.has(int(l["k"])) else 1.0
	return total / n if n > 0 else 1.0


# ------------------------------------------------------------------ crue
## Distance d'un lot à l'eau qui coule la plus proche ; INF au-delà de la portée. Jamais un lac ni la mer.
func cote(l: Dictionary) -> float:
	var k := int(l["k"])
	if not _cotes.has(k):
		_cotes[k] = cote_de(emprise(l))
	return _cotes[k]


func cote_de(r: Rect2) -> float:
	var p := decl("crue")
	var eaux: Array = p["eaux"]
	var portee := float(p["portee_u"])
	var cu: float = cite.carte.case_u
	var mieux := INF
	for j in range(floori((r.position.y - portee) / cu), ceili((r.end.y + portee) / cu) + 1):
		for i in range(floori((r.position.x - portee) / cu), ceili((r.end.x + portee) / cu) + 1):
			var q := Vector2(i, j) * cu
			var d := q.distance_to(q.clamp(r.position, r.end))
			if d < mieux and d <= portee and float(cite.carte.sommet(i, j)[1]) in eaux:
				mieux = d
	return mieux


## Ce que l'eau doit toucher pour gêner : les murs d'une maison, toute la surface d'un champ.
func emprise(l: Dictionary) -> Rect2:
	var s: Rect2 = cite._solide(l)
	return s if s.has_area() else cite.zone_de(l).grow(-8.0)


## La distance à l'eau se mesure quelques lots par seconde : elle ne coûte rien à la fluidité. Pendant une
## crue, tous d'un coup : la digue et son prix en dépendent. Vrai quand tous sont mesurés.
func _mesurer_des_lots(tous := false) -> bool:
	var reste := 4
	for l in cite.lots():
		if not _cotes.has(int(l["k"])):
			cote(l)
			reste -= 1
			if reste <= 0 and not tous:
				return false
	return true


## Bâtiments debout que l'eau atteindrait en s'étendant jusque-là.
func _menaces(etendue: float) -> Array:
	return cite.lots().filter(func(l): return (cite.bati(l) or cite.en_chantier(l)) \
		and float(_cotes.get(int(l["k"]), INF)) < etendue and not tenu(int(l["k"])))


## Hauteur de la crue, de 0 (dans son lit) à 1 (au plus haut).
func niveau() -> float:
	if not en_cours("crue"):
		return 0.0
	var p := decl("crue")
	var t := float(actif()["t"]) - float(p["annonce_s"])
	if t <= 0.0:
		return 0.0
	var haut := float(p["montee_s"]) + float(p["plein_s"])
	if t > haut:
		return smoothstep(1.0, 0.0, (t - haut) / float(p["decrue_s"]))
	return smoothstep(0.0, 1.0, t / float(p["montee_s"]))


## Jusqu'où va l'eau en ce moment, en unités depuis la rive.
func etendue() -> float:
	return niveau() * float(actif().get("e", 0.0))


## Protégé par la digue ?
func tenu(k: int) -> bool:
	return etat()["digue"].get("tient", []).any(func(x): return int(x) == k)


func noye(k: int) -> bool:
	if not en_cours("crue") or not actif()["noyes"].any(func(x): return int(x) == k):
		return false
	var l := _lot(k)
	return not l.is_empty() and cote(l) < etendue()


func _suivre_crue(a: Dictionary, dt: float) -> void:
	var p := decl("crue")
	_monter_la_digue(dt)
	var fin := float(p["annonce_s"]) + float(p["montee_s"]) + float(p["plein_s"])
	var jusqu := etendue()
	for l in _menaces(jusqu):
		if not a["noyes"].any(func(x): return int(x) == int(l["k"])):
			a["noyes"].append(int(l["k"]))
	if float(a["t"]) >= fin - float(p["plein_s"]) and not a.has("gate"):
		# les greniers des maisons noyées sont perdus, une seule fois
		a["gate"] = true
		var batis: int = cite.lots().filter(cite.bati).size()
		Etat.cite["vivres"] = float(Etat.cite["vivres"]) * (1.0 - float(p["vivres_perdus"]) * minf(1.0, float(a["noyes"].size()) / maxf(1.0, batis)))
	if float(a["t"]) >= fin and not a.has("emporte"):
		a["emporte"] = 0
		var rng := _hasard(["emporte", int(a["k"])])
		for k in a["noyes"]:
			var l := _lot(int(k))
			if l.is_empty() or l["t"] == "champs" or not cite.bati(l) or l["r"] in p["emporte"]["tient"]:
				continue
			if int(a["emporte"]) < int(p["emporte"]["max"]) and rng.randf() < float(p["emporte"]["chance"]):
				a["emporte"] = int(a["emporte"]) + 1
				_perdre(l, "boue")
	if float(a["t"]) >= fin + float(p["decrue_s"]):
		var limon := false
		for k in a["noyes"]:
			if str(_lot(int(k)).get("t", "")) == "champs":
				limon = true
				etat()["limon"] = etat()["limon"].filter(func(x): return int(x[0]) != int(k))
				etat()["limon"].append([int(k), float(etat()["jour"]) + float(p["limon"]["jours"])])
		_finir(str(p["fin_tenue" if a["noyes"].is_empty() else "fin" if limon else "fin_sans_champ"]))


## Ce que la digue doit garder : tout ce qu'une crue pourrait atteindre un jour, pas seulement celle-ci.
func _a_garder() -> Array:
	_mesurer_des_lots(true)
	var ks: Array = actif().get("menaces", []).map(func(k): return int(k))
	for l in _menaces(float(decl("crue")["portee_u"])):
		if not int(l["k"]) in ks:
			ks.append(int(l["k"]))
	return ks


## Ce que coûterait la digue contre la crue annoncée.
func cout_digue() -> Dictionary:
	var c: Dictionary = decl("crue")["digue"]
	var n := _a_garder().size()
	var res := {}
	for id in c["cout_par_lot"]:
		res[id] = mini(int(c["cout_max"][id]), maxi(1, ceili(n * float(c["cout_par_lot"][id]))))
	return res


## La digue passe entre l'eau et le bâtiment menacé le plus proche d'elle, et reste après la crue.
func _elever_la_digue() -> void:
	var c: Dictionary = decl("crue")["digue"]
	var d: Dictionary = etat()["digue"]
	var gardes: Array = d.get("k", []).map(func(x): return int(x))
	for k in _a_garder():
		if not k in gardes:
			gardes.append(k)
	var recul := INF
	for k in gardes:
		var l := _lot(k)
		if not l.is_empty():
			recul = minf(recul, cote(l) - float(c["marge_u"]))
	etat()["digue"] = {"k": gardes, "l": maxf(recul, float(c["recul_min_u"])), "n": 0.0, "tient": d.get("tient", [])}


func _monter_la_digue(dt: float) -> void:
	var d: Dictionary = etat()["digue"]
	if d.is_empty() or float(d["n"]) >= 1.0:
		return
	d["n"] = minf(1.0, float(d["n"]) + dt / float(decl("crue")["digue"]["duree_s"]))
	if float(d["n"]) >= 1.0:
		d["tient"] = d["k"].duplicate()
		var siens: Array = d["tient"]
		if en_cours("crue"):         # l'eau déjà entrée se retire derrière la digue
			actif()["noyes"] = actif()["noyes"].filter(func(k): return not siens.any(func(x): return int(x) == int(k)))


## Un bâtiment à cet endroit craindrait-il la rivière (pour prévenir pendant qu'on trace) ?
func inondable(r: Rect2) -> bool:
	return cote_de(r) < float(decl("crue")["portee_u"])


# ------------------------------------------------------------------ incendie
func _inflammables() -> Array:
	var q: Array = decl("incendie")["quartiers"]
	return cite.lots().filter(func(l): return cite.bati(l) and l["t"] in q)


func _allumer(a: Dictionary, l: Dictionary) -> void:
	Sons.moment("feu_gagne", cite._pos(l))
	a["feux"].append({"k": int(l["k"]), "b": 0.0, "e": 0.0, "eau": _eau_pres_de(cite._pos(l))})


## L'eau la plus proche du feu : un canal, un puits ou une rive toute proche, ou rien.
func _eau_pres_de(p: Vector2) -> String:
	var r := float(decl("incendie")["portee_eau_u"])
	if cite.carte.canaux.sert(Rect2(p, Vector2.ZERO), r):
		return "canal"
	for o in partie.camp.batiments():
		if o.def["camp"].get("eau_potable", false) and o.position.distance_to(p) <= r:
			return "eau"
	return "loin" if cite.carte.eau_proche(p, r).is_empty() else "eau"


func _objet_au_camp(id: String) -> bool:
	return partie.camp.batiments().any(func(o): return o.def.get("id", "") == id and not partie.camp.arrete(o))


func _suivre_incendie(a: Dictionary, dt: float) -> void:
	var p := decl("incendie")
	var pluie := float(p["pluie"]) if str(Etat.meteo().get("id", "")) in ["pluie", "orage", "neige"] else 1.0
	var seaux := lerpf(1.0, float(p["chaine"]["facteur"]), float(seaux_prets()) / accourus()) if a["chaine"] else 1.0
	var rng := _hasard(["gagne", int(a["k"]), int(float(a["t"]) * 10.0)])
	for f in a["feux"].duplicate():
		var l := _lot(int(f["k"]))
		if l.is_empty() or not cite.bati(l):
			a["feux"].erase(f)
			continue
		f["e"] = float(f["e"]) + dt / float(p["eteint_s"][f["eau"]]) * pluie * seaux
		f["b"] = float(f["b"]) + dt / float(p["brule_s"].get(l["r"], p["brule_s"]["autre"]))
		if float(f["e"]) >= 1.0:
			a["feux"].erase(f)
		elif float(f["b"]) >= 1.0:
			a["feux"].erase(f)
			a["perdus"] = int(a["perdus"]) + 1
			_vider(l)
			_perdre(l, "brulee")
		elif float(f["b"]) > 0.3 and a["feux"].size() < int(p["a_la_fois_max"]) \
				and a["feux"].size() + int(a["perdus"]) < int(p["perdus_max"]) and rng.randf() < dt / float(p["gagne_s"]):
			var voisin := _voisin(a, l, float(p["gagne_u"]))
			if not voisin.is_empty():
				_allumer(a, voisin)
	if a["feux"].is_empty():
		_finir(str(p["fin" if int(a["perdus"]) > 0 else "fin_sauve"]))


## Combien de villageois accourent quand le feu prend, et combien ont un seau dans la réserve.
func accourus() -> int:
	var c: Dictionary = decl("incendie")["chaine"]
	return clampi(roundi(cite.population() / float(c["habitants_par_seau"])), int(c["seaux"][0]), int(c["seaux"][1]))


func seaux_prets() -> int:
	return mini(accourus(), a_de_quoi(str(decl("incendie")["chaine"]["seau"])))


## Ce passant prend-il un seau ? Autant de porteurs que de seaux, jamais plus.
func donner_un_seau(p: Node2D) -> bool:
	if not en_cours("incendie") or not actif()["chaine"] or actif()["feux"].is_empty():
		_porteurs.clear()
		return false
	_porteurs = _porteurs.filter(func(x): return is_instance_valid(x))
	if not p in _porteurs and _porteurs.size() < seaux_prets():
		if p.is_inside_tree() and not _a_portee_du_feu(p):
			var ks: Array = actif()["feux"].map(func(f): return int(f["k"]))
			var portes := _inflammables().filter(func(l): return not int(l["k"]) in ks and _au_sec_jusqu_au_feu(cite._pos(l) + Vector2(0, 6)))
			if portes.is_empty():
				return false
			p.sortir_de(portes)              # il sort d'une maison voisine
		_porteurs.append(p)
	return p in _porteurs


func _a_portee_du_feu(p: Node2D) -> bool:
	return _au_sec_jusqu_au_feu(p.position)


## Assez près, et du même côté de l'eau que la maison en feu.
func _au_sec_jusqu_au_feu(p: Vector2) -> bool:
	var feu: Vector2 = cite._pos(a_secourir(p)) + Vector2(0, 6)
	var n := maxi(1, int(p.distance_to(feu) / 12.0))
	return n < 25 and range(n + 1).all(func(i): return cite.carte.eau_a(p.lerp(feu, float(i) / n)) == 0)


func rang_du_porteur(p: Node2D) -> int:
	return maxi(0, _porteurs.find(p))


## Où remplir les seaux pour cette maison : le puits ou la rive la plus proche, sinon les jarres d'une voisine.
func point_d_eau(l: Dictionary) -> Vector2:
	var ici: Vector2 = cite._pos(l)
	var r := float(decl("incendie")["portee_eau_u"])
	var mieux := Vector2.INF
	for o in partie.camp.batiments():
		if o.def["camp"].get("eau_potable", false) and o.position.distance_to(ici) < minf(r, mieux.distance_to(ici)):
			mieux = o.position + Vector2(0, 7)
	var rive: Dictionary = cite.carte.eau_proche(ici, r)
	if not rive.is_empty() and ici.distance_to(rive["pos"]) < mieux.distance_to(ici):
		mieux = rive["pos"]
		for i in 20:                       # les pieds au sec, au bord
			if cite.carte.eau_a(mieux) == 0:
				break
			mieux = mieux.move_toward(ici, 4.0)
	if mieux == Vector2.INF:
		var voisine := _voisin(actif(), l, r)
		mieux = ici + Vector2(60, 12) if voisine.is_empty() else cite._pos(voisine) + Vector2(0, 5)
	return mieux


## La maison la plus prise est jetée à bas : le feu n'y gagne plus rien, mais ce qu'elle contient est perdu.
func _abattre() -> void:
	var a := actif()
	var pire: Dictionary = a["feux"].reduce(func(x, y): return y if float(y["b"]) > float(x["b"]) else x)
	var l := _lot(int(pire["k"]))
	a["feux"].erase(pire)
	if l.is_empty():
		return
	var parti := _vider(l)
	a["perdus"] = int(a["perdus"]) + 1
	_perdre(l, "brulee")
	cite.prevenir(str(conf()["voir"]["abattue"]) % parti)


## Ce qu'une maison ou un atelier contient part avec : sa part des vivres et des matières. [vivres, matières].
func _vider(_l: Dictionary) -> Array:
	var part := 1.0 / maxf(1.0, _inflammables().size())
	var vivres := float(Etat.cite["vivres"]) * part
	Etat.cite["vivres"] = float(Etat.cite["vivres"]) - vivres
	var matieres := 0.0
	for id in Etat.cite["stock"]:
		var n := float(Etat.cite["stock"][id]) * part
		Etat.cite["stock"][id] = float(Etat.cite["stock"][id]) - n
		matieres += n
	return [roundi(vivres), roundi(matieres)]


## La maison en feu la plus proche, où les passants courent jeter de l'eau.
func a_secourir(p: Vector2) -> Dictionary:
	var mieux := {}
	for f in actif().get("feux", []):
		var l := _lot(int(f["k"]))
		if not l.is_empty() and (mieux.is_empty() or cite._pos(l).distance_to(p) < cite._pos(mieux).distance_to(p)):
			mieux = l
	return mieux


## Combien l'incendie s'entend d'ici, de 0 à 1 (scripts/sons.gd).
func rumeur_du_feu(p: Vector2, portee: float) -> float:
	var l := a_secourir(p)
	return 0.0 if l.is_empty() else clampf(1.0 - cite._pos(l).distance_to(p) / portee, 0.0, 1.0)


func _voisin(a: Dictionary, l: Dictionary, r: float) -> Dictionary:
	var pris: Array = a["feux"].map(func(f): return int(f["k"]))
	var mieux := {}
	for v in _inflammables():
		var d: float = cite._pos(v).distance_to(cite._pos(l))
		if d < r and not int(v["k"]) in pris:
			r = d
			mieux = v
	return mieux


## Le bâtiment est perdu : ses murs laissent une ruine que les bâtisseurs relèveront.
func _perdre(l: Dictionary, sorte: String) -> void:
	Sons.moment("maison_brisee", cite._pos(l))
	# 1 : torchis et huttes, 2 : briques, 3 : ateliers, 4 : colombages (outils/assets_perils.py)
	var forme := 3 if l["t"] == "ateliers" else int(decl("incendie")["ruines"].get(l["r"], 1))
	etat()["ruines"].append([int(l["k"]), "%s_%d" % [sorte, forme]])
	cite.perdre(l)


func en_ruine(k: int) -> bool:
	return etat()["ruines"].any(func(x): return int(x[0]) == k)


# ------------------------------------------------------------------ maladie
## Ce qui protège déjà la cité d'une maladie, d'après ses savoirs et ses bâtiments.
func protections() -> Array:
	return decl("maladie")["protege"].filter(func(x): return _maitrisee(x["technologie"]) if x.has("technologie") else _objet_au_camp(x["objet"]))


func aggravations() -> Array:
	var res := []
	if cite.population() > cite.places():
		res.append("entasse")
	if not Etat.eau_au_camp():
		res.append("sans_eau")
	return res


func _suivre_maladie(a: Dictionary, dj: float) -> void:
	var p := decl("maladie")
	var u := float(a["t"]) / (float(p["duree_jours"]) * _jour_s())
	var sommet := float(p["sommet"])
	var mort := float(p["mortalite_jour"])
	for x in protections():
		sommet *= float(x.get("sommet", 1.0))
		mort *= float(x.get("mortalite", 1.0))
	for x in aggravations():
		sommet *= float(p["aggrave"][x])
	if a["quarantaine"]:
		sommet *= float(p["quarantaine"]["sommet"])
	if a["soins"]:
		mort *= float(p["soins"]["mortalite"])
	var but := sommet * pow(sin(PI * clampf(u, 0.0, 1.0)), 2.0)
	a["m"] = lerpf(float(a["m"]), but, minf(1.0, dj / float(p["suivi_jours"])))
	_tuer(a, float(a["m"]) * mort * dj)
	if u >= 1.0:
		etat()["immunite"] = float(etat()["jour"]) + float(p["immunite_jours"])
		var n := int(a["morts"])
		_finir(str(p["fin_sauve"]) if n == 0 else str(p["fin_un"]) if n == 1 else str(p["fin"]) % n)


func _tuer(a: Dictionary, part: float) -> void:
	var c: Dictionary = Etat.cite
	var avant := float(c["population"])
	c["population"] = maxf(float(cite.conf()["population"]["minimum"]), avant * (1.0 - part))
	a["morts"] = float(a["morts"]) + avant - float(c["population"])


func malades() -> int:
	return roundi(cite.population() * float(actif().get("m", 0.0)))


# ------------------------------------------------------------------ hiver dur
## Bois brûlé en une journée pour chauffer la cité ; une maison de briques en demande moins.
func bois_par_jour() -> float:
	return cite.population() * float(decl("hiver")["bois_par_habitant_jour"]) * _isolation()


func _isolation() -> float:
	var maisons: Array = cite.lots().filter(func(l): return l["t"] == "maisons" and cite.bati(l))
	var fermees := maisons.filter(func(l): return l["r"] in decl("hiver")["fermees"]).size()
	return lerpf(1.0, float(decl("hiver")["brique"]), float(fermees) / maxf(1.0, maisons.size()))


func bois() -> int:
	return cite.stock("bois") + int(Etat.reserve.get("bois", 0))


func _suivre_hiver(a: Dictionary, dj: float) -> void:
	var p := decl("hiver")
	a["dette"] = float(a["dette"]) + bois_par_jour() * dj
	a["froid"] = false
	while float(a["dette"]) >= 1.0:
		if not cite._puiser("bois"):
			a["froid"] = true
			a["dette"] = 1.0               # on ne rattrape pas le feu qu'on n'a pas fait
			break
		a["dette"] = float(a["dette"]) - 1.0
	if a["froid"]:
		_tuer(a, float(p["mortalite_jour"]) * _isolation() * dj)
	if float(a["t"]) >= float(p["duree_jours"]) * _jour_s():
		var n := int(a["morts"])
		_finir(str(p["fin_morts"]) % n if n > 1 else str(p["fin"]))


# ------------------------------------------------------------------ ce que le joueur peut ordonner
## Les gestes possibles contre le danger en cours : [{"id", "nom", "aide", "cout", "fait", "arrete", "suite"}].
## fait : déjà ordonné ; arrete : on peut revenir dessus ; suite : où il en est.
func gestes() -> Array:
	var a := actif()
	var p := decl(str(a.get("id", "")))
	var v: Dictionary = conf()["voir"]
	match str(a.get("id", "")):
		"crue":
			var d: Dictionary = etat()["digue"]
			var couvre: bool = a["menaces"].all(func(k): return d.get("k", []).any(func(x): return int(x) == int(k)))
			var suite := ""
			if couvre and not d.is_empty():
				suite = str(v["digue_debout"]) if float(d["n"]) >= 1.0 else str(v["digue_monte"]) % int(float(d["n"]) * 100.0)
			return [_geste("digue", p["digue"], cout_digue() if suite == "" else {}, suite != "", false, suite)]
		"incendie":
			var g := _geste("chaine", p["chaine"], {} if a["chaine"] else {str(p["chaine"]["seau"]): accourus()}, a["chaine"], false)
			g["emprunte"] = true
			return [g] if a["feux"].is_empty() else [g, _geste("abattre", p["abattre"], {}, false, false)]
		"maladie":
			return [_geste("quarantaine", p["quarantaine"], {}, a["quarantaine"], true),
				_geste("soins", p["soins"], {} if a["soins"] else cout_soins(), a["soins"], false)]
		"hiver":
			return [_geste("rations", p["rations"], {}, a["rations"], true)]
		"attaque":
			if a["issue"] != "":
				return []
			var res := [_geste("milice", p["milice"], {}, a["milice"], false)]
			if not cite.diplomatie.allies().is_empty():
				res.append(_geste("allies", p["allies"], {}, a["allies"], false))
			if cite.diplomatie.phase(a) == "arrive":
				res.append(_geste("payer", p["payer"], {}, false, false))
			return res
	return []


static func _geste(id: String, d: Dictionary, cout: Dictionary, fait: bool, arrete: bool, suite := "") -> Dictionary:
	return {"id": id, "nom": d["nom"], "icone": d["icone"], "aide": d["aide"], "cout": cout, "fait": fait, "arrete": arrete, "suite": suite}


func cout_soins() -> Dictionary:
	var s: Dictionary = decl("maladie")["soins"]
	var res := {}
	for id in s["cout_par_habitant"]:
		res[id] = clampi(ceili(cite.population() * float(s["cout_par_habitant"][id])), 1, int(s["cout_max"][id]))
	return res


func a_de_quoi(id: String) -> int:
	return cite.stock(id) + int(Etat.reserve.get(id, 0))


## Ce qui manque pour ce geste : [ids], vide si on peut le payer.
func manque_pour(g: Dictionary) -> Array:
	# ce qu'on emprunte (les seaux) se partage : un seul suffit pour commencer
	return g["cout"].keys().filter(func(id): return a_de_quoi(id) < (1 if g.has("emprunte") else int(g["cout"][id])))


## Donne (ou arrête) cet ordre ; faux s'il n'est pas possible.
func ordonner(id: String) -> bool:
	for g in gestes():
		if g["id"] != id:
			continue
		if g["fait"] and not g["arrete"] or not manque_pour(g).is_empty():
			return false
		if Etat.invite:
			Etat.pour_hote.emit("ordonner", [id], false)
			return true
		for m in g["cout"] if not g.has("emprunte") else {}:
			for i in int(g["cout"][m]):
				cite._puiser(m)
		if id == "digue":
			_elever_la_digue()
		elif id == "abattre":
			_abattre()
		elif id == "payer":
			cite.diplomatie.payer(actif())
		else:
			actif()[id] = not g["fait"]
		_effets.clear()
		cite._memo.clear()
		change.emit()
		return true
	return false


## Toucher une maison en feu, d'en haut ou à pied : tout le monde aux seaux. Vrai si le toucher est pris.
func toucher(p: Vector2) -> bool:
	if cite.diplomatie.guerre.espions.toucher(p):          # l'inconnu au capuchon : arrêté
		Sons.interface("ouvrir")
		return true
	if not en_cours("incendie"):
		return false
	for f in actif()["feux"]:
		var l := _lot(int(f["k"]))
		if not l.is_empty() and cite.zone_de(l).grow_side(SIDE_TOP, 14.0).has_point(p):
			if ordonner("chaine"):
				Sons.interface("ouvrir")
			partie.hud.phrase_au_point(str(conf()["voir"]["chaine" if actif()["chaine"] else "sans_seau"]), p)
			return true
	return false


# ------------------------------------------------------------------ ce que la fenêtre et la barre en disent
## Nom du danger ; une maladie porte celui de son temps.
func nom() -> String:
	var p := decl(str(actif().get("id", "")))
	var res := str(p.get("nom", ""))
	for age in p.get("noms", {}):
		if Technologies.age_atteint(age):
			res = str(p["noms"][age])
	return res


## Où il en est, en quelques mots.
func compte() -> String:
	var a := actif()
	var v: Dictionary = conf()["voir"]
	match str(a.get("id", "")):
		"crue":
			var p := decl("crue")
			var avant := float(p["annonce_s"]) - float(a["t"])
			if avant > 0.0:
				return str(v["crue_monte"]) % ceili(avant)
			if float(a["t"]) > float(p["annonce_s"]) + float(p["montee_s"]) + float(p["plein_s"]):
				return str(v["crue_decrue"])
			return str(v["crue_plein"]) % a["noyes"].size() if not a["noyes"].is_empty() else str(v["crue_tenue"]) if not etat()["digue"].is_empty() else str(v["crue_compte"]) % a["menaces"].size()
		"incendie":
			return str(v["incendie_compte"]) % [a["feux"].size(), int(a["perdus"])]
		"maladie":
			return str(v["maladie_compte"]) % [malades(), int(a["morts"])]
		"hiver":
			if a["froid"]:
				return str(v["hiver_sans_bois"])
			var reste := floorf(bois() / maxf(0.1, bois_par_jour()) * 10.0) / 10.0
			return str(v["hiver_bois"]) % (Langue.t("%s jours" if reste >= 2.0 else "%s jour") % JaugePoids.nombre(reste))
		"attaque":
			var ph: String = cite.diplomatie.phase(a)
			return str(v["attaque_arrive"]) % ceili(float(decl("attaque")["annonce_s"]) - float(a["t"])) if ph == "arrive" else str(v.get("attaque_%s_%s" % [ph, a.get("par", "")], v["attaque_" + ph]))
	return ""


## Où regarder.
func lieu() -> Vector2:
	var a := actif()
	if a.has("dx"):
		return cite.diplomatie.troupe.champ(a)
	var ks: Array = a.get("feux", []).map(func(f): return f["k"]) if a.has("feux") else a.get("menaces", [])
	var somme := Vector2.ZERO
	var n := 0
	for k in ks:
		var l := _lot(int(k))
		if not l.is_empty():
			somme += cite._pos(l)
			n += 1
	if n == 0:
		return cite.milieu()
	# un vrai bâtiment touché, pas le vide entre deux quartiers
	var milieu := somme / n
	var mieux := Vector2.INF
	for k in ks:
		var l := _lot(int(k))
		if not l.is_empty() and cite._pos(l).distance_to(milieu) < mieux.distance_to(milieu):
			mieux = cite._pos(l)
	return mieux
