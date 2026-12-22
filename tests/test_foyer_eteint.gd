extends SceneTree
## Un foyer de pierre ne disparaît jamais (règle d'Axel du 22/12) : à bout de bois, sous la pluie,
## loin du joueur, après sauvegarde et rechargement, il reste en place, éteint, et se rallume.
## Usage : godot --headless --path . -s tests/test_foyer_eteint.gd

var _p: Node
var _n := 0
var _ok := true
var _feu: Node
var _lieu := Vector2.ZERO


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_foyer.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


## Le foyer posé en _lieu, ou null s'il a disparu.
func _foyer() -> Node:
	return _p.monde.objet_place_proche("feu_camp", _lieu, 2.0)


func _allume(o: Node) -> bool:
	return not o.eteint and o._flammes[0]["vive"].visible and o._lumiere.visible and not o.abri().is_empty()


func _process(_delta: float) -> bool:
	_n += 1
	var E: Node = root.get_node("Etat")
	if _n == 3:
		_p.nouvelle_partie(7)
	if _n == 12:
		_p.hud.fermer_panneau()
		var k: Node = _p.monde
		var h: Node2D = _p.humain
		_lieu = (h.position + Vector2(20, 0)).round()
		_feu = k.placer_objet("feu_camp", _lieu)
		verifier(_allume(_feu), "le foyer brûle, éclaire et chauffe")
		# ---- la pluie forte use le feu plus vite, sans jamais emporter le foyer
		for i in 4000:
			var m: Dictionary = E.meteo(k.biome_a(_lieu))
			if m.has("usure_feu") and float(m["force"]) >= 0.9:
				break
			E.temps_jeu += 20.0
		var temps: Dictionary = E.meteo(k.biome_a(_lieu))
		verifier(temps.has("usure_feu"), "il pleut ou il neige fort (%s)" % temps.get("nom", ""))
		var avant: float = _feu.vie
		_feu._process(1.0)
		verifier(avant - _feu.vie > 1.0, "la pluie use le feu plus vite")
		for i in 400:
			_feu._process(1.0)
		verifier(_foyer() == _feu and not _feu.is_queued_for_deletion(), "éteint par la pluie et le temps, il est toujours là")
		verifier(_feu.eteint and not _allume(_feu) and _feu.abri().is_empty() and not _feu._lumiere.visible, "il est éteint : ni flamme, ni lumière, ni chaleur")
		verifier(k.objet_id_proche("feu_camp", _lieu, 40.0) == null, "on n'y cuit plus rien")
		verifier(not k.est_protege(_lieu), "il n'éloigne plus les bêtes")
		verifier(_feu.nom_affiche() == "foyer éteint", "son nom le dit")
		# ---- rallumer : du bois, rien d'autre
		E.retirer({"bois": E.quantite("bois")})
		verifier(not _feu.verifier()["ok"], "sans bois, il attend (%s)" % _feu.verifier()["raison"])
		E.ajouter({"bois": 3})
		verifier(_feu.est_interactif() and _feu.verifier()["ok"], "avec du bois, on peut le rallumer")
		_feu.agir(h.membre_id)
		verifier(_allume(_feu) and _feu.vie > 60.0, "il est rallumé pour une vie entière (%.0f s)" % _feu.vie)
		verifier(E.quantite("bois") == 1, "il a coûté 2 bois")
		verifier(k.objet_id_proche("feu_camp", _lieu, 40.0) == _feu, "on y cuit de nouveau")
		_feu.agir(h.membre_id)
		verifier(E.quantite("bois") == 0 and _feu.vie > 120.0, "et on le nourrit comme avant (1 bois)")
		# ---- on s'éloigne : il s'éteint tout seul, loin des yeux
		_feu.vie = 0.02
		h.position += Vector2(4000, 0)
	if _n == 60:
		verifier(_foyer() == _feu and _feu.eteint, "loin du joueur, il s'éteint et reste")
		_p.sauvegarder()
		_p.charger()
	if _n == 100:
		# ---- la vraie sauvegarde, relue depuis son fichier
		_feu = _foyer()
		verifier(_feu != null and _feu.eteint and not _feu._lumiere.visible, "rechargé, le foyer est là, éteint")
		if _feu == null:
			quit(1)
			return true
		E.ajouter({"bois": 2})
		_feu.agir(_p.humain.membre_id)
		verifier(_allume(_feu), "et il se rallume")
		_p.sauvegarder()
		_p.charger()
	if _n < 140:
		return false
	_feu = _foyer()
	verifier(_feu != null and _allume(_feu), "rechargé allumé, il brûle encore")
	# ---- les foyers bâtis n'ont pas de fin
	for id in ["feu_tribu", "foyer_pierres", "foyer_hutte"]:
		var b: Node = _p.monde.placer_objet(id, _p.humain.position + Vector2(0, 60))
		b._process(100000.0)
		verifier(not b.is_queued_for_deletion() and not b.eteint, "%s : ne s'éteint ni ne disparaît" % id)
		_p.monde.retirer_objet(b)
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	E.effacer_sauvegarde()
	quit(0 if _ok else 1)
	return true
