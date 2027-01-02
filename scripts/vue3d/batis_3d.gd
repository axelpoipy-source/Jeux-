extends Node3D
## Ce que l'on trace soi-même, en 3D : clôtures qui se raccordent, portes qui battent, champs, ponts ; et le plan qu'on
## tient avant de le poser. Tout vient de l'état du jeu (scripts/enceinte.gd, champs.gd, pont.gd) : rien n'est gardé ici.

const BLOC := 8                        # sections et cases rangées par carrés, pour ne refaire que ce qui change
const CLOTURES := 1 << 24              # clés de ces carrés dans le décor, loin des morceaux de carte
const CHAMPS := 1 << 25
const LAMPES := 1 << 26
var vue: Node3D
var _faits: Dictionary = {}            # clé -> signature
var _portes: Dictionary = {}           # case -> {"noeud", "vantail"}
var _ponts: Dictionary = {}            # identifiant de l'objet -> {"noeud", "signature"}
var _plans: Node3D = null              # les sections en projet
var _signe_plans := ""
var _tenu: Node3D = null               # le plan au bout du doigt
var _tenu_id := ""
var _t := 0.0
var _halos: MultiMeshInstance3D        # la lumière des réverbères
var _signe_lampes := ""
var _lampes: Array = []                # les vraies lumières, aux réverbères les plus proches de l'œil
var _places_lampes: Array = []


func vider() -> void:
	for e in _portes.values() + _ponts.values():
		e["noeud"].queue_free()
	_portes.clear()
	_ponts.clear()
	_faits.clear()
	_signe_plans = ""
	_signe_trait = 0


func _process(delta: float) -> void:
	if not vue.active or vue.carte == null or vue.partie.humain == null:
		return
	_suivre_portes()
	_suivre_placement()
	_suivre_le_trait()
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		_clore()
		_cultiver()
		_enjamber()
		_eclairer()


# ------------------------------------------------------------------ clôtures
static func famille_3d(def: Dictionary) -> bool:
	return def.has("cloture") and ResourceLoader.exists("res://assets/modeles/bras_%s.glb" % str(def["cloture"]["famille"]))


func _clore() -> void:
	var murs := {}
	var plans := {}
	for sys in [vue.carte.canaux, vue.carte.fosses, vue.carte.enceinte]:       # fossés et canaux se creusent à part : fosses_3d.gd
		if sys != null:
			for k in sys.murs:
				murs[k] = [sys.murs[k], sys._bras(k, sys.murs[k]["liens"])]
			for k in sys.plans:
				plans[k] = [sys.plans[k], sys._bras(k, sys.plans[k]["liens"])]
	var u: float = Enceinte.pas()
	var par := {}
	for k in murs:
		var s: Dictionary = murs[k][0]
		if s["porte"] or not is_instance_valid(s["o"]) or not s["o"].visible or vue.fosses.creuse(str(s["famille"])) or not vue.existe("bras_" + str(s["famille"])):
			continue
		var b := Vector2i((Vector2(k) / BLOC).floor())
		if not par.has(b):
			par[b] = []
		par[b].append([k, s, murs[k][1]])
	var voulues := {}
	for b in par:
		var cle: Vector2i = b + Vector2i(CLOTURES, 0)
		voulues[cle] = true
		var signe := str(vue.origine) + str(par[b].filter(func(q): return vue.pret_a(Vector2(q[0]) * u)).size())      # le sol n'arrive pas partout d'un coup
		for q in par[b]:
			signe += "%s%s%s%d;" % [q[0], str(q[1]["famille"]), q[2], Enceinte.etat_de(q[1])]
		if _faits.get(cle, "") == signe:
			continue
		_faits[cle] = signe
		if par[b].any(func(q): return Enceinte.famille(q[1]["famille"]).get("au_sol", false)):
			vue.reherber(Vector2(b) * BLOC * u, BLOC * u)
		var quoi := {}
		for q in par[b]:
			for x in _sections(q[0], str(q[1]["famille"]), q[2], u, Enceinte.etat_de(q[1])):
				if not quoi.has(x[0]):
					quoi[x[0]] = []
				quoi[x[0]].append([x[1], 0.0])
		vue.decor.poser(cle, quoi)
	_oublier(CLOTURES, voulues)
	# les plans : les mêmes sections, pâles
	var signe := str(vue.origine)
	for k in plans:
		signe += "%s%s;" % [k, plans[k][1]]
	if signe != _signe_plans:
		_signe_plans = signe
		if _plans:
			_plans.queue_free()
		_plans = Node3D.new()
		add_child(_plans)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in plans:
			var s: Dictionary = plans[k][0]
			if vue.fosses.creuse(str(s["famille"])):
				var sys: Node = vue.carte.canaux if vue.carte.canaux.tient(str(s["famille"])) else vue.carte.fosses
				vue.fosses.tracer(st, k, str(s["famille"]), plans[k][1], sys._existe)
			elif s["porte"]:
				if vue.existe("porte_%s_cadre" % s["famille"]):
					var n := _porte(k, s, u)
					vue.palir(n["noeud"])
					_plans.add_child(n["noeud"])
			else:
				for x in _sections(k, str(s["famille"]), plans[k][1], u):
					var mi := MeshInstance3D.new()
					mi.mesh = vue.maillage(x[0])
					mi.transform = x[1]
					_plans.add_child(mi)
			vue.palir(_plans)
		_plans.add_child(_a_plat(st))
	# les portes
	for k in _portes.keys():
		if not murs.has(k) or not murs[k][0]["porte"] or _portes[k]["axe"] != murs[k][0]["axe"] or _portes[k]["origine"] != vue.origine:
			_portes[k]["noeud"].queue_free()
			_portes.erase(k)
	for k in murs:
		var s: Dictionary = murs[k][0]
		if s["porte"] and not _portes.has(k) and vue.existe("porte_%s_cadre" % s["famille"]):
			_portes[k] = _porte(k, s, u)
			add_child(_portes[k]["noeud"])


var _signe_trait := 0
var _trait: Node3D = null


## Ce que le doigt trace (scripts/trace_enceinte.gd) : la clôture, le fossé ou le canal à venir, pâles, en rouge les cases
## refusées, en bleu le champ que l'eau atteindrait ; et les cases du champ qu'on va semer ou moissonner.
func _suivre_le_trait() -> void:
	var t = vue.partie.hud.trace if vue.partie.hud != null else null
	var champs: Node = vue.carte.champs
	var actif: bool = t != null and t.actif
	var cases: Array = champs.trace["cases"].keys() if champs != null and champs.trace["action"] != "becher" else []
	var eau: Dictionary = t._eau.get("coule", {}) if actif else {}
	var signe := hash([t.neuf, t._refus.keys(), eau.size(), t.famille, vue.origine]) if actif else 0
	signe = hash([signe, cases]) if not cases.is_empty() else signe
	if signe == _signe_trait:
		return
	_signe_trait = signe
	if _trait != null:
		_trait.queue_free()
		_trait = null
	if signe == 0:
		return
	_trait = Node3D.new()
	add_child(_trait)
	var u: float = Enceinte.pas()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in cases:
		_dalle(st, champs.rect(c).grow(-2.0), Color(Donnees.couleur("sable_3"), 0.45))
	if actif:
		for k in t._refus:
			_dalle(st, Rect2(Enceinte.centre_de(k) - Vector2(u, u) / 2.0, Vector2(u, u)), Color(Donnees.couleur("ocre_rouge_4"), 0.5))
		if t._canal():
			for c in champs.cases:
				if t.enceinte().arrose(champs.centre(c), eau):
					_dalle(st, champs.rect(c), Color(Donnees.couleur("eau_2"), 0.4))
		for k in t.neuf:
			var f: String = t.famille
			if t.neuf[k] == "porte":
				if vue.existe("porte_%s_cadre" % f):
					_trait.add_child(_porte(k, {"famille": f, "axe": Enceinte.axe_pour(k, t.existe)}, u)["noeud"])
				continue
			var bras: Array
			if t._au_sol() and not t._canal():
				bras = t.enceinte().liens(k, func(q): return t.neuf.has(q) or t.enceinte().a(q).get("famille", "") == t.famille)
			else:
				bras = t.enceinte().liens(k, t.existe).filter(func(d): return not t._porte(k + d) if t.existe(k + d) else true)
			if vue.fosses.creuse(f):
				vue.fosses.tracer(st, k, f, bras, func(q): return t.neuf.has(q) or t.existe(q), eau.has(k))
				continue
			for x in _sections(k, f, bras, u):
				if vue.existe(x[0]):
					var mi := MeshInstance3D.new()
					mi.mesh = vue.maillage(x[0])
					mi.transform = x[1]
					_trait.add_child(mi)
		vue.palir(_trait)
	_trait.add_child(_a_plat(st))


## Ce qui se marque au sol sans relief : des aplats translucides.
func _a_plat(st: SurfaceTool) -> MeshInstance3D:
	var sol := MeshInstance3D.new()
	sol.mesh = st.commit()
	if sol.mesh != null and sol.mesh.get_surface_count() > 0:
		if _mt_dalle == null:
			_mt_dalle = StandardMaterial3D.new()
			_mt_dalle.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_mt_dalle.vertex_color_use_as_albedo = true
			_mt_dalle.vertex_color_is_srgb = true
			_mt_dalle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_mt_dalle.cull_mode = BaseMaterial3D.CULL_DISABLED
		sol.material_override = _mt_dalle
		sol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sol


var _mt_dalle: StandardMaterial3D = null


func _dalle(st: SurfaceTool, r: Rect2, c: Color) -> void:
	var l := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)].map(func(q): return vue.vers3(q) + Vector3(0, 0.12, 0))
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(c)
		st.add_vertex(l[i])


## Les demi-sections de la case k, vers chacune de ses voisines, posées sur la pente du terrain.
func _sections(k: Vector2i, f: String, bras: Array, u: float, etat := 0) -> Array:
	if bras.is_empty():
		bras = [Vector2i(1, 0), Vector2i(-1, 0)]
	var res := []
	var c := Enceinte.centre_de(k)
	var o: Vector3 = vue.vers3(c)
	for d in bras:
		var nom := "bras_" + f + ("_d" if d.x != 0 and d.y != 0 and vue.existe("bras_%s_d" % f) else "")
		var v: Vector3 = vue.vers3(c + Vector2(d) * u / 2.0) - o
		var plat := Vector2(v.x, v.z)
		var x := v / plat.length()                      # la pente penche les lisses, les pieux restent droits
		var z := Vector3(-plat.y, 0, plat.x).normalized()
		var haut := Vector3.UP
		if etat > 0:                                    # les coups l'ont couché et raccourci, chaque pan à sa façon
			var g := float(absi(hash([k, d])) % 100) / 100.0
			haut = (Vector3.UP + z * (g - 0.5) * (0.35 if etat == 1 else 1.1) + plat.x * Vector3(0.03, 0, 0)).normalized() * ((0.97 if etat == 1 else 0.72) - 0.12 * g)
		res.append([nom, Transform3D(Basis(x, haut, z), o)])
	return res


func _porte(k: Vector2i, s: Dictionary, _u: float) -> Dictionary:
	var n := Node3D.new()
	var f := str(s["famille"])
	n.position = vue.vers3(Enceinte.centre_de(k))
	n.rotation.y = PI / 2.0 if s["axe"] == "cote" else 0.0
	n.add_child(vue.scene("porte_%s_cadre" % f))
	var v: Node3D = vue.scene("porte_%s_vantail" % f)
	v.position = Vector3(-1.12, 0, 0)
	n.add_child(v)
	return {"noeud": n, "vantail": v, "axe": s["axe"], "origine": vue.origine}


func _suivre_portes() -> void:
	for k in _portes:
		var s: Dictionary = vue.carte.enceinte.murs.get(k, {})
		if not s.is_empty():
			_portes[k]["vantail"].rotation.y = lerp_angle(_portes[k]["vantail"].rotation.y, deg_to_rad(98.0) * smoothstep(0.0, 1.0, float(s["u"])), 0.2)
			var etat := Enceinte.etat_de(s)              # une porte forcée pend sur ses gonds
			_portes[k]["vantail"].rotation.z = lerpf(_portes[k]["vantail"].rotation.z, [0.0, -0.05, -0.16][etat], 0.2)
			_portes[k]["vantail"].rotation.x = lerpf(_portes[k]["vantail"].rotation.x, [0.0, 0.03, 0.12][etat], 0.2)


func _oublier(famille: int, voulues: Dictionary) -> void:
	for cle in _faits.keys():
		if absi(cle.x - famille) < 1 << 22 and not voulues.has(cle):
			_faits.erase(cle)
			vue.decor.oublier(cle)


# ------------------------------------------------------------------ champs
func _cultiver() -> void:
	var ch = vue.carte.champs
	if ch == null:
		return
	var par := {}
	var ages: Array = Champs.conf()["ages"]
	var semes := _champs_d_un_bloc(ch)              # case -> [âge, culture]
	for c in ch.cases:
		semes[c] = [ch.age(c), str(ch.cases[c]["c"]) if str(ch.cases[c]["c"]) != "" else str(ch.cases[c]["av"])]
	for c in semes:
		var b := Vector2i((Vector2(c) / BLOC).floor())
		if not par.has(b):
			par[b] = []
		par[b].append(c)
	var voulues := {}
	for b in par:
		var cle: Vector2i = b + Vector2i(CHAMPS, 0)
		voulues[cle] = true
		var signe := str(vue.origine) + str(par[b].filter(func(c): return vue.pret_a(ch.centre(c))).size())
		for c in par[b]:
			signe += "%s%d%s;" % [c, semes[c][0], semes[c][1]]
		if _faits.get(cle, "") == signe:
			continue
		_faits[cle] = signe
		var quoi := {"sillons": []}
		for c in par[b]:
			var p: Vector2 = ch.centre(c)
			var o: Vector3 = vue.vers3(p)
			var x: Vector3 = (vue.vers3(p + Vector2(8, 0)) - vue.vers3(p - Vector2(8, 0)))
			var z: Vector3 = (vue.vers3(p + Vector2(0, 8)) - vue.vers3(p - Vector2(0, 8)))
			quoi["sillons"].append([Transform3D(Basis(x, Vector3.UP, z), o), 0.0])
			var a: int = semes[c][0]
			if a < 0:
				continue
			var id: String = semes[c][1]
			var nom := str(vue.conf["cultures"].get(id, "engrain_sauvage"))
			if not vue.existe(nom):
				nom = "engrain_sauvage"
			if not quoi.has(nom):
				quoi[nom] = []
			# la taille suit l'âge ; après la moisson, il ne reste qu'un chaume ras
			var t: float = 0.16 if a >= ages.size() else [0.14, 0.32, 0.6, 0.85, 1.0][mini(a, 4)]
			for i in 6:
				var h := absi(hash([c, i, "plant"]))
				var g := Vector2((i % 2 - 0.5) * 0.5 + (h % 100 - 50) * 0.003, [-0.25, 0.0, 0.25][i / 2] + (h / 100 % 100 - 50) * 0.001)
				var e := t * (0.82 + 0.36 * float(h / 10000 % 100) / 100.0)
				quoi[nom].append([Transform3D(Basis(Vector3.UP, float(h % 6283) / 1000.0).scaled(Vector3(minf(1.0, e * 1.5), e, minf(1.0, e * 1.5))), o + x * g.x + z * g.y + Vector3(0, 0.09, 0)), 0.0])
		vue.decor.poser(cle, quoi)
	_oublier(CHAMPS, voulues)


## Les champs que les voisins ont déjà semés : posés d'un bloc sur la carte, ils se montrent case par case comme les nôtres.
func _champs_d_un_bloc(ch) -> Dictionary:
	var res := {}
	if vue.carte.vivant == null:
		return res
	for o in vue.carte.vivant.noeuds:
		if not is_instance_valid(o) or not "def" in o or str(o.def.get("id", "")) != "voisin_champ":
			continue
		var h := absi(hash(Vector2i(o.position)))
		var ids: Array = Champs.conf()["cultures"].keys()
		for i in 6:
			for j in 4:
				res[ch.case_de(o.position + Vector2(-40 + i * 16, -48 + j * 16))] = [3 + (h / 7 + i / 3) % 2, ids[(h + j / 2) % ids.size()]]
	return res


# ------------------------------------------------------------------ ponts
func _enjamber() -> void:
	var vus := {}
	for o in vue.carte.places:
		if not is_instance_valid(o) or o.is_queued_for_deletion() or not o is Node2D or not "pont" in o:
			continue
		var l: Array = o.pont if not o.pont.is_empty() else o.chantier.get("pont", [])
		if l.size() < 4:
			continue
		var id: int = o.get_instance_id()
		vus[id] = true
		var part: float = 1.0 if o.chantier.is_empty() else vue.part_batie(o)
		var signe := "%s%s%.2f%s" % [l, vue.origine, part, vue.pret_a(o.position)]
		if _ponts.has(id):
			if _ponts[id]["signature"] == signe:
				continue
			_ponts[id]["noeud"].queue_free()
		_ponts[id] = {"noeud": pont(Vector2(l[0], l[1]), Vector2(l[2], l[3]), part), "signature": signe}
		add_child(_ponts[id]["noeud"])
	# le ponton du port, qui avance seul sur l'eau
	for q in vue.carte.quais if "quais" in vue.carte else []:
		var a: Vector2 = q[0]
		var b: Vector2 = q[1]
		var id := hash([a, b])
		vus[id] = true
		var signe := "%s%s" % [vue.origine, vue.pret_a(a) and vue.pret_a(b)]
		if _ponts.has(id):
			if _ponts[id]["signature"] == signe:
				continue
			_ponts[id]["noeud"].queue_free()
		_ponts[id] = {"noeud": ponton(a, b), "signature": signe}
		add_child(_ponts[id]["noeud"])
	for id in _ponts.keys():
		if not vus.has(id):
			_ponts[id]["noeud"].queue_free()
			_ponts.erase(id)


func tout_refaire() -> void:
	_t = 0.0


## Un tablier d'une rive à l'autre ; ce qui n'est pas encore bâti (au-delà de « part ») est pâle.
func pont(a: Vector2, b: Vector2, part := 1.0) -> Node3D:
	var n := Node3D.new()
	var pa: Vector3 = vue.vers3(a)
	var pb: Vector3 = vue.vers3(b)
	var d := pb - pa
	var plat := Vector2(d.x, d.z).length()
	if plat < 0.3:
		return n
	var m := maxi(1, roundi(plat))
	var z := d / plat
	var x := Vector3(z.z, 0, -z.x).normalized()
	for i in m:
		var t := (i + 0.5) / m
		var tr := vue.scene("pont_travee") as Node3D
		tr.transform = Transform3D(Basis(x, Vector3.UP, z * plat / m), pa + d * t + Vector3(0, -0.42, 0))
		n.add_child(tr)
		if t > part:
			vue.palir(tr)
		if i % 3 == 0 or i == m - 1:
			var pied := vue.scene("pont_pied") as Node3D
			pied.transform = Transform3D(Basis(x, Vector3.UP, Vector3(z.x, 0, z.z).normalized()), pa + d * t + Vector3(0, -0.42, 0))
			n.add_child(pied)
			if t > part:
				vue.palir(pied)
	return n


## Le ponton reste à plat, un peu au-dessus de l'eau, jusqu'au navire.
func ponton(a: Vector2, b: Vector2) -> Node3D:
	var n := Node3D.new()
	var pa: Vector3 = vue.vers3(a)
	var pb: Vector3 = vue.vers3(b)
	pa.y = maxf(vue.eau(b), vue.eau(a))
	pb.y = pa.y
	var m := maxi(1, roundi(pa.distance_to(pb)))
	var z := (pb - pa) / m
	for i in m:
		var tr := vue.scene("ponton") as Node3D
		tr.transform = Transform3D(Basis(Vector3(z.z, 0, -z.x).normalized(), Vector3.UP, z), pa + z * (i + 1))
		n.add_child(tr)
	return n


# ------------------------------------------------------------------ réverbères
## Six lumières suffisent : elles vont aux réverbères proches de ce qu'on regarde et s'éteignent en douceur au loin.
func _porter_la_lumiere(n: int, force: float) -> void:
	if n == 0 or force <= 0.02:
		for x in _lampes:
			x.visible = false
		return
	while _lampes.size() < 6:
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.78, 0.50)
		o.omni_range = 7.5
		o.omni_attenuation = 1.1
		o.light_specular = 0.2
		add_child(o)
		_lampes.append(o)
	var lui: Vector3 = vue.vise_vu
	var pres := _places_lampes.duplicate()
	pres.sort_custom(func(a, b): return a.distance_squared_to(lui) < b.distance_squared_to(lui))
	var loin: float = pres[6].distance_to(lui) if pres.size() > 6 else 60.0
	for i in 6:
		_lampes[i].visible = i < pres.size()
		if i < pres.size():
			_lampes[i].position = pres[i]
			_lampes[i].light_energy = 2.4 * force * smoothstep(0.0, 8.0, loin - pres[i].distance_to(lui))


func _eclairer() -> void:
	var c = vue.carte.cite.courant if vue.carte.cite != null and "courant" in vue.carte.cite else null
	var l: Array = c._reverberes.filter(func(r): return is_instance_valid(r)) if c != null else []
	var signe := str(vue.origine)
	for r in l:
		signe += "%s%s" % [r.position, vue.pret_a(r.position)]
	if _halos != null:
		_halos.visible = not l.is_empty()
		if c != null:
			_halos.material_override.set_shader_parameter("force", c._fenetres.get_shader_parameter("force"))
	_porter_la_lumiere(l.size() if c != null else 0, float(c._fenetres.get_shader_parameter("force")) if c != null else 0.0)
	if signe == _signe_lampes:
		return
	_signe_lampes = signe
	var cle := Vector2i(LAMPES, 0)
	if l.is_empty():
		vue.decor.oublier(cle)
		return
	if _halos == null:
		_halos = MultiMeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for genre in [1]:
			for k in [0, 1, 2, 0, 2, 3]:
				var q: Vector2 = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)][k]
				st.set_uv(q * 0.5 + Vector2.ONE * 0.5)
				st.set_uv2(Vector2(genre, 0))
				st.add_vertex(Vector3(q.x * 4.6, 0.14, q.y * 4.6) if genre == 0 else Vector3(q.x * 0.8, q.y * 0.8, 2.62))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = st.commit()
		_halos.multimesh = mm
		_halos.custom_aabb = AABB(Vector3(-4000, -500, -4000), Vector3(8000, 1000, 8000))
		var mt := ShaderMaterial.new()
		mt.shader = load("res://assets/shaders/relief/halo_lampe.gdshader")
		_halos.material_override = mt
		_halos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_halos)
	_halos.multimesh.instance_count = l.size()
	var places := []
	_places_lampes.clear()
	for i in l.size():
		var p: Vector3 = vue.vers3(l[i].position)
		places.append([Transform3D(Basis.IDENTITY, p), 0.0])
		_places_lampes.append(p + Vector3(0, 2.45, 0))
		_halos.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
	vue.decor.poser(cle, {"reverbere": places})


## Hauteur du tablier sous les pieds de celui qui est en p, ou -100.
func tablier(p: Vector2) -> float:
	for pt in vue.carte.ponts:
		var q := Geometry2D.get_closest_point_to_segment(p, pt[0], pt[1])
		if q.distance_to(p) < float(Pont.conf()["largeur_px"]) * 0.6:
			var t: float = pt[0].distance_to(q) / maxf(1.0, pt[0].distance_to(pt[1]))
			return lerpf(vue.hauteur(pt[0]), vue.hauteur(pt[1]), t) + 0.07
	for pt in vue.carte.quais:
		if Geometry2D.get_closest_point_to_segment(p, pt[0], pt[1]).distance_to(p) < float(Pont.conf()["largeur_px"]) * 0.6:
			return maxf(vue.eau(pt[0]), vue.eau(pt[1])) + 0.35
	return -100.0


# ------------------------------------------------------------------ le plan qu'on tient
func _suivre_placement() -> void:
	var pl: Dictionary = vue.partie.placement
	var id := ""
	if not pl.is_empty():
		var f = pl["fantome"]
		id = "%s%s%s" % [pl["recette"].get("id", ""), pl["ok"], [f.a.round(), f.b.round()] if f is Pont else ""]
	if id != _tenu_id:
		_tenu_id = id
		if _tenu:
			_tenu.queue_free()
			_tenu = null
		if id != "":
			var f = pl["fantome"]
			if f is Pont:
				_tenu = pont(f.a, f.b, 0.0)
			else:
				var def: Dictionary = Donnees.objets.get(str(pl["recette"].get("place_objet", "")), {})
				var nom: String = vue.modele_de(def, Vector2.ZERO)
				if nom != "":
					_tenu = vue.scene(nom)
					for c in vue.conf["mobiles"].get(nom, []) if vue.conf["mobiles"].has(nom) else []:      # sa roue, ses ailes
						if c.has("modele") and vue.existe(str(c["modele"])):
							var piece: Node3D = vue.scene(str(c["modele"]))
							piece.position = Vector3(c["en"][0], c["en"][1], c["en"][2])
							_tenu.add_child(piece)
				else:
					var s := Sprite3D.new()
					s.texture = f.texture if f is Sprite2D else null
					s.pixel_size = 1.0 / vue.U
					s.centered = false
					s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
					if s.texture:
						s.offset = Vector2(-s.texture.get_width() / 2.0, 0)
					s.modulate = f.modulate
					_tenu = s
			vue.palir(_tenu, not pl["ok"])
			add_child(_tenu)
	if _tenu and not pl["fantome"] is Pont:
		_tenu.position = vue.vers3(pl["pos"])
		if RoueAEau.suit(vue.carte, pl["recette"]) and pl["ok"]:      # à la hauteur qu'aura sa berge
			var c := RoueAEau.de(Donnees.objets[pl["recette"]["place_objet"]])
			_tenu.position.y = vue.moulins.niveau(c, pl["pos"], float(pl["tour"])) + float(c["sol_m"])
		_tenu.rotation.y = -float(pl.get("tour", 0.0))
