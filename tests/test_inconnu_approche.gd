extends SceneTree
## L'inconnu du départ, jamais rencontré, vient près du meneur à l'aube (data/camp.json
## « rencontres » « approche_apres_aubes ») : critique du 23/12, quatre jours seul sans le voir.
## Ce n'est pas une rencontre de plus : il n'y a toujours qu'un inconnu sur la carte.
var _p: Node
var _n := 0
var _ok := true


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://test_inconnu_approche.json"
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _inconnus() -> Array:
	var l: Array = []
	for o in _p.monde.places:
		if is_instance_valid(o) and not o.is_queued_for_deletion() and o.def.get("id", "") == "etranger" and not o.epuise:
			l.append(o)
	return l


func _verifier(cond: bool, quoi: String) -> void:
	if not cond:
		_ok = false
		print("ÉCHEC : ", quoi)


func _process(_d: float) -> bool:
	_n += 1
	if _n == 3:
		_p.nouvelle_partie(7)
	elif _n == 12:
		var E: Node = root.get_node("Etat")
		var rc: Dictionary = root.get_node("Donnees").camp["rencontres"]
		var avant: Array = _inconnus()
		_verifier(avant.size() == 1, "un seul inconnu au départ (%d)" % avant.size())
		var h: Node = _p.humain
		# le meneur est parti loin, sur la terre ferme ; l'inconnu est resté au départ
		var depart: Vector2 = h.position
		for k in 16:
			var q: Vector2 = depart + Vector2(450, 0).rotated(TAU * k / 16.0)
			_p.monde.suivre(q, true)
			if _p.monde.eau_a(q) == 0 and _p.monde.libre(q, 10.0) and avant[0].position.distance_to(q) > 300.0:
				h.position = q
				break
		_verifier(avant[0].position.distance_to(h.position) > 300.0, "l'inconnu est loin")
		E.signaler("aube_levee")
		var apres: Array = _inconnus()
		var d: Array = rc["approche_px"]
		if int(rc.get("approche_apres_aubes", 1)) <= 1:
			_verifier(apres.size() == 1, "toujours un seul inconnu (%d)" % apres.size())
			if apres.size() == 1:
				var dist: float = apres[0].position.distance_to(h.position)
				_verifier(dist <= float(d[1]) + 1.0, "l'inconnu s'est approché (%.0f)" % dist)
		# avec un compagnon, plus personne ne s'approche
		E.ajouter_membre(-1)
		h.position = depart + (h.position - depart).rotated(PI)
		E.signaler("aube_levee")
		var plus: Array = _inconnus()
		_verifier(plus.size() == 1 and plus[0].position.distance_to(h.position) > 300.0, "à deux, l'inconnu ne bouge plus")
		print("test_inconnu_approche : ", "RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
		return true
	return false
