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
	await p.nouvelle_partie(12)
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
	await _moulin(p)
	await _maisons_de_la_cite(p)
	print("test_tourner : ", "RÉUSSI" if _ko == 0 else "ÉCHOUÉ (%d)" % _ko)
	quit(1 if _ko else 0)


## Le moulin à eau va de lui-même à la rive, sa roue dans le courant ; le sol se met de niveau et le lit se creuse.
func _moulin(p: Node) -> void:
	var etat := root.get_node("Etat")
	etat.creatif = true
	var R: GDScript = load("res://scripts/roue_a_eau.gd")
	var ou := Vector2.INF
	for i in 9000:
		var q: Vector2 = p.humain.position + Vector2.from_angle(i * 2.39996) * sqrt(float(i)) * 20.0
		if p.vue3d.courant(q).length() > 0.5:
			ou = q
			break
	_dire(ou != Vector2.INF, "une rivière coule non loin")
	p.commencer_placement(load("res://scripts/creatif.gd").a_poser(["moulin_eau"]))
	_dire(not p.se_tourne(), "le moulin s'oriente tout seul")
	p.deplacer_placement(ou + Vector2(30, 10))
	_dire(p.placement["ok"], "il tient sur la rive : " + str(p.placement["raison"]))
	var pos: Vector2 = p.placement["pos"]
	var tour: float = p.placement["tour"]
	p.deplacer_placement(pos)
	_dire(p.placement["pos"] == pos, "lâché, il ne glisse plus")
	var c: Dictionary = R.de(root.get_node("Donnees").objets["moulin_eau"])
	var w: Vector2 = R.moyeu(c, pos, tour)
	var v: Vector2 = p.vue3d.courant(w)
	_dire(p.monde.eau_a(w) != 0 and absf(v.normalized().dot(Vector2(0, 1).rotated(tour))) > 0.9, "sa roue est dans l'eau, dans le sens du courant")
	_dire(p.monde.eau_a(R.point(pos, tour, -2.0, -1.8)) == 0, "sa maison est au sec")
	p.valider_placement()
	p.annuler_placement()
	p.humain.position = R.point(pos, tour, -1.0, 2.0)
	p.monde.suivre(p.humain.position, true)
	for i in 900:
		await process_frame
		if i > 60 and p.vue3d.complet() and p.vue3d.a_refaire.is_empty():
			break
	for i in 30:
		await process_frame
	var l: Array = p.monde.places.filter(func(o): return is_instance_valid(o) and o.def["id"] == "moulin_eau")
	_dire(l.size() == 1 and absf(l[0].tour - tour) < 0.01, "il est bâti")
	var eau: float = p.vue3d.eau(w)
	_dire(absf(p.vue3d.hauteur(pos) - eau - float(c["sol_m"])) < 0.15, "la berge est de niveau sous sa porte (%.2f m au-dessus de l'eau)" % (p.vue3d.hauteur(pos) - eau))
	_dire(eau - p.vue3d.hauteur(w) > 0.6, "le lit se creuse sous la roue (%.2f m d'eau)" % (eau - p.vue3d.hauteur(w)))
	var rouage: Array = p.vue3d.find_children("*", "Node3D", true, false).filter(func(n): return "_au_fil" in n and n._objet == l[0])
	_dire(not rouage.is_empty() and rouage[0]._au_fil * -v.dot(Vector2(0, 1).rotated(tour)) > 0.0, "la roue tourne dans le sens de l'eau")


## Dans la cité, une maison se tourne sous la main, et n'en touche jamais une autre.
func _maisons_de_la_cite(p: Node) -> void:
	var etat := root.get_node("Etat")
	var tech := root.get_node("Technologies")
	var Aide: GDScript = load("res://tests/aide_cite.gd")
	etat.creatif = false
	var h: Vector2 = p.humain.position
	p.monde.placer_objet("feu_tribu", h + Vector2(40, 0))
	p.monde.placer_objet("puits", h + Vector2(70, 60))
	etat.gestion_tribu = true
	etat.etat_tribu = 100.0
	etat.eau_accessible = true
	for id in ["agriculture", "poterie", "maison_torchis", "bronze", "hutte_herbes"]:
		tech.etats[id]["etat"] = "maitrisee"
	for i in 70:
		await process_frame
	var cite: Node = p.monde.cite
	cite._attente = 2.0
	for i in 3:
		await process_frame
	_dire(cite.existe(), "la cité naît")
	Aide.tracer(cite, "maisons", Aide.site(cite, "maisons", Vector2(240, 140), [130, 900]))
	for i in 240:
		cite.compter(1.0 / 60.0)
	var l: Dictionary = cite.lots()[0]
	var avant: Rect2 = cite.zone_de(l)
	var n := 0
	for i in 6:
		n += 1 if cite.tourner(l) else 0
	_dire(n == 6 and cite.tour(l) != 0.0, "une maison de la cité tourne (%.0f degrés)" % rad_to_deg(cite.tour(l)))
	_dire(cite.zone_de(l) != avant, "sa place au sol tourne avec elle")
	for a in cite.lots():
		if a["k"] != l["k"] and cite.zone_de(a).grow(-1.0).intersects(cite.zone_de(l).grow(-1.0)):
			_dire(false, "elle ne touche pas sa voisine")
