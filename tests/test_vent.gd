extends SceneTree
## Vérifie le vent : sans vent ni rafale, les plantes ne bougent pas ; en tempête, elles restent
## penchées d'un seul côté ; par temps clair, des brises ponctuelles les font plier puis revenir.
## Usage : godot --headless --path . -s tests/test_vent.gd

var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _mesurer(meteo: Node, E: Node, id: String, duree: float) -> Array:
	var m: Dictionary = root.get_node("Donnees").meteo["temps"][id].duplicate()
	m["id"] = id
	m["force"] = 1.0
	m["periode"] = 3
	meteo._vent = 0.0
	meteo._vitesse_vent = 0.0
	var res := []
	var t := 0.0
	while t < duree:
		E.temps_jeu += 0.05
		meteo._souffler(m, 0.05)
		if t > 3.0:
			res.append(meteo._vent)
		t += 0.05
	return res


func _initialize() -> void:
	var E: Node = root.get_node("Etat")
	await process_frame
	E.nouvelle_partie(5)
	E.en_cours = false
	var meteo = load("res://scenes/meteo.tscn").instantiate()
	meteo._bruit.seed = hash([5, "vent"])
	meteo._bruit.frequency = 1.0
	var calme := _mesurer(meteo, E, "brouillard", 120.0)
	verifier(calme.all(func(v): return absf(v) < 0.001), "sans vent, rien ne bouge")
	var tempete := _mesurer(meteo, E, "orage", 120.0)
	var signe := signf(tempete[0])
	verifier(tempete.all(func(v): return signf(v) == signe and absf(v) > 0.3), "en tempête, les plantes restent penchées du même côté")
	var clair := _mesurer(meteo, E, "clair", 600.0)
	var au_repos := clair.filter(func(v): return absf(v) < 0.01).size()
	var max_v: float = clair.reduce(func(a, v): return maxf(a, absf(v)), 0.0)
	verifier(au_repos > clair.size() / 3, "par temps clair, la végétation est le plus souvent immobile")
	verifier(max_v > 0.1 and max_v < 0.6, "mais des brises la font plier légèrement (max %.2f)" % max_v)
	meteo.free()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d échec(s)" % echecs)
	quit(echecs)
