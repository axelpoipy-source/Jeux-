extends SceneTree
## Captures des dessins refaits le 24/12 (critique esthétique, remarques 8, 9, 10, 12 et 13) : silex du
## départ, bêtes, carcasses, moulins, embarcations avec et sans voile (coque, sillage).
## Usage (avec un affichage, ex. xvfb-run) : godot --path . -s tests/capture_dessins.gd -- dossier [graine]

var _p: Node
var _n := 0
var _dos := "user://captures_dessins"
var _graine := 7
var _pre := Vector2.ZERO
var _poses: Array = []
var _cap := Vector2.ZERO


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dos = a[0]
	if a.size() > 1:
		_graine = int(a[1])
	DirAccess.make_dir_recursive_absolute(_dos)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var E: Node = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_capture_dessins.json"
	E.effacer_sauvegarde()
	E.regler_option("guide", false)
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _process(d: float) -> bool:
	_n += 1
	var E: Node = root.get_node("Etat")
	var h: Node2D = _p.humain
	if _n == 3:
		_p.nouvelle_partie(_graine)
	elif _n == 10:
		_p.hud.fermer_panneau()
		_p.hud.visible = false
	elif _n == 40:
		_image("depart_silex")
		_pre = _pre_vide(h.position)
		_scene([["aurochs", -90, -10], ["biche", -10, -14], ["lion_cavernes", 70, -8],
			["aurochs", -90, 60, "face"], ["biche", -30, 60, "face"], ["lion_cavernes", 30, 60, "face"], ["aurochs", 90, 64, "dos"]])
	elif _n == 70:
		_image("betes")
		_scene([["carcasse_aurochs", -100, -30], ["carcasse_cerf", -30, -34], ["carcasse_cheval", 40, -30], ["carcasse_aurochs", 105, -26],
			["carcasse_cerf", -95, 45], ["carcasse_cheval", -25, 55], ["carcasse_aurochs", 40, 48], ["carcasse_cerf", 105, 50]])
	elif _n == 100:
		_image("os")
		_scene([["moulin_eau", -85, 20], ["moulin_vent", 75, 24], ["four_potier", 165, 30]])
	elif _n == 130:
		_image("moulins")
		_scene([])
		E.ajouter({"radeau": 1, "pagaie": 1})
		_au_large(1)
	elif _n > 131 and _n < 190 or _n > 191 and _n < 250:
		h._marcher(_cap, 1.0 / 30.0)
		_p._cadrer()
		if _n in [186, 188]:
			_image("radeau_%d" % (_n - 185))
		if _n == 189:
			E.ajouter({"pirogue": 1, "voile": 1})
			E.retirer({"radeau": 1})
			_au_large(1)
		if _n in [240, 246]:
			_image("pirogue_voile_%d" % (_n - 239))
		if _n == 249:
			E.retirer({"voile": 1})
	elif _n > 251 and _n < 300:
		h._marcher(Vector2(-_cap.x, 0.35), 1.0 / 30.0)
		_p._cadrer()
		if _n == 295:
			_image("pirogue_pagaie")
	elif _n > 300:
		quit()
		return true
	return false


## Un coin d'herbe sans eau ni relief où poser les modèles.
func _pre_vide(depart: Vector2) -> Vector2:
	var k: Node = _p.monde
	for i in 4000:
		var q := depart + Vector2.from_angle(i * 2.4) * (200.0 + i * 1.5)
		if range(24).all(func(a): return k.eau_a(q + Vector2.from_angle(a * 0.8) * (a * 6.0)) == 0):
			return q
	return depart


func _scene(liste: Array) -> void:
	var k: Node = _p.monde
	var h: Node2D = _p.humain
	for o in _poses:
		k.retirer_objet(o)
	_poses = []
	h.position = _pre
	k.suivre(_pre, true)
	_p._cadrer()
	for o in k._tous():
		if is_instance_valid(o) and "def" in o and o.position.distance_to(_pre) < 320.0:
			o.visible = false
	for e in liste:
		var o: Node2D = k.placer_objet(e[0], _pre + Vector2(e[1], e[2]))
		o.process_mode = Node.PROCESS_MODE_DISABLED
		if e.size() > 3:
			var s: AnimatedSprite2D = o.sprite
			for nom in ["idle_" + e[3], "repos_" + e[3]]:
				if s.sprite_frames.has_animation(nom):
					s.play(nom)
		_poses.append(o)


## Au milieu d'une eau assez large pour naviguer, le cap vers la droite.
func _au_large(_code: int) -> void:
	var k: Node = _p.monde
	var h: Node2D = _p.humain
	for i in 60000:
		var q := _pre + Vector2.from_angle(i * 2.4) * (i * 1.5)
		if range(-8, 13).all(func(x): return k.eau_a(q + Vector2(x * 16, 0)) == 1 and k.eau_a(q + Vector2(x * 16, -40)) == 1):
			h.position = q - Vector2(60, 0)
			_cap = Vector2.RIGHT
			k.suivre(h.position, true)
			_p._cadrer()
			return
	print("pas de lac assez large")


func _image(nom: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_dos, nom])
	print("capture ", nom)
