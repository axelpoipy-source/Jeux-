extends SceneTree
## Vrais usages (Axel, 27/12 : « règle tous les problèmes ») : le sel se tire de la mer, l'olive et le
## raisin passent au pressoir, le riz veut les pieds dans l'eau, les plantes du décor donnent ce qu'elles
## donnaient, et chaque nouvelle matière sert à quelque chose.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_vrais_usages.gd

var _ok := true
var _n := 0
var p: Node
var E: Node
var D: Node
var T: Node
var ElevageJeu: GDScript
var Grille: GDScript
var Degager: GDScript


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	_ok = _ok and cond


func _initialize() -> void:
	E = root.get_node("Etat")
	D = root.get_node("Donnees")
	T = root.get_node("Technologies")
	ElevageJeu = load("res://scripts/elevage.gd")
	Grille = load("res://scripts/enceinte.gd")
	Degager = load("res://scripts/defrichage.gd")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_vrais_usages.json"
	E.effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)


func _process(_d: float) -> bool:
	_n += 1
	if _n == 3:
		p.nouvelle_partie(7)
	if _n < 14:
		return false
	p.hud.fermer_panneau()
	_matieres()
	_plantes()
	_plantes_ordinaires()
	_viande_crue()
	_sel()
	_pressoir()
	_riz()
	_chien()
	_poules_et_plumes()
	_canal_de_terre()
	_outils()
	_ateliers()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true


func _savoir(id: String) -> void:
	T.etats[id]["etat"] = "maitrisee"


func _recette(id: String) -> Dictionary:
	for r in D.recettes:
		if r["id"] == id:
			return r
	return {}


## Tout ce qui est nouveau s'obtient et sert : à fabriquer, à manger, à vendre ou à la cité.
func _matieres() -> void:
	for id in ["sel", "huile", "vin", "fromage", "papyrus", "rouleau_papyrus", "pain_de_singe", "perche", "plume", "oeuf", "hache_cuivre"]:
		var r: Dictionary = D.ressources[id]
		var sert: bool = r.has("aliment") or r.has("cite_effets") or r.has("outil") \
			or D.recettes.any(func(x): return x.get("cout", {}).has(id))
		verifier(sert, "%s sert à quelque chose" % id)
		var vient: bool = D.recettes.any(func(x): return x.get("produit", {}).has(id)) \
			or D.objets.values().any(func(o): return o.get("ressource", {}).has(id) \
				or o.get("camp", {}).get("transformations", []).any(func(t): return t.get("sortie", {}).has(id)) \
				or o.get("camp", {}).get("cycle_jour", {}).get("produit", {}).has(id))
		verifier(vient, "%s s'obtient" % id)


func _plantes() -> void:
	for paire in [["papyrus_1", "papyrus"], ["roseau_plumet_1", "fibres"], ["vesse_loup_1", "amadou"], ["bois_flotte_1", "bois"],
			["baobab_1", "pain_de_singe"], ["if_1", "perche"], ["frene_1", "perche"]]:
		var d: Dictionary = p.monde.def_carte(paire[0])
		verifier(d.get("ressource", {}).has(paire[1]) and d.get("action", "") != "" and d["plan"] == "jeu", "%s donne %s, et se touche" % paire)
	verifier(p.monde.def_carte("baobab_1")["action"] == "cueillir", "un baobab ne s'abat pas : on cueille ses fruits")
	verifier(p.monde.def_carte("dragonnier_1").has("entaille"), "le dragonnier s'entaille pour sa résine")
	var o: Node = p.monde.placer_objet("baobab_1", p.humain.position + Vector2(60, 0))
	o.agir(p.humain.membre_id)
	verifier(is_instance_valid(o) and not o.is_queued_for_deletion() and E.quantite("pain_de_singe") >= 2, "le baobab reste debout, ses fruits au sac")
	p.monde.retirer_objet(o)


## Aucune plante de pur décor (Axel, 27/12) : toutes donnent des fibres ou de l'herbe, mais après le reste.
func _plantes_ordinaires() -> void:
	var muettes: Array = D.objets.keys().filter(func(id):
		var d: Dictionary = D.objets[id]
		return d.get("categorie", "") in ["herbe", "fleur", "buisson", "plante_desert", "plante_eau"] and (d["plan"] != "jeu" or d.get("ressource", {}).is_empty()))
	verifier(muettes.is_empty(), "toute plante donne quelque chose %s" % str(muettes))
	var ici: Vector2 = p.humain.position
	for o in p.monde.autour(ici, 90.0):
		p.monde.retirer_objet(o)
	var fleur: Node = p.monde.placer_objet("lavande_1", ici + Vector2(8, 4))
	verifier(fleur.est_interactif() and p.monde.objet_proche(ici, p.humain.portee) == fleur, "seule sous la main, la lavande se cueille")
	verifier(p.hud._rien_d_utile() or p.hud._selection != fleur, "elle ne prive pas d'un repas")
	var silex: Node = p.monde.placer_objet("silex_sol", ici + Vector2(-20, 4))
	verifier(p.monde.objet_proche(ici, p.humain.portee) == silex, "un silex, même plus loin, passe avant elle")
	verifier(p.monde.objet_a_ramasser(ici, 56.0, ["ramasser", "cueillir"], func(_o): return false) == silex, "main tenue aussi")
	p.monde.retirer_objet(silex)
	var avant: int = E.quantite("herbes")
	fleur.agir(p.humain.membre_id)
	verifier(E.quantite("herbes") == avant + 1, "la lavande donne de l'herbe")
	verifier(load("res://scripts/repousse.gd").regle(D.objets["lavande_1"]).size() > 0, "elle revient ailleurs")
	var iris: Node = p.monde.placer_objet("iris_1", ici + Vector2(8, 4))
	avant = E.quantite("fibres")
	iris.agir(p.humain.membre_id)
	verifier(E.quantite("fibres") == avant + 2, "l'iris donne des fibres")


## La viande crue rend malade (Axel, 27/12) ; cuite, non ; jamais à en mourir.
func _viande_crue() -> void:
	var m: Dictionary = E.membres[0]
	var c: Dictionary = D.alimentation["cru"]
	E.ajouter({"viande_crue": 6, "viande_cuite": 1, "tisane": 1})
	E.manger(m["id"])
	verifier(E.quantite("viande_crue") == 6 and not E.est_malade(m), "de soi-même, on mange autre chose que la viande crue")
	E.manger(m["id"], "viande_crue")
	verifier(E.est_malade(m), "la viande crue rend malade")
	m["besoins"]["sante"] = 60.0
	E._maladie(m, 20.0)
	verifier(is_equal_approx(m["besoins"]["sante"], 55.0), "la santé baisse (%s)" % m["besoins"]["sante"])
	E._maladie(m, 20.0)
	m["besoins"]["sante"] = 16.0
	E._maladie(m, 20.0)
	verifier(m["besoins"]["sante"] == float(c["plancher"]), "jamais sous le plancher")
	m["besoins"]["sante"] = 5.0
	E._maladie(m, 1.0)
	verifier(m["besoins"]["sante"] == 5.0, "ni remontée par la maladie")
	E._maladie(m, 100.0)
	verifier(not E.est_malade(m), "elle passe")
	E.manger(m["id"], "viande_crue")
	E.manger(m["id"], "tisane")
	verifier(not E.est_malade(m), "une tisane guérit")
	E.creatif = true
	E.manger(m["id"], "viande_crue")
	E.creatif = false
	verifier(not E.est_malade(m), "rien en créatif")
	# à l'aube, en tribu : la viande crue en dernier, et elle coûte un peu de l'état
	E.gestion_tribu = true
	var garde: Dictionary = E.inventaire.duplicate()
	var etats := []
	for vivres in [{"viande_cuite": 40, "viande_crue": 40}, {"viande_crue": 40}]:
		E.inventaire.clear()
		E.inventaire.merge(vivres)
		E.etat_tribu = 50.0
		E._bilan_journalier()
		etats.append(E.etat_tribu)
		if vivres.size() == 2:
			verifier(E.quantite("viande_crue") == 40, "à l'aube, la viande crue reste tant qu'il y a autre chose")
	verifier(etats[1] < etats[0], "une tribu qui mange cru va moins bien (%s)" % str(etats))
	E.gestion_tribu = false
	E.inventaire.clear()
	E.inventaire.merge(garde)
	m["besoins"]["sante"] = 100.0


## La rive la plus proche d'une eau voulue, sur la terre.
func _rive(sale: bool) -> Vector2:
	for d in range(200, 9000, 60):
		for k in 24:
			var q := Vector2.from_angle(TAU * k / 24.0) * d
			if p.monde.eau_a(q) == 0:
				var e: Dictionary = p.monde.eau_proche(q, 30.0)
				if not e.is_empty() and (e["type"] == 2) == sale:
					return q
	return Vector2.INF


func _sel() -> void:
	_savoir("sel")
	var r := _recette("bouillir_sel")
	E.ajouter(r["cout"])
	var ici: Vector2 = p.humain.position
	verifier(not p.verifier_recette(r)["ok"], "loin de la mer, pas de sel (%s)" % p.verifier_recette(r)["raison"])
	p.humain.position = _rive(false)
	verifier(not p.verifier_recette(r)["ok"], "au bord d'une rivière non plus")
	E.ajouter({"gravats_ocre": 3})
	verifier(p.verifier_recette(_recette("laver_gravats_ocre"))["ok"], "les gravats d'ocre s'y lavent")
	p.humain.position = _rive(true)
	verifier(p.verifier_recette(r)["ok"], "au bord de la mer, l'eau se fait bouillir (%s)" % p.verifier_recette(r)["raison"])
	p.humain.position = ici


func _pressoir() -> void:
	var trans: Array = D.objets["pressoir"]["camp"]["transformations"]
	verifier(trans.any(func(t): return t["entree"].has("olive") and t["sortie"].has("huile")), "l'olive donne l'huile")
	verifier(trans.any(func(t): return t["entree"].has("raisin_sauvage") and t["sortie"].has("vin")), "le raisin donne le vin")
	verifier(T.etats.has("pressoir"), "le savoir du pressoir existe")
	verifier(D.objets.values().any(func(o): return o.get("ressource", {}).has("olive")), "des oliviers donnent des olives")


func _riz() -> void:
	_savoir("agriculture")
	var c: Node = p.monde.champs
	verifier(c.culture_de("riz_sauvage") == "riz", "le riz sauvage se sème")
	var sec: Vector2i = c.case_de(p.humain.position)
	for k in 200:
		if p.monde.eau_proche(c.centre(sec), 160.0).is_empty():
			break
		sec += Vector2i(8, 3)
	var bord: Vector2i = c.case_de(_rive(false))
	verifier(not c.au_bord("riz", sec), "loin de l'eau, le riz ne prend pas")
	verifier(c.au_bord("riz", bord), "au bord de la rivière, il prend")
	verifier(D.champs["cultures"].keys().all(func(k): return k == "riz" or c.au_bord(k, sec)), "les autres cultures poussent partout")


## De la viande en main, sans courir : le loup vient manger, et devient un chien qui garde et qui rabat.
func _chien() -> void:
	_savoir("chien")
	var h: Node = p.humain
	var loup: Node = p.monde.placer_objet("loup", h.position + Vector2(30, 0))
	verifier(not ElevageJeu.nourrissable(loup), "sans viande en main, le loup reste un loup")
	E.ajouter({"viande_crue": 6})
	E.equiper("viande_crue")
	verifier(ElevageJeu.nourrissable(loup), "la viande l'attire")
	E.temps_jeu = floorf(E.temps_jeu / 540.0) * 540.0 + 500.0
	loup._bouger(0.05)
	verifier(loup._proie == null, "il n'attaque pas la main qui le nourrit")
	for k in 4:
		loup.mache = 0.0
		loup.agir(h.membre_id)
	var chiens: Array = ElevageJeu.betes(p.monde).filter(func(b): return b.def["id"] == "chien")
	verifier(chiens.size() == 1, "quatre bouchées, et c'est un chien")
	if chiens.is_empty():
		return
	var c: Node = chiens[0]
	c.rester()
	for j in 5:
		c.etat["jour"] = -1
		ElevageJeu._jour(p.monde, [c])
	verifier(is_instance_valid(c) and c in p.monde.places and int(c.etat["sauvage"]) == 0, "libre, sans enclos, il reste")
	verifier(ElevageJeu.chien(p.monde, c.position + Vector2(60, 0), 100.0) == c, "il garde ce qui l'entoure")
	verifier(ElevageJeu.chien(p.monde, c.position + Vector2(600, 0), 100.0) == null, "mais pas plus loin")
	p.hud.ouvrir_bete(c)
	verifier(p.hud.find_child("Abattre", true, false) == null, "on n'abat pas son chien")
	p.hud.fermer_panneau()
	var d: Dictionary = c.vers_dict()
	verifier(d["elevage"]["ne"] == false, "il se sauvegarde comme les autres bêtes")


func _poules_et_plumes() -> void:
	var o: Node = p.monde.placer_objet("perdrix", p.humain.position + Vector2(40, 10))
	for k in 30:
		E.temps_jeu += 1.0
		o._perdre_une_plume({"plume": 0.35})
	var plumes: Array = p.monde.places.filter(func(q): return is_instance_valid(q) and q.def["id"] == "plume_sol")
	verifier(plumes.size() > 3 and plumes.size() < 22, "un envol sur trois environ laisse une plume (%d sur 30)" % plumes.size())
	if not plumes.is_empty():
		plumes[0].agir(p.humain.membre_id)
		verifier(E.quantite("plume") == 1, "la plume se ramasse")
	verifier(D.objets["poulailler"]["camp"]["cycle_jour"]["produit"].has("oeuf"), "le poulailler donne des œufs")


## Le canal de terre partage le réseau de l'autre : même grille, même eau.
func _canal_de_terre() -> void:
	var k: Node = p.monde
	verifier(k.clotures("canal_terre") == k.canaux and k.clotures("canal") == k.canaux, "les deux canaux sont du même réseau")
	var bord := Vector2i.MAX
	for r in range(0, 400):
		var q: Vector2 = _rive(false) + Vector2.from_angle(r * 0.7) * r * 0.2
		var c: Vector2i = Grille.case_de(q)
		if k.eau_a(Grille.centre_de(c)) == 0 and [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(func(d): return k.eau_a(Grille.centre_de(c + d)) in [1, 3, 4]):
			bord = c
			break
	k.placer_objet("canal_terre", Grille.centre_de(bord))
	k.canaux.a_jour()
	verifier(k.canaux.coule.has(bord), "l'eau entre dans le canal de terre")


func _outils() -> void:
	E.inventaire.clear()
	E.ajouter({"baton_fouir": 1})
	E.equiper("baton_fouir")
	verifier(E.effet_outils("cueillir", false, "legume")["rendement"] == 2.0, "le bâton à fouir déterre deux fois plus de racines")
	verifier(E.effet_outils("cueillir")["rendement"] == 1.0, "mais ne cueille pas mieux les baies")
	var igname: Node = p.monde.placer_objet("igname_sauvage_1", p.humain.position + Vector2(20, 0))
	verifier(not Degager.vise(igname), "il la déterre au lieu de l'arracher")
	E.ajouter({"hache_cuivre": 1})
	E.equiper("hache_cuivre")
	verifier(E.effet_outils("abattre")["duree"] < 0.5, "la hache de cuivre abat vite")


## Ce que les ateliers demandent est ce qu'il fallait : fonte à affiner, plomb, cendre, coton, essence.
func _ateliers() -> void:
	var fait := func(o: String) -> Array: return D.objets[o]["camp"]["transformations"]
	var hf: Array = fait.call("haut_fourneau")
	verifier(hf.any(func(t): return t["sortie"].has("fonte")) and hf.any(func(t): return t["entree"].has("fonte") and t["sortie"].has("fer")), "la fonte coule, puis s'affine en fer")
	verifier(fait.call("four_fondeur").any(func(t): return t["sortie"].has("plomb")), "la galène donne du plomb")
	verifier(fait.call("four_fondeur").any(func(t): return t["sortie"].has("perles_verre") and t["entree"].has("herbes")), "le verre demande de la cendre d'herbes")
	verifier(D.recettes.any(func(r): return r["id"] == "imprimer_livre" and r["produit"].get("plomb", 0) == 1), "les lettres de plomb resservent")
	verifier(D.commerce["etals"].values().any(func(e): return e.any(func(o): return o["sortie"].has("coton"))), "le coton vient des caravanes")
	verifier(D.objets["garage"]["camp"]["courant"].has("carburant"), "l'automobile boit du pétrole")
