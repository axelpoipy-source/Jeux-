extends Node3D
## Ce qui tombe, roule et flotte (Axel, 1er janvier 2027 : « rajoute de la physique dans le jeu ») : les morceaux d'une roche
## qu'on casse, les éclats et les branches d'un arbre abattu, les pierres qu'on bouscule du pied. Chaque corps a son poids, son
## élan et sa forme : il rebondit, roule dans la pente, s'arrête contre un tronc ; dans l'eau la pierre coule, le bois flotte
## et le courant l'emporte. Rien ici ne change les règles du jeu. Réglages : data/vue3d.json « physique ».

const G := 9.8
const U := 16.0
var vue: Node3D
var c: Dictionary
var corps: Array = []                  # [place (unités du monde), hauteur (m), élan (m/s), tour, vrille, sorte, taille, âge, repos, couleur, nœud, attache, mouillé]
enum { P, Y, V, R, W, S, T, AGE, REPOS, COULEUR, NOEUD, QUI, EAU }
var _traits: Dictionary = {}           # forme -> MultiMeshInstance3D
var _rng := RandomNumberGenerator.new()
var pousses: Dictionary = {}           # place d'origine d'une pierre bousculée -> son décalage ; Vector2.INF tant qu'elle roule
var _dans := 0.0
var _flotsam := 0.0
var _avant := Vector2.ZERO


func configurer(v: Node3D) -> void:
	vue = v
	c = vue.conf["physique"]
	for f in c["formes"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _maillage(f)
		mm.instance_count = int(c["corps_max"])
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-4000, -500, -4000), Vector3(8000, 1000, 8000))
		add_child(mi)
		_traits[f] = mi


func vider() -> void:
	for b in corps:
		if b[NOEUD] != null:
			b[NOEUD].queue_free()
	corps.clear()
	pousses.clear()


# ------------------------------------------------------------------ les formes
## Un éclat de pierre : un caillou à facettes, aux arêtes vives. Une branche : un bâton noueux.
func _maillage(f: String) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var r := RandomNumberGenerator.new()
	r.seed = hash(f)
	var anneaux := 4 if f == "eclat" else 5
	var n := 6 if f == "eclat" else 5
	var l := []
	for j in anneaux:
		var t := float(j) / (anneaux - 1)
		var rang := []
		var large := sin(lerpf(0.5, PI - 0.5, t)) if f == "eclat" else lerpf(0.13, 0.07, t)
		var ecart := Vector3.ZERO if f == "eclat" else Vector3(r.randf_range(-0.07, 0.07), 0, r.randf_range(-0.07, 0.07))
		for i in n:
			var a := TAU * (i + 0.5 * (j % 2)) / n
			var k := large * (r.randf_range(0.72, 1.12) if f == "eclat" else r.randf_range(0.9, 1.1))
			rang.append(Vector3(cos(a) * k, lerpf(-0.62, 0.62, t) * (1.0 if f == "eclat" else 1.6) + (r.randf_range(-0.12, 0.12) if f == "eclat" else 0.0), sin(a) * k) + ecart)
		l.append(rang)
	for j in anneaux - 1:
		for i in n:
			var b := (i + 1) % n
			for v in [l[j][i], l[j + 1][i], l[j][b], l[j][b], l[j + 1][i], l[j + 1][b]]:
				st.add_vertex(v)
	for bout in [0, anneaux - 1]:
		var mi := Vector3.ZERO
		for v in l[bout]:
			mi += v / n
		for i in n:
			var b := (i + 1) % n
			for v in ([mi, l[bout][i], l[bout][b]] if bout == 0 else [mi, l[bout][b], l[bout][i]]):
				st.add_vertex(v)
	st.generate_normals()
	st.set_material(_matiere())
	return st.commit()


func _matiere() -> Material:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	return m


# ------------------------------------------------------------------ ce qui met les choses en mouvement
func lancer(sorte: String, p: Vector2, haut: float, elan: Vector3, taille := 1.0, couleur = null) -> Array:
	var s: Dictionary = c["sortes"][sorte]
	if corps.size() >= int(c["corps_max"]) * vue.finesse:
		return []
	var t: float = _rng.randf_range(s["taille_m"][0], s["taille_m"][1]) * taille
	var l: Array = s["couleurs"]
	var q: Color = couleur if couleur is Color else Color(str(l[_rng.randi() % l.size()]))
	q = q.lightened(_rng.randf() * 0.16).darkened(_rng.randf() * 0.16)
	var b := [p, vue.pied_a(p) + maxf(haut, t), elan, Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)),
		Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 7.0, s, t, 0.0, 0.0, q, null, null, false]
	corps.append(b)
	return b


## Une gerbe de morceaux, vers d (sur la carte) : « gerbes » dit de quoi, combien et à quel élan, selon l'effet du geste.
func gerbe(id: String, p: Vector2, d: Vector2, fort := 1.0) -> void:
	var g: Dictionary = c["gerbes"].get(id, {})
	if g.is_empty() or not vue.active or vue.vers3(p).distance_squared_to(vue.camera.global_position) > 2500.0:
		return
	for e in g["corps"]:
		for k in int(round(_rng.randi_range(int(e[1]), int(e[2])) * fort)):
			var a := (d.angle() + _rng.randf_range(-1.1, 1.1)) if d != Vector2.ZERO else _rng.randf() * TAU
			var v := _rng.randf_range(float(g["elan"][0]), float(g["elan"][1]))
			lancer(str(e[0]), p + Vector2.from_angle(a) * 3.0, float(g["haut_m"]) * _rng.randf_range(0.5, 1.2), Vector3(cos(a) * v, _rng.randf_range(0.5, 1.0) * float(g["saut"]), sin(a) * v))


## Le héros passe sur une petite pierre ou une branche : elle part devant son pied.
func _bousculer(delta: float) -> void:
	var h: Node = vue.partie.humain
	var v: Vector2 = (h.position - _avant) / maxf(delta, 0.001) / U
	_avant = h.position
	_dans -= delta
	if _dans > 0.0 or v.length() < 0.9 or v.length() > 12.0 or vue.sous_terre or vue.dedans >= 0 or h.get("en_l_air"):
		return
	var l: Dictionary = c["bousculer"]
	for o in vue.carte.autour(h.position, 26.0):
		if not "def" in o or not "cle" in o or o.cle == "" or o.epuise or str(o.def.get("action", "")) != "ramasser" or o.def["id"] in l["sauf"] or h.get("cible_objet") == o:
			continue
		var k := Vector2i(o.position.round())
		if pousses.get(k, Vector2.ZERO) == Vector2.INF:
			continue
		var ou: Vector2 = o.position + o.ecart_3d
		if ou.distance_to(h.position + v.normalized() * 3.0) > float(l["portee_m"]) * U:
			continue
		var nom: String = vue.modele_de(o.def, o.position)
		if nom == "" or not vue.existe(nom):
			continue
		var z: Vector3 = vue.maillage(nom).get_aabb().size
		if maxf(z.x, z.z) > float(l["large_m"]) or z.y > float(l["haut_m"]):
			continue
		_dans = 0.12
		var t: Transform3D = vue.pose_de(o.def, nom, o.position, Vector3.ZERO)
		var n := MeshInstance3D.new()
		n.mesh = vue.maillage(nom)
		add_child(n)
		var cote := v.normalized().rotated(_rng.randf_range(-0.5, 0.5)) * minf(v.length(), 4.5) * float(l["part"])
		pousses[k] = Vector2.INF
		corps.append([ou, vue.hauteur(ou) + 0.03, Vector3(cote.x, 0.5 + 0.18 * v.length(), cote.y), t.basis, Vector3(cote.y, _rng.randf_range(-1, 1), -cote.x) * 2.0, c["sortes"]["pousse"], 0.04, 0.0, 0.0,
			Color.WHITE, n, [k, vue.carte.morceau_de(o.position), o.position, t.basis, o], false])
		vue.changes[vue.carte.morceau_de(o.position)] = true
		Sons.moment("pierre_roule", ou)
		return


## De quoi décaler, sur la carte, une chose que le pied a déjà poussée ; INF : elle roule encore, on ne la pose pas.
func decalage(p: Vector2) -> Vector2:
	return pousses.get(Vector2i(p.round()), Vector2.ZERO)


## Des brindilles et des feuilles descendent la rivière avec le courant, autour du personnage.
func _charrier(delta: float) -> void:
	_flotsam -= delta
	if _flotsam > 0.0:
		return
	var f: Dictionary = c["charrie"]
	_flotsam = float(f["tous_les_s"])
	if vue.sous_terre or vue.dedans >= 0 or corps.filter(func(b): return b[S].has("charrie")).size() >= int(f["au_plus"]):
		return
	for k in 6:
		var p: Vector2 = vue.partie.humain.position + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(4.0, float(f["portee_m"])) * U
		if vue.pret_a(p) and vue.eau(p) > vue.hauteur(p) + 0.12 and vue.courant(p).length() > 0.15:
			var b := lancer(str(f["sortes"][_rng.randi() % f["sortes"].size()]), p, 0.0, Vector3.ZERO)
			if not b.is_empty():
				b[Y] = vue.eau(p)
				b[EAU] = true
				b[W] = Vector3.ZERO
			return


# ------------------------------------------------------------------ le mouvement
func _process(delta: float) -> void:
	if vue == null or not vue.active or vue.partie.humain == null:
		return
	delta = minf(delta, 0.05)
	_bousculer(delta)
	_charrier(delta)
	for b in corps.duplicate():
		if b[REPOS] < 1.0:
			var pas := 2 if delta > 0.02 or b[V].length() > 5.0 else 1
			for k in pas:
				_avancer(b, delta / pas)
		b[AGE] += delta
		if b[QUI] != null:
			if b[REPOS] >= 0.5 or b[AGE] > 6.0:
				_reposer(b)
		elif b[AGE] > float(b[S]["dure_s"]) + 1.0 or b[P].distance_squared_to(vue.partie.humain.position) > 640000.0:
			corps.erase(b)
	_montrer()


func _avancer(b: Array, dt: float) -> void:
	var s: Dictionary = b[S]
	var r: float = b[T] * float(s.get("assise", 0.6))
	var v: Vector3 = b[V]
	v.y -= G * dt
	var p: Vector2 = b[P]
	var sol: float = vue.pied_a(p)
	var eau: float = vue.surface(p)
	var trempe := 0.0
	if eau > sol + 0.02 and not vue.carte.sur_pont(p):
		trempe = clampf((eau - b[Y] + r) / (2.0 * r), 0.0, 1.0)
	if trempe > 0.0:
		if not b[EAU]:
			b[EAU] = true
			if v.y < -1.2:
				vue.carte.effets.emettre("eclaboussure", p)
				Sons.moment("pierre_eau", p)
		v.y += G * trempe / float(s["densite"]) * dt
		var cours: Vector2 = vue.courant(p)
		var tient := 1.0 - exp(-dt * (2.6 if float(s["densite"]) < 1.0 else 1.0))
		v.x = lerpf(v.x, cours.x, tient)
		v.z = lerpf(v.z, cours.y, tient)
		v.y *= exp(-dt * 5.0)
		b[W] = b[W] * exp(-dt * 1.6)
	var q := p + Vector2(v.x, v.z) * U * dt
	var libre: bool = vue.formes.libre(q, r * U * 0.7) or not vue.formes.libre(p, r * U * 0.7)
	if libre and vue.pied_a(q) - b[Y] > 0.4:
		libre = false                                       # au pied d'une paroi : elle rebondit dessus
	if not libre:
		v.x *= -0.35
		v.z *= -0.35
		q = p
	b[P] = q
	b[Y] += v.y * dt
	sol = vue.pied_a(q)
	if b[Y] - r < sol:
		b[Y] = sol + r
		var e := 4.0
		var n := Vector3(vue.pied_a(q - Vector2(e, 0)) - vue.pied_a(q + Vector2(e, 0)), 2.0 * e / U, vue.pied_a(q - Vector2(0, e)) - vue.pied_a(q + Vector2(0, e))).normalized()
		var choc := v.dot(n)
		if choc < 0.0:
			v -= n * choc * (1.0 + (float(s["rebond"]) if choc < -0.9 else 0.0))
		var frein := float(s["frotte"]) * G * n.y * dt
		v = v.move_toward(Vector3.ZERO, frein)
		if v.length() > 0.05:
			b[W] = b[W].lerp(n.cross(v) / maxf(r, 0.03) * 0.8, 1.0 - exp(-dt * 14.0))
		else:
			b[W] = b[W] * exp(-dt * 12.0)
			if trempe < 0.4 or float(s["densite"]) > 1.0:
				b[REPOS] += dt * 2.5
	else:
		b[REPOS] = 0.0
	b[V] = v
	var w: float = b[W].length()
	if w > 0.02:
		b[R] = (Basis(b[W] / w, minf(w, 22.0) * dt) * b[R]).orthonormalized() if b[QUI] == null else Basis(b[W] / w, minf(w, 22.0) * dt) * b[R]
	if b[EAU] and trempe > 0.0 and float(s["densite"]) < 1.0:      # un bois flotte à plat et tangue
		var haut: Vector3 = b[R].y.normalized()
		var plat := haut - Vector3.UP * haut.dot(Vector3.UP)
		if plat.length() > 0.05 and s["forme"] == "branche":
			var axe := haut.cross(plat.normalized())
			if axe.length() > 0.01:
				b[R] = (Basis(axe.normalized(), minf(haut.angle_to(plat.normalized()), dt * 2.0)) * b[R]).orthonormalized()
	if b[QUI] != null:                                      # bousculée, une pierre ne quitte pas le coin où la main la cherche
		var loin: Vector2 = b[P] - b[QUI][2]
		if loin.length() > float(c["bousculer"]["au_plus_m"]) * U:
			b[P] = b[QUI][2] + loin.limit_length(float(c["bousculer"]["au_plus_m"]) * U)
			b[V] = Vector3(0, minf(v.y, 0.0), 0)


## Elle s'est arrêtée : elle redevient une chose de la carte, là où elle est.
func _reposer(b: Array) -> void:
	var q: Array = b[QUI]
	pousses[q[0]] = b[P] - q[2]
	corps.erase(b)
	vue.changes[q[1]] = true
	get_tree().create_timer(0.1).timeout.connect(b[NOEUD].queue_free)


func _montrer() -> void:
	var n := {}
	for f in _traits:
		n[f] = 0
	for b in corps:
		var ici: Vector3 = vue.vers3_plat(b[P])
		ici.y = b[Y]
		if b[NOEUD] != null:
			ici.y -= b[T] * 0.6
			# en s'arrêtant, elle se recale à plat, comme la carte la posera
			var droit: Basis = b[QUI][3]
			if b[V].length() < 0.8 and b[AGE] > 0.3:
				b[R] = Basis(b[R].orthonormalized().get_rotation_quaternion().slerp(droit.orthonormalized().get_rotation_quaternion(), 0.15)) * Basis.from_scale(droit.get_scale())
			b[NOEUD].transform = Transform3D(b[R], ici)
			continue
		var f: String = b[S]["forme"]
		var t: float = b[T] * clampf(float(b[S]["dure_s"]) + 1.0 - b[AGE], 0.0, 1.0)
		ici.y -= b[T] * (1.0 - clampf(float(b[S]["dure_s"]) + 1.0 - b[AGE], 0.0, 1.0))
		_traits[f].multimesh.set_instance_transform(n[f], Transform3D(b[R].scaled(Vector3.ONE * t), ici))
		_traits[f].multimesh.set_instance_color(n[f], b[COULEUR])
		n[f] += 1
	for f in _traits:
		_traits[f].multimesh.visible_instance_count = n[f]
		_traits[f].visible = n[f] > 0
