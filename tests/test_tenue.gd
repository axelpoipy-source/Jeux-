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
	await _centrage()
	await _rebut()
	await _doigt()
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


func _nomme(nom: String) -> Button:
	for c in p.hud._panneau.find_children(nom, "Button", true, false):
		if not c.is_queued_for_deletion():
			return c
	return null


func _sac_neuf(contenu: Dictionary) -> void:
	p.hud.fermer_panneau()
	E.inventaire.clear()
	E.equipement.clear()
	E.tenue.clear()
	E.ajouter(contenu)
	p.hud.basculer("sac")
	await _images(60)


## Axel, 23/12 : « le personnage est pas au centre du rectangle ». Tous les corps, toutes les tenues :
## ce qui est peint est au milieu du cadre, en largeur comme en hauteur, et n'en sort pas.
func _centrage() -> void:
	var m: Dictionary = E.membre(E.id_meneur())
	var avant := int(m["variante"])
	for v in D.population["variantes"].size():
		m["variante"] = v
		for tenue in ["", "vetement_chaud", "vetement_leger", "cape_fourrure"]:
			await _sac_neuf({} if tenue == "" else {tenue: 1})
			var sp: AnimatedSprite2D = p.hud._panneau.find_children("*", "AnimatedSprite2D", true, false).filter(func(x): return not x.is_queued_for_deletion())[0]
			var f: Script = load("res://scripts/fenetre_sac.gd")
			var c: Rect2 = f._corps(sp, sp.animation)
			var peint := Rect2(sp.position + c.position * sp.scale, c.size * sp.scale)
			var cadre := Rect2(Vector2((sp.get_parent().size.x - f.NICHE.x) / 2, 0), f.NICHE)
			var ecart := peint.get_center() - cadre.get_center()
			verifier(c.size.y > 20 and cadre.encloses(peint) and absf(ecart.x) <= 1.0 and absf(ecart.y) <= 12.0, "corps %d, tenue « %s » : au milieu du cadre (écart %s)" % [v, tenue, ecart])
	m["variante"] = avant


## Le tas de rebut (Axel, 23/12) : rien ne part sans confirmation, on choisit combien, et ce qu'on
## porte sur soi ne se jette pas par erreur.
func _rebut() -> void:
	await _sac_neuf({"pierre": 5, "os": 1, "vetement_leger": 1})
	p.hud._sac_choix = ""
	p.hud._rafraichir_panneau()
	await _images()
	verifier(_nomme("Rebut") != null and _nomme("Rebut").modulate.a == 1.0, "le rebut est toujours bien visible")
	await _clic(_centre(_nomme("Rebut")))
	verifier(_nomme("Confirmer") == null, "sans rien touché, il ne jette rien")
	await _clic(_centre(_bouton("ressource", "pierre")))
	await _clic(_centre(_nomme("Rebut")))
	verifier(E.quantite_sac("pierre") == 5 and _nomme("Confirmer") != null, "toucher le rebut demande d'abord")
	await _clic(_centre(_nomme("Garder")))
	verifier(E.quantite_sac("pierre") == 5 and _nomme("Confirmer") == null, "on peut garder")
	await _clic(_centre(_nomme("Rebut")))
	await _clic(_centre(_nomme("Plus")))
	await _clic(_centre(_nomme("Plus")))
	await _clic(_centre(_nomme("Moins")))
	await _clic(_centre(_nomme("Confirmer")))
	verifier(E.quantite_sac("pierre") == 3, "deux pierres jetées sur cinq (%d restent)" % E.quantite_sac("pierre"))
	await _glisser(_centre(_bouton("ressource", "pierre")), _centre(_nomme("Rebut")))
	verifier(E.quantite_sac("pierre") == 3 and _nomme("Confirmer") != null, "glisser vers le rebut demande aussi")
	await _clic(_centre(_nomme("Tout")))
	await _clic(_centre(_nomme("Confirmer")))
	verifier(E.quantite_sac("pierre") == 0 and _nomme("Confirmer") == null, "tout jeter")
	await _clic(_centre(_bouton("ressource", "os")))
	await _clic(_centre(_nomme("Rebut")))
	verifier(_nomme("Plus") == null and _nomme("Confirmer") != null, "une seule chose : pas de nombre à choisir")
	p.hud.fermer_panneau()
	p.hud.basculer("sac")
	await _images(60)
	verifier(_nomme("Confirmer") == null and E.quantite_sac("os") == 1, "fermer le sac annule")
	await _questions()
	verifier(E.jeter("vetement_leger", 1) == 0 and E.est_porte("vetement_leger"), "ce qu'on porte sur soi ne se jette pas")


## La question se lit en entier pour toutes les choses, une seule ou plusieurs, sur PC et au téléphone.
func _questions() -> void:
	var avant: Dictionary = E.inventaire.duplicate()
	var ids: Array = D.ressources.keys()
	ids.sort_custom(func(a, b): return D.nom_ressource(a).length() > D.nom_ressource(b).length())
	var coupees := []
	for doigt in [false, true]:
		p.hud._taille_barre(doigt)
		for id in ids.slice(0, 30) + ["kit_allumage"]:
			for n in [1, 137]:
				E.inventaire = {id: n}
				p.hud._sac_choix = id
				p.hud._sac_rebut = 1
				p.hud._rafraichir_panneau()
				await _images(2)
				var l: Label = p.hud._panneau.find_children("Question", "Label", true, false).filter(func(x): return not x.is_queued_for_deletion())[0]
				var large: float = l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				if large > l.size.x or p.hud._panneau.size.x > 480:
					coupees.append("%s (%d dans %d)" % [l.text, large, l.size.x])
	verifier(coupees.is_empty(), "la question se lit en entier, même pour les noms les plus longs %s" % [coupees])
	p.hud._taille_barre(false)
	E.inventaire = avant
	p.hud._sac_rebut = 0
	E.inventaire_change.emit()
	await _images()


## Au téléphone, les cases du sac et de la réserve sont à la taille du doigt et tout tient à l'écran.
func _doigt() -> void:
	p.hud._taille_barre(true)
	await _sac_neuf({"pierre": 12, "os": 1})
	p.hud._sac_choix = "pierre"
	p.hud._sac_rebut = 1
	p.hud._rafraichir_panneau()
	await _images(10)
	var ecran := Rect2(Vector2.ZERO, p.hud._taille_ecran())
	var r := Rect2(p.hud._panneau.position, p.hud._panneau.size)
	verifier(_bouton("ressource", "pierre").size.x >= 30 and _bouton("emplacement", "corps").size.x >= 30, "cases du sac à la taille du doigt")
	verifier(ecran.encloses(r) and not r.intersects(Rect2(p.hud.barre.position, p.hud.barre.size)), "le sac tient à l'écran, au-dessus de la barre (%s dans %s)" % [r, ecran])
	E.reserve = {"bois": 4}
	for id in D.ressources:
		E.reserve[id] = 1
	var boite := VBoxContainer.new()
	p.hud._racine.add_child(boite)
	var f: VBoxContainer = load("res://scripts/fenetre_reserve.gd").new()
	boite.add_child(f)
	f.hud = p.hud
	f._cote(boite, "ui/reserve_ouvrir.png", "La réserve du camp", E.reserve, 100.0, "colonnes", f._prendre)
	await _images()
	var liste: Array = boite.find_children("*", "ScrollContainer", true, false)
	verifier(liste.size() == 1 and liste[0].size.y < 170 and liste[0].get_child(0).get_child(0).size.x >= 30, "réserve débordante : grandes cases, la liste défile")
	boite.queue_free()
	E.reserve = {}
	p.hud._taille_barre(false)


func _fenetre() -> void:
	E.ajouter({"bois": 2, "vetement_leger": 1})
	verifier(E.tenue.get("corps", "") == "vetement_leger", "le premier vêtement s'enfile seul")
	E.ajouter({"vetement_chaud": 1, "silex": 1})
	verifier(E.tenue["corps"] == "vetement_leger", "le suivant attend dans le sac")
	p.hud.basculer("sac")
	await _images(60)
	verifier(_bouton("emplacement", "tete") != null, "la tête a sa place dès le début : les bonnets viennent tôt")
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
