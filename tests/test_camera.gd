extends SceneTree
## Caméra sans micro-saccades (Axel, 23/12) : l'image tombe sur les vrais pixels de l'écran, et en marche
## régulière le personnage ne tremble pas pendant que le sol défile.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_camera.gd

var echecs := 0
var p: Node


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	var E = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_camera.json"
	E.effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_jouer()


func _jouer() -> void:
	for i in 3:
		await process_frame
	await p.nouvelle_partie(7)
	verifier(not root.snap_2d_transforms_to_pixel and not root.snap_2d_vertices_to_pixel,
		"le moteur n'arrondit pas chaque personnage à l'unité du monde")
	# un reflet d'eau (ni clé, ni souche) s'enlève sans erreur, comme au départ sous la grotte
	var rf = p.monde.Reflet.new()
	p.monde.objets.add_child(rf)
	p.monde.retirer_objet(rf)
	verifier(rf.is_queued_for_deletion(), "un reflet d'eau s'enlève de la carte")
	# la marche elle-même est jouée par le test : aucun obstacle, vitesse régulière
	p.set_process(false)
	p.monde.set_process(false)
	p.humain.set_process(false)
	for taille in [Vector2i(1920, 1080), Vector2i(1536, 864), Vector2i(2400, 1080), Vector2i(1921, 1081)]:
		root.size = taille
		p.adapter_ecran()
		p._cadrer()
		var hors := 0.0          # écart au pixel entier
		var tremble := 0.0       # déplacement du personnage à l'écran, une fois la caméra lancée
		var sauts := {}
		var h0 := Vector2.ZERO
		var s0 := Vector2.ZERO
		for i in 360:
			p.humain.position += Vector2(56.0, 23.0) / 60.0
			p._cadrer(1.0 / 60.0)
			var t: Transform2D = root.get_final_transform() * root.canvas_transform
			hors = maxf(hors, (t.origin - t.origin.round()).abs()[(t.origin - t.origin.round()).abs().max_axis_index()])
			var h: Vector2 = (t * p.humain.position).round()
			if i > 240:
				tremble = maxf(tremble, (h - h0).length())
				sauts[roundi(t.origin.x - s0.x)] = true
			h0 = h
			s0 = t.origin
		var l: Array = sauts.keys()
		verifier(hors < 0.02, "%s : le décor tombe sur les pixels de l'écran (écart %.3f)" % [taille, hors])
		verifier(tremble < 0.5, "%s : le personnage reste immobile à l'écran en marchant (%.1f px)" % [taille, tremble])
		verifier(l.max() - l.min() <= 1, "%s : le sol défile régulièrement (pas de %s px)" % [taille, l])
	_finir()


func _finir() -> void:
	root.get_node("Etat").effacer_sauvegarde()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(0 if echecs == 0 else 1)
