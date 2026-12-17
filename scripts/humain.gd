extends Node2D
## Le personnage : marche sur la bande de sol, joue ses animations à états (idle, marche, action)
## et exécute les gestes demandés (agir sur un objet, fabriquer une recette).

signal geste_termine

var monde: Node = null
var sprite: AnimatedSprite2D = null
var vitesse := 56.0
var portee := 22.0

var cible_x := NAN
var cible_objet: Node = null
var _geste_restant := 0.0
var _geste_fin: Callable
var _ombre: Color


func configurer(m: Node, x: float) -> void:
	monde = m
	var p: Dictionary = Donnees.personnage
	vitesse = float(p.get("vitesse_px_s", 56))
	portee = float(p.get("portee_action_px", 22))
	if sprite == null:
		sprite = FabriqueSprites.creer(p["sprite"])
		add_child(sprite)
	_ombre = Donnees.couleur("nuit_1")
	z_index = 4
	position = Vector2(round(x), round(monde.hauteur_sol(x)))
	annuler()


func occupe() -> bool:
	return _geste_restant > 0.0


func annuler() -> void:
	cible_x = NAN
	cible_objet = null


func aller_vers(x: float) -> void:
	if occupe():
		return
	cible_objet = null
	cible_x = clamp(x, 8.0, float(monde.largeur) - 8.0)


func aller_agir(o: Node) -> void:
	if occupe():
		return
	cible_objet = o
	cible_x = o.position.x


## Lance un geste de durée donnée ; fin est appelée à la fin du geste.
func geste(duree: float, fin: Callable, vers_x: float = NAN) -> void:
	annuler()
	if not is_nan(vers_x):
		sprite.flip_h = vers_x < position.x
	_geste_restant = max(0.05, duree)
	_geste_fin = fin
	sprite.play("action")


func _process(delta: float) -> void:
	if monde == null:
		return
	if occupe():
		_geste_restant -= delta
		if _geste_restant <= 0.0:
			_geste_restant = 0.0
			sprite.play("idle")
			var f := _geste_fin
			_geste_fin = Callable()
			if f.is_valid():
				f.call()
			geste_termine.emit()
		return

	var dir := Input.get_axis("gauche", "droite") if InputMap.has_action("gauche") else 0.0
	if dir != 0.0:
		annuler()
		_deplacer(dir * vitesse * delta)
		return

	if cible_objet != null and (not is_instance_valid(cible_objet) or not cible_objet.est_interactif()):
		annuler()
	if not is_nan(cible_x):
		var arret := portee * 0.6 if cible_objet != null else 1.0
		var dx := cible_x - position.x
		if abs(dx) <= arret:
			var o := cible_objet
			annuler()
			sprite.play("idle")
			if o != null:
				get_parent().agir_sur(o)
		else:
			_deplacer(sign(dx) * min(abs(dx), vitesse * delta))
		return
	if sprite.animation != "idle":
		sprite.play("idle")


func _deplacer(dx: float) -> void:
	var x: float = clamp(position.x + dx, 8.0, float(monde.largeur) - 8.0)
	sprite.flip_h = dx < 0
	if sprite.animation != "marche":
		sprite.play("marche")
	position = Vector2(x, round(monde.hauteur_sol(x)))
	queue_redraw()


func _draw() -> void:
	# ombre portée au sol, aux pieds
	draw_rect(Rect2(-5, 0, 10, 1), _ombre)
