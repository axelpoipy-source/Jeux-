class_name Portrait3D
extends TextureRect
## Quelqu'un de la tribu en 3D dans une fenêtre : en pied et vivant (sac, règne, création), ou son visage dans un
## médaillon (carte du monde). Même corps, même garde-robe que dans le monde (scripts/vue3d/garde_robe_3d.gd).

static var vue: Node3D = null            # la vue 3D de la partie, ou null quand le jeu se montre à plat
static var _medaillons := {}
const FIN := 4                           # pixels par unité d'interface
var _sv: SubViewport
var _pied: Node3D
var _modele := ""


static func possible() -> bool:
	return vue != null and is_instance_valid(vue) and vue.robes != null


static func modele(m: Dictionary) -> String:
	return "enfant" if not Etat.est_adulte(m) else ("femme" if Apparence.est_femme(m) else "homme")


## En pied, qui respire ; taille en unités d'interface. angle : tourné de tant de degrés.
static func corps(m: Dictionary, taille: Vector2, angle := -14.0) -> Portrait3D:
	var p := Portrait3D.new()
	p.name = "Portrait"
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.size = taille
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p._monter(Vector2i(taille * FIN))
	p.montrer(m, angle)
	var h := 1.95 if p._modele != "enfant" else 1.45
	var cam := p._cam()
	var large := h * taille.x / taille.y
	var recul := h * 0.5 / tan(deg_to_rad(cam.fov / 2.0)) * maxf(1.0, 1.0 / maxf(large, 0.01))
	cam.look_at_from_position(Vector3(0, h * 0.62, recul), Vector3(0, h * 0.475, 0))
	p.texture = p._sv.get_texture()
	return p


## N'importe qui du monde (passant, voisin, marchand, gens de la tribu), habillé comme il l'est, et qui fait des gestes.
static func de(n: Node2D, ame: Ame, taille: Vector2) -> Portrait3D:
	if ame.genre == "membre":
		return corps(Etat.membre(int(ame.cle.substr(1))), taille)._vivant()
	var p := corps({"variante": 0, "naissance": -1000000.0}, taille)
	var qui := "enfant" if ame.enfant else ("femme" if ame.femme else "homme")
	p._vetir(vue.robes.quelconque("homme", hash(n.cle if n.cle != "" else str(n.position))) if "def" in n and not n.def.has("comportement") else vue.robes.lire(n, qui), -14.0)
	return p._vivant()


var _expression: SkeletonModifier3D = null
var _geste := ""


func _vivant() -> Portrait3D:
	_expression = preload("res://scripts/vue3d/expression_3d.gd").new()
	_expression.configurer(_pied.get_child(-1).find_children("*", "Skeleton3D", true, false)[0], 0.0)
	mimer("salue")
	return self


func mimer(geste: String) -> void:
	_geste = geste
	var ap: AnimationPlayer = _pied.get_child(-1).find_children("*", "AnimationPlayer", true, false)[0]
	ap.play("joie" if geste == "joie" else "repos", 0.25)
	_expression.jouer("", 0.0)
	get_tree().create_timer(2.6).timeout.connect(func():
		if is_instance_valid(self) and _geste == geste:
			_geste = ""
			ap.play("repos", 0.3)) if is_inside_tree() else null


func _process(delta: float) -> void:
	if _expression != null:
		_expression.jouer(_geste, delta)


## Celui qu'on compose au début d'une partie (data/apparence.json : silhouette, peau, cheveux, vêtement), qui n'est
## encore personne dans la tribu : en pied sur « taille », ou son visage seul. soleil : d'où vient la lumière du décor.
static func compose(perso: Dictionary, taille: Vector2, angle: float, visage := false, soleil := Vector3.ZERO) -> Portrait3D:
	var p := Portrait3D.new()
	p.name = "Compose"
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.size = taille
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p._monter(Vector2i(taille * FIN))
	p.recomposer(perso, angle)
	if soleil != Vector3.ZERO:
		p._sv.get_node("Soleil").rotation_degrees = soleil
	var cam := p._cam()
	if visage:
		var haut := 1.50 if p._modele == "femme" else 1.58
		cam.look_at_from_position(Vector3(0, haut + 0.04, 1.75), Vector3(0, haut - 0.02, 0))
	else:                                    # les pieds au bas de l'image, 1 m = 50 unités (taille.y = 2 m)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = taille.y / 50.0
		var y := cam.size * 0.5 - 0.10
		cam.look_at_from_position(Vector3(0, y + 1.2, 12), Vector3(0, y, 0))
		p._sv.get_node("Ombre").visible = false
	p.texture = p._sv.get_texture()
	return p


func recomposer(perso: Dictionary, angle: float) -> void:
	var qui := "femme" if str(Apparence.silhouette(str(perso["silhouette"])).get("genre", "")) == "femme" else "homme"
	_vetir({"qui": qui, "corps": "", "dessus": "", "tete": "", "cou": "", "peau": str(perso["peau"]),
		"cheveux": str(perso["cheveux"]), "vetement": str(perso["vetement"])}, angle)


## Il pivote sur ses pieds, par le plus court.
func tourner(angle: float) -> void:
	var tw := create_tween()
	var va := _pied.rotation.y + wrapf(deg_to_rad(angle) - _pied.rotation.y, -PI, PI)
	tw.tween_property(_pied, "rotation:y", va, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func montrer(m: Dictionary, angle: float) -> void:
	_vetir(vue.robes.lire({"m": m}, modele(m)), angle)


func _vetir(tenue: Dictionary, angle: float) -> void:
	var qui: String = tenue["qui"]
	if qui != _modele:
		for c in _pied.get_children():
			c.queue_free()
		_modele = qui
		_pied.add_child(vue.scene(qui, true))
	var s: Node3D = _pied.get_child(-1)
	vue.robes.vetir(s, tenue)
	_pied.rotation.y = deg_to_rad(angle)
	var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
	ap.get_animation("repos").loop_mode = Animation.LOOP_LINEAR
	ap.play("repos")


func _cam() -> Camera3D:
	return _sv.get_node("Oeil")


func _monter(px: Vector2i) -> void:
	_sv = SubViewport.new()
	_sv.size = px
	_sv.own_world_3d = true
	_sv.transparent_bg = true
	_sv.msaa_3d = Viewport.MSAA_4X
	_sv.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_sv)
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
	var soleil := DirectionalLight3D.new()
	soleil.name = "Soleil"
	soleil.light_color = Color("fff0d6")
	soleil.light_energy = 0.95
	soleil.shadow_enabled = true
	soleil.directional_shadow_max_distance = 12.0
	soleil.rotation_degrees = Vector3(-38, -34, 0)
	_sv.add_child(soleil)
	var cam := Camera3D.new()
	cam.name = "Oeil"
	cam.fov = 20
	cam.near = 0.1
	cam.far = 40.0
	_sv.add_child(cam)
	cam.current = true
	_pied = Node3D.new()
	_sv.add_child(_pied)
	# l'ombre au sol, douce, sous les pieds
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.55), Color(0, 0, 0, 0)])
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var ombre := Sprite3D.new()
	ombre.name = "Ombre"
	ombre.texture = g
	ombre.axis = Vector3.AXIS_Y
	ombre.pixel_size = 1.0 / g.width
	ombre.scale = Vector3(1.0, 1.0, 0.75)
	_sv.add_child(ombre)


## Le visage de m dans un médaillon cerclé ; la photo se prend dans les images qui suivent, le médaillon l'attend.
static func medaillon(m: Dictionary, cercle: String, pointe: bool, grand: bool) -> ImageTexture:
	var qui := modele(m)
	var cle := str([vue.robes.lire({"m": m}, qui), cercle, pointe, grand])
	if not _medaillons.has(cle):
		if _medaillons.size() > 200:
			_medaillons.clear()
		var img := _cercler(null, cercle, pointe)
		var t := ImageTexture.create_from_image(img)
		t.set_size_override(Vector2i(13, 16 if pointe else 13) * (2 if grand else 1))
		_medaillons[cle] = t
		_photographier(m, t, cercle, pointe)
	return _medaillons[cle]


const PX := 104                          # le médaillon : 13 unités, huit pixels chacune
static var _attente: Array = []


static func _photographier(m: Dictionary, t: ImageTexture, cercle: String, pointe: bool) -> void:
	_attente.append([m, t, cercle, pointe])
	if _attente.size() > 1:
		return
	var p := Portrait3D.new()
	p.visible = false
	vue.add_child(p)
	p._monter(Vector2i(PX, PX) * 2)
	p._sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	while not _attente.is_empty():
		var a: Array = _attente[0]
		p.montrer(a[0], -12.0)
		var haut := {"enfant": 1.07, "femme": 1.50}.get(p._modele, 1.58) as float
		p._cam().look_at_from_position(Vector3(0, haut + 0.05, 1.42), Vector3(0, haut, 0))
		await vue.get_tree().process_frame
		p._sv.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var img := p._sv.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(PX, PX, Image.INTERPOLATE_LANCZOS)
		var rond: ImageTexture = a[1]
		var place := Vector2i(rond.get_size())      # une image neuve reprend sa propre taille : on lui rend la sienne
		rond.set_image(_cercler(img, a[2], a[3]))
		rond.set_size_override(place)
		_attente.pop_front()
	p.queue_free()


## Un disque de peau claire cerclé de la couleur voulue, sa pointe vers le bas, et le visage par-dessus le fond.
static func _cercler(visage: Image, cercle: String, pointe: bool) -> Image:
	var r := Portrait.reglages()
	var encre := Donnees.couleur(str(r.get("encre", "terre_1")))
	var anneau := Donnees.couleur(cercle)
	var fond := Donnees.couleur(str(r.get("fond", "sable_3")))
	var img := Image.create_empty(PX, PX + (24 if pointe else 0), false, Image.FORMAT_RGBA8)
	var o := PX / 2.0
	for y in img.get_height():
		for x in PX:
			var q := Vector2(x + 0.5 - o, y + 0.5 - o)
			var l := q.length()
			# la pointe part des flancs du disque et finit en bas
			var au_bord := o - 1.0 - l
			if pointe and q.y > 0.0:
				au_bord = maxf(au_bord, (o + 22.0 - q.y - absf(q.x) * 1.35) * 0.6)
			if au_bord <= -1.0:
				continue
			var c := anneau.lerp(encre, clampf(4.0 - au_bord, 0.0, 1.0))
			if l < o - 11.0:
				var d := fond.darkened(clampf((l / o - 0.45) * 0.45, 0.0, 0.3))
				if visage:
					var v := visage.get_pixel(x, mini(y, PX - 1))
					d = d.lerp(Color(v, 1.0), v.a)
				c = encre.lerp(d, clampf(o - 11.0 - l - 1.5, 0.0, 1.0))
			c.a = clampf(au_bord + 1.0, 0.0, 1.0)
			img.set_pixel(x, y, c)
	return img
