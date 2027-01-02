extends SceneTree
## La 3D : il passe de la marche à la course sans traîner et s'arrête quand on lâche ; il saute par-dessus une pierre basse et pas par-dessus une haute ; il nage dès que l'eau est au ventre et
## reprend pied à la rive ; un arbre brûlé laisse un tronc noirci, jamais un feu de camp ; ce qu'on prend disparaît aussitôt.
var _ko := 0


func _verifier(ok: bool, quoi: String) -> void:
	print("  ", "ok   " if ok else "ÉCHEC", " ", quoi)
	_ko += 0 if ok else 1


func _touches(l: Array) -> void:
	for t in ["haut", "bas", "gauche", "droite", "courir", "sauter"]:
		if InputMap.has_action(t):
			if t in l:
				Input.action_press(t)
			else:
				Input.action_release(t)


func _initialize() -> void:
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://test_gestes_3d.json"
	etat.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(42)
	p.hud.fermer_panneau()
	etat.creatif = true
	var v: Node = p.vue3d
	var m: Node = p.monde
	var h: Node = p.humain
	var n := 0
	while n < 900 and (n < 60 or not v.complet()):
		await process_frame
		n += 1
	# ---- de la marche à la course et retour en 0,3 s, arrêt dès la touche lâchée, clavier perdu (Axel, 2/1/2027)
	var ou: Vector2 = h.position
	# on part d'où rien n'arrête ni ne mouille vers la droite : dans l'eau, on ne court pas
	for k in 400:
		var q: Vector2 = ou + Vector2.from_angle(k * 2.4) * sqrt(k) * 14.0
		if range(0, 130, 5).all(func(x): return m.eau_a(q + Vector2(x, 0)) == 0 and m.libre(q + Vector2(x, 0), 7.0, h)):
			h.position = q
			break
	_touches(["droite"])
	for i in 90:
		await process_frame
	_touches(["droite", "courir"])
	var deb: float = h._allure_3d
	for i in 18:
		await process_frame
	var cours: float = h._allure_3d
	_touches(["droite"])
	for i in 18:
		await process_frame
	_verifier(deb < 1.01 and cours > 1.4 and h._allure_3d < 1.05, "marche, course, marche : 0,3 s chaque fois (%.2f, %.2f, %.2f)" % [deb, cours, h._allure_3d])
	_touches(["droite", "courir"])
	for i in 30:
		await process_frame
	_touches(["courir"])
	for i in 30:
		await process_frame
	var la0: Vector2 = h.position
	for i in 20:
		await process_frame
	_verifier(la0.distance_to(h.position) < 0.5, "la touche lâchée en courant, il s'arrête en une demi-seconde")
	_touches([])
	var e := InputEventKey.new()
	e.keycode = OS.find_keycode_from_string(root.get_node("Donnees").controles["haut"][0])
	e.pressed = true
	Input.parse_input_event(e)
	for i in 2:
		await process_frame
	var tenue := Input.is_action_pressed("haut")
	root.get_node("Cadence").lacher_les_touches()
	for i in 2:
		await process_frame
	_verifier(tenue and not Input.is_action_pressed("haut"), "la fenêtre quittée, aucune touche ne reste tenue")
	h.position = ou
	# ---- le saut
	var ici: Vector2 = h.position
	for o in m.autour(ici, 260.0):
		m.retirer_objet(o)
	for c in [["roche_plate", "", true], ["bloc_erratique", "", false]]:
		var id := ""
		for x in root.get_node("Donnees").objets:
			if v.modele_de(root.get_node("Donnees").objets[x], ici + Vector2(150, 0)) == c[0]:
				id = x
				break
		if id == "":
			print("  (pas de ", c[0], ")")
			continue
		h.position = ici
		var o: Node = m.placer_objet(id, ici + Vector2(150, 0))
		for i in 20:
			await process_frame
		var saute := false
		var pres := INF
		for i in 260:
			_touches(["droite", "courir"])
			if not saute and h.position.x > ici.x + 150.0 - float(v.formes.de(c[0])["r"]) * 16.0 - 24.0:
				saute = true
				h.sauter()
			await process_frame
			pres = minf(pres, h.position.distance_to(o.position))
			if h.position.x > ici.x + 210.0:
				break
		_touches([])
		_verifier((pres < 6.0) == c[2], "%s : %s (à %.1f m de son milieu)" % [c[0], "il saute par-dessus" if c[2] else "trop haut, il bute dessus ou la contourne", pres / 16.0])
		for i in 40:
			await process_frame
		_verifier(not h.en_l_air, "et il a retrouvé le sol")
		m.retirer_objet(o)
	# ---- ce qu'on prend disparaît aussitôt, l'arbre brûlé laisse un tronc noirci
	var l: Array = m.autour(ici, 1500.0).filter(func(x): return "def" in x and str(x.def.get("categorie", "")) == "arbre" and not x.epuise and x.visible)
	l.sort_custom(func(a, b): return a.position.distance_to(ici) < b.position.distance_to(ici))
	var arbre: Node = l[0]
	var la: Vector2 = arbre.position
	h.position = la + Vector2(0, 40)
	for i in 30:
		await process_frame
	arbre.embraser(root.get_node("Donnees").flammes["incendie_arbre"], 0.05)
	for i in 30:
		await process_frame
	var restes: Array = m.places.filter(func(o): return is_instance_valid(o) and o.position.distance_to(la) < 60.0).map(func(o): return str(o.def["id"]))
	_verifier("braises_arbre" in restes and not "feu_camp" in restes, "un arbre brûlé laisse son tronc en braises, pas un feu de camp (%s)" % str(restes))
	for o in m.places:
		if is_instance_valid(o) and o.def["id"] == "braises_arbre":
			_verifier(m.objet_id_proche("feu_camp", o.position, 30.0) == o, "et l'on y prend encore le feu")
			o.vie = 0.01
			break
	for i in 10:
		await process_frame
	restes = m.places.filter(func(o): return is_instance_valid(o)).map(func(o): return str(o.def["id"]))
	_verifier("arbre_calcine" in restes and not "braises_arbre" in restes, "la braise meurt, le tronc froid reste")
	# ---- la nage
	var rive := Vector2.INF
	var vers := Vector2.ZERO
	var r := 40.0
	while rive == Vector2.INF and r < 6000.0:
		for k in 48:
			var q: Vector2 = ici + Vector2.from_angle(k * TAU / 48.0) * r
			if range(0, 15).all(func(e): return m.eau_bloque(q + Vector2.from_angle(k * TAU / 48.0) * e * 12.0)):      # une vraie étendue, pas le bord d'une mare où l'on a pied
				rive = q
				vers = Vector2.from_angle(k * TAU / 48.0)
				break
		r += 12.0
	while m.eau_a(rive) != 0:
		rive -= vers * 4.0
	h.position = rive - vers * 6.0
	m.suivre(h.position, true)
	n = 0
	while n < 900 and (n < 60 or not v.complet()):
		await process_frame
		n += 1
	var nage := false
	for i in 400:
		h._marcher(vers, 1.0 / 60.0)
		await process_frame
		nage = nage or h.nage
		if nage:
			break
	_verifier(nage, "de l'eau au ventre, il nage (%.2f m de fond)" % v.profondeur(h.position))
	var fond: float = v.profondeur(h.position)
	_verifier(fond > 0.7, "et pas avant")
	for i in 700:
		h._marcher(-vers, 1.0 / 60.0)
		await process_frame
		if not h.nage and v.profondeur(h.position) < 0.3:
			break
	_verifier(not h.nage, "il reprend pied à la rive")
	print("ÉCHECS : ", _ko)
	quit(1 if _ko > 0 else 0)
