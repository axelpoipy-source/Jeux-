extends SceneTree
## L'eau en relief (Axel, 02/01/2027) : aucune rivière ne remonte, un lac est plat, l'eau va vers l'aval et plus vite en pente,
## on nage dans un trou d'eau même d'une petite rivière, la mer a ses vagues et sa plage, et rien ne reste en plan quand on
## part très loin d'un coup. scripts/rivieres.gd, vallees.gd, vue3d/terrain_3d.gd, vue3d/houle_3d.gd.
## Lancer : godot --headless --fixed-fps 60 --path . -s tests/test_eau_douce_3d.gd
var echecs := 0
var _p: Node


func verifier(ok: bool, quoi: String) -> void:
	print(("  ok    " if ok else "  ÉCHEC ") + quoi)
	if not ok:
		echecs += 1


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://test_eau_douce.json"
	etat.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	_p.forcer_3d = true
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(7)
	etat.creatif = true
	var gen = _p.monde.gen
	for i in 4:
		await process_frame
	var lieux := _chercher(gen)
	await _le_long(lieux["pente"], "en pente")
	await _le_long(lieux["calme"], "à plat")
	verifier(vite["en pente"] > vite["à plat"] * 1.3, "l'eau court plus vite en pente (%.2f m/s) qu'à plat (%.2f)" % [vite["en pente"], vite["à plat"]])
	await _lac(lieux["lac"])
	await _nager(lieux["trou"])
	await _mer(gen)
	_sans_lac_sur_le_sable()
	for q in [Vector2(2919.5, -3472.4)] + _plages(gen, 30).slice(0, 3).map(func(r): return r[0]):      # la première : là où l'on a vu le trou
		await _eau_vue(q)
	etat.effacer_sauvegarde()
	print("test_eau_douce_3d : ", "OK" if echecs == 0 else "%d ÉCHEC(S)" % echecs)
	quit(1 if echecs else 0)


## Au passage, on relit tous les bouts de rivière du pays : aucun ne monte.
func _chercher(g) -> Dictionary:
	var res := {"pente": [Vector2.INF, 0.0], "calme": [Vector2.INF, 0.0], "lac": [Vector2.INF, 0.0], "trou": [Vector2.INF, 0.0]}
	var bouts := 0
	var montent := 0
	for k in 1200:
		var p: Vector2 = g.depart + Vector2.from_angle(k * 2.4) * sqrt(k) * 300.0
		for t in g.reseau.traits_en(p.x, p.y):
			bouts += 1
			montent += int(t[7] > t[6] + 0.001)
			var q := Vector2(t[0] + t[2], t[1] + t[3]) * 0.5
			for e in 6:
				p += q - g.reseau._tordre(p.x, p.y)
			if g.reseau.lire(p.x, p.y).x < 0.9:
				continue
			g.vallees.lire(p.x, p.y, g.reseau.traits_en(p.x, p.y))
			var v = g.vallees
			if v.n_lac < -v.LAC:
				if v.pente > res["pente"][1] and v.large > 1.1:
					res["pente"] = [p, v.pente]
				if v.pente < 0.003 and v.large > res["calme"][1] and v.large < 3.0:
					var large: float = v.large
					var q2 := p
					var calme := true
					for e in 40:               # et elle le reste sur vingt mètres
						var c: Vector3 = g.reseau.courant(q2.x, q2.y)
						q2 += Vector2(c.x, c.y) * 8.0
						if e % 5 == 4:
							v.lire(q2.x, q2.y, g.reseau.traits_en(q2.x, q2.y))
							calme = calme and v.pente < 0.006 and v.n > 0.3
					if calme:
						res["calme"] = [p, large]
					v.lire(p.x, p.y, g.reseau.traits_en(p.x, p.y))
			if v.n_lac > res["lac"][1]:
				res["lac"] = [p, v.n_lac]
			if v.large > res["trou"][1] and v.large < 3.3 and v.pente < 0.01:
				res["trou"] = [p, v.large]
	verifier(bouts > 300 and montent == 0, "aucun des %d bouts de rivière ne monte (%d)" % [bouts, montent])
	return res


func _aller(p: Vector2) -> void:
	_p.humain.annuler()
	_p.humain.position = p
	_p.monde.suivre(_p.monde.point_vu(), true)
	var n := 0
	while n < 900 and not (n > 3 and _tout_pres(p)):
		await process_frame
		n += 1
	verifier(_tout_pres(p), "le pays se bâtit après un grand voyage (%d images)" % n)


func _tout_pres(p: Vector2) -> bool:
	for d in [Vector2.ZERO, Vector2(300, 0), Vector2(-300, 0), Vector2(0, 300), Vector2(0, -300)]:
		if not _p.vue3d.pret_a(p + d):
			return false
	return true


var vite: Dictionary = {}


func _le_long(lieu: Array, quoi: String) -> void:
	await _aller(lieu[0])
	var v = _p.vue3d
	var g = _p.monde.gen
	var p: Vector2 = lieu[0]
	var avant: float = v.eau(p)
	var pire := 0.0
	var sec := 0
	var contre := 0
	var somme := 0.0
	var n := 0
	while n < 40:
		var c: Vector3 = g.reseau.courant(p.x, p.y)
		if c.z <= 0.0 or not v.pret_a(p):
			break
		p += Vector2(c.x, c.y) * 8.0
		if g.reseau.lire(p.x, p.y).x < 0.5:
			break
		var y: float = v.eau(p)
		pire = maxf(pire, y - avant)
		avant = minf(avant, y)
		sec += int(v.profondeur(p) <= 0.02)
		var f: Vector2 = v.courant(p)
		contre += int(f.dot(Vector2(c.x, c.y)) < -0.05)
		somme += f.length()
		n += 1
	vite[quoi] = somme / maxi(1, n)
	verifier(n >= 12 and pire < 0.2, "%s, l'eau ne remonte pas sur %d m (au plus %.2f m, l'eau qui bute sur une pierre)" % [quoi, n / 2, pire])
	verifier(sec <= n / 10, "%s, le lit est sous l'eau (%d points secs sur %d)" % [quoi, sec, n])
	verifier(contre <= n / 10, "%s, l'eau va vers l'aval (%d points à contre-courant)" % [quoi, contre])


func _lac(lieu: Array) -> void:
	await _aller(lieu[0])
	var v = _p.vue3d
	var l: Array = []
	for j in range(-12, 13):
		for i in range(-12, 13):
			var p: Vector2 = lieu[0] + Vector2(i, j) * 12.0
			if v.pret_a(p) and _p.monde.gen.vallees.dans_un_lac(p.x, p.y) > 0.8 and _p.monde.gen.reseau.lire(p.x, p.y).x < -3.0:
				l.append(v.eau(p))
	verifier(l.size() > 10 and l.max() - l.min() < 0.05, "un lac est plat (%d points, %.3f m d'écart)" % [l.size(), (l.max() - l.min()) if not l.is_empty() else -1.0])


func _nager(lieu: Array) -> void:
	await _aller(lieu[0])
	var v = _p.vue3d
	var h = _p.humain
	var creux := Vector2.INF
	var d := 1.06
	for j in range(-40, 41):
		for i in range(-40, 41):
			var p: Vector2 = lieu[0] + Vector2(i, j) * 8.0
			if v.pret_a(p) and _p.monde.eau_a(p) == 3 and v.profondeur(p) > d:
				d = v.profondeur(p)
				creux = p
	verifier(creux != Vector2.INF, "une petite rivière a ses trous d'eau (%.2f m)" % d)
	if creux == Vector2.INF:
		return
	h.position = creux
	for i in 5:
		await process_frame
	verifier(h.nage, "et l'on y nage, même si elle se passe à gué ailleurs")
	h.pousse = Vector2.ZERO
	verifier(v.appui(creux) > v.hauteur(creux), "l'eau porte le nageur")


func _mer(g) -> void:
	var p := Vector2.INF
	var large := Vector2.ZERO
	for k in 4000:
		var q: Vector2 = g.depart + Vector2.from_angle(k * 2.4) * sqrt(k) * 260.0
		for e in 4:
			var v: Vector3 = g.au_large(q.x, q.y)
			if absf(v.z) > 60.0:
				break
			q += Vector2(v.x, v.y) * -v.z * 16.0
			large = Vector2(v.x, v.y)
		if absf(g.au_large(q.x, q.y).z) < 0.2 and g.au_large(q.x + large.x * 480.0, q.y + large.y * 480.0).z > 20.0 and g.reseau.lire(q.x, q.y).x < -6.0 and g.largeur_plage(q.x, q.y) > 9.0:
			p = q
			break
	verifier(p != Vector2.INF, "il y a des plages")
	await _aller(p)
	var v3 = _p.vue3d
	var sable := 0
	for m in range(1, 8):
		sable += int(_p.monde.gen.sommet_brut(roundi((p - large * m * 16.0).x / 16.0), roundi((p - large * m * 16.0).y / 16.0))[1] == "cote")
	verifier(sable >= 5, "du sable derrière la ligne d'eau (%d m sur 7)" % sable)
	verifier(v3.hauteur(p - large * 96.0) > v3.hauteur(p) + 0.2 and v3.hauteur(p + large * 160.0) < v3.hauteur(p) - 0.4, "la plage monte vers la terre et descend sous la mer")
	var bas := INF
	var haut := -INF
	for i in 700:
		await process_frame
		var y: float = v3.surface(p + large * 240.0)
		bas = minf(bas, y)
		haut = maxf(haut, y)
	verifier(haut - bas > 0.15 and haut - bas < 1.6, "la houle monte et descend (%.2f m)" % (haut - bas))


## Les plages de ce monde, de la plus large à la moins large : [ligne d'eau, vers le large, largeur, cases d'eau douce sur le sable].
func _plages(g, combien: int) -> Array:
	var res := []
	for k in 3000:
		var q: Vector2 = g.depart + Vector2.from_angle(k * 2.4) * sqrt(k) * 260.0
		var v := Vector3.ZERO
		for e in 4:
			v = g.au_large(q.x, q.y)
			if absf(v.z) > 60.0:
				break
			q += Vector2(v.x, v.y) * -v.z * 16.0
		if absf(v.z) > 60.0 or absf(g.au_large(q.x, q.y).z) > 0.2 or g.reseau.lire(q.x, q.y).x > -6.0 or res.any(func(r): return r[0].distance_to(q) < 700.0):
			continue
		var n := 0
		for m in range(1, int(g.largeur_plage(q.x, q.y))):
			var s: Vector2 = ((q - Vector2(v.x, v.y) * m * 16.0) / 16.0).round()
			n += int(g.au_large(s.x * 16.0, s.y * 16.0).z < -0.5 and g.sommet_brut(int(s.x), int(s.y))[2] == "douce")
		res.append([q, Vector2(v.x, v.y), g.largeur_plage(q.x, q.y), n])
		if res.size() >= combien:
			break
	res.sort_custom(func(a, b): return a[2] > b[2])
	return res


## Un lac né en pleine plage y creusait un grand trou à sec (essai 3D, 02/01/2027).
func _sans_lac_sur_le_sable() -> void:
	var vues := 0
	var cases := 0
	for graine in [7, 11, 42, 2027]:
		for r in _plages(load("res://scripts/generateur_carte.gd").new(graine), 40):
			vues += 1
			cases += r[3]
	verifier(vues > 60 and cases == 0, "aucun lac sur le sable (%d plages de quatre mondes, %d cases)" % [vues, cases])


## Là où la carte dit « de l'eau », on en voit : ni trou à sec, ni eau sous le sol.
func _eau_vue(p: Vector2) -> void:
	await _aller(p)
	var v = _p.vue3d
	var eaux := 0
	var sec := 0
	for j in range(-36, 37):
		for i in range(-36, 37):
			var q: Vector2 = ((p / 16.0).round() + Vector2(i, j)) * 16.0
			if v.pret_a(q) and _p.monde.eau_a(q) != 0:
				eaux += 1
				sec += int(v._terrains[_p.monde.morceau_de(q)].niveau(q) < -0.6 or v.eau(q) < v.hauteur(q) - 0.1)
	verifier(eaux > 100 and sec <= eaux / 200, "toute l'eau de la carte se voit autour de cette plage (%d cases, %d à sec)" % [eaux, sec])
