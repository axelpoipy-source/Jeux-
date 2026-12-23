extends Control
## La carte du monde dans sa fenêtre (hud._remplir_carte) : la peau où la tribu a tracé ce qu'elle a
## vu (scripts/atlas.gd), les lieux remarqués, ce qu'elle a bâti, ses membres et le personnage choisi.
## Glisser (doigt ou souris) la déplace ; molette, boutons ou touches + / - zooment ; les touches de
## direction la font défiler. Toucher la carte y pose un repère, toucher un repère du joueur le change,
## le montre ou le cache à l'écran de jeu, ou le retire. Les repères gardent leur taille quel que soit le zoom.

## Un repère du joueur a changé (l'œil sous la carte s'accorde).
signal epingles_changees

var atlas: Atlas
var hud: Node
var partie: Node
var _tex: ImageTexture = null
var _coin := Vector2i.ZERO          # case du monde au coin haut gauche de l'image
var _centre := Vector2.ZERO         # case (fractionnaire) au centre de la vue
var _region := -1                   # le monde (-1) ou la grotte (son rang) que montre la carte
var _zoom_i := 1
var _glisse := false
var _appui := Vector2.ZERO          # où le doigt s'est posé
var _bouge := false                 # il a glissé depuis : ce n'est plus un toucher
var _bulle: PanelContainer = null   # choix du symbole d'un repère
var _point := Vector2.ZERO          # là où il sera posé (unités du monde)
var _epingle := ""                  # clé du repère que l'on change ("" : un nouveau)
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
		return partie.monde.position_dehors(partie.humain.position)
	return Vector2.ZERO


func recentrer() -> void:
	_fermer_bulle()
	_centre = _ici() / atlas.case_u
	queue_redraw()


func zoomer(sens: int) -> void:
	var z := clampi(_zoom_i + sens, 0, _zooms().size() - 1)
	if z != _zoom_i:
		_zoom_i = z
		_fermer_bulle()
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
	# les repères du joueur, par-dessus tout ; pâles s'ils ne se montrent pas à l'écran de jeu
	for cle in atlas.epingles:
		var ep: Dictionary = atlas.epingles[cle]
		var montre: bool = ep["ecran"] and atlas.epingles_a_l_ecran
		_repere(atlas.dessin_epingle(cle, hud._barre_tactile), Vector2(ep["x"], ep["y"]) / cu, false, false, 1.0 if montre else 0.6)
	if _bulle != null and _epingle == "":
		var v := _a_l_ecran(_point / cu)
		for d: Vector2 in [Vector2(3, 3), Vector2(3, -3)]:
			draw_line(v - d, v + d, _encre, 1.5)
	# filet d'encre autour de la peau
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), _encre, false, 1.0)


## Pose un repère : sa base sur le point (centré s'il est rond), s'il est dans la vue.
## au_bord : hors de la vue, il se range contre le bord, du côté où il se trouve.
func _repere(tex: Texture2D, c: Vector2, centre := false, au_bord := false, force := 1.0) -> void:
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
	draw_texture(tex, (pos * e).round() / e, Color(1, 1, 1, force))


## Repère hors de la vue : à côté, le temps qu'il faut pour y aller à pied. Sans lui, collé au bord, il
## paraissait tout proche (critique du 23/12).
func _loin(c: Vector2, milieu: Vector2, t: Vector2) -> void:
	var police := get_theme_default_font()
	if partie == null or partie.humain == null or police == null:
		return
	var mot := atlas.temps_de_marche(_ici(), c * float(atlas.case_u), partie.humain.vitesse)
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
			if event.pressed:
				_appui = event.position
				_bouge = false
			elif not _bouge:
				_toucher(event.position)
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoomer(1)
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoomer(-1)
			accept_event()
	elif event is InputEventMouseMotion and _glisse:
		# un doigt tremble toujours un peu : en deçà de ce seuil, c'est un toucher
		if not _bouge and event.position.distance_to(_appui) > float(_conf_epingles().get("seuil_glisser", 5)):
			_bouge = true
			_fermer_bulle()
			_centre -= (event.position - _appui) / _zoom()
		elif _bouge:
			_centre -= event.relative / _zoom()
		queue_redraw()
		accept_event()
	elif event is InputEventMagnifyGesture:
		zoomer(1 if event.factor > 1.0 else -1)
		accept_event()


# ------------------------------------------------------------------ repères du joueur
func _conf_epingles() -> Dictionary:
	return Donnees.atlas.get("epingles", {})


## La carte est touchée : un choix ouvert se referme ; un repère du joueur s'ouvre ; ailleurs, on
## choisit le symbole d'un nouveau repère.
func _toucher(p: Vector2) -> void:
	if _bulle != null:
		_fermer_bulle()
		return
	var cle := epingle_a(p)
	if cle != "":
		var ep: Dictionary = atlas.epingles[cle]
		_choisir(Vector2(ep["x"], ep["y"]), cle)
	else:
		_choisir(((p - size / 2) / _zoom() + _centre) * atlas.case_u)


## Le repère du joueur sous ce point de la vue (le plus proche si plusieurs se touchent), ou "".
func epingle_a(p: Vector2) -> String:
	var res := ""
	var mieux := INF
	for cle in atlas.epingles:
		var tex := atlas.dessin_epingle(cle, hud._barre_tactile)
		var ep: Dictionary = atlas.epingles[cle]
		var c := Vector2(ep["x"], ep["y"]) / atlas.case_u
		if tex == null or atlas.region(atlas.morceau_de_case(floori(c.x), floori(c.y))) != _region:
			continue
		var t := tex.get_size()
		var r := Rect2(_a_l_ecran(c) - Vector2(t.x / 2, t.y), t)
		var d := r.get_center().distance_to(p)
		if d < mieux and r.grow(float(_conf_epingles().get("marge_toucher", 4))).has_point(p):
			res = cle
			mieux = d
	return res


## Poser un repère là où se trouve le personnage (bouton sous la carte).
func epingler_ici() -> void:
	recentrer()
	_choisir(_ici())


## Montre ou cache d'un coup tous les repères à l'écran de jeu.
func basculer_epingles() -> void:
	atlas.epingles_a_l_ecran = not atlas.epingles_a_l_ecran
	if _epingle != "":
		_choisir(_point, _epingle)
	_epingles_ont_change()


func _epingles_ont_change() -> void:
	epingles_changees.emit()
	queue_redraw()


func _fermer_bulle() -> void:
	if _bulle != null:
		_bulle.queue_free()
	_bulle = null
	_epingle = ""
	queue_redraw()


## Le choix du symbole, à côté du point ; pour un repère déjà posé, l'œil (le montrer à l'écran de
## jeu ou non) et le retirer en plus.
func _choisir(p: Vector2, cle := "") -> void:
	_fermer_bulle()
	_point = p
	_epingle = cle
	_bulle = PanelContainer.new()
	_bulle.name = "ChoixRepere"
	var rang := HBoxContainer.new()
	rang.add_theme_constant_override("separation", 4)
	_bulle.add_child(rang)
	var symboles: Array = _conf_epingles().get("symboles", [])
	var grille := GridContainer.new()
	grille.columns = ceili(symboles.size() / 2.0)
	grille.add_theme_constant_override("h_separation", 1)
	grille.add_theme_constant_override("v_separation", 1)
	rang.add_child(grille)
	for s in symboles:
		var id := str(s["id"])
		var b := _bouton_bulle(grille, id, str(s["icone"]), str(s["nom"]), func(): _prendre(id))
		b.toggle_mode = true
		b.set_pressed_no_signal(cle != "" and atlas.epingles[cle]["symbole"] == id)
	if cle != "":
		var cote := VBoxContainer.new()
		cote.add_theme_constant_override("separation", 1)
		rang.add_child(cote)
		var montre: bool = atlas.epingles[cle]["ecran"] and atlas.epingles_a_l_ecran
		_bouton_bulle(cote, "oeil", icone_oeil(montre), nom_oeil(montre), func():
			atlas.montrer_epingle(cle, not montre)
			_choisir(p, cle)
			_epingles_ont_change())
		_bouton_bulle(cote, "retirer", str(_conf_epingles()["icone_retirer"]), str(_conf_epingles()["nom_retirer"]), func():
			atlas.retirer_epingle(cle)
			_fermer_bulle()
			_epingles_ont_change())
	add_child(_bulle)
	_bulle.reset_size()
	# au-dessus du point (ou dessous, faute de place), sans jamais sortir de la carte
	var v := _a_l_ecran(p / atlas.case_u)
	var t := _bulle.get_combined_minimum_size()
	var haut := 6.0 if cle == "" else atlas.dessin_epingle(cle, hud._barre_tactile).get_height() + 4.0
	var y := v.y - t.y - haut
	if y < 2.0:
		y = v.y + 6.0
	_bulle.position = Vector2(v.x - t.x / 2.0, y).clamp(Vector2(2, 2), (size - t - Vector2(2, 2)).max(Vector2(2, 2))).round()


func icone_oeil(ouvert: bool) -> String:
	return str(_conf_epingles()["icone_montrer" if ouvert else "icone_cacher"])


func nom_oeil(ouvert: bool) -> String:
	return str(_conf_epingles()["nom_montrer" if ouvert else "nom_cacher"])


func _bouton_bulle(parent: Control, nom: String, icone: String, infobulle: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = nom
	b.icon = atlas.image_epingle(icone, hud._barre_tactile)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	var cote := float(_conf_epingles().get("bouton_tactile" if hud._barre_tactile else "bouton_pc", 24))
	b.custom_minimum_size = Vector2(cote, cote)
	b.tooltip_text = infobulle
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## Un symbole est choisi : le repère se pose (et son œil apparaît), ou change de symbole.
func _prendre(symbole: String) -> void:
	var cle := _epingle
	if cle == "":
		cle = atlas.epingler(symbole, _point)
		if cle == "":
			Etat.refuser(str(_conf_epingles().get("trop", "")))
			_fermer_bulle()
			return
		Sons.interface("ouvrir")
	else:
		atlas.epingles[cle]["symbole"] = symbole
	_choisir(_point, cle)
	_epingles_ont_change()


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
		_fermer_bulle()
		_centre += d * pas
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif InputMap.has_action("zoom_plus") and event.is_action("zoom_plus"):
		zoomer(1)
		get_viewport().set_input_as_handled()
	elif InputMap.has_action("zoom_moins") and event.is_action("zoom_moins"):
		zoomer(-1)
		get_viewport().set_input_as_handled()
