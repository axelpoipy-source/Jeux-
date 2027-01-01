extends SceneTree
## Ce qui tombe, roule et flotte en 3D (Axel, 1er janvier 2027) : une pierre tombe et s'arrête sur le sol, elle roule dans la
## pente, elle coule dans l'eau ; le bois flotte et le courant l'emporte ; le pied bouscule un caillou sans le perdre.
## godot --headless --fixed-fps 60 --path . -s tests/test_physique.gd
var _ko := 0


func _dire(ok: bool, quoi: String) -> void:
	printerr("  ok  " if ok else "  ÉCHEC  ", quoi)
	_ko += 0 if ok else 1


func _initialize() -> void:
	var etat := root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://test_physique.json"
	etat.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(12)
	p.hud.fermer_panneau()
	etat.creatif = true
	var v: Node3D = p.vue3d
	var f: Node3D = v.physique
	for i in 60:
		await process_frame
	for o in p.monde.autour(p.humain.position, 90.0):
		p.monde.retirer_objet(o)
	for i in 20:
		await process_frame
	var h: Vector2 = p.humain.position
	var b: Array = f.lancer("pierre", h + Vector2(20, 0), 2.0, Vector3(1.0, 1.0, 0))
	for i in 150:
		await process_frame
	_dire(absf(b[f.Y] - v.pied_a(b[f.P])) < 0.2, "une pierre tombe et s'arrête au sol")
	_dire(b[f.V].length() < 0.3 and b[f.P].distance_to(h + Vector2(20, 0)) > 4.0, "elle a roulé un peu, puis s'est posée")
	# dans la rivière
	var eau := Vector2.INF
	for i in 40000:
		var q: Vector2 = h + Vector2.from_angle(i * 2.39996) * sqrt(float(i)) * 20.0
		if v.courant(q).length() > 0.5:
			eau = q
			break
	p.humain.position = eau + Vector2(60, 60)
	p.monde.suivre(p.humain.position, true)
	for i in 400:
		await process_frame
		if i > 60 and v.complet():
			break
	var bois: Array = f.lancer("derive", eau, 1.0, Vector3.ZERO)
	var pierre: Array = f.lancer("pierre", eau, 1.0, Vector3.ZERO)
	for i in 240:
		await process_frame
	_dire(absf(bois[f.Y] - v.eau(bois[f.P])) < 0.3, "le bois flotte")
	_dire(bois[f.P].distance_to(eau) > 12.0, "le courant l'emporte (%.1f m)" % (bois[f.P].distance_to(eau) / 16.0))
	_dire(pierre[f.Y] < v.eau(pierre[f.P]) - 0.1, "la pierre coule")
	_dire(f.corps.filter(func(c): return c[f.S].has("charrie")).size() > 1, "la rivière charrie des brindilles")
	# un caillou sous le pied
	p.humain.position = h
	p.monde.suivre(h, true)
	for i in 400:
		await process_frame
		if i > 60 and v.complet():
			break
	var l: Array = p.monde.autour(h, 900.0).filter(func(o): return "cle" in o and o.cle != "" and str(o.def["id"]) in ["silex_sol", "branches_sol", "pyrite_sol", "os_blanchi"] and not o.epuise)
	_dire(not l.is_empty(), "il y a de petites pierres (%d)" % l.size())
	if not l.is_empty():
		var o: Node = l[0]
		for i in 40:
			p.humain.position = o.position + o.ecart_3d + Vector2(-30 + i * 1.6, 0)
			await process_frame
		_dire(f.pousses.has(Vector2i(o.position.round())), "le pied la bouscule")
		for i in 420:
			await process_frame
		var d: Vector2 = f.decalage(o.position)
		_dire(d != Vector2.INF and d.length() > 1.0 and d.length() < 26.0, "elle se repose plus loin (%.2f m)" % (d.length() / 16.0))
		_dire(o.ecart_3d.distance_to(d) < 0.1, "la main la trouve où on la voit")
	etat.effacer_sauvegarde()
	printerr("TOUT EST BON" if _ko == 0 else "%d ÉCHEC(S)" % _ko)
	quit(_ko)
