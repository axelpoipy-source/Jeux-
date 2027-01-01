extends SceneTree
## Collines, falaises et ravines du monde en 3D (Axel, 1er janvier 2027) : on ne traverse pas une falaise, rien n'y pousse ni
## ne s'y bâtit, le bord de l'eau et le départ restent doux, et une maison sur une pente a sa terrasse.
## godot --headless --fixed-fps 60 --path . -s tests/test_relief.gd
var _ko := 0


func _dire(ok: bool, quoi: String) -> void:
	printerr("  ok  " if ok else "  ÉCHEC  ", quoi)
	_ko += 0 if ok else 1


func _initialize() -> void:
	var etat := root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://test_relief.json"
	etat.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(7)
	p.hud.fermer_panneau()
	etat.creatif = true
	var m: Node = p.monde
	var g = m.gen.monts
	_dire(g != null, "le monde en relief a ses collines")
	var h: Vector2 = p.humain.position
	var sec := 0
	var paroi := 0
	var haut := 0
	var rive := 0.0
	var foyer := 0.0
	var pied := Vector2.INF
	for i in 20000:
		var q: Vector2 = h + Vector2.from_angle(i * 2.39996) * sqrt(float(i)) * 50.0
		var v: Vector3 = g.lire(q.x, q.y)
		if m.gen.reseau.loin(q.x, q.y, 30.0) <= 1.0:
			rive = maxf(rive, absf(v.x))
			continue
		if q.distance_to(h) < 20.0 * 16.0:
			foyer = maxf(foyer, absf(v.x))
		sec += 1
		paroi += 1 if v.y > 0.5 else 0
		haut += 1 if v.x > 4.0 else 0
		if pied == Vector2.INF and v.y > 0.5 and m.eau_a(q) == 0:
			pied = q
	var part := 100.0 * paroi / sec
	_dire(part > 0.15 and part < 4.0, "des falaises, sans fermer le pays (%.2f %%)" % part)
	_dire(haut > sec / 50 and haut < sec * 0.6, "des collines et des plaines (%d %% de hauteurs)" % (100 * haut / sec))
	_dire(rive < 0.4, "les rives restent douces (%.2f m)" % rive)
	_dire(foyer < 0.5, "le départ reste plat (%.2f m)" % foyer)
	_dire(not m.libre(pied, 4.0), "une falaise arrête le pas")
	_dire(m.touche_l_eau(Rect2(pied - Vector2(20, 20), Vector2(40, 40))), "rien ne s'y bâtit")
	_dire(not g.paroi(g.au_pied(pied)), "ce qui y tombait se retrouve au pied")
	p.humain.position = g.au_pied(pied)
	m.suivre(p.humain.position, true)
	for i in 240:
		await process_frame
		if i > 90 and p.vue3d.complet():
			break
	var dessus: int = m.autour(p.humain.position, 500.0).filter(func(o): return "def" in o and not o.def.get("categorie", "") in ["animal", "oiseau"] and o.get("cle") != null and g.paroi(o.position)).size()
	_dire(dessus == 0, "ni arbre ni pierre sur la paroi (%d)" % dessus)
	# une maison sur une pente
	var ici := Vector2.INF
	for i in 60000:
		var q: Vector2 = p.humain.position + Vector2.from_angle(i * 2.39996) * sqrt(float(i)) * 12.0
		var a: float = p.vue3d.sol_nu(q + Vector2(-50, 0)) - p.vue3d.sol_nu(q + Vector2(50, 0))
		if absf(a) > 1.0 and absf(a) < 2.5 and not m.touche_l_eau(Rect2(q - Vector2(90, 90), Vector2(180, 180))):
			ici = q
			break
	p.humain.position = ici + Vector2(0, 40)
	m.suivre(p.humain.position, true)
	for i in 120:
		await process_frame
	for o in m.autour(ici, 160.0):
		m.retirer_objet(o)
	p.commencer_placement(load("res://scripts/creatif.gd").a_poser(["maison_briques"]))
	p.hud._souris = false
	p.deplacer_placement(ici)
	_dire(p.placement["ok"], "une maison se pose sur une colline %s" % p.placement["raison"])
	var ou: Vector2 = p.placement["pos"]
	p.valider_placement()
	p.annuler_placement()
	for i in 200:
		await process_frame
	var bas := INF
	var h_ := -INF
	for d in [Vector2(-36, -6), Vector2(36, -6), Vector2(-36, -50), Vector2(36, -50), Vector2(0, -20)]:
		var y: float = p.vue3d.hauteur(ou + d)
		bas = minf(bas, y)
		h_ = maxf(h_, y)
	_dire(h_ - bas < 0.25, "elle a sa terrasse, de niveau (%.2f m d'écart)" % (h_ - bas))
	etat.effacer_sauvegarde()
	printerr("TOUT EST BON" if _ko == 0 else "%d ÉCHEC(S)" % _ko)
	quit(_ko)
