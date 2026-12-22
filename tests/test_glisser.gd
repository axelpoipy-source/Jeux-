extends SceneTree
## Glisser-déposer de l'atelier, avec de vrais gestes de souris (le doigt est émulé en souris) :
## glisser un bois du stock et le lâcher sur la peau le pose à cet endroit précis ; glisser la
## pièce ailleurs sur la peau la déplace ; la glisser sur le stock la reprend.
## Usage : godot --headless --path . -s tests/test_glisser.gd (marche aussi avec un affichage)

var p: Node
var n := 0
var chemin: Array = []
var echecs := 0
var _der := Vector2.ZERO


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_essai_glisser.json"
	root.get_node("Etat").effacer_sauvegarde()
	p = load("res://scenes/partie.tscn").instantiate()
	root.add_child(p)


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


## pos : coordonnées de la zone de jeu ; l'évènement est donné en pixels de la fenêtre (bandes noires
## et échelle comprises), comme le ferait la vraie souris.
func _souris(e: InputEventMouse, pos: Vector2) -> void:
	e.position = root.get_final_transform() * pos
	e.global_position = e.position
	if DisplayServer.get_name() != "headless":
		Input.warp_mouse(e.position)      # avec un affichage, le lâcher suit la vraie position du pointeur
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func clic(pos: Vector2, appuye: bool) -> void:
	_der = pos
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = appuye
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if appuye else 0
	_souris(e, pos)


func bouge(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = pos - _der
	_der = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	_souris(e, pos)


## Glisser d'un point de l'interface à un autre (unités d'interface), une étape par image.
func glisser(depart: Vector2, arrivee: Vector2) -> void:
	var k := float(Donnees_echelle())
	chemin = [["clic", depart * k, true]]
	for i in 12:
		chemin.append(["bouge", (depart * k).lerp(arrivee * k, i / 11.0)])
	chemin.append(["clic", arrivee * k, false])


func Donnees_echelle() -> int:
	return root.get_node("Donnees").ECHELLE_ART


func _process(_d: float) -> bool:
	n += 1
	if not chemin.is_empty():
		var c = chemin.pop_front()
		if c[0] == "clic":
			clic(c[1], c[2])
		else:
			bouge(c[1])
		return false
	var at = p.hud._panneau.find_child("Atelier", true, false) if p.hud._panneau else null
	if n == 20:
		root.get_node("Etat").inventaire.clear()
		root.get_node("Etat").ajouter({"bois": 3})
		p.hud.pieces_atelier.clear()
		p.hud.basculer("fabriquer")
	elif n == 30:
		var case: Control = at._stock.get_child(0).get_child(0)
		glisser(case.get_global_rect().get_center(), at._zone.get_global_rect().position + Vector2(100, 60))
	elif n == 60:
		var pc: Array = p.hud.pieces_atelier
		verifier(pc.size() == 1 and pc[0]["pos"].distance_to(Vector2(100, 60) / at._zone.size) < 0.01, "le bois est posé là où on l'a lâché")
		glisser(at._piles.get_child(0).get_global_rect().get_center(), at._zone.get_global_rect().position + Vector2(150, 100))
	elif n == 90:
		var pc: Array = p.hud.pieces_atelier
		verifier(pc.size() == 1 and pc[0]["pos"].distance_to(Vector2(150, 100) / at._zone.size) < 0.01, "glisser la pièce la déplace")
		glisser(at._piles.get_child(0).get_global_rect().get_center(), at._stock.get_global_rect().position + Vector2(30, 30))
	elif n == 120:
		verifier(p.hud.pieces_atelier.is_empty(), "glisser la pièce sur le stock la reprend")
		Input.action_press("pile")
		var case: Control = at._stock.get_child(0).get_child(0)
		glisser(case.get_global_rect().get_center(), at._zone.get_global_rect().position + at._zone.size * 0.4)
	elif n == 150:
		Input.action_release("pile")
		var pc: Array = p.hud.pieces_atelier
		verifier(pc.size() == 1 and pc[0].get("n") == 3 and pc[0]["pos"].distance_to(Vector2(0.4, 0.4)) < 0.01, "glisser avec Ctrl pose toute la pile là où on la lâche")
		print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
		quit(echecs)
	return false
