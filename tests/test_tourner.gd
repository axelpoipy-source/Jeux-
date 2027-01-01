extends SceneTree
## Tourner un bâtiment avant de le poser, en 3D (Axel, 1er janvier) : sa place au sol, son contour et sa porte tournent avec lui.
## godot --headless --fixed-fps 60 --path . -s tests/test_tourner.gd
var _ko := 0


func _dire(ok: bool, quoi: String) -> void:
	printerr("  ok  " if ok else "  ÉCHEC  ", quoi)
	_ko += 0 if ok else 1


func _initialize() -> void:
	var etat := root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://test_tourner.json"
	etat.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(7)
	p.hud.fermer_panneau()
	etat.creatif = true
	var h: Vector2 = p.humain.position
	for o in p.monde.autour(h, 400.0):
		p.monde.retirer_objet(o)
	for i in 30:
		await process_frame
	var r: Dictionary = p.camp.recette("batir_hutte_herbes")
	_dire(not r.is_empty(), "la recette de la hutte existe")
	p.commencer_placement(load("res://scripts/creatif.gd").a_poser(["hutte_herbes"]))
	_dire(p.se_tourne(), "le plan tenu peut tourner")
	p.placement["pos"] = (h + Vector2(0, -60)).round()
	var milieu: Vector2 = p.placement["pos"] + p.coeur_placement()
	var droit: Rect2 = p.camp.sol_de("hutte_herbes", p.placement["pos"])
	p.tourner_placement(6)
	_dire(absf(p.placement["tour"] - PI / 2.0) < 0.01, "six crans font un quart de tour")
	_dire((p.placement["pos"] + p.coeur_placement()).distance_to(milieu) < 1.5, "il tourne sur lui-même")
	var la: Rect2 = p.camp.sol_de("hutte_herbes", p.placement["pos"], p.placement["tour"])
	_dire(absf(la.size.x - droit.size.y) < 0.5 and absf(la.size.y - droit.size.x) < 0.5, "sa place au sol tourne avec lui")
	_dire(p.placement["ok"], "la place est bonne : " + str(p.placement["raison"]))
	var ou: Vector2 = p.placement["pos"]
	p.valider_placement()
	p.annuler_placement()
	var o: Node = null
	for x in p.monde.autour(ou, 20.0):
		if x.def["id"] == "hutte_herbes":
			o = x
	_dire(o != null and absf(o.tour - PI / 2.0) < 0.01, "posé, il garde son orientation")
	for i in 40:
		await process_frame
	var f: Array = p.vue3d.formes._par.get(o.get_instance_id(), [])
	if f.is_empty():
		f = p.vue3d.formes._par.values().reduce(func(a, l): return a + l.filter(func(e): return e["noeud"] == o), [])
	_dire(not f.is_empty(), "il a son contour de contact")
	# un quart de tour : ce qui était devant (y) regarde maintenant à gauche (-x)
	var vus := PackedVector2Array()
	for e in f:
		for q in e["f"]:
			vus.append_array(q)
	var z := Rect2(vus[0], Vector2.ZERO)
	for q in vus:
		z = z.expand(q)
	var c := z.get_center()
	# le contour tourné est celui du modèle, tourné : chaque sommet se retrouve
	var brut: Array = p.vue3d.formes.de("hutte_herbes")["f"][0]
	var attendu: Vector2 = o.position + Vector2(brut[0], brut[1]).rotated(PI / 2.0) * 16.0
	_dire(Array(vus).any(func(q): return q.distance_to(attendu) < 0.5) and z.has_point(c), "son contour a tourné autour du seuil")
	_dire(not p.monde.libre(o.position + Vector2(24, 0), 4.0), "on ne traverse pas ses murs là où il est vraiment")
	# on entre par la porte, du côté où elle regarde
	p.humain.position = o.position + Vector2(-14, 0)
	p.humain.pousse = Vector2(1, 0)
	_dire(p.interieurs.devant_la_porte(o, p.humain), "marcher droit dans sa porte fait entrer")
	p.humain.pousse = Vector2(0, -1)
	_dire(not p.interieurs.devant_la_porte(o, p.humain), "l'ancien côté n'est plus une porte")
	var d: Dictionary = o.vers_dict()
	_dire(absf(float(d.get("tour", 0.0)) - PI / 2.0) < 0.01, "la sauvegarde retient l'orientation")
	p.interieurs.ouvrir(o)
	var dehors: Vector2 = p.monde.position_dehors(p.monde.gen.porte(o.piece))
	_dire(dehors.x < o.position.x - 3.0 and absf(dehors.y - o.position.y) < 2.0, "on ressort devant la porte")
	# en survie : le chantier tourne, puis le bâtiment fini
	etat.creatif = false
	var ch: Node = p.camp.poser_chantier(r, o.position + Vector2(120, 40), PI / 4.0) if p.camp.verifier(r)["ok"] else null
	if ch != null:
		p.camp._achever(ch, r)
		var fini: Array = p.monde.autour(o.position + Vector2(120, 40), 20.0).filter(func(x): return x.def["id"] == "hutte_herbes")
		_dire(not fini.is_empty() and absf(fini[0].tour - PI / 4.0) < 0.01, "le chantier fini garde son orientation")
	print("test_tourner : ", "RÉUSSI" if _ko == 0 else "ÉCHOUÉ (%d)" % _ko)
	quit(1 if _ko else 0)
