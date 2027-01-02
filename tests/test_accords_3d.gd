extends SceneTree
## La 3D : rien ne se fond dans rien (Axel, 2/1/2027). L'herbe s'arrête au pied des roches, une pierre laisse la place au
## bâtiment qu'on pose sur elle, une pierre sur un flanc se couche dans la pente ; l'aulne blanc est un aulne.
var _ko := 0


func _verifier(ok: bool, quoi: String) -> void:
	print("  ", "ok   " if ok else "ÉCHEC", " ", quoi)
	_ko += 0 if ok else 1


func _initialize() -> void:
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://test_accords_3d.json"
	etat.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(42)
	p.hud.fermer_panneau()
	var v: Node = p.vue3d
	var m: Node = p.monde
	var donnees = root.get_node("Donnees")
	var n := 0
	while n < 500 and (n < 60 or v._terrains.size() < 9 or not v.decor._par_nom.size() > 5):
		await process_frame
		n += 1
	# ---- l'herbe
	var roche: Dictionary = {}
	for c in v.formes._cases:
		for f in v.formes._cases[c]:
			if not f["mou"] and f["nom"].contains("bloc") and not f["f"].is_empty():
				roche = f
	if not roche.is_empty():
		var l: Array = v.formes.pleins(roche["p"] - Vector2(64, 64), 128.0)
		_verifier(v.formes.perce(l, roche["p"], 2.0), "pas de touffe au milieu d'un rocher (%s)" % roche["nom"])
		_verifier(not v.formes.perce([roche], roche["p"] + Vector2(roche["r"] + 20.0, 0), 2.0), "et l'herbe pousse à côté")
	# ---- la pierre et la maison
	var ici: Vector2 = p.humain.position + Vector2(120, 0)
	for o in m.autour(ici, 130.0):
		m.retirer_objet(o)
	var pierre := ""
	for id in donnees.objets:
		if str(donnees.objets[id].get("categorie", "")) == "rocher" and v.modele_de(donnees.objets[id], ici + Vector2(20, -14)) == "roche_plate":
			pierre = id
			break
	var o: Node = m.placer_objet(pierre, ici + Vector2(20, -14))
	for i in 60:
		await process_frame
	var maison: Node = m.placer_objet("hutte_herbes", ici)
	var modele: String = v.modele_de(maison.def, ici)
	for i in 240:
		await process_frame
	var pris := 0.0
	for f in v.formes._pres_de(ici, 120.0):
		if f["noeud"] != maison:
			continue
		for g in v.formes._pres_de(ici, 120.0):
			if g["noeud"] == o:
				for q in f["f"]:
					for t in g["f"]:
						for z in Geometry2D.intersect_polygons(q, t):
							var u := 0.0
							for k in z.size():
								u += z[k].cross(z[(k + 1) % z.size()]) * 0.5
							pris += absf(u) / 256.0
	_verifier(modele != "" and pris < 0.05, "la pierre s'écarte du bâtiment posé sur elle (%s, %.2f m² communs, écartée de %.1f m)" % [modele, pris, o.ecart_3d.length() / 16.0])
	# ---- la pente
	var raide := Vector2.INF
	for i in 20000:
		var q: Vector2 = p.humain.position + Vector2.from_angle(i * 2.39996) * sqrt(float(i)) * 5.0
		if v.pret_a(q) and v.pret_a(q + Vector2(20, 20)) and v.pret_a(q - Vector2(20, 20)) and v.normale(q, 0.6).angle_to(Vector3.UP) > 0.25:
			raide = q
			break
	if raide != Vector2.INF:
		var t: Transform3D = v.pose_de(donnees.objets[pierre], "roche_plate", raide, Vector3.ZERO)
		_verifier(t.basis.y.normalized().angle_to(v.normale(raide, 0.9)) < 0.3, "une pierre se couche dans la pente (%d°)" % roundi(rad_to_deg(t.basis.y.normalized().angle_to(Vector3.UP))))
	var aulne: Dictionary = donnees.objets["cypres_chauve_1"]
	_verifier(v.modele_de(aulne, Vector2(10, 20)).begins_with("aulne_blanc"), "l'aulne blanc a son modèle d'aulne")
	print("test_accords_3d : ", "OK" if _ko == 0 else "%d échec(s)" % _ko)
	quit(1 if _ko else 0)
