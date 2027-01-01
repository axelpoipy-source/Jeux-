class_name Bulles
extends Control
## Ce que les gens se disent, au-dessus de leur tête (scripts/ames.gd) : de loin, un simple signe ; de près, leur phrase.
## Une seule conversation s'écrit à la fois, la plus proche, pour que l'écran reste lisible. Même habillage que l'âge
## (branches.json « fenetre_socle »). À plat comme en 3D : la place vient de carte.vers_ecran.

const LARGE := 118.0                 # largeur d'une phrase avant de passer à la ligne
var hud: CanvasLayer
var _pool: Array = []                # [PanelContainer, TextureRect, Label]
var _places: Array = []              # [Rect2, où pointe la queue, force, pensée]


func _init(h: CanvasLayer) -> void:
	hud = h
	name = "Bulles"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	_places.clear()
	var n := 0
	var p: Node = hud.partie
	if p != null and p.humain != null and p.monde != null and p.monde.get("ames") != null and hud._panneau == null and p.get("_passe") != true and not hud._placement.visible:
		n = _montrer(p.monde.ames, p)
	for k in range(n, _pool.size()):
		_pool[k][0].hide()
	queue_redraw()


func _montrer(ames: Node, p: Node) -> int:
	var vu: Vector2 = ames.point_vu()
	var la: Array = []
	var lue: Object = null             # la scène dont on lit les mots
	var mieux := Ames.reglage("lire_u")
	for f in ames.corps.values():
		if f.bulle.is_empty() or not is_instance_valid(f.n):
			continue
		var d: float = f.n.position.distance_to(vu)
		if d > Ames.reglage("voir_u") or p.monde.lieu(f.n.position) != p.monde.lieu(p.humain.position) and not p.vue_haute:
			continue
		la.append([d, f])
		if f.scene != null and str(f.bulle["texte"]) != "" and f.scene.centre.distance_to(vu) < mieux and not p.vue_haute:
			mieux = f.scene.centre.distance_to(vu)
			lue = f.scene
	# la phrase se place d'abord, les signes autour d'elle
	la.sort_custom(func(a, b): return a[0] - (1000.0 if lue != null and a[1].scene == lue else 0.0) < b[0] - (1000.0 if lue != null and b[1].scene == lue else 0.0))
	var n := 0
	for x in la.slice(0, 9):
		var f = x[1]
		_placer(n, f, f.scene != null and f.scene == lue, p.monde)
		n += 1
	return n


func _placer(k: int, f, ecrit: bool, carte: Node) -> void:
	if k >= _pool.size():
		_pool.append(_neuve())
	var b: PanelContainer = _pool[k][0]
	var im: TextureRect = _pool[k][1]
	var mot: Label = _pool[k][2]
	var texte := str(f.bulle["texte"]) if ecrit else ""
	var clair: bool = hud._barre_tactile
	var police := 9 if clair else 8
	if mot.get_meta("t", "") != texte or mot.get_meta("s", 0) != police or im.get_meta("i", "") != str(f.bulle["icone"]):
		mot.set_meta("t", texte)
		mot.set_meta("s", police)
		im.set_meta("i", str(f.bulle["icone"]))
		im.texture = Donnees.texture(str(f.bulle["icone"]))
		im.visible = texte == ""
		mot.visible = texte != ""
		mot.text = texte
		mot.add_theme_font_size_override("font_size", police)
		var large := LARGE * (1.15 if clair else 1.0)
		var nu: float = mot.get_theme_font("font").get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, police).x + 4.0
		mot.custom_minimum_size.x = minf(nu, large)
		b.add_theme_stylebox_override("panel", plaque(hud))
		b.reset_size()
	var age := minf(Etat.temps_jeu - float(f.bulle["de"]), float(f.bulle["a"]) - Etat.temps_jeu)
	var force := clampf(age / 0.18, 0.0, 1.0)
	var t := b.get_combined_minimum_size()
	b.size = t
	var tete: Vector2 = carte.vers_ecran(f.n.position, 27.0 if f.ame.enfant else 34.0) / hud.scale
	if (f.n.get_meta("vivant", {}) as Dictionary).get("pose", "") in ["assis", "chaise", "table", "couche"]:
		tete = carte.vers_ecran(f.n.position, {"assis": 24.0, "couche": 14.0}.get(f.n.get_meta("vivant")["pose"], 27.0)) / hud.scale
	var pos := tete - Vector2(t.x / 2.0, t.y + 5.0)
	var ecran: Vector2 = hud._taille_ecran()
	# un signe ne se pose jamais sur les boutons du haut : sa tête doit être bien à l'écran
	b.visible = Rect2(Vector2(-4, -10 if ecrit else 46), ecran + Vector2(8, 30)).has_point(tete)
	if not b.visible:
		return
	pos.x = clampf(pos.x, 3.0, ecran.x - t.x - 3.0)
	for essai in 4:                    # jamais l'une sur l'autre : la plus lointaine monte
		for r in _places:
			if Rect2(pos, t).grow(1.0).intersects(r[0]):
				pos.y = r[0].position.y - t.y - 2.0
	pos.y = maxf(pos.y, 24.0)
	if not ecrit and _places.any(func(r): return Rect2(pos, t).intersects(r[0])):
		b.hide()                       # plus de place : la phrase passe avant le signe
		return
	b.position = pos.round()
	b.modulate.a = force
	b.pivot_offset = Vector2(t.x / 2.0, t.y)
	b.scale = Vector2.ONE * lerpf(0.7, 1.0, smoothstep(0.0, 1.0, force))
	_places.append([Rect2(b.position, t), tete, force, bool(f.bulle.get("pense", false))])


static func plaque(h: CanvasLayer) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = Donnees.texture_pavee(str(h._habillage().get("fenetre_socle", "ui/voisins/socle_bronze.png")))
	s.set_texture_margin_all(6)
	s.set_content_margin_all(4)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return s


func _neuve() -> Array:
	var b := PanelContainer.new()
	b.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(b)
	var r := HBoxContainer.new()
	r.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(r)
	var im := TextureRect.new()
	im.custom_minimum_size = Vector2(12, 12)
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.mouse_filter = MOUSE_FILTER_IGNORE
	r.add_child(im)
	var mot := Label.new()
	mot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mot.add_theme_color_override("font_color", Donnees.couleur("brun_1"))
	mot.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	mot.mouse_filter = MOUSE_FILTER_IGNORE
	r.add_child(mot)
	return [b, im, mot]


## La queue de la bulle, vers la tête de qui parle ; trois ronds quand il ne fait qu'y penser.
func _draw() -> void:
	for x in _places:
		var r: Rect2 = x[0]
		var q: Vector2 = x[1]
		var bas := Vector2(clampf(q.x, r.position.x + 8.0, r.end.x - 8.0), r.end.y - 1.0)
		var bord := Donnees.couleur("brun_1")
		var fond := Donnees.couleur("sable_3")
		bord.a = x[2]
		fond.a = x[2]
		if x[3]:
			for k in 2:
				var c := bas.lerp(q, 0.35 + 0.4 * k) + Vector2(0, 1.5)
				draw_circle(c, 2.0 - k * 0.7, bord)
				draw_circle(c, 1.3 - k * 0.6, fond)
			continue
		var bout := Vector2(lerpf(bas.x, q.x, 0.8), minf(q.y, bas.y + 7.0) if q.y > bas.y else bas.y + 5.0)
		draw_colored_polygon(PackedVector2Array([bas + Vector2(-3.6, 0), bas + Vector2(3.6, 0), bout]), bord)
		draw_colored_polygon(PackedVector2Array([bas + Vector2(-2.3, -1), bas + Vector2(2.3, -1), bout - Vector2(0, 1.8)]), fond)
