extends SceneTree
## Oiseaux de la carte (demande d'Axel du 18/12 : « les oiseaux ne s'envolent pas ») : un oiseau
## craintif qui voit le personnage s'envole (animation de vol, s'élève au-dessus de son ombre,
## s'éloigne), disparaît un moment puis revient se poser. Une bête qui change d'allure ne repart
## pas d'une image au hasard.
## Usage : godot --headless --path . -s tests/test_envol.gd

var _partie: Node
var _n := 0
var _ok := true
var _oiseau: Node = null
var _depart := Vector2.ZERO
var _haut_max := 0.0
var _temps := 0.0
var _vol_s := 0.0
var _vu := false


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _process(delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 8:
		_partie.hud.fermer_panneau()
		var k: Node = _partie.monde
		var h: Node2D = _partie.humain
		var t := 0
		while t < 60 and k._en_attente.size() > 0:
			k._poser_en_attente()
			t += 1
		var p0 := h.position
		var o = k._creer("corbeau", "_test_corbeau", p0 + Vector2(120, 0))
		_oiseau = o
		verifier(o.sprite.sprite_frames.has_animation("vol"), "le corbeau a une animation de vol")
		h.position = p0
		o._origine = o.position
		_depart = o.position
		# le personnage marche vers lui (immobile, il le laisserait picorer : data/chasse.json « approche »)
		h.aller_vers(o.position)
		return false
	if _n < 9 or _oiseau == null:
		return false
	_temps += delta
	if _oiseau._peur == "envol":
		_haut_max = maxf(_haut_max, _oiseau._hauteur_vol)
		_vol_s += delta
		if _vol_s > 0.2 and not _vu:
			_vu = true
			verifier(_oiseau.sprite.animation == "vol", "le personnage approche : l'oiseau s'envole (%s)" % _oiseau.sprite.animation)
			verifier(_oiseau.position.distance_to(_depart) > 3.0, "il s'éloigne en volant")
			verifier(not _oiseau.est_interactif(), "en vol, on ne peut pas le viser")
	elif _vol_s > 0.0 or _temps > 15.0:
		verifier(_vu, "l'oiseau s'est envolé devant le marcheur")
		verifier(_haut_max >= 20.0, "il s'élève au-dessus de son ombre (%d)" % _haut_max)
		verifier(_oiseau._peur == "cache" and not _oiseau.visible, "puis il disparaît un moment")
		verifier(_oiseau.position == _oiseau._origine and _oiseau.sprite.offset.y == _oiseau._offset_sol, "et reviendra se poser chez lui")
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
		return true
	return false
