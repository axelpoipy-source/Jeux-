extends Control
## Manette virtuelle pour les écrans tactiles (carte vue de dessus) : un socle en bas à gauche et
## un bouton qu'on pousse du pouce. Plus on pousse loin, plus le personnage va vite ; au bord, il
## court. Un autre doigt reste libre pour toucher un objet ou le bouton d'action.
## Réglages : data/controles.json, « joystick » (tailles en part de la hauteur de l'écran).

var direction := Vector2.ZERO      # lue par le personnage, longueur 0 à 1
var partie: Node = null
var _doigt := -1                   # index du doigt qui tient la manette (-2 : souris)
var _centre := Vector2.ZERO
var _rayon := 60.0
var _conf: Dictionary = {}
var _montre := false


func _ready() -> void:
	_conf = Donnees.joystick
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# toujours sur un appareil tactile ; sur PC elle apparaît dès qu'un doigt touche l'écran
	_montre = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
		or OS.has_feature("web_android") or OS.has_feature("web_ios") or bool(_conf.get("toujours", false))
	get_viewport().size_changed.connect(_placer)
	_placer()


func _placer() -> void:
	var h := get_viewport_rect().size.y
	_rayon = h * float(_conf.get("rayon", 0.11))
	var c: Array = _conf.get("centre", [0.2, 0.66])
	_centre = Vector2(h * float(c[0]), h * float(c[1]))
	queue_redraw()


func _actif() -> bool:
	return _montre and visible and partie != null and partie.hud != null and partie.hud._panneau == null


func _dans_la_zone(p: Vector2) -> bool:
	return p.distance_to(_centre) <= _rayon * float(_conf.get("zone", 1.6))


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not _montre:
		_montre = true
		queue_redraw()
	if not _actif():
		if _doigt != -1:
			_relacher()
		return
	if event is InputEventScreenTouch:
		if event.pressed and _doigt == -1 and _dans_la_zone(event.position):
			_doigt = event.index
			_viser(event.position)
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _doigt:
			_relacher()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _doigt:
		_viser(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# la souris (ou le doigt émulé en souris) sur la manette ne fait pas marcher le
		# personnage vers ce point
		if event.pressed and (_dans_la_zone(event.position) or _doigt >= 0):
			if _doigt == -1:
				_doigt = -2
				_viser(event.position)
			get_viewport().set_input_as_handled()
		elif not event.pressed and _doigt != -1:
			if _doigt == -2:
				_relacher()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _doigt != -1:
		if _doigt == -2:
			_viser(event.position)
		get_viewport().set_input_as_handled()


func _viser(p: Vector2) -> void:
	var v := (p - _centre) / _rayon
	if v.length() > 1.0:
		v = v.normalized()
	direction = v if v.length() >= float(_conf.get("zone_morte", 0.18)) else Vector2.ZERO
	queue_redraw()


func _relacher() -> void:
	_doigt = -1
	direction = Vector2.ZERO
	queue_redraw()


func _process(_delta: float) -> void:
	# cachée quand une fenêtre est ouverte (sac, atelier, savoirs…)
	var v := _montre and partie != null and partie.hud != null and partie.hud._panneau == null
	if v != visible:
		visible = v
		if not v:
			_relacher()


## Socle en cuir sombre cerclé, bouton plus clair (couleurs de la palette, sans texte).
func _draw() -> void:
	if not _montre:
		return
	var socle := Donnees.couleur("terre_1")
	socle.a = 0.45
	var bord := Donnees.couleur("terre_3")
	bord.a = 0.8
	draw_circle(_centre, _rayon, socle)
	draw_arc(_centre, _rayon, 0, TAU, 48, bord, maxf(2.0, _rayon * 0.05))
	var pouce := _centre + direction * _rayon * 0.62
	var b := Donnees.couleur("terre_4")
	b.a = 0.9 if _doigt != -1 else 0.7
	draw_circle(pouce, _rayon * 0.42, b)
	draw_arc(pouce, _rayon * 0.42, 0, TAU, 32, Donnees.couleur("terre_2"), maxf(2.0, _rayon * 0.04))
