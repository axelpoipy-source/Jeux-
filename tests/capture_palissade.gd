extends SceneTree
## Captures de la palissade (images à montrer à Axel). Usage : godot --path . --resolution 960x540
## -s tests/capture_palissade.gd -- dossier [suffixe] [doigt] ; sans --headless (xvfb-run).

var _dossier := "/tmp"
var _suffixe := ""
var _p: Node
var _n := 0


func _initialize() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1920, 1080) if not "doigt" in OS.get_cmdline_user_args() else Vector2i(1600, 720))
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dossier = a[0]
	if a.size() > 1:
		_suffixe = a[1]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_palissade.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _process(_d: float) -> bool:
	_n += 1
	if _n == 3:
		_p.nouvelle_partie(7)
	if _n == 12:
		_jouer()
	return false


func _attendre(images: int) -> void:
	RenderingServer.render_loop_enabled = _p.vue3d == null or not _p.vue3d.active
	for i in images:
		await process_frame
	RenderingServer.render_loop_enabled = true


func _photo(nom: String) -> void:
	if _p.vue3d != null and _p.vue3d.active:        # « vue3d » : on attend que le pays soit posé, sans rien dessiner
		RenderingServer.render_loop_enabled = false
		var n := 0
		while n < 900 and (n < 20 or not _p.vue3d.complet()):
			await process_frame
			n += 1
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [_dossier, nom, _suffixe])
	print("photo ", nom)


func _jouer() -> void:
	var etat = root.get_node("Etat")
	var techno = root.get_node("Technologies")
	var carte: Node = _p.monde
	for t in ["feu", "hutte", "torchis", "maison_torchis", "palissade"]:
		if techno.etats.has(t):
			techno.maitriser(t)
	_p.hud.fermer_panneau()
	paused = false
	Input.warp_mouse(Vector2(4, 400))
	_p.hud.guide.set_process(false)
	_p.hud.guide._carte.visible = false
	_p.hud.guide._fleche.visible = false
	var ici: Vector2 = (_p.humain.position / 20.0).round() * 20.0
	for o in carte.autour(ici, 190.0):
		if o.def.has("passage") or str(o.def.get("categorie", "")) in ["rocher", "bloc_mine"]:
			carte.retirer_objet(o)
	# devant la porte, on voit clair
	for o in carte.autour(ici + Vector2(0, 130), 110.0):
		if o.def.get("action", "") == "abattre":
			carte.retirer_objet(o)
	carte.placer_objet("feu_tribu", ici)
	for b in [["maison_torchis", Vector2(-62, -8)], ["maison_torchis", Vector2(66, -14)], ["hutte_herbes", Vector2(-4, -62)], ["sechoir", Vector2(50, 40)], ["tas_bois", Vector2(-46, 44)]]:
		if root.get_node("Donnees").objets.has(b[0]):
			var q: Vector2 = ici + b[1]
			_p.camp._faucher(_p.camp.rect_de(b[0], q))
			for o in carte.autour(q, 60.0):
				if o.rayon_solide > 0.0 and o.def.get("action", "") == "abattre":
					carte.retirer_objet(o)
			carte.placer_objet(b[0], q)
	_p.humain.position = ici + Vector2(16, 30)
	etat.ajouter({"bois": 12})
	_p.hud._souris = not ("doigt" in OS.get_cmdline_user_args())
	await _attendre(20)
	_p.commencer_placement(_p.camp.recette("batir_palissade"))
	_p.hud._souris = not ("doigt" in OS.get_cmdline_user_args())
	await _attendre(70)
	print(_p.hud.trace.neuf.size(), " ", _p.hud.trace.prix(), " ", _p.hud.trace._etat)
	await _photo("1_tour_propose")
	_p.hud.trace.valider()
	await _attendre(80)
	await _photo("2_plan")
	for k in carte.enceinte.plans.keys():
		var o: Node = carte.enceinte.plans[k]["o"]
		var q: Vector2 = o.position
		var porte: bool = carte.enceinte.plans[k]["porte"]
		carte.retirer_objet(o)
		carte.placer_objet("porte_pieux" if porte else "pieux", q)
		carte.enceinte.plantee(q)
	_p.humain.annuler()
	_p.humain.position = ici + Vector2(16, 30)
	await _attendre(80)
	_p._zoom_cible = 1.0
	await _attendre(60)
	_p.hud._phrase.visible = false
	print("fermée : ", carte.enceinte.fermee)
	await _photo("3_finie")
	_p._zoom_cible = 2.0
	var porte: Vector2 = Vector2.ZERO
	for e in carte.enceinte.murs.values():
		if e["porte"]:
			porte = e["o"].position
	_p.humain.position = porte + Vector2(3, 6)
	await _attendre(70)
	Input.warp_mouse(Vector2(4, 400))
	await _attendre(5)
	await _photo("4_porte")
	# une caravane de passage et un convoi attendent devant la porte
	var mv: Node = carte.vivant
	mv.set_process(false)
	var droit := PackedVector2Array()
	for i in 61:
		droit.append((ici + Vector2(480, -40)).lerp(ici, i / 60.0 * 0.82))
	var pts: Array = mv._jusqu_a_la_porte("photo", [droit, []])
	var place: Vector2 = _p.camp._devant_la_porte(ici)
	print("{caravane ", place - porte, " convois ", mv.cote_des_convois(carte.enceinte.devant_les_portes(ici)[0]["devant"], Vector2(1, 0)), "}")
	carte.placer_objet("caravane_de_passage_1", place.round())
	for o in carte.autour(porte + Vector2(0, 60), 90.0):
		if o.def.get("action", "") in ["abattre", "cueillir"]:
			carte.retirer_objet(o)
	var trajet: Array = mv._trajet({"cle": "photo", "points": pts})
	var l := 0.0
	for i in trajet[0].size() - 1:
		l += trajet[0][i].distance_to(trajet[0][i + 1])
	mv._creer_convoi("photo#0", trajet[0], l, l - 4.0, 1.0, root.get_node("Donnees").monde_vivant["routes"]["marchands"])
	mv._changer_de_route(mv._convois["photo#0"], trajet[0], l, trajet)
	var marques := []
	for m in pts[1]:
		marques.append([root.get_node("Donnees").texture("props/carte/routes/pave_%d.png" % (1 + m[2] % 4)), m[0], m[2] & 16 == 16])
	mv._routes_dessin.marques = marques
	mv._routes_dessin.queue_redraw()
	_p.humain.position = porte + Vector2(0, -46)
	_p._zoom_cible = 1.5
	await _attendre(150)
	await _photo("5_marchands")
	quit()
