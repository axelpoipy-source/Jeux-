class_name JaugePoids
extends HBoxContainer
## Jauge de poids du sac ou de la réserve (demande d'Axel du 21/12) : la balance, une gouttière de
## bois qui se remplit (verte, ocre quand c'est presque plein, rouge au-delà) et les deux nombres.


static func creer(icone: String, porte: float, limite: float, infobulle: String, encre: Color, largeur := 70.0) -> JaugePoids:
	var j := JaugePoids.new()
	j.add_theme_constant_override("separation", 4)
	j.alignment = BoxContainer.ALIGNMENT_CENTER
	j.tooltip_text = infobulle
	j.mouse_filter = Control.MOUSE_FILTER_PASS
	var ic := TextureRect.new()
	ic.texture = Donnees.texture(icone)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	j.add_child(ic)
	var g := Gouttiere.new()
	g.part = porte / maxf(1.0, limite)
	g.custom_minimum_size = Vector2(largeur, 9)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	j.add_child(g)
	var l := Label.new()
	l.text = "%s / %d" % [_porte(porte, limite), int(limite)]
	l.add_theme_font_size_override("font_size", 9)
	l.add_theme_color_override("font_color", encre if porte <= limite + 0.01 else Donnees.couleur("fruit_2"))
	j.add_child(l)
	return j


## Le poids porté, sans jamais dire « 30 / 30 » tant qu'il reste de la place.
static func _porte(porte: float, limite: float) -> String:
	if porte < limite - 0.005 and round(porte) >= limite:
		return Langue.virgule("%.1f" % minf(porte, limite - 0.1))
	return nombre(porte)


static func nombre(p: float) -> String:
	return str(int(round(p))) if p >= 10.0 or is_equal_approx(p, round(p)) else Langue.virgule("%.1f" % p)


## Poids d'une chose, à lire : « 300 g », « 1,5 kg ».
static func en_clair(kg: float) -> String:
	if kg < 0.995:
		return "%d g" % int(round(kg * 1000.0))
	return Langue.t("%s kg") % nombre(kg)


static func couleur(part: float) -> String:
	return "fruit_2" if part >= 0.98 else ("sable_2" if part >= 0.75 else "vegetation_4")


class Gouttiere extends Control:
	var part := 0.0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h), Donnees.couleur("nuit_1"))
		draw_rect(Rect2(1, 1, w - 2, h - 2), Donnees.couleur("terre_2"))
		draw_rect(Rect2(2, 2, w - 4, h - 4), Donnees.couleur("terre_1"))
		var p := (w - 4) * clampf(part, 0.0, 1.0)
		var c := Donnees.couleur(JaugePoids.couleur(part))
		draw_rect(Rect2(2, 2, p, h - 4), c)
		draw_rect(Rect2(2, 2, p, 1), c.lightened(0.3))
		# ligatures de cordelette aux deux bouts et au milieu
		for x in [3.0, floorf(w / 2), w - 5.0]:
			draw_rect(Rect2(x, 0, 2, h), Donnees.couleur("sable_2"))
			draw_rect(Rect2(x + 1, 0, 1, h), Donnees.couleur("sable_1"))
