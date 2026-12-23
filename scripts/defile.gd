class_name Defile
extends ScrollContainer
## Liste qui défile au doigt, d'où que le doigt parte (Axel joue surtout au téléphone) : une case ou un
## bouton gardait le geste pour lui, et la liste ne bougeait qu'en partant du vide. Ici, ce qui est posé
## dans la liste lui transmet le geste. Un doigt qui glisse fait défiler et ne touche rien ; un doigt qui
## tremble à peine (SEUIL) touche encore la case.
## Toute liste d'une fenêtre passe par ce script, jamais par un ScrollContainer nu.

const SEUIL := 6      # en unités d'interface
const JEU := 1        # la liste peut bouger d'un point en se remettant en place : ce n'est pas un geste

var _depart := Vector2.ZERO
var _ici := Vector2.ZERO  # où en est le doigt
var _defilement := 0      # où en était la liste quand le doigt s'est posé


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_deadzone = SEUIL


## Prend la taille d'une grille de cases carrées, sans en montrer plus de « rangs » à la fois.
func montrer_grille(grille: GridContainer, cote: float, rangs: int) -> void:
	var total := ceili(grille.get_child_count() / float(grille.columns))
	var barre := 10.0 if total > rangs else 0.0
	custom_minimum_size = Vector2(grille.columns * (cote + 2) - 2 + barre, mini(total, rangs) * (cote + 2) - 2)


## Une fenêtre qui se refait à chaque geste rend à sa liste la place qu'elle avait ; retenir(y) la garde.
func suivre(y: int, retenir: Callable) -> void:
	get_v_scroll_bar().value_changed.connect(func(v): retenir.call(int(v)))
	_reprendre.call_deferred(y)


func _reprendre(y: int) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_inside_tree():
		scroll_vertical = y


## Au moment de l'appui, avant que les cases le reçoivent : ce que la fenêtre a refait entre-temps
## est ainsi toujours pris en compte.
func _input(event: InputEvent) -> void:
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		_ici = make_input_local(event).position
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed and is_visible_in_tree():
		_depart = _ici
		_defilement = scroll_vertical
		_laisser_passer(self)


## Vrai si le geste en cours fait défiler la liste qui contient c : une chose qu'on peut emporter en
## glissant (du sac à la barre) ne part alors pas avec le doigt.
static func en_cours(c: Control) -> bool:
	if not DisplayServer.is_touchscreen_available():
		return false                  # à la souris, glisser emporte toujours
	var n: Node = c
	while n != null and not n is Defile:
		n = n.get_parent()
	return n != null and n._defile_vers(n._ici - n._depart)


func _defile_vers(geste: Vector2) -> bool:
	if absi(scroll_vertical - _defilement) > JEU:
		return true
	if absf(geste.x) > absf(geste.y):
		return false
	var barre := get_v_scroll_bar()
	return scroll_vertical < barre.max_value - barre.page - JEU if geste.y < 0 else scroll_vertical > JEU


func _laisser_passer(n: Node) -> void:
	for e in n.get_children():
		# un curseur ou un texte à écrire gardent leur geste
		if e is Range or e is LineEdit or e is TextEdit:
			continue
		if e is Control and e.mouse_filter == Control.MOUSE_FILTER_STOP:
			e.mouse_filter = Control.MOUSE_FILTER_PASS
		_laisser_passer(e)
