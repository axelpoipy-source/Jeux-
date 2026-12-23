extends SceneTree
## Revenir sur une construction (Axel, 23/12) : annuler un chantier, le déplacer avant qu'il soit fini,
## déconstruire un bâtiment ; de vrais clics et de vrais doigts, à pied et vu d'en haut.
## Usage : godot --headless --path . -s tests/test_deconstruire.gd [-- dossier_de_captures]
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
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_deconstruire.json"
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


func _toucher(pos: Vector2) -> void:
	await _doigt(pos, true)
	await _doigt(pos, false)


func _dessus(o: Node) -> Vector2:
	return _ecran(o.rect_clic().get_center())


func _poser(id: String, pieces := 0) -> Node:
	var r: Dictionary = p.camp.recette(id)
	var q: Vector2 = p.camp.proposer_place(r, p.humain.position)
	var o: Node = p.camp.poser_chantier(r, q)
	for i in pieces:
		p.camp.avancer(o)
	return o


func _bati(id: String) -> Node:
	var r: Dictionary = p.camp.recette(id)
	return p.monde.placer_objet(r["place_objet"], p.camp.proposer_place(r, p.humain.position))


func _echap() -> void:
	var k := InputEventKey.new()
	k.keycode = KEY_ESCAPE
	k.physical_keycode = KEY_ESCAPE
	k.pressed = true
	Input.parse_input_event(k)
	Input.flush_buffered_events()
	await _images()


func _jouer() -> void:
	await _images(3)
	p.nouvelle_partie(7)
	await _images(10)
	var h: Node = p.hud
	var u: Control = h.outils
	var E: Node = root.get_node("Etat")
	h.fermer_panneau()
	h.guide.arreter()
	for t in root.get_node("Donnees").technologies:
		if t.get("age", "") == "prehistoire":
			root.get_node("Technologies").etats[t["id"]]["etat"] = "maitrisee"
	p.monde.placer_objet("feu_tribu", p.humain.position + Vector2(0, 30))
	E.signaler("feu_tribu_allume")
	await _images(80)
	h.fermer_panneau()
	E.ajouter({"bois": 12, "feuilles": 6, "pierre": 6})
	p.humain.annuler()

	# ---- déplacer un chantier entamé, à la souris
	var o := _poser("construire_abri_branches", 2)
	var depose: Dictionary = p.camp.depose(o).duplicate()
	verifier(not depose.is_empty() and not p.camp.manque(o).is_empty(), "un chantier entamé, pas fini : %s" % depose)
	p.humain.position = o.position + Vector2(0, 14)
	p._recadrer()
	await _souris(Vector2(5, 300))
	await _images(30)
	verifier(h._plan_vise == o and u.boutons["deplacer"].visible and u.boutons["annuler"].visible, "près du chantier, déplacer et annuler se montrent")
	verifier(not u.boutons["deplacer"].get_global_rect().intersects(h._question.get_global_rect()) and not u.boutons["annuler"].get_global_rect().intersects(h._question.get_global_rect()), "sans cacher le « ? »")
	await _capture("1_boutons")
	var ancienne: Vector2 = o.position
	await _clic(_centre(u.boutons["deplacer"]))
	verifier(p.placement.get("chantier") == o, "le chantier est repris en main")
	verifier(p.camp.place_valide(p.placement["recette"], ancienne, o).get("gene") != o, "il ne se gêne pas lui-même")
	await _clic(Vector2(400, 300), MOUSE_BUTTON_RIGHT)
	verifier(is_instance_valid(o) and o.position == ancienne and o.modulate.a == 1.0 and p.camp.depose(o) == depose, "clic droit : il reste où il était")
	p.commencer_deplacement(o)
	await _images()
	var r: Dictionary = p.camp.recette("construire_abri_branches")
	var but := Vector2.INF
	for a in 48:
		var q: Vector2 = p.feu_tribu().position + Vector2.from_angle(TAU * a / 48) * (70.0 + 25.0 * (a % 4))
		if q.distance_to(ancienne) > 50.0 and p.camp.place_valide(r, q.round(), o)["ok"] and h.montre_point(q):
			but = q.round()
			break
	var ou := _ecran(but - Vector2(0, p.rect_placement().size.y / 2.0))
	await _souris(ou)
	await _capture("2_deplace")
	await _clic(ou)
	await _images()
	var liste: Array = p.camp.chantiers()
	verifier(liste.size() == 1 and p.placement.is_empty() and liste[0].position.distance_to(but) < 3.0, "un clic le repose ailleurs, sans double")
	o = liste[0]
	verifier(p.camp.depose(o) == depose and o._plan != null, "rien n'est perdu de ce qui était bâti")
	var bois: int = E.quantite("bois")
	p.camp.avancer(o)
	verifier(E.quantite("bois") < bois or E.quantite("feuilles") < 6, "on continue à le bâtir à sa nouvelle place")

	# ---- annuler un chantier, au doigt
	E.au_camp = true
	var avant := {"bois": E.quantite("bois"), "feuilles": E.quantite("feuilles")}
	var pris: Dictionary = o.chantier["pris"].duplicate()
	p.humain.annuler()
	p.humain.position = o.position + Vector2(0, 14)
	p._recadrer()
	await _toucher(Vector2(5, 300))
	p.humain.annuler()
	await _images(30)
	await _toucher(_centre(u.boutons["annuler"]))
	verifier(is_instance_valid(o) and is_instance_valid(u.bulle), "un seul toucher n'annule rien : la bulle demande")
	await _capture("3_annuler")
	await _toucher(_centre(u.confirmer))
	verifier(p.camp.chantiers().is_empty() and not is_instance_valid(u.bulle), "confirmé : le chantier s'en va")
	verifier(E.quantite("bois") == avant["bois"] + int(pris.get("bois", 0)) and E.quantite("feuilles") == avant["feuilles"] + int(pris.get("feuilles", 0)), "tout ce qui y était revient : %s" % pris)

	# ---- déconstruire un bâtiment fini
	var hutte := _bati("batir_hutte_herbes")
	await _images(10)
	h.basculer("camp")
	await _images()
	await _capture("4_fenetre")
	var b: Button = h._panneau.find_child("Deconstruire", true, false)
	verifier(b != null, "la fenêtre Bâtiments propose de déconstruire")
	await _clic(_centre(b))
	verifier(u.actif and h._panneau == null, "on choisit le bâtiment sur la carte")
	p.humain.position = hutte.position + Vector2(0, 12)
	p._recadrer()
	await _images(10)
	await _clic(_dessus(p.feu_tribu()))
	verifier(not is_instance_valid(u.bulle) and h._phrase.visible, "le feu de la tribu reste, et on dit pourquoi")
	await _clic(_dessus(hutte))
	verifier(is_instance_valid(u.bulle) and u.cible == hutte, "la hutte touchée se montre avec ce qu'elle rendra")
	verifier(p.camp.rendu(hutte) == {"bois": 2, "cordelette": 1}, "la moitié du solide, rien des herbes : %s" % p.camp.rendu(hutte))
	await _capture("5_deconstruire")
	bois = E.quantite("bois")
	E.au_camp = true
	await _clic(_centre(u.confirmer))
	verifier(not is_instance_valid(hutte) or hutte.is_queued_for_deletion(), "confirmé : la hutte est défaite")
	verifier(E.quantite("bois") == bois + 2, "le bois revient")
	await _echap()
	verifier(not u.actif and h._panneau == null, "Échap quitte le mode")

	# ---- les réserves
	var depots: Array = p.camp.depots()
	verifier(depots.size() == 1 and not p.camp.retirable(depots[0])["ok"], "la dernière réserve reste")
	var remise := _bati("batir_remise")
	p.camp.maj_reserve()
	verifier(p.camp.retirable(remise)["ok"], "une réserve de trop se retire")
	E.reserve["pierre"] = 1000
	verifier(not p.camp.retirable(remise)["ok"], "pas si son contenu n'a plus de place")
	E.reserve.erase("pierre")
	p.camp.deconstruire(remise)

	# ---- loin du camp : ce qui ne tient pas au sac attend sur place
	var loin: Vector2 = p.feu_tribu().position + Vector2(900, 0)
	E.au_camp = false
	E.inventaire["pierre"] = E.quantite_sac("pierre") + E.place_au_sac("pierre")
	p.camp._rendre({"pierre": 5}, loin)
	verifier(p.camp._ballot_pres_de(loin) != null, "loin du camp, le trop-plein attend en ballot")
	E.inventaire.erase("pierre")

	# ---- une amélioration s'annule en rendant l'ancien bâtiment, et ne se déplace pas
	var abri := _bati("construire_abri_branches")
	var am: Node = p.camp.poser_chantier(p.camp.recette("construire_hutte_peaux"), Vector2.ZERO)
	verifier(p.camp.deplacer_chantier(am, am.position + Vector2(60, 0)) == null, "une amélioration reste sur place")
	p.camp.demonter(am)
	verifier(p.monde.places.any(func(x): return x.def["id"] == "abri_branches"), "annulée, elle rend l'abri d'avant")
	await _images()

	# ---- vu d'en haut
	for t in ["poterie", "agriculture", "bronze"]:
		root.get_node("Technologies").etats[t]["etat"] = "maitrisee"
	h._maj_age()
	h.fermer_panneau()
	if not p.monde.cite.existe():
		p.monde.cite.fonder()
	p.monde.cite.set_process(false)      # ses bâtisseurs finiraient le chantier avant nous
	p.ouvrir_vue_haute()
	await _images(60)
	h.fermer_panneau()
	verifier(p.vue_haute, "la cité se voit d'en haut")
	var c := _poser("batir_tas_bois")
	p.monde.regard = c.position
	await _images(60)
	await _clic(_dessus(c))
	await _images(10)
	verifier(h._plan_vise == c and u.boutons["deplacer"].visible, "d'en haut, toucher un chantier montre ses boutons")
	await _capture("6_cite_chantier")
	await _clic(_centre(u.boutons["annuler"]))
	await _clic(_centre(u.confirmer))
	verifier(p.camp.chantiers().is_empty(), "d'en haut aussi, il s'annule")
	var tas := _bati("batir_tas_bois")
	p.monde.regard = tas.position
	await _images(60)
	h.vue_cite.choisir("effacer")
	await _clic(_dessus(tas))
	verifier(u.cible == tas, "« Retirer » vaut aussi pour un grand bâtiment")
	await _capture("7_cite_retirer")
	await _clic(_centre(u.confirmer))
	verifier(not is_instance_valid(tas) or tas.is_queued_for_deletion(), "confirmé : il est retiré")

	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d" % echecs)
	E.effacer_sauvegarde()
	quit(0 if echecs == 0 else 1)
