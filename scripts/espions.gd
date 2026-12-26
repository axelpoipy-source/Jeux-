class_name Espions
extends RefCounted
## Espions et contre-espions (Axel, 25/12). Réglages : data/espionnage.json.
## Le nôtre vit chez un voisin : v["espion"] = {"depuis" jour, "pense" jour, "geste", "fin" jour, "double"} ; il y
## voit tout, prévient d'une attaque, brûle un grenier ou gagne une porte (v["livree"], jusqu'à ce jour-là).
## Il tient un journal : etat()["journal"] = [{"v", "j" jour, "bats" {id: nombre}} ou {"v", "j", "n", "gens" {sorte:
## nombre}}] ; les bâtiments trouvés, v["trouves"] = [[x, y]], paraissent dans le brouillard de guerre, les hommes jamais.
## Le leur rôde chez nous : etat()["intrus"] = {"v", "k", "t" jours, "agit" jours, "dit"} ; on le touche en ville
## (scripts/intrus.gd), ou le guet le trouve (etat()["guet"]) ; pris, il attend dans etat()["prisonnier"] = {"v", "k", "fin"}.

const Intrus := preload("res://scripts/intrus.gd")

var diplo: Node
var figure: Node2D = null                      # l'inconnu qu'on voit en ville


func _init(d: Node) -> void:
	diplo = d


static func conf() -> Dictionary:
	return Donnees.espionnage


static func geste(id: String) -> Dictionary:
	return Campagne._parmi(conf()["chez_eux"]["gestes"], id)


static func choix(id: String) -> Dictionary:
	return Campagne._parmi(conf()["prisonnier"]["choix"], id)


func _dire(cle: String, valeurs = null) -> void:
	var m := str(conf()["messages"][cle])
	diplo.cite.prevenir(m if valeurs == null else Donnees.phrase(m, valeurs))


func _de(v: Dictionary, table: Dictionary) -> float:
	return float(table.get(v.get("temperament", ""), 0.1))


func intrus() -> Dictionary:
	return diplo.etat().get("intrus", {})


func prisonnier() -> Dictionary:
	return diplo.etat().get("prisonnier", {})


func guet() -> int:
	return int(diplo.etat().get("guet", 0))


# ------------------------------------------------------------------ le temps
func compter(dj: float) -> void:
	for cle in diplo.voisins():
		if diplo.voisin(cle).has("espion"):
			_vivre_la_bas(cle)
	_veiller(dj)
	_montrer()


# ------------------------------------------------------------------ le nôtre, chez eux
## Il arrive avec ses ballots de marchand.
func installer(cle: String) -> void:
	var v: Dictionary = diplo.voisin(cle)
	v["espion"] = {"depuis": diplo.jour(), "pense": diplo.jour(), "geste": "", "fin": 0.0, "double": false}
	_dire("installe", v["nom"])
	_noter(cle)


## Chance par jour qu'on le découvre.
func risque(v: Dictionary) -> float:
	var c: Dictionary = conf()["chez_eux"]
	if Etat.creatif:
		return 0.0
	var r := _de(v, c["risque_jour"])
	if diplo.jour() - float(v.get("mefiant", -1.0e6)) < float(c["mefiance_jours"]):
		r *= float(c["mefiance"])
	return r * (float(c["retourne"]) if v.get("espion", {}).get("double", false) else 1.0)


func chance(v: Dictionary, id: String) -> float:
	return clampf(float(geste(id).get("chance", 1.0)) * float(conf()["chez_eux"]["chance_selon"].get(v.get("temperament", ""), 1.0)) * (1.2 if v.get("espion", {}).get("double", false) else 1.0), 0.05, 0.95)


func porte_livree(v: Dictionary) -> bool:
	return diplo.jour() < float(v.get("livree", -1.0))


## Pourquoi il ne peut pas le faire, ou "".
func refus(v: Dictionary, id: String) -> String:
	var t: Dictionary = conf()["textes"]
	if id == "rappel":
		return ""
	if v["espion"]["geste"] != "":
		return str(t["occupe"])
	if geste(id).get("mur", false):
		return str(t["sans_rempart"]) if not v.get("mur", false) else str(t["deja_ouverte"]) if porte_livree(v) else ""
	return str(t["deja_brule"]) if diplo.guerre.affame(v) >= float(Campagne.conf()["escarmouche"]["faim_max"]) - 0.02 else ""


func _vivre_la_bas(cle: String) -> void:
	var v: Dictionary = diplo.voisin(cle)
	var e: Dictionary = v["espion"]
	var c: Dictionary = conf()["chez_eux"]
	if diplo.jour() - float(e["pense"]) >= float(c["pas_jours"]):
		e["pense"] = diplo.jour()
		if diplo._hasard(["espion", cle, roundi(diplo.jour() * 100.0)]).randf() < risque(v) * float(c["pas_jours"]):
			_perdre(v)
			return
		_noter(cle)
	if e["geste"] == "" or diplo.jour() < float(e["fin"]):
		return
	var id := str(e["geste"])
	e["geste"] = ""
	if diplo._hasard(["geste", cle, id, roundi(diplo.jour() * 100.0)]).randf() >= chance(v, id):
		_perdre(v)
		return
	var g := geste(id)
	if id == "grenier":
		v["affame"] = minf(float(Campagne.conf()["escarmouche"]["faim_max"]), diplo.guerre.affame(v) + float(g["faim"]))
		v["affame_j"] = diplo.jour()
		v["perdus"] = minf(float(v["guerriers_max"]) - 1.0, float(v["perdus"]) + float(v["guerriers_max"]) * float(g["perdus"]))
	else:
		v["livree"] = diplo.jour() + float(g["dure_jours"])
		var s: Dictionary = diplo.guerre.siege()
		if not s.is_empty() and s["v"] == cle and not s.get("scene", {}).get("joint", false):
			s["siege"]["trahi"] = true
	_dire(id, v["nom"])
	diplo.change.emit()


## Ce qu'il voit en se promenant : quelques bâtiments de plus, et de temps en temps les hommes en armes.
func _noter(cle: String) -> void:
	var v: Dictionary = diplo.voisin(cle)
	var c: Dictionary = conf()["journal"]
	var trouves: Array = v.get("trouves", [])
	var reste: Array = diplo.cite.carte.vivant.plan(cle).filter(func(b): return not _trouve(trouves, b[1]))
	var rng: RandomNumberGenerator = diplo._hasard(["journal", cle, roundi(diplo.jour() * 100.0)])
	var bats := {}
	for i in mini(int(c["batiments"]), reste.size()):
		var b: Array = reste.pop_at(rng.randi_range(0, reste.size() - 1))
		trouves.append([b[1].x, b[1].y])
		bats[b[0]] = int(bats.get(b[0], 0)) + 1
	v["trouves"] = trouves
	if not bats.is_empty():
		_ecrire({"v": cle, "j": diplo.jour(), "bats": bats})
	if diplo.jour() - float(v.get("compte_j", -1.0e6)) < float(c["compte_jours"]):
		return
	v["compte_j"] = diplo.jour()
	var n: int = diplo.guerriers(v)
	var gens := {}
	for g in diplo.guerriers_de(v, n, 1.0, rng):
		gens[g[0]["ty"]] = int(gens.get(g[0]["ty"], 0)) + 1
	_ecrire({"v": cle, "j": diplo.jour(), "n": n, "gens": gens})


func _ecrire(ligne: Dictionary) -> void:
	var e: Dictionary = diplo.etat()
	e["journal"] = ([ligne] + e.get("journal", [])).slice(0, int(conf()["journal"]["lignes"]))


static func _trouve(trouves: Array, p: Vector2) -> bool:
	return trouves.any(func(q): return absf(float(q[0]) - p.x) < 4.0 and absf(float(q[1]) - p.y) < 4.0)


## Les notes sur un voisin, ou toutes ; la dernière d'abord.
func journal(cle := "") -> Array:
	return diplo.etat().get("journal", []).filter(func(l): return cle == "" or l["v"] == cle)


## La place des bâtiments qu'il a trouvés chez eux (scripts/brouillard.gd).
func places_connues(cle: String) -> Array:
	var trouves: Array = diplo.voisin(cle).get("trouves", [])
	if trouves.is_empty():
		return []
	return diplo.cite.carte.vivant.plan(cle).filter(func(b): return _trouve(trouves, b[1])).map(func(b): return b[2])


func _perdre(v: Dictionary) -> void:
	v.erase("espion")
	v["mefiant"] = diplo.jour()
	diplo._rapprocher(v, float(conf()["chez_eux"]["relation"]))
	_dire("pris_la_bas", v["nom"])
	diplo.change.emit()


## Ils marchent sur nous : notre espion a fait partir un coureur avant eux.
func avertir(a: Dictionary) -> void:
	var v: Dictionary = diplo.voisin(a["v"])
	if v.has("espion"):
		a["t"] = float(a["t"]) - float(conf()["chez_eux"]["avance_s"])
		_dire("averti", v["nom"])
	var plus := 1.0
	if v.get("renseigne", false):
		plus += float(conf()["chez_nous"]["compte"])
	if v.get("leurre", false):
		plus -= float(choix("retourner")["leurre"])
	v.erase("renseigne")
	v.erase("leurre")
	a["n"] = maxi(int(Donnees.diplomatie["attaque"]["force_min"]), roundi(int(a["n"]) * plus))


# ------------------------------------------------------------------ le leur, chez nous
func _veiller(dj: float) -> void:
	var e: Dictionary = diplo.etat()
	var c: Dictionary = conf()["chez_nous"]
	if Etat.creatif:
		e.erase("intrus")
		e.erase("prisonnier")
		return
	if guet() > 0:
		diplo._engranger(-guet() * float(conf()["guet"]["rations_jour"]) * dj)
	if not prisonnier().is_empty() and diplo.jour() >= float(prisonnier()["fin"]):
		_dire("enfui", diplo.voisin(prisonnier()["v"]).get("nom", ""))
		e["prisonnier"] = {}
		diplo.change.emit()
	if not e.has("prochain_intrus"):
		e["prochain_intrus"] = diplo.jour() + float(c["ecart_jours"][0])
	var i := intrus()
	if i.is_empty():
		if diplo.jour() >= float(e["prochain_intrus"]):
			_venir()
		return
	i["t"] = float(i["t"]) + dj
	if not i["dit"] and float(i["t"]) >= float(c["rumeur_jours"]):
		i["dit"] = true
		_dire("rumeur")
		diplo.change.emit()
	var rng: RandomNumberGenerator = diplo._hasard(["guet", int(i["k"]), roundi(float(i["t"]) * 360.0)])
	var yeux: float = guet() + diplo.tours().size() * float(Donnees.combat["tours"]["guet"])      # du haut d'une tour, on voit rôder
	if i["dit"] and yeux > 0.0 and rng.randf() < yeux * float(conf()["guet"]["trouve_jour"]) * dj:
		_prendre("guet")
	elif float(i["t"]) >= float(i["agit"]):
		_agir(i)


## Ceux qui nous espionneraient : en guerre, ou froids.
func curieux() -> Array:
	return diplo.voisins().keys().filter(func(cle):
		var v: Dictionary = diplo.voisin(cle)
		return not v["alliance"] and not v["vassal"] and (v["guerre"] or float(v["relation"]) <= float(conf()["chez_nous"]["relation_max"])))


func _venir() -> void:
	var c: Dictionary = conf()["chez_nous"]
	var e: Dictionary = diplo.etat()
	var k: int = diplo._numero()
	var rng: RandomNumberGenerator = diplo._hasard(["intrus", k])
	e["prochain_intrus"] = diplo.jour() + diplo._entre(c["ecart_jours"], rng.randf())
	var qui := curieux()
	if qui.is_empty() or not prisonnier().is_empty() or not diplo._maitrisee(str(c["technologie"])) or diplo.cite.population() < int(c["habitants_min"]) \
			or not diplo.cite.perils.actif().is_empty():
		return
	e["intrus"] = {"v": qui[rng.randi_range(0, qui.size() - 1)], "k": k, "t": 0.0, "agit": diplo._entre(c["agit_jours"], rng.randf()), "dit": false}


func _agir(i: Dictionary) -> void:
	var c: Dictionary = conf()["chez_nous"]
	var v: Dictionary = diplo.voisin(i["v"])
	diplo.etat()["intrus"] = {}
	if diplo._hasard(["agit", int(i["k"])]).randf() < 0.5:
		_dire("vol", [v["nom"], diplo._engranger(-float(Etat.cite["vivres"]) * float(c["vol"]))])
	else:
		v["renseigne"] = true
		_dire("compte", v["nom"])
	diplo.change.emit()


func _prendre(message: String) -> void:
	var i := intrus()
	diplo.etat()["intrus"] = {}
	diplo.etat()["prisonnier"] = {"v": i["v"], "k": i["k"], "fin": diplo.jour() + float(conf()["prisonnier"]["attente_jours"])}
	_dire(message, diplo.voisin(i["v"])["nom"])
	diplo.change.emit()


## Toucher l'inconnu dans la rue : il est pris.
func toucher(p: Vector2) -> bool:
	if intrus().is_empty() or not is_instance_valid(figure):
		return false
	var r := float(conf()["chez_nous"]["toucher_u"])
	if not Rect2(figure.position + Vector2(-r * 0.7, -r * 1.9), Vector2(r * 1.4, r * 2.2)).has_point(p):
		return false
	return diplo.agir(str(intrus()["v"]), "espion:arreter")


func _montrer() -> void:
	var la := not intrus().is_empty()
	if la and not is_instance_valid(figure):
		figure = Intrus.new()
		diplo.cite.carte.objets.add_child(figure)
		figure.arriver(diplo.cite, self)
	elif not la and is_instance_valid(figure):
		figure.partir()
		figure = null


## Le regard se pose sur lui.
func aller_voir() -> void:
	var partie: Node = diplo.partie
	if not is_instance_valid(figure):
		return
	partie.hud.fermer_panneau()
	if partie.vue_haute:
		partie.deplacer_regard(figure.position - partie.monde.regard, true)


# ------------------------------------------------------------------ les ordres du joueur
func rancon(v: Dictionary) -> int:
	var c := choix("rancon")
	return mini(int(c["rations_max"]), roundi(float(v["habitants"]) * float(c["par_habitant"])))


## quoi : un geste de notre espion, « arreter », un choix pour le prisonnier, ou « guet » (n veilleurs).
func ordonner(cle: String, quoi: String, n := 0) -> bool:
	var v: Dictionary = diplo.voisin(cle)
	if quoi == "guet":
		if not diplo._maitrisee(str(conf()["guet"]["technologie"])):
			return false
		diplo.etat()["guet"] = clampi(n, 0, int(conf()["guet"]["max"]))
	elif v.is_empty():
		return false
	elif quoi == "arreter":
		if intrus().get("v", "") != cle:
			return false
		_prendre("arrete")
		return true
	elif conf()["prisonnier"]["choix"].any(func(x): return x["id"] == quoi):
		if prisonnier().get("v", "") != cle:
			return false
		_decider(v, quoi)
	elif v.has("espion") and conf()["chez_eux"]["gestes"].any(func(x): return x["id"] == quoi) and refus(v, quoi) == "":
		if quoi == "rappel":
			v.erase("espion")
			_dire("revenu", v["nom"])
		else:
			v["espion"]["geste"] = quoi
			v["espion"]["fin"] = diplo.jour() + float(geste(quoi)["prepare_jours"])
	else:
		return false
	diplo.change.emit()
	return true


func _decider(v: Dictionary, quoi: String) -> void:
	var p := prisonnier()
	var c := choix(quoi)
	diplo.etat()["prisonnier"] = {}
	diplo._rapprocher(v, float(c.get("relation", 0.0)))
	match quoi:
		"rancon":
			_dire("rancon", [v["nom"], diplo._engranger(float(rancon(v)))])
		"retourner":
			if diplo._hasard(["retourner", int(p["k"])]).randf() >= float(c["chance"]):
				_dire("retourner_non", v["nom"])
				return
			v["leurre"] = true
			v["espion"] = {"depuis": diplo.jour(), "pense": diplo.jour(), "geste": "", "fin": 0.0, "double": true}
			_dire("retourner", v["nom"])
		_:
			_dire(quoi, v["nom"])
