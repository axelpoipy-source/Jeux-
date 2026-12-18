extends SceneTree
## Faune de la carte vue de dessus (demande d'Axel du 18/12) : après deux minutes de jeu à ×4,
## chaque bête est encore dans son biome et chaque harde reste groupée.
## Usage : godot --headless --path . -s tests/test_faune_carte.gd
var _p: Node
var _n := 0
var _ok := true
func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_faune_test.json"
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
func _bilan(t: String) -> void:
	var hors := 0
	var betes := 0
	var etal := []
	var vus := {}
	for e in _p.monde.morceaux.values():
		for o in e["noeuds"]:
			if not is_instance_valid(o) or not ("troupeau" in o) or o.biome == "":
				continue
			betes += 1
			if _p.monde.biome_a(o.position) != o.biome:
				hors += 1
			if not o.troupeau.is_empty() and not vus.has(o.troupeau["membres"][0]):
				vus[o.troupeau["membres"][0]] = true
				var c := Vector2.ZERO
				for m in o.troupeau["membres"]:
					c += m.position
				c /= o.troupeau["membres"].size()
				var mx := 0.0
				for m in o.troupeau["membres"]:
					mx = maxf(mx, m.position.distance_to(c))
				etal.append(int(mx))
	print("%s : %d bêtes, %d hors de leur biome, étalements %s" % [t, betes, hors, etal])
	var groupe := true
	for e in etal:
		if e > 120:
			groupe = false
	print(("ok " if hors == 0 else "ÉCHEC ") + "%s : chaque bête dans son biome" % t)
	print(("ok " if groupe else "ÉCHEC ") + "%s : hardes groupées (moins de 120 unités du centre)" % t)
	if hors != 0 or not groupe or betes == 0:
		_ok = false
func _process(_d: float) -> bool:
	_n += 1
	if _n == 3:
		_p.nouvelle_partie(7)
		Engine.time_scale = 4.0
	if _n == 10:
		_p.hud.fermer_panneau()
		_bilan("départ")
	if _n == 900:
		_bilan("~1 min")
	if _n == 1800:
		_bilan("~2 min")
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
	return false
