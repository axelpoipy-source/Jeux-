extends Node3D
## Tout le décor immobile de la 3D (arbres, plantes, rochers…). Une même espèce se dessine d'un seul trait pour tout le
## paysage : de près le modèle entier, plus loin sa version légère, au fond une silhouette ; l'ombre vient toujours de la
## version légère. Les listes se refont en tournant, un petit bout par image : rien ne saccade.

const BUDGET_US := 1100
const CARRE := 8.0
var vue: Node3D
var _par_nom: Dictionary = {}          # modèle -> {morceau: [[milieu, rayon, places, 20 nombres par place], …]}, un par carré de 8 m
var _traits: Dictionary = {}           # modèle -> [près, moyen, loin, ombre] (MultiMeshInstance3D)
var _portees: Dictionary = {}          # modèle -> [près, moyen, plus rien] (mètres)
var _file: Array = []
var _av := Vector3.FORWARD
var _vire := 0.0


func configurer(v: Node3D) -> void:
	vue = v


func vider() -> void:
	for t in _traits.values():
		for mi in t:
			if mi:
				mi.queue_free()
	_par_nom.clear()
	_traits.clear()
	_file.clear()


## Ce que le morceau m montre : {modèle: [[Transform3D, chaleur du pays], …]}.
func poser(m: Vector2i, quoi: Dictionary) -> void:
	for nom in _par_nom:
		if _par_nom[nom].erase(m) and not quoi.has(nom):
			_presser(nom)
	for nom in quoi:
		var carres := {}
		for e in quoi[nom]:
			var t: Transform3D = e[0]
			var b := t.basis
			var k := Vector2i((Vector2(t.origin.x, t.origin.z) / CARRE).floor())
			if not carres.has(k):
				carres[k] = [Vector3.ZERO, 0.0, PackedVector3Array(), PackedFloat32Array()]
			carres[k][2].append(t.origin)
			carres[k][3].append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z, 1.0, 1.0, 1.0, 1.0, e[1], 0.0, 0.0, 0.0]))
		for c in carres.values():
			for q in c[2]:
				c[0] += q / c[2].size()
			for q in c[2]:
				c[1] = maxf(c[1], c[0].distance_to(q))
		var l := carres.values()
		if not _par_nom.has(nom):
			_par_nom[nom] = {}
			_creer(nom)
		_par_nom[nom][m] = l
		_presser(nom)


func oublier(m: Vector2i) -> void:
	poser(m, {})


func _presser(nom: String) -> void:
	_file.erase(nom)
	_file.push_front(nom)


func _creer(nom: String) -> void:
	var fruits := nom.ends_with("_f")
	var t := []
	var haut: float = vue.maillage(nom).get_aabb().size.y
	var large: float = maxf(haut, vue.maillage(nom).get_aabb().size.x)
	var c: Dictionary = vue.conf["decor"]
	_portees[nom] = [clampf(large * float(c["pres_par_m"]), c["pres_m"][0], c["pres_m"][1]) * vue.finesse, clampf(large * float(c["moyen_par_m"]), c["moyen_m"][0], c["moyen_m"][1]) * vue.finesse,
		float(c["loin_petit_m"]) if large < 1.0 else (float(c["loin_moyen_m"]) if large < 2.4 else 1000.0)]
	if fruits:
		_portees[nom] = [float(c["fruits_m"]), 0.0, float(c["fruits_m"])]
	for k in 4:
		var suf: String = ["", "_moyen", "_loin", "_moyen"][k]
		if fruits and k > 0:
			t.append(null)
			continue
		if suf != "" and not ResourceLoader.exists("res://assets/modeles/%s%s.glb" % [nom, suf]):
			suf = ""
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true                     # sans elles, ce rendu multiplie les couleurs du modèle par zéro
		mm.use_custom_data = true
		mm.mesh = vue.maillage(nom + suf)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-4000, -500, -4000), Vector3(8000, 1000, 8000))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if k == 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		t.append(mi)
	_traits[nom] = t


func _process(_d: float) -> void:
	if not vue.active or _par_nom.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	var cam: Camera3D = vue.camera
	var o := cam.global_position
	var av := -cam.global_basis.z
	var bord := cos(deg_to_rad(cam.fov * 0.5 * maxf(1.0, get_viewport().get_visible_rect().size.aspect())) + 0.4)
	# la caméra tourne : tout se retrie plus vite, pour que rien n'apparaisse en silhouette au bord de l'image
	_vire = maxf(_vire * 0.9, av.angle_to(_av))
	_av = av
	var budget := BUDGET_US * (4 if _vire > 0.01 else 1)
	for _k in _par_nom.size():
		if _file.is_empty():
			_file = _par_nom.keys()
		_trier(_file.pop_front(), o, av, bord)
		if Time.get_ticks_usec() - t0 > budget:
			break


func _trier(nom: String, o: Vector3, av: Vector3, bord: float) -> void:
	var p: Array = _portees[nom]
	var a2: float = p[0] * p[0]
	var b2: float = p[1] * p[1]
	var c2: float = p[2] * p[2]
	var portee_ombre := float(vue.conf["decor"]["ombre_m"])
	var ombre2 := portee_ombre * portee_ombre
	var l := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for m in _par_nom[nom]:
		for e in _par_nom[nom][m]:
			var v: Vector3 = e[0] - o
			var d := v.length()
			var r: float = e[1]
			if d - r > p[2]:
				continue
			if d - r > p[1] and d - r > portee_ombre and d + r < p[2]:       # tout le carré est loin
				l[2].append_array(e[3])
				continue
			var places: PackedVector3Array = e[2]
			var nombres: PackedFloat32Array = e[3]
			for i in places.size():
				var w := places[i] - o
				var q := w.length_squared()
				if q > c2:
					continue
				var un := nombres.slice(i * 20, i * 20 + 20)
				if q >= b2:
					l[2].append_array(un)
				elif q < a2 and (q < 36.0 or w.dot(av) > bord * sqrt(q)):
					l[0].append_array(un)
				else:
					l[1].append_array(un)
				if q < ombre2:
					l[3].append_array(un)
	for k in 4:
		var mi: MultiMeshInstance3D = _traits[nom][k]
		if mi == null:
			continue
		var n: int = l[k].size() / 20
		mi.visible = n > 0
		if n == 0:
			continue
		if mi.multimesh.instance_count != n:
			mi.multimesh.instance_count = n
		mi.multimesh.buffer = l[k]
