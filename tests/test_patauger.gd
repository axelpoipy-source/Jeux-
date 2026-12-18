extends SceneTree
## Pieds dans l'eau : dans une rivière à gué, le personnage s'enfonce jusqu'aux genoux (le sprite
## descend, le bas est caché), et ressort en remontant sur la berge.
## Usage : godot --headless --path . -s tests/test_patauger.gd

var _partie: Node
var _n := 0
var _ok := true
var _gue := Vector2(INF, INF)
var _sec := Vector2(INF, INF)


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 2000:
		print("ÉCHOUÉ (délai)")
		quit(1)
		return true
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 8:
		_partie.hud.fermer_panneau()
		var k: Node = _partie.monde
		var h: Node2D = _partie.humain
		# un gué près du départ, au milieu de la rivière (eau de gué tout autour)
		for r in range(1, 120):
			for a in 24:
				var p: Vector2 = h.position + Vector2(cos(TAU * a / 24.0), sin(TAU * a / 24.0)) * r * 8.0
				if k.eau_a(p) == 3 and k.eau_a(p + Vector2(4, 0)) == 3 and k.eau_a(p - Vector2(4, 0)) == 3:
					_gue = p
					break
			if _gue.x != INF:
				break
		verifier(_gue.x != INF, "un gué près du départ")
		_sec = h.position
		verifier(h.has_node("DansLEau"), "le personnage sait patauger")
		k.suivre(_gue, true)
		h.position = _gue
	if _n == 60:
		var h: Node2D = _partie.humain
		var d: Node = h.get_node("DansLEau")
		var g := float(root.get_node("Donnees").carte["patauger"]["genoux_px"])
		verifier(absf(d.profondeur - g) < 0.01, "dans le gué, de l'eau jusqu'aux genoux (%.1f)" % d.profondeur)
		verifier(h.sprite.position.y == g, "le corps descend sous la surface")
		verifier(float(h.sprite.material.get_shader_parameter("coupe")) < 0.0, "le bas des jambes est caché")
		h.position = _sec
	if _n == 120:
		var h: Node2D = _partie.humain
		var d: Node = h.get_node("DansLEau")
		verifier(d.profondeur == 0.0 and h.sprite.position.y == 0.0, "sur la berge, le personnage ressort de l'eau")
		var betes := 0
		for o in _partie.monde._tous():
			if "def" in o and o.def.has("comportement") and not o.def["comportement"].has("voler"):
				betes += 1 if o.has_node("DansLEau") else 0
		verifier(betes > 0, "les bêtes aussi pataugent (%d)" % betes)
		root.get_node("Etat").effacer_sauvegarde()
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
	return false
