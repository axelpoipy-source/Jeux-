extends SceneTree
## Fenêtre d'un bâtiment de production : le héros qui utilise un four ouvre sa fenêtre (et ne
## transforme rien tout seul) ; « ×1 » fait un geste quand la flèche est pleine ; « Tout » enchaîne
## autant de gestes que le stock le permet ; le choix d'une vignette est gardé ; un villageois au
## poste travaille toujours sans fenêtre.

var _partie: Node
var _n := 0
var _ok := true
var _four: Node
var _fumoir: Node
var _f: Node
var _etape := 0


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_fenetre_poste.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _verifier(cond: bool, quoi: String) -> void:
	print(("ok   " if cond else "ÉCHEC ") + quoi)
	_ok = _ok and cond


func _fenetre() -> Node:
	var p = _partie.hud._panneau
	return p.find_child("Poste", true, false) if p and is_instance_valid(p) else null


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 2000:
		print("ÉCHOUÉ (délai)")
		quit(1)
		return true
	var E = root.get_node("Etat")
	var hud = _partie.hud
	if _n == 3:
		_partie.nouvelle_partie(7)
	elif _n == 6:
		var t = root.get_node("Technologies")
		for x in root.get_node("Donnees").technologies:
			if t.epoque(x["id"]) < t.epoque("bronze"):
				t.etats[x["id"]]["etat"] = "maitrisee"
		hud.fermer_panneau()
		E.ajouter({"argile": 6, "bois": 3, "poisson_cru": 2, "viande_crue": 2})
		var h: Vector2 = _partie.humain.position
		_four = _partie.monde.placer_objet("four_potier", h + Vector2(-50, 10))
		_fumoir = _partie.monde.placer_objet("fumoir", h + Vector2(50, 10))
		_verifier(_four.est_poste(), "le four de potier est un bâtiment de production")
		var pots: int = E.quantite("pot")
		_partie.agir_sur(_four)
		_verifier(hud._panneau_nom == "poste", "utiliser le four ouvre sa fenêtre")
		_verifier(E.quantite("pot") == pots, "rien n'est transformé avant de lancer")
	elif _n == 9:
		_f = _fenetre()
		_verifier(_f != null, "la fenêtre du poste est construite")
		_verifier(_f._entrees.size() == 2 and _f._sorties.size() == 1, "une case par ressource brute (argile, bois), une case pour le pot")
		_f.lancer(1)
		_verifier(_f._en_cours and E.quantite("argile") == 6, "×1 : le travail commence, l'argile n'est prise qu'à la fin")
	elif _etape == 0 and _n > 9 and not _f._en_cours:
		_verifier(E.quantite("pot") >= 1 and E.quantite("argile") < 6, "la flèche pleine : un pot en plus, l'argile prise")
		_verifier(_f._possibles() == 2, "Tout : encore deux gestes possibles")
		_f.lancer(_f._possibles())
		_etape = 1
	elif _etape == 1 and not _f._en_cours:
		_verifier(_f._possibles() == 0 and not _f._peut(), "Tout : le stock d'argile est épuisé")
		_verifier(_f._b_un.disabled, "×1 grisé quand il manque une ressource")
		hud.fermer_panneau()
		_fumoir.set_meta("choix_fenetre", 1)
		hud.ouvrir_poste(_fumoir)
		_etape = 2
		_n = 1000
	elif _etape == 2 and _n == 1003:
		_f = _fenetre()
		_verifier(_f._options().size() == 2, "le fumoir propose deux savoir-faire")
		_verifier(_f._entrees[0]["id"] == "viande_crue", "la vignette choisie est gardée (viande)")
		hud.fermer_panneau()
		# un villageois au poste : sans fenêtre, première transformation possible
		var poisson: int = E.quantite("poisson_cru")
		_fumoir.agir(-1)
		_verifier(E.quantite("poisson_cru") == poisson - 2, "un villageois travaille au poste sans fenêtre")
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
		return true
	return false
