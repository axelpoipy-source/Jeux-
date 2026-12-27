extends Node
## Les voisins de la cité (demande d'Axel du 24/12) : cadeaux, commerce, alliances, tributs, et la guerre.
## Chaque établissement du monde vivant (scripts/monde_vivant.gd) que l'on connaît a un nom, un blason, un
## caractère et une humeur envers la cité. Les casernes forment des soldats, qui la défendent (danger
## « attaque » de scripts/perils.gd) et partent en campagne. Contenu et nombres : data/diplomatie.json.
## État : Etat.cite["diplomatie"], sauvegardé avec la partie et envoyé aux invités. Dessin : scripts/troupe.gd.

signal change                         # un voisin connu, une demande, un départ, un retour

const Caravanes := preload("res://scripts/caravanes.gd")
const Troupe := preload("res://scripts/troupe.gd")

var cite: Node2D = null
var partie: Node = null
var troupe: Node2D = null
var armee: Armee = null               # ce que portent les soldats (scripts/armee.gd)
var guerre: Campagne = null            # éclaireurs, marches, sièges, conditions de paix (scripts/campagne.gd)
var chef: ChefDeGuerre = null          # il porte l'étendard (scripts/chef_de_guerre.gd)
var terres: Territoires = null        # les terres entre les cités (scripts/territoires.gd)
var gloire: Gloire = null              # ce que rapporte une victoire (scripts/gloire.gd)
var caravanes: Node = null            # les chemins, les ponts, le commerce par la route (scripts/caravanes.gd)
var _a_scruter: Array = []            # territoires où chercher les voisins, du plus proche au plus loin
var _possibles: Array = []            # ceux où il y en a un
var _tour := 0


func configurer(c: Node2D, p: Node) -> void:
	cite = c
	partie = p
	armee = Armee.new(self)
	guerre = Campagne.new(self)
	chef = ChefDeGuerre.new(self)
	gloire = Gloire.new(self)
	terres = Territoires.new(self)
	troupe = Troupe.new()
	cite.add_child(troupe)
	troupe.configurer(self)
	caravanes = Caravanes.new()
	cite.add_child(caravanes)
	caravanes.configurer(self)


static func conf() -> Dictionary:
	return Donnees.diplomatie


func etat() -> Dictionary:
	if Etat.cite.is_empty():
		return {}
	if not Etat.cite.has("diplomatie"):
		Etat.cite["diplomatie"] = {"jour": 0.0, "numero": 0, "soldats": 0.0, "messager": 0.0, "initiative": float(conf()["initiatives"]["ecart_jours"][1]),
			"voisins": {}, "envois": [], "demande": {}}
	return Etat.cite["diplomatie"]




func jour() -> float:
	return float(etat()["jour"])


func _hasard(sel: Array) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, "diplomatie"] + sel)
	return rng


func _numero() -> int:
	etat()["numero"] = int(etat()["numero"]) + 1
	return int(etat()["numero"])


static func _entre(deux: Array, u: float) -> float:
	return lerpf(float(deux[0]), float(deux[1]), u)


static func _jour_s() -> float:
	return float(Donnees.population["tribu"]["duree_jour_s"])


func _maitrisee(id: String) -> bool:
	return Technologies.etat(id) == Technologies.MAITRISEE


func _dire(cle: String, valeurs) -> void:
	cite.prevenir(Donnees.phrase(str(conf()["messages"][cle]), valeurs))


# ------------------------------------------------------------------ le temps
func compter(dj: float) -> void:
	var e := etat()
	e["jour"] = jour() + dj
	_former(dj)
	armee.compter(dj)
	chef.compter()
	_chercher_des_voisins()
	terres.compter(dj)
	var cles: Array = voisins().keys()
	if cles.is_empty():
		return
	_tour += 1
	_rafraichir(cles[_tour % cles.size()])
	for cle in cles:
		_vivre(cle, dj)
	_avancer_les_envois(dj * _jour_s())
	guerre.espions.compter(dj)
	if campagne().is_empty() or campagne().has("fait"):
		guerre.theatre.endormir()
	_suivre_la_demande()
	if not Etat.creatif:
		caravanes.compter()
	if jour() >= float(e["initiative"]) and e["demande"].is_empty():
		_initiative()


# ------------------------------------------------------------------ connaître ses voisins
func voisins() -> Dictionary:
	return etat().get("voisins", {})


func voisin(cle: String) -> Dictionary:
	return voisins().get(cle, {})


## Là où mène un chemin : un voisin, ou une terre à tenir. Les deux ont « x », « y » et « route ».
func but(cle: String) -> Dictionary:
	return terres.terre(cle) if Territoires.est(cle) else voisin(cle)


func buts() -> Array:
	return voisins().keys() + (terres.terres().keys() if terres.ouvertes() else [])


## Les établissements qu'on a vus, ceux qu'une route relie, puis, de temps en temps, le plus proche dont un
## messager arrive. Deux territoires par seconde au plus : la recherche ne coûte rien à la fluidité.
func _chercher_des_voisins() -> void:
	var vivant: Node = cite.carte.vivant
	if vivant == null or not vivant.eveille or cite.carte.heros == null:
		return
	if _a_scruter.is_empty() and _possibles.is_empty():
		_a_scruter = vivant._territoires_autour(cite.centre(), float(conf()["connaitre"]["portee_u"]))
	for i in mini(2, _a_scruter.size()):
		var tt: Vector2i = _a_scruter.pop_front()
		if not vivant.site(tt).is_empty():
			_possibles.append(tt)
	for cle in vivant._vus:
		_connaitre(str(cle))
	for r in vivant.routes_connues:
		if r.has("a") and r.has("b") and vivant.avancement_route(r, Etat.temps_jeu) >= 1.0:
			for bout in [[r["a"], r["b"]], [r["b"], r["a"]]]:
				if bout[0]["cle"] == "camp":
					_connaitre(str(bout[1]["cle"]))
	if not _a_scruter.is_empty() or jour() < float(etat()["messager"]) or voisins().size() >= int(conf()["connaitre"]["max"]):
		return
	for tt in _possibles:
		if _connaitre("%d:%d" % [tt.x, tt.y]):
			_dire("connu", voisin("%d:%d" % [tt.x, tt.y])["nom"])
			break
	etat()["messager"] = jour() + _entre(conf()["connaitre"]["messager_jours"], _hasard(["messager", voisins().size()]).randf())


func _site(cle: String) -> Dictionary:
	var xy := cle.split(":")
	if xy.size() != 2 or cite.carte.vivant == null:
		return {}
	return cite.carte.vivant.site(Vector2i(int(xy[0]), int(xy[1])))


## Fait entrer un établissement dans nos relations ; faux s'il y est déjà ou n'existe pas encore.
func _connaitre(cle: String) -> bool:
	if voisins().has(cle):
		return false
	var s := _site(cle)
	if s.is_empty() or not cite.carte.vivant.etat_site(s, Etat.temps_jeu)["actif"]:
		return false
	var rng := _hasard(["voisin", cle])
	var t: Dictionary = conf()["temperaments"][rng.randi_range(0, conf()["temperaments"].size() - 1)]
	var n := int(conf()["blasons"])
	var pris: Array = voisins().values().map(func(x): return int(x["blason"]))
	var b := 1 + rng.randi() % n
	for i in n:
		if not b in pris:
			break
		b = 1 + b % n
	voisins()[cle] = {"nom": _nom(rng), "blason": b, "temperament": t["id"], "x": s["centre"].x, "y": s["centre"].y,
		"relation": float(t["relation"]) + rng.randf_range(-1.0, 1.0) * float(conf()["relation"]["hasard"]),
		"commerce": false, "alliance": false, "vassal": false, "guerre": false, "perdus": 0.0, "treve": jour() + 1.0, "cadeau": -9.0}
	_rafraichir(cle)
	Etat.essayer("signal:voisins_connus")
	change.emit()
	return true


## On est chez eux, devant leur feu : la fenêtre s'ouvre sur ce voisin.
func rencontrer(cle: String) -> void:
	if not Etat.invite:
		_connaitre(cle)
	if not voisin(cle).is_empty():
		partie.hud._ouvrir("voisins", {"v": cle})


func _nom(rng: RandomNumberGenerator) -> String:
	var d: Array = conf()["noms"]["debuts"]
	var f: Array = conf()["noms"]["fins"]
	var pris: Array = voisins().values().map(func(x): return x["nom"])
	var nom := ""
	for i in 20:
		nom = str(d[rng.randi_range(0, d.size() - 1)]) + str(f[rng.randi_range(0, f.size() - 1)])
		if not nom in pris:
			break
	return nom


static func temperament(v: Dictionary) -> Dictionary:
	for t in conf()["temperaments"]:
		if t["id"] == v.get("temperament", ""):
			return t
	return conf()["temperaments"][0]


## Ce que l'établissement est devenu : il grandit avec les savoirs du joueur (monde_vivant.etat_site).
func _rafraichir(cle: String) -> void:
	var s := _site(cle)
	var v := voisin(cle)
	if s.is_empty() or v.is_empty():
		return
	var e: Dictionary = cite.carte.vivant.etat_site(s, Etat.temps_jeu)
	if not e["actif"]:
		return
	var c: Dictionary = conf()["taille"]
	var hab := pow(e["batiments"].size() + 1.0, float(c["puissance"])) * (float(c["importance"][0]) + float(c["importance"][1]) * float(s["importance"]))
	hab = minf(hab, maxf(float(c["plafond_min"]), cite.population()) * (float(c["plafond"][0]) + float(c["plafond"][1]) * float(s["importance"])))
	var g := hab * float(c["guerriers"]) * float(temperament(v)["guerriers"])
	if e["paliers"].has("caserne"):
		g *= float(c["caserne"])
	g = _lever_moins(g)
	if v["vassal"]:
		g *= float(conf()["armee"]["vassal"])
	var arme := 1.0
	for p in conf()["armee"]["voisins"]:
		if e["paliers"].has(p):
			arme *= float(conf()["armee"]["voisins"][p])
	var sp: Dictionary = conf()["specialites"].get(s["biome"], conf()["specialites"]["autre"])
	var b: Dictionary = conf()["campagne"]["butin"]
	var metaux: Array = b["metal"].filter(func(m): return e["paliers"].has(str(m["palier"])))
	v["metal"] = str(metaux[0]["id"]) if not metaux.is_empty() else ""
	v["troupeau"] = str(b["betes"].get(s["biome"], b["betes"]["autre"])) if e["paliers"].has(str(b["palier_betes"])) else ""
	v.merge({"habitants": roundi(hab), "guerriers_max": maxi(int(c["guerriers_min"]), roundi(g)), "stade": e["stade"]["id"], "arme": arme,
		"mur": e["paliers"].has(str(conf()["armee"]["palier_palissade"])), "pays": s["biome"], "specialite": sp["id"], "specialite_n": int(sp["n"])}, true)


## Passé « seuil », une ville ne met plus tout le monde sous les armes : face à une cité de dix mille habitants,
## ses voisins alignaient plus de mille guerriers, contre trente soldats par caserne.
func _lever_moins(g: float) -> float:
	var f: Dictionary = conf()["taille"]["frein"]
	var seuil := float(f["seuil"])
	return g if g <= seuil else seuil * pow(g / seuil, float(f["puissance"]))


func guerriers(v: Dictionary) -> int:
	return maxi(1, int(v["guerriers_max"]) - int(v["perdus"]))


func humeur(v: Dictionary) -> Dictionary:
	var res: Dictionary = conf()["humeurs"][0]
	for h in conf()["humeurs"]:
		if float(v["relation"]) >= float(h["min"]):
			res = h
	return res


func _rapprocher(v: Dictionary, n: float) -> void:
	if n > 0.0:
		n *= float(temperament(v)["cadeau"])
	v["relation"] = clampf(float(v["relation"]) + n, -100.0, 100.0)


## Une journée (dj) de voisinage : l'humeur revient à son naturel, les accords rapportent, les morts se remplacent.
func _vivre(cle: String, dj: float) -> void:
	var v := voisin(cle)
	var r: Dictionary = conf()["relation"]
	v["relation"] = lerpf(float(v["relation"]), float(temperament(v)["relation"]), minf(1.0, float(r["retour_jour"]) * dj))
	v["perdus"] = maxf(0.0, float(v["perdus"]) - float(v["guerriers_max"]) * dj / float(conf()["taille"]["remplace_jours"]))
	if v["commerce"]:
		_rapprocher(v, float(r["commerce_jour"]) * dj)
		_recevoir(v, float(v["specialite_n"]) * dj)
	if v["alliance"]:
		_rapprocher(v, float(r["alliance_jour"]) * dj)
		if float(v["relation"]) < float(r["alliance_rompue"]):
			v["alliance"] = false
			_dire("rompue", v["nom"])
			change.emit()
	if v["vassal"]:
		_engranger(float(v["habitants"]) * float(conf()["campagne"]["tribut_par_habitant_jour"]) * dj)
		if float(v["relation"]) < float(conf()["attaque"]["relation_max"]) and guerriers(v) * float(v["arme"]) > force_au_camp() \
				and _hasard(["revolte", cle, int(jour() * 4.0)]).randf() < dj:
			v["vassal"] = false
			v["guerre"] = true
			_dire("revolte", v["nom"])
			change.emit()


## Leur spécialité, au fil des jours : aux matières de la cité, sinon à la réserve de la tribu.
func _recevoir(v: Dictionary, n: float) -> void:
	var id := str(v["specialite"])
	var s: Dictionary = Etat.cite["stock"]
	if s.has(id):
		s[id] = maxf(float(s[id]), minf(float(cite.stock_max()), float(s[id]) + n))
		return
	v["du"] = float(v.get("du", 0.0)) + n
	if float(v["du"]) >= 1.0:
		_a_la_reserve({id: int(v["du"])})
		v["du"] = fposmod(float(v["du"]), 1.0)


func _a_la_reserve(gain: Dictionary) -> void:
	var avant := Etat.portee_stock
	Etat.portee_stock = "tribu"           # à la réserve, pas dans un sac
	Etat.ajouter(gain)
	Etat.portee_stock = avant


## Des rations dans les greniers de la cité (ou hors d'eux) ; renvoie ce qui a bougé.
func _engranger(n: float) -> int:
	var avant := float(Etat.cite["vivres"])
	Etat.cite["vivres"] = clampf(avant + n, 0.0, maxf(avant, cite.vivres_max()))
	return absi(roundi(float(Etat.cite["vivres"]) - avant))


# ------------------------------------------------------------------ les soldats
func soldats() -> int:
	return int(etat().get("soldats", 0.0))


func places_de_soldats() -> int:
	return cite.postes("soldat")


## La campagne en cours, ou {}.
func campagne() -> Dictionary:
	for x in etat().get("envois", []):
		if x.has("n"):
			return x
	return {}


func au_camp() -> int:
	return maxi(0, soldats() - _dehors())


## Ceux qui sont en campagne ou qui escortent une caravane.
func _dehors() -> int:
	var n := 0
	for x in etat().get("envois", []):
		if not x.get("vient", false):
			n += int(x.get("n", x.get("escorte", 0)))
	return n


## Ce que les savoirs de la cité ajoutent aux armes de fortune du peuple levé.
func arme() -> float:
	var f := 1.0
	for t in conf()["armee"]["arme"]:
		if _maitrisee(t):
			f *= float(conf()["armee"]["arme"][t])
	return f


func outil() -> String:
	for o in conf()["armee"]["outils"]:
		if not o.has("technologie") or _maitrisee(o["technologie"]):
			return str(o["id"])
	return "lance"


## Soldats que les casernes forment en une journée.
func formes_par_jour() -> int:
	return roundi(places_de_soldats() * float(conf()["armee"]["formation_jour"]))


## En manque-t-il encore à ceux que la cité a désignés ?
func en_formation() -> bool:
	return soldats() < mini(int(cite.metiers().get("soldat", 0)), places_de_soldats())


func force_au_camp() -> float:
	return armee.force(armee.unites())


## Les casernes forment peu à peu ceux que la cité a désignés ; si l'on en veut moins, ils retournent travailler.
func _former(dj: float) -> void:
	var e := etat()
	var but := mini(int(cite.metiers().get("soldat", 0)), places_de_soldats())
	var dehors := _dehors()
	if soldats() < but:
		var avant := soldats()
		e["soldats"] = minf(but, float(e["soldats"]) + places_de_soldats() * float(conf()["armee"]["formation_jour"]) * dj)
		armee.accueillir(avant, soldats())
	elif soldats() > but:
		e["soldats"] = float(maxi(but, dehors))


## Des soldats de cette troupe sont tombés ; maîtres du terrain, les autres ramassent leurs armes et relèvent
## davantage de blessés. Rend combien guériront.
func _tomber(n: int, troupe_: Array, ramasse: bool) -> int:
	n = clampi(n, 0, soldats())
	armee.tomber(troupe_, n, ramasse)
	var blesses := armee.soigner(n, ramasse)
	etat()["soldats"] = float(etat()["soldats"]) - n
	Etat.cite["population"] = maxf(float(cite.conf()["population"]["minimum"]), float(Etat.cite["population"]) - (n - blesses))
	cite._memo.clear()
	return blesses


# ------------------------------------------------------------------ ce qu'on peut faire
static func action(id: String) -> Dictionary:
	for a in conf()["actions"]:
		if a["id"] == id:
			return a
	return {}


## Combien partent, au moins et au plus.
static func soldats_min(id: String) -> int:
	return int(action(id).get("soldats_min", conf()["campagne"]["soldats_min"]))


static func soldats_max(id: String) -> int:
	return int(action(id).get("soldats_max", 1 << 20))


## Les gestes qui ont un sens avec ce voisin : la paix seulement en guerre, le reste hors d'elle.
func actions(v: Dictionary) -> Array:
	return conf()["actions"].filter(func(a):
		if a.get("guerre", false):
			return v["guerre"]
		if a["id"] == "espion":
			return _maitrisee("armee") and not v["alliance"]
		if a["id"] == "eclaireurs":
			return _maitrisee("armee") and not guerre.connu(v)
		if a["id"] == "terre" and terres.de(str(voisins().find_key(v))).is_empty():
			return false
		if a["id"] in ["cadeau", "commerce", "alliance", "tribut", "caravane"] and v["guerre"]:
			return false
		if a.get("soldats", false):
			return _maitrisee("armee") and not v["alliance"] and not v["vassal"]
		return not v[a["id"]] if a["id"] in ["commerce", "alliance"] else true)


## Pourquoi ce geste n'est pas possible, ou "".
func refus(cle: String, id: String) -> String:
	var v := voisin(cle)
	var a := action(id)
	var t: Dictionary = conf()["refus"]
	if v.is_empty() or a.is_empty() or id == "terre" and terres.de(cle).is_empty():
		return str(t["deja"])
	if a.has("technologie") and not _maitrisee(a["technologie"]):
		return str(t["savoir"]) % str(Donnees.technologies_par_id[a["technologie"]]["nom"])
	if a.get("soldats", false):
		if cite.perils.en_cours("attaque"):
			return str(t["attaque"])
		if a.get("campagne", false) and not campagne().is_empty():
			return str(t["campagne"])
		if au_camp() < soldats_min(id):
			return str(t["soldats"]) % soldats_min(id)
	if id == "espion" and v.has("espion"):
		return str(t["deja"])
	if id == "caravane":
		var non: String = caravanes.refus_marche(cle)
		if non != "":
			return non
	elif not a.get("campagne", false) and etat()["envois"].any(func(x): return x["v"] == cle and not x.has("n") and x["id"] != "caravane"):
		return str(t["route"])
	if a.has("relation_min") and float(v["relation"]) < float(a["relation_min"]):
		return str(t["relation"])
	if a.has("attente_jours") and jour() - float(v["cadeau"]) < float(a["attente_jours"]):
		return str(t["attente"])
	var manque: Array = [] if Etat.creatif else a.get("cout", {}).keys().filter(func(m): return cite.perils.a_de_quoi(m) < int(a["cout"][m]))
	if not manque.is_empty():
		return str(t["manque"]) % ", ".join(manque.map(func(m): return Donnees.nom_ressource(m)))
	return ""


func duree_vers(v: Dictionary) -> float:
	var c: Dictionary = conf()["voyage"]
	return clampf(Vector2(float(v["x"]), float(v["y"])).distance_to(cite.centre()) / float(c["vitesse_u_s"]), float(c["min_s"]), float(c["max_s"]))


## Envoie un messager, n soldats pour une campagne, ou une caravane. o : le moyen (« par » : route ou mer) et,
## pour une caravane, ce qu'elle emporte (scripts/caravanes.gd, charger). Un invité le demande à l'hôte.
func agir(cle: String, id: String, n := 0, o := {}) -> bool:
	if id in ["oui", "non"]:
		return _repondre(id == "oui")
	if id == "guet" or id.begins_with("espion:"):       # un ordre à notre espion, au guet, ou sur un prisonnier
		if Etat.invite:
			Etat.pour_hote.emit("diplomatie", [cle, id, n], false)
			return true
		return guerre.espions.ordonner(cle, id.trim_prefix("espion:"), n)
	if Territoires.est(cle):                            # une terre : y envoyer du monde, ou rappeler la garde
		if Etat.invite:
			Etat.pour_hote.emit("diplomatie", [cle, id, n], false)
			return true
		return terres.ordonner(cle, id, n)
	if id.begins_with("butin:"):                        # ce que l'armée victorieuse doit ramener
		return gloire.choisir(cle, id.trim_prefix("butin:"))
	if refus(cle, id) != "" or id == "paix" and guerre.refus_de_paix(voisin(cle), str(o.get("terme", ""))) != "":
		return false
	var a := action(id)
	var par := str(o.get("par", "route"))
	var vers := cle                                     # où l'on marche : chez eux, ou sur une terre qu'ils tiennent
	if id == "terre":
		vers = str(o.get("terre", ""))
		if not vers in terres.de(cle):
			vers = str(terres.de(cle)[0])
	if a.get("campagne", false) and (n < soldats_min(id) or n > mini(au_camp(), soldats_max(id)) \
			or not par in caravanes.moyens(vers) or caravanes.porteurs[par].refus(vers) != "" or n > caravanes.porteurs[par].troupe_max()):
		return false
	if Etat.invite:
		if o.is_empty():
			Etat.pour_hote.emit("diplomatie", [cle, id, n], false)
		else:
			Etat.pour_hote.emit("envoyer", [cle, id, n, o], false)
		return true
	var v := voisin(cle)
	var x := {"id": id, "k": _numero(), "v": cle, "t": 0.0, "d": duree_vers(v)}
	if id == "caravane":
		if not caravanes.charger(x, o):
			return false
		x["unites"] = armee.partir(int(x["escorte"]))
	if not Etat.creatif:
		for m in a.get("cout", {}):
			for i in int(a["cout"][m]):
				cite._puiser(m)
	if id == "cadeau":
		v["cadeau"] = jour()
	if id == "paix":
		x["terme"] = Campagne.terme(str(o.get("terme", "")))["id"]
		if x["terme"] == "offrir" and not Etat.creatif:
			x["offre"] = _engranger(-float(Campagne.rations_de(v, Campagne.terme("offrir"))))
	if a.get("campagne", false):
		x["n"] = n
		x["unites"] = armee.partir(n)
		x.merge(caravanes.voyage(vers, par, {"soldats": n}), true)
		if vers != cle:
			x["terre"] = vers
		guerre.partir(x, o)
		chef.partir(x)
		if not v["guerre"]:                    # attaquer un voisin en paix inquiète tous les autres
			for autre in voisins().values():
				if autre != v:
					_rapprocher(autre, float(conf()["campagne"]["reputation"]))
		v["guerre"] = true
		v["commerce"] = false
		_rapprocher(v, float(conf()["campagne"]["relation"]))
		_dire("depart", v["nom"])
		Etat.essayer("signal:campagne")
	etat()["envois"].append(x)
	change.emit()
	return true


func _avancer_les_envois(dt: float) -> void:
	for x in etat()["envois"].duplicate():
		if x["id"] == "garde":                         # elle reste là-bas (scripts/territoires.gd)
			continue
		if x.has("par") and not caravanes.suivre(x, dt):
			continue
		x["t"] = float(x["t"]) + dt
		if x.has("n"):
			guerre.manger(x, dt / _jour_s())
		if x.has("n") and float(x["t"]) >= float(x["d"]) and not x.has("fait"):
			x["t"] = float(x["d"])                 # devant l'ennemi : on se range, on se bat, puis on rentre
			if not guerre.devant(x, dt) or not _se_battre_au_loin(x, dt):
				continue
		if float(x["t"]) >= float(x["d"]) and not x.has("fait"):
			x["fait"] = true
			if x["id"] == "caravane":
				if x.get("vient", false):
					caravanes.proposer(x)
				else:
					caravanes.vendre(x)
			elif x.has("n"):
				_bataille(x)
			elif x.has("terre"):
				terres.arriver(x)
			else:
				_porter(x)
			change.emit()
		if x["id"] != "garde" and float(x["t"]) >= float(x["d"]) * 2.0 or x.has("fait") and int(x.get("n", 1)) <= 0:
			etat()["envois"].erase(x)
			armee.rentrer(x)
			if x.has("n"):
				guerre.rentrer(x)
			if x["id"] == "caravane":
				if not x.get("vient", false):
					caravanes.rentrer(x)
			elif x.has("n") and int(x["n"]) > 0:
				if not _rapporter(x):
					cite.prevenir(str(conf()["messages"]["rentres_vides"]))
			elif not x.has("n") and not x["id"] in ["espion", "borner", "releve"]:
				Etat.signaler("envoye_revenu")
			change.emit()


## Le messager est arrivé : ce que répond le voisin.
func _porter(x: Dictionary) -> void:
	var v := voisin(x["v"])
	var a := action(x["id"])
	if v.is_empty() or a.is_empty():
		return
	var nom := str(v["nom"])
	match str(x["id"]):
		"cadeau":
			_rapprocher(v, float(a["relation"]))
			_dire("cadeau", nom)
		"commerce", "alliance":
			_conclure(v, str(x["id"]), float(a["gain"]))
		"tribut":
			var fort := force_au_camp() >= guerriers(v) * float(v["arme"]) * float(a["rapport_min"])
			_rapprocher(v, float(a["relation"]))
			if fort and v["temperament"] != "fier":
				_dire("tribut_oui", [nom, _engranger(float(v["habitants"]) * 0.5)])
			else:
				_dire("tribut_non", nom)
		"eclaireurs":
			guerre.observer(x, v)
		"espion":
			guerre.espions.installer(x["v"])
			x["t"] = float(x["d"]) * 2.0          # il reste là-bas : personne ne rentre
		"paix":
			guerre.negocier(x, v)


func _conclure(v: Dictionary, id: String, gain: float) -> void:
	v[id] = true
	_rapprocher(v, gain)
	_dire(id, v["nom"])
	if id == "alliance":
		Etat.signaler("alliance_juree")


func _faire_la_paix(v: Dictionary) -> void:
	v["guerre"] = false
	v["relation"] = maxf(float(v["relation"]), -12.0)
	v["treve"] = jour() + float(conf()["attaque"]["treve_jours"])
	guerre._rappeler(voisins().find_key(v))


# ------------------------------------------------------------------ campagnes
## Chance de l'emporter avec n soldats, de 0 à 1 ; renfort : ce que valent les navires qui les portent.
func chance(v: Dictionary, id: String, n: int, renfort := 0.0, x := {}) -> float:
	var r := pow(rapport(v, id, n, renfort, x), float(Bataille.conf()["campagne"]["nettete"]))
	return clampf(r / (1.0 + r), 0.03, 0.97)


func rapport(v: Dictionary, id: String, n: int, renfort := 0.0, x := {}) -> float:
	var eux := guerriers(v) * float(v["arme"]) * (lerpf(1.0, float(conf()["armee"]["palissade"]), guerre.tient_encore()) if v["mur"] and id != "terre" else 1.0)
	var nous: float = armee.force(x["unites"]) if x.has("unites") else armee.force_des(n)
	return (nous * chef.renfort(x) + renfort) / maxf(1.0, eux * float(action(id)["difficulte"]))


## L'armée est devant chez eux : le temps de se ranger, puis la bataille. Vrai quand elle est finie.
func _se_battre_au_loin(x: Dictionary, dt: float) -> bool:
	if not x.has("bat"):
		x["bat"] = _ranger_au_loin(x)
		x["bat_t"] = 0.0
		if int(x["n"]) > 0:
			cite.prevenir(str(Bataille.conf()["textes"]["arrives"]) % voisin(x["v"]).get("nom", ""))
	x["bat_t"] = float(x["bat_t"]) + dt
	Bataille.jouer(x["bat"], float(x["bat_t"]) - float(Bataille.conf()["campagne"]["prepare_s"]))
	return x["bat"]["issue"] != ""


func _ranger_au_loin(x: Dictionary) -> Dictionary:
	var v := voisin(x["v"])
	var t: Dictionary = Bataille.conf()["terrains"]
	var b := Bataille.nouvelle(int(x["k"]), str(t["pays"].get(v.get("pays", ""), "plaine")), [false, false], 1 if v.get("mur", false) and not x.has("terre") else -1, il_pleut())
	b["monte"] = 0
	b["camps"][0]["canons"] = caravanes.porteurs[x.get("par", "route")].force(x)
	b["camps"][0]["metier"] = armee.metier()
	var gens := Armee.gens(x.get("unites", []))
	if int(x.get("allies", 0)) > 0:
		gens["allie"] = {"n": int(x["allies"]), "f": float(x["allies"]), "b": int(x["allies"]) * 0.8}
	Bataille.ranger(b["camps"][0], gens, armee.ardeur() + Armee.cran(x.get("unites", [])) + float(Campagne.marche(str(x.get("allure", "jour")))["moral"]))
	guerre.preparer(b, x, v)
	_ranger_eux(b, v, guerre.hommes(x, roundi(guerriers(v) * float(action(x["id"])["difficulte"]))), ["campagne", int(x["k"])])
	guerre.decourager(b, x)
	return b


func _ranger_eux(b: Dictionary, v: Dictionary, n: int, graine: Array) -> void:
	Bataille.ranger_l_ennemi(b, maxi(1, n), float(v.get("arme", 1.0)), str(v.get("temperament", "")), float(v.get("arme", 1.0)) > 1.0, _hasard(["plan"] + graine), ["char", "cavalier"].filter(func(x): return monte(v, x)))


static func il_pleut() -> bool:
	return str(Etat.meteo().get("id", "")) in ["pluie", "orage"]


func _bataille(x: Dictionary) -> void:
	var v := voisin(x["v"])
	var c: Dictionary = conf()["campagne"]
	if not x.has("bat"):
		x["bat"] = _ranger_au_loin(x)
	Bataille.jouer(x["bat"])
	var tombes := mini(int(x["n"]), Bataille.tombes(x["bat"]["camps"][0]))
	solder(x, "gagne" if x["bat"]["issue"] == "gagne" else "leve" if x["bat"].get("retraite", false) else "perdu", tombes)


## La campagne est jouée. issue : "gagne", "perdu", "leve" (on s'est retiré) ou "rendu" (la place s'est rendue).
## eux : combien d'entre eux sont tombés, si on les a comptés. Rend ce qu'on en dit au joueur.
func solder(x: Dictionary, issue: String, tombes: int, eux := -1.0) -> String:
	var v := voisin(x["v"])
	var c: Dictionary = conf()["campagne"]
	var gagne := issue in ["gagne", "rendu"]
	var blesses := _tomber(tombes, x.get("unites", []), gagne)
	if issue != "leve" or tombes > 0:
		armee.apres_bataille(gagne, issue == "leve", x.get("unites", []))
		v["batailles"] = int(v.get("batailles", 0)) + 1
	else:
		armee._moral(float(Campagne.conf()["siege"]["lever"]))
	x["n"] = int(x["n"]) - tombes
	var perdus: float = guerriers(v) * float(c["eux_gagne" if gagne else "eux_perdu"]) if issue != "rendu" else 0.0
	v["perdus"] = minf(float(v["guerriers_max"]) - 1.0, float(v["perdus"]) + (perdus if eux < 0.0 else maxf(eux, perdus) if gagne else eux))
	v["treve"] = jour() + float(c["treve_jours"])
	if x.get("par", "") == "mer":
		cite.marine.apres_la_bataille(x, gagne)
	if x.get("chef", false) and (tombes > 0 or gagne):
		chef.apres(gagne, x.get("scene", {}).get("bat", {}).get("chef_tombe", [false])[0])
	if gagne:
		x["battus"] = maxf(eux, perdus)
		vainqueurs(x)
	var m: Dictionary = Campagne.conf()["messages"]
	var texte := str(m["leve"]) if issue == "leve" and tombes == 0 else str(m["rendu"]) % v["nom"] if issue == "rendu" \
		else Donnees.phrase(str(conf()["messages"]["gagne_" + str(x["id"]) if gagne else "perdu"]), [v["nom"], tombes - blesses, blesses])
	cite.prevenir(texte)
	return texte


## La ville est prise, ou s'est rendue : ce qu'on en tire.
func vainqueurs(x: Dictionary) -> void:
	var v := voisin(x["v"])
	if x.has("terre"):                             # une borne à la place de l'autre, et leurs armes
		terres.conquerir(x)
		x["pris"] = butin(v, "terre", 0).merged({"armes": Gloire.armes(v, float(x.get("battus", 0.0)))})
		Etat.signaler("campagne_gagnee")
		return
	x["pris"] = butin(v, str(x["id"]), int(x["n"]))
	x["pris"].merge({"armes": Gloire.armes(v, float(x.get("battus", guerriers(v)))), "choix": ""})      # une place qui se rend dépose les armes
	gloire.pendre(str(x["v"]))
	v["pille"] = jour()
	if int(x["pris"]["savoir"]) > 0:
		v.get_or_add("appris", []).append(str(x["id"]))
	if x["id"] == "soumettre":
		v["vassal"] = true
		v["guerre"] = false
		v["relation"] = maxf(float(v["relation"]), -30.0)
		_rafraichir(x["v"])
	Etat.signaler("campagne_gagnee")


## Ce que n soldats victorieux ramèneraient de chez ce voisin : {"vivres", "metal", "metal_n", "bete", "betes",
## "specialite", "savoir"}. Un pays qu'on vient de piller n'a pas eu le temps de se relever.
func butin(v: Dictionary, id: String, n: int) -> Dictionary:
	if id in ["escarmouche", "terre"]:       # on brûle ou l'on reste, on ne prend rien
		return {"vivres": 0, "metal": "", "metal_n": 0, "bete": "", "betes": 0, "specialite": 0.0, "savoir": 0}
	var c: Dictionary = conf()["campagne"]["butin"]
	var hab := float(v["habitants"]) * clampf((jour() - float(v.get("pille", -1.0e6))) / float(c["refait_jours"]), float(c["reste"]), 1.0)
	var metal := str(v.get("metal", ""))
	var bete := str(v.get("troupeau", ""))
	return {
		"vivres": roundi(minf(n * float(c["vivres_soldat"]), hab * float(c["vivres_habitant"]))),
		"metal": metal, "metal_n": maxi(1, roundi(minf(n * float(c["metal_soldat"]), hab * float(c["metal_habitant"])))) if metal != "" else 0,
		"bete": bete, "betes": clampi(roundi(minf(n * float(c["betes_soldat"]), hab * float(c["betes_habitant"]))), 0, int(c["betes_max"])) if bete != "" else 0,
		"specialite": float(v["specialite_n"]) * float(c["specialite_jours"]) * hab / maxf(1.0, float(v["habitants"])),
		"savoir": 0 if id in v.get("appris", []) else int(c["savoir"].get(id, 0))}


## Les vainqueurs sont rentrés : leur butin entre dans la cité, et on le dit. Faux s'ils n'ont rien.
func _rapporter(x: Dictionary) -> bool:
	var p: Dictionary = x.get("pris", {})
	if p.is_empty():
		return false
	gloire.rapporter(x)
	var dit := []
	var voir: Dictionary = conf()["voir"]
	var vivres := _engranger(float(p["vivres"]))
	if vivres > 0:
		dit.append("%d %s" % [vivres, voir["vivres"]])
	if int(p["metal_n"]) > 0:
		_a_la_reserve({p["metal"]: int(p["metal_n"])})
		dit.append("%s × %d" % [Donnees.nom_ressource(p["metal"]), int(p["metal_n"])])
	if int(p["betes"]) > 0:
		dit.append("%s × %d" % [Donnees.objets[p["bete"]]["nom"], int(p["betes"])])
	if int(p["savoir"]) > 0 and not Etat.creatif:
		Technologies.gagner(int(p["savoir"]), "campagne")
		dit.append("%d %s" % [int(p["savoir"]), voir["savoir"]])
	if not p.get("armes", {}).is_empty():
		dit.append(Gloire.dire(p["armes"]))
	_recevoir(voisin(x["v"]), float(p["specialite"]))
	if dit.is_empty():
		return false
	_dire("rentres", ", ".join(dit))
	if int(p["betes"]) > 0:
		_ramener_les_betes(str(p["bete"]), int(p["betes"]), int(x["k"]))
	return true


## Les bêtes prises vont dans un enclos fermé qui a de la place ; sans enclos, on en garde la viande et les peaux.
func _ramener_les_betes(id: String, n: int, k: int) -> void:
	var carte: Node = cite.carte
	var e := Elevage.enclos_libre(carte, n)
	var nom := "%s × %d" % [Donnees.objets[id]["nom"], n]
	if e.is_empty():
		var gain := {}
		for r in Donnees.objets[id]["elevage"]["butin"]:
			gain[r] = int(Donnees.objets[id]["elevage"]["butin"][r]) * n
		_a_la_reserve(gain)
		_dire("betes_abattues", nom)
		return
	var cases: Array = e["cases"].keys()
	cases.sort()
	var rng := _hasard(["betes", k])
	for i in n:
		Elevage.accueillir(carte, id, Vector2(cases[rng.randi_range(0, cases.size() - 1)]) * float(Donnees.clotures["pas_u"]), {"ne": true})
	_dire("betes_enclos", nom)


# ------------------------------------------------------------------ ce que les voisins font d'eux-mêmes
func _initiative() -> void:
	var c: Dictionary = conf()["initiatives"]
	var rng := _hasard(["initiative", _numero()])
	etat()["initiative"] = jour() + _entre(c["ecart_jours"], rng.randf())
	if Etat.creatif:
		return
	var choix := []
	var total := 0.0
	for i in c["liste"]:
		for cle in voisins():
			var v := voisin(cle)
			if _voudrait(v, i):
				choix.append([i, cle])
				total += float(i["poids"])
	var u := rng.randf() * total
	for ch in choix:
		u -= float(ch[0]["poids"])
		if u <= 0.0:
			_prendre_l_initiative(ch[0], ch[1])
			return


func _voudrait(v: Dictionary, i: Dictionary) -> bool:
	if i.get("guerre", false):                # las de se battre, ils demandent la paix
		return v["guerre"] and float(v["perdus"]) >= float(v["guerriers_max"]) * float(i["perdus_min"])
	if v["guerre"] or v["vassal"] or i.has("technologie") and not _maitrisee(i["technologie"]):
		return false
	if i["id"] in ["commerce", "alliance"] and v[i["id"]]:
		return false
	if i.has("relation_max") and (float(v["relation"]) > float(i["relation_max"]) or v["alliance"]):
		return false
	if i.has("agressif_min"):
		# ils ne menacent que plus faible qu'eux, et une cité qui a déjà de quoi donner
		return float(temperament(v)["agressif"]) >= float(i["agressif_min"]) and jour() >= float(v["treve"]) \
			and guerriers(v) * float(v["arme"]) > force_au_camp() and cite.population() >= int(Donnees.perils["calendrier"]["habitants_min"])
	return float(v["relation"]) >= float(i.get("relation_min", -100.0))


func _prendre_l_initiative(i: Dictionary, cle: String) -> void:
	var v := voisin(cle)
	var n := roundi(minf(float(v["habitants"]), float(cite.population())) * float(i.get("vivres_par_habitant", 0.0)))
	if not i.get("demande", false):
		_rapprocher(v, float(i["relation"]))
		_engranger(n)
	else:
		etat()["demande"] = {"id": i["id"], "v": cle, "n": n, "fin": jour() + float(conf()["initiatives"]["attente_jours"])}
	cite.prevenir(str(i["texte"]) % v["nom"])
	change.emit()


## La demande en attente : {"id", "v", "n", "fin"}, ou {}.
func demande() -> Dictionary:
	return etat().get("demande", {})


static func initiative(id: String) -> Dictionary:
	if id == "marche":
		return Donnees.caravanes["marche"]
	for i in conf()["initiatives"]["liste"]:
		if i["id"] == id:
			return i
	return {}


func question() -> String:
	var q := str(initiative(demande()["id"])["question"])
	return q % int(demande()["n"]) if "%d" in q else q


func peut_accepter() -> bool:
	if demande().get("id", "") == "marche":
		return caravanes.peut_conclure(demande())
	return float(Etat.cite["vivres"]) >= float(demande().get("n", 0))


func _suivre_la_demande() -> void:
	var d := demande()
	if d.is_empty() or jour() < float(d["fin"]):
		return
	var v := voisin(d["v"])
	etat()["demande"] = {}
	if d["id"] == "marche":                   # le marchand repart comme il est venu
		change.emit()
		return
	_rapprocher(v, float(initiative(d["id"])["non"]) * 0.6)
	_dire("oubli", v["nom"])
	change.emit()


func _repondre(oui: bool) -> bool:
	var d := demande()
	if d.is_empty() or oui and not peut_accepter():
		return false
	if Etat.invite:
		Etat.pour_hote.emit("diplomatie", [str(d["v"]), "oui" if oui else "non", 0], false)
		return true
	var i := initiative(d["id"])
	var v := voisin(d["v"])
	etat()["demande"] = {}
	if d["id"] == "marche":
		caravanes.conclure(d, oui)
		change.emit()
		return true
	if not oui:
		_rapprocher(v, float(i["non"]))
	elif d["id"] == "paix":
		_faire_la_paix(v)
		_rapprocher(v, float(i["oui"]))
		_dire("paix_oui", v["nom"])
	elif d["id"] in ["commerce", "alliance"]:
		_conclure(v, d["id"], float(i["oui"]))
	else:
		_engranger(-float(d["n"]))
		_rapprocher(v, float(i["oui"]))
		v["treve"] = maxf(float(v["treve"]), jour() + float(i.get("treve_jours", 0.0)))
	change.emit()
	return true


# ------------------------------------------------------------------ la cité attaquée (danger de scripts/perils.gd)
## Ceux qui pourraient marcher sur la cité, les ennemis déclarés d'abord.
func hostiles() -> Array:
	var c: Dictionary = conf()["attaque"]
	var res: Array = voisins().keys().filter(func(cle):
		var v := voisin(cle)
		return (v["guerre"] or float(v["relation"]) <= float(c["relation_max"])) and not v["alliance"] and not v["vassal"] \
			and jour() >= float(v["treve"]) and guerriers(v) >= int(c["force_min"]) \
			and not _venues(cle).is_empty())     # leur chemin se cherche encore
	res.sort_custom(func(a, b): return [int(voisin(a)["guerre"]), -float(voisin(a)["relation"])] > [int(voisin(b)["guerre"]), -float(voisin(b)["relation"])])
	return res


## Par où ce voisin peut venir nous attaquer.
func _venues(cle: String) -> Array:
	return caravanes.porteurs.keys().filter(func(m): return caravanes.porteurs[m].peut_venir(cle))


## Combien pèse une attaque parmi les autres dangers : moins, si tous nos ennemis ont l'eau à passer sans pont.
func envie() -> float:
	return 1.0 if hostiles().any(func(cle): return _venues(cle) != ["eau"]) else float(Traversee.conf()["envie"])


func preparer_attaque(a: Dictionary) -> void:
	var cle: String = hostiles()[0]
	var v := voisin(cle)
	var c: Dictionary = conf()["attaque"]
	var n := minf(guerriers(v) * float(c["force_part"]), cite.population() * float(c["par_habitant"]) + soldats() * float(c["par_soldat"]))
	var par: String = _venues(cle)[0]
	if _venues(cle).has("mer") and (par == "mer" or _hasard(["par", int(a["k"])]).randf() < float(Marine.conf()["guerre"]["part"])):
		par = "mer"
	if par == "eau" and caravanes.porteurs["eau"].radeaux(cle):
		n *= float(Traversee.conf()["part_radeaux"])
	var f := _front(cite.centre().direction_to(caravanes.arrivee(cle, cite.rayon(), par)))
	a.merge({"v": cle, "n": maxi(int(c["force_min"]), roundi(n)), "milice": false, "allies": false, "issue": "",
		"par": par, "pts": caravanes.voyage(cle, par, {"vient": true})["pts"], "x": f[0].x, "y": f[0].y, "dx": f[1].x, "dy": f[1].y, "l": f[2]})
	guerre.espions.avertir(a)


## Où l'on se battra : au bord de la cité, du côté d'où ils viennent, avec un chemin au sec derrière eux.
## [lieu, direction vers le dehors, longueur du chemin]
func _front(vers: Vector2) -> Array:
	var c: Vector2 = cite.centre()
	var marche := float(conf()["troupe"]["marche_u"])
	var ville: Array = cite.lots().map(func(l): return cite._pos(l))        # ni maison ni bâtiment dans la mêlée
	for o in partie.monde.places:
		if is_instance_valid(o) and o.def.get("camp") is Dictionary and o.position.distance_to(c) < cite.rayon() + 200.0:
			ville.append(o.position)
	var a: Dictionary = conf()["attaque"]
	var murs := palissade()
	var enclos: Dictionary = partie.monde.enceinte.enclos_de(c, true) if murs else {}
	var mieux := [c + vers * 200.0, vers, 60.0]
	var note := -INF
	for i in 24:
		var d := vers.rotated((1 if i % 2 == 0 else -1) * ceilf(i / 2.0) * TAU / 24.0)
		var bord := 110.0
		for b in ville:
			var q: Vector2 = b - c
			if absf(q.cross(d)) < 130.0:
				bord = maxf(bord, q.dot(d))
		var m := c + d * (bord + float(a["a_l_ecart_u"]))
		if murs:                                       # juste devant la palissade, de ce côté
			var loin := 0.0
			while enclos["cases"].has(Enceinte.case_de(c + d * (loin + 16.0))):
				loin += 16.0
			m = c + d * (loin + 60.0)
		var sec := 0.0
		while sec < marche and cite.carte.eau_a(m + d * (sec + 20.0)) == 0 and cite.carte.eau_a(m - d * 30.0) == 0:
			sec += 20.0
		if sec < 60.0:
			continue
		# un terrain dégagé, que l'on voit bien, plutôt que sous les arbres ; et du côté d'où ils viennent
		var n := 2.0 * sec / marche - absf(vers.angle_to(d)) / PI - 3.0 * _encombre(m)
		if n > note:
			note = n
			mieux = [m.round(), d, sec]
	if murs:                                           # les nôtres tiennent derrière leurs pieux, eux paraissent devant
		mieux = [(mieux[0] - mieux[1] * 120.0).round(), mieux[1], mieux[2] + 120.0]
	return mieux


## Part du champ de bataille cachée par les grands dessins du décor, ou sous l'eau (0 : tout se voit).
func _encombre(m: Vector2) -> float:
	var t: Array = conf()["attaque"]["champ_u"]
	var champ := Rect2(m - Vector2(t[0] / 2.0, t[1] * 0.6), Vector2(t[0], t[1]))
	var cache := 0.0
	for o in cite.carte.autour(m, champ.size.length()):
		var e: Array = Donnees.emprises.get(o.def["id"], [])
		if e.size() >= 4 and float(e[1]) < -30.0:
			cache += champ.intersection(Rect2(o.position + Vector2(e[0], e[1]), Vector2(e[2] - e[0], e[3] - e[1]))).get_area()
	for i in 5:
		for j in 5:
			if cite.carte.eau_a(champ.position + champ.size * Vector2(i, j) / 4.0) != 0:
				cache += champ.get_area() / 25.0
	return cache / champ.get_area()


func allies() -> Array:
	return voisins().keys().filter(func(cle): return voisin(cle)["alliance"])


func renforts() -> int:
	var n := 0
	for cle in allies():
		n += maxi(1, roundi(guerriers(voisin(cle)) * float(conf()["attaque"]["allies"])))
	return n


func miliciens() -> int:
	return roundi(cite.actifs() * float(conf()["attaque"]["milice"]["part"]))


func palissade() -> bool:
	if partie.monde.get("enceinte") != null:                 # un tour de pieux fermé autour du feu
		var z: Dictionary = partie.monde.enceinte.enclos_de(cite.centre(), true)   # un enclos à bêtes ne défend pas
		return z.get("ferme", false)
	return cite.perils._objet_au_camp(str(conf()["armee"]["palissade_objet"]))


## Les tours de guet encore debout (objets à « camp.tour »).
func tours() -> Array:
	return partie.camp.batiments().filter(func(o): return o.def["camp"].has("tour"))


## Ce que tours, fossés et pieux ajoutent à la force de la cité, en part.
func defenses() -> float:
	var c: Dictionary = Donnees.combat["tours"]
	return minf(float(c["defense_max"]), mini(int(c["max"]), tours().size()) * float(c["defense"]) + partie.monde.fosses.murs.size() * float(c["defense_case"]))


## Combien se battent pour la cité, et ce qu'ils valent ensemble.
func defenseurs(a: Dictionary) -> int:
	return au_camp() + (miliciens() if a["milice"] else 0) + (renforts() if a["allies"] else 0)


func rapport_de_defense(a: Dictionary) -> float:
	var c: Dictionary = conf()["attaque"]
	var f: float = force_au_camp() * chef.renfort({}) + cite.population() * float(c["habitants"])
	if a["milice"]:
		f += miliciens() * float(c["milice"]["force"]) * sqrt(arme())
	if a["allies"]:
		f += renforts()
	if palissade():
		f *= float(conf()["armee"]["palissade"])
	f *= 1.0 + defenses()
	f *= cite.apport("defense")            # château fort
	if a.get("par", "") == "mer":           # nos navires de guerre les reçoivent devant le port
		f += cite.marine.force_au_port()
	return f / maxf(1.0, int(a["n"]) * float(voisin(a["v"]).get("arme", 1.0)))


## Où en est l'attaque : "arrive", "combat" ou "fuite".
func phase(a: Dictionary) -> String:
	var p: Dictionary = cite.perils.decl("attaque")
	if a["issue"] != "":
		return "fuite"
	var debut: float = float(a.get("bat", {}).get("debut", -1.0))        # le premier trait, le premier coup
	return "arrive" if debut < 0.0 and float(a["t"]) < float(p["annonce_s"]) else "combat"


func suivre_attaque(a: Dictionary) -> void:
	var p: Dictionary = cite.perils.decl("attaque")
	if voisin(a["v"]).is_empty():
		cite.perils._finir("")
		return
	var champ: Node2D = troupe.bataille
	if a["issue"] == "":
		champ.preparer(a, float(a["t"]) > 14.0)
		if champ.combat == null:
			return
		_renforcer(a, champ.combat)
		if not a["bat"]["venus"] and float(a["t"]) >= _entree(a):
			_faire_entrer_les_leurs(a, champ.combat)
		champ.combat.jusqu_a(float(a["t"]) - 1.0)      # l'image la mène d'un battement à l'autre ; ici, on rattrape
		if a["bat"]["issue"] != "":
			_trancher(a)
	if a["issue"] != "" and float(a["t"]) >= float(a["fin"]) + float(p["fuite_s"]):
		cite.perils._finir(str(a["texte"]))


## L'instant où les assaillants quittent la route pour se déployer.
func _entree(a: Dictionary) -> float:
	return maxf(0.0, float(cite.perils.decl("attaque")["annonce_s"]) - float(a["l"]) / float(conf()["troupe"]["vitesse_u_s"]) - 2.0)


## Le lieu de la bataille, et ce qu'on peut y perdre.
func ranger_la_defense(a: Dictionary) -> void:
	var b: Dictionary = a["bat"]
	var ici := Vector2(float(a["x"]), float(a["y"]))
	var c: Dictionary = Donnees.combat["ennemi"]
	var maisons: int = cite.lots().filter(func(l): return l["t"] == "maisons" and cite.bati(l)).size()
	var loin := ici + Vector2(float(a["dx"]), float(a["dy"])) * (float(a["l"]) + 40.0)
	var pres := tours()
	pres.sort_custom(func(p, q): return p.position.distance_squared_to(ici) < q.position.distance_squared_to(ici))
	b["tours"] = pres.slice(0, int(Donnees.combat["tours"]["max"])).map(func(o):
		var t: Dictionary = o.def["camp"]["tour"]
		return {"x": o.position.x, "y": o.position.y, "portee": float(t["portee_u"]), "haut": float(t["haut_u"]), "pret": 0.0})
	b.merge({"pluie": il_pleut(), "rempart": cite.apport("defense"), "abris": [[cite.centre().x, cite.centre().y], [loin.x, loin.y]], "entree": 0.0, "leves": {"milice": false, "allies": false},
		"brules_max": [int(c["champs_max"]), mini(int(c["maisons_max"]), int(maisons * float(c["maisons_part"])))]}, true)


## Nos soldats sortent des casernes et se rangent devant la cité, du côté d'où l'on vient ; des habitants les rejoignent.
func faire_entrer_les_notres(a: Dictionary, combat: Combat) -> void:
	var max_ := int(Donnees.combat["montres"])
	var n := au_camp()
	var montres := mini(n, max_)
	var portes: Array = troupe.casernes().map(func(o): return o.position + Vector2(conf()["troupe"]["garde_u"][0], conf()["troupe"]["garde_u"][1]))
	if portes.is_empty():
		portes = [cite.centre()]
	var front := Vector2(float(a["x"]), float(a["y"])) - Vector2(float(a["dx"]), float(a["dy"])) * 25.0
	portes = portes.map(func(p): return combat.sol.d_ou_venir(p, front, 0))
	var liste: Array = armee.tenues(montres)
	combat.b["metier"] = armee.metier()
	for i in liste.size():
		_entrer_un(combat, 0, soldat_de(liste[i], float(n) / montres), portes[i % portes.size()], armee.ardeur(), i)
	if chef.au_camp():
		chef.entrer(combat, portes[0] + Vector2(0, 14), armee.ardeur())
	var c: Dictionary = conf()["attaque"]
	_lever(combat, "peuple", roundi(cite.population() * float(c["habitants"]) / float(c["milice"]["force"])), float(c["milice"]["force"]))
	combat.ordonner(combat.camp(0).map(func(h): return h["i"]), "aller", combat.sol.pres(front, 0), 0, false)


## Un de nos soldats tel qu'il entre dans la bataille : h, ce qu'il porte (armee.tenues) ; p, combien il en représente.
static func soldat_de(h: Dictionary, p: float) -> Dictionary:
	return {"ty": Armee.sorte(h), "f": Armee.valeur(h), "b": h["bouclier"] != "", "p": p,
		"v": float(Armee.rangs()[int(h.get("rang", 0))]["pv"]), "cran": float(h.get("cran", 0.0)), "h": {"blason": 0}.merged(Troupe.habits(h))}


## Le peuple levé et les alliés, dès qu'on les appelle.
func _renforcer(a: Dictionary, combat: Combat) -> void:
	var leves: Dictionary = a["bat"]["leves"]
	if a["milice"] and not leves["milice"]:
		leves["milice"] = true
		_lever(combat, "peuple", miliciens(), float(conf()["attaque"]["milice"]["force"]) * sqrt(arme()), true)
	if a["allies"] and not leves["allies"]:
		leves["allies"] = true
		_lever(combat, "allie", renforts(), 1.0, true)


func _lever(combat: Combat, ty: String, n: int, f: float, en_ligne := false) -> void:
	if n <= 0:
		return
	var montres := mini(n, int(Donnees.combat["montres"]) / 2)
	var outils: Array = conf()["troupe"]["outils_types"][ty]
	var blason := 0
	if ty == "allie" and not allies().is_empty():
		blason = int(voisin(allies()[0])["blason"])
	var maisons: Array = cite.lots().filter(func(l): return l["t"] == "maisons" and cite.bati(l)).map(func(l): return cite._pos(l) + Vector2(0, 8))
	var front := Vector2(float(cite.perils.actif()["x"]), float(cite.perils.actif()["y"]))
	maisons.sort_custom(func(p, q): return p.distance_squared_to(front) < q.distance_squared_to(front))
	if maisons.is_empty():
		maisons = [cite.centre()]
	maisons = maisons.slice(0, 8).map(func(p): return combat.sol.d_ou_venir(p, front, 0))
	var ids := []
	var moral := armee.ardeur() + float(Bataille.type(ty).get("moral", 0.0))
	for i in montres:
		ids.append(_entrer_un(combat, 0, {"ty": ty, "f": f, "b": ty == "allie", "p": float(n) / montres, "h": {"blason": blason, "outil": str(outils[i % outils.size()]), "bouclier": ty == "allie"}},
			maisons[i % maisons.size()], moral, i)["i"])
	if en_ligne:
		var ou := front - Vector2(float(cite.perils.actif()["dx"]), float(cite.perils.actif()["dy"])) * 65.0
		combat.ordonner(ids, "aller", combat.sol.pres(ou, 0), 0, false)


func _entrer_un(combat: Combat, camp: int, g: Dictionary, p: Vector2, moral: float, i: int, groupe := "") -> Dictionary:
	return combat.entrer(camp, g, combat.sol.pres(p + Vector2((i % 7 - 3) * 12.0, (i / 7) * 11.0), camp), moral, groupe)


## Les assaillants paraissent au bout de la route, selon leur plan : le gros, une aile d'épées, des pillards.
func _faire_entrer_les_leurs(a: Dictionary, combat: Combat) -> void:
	var b: Dictionary = a["bat"]
	b["venus"] = true
	b["entree"] = b["t"]
	var v := voisin(a["v"])
	var rng := _hasard(["plan", int(a["k"])])
	var c: Dictionary = Donnees.combat["ennemi"]
	var n := int(a["n"])
	var montres := mini(n, int(Donnees.combat["montres"]))
	var raid := roundi(montres * float(c["raid"])) if montres >= int(c["raid_n"]) else 0
	var d := Vector2(float(a["dx"]), float(a["dy"]))
	var la := Vector2(float(a["x"]), float(a["y"])) + d * float(a["l"])
	var gens := guerriers_de(v, montres, float(n) / montres, rng)
	var epees: int = gens.filter(func(g): return g[0]["ty"] == "epee").size()
	for i in gens.size():
		var ty: String = gens[i][0]["ty"]
		var g := "aile" if ty == "epee" and epees >= 3 or ty in ["cavalier", "char"] else "raid" if ty == "lance" and i >= montres - raid else "gros"
		var h := _entrer_un(combat, 1, gens[i][0], la, 64.0 + 14.0 * rng.randf(), i, g)
		h["fo"] = gens[i][1]
	ChefDeGuerre.entrer_eux(combat, v, n, la + Vector2(0, -16), 74.0, "gros")
	var cote := 1.0 if rng.randf() < 0.5 else -1.0
	for id in ["gros", "aile", "raid"]:
		b["groupes"].append({"id": id, "fait": false, "x": la.x, "y": la.y, "ax": d.x, "ay": d.y, "cote": cote * (-1.0 if id == "raid" else 1.0), "t": b["t"]})
	if raid > 0:
		troupe.bataille._sur_dit("raid", la)


## Ce voisin a-t-il des chars, des cavaliers ? Il s'y met quelque temps après nous.
func monte(v: Dictionary, sorte: String) -> bool:
	var m: Array = conf()["armee"]["montures"][sorte]
	return float(v.get("arme", 1.0)) > 1.0 and float(cite.carte.vivant.maitrises.get(m[0], INF)) + float(m[1]) * cite.carte.vivant.jour_s() <= Etat.temps_jeu


## n guerriers de ce voisin, archers d'abord, puis épées, puis lances : [[ce qu'est chacun, sa formation]].
func guerriers_de(v: Dictionary, n: int, p: float, rng: RandomNumberGenerator) -> Array:
	var e: Dictionary = Bataille.conf()["ennemi"]
	var t: Dictionary = e["temperaments"].get(str(v.get("temperament", "")), e["temperaments"]["prudent"])
	var f := float(v.get("arme", 1.0))
	var arcs := roundi(n * float(e["arcs"]) * rng.randf_range(0.6, 1.4)) if n >= 6 else 0
	var epees := roundi(n * float(e["epees"]) * rng.randf_range(0.7, 1.3)) if f > 1.0 and n >= 6 else 0
	var chars := maxi(1, roundi(n * float(e["chars"]))) if n >= 8 and monte(v, "char") else 0
	var cavaliers := maxi(1, roundi(n * float(e["cavaliers"]))) if n >= 8 and monte(v, "cavalier") else 0
	if cavaliers > 0:                               # le cheval remplace peu à peu le char
		chars = chars / 2
	var forme := str(t["formations"][rng.randi() % t["formations"].size()])
	var outils: Dictionary = conf()["troupe"]["outils_types"]
	var res := []
	for i in n:
		var ty := "arc" if i < arcs else "epee" if i < arcs + epees else "char" if i < arcs + epees + chars else "cavalier" if i < arcs + epees + chars + cavaliers else "lance"
		if ty in ["char", "cavalier"]:
			res.append([{"ty": ty, "f": f, "b": ty == "cavalier", "p": p, "h": {"blason": int(v.get("blason", 1)), "outil": str(outils["lance"][i % outils["lance"].size()]), "bouclier": ty == "cavalier",
				"monture": Armee.pieces_de("monture").filter(func(id): return Armee.piece(id)["sorte"] == ty)[0]}}, forme])
			continue
		var ecu := ty != "arc" and i % 5 < 4          # quatre sur cinq ont un bouclier, comme au calcul (Bataille.ranger_l_ennemi)
		res.append([{"ty": ty, "f": f, "b": ecu, "p": p, "h": {"blason": int(v.get("blason", 1)), "outil": str(outils[ty][i % outils[ty].size()]), "bouclier": ecu}}, forme])
	# ceux qui nous ont déjà combattus ont aussi leurs anciens
	var part := minf(float(Armee.conf()["leurs_anciens"]["max"]), int(v.get("batailles", 0)) * float(Armee.conf()["leurs_anciens"]["par_bataille"]))
	for g in res:
		if part > 0.0 and rng.randf() < part:
			var rang := 2 if rng.randf() < part else 1
			var r: Dictionary = Armee.rangs()[rang]
			g[0].merge({"f": float(g[0]["f"]) + float(r["force"]), "v": float(r["pv"]), "cran": float(r["moral"])}, true)
			g[0]["h"]["panache"] = str(r["panache"])
	return res


## Les batailles qu'on dirige depuis une fenêtre : la campagne, loin d'ici. {"cle", "b", "v", "avant" secondes avant le
## choc}. Devant la cité, on commande sur la carte (scripts/commandement.gd).
func batailles() -> Array:
	var res := []
	var x := campagne()
	if x.has("bat") and not x.has("fait"):
		res.append({"cle": "campagne", "b": x["bat"], "v": x["v"], "avant": float(Bataille.conf()["campagne"]["prepare_s"]) - float(x["bat_t"])})
	return res


## Un ordre du joueur : corps : un corps, ou « * » pour toute la ligne ; quoi = « p0 » à « p3 » (une place), « f:… » (la formation), « go » (engager), ou un ordre.
func diriger(cle: String, corps: String, quoi: String) -> bool:
	if cle == "siege":
		if Etat.invite and not guerre.siege().is_empty():
			Etat.pour_hote.emit("bataille", [cle, corps, quoi], false)
			return true
		return guerre.ordonner(quoi)
	if cle == "cite":
		return _commander(corps, quoi)
	for q in batailles():
		if q["cle"] != cle:
			continue
		if Etat.invite:
			Etat.pour_hote.emit("bataille", [cle, corps, quoi], false)
			return true
		var b: Dictionary = q["b"]
		var fait := false
		if quoi == "go":
			fait = cle == "campagne" and float(q["avant"]) > 0.0
			if fait:
				campagne()["bat_t"] = float(Bataille.conf()["campagne"]["prepare_s"])
		elif quoi.begins_with("f:"):
			fait = b["issue"] == "" and float(b["t"]) <= 0.0 and Bataille.peut_former(b["camps"][0], quoi.substr(2))
			if fait:
				b["camps"][0]["formation"] = quoi.substr(2)
		elif quoi in ["p0", "p1", "p2", "p3"]:
			fait = Bataille.placer(b, Bataille.corps(b, corps), int(quoi.substr(1)))
		elif corps == "*":                          # toute la ligne, ou la retraite
			fait = Bataille.commander_tous(b, quoi, cle == "campagne")
		elif Bataille.conf()["ordres"].any(func(o): return o["id"] == quoi):
			fait = Bataille.commander(b, Bataille.corps(b, corps), quoi)
		return fait
	return false


## Un ordre sur la carte. hommes : leurs numéros, séparés par des virgules ; quoi : « aller:x:y », « attaquer:n »,
## « tenir », « charger », « repli », ou « f:… » pour une formation.
func _commander(hommes: String, quoi: String) -> bool:
	var champ: Node2D = troupe.bataille
	if not champ.en_cours() or hommes == "":
		return false
	if Etat.invite:
		Etat.pour_hote.emit("bataille", ["cite", hommes, quoi], false)
		return true
	var ids: Array = Array(hommes.split(",")).map(func(x): return int(x)).filter(func(i): return int(champ.combat.homme(i).get("c", 1)) == 0)
	var mots := quoi.split(":")
	match mots[0]:
		"f":
			champ.combat.former(ids, mots[1])
			return true
		"aller":
			return champ.combat.ordonner(ids, "aller", champ.sol.pres(Vector2(float(mots[1]), float(mots[2])), 0))
		"attaquer":
			return champ.combat.ordonner(ids, "attaquer", Vector2.INF, int(mots[1]))
		"repli":
			return champ.combat.ordonner(ids, "repli", champ.sol.pres(champ.combat.abri(0), 0))
		"camp":
			return champ.combat.poser_le_camp(champ.sol.pres(Vector2(float(mots[1]), float(mots[2])), 0), ids)
		"bruler":
			for q in champ.combat.cibles.call():
				if int(q["k"]) == int(mots[1]) and champ.combat.chez() == 1:
					return champ.combat.ordonner(ids, "bruler", champ.sol.pres(q["p"], 0), int(q["k"]))
		"abattre":
			return champ.combat.ordonner(ids, "abattre", Vector2.INF, 0, true, quoi.substr(8))
		"feu":
			var q: Dictionary = champ.combat.a_portee_de_torche(ids)
			return not q.is_empty() and champ.combat.ordonner(ids, "bruler", q["p"], int(q["k"]))
		"discret":
			champ.combat.b["discret"] = not champ.combat.b["discret"]
			return true
		"belier", "catapulte", "trebuchet", "bombarde", "echelles":
			return champ.combat.charpenter(mots[0])
		"dresser":
			return champ.combat.dresser(ids, quoi.substr(8))
		"chef":
			return champ.combat.user_du_pouvoir(0, mots[1])
		"tenir", "charger":
			return champ.combat.ordonner(ids, mots[0])
	return false


func _trancher(a: Dictionary) -> void:
	var c: Dictionary = conf()["attaque"]
	var v := voisin(a["v"])
	var rng := _hasard(["attaque", int(a["k"])])
	var combat: Combat = troupe.bataille.combat
	var eux := combat.pertes(1)
	var m: Dictionary = conf()["messages"]
	var gagne: bool = a["bat"]["issue"] == "gagne"
	a["issue"] = "gagne" if gagne else "perdu"
	a["fin"] = float(a["t"])
	v["treve"] = jour() + float(c["treve_jours"])
	var tombes := mini(au_camp(), roundi(combat.pertes(0)))
	var blesses := _tomber(tombes, armee.unites(), gagne)
	armee.apres_bataille(gagne, false, armee.unites())
	v["batailles"] = int(v.get("batailles", 0)) + 1
	if chef.au_camp():
		chef.apres(gagne, a["bat"]["chef_tombe"][0])
	if gagne:
		v["perdus"] = minf(float(v["guerriers_max"]) - 1.0, float(v["perdus"]) + maxf(eux, int(a["n"]) * float(c["gagne"]["eux"])))
		a["texte"] = str(m["repousses"]) % [tombes - blesses, blesses]
		a["texte"] += gloire.ramasser(v, eux)
		gloire.pendre(str(a["v"]))
		Etat.signaler("attaque_repoussee")
	else:
		var u := clampf(combat.reste(1) - 0.3, 0.0, 1.0)      # plus ils sont encore, plus ils prennent
		var pris := _engranger(-float(Etat.cite["vivres"]) * _entre(c["perdu"]["vivres"], u))
		var maisons := _bruler(a, rng, maxi(0, ceili(u * float(c["perdu"]["maisons"])) - int(a["bat"]["brules"][1])))
		cite.perils._tuer({"morts": 0.0}, _entre(c["perdu"]["habitants"], u))
		a["texte"] = str(m["percee"]) % [v["nom"], pris, maisons]
		Etat.signaler("attaque_subie")
	if a.get("par", "") == "mer":
		a["texte"] += cite.marine.apres_le_combat(a, gagne)
	change.emit()


## Les maisons les plus proches du combat brûlent ; la cité n'en perd jamais plus d'un dixième.
func _bruler(a: Dictionary, rng: RandomNumberGenerator, n: int) -> int:
	var maisons: Array = cite.lots().filter(func(l): return l["t"] == "maisons" and cite.bati(l))
	n = mini(n, maisons.size() / 10)
	var ici := Vector2(float(a["x"]), float(a["y"]))
	maisons.sort_custom(func(b, d): return cite._pos(b).distance_squared_to(ici) < cite._pos(d).distance_squared_to(ici))
	for i in n:
		cite.perils._perdre(maisons.pop_at(rng.randi_range(0, mini(3, maisons.size() - 1))), "brulee")
	return n


## On leur ouvre les greniers : ils repartent sans se battre.
func payer(a: Dictionary) -> void:
	var c: Dictionary = conf()["attaque"]
	var v := voisin(a["v"])
	_engranger(-float(Etat.cite["vivres"]) * float(c["paye_vivres"]))
	v["treve"] = jour() + float(c["treve_jours"])
	_rapprocher(v, 6.0)
	a["issue"] = "paye"
	a["fin"] = float(a["t"])
	a["texte"] = str(conf()["messages"]["paye"]) % v["nom"]
