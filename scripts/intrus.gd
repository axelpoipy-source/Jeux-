extends "res://scripts/passant.gd"
## L'espion d'un voisin, qui rôde dans nos rues (scripts/espions.gd) : un habitant comme un autre, mais sous un
## capuchon, qui s'arrête devant les portes et regarde partout. Quand on en parle en ville, un « ? » le suit.
## Le toucher, c'est l'arrêter.

var espions: RefCounted = null
var _signe: Sprite2D = null
var _regards := 0.0


func arriver(c: Node2D, e: RefCounted) -> void:
	espions = e
	configurer(c, int(e.intrus()["k"]) * int(c.conf()["passants"]["enfants_un_sur"]))      # jamais un enfant
	var conf: Dictionary = Espions.conf()["chez_nous"]
	_vitesse = float(conf["vitesse_u_s"])
	_signe = Sprite2D.new()
	_signe.texture = Donnees.texture("ui/campagne/contre_espion_petit.png")
	_signe.position = Vector2(0, -40)
	_signe.z_index = 5
	_signe.visible = false
	add_child(_signe)


func _habiller() -> void:
	super()
	var m: Material = Apparence.materiau(-1, {"vetement": str(Espions.conf()["chez_nous"]["habit"])}, _epoque)
	if m != null:
		sprite.material = m
	for x in sprite.get_children():                     # le capuchon cache la coiffe
		x.queue_free()
	Coiffe.poser(sprite, _decl, str(Espions.conf()["chez_nous"]["coiffe"]))


func _process(delta: float) -> void:
	if espions == null:
		return
	var dit: bool = espions.intrus().get("dit", false)
	_signe.visible = dit
	_signe.position.y = -40.0 + 1.5 * sin(Time.get_ticks_msec() / 250.0)
	if _fuir_le_danger(delta):
		return
	if _pause > 0.0:
		_regards -= delta
		if _regards <= 0.0:                               # il regarde à droite, à gauche
			_regards = _rng.randf_range(0.7, 1.5)
			_jouer("idle", [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN][_rng.randi_range(0, 2)])
		_pause -= delta
		if _pause <= 0.0:
			_repartir()
			_geste = ""
		return
	if _chemin.is_empty():
		_arriver()
		var a: Array = Espions.conf()["chez_nous"]["attente_s"]
		_pause = _rng.randf_range(float(a[0]), float(a[1]))
		return
	var d := _chemin[0] - position
	var pas: float = _vitesse * cite.routes.vitesse(position) * delta
	if d.length() <= pas:
		position = _chemin[0]
		_chemin.remove_at(0)
		return
	position += d.normalized() * pas
	_jouer("marche", d)
	sprite.speed_scale = _vitesse / _cadence


func partir() -> void:
	set_process(false)
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.6)
	t.tween_callback(queue_free)
