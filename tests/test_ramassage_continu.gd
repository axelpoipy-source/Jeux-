extends SceneTree
## Ramassage continu, façon Don't Starve (demande d'Axel, 20/12) : Espace (ou le bouton main) gardé
## enfoncé, le meneur enchaîne seul les gestes sur ce qui l'entoure, sans s'éloigner, et s'arrête
## au relâché.
## Usage : godot --headless --path . -s tests/test_ramassage_continu.gd

var _partie: Node
var _n := 0
var _ok := true
var E: Node
var D: Node
var _depart := Vector2.ZERO
var _vises := {}
var _plus_loin := 0.0
var _inv_avant := 0
var _inv_relache := 0


func _initialize() -> void:
	E = root.get_node("Etat")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	E.effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _total() -> int:
	var t := 0
	for r in E.inventaire:
		t += int(E.quantite(r))
	return t


func _process(_delta: float) -> bool:
	_n += 1
	var h: Node2D = _partie.humain if _n > 3 else null
	if _n == 3:
		_partie.nouvelle_partie(7)
	elif _n == 8:
		_partie.hud.fermer_panneau()
		var conf: Dictionary = D.ramassage_continu
		verifier(float(conf.get("rayon", 0)) > 0.0 and "cueillir" in conf.get("actions", []),
			"réglages du ramassage continu dans data/controles.json")
		# se poser au milieu de ce qui se cueille ou se ramasse
		var k: Node = _partie.monde
		var meilleur := Vector2.ZERO
		var nb := -1
		for o in k._tous():
			if not o.has_method("verifier") or not o.est_interactif() or not (str(o.def.get("action", "")) in ["cueillir", "ramasser"]):
				continue
			if h.position.distance_to(o.position) > 600.0 or not o.verifier()["ok"]:
				continue
			var c := 0
			for o2 in k._tous():
				if o2.has_method("verifier") and o2.est_interactif() and str(o2.def.get("action", "")) in ["cueillir", "ramasser"] \
						and o.position.distance_to(o2.position) < float(conf["rayon"]):
					c += 1
			if c > nb:
				nb = c
				meilleur = o.position + Vector2(6, 6)
		verifier(nb >= 2, "au moins deux choses à cueillir autour du point d'essai (%d)" % nb)
		h.position = meilleur
		k.suivre(meilleur, true)
		_depart = meilleur
		_inv_avant = _total()
		Input.action_press("agir")
	elif _n > 8 and _n < 1400:
		if h.cible_objet != null:
			_vises[h.cible_objet] = true
		_plus_loin = maxf(_plus_loin, h.position.distance_to(_depart))
		if _n == 1399:
			Input.action_release("agir")
			_inv_relache = _total()
	elif _n == 1400:
		verifier(_vises.size() >= 2, "Espace tenu : il va de lui-même à plusieurs objets (%d)" % _vises.size())
		verifier(_inv_relache >= _inv_avant + 2, "le sac se remplit (%d → %d)" % [_inv_avant, _inv_relache])
		verifier(_plus_loin <= float(D.ramassage_continu["rayon"]) * 2.0 + 20.0,
			"il reste autour de son point de départ (%.0f)" % _plus_loin)
	elif _n > 1400 and _n < 1700:
		if h.cible_objet != null and not _vises.has(h.cible_objet):
			_vises[h.cible_objet] = false
	elif _n == 1700:
		verifier(not _vises.values().has(false), "relâché : il ne va plus chercher d'autre objet")
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
	return false
