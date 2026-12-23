extends SceneTree
## Ce que le personnage porte sur lui (demande d'Axel, 23/12) : emplacements, enfiler et enlever à la
## souris, poids, réserve, tribu, sauvegarde, invité.
## Usage : godot --headless --path . -s tests/test_tenue.gd

var echecs := 0
var p: Node
var E: Node
var D: Node


func _initialize() -> void:
	_tout.call_deferred()


func verifier(ok: bool, quoi: String) -> void:
	print(("  ok " if ok else "ÉCHEC ") + quoi)
	if not ok:
		echecs += 1


func _images(n := 6) -> void:
	for i in n:
		await process_frame


func _souris(pos: Vector2, presse: bool) -> void:
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = presse
	m.position = root.get_final_transform() * pos
	m.global_position = m.position
	root.push_input(m)
	await _images(4)


func _bouger(pos: Vector2, masque: int) -> void:
	var m := InputEventMouseMotion.new()
	m.position = root.get_final_transform() * pos
	m.global_position = m.position
	m.relative = Vector2(20, 0)
	m.button_mask = masque
	root.push_input(m)
	await _images(4)


func _clic(pos: Vector2) -> void:
	await _bouger(pos, 0)
	await _souris(pos, true)
	await _souris(pos, false)
	OS.delay_msec(50)


func _glisser(de: Vector2, vers: Vector2) -> void:
	await _bouger(de, 0)
	await _souris(de, true)
	for q in [de + Vector2(20, 0), vers, vers]:
		await _bouger(q, MOUSE_BUTTON_MASK_LEFT)
	await _souris(vers, false)


func _bouton(meta: String, valeur: String) -> Button:
	for c in p.hud._panneau.find_children("*", "Button", true, false):
		if not c.is_queued_for_deletion() and str(c.get_meta(meta, "")) == valeur:
			return c
	return null


func _centre(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size / 2)


func _tout() -> void:
	E = root.get_node("Etat")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://test_tenue.json"
	E.effacer_sauvegarde()
	_donnees()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	await _images(3)
	p.nouvelle_partie(7)
	await _images(5)
	p.hud.fermer_panneau()
	E.inventaire.clear()
	E.equipement.clear()
	E.tenue.clear()
	E.climat_membres.clear()
	await _fenetre()
	_regles()
	_tribu()
	_sauvegarde()
	_invite()
	E.effacer_sauvegarde()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d échec(s)" % echecs)
	quit(1 if echecs else 0)


func _donnees() -> void:
	var places := {}
	for e in D.inventaire["tenue"]["emplacements"]:
		places[e["id"]] = 0
		verifier(e["cote"] in ["gauche", "droite"] and ResourceLoader.exists("res://assets/" + e["vide"]), "emplacement « %s » dessiné" % e["id"])
	for id in D.ressources:
		var e: String = E.se_porte(id)
		if D.ressources[id].has("vetement") or e != "":
			verifier(places.has(e), "%s se porte à un emplacement qui existe (%s)" % [id, e])
			if places.has(e):
				places[e] += 1
	verifier(not 0 in places.values(), "chaque emplacement a de quoi se remplir %s" % places)


func _fenetre() -> void:
	E.ajouter({"bois": 2, "vetement_leger": 1})
	verifier(E.tenue.get("corps", "") == "vetement_leger", "le premier vêtement s'enfile seul")
	E.ajouter({"vetement_chaud": 1, "silex": 1})
	verifier(E.tenue["corps"] == "vetement_leger", "le suivant attend dans le sac")
	p.hud.basculer("sac")
	await _images(60)
	verifier(_bouton("emplacement", "tete") == null, "la tête ne se montre pas avant d'avoir de quoi la couvrir")
	verifier(_bouton("ressource", "vetement_leger") == null, "ce qu'on porte n'est plus dans les cases du sac")
	await _clic(_centre(_bouton("ressource", "vetement_chaud")))
	verifier(E.tenue["corps"] == "vetement_chaud" and _bouton("ressource", "vetement_leger") != null, "toucher un vêtement l'enfile, l'autre revient au sac")
	await _images(3)
	verifier(p.humain._tenue == "vetement_chaud" or E.vetement_porte(E.membres[0]) == "vetement_chaud", "il se voit sur le personnage")
	await _clic(_centre(_bouton("emplacement", "corps")))
	verifier(not E.tenue.has("corps") and _bouton("ressource", "vetement_chaud") != null, "toucher l'emplacement l'enlève")
	await _glisser(_centre(_bouton("ressource", "vetement_leger")), _centre(_bouton("emplacement", "corps")))
	verifier(E.tenue.get("corps", "") == "vetement_leger", "glisser du sac au personnage")
	await _glisser(_centre(_bouton("ressource", "vetement_chaud")), _centre(_bouton("emplacement", "cou")))
	verifier(not E.tenue.has("cou"), "un vêtement ne se met pas au cou")
	await _glisser(_centre(_bouton("emplacement", "corps")), _centre(_bouton("ressource", "bois")))
	verifier(not E.tenue.has("corps"), "glisser du personnage au sac")
	var refus := []
	E.refus.connect(func(t): refus.append(t))
	await _clic(_centre(_bouton("emplacement", "epaules")))
	verifier(refus.size() == 1 and refus[0] != "", "un emplacement vide, sans rien à y mettre, le dit (%s)" % [refus])
	E.climat_membres[E.id_meneur()] = {"froid": 2}
	verifier(E.vetement_conseille() == "vetement_chaud", "au froid, le jeu conseille la fourrure")
	var panneau: Rect2 = p.hud._panneau.get_global_rect()
	verifier(not panneau.intersects(p.hud.barre.get_global_rect()) and panneau.position.y >= 0, "la fenêtre tient au-dessus de la barre")
	var ids := []
	for id in D.ressources:
		if E.poids(id) < 0.5 and ids.size() < 60:
			ids.append(id)
			E.inventaire[id] = 1
	E.inventaire_change.emit()
	await _images(10)
	panneau = p.hud._panneau.get_global_rect()
	verifier(not panneau.intersects(p.hud.barre.get_global_rect()) and panneau.position.y >= 0, "sac débordant : la liste défile, la fenêtre ne grandit pas")
	p.hud.find_child("Sac", true, false)._defile.scroll_vertical = 40
	await _images(3)
	p.hud._toucher_sac("bois")
	await _images(10)
	verifier(p.hud._panneau.find_children("*", "ScrollContainer", true, false)[-1].scroll_vertical == 40, "la liste reste où on l'a laissée")
	p.hud.fermer_panneau()
	E.inventaire.clear()
	E.equipement.clear()
	E.tenue.clear()


func _regles() -> void:
	var base: float = E.capacite_sac()
	E.ajouter({"panier": 1, "collier": 1})
	verifier(E.tenue["dos"] == "panier" and E.capacite_sac() == base + 15.0, "le panier au dos fait porter plus")
	verifier(E.effet_outils("cueillir")["rendement"] >= 2.0, "et sert à la cueillette")
	E.enlever("dos")
	verifier(E.capacite_sac() == base and E.quantite("panier") == 1, "ôté du dos, il est au sac et ne sert plus")
	E.porter("panier")
	E.equiper("panier")
	verifier(not E.tenue.has("dos") and E.en_main() == "panier", "le seul panier est au dos ou en main, pas les deux")
	verifier(E.capacite_sac() == base + 15.0, "tenu, il sert encore")
	E.porter("panier")
	verifier(E.tenue["dos"] == "panier" and not E.est_equipe("panier"), "remis au dos, il quitte la barre")
	verifier(E.se_garde("collier"), "vider son sac ne déshabille pas")
	E.retirer({"collier": 1})
	verifier(not E.tenue.has("cou"), "le collier offert quitte le cou")
	verifier(not E.porter("silex") and not E.porter("collier"), "on ne porte que ce qui se porte, et qu'on a")


func _tribu() -> void:
	E.inventaire.clear()
	E.tenue.clear()
	E.ajouter_membre(-1.0)
	var autre: Dictionary = E.membres[1]
	E.ajouter({"vetement_chaud": 1})
	verifier(E.vetement_porte(autre) == "", "un seul vêtement : le meneur le porte, l'autre n'a rien")
	E.ajouter({"vetement_chaud": 1, "vetement_leger": 1})
	E.climat_membres[int(autre["id"])] = {"chaleur": 2}
	verifier(E.vetement_porte(autre) == "vetement_leger", "les autres se changent seuls selon le climat")
	E.climat_membres[int(autre["id"])] = {"froid": 2}
	verifier(E.vetement_porte(autre) == "vetement_chaud", "et prennent ce que le meneur laisse")
	E.enlever("corps")
	verifier(E.vetement_porte(E.membre(E.id_meneur())) == "", "le meneur déshabillé le reste")


func _sauvegarde() -> void:
	E.porter("vetement_leger")
	var d: Dictionary = JSON.parse_string(JSON.stringify(E.vers_dict()))
	E.tenue.clear()
	E.depuis_dict(d)
	verifier(E.tenue == {"corps": "vetement_leger"}, "la tenue survit à la sauvegarde")
	d.erase("tenue")
	E.depuis_dict(d)
	verifier(E.tenue.has("corps"), "une partie d'avant : on garde un vêtement sur soi")


func _invite() -> void:
	var autre := int(E.membres[1]["id"])
	E.porter("vetement_leger")
	E.au_nom_de(autre, false, func(): E.ajouter({"cape_fourrure": 1}))
	verifier(E.sacs[autre]["tenue"] == {"epaules": "cape_fourrure"} and E.tenue == {"corps": "vetement_leger"}, "un joueur invité a sa propre tenue")
	verifier(E.vetement_porte(E.membres[1]) == "cape_fourrure" and E.vetement_porte(E.membres[0]) == "vetement_leger", "chacun se voit vêtu de la sienne")
	var d: Dictionary = E.vers_dict_pour(autre)
	verifier(d["tenue"] == {"epaules": "cape_fourrure"} and d["membres"][0]["tenue"] == "vetement_leger", "l'hôte envoie à l'invité sa tenue et celle des autres")
