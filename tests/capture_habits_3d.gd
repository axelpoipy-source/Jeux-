extends SceneTree
## Les habits de chaque époque sur les corps 3D, pour la validation visuelle.
## Usage : godot --path . --rendering-driver opengl3 -s tests/capture_habits_3d.gd -- image.png qui geste angle corps[+tete[+coiffure[+plastron]]][:teinture] …
##   qui : homme, femme, enfant ; geste : repos, va_125… ; teinture : un choix de data/tenues_epoque.json « teintures ».


func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var d := root.get_node("Donnees")
	var vue: Node3D = load("res://scripts/vue3d/vue_3d.gd").new()
	vue.conf = d.vue3d
	var monde := Node3D.new()
	root.add_child(monde)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("6c7a64")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c4cde2")
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.12
	we.environment = e
	monde.add_child(we)
	var soleil := DirectionalLight3D.new()
	soleil.light_color = Color("fff3e0")
	soleil.shadow_enabled = true
	soleil.rotation_degrees = Vector3(-42, -32, 0)
	monde.add_child(soleil)
	var l := a.slice(4)
	var par := ceili(l.size() / 2.0) if l.size() > 7 else l.size()
	var rangs := ceili(float(l.size()) / par)
	var haut := 1.4 if a[1] == "enfant" else 2.05
	for i in l.size():
		var s: Node3D = vue.scene(a[1], true)
		var t: PackedStringArray = l[i].split(":")
		var c: PackedStringArray = t[0].split("+")
		var p := {"qui": a[1], "corps": c[0], "dessus": "", "tete": c[1] if c.size() > 1 else "", "coiffure": c[2] if c.size() > 2 else "", "plastron": c[3] if c.size() > 3 else "", "cou": "", "peau": "halee", "cheveux": "", "vetement": "cuir"}
		var teintes: Dictionary = d.tenues_epoque["teintures"]
		var te: Dictionary = teintes[t[1]] if t.size() > 1 else teintes.values()[i % teintes.size()]
		p["etoffe"] = te["etoffe"][3]
		p["seconde"] = te["seconde"][2]
		vue.robes.vetir(s, p)
		monde.add_child(s)
		s.position = Vector3((i % par - (par - 1) / 2.0) * haut * 0.52, -(i / par) * haut, 0)
		s.rotation.y = deg_to_rad(float(a[3]))
		var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
		ap.play(a[2])
		ap.seek(ap.current_animation_length * (0.12 + 0.13 * i), true)
		ap.pause()
	var cam := Camera3D.new()
	monde.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = haut * rangs
	var y := haut * 0.48 - haut * (rangs - 1) / 2.0
	cam.look_at_from_position(Vector3(0, y + 1.6, 9), Vector3(0, y, 0))
	cam.make_current()
	for i in 4:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0])
	vue.free()
	quit()
