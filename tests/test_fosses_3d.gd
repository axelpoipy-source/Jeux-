extends SceneTree
## Fossés et canaux creusés dans le sol en 3D (Axel, 2 janvier 2027 : « les fossés font des segments, ils ne creusent pas
## le sol de la carte ») : scripts/vue3d/fosses_3d.gd.
## godot --headless --fixed-fps 60 --path . -s tests/test_fosses_3d.gd
var _ko := 0
var _p: Node
var En: GDScript                       # chargé une fois le jeu lancé : il lui faut ses données


func _dire(ok: bool, quoi: String) -> void:
	printerr("  ok  " if ok else "  ÉCHEC  ", quoi)
	_ko += 0 if ok else 1


func _attendre() -> void:
	for i in 2000:
		await process_frame
		if i > 60 and _p.vue3d.complet() and _p.vue3d.fosses._a_creuser.is_empty():
			return


func _initialize() -> void:
	En = load("res://scripts/enceinte.gd")
	var etat := root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://test_fosses_3d.json"
	etat.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	_p.forcer_3d = true
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(7)
	_p.hud.fermer_panneau()
	etat.creatif = true
	var carte: Node = _p.monde
	var vue: Node3D = _p.vue3d
	var aide: GDScript = load("res://tests/aide_canaux.gd")
	# la ligne passe d'un morceau de carte à l'autre, tourne, va en biais et laisse un passage
	var cote: float = carte.n * carte.case_u
	var coin: Vector2 = (_p.humain.position / cote).round() * cote
	var k0: Vector2i = En.case_de(coin)
	_p.humain.position = coin + Vector2(0, 60)
	carte.suivre(_p.humain.position, true)
	await _attendre()
	aide.vider(carte, coin, 260.0)
	var l := []
	for i in range(-5, 5):
		l.append(Vector2i(i, 0))
	for j in range(1, 5):
		l.append(Vector2i(4, j))
	for j in range(1, 4):
		l.append(Vector2i(4 + j, 4 + j))
	var avant := {}
	for q in l:
		avant[q] = vue.hauteur(En.centre_de(k0 + q))
		carte.placer_objet("fosse_defense", En.centre_de(k0 + q))
	carte.fosses.a_refaire()
	await _attendre()
	var moins := INF
	for q in l:
		moins = minf(moins, avant[q] - vue.hauteur(En.centre_de(k0 + q)))
	_dire(moins > 1.0, "le sol descend de plus d'un mètre au fond du fossé (%.2f m)" % moins)
	var saut := 0.0
	var haut := INF
	for i in l.size() - 1:
		var a: Vector2 = En.centre_de(k0 + l[i])
		var b: Vector2 = En.centre_de(k0 + l[i + 1])
		for t in 20:
			var c: float = vue.fosses.creux(a.lerp(b, t / 20.0)).x
			haut = minf(haut, c)
			saut = maxf(saut, absf(c - vue.fosses.creux(a.lerp(b, (t + 1) / 20.0)).x))
	_dire(haut > 1.0 and saut < 0.1, "il est d'un seul tenant, virages compris (au moins %.2f m, %.2f m d'écart d'un pas à l'autre)" % [haut, saut])
	_dire(vue.fosses.creux(En.centre_de(k0 + Vector2i(-8, 0))).x == 0.0, "à côté, le sol n'a pas bougé")
	# le dessin dit la même chose que le sol sous les pieds, des deux côtés d'une couture
	var ecart := 0.0
	var vus := 0
	for m in vue._terrains:
		var t = vue._terrains[m]
		var v: PackedVector3Array = (t.get_child(0) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range((t.n * t.FIN + 1) * (t.n * t.FIN + 1), v.size()):
			var p: Vector2 = (Vector2(m) * t.n + Vector2(v[i].x, v[i].z)) * carte.case_u
			ecart = maxf(ecart, absf(v[i].y - t.hauteur(p)))
			vus += 1
	_dire(vus > 2000 and ecart < 0.01, "ce qu'on voit est ce sur quoi on marche (%d points, %.3f m)" % [vus, ecart])
	var fond: Vector2 = En.centre_de(k0 + Vector2i(-2, 0))
	_p.humain.position = fond
	for i in 20:
		await process_frame
	_dire(_p.humain.position.distance_to(fond) < 4.0 and vue.pied_a(fond) < avant[Vector2i(-2, 0)] - 1.0, "on y descend à pied")
	_dire(carte.fosses.piege(fond) == "fosse", "il arrête toujours les chevaux")
	var n: int = vue.batis.find_children("*", "MeshInstance3D", true, false).size()
	_dire(not vue.batis._faits.keys().any(func(c): return absi(c.x - vue.batis.CLOTURES) < 1 << 20), "plus aucun morceau de fossé posé sur l'herbe (%d)" % n)
	for o in carte.autour(coin, 260.0):
		if o.def.get("id", "") == "fosse_defense":
			carte.retirer_objet(o)
	await _attendre()
	_dire(l.all(func(q): return absf(vue.hauteur(En.centre_de(k0 + q)) - avant[q]) < 0.01), "comblé, le sol se referme")
	# un canal : l'eau court sous le niveau du sol, sans trou d'une case à l'autre
	var s: Dictionary = aide.rive(carte, _p.humain.position, 10, 3)
	var cases := range(9).map(func(i): return s["tete"] + s["dir"] * i)
	_p.humain.position = En.centre_de(cases[4])
	carte.suivre(_p.humain.position, true)
	await _attendre()
	aide.vider(carte, _p.humain.position, 160.0)
	aide.creuser(carte, cases)
	await _attendre()
	var sous := 0
	var sur := 0
	for m in vue._terrains:
		var t = vue._terrains[m]
		if t.canal == null:
			continue
		var x: Array = t.canal.mesh.surface_get_arrays(0)
		for i in x[Mesh.ARRAY_VERTEX].size():
			if int(x[Mesh.ARRAY_TEX_UV][i].y * 64.0) == 20:
				var v: Vector3 = x[Mesh.ARRAY_VERTEX][i]
				if v.y < t.plein((Vector2(m) * t.n + Vector2(v.x, v.z)) * carte.case_u) + 0.02:
					sous += 1
				else:
					sur += 1
	_dire(sous > 100 and sur == 0, "l'eau du canal est dans la terre, pas dessus (%d points, %d au-dessus)" % [sous, sur])
	var c4: Vector2 = En.centre_de(cases[4])
	_dire(vue._terrains[carte.morceau_de(c4)].plein(c4) - vue.hauteur(c4) > 0.5, "le canal aussi creuse le sol")
	printerr("RÉUSSI" if _ko == 0 else "ÉCHOUÉ : %d" % _ko)
	quit(mini(_ko, 1))
