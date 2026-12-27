extends RefCounted
## Aide des tests et des captures : un village au bord d'une rivière à gué, et son rempart que l'eau coupe.


const DEMI := Vector2i(9, 7)       # demi-côtés du rempart, en cases


## Le tour d'un village centré en c, case par case.
static func tour(c: Vector2i) -> Array:
	var res := []
	for x in range(-DEMI.x, DEMI.x + 1):
		for y in range(-DEMI.y, DEMI.y + 1):
			if absi(x) == DEMI.x or absi(y) == DEMI.y:
				res.append(c + Vector2i(x, y))
	return res


static func trous(en: Node, c: Vector2i) -> Array:
	return tour(c).filter(func(k): return en.a_gue(k))


## Un centre au sec d'où une rivière à gué coupe le tour en deux passages courts, sans eau profonde ni roche.
static func gue(carte: Node, pres: Vector2) -> Vector2i:
	var en: Node = carte.enceinte
	var c0: Vector2i = en.case_de(pres)
	for r in range(4, 90, 3):
		for i in 24:
			var c := c0 + Vector2i(Vector2.from_angle(i * TAU / 24.0) * r)
			if carte.eau_a(en.centre_de(c)) != 0:
				continue
			var t := tour(c)
			if t.any(func(k): return en.barrage(k) or carte.sur_pont(en.centre_de(k))):
				continue
			var n := t.filter(func(k): return en.a_gue(k)).size()
			var bas := t.filter(func(k): return k.y == c.y + DEMI.y and k.x >= c.x - 2 and k.x <= c.x + 2 and carte.eau_a(en.centre_de(k)) != 0)
			if n >= 4 and n <= 12 and bas.is_empty():
				return c
	return Vector2i.MAX


## Le feu, et le rempart planté partout où la terre le porte, une porte au sud.
static func rempart(partie: Node, c: Vector2i) -> Node:
	var carte: Node = partie.monde
	var en: Node = carte.enceinte
	for o in carte.autour(en.centre_de(c), 260.0):
		if o.rayon_solide > 0.0 or o.def.has("passage") or o.def.get("action", "") in ["abattre", "cueillir"]:
			carte.retirer_objet(o)
	partie.humain.position = en.centre_de(c) + Vector2(10, 24)
	var feu: Node = carte.placer_objet("feu_tribu", en.centre_de(c))
	for k in tour(c):
		if carte.eau_a(en.centre_de(k)) == 0:
			carte.placer_objet("porte_pieux" if k == c + Vector2i(0, DEMI.y) else "pieux", en.centre_de(k))
	en.a_jour()
	return feu
