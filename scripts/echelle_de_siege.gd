extends Node2D
## Une échelle d'assaut sur la carte (scripts/combat.gd, « echelles ») : portée à deux, redressée contre le rempart, puis
## renversée s'ils la repoussent. Dessins : outils/assets_siege.py ; réglages : data/combat.json « echelles ».

const PAS := 4                                # ses images, de couchée à dressée

var _s := Sprite2D.new()
var _dehors := Vector2.DOWN
var _dressee := false


func _init() -> void:
	var c: Dictionary = Donnees.combat["echelles"]
	var a := AtlasTexture.new()
	a.atlas = Donnees.texture(str(c["feuille"]))
	_s.texture = a
	_s.centered = false
	_s.offset = -Vector2(float(c["pied"][0]), float(c["pied"][1])) / Donnees.ECHELLE_ART
	add_child(_s)


func suivre(e: Dictionary, pied: Vector2, porteurs: Array) -> void:
	_dehors = Vector2(float(e["n"][0]), float(e["n"][1]))
	var u := float(e["u"])
	_dressee = u >= 1.0
	if u <= 0.0 and not porteurs.is_empty():      # sur leurs épaules, dans le sens de la marche
		var vers: Vector2 = porteurs[0]._voulu.get("vers", -_dehors)
		position = porteurs[0].position + Vector2(0, 0.5) - vers * 26.0
		_s.position.y = -15.0
		_image(0, vers)
		return
	position = pied
	_s.position.y = 0.0
	_image(clampi(floori(u * PAS), 0, PAS - 1), -_dehors)
	_s.rotation = sin(Time.get_ticks_msec() * 0.03) * 0.03 * float(e["pousse"]) if _dressee else 0.0      # on la secoue d'en haut


func _image(k: int, vers: Vector2) -> void:
	var t: Array = Donnees.combat["echelles"]["cadre"]
	var cadre := Vector2(float(t[0]), float(t[1])) / Donnees.ECHELLE_ART
	var vue := 0 if absf(vers.x) > absf(vers.y) else 1 if vers.y > 0.0 else 2
	_s.scale.x = -1.0 if vue == 0 and vers.x < 0.0 else 1.0
	(_s.texture as AtlasTexture).region = Rect2(Vector2(k, vue) * cadre, cadre)


## Elle bascule vers le dehors et s'efface.
func tomber() -> void:
	var t := create_tween()
	if _dressee:
		if absf(_dehors.x) > 0.5:
			t.tween_property(_s, "rotation", _dehors.x * 1.2, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		else:
			t.tween_property(_s, "scale:y", -0.35 if _dehors.y > 0.0 else 0.2, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_interval(0.8)
	t.tween_property(self, "modulate:a", 0.0, 0.8)
	t.tween_callback(queue_free)


## La pierre d'une catapulte.
class Pierre extends Node2D:
	var de := Vector2.ZERO
	var vers := Vector2.ZERO
	var vol_s := 1.0
	var _t := 0.0

	func _ready() -> void:
		z_index = 3
		position = de

	func _process(delta: float) -> void:
		_t += delta
		var u := _t / vol_s
		if u >= 1.0:
			queue_free()
			return
		position = de.lerp(vers, u) - Vector2(0, de.distance_to(vers) * 0.28 * 4.0 * u * (1.0 - u))
		queue_redraw()

	func _draw() -> void:
		var im := Donnees.texture("sprites/guerre/pierre.png")
		var c := im.get_size().y
		draw_texture_rect_region(im, Rect2(-Vector2(c, c) / 2.0, Vector2(c, c)), Rect2(c * (int(_t * 9.0) % 4), 0, c, c))
