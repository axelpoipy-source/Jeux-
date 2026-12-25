extends SceneTree
## Entrer chez soi et s'y installer (Axel, 23/12 : « rentrer à l'intérieur et construire comme si c'était
## ma maison ») : les sept habitations s'ouvrent au toucher ou en marchant dans la porte ; on y marche sans
## traverser les murs ; un meuble se pose, se déplace, se reprend, garde sa place dans la sauvegarde,
## suit une amélioration et n'est jamais perdu quand le bâtiment disparaît ; on y est à l'abri.
## Le temps se compte en secondes de jeu.
## Usage : godot --headless --path . -s tests/test_interieurs.gd

var _partie: Node
var _etat: Node
var _don: Node
var _n := 0
var _t := 0.0
var _total := 0.0
var _etape := 0
var _ok := true
var _abri: Node
var _ids: Array = []
var _i := 0
var _dehors := Vector2.ZERO
var _garde := {}
var _vus := {}


func _initialize() -> void:
	_etat = root.get_node("Etat")
	_don = root.get_node("Donnees")
	_etat.FICHIER_SAUVEGARDE = "user://sauvegarde_interieurs_test.json"
	_etat.effacer_sauvegarde()
	_etat.evenement.connect(func(e, _d = null): _vus[e] = true)
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _suivante(e := -1) -> void:
	_etape = e if e >= 0 else _etape + 1
	_t = 0.0


func _recette(id: String) -> Dictionary:
	return _partie.camp.recette(id)


## Fait place nette et pose cette habitation devant le personnage.
func _planter(id: String) -> Node:
	var k: Node = _partie.monde
	var h: Node2D = _partie.humain
	var p: Vector2 = k.gen.depart
	for o in k.autour(p, 90.0):
		k.retirer_objet(o)
	var o: Node = k.placer_objet(id, p)
	h.annuler()
	h.position = p + Vector2(0, o.rayon_solide + 14.0)
	_dehors = h.position
	return o


## Le joueur tient cette direction au clavier (nul : il lâche tout).
func _pousser(d: Vector2) -> void:
	var a := {"haut": Vector2.UP, "bas": Vector2.DOWN, "gauche": Vector2.LEFT, "droite": Vector2.RIGHT}
	for x in a:
		if a[x] == d and not Input.is_action_pressed(x):
			Input.action_press(x)
		elif a[x] != d and Input.is_action_pressed(x):
			Input.action_release(x)


func _dedans() -> bool:
	return _partie.monde.dedans(_partie.humain.position)


func _process(delta: float) -> bool:
	_n += 1
	_t += delta
	_total += delta
	if _total > 240.0:
		print("ÉCHOUÉ (délai, étape %d)" % _etape)
		quit(1)
		return true
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n < 8:
		return false
	var k: Node = _partie.monde
	var h: Node2D = _partie.humain
	var it: Node = _partie.interieurs
	match _etape:
		0:
			_partie.hud.fermer_panneau()
			_ids = _don.interieurs["batiments"].keys()
			verifier(_ids.size() == 7, "sept habitations ont un intérieur")
			_suivante()
		1:
			# chacune : on y entre en la touchant
			_abri = _planter(_ids[_i])
			verifier(_abri.est_habitation(), "%s est une habitation" % _ids[_i])
			_partie.agir_sur(_abri)
			_suivante()
		2:
			if _dedans() and not _partie._passe:
				verifier(_t < 1.0, "%s : dedans en %.2f s" % [_ids[_i], _t])
				verifier(k._piece != null and k._piece.id == _ids[_i], "la pièce est dessinée")
				_garde["zoom"] = _partie._zoom_cible
				_garde["ici"] = h.position
				_garde["loin"] = 0.0
				_suivante()
			elif _t > 5.0:
				verifier(false, "on entre dans %s" % _ids[_i])
				quit(1)
				return true
		3:
			# marcher tout droit, puis de côté : on ne traverse aucun mur
			_pousser([Vector2.UP, Vector2.RIGHT, Vector2.LEFT][mini(2, int(_t / 1.5))])
			_garde["loin"] = maxf(_garde["loin"], h.position.distance_to(_garde["ici"]))
			if not k.gen.sol_piece(h.position, 0.0):
				verifier(false, "resté dans la pièce")
				_suivante()
			elif _t > 4.5:
				verifier(_garde["loin"] > 12.0, "on y marche sans traverser les murs (%d px)" % _garde["loin"])
				_suivante()
		4:
			_pousser(Vector2.ZERO)
			h.position = k.gen.porte(k.gen.rang_interieur(h.position)) - Vector2(0, 14)
			_suivante()
		5:
			# ressortir en marchant vers le bas dans la porte
			_pousser(Vector2.DOWN)
			if not _dedans() and not _partie._passe:
				_pousser(Vector2.ZERO)
				verifier(h.position.distance_to(_abri.position) < 60.0, "on ressort devant la porte")
				verifier(k.libre(h.position, 2.0, h), "sans être coincé")
				_i += 1
				_suivante(1 if _i < _ids.size() else 6)
			elif _t > 5.0:
				verifier(false, "on ressort de %s" % _ids[_i])
				quit(1)
				return true
		6:
			# en marchant droit dans la porte de l'abri
			_abri = _planter("abri_branches")
			h.position = _abri.position + Vector2(it.porte_x(_abri), _abri.rayon_solide / 2.0 + 14.0)
			_suivante()
		7:
			_pousser(Vector2.UP)
			if _dedans() and not _partie._passe:
				_pousser(Vector2.ZERO)
				verifier(true, "on entre en marchant dans la porte (%.1f s)" % _t)
				_suivante()
			elif _t > 6.0:
				verifier(false, "on entre en marchant dans la porte")
				quit(1)
				return true
		8:
			var rang: int = it.rang_ici()
			verifier(not k.au_grand_air(h.position) and not k.sous_terre(h.position), "ni dehors ni sous terre")
			verifier(k.position_dehors(h.position).distance_to(_abri.position) < 60.0, "le monde sait où est la maison")
			var r := _recette("poser_natte")
			for q in it.recettes() + [r]:
				for m in q.get("cout", {}):
					_etat.inventaire[m] = 20
			var savoirs: Node = root.get_node("Technologies")
			for s in savoirs.etats:
				savoirs.etats[s]["etat"] = "maitrisee"
			verifier(it.recettes().size() >= 8, "la fenêtre a sa liste (%d meubles)" % it.recettes().size())
			var p: Vector2 = it.proposer(r, h.position)
			verifier(p != Vector2.INF, "une natte tient dans l'abri")
			var avant: Dictionary = _etat.inventaire.duplicate()
			var o: Node = it.poser(r, p)
			verifier(o != null and o.position.distance_to(p) < 1.0, "elle se pose où l'on veut")
			for m in r["cout"]:
				verifier(int(_etat.inventaire.get(m, 0)) == int(avant[m]) - int(r["cout"][m]), "elle coûte %s" % m)
			verifier(not it.place_valide(r, p)["ok"], "jamais deux nattes l'une sur l'autre")
			verifier(not it.place_valide(r, k.gen.porte(rang) + Vector2(60, -10))["ok"], "ni dans le mur")
			verifier(not it.place_valide(_recette("poser_table"), k.gen.porte(rang) - Vector2(0, 4))["ok"], "ni devant la porte")
			verifier(it.refus(_recette("poser_etabli"), -1) != "", "pas de meuble dehors")
			_garde["natte"] = o
			# on remplit : toujours un passage, jamais deux meubles l'un sur l'autre
			var combien := 0
			for t in 12:
				var rr := _recette("poser_panier")
				var q: Vector2 = it.proposer(rr, h.position)
				if q == Vector2.INF:
					break
				combien += 1
				for m in rr["cout"]:
					_etat.inventaire[m] = 20
				if it.poser(rr, q) == null:
					verifier(false, "un meuble proposé se pose")
					break
			verifier(combien >= 1 and combien < 12, "la place est comptée (%d paniers)" % combien)
			verifier(k.libre(h.position, 4.0, h), "le personnage n'est pas coincé")
			var paniers: Array = it.meubles(rang).filter(func(m): return m.def["id"] == "panier_provisions")
			var dernier: Node = paniers.back()
			var cout: Dictionary = it.recette_de(dernier)["cout"]
			_etat.inventaire.clear()
			var nb: int = it.meubles(rang).size()
			it.reprendre(dernier)
			verifier(it.meubles(rang).size() == nb - 1, "un meuble se reprend")
			verifier(cout.keys().all(func(m): return int(_etat.inventaire.get(m, 0)) == int(cout[m])), "et rend ce qu'il a coûté")
			var place: Vector2 = it.proposer(_recette("poser_natte"), k.gen.porte(rang) + Vector2(20, -30), o)
			verifier(it.deplacer(o, place) and o.position == place.round(), "un meuble se déplace")
			_garde["ou"] = it.meubles(rang).map(func(m): return [m.def["id"], m.position])
			_suivante()
		9:
			# le toucher commence son déplacement ; quitter annule
			_partie.agir_sur(_garde["natte"])
			_suivante()
		10:
			if _t < 0.3:
				return false
			_partie.annuler_placement()
			_partie.commencer_meuble(_recette("poser_natte"))
			verifier(_partie.placement.get("meuble", false), "le meuble suit le doigt")
			_partie.annuler_placement()
			_partie.hud.basculer("camp")
			_suivante()
		11:
			if _t < 0.8:
				return false
			verifier(_partie.hud._panneau_nom == "camp", "la fenêtre de la maison s'ouvre")
			var f: Node = root.find_child("DejaLa", true, false)
			verifier(f != null and f.get_child_count() == _garde["ou"].size(), "elle montre ce qui est déjà là")
			var cartes: Array = root.find_child("APoser", true, false).get_children()
			verifier(cartes.all(func(c): return c.find_child("Nom", true, false).text != "" and c.find_child("Nom", true, false).size.x <= c.size.x), "chaque meuble porte son nom, dans sa case")
			verifier(cartes.all(func(c): return maxf(c.find_child("Image", true, false).size.x, c.find_child("Image", true, false).size.y) >= 24.0), "et une image lisible au doigt")
			_partie.hud.fermer_panneau()
			_partie.sauvegarder()
			_partie.charger()
			_suivante()
		12:
			if _t < 1.5:
				return false
			verifier(_dedans(), "la partie reprend dans la maison")
			var rang: int = it.rang_ici()
			var ou: Array = it.meubles(rang).map(func(m): return [m.def["id"], m.position])
			verifier(ou.size() == _garde["ou"].size() and _garde["ou"].all(func(m): return m in ou), "chaque meuble à sa place")
			for o in k.places:
				if o.piece == rang:
					_abri = o
			verifier(is_instance_valid(_abri) and _abri.def["id"] == "abri_branches", "l'abri garde sa pièce")
			# amélioration : même contenu dans la nouvelle maison
			var p: Vector2 = _abri.position
			var neuf: Node = k.placer_objet("maison_torchis", p + Vector2(120, 0))
			_abri.piece = -1
			k.retirer_objet(_abri)
			it.faire_sortir(rang)
			it.rendre_piece(neuf, rang)
			verifier(not _dedans(), "on sort pendant les travaux")
			verifier(it.meubles(rang).size() == _garde["ou"].size() and neuf.piece == rang, "les meubles suivent dans la nouvelle maison")
			_abri = neuf
			_suivante()
		13:
			if _t < 0.5:
				return false
			it.entrer(_abri)
			_suivante()
		14:
			if _t < 1.5:
				return false
			verifier(_dedans() and k._piece.id == "maison_torchis", "on entre dans la nouvelle")
			var rang: int = it.rang_ici()
			var attendu := {}
			for m in it.meubles(rang):
				for id in it.recette_de(m)["cout"]:
					attendu[id] = int(attendu.get(id, 0)) + int(it.recette_de(m)["cout"][id])
			k.retirer_objet(_abri)
			verifier(not _dedans(), "le bâtiment disparu, on est dehors")
			var rendu := {}
			for o in k.places:
				if is_instance_valid(o) and not o.is_queued_for_deletion() and o.def["id"] == "ballot":
					for id in o.contenu:
						rendu[id] = int(rendu.get(id, 0)) + int(o.contenu[id])
			verifier(attendu.keys().all(func(id): return int(rendu.get(id, 0)) >= int(attendu[id])), "rien n'est perdu : un ballot attend devant")
			verifier(it.dans(rang).is_empty(), "la pièce est vide")
			print("RÉUSSI" if _ok else "ÉCHOUÉ")
			quit(0 if _ok else 1)
			return true
	return false
