extends SceneTree
## Entrer dans une grotte est presque immédiat (Axel, 22/12) : ses galeries se chargent à l'approche,
## aucun geste, un court fondu ; on entre en la touchant ou en marchant droit dans l'ouverture, pas en
## passant devant.
## Usage : godot --headless --path . -s tests/test_entree_grotte.gd

const FONDU_MAX_S := 0.4

var _partie: Node
var _n := 0
var _ok := true
var _etape := 0
var _grotte: Node
var _t := 0.0                 # temps de jeu passé dans l'étape
var _seuil := Vector2.ZERO
var _vus := {}


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_entree_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	root.get_node("Etat").evenement.connect(func(e, _d = null): _vus[e] = true)
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _suivante() -> void:
	_etape += 1
	_t = 0.0


## Tout ce qu'on verra en arrivant est-il déjà posé ?
func _prete(k: Node) -> bool:
	if is_nan(k.bientot.x) or k.gen.rang_ouverte(_partie.cle_grotte(_grotte)) < 0:
		return false
	var ici: Array = k._voisins_de(k.bientot)
	return ici.all(func(m): return k.morceaux.has(m)) and not k._en_attente.any(func(a): return a[0] in ici)


func _process(delta: float) -> bool:
	_n += 1
	_t += delta
	if _n > 6000:
		print("ÉCHOUÉ (délai, étape %d)" % _etape)
		quit(1)
		return true
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n < 8:
		return false
	var k: Node = _partie.monde
	var h: Node2D = _partie.humain
	match _etape:
		0:
			_partie.hud.fermer_panneau()
			var p: Vector2 = k.gen.depart
			_grotte = k.placer_objet("grotte", p)
			for o in k.autour(p + Vector2(0, 30), 60.0):
				if o != _grotte:
					k.retirer_objet(o)
			_seuil = p + Vector2(0, _grotte.rayon_solide / 2.0 + 14.0)
			h.position = _seuil
			_suivante()
		1:
			# plus près de cette entrée que de celle du début de partie
			if _prete(k) and _partie._grotte_devant == _grotte:
				verifier(true, "les galeries se chargent à l'approche (%.1f s)" % _t)
				_suivante()
			elif _t > 30.0:
				verifier(false, "les galeries se chargent à l'approche")
				_suivante()
		2:
			# passer devant l'ouverture, en longeant la paroi, ne fait pas entrer
			h.position = _grotte.position + Vector2(0, _grotte.rayon_solide / 2.0 + 3.0)
			h.pousse = Vector2.RIGHT
			_partie._entree_a_pied(_grotte)
			verifier(not _partie._passe, "longer la grotte ne fait pas entrer")
			h.position = _seuil
			_partie.agir_sur(_grotte)
			verifier(_partie._passe and not h.occupe(), "la toucher fait entrer aussitôt, sans geste")
			_suivante()
		3:
			if k.sous_terre(h.position):
				verifier(_t <= FONDU_MAX_S, "dedans en %.2f s" % _t)
				verifier(_vus.has("grotte_exploree") and _vus.has("grotte_entree"), "l'entrée compte pour les savoirs")
				verifier(k.libre(h.position, 3.0, h), "debout sur le sol de la galerie")
				verifier(k._voisins_de(h.position).all(func(m): return k.morceaux.has(m)), "tout ce qu'on voit est là")
				_suivante()
			elif _t > 5.0:
				verifier(false, "dedans")
				_suivante()
		4:
			# le reste se charge et le dehors s'oublie, image après image
			if _t > 3.0 and k._a_charger.is_empty() and k._en_attente.is_empty():
				verifier(k.morceaux.keys().all(func(m): return m.y > 1000), "le dehors est oublié")
				_partie.sortir_de_grotte()
				_suivante()
			elif _t > 40.0:
				verifier(false, "le reste se charge")
				_suivante()
		5:
			if not k.sous_terre(h.position) and not _partie._passe:
				h.position = _seuil
				Input.action_press("haut")
				_suivante()
		6:
			if k.sous_terre(h.position):
				Input.action_release("haut")
				verifier(true, "marcher droit dans l'ouverture fait entrer (%.2f s)" % _t)
				_suivante()
			elif _t > 5.0:
				Input.action_release("haut")
				verifier(false, "marcher droit dans l'ouverture fait entrer")
				_suivante()
		7:
			print("RÉUSSI" if _ok else "ÉCHOUÉ")
			quit(0 if _ok else 1)
			return true
	return false
