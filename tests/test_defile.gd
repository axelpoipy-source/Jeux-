extends SceneTree
## Les listes défilent au doigt, d'où que le doigt parte : une case, un bouton ou le vide (critique du
## 23/12 : au téléphone, la fenêtre Bâtiments ne bougeait qu'en partant du vide). Un doigt qui glisse ne
## touche rien ; un toucher bref touche encore. Dans le livre, glisser tourne la page, d'une ligne aussi.
## Usage : godot --headless --path . -s tests/test_defile.gd [-- fenêtre…]

const FENETRES := ["camp", "tribu", "sac", "fabriquer", "tri", "savoir", "fiche", "points", "menu", "aide", "commandes", "maj", "ensemble"]
const DOIT_DEFILER := ["camp", "maj", "fabriquer"]      # avec tout débloqué, elles dépassent forcément l'écran

var p: Node
var echecs := 0
var finis := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_defile.json"
	root.get_node("Etat").effacer_sauvegarde()
	root.size = Vector2i(1600, 720)               # un téléphone en paysage
	Input.emulate_touch_from_mouse = true         # l'écran se dit tactile (le défilement au doigt en dépend)
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_jouer()
	# une erreur de script arrête la suite sans rien dire : on ne reste pas bloqué
	create_timer(150.0).timeout.connect(func():
		print("ÉCHOUÉ (arrêté en route)")
		quit(1))


func _images(n := 2) -> void:
	for i in n:
		await process_frame


## Une fenêtre s'ouvre en grandissant : ses cases ne sont à leur place qu'une fois le mouvement fini. On
## l'attend en temps de jeu, jamais en images (le nombre d'images par seconde change d'une machine à l'autre).
func _ouverte() -> void:
	await create_timer(0.8).timeout
	await _images()


func _poser(pos: Vector2, appuye: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.pressed = appuye
	t.position = root.get_final_transform() * pos
	Input.parse_input_event(t)
	Input.flush_buffered_events()


func _glisser(depart: Vector2, vers: Vector2) -> void:
	_poser(depart, true)
	await _images(1)
	var avant := depart
	for i in 8:
		var ici := depart.lerp(vers, (i + 1) / 8.0)
		var d := InputEventScreenDrag.new()
		d.position = root.get_final_transform() * ici
		d.relative = root.get_final_transform().basis_xform(ici - avant)
		avant = ici
		Input.parse_input_event(d)
		Input.flush_buffered_events()
		await _images(1)
	_poser(vers, false)
	await _images()


func _milieu(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size / 2)


func _cadre(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)


## Ce qui se touche dans la liste et se voit à l'écran.
func _touchables(dans: Node, vu: Rect2) -> Array:
	var r := []
	for e in dans.find_children("*", "BaseButton", true, false):
		if e.is_visible_in_tree() and vu.has_point(_milieu(e)):
			r.append(e)
	return r


func _jouer() -> void:
	await _images(5)
	p.nouvelle_partie(7)
	await _images(10)
	var E = root.get_node("Etat")
	for r in root.get_node("Donnees").recettes:
		E.recettes_connues[r["id"]] = true
	var T = root.get_node("Technologies")
	for id in T.etats:
		T.etats[id]["etat"] = "eclairee"
		T.maitriser(id)
	for r in root.get_node("Donnees").ressources:
		E.inventaire[r["id"] if r is Dictionary else r] = 3
	await _images(10)
	var h: Node = p.hud
	var demandees := Array(OS.get_cmdline_user_args())
	for nom in (demandees if not demandees.is_empty() else FENETRES):
		h.fermer_panneau()
		h._ouvrir(nom, _arg(nom))
		await _ouverte()
		if h._panneau == null:
			print("  --   « %s » : pas ouverte ici" % nom)
			continue
		var listes: Array = h._panneau.find_children("*", "ScrollContainer", true, false)
		verifier(listes.all(func(l): return l is Defile), "« %s » : ses listes suivent le doigt" % nom)
		var defilables := listes.filter(func(l): return l.get_v_scroll_bar().max_value > l.size.y + 20)
		print("       « %s » : %d liste(s), %d à faire défiler" % [nom, listes.size(), defilables.size()])
		if nom in DOIT_DEFILER:
			verifier(not defilables.is_empty(), "« %s » dépasse l'écran" % nom)
		for l in defilables:
			await _essayer(nom, l)
	if demandees.is_empty():
		await _toucher_encore()
		await _livre()
		await _arbre()
		await _emporter()
		await _atelier()
		verifier(finis == 5, "toutes les vérifications sont allées au bout (%d sur 5)" % finis)
	h.fermer_panneau()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(1 if echecs else 0)


func _arg(nom: String) -> Variant:
	match nom:
		"savoir", "fiche":
			return "poterie"
	return null


## Glisser vers le haut à partir de plusieurs cases visibles : la liste bouge, aucune case ne répond.
func _essayer(nom: String, l: ScrollContainer) -> void:
	var h: Node = p.hud
	var vu := _cadre(l).intersection(root.get_visible_rect())
	var cases := _touchables(l, vu)
	print("       « %s » : %d cases visibles" % [nom, cases.size()])
	var pas := maxi(1, cases.size() / 6)
	var immobiles := []
	var touchees := [0]
	for c in cases:
		c.pressed.connect(func(): touchees[0] += 1)
	for i in range(0, cases.size(), pas):
		if not is_instance_valid(cases[i]) or not is_instance_valid(l):
			break
		l.scroll_vertical = 0
		await _images()
		var de := _milieu(cases[i])
		await _glisser(de, de - Vector2(0, 90))
		if not is_instance_valid(l) or h._panneau_nom != nom:
			verifier(false, "« %s » : glisser ne ferme ni ne change la fenêtre" % nom)
			return
		if l.scroll_vertical < 10:
			immobiles.append(i)
	verifier(immobiles.is_empty(), "« %s » défile en partant d'une case (immobiles : %s)" % [nom, immobiles])
	verifier(touchees[0] == 0, "« %s » : glisser ne touche aucune case" % nom)


## Un toucher bref, même un peu tremblant, choisit encore le bâtiment.
func _toucher_encore() -> void:
	var h: Node = p.hud
	h.fermer_panneau()
	h._ouvrir("camp")
	await _ouverte()
	var l: ScrollContainer = h._panneau.find_children("*", "ScrollContainer", true, false)[0]
	var c: BaseButton = _touchables(l, _cadre(l))[3]
	var vu := [0]
	c.pressed.connect(func(): vu[0] += 1)
	var m := _milieu(c)
	await _glisser(m, m + Vector2(3, 3))
	verifier(vu[0] == 1, "un toucher bref choisit encore la case (%d)" % vu[0])
	finis += 1


func _livre() -> void:
	var h: Node = p.hud
	for partie in ["recettes", "ressources", "batiments"]:
		h.fermer_panneau()
		h._partie_livre = partie
		h._ouvrir("livre")
		await create_timer(0.8).timeout
		var livre: Control = h._panneau.find_children("*", "", true, false).filter(func(n): return n.has_method("au_sommaire"))[0]
		livre.aller_au_chapitre("")
		await create_timer(0.8).timeout
		var avant := "%s %d" % [livre.chapitre, livre.double]
		var lignes: Array = livre.find_children("*", "Label", true, false).filter(func(x): return x.is_visible_in_tree() and x.text.length() > 4)
		verifier(lignes.size() > 2, "livre, %s : des lignes au sommaire (%d)" % [partie, lignes.size()])
		if lignes.is_empty():
			continue
		var de := _milieu(lignes[-1])      # la page de droite
		await _glisser(de, de - Vector2(150, 0))
		await create_timer(0.8).timeout
		var apres := "%s %d" % [livre.chapitre, livre.double]
		verifier(apres != avant, "livre, %s : glisser depuis une ligne tourne la page (« %s » -> « %s »)" % [partie, avant, apres])
	finis += 1


## L'arbre suit le doigt posé sur un savoir, sans ouvrir ce savoir.
func _arbre() -> void:
	var h: Node = p.hud
	h.fermer_panneau()
	h._ouvrir("arbre")
	await _ouverte()
	var a: Control = h._arbre
	a.aller_a_l_age("prehistoire")
	await _images()
	var bulle := Vector2.INF
	for id in a._pos:
		var q: Vector2 = a.a_l_ecran(a._pos[id])
		if Rect2(Vector2.ZERO, a.size).grow(-20).has_point(q) and q.y > a.size.y / 2:
			bulle = a.get_global_transform_with_canvas() * q
	verifier(bulle != Vector2.INF, "un savoir sous le doigt")
	var avant: Vector2 = a._centre
	await _glisser(bulle, bulle - Vector2(0, 90))
	verifier(h._panneau_nom == "arbre" and a._centre.distance_to(avant) > 10, "l'arbre glisse en partant d'un savoir")
	finis += 1


## Sac plein à déborder : glisser vers le haut défile sans rien emporter ; vers le bas, la liste étant
## en haut, emporte la chose jusqu'à la barre.
func _emporter() -> void:
	var h: Node = p.hud
	h.fermer_panneau()
	h._ouvrir("sac")
	await _ouverte()
	var l: ScrollContainer = h._panneau.find_children("*", "ScrollContainer", true, false)[0]
	var c: BaseButton = _touchables(l, _cadre(l)).filter(func(x): return x.has_meta("ressource") and str(x.get_meta("ressource")) != "")[2]
	for essai in [[Vector2(0, -60), false], [Vector2(0, 60), true]]:
		await create_timer(1.0).timeout      # la liste finit sur son élan
		l.scroll_vertical = 0
		await _images()
		var m := _milieu(c)
		_poser(m, true)
		await _images(1)
		verifier(c.is_pressed(), "sac : le doigt est bien posé sur la chose")
		for i in 6:
			var d := InputEventScreenDrag.new()
			d.position = root.get_final_transform() * (m + essai[0] * (i + 1) / 6.0)
			d.relative = root.get_final_transform().basis_xform(essai[0] / 6.0)
			Input.parse_input_event(d)
			Input.flush_buffered_events()
			await _images(1)
		verifier(root.gui_is_dragging() == essai[1], "sac, doigt %s : %s" % ["vers le bas" if essai[1] else "vers le haut", "la chose suit" if essai[1] else "la liste défile, rien n'est emporté"])
		_poser(m, false)
		await _images()
	finis += 1


## Atelier avec bien plus de choses que l'écran n'en montre (critique du 23/12) : on atteint la dernière,
## la toucher la pose sans que la liste remonte, et la glisser vers la peau l'y emporte.
func _atelier() -> void:
	var h: Node = p.hud
	h.fermer_panneau()
	h.pieces_atelier.clear()
	h._ouvrir("fabriquer")
	await _ouverte()
	var a: Control = h._panneau.find_child("Atelier", true, false)
	var l: ScrollContainer = a._stock
	verifier(_cadre(l).end.y <= root.get_visible_rect().end.y, "atelier : la liste tient dans l'écran")
	l.scroll_vertical = 100000
	await _images()
	var bas := l.scroll_vertical
	var garnies := func(): return a._stock.get_child(-1).get_children().filter(func(x): return x.has_meta("ressource"))
	var c: Control = garnies.call()[-1]
	verifier(bas > 0 and _cadre(l).grow(1).encloses(_cadre(c)), "atelier : la dernière chose se voit en entier")
	for i in 5:
		await _glisser(_milieu(c), _milieu(c) + Vector2(2, 2))
		await create_timer(0.4).timeout
		c = garnies.call()[-1]
	# chaque chose n'est qu'en trois exemplaires : la dernière rangée peut se vider et la liste raccourcir d'autant
	var fond := int(l.get_v_scroll_bar().max_value - l.get_v_scroll_bar().page)
	verifier(h.pieces_atelier.size() == 5 and absi(l.scroll_vertical - mini(bas, fond)) <= Defile.JEU, "atelier : la toucher la pose, la liste ne remonte pas (%d pièces, %d puis %d)" % [h.pieces_atelier.size(), bas, l.scroll_vertical])
	var zone := _cadre(a._zone)
	await _glisser(_milieu(c), Vector2(zone.position.x + 60, zone.get_center().y))
	await _images(4)
	verifier(h.pieces_atelier.size() == 6, "atelier : glissée vers la peau, elle s'y pose (%d pièces)" % h.pieces_atelier.size())
	h.pieces_atelier.clear()
	finis += 1
