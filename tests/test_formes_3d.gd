extends SceneTree
## La 3D : chaque chose a son contour vrai, rien ne passe au travers. On lance le vrai jeu en 3D, on marche au hasard des
## directions, et l'on vérifie que ni le héros ni les bêtes ne sont jamais dans ce qui se voit.
var _ko := 0


func _verifier(ok: bool, quoi: String) -> void:
	print("  ", "ok   " if ok else "ÉCHEC", " ", quoi)
	_ko += 0 if ok else 1


func _initialize() -> void:
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://test_formes_3d.json"
	etat.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(42)
	p.hud.fermer_panneau()
	var n := 0
	while n < 900 and (n < 60 or not p.vue3d.complet()):
		await process_frame
		n += 1
	var v: Node = p.vue3d
	var formes = v.formes
	_verifier(formes._cases.size() > 20, "le paysage a ses contours (%d cases)" % formes._cases.size())
	var donnees = root.get_node("Donnees")
	var ronds := 0
	for nom in donnees.vue3d_empreintes:
		for f in donnees.vue3d_empreintes[nom]["f"]:
			ronds += 1 if f.size() >= 10 else 0
	_verifier(ronds > 120, "des contours tirés des modèles, pas des cubes (%d de cinq côtés et plus)" % ronds)
	var h: Node = p.humain
	var dedans := 0
	var fait := 0.0
	var t0 := Time.get_ticks_usec()
	for k in 24:
		var dir := Vector2.from_angle(k * 2.4)
		for i in 90:
			var avant: Vector2 = h.position
			h._marcher(dir, 1.0 / 60.0)
			fait += h.position.distance_to(avant)
			if not formes.libre(h.position, 3.5, h):
				dedans += 1
	print("  ", (Time.get_ticks_usec() - t0) / 24 / 90, " µs par pas ; ", roundi(fait / 16.0), " m parcourus")
	_verifier(dedans == 0, "le héros ne traverse rien (%d pas dans une chose)" % dedans)
	_verifier(fait / 16.0 > 40.0, "et il ne reste pas coincé")
	# les bêtes, une demi-minute
	var pire := 0.0
	var qui := ""
	var melees := 0
	for i in 700:
		await process_frame
		if i < 100 or i % 10 != 0:
			continue
		var l: Array = v._acteurs.values().filter(func(a): return a._bete and a.visible and a.rythme < 10 and not a.double.abattue)      # celles qui sont hors de la vue attendent
		for a in l:
			var s: float = formes.sortie(a._ici, a._rayon * 12.0, a.double).length() / 16.0
			if s > pire:
				pire = s
				qui = a.modele
	_verifier(pire < 0.35, "aucune bête dans un arbre ou un rocher (au pire %.2f m, %s)" % [pire, qui])
	print("test_formes_3d : ", "OK" if _ko == 0 else "%d échec(s)" % _ko)
	quit(1 if _ko else 0)
