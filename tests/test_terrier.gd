extends SceneTree
## Vérifie les terriers : quand l'animal s'y réfugie (ou est chassé), seul l'animal disparaît,
## le terrier reste dans le décor.
## Usage : godot --headless --path . -s tests/test_terrier.gd

var p: Node
var E: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	E.effacer_sauvegarde()
	p = load("res://scenes/partie.tscn").instantiate()
	root.add_child(p)
	_jouer()


func _jouer() -> void:
	await process_frame
	var animal: Node = null
	for g in range(1, 80):
		p.nouvelle_partie(g)
		await process_frame
		for o in p.monde.tous_les_objets():
			if is_instance_valid(o) and o._terrier != null:
				animal = o
				break
		if animal:
			break
	verifier(animal != null, "le monde a un animal à terrier")
	if animal == null:
		return _fin()
	var terrier: Sprite2D = animal._terrier
	verifier(terrier.is_visible_in_tree(), "le terrier est visible avant la fuite")
	E.temps_jeu = 10.0
	p.humain.placer(animal.position.x + 12)
	var cache := false
	for i in 300:
		await create_timer(0.05).timeout
		if animal._peur == "cache":
			cache = true
			break
	verifier(cache, "l'animal effrayé se réfugie dans son terrier")
	verifier(not animal.visible, "l'animal caché n'est plus visible")
	verifier(is_instance_valid(terrier) and terrier.is_visible_in_tree(),
		"le terrier reste visible quand l'animal s'y cache")
	# l'animal épuisé (chassé) disparaît aussi, mais pas son terrier
	animal.visible = true
	animal._peur = "calme"
	animal.visible = false
	verifier(terrier.is_visible_in_tree(), "le terrier reste visible quand l'animal est retiré")
	_fin()


func _fin() -> void:
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
