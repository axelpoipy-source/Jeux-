extends SceneTree
## Déroulé des ressources ramassées (demande d'Axel, 21/12) : chaque gain montre son icône et sa
## quantité, la même ressource se cumule, tout s'efface seul, une fenêtre ouverte le met en attente.
## Usage : godot --headless --path . -s tests/test_deroule_butin.gd

var _partie: Node
var _n := 0
var _ok := true


func _initialize() -> void:
	var e := root.get_node("Etat")
	e.FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	e.effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n < 8:
		return false
	var e := root.get_node("Etat")
	var conf: Dictionary = root.get_node("Donnees").inventaire.get("deroule", {})
	var hud = _partie.hud
	hud.fermer_panneau()
	var b = hud._butin
	b.vider()
	var coin := Vector2(400, 22)
	e.ajouter({"bois": 2})
	b.suivre(0.1, coin, false)
	verifier(b.montre() == {"bois": 2}, "un gain s'affiche avec sa quantité")
	e.ajouter({"bois": 3, "pierre": 1})
	verifier(b.montre() == {"bois": 5, "pierre": 1}, "la même ressource se cumule sur sa ligne")
	e.retirer({"bois": 1})
	e.ajouter({"silex": 0})
	verifier(b.montre() == {"bois": 5, "pierre": 1}, "une dépense ou un gain nul n'affiche rien")
	b.suivre(60.0, coin, true)
	verifier(not b.visible and b.montre().size() == 2, "fenêtre ouverte : caché, et les gains attendent")
	b.suivre(float(conf["duree_s"]) * 0.9, coin, false)
	verifier(b.visible and b.montre().size() == 2, "fenêtre refermée : les gains se montrent")
	b.suivre(float(conf["duree_s"]) + float(conf["fondu_s"]), coin, false)
	verifier(b.montre().is_empty(), "tout s'efface seul")
	var beaucoup := {}
	for id in root.get_node("Donnees").ressources.keys().slice(0, 20):
		beaucoup[id] = 1
	e.ajouter(beaucoup)
	verifier(b.montre().size() == int(conf["lignes_max"]), "jamais plus de lignes que la limite")
	hud.initialiser()
	verifier(b.montre().is_empty(), "une nouvelle partie repart sans déroulé")
	print("DÉROULÉ RÉUSSI" if _ok else "DÉROULÉ ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true
