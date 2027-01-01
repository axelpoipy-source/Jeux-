extends SkeletonModifier3D
## Ce qu'une personne tient : l'outil dans son poing (modèles « tenu_… », outils/modeles3d/outils_tenus.py), les doigts
## serrés dessus, ce qui pend par une anse, la corde de l'arc et la flèche prête à partir, la flamme de la torche.
## Où chaque main tient : data/vue3d_allures.json « prises ». Réglages : data/vue3d.json « mains ».

var vue: Node3D
var os: Skeleton3D
var _id := ""
var _objet: Node3D = null
var _cote := "d"
var _os_main := -1
var _doigts := [-1, -1]
var _serre := 0.0
var _pend := false
var _balance := Vector3.DOWN
var _corde: Array = []                 # les deux brins de la corde
var _trait: Node3D = null
var _nom_trait := ""
var _feu: OmniLight3D = null
var _flamme: MeshInstance3D = null
var geste := ""
var instant := 0.0                     # où en est le geste (0 à 1)


func configurer(v: Node3D, s: Skeleton3D) -> void:
	vue = v
	os = s
	s.add_child(self)


## Prend en main la chose id (« » : rien). Une chose sans modèle à elle se tient au creux de la main, en petit.
func tenir(id: String) -> void:
	if id == _id:
		return
	_id = id
	if _objet != null:
		_objet.queue_free()
	_objet = null
	_corde = []
	_feu = null
	_lacher_trait()
	if id == "":
		return
	var c: Dictionary = vue.conf["mains"]
	var nom := "tenu_" + id
	if not vue.existe(nom):
		nom = str(c["choses"].get(id, id))
		if not vue.existe(nom):
			return
	_cote = str(Donnees.vue3d_allures["prises"]["mains"].get(id, "d"))
	_os_main = os.find_bone(_nom("main"))
	_doigts = [os.find_bone(_nom("doigts")), os.find_bone(_nom("bouts"))]
	_objet = Node3D.new()
	os.add_child(_objet)
	var m: Node3D = vue.scene(nom, true)
	_objet.add_child(m)
	if not nom.begins_with("tenu_"):
		var b := AABB()
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			b = mi.mesh.get_aabb() if b.size == Vector3.ZERO else b.merge(mi.mesh.get_aabb())
		var e := minf(1.0, float(c["petit_m"]) / maxf(0.01, b.get_longest_axis_size()))
		m.scale = Vector3.ONE * e
		m.position = -b.get_center() * e + Vector3(0, 0, b.size.y * e * 0.3)
	_pend = id in c["pendent"]
	if id == "arc":
		for k in 2:
			var f := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.0028
			cy.bottom_radius = 0.0028
			cy.height = 1.0
			cy.radial_segments = 4
			cy.rings = 0
			var mt := StandardMaterial3D.new()
			mt.albedo_color = Color("e6dcc2")
			cy.material = mt
			f.mesh = cy
			_objet.add_child(f)
			_corde.append(f)
	if id == "torche":
		_allumer()


## La main droite tient-elle quelque chose ?
func occupee() -> bool:
	return _objet != null and _cote == "d"


var _pavois: Node3D = null             # le bouclier, au bras gauche
var _nom_pavois := ""
var _os_bras := [-1, -1]


func bouclier(nom: String) -> void:
	if nom == _nom_pavois:
		return
	_nom_pavois = nom
	if _pavois != null:
		_pavois.queue_free()
		_pavois = null
	if nom != "" and vue.existe(nom):
		_pavois = vue.scene(nom, true)
		os.add_child(_pavois)
		_os_bras = [os.find_bone("avant.g"), os.find_bone("main.g")]


## Sanglé à l'avant-bras, sa face vers le dehors.
func _tenir_le_bouclier() -> void:
	var a := os.get_bone_global_pose(_os_bras[0]).origin
	var b := os.get_bone_global_pose(_os_bras[1]).origin
	var d := (b - a).normalized()
	var n := Vector3(0.72, 0.0, 0.69)
	n = (n - d * n.dot(d)).normalized()
	var haut := (Vector3.UP - n * n.y)
	haut = haut.normalized() if haut.length() > 0.1 else d
	_pavois.transform = Transform3D(Basis(haut.cross(n), haut, n), a.lerp(b, 0.72) + n * 0.085)


func _nom(o: String) -> String:
	return "%s.%s" % [o, _cote] if os.find_bone("%s.%s" % [o, _cote]) >= 0 else "%s_%s" % [o, _cote]


static func _repere(q: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]), Vector3(q[6], q[7], q[8])), Vector3(q[9], q[10], q[11]))


## La place du creux d'une main, dans le squelette.
func _creux(cote: String) -> Transform3D:
	var k := os.find_bone("main." + cote)
	if k < 0:
		k = os.find_bone("main_" + cote)
	return os.get_bone_global_pose(k) * _repere(Donnees.vue3d_allures["prises"][cote])


func _process_modification() -> void:
	if _feu != null and _feu.top_level and _flamme != null:       # la lumière d'une torche levée : son porteur ne s'y fait pas d'ombre
		var q := _flamme.global_position
		var pied := os.global_position.y
		_feu.global_position = Vector3(q.x, maxf(q.y + 0.2, pied + 2.15), q.z)
	var tient := _objet != null and _id != "hotte"
	_serre = move_toward(_serre, 1.0 if tient else 0.0, get_process_delta_time() * 6.0)
	if _serre > 0.0 and _doigts[0] >= 0:
		var a: Array = Donnees.vue3d_allures["prises"]["poing_" + _cote]
		var axe := Vector3(a[0], a[1], a[2])
		for k in 2:
			var plie := Quaternion(axe, deg_to_rad([80.0, 92.0][k]))
			os.set_bone_pose_rotation(_doigts[k], os.get_bone_pose_rotation(_doigts[k]).slerp(plie, _serre))
	if _pavois != null:
		_tenir_le_bouclier()
	if _objet == null:
		return
	_haute = move_toward(_haute, 1.0 if _id == "torche" and instant < 0.0 else 0.0, get_process_delta_time() * 3.0)
	if _id == "torche" and _haute > 0.0:
		_lever_la_torche(smoothstep(0.0, 1.0, _haute))
	var t := _creux(_cote)
	if _pend and geste != "jeter_seau":
		# ce qui pend par une anse pend vraiment, avec un peu de balancement
		var bas := (os.global_basis.inverse() * Vector3.DOWN).normalized()
		_balance = _balance.lerp(bas + t.basis.z * 0.18, 1.0 - exp(-7.0 * get_process_delta_time())).normalized()
		var y := (t.basis.y - _balance * t.basis.y.dot(_balance)).normalized()
		t.basis = Basis(y.cross(_balance), y, _balance)
	if _id == "hotte":                        # elle se porte au dos
		t = os.get_bone_global_pose(os.find_bone("torse")) * Transform3D(Basis.IDENTITY, Vector3(0, 0.13, -0.02))
	_objet.transform = t
	_tendre()


## Qui marche ou s'arrête une torche en main la tient haut, à l'écart de ses yeux, la flamme droite ; le bras garde un
## peu du balancement de la marche.
var _haute := 0.0


func _lever_la_torche(part: float) -> void:
	var c: Dictionary = vue.conf["mains"]["torche"]
	for x in [["bras", "avant"], ["avant", "main"]]:
		var k := os.find_bone(_nom(x[0]))
		var vers: Array = c[x[0]]
		_orienter(k, os.get_bone_global_pose(os.find_bone(_nom(x[1]))).origin - os.get_bone_global_pose(k).origin, Vector3(vers[0], vers[1], vers[2]), part * float(c["tenue"]))
	var bois: Array = c["bois"]
	_orienter(_os_main, _creux(_cote).basis.y, Vector3(bois[0], bois[1], bois[2]), part)


## Tourne un os pour que ce qui pointait vers « de » pointe vers « a », en entier ou en partie.
func _orienter(k: int, de: Vector3, a: Vector3, part: float) -> void:
	var g := os.get_bone_global_pose(k)
	g.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(de.normalized(), a.normalized()), part)) * g.basis
	os.set_bone_global_pose(k, g)


## La corde va d'une poupée à la main qui tire, puis à l'autre poupée ; la flèche part de la corde.
func _tendre() -> void:
	var c: Dictionary = vue.conf["mains"]["traits"].get(geste, {})
	var pret: bool = not c.is_empty() and instant >= float(c["de"]) and instant <= float(c["a"])
	if not _corde.is_empty():
		var h := Vector3(0, 0.655, -0.125)
		var b := Vector3(0, -0.655, -0.125)
		var encoche := (h + b) * 0.5
		if pret:
			encoche = _objet.transform.affine_inverse() * _creux("d").origin
		for k in 2:
			var de: Vector3 = [h, b][k]
			var d := encoche - de
			var f: MeshInstance3D = _corde[k]
			f.transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, d.length(), 1)), de + d * 0.5)
		if pret:
			_poser_trait("tenu_fleche", _objet.transform * encoche, _objet.transform * Vector3(0.012, 0.03, 0.03) - _objet.transform * encoche)
	elif pret and _id == "propulseur":
		var talon := _objet.transform * Vector3(0, 0.505, 0.02)
		var vers := (_objet.transform.origin + Vector3(0, 0.05, 0) - talon).normalized() + Vector3(0, 0.05, 1.6)
		_poser_trait("tenu_sagaie", talon, vers)
	if not pret:
		_lacher_trait()


func _poser_trait(nom: String, talon: Vector3, vers: Vector3) -> void:
	if _nom_trait != nom:
		_lacher_trait()
		_nom_trait = nom
		_trait = vue.scene(nom, true)
		os.add_child(_trait)
	_trait.transform = Transform3D(Basis.looking_at(vers, Vector3.UP, true), talon)


func _lacher_trait() -> void:
	if _trait != null:
		_trait.queue_free()
	_trait = null
	_nom_trait = ""


func _allumer() -> void:
	_flamme = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.center_offset = Vector3(0, 0.5, 0)
	_flamme.mesh = q
	var fm: ShaderMaterial = vue.matiere("flamme").duplicate()
	fm.set_shader_parameter("graine", 5.3)
	fm.set_shader_parameter("force", 0.8)
	_flamme.material_override = fm
	_flamme.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flamme.scale = Vector3(0.24, 0.42, 1.0)
	_flamme.position = Vector3(0, 0.40, 0)
	_objet.add_child(_flamme)
	_feu = OmniLight3D.new()
	_feu.light_color = Color("ff9440")
	_feu.omni_range = 9.0
	_feu.light_energy = 1.3
	_feu.position = Vector3(0, 0.62, 0)
	_objet.add_child(_feu)
	var c: Dictionary = vue.conf["grotte"]
	if vue.sous_terre:                    # sous terre, elle est seule à éclairer : plus loin, et avec de vraies ombres
		_feu.light_color = Color("ffb274")
		_feu.top_level = true
		_feu.omni_range = float(c["torche_m"])
		_feu.light_energy = float(c["torche_force"])
		_feu.omni_attenuation = 0.8
		_feu.shadow_enabled = true
		_feu.shadow_bias = 0.06
