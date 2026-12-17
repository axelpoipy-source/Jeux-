extends SceneTree
## Vérifie les oiseaux et la pêche : un oiseau s'envole et disparaît quand l'homme approche,
## puis revient se poser ; le poisson ne se pêche qu'avec la pêche en apprentissage et un harpon.
## Usage : godot --headless --path . -s tests/test_oiseaux.gd

var p: Node
var E: Node
var T: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	E.effacer_sauvegarde()
	p = load("res://scenes/partie.tscn").instantiate()
	root.add_child(p)
	_jouer()


func _jouer() -> void:
	await process_frame
	# une graine avec un oiseau au sol et une rivière à poissons
	var oiseau: Node = null
	var poisson: Node = null
	for g in range(1, 80):
		p.nouvelle_partie(g)
		await process_frame
		oiseau = null
		poisson = null
		for o in p.monde.tous_les_objets():
			if not is_instance_valid(o):
				continue
			var cr: Dictionary = o.def.get("comportement", {}).get("craintif", {})
			if oiseau == null and cr.get("envol", false):
				oiseau = o
			if poisson == null and o.def["id"] == "poisson":
				poisson = o
		if oiseau and poisson:
			break
	verifier(oiseau != null and poisson != null, "le monde a des oiseaux et des poissons")
	if oiseau == null or poisson == null:
		return _fin()
	E.temps_jeu = 10.0  # en plein jour
	p.humain.placer(oiseau.position.x + 200)
	await process_frame
	var x0: float = oiseau._x_origine
	p.humain.placer(oiseau.position.x + 10)
	var parti := false
	for i in 200:
		await create_timer(0.05).timeout
		if not oiseau.visible:
			parti = true
			break
	verifier(parti, "l'oiseau s'envole et disparaît quand on l'approche")
	verifier(oiseau.position.y < p.monde.hauteur_sol(oiseau.position.x) - 50, "il est monté dans le ciel")
	p.humain.placer(x0 + 400)
	oiseau._cache_restant = 0.0
	var revenu := false
	for i in 300:
		await create_timer(0.05).timeout
		if oiseau._peur == "calme":
			revenu = true
			break
	verifier(revenu and abs(oiseau.position.x - x0) < 2.0, "il revient se poser à sa place")

	verifier(not poisson.verifier()["ok"], "sans la pêche, le poisson file entre les doigts")
	T.etats["peche"]["etat"] = "en_apprentissage"
	verifier(not poisson.verifier()["ok"], "sans harpon, pas de pêche")
	E.inventaire["harpon"] = 1
	verifier(poisson.verifier()["ok"], "avec un harpon, on peut pêcher")
	_fin()


func _fin() -> void:
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
