extends SceneTree
## La bataille rangée et la tenue de l'armée (data/bataille.json, demande d'Axel du 25/12) : les troupes se rangent,
## les ordres comptent, la même graine rejoue la même bataille, et l'armée a un moral, un métier et des blessés.
## Usage : godot --headless --path . -s tests/test_bataille.gd

const PAS := 1.0 / 360.0
const Aide := preload("res://tests/aide_cite.gd")

var B: GDScript
var Ar: GDScript
var _partie: Node
var _ok := true


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_bataille_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred()


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func images(n: int) -> void:
	for i in n:
		await process_frame


func _gens(n: int) -> Dictionary:
	var l := n * 6 / 10
	var e := n * 2 / 10
	return {"lance": {"n": l, "f": float(l), "b": l * 0.8}, "epee": {"n": e, "f": float(e), "b": e * 0.8}, "arc": {"n": n - l - e, "f": float(n - l - e), "b": 0.0}}


func _une(k: int, n: int, m: int, ruse := "") -> Dictionary:
	var b: Dictionary = B.nouvelle(k)
	B.ranger(b["camps"][0], _gens(n), 62.0)
	b["camps"][0]["metier"] = 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = k * 77
	B.ranger_l_ennemi(b, m, 1.0, ["marchand", "prudent", "fier", "guerrier"][k % 4], true, rng)
	if ruse == "detour":
		for x in b["camps"][0]["corps"]:
			if x["type"] == "epee":
				B.placer(b, x, 0)
				B.commander(b, x, "contourner")
	return b


func _victoires(n: int, m: int, ruse := "") -> int:
	var v := 0
	for k in 40:
		var b := _une(k, n, m, ruse)
		B.jouer(b)
		v += 1 if b["issue"] == "gagne" else 0
	return v


func _regles() -> void:
	# --- se ranger
	var b := _une(3, 40, 40)
	var nous: Array = b["camps"][0]["corps"]
	verifier(nous.size() <= 6 and nous.reduce(func(s, x): return s + int(x["n0"]), 0) == 40, "quarante hommes en %d corps" % nous.size())
	verifier(nous.all(func(x): return (int(x["ou"]) == 3) == (x["type"] == "arc")), "les archers derrière, les autres devant")
	for t in [[1], [5], [300]]:
		var c := _une(1, t[0], t[0])
		B.jouer(c)
		verifier(c["issue"] in ["gagne", "perdu"] and float(c["t"]) <= float(B.conf()["combat"]["duree_s"]), "%d contre %d : finie en %d s" % [t[0], t[0], c["t"]])
	var arc: Dictionary = nous.filter(func(x): return x["type"] == "arc")[0]
	verifier(B.refus(b, arc, "contourner") == "detour_centre" and not B.commander(b, arc, "contourner"), "on ne contourne que depuis une aile")
	b["eau"] = [true, false]
	var l: Dictionary = nous[0]
	B.placer(b, l, 0)
	verifier(B.refus(b, l, "contourner") == "detour_eau" and B.placer(b, l, 2) and B.commander(b, l, "contourner"), "l'eau ferme une aile, l'autre reste libre")
	B.ranger(b["camps"][0], _gens(44), 62.0)
	l = B.corps(b, l["id"])
	verifier(int(l["ou"]) == 2 and l["ordre"] == "contourner", "une recrue de plus ne défait pas ce qu'on a rangé")
	verifier(B.peut_former(b["camps"][0], "mur"), "assez de boucliers pour le mur")
	for x in b["camps"][0]["corps"]:
		x["b"] = 0.0
	verifier(not B.peut_former(b["camps"][0], "mur"), "sans boucliers, pas de mur")
	# --- la même graine, la même bataille, même sauvée au milieu
	var c := _une(11, 30, 30)
	var d := _une(11, 30, 30)
	B.jouer(c, 20.0)
	d = JSON.parse_string(JSON.stringify(d))
	B.jouer(d, 9.0)
	d = JSON.parse_string(JSON.stringify(d))
	B.jouer(d, 20.0)
	verifier(JSON.stringify(c["camps"][1]["corps"].map(func(x): return snappedf(x["n"], 0.001))) == JSON.stringify(d["camps"][1]["corps"].map(func(x): return snappedf(x["n"], 0.001))), "sauvée et rouverte, elle continue pareil")
	# --- les choix comptent
	var passif := _victoires(40, 40)
	var ruse := _victoires(40, 40, "detour")
	verifier(passif >= 14 and passif <= 32, "à forces égales, sans rien ordonner : %d victoires sur 40" % passif)
	verifier(ruse >= passif + 5, "en contournant : %d sur 40" % ruse)
	verifier(_victoires(24, 40) <= 4 and _victoires(64, 40) >= 36, "le nombre compte toujours")
	var tombes := 0.0
	for k in 20:
		var e := _une(k, 40, 40)
		B.jouer(e)
		tombes += B.tombes(e["camps"][0]) / 40.0 / 20.0
	verifier(tombes > 0.08 and tombes < 0.3, "une bataille égale coûte %d %% des hommes" % roundi(tombes * 100))
	# --- la retraite
	var r := _une(5, 30, 60)
	verifier(not B.commander_tous(r, "retraite", true), "pas de retraite avant le combat")
	B.jouer(r, 8.0)
	verifier(not B.commander_tous(r, "retraite", false) and B.commander_tous(r, "retraite", true) and r["issue"] == "perdu" and B.tombes(r["camps"][0]) <= 5, "battre en retraite sauve l'armée (%d tombés)" % B.tombes(r["camps"][0]))


func _jouer() -> void:
	B = load("res://scripts/bataille.gd")
	Ar = load("res://scripts/armee.gd")
	_regles()
	await images(5)
	var etat := root.get_node("Etat")
	var tech := root.get_node("Technologies")
	await _partie.nouvelle_partie(7)
	await images(5)
	for id in ["agriculture", "poterie", "bronze", "lance_bronze", "armee", "traites"]:
		tech.etats[id]["etat"] = "maitrisee"
	var cite: Node = _partie.monde.cite
	etat.gestion_tribu = true
	etat.temps_jeu = 360.0 * 60.0
	_partie.monde.placer_objet("feu_tribu", (_partie.humain.position + Vector2(40, 0)).round())
	_partie.monde.vivant._eveiller(0.0)
	cite.set_process(false)
	cite.fonder()
	Aide.tracer(cite, "maisons", Aide.site(cite, "maisons", Vector2(330, 190), [100, 900]))
	for l in cite.lots():
		l["r"] = cite._mieux(l)
		cite._indexer(l)
	cite._apres_changement(-1)
	etat.cite["population"] = 240.0
	etat.cite["vivres"] = 1400.0
	_partie.monde.placer_objet("caserne", (cite.centre() + Vector2(0, 150)).round())
	cite.fixer("soldat", 24)
	cite._memo.clear()
	await _armee(etat, cite)
	await _campagne(etat, cite)
	print("RÉUSSI" if _ok else "ÉCHEC")
	quit(0 if _ok else 1)


## Tenir une armée : on mange, on s'exerce, on festoie, on a faim.
func _armee(etat: Node, cite: Node) -> void:
	var d: Node = cite.diplomatie
	var ar: RefCounted = d.armee
	var e: Dictionary = d.etat()
	e["initiative"] = 1.0e6
	e["visite"] = 1.0e6
	e["soldats"] = 24.0
	etat.reserve["lance_bronze"] = 14
	etat.reserve["epee_bronze"] = 6
	etat.reserve["arc"] = 4
	etat.reserve["fleche"] = 60
	etat.reserve["bouclier"] = 24
	ar.accorder()
	ar.equiper(ar.unites()[-1]["k"], "arme", "arc")
	ar.equiper(0, "tout", "mieux")
	var g: Dictionary = Ar.gens(ar.unites())
	verifier(g["epee"]["n"] == 6 and g["arc"]["n"] == 4 and g["lance"]["n"] == 14 and g["arc"]["b"] == 0.0, "les armes font les troupes : " + str(g))
	var somme: float = g.values().reduce(func(s, x): return s + x["f"], 0.0)
	verifier(absf(somme - ar.force(ar.unites())) < 0.05, "et leur force est celle de leur équipement")
	verifier(ar.rations() == 12.0, "vingt-quatre soldats mangent 12 rations de plus")
	verifier(ar.gerer("exercices") and ar.rations() > 12.0, "à l'exercice, davantage")
	for i in 360:
		d.compter(PAS)
	verifier(ar.metier() > 0.3 and ar.metier() < 0.4, "un jour d'exercices leur apprend le métier (%.2f)" % ar.metier())
	var m: float = ar.metier()
	ar.accueillir(12, 24)
	verifier(absf(ar.metier() - m / 2.0) < 0.001, "des recrues, et l'expérience se partage")
	var avant: float = ar.moral()
	var vivres := float(etat.cite["vivres"])
	verifier(ar.gerer("festin") and ar.moral() > avant + 10.0 and float(etat.cite["vivres"]) < vivres, "un festin remonte le moral et vide les greniers")
	verifier(ar.refus_du_festin() == "deja" and not ar.gerer("festin"), "mais pas deux de suite")
	ar.gerer("exercices")
	etat.cite["vivres"] = 0.0
	avant = ar.moral()
	for i in 180:
		d.compter(PAS)
	verifier(ar.moral() < avant - 10.0, "greniers vides, le moral s'effondre")
	etat.cite["vivres"] = 1400.0
	e["moral"] = 60.0
	var pop := float(etat.cite["population"])
	var n: int = d.soldats()
	var b: int = d._tomber(6, ar.unites(), true)
	verifier(b == 3 and d.soldats() == n - 6 and float(etat.cite["population"]) == pop - 3 and ar.blesses() == 3, "de six tombés, trois ne sont que blessés")
	cite.fixer("soldat", d.soldats())
	for i in 560:
		d.compter(PAS)
	verifier(ar.blesses() == 0, "et ils guérissent")
	cite.fixer("soldat", 24)
	e["soldats"] = 24.0
	ar.accorder()
	# --- les anciens : un rang se gagne au feu, se garde, et se voit
	verifier(ar.unites().all(func(u): return Ar.grades(u) == 0), "personne n'a encore de rang")
	ar._servir(ar.unites(), "bouclier")          # les archers rendent les boucliers des tombés
	var seche: float = ar.force(ar.unites())
	for i in 6:
		ar.apres_bataille(true, false, ar.unites())
	var montes: int = ar.unites().reduce(func(s, u): return s + Ar.grades(u), 0)
	verifier(montes >= 20 and Ar.hommes(ar.unites()) == 24 and ar.force(ar.unites()) > seche + 1.0, "six victoires font des anciens (%d sur 24)" % montes)
	verifier(ar.unites().any(func(u): return u.has("surnom") and ar.nom(u) == u["surnom"]), "une escouade de vétérans porte un nom")
	g = Ar.gens(ar.unites())
	somme = g.values().reduce(func(s, x): return s + x["f"], 0.0)
	verifier(absf(somme - ar.force(ar.unites())) < 0.05, "leur force compte aussi au loin")
	var un: Dictionary = ar.tenues(1)[0]
	verifier(int(un["rang"]) >= 2 and un["cran"] > 0.0 and d.soldat_de(un, 1.0)["v"] > 1.0 and d.soldat_de(un, 1.0)["h"]["panache"] != "", "le premier rang tient mieux, et cela se voit")
	verifier(ar.instructeurs() > 0.5, "ils apprennent leur métier aux jeunes")
	var partis := {"n": 9, "unites": ar.partir(9)}
	verifier(partis["unites"].reduce(func(s, u): return s + Ar.grades(u), 0) + ar.unites().reduce(func(s, u): return s + Ar.grades(u), 0) == montes, "en partant, ils emportent leur rang")
	ar.rentrer(partis)
	verifier(ar.unites().reduce(func(s, u): return s + Ar.grades(u), 0) == montes and Ar.hommes(ar.unites()) == 24, "et le rapportent")
	d._tomber(8, ar.unites(), true)
	var restent: int = ar.unites().reduce(func(s, u): return s + Ar.grades(u), 0)
	for x in e["blesses"]:
		x["jour"] = 0.0
	cite.fixer("soldat", 24)
	ar._tenir(0.0)
	ar.accorder()
	verifier(ar.unites().reduce(func(s, u): return s + Ar.grades(u), 0) > restent and not e.has("revenus"), "guéris, ils retrouvent leur rang")
	for u in ar.unites():                     # la suite du test part d'une armée neuve
		u.erase("rg")
		u.erase("surnom")
	e["soldats"] = 24.0
	ar.accorder()


## Loin d'ici : l'armée arrive, se range, attend tes ordres (devant la cité : tests/test_bataille_reelle.gd).
func _campagne(_etat: Node, cite: Node) -> void:
	var d: Node = cite.diplomatie
	var cle := ""
	while cle == "":                       # un voisin qu'une route au sec relie
		d.etat()["messager"] = 0.0
		d.compter(PAS)
		for x in d.voisins():
			if cle == "" and load("res://tests/aide_caravanes.gd").ouvrir_la_route(_partie, x) >= 0:
				cle = x
	var v: Dictionary = d.voisin(cle)
	v.merge({"relation": -80.0, "guerre": true, "treve": 0.0, "perdus": 0.0, "guerriers_max": 60}, true)
	v.merge({"treve": 0.0, "perdus": 0.0, "guerriers_max": 12, "mur": false}, true)
	d.etat()["moral"] = 60.0
	verifier(d.agir(cle, "piller", d.au_camp()), "l'armée part " + d.refus(cle, "piller"))
	var x: Dictionary = d.campagne()
	for i in 200:
		d.compter(PAS)
		if x.has("bat"):
			break
	verifier(x.has("bat") and d.batailles()[0]["cle"] == "campagne" and float(x["bat"]["t"]) == 0.0, "arrivée, elle se range et attend tes ordres")
	verifier(d.diriger("campagne", "", "go"), "on peut attaquer tout de suite")
	for i in 5:
		d.compter(PAS)
	verifier(float(x["bat"]["t"]) >= 3.0 and d.diriger("campagne", "*", "retraite"), "et renoncer")
	d.compter(PAS)
	verifier(d.batailles().is_empty() and x.has("fait") and int(x["n"]) > 0 and not x.has("pris"), "les hommes rentrent, sans butin")
