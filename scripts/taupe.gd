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
	var y: float = round(p.y * 2.0) / 2.0
	var c: Color = couleurs["taupe"]
	var cl: Color = couleurs["taupe_clair"]
	var m: Color = couleurs["museau"]
	# sens du regard : le long du chemin (x croissant ou décroissant)
	var dir := 1.0
	if chemin.size() > 1:
		var q := _point(_pos + _sens * 0.5)
		dir = 1.0 if (q.x - p.x) * 1.0 >= 0.0 else -1.0
	if _etat == "dormir" and _pos <= 0.5:
		# roulée en boule, respiration lente
		var souffle := 0.5 if fmod(_t, 2.4) < 1.2 else 0.0
		draw_rect(Rect2(x - 1.5, y - 0.5 - souffle, 3.0, 2.0 + souffle), c)
		draw_rect(Rect2(x - 1.0, y - 1.0 - souffle, 2.0, 0.5), c)
		draw_rect(Rect2(x - 1.0, y - 0.5 - souffle, 1.0, 0.5), cl)
		draw_rect(Rect2(x + 1.0, y + 1.0, 0.5, 0.5), m)
		return
	var marche := _etat == "deplacer" and fmod(_t, 0.3) < 0.15
	draw_rect(Rect2(x - 1.5, y, 3.0, 1.5), c)                         # corps
	draw_rect(Rect2(x - 1.0, y - 0.5, 2.0, 0.5), c)
	draw_rect(Rect2(x - 1.0, y, 1.5, 0.5), cl)                         # reflet du pelage
	var museau := 0.5 if (_etat == "immobile" and fmod(_t, 0.5) < 0.25) else 0.0
	draw_rect(Rect2(x + (1.5 + museau if dir > 0 else -2.0 - museau), y + 0.5, 0.5, 0.5), m)
	# pattes fouisseuses qui battent en marchant
	var py := y + (1.0 if marche else 1.5)
	draw_rect(Rect2(x + (0.5 if dir > 0 else -1.0), py, 0.5, 0.5), m)
	draw_rect(Rect2(x + (-1.0 if dir > 0 else 0.5), y + 1.5, 0.5, 0.5), m)
