class_name Melee
extends RefCounted
## La bataille devant la cité (Axel, 24/12 : « les gens courent de partout et c'est pas très clair ») : deux
## lignes qui se font face de profil et tiennent leur place, chacun contre celui d'en face, les suivants
## prêts à prendre la place de qui tombe. Tout se déduit d'un instant et d'une graine : les deux
## combattants d'une paire jouent donc la même passe d'armes. Réglages : data/diplomatie.json « melee » ;
## ceux qui se battent : scripts/troupe.gd.


static func conf() -> Dictionary:
	return Donnees.diplomatie["melee"]


## La passe d'armes en cours d'un duel : {"n" : son numéro, "s" : secondes depuis son début, "attaque" : le côté
## (0 ou 1) qui frappe, "issue" : "pare", "touche" ou "esquive"}.
static func passe(graine: int, temps: float) -> Dictionary:
	var c := conf()
	var duree := float(c["passe_s"]) * (0.88 + 0.24 * float(absi(hash([graine, "duree"])) % 100) / 100.0)
	var t := temps + duree * float(absi(hash([graine, "debut"])) % 100) / 100.0
	var n := int(t / duree)
	var h := absi(hash([graine, n]))
	return {"n": n, "s": t - n * duree, "attaque": h % 2, "issue": ["pare", "touche", "esquive", "pare"][(h / 7) % 4]}


## De combien ce combattant (côté 0 ou 1) s'avance vers l'autre à cet instant : un pas pour frapper, un demi-pas
## en arrière pour encaisser. Il ne quitte jamais sa place dans la ligne.
static func elan(graine: int, cote: int, temps: float) -> float:
	var c := conf()
	var p := passe(graine, temps)
	var s: float = p["s"]
	var coup := float(c["coup_s"])
	if p["attaque"] == cote:
		return float(c["fente_u"]) * _bosse(s, coup - 0.4, coup - 0.05, coup + 0.25, coup + 0.7)
	return -float(c["recul_u"][str(p["issue"])]) * _bosse(s, coup, coup + 0.12, coup + 0.3, coup + 0.9)


## Qui tient quelle place quand « tombes » des n soldats sont tombés : { soldat : [file, rang] }. On tombe au
## premier rang ; celui de derrière prend la place, et une file vide est regarnie par la plus longue.
static func rangs(graine: int, n: int, files: int, tombes: int) -> Dictionary:
	var f: Array = []
	for c in files:
		f.append([])
	for i in n:
		f[i % files].append(i)
	for k in mini(tombes, n):
		var c := absi(hash([graine, "tombe", k])) % files
		while f[c].is_empty():
			c = (c + 1) % files
		f[c].pop_front()
		if f[c].is_empty():
			var longue: Array = f.reduce(func(a, b): return b if b.size() > a.size() else a)
			if longue.size() > 1:
				f[c].append(longue.pop_back())
	var res := {}
	for c in files:
		for r in f[c].size():
			res[f[c][r]] = [c, r]
	return res


## 0, monte de a à b, tient jusqu'à c, redescend jusqu'à d.
static func _bosse(s: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, s) * (1.0 - smoothstep(c, d, s))


## Le champ de bataille : près de « ici », plutôt du côté d'où vient l'ennemi (d), là où rien ne cache ni ne
## gêne les deux lignes.
static func champ(cite: Node2D, ici: Vector2, d: Vector2) -> Vector2:
	var demi := Vector2(conf()["champ_u"][0], conf()["champ_u"][1])
	var pas := float(conf()["champ_pas_u"])
	var genes: Array = []                           # ce qui cacherait quelqu'un, tel qu'on le voit
	for o in cite.carte.autour(ici, pas * 8.0 + demi.x + 60.0):
		var e: Array = Donnees.emprises.get(str(o.def["id"]), [])
		if e.size() >= 4 and (float(e[1]) < -20.0 or o.rayon_solide > 0.0):
			genes.append(Rect2(o.position.x + float(e[0]), o.position.y + float(e[1]), float(e[2]) - float(e[0]), -float(e[1])))
	var maisons: Array = cite.lots().map(func(l): return cite.zone_de(l))
	var places := []
	for j in range(-8, 9):
		for i in range(-8, 9):
			var q := (ici + Vector2(i, j) * pas).round()
			places.append([q, q.distance_to(ici) * 0.3 + maxf(0.0, -(q - ici).dot(d)) * 0.2])
	places.sort_custom(func(a, b): return a[1] < b[1])
	var mieux := ici
	var note := INF
	for x in places:
		var n: float = x[1]
		if n >= note:
			break
		var q: Vector2 = x[0]
		var scene := Rect2(q - demi - Vector2(0, 28), demi * 2.0 + Vector2(0, 28))
		for g in genes:
			var part: Rect2 = scene.intersection(g)
			n += 8.0 + part.get_area() * 0.05 if part.has_area() else 0.0
		if n >= note:
			continue
		var large := Rect2(q - demi - Vector2(24, 10), demi * 2.0 + Vector2(48, 80))      # un toit, devant, cacherait tout
		n += 400.0 * maisons.reduce(func(s, z): return s + (1 if z.intersects(large) else 0), 0)
		if cite.carte.enceinte != null and cite.carte.enceinte.protege(q):      # devant la palissade, pas dedans
			n += 250.0
		for k in 21:
			var p := q + Vector2((k % 7 - 3) / 3.0, k / 7 - 1) * demi
			if cite.carte.eau_a(p) != 0 or cite.bloque(p, 4.0):
				n += 600.0                           # personne ne se bat les pieds dans une mare
			if n >= note:
				break
		if n < note:
			note = n
			mieux = q
	return mieux


## Arbres et buissons qui cacheraient les combattants : leur pied est devant eux ou parmi eux.
static func caches(cite: Node2D, la: Vector2) -> Array:
	var demi := Vector2(conf()["champ_u"][0], conf()["champ_u"][1])
	var scene := Rect2(la - demi - Vector2(0, 28), demi * 2.0 + Vector2(0, 28))
	return cite.carte.autour(la, demi.length() + 90.0).filter(func(o):
		var e: Array = Donnees.emprises.get(str(o.def["id"]), [])
		if e.size() < 4 or float(e[1]) > -14.0 or o.def.get("camp") != null or o.position.y < scene.position.y + 30.0:
			return false
		return Rect2(o.position.x + float(e[0]), o.position.y + float(e[1]), float(e[2]) - float(e[0]), -float(e[1])).intersects(scene))


## Ce qui jaillit d'un coup : des éclats clairs sur un bouclier, de la poussière sous des pieds qui glissent.
class Eclat extends Node2D:
	var _grains: Array = []              # [départ, vitesse, taille]
	var _couleur := Color.WHITE
	var _vie := 0.3
	var _t := 0.0

	func jaillir(poussiere: bool, graine: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = graine
		_couleur = Donnees.couleur("sable_2" if poussiere else "ciel_4")
		_vie = 0.7 if poussiere else 0.22
		for i in (7 if poussiere else 6):
			var v := Vector2(rng.randf_range(-14, 14), rng.randf_range(-9, 1)) if poussiere else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(22, 46)
			_grains.append([Vector2(rng.randf_range(-3, 3), 0), v, rng.randf_range(1.5, 3.0) if poussiere else 1.0])

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t >= _vie:
			queue_free()

	func _draw() -> void:
		var u := _t / _vie
		var c := _couleur
		c.a = (0.5 if _vie > 0.5 else 1.0) * (1.0 - u)
		for g in _grains:
			var q: Vector2 = ((g[0] + g[1] * _t) * 2.0).round() / 2.0
			if _vie > 0.5:
				draw_circle(q, float(g[2]) * (1.0 + u), c)
			else:
				draw_line(q, q - g[1].normalized() * 2.5, c, 1.0)


## L'étendard d'un camp, planté derrière sa ligne : il flotte, et tombe quand le camp est battu.
class Etendard extends Node2D:
	var _t: Texture2D
	var _tombe := false
	var _temps := 0.0

	func configurer(blason: int) -> void:
		_t = Donnees.texture("sprites/guerre/etendard_%d.png" % blason)
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.6)

	func tomber() -> void:
		if not _tombe:
			_tombe = true
			create_tween().tween_property(self, "rotation", (-1.0 if scale.x < 0.0 else 1.0) * PI * 0.47, 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

	func partir() -> void:
		var t := create_tween()
		t.tween_property(self, "modulate:a", 0.0, 1.0)
		t.tween_callback(queue_free)

	func _process(delta: float) -> void:
		_temps += 0.0 if _tombe else delta
		queue_redraw()

	func _draw() -> void:
		var l := _t.get_size() / Vector2(4, 1)
		draw_texture_rect_region(_t, Rect2(-2, -l.y, l.x, l.y), Rect2(Vector2(int(_temps * 6.0) % 4 * l.x, 0), l))
