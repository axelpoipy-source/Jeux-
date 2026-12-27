extends SceneTree
## La vie de la tribu s'use et se soigne, et rien de bâti ni de fabriqué n'est inutile (remarques d'Axel
## validées le 24/12) : usure du jour, monuments, maison meublée, trou d'eau devenu puits, séchoir devenu
## fumoir, racloir du tanneur, balance, hameçon, ateliers de la cité et ce qui aide la cité.
## Usage : godot --headless --path . -s tests/test_confort.gd

const Aide := preload("res://tests/aide_cite.gd")
var E: Node
var T: Node
var D: Node
var _echecs := 0


func verifier(ok: bool, quoi: String) -> void:
	print(("ok " if ok else "ÉCHEC ") + quoi)
	if not ok:
		_echecs += 1


func images(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_confort_test.json"
	E.effacer_sauvegarde()
	_jouer.call_deferred()


## L'état où la tribu se tient après trente jours comblés, avec ce bien-être.
func _palier(membres: int, bien_etre: int) -> float:
	while E.membres.size() < membres:
		E.membres.append(E.membres[0].duplicate(true))
	while E.membres.size() > membres:
		E.membres.pop_back()
	E.etat_tribu = 70.0
	for i in 30:
		E.eau_accessible = true
		E.camp_effets = {"places": 40, "bonus_etat_jour": bien_etre, "eau_potable": true, "protection": {"froid": 5, "chaleur": 5}}
		E.ajouter({"viande_sechee": 40})
		E._bilan_journalier()
	return E.etat_tribu


func _jouer() -> void:
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	await images(5)
	await p.nouvelle_partie(20)
	await images(5)
	var k: Node = p.monde
	var h: Node2D = p.humain
	for i in 60:
		if k.libre(h.position + Vector2(60, 0), 12.0):
			break
		h.position += Vector2(24, 0)
	k.placer_objet("feu_tribu", h.position + Vector2(40, 0))
	E.gestion_tribu = true

	# --- l'usure du jour
	E.set_process(false)
	p.camp.set_process(false)
	var seul := _palier(1, 0)
	var dix := _palier(10, 0)
	var soigne := _palier(10, 22)
	verifier(seul > 75.0 and seul < 95.0, "seul et comblé, l'état se tient haut (%d)" % seul)
	verifier(dix > 25.0 and dix < 60.0, "à dix sans confort, il se tient bien plus bas (%d) mais personne ne meurt" % dix)
	verifier(soigne >= 99.0, "avec monuments, meubles et repas variés, il remonte (%d)" % soigne)
	verifier(E.membres.size() == 10, "l'usure seule ne tue personne")
	E.etat_tribu = 100.0
	E.camp_effets["bonus_etat_jour"] = 0
	E._bilan_journalier()
	verifier("s'use" in E.raison_vie(), "la jauge dit pourquoi elle baisse : « %s »" % E.raison_vie())
	E.creatif = true
	verifier(E.usure_du_jour() == 0.0, "en créatif, rien ne s'use")
	E.creatif = false
	while E.membres.size() > 1:
		E.membres.pop_back()
	p.camp.set_process(true)

	# --- chaque sorte de monument compte une fois
	k.placer_objet("menhir", h.position + Vector2(-80, 60))
	p.camp._maj_effets()
	var un: int = E.camp_effets["bonus_etat_jour"]
	k.placer_objet("menhir", h.position + Vector2(-120, 60))
	p.camp._maj_effets()
	verifier(un == 3 and E.camp_effets["bonus_etat_jour"] == un, "deux menhirs ne valent pas mieux qu'un")

	# --- la tombe, la musique, les jarres (vrais usages, 27/12)
	k.placer_objet("tombe_ocre", h.position + Vector2(-150, 0))
	p.camp._maj_effets()
	verifier(E.camp_effets["bonus_etat_jour"] == un + 1, "une tombe à l'ocre : la tribu se souvient")
	var flute: Node = k.placer_objet("flute_os", h.position + Vector2(-60, 90))
	E.etat_tribu = 50.0
	flute.agir(E.membres[0]["id"])
	verifier(E.etat_tribu == 54.0, "un air de flûte réjouit la tribu (%.1f)" % E.etat_tribu)
	flute.agir(E.membres[0]["id"])
	verifier(E.etat_tribu == 54.0, "mais une seule fois par jour")
	var bu: bool = E.camp_effets["eau_potable"]
	k.placer_objet("jarres_eau", h.position + Vector2(-110, 100))
	p.camp._maj_effets()
	verifier(not bu and E.camp_effets["eau_potable"], "les pots gardent l'eau : on boit au camp")

	# --- la maison meublée
	var maison: Node = k.placer_objet("maison_torchis", h.position + Vector2(140, 90))
	var rang: int = p.interieurs.ouvrir(maison)
	var avant: float = p.interieurs.confort()
	var libre: Vector2 = p.interieurs.proposer(p.camp.recette("poser_table"), k.gen.piece(rang)["centre"] if k.gen.piece(rang).has("centre") else maison.position)
	if not is_nan(libre.x):
		k.placer_objet("table_basse", libre)
	verifier(p.interieurs.confort() == avant + 1.0, "une table chez soi redonne de la vie (%d puis %d)" % [avant, p.interieurs.confort()])
	k.placer_objet("table_basse", h.position + Vector2(-60, -40))
	verifier(p.interieurs.confort() == avant + 1.0, "dehors, elle ne compte pas")

	# --- s'améliorer
	for id in ["trou_eau", "puits", "nasse", "fumage_sechage", "maitrise_feu"]:
		T.etats[id]["etat"] = "maitrisee"
	var puits: Dictionary = p.camp.recette("batir_puits")
	verifier(not p.camp.sur_place(puits), "sans trou d'eau, le puits se pose où l'on veut")
	var trou: Node = k.placer_objet("trou_eau", h.position + Vector2(90, -60))
	p.camp._maj_effets()
	verifier(p.camp.sur_place(puits), "le trou d'eau peut devenir un puits")
	var ou: Vector2 = trou.position
	var chantier: Node = p.camp.poser_chantier(puits, Vector2.ZERO)
	p.camp._maj_effets()
	verifier(chantier.position == ou and E.camp_effets["eau_potable"], "il se creuse au même endroit, et l'on y boit pendant les travaux")
	var ids := func(): return p.camp.recettes().map(func(r): return r["id"])
	verifier("batir_nasse" in ids.call() and not "batir_foyer_pierres" in ids.call(), "la nasse se propose, le foyer de pierres est retiré")
	T.etats["bronze"]["etat"] = "maitrisee"
	verifier(not "batir_nasse" in ids.call(), "au bronze, la nasse ne se propose plus")

	# --- racloir, balance, hameçon
	T.etats["travail_peaux"]["etat"] = "maitrisee"
	var cadre: Node = k.placer_objet("cadre_tanner", h.position + Vector2(20, -90))
	E.ajouter({"peau": 2})
	E.inventaire.erase("racloir")
	verifier(not cadre.transformer(cadre.offres()[0]) and "racloir" in cadre.verifier()["raison"], "sans racloir, pas de cuir : « %s »" % cadre.verifier()["raison"])
	E.ajouter({"racloir": 1})
	verifier(cadre.transformer(cadre.offres()[0]) and E.quantite("cuir") >= 1, "avec un racloir, la peau devient cuir")
	T.etats["commerce_etain"]["etat"] = "maitrisee"
	T.etats["poids_mesures"]["etat"] = "maitrisee"
	var car: Node = k.placer_objet("caravane_marchande_1", h.position + Vector2(-90, -60))
	var juste := func(): return car.offres().any(func(t): return t["entree"].size() == 1 and int(t["entree"].get("peau", 0)) == 2 and t["sortie"].has("cassiterite"))
	verifier(not juste.call(), "sans balance, le marchand garde ses prix")
	E.ajouter({"balance": 1})
	verifier(juste.call(), "la balance au sac, ses prix sont meilleurs")
	var gros: Node = k.placer_objet("poisson_saumon", h.position + Vector2(-20, 90))
	for x in [["hamecon", 6], ["filet", 2]]:
		E.ajouter({x[0]: 1})
		E.equipement.clear()
		E.equiper(x[0])
		verifier(int(gros._recolte()["poisson_cru"]) == x[1], "%s sur un gros poisson : %d" % [x[0], x[1]])

	# --- les ateliers de la cité
	var cite: Node = k.cite
	for id in ["poterie", "tissage", "taille_silex", "briques", "metier_pedales"]:
		T.etats[id]["etat"] = "maitrisee"
	if not cite.existe():
		cite.fonder()
	var tour: Array = cite.quartier("ateliers")["tour"]
	var c: Dictionary = E.cite
	c["lots"] = []
	for i in tour.size():
		c["lots"].append({"k": 900 + i, "q": 1, "t": "ateliers", "r": "", "v": "", "n": 0, "x": 0.0, "y": 0.0})
	verifier(c["lots"].map(cite._mieux) == tour, "les parcelles d'ateliers se partagent les métiers %s" % [c["lots"].map(cite._mieux)])
	for i in tour.size():
		c["lots"][i]["r"] = tour[i]
	cite._memo.clear()
	verifier(cite.fabriques().size() == 5, "cinq sortes d'ateliers au travail")
	c["population"] = 300.0
	c["vivres"] = 2000.0
	for id in ["bois", "argile", "pierre", "herbes", "peau", "laine", "lin"]:
		c["stock"][id] = 150.0
	E.reserve.erase("cuir")
	E.inventaire.erase("cuir")
	for i in 60:
		cite._memo.clear()
		cite._fabriquer(42, 1.0 / 60.0, 200.0)
	verifier(["brique", "pot", "tissu", "outillage", "drap"].all(func(id): return float(c["stock"].get(id, 0.0)) >= 1.0), "en un jour : briques, pots, étoffe, outils, drap %s" % [c["stock"]])
	verifier(int(E.tout_le_stock().get("cuir", 0)) == 3, "et le tanneur apporte du cuir à la réserve (%d)" % int(E.tout_le_stock().get("cuir", 0)))
	verifier(is_equal_approx(float(c["vivres"]), 2000.0) and float(c["stock"]["peau"]) < 148.0, "le cuir se fait avec des peaux, plus avec des vivres (%s)" % c["stock"]["peau"])
	c["stock"]["peau"] = 0.0
	cite._produire({"paysan": 40}, 1.0)
	verifier(float(c["stock"]["peau"]) > 5.0 and not c["stock"].has("hematite"), "les bêtes des paysans donnent les peaux (%s)" % c["stock"]["peau"])
	# les vrais usages (rapport du 27/12) : dès le fer, la forge prend la place de la pierre taillée
	T.etats["fer"]["etat"] = "maitrisee"
	cite._memo.clear()
	var aire: Dictionary = c["lots"].filter(func(l): return l["r"] == "batir_aire_taille")[0]
	verifier(cite._mieux(aire) == "batir_forge" and "batir_aire_taille" in D.cite["chantiers"]["refonte"]["de"], "dès le fer, l'aire de taille se refait en forge, sans hâte")
	c["lots"].append({"k": 990, "q": 1, "t": "ateliers", "r": "", "v": "", "n": 0, "x": 0.0, "y": 0.0})
	verifier(cite._mieux(c["lots"][-1]) != "batir_aire_taille", "on n'ouvre plus d'atelier de pierre")
	c["lots"].pop_back()
	cite._produire({"carrier": 40}, 1.0)
	verifier(float(c["stock"]["hematite"]) > 5.0, "les carriers rapportent le minerai rouge")
	var pierre: float = c["stock"]["pierre"]
	aire["r"] = "batir_forge"
	c["stock"]["outillage"] = 0.0
	cite._memo.clear()
	cite._fabriquer(42, 1.0, 200.0)
	verifier(float(c["stock"]["outillage"]) >= 1.0 and c["stock"]["pierre"] == pierre, "la forge fait les outils sans une pierre (%s)" % c["stock"]["outillage"])
	cite._memo.clear()
	verifier(cite.apport("arrivees") > 1.0, "l'étoffe attire des familles")
	var recolte: float = cite.apport("recolte")
	k.placer_objet("moulin_vent", h.position + Vector2(160, -90))
	k.placer_objet("moulin_vent", h.position + Vector2(260, -90))
	E.ajouter({"araire": 1})
	cite._memo.clear()
	verifier(is_equal_approx(cite.apport("recolte"), recolte * 1.1 * 1.06), "un moulin et une araire nourrissent la cité, chacun une fois")
	print("RÉUSSI" if _echecs == 0 else "ÉCHOUÉ (%d)" % _echecs)
	E.effacer_sauvegarde()
	quit(_echecs)
