extends RefCounted
## Pour les tests, les captures et le joueur automatique : dessiner des rues de cité comme le ferait
## un joueur pressé, dans un coin libre. Le jeu, lui, ne trace jamais rien tout seul.


## Des rues qui ondulent, l'une sous l'autre, dans ce rectangle.
static func rues_dans(cite: Node, type: String, r: Rect2) -> Array:
	var b: Array = cite.taille_boite(cite.quartier(type))
	var large: float = 2.0 * (float(b[1]) + float(b[2])) + 40.0
	var n := maxi(1, roundi(r.size.y / large))
	var res := []
	for i in n:
		var y := r.position.y + r.size.y * (i + 0.5) / n
		var brut := PackedVector2Array()
		var x := 0.0
		while x <= r.size.x:
			brut.append(Vector2(r.position.x + x, y + 12.0 * sin(x / 70.0 + i)))
			x += 12.0
		res.append(cite.adoucir(brut))
	return res


static func tracer(cite: Node, type: String, r: Rect2) -> int:
	var n := 0
	for rue in rues_dans(cite, type, r):
		n += cite.tracer(type, rue)
	return n


## Combien de bâtiments y tiendraient.
static func places(cite: Node, type: String, r: Rect2, gene: Array) -> int:
	var n := 0
	for rue in rues_dans(cite, type, r):
		n += cite.decouper(type, rue, gene)["parcelles"].filter(func(c): return c["ok"]).size()
	return n


## Le terrain de cette taille, entre ces distances du feu, où tient le plus de bâtiments ; vide s'il n'y en a pas.
static func site(cite: Node, type: String, taille: Vector2, d: Array) -> Rect2:
	var c: Vector2 = cite.centre()
	var gene: Array = cite.obstacles(Rect2(c, Vector2.ZERO).grow(float(d[1]) + taille.length()))
	var mieux := Rect2()
	var note := 0.0
	var r := float(d[0])
	while r <= float(d[1]):
		for i in 16:
			var z := Rect2((c + Vector2.from_angle(TAU * i / 16.0) * r * Vector2(1.0, 0.85) - taille / 2.0).round(), taille)
			var n := float(places(cite, type, z, gene)) - r * 0.004
			if n > note:
				note = n
				mieux = z
		r += 60.0
	return mieux
