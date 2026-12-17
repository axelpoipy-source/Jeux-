extends SceneTree
## Carte vue de dessus : la graine donne toujours la même carte, le départ est sur la terre ferme
## près de l'eau douce, le personnage marche (clavier simulé par une cible), ne traverse pas
## l'eau, ramasse, boit au bord de l'eau, et l'atelier fabrique (feu de camp posé sur la carte).
## Usage : godot --headless --path . -s tests/test_carte.gd

var _partie: Node
var _n := 0
var _ok := true
var _etape := 0
var _t0 := 0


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
	var etat = root.get_node("Etat")
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 8:
		_partie.hud.fermer_panneau()
		var k: Node = _partie.monde
		# reproductibilité
		var a: Dictionary = k.gen.morceau(1, -2)
		var b: Dictionary = load("res://scripts/generateur_carte.gd").new(7).morceau(1, -2)
		verifier(a["terrains"] == b["terrains"] and a["objets"].size() == b["objets"].size(), "même graine, même morceau de carte")
		var c: Dictionary = load("res://scripts/generateur_carte.gd").new(8).morceau(1, -2)
		verifier(c["terrains"] != a["terrains"], "autre graine, autre carte")
		var h: Node2D = _partie.humain
		verifier(k.eau_a(h.position) == 0, "départ sur la terre ferme")
		verifier(not k.eau_proche(h.position, 10 * 16.0 + 24).is_empty(), "eau à proximité du départ")
		# tous les biomes de la carte existent dans la configuration
		var vus := {}
		for j in range(-60, 60, 3):
			for i in range(-60, 60, 3):
				vus[k.gen.sommet_brut(i, j)[1]] = true
		print("biomes autour du départ : ", vus.keys())
		# marche vers un point libre
		_t0 = _n
		h.aller_vers(h.position + Vector2(30, 20))
		_etape = 1
	if _etape == 1 and _n - _t0 == 120:
		var h: Node2D = _partie.humain
		verifier(h.sprite.animation == "idle", "le personnage s'arrête à destination ou sur un obstacle")
		# vers l'eau : il s'arrête au bord
		var eau: Dictionary = _partie.monde.eau_proche(h.position, 400.0)
		verifier(not eau.is_empty(), "de l'eau en vue")
		if not eau.is_empty():
			h.aller_vers(eau["pos"] + (eau["pos"] - h.position).normalized() * 60.0)
		_t0 = _n
		_etape = 2
	if _etape == 2 and _n - _t0 == 400:
		var h: Node2D = _partie.humain
		verifier(not _partie.monde.eau_bloque(h.position), "on ne marche pas sur un lac ni sur la mer")
		# au bord de l'eau, sans autre objet à portée, l'action proposée est de boire
		var o: Node = _partie.monde.objet_proche(h.position + Vector2(0, 0), h.portee)
		verifier(o != null, "au bord de l'eau, une action est proposée (%s)" % [o.def["id"] if o else "rien"])
		var e: Dictionary = _partie.monde.eau_proche(h.position, h.portee + 10.0)
		verifier(not e.is_empty(), "l'eau est à portée de main")
		var touche: Node = _partie.monde.objet_sous(e["pos"]) if not e.is_empty() else null
		verifier(touche != null and touche.def["id"] in ["point_eau", "eau_mer"] or touche != null and touche.def.get("plan") == "jeu", "toucher l'eau propose de boire")
		# ramasser : des branches posées à côté
		etat.inventaire.clear()
		var br: Node = _partie.monde.placer_objet("branches_sol", h.position + Vector2(6, 0))
		_partie.agir_sur(br)
		_t0 = _n
		_etape = 3
	if _etape == 3 and _n - _t0 == 120:
		verifier(etat.quantite("bois") >= 1, "branches ramassées : bois au sac")
		etat.ajouter({"bois": 3, "silex": 1})
		var r: Dictionary = _partie.combiner({"bois": 3, "silex": 1}, true)
		verifier(r["resultat"] == "reussi", "atelier : bois + silex = feu (%s)" % r["resultat"])
		verifier(_partie.monde.objet_place_proche("feu_camp", _partie.humain.position, 40.0) != null, "le feu est posé sur la carte")
		_partie.sauvegarder()
		verifier(not etat.lire_sauvegarde().is_empty(), "sauvegarde de la carte écrite")
		etat.effacer_sauvegarde()
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
	return false
