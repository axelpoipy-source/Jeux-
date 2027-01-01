extends "res://outils/lisse/rendus.gd"
## Photographie trains, wagons, camions et bus : les icônes et la rame de la fenêtre des gares, dans la version 3D
## (assets/lisse/ui/transports/), à la taille exacte du dessin à plat qu'elles remplacent.
## xvfb-run -a godot --path . --rendering-driver opengl3 -s outils/lisse/vehicules.gd -- [véhicule,véhicule…]

const KT := 1.4 / 16.0
const AUTRES := {"vapeur": "locomotive", "train": "locomotive", "tombereau": "houille", "camion": "camion_bache"}


func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var seuls: Array = Array(a[0].split(",")) if a.size() > 0 else []
	_vue = load("res://scripts/vue3d/vue_3d.gd").new()
	_vue.conf = root.get_node("Donnees").vue3d
	COTE = 360
	_studio()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.near = 0.1
	_cam.far = 60.0
	_soleil.directional_shadow_max_distance = 50.0
	for d in ["", "rame/"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/lisse/ui/transports/" + d))
		for f in DirAccess.get_files_at("res://assets/ui/transports/" + d):
			var nom := f.get_basename()
			if f.get_extension() != "png" or nom.begins_with("tableau") or nom.begins_with("fond_"):
				continue
			var qui: String = AUTRES.get(nom, nom)
			if seuls.is_empty() or qui in seuls:
				await _vehicule("ui/transports/" + d + nom, qui, d != "")
	_vue.free()
	quit()


func _vehicule(chemin: String, qui: String, profil: bool) -> void:
	for x in _pied.get_children():
		x.free()
	var t: Dictionary = _vue.conf["vehicules"]["trains"][qui]
	var sol := 0.0 if t.has("route") else 0.10
	var pieces := [["train_" + str(t.get("modele", qui)), Vector3.ZERO]]
	for q in t.get("roues", []):
		pieces.append([str(q[0]), Vector3(0, float(q[2]) * KT + sol, float(q[1]) * KT)])
	for z in t.get("petites", []):
		pieces.append(["train_roue", Vector3(0, 4.2 * KT + sol, float(z) * KT)])
	for z in t.get("grandes", []):
		pieces.append(["train_grande_roue", Vector3(0, 6.4 * KT + sol, float(z) * KT)])
	if t.has("bielle"):
		pieces.append(["train_bielle", Vector3(0, 6.4 * KT + sol - 3.2 * KT, 0)])
	var bb := AABB()
	for p in pieces:
		var s: Node3D = _vue.scene(p[0], true)
		_pied.add_child(s)
		s.position = p[1]
		for mi in s.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = s.transform * mi.transform * mi.mesh.get_aabb()
			bb = b if bb.size == Vector3.ZERO else bb.merge(b)
	_pied.rotation.y = PI / 2.0 if profil else deg_to_rad(58)
	var c := _pied.basis * bb.get_center()
	_cam.size = bb.size.length() * 1.05
	_cam.look_at_from_position(c + (Vector3(0, 0.10, 1.0) if profil else Vector3(0.0, 0.42, 1.0)).normalized() * 20.0, c)
	await process_frame
	_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var im := _sv.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	im = im.get_region(im.get_used_rect())
	var plat := Image.load_from_file("res://assets/" + chemin + ".png")
	var r := plat.get_used_rect()
	if not profil:
		r = Rect2i(0, 0, plat.get_width(), plat.get_height() - 1)
	var k := minf(r.size.x * 2.0 / im.get_width(), (r.end.y * 2.0) / im.get_height())
	im.resize(roundi(im.get_width() * k), roundi(im.get_height() * k), Image.INTERPOLATE_LANCZOS)
	var res := Image.create_empty(plat.get_width() * 2, plat.get_height() * 2, false, Image.FORMAT_RGBA8)
	res.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(r.position.x * 2 + (r.size.x * 2 - im.get_width()) / 2, r.end.y * 2 - im.get_height()))
	var fi := FileAccess.open("res://assets/lisse/" + chemin + ".lisse", FileAccess.WRITE)
	fi.store_buffer(res.save_webp_to_buffer(true, 0.9))
	fi.close()
	print(chemin)
