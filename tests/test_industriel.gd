extends SceneTree
## Temps modernes et révolution industrielle (docs/industriel.md) : la houille se trouve, les savoirs
## s'enchaînent jusqu'à la machine à vapeur, mines, fourneaux et usines travaillent pour la cité.
## Usage : godot --headless --path . -s tests/test_industriel.gd

const Aide := preload("res://tests/aide_cite.gd")
var _partie: Node
var _ok := true
var E: Node
var T: Node
var D: Node


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_industriel_test.json"
	E.effacer_sauvegarde()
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


## Le savoir et tous ceux dont il découle.
func maitriser(id: String) -> void:
	for pere in D.technologies_par_id[id].get("prerequis", []):
		maitriser(pere)
	T.maitriser(id)


func apprendre(id: String) -> bool:
	T.points = maxi(T.points, T.prix(id))
	return T.commencer(id)


func _jouer() -> void:
	await images(5)
	await _partie.nouvelle_partie(20)
	await images(5)
	var carte: Node = _partie.monde
	var h: Node2D = _partie.humain
	_monde(carte)
	_arbre()
	await _cite(carte, h)
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	E.effacer_sauvegarde()
	quit(0 if _ok else 1)


## La houille existe dans chaque monde, à portée de marche, et n'est pas reconnue trop tôt.
func _monde(carte: Node) -> void:
	var g: Dictionary = D.carte["rencontres"]["groupes"].filter(func(x): return x["id"] == "filon_houille")[0]
	# derrière lui, seulement les gisements des mondes récents (data/gisements.json), que les anciens mondes sautent
	var suite: Array = D.carte["rencontres"]["groupes"].slice(D.carte["rencontres"]["groupes"].find(g) + 1)
	verifier(suite.all(func(x): return x.has("gisement") and not x.has("objets")), "le groupe de la houille reste le dernier : les anciens mondes gardent le reste en place")
	var t: Dictionary = carte.gen.plus_proche(g, Vector2.ZERO)
	verifier(not t.is_empty(), "une falaise à lits noirs se trouve près du départ (%d m)" % (int(t.get("note", 0)) / 16))
	var gis: Dictionary = D.objets["flanc_houille"]["minage"]["gisements"][0]
	verifier(gis["apparait_si"]["technologie"] == "haut_fourneau", "on ne la reconnaît qu'après le haut fourneau")


func _arbre() -> void:
	maitriser("haut_fourneau")
	maitriser("imprimerie")
	maitriser("lunettes")
	maitriser("assolement_triennal")
	maitriser("briques")              # sans elles, ni artisans ni murs d'usine
	verifier(not T.peut_apprendre("houillere")["ok"], "la houillère attend que la houille soit trouvée")
	E.signaler("extrait_houille")
	verifier(apprendre("houillere"), "la houille trouvée, la houillère s'apprend")
	verifier(apprendre("lunette_astronomique") and apprendre("methode_scientifique"), "des lunettes à la lunette, puis à la méthode")
	verifier(apprendre("assolement_quadriennal"), "la terre ne se repose plus")
	verifier(apprendre("fonte_coke") and apprendre("pompe_a_feu"), "la houille donne la fonte au coke et la pompe à feu")
	var r: Dictionary = T.peut_apprendre("machine_vapeur")
	verifier(not r["ok"], "la machine à vapeur attend une pompe à feu bâtie (%s)" % r["raison"])
	verifier(not T.age_atteint("industriel"), "l'âge n'est pas encore atteint")
	E.signaler("pompe_a_feu_construite")
	verifier(apprendre("machine_vapeur"), "la pompe à feu bâtie, la machine à vapeur s'apprend")
	verifier(T.age_atteint("industriel"), "la révolution industrielle commence")
	verifier(apprendre("metier_mecanique"), "le métier mécanique suit")
	verifier(apprendre("navire_vapeur"), "la machine à vapeur mène aussi au navire")
	verifier(apprendre("vaccination") and apprendre("pile_electrique"), "la méthode mène au vaccin, la vapeur à la pile")
	verifier(apprendre("telegraphe") and apprendre("dynamo"), "la pile, au télégraphe et à la dynamo")
	verifier(not T.peut_apprendre("puits_petrole")["ok"] and apprendre("acier_bessemer") and apprendre("puits_petrole"), "la fonte mène à l'acier, l'acier au puits de pétrole")
	# les bâtiments travaillent aussi de la main du joueur
	for x in [["houillere", {"bois": 2}, "houille", 5], ["haut_fourneau_coke", {"hematite": 3, "houille": 2}, "fer", 4], ["atelier_machines", {"fer": 1, "houille": 1}, "outillage", 4], ["filature", {"lin": 2, "laine": 2, "houille": 1}, "tissu", 4],
			["acierie", {"fer": 2, "houille": 1}, "acier", 2], ["puits_petrole", {"bois": 1}, "petrole", 3]]:
		var t: Dictionary = D.objets[x[0]]["camp"]["transformations"][0]
		verifier(t["entree"].has_all(x[1].keys()), "%s demande ce qu'il faut" % D.objets[x[0]]["nom"])
		verifier(int(t["sortie"][x[2]]) == x[3], "%s donne %d %s" % [D.objets[x[0]]["nom"], x[3], x[2]])


func avancer(cite: Node, jours: float) -> void:
	for i in int(jours * 60.0):
		E.cite["vivres"] = cite.vivres_max()
		cite.compter(1.0 / 60.0)


func _cite(carte: Node, h: Node2D) -> void:
	for i in 60:
		if carte.libre(h.position + Vector2(60, 0), 12.0):
			break
		h.position += Vector2(24, 0)
	carte.placer_objet("feu_tribu", h.position + Vector2(40, 0))
	carte.placer_objet("puits", h.position + Vector2(70, 60))
	E.gestion_tribu = true
	E.etat_tribu = 100.0
	var cite: Node = carte.cite
	if not cite.existe():
		cite.fonder()
	E.camp_effets = {"eau_potable": true}
	cite._memo.clear()
	verifier(cite.quartiers_connus().any(func(q): return q["id"] == "usines"), "le quartier des usines s'ouvre")
	verifier(cite.plafond() == 9000, "la cité peut grandir jusqu'à %d habitants" % cite.plafond())
	var ids: Array = cite.metiers_connus().map(func(d): return d["id"])
	verifier("mineur" in ids and "fondeur" in ids, "mineurs et fondeurs entrent dans les métiers")
	verifier(cite.postes("mineur") == 0 and int(cite.metiers().get("mineur", 0)) == 0, "sans houillère, pas de mineur")

	E.cite["population"] = 600.0
	for id in ["bois", "argile", "pierre", "herbes", "laine", "lin"]:
		E.cite["stock"][id] = 200.0
	# une usine sans fer n'ouvre pas son chantier
	E.cite["stock"].erase("fer")
	cite._memo.clear()
	verifier(not cite._tout_fourni("usines", "batir_atelier_machines") and cite.manque.has("fer"), "sans fer, le chantier d'une usine attend et le dit")

	var p: Vector2 = cite.centre()
	for x in [["houillere", Vector2(-150, 60)], ["haut_fourneau_coke", Vector2(150, 60)]]:
		carte.placer_objet(x[0], (p + x[1]).round())
	await images(80)                  # le rayon du camp suit celui de la cité une fois par seconde
	cite._memo.clear()
	verifier(cite.postes("mineur") == 12 and cite.postes("fondeur") == 12, "une houillère et un fourneau : 12 mineurs, 12 fondeurs")
	verifier(int(cite.metiers()["mineur"]) > 0, "des habitants descendent à la mine")
	var sans: float = cite.apport("mineur")
	carte.placer_objet("pompe_a_feu", (p + Vector2(-100, 160)).round())
	carte.placer_objet("observatoire", (p + Vector2(100, 160)).round())
	await images(3)
	cite._memo.clear()
	verifier(cite.apport("mineur") > sans * 1.4, "la pompe à feu : les mineurs remontent moitié plus")
	verifier(cite.apport("savoir") > 1.2, "l'observatoire : les scribes trouvent plus vite")
	var avant := {}
	for q in ["savoir", "prix", "matieres", "arrivees", "defense"]:
		avant[q] = cite.apport(q)
	var x := -140
	for id in ["hopital", "cabinet_physique", "bureau_telegraphe", "halle_dynamos", "puits_petrole"]:
		carte.placer_objet(id, (p + Vector2(x, absf(x) * 0.4 - 150.0)).round())
		x += 70
	await images(80)
	cite._memo.clear()
	verifier(avant.keys().all(func(q): return cite.apport(q) > avant[q] * 1.05), "hôpital, cabinet, télégraphe et dynamos servent la cité")
	verifier(cite.postes("petrolier") == 8, "le puits de pétrole fait travailler huit foreurs")
	var garde: Array = cite.perils.protections().map(func(x): return x.get("nom", ""))
	verifier("Hôpital" in garde and "Vaccination" in garde, "l'hôpital et le vaccin protègent des maladies (%s)" % ", ".join(garde))
	avancer(cite, 2.0)
	# les livres d'ailleurs : une petite cité rattrape son retard, une grande n'y gagne rien
	var livres: Dictionary = T.conf()["livres_d_ailleurs"]
	var vapeur: String = T.etats["machine_vapeur"]["etat"]
	var pop_avant = E.cite["population"]
	E.cite["population"] = 1500.0
	cite._memo.clear()
	T.etats["machine_vapeur"]["etat"] = "eclairee"
	verifier(is_equal_approx(cite._trouvent(49.0), 7.0), "avant la vapeur, les scribes ne comptent que sur eux")
	T.etats["machine_vapeur"]["etat"] = "maitrisee"
	verifier(cite._trouvent(49.0) > 7.0 * 1.4, "après, les livres d'ailleurs aident une petite cité (%.1f)" % cite._trouvent(49.0))
	verifier(cite._trouvent(49.0) < cite._trouvent(100.0), "plus de scribes trouvent toujours plus")
	verifier(cite._trouvent(1.0) < cite._trouvent(49.0) * 0.5, "un seul scribe ne suffit pas à tout lire")
	verifier(is_equal_approx(cite._trouvent(float(livres["scribes"]) * 4.0), sqrt(float(livres["scribes"])) * 2.0), "une grande cité n'y gagne rien")
	T.etats["machine_vapeur"]["etat"] = vapeur
	E.cite["population"] = pop_avant
	cite._memo.clear()
	# avec assez d'avance, les scribes n'entassent plus de points : ils travaillent ailleurs
	T.points = 0
	cite._memo.clear()
	verifier(int(cite.metiers().get("scribe", 0)) > 0, "des scribes étudient tant qu'il manque des points")
	T.points = 100000
	cite._memo.clear()
	var gagnes: int = T.points
	cite._etudier({"scribe": 400}, 30.0)
	verifier(int(cite.metiers().get("scribe", 0)) == 0 and T.points == gagnes, "avec assez d'avance, ils prêtent leurs bras")
	T.points = 0
	cite._memo.clear()
	verifier(cite.stock("petrole") > 0, "le pétrole des lampes (%d)" % cite.stock("petrole"))
	verifier(cite.stock("houille") > 0, "la houille s'entasse (%d)" % cite.stock("houille"))
	verifier(cite.stock("fer") > 0, "le fer coule (%d)" % cite.stock("fer"))
	verifier("fer" in cite.matieres_suivies() and "houille" in cite.matieres_suivies(), "la barre d'en haut montre la houille et le fer")

	# les ateliers fournissent les briques, puis les usines se bâtissent dans l'ordre et travaillent
	var site: Rect2 = Aide.site(cite, "usines", Vector2(420, 260), [220, 1400])
	var n: int = Aide.tracer(cite, "usines", site) if site.has_area() else 0
	verifier(n >= 2, "une rue d'usines : %d places" % n)
	for i in 40:
		for id in ["brique", "bois", "pierre", "fer", "herbes", "laine", "lin"]:
			E.cite["stock"][id] = 200.0
		avancer(cite, 0.25)
	var usines: Array = cite.lots().filter(func(l): return l["t"] == "usines" and cite.bati(l))
	verifier(usines.size() >= 2, "les bâtisseurs montent les usines (%d)" % usines.size())
	var sortes := {}
	for l in usines:
		sortes[l["r"]] = true
	verifier(sortes.size() >= 2 and (usines.size() < 3 or sortes.has("batir_acierie")), "ateliers, filatures et aciéries se partagent la rue (%s)" % [sortes.keys()])
	cite._annoncer_les_batis()
	verifier(sortes.keys().all(func(r): return E.evenements_vus.has(cite._recettes[r]["evenement"])), "l'arbre sait que la cité a bâti ces usines : l'aciérie ouvre le béton armé")
	verifier(usines.all(func(l): return cite._noeuds[int(l["k"])].has_node("fumees")), "leurs cheminées fument")
	E.cite["stock"]["tissu"] = 0.0
	E.cite["stock"]["outillage"] = 0.0
	avancer(cite, 0.5)
	verifier(cite.stock("tissu") > 0 and cite.stock("outillage") > 0, "étoffe et outils sortent des usines (%d, %d)" % [cite.stock("tissu"), cite.stock("outillage")])

	# la ville se refait en brique, sans loger moins de monde
	var l: Dictionary = {"t": "maisons", "r": "batir_maison_colombages", "k": 0, "v": "", "n": 0}
	cite._memo.clear()
	verifier(cite._mieux(l) == "batir_maison_ouvriere", "les colombages laissent la place à la brique")
	var b: Array = cite.quartier("maisons")["batiments"]
	verifier(cite.places_de(b[0]) >= cite.places_de(b[1]), "on y loge plus de monde (%d contre %d)" % [cite.places_de(b[0]), cite.places_de(b[1])])
