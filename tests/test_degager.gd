extends SceneTree
## Dégager le sol (demande d'Axel, 23/12) : bâton à fouir en main, on enlève pour de bon herbes,
## buissons, souches et rochers ; la main tenue vide le cercle ; un bâtiment s'y pose ensuite ; rien
## ne revient après une sauvegarde ; sans l'outil, rien ne change.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_degager.gd

var _ok := true
var _n := 0
var p: Node
var E: Node
var D: Node
var De: GDScript
var _suite: Array = []       # étapes à attendre : [condition, suite, secondes de jeu au plus, texte]
var _t := 0.0


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	_ok = _ok and cond


func _initialize() -> void:
	E = root.get_node("Etat")
	D = root.get_node("Donnees")
	De = load("res://scripts/defrichage.gd")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_degager.json"
	E.effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)


func _process(d: float) -> bool:
	_n += 1
	if _n == 3:
		p.nouvelle_partie(1)
	if _n < 14:
		return false
	if _n == 14:
		p.hud.fermer_panneau()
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


## Rien autour : un terrain nu où poser ce qu'on essaie.
func _nettoyer() -> void:
	for o in p.monde.autour(p.humain.position, 130.0):
		if not o.def.has("comportement"):
			p.monde.retirer_objet(o)


func _poser(id: String, d: Vector2) -> Node:
	return p.monde.placer_objet(id, p.humain.position + d)


func _un_par_un() -> void:
	var m: Node = p.monde
	_nettoyer()
	root.get_node("Technologies").etats["taille_silex"]["etat"] = "maitrisee"
	var id: int = p.humain.membre_id
	var herbe := _poser("graminees_1", Vector2(20, 0))
	var brin := _poser("graminees_1", Vector2(26, 4))
	var roche := _poser("granit_1", Vector2(-30, 0))
	verifier(not De.vise(herbe) and not De.vise(roche), "sans le bâton, l'herbe se cueille et le rocher se casse au pic")
	verifier(not De.s_enleve(_poser("bloc_granite", Vector2(0, 60))), "un gros bloc à miner ne se déchausse pas")
	E.ajouter({"baton_fouir": 1, "biface": 1})
	E.equiper("baton_fouir")
	verifier(E.en_main() == "baton_fouir" and herbe.est_interactif() and roche.est_interactif(), "bâton en main : on les vise")
	verifier(m.objet_sous(roche.position - Vector2(0, 8)) == roche, "un toucher sur le rocher le trouve")
	herbe.agir(id)
	verifier(herbe.is_queued_for_deletion() and brin.is_queued_for_deletion(), "l'herbe part, le brin d'à côté aussi")
	var pierre: int = E.quantite("pierre")
	roche.agir(id)
	verifier(roche.is_queued_for_deletion() and E.quantite("pierre") == pierre + 2, "le rocher part et laisse 2 pierres")
	# l'arbre s'abat d'abord ; sa souche s'arrache ensuite
	var arbre := _poser("pin_1", Vector2(30, 0))
	verifier(not arbre.verifier()["ok"], "debout, un arbre ne se déterre pas")
	E.equiper("biface")
	while not arbre.epuise:
		arbre.agir(id)
	verifier(m.traces.dessin_a(["souche"], arbre.position) != null and not arbre.est_interactif(), "abattu, il laisse une souche")
	E.equiper("baton_fouir")
	verifier(arbre.est_interactif() and m.objet_sous(arbre.position) == arbre, "bâton en main, on touche la souche")
	var ou: Vector2 = arbre.position
	arbre.agir(id)
	verifier(arbre.is_queued_for_deletion() and m.traces.dessin_a(["souche"], ou) == null, "la souche est arrachée")
	# un fruitier : à part, et avec une hache sur soi
	var pommier := _poser("pommier_1", Vector2(30, 0))
	verifier(pommier.verifier()["ok"], "un pommier s'arrache, biface dans la barre")
	verifier(De.prochain(m, p.humain.position, p.humain.position, func(_o): return false) != pommier, "mais la main tenue l'épargne")
	E.retirer({"biface": 1})
	verifier(not pommier.verifier()["ok"], "sans hache ni biface, non")
	m.retirer_objet(pommier)
	# ce qui se ramasse va au sac, et ne se perd pas quand il est plein
	var silex := _poser("silex_sol", Vector2(20, 0))
	var n: int = E.quantite("silex")
	silex.agir(id)
	verifier(silex.is_queued_for_deletion() and E.quantite("silex") == n + 1, "un silex dégagé va au sac")
	silex = _poser("silex_sol", Vector2(20, 0))
	E.inventaire["pierre"] = 500
	verifier(silex.verifier().get("trop_lourd", false), "sac plein : le silex reste à terre")
	E.inventaire["pierre"] = 1
	m.retirer_objet(silex)
	var feu := _poser("feu_camp", Vector2(24, 0))
	verifier(not De.vise(feu), "un feu ne se dégage pas")
	m.retirer_objet(feu)
	# le petit décor des tuiles : chaque geste nettoie ce qui touche sa cible
	var ou2: Vector2 = p.humain.position + Vector2(20, 0)
	_poser("graminees_1", Vector2(20, 0)).agir(id)
	verifier(m.degage_a(ou2) and m.detail_au_sol(ou2, 14.0, ou2) == Vector2.INF and not m.degage_a(ou2 + Vector2(90, 0)), "le sol est net sous l'herbe enlevée, et pas plus loin")
	# une plante cachée (déjà cueillie, hors saison) ne revient pas sur le sol dégagé
	var cache := _poser("graminees_1", Vector2(20, 6))
	cache.visible = false
	De.mettre_a_nu(m, ou2, 20.0)
	verifier(cache.is_queued_for_deletion(), "une plante cachée ne ressortira pas du sol dégagé")
	# le cercle fini par un invité, refait chez l'hôte ; le changement repart vers les autres
	m.changements()
	var la: Vector2 = p.humain.position + Vector2(-60, 0)
	p.ensemble._executer(0, p.humain, "finir_cercle", [la + Vector2(900, 0)])
	verifier(not m.degage_a(la + Vector2(900, 0)), "un invité ne dégage pas au loin")
	p.ensemble._executer(0, p.humain, "finir_cercle", [la])
	verifier(m.degage_a(la) and m.changements().get("nus", []).size() > 60, "le cercle d'un invité est dégagé pour tous")
	var t0 := Time.get_ticks_usec()
	for k in 100:
		De.prochain(m, la, p.humain.position, func(_o): return false)
	print("recherche dans le cercle : %.2f ms" % ((Time.get_ticks_usec() - t0) / 100000.0))
	for o in m._tous():
		if is_instance_valid(o) and "def" in o and De.vise(o) and (o.def.has("comportement") or o.def.has("passage") or m.camp.se_batit(o)):
			verifier(false, "%s ne devrait pas se dégager" % o.def["id"])
	_cercle()


## La main tenue : un vrai coin de nature, vidé par le personnage, puis un abri posé dessus.
var _centre := Vector2.ZERO
var _cles: Array = []
var _roche: Node
var _petit := 0


## Cailloux, touffes et fleurs des tuiles dans le cercle.
func _nb_details() -> int:
	return p.monde._cases_du_cercle(_centre, 56.0).filter(func(c): return p.monde._details.get_cell_source_id(c) != -1).size()


func _cercle() -> void:
	var m: Node = p.monde
	# le premier endroit du monde où au moins 5 choses poussent autour du personnage
	for k in 400:
		var q: Vector2 = p.humain.position + Vector2.from_angle(k * 2.4) * (140.0 + k)
		if m.eau_a(q) != 0 or not m.libre(q, 8.0) or not m.morceaux.has(m.morceau_de(q)):
			continue
		var l: Array = m.autour(q, 50.0).filter(func(o): return o.cle != "" and De.s_enleve(o) and (o.def.get("a_defaut", false) or not o.def.has("ressource")))
		if l.size() >= 5 and m.detail_au_sol(q, 50.0, q) != Vector2.INF and not m.autour(q, 60.0).any(func(o): return o.rayon_solide > 0.0 and (not De.s_enleve(o) or o.def.get("categorie", "") == "fruitier")) \
				and [0, 1, 2, 3, 4, 5, 6, 7].all(func(i): return m.eau_a(q + Vector2.from_angle(i * TAU / 8) * 60.0) == 0):
			_centre = q
			break
	verifier(_centre != Vector2.ZERO, "un coin de nature à dégager")
	p.humain.position = _centre
	_petit = _nb_details()
	_roche = m.placer_objet("granit_2", _centre + Vector2(30, 0))
	_cles = m.autour(_centre, 50.0).filter(func(o): return o.cle != "" and De.vise(o)).map(func(o): return o.cle)
	Input.action_press("agir")
	_suite.append([func(): return p._cercle != null and p.humain._outil_anim.contains("fouir"), func(): pass, 6.0,
		"la main tenue : le cercle se dessine, le bâton travaille"])
	_suite.append([func(): return De.prochain(p.monde, _centre, p.humain.position, func(_o): return false) == null and not p.humain.occupe(),
		_apres_cercle, 240.0, "tout le cercle est dégagé (%d choses de la nature et un rocher)" % _cles.size()])


func _apres_cercle() -> void:
	verifier(p.humain.position.distance_to(_centre) < 80.0, "sans s'éloigner")
	verifier(not is_instance_valid(_roche) and _cles.all(func(c): return p.monde.retires.has(c)), "herbes, buissons et rocher sont partis pour de bon")
	verifier(_petit > 0 and _nb_details() == 0, "le petit décor du sol aussi (%d cases)" % _petit)
	verifier(range(0, 360, 15).all(func(a): return p.monde.degage_a(_centre + Vector2.from_angle(deg_to_rad(a)) * 54.0)), "tout le cercle est marqué dégagé : rien n'y repoussera")
	Input.action_release("agir")
	p.humain.position = _centre + Vector2(0, 45)
	var r: Dictionary = D.recettes.filter(func(x): return x.get("place_objet", "") == "abri_branches")[0]
	var v: Dictionary = p.camp.place_valide(r, _centre + Vector2(0, 10))
	verifier(v["ok"], "on peut y poser : %s (%s)" % [r["nom"], v["raison"]])
	_suite.append([func(): return p._cercle == null, _sauvegarde, 2.0, "main relâchée, le cercle s'efface"])


func _sauvegarde() -> void:
	p.sauvegarder()
	p.charger(E.lire_sauvegarde() if E.has_method("lire_sauvegarde") else {})
	_suite.append([func(): return p.monde != null and p.humain != null and p.monde.morceaux.has(p.monde.morceau_de(_centre)) and p.monde._en_attente.is_empty(),
		func(): verifier(not _cles.is_empty() and not p.monde._tous().any(func(o): return "cle" in o and o.cle in _cles) \
			and _nb_details() == 0 and p.monde.degage_a(_centre), "partie rechargée : le terrain est resté nu"),
		20.0, "la partie se recharge"])
