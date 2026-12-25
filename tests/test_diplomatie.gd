extends SceneTree
## Les voisins, les casernes et la guerre (data/diplomatie.json, demande d'Axel du 24/12) : on connaît ses
## voisins, un cadeau les rapproche, le commerce rapporte, l'alliance envoie du renfort ; la caserne forme des
## soldats ; une campagne se gagne ou se perd selon les forces ; une attaque est annoncée, se repousse, et ne
## détruit jamais la cité. Rien d'hostile en mode créatif. Tout survit à la sauvegarde.
## Usage : godot --headless --path . -s tests/test_diplomatie.gd

const PAS := 1.0 / 360.0              # une seconde de jeu
const Aide := preload("res://tests/aide_cite.gd")
const AideCaravanes := preload("res://tests/aide_caravanes.gd")

var _partie: Node
var _ok := true
var _etat: Node
var _tech: Node


func _initialize() -> void:
	_etat = root.get_node("Etat")
	_tech = root.get_node("Technologies")
	_etat.FICHIER_SAUVEGARDE = "user://sauvegarde_diplomatie_test.json"
	_etat.effacer_sauvegarde()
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


func maitriser(ids: Array) -> void:
	for id in ids:
		_tech.etats[id]["etat"] = "maitrisee"
		_partie.monde.vivant.maitrises[id] = 0.0
	_partie.monde.vivant.invalider()


func _peupler(cite: Node, habitants: int) -> void:
	_etat.cite["population"] = float(habitants)
	_etat.cite["vivres"] = habitants * 6.0
	for id in _etat.cite["stock"]:
		_etat.cite["stock"][id] = 200.0
	cite._memo.clear()


func secondes(d: Node, n: int) -> void:
	for i in n:
		d.compter(PAS)


func _jouer() -> void:
	await images(5)
	await _partie.nouvelle_partie(20)
	await images(5)
	var hud: Node = _partie.hud
	var cite: Node = _partie.monde.cite
	var d: Node = cite.diplomatie
	_etat.gestion_tribu = true
	_etat.temps_jeu = 360.0 * 60.0
	_partie.monde.placer_objet("feu_tribu", (_partie.humain.position + Vector2(40, 0)).round())
	_partie.monde.vivant._eveiller(0.0)
	maitriser(["agriculture", "poterie", "maison_torchis", "hutte_herbes", "grenier", "puits", "palissade", "bronze", "lance_bronze", "ecriture"])
	cite.set_process(false)
	cite.fonder()
	for q in [["maisons", Vector2(330, 190)], ["champs", Vector2(330, 190)], ["maisons", Vector2(330, 190)]]:
		Aide.tracer(cite, q[0], Aide.site(cite, q[0], q[1], [100, 900]))
	for l in cite.lots():
		l["r"] = cite._mieux(l)
		cite._indexer(l)
	cite._apres_changement(-1)
	_peupler(cite, 240)

	# --- se connaître
	verifier(d.voisins().is_empty(), "au départ, aucun voisin connu")
	secondes(d, 60)
	verifier(d.voisins().size() == 1, "un messager vient d'un voisin")
	d.etat()["messager"] = 0.0
	secondes(d, 1)
	verifier(d.voisins().size() == 2, "puis un autre se fait connaître")
	var cle: String = d.voisins().keys()[0]
	var v: Dictionary = d.voisin(cle)
	var w: Dictionary = d.voisin(d.voisins().keys()[1])
	verifier(v["nom"] != w["nom"] and int(v["blason"]) != int(w["blason"]) and int(v["habitants"]) > 0 and d.guerriers(v) >= 4, "chacun a son nom, son blason, ses habitants")
	d.etat()["initiative"] = 1.0e6             # leurs initiatives s'essaient à part
	d.etat()["messager"] = 1.0e6
	d.etat()["visite"] = 1.0e6                 # leurs caravanes aussi (tests/test_caravanes.gd)

	# --- cadeau, commerce, alliance
	v["temperament"] = "prudent"
	v["relation"] = 0.0
	var bois: int = cite.stock("bois")
	verifier(d.agir(cle, "cadeau") and cite.stock("bois") == bois - 10, "un cadeau part, payé par la cité")
	verifier(d.refus(cle, "commerce") != "" and not d.agir(cle, "commerce"), "un seul messager à la fois")
	secondes(d, 240)
	verifier(float(v["relation"]) > 10.0 and _etat.evenements_vus.has("envoye_revenu"), "le cadeau les rapproche et le messager revient")
	verifier(not d.agir(cle, "commerce"), "le commerce attend son savoir")
	maitriser(["commerce_etain"])
	verifier(d.agir(cle, "commerce"), "accord de commerce proposé")
	secondes(d, 240)
	verifier(v["commerce"], "accord conclu")
	secondes(d, 5)
	var res := str(v["specialite"])
	var combien := func() -> float: return float(_etat.cite["vivres"]) if res == "vivres" else float(cite.stock(res)) if _etat.cite["stock"].has(res) else float(_etat.tout_le_stock().get(res, 0))
	if _etat.cite["stock"].has(res):      # une réserve pleine ne reçoit plus rien
		_etat.cite["stock"][res] = 0.0
	var avant_commerce: float = combien.call()
	secondes(d, 360)
	verifier(combien.call() > avant_commerce, "leurs marchandises arrivent chaque jour (%s, %d)" % [res, combien.call() - avant_commerce])
	v["relation"] = 70.0
	verifier(not d.agir(cle, "alliance"), "une alliance demande les traités")
	maitriser(["traites"])
	verifier(d.agir(cle, "alliance"), "alliance proposée")
	secondes(d, 240)
	verifier(v["alliance"] and _etat.evenements_vus.has("alliance_juree"), "alliance jurée")

	# --- caserne et soldats
	verifier(d.soldats() == 0 and cite.metiers().get("soldat", 0) == 0, "sans caserne, pas de soldats")
	maitriser(["armee"])
	cite._memo.clear()
	verifier(int(cite.metiers().get("soldat", 0)) == 0, "le savoir seul n'en forme pas")
	_partie.monde.placer_objet("caserne", (cite.centre() + Vector2(0, 150)).round())
	cite._memo.clear()
	verifier(cite.postes("soldat") == 30, "une caserne : 30 places")
	cite.fixer("soldat", 20 - int(cite.metiers()["soldat"]))
	secondes(d, 360)
	verifier(d.soldats() in [5, 6] and d.en_formation(), "elle en forme six par jour, pas toute une armée (%d)" % d.soldats())
	d.etat()["soldats"] = 20.0
	cite.fixer("soldat", -5)
	secondes(d, 1)
	verifier(d.soldats() == 15, "moins de soldats désignés : ils retournent travailler")
	cite.fixer("soldat", 5)
	secondes(d, 360)
	verifier(d.soldats() == 20 and not d.en_formation(), "cinq de plus en un jour, puis elle s'arrête (%d)" % d.soldats())

	# --- l'équipement (scripts/armee.gd) : rien n'est donné, tout vient de l'entrepôt et y revient
	var Ar: GDScript = load("res://scripts/armee.gd")
	var ar: RefCounted = d.armee
	verifier(Ar.hommes(ar.unites()) == 20 and ar.unites().size() == 2 and "Escouade" in ar.nom(ar.unites()[0]), "vingt soldats : deux escouades, pas vingt fenêtres")
	verifier(is_equal_approx(d.force_au_camp(), 20 * 0.45), "sans armes, ils ne valent pas grand-chose")
	_etat.reserve.erase("lance")
	_etat.reserve["lance_bronze"] = 12
	_etat.reserve["bouclier"] = 5
	var u1 := int(ar.unites()[0]["k"])
	var u2 := int(ar.unites()[1]["k"])
	verifier(ar.equiper(u1, "arme", "lance_bronze") and int(_etat.reserve["lance_bronze"]) == 2, "une escouade prend dix lances d'un coup, et l'entrepôt se vide d'autant")
	verifier(not ar.equiper(u1, "arme", "bouclier") and not ar.equiper(u1, "arme", "bois"), "un bouclier n'est pas une arme")
	ar.equiper(u2, "arme", "lance_bronze")
	verifier(ar.unite(u2)["eq"]["arme"] == {"lance_bronze": 2} and not _etat.reserve.has("lance_bronze"), "pas plus d'armes qu'on n'en a fabriqué")
	_etat.reserve["lance_bronze"] = 20
	secondes(d, 1)
	verifier(int(ar.unite(u2)["eq"]["arme"]["lance_bronze"]) == 10 and int(_etat.reserve["lance_bronze"]) == 12, "celles qui manquaient sont prises dès qu'elles arrivent")
	ar.equiper(0, Ar.TOUT, Ar.MIEUX)
	verifier(ar.dispo("bouclier") == 0 and int(ar.unite(u1)["eq"]["bouclier"]["bouclier"]) == 5, "« Équiper tout le monde » sert aussi les boucliers")
	_etat.reserve["arc"] = 10
	_etat.reserve["fleche"] = 59
	ar.equiper(u1, "arme", "arc")
	verifier(ar.unite(u1)["eq"]["arme"].get("arc", 0) == 9 and int(_etat.reserve["fleche"]) == 5 and ar.unite(u1)["eq"]["bouclier"].get("bouclier", 0) == 1,
		"un archer emporte six flèches et n'a pas de bouclier (%s, %s)" % [ar.unite(u1)["eq"], _etat.reserve.get("fleche")])
	ar.equiper(u1, "arme", "lance_bronze")
	verifier(ar.dispo("arc") == 9 and int(_etat.reserve["fleche"]) == 59 and int(_etat.reserve["lance_bronze"]) == 12, "changer d'arme rend l'ancienne et ses flèches (%d arcs)" % ar.dispo("arc"))
	var lances := func() -> int: return int(_etat.reserve.get("lance_bronze", 0)) + ar._portees("lance_bronze")
	verifier(lances.call() == 32, "aucune arme ne se perd ni ne se crée (%d)" % lances.call())
	cite.fixer("soldat", -4)
	secondes(d, 1)
	verifier(d.soldats() == 16 and lances.call() == 32 and int(_etat.reserve["lance_bronze"]) == 16, "ceux qui retournent aux champs rendent leur lance")
	cite.fixer("soldat", 4)
	secondes(d, 360)
	verifier(d.soldats() == 20 and ar._portees("lance_bronze") == 20, "les recrues reçoivent celle de leur escouade")
	verifier(ar.tenues(3).all(func(h): return h["arme"] == "lance_bronze"), "et on la voit dans leur main")
	# de un par un aux bataillons
	d.etat()["soldats"] = 5.0
	ar.accorder()
	verifier(ar.unites().size() == 5 and lances.call() == 32, "cinq soldats : on les équipe un par un")
	d.etat()["soldats"] = 300.0
	ar.accorder()
	verifier(ar.unites().size() == 6 and "Bataillon" in ar.nom(ar.unites()[0]) and ar._portees("lance_bronze") == 5, "trois cents : six bataillons (%d)" % ar.unites().size())
	d.etat()["soldats"] = 20.0
	ar.accorder()
	secondes(d, 1)
	verifier(ar.unites().size() == 2 and ar._portees("lance_bronze") == 20 and lances.call() == 32, "les mieux armés restent (%d)" % ar._portees("lance_bronze"))
	# les artisans
	verifier(not ar.commander("epee_fer", 3), "on ne commande pas ce qu'on ne sait pas faire")
	_etat.reserve["cuir"] = 2
	_etat.reserve["cordelette"] = 9
	verifier(ar.commander("bouclier", 3), "les artisans prennent une commande de boucliers")
	var avant_b: int = ar.dispo("bouclier") + ar._portees("bouclier")
	secondes(d, 360 * 3)
	verifier(ar.dispo("bouclier") + ar._portees("bouclier") == avant_b + 2 and ar.empeche("bouclier").get("manque", []) == ["cuir"], "ils en font deux, puis attendent du cuir")
	ar.commander("bouclier", 0)

	# --- campagne
	var autre: String = d.voisins().keys()[1]
	w["guerriers_max"] = 8
	w["mur"] = false
	w["arme"] = 1.0
	w["perdus"] = 0.0
	verifier(d.chance(w, "piller", 20) > 0.8 and d.chance(w, "piller", 20) > d.chance(w, "piller", 6) and d.chance(w, "soumettre", 8) < d.chance(w, "piller", 8), "plus nombreux, plus de chances ; soumettre est plus dur")
	for x in [cle, autre]:                     # on y marche : il faut un pont à chaque passage d'eau
		verifier(AideCaravanes.ouvrir_la_route(_partie, x) >= 0, "une route au sec mène chez %s" % d.voisin(x)["nom"])
	d.caravanes.finir(cle)
	verifier(not d.agir(autre, "piller", 40), "on n'envoie pas plus de soldats qu'on n'en a")
	verifier(d.refus(cle, "piller") == "" and not d.actions(v).any(func(a): return a["id"] == "piller"), "on ne propose pas d'attaquer un allié")
	var amitie := float(v["relation"])
	verifier(d.agir(autre, "piller", 20) and w["guerre"] and d.au_camp() == 0, "la campagne part, la guerre est déclarée")
	verifier(ar.unites().is_empty() and Ar.force(d.campagne()["unites"]) >= 26.0 and ar.tenues(2, d.campagne())[0]["arme"] == "lance_bronze", "ils partent avec leurs armes")
	verifier(float(v["relation"]) < amitie, "les autres voisins n'aiment pas cela")
	verifier(not d.agir(autre, "soumettre", 5), "une seule campagne à la fois")
	_etat.cite["vivres"] = 10.0
	var debout := 20
	for i in 500:                             # la route, la bataille, le retour
		secondes(d, 1)
		debout = int(d.campagne().get("n", debout))
	verifier(d.campagne().is_empty() and d.au_camp() == d.soldats() and d.soldats() < 21, "les survivants rentrent (%d)" % d.soldats())
	verifier(ar._portees("lance_bronze") == mini(d.soldats(), lances.call()), "tous une lance en main, recrues comprises (%d)" % ar._portees("lance_bronze"))
	verifier(lances.call() == 32 - (0 if _etat.evenements_vus.has("campagne_gagnee") else 20 - debout), "battus, les lances des morts sont perdues ; vainqueurs, ils les rapportent (%d, %d debout)" % [lances.call(), debout])
	d._bataille({"id": "soumettre", "k": 3, "v": autre, "t": 0.0, "d": 30.0, "n": 0})
	w["guerriers_max"] = 1
	w["perdus"] = 0.0
	for k in 12:                              # des victoires assurées ou presque
		if not w["vassal"]:
			d._bataille({"id": "soumettre", "k": 100 + k, "v": autre, "t": 0.0, "d": 30.0, "n": 15, "unites": [{"k": 900, "n": 15, "eq": {"arme": {"lance_bronze": 15}}, "veut": {}}]})
	verifier(w["vassal"] and not w["guerre"] and _etat.evenements_vus.has("campagne_gagnee"), "vaincu, il se soumet")

	# --- le butin : métal, bêtes, savoir ; un pays pillé met du temps à se relever
	w.merge({"habitants": 200, "metal": "bronze", "troupeau": "chevre"}, true)
	w.erase("appris")
	w["pille"] = -100.0
	var gros: Dictionary = d.butin(w, "piller", 20)
	verifier(gros["vivres"] == 200 and gros["metal_n"] == 12 and gros["betes"] == 4 and gros["savoir"] == 3, "vingt vainqueurs rapportent vivres, bronze, bêtes et savoir (%s)" % gros)
	verifier(d.butin(w, "piller", 5)["vivres"] == 50, "à cinq, on porte moins")
	w["appris"] = ["piller"]
	w["pille"] = d.jour()
	var maigre: Dictionary = d.butin(w, "piller", 20)
	verifier(maigre["vivres"] < 80 and maigre["betes"] <= 1 and maigre["savoir"] == 0, "y retourner aussitôt ne rapporte presque rien (%s)" % maigre)
	var stock := func(id: String) -> int: return int(_etat.tout_le_stock().get(id, 0))
	var avant_b2 := [stock.call("bronze"), stock.call("peau"), _tech.points]
	_etat.cite["vivres"] = 0.0
	verifier(d._rapporter({"v": autre, "k": 7, "pris": gros}) and stock.call("bronze") == avant_b2[0] + 12 and _tech.points == avant_b2[2] + 3 and float(_etat.cite["vivres"]) == 200.0, "tout entre dans la cité au retour")
	verifier(stock.call("peau") == avant_b2[1] + 4 and load("res://scripts/elevage.gd").betes(_partie.monde).is_empty(), "sans enclos, les bêtes donnent viande et peaux")
	var Enc = load("res://scripts/enceinte.gd")
	var coin: Vector2i = Enc.case_de(cite.centre() + Vector2(0, -260))
	var barrieres := []
	for i in 7:
		for j in 7:
			if i in [0, 6] or j in [0, 6]:
				barrieres.append(_partie.monde.placer_objet("porte_barriere" if i == 3 and j == 6 else "barriere", Enc.centre_de(coin + Vector2i(i, j))))
	_partie.monde.enceinte.a_refaire()
	d._rapporter({"v": autre, "k": 8, "pris": gros})
	var betes: Array = load("res://scripts/elevage.gd").betes(_partie.monde)
	verifier(betes.size() == 4 and betes.all(func(b): return b.en_enclos()), "avec un enclos, elles y entrent vivantes (%d)" % betes.size())
	for o in barrieres + betes:
		_partie.monde.retirer_objet(o)
	_partie.monde.enceinte.a_refaire()

	var vivres := float(_etat.cite["vivres"])
	secondes(d, 180)
	verifier(float(_etat.cite["vivres"]) > vivres, "et paie tribut")

	# --- la bataille se lit : deux lignes, chacun sa place, le suivant prend celle de qui tombe
	var melee = load("res://scripts/melee.gd")
	var plein: Dictionary = melee.rangs(7, 10, 5, 0)
	var moins: Dictionary = melee.rangs(7, 10, 5, 3)
	verifier(plein.size() == 10 and moins.size() == 7 and range(5).all(func(f): return moins.values().has([f, 0])), "un premier rang reste garni quand on tombe")
	verifier(moins.keys().filter(func(i): return moins[i][0] == plein[i][0]).size() >= 6, "les autres gardent leur file")
	verifier(range(200).all(func(i): return absf(melee.elan(3, i % 2, i * 0.07)) <= 8.0), "on frappe sans quitter sa place")

	# --- ce qu'ils demandent
	v["alliance"] = false
	v["commerce"] = false
	d._prendre_l_initiative(d.initiative("aide"), cle)
	verifier(not d.demande().is_empty() and "%d" % int(d.demande()["n"]) in d.question(), "un voisin demande de l'aide")
	_etat.cite["vivres"] = 0.0
	verifier(not d.agir(cle, "oui"), "sans vivres, on ne peut pas dire oui")
	_etat.cite["vivres"] = 1400.0
	v["relation"] = 0.0
	verifier(d.agir(cle, "oui") and float(v["relation"]) > 10.0 and d.demande().is_empty(), "l'aide les rapproche")
	d._prendre_l_initiative(d.initiative("menace"), cle)
	var avant := float(v["relation"])
	secondes(d, 370)
	verifier(d.demande().is_empty() and float(v["relation"]) < avant, "une demande oubliée les fâche")

	# --- attaque de la cité
	var p: Node = cite.perils
	verifier(d.hostiles().is_empty() and not p.possible("attaque"), "sans ennemi, personne n'attaque")
	for x in d.voisins().values():
		x["treve"] = 0.0
		x["vassal"] = false
	v["relation"] = -60.0
	v["guerriers_max"] = 60
	v["perdus"] = 0.0
	verifier(p.possible("attaque"), "un voisin hostile peut attaquer")
	_peupler(cite, 240)
	d.etat()["soldats"] = 0.0
	_etat.cite["fixes"]["soldat"] = 0
	cite._memo.clear()
	ar.accorder()
	p.commencer("attaque")
	var a: Dictionary = p.actif()
	verifier(int(a["n"]) <= 15, "la troupe reste à la mesure de la cité (%d)" % int(a["n"]))
	verifier(cite.lots().all(func(l): return not cite.zone_de(l).has_point(p.lieu())), "on se bat hors des maisons")
	verifier(p.compte().contains("s") and p.gestes().size() == 2, "annoncée, avec des gestes")
	d.troupe.montrer(d.troupe._voulus())
	var faible: float = d.rapport_de_defense(a)
	p.ordonner("milice")
	verifier(d.rapport_de_defense(a) > faible and p.effet("chantier") < 1.0, "lever le peuple renforce la défense")
	a["milice"] = false
	var pop: int = cite.population()
	var maisons: int = cite.lots().filter(cite.bati).size()
	for i in 260:
		if not p.actif().is_empty():
			p.compter(PAS)
			d.troupe.montrer(d.troupe._voulus())
	verifier(p.actif().is_empty(), "l'attaque se termine")
	verifier(cite.population() >= pop * 0.97 and maisons - cite.lots().filter(cite.bati).size() <= 2 and float(_etat.cite["vivres"]) > 700.0, "perdue sans défense, la cité reste debout")
	verifier(not p.possible("attaque"), "puis ils la laissent souffler")
	verifier(_etat.evenements_vus.has("attaque_subie"), "la défaite fait réfléchir")

	v["treve"] = 0.0
	_etat.reserve["lance_bronze"] = 40
	d.etat()["soldats"] = 30.0
	ar.equiper(0, Ar.TOUT, Ar.MIEUX)
	_etat.cite["fixes"]["soldat"] = 30
	_peupler(cite, 240)
	p.commencer("attaque")
	p.ordonner("milice")
	for i in 260:
		if not p.actif().is_empty():
			p.compter(PAS)
	verifier(_etat.evenements_vus.has("attaque_repoussee") and d.soldats() < 30 and d.soldats() > 15, "bien gardée, elle les repousse (%d soldats)" % d.soldats())

	v["treve"] = 0.0
	v["perdus"] = 0.0
	p.commencer("attaque")
	var greniers := float(_etat.cite["vivres"])
	verifier(p.ordonner("payer") and float(_etat.cite["vivres"]) < greniers, "on peut payer pour qu'ils repartent")
	for i in 30:
		if not p.actif().is_empty():
			p.compter(PAS)
	verifier(p.actif().is_empty(), "et ils s'en vont")

	# --- fenêtres et barre
	root.size = Vector2i(1920, 1080)
	_partie.ouvrir_vue_haute()
	await images(3)
	verifier(hud.vue_cite._boutons["voisins"].visible, "la barre a son bouton Voisins")
	d._prendre_l_initiative(d.initiative("aide"), cle)
	hud.vue_cite._maj()
	verifier(hud.vue_cite._pastille.visible, "qui signale une demande")
	for arg in [null, {"v": cle}, {"v": autre}, {"v": autre, "campagne": "piller"}]:
		hud._ouvrir("voisins", arg)
		await images(4)
		var e: Vector2 = hud._taille_ecran()
		var r: Rect2 = hud._panneau.get_rect()
		verifier(is_instance_valid(hud._croix) and r.size.y <= e.y + 1.0 and r.size.x <= e.x + 1.0, "fenêtre %s : %s dans %s" % [str(arg), str(r.size), str(e)])
		hud.fermer_panneau()
	v["treve"] = 0.0
	v["perdus"] = 0.0
	w["alliance"] = true
	p.commencer("attaque")
	hud._ouvrir("perils", null)
	await images(4)
	verifier(hud._panneau.size.y <= hud._taille_ecran().y, "la fenêtre de l'attaque tient sur l'écran (%d sur %d)" % [hud._panneau.size.y, hud._taille_ecran().y])
	hud.fermer_panneau()
	p._finir("")
	d.rencontrer(cle)
	verifier(hud._panneau_nom == "voisins", "toucher leur feu ouvre la même fenêtre")
	for essai in [[{}, "messager"], [{"n": 5}, "soldats"]]:
		var envoi := {"id": "cadeau", "k": 9999, "v": cle, "t": 30.0, "d": 20.0}
		envoi.merge(essai[0])
		d.etat()["envois"].append(envoi)
		d.rencontrer(cle)
		var dits: Array = hud._panneau.find_children("*", "Label", true, false).map(func(l): return l.text.to_lower())
		verifier(dits.any(func(x): return x.contains(essai[1] + " rentre")), "au retour, on lit que ce sont les %s" % essai[1])
		d.etat()["envois"].erase(envoi)
	hud.fermer_panneau()

	# --- poser une caserne dans la cité : vite, et les bâtisseurs dégagent arbres et rochers
	_partie.camp._maj_rayon_cite()
	var rc: Dictionary = _partie.camp.recette("batir_caserne")
	var t0 := Time.get_ticks_msec()
	var ou: Vector2 = _partie.camp.proposer_place(rc, cite.centre())
	verifier(not is_nan(ou.x) and _partie.camp.place_valide(rc, ou)["ok"] and Time.get_ticks_msec() - t0 < 3000, "la caserne trouve sa place (%d ms)" % (Time.get_ticks_msec() - t0))
	var arbres: Array = _partie.monde._tous().filter(func(o): return o.get("rayon_solide") != null and o.visible and o.rayon_solide > 0.0 and str(o.def.get("action", "")) == "abattre" and not o.epuise)
	arbres.sort_custom(func(a, b): return a.position.distance_squared_to(cite.centre()) < b.position.distance_squared_to(cite.centre()))
	var essaye := false
	for arbre in arbres:
		var la: Vector2 = arbre.position + Vector2(0, 14)
		if _partie.camp.place_valide(rc, la)["ok"]:
			essaye = true
			_partie.monde.retirer_objet(_partie.camp.poser_chantier(rc, la))
			verifier(not is_instance_valid(arbre) or arbre.is_queued_for_deletion() or not arbre.visible, "l'arbre qui gênait est abattu")
			break
	verifier(essaye, "un arbre n'empêche pas de bâtir dans la cité")

	# --- la palissade : un tour de pieux fermé renforce la défense, un enclos à bêtes non
	var E = load("res://scripts/enceinte.gd")
	for essai in [["barriere", false], ["pieux", true]]:
		var tour := []
		var c: Vector2i = E.case_de(cite.centre())
		for i in range(-9, 10):
			for j in range(-9, 10):
				if maxi(absi(i), absi(j)) == 9:
					tour.append(_partie.monde.placer_objet(essai[0], E.centre_de(c + Vector2i(i, j))))
		_partie.monde.enceinte.a_refaire()
		verifier(d.palissade() == essai[1], "%s autour du feu : palissade %s" % [essai[0], essai[1]])
		for o in tour:
			_partie.monde.retirer_objet(o)
		_partie.monde.enceinte.a_refaire()
	verifier(not d.palissade(), "sans tour, pas de palissade")

	# --- les images de la fenêtre : chaque décor a la place de son bandeau et de sa vignette, chaque blason sa petite version
	var dip: Dictionary = root.get_node("Donnees").diplomatie
	for stade in dip["genre"]:
		for t in dip["tableaux"][stade]:
			var im := Image.load_from_file(ProjectSettings.globalize_path("res://assets/" + t["image"]))
			var entier := Rect2(Vector2.ZERO, im.get_size())
			verifier(entier.encloses(Rect2(t["coin"][0], t["coin"][1], 624, 168)) and entier.encloses(Rect2(t["vignette"][0], t["vignette"][1], 160, 60)), "%s : le décor tient dans %s" % [stade, t["image"]])
	for i in int(dip["blasons"]) + 1:
		verifier(ResourceLoader.exists("res://assets/ui/voisins/blason_%d_petit.png" % i), "le blason %d a sa petite version" % i)

	# --- sauvegarde et invité
	var copie: Dictionary = JSON.parse_string(JSON.stringify(_etat.cite["diplomatie"]))
	_etat.cite["diplomatie"] = copie
	secondes(d, 5)
	verifier(d.voisin(cle)["nom"] == v["nom"] and d.voisins().size() == 2, "tout se retrouve après la sauvegarde")
	var envoyes := []
	_etat.pour_hote.connect(func(nom, args, _m): envoyes.append([nom, args]))
	_etat.invite = true
	d.etat()["demande"] = {}
	verifier(d.agir(cle, "cadeau") and envoyes == [["diplomatie", [cle, "cadeau", 0]]] and d.etat()["envois"].is_empty(), "un invité le demande à l'hôte")
	_etat.invite = false

	# --- mode créatif
	_etat.creatif = true
	d._initiative()
	verifier(d.demande().is_empty(), "en créatif, personne ne réclame rien")
	_etat.creatif = false
	_etat.effacer_sauvegarde()
	print("RÉUSSITE" if _ok else "ÉCHEC")
	quit(0 if _ok else 1)
