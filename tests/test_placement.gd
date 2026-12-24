extends SceneTree
## Poser un bâtiment (Axel, 22/12 : « je clique sur un bâtiment, ça me ferme la page, mais je peux
## rien poser ») : de vrais clics et de vrais doigts, de la fenêtre Bâtiments jusqu'au plan posé.
## Usage : godot --headless --path . -s tests/test_placement.gd [-- dossier_de_captures]
## (captures : avec un affichage, ex. xvfb-run, sans --headless)

var p: Node
var echecs := 0
var _dossier := ""


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_placement.json"
	root.get_node("Etat").effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_jouer()


func _images(n := 4) -> void:
	for i in n:
		await process_frame


func _capture(nom: String) -> void:
	if _dossier != "":
		await _images(3)
		root.get_texture().get_image().save_png(_dossier.path_join(nom + ".png"))


func _envoyer(e: InputEvent, pos: Vector2) -> void:
	e.position = root.get_final_transform() * pos
	if e is InputEventMouse:
		e.global_position = e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await _images()


func _souris(pos: Vector2) -> void:
	await _envoyer(InputEventMouseMotion.new(), pos)


func _clic(pos: Vector2, bouton := MOUSE_BUTTON_LEFT) -> void:
	await _souris(pos)
	for appuye in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = bouton
		b.pressed = appuye
		await _envoyer(b, pos)


func _doigt(pos: Vector2, appuye: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.pressed = appuye
	await _envoyer(t, pos)


func _glisser_doigt(pos: Vector2) -> void:
	await _envoyer(InputEventScreenDrag.new(), pos)


func _centre(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size / 2)


## La carte du bâtiment dans la fenêtre ouverte.
func _carte(nom: String) -> Button:
	for b in p.hud._panneau.find_children("*", "Button", true, false):
		if b.tooltip_text.begins_with(nom):
			return b
	return null


func _choisir(nom: String, au_doigt := false) -> void:
	p.hud.basculer("camp")
	await _images()
	var ou := _centre(_carte(nom))
	if au_doigt:
		await _doigt(ou, true)
		await _doigt(ou, false)
	else:
		await _clic(ou)


func _ecran(monde: Vector2) -> Vector2:
	return p.monde.get_canvas_transform() * monde


func _chantiers() -> int:
	return p.camp.chantiers().size()


## Une place libre près du feu, visée par le milieu du dessin, en pixels d'écran.
func _place_libre(r: Dictionary) -> Vector2:
	var q: Vector2 = p.camp.proposer_place(r, p.humain.position)
	return _ecran(q - Vector2(0, p.camp.rect_de(r["place_objet"], q).size.y / 2.0))


## Autour du feu, la hutte trouve de la place dès le départ (critique du 22/12 : presque tout était
## refusé), sans jamais toucher un autre bâtiment ni boucher la grotte.
func _places() -> void:
	var camp: Node = p.camp
	var f: Vector2 = p.feu_tribu().position
	var r := {}
	for rr in root.get_node("Donnees").recettes:
		if rr.get("place_objet", "") == "tente_peaux":
			r = rr
	var bonnes: Array = []
	var essais := 0
	for y in range(-170, 171, 10):
		for x in range(-170, 171, 10):
			if Vector2(x, y).length() <= 170:
				essais += 1
				if camp.place_valide(r, f + Vector2(x, y))["ok"]:
					bonnes.append(f + Vector2(x, y))
	verifier(bonnes.size() * 100 >= essais * 8, "la hutte a de la place près du feu (%d places sur %d)" % [bonnes.size(), essais])
	var touche := 0
	for q in bonnes:
		for o in p.monde.places:
			if is_instance_valid(o) and (camp.se_batit(o) or o.def.has("passage")) and camp.rect_de("tente_peaux", q).intersects(camp._retrait(camp._rect_objet(o)) if camp._a_plat(o) else camp._rect_objet(o)):
				touche += 1
	verifier(touche == 0, "aucune de ces places ne touche un bâtiment ni l'entrée de la grotte")
	var silex: Node = p.monde.placer_objet("silex_sol", bonnes[0] - Vector2(0, 10))
	verifier(camp.place_valide(r, bonnes[0])["ok"], "un silex au sol n'empêche pas de bâtir")
	camp._faucher(camp.rect_de("tente_peaux", bonnes[0]))
	verifier(is_instance_valid(silex) and not silex.is_queued_for_deletion() and not camp.rect_de("tente_peaux", bonnes[0]).has_point(silex.position), "il est poussé à côté, pas perdu")
	var ballot: Node = p.monde.placer_objet("ballot", bonnes[0] - Vector2(0, 10))
	var v: Dictionary = camp.place_valide(r, bonnes[0])
	verifier(not v["ok"] and v.get("gene") == ballot, "un ballot garde sa place, et c'est lui qu'on montre")
	p.monde.retirer_objet(ballot)
	var scories: Node = p.monde.placer_objet("scories_fondeur", bonnes[0] - Vector2(0, 10))
	verifier(camp.place_valide(r, bonnes[0])["ok"], "des scories à ras du sol ne gênent pas")
	p.monde.retirer_objet(scories)
	var muets := 0
	for y in range(-160, 161, 20):
		for x in range(-160, 161, 20):
			var w: Dictionary = camp.place_valide(r, f + Vector2(x, y))
			if not w["ok"] and w["raison"] in ["La place est prise.", root.get_node("Donnees").camp["degager"]["gene_arbre"], root.get_node("Donnees").camp["degager"]["gene_roche"], root.get_node("Donnees").camp["degager"]["gene_sol"], "Trop près du feu.", "Quelqu'un se tient là."] and not is_instance_valid(w.get("gene")):
				muets += 1
	verifier(muets == 0, "tout ce qui prend la place est désigné")


func _jouer() -> void:
	await _images(3)
	p.nouvelle_partie(7)
	await _images(10)
	var h: Node = p.hud
	h.fermer_panneau()
	h.guide.arreter()
	var tas: Dictionary = p.camp.recette("batir_tas_bois")
	var nom := str(tas["nom"])
	root.get_node("Technologies").maitriser("maitrise_feu")
	await _images(10)
	h.fermer_panneau()

	# sans feu de la tribu : la fenêtre reste ouverte et dit pourquoi
	await _choisir(nom)
	verifier(h._panneau_nom == "camp" and p.placement.is_empty(), "sans feu de la tribu, la fenêtre reste ouverte")
	verifier(h._avis_camp.visible and h._avis_camp.text.contains("feu"), "elle dit ce qui manque : %s" % h._avis_camp.text)
	await _capture("1_sans_feu")
	await _clic(_centre(h._avis_camp))
	verifier(h._panneau_nom == "fabriquer", "toucher l'avis mène à l'atelier")
	h.fermer_panneau()

	# avec le feu : le plan suit la souris, un clic le pose
	p.monde.placer_objet("feu_tribu", p.humain.position + Vector2(0, 30))
	root.get_node("Etat").signaler("feu_tribu_allume")
	await _images(20)
	p.camp.maj_reserve()      # la tribu étale tout de suite sa peau à provisions, pas pendant qu'on vise la même place
	h.fermer_panneau()
	await _choisir(nom)
	verifier(h._panneau == null and not p.placement.is_empty(), "un clic sur la carte ferme la fenêtre et tient le plan")
	var but := _place_libre(tas)
	await _souris(but + Vector2(60, -30))
	var avant: Vector2 = p.placement["pos"]
	await _souris(but)
	verifier(p.placement["pos"] != avant and p.rect_placement().get_center().distance_to(h._point_du_monde(but)) < 3.0, "le plan suit la souris sans qu'on clique")
	verifier(p.placement["zone"]._gene == null, "rien n'est désigné quand la place est bonne")
	verifier(p.placement["ok"] and not h._placement_boutons["confirmer"].visible, "la place est bonne, pas de bouton à valider")
	await _capture("2_souris")
	await _souris(_ecran(p.feu_tribu().position))
	verifier(not p.placement["ok"] and h._placement_raison.visible, "sur le feu, le plan est refusé : %s" % h._placement_raison.text)
	await _images(8)
	verifier(h._objet_survole(p.monde.get_global_mouse_position()) != null and not h._etiquette.visible, "le nom de ce qui est sous la souris ne cache pas la raison")
	await _souris(_centre(h._placement_boutons["annuler"]))
	verifier(h._etiquette.visible or h._placement_boutons["annuler"].tooltip_text == "", "la croix, elle, se nomme encore")
	await _capture("3_refuse")
	await _clic(_ecran(p.feu_tribu().position))
	verifier(_chantiers() == 0 and not p.placement.is_empty(), "un clic au mauvais endroit ne pose rien et garde le plan")
	but = _place_libre(tas)      # la peau à provisions vient de se poser près du feu
	await _clic(but)
	verifier(_chantiers() == 1 and p.placement.is_empty(), "un clic à la bonne place pose le bâtiment")

	# annuler : clic droit, Échap, croix
	await _choisir(nom)
	await _clic(but, MOUSE_BUTTON_RIGHT)
	verifier(p.placement.is_empty() and _chantiers() == 1, "clic droit : annulé")
	await _choisir(nom)
	var k := InputEventKey.new()
	k.keycode = KEY_ESCAPE
	k.physical_keycode = KEY_ESCAPE
	k.pressed = true
	Input.parse_input_event(k)
	Input.flush_buffered_events()
	await _images()
	verifier(p.placement.is_empty() and h._panneau == null, "Échap : annulé, sans ouvrir de fenêtre")
	await _choisir(nom)
	await _clic(_centre(h._placement_boutons["annuler"]))
	verifier(p.placement.is_empty() and _chantiers() == 1, "la croix : annulé")

	# au doigt : glisser, puis valider
	await _choisir(nom, true)
	verifier(not p.placement.is_empty() and h._placement_boutons["confirmer"].visible, "au doigt, le plan paraît avec ses deux boutons")
	but = _place_libre(tas)
	var depart := _ecran(p.rect_placement().get_center())
	await _doigt(depart, true)
	await _glisser_doigt(depart + Vector2(50, 20))
	verifier(p.rect_placement().get_center().distance_to(h._point_du_monde(depart + Vector2(50, 20))) < 3.0, "le plan suit le doigt")
	await _glisser_doigt(but)
	await _doigt(but, false)
	verifier(_chantiers() == 1 and p.placement["ok"], "le doigt levé ne pose pas encore")
	await _capture("4_doigt")
	var ou := _centre(h._placement_boutons["confirmer"])
	await _doigt(ou, true)
	await _doigt(ou, false)
	verifier(_chantiers() == 2 and p.placement.is_empty(), "le bouton vert pose le bâtiment")

	# loin du camp : le plan reste sous les yeux, le chemin du camp est montré
	p.humain.annuler()
	p.humain.position = p.feu_tribu().position + Vector2(700, 0)
	p._recadrer()
	await _images(10)
	await _choisir(nom, true)
	verifier(h.montre_point(p.placement["pos"]) and not p.placement["ok"], "loin du camp, le plan est à l'écran : %s" % p.placement["raison"])
	await _capture("5_loin")

	_places()

	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d" % echecs)
	root.get_node("Etat").effacer_sauvegarde()
	quit(0 if echecs == 0 else 1)
