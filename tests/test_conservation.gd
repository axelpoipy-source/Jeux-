extends SceneTree
## La nourriture se dégrade selon ce que c'est et selon la façon dont elle est rangée (demande d'Axel du
## 24/12) : chaque aliment a sa durée, le ballot à terre use plus vite que le sac, la fosse et le grenier
## bien moins ; la plus vieille part d'abord, déplacer ne rajeunit pas, tout survit à la sauvegarde.
## Usage : godot --headless --path . -s tests/test_conservation.gd

var _p: Node
var _n := 0
var _ok := true
var C: GDScript


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_conservation_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	C = load("res://scripts/conservation.gd")


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _process(_delta: float) -> bool:
	_n += 1
	var E: Node = root.get_node("Etat")
	if _n == 3:
		_p.nouvelle_partie(7)
	if _n == 10:
		_p.hud.fermer_panneau()
		_p.hud.guide.arreter()
		_donnees()
		_sac(E)
		_ballot(E)
		_reserve(E)
		_invite(E)
		_creatif(E)
		_ecran(E)
	if _n == 20:
		_livre(E)
	if _n == 30:
		E.effacer_sauvegarde()
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
	return false


func _donnees() -> void:
	var D: Node = root.get_node("Donnees")
	var sans: Array = D.ressources.keys().filter(func(id): return D.ressources[id].has("aliment") and C.jours(id) <= 0.0)
	verifier(sans.is_empty(), "chaque aliment a sa durée %s" % [sans])
	var inconnus: Array = D.conservation["jours"].keys().filter(func(id): return not D.ressources.has(id))
	verifier(inconnus.is_empty(), "chaque durée nomme une ressource ou une famille %s" % [inconnus])
	verifier(C.jours("viande_crue") < C.jours("viande_cuite") and C.jours("viande_cuite") < C.jours("viande_sechee"), "crue, cuite, séchée : de mieux en mieux")
	verifier(C.jours("bois") == 0.0, "le bois ne se gâte pas")


func _sac(E: Node) -> void:
	E.inventaire.clear()
	E.reserve.clear()
	var j: float = C.jours("viande_crue")
	E.ajouter({"viande_crue": 4, "noisette": 4, "bois": 2})
	E.vieillir_vivres(j * 0.6)
	E.ajouter({"viande_crue": 3})
	verifier(absf(E.fraicheur("sac", "viande_crue") - 0.4) < 0.01, "la fraîcheur montre la plus vieille")
	E.retirer({"viande_crue": 1})
	E.vieillir_vivres(j * 0.5)
	verifier(E.quantite_sac("viande_crue") == 3, "la vieille viande se gâte, celle d'hier reste (%d)" % E.quantite_sac("viande_crue"))
	verifier(E.quantite_sac("noisette") == 4 and E.quantite_sac("bois") == 2, "les noisettes tiennent, le bois aussi")
	verifier(E.evenements_vus.has("nourriture_perdue"), "la perte donne l'idée de mieux garder ses vivres")
	# le temps du jeu suffit, sans tribu ni camp
	E.temps_jeu += 360.0 * j
	E._garder_vivres()
	verifier(E.quantite_sac("viande_crue") == 0, "le temps qui passe suffit")
	E.ajouter({"mure": 5})
	E.vieillir_vivres(C.jours("mure") * 0.5)
	var d: Dictionary = JSON.parse_string(JSON.stringify(E.vers_dict()))
	E.garde_sac = {}
	E.depuis_dict(d)
	verifier(absf(E.fraicheur("sac", "mure") - 0.5) < 0.01, "la sauvegarde retient l'âge des vivres")
	d.erase("garde_sac")
	E.depuis_dict(d)
	verifier(E.fraicheur("sac", "mure") == 1.0, "une ancienne partie repart avec des vivres frais")


func _ballot(E: Node) -> void:
	E.inventaire.clear()
	E.ajouter({"poisson_cru": 6})
	var j: float = C.jours("poisson_cru")
	E.vieillir_vivres(j * 0.3)
	_p.camp.poser_a_terre("poisson_cru", 3)
	var ballots: Array = _p.monde.places.filter(func(o): return is_instance_valid(o) and not o.contenu.is_empty())
	verifier(ballots.size() == 1, "le poisson est à terre")
	if ballots.is_empty():
		return
	var b: Node = ballots[0]
	E.vieillir_vivres(j * 0.2)
	var terre: float = C.fraicheur(b.garde, b.contenu, "poisson_cru")
	verifier(terre < E.fraicheur("sac", "poisson_cru") - 0.05, "à terre, il s'abîme plus vite qu'au sac")
	b.depuis_dict(JSON.parse_string(JSON.stringify(b.vers_dict())))
	verifier(absf(C.fraicheur(b.garde, b.contenu, "poisson_cru") - terre) < 0.01, "le ballot se souvient de son âge")
	E.inventaire.clear()
	E.garde_sac = {}
	b._reprendre_ballot()
	verifier(E.quantite_sac("poisson_cru") == 3 and absf(E.fraicheur("sac", "poisson_cru") - terre) < 0.01, "le reprendre ne le rajeunit pas")
	_p.camp.poser_a_terre("poisson_cru", 3)
	E.vieillir_vivres(j)
	verifier(not _p.monde.places.any(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion() and not o.contenu.is_empty()),
		"un ballot dont tout est gâté disparaît")


func _reserve(E: Node) -> void:
	var k: Node = _p.monde
	var h: Node2D = _p.humain
	k.placer_objet("feu_tribu", h.position + Vector2(30, 0))
	E.fixer_tribu()
	_p.camp.maj_reserve()
	_p.camp._maj_effets()
	E.inventaire.clear()
	E.reserve.clear()
	verifier(E.capacite_reserve > 0.0, "la réserve est là")
	E.ajouter({"viande_crue": 4})
	var j: float = C.jours("viande_crue")
	E.vieillir_vivres(j * 0.5)
	E.deposer("viande_crue", 2)
	verifier(absf(E.fraicheur("reserve", "viande_crue") - 0.5) < 0.01, "ranger ne rajeunit pas")
	E.reprendre("viande_crue", 1)
	verifier(absf(E.fraicheur("sac", "viande_crue") - 0.5) < 0.01, "reprendre non plus")
	E.deposer("viande_crue", 3)
	var peau: float = C.facteur("reserve", "viande_crue")
	k.placer_objet("fosse_reserve", h.position + Vector2(70, 40))
	k.placer_objet("grenier", h.position + Vector2(-70, 40))
	_p.camp._maj_effets()
	verifier(C.facteur("reserve", "viande_crue") < peau * 0.5 and C.facteur("sac", "viande_crue") == 1.0, "la fosse garde la viande, pas celle du sac")
	verifier(C.facteur("reserve", "engrain_sauvage") < 0.5 and C.facteur("reserve", "mure") < C.facteur("sac", "mure"), "le grenier garde les grains, par famille")
	E.vieillir_vivres(j * 0.8)
	verifier(int(E.reserve.get("viande_crue", 0)) == 4, "dans la fosse, la viande a tenu")


func _invite(E: Node) -> void:
	E.au_nom_de(99, false, func(): E.ajouter({"champignons": 4}))
	E.vieillir_vivres(C.jours("champignons") * 0.5)
	verifier(absf(float(E.sac_de(99)["garde_sac"]["champignons"][0][1]) - 0.5) < 0.01, "le sac d'un autre joueur vieillit aussi")
	E.au_nom_de(99, false, func(): E.retirer({"champignons": 1}))
	E.vieillir_vivres(C.jours("champignons"))
	verifier(E.sacs[99]["inventaire"].is_empty(), "et ses vivres se gâtent")
	E.sacs.erase(99)


func _creatif(E: Node) -> void:
	E.inventaire.clear()
	E.ajouter({"mure": 3})
	E.creatif = true
	E.temps_jeu += 360.0 * 20
	E._process(0.01)
	verifier(int(E.inventaire["mure"]) == 3, "en créatif, rien ne se gâte")
	E.creatif = false
	E._vieilli_a = E.temps_jeu


func _ecran(E: Node) -> void:
	E.ajouter({"bois": 1})
	_p.hud.basculer("sac")
	var traits: Array = _p.hud._panneau.find_children("Fraicheur", "", true, false)
	verifier(traits.size() == 1, "au sac, la nourriture seule porte le temps qui lui reste")
	verifier(C.phrase("sac", "mure") == "Se garde encore 3 jours (18 min)." and C.phrase("sac", "bois") == "", "la fiche dit combien de temps il reste")
	verifier(C.en_clair(2.5) == "2,5 jours" and C.en_clair(1.0) == "1 jour" and C.en_clair(1.8) == "1,8 jour" and C.en_clair(0.7) == "4 minutes", "les durées se lisent sans calcul")
	var T: Node = root.get_node("Technologies")
	var noms := func(id): return C.conseils(id).map(func(c): return c["nom"])
	for t in T.etats:
		T.etats[t]["etat"] = "cachee"
	verifier(not ("viande séchée" in noms.call("viande_crue")), "un savoir caché n'est pas dévoilé")
	for t in T.etats:
		T.etats[t]["etat"] = "maitrisee"
	verifier("viande séchée" in noms.call("viande_crue") and "fosse de réserve" in noms.call("viande_crue"), "viande crue : la sécher, ou la fosse %s" % [noms.call("viande_crue")])
	verifier("grenier" in noms.call("orge"), "grains : le grenier %s" % [noms.call("orge")])
	var sans: Array = root.get_node("Donnees").ressources.keys().filter(func(id): return C.jours(id) > 0.0 and C.conseils(id).is_empty())
	verifier(sans.is_empty(), "chaque aliment a au moins un moyen de mieux se garder %s" % [sans])
	_p.hud.fermer_panneau()


func _livre(E: Node) -> void:
	E.ressources_connues["viande_crue"] = true
	_p.hud.ouvrir_ressource("viande_crue")
	verifier(_p.hud.find_child("Garde", true, false) != null, "la page du livre dit combien de jours elle se garde")
