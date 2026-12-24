class_name Melee
extends RefCounted
## La mêlée devant la cité (Axel, 24/12 : une bataille « trop figée ») : des duels qui tournent, se jettent l'un
## sur l'autre, parent, reculent ou esquivent. Tout se déduit d'un instant et d'une graine : les deux
## combattants d'un duel, chacun de son côté, jouent donc la même passe d'armes. Réglages :
## data/diplomatie.json « melee » ; ceux qui se battent : scripts/troupe.gd.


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


## Où se tient le combattant de ce côté (0 ou 1), autour du milieu de son duel. axe : du côté 0 vers le côté 1.
static func place(graine: int, cote: int, axe: Vector2, temps: float) -> Vector2:
	var c := conf()
	var p := passe(graine, temps)
	var s: float = p["s"]
	var coup := float(c["coup_s"])
	var a := axe.rotated(float(c["tourne"]) * sin(temps * 1.1 + float(graine % 17)))
	var sens := a if cote == 1 else -a
	var loin := float(c["garde_u"])
	var ecart := 0.0
	if p["attaque"] == cote:
		# il se jette, frappe, puis se dégage
		loin = lerpf(loin, float(c["fente_u"]), _bosse(s, coup - 0.42, coup - 0.06, coup + 0.3, coup + 0.9))
	else:
		var b := _bosse(s, coup, coup + 0.12, coup + 0.3, coup + 1.0)
		if p["issue"] == "esquive":
			ecart = float(c["esquive_u"]) * _bosse(s, coup - 0.18, coup + 0.02, coup + 0.3, coup + 0.9) * (1.0 if p["n"] % 2 == 0 else -1.0)
		else:
			loin += float(c["recul_u"][str(p["issue"])]) * b
	return sens * loin + sens.orthogonal() * ecart * Vector2(1.0, 0.7)


## 0, monte de a à b, tient jusqu'à c, redescend jusqu'à d.
static func _bosse(s: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, s) * (1.0 - smoothstep(c, d, s))


## Des places libres pour les duels, les plus proches d'abord : ni dans l'eau, ni contre un mur ou un arbre.
static func terrain(cite: Node2D, ici: Vector2, combien: int) -> Array:
	var pas := Vector2(conf()["ecart_duels_u"][0], conf()["ecart_duels_u"][1])
	var essais := []
	for j in range(-6, 7):
		for i in range(-6, 7):
			var h := absi(hash([ici, i, j]))
			essais.append(ici + Vector2(i + (0.5 if j % 2 else 0.0), j) * pas + Vector2(h % 7 - 3, (h / 7) % 5 - 2))
	essais.sort_custom(func(a, b): return a.distance_squared_to(ici) < b.distance_squared_to(ici))
	var res := []
	for q in essais:
		if res.size() >= combien:
			break
		if _libre(cite, q):
			res.append(q)
	return res if not res.is_empty() else [ici]


static func _libre(cite: Node2D, q: Vector2) -> bool:
	for x in [-20.0, 0.0, 20.0]:
		if cite.carte.eau_a(q + Vector2(x, 0)) != 0 or cite.bloque(q + Vector2(x, 0), 4.0):
			return false
	if not cite.carte.autour(q, 16.0).all(func(o): return o.rayon_solide <= 0.0):
		return false
	# ni derrière un feuillage : on ne verrait que des cimes
	for o in cite.carte.autour(q, 90.0):
		var e: Array = Donnees.emprises.get(str(o.def["id"]), [])
		if o.position.y > q.y and e.size() >= 4 and Rect2(o.position.x + float(e[0]) - 16.0, o.position.y + float(e[1]), float(e[2]) - float(e[0]) + 32.0, -float(e[1])).has_point(q - Vector2(0, 10)):
			return false
	return true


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
