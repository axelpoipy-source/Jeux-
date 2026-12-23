extends Control
## La carte du monde dans sa fenêtre (hud._remplir_carte) : la peau où la tribu a tracé ce qu'elle a
## vu (scripts/atlas.gd), les lieux remarqués, ce qu'elle a bâti, ses membres et le personnage choisi.
## Glisser (doigt ou souris) la déplace ; molette, boutons ou touches + / - zooment ; les touches de
## direction la font défiler. Les repères gardent leur taille quel que soit le zoom.

var atlas: Atlas
var hud: Node
var partie: Node
var _tex: ImageTexture = null
var _coin := Vector2i.ZERO          # case du monde au coin haut gauche de l'image
var _centre := Vector2.ZERO         # case (fractionnaire) au centre de la vue
var _region := -1                   # le monde (-1) ou la grotte (son rang) que montre la carte
var _zoom_i := 1
var _glisse := false
var _textures := {}
var _fond := Color.BLACK
var _encre := Color.BLACK
var _grain: ImageTexture = null     # grain de la peau (fixe, tiré d'un hachage : rien d'aléatoire)


func preparer(a: Atlas, h: Node, p: Node) -> void:
	atlas = a
	hud = h
	partie = p
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	var conf: Dictionary = Donnees.atlas
	_fond = Donnees.couleur(str(conf.get("fond", "peau_5")))
	_encre = Donnees.couleur(str(conf.get("encre", "terre_1")))
	_zoom_i = clampi(int(conf.get("zoom_defaut", 1)), 0, _zooms().size() - 1)
	var ici := _ici()
	var ci := atlas.case_de(ici)
	_region = atlas.region(atlas.morceau_de_case(ci.x, ci.y))
	var r := atlas.assembler(atlas.case_de(ici))
	if r[0] != null:
		_tex = ImageTexture.create_from_image(r[0])
		_coin = r[1]
	recentrer()


func _zooms() -> Array:
	return Donnees.atlas.get("zooms", [0.5, 1, 2, 3])


func _zoom() -> float:
	return float(_zooms()[_zoom_i])


## Position du personnage choisi (unités du monde).
func _ici() -> Vector2:
	if partie and partie.humain and is_instance_valid(partie.humain):
		return partie.humain.position
	return Vector2.ZERO


func recentrer() -> void:
	_centre = _ici() / atlas.case_u
	queue_redraw()


func zoomer(sens: int) -> void:
	var z := clampi(_zoom_i + sens, 0, _zooms().size() - 1)
	if z != _zoom_i:
		_zoom_i = z
		Sons.interface("ouvrir")
		queue_redraw()


## Point de la vue (unités d'interface) où se trouve la case (fractionnaire) c, calé sur les
## pixels d'écran.
func _a_l_ecran(c: Vector2) -> Vector2:
	var e := float(Donnees.ECHELLE_ART)
	return ((size / 2 + (c - _centre) * _zoom()) * e).round() / e


## Le grain de la peau : de petites taches plus sombres ou plus claires, toujours les mêmes.
func _faire_grain() -> void:
	var e := Donnees.ECHELLE_ART
	var w := maxi(1, int(size.x) * e)
	var h := maxi(1, int(size.y) * e)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var sombre := Donnees.couleur(str(Donnees.atlas.get("grain_sombre", "peau_4")))
	var clair := Donnees.couleur(str(Donnees.atlas.get("grain_clair", "sable_3")))
	var part := int(float(Donnees.atlas.get("grain_part", 0.04)) * 1000.0)
	for y in h:
		for x in w:
			var v := posmod(hash([x / 2, y, "peau"]), 1000)
			if v < part:
				img.set_pixel(x, y, sombre)
			elif v > 1000 - part / 3:
				img.set_pixel(x, y, clair)
	_grain = ImageTexture.create_from_image(img)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _fond)
	if _grain == null or Vector2(_grain.get_size()) != size * Donnees.ECHELLE_ART:
		_faire_grain()
	draw_texture_rect(_grain, Rect2(Vector2.ZERO, size), false)
	var z := _zoom()
	if _tex:
		var o := _a_l_ecran(Vector2(_coin))
		draw_texture_rect(_tex, Rect2(o, Vector2(_tex.get_size()) * z), false)
	var cu: float = atlas.case_u
	var t_ic := int(Donnees.atlas.get("taille_icones", 10))
	# lieux remarqués (grotte, filon, campement abandonné…)
	var conf_lieux: Dictionary = Donnees.atlas.get("lieux", {})
	for cle in atlas.lieux:
		var l: Dictionary = atlas.lieux[cle]
		_repere(_texture(str(conf_lieux.get(l["id"], "")), str(l["id"]), t_ic), Vector2(l["x"], l["y"]) / cu)
	# repères des autres systèmes (villages, routes…)
	for cle in atlas.marques:
		var mq: Dictionary = atlas.marques[cle]
		var ic := str(mq["icone"])
		_repere(_texture(ic if ic.ends_with(".png") else "", ic, t_ic), Vector2(mq["x"], mq["y"]) / cu, false, mq.get("au_bord", false))
	# ce que la tribu a bâti, le feu de la tribu en dernier (par-dessus)
	var conf_places: Dictionary = Donnees.atlas.get("places", {})
	var camp_id: String = Donnees.population["tribu"].get("camp_objet", "feu_tribu")
	var feux := []
	for o in atlas.carte.places:
		if not is_instance_valid(o) or not conf_places.has(o.def["id"]):
			continue
		if o.def["id"] == camp_id:
			feux.append(o)
			continue
		_repere(_texture(str(conf_places[o.def["id"]]), o.def["id"], t_ic), o.position / cu)
	for o in feux:
		_repere(_texture(str(conf_places[camp_id]), camp_id, t_ic), o.position / cu)
	# la tribu, puis le personnage choisi
	if partie:
		var tr := Donnees.texture(str(Donnees.atlas.get("repere_tribu", "ui/carte_tribu.png")))
		for id in partie.humains:
			var h = partie.humains[id]
			if is_instance_valid(h) and h != partie.humain:
				_repere(tr, h.position / cu, true)
		_repere(Donnees.texture(str(Donnees.atlas.get("repere_heros", "ui/carte_heros.png"))), _ici() / cu)
	# filet d'encre autour de la peau
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), _encre, false, 1.0)


## Pose un repère : sa base sur le point (centré s'il est rond), s'il est dans la vue.
## au_bord : hors de la vue, il se range contre le bord, du côté où il se trouve.
func _repere(tex: Texture2D, c: Vector2, centre := false, au_bord := false) -> void:
	if tex == null or atlas.region(atlas.morceau_de_case(floori(c.x), floori(c.y))) != _region:
		return
	var p := _a_l_ecran(c)
	var t := tex.get_size()
	var pos := p - Vector2(t.x / 2, t.y / 2 if centre else t.y)
	if au_bord:
		var dedans := pos.clamp(Vector2(2, 2), size - t - Vector2(2, 2))
		if dedans.distance_to(pos) > 1.0:
			_loin(c, dedans + t / 2.0, t)
		pos = dedans
	if pos.x + t.x < 0 or pos.y + t.y < 0 or pos.x > size.x or pos.y > size.y:
		return
	var e := float(Donnees.ECHELLE_ART)
	draw_texture(tex, (pos * e).round() / e)


## Repère hors de la vue : à côté, le temps qu'il faut pour y aller à pied. Sans lui, collé au bord, il
## paraissait tout proche (critique du 23/12).
func _loin(c: Vector2, milieu: Vector2, t: Vector2) -> void:
	var police := get_theme_default_font()
	if partie == null or partie.humain == null or police == null:
		return
	var s: float = (c * float(atlas.case_u)).distance_to(_ici()) / maxf(1.0, partie.humain.vitesse)
	var mot := str(Donnees.atlas.get("marche", "%d min")) % maxi(1, ceili(s / 60.0))
	var corps := int(Donnees.atlas.get("taille_marche", 7))
	var l := police.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	# vers l'intérieur de la carte
	var x := milieu.x + t.x / 2.0 + 2.0 if milieu.x < size.x / 2.0 else milieu.x - t.x / 2.0 - 2.0 - l
	draw_string(police, Vector2(x, clampf(milieu.y + corps * 0.35, corps, size.y - 2.0)).round(), mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, _encre)


## Icône d'un repère : l'image donnée, sinon le dessin de l'objet en petit (hud._icone_objet).
func _texture(chemin: String, id: String, taille: int) -> Texture2D:
	var cle := chemin + "|" + id
	if not _textures.has(cle):
		var t: Texture2D = null
		if chemin != "":
			t = Donnees.texture(chemin)
		elif hud and hud.has_method("_icone_objet"):
			t = hud._icone_objet(id, taille)
		_textures[cle] = t
	return _textures[cle]


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_glisse = event.pressed
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoomer(1)
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoomer(-1)
			accept_event()
	elif event is InputEventMouseMotion and _glisse:
		_centre -= event.relative / _zoom()
		queue_redraw()
		accept_event()
	elif event is InputEventMagnifyGesture:
		zoomer(1 if event.factor > 1.0 else -1)
		accept_event()


## Clavier : les directions font défiler la carte, + / - zooment.
func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey) or not event.pressed:
		return
	var pas := 48.0 / _zoom()
	var d := Vector2.ZERO
	for a in [["gauche", Vector2.LEFT], ["droite", Vector2.RIGHT], ["haut", Vector2.UP], ["bas", Vector2.DOWN]]:
		if InputMap.has_action(a[0]) and event.is_action(a[0]):
			d = a[1]
	if d != Vector2.ZERO:
		_centre += d * pas
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif InputMap.has_action("zoom_plus") and event.is_action("zoom_plus"):
		zoomer(1)
		get_viewport().set_input_as_handled()
	elif InputMap.has_action("zoom_moins") and event.is_action("zoom_moins"):
		zoomer(-1)
		get_viewport().set_input_as_handled()
