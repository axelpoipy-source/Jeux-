extends Control
## Manette virtuelle pour les écrans tactiles (carte vue de dessus) : un socle en bas à gauche et
## un bouton qu'on pousse du pouce. Plus on pousse loin, plus le personnage va vite ; au bord, il
## court. Un autre doigt reste libre pour toucher un objet ou le bouton d'action.
## Réglages : data/controles.json, « joystick » (tailles en part de la hauteur de l'écran).

var direction := Vector2.ZERO      # lue par le personnage, longueur 0 à 1
var partie: Node = null
var _doigt := -1                   # index du doigt qui tient la manette (-2 : souris)
var _doigt_souris := -1            # doigt que Godot traduit en souris : le premier posé, jusqu'à son lever
var _souris_manette := false       # ce premier doigt s'est posé sur la manette
var _relaye := -1                  # autre doigt, traduit en souris par la manette (voir _relayer)
var _en_relais := false
var _centre := Vector2.ZERO
var _rayon := 60.0
var _conf: Dictionary = {}
var _montre := false


func _ready() -> void:
	_conf = Donnees.joystick
	# une fenêtre ouverte arrête le temps, mais les doigts continuent de se poser et de se lever
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# toujours sur un appareil tactile ; sur PC elle apparaît dès qu'un doigt touche l'écran
	_montre = Donnees.appareil_tactile() or bool(_conf.get("toujours", false))
	get_viewport().size_changed.connect(_placer)
	_placer()


func _placer() -> void:
	var h := get_viewport_rect().size.y
	_rayon = h * float(_conf.get("rayon", 0.11))
	var c: Array = _conf.get("centre", [0.2, 0.66])
	_centre = Vector2(h * float(c[0]), h * float(c[1]))
	queue_redraw()


func _actif() -> bool:
	return _montre and visible and not get_tree().paused and partie != null and partie.hud != null and partie.hud._panneau == null


func _dans_la_zone(p: Vector2) -> bool:
	return p.distance_to(_centre) <= _rayon * float(_conf.get("zone", 1.6))


## Le doigt posé en p prend-il la manette ? Pas s'il touche « valider » ou « annuler » d'un plan de
## bâtiment posé tout près : la manette avalait le toucher et le bâtiment ne se posait jamais.
func _prend(p: Vector2) -> bool:
	return _dans_la_zone(p) and not partie.hud.sur_bouton_du_plan(p)


func _input(event: InputEvent) -> void:
	if _en_relais:
		return
	if event is InputEventScreenTouch and not _montre:
		_montre = true
		queue_redraw()
	if _actif():
		_manier(event)
	elif _doigt != -1:
		_relacher()
	_suivre_doigts(event)


## Godot envoie d'abord la souris émulée du premier doigt, puis le toucher lui-même.
func _manier(event: InputEvent) -> void:
	# la souris est celle du doigt qui tient la manette (et non d'un doigt posé sur un bouton)
	var a_moi := _doigt == -2 or (_doigt >= 0 and _doigt == _doigt_souris)
	if event is InputEventScreenTouch:
		if event.pressed and _prend(event.position) \
				and (_doigt == -1 or (_doigt == -2 and _doigt_souris == -1)):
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
		if event.pressed and _doigt == -1 and _prend(event.position):
			_doigt = -2
			_viser(event.position)
			get_viewport().set_input_as_handled()
		elif a_moi:
			if not event.pressed and _doigt == -2:
				_relacher()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and a_moi:
		if _doigt == -2:
			_viser(event.position)
		get_viewport().set_input_as_handled()


## Godot ne traduit en souris que le premier doigt posé : tant qu'un pouce tient la manette, aucun
## bouton ne répondait à l'autre main. La manette traduit alors elle-même le doigt suivant.
func _suivre_doigts(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _doigt_souris in [-1, event.index]:
				_doigt_souris = event.index
				_souris_manette = event.index == _doigt
			elif _souris_manette and _relaye == -1 and event.index != _doigt_souris and event.index != _doigt:
				_relaye = event.index
				_relayer.call_deferred(_bouton_souris(event.position, true))
		else:
			if event.index == _doigt_souris:
				_doigt_souris = -1
			if event.index == _relaye:
				_relaye = -1
				_relayer.call_deferred(_bouton_souris(event.position, false))
	elif event is InputEventScreenDrag and event.index == _relaye:
		var m := InputEventMouseMotion.new()
		m.relative = event.relative
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		_relayer.call_deferred(_situer(m, event.position))


func _bouton_souris(p: Vector2, appuye: bool) -> InputEventMouseButton:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = appuye
	b.button_mask = MOUSE_BUTTON_MASK_LEFT if appuye else 0
	return _situer(b, p)


func _situer(e: InputEventMouse, p: Vector2) -> InputEventMouse:
	e.device = InputEvent.DEVICE_ID_EMULATION
	e.position = p
	e.global_position = p
	return e


func _relayer(e: InputEventMouse) -> void:
	_en_relais = true
	if e is InputEventMouseButton and e.pressed:
		# un bouton ne répond que si le pointeur est déjà sur lui
		get_viewport().push_input(_situer(InputEventMouseMotion.new(), e.position), true)
	get_viewport().push_input(e, true)
	_en_relais = false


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
	# cachée quand une fenêtre est ouverte (sac, atelier, savoirs…) et quand on regarde la cité d'en haut
	var v: bool = _montre and partie != null and partie.hud != null and partie.hud._panneau == null and partie.get("vue_haute") != true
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
