extends SceneTree
## Photographie chaque modèle 3D qui montre un objet : assets/lisse/objets/<modèle>.lisse (WebP transparent, sans marge), que
## l'interface prend à la place du dessin au pixel (Donnees.rendu) ; data/vue3d_photos.json dit quel modèle montre quel objet.
## godot --path . --rendering-driver opengl3 -s outils/lisse/rendus.gd -- <part> <parts> [modèle,modèle… | nouveaux]
## Puis outils/lisse/lisser.py objets : ceux qui n'ont pas encore de modèle gardent leur dessin, lissé.

var COTE := 176               # pixels du plus grand côté : quatre par unité, jusqu'à 44 unités
const DOSSIER := "res://assets/lisse/objets/"
var _vue: Node3D
var _sv: SubViewport
var _cam: Camera3D
var _pied: Node3D
var _soleil: DirectionalLight3D


func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var part := int(a[0]) if a.size() > 0 else 0
	var parts := int(a[1]) if a.size() > 1 else 1
	var seuls: Array = Array(a[2].split(",")) if a.size() > 2 else []
	COTE = int(a[3]) if a.size() > 3 else COTE
	var d := root.get_node("Donnees")
	_vue = load("res://scripts/vue3d/vue_3d.gd").new()
	_vue.conf = d.vue3d
	_studio()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DOSSIER))
	var index := {}
	var vivants := {}
	for id in d.objets:
		var def: Dictionary = d.objets[id]
		if _vue.modele_de(def, Vector2.ZERO) != "":
			index[id] = str(_vue._choix[str(def["id"])][0])
			if _vue.a_part(def) and not def.has("camp"):
				vivants[index[id]] = true
	if seuls == ["nouveaux"]:                     # ceux dont aucune fenêtre n'a encore la photo
		var deja: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/vue3d_photos.json"))
		seuls = []
		for id in index:
			if not deja.has(id) and not index[id] in seuls:
				seuls.append(index[id])
		print("nouveaux : ", seuls)
		for id in index:
			deja[id] = index[id]
		var fn := FileAccess.open("res://data/vue3d_photos.json", FileAccess.WRITE)
		fn.store_string(JSON.stringify(deja, "\t", true) + "\n")
		if seuls.is_empty():
			quit()
			return
	if part == 0 and seuls.is_empty():
		var fi := FileAccess.open("res://data/vue3d_photos.json", FileAccess.WRITE)
		fi.store_string(JSON.stringify(index, "\t", true) + "\n")
	var noms := {}
	for id in index:
		noms[index[id]] = true
	var liste: Array = noms.keys() if seuls.is_empty() else seuls
	liste.sort()
	var n := 0
	for k in liste.size():
		if k % parts == part:
			await _photo(liste[k], liste[k], vivants.has(liste[k]))
			n += 1
	print(n, " modèles photographiés")
	_vue.free()
	quit()


func _studio() -> void:
	_sv = SubViewport.new()
	_sv.size = Vector2i(COTE, COTE) * 2
	_sv.own_world_3d = true
	_sv.transparent_bg = true
	_sv.msaa_3d = Viewport.MSAA_4X
	_sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(_sv)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b9c8e6")
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.12
	we.environment = e
	_sv.add_child(we)
	_soleil = DirectionalLight3D.new()
	_soleil.light_color = Color("fff0d6")
	_soleil.light_energy = 0.95
	_soleil.shadow_enabled = true
	_soleil.shadow_blur = 1.4
	_soleil.rotation_degrees = Vector3(-46, -38, 0)
	_sv.add_child(_soleil)
	_cam = Camera3D.new()
	_cam.fov = 24
	_sv.add_child(_cam)
	_cam.make_current()
	_pied = Node3D.new()
	_sv.add_child(_pied)


func _photo(id: String, nom: String, vivant: bool) -> void:
	for c in _pied.get_children():
		c.free()
	var bb := AABB()
	var pieces := [[nom, Vector3.ZERO, 0.0], [nom + "_f", Vector3.ZERO, 0.0]]
	for m in _vue.conf["mobiles"].get(nom, []) if nom != "note" else []:      # la roue d'un moulin, le volant d'une machine
		if m.has("modele"):
			pieces.append([m["modele"], Vector3(m["en"][0], m["en"][1], m["en"][2]), 0.0])
	if nom.begins_with("navire_"):                       # un navire, toutes voiles dehors (outils/lisse/icones_navires.py)
		vivant = true
		pieces.append_array([[nom + "_mats", Vector3.ZERO, 0.0], [nom + "_voiles", Vector3.ZERO, 0.0]])
		if nom == "navire_barque":
			pieces.append([nom + "_rames", Vector3(0, 0.42, 0), 0.0])
		for s in [1.0, -1.0]:
			if nom == "navire_triere":
				pieces.append([nom + "_rames", Vector3(1.25 * s, 0.62, 0), 0.0 if s > 0.0 else PI])
			elif nom == "navire_vapeur":
				pieces.append([nom + "_roue", Vector3(1.94 * s, 0.92, -0.42), 0.0])
	for piece in pieces:
		var f: String = piece[0]
		if not _vue.existe(f):
			continue
		var s: Node3D = _vue.scene(f, vivant)
		_pied.add_child(s)
		s.transform = Transform3D(Basis(Vector3.UP, piece[2]), piece[1]) * s.transform
		for mi in s.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = s.transform * mi.transform * mi.mesh.get_aabb()
			bb = b if bb.size == Vector3.ZERO else bb.merge(b)
		var ap: Array = s.find_children("*", "AnimationPlayer", true, false)
		if not ap.is_empty():
			var l: PackedStringArray = ap[0].get_animation_list()
			for q in ["repos", "idle", "debout"]:
				if q in l:
					ap[0].play(q)
					ap[0].seek(0.1, true)
					ap[0].speed_scale = 0.0
					break
	# une bête se montre de trois quarts profil, un bâti de face, un peu tourné
	_pied.rotation.y = 0.0 if not vivant else deg_to_rad(62)
	var c := _pied.basis * bb.get_center()
	var t := bb.size.length()
	_soleil.directional_shadow_max_distance = t * 5.0
	_cam.near = maxf(0.005, t * 0.05)
	_cam.far = t * 12.0
	_cam.look_at_from_position(c + Vector3(0.42, 0.40, 1.0).normalized() * (t * 0.53 / tan(deg_to_rad(12.0))), c)
	await process_frame
	_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var im := _sv.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	var r := im.get_used_rect()
	if r.size.x < 4 or r.size.y < 4:
		print("vide : ", id)
		return
	im = im.get_region(r)
	var k := float(COTE) / maxi(r.size.x, r.size.y)
	im.resize(maxi(8, roundi(r.size.x * k)), maxi(8, roundi(r.size.y * k)), Image.INTERPOLATE_LANCZOS)
	var fi := FileAccess.open(DOSSIER + id + ".lisse", FileAccess.WRITE)
	fi.store_buffer(im.save_webp_to_buffer(true, 0.9))
	fi.close()
