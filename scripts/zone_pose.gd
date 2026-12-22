class_name ZonePose
extends Node2D
## Pendant qu'on place un bâtiment (demande d'Axel du 22/12) : le cercle en pointillé où il peut se
## poser autour du feu de la tribu et, si le plan est dehors, des points qui mènent jusqu'à ce cercle.
## Couleurs et pas des points : data/camp.json, « placement ».

var _zone: Array = []             # [centre, distance min, distance max] (camp.zone_de_pose)
var _plan := Vector2.ZERO


func montrer(zone: Array, plan: Vector2) -> void:
	if zone == _zone and plan == _plan:
		return
	_zone = zone
	_plan = plan
	queue_redraw()


func _draw() -> void:
	if _zone.is_empty():
		return
	var pl: Dictionary = Donnees.camp.get("placement", {})
	var pas := maxf(2.0, float(pl.get("pointille_px", 7)))
	var teinte := Donnees.couleur(str(pl.get("cercle_couleur", "ciel_4")))
	teinte.a = float(pl.get("cercle_opacite", 0.55))
	var centre: Vector2 = _zone[0]
	var rayon: float = _zone[2]
	var n := maxi(12, int(TAU * rayon / pas))
	for k in n:
		_point(centre + Vector2.from_angle(TAU * k / n) * rayon, 1.0, teinte)
	var ecart := centre - _plan
	if ecart.length() <= rayon:
		return
	teinte.a = 0.95
	var d := pas
	while d < ecart.length() - rayon:
		_point(_plan + ecart.normalized() * d, 2.0, teinte)
		d += pas


func _point(p: Vector2, cote: float, c: Color) -> void:
	draw_rect(Rect2(p.round(), Vector2(cote, cote)), c)
