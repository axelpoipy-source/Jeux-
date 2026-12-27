extends SceneTree
## Les champs que l'on fait soi-même (demande d'Axel, 24/12) : on bêche la terre à la houe dans la forme
## qu'on veut, on y sème, ça pousse sauf l'hiver, on moissonne ; les villageois entretiennent ; une partie
## d'avant garde ses champs.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_champs.gd

var _ok := true
var _n := 0
var p: Node
var E: Node
var D: Node
var T: Node
var C: GDScript
var c: Node                  # les champs
var _suite: Array = []       # étapes à attendre : [condition, suite, secondes de jeu au plus, texte]
var _t := 0.0
var _vus := {}


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	_ok = _ok and cond


func _initialize() -> void:
	E = root.get_node("Etat")
	D = root.get_node("Donnees")
	T = root.get_node("Technologies")
	C = load("res://scripts/champs.gd")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_champs.json"
	E.effacer_sauvegarde()
	E.evenement.connect(func(id): _vus[id] = int(_vus.get(id, 0)) + 1)
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)


func _process(d: float) -> bool:
	_n += 1
	if _n == 3:
		p.nouvelle_partie(7)
	if _n < 14:
		return false
	if _n == 14:
		p.hud.fermer_panneau()
		c = p.monde.champs
		_donnees()
		_un_par_un()
		return false
	_t += d
	if not _suite.is_empty():
		var e: Array = _suite[0]
		if not e[0].call() and _t < e[2]:
			return false
		verifier(e[0].call(), e[3])
		_suite.pop_front()
		_t = 0.0
		e[1].call()
		return false
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true


func _donnees() -> void:
	var mal := []
	for id in C.conf()["cultures"]:
		var q: Dictionary = C.culture(id)
		if not ResourceLoader.exists("res://assets/" + str(C.conf()["dessins"]) % id) or not D.ressources.has(q["recolte"]):
			mal.append(id)
		for g in q["graines"]:
			if not D.ressources.has(g) or C.culture_de(g) != id:
				mal.append(g)
	verifier(mal.is_empty(), "chaque culture a son dessin, sa récolte et ses graines %s" % [mal])
	var jour := float(D.population["tribu"]["duree_jour_s"])
	var saison := jour * float(D.saisons["duree_jours"])
	# la partie commence en été : deux saisons pour pousser, puis l'hiver
	verifier(absf(C.pousse_a(saison * 2.0) - C.pousse_a(0.0) - saison * 2.0) < 0.1 and absf(C.pousse_a(saison * 3.0) - C.pousse_a(saison * 2.0)) < 0.1 \
		and absf(C.pousse_a(saison * 4.0) - C.pousse_a(saison * 3.0) - saison) < 0.1, "tout pousse du printemps à l'automne, rien l'hiver")
	verifier(not D.recettes.any(func(r): return r.get("camp", false) and str(r.get("place_objet", "")).begins_with("champ") and r["place_objet"] != "champ_solaire"), "plus de champ à poser comme un bâtiment")
	var s: Array = Pistes_sources("ble_amidonnier")
	verifier(s.any(func(x): return x.get("objet", "") == "culture_mure"), "le livre dit que le blé vient d'un champ")


func Pistes_sources(id: String) -> Array:
	return load("res://scripts/pistes.gd").sources(id)


## Un pré nu autour du personnage.
var _m := Vector2i.ZERO


func _nettoyer(r := 150.0) -> void:
	for o in p.monde.autour(p.humain.position, r):
		if not o.def.has("recrue"):
			p.monde.retirer_objet(o)


func _trouver_pre() -> void:
	for k in 600:
		var q: Vector2 = p.humain.position + Vector2.from_angle(k * 2.4) * (4.0 * k)
		if not p.monde.morceaux.has(p.monde.morceau_de(q)):
			continue
		p.humain.position = q
		_nettoyer()
		_m = c.case_de(q)
		var bon := true
		for y in range(-5, 6):
			for x in range(-7, 8):
				bon = bon and c.bechable(_m + Vector2i(x, y))["ok"]
		if bon:
			return
	verifier(false, "un pré à bêcher")


func _un_par_un() -> void:
	_trouver_pre()
	var id: int = p.humain.membre_id
	verifier(not c.commencer(p.humain.position, p.humain), "sans houe, toucher l'herbe ne bêche rien")
	T.etats["agriculture"]["etat"] = "maitrisee"
	E.ajouter({"bois": 1, "pierre": 1, "cordelette": 1})
	p.combiner({"bois": 1, "pierre": 1, "cordelette": 1}, true)
	verifier(E.quantite("houe") == 1 and _vus.has("houe_faite"), "une houe : bois, pierre et cordelette")
	E.equiper("houe")
	verifier(p.humain._geste_outille("becher", p.humain.position + Vector2(20, 0)).contains("becher"), "la houe se voit en main et a son geste")
	p.humain.interrompre()
	var o: Node = c.parcelle(_m)
	verifier(o != null and o.def["id"] == "terre_a_becher" and o.verifier()["ok"], "houe en main, l'herbe se bêche")
	var brin: Node = p.monde.placer_objet("graminees_1", c.centre(_m))
	p.monde.places.erase(brin)
	p.monde.morceaux[p.monde.morceau_de(brin.position)]["noeuds"].append(brin)
	o.agir(id)
	verifier(c.vide(_m) and brin.is_queued_for_deletion() and p.monde.degage_a(c.centre(_m)), "la terre est ouverte, l'herbe est partie et ne reviendra pas")
	verifier(c._sol.get_used_cells().size() == 4, "la terre se dessine")
	# où l'on ne bêche pas
	var arbre: Node = p.monde.placer_objet("chene_1", c.centre(_m + Vector2i(3, 0)))
	p.monde.places.erase(arbre)
	p.monde.morceaux[p.monde.morceau_de(arbre.position)]["noeuds"].append(arbre)
	verifier(not c.bechable(_m + Vector2i(3, 0))["ok"], "pas sur un arbre : %s" % c.bechable(_m + Vector2i(3, 0))["raison"])
	p.monde.retirer_objet(arbre)
	var eau: Dictionary = p.monde.eau_proche(p.humain.position, 900.0)
	if not eau.is_empty():
		verifier(not c.bechable(c.case_de(eau["pos"]))["ok"], "ni dans l'eau")
	# semer
	var t: Node = c.parcelle(_m)
	verifier(t.def["id"] == "terre_a_semer" and not t.verifier()["ok"], "sans grains : %s" % t.verifier()["raison"])
	E.ajouter({"lentille_sauvage": 9})
	verifier(c.graine() == "", "les lentilles attendent leur savoir")
	E.ajouter({"engrain_sauvage": 2, "orge_sauvage": 3})
	verifier(c.graine() == "orge_sauvage", "à défaut de choix, la graine la plus abondante")
	c.choix = "engrain_sauvage"
	t.agir(id)
	verifier(str(c.cases[_m]["c"]) == "ble" and E.quantite("engrain_sauvage") == 1 and _vus.has("champ_construit"), "l'engrain choisi est semé, c'est le premier champ")
	verifier(c.action_de(_m) == "" and c.pourquoi_rien(c.centre(_m)) != "", "ça pousse : %s" % c.pourquoi_rien(c.centre(_m)))
	c.becher(_m + Vector2i(1, 0))
	c.semer(_m + Vector2i(1, 0))
	verifier(E.quantite("engrain_sauvage") == 1, "une poignée sème plusieurs cases")
	E.equiper("orge_sauvage")
	c.becher(_m + Vector2i(1, 1))          # sans houe en main la fonction bêche : c'est la parcelle qui l'exige
	c.semer(_m + Vector2i(1, 1))
	verifier(str(c.cases[_m + Vector2i(1, 1)]["c"]) == "orge", "la graine tenue passe avant")
	verifier(not p.camp.place_valide(p.camp.recette("batir_tas_bois"), c.centre(_m))["ok"], "on ne bâtit pas sur un champ semé")
	var e: Node = p.monde.enceinte
	verifier(not e.posable(e.case_de(c.centre(_m)), true)["ok"] and e.posable(e.case_de(c.centre(_m) - Vector2(0, 30)), true)["ok"], "une clôture passe à côté d'un champ semé, pas dedans")
	# pousser
	var ages := {}
	var t0: float = E.temps_jeu
	for k in 40:
		E.temps_jeu = t0 + k * 20.0
		ages[c.age(_m)] = true
	verifier(ages.size() == 5 and c.mure(_m), "cinq âges du semis à la moisson (%s)" % [ages.keys()])
	c._t = 1.0
	c._process(0.0)
	verifier(c._rangs.size() >= 2, "les rangs se dessinent")
	# moissonner, à la main puis à la faucille
	var g: Node = c.parcelle(_m)
	var ble: int = E.quantite("ble_amidonnier")
	var lent: float = g.duree_usage()
	E.ajouter({"faucille": 1})
	E.equiper("faucille")
	verifier(g.duree_usage() < lent, "la faucille moissonne plus vite")
	verifier(p.objet_a_portee(p.humain) != null and p.objet_a_portee(p.humain).def["id"] == "culture_mure", "le bouton d'action vise les épis mûrs")
	g.agir(id)
	verifier(E.quantite("ble_amidonnier") == ble + 2 and c.vide(_m) and _vus.has("cereales_cultivees"), "deux grains de blé, il reste du chaume")
	for s in [["araire", 3], ["charrue_lourde", 4], ["assolement_triennal", 5]]:
		T.etats[s[0]]["etat"] = "maitrisee"
		verifier(C.rendement() == s[1], "%s : %d grains par case" % s)
	for s in ["irrigation", "araire", "charrue_lourde", "assolement_triennal"]:
		T.etats[s]["etat"] = "cachee"
	# les lentilles, une fois leur savoir acquis
	T.etats["legumineuses"]["etat"] = "maitrisee"
	c.choix = "lentille_sauvage"
	c.semer(_m)
	verifier(str(c.cases[_m]["c"]) == "lentille" and _vus.has("champ_legumes_construit"), "le savoir des légumineuses ouvre les lentilles")
	T.etats["tissage"]["etat"] = "maitrisee"
	E.ajouter({"lin": 2})
	verifier(C.culture_de("lin") == "lin" and "lin" in C.graines(), "le tissage ouvre les champs de lin")
	# l'hiver
	var avant: float = E.temps_jeu
	E.temps_jeu = float(D.population["tribu"]["duree_jour_s"]) * 25.0
	verifier(C.morte_saison() and not c.peut_semer()["ok"], "pas de semis l'hiver : %s" % c.peut_semer()["raison"])
	E.temps_jeu = avant
	# à un invité
	c.changements()
	c.becher(_m + Vector2i(4, 4))
	var ch: Dictionary = p.monde.changements()
	verifier(ch["champs"].size() == 1, "seule la case qui change part chez les invités")
	c.oter(_m + Vector2i(4, 4))
	c.appliquer(ch["champs"])
	verifier(c.cases.has(_m + Vector2i(4, 4)), "et l'invité la dessine")
	verifier(p.monde.trouver({"cle": "_parcelle", "id": "terre_a_semer", "pos": c.centre(_m + Vector2i(4, 4))}) != null, "l'hôte retrouve la case que l'invité travaille")
	for x in c.cases.keys():
		c.oter(x)
	verifier(c._sol.get_used_cells().is_empty() and c._rangs.is_empty(), "tout ôté, plus rien ne se dessine")
	_au_doigt()


## Le doigt trace un champ en arc de cercle ; le personnage le bêche, puis le sème d'un second passage.
var _arc: Array = []


func _au_doigt() -> void:
	p.humain.position = c.centre(_m)
	E.equiper("houe")
	E.ajouter({"engrain_sauvage": 20})
	c.choix = "engrain_sauvage"
	for k in 13:
		_arc.append(c.centre(_m) + Vector2(-80 + k * 12, 14.0 + 26.0 * sin(k * 0.26)))
	verifier(p.toucher_monde(_arc[0]), "le doigt se pose : le tracé commence")
	for q in _arc.slice(1):
		p.glisser(q)
	p.relacher()
	var n: int = c.trace["cases"].size()
	verifier(n >= 12 and c._plan.get_used_cells().size() > n, "le champ à venir se dessine sous le doigt (%d cases)" % n)
	_suite.append([func(): return c.trace["cases"].is_empty() and not p.humain.occupe(), func(): _second_passage(n), 90.0, "tout le tracé est bêché"])


func _second_passage(n: int) -> void:
	verifier(c.cases.size() == n and c.cases.keys().all(c.vide), "la terre a la forme du geste (%d cases)" % c.cases.size())
	var forme := {}
	for x in c.cases:
		forme[x.y] = true
	verifier(forme.size() >= 2, "une forme libre, pas un carré")
	p.toucher_monde(_arc[2])
	verifier(c.trace["action"] == "semer", "repasser sur la terre bêchée, c'est semer")
	for q in _arc.slice(3, 7):
		p.glisser(q)
	p.relacher()
	_suite.append([func(): return c.trace["cases"].is_empty() and not p.humain.occupe(), _main_tenue, 40.0, "les cases touchées sont semées"])


func _main_tenue() -> void:
	var semees: int = c.cases.keys().filter(func(x): return not c.vide(x)).size()
	verifier(semees >= 4 and semees < c.cases.size(), "seulement celles-là (%d)" % semees)
	_avant = c.cases.size()
	Input.action_press("agir")
	_suite.append([func(): return c.cases.size() > _avant + 6 and c.cases.keys().filter(func(x): return not c.vide(x)).size() > semees + 4, _fin_main, 90.0,
		"la main tenue bêche en rond autour de soi, puis sème"])


var _avant := 0


func _fin_main() -> void:
	Input.action_release("agir")
	_suite.append([func(): return c.trace["cases"].is_empty(), _villageois, 3.0, "main relâchée, le travail s'arrête (%d cases)" % c.cases.size()])


func _villageois() -> void:
	# une bête de somme de moins : un villageois moissonne et ressème seul
	for x in c.cases.keys():
		c.oter(x)
	p.humain.interrompre()
	E.gestion_tribu = true
	E.etat_tribu = 100.0
	p.monde.placer_objet("feu_tribu", p.humain.position + Vector2(0, -60))
	for x in 4:
		c._poser(_m + Vector2i(x, 1), {"c": "orge", "t": E.temps_jeu - 5000.0, "av": ""})
	E.reserve["orge"] = 6
	verifier(p.camp.taches_possibles().any(func(q): return q["id"] == "cultiver"), "un champ : la tâche Cultiver se propose")
	var h: Node2D = _ajouter_adulte()
	h.confier("cultiver")
	var o: Node = p.camp.cible_pour(h, "cultiver")
	verifier(o != null and o.def["id"] == "culture_mure", "il va d'abord à ce qui est mûr")
	_suite.append([func(): return c.cases.values().all(func(e): return str(e["c"]) == "orge" and float(e["t"]) > E.temps_jeu - 200.0), _sauvegarde, 90.0,
		"il moissonne les quatre cases et les ressème en orge"])


func _ajouter_adulte() -> Node2D:
	var id: int = E.ajouter_membre(25.0)
	p.monde.position_arrivee = p.humain.position + Vector2(40, 20)
	if not p.humains.has(id) and p.has_method("_synchroniser_humains"):
		p._synchroniser_humains()
	return p.humains[id]


func _sauvegarde() -> void:
	verifier(_vus.has("cereales_cultivees"), "sa récolte compte")
	p.sauvegarder()
	var d: Dictionary = E.lire_sauvegarde()
	# une partie d'avant le 24/12 : un champ fini, un autre en chantier
	d["monde"]["places"].append({"id": "champ", "x": c.centre(_m).x + 90.0, "y": c.centre(_m).y + 60.0, "etat": {}})
	d["monde"]["places"].append({"id": "chantier", "x": c.centre(_m).x - 90.0, "y": c.centre(_m).y + 60.0,
		"etat": {"chantier": {"recette": "batir_champ_legumes", "depose": {"bois": 2}, "pris": {}}}})
	p.charger(d)
	_suite.append([func(): return p.monde != null and p.humain != null and p.monde._en_attente.is_empty() and p.monde.champs._anciens.is_empty(), _apres_charge, 20.0, "la partie se recharge"])


func _apres_charge() -> void:
	c = p.monde.champs
	verifier(range(4).all(func(x): return c.cases.has(_m + Vector2i(x, 1)) and str(c.cases[_m + Vector2i(x, 1)]["c"]) == "orge"), "les cases semées sont revenues")
	var ble: int = c.cases.values().filter(func(e): return e["c"] == "ble").size()
	verifier(ble >= 4, "l'ancien champ posé est devenu une parcelle de blé et d'orge (%d cases de blé)" % ble)
	verifier(c.cases.size() > 20 and not p.monde.places.any(func(o): return o.def["id"] in ["champ", "chantier"]), "le chantier de légumes est une terre bêchée (%d cases)" % c.cases.size())
	# mode créatif : tout pousse sous les yeux
	E.creatif = true
	c._poser(_m, {"c": "ble", "t": E.temps_jeu - 60.0, "av": ""})
	verifier(c.mure(_m), "en créatif, ça mûrit en une demi-minute")
	E.creatif = false
