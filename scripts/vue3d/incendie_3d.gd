extends Node3D
## Le feu qui prend à un arbre, à un abri, ou à la pièce où l'on se tient (objet_carte.embraser) : des flammes sur tout
## ce qu'il touche, de plus en plus haut, la fumée noire, la lueur, et la matière qui noircit (saison.gdshaderinc « roussi »).

const FLAMMES := 120
var vue: Node3D
var _feux: Dictionary = {}              # objet en feu -> son foyer
static var _matiere: ShaderMaterial = null
static var _points: Dictionary = {}     # modèle -> où poser les flammes, du premier pris au dernier


func _process(_delta: float) -> void:
	if vue.carte == null or not is_instance_valid(vue.carte):
		return
	var ici: Vector2 = vue.partie.humain.position if vue.partie.humain != null else Vector2.ZERO
	var fort := Vector4(0, -9999, 0, 0)
	var part_forte := 0.0
	var d := INF
	var vus := {}
	for o in vue.carte.embrases:
		if not is_instance_valid(o) or not o.en_feu():
			continue
		var chez: bool = vue.dedans >= 0 and o.piece == vue.dedans
		if not chez and (vue.dedans >= 0 or vue.sous_terre or o.position.distance_to(ici) > 60.0 * vue.U):
			continue
		var cle := [o.get_instance_id(), chez]
		vus[cle] = true
		if not _feux.has(cle):
			var f := _allumer(o, chez)
			if f == null:
				continue
			_feux[cle] = f
		var foyer: Node3D = _feux[cle]
		var part: float = o.part_brulee()
		if chez:
			part = clampf(part * float(o._incendie["duree_s"]) / float(o._incendie["dedans_s"]), 0.0, 1.0)
		_attiser(foyer, part, vue.vers3(o.position) if not chez else vue.vers3(vue.carte.gen.porte(vue.dedans)))
		var la: Vector3 = foyer.position + foyer.get_meta("milieu")
		if o.position.distance_to(ici) < d or chez:
			d = 0.0 if chez else o.position.distance_to(ici)
			fort = Vector4(la.x, foyer.position.y, la.z, foyer.get_meta("rayon") * (-1.0 if str(o.def.get("categorie", "")) == "arbre" else 1.0))
			part_forte = part
	for x in _murs_en_feu():               # une maison de la cité, un toit qu'on brûle chez l'ennemi
		var cle: Array = x["cle"]
		vus[cle] = true
		if not _feux.has(cle):
			_feux[cle] = _bruler(x["nom"], false)
		var foyer: Node3D = _feux[cle]
		var ou: Vector3 = vue.vers3(x["p"])
		_attiser(foyer, x["part"], ou)
		foyer.basis = x["base"]
		if x["p"].distance_to(ici) < d:
			d = x["p"].distance_to(ici)
			var la: Vector3 = foyer.to_global(foyer.get_meta("milieu"))
			fort = Vector4(la.x, ou.y, la.z, foyer.get_meta("rayon"))
			part_forte = x["part"]
	for k in _feux.keys():
		if not vus.has(k):
			_feux[k].queue_free()
			_feux.erase(k)
	RenderingServer.global_shader_parameter_set("feu_ici", fort)
	RenderingServer.global_shader_parameter_set("feu_part", part_forte)


func _allumer(o: Node, chez: bool) -> Node3D:
	var nom: String = "piece_" + str(vue.carte.gen.interieurs[vue.dedans]["id"]) if chez else vue.modele_de(o.def, o.position)
	return null if nom == "" else _bruler(nom, chez)


## Ce que la cité et la bataille ont mis en feu : [{cle, nom du modèle, p, base, part de l'incendie}].
func _murs_en_feu() -> Array:
	var l: Array = []
	var cite: Node = vue.carte.cite if "cite" in vue.carte else null
	if cite == null or Etat.cite.is_empty() or vue.sous_terre or vue.dedans >= 0:
		return l
	if cite.perils.en_cours("incendie"):
		for f in cite.perils.actif().get("feux", []):
			var lot: Dictionary = cite.perils._lot(int(f["k"]))
			var s = cite._noeuds.get(int(f["k"]))
			if lot.is_empty() or not is_instance_valid(s) or not cite.bati(lot):
				continue
			var nom: String = vue.cite.modele(lot, str(lot["r"]))
			if nom != "" and vue.existe(nom):
				l.append({"cle": ["lot", int(f["k"])], "nom": nom, "p": s.position, "base": vue.cite.tour_de(lot, nom), "part": clampf(0.10 + 0.70 * float(f["b"]), 0.0, 0.84) * (1.0 - 0.75 * float(f["e"]))})
	var c: Node = vue.bataille.champ()
	if c != null and c.combat != null:
		var toits: Array = vue.carte.vivant.batiments(str(c.attaque().get("v", "")))
		var dure := float(Donnees.combat["loin" if c.combat.chez() == 1 else "ennemi"]["brule_s"])
		for f in c.combat.b["feux"]:
			var u := (float(c.combat.b["t"]) - float(f["t"])) / dure
			if f["champ"] or u > 1.6:
				continue
			var p := Vector2(float(f["x"]), float(f["y"]))
			if c.combat.chez() == 1:
				var o = toits[int(f["k"])] if int(f["k"]) < toits.size() else null
				if is_instance_valid(o) and vue.modele_de(o.def, o.position) != "":
					l.append({"cle": ["toit", int(f["k"])], "nom": vue.modele_de(o.def, o.position), "p": o.position, "base": Basis.IDENTITY, "part": clampf(0.08 + 0.9 * u, 0.0, 1.0)})
			else:
				var lot: Dictionary = cite.perils._lot(int(f["k"]))
				if not lot.is_empty():
					var nom: String = vue.cite.modele(lot, str(lot["r"]))
					if nom != "" and vue.existe(nom):
						l.append({"cle": ["toit", int(f["k"])], "nom": nom, "p": p, "base": vue.cite.tour_de(lot, nom), "part": clampf(0.08 + 0.9 * u, 0.0, 1.0)})
	return l


func _bruler(nom: String, chez: bool) -> Node3D:
	if not _points.has(nom):
		_points[nom] = _chercher(nom)
	var pts: Array = _points[nom]
	var b: AABB = vue.maillage(nom).get_aabb()
	var n := Node3D.new()
	var taille := clampf(b.size.y / 5.0, 0.45, 1.05)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	qm.center_offset = Vector3(0, 0.36, 0)
	mm.mesh = qm
	mm.instance_count = pts.size()
	for i in pts.size():
		var t: float = taille * (0.75 + 0.65 * fposmod(float(i) * 0.618, 1.0))
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(t * 1.55, t * 1.45, 1.0)), pts[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if _matiere == null:
		_matiere = vue.matiere("flamme").duplicate()
		_matiere.set_shader_parameter("force", 0.80)
		_matiere.set_shader_parameter("leche", 1.0)
	mi.material_override = _matiere
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	n.set_meta("flammes", mm)
	n.set_meta("milieu", Vector3(b.get_center().x, 0, b.get_center().z))
	n.set_meta("rayon", maxf(b.size.x, b.size.z) * 0.5 + 0.4)
	var fumees := []
	for k in 0 if chez else 3:
		var q := MeshInstance3D.new()
		var fq := QuadMesh.new()
		fq.size = Vector2.ONE
		fq.center_offset = Vector3(0, 0.5, 0)
		q.mesh = fq
		var mt: ShaderMaterial = vue.matiere("vapeur").duplicate()
		mt.set_shader_parameter("teinte", Color(0.13, 0.115, 0.11))
		mt.set_shader_parameter("graine", 5.0 + k * 2.3)
		q.material_override = mt
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position = n.get_meta("milieu") + Vector3([0.0, 0.5, -0.6][k], b.size.y * 0.55, [0.0, -0.3, -0.5][k])
		q.scale = Vector3(b.size.x * 1.1 + 1.0, b.size.y * 1.6 + 3.0, 1.0) * [1.0, 0.8, 0.9][k]
		n.add_child(q)
		fumees.append(mt)
	n.set_meta("fumees", fumees)
	n.set_meta("chez", chez)
	var l := OmniLight3D.new()
	l.light_color = Color("ff8a38")
	l.omni_range = 9.0 + b.size.y * 2.0
	l.omni_attenuation = 1.0
	l.position = n.get_meta("milieu") + Vector3(0, minf(b.size.y * 0.6, 3.0), 0.0 if chez else b.size.z * 0.5 + 0.8)
	n.add_child(l)
	n.set_meta("lueur", l)
	add_child(n)
	return n


## Des points bien répartis sur le dehors du modèle ; le feu part du bas et gagne le haut.
func _chercher(nom: String) -> Array:
	var me: Mesh = vue.maillage(nom)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(nom)
	var tous := []
	var chez := nom.begins_with("piece_")               # une pièce brûle par le fond : on y voit encore où l'on va
	var fond: float = me.get_aabb().size.z * -0.45
	for k in me.get_surface_count():
		if chez and me.surface_get_material(k) != vue.matiere("mur"):
			continue
		var vs: PackedVector3Array = me.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]
		for i in 420:
			var p := vs[rng.randi_range(0, vs.size() - 1)]
			if chez and (p.z > fond or p.y > 2.3):
				continue
			if p.y > 0.12:
				tous.append(p * Vector3(0.95, 1.0, 1.0) + Vector3(0, 0, 0.15) if chez else p)
	var out := []
	var ecart := me.get_aabb().size.length() / 13.0
	while out.size() < (70 if chez else FLAMMES) and ecart > 0.05:
		for p in tous:
			if out.size() < (70 if chez else FLAMMES) and out.all(func(q): return p.distance_to(q) > ecart):
				out.append(p)
		ecart *= 0.75
	var haut := me.get_aabb().size.y
	var ordre := {}
	for p in out:
		ordre[p] = p.y / haut + rng.randf() * 0.35
	out.sort_custom(func(a, b): return ordre[a] < ordre[b])
	return out


func _attiser(n: Node3D, part: float, ou: Vector3) -> void:
	n.position = ou
	var mm: MultiMesh = n.get_meta("flammes")
	# il prend, dévore tout, puis retombe quand il n'y a plus rien à brûler
	var vif := smoothstep(0.0, 0.45, part + 0.06) * (1.0 - 0.75 * smoothstep(0.86, 1.0, part))
	mm.visible_instance_count = clampi(roundi(mm.instance_count * vif), 3, mm.instance_count)
	for mt in n.get_meta("fumees"):
		mt.set_shader_parameter("force", 0.85 * smoothstep(0.02, 0.35, part))
	var l: OmniLight3D = n.get_meta("lueur")
	l.light_energy = (0.45 if n.get_meta("chez") else 1.0) * (0.8 + 3.0 * vif) * (1.0 + 0.10 * sin(vue.horloge * 11.0) + 0.07 * sin(vue.horloge * 23.0))
