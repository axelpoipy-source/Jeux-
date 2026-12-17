extends SceneTree
## Vérifie les prédateurs : ils traquent et blessent l'homme, le feu les repousse, crier les
## fait reculer, et aucun ne rôde près du camp de départ.
## Usage : godot --headless --path . -s tests/test_predateurs.gd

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


func attendre_s(s: float) -> void:
	await create_timer(s).timeout


func _jouer() -> void:
	await process_frame
	# réglage du jeu : prédateurs retirés pour l'instant (generation.json « predateurs »)
	var D = root.get_node("Donnees")
	p.nouvelle_partie(1)
	await process_frame
	var aucun := true
	for o in p.monde.objets:
		if o.def.get("comportement", {}).has("predateur"):
			aucun = false
	verifier(D.generation.get("predateurs", true) or aucun, "prédateurs désactivés : aucun dans le monde")
	# le reste vérifie leur comportement, réglage activé le temps du test
	D.generation["predateurs"] = true
	var loup: Node = null
	for g in range(1, 60):
		p.nouvelle_partie(g)
		await process_frame
		for o in p.monde.objets:
			if o.def.get("comportement", {}).has("predateur"):
				if abs(o.position.x - p.monde.desc["camp_x"]) < 700:
					verifier(false, "pas de prédateur près du camp (graine %d)" % g)
				if loup == null:
					loup = o
		if loup:
			break
	verifier(loup != null, "le monde a des prédateurs")
	if loup == null:
		return _fin()
	E.temps_jeu = 10.0
	var sante0: float = E.membres[0]["besoins"]["sante"]
	p.humain.placer(loup.position.x + 40)
	await attendre_s(4.0)
	verifier(E.membres.size() == 0 or E.membres[0]["besoins"]["sante"] < sante0, "le prédateur traque et mord")
	if E.membres.is_empty():
		return _fin()
	E.membres[0]["besoins"]["sante"] = 100.0
	# crier : il recule
	loup.agir(p.humain.membre_id)
	var x0: float = loup.position.x
	await attendre_s(1.0)
	verifier(abs(loup.position.x - p.humain.position.x) > abs(x0 - p.humain.position.x), "crier le fait reculer")
	# le feu : l'homme près d'un feu n'est pas attaqué
	loup._recul = 0.0
	p.monde.placer_objet("feu_camp", p.humain.position.x)
	E.membres[0]["besoins"]["sante"] = 100.0
	loup.position.x = p.humain.position.x + 30
	await attendre_s(3.0)
	verifier(E.membres[0]["besoins"]["sante"] >= 99.0, "près du feu, on est à l'abri")
	_fin()


func _fin() -> void:
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
