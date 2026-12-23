extends SceneTree
## Une troisième personne rejoint la tribu au matin du cinquième jour (Axel, 23/12 ; data/camp.json
## « rencontres » « renfort ») : ni avant, ni deux fois, ni quand la tribu a déjà trois personnes.
## Elle vient à pied jusqu'au feu de la tribu, ou jusqu'au meneur s'il n'y a pas de feu.
## Usage : godot --headless --path . -s tests/test_renfort.gd
var _p: Node
var _ok := true
var _n := 0


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://test_renfort.json"
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _verifier(cond: bool, quoi: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + quoi)
	if not cond:
		_ok = false


## Passe au matin du jour dit (celui du compteur à l'écran), puis laisse le jeu le remarquer.
func _matin(jour: int) -> void:
	var E: Node = root.get_node("Etat")
	E.temps_jeu = 360.0 * (jour - 1) + 1.0
	for m in E.membres:
		for b in m["besoins"]:
			m["besoins"][b] = 100.0
	for k in 70:
		await process_frame


func _partie(graine: int, membres: int) -> void:
	await _p.nouvelle_partie(graine)
	_p.hud.fermer_panneau()
	paused = false
	for k in membres - 1:
		root.get_node("Etat").ajouter_membre(-1, 1)
	for k in 70:
		await process_frame


## Suit le nouveau venu jusqu'à ce qu'il soit près de « but » (secondes de jeu, jamais des images).
func _attendre_pres(h: Node2D, but: Callable, px: float) -> bool:
	var t0: float = root.get_node("Etat").temps_jeu
	while is_instance_valid(h) and root.get_node("Etat").temps_jeu - t0 < 40.0:
		if h.position.distance_to(but.call()) <= px and _p._venant == null:
			return true
		await process_frame
	return false


func _process(_d: float) -> bool:
	_n += 1
	if _n == 3:
		_jouer()
	return false


func _jouer() -> void:
	var E: Node = root.get_node("Etat")
	for graine in [7, 3]:
		await _partie(graine, 2)
		await _matin(4)
		_verifier(E.membres.size() == 2, "graine %d : personne au jour 4" % graine)
		await _matin(5)
		_verifier(E.membres.size() == 3, "graine %d : une troisième personne au jour 5" % graine)
		if E.membres.size() == 3:
			var h: Node2D = _p.humains[E.membres[2]["id"]]
			_verifier(int(E.membres[2]["variante"]) == 2, "elle ne ressemble pas au premier compagnon")
			_verifier(await _attendre_pres(h, func(): return _p.humain.position, 60.0), "sans feu, elle marche jusqu'au meneur")
		await _matin(6)
		_verifier(E.membres.size() == 3, "elle ne vient qu'une fois")

	# la tribu a son feu, le meneur est parti loin : le nouveau venu va au feu, même si elle va mal
	await _partie(7, 2)
	var feu: Node = _p.monde.placer_objet("feu_tribu", _p.humain.position + Vector2(0, 30))
	E.fixer_tribu()
	E.etat_tribu = 44.0        # sous « besoins_min » : un inconnu abordé refuserait
	E.aubes_au_camp = 0
	await _matin(5)
	_verifier(E.membres.size() == 3, "elle vient même quand la tribu va mal")
	if E.membres.size() == 3:
		var h: Node2D = _p.humains[E.membres[2]["id"]]
		_verifier(h.position.distance_to(feu.position) > 60.0, "elle paraît à l'écart du feu (%.0f)" % h.position.distance_to(feu.position))
		_verifier(await _attendre_pres(h, func(): return feu.position, 60.0), "elle marche jusqu'au feu")
		_verifier(str(E.membres[2]["tache"]) != "libre", "elle se rend utile au camp")

	await _partie(7, 3)
	await _matin(5)
	_verifier(E.membres.size() == 3, "personne de plus quand la tribu a déjà trois personnes")

	# encore seul au jour 5 : elle attend que le premier compagnon soit venu, puis vient au jour suivant
	await _partie(7, 1)
	await _matin(5)
	_verifier(E.membres.size() == 1, "elle n'arrive pas avant le premier compagnon")
	E.ajouter_membre(-1, 1)
	await _matin(6)
	_verifier(E.membres.size() == 3, "elle vient le jour qui suit la rencontre du premier compagnon")

	# partie reprise après le jour 5 : elle vient au matin suivant, pas au chargement
	await _partie(7, 2)
	_p._jour_vu = 6
	E.temps_jeu = 360.0 * 6 + 100.0
	E.jour = 6
	_p.sauvegarder()
	await _p.charger()
	paused = false
	for k in 70:
		await process_frame
	_verifier(E.membres.size() == 2, "rien au chargement d'une vieille partie")
	await _matin(8)
	_verifier(E.membres.size() == 3, "elle vient au matin suivant d'une vieille partie")

	E.effacer_sauvegarde()
	print("test_renfort : ", "RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
