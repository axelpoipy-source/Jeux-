extends Node
## Les caravanes de commerce et de guerre (demande d'Axel du 24/12) : elles vont d'une ville à l'autre par la
## route, et il leur faut un pont à chaque passage d'eau. Ici : les chemins (scripts/itineraire.gd), le marché
## (ce qu'on emporte, ce qu'on rapporte), les brigands, les caravanes qui viennent des voisins. Le départ, le
## temps et le retour sont ceux de tous les envois (scripts/diplomatie.gd, Etat.cite["diplomatie"]["envois"]).
## Ce qu'on voit : scripts/convois.gd. Réglages : data/caravanes.json.
##
## Un envoi a un moyen, « par » : "route" (ici) ou un autre qui s'inscrit dans porteurs, "mer" par exemple.
## Celui de la mer : scripts/marine.gd ; la troupe ennemie qui passe l'eau sans pont, « eau » : scripts/traversee.gd ; celui du rail, « fer » : scripts/voies_ferrees.gd. Un porteur répond à : propose(cle) -> bool ; itineraire(cle) -> {"etat", "pts", "longueur", "gues"} ;
## refus(cle) -> String ("" : on peut partir) ; peut_venir(cle) -> bool, dans l'autre sens ; vitesse(o) -> float ; charge(n) -> int, ce que portent n
## chars ou navires ; nombre_max() -> int, combien peuvent partir ; troupe_max() -> int, combien de soldats ;
## equiper(cle, o) -> Dictionary, ce qui s'ajoute à l'envoi (o : « chars » ou « soldats ») ; force(x) -> float, ce que
## ce qui voyage ajoute à la bataille ; et montrer(envois) à chaque image, pour dessiner les siens. Un chemin est une simple
## liste de points, de la cité au voisin.

const Convois := preload("res://scripts/convois.gd")

var diplo: Node = null
var cite: Node2D = null
var porteurs: Dictionary = {}
var convois: Node2D = null
var _prets: Dictionary = {}           # voisin -> {"it": Itineraire, "t": instant}
var _en_cours: Itineraire = null
var _cle_en_cours := ""
var _presse := ""                     # celui que le joueur regarde : cherché d'abord
var _ponts: Array = []                # les ponts du dernier calcul
var _feu := Vector2.INF
var _rects: Array = []                # bâtiments du camp, contournés
var _t := 0.0
var _graine = null
var _piste: Dictionary = {}           # cases de CASE unités où passent nos pistes : rien n'y pousse

const CASE := 14.0


static func conf() -> Dictionary:
	return Donnees.caravanes


func configurer(d: Node) -> void:
	diplo = d
	cite = d.cite
	porteurs["route"] = self
	var eau := Traversee.new()
	eau.route = self
	add_child(eau)
	porteurs["eau"] = eau
	convois = Convois.new()
	cite.add_child(convois)
	convois.configurer(self)


func etat() -> Dictionary:
	return diplo.etat()


func _dire(cle: String, valeurs = null, par := "route") -> void:
	var texte := mot(conf()["messages"], cle, par)
	cite.prevenir(texte if valeurs == null else Donnees.phrase(texte, valeurs))


## Le mot de ce moyen (« depart_mer »), ou celui de la route.
static func mot(d: Dictionary, cle: String, par: String) -> String:
	return str(d.get(cle + "_" + par, d[cle]))


func envois() -> Array:
	return diplo.etat().get("envois", [])


## Le premier de la liste dont le savoir est maîtrisé.
func _selon_savoir(liste: Array) -> Dictionary:
	for x in liste:
		if not x.has("technologie") or diplo._maitrisee(x["technologie"]):
			return x
	return liste[-1]


# ------------------------------------------------------------------ les chemins
func _process(delta: float) -> void:
	_t += delta
	if cite.carte == null or not cite.existe() or cite.carte.heros == null:
		return
	_verifier_les_ponts()
	if _en_cours == null:
		_choisir_un_chemin()
	if _en_cours != null:
		var fin := Time.get_ticks_usec() + int(float(conf()["chemin"]["ms_par_image"]) * 1000.0)
		while Time.get_ticks_usec() < fin and not _en_cours.avancer(6):
			pass
		if _en_cours.fini:
			_ranger()


func _ranger() -> void:
	_prets[_cle_en_cours] = {"it": _en_cours, "t": _t}
	_en_cours = null
	diplo.change.emit()


## Un pont de plus ou de moins, ou le feu déplacé : tous les chemins sont à refaire.
func _verifier_les_ponts() -> void:
	if Etat.graine != _graine:                 # une autre partie, un autre monde
		_graine = Etat.graine
		_piste.clear()
	if cite.carte.ponts == _ponts and cite.centre() == _feu:
		return
	_ponts = cite.carte.ponts.duplicate()
	_feu = cite.centre()
	_prets.clear()
	_en_cours = null
	if Etat.invite:
		return
	for x in envois():
		if x.get("par", "") == "route" and x.has("pts"):
			var sec := passe(points(x))
			if not sec and not x.get("attend", false):
				_dire("pont_perdu")
			x["attend"] = not sec


## Ce chemin se fait-il à pied sec, d'un pont à l'autre ?
func passe(pts: PackedVector2Array) -> bool:
	var mouille := 0.0
	for i in pts.size() - 1:
		var n := maxi(1, ceili(pts[i].distance_to(pts[i + 1]) / 8.0))
		for j in n:
			var p := pts[i].lerp(pts[i + 1], float(j) / n)
			if cite.carte.eau_a(p) != 0 and not cite.carte.sur_pont(p):
				mouille += pts[i].distance_to(pts[i + 1]) / n
				if mouille > float(conf()["chemin"]["gue_min_u"]):
					return false
			else:
				mouille = 0.0
	return true


func _choisir_un_chemin() -> void:
	var mieux := ""
	var note := INF
	for cle in diplo.buts():
		var p: Dictionary = _prets.get(cle, {})
		if not p.is_empty() and _t - float(p["t"]) < float(conf()["chemin"]["refaire_s"]):
			continue
		var n: float = _lieu(cle).distance_to(cite.centre()) + (1.0e5 if not p.is_empty() else 0.0) - (1.0e6 if cle == _presse else 0.0)
		if n < note:
			note = n
			mieux = cle
	if mieux != "":
		_commencer(mieux)


func _lieu(cle: String) -> Vector2:
	var v: Dictionary = diplo.but(cle)
	return Vector2(float(v["x"]), float(v["y"]))


func _commencer(cle: String) -> void:
	_cle_en_cours = cle
	_rects = []
	for o in cite.partie.camp.batiments():
		if Pont.du(o).is_empty() and Enceinte.cloture(str(o.def["id"])).is_empty():
			_rects.append(cite.partie.camp._rect_objet(o).grow(5.0))
	var routes := []
	for r in cite.carte.vivant.routes_connues:
		routes.append(r["points"][0])
	for r in cite.routes.toutes():
		if cite.routes.finie(r):
			routes.append(cite.trait_de(r))
	_en_cours = Itineraire.new(cite.carte, cite.centre() + Vector2(0, 34), _lieu(cle), routes, _gene)


func _gene(p: Vector2) -> bool:
	if cite.bloque(p, 12.0) or cite.carte.vivant.reserve(p):
		return true
	var mur = cite.carte.enceinte.murs.get(Enceinte.case_de(p))
	if mur != null and not mur["porte"]:
		return true
	for r in _rects:
		if r.has_point(p):
			return true
	return false


## Cherche tout de suite ce chemin, d'une traite (tests, captures).
func finir(cle: String) -> void:
	_verifier_les_ponts()
	_commencer(cle)
	while not _en_cours.avancer(2000):
		pass
	_ranger()


## Le chemin de la cité à ce voisin : {"etat": "cherche", "aucun", "pont" ou "pret", "pts", "longueur",
## "gues": [{"p", "large"}], les passages d'eau où il manque un pont}.
func itineraire(cle: String) -> Dictionary:
	if not _prets.has(cle):
		return {"etat": "cherche", "pts": PackedVector2Array(), "longueur": 0.0, "gues": []}
	var it: Itineraire = _prets[cle]["it"]
	return {"etat": "aucun" if it.points.is_empty() else "pret" if it.gues.is_empty() else "pont",
		"pts": it.points, "longueur": it.longueur, "gues": it.gues}


## Le joueur regarde ce voisin : son chemin se cherche avant les autres.
func regarder(cle: String) -> void:
	_presse = cle


func propose(_cle: String) -> bool:
	return true


## Pourquoi on ne peut pas partir par la route, ou "".
func refus(cle: String) -> String:
	var i := itineraire(cle)
	var t: Dictionary = conf()["textes"]
	match str(i["etat"]):
		"cherche", "aucun":
			return str(t[i["etat"]])
		"pont":
			if i["gues"].any(func(g): return float(g["large"]) > float(Pont.conf()["longueur_max_px"])):
				return str(t["large"])
			return str(t["pont"]) if i["gues"].size() == 1 else str(t["ponts"]) % i["gues"].size()
	return ""


func vitesse(_o := {}) -> float:
	return float(conf()["voyage"]["vitesse_u_s"])


func nombre_max() -> int:
	return int(_selon_savoir(conf()["commerce"]["chars_max"])["n"])


func troupe_max() -> int:
	return diplo.au_camp()


func equiper(_cle: String, _o: Dictionary) -> Dictionary:
	return {}


func force(_x: Dictionary) -> float:
	return 0.0


func force_pour(_n: int) -> float:
	return 0.0


func charge(n: int) -> int:
	return int(n * float(_selon_savoir(conf()["attelages"]["commerce"])["charge"]) * cite.apport("caravane"))


## Un voisin peut-il marcher jusqu'à nous à pied sec ? (pour l'attaque, scripts/diplomatie.gd)
func peut_venir(cle: String) -> bool:
	return itineraire(cle)["etat"] == "pret"


func moyens(cle: String) -> Array:
	return porteurs.keys().filter(func(m): return porteurs[m].propose(cle)) if not Territoires.est(cle) else ["route"]


func duree(cle: String, par: String, o := {}) -> float:
	return maxf(float(conf()["voyage"]["min_s"]), float(porteurs[par].itineraire(cle)["longueur"]) / porteurs[par].vitesse(o))


## Le chemin gardé avec l'envoi : {"par", "pts": [x, y, x, y…], "d"}.
func voyage(cle: String, par: String, o := {}) -> Dictionary:
	if par == "route":
		diplo.but(cle)["route"] = true      # les premiers chars ouvrent la piste, elle reste
		pistes()
	var plat := []
	for p in porteurs[par].itineraire(cle)["pts"]:
		plat.append_array([roundf(p.x), roundf(p.y)])
	var x := {"par": par, "pts": plat, "d": duree(cle, par, o)}
	x.merge(porteurs[par].equiper(cle, o))
	return x


static func points(x: Dictionary) -> PackedVector2Array:
	var res := PackedVector2Array()
	var l: Array = x["pts"]
	for i in l.size() / 2:
		res.append(Vector2(float(l[2 * i]), float(l[2 * i + 1])))
	return res


## Les pistes que nos caravanes ont ouvertes, dans la forme de monde_vivant.routes().
func pistes() -> Array:
	var res := []
	for cle in diplo.buts():
		if not diplo.but(cle).get("route", false) or not peut_venir(cle):
			continue
		var it: Itineraire = _prets[cle]["it"]
		if not _prets[cle].has("marques"):
			_prets[cle]["marques"] = _marques(cle, it)
			_degager(it)
		res.append({"cle": "caravane_" + cle, "points": [it.points, _prets[cle]["marques"]], "t": -INF, "pavee": INF, "marchands": 0, "t_marchands": INF})
	return res


## Arbres, buissons et rochers isolés quittent la piste : une caravane ne traverse pas un tronc.
func _degager(it: Itineraire) -> void:
	var neuf := {}
	var cumul := cumuler(it.points)
	for i in int(it.longueur / 10.0):
		var p := point_a(it.points, cumul, i * 10.0)
		for d in [Vector2.ZERO, Vector2(12, 0), Vector2(-12, 0), Vector2(0, 10), Vector2(0, -10)]:
			var c := Vector2i(((p + d) / CASE).round())
			if not _piste.has(c):
				_piste[c] = true
				neuf[c] = true
	if neuf.is_empty():
		return
	for m in cite.carte.morceaux.values():
		for o in m["noeuds"].duplicate():
			if is_instance_valid(o) and o.get("def") != null and neuf.has(Vector2i((o.position / CASE).round())) and cite.naturel(o):
				m["noeuds"].erase(o)
				m["solides"].erase(o)
				o.queue_free()


## Une piste passe-t-elle là où cet objet du décor voudrait pousser ?
func reserve(p: Vector2, def: Dictionary) -> bool:
	return (_piste.has(Vector2i((p / CASE).round())) or diplo.terres.reserve(p)) and not str(def.get("categorie", "")) in Donnees.cite["obstacles"]["categories"]


## Le sol foulé, là où aucune route n'est déjà dessinée.
func _marques(cle: String, it: Itineraire) -> Array:
	var pas := float(Donnees.monde_vivant["routes"]["pas_u"])
	var deja := {}
	for r in cite.carte.vivant.routes_connues:
		if not str(r["cle"]).begins_with("caravane_"):
			for m in r["points"][1]:
				deja[Vector2i((m[0] / 16.0).round())] = true
	for r in cite.routes.toutes():
		for p in cite.trait_de(r):
			deja[Vector2i((p / 16.0).round())] = true
	var res := []
	var cumul := cumuler(it.points)
	for i in int(it.longueur / pas):
		var p := point_a(it.points, cumul, i * pas).round()
		if cite.carte.eau_a(p) == 0 and not deja.has(Vector2i((p / 16.0).round())) and not cite.dans_un_quartier(p):
			res.append([p, float(i) * pas / it.longueur, absi(hash([Etat.graine, cle, i]))])
	return res


## Distance parcourue à chaque point d'un chemin, pour s'y placer vite.
static func cumuler(pts: PackedVector2Array) -> PackedFloat32Array:
	var res := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		res.append(res[-1] + pts[i].distance_to(pts[i - 1]))
	return res


static func point_a(pts: PackedVector2Array, cumul: PackedFloat32Array, s: float) -> Vector2:
	if s <= 0.0 or pts.size() < 2:
		return pts[0]
	if s >= cumul[-1]:
		return pts[-1]
	var i := cumul.bsearch(s)
	return pts[i - 1].lerp(pts[i], (s - cumul[i - 1]) / maxf(0.001, cumul[i] - cumul[i - 1]))


# ------------------------------------------------------------------ le marché
func valeur(id: String) -> float:
	return float(conf()["commerce"]["valeurs"].get(id, Donnees.commerce["valeurs"].get(id, 1)))


## Ce que ce voisin paie une unité de cette matière, en grammes d'argent.
func prix(v: Dictionary, id: String) -> float:
	var c: Dictionary = conf()["commerce"]
	var p: float = valeur(id) * cite.apport("prix") * (1.0 + float(c["ami"]) * clampf(float(v["relation"]) / 100.0, -1.0, 1.0))
	if id == str(v["specialite"]):
		return p * float(c["prix_chez_eux"])
	return p * float(c["prix_cherche"]) if id == cherche(v) else p


func cherche(v: Dictionary) -> String:
	var c: Dictionary = conf()["commerce"]["cherche"]
	return str(c.get(v.get("pays", "autre"), c["autre"]))


func emportables() -> Array:
	return conf()["commerce"]["emporte"].filter(func(id): return id == "vivres" or Etat.cite["stock"].has(id))


func en_reserve(id: String) -> int:
	return int(Etat.cite["vivres"]) if id == "vivres" else int(cite.stock(id))


## Ce qu'on peut leur demander : ce qu'ils font de mieux, puis les métaux.
func demandables(v: Dictionary) -> Array:
	var res := [str(v["specialite"])]
	for r in conf()["commerce"]["retours"]:
		if not r["id"] in res and (not r.has("technologie") or diplo._maitrisee(r["technologie"])):
			res.append(str(r["id"]))
	return res


func chars_max(par := "route") -> int:
	return maxi(1, porteurs[par].nombre_max())


## {"emporte", "n", "rapporte", "m"} : n unités contre m.
func marche(cle: String, o: Dictionary) -> Dictionary:
	var v: Dictionary = diplo.voisin(cle)
	var id := str(o["emporte"])
	var n := mini(en_reserve(id), porteurs[o.get("par", "route")].charge(int(o["chars"])))
	if Etat.creatif:
		n = porteurs[o.get("par", "route")].charge(int(o["chars"]))
	return {"emporte": id, "n": n, "rapporte": str(o["rapporte"]), "m": int(n * prix(v, id) / valeur(str(o["rapporte"])))}


func en_voyage() -> Array:
	return envois().filter(func(x): return x["id"] == "caravane" and not x.get("vient", false))


## Pourquoi aucune caravane ne peut partir vers eux, ou "" ; sans compter le chemin.
func refus_marche(cle: String) -> String:
	var t: Dictionary = conf()["textes"]
	if en_voyage().any(func(x): return x["v"] == cle):
		return str(t["deja"])
	if en_voyage().size() >= int(_selon_savoir(conf()["commerce"]["caravanes_max"])["n"]):
		return str(t["max"])
	return ""


## Le danger de la route, aller et retour, de 0 à 1.
func danger(cle: String, par: String, escorte: int) -> float:
	var c: Dictionary = conf()["embuscade"]
	if Etat.creatif or conf()["moyens"][par].get("sur", false):
		return 0.0
	var p := 2.0 * float(porteurs[par].itineraire(cle)["longueur"]) / 1000.0 * float(c["par_1000_u"])
	if diplo.voisins().values().any(func(v): return v["guerre"]):
		p += float(c["guerre"])
	return minf(float(c["max"]), p) * diplo.terres.routes_sures() / (1.0 + escorte / float(c["escorte"]))


## Complète l'envoi x d'une caravane qui part ; faux si elle ne le peut pas. o : {"par", "emporte",
## "rapporte", "chars", "escorte"}.
func charger(x: Dictionary, o: Dictionary) -> bool:
	var cle := str(x["v"])
	o = {"par": str(o.get("par", "route")), "emporte": str(o.get("emporte", "")), "rapporte": str(o.get("rapporte", "")),
		"chars": clampi(int(o.get("chars", 1)), 1, 99), "escorte": clampi(int(o.get("escorte", 0)), 0, mini(diplo.au_camp(), int(conf()["commerce"]["escorte_max"])))}
	if not o["par"] in moyens(cle) or not o["emporte"] in emportables() or not o["rapporte"] in demandables(diplo.voisin(cle)):
		return false
	o["chars"] = mini(o["chars"], chars_max(o["par"]))
	if refus_marche(cle) != "" or porteurs[o["par"]].refus(cle) != "":
		return false
	var m := marche(cle, o)
	if int(m["m"]) <= 0:
		return false
	if not Etat.creatif:
		if m["emporte"] == "vivres":
			diplo._engranger(-float(m["n"]))
		else:
			Etat.cite["stock"][m["emporte"]] = float(Etat.cite["stock"][m["emporte"]]) - int(m["n"])
	x.merge(voyage(cle, o["par"], {"chars": o["chars"]}), true)
	x.merge({"marche": m, "chars": o["chars"], "escorte": o["escorte"], "attelage": _attelage()})
	var rng: RandomNumberGenerator = diplo._hasard(["embuscade", int(x["k"])])
	if rng.randf() < danger(cle, o["par"], 0):        # l'escorte fait hésiter les brigands, puis les combat
		var c: Dictionary = conf()["embuscade"]
		if rng.randf() < 1.0 / (1.0 + int(o["escorte"]) / float(c["escorte"])):
			x["brigands"] = {"t": float(x["d"]) * (rng.randf_range(0.25, 0.75) + (1.0 if rng.randf() < 0.5 else 0.0)),
				"n": rng.randi_range(int(c["brigands"][0]), int(c["brigands"][1])), "u": rng.randf()}
	_dire("depart", diplo.voisin(cle)["nom"], o["par"])
	Etat.signaler("caravane_partie")
	return true


func _attelage() -> int:
	return conf()["attelages"]["commerce"].find(_selon_savoir(conf()["attelages"]["commerce"]))


# ------------------------------------------------------------------ en chemin
## Avance x de dt ; faux tant qu'il est arrêté (un pont manque, des brigands, le marché chez nous).
func suivre(x: Dictionary, dt: float) -> bool:
	if x.get("attend", false):
		return false
	if float(x.get("halte", 0.0)) > 0.0:
		x["halte"] = float(x["halte"]) - dt
		if float(x["halte"]) <= 0.0 and x.has("assaut"):
			_fin_de_l_assaut(x)
		return false
	if x.has("brigands") and not x.has("assaut") and float(x["t"]) + dt >= float(x["brigands"]["t"]):
		x["assaut"] = true
		x["halte"] = float(conf()["embuscade"]["arret_s"])
		return false
	return true


func _fin_de_l_assaut(x: Dictionary) -> void:
	var b: Dictionary = x["brigands"]
	var gagne: bool = diplo.armee.force(x.get("unites", [])) + porteurs[x["par"]].force(x) >= int(b["n"])
	if porteurs[x["par"]].has_method("apres_l_assaut"):
		porteurs[x["par"]].apres_l_assaut(x, gagne)
	x.erase("assaut")
	x.erase("brigands")
	if gagne:
		_dire("repoussee", null, x["par"])
		return
	var reste: float = 1.0 - diplo._entre(conf()["embuscade"]["perte"], float(b["u"]))
	x["marche"]["n"] = int(int(x["marche"]["n"]) * reste)
	x["marche"]["m"] = int(int(x["marche"]["m"]) * reste)
	_dire("pillee", null, x["par"])


## Arrivée chez eux : le marché se fait au prix convenu au départ.
func vendre(x: Dictionary) -> void:
	var v: Dictionary = diplo.voisin(x["v"])
	diplo._rapprocher(v, float(conf()["commerce"]["relation"]))
	_dire("vendu", v["nom"])


func rentrer(x: Dictionary) -> void:
	var m: Dictionary = x["marche"]
	var nom := str(diplo.voisin(x["v"])["nom"])
	if int(m["m"]) <= 0:
		_dire("rentree_vide", nom, x["par"])
		return
	donner(str(m["rapporte"]), int(m["m"]))
	_dire("rentree", [nom, dite(str(m["rapporte"]), int(m["m"]))], x["par"])
	Etat.signaler("caravane_revenue")


static func dite(id: String, n: int) -> String:
	return Langue.t("%d vivres") % n if id == "vivres" else "%s × %d" % [Donnees.nom_ressource(id), n]


## Aux matières de la cité si elle les compte, sinon à la réserve de la tribu.
func donner(id: String, n: int) -> void:
	if id == "vivres":
		diplo._engranger(n)
	elif Etat.cite["stock"].has(id):
		Etat.cite["stock"][id] = float(Etat.cite["stock"][id]) + n
	else:
		diplo._a_la_reserve({id: n})


# ------------------------------------------------------------------ les caravanes des voisins
## Par où ce voisin peut venir commercer.
func _venues(cle: String) -> Array:
	return porteurs.keys().filter(func(m): return porteurs[m].peut_visiter(cle) if porteurs[m].has_method("peut_visiter") else porteurs[m].peut_venir(cle))


## De temps en temps, un voisin bien disposé charge ses chars, ou un navire, et vient à nous.
func compter() -> void:
	var c: Dictionary = conf()["visites"]
	var e := etat()
	if not diplo._maitrisee(str(conf()["commerce"]["technologie"])):
		return
	if not e.has("visite"):
		e["visite"] = diplo.jour() + float(c["ecart_jours"][0])
	if diplo.jour() < float(e["visite"]):
		return
	var rng: RandomNumberGenerator = diplo._hasard(["visite", diplo._numero()])
	e["visite"] = diplo.jour() + diplo._entre(c["ecart_jours"], rng.randf())
	var prets: Array = diplo.voisins().keys().filter(func(cle):
		var v: Dictionary = diplo.voisin(cle)
		return not v["guerre"] and float(v["relation"]) >= float(c["relation_min"]) and not _venues(cle).is_empty() \
			and not envois().any(func(x): return x["v"] == cle and x.get("vient", false)))
	if prets.is_empty() or Etat.cite["quartiers"].is_empty():
		return
	var qui: String = prets[rng.randi_range(0, prets.size() - 1)]
	var par := _venues(qui)
	faire_venir(qui, rng, par[rng.randi_range(0, par.size() - 1)])


func faire_venir(cle: String, rng: RandomNumberGenerator, par := "route") -> void:
	var c: Dictionary = conf()["visites"]
	var v: Dictionary = diplo.voisin(cle)
	var chars := rng.randi_range(int(c["charges"][0]), int(c["charges"][1]))
	var veut := cherche(v)
	if not veut in emportables() or veut == str(v["specialite"]):
		veut = "bois" if str(v["specialite"]) != "bois" else "vivres"
	var n := charge(chars)
	if par != "route":
		chars = 1
		n = porteurs[par].charge_de_visite()
	var donne := maxi(1, int(n * valeur(veut) * float(c["rabais"]) / valeur(str(v["specialite"]))))
	var x := {"id": "caravane", "k": diplo._numero(), "v": cle, "t": 0.0, "vient": true, "chars": chars, "escorte": 2, "attelage": _attelage(),
		"marche": {"emporte": veut, "n": n, "rapporte": str(v["specialite"]), "m": donne}}
	x.merge(voyage(cle, par, {"vient": true}))
	envois().append(x)
	_dire("visite", v["nom"], par)
	diplo.change.emit()


## Leur caravane est devant notre feu : elle propose son marché et attend la réponse.
func proposer(x: Dictionary) -> void:
	x["halte"] = float(conf()["visites"]["sejour_s"])
	x["sejour"] = true
	if not etat()["demande"].is_empty():
		return
	etat()["demande"] = {"id": "marche", "v": x["v"], "k": x["k"], "n": 0, "prend": x["marche"]["emporte"], "pn": x["marche"]["n"],
		"donne": x["marche"]["rapporte"], "dn": x["marche"]["m"], "fin": diplo.jour() + float(conf()["visites"]["sejour_s"]) / diplo._jour_s()}
	_dire("arrivee", diplo.voisin(x["v"])["nom"], x["par"])


func conclure(d: Dictionary, oui: bool) -> void:
	var c: Dictionary = conf()["visites"]
	if oui:
		if not Etat.creatif:
			if d["prend"] == "vivres":
				diplo._engranger(-float(d["pn"]))
			else:
				Etat.cite["stock"][d["prend"]] = float(Etat.cite["stock"][d["prend"]]) - int(d["pn"])
		donner(str(d["donne"]), int(d["dn"]))
	diplo._rapprocher(diplo.voisin(d["v"]), float(c["oui" if oui else "non"]))
	for x in envois():
		if int(x["k"]) == int(d["k"]):
			x["halte"] = 3.0               # le temps de recharger


func peut_conclure(d: Dictionary) -> bool:
	return Etat.creatif or en_reserve(str(d["prend"])) >= int(d["pn"])


# ------------------------------------------------------------------ la guerre
## Par où arrive leur troupe : les derniers points de la route, à cette distance du feu au moins.
func arrivee(cle: String, loin: float, par := "route") -> Vector2:
	for p in porteurs[par].itineraire(cle)["pts"]:
		if p.distance_to(cite.centre()) >= loin:
			return p
	return _lieu(cle)
