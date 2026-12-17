extends Node2D
## Taupe qui vit dans sa galerie (sous-sol, data/biomes « sous_sol.taupe ») : elle parcourt le
## tunnel en s'arrêtant pour fouiller, dort roulée en boule dans son nid, ou reste immobile, le
## museau qui frémit. Tout est tiré d'un RNG dérivé de la graine du monde et de la galerie.
## Dessinée au pixel d'écran (demi-unité).

var chemin := PackedVector2Array()   # points du tunnel principal, du nid vers l'autre bout
var couleurs := {}                    # taupe, taupe_clair, museau
var conf := {}                        # sous_sol.taupe

var _rng := RandomNumberGenerator.new()
var _etat := "dormir"
var _reste := 0.0
var _pos := 0.0          # abscisse curviligne le long du chemin
var _but := 0.0
var _sens := 1.0
var _t := 0.0
var _longueurs := PackedFloat32Array()


func preparer(graine: int) -> void:
	_rng.seed = graine
	_longueurs.clear()
	var total := 0.0
	_longueurs.append(0.0)
	for i in range(1, chemin.size()):
		total += chemin[i].distance_to(chemin[i - 1])
		_longueurs.append(total)
	_pos = _rng.randf() * total
	_choisir_etat()


func _longueur() -> float:
	return _longueurs[-1] if _longueurs.size() > 0 else 0.0


func _choisir_etat() -> void:
	var etats: Dictionary = conf.get("etats", {})
	var total := 0.0
	for e in etats:
		total += float(etats[e]["poids"])
	var r := _rng.randf() * total
	_etat = "immobile"
	for e in etats:
		r -= float(etats[e]["poids"])
		if r <= 0.0:
			_etat = e
			break
	var d: Array = etats.get(_etat, {}).get("duree", [3.0, 6.0])
	_reste = _rng.randf_range(float(d[0]), float(d[1]))
	if _etat == "deplacer":
		_but = _rng.randf() * _longueur()
	elif _etat == "dormir":
		_but = 0.0          # le nid est au début du chemin


func _point(s: float) -> Vector2:
	if chemin.size() < 2:
		return chemin[0] if chemin.size() > 0 else Vector2.ZERO
	s = clampf(s, 0.0, _longueur())
	var i := _longueurs.bsearch(s)
	i = clampi(i, 1, chemin.size() - 1)
	var a := _longueurs[i - 1]
	var b := _longueurs[i]
	var t := 0.0 if b <= a else (s - a) / (b - a)
	return chemin[i - 1].lerp(chemin[i], t)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_reste -= delta
	var vitesse := float(conf.get("vitesse", 4.0))
	if _etat == "deplacer" or (_etat == "dormir" and _pos > 0.5):
		var ecart := _but - _pos
		if absf(ecart) > 0.1:
			_sens = signf(ecart)
			_pos += _sens * minf(absf(ecart), vitesse * delta)
		elif _etat == "deplacer":
			# arrivée : elle fouille un instant puis repart ailleurs
			_but = _rng.randf() * _longueur()
	if _reste <= 0.0:
		_choisir_etat()
	queue_redraw()


func _draw() -> void:
	var p := _point(_pos)
	var x: float = round(p.x * 2.0) / 2.0
	var y: float = round(p.y * 2.0) / 2.0 + 0.5
	var c: Color = couleurs["taupe"]
	var cl: Color = couleurs["taupe_clair"]
	var m: Color = couleurs["museau"]
	var dir := 1.0
	if chemin.size() > 1:
		var q := _point(_pos + _sens * 0.5)
		dir = 1.0 if q.x >= p.x else -1.0
	if _etat == "dormir" and _pos <= 0.5:
		# roulée en boule, le museau rentré, respiration lente
		var souffle := 0.5 if fmod(_t, 2.4) < 1.2 else 0.0
		_rangees(x, y, [[-1.5, 1.5], [-2.5, 2.5], [-3.0, 3.0], [-3.0, 3.0], [-2.5, 2.5]], c, souffle)
		draw_rect(Rect2(x - 2.0, y - 2.5 - souffle, 2.5, 0.5), cl)
		draw_rect(Rect2(x - 1.0, y - 0.5, 1.0, 1.0), m)       # main repliée
		return
	# de profil : corps en fuseau, velours sombre, reflet sur le dos
	var marche := _etat == "deplacer" and fmod(_t, 0.3) < 0.15
	var d := dir
	_rangees(x, y, [[-2.5, 2.0], [-3.0, 2.5], [-3.0, 2.5], [-2.5, 2.0]], c, 0.0, d)
	draw_rect(Rect2(x + (-2.0 if d > 0 else 0.0), y - 2.0, 2.5, 0.5), cl)
	# museau rose pointu (frémit à l'arrêt) et queue courte
	var fr := 0.5 if (_etat == "immobile" and fmod(_t, 0.5) < 0.25) else 0.0
	draw_rect(Rect2(x + (2.5 + fr if d > 0 else -3.5 - fr), y - 1.0, 1.0, 0.5), m)
	draw_rect(Rect2(x + (-3.5 if d > 0 else 3.0), y - 1.5, 0.5, 0.5), m)
	# grosses mains fouisseuses roses (battent en marchant), pattes arrière
	var my := y - (0.5 if marche else 0.0)
	draw_rect(Rect2(x + (1.5 if d > 0 else -2.5), my, 1.0, 1.0), m)
	draw_rect(Rect2(x + (-2.0 if d > 0 else 1.5), y, 0.5, 0.5), m)
	draw_rect(Rect2(x + (2.0 if d > 0 else -2.5), y - 1.5, 0.5, 0.5), couleurs.get("oeil", c))   # œil minuscule


## Rangées horizontales de demi-unités (du haut vers le bas, finissant à y), retournées si d < 0.
func _rangees(x: float, y: float, rangees: Array, c: Color, souffle := 0.0, d := 1.0) -> void:
	var n := rangees.size()
	for i in n:
		var a: float = rangees[i][0]
		var b: float = rangees[i][1]
		if d < 0.0:
			var t := -b
			b = -a
			a = t
		var yy := y - 0.5 * float(n - i) - (souffle if i == 0 else 0.0)
		draw_rect(Rect2(x + a, yy, b - a, 0.5 + (souffle if i == 0 else 0.0)), c)
