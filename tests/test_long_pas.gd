extends SceneTree
## Un long pas (appareil lent, peu d'images par seconde) n'enjambe pas l'eau profonde : sur la graine 16, une
## poche de rivière est derrière un bras d'eau profonde ; on y sautait, puis on y restait enfermé (23/12).
## Usage : godot --headless --path . -s tests/test_long_pas.gd

const RIVE := Vector2(-994, 1152)
const BRAS := Vector2(-936, 1152)
const POCHE := Vector2(-896, 1152)

var _partie: Node
var _n := 0
var _erreurs := 0


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_long_pas.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(ok: bool, quoi: String) -> void:
	print(("ok " if ok else "ÉCHEC ") + quoi)
	if not ok:
		_erreurs += 1


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(16)
	if _n == 8:
		_partie.hud.fermer_panneau()
		_partie.monde.suivre(RIVE, true)
	if _n == 20:
		var k: Node = _partie.monde
		var h: Node2D = _partie.humain
		verifier(k.eau_a(RIVE) == 0 and k.eau_bloque(BRAS) and k.eau_a(POCHE) == 3,
			"une rive, un bras de mer, une poche de rivière")
		for delta in [0.016, 0.2, 0.5, 1.0]:
			h.position = RIVE
			for i in 40:
				h._marcher(Vector2.RIGHT, delta)
				if h.position.x > BRAS.x and absf(h.position.y - RIVE.y) < 16.0:
					break
			verifier(not (h.position.x > BRAS.x and absf(h.position.y - RIVE.y) < 16.0), "à %.0f images par seconde, on ne saute pas le bras de mer (%s)" % [1.0 / delta, h.position.round()])
		# sur la terre ferme, un long pas mène toujours aussi loin
		h.position = RIVE
		var avant := h.position
		h._marcher(Vector2.UP, 0.5)
		var long := h.position.distance_to(avant)
		h.position = RIVE
		for i in 25:
			h._marcher(Vector2.UP, 0.02)
		verifier(long > 6.0 and absf(long - h.position.distance_to(avant)) < 2.0, "même vitesse sur un appareil lent (%.1f)" % long)
		root.get_node("Etat").effacer_sauvegarde()
		print("RÉSULTAT : %d échec(s)" % _erreurs)
		quit(1 if _erreurs > 0 else 0)
		return true
	return false
