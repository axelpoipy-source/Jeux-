extends Node2D
## Le bélier, la catapulte et la bombarde sur la carte : leurs roues tournent quand ils avancent ; le tronc recule puis frappe,
## la corde se tend puis lâche sa pierre, la mèche brûle puis le coup part. Un engin se conduit comme un homme de la bataille (scripts/champ_de_bataille.gd lui parle comme
## à un soldat). Réglages : data/combat.json « belier », « catapulte », « bombarde ».

const Troupe := preload("res://scripts/troupe.gd")

var choisi := false:
	set(x):
		choisi = x
		queue_redraw()
var _voulu: Dictionary = {}
var _quoi := "belier"
var _s := Sprite2D.new()
var _roule := 0.0
var _vue := 0                    # 0 : de profil, 1 : de face, 2 : de dos


func configurer(_graine: int, v: Dictionary, _vitesse: float) -> void:
	_quoi = str(v.get("engin", "belier"))
	var c: Dictionary = Donnees.combat[_quoi]
	position = v["p"]
	var a := AtlasTexture.new()
	a.atlas = Donnees.texture(str(c["feuille"]))
	_s.texture = a
	_s.centered = false
	_s.offset = -Vector2(float(c["pied"][0]), float(c["pied"][1])) / Donnees.ECHELLE_ART
	add_child(_s)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.8)
	vouloir(v)


func vouloir(v: Dictionary) -> void:
	_voulu = v


func encaisser(_issue: String, _arme: String) -> void:
	_s.self_modulate = Color(1.4, 1.3, 1.2)
	create_tween().tween_property(_s, "self_modulate", Color.WHITE, 0.25)


func partir() -> void:
	set_process(false)
	var t := create_tween()
	t.tween_property(_s, "rotation", 0.12, 0.3)
	t.tween_property(self, "modulate:a", 0.0, 1.5)
	t.tween_callback(queue_free)


func _process(delta: float) -> void:
	var d: Vector2 = _voulu["vers"]
	var elan := 0.0
	if absf(d.x) > absf(d.y) * (0.8 if _vue == 0 else 1.3):
		_vue = 0
		_s.scale.x = -1.0 if d.x < 0.0 else 1.0
	else:
		_vue = 1 if d.y > 0.0 else 2
		_s.scale.x = 1.0
	var image := 0
	var part := float(_voulu.get("part", -1.0))
	if part >= 0.0 and Donnees.combat["types"][_quoi].get("tire", false):
		image = 1 if part < float(Donnees.combat["coup"]["impact"]) else 2
		elan = 0.0 if image == 1 else lerpf(-9.0 if _quoi == "bombarde" else -4.0, 0.0, part)            # le coup la fait reculer
	elif part >= 0.0:
		image = 1 if part < 0.42 else 2 if part < 0.7 else 0
		elan = lerpf(0.0, -5.0, part / 0.42) if part < 0.42 else lerpf(5.0, 0.0, (part - 0.42) / 0.58)      # tout le chariot suit le tronc
	elif float(_voulu["allure"]) > 1.0:
		_roule += float(_voulu["allure"]) * delta
		image = 0 if int(_roule / 5.0) % 2 == 0 else 3
	elif _voulu.get("tendue", false):
		image = 1
	position = _voulu["p"] + d * elan
	var t: Array = Donnees.combat[_quoi]["cadre"]
	var cadre := Vector2(float(t[0]), float(t[1])) / Donnees.ECHELLE_ART
	(_s.texture as AtlasTexture).region = Rect2(Vector2(image, _vue) * cadre, cadre)


func _draw() -> void:
	if choisi:
		draw_set_transform(Vector2(0, -4), 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 40, Donnees.couleur("nuit_1"), 2.8)
		draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 40, Donnees.couleur("ciel_4"), 1.6)
