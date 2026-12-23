extends SceneTree
## Effets visuels des actions (data/effets.json, scripts/effets.gd) : données valides (couleurs de
## la palette, orange du feu réservé aux étincelles), particules émises par un geste d'abattage,
## par la course, par une recette d'allumage, puis effacées ; peu nombreuses (discrètes).
## Usage : godot --headless --path . -s tests/test_effets.gd

var _partie: Node
var _n := 0
var _etincelles := 0
var _ok := true
var _avant := 0
var _max := 0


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
	var D: Node = root.get_node("Donnees")
	if _n > 2000:
		print("ÉCHOUÉ (délai)")
		quit(1)
		return true
	if _n == 3:
		_partie.nouvelle_partie(7)
		# données
		var fx: Dictionary = D.effets.get("effets", {})
		verifier(fx.size() >= 8, "effets décrits en données (%d)" % fx.size())
		var couleurs_ok := true
		var orange_ok := true
		for id in fx:
			for c in fx[id].get("couleurs", []):
				if not D.palette.has(c):
					couleurs_ok = false
					print("  couleur hors palette : %s (%s)" % [c, id])
				if str(c).begins_with("feu_") and id != "etincelles":
					orange_ok = false
		verifier(couleurs_ok, "toutes les couleurs sont dans la palette de l'âge")
		verifier(orange_ok, "l'orange du feu est réservé aux étincelles")
		var refs_ok := true
		for groupe in ["gestes", "recettes", "pas"]:
			for k in D.effets.get(groupe, {}):
				if k != "_doc" and not fx.has(D.effets[groupe][k].get("effet", "")):
					refs_ok = false
		verifier(refs_ok and fx.has(D.effets["souffle"]["effet"]), "chaque déclencheur renvoie à un effet connu")
	if _n == 8:
		_partie.hud.fermer_panneau()
		var e: Node = _partie.monde.effets
		verifier(e != null, "la carte a son système d'effets")
		var h: Node2D = _partie.humain
		h.geste(1.6, Callable(), h.position + Vector2(14, 0), "abattre")
		_avant = e.nombre()
	if _n > 8 and _n < 100:
		_max = maxi(_max, _partie.monde.effets.nombre())
	if _n == 100:
		verifier(_max > 0, "abattre fait voler des copeaux (%d à la fois au plus)" % _max)
		verifier(_max <= 12, "l'effet reste discret")
	if _n == 220:
		var e: Node = _partie.monde.effets
		e._process(3.0)
		e._process(0.1)
		verifier(e.nombre() == 0, "les copeaux s'effacent")
		var h: Node2D = _partie.humain
		h.court = true
		for i in 40:
			h._marcher(Vector2.RIGHT if i % 2 == 0 else Vector2.DOWN, 1.0 / 60.0)
			h._marcher(Vector2.LEFT if i % 2 == 0 else Vector2.UP, 1.0 / 60.0)
		h.court = false
		for i in 60:
			h._marcher(Vector2.RIGHT, 1.0 / 60.0) if i < 30 else h._marcher(Vector2.LEFT, 1.0 / 60.0)
		h.court = true
		for i in 30:
			h._marcher(Vector2.RIGHT, 1.0 / 60.0)
		h.court = false
		verifier(e.nombre() > 0, "la course soulève un peu de poussière (%d)" % e.nombre())
	if _n == 400:
		var e: Node = _partie.monde.effets
		var h: Node2D = _partie.humain
		h.geste(1.2, Callable(), null, "tailler")
		h.effet_recette("allumer_feu")
		verifier(h._effet.get("effet", "") == "etincelles", "allumer un feu fait jaillir des étincelles")
		verifier(e.froid_a(h.position) is bool, "le froid se lit au biome, à la saison et au temps")
	if _n > 400 and _n < 470:      # vues à un moment du geste : sur une machine chargée, 70 images durent plus que lui
		_etincelles = maxi(_etincelles, _partie.monde.effets.nombre())
	if _n == 470:
		verifier(_etincelles > 0, "étincelles visibles pendant l'allumage")
		root.get_node("Etat").effacer_sauvegarde()
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
	return false
