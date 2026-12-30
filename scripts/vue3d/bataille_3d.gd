extends Node3D
## La bataille en 3D (scripts/champ_de_bataille.gd dit tout, rien ne se décide ici) : au sol, l'ordre qu'on vient de donner,
## l'appel du chef et ce que voient les guetteurs ; au-dessus des gens et des murs, leurs jauges ; le brouillard de guerre ;
## les buttes, qui soulèvent vraiment le sol ; le feu du campement et des champs. Aussi le signe des maisons malades.

const HAUT := 0.32                     # au-dessus de l'herbe
const Ouvrages_ := preload("res://scripts/ouvrages.gd")
var vue: Node3D
var _sol: MeshInstance3D
var _brume: MeshInstance3D
var _ecran: Control
var _signes: RefCounted                # ce qui se montre au-dessus des têtes, et l'anneau de ce qu'on vise
var _feux: Dictionary = {}             # nœud du jeu à plat -> [flammes, lueur, fumée]
var _buttes: Array = []


func _ready() -> void:
	_sol = MeshInstance3D.new()
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.vertex_color_use_as_albedo = true
	mt.vertex_color_is_srgb = true
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.disable_fog = true
	mt.render_priority = 110
	_sol.material_override = mt
	_sol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sol)
	_brume = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_brume.mesh = q
	_brume.extra_cull_margin = 16384.0
	_brume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := ShaderMaterial.new()
	bm.shader = load("res://assets/shaders/relief/brume_de_guerre.gdshader")
	bm.render_priority = 100
	_brume.material_override = bm
	_brume.visible = false
	add_child(_brume)
	var couche := CanvasLayer.new()
	couche.layer = -50
	add_child(couche)
	_ecran = Control.new()
	_ecran.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ecran.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ecran.draw.connect(_dessiner)
	couche.add_child(_ecran)
	_signes = preload("res://scripts/vue3d/signes_3d.gd").new()
	_signes.vue = vue


func champ() -> Node:
	var c = vue.carte.cite if vue.carte != null and is_instance_valid(vue.carte) else null
	return c.diplomatie.troupe.bataille if c != null and not Etat.cite.is_empty() and c.diplomatie != null and c.diplomatie.troupe != null else null


func _process(_delta: float) -> void:
	_ecran.visible = vue.active
	if not vue.active:
		return
	var c := champ()
	_ecran.queue_redraw()
	_signes.entourer()
	_sol.mesh = null
	if c == null or c.combat == null:
		_brume.visible = false
		_soulever([])
		_bruler(null)
		return
	_soulever(c.sol.tertres)
	_tracer(c)
	_embrumer(c)
	_bruler(c)


# ------------------------------------------------------------------ les buttes
## Le sol se soulève sous elles : les morceaux qu'elles touchent se refont, et tout ce qui y pousse monte avec.
func _soulever(tertres: Array) -> void:
	if tertres == _buttes:
		return
	var touches: Array = _buttes + tertres
	_buttes = tertres.duplicate()
	var r: Array = Donnees.combat["terrain"]["tertre"]["rayon"]
	var rayon := Vector2(r[0], r[1]) * 1.25
	vue.buttes = tertres.map(func(p): return [p, rayon])
	for p in touches:
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				vue.a_refaire[vue.carte.morceau_de(p + rayon * Vector2(x, y))] = true


# ------------------------------------------------------------------ au sol
func _tracer(c: Node) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plein := false
	for g in c.regards():
		plein = true
		var pts: PackedVector2Array = g["pts"]
		var a: float = 0.20 + 0.16 * float(g["alarme"])
		for k in range(1, pts.size() - 1):          # l'éventail, en anneaux, pour qu'il épouse le terrain
			for n in 5:
				var u0 := n / 5.0
				var u1 := (n + 1) / 5.0
				var l := [pts[0].lerp(pts[k], u0), pts[0].lerp(pts[k + 1], u0), pts[0].lerp(pts[k + 1], u1), pts[0].lerp(pts[k], u1)]
				for i in [0, 1, 2, 0, 2, 3]:
					st.set_color(Color(g["teinte"], a * (1.0 - 0.75 * ([u0, u0, u1, u1][i] as float))))
					st.add_vertex(_au_sol(l[i]))
			_trait(st, pts[k], pts[k + 1], 1.6, Color(g["teinte"], 0.6))
		_rond(st, g["p"], g["dos"], 1.4, Color(g["teinte"], 0.45))
	for x in c.ronds():
		plein = true
		_rond(st, x[0], x[1], x[3] * 1.3, x[2])
	var o: Dictionary = c.ordre()
	if not o.is_empty():
		plein = true
		for r in o["rayons"]:
			_rond(st, o["p"], r, 2.2, Color(Donnees.couleur(o["couleur"]), 1.0 - float(o["age"])))
	if plein:
		_sol.mesh = st.commit()


func _au_sol(p: Vector2) -> Vector3:
	var q: Vector3 = vue.vers3_plat(p)
	q.y = maxf(vue.pied_a(p), vue.eau(p)) + HAUT
	return q


func _trait(st: SurfaceTool, a: Vector2, b: Vector2, large: float, c: Color) -> void:
	var n := (b - a).orthogonal().normalized() * large * 0.5
	var l := [a - n, b - n, b + n, a + n]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(c)
		st.add_vertex(_au_sol(l[i]))


func _rond(st: SurfaceTool, p: Vector2, r: float, large: float, c: Color) -> void:
	var n := clampi(int(r * 0.7), 24, 72)
	var avant := p + Vector2(r, 0)
	for i in range(1, n + 1):
		var la := p + Vector2.from_angle(TAU * i / n) * r
		_trait(st, avant, la, large, c)
		avant = la


# ------------------------------------------------------------------ à l'écran
func _dessiner() -> void:
	_signes.dessiner(_ecran)
	var cite = vue.carte.cite if vue.carte != null and is_instance_valid(vue.carte) else null
	if cite == null or Etat.cite.is_empty():
		return
	var f: Node = cite.perils.feux
	for m in f._malades if f != null else []:
		_signe(m, f)
	var c := champ()
	if c == null or c.combat == null:
		return
	for j in c.jauges():
		_jauge(j)
	for g in c.regards():
		if float(g["alarme"]) > 0.02:
			_jauge([g["p"], 44.0, g["alarme"], 20.0, ""])
	var r: Rect2 = c.ouvrages.cadre(c.combat)
	if r.has_area():
		for q in Ouvrages_.coins(vue.carte.rect_ecran(r), 9.0):
			_ecran.draw_polyline(q, Donnees.couleur("fruit_2"), 2.0, true)
	var o: Dictionary = c.ordre()
	if not o.is_empty() and o["icone"] != "" and _devant(o["p"]):
		var e := _grandeur(o["p"])
		_ecran.draw_texture_rect(Donnees.texture(o["icone"]), Rect2(vue.vers_ecran(o["p"], 26.0 + 6.0 * float(o["age"])) - Vector2(8, 8) * e, Vector2(16, 16) * e), false, Color(1, 1, 1, minf(1.0, 2.0 - 2.0 * float(o["age"]))))


func _devant(p: Vector2) -> bool:
	return not vue.camera.is_position_behind(vue.vers3(p, 1.0))


## Combien de pixels vaut une unité du monde, là-bas : ce qui est loin a une petite jauge, jamais illisible.
func _grandeur(p: Vector2) -> float:
	return clampf(vue.vers_ecran(p, 16.0).distance_to(vue.vers_ecran(p)) / 16.0, 0.9, 2.2)


func _jauge(j: Array) -> void:
	if not _devant(j[0]):
		return
	var e := _grandeur(j[0])
	var t := Vector2(float(j[3]), 3.4) * e
	var p: Vector2 = vue.vers_ecran(j[0], float(j[1])) - Vector2(t.x / 2.0, t.y)
	if not _ecran.get_rect().grow(40.0).has_point(p):
		return
	_ecran.draw_style_box(_boite(Color(Donnees.couleur("nuit_1"), 0.88), t.y / 2.0), Rect2(p - Vector2(1.5, 1.5), t + Vector2(3, 3)))
	var u := clampf(float(j[2]), 0.0, 1.0)
	_ecran.draw_style_box(_boite(Donnees.couleur(j[4] if j[4] != "" else Ouvrages_.couleur_de(u)), t.y / 2.0), Rect2(p, Vector2(maxf(t.y, t.x * u), t.y)))


var _boites: Dictionary = {}


func _boite(c: Color, r: float) -> StyleBoxFlat:
	var cle := [c, ceili(r)]
	if not _boites.has(cle):
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.set_corner_radius_all(ceili(r) + 1)
		s.anti_aliasing = true
		_boites[cle] = s
	return _boites[cle]


func _signe(m: Array, f: Node) -> void:
	if not _devant(m[0]):
		return
	var e := _grandeur(m[0])
	var c: Vector2 = vue.vers_ecran(m[0], float(m[1])) + Vector2(0, sin(f._temps * 2.0 + m[0].x) * 1.5 * e)
	_ecran.draw_circle(c, 13.0 * e, Donnees.couleur("brun_1"), true, -1.0, true)
	_ecran.draw_circle(c, 11.8 * e, Donnees.couleur("sable_3"), true, -1.0, true)
	_ecran.draw_texture_rect(Donnees.texture(str(f.perils.decl("maladie")["dessin"]["signe"])), Rect2(c - Vector2(9, 10) * e, Vector2(18, 18) * e), false)


# ------------------------------------------------------------------ le brouillard
func _embrumer(c: Node) -> void:
	var v: Node = c._voile
	_brume.visible = v.visible and v.force > 0.0
	if not _brume.visible:
		return
	var m: ShaderMaterial = _brume.material_override
	for nom in ["vu_avant", "vu_apres", "connu_avant", "connu_apres", "zone", "mele", "force"]:
		m.set_shader_parameter(nom, v._mat_rideau.get_shader_parameter(nom))
	m.set_shader_parameter("origine", vue.origine)
	var b: Dictionary = Donnees.combat["brouillard"]
	m.set_shader_parameter("noir", minf(0.97, float(b["noir"])))
	m.set_shader_parameter("pale", float(b["pale"]))
	m.set_shader_parameter("ombre", Donnees.couleur(str(b["teintes"]["ombre"])))
	m.set_shader_parameter("nappe", Donnees.couleur(str(b["teintes"]["nappe"])))


# ------------------------------------------------------------------ les feux
## Le foyer du campement et les champs qu'on brûle : une flamme pour chacune de celles du jeu à plat. Un toit qui brûle
## passe par incendie_3d.gd, comme tout bâtiment.
func _bruler(c: Node) -> void:
	var la := {}
	if c != null:
		for n in c._camp._pieces:
			if is_instance_valid(n) and not n is Sprite2D and n.get_child_count() > 0 and n.get_child(0) is AnimatedSprite2D:
				la[n] = true
		for f in c.combat.b["feux"]:
			var n = c._brasiers.get(int(f["k"]))
			if f["champ"] and is_instance_valid(n):
				la[n] = false
	for n in _feux.keys():
		if not is_instance_valid(n) or not la.has(n):
			_feux[n].queue_free()
			_feux.erase(n)
	for n in la:
		if not _feux.has(n):
			_feux[n] = _allumer(n, la[n])
		var e: Node3D = _feux[n]
		e.position = vue.vers3(n.position)
		var fort := 0.0
		for q in e.get_meta("flammes"):
			var s: AnimatedSprite2D = q[1]
			var a: float = s.modulate.a * n.modulate.a
			fort += a / e.get_meta("flammes").size()
			q[0].visible = a > 0.03
			q[0].scale = q[2] * maxf(0.05, a) * s.scale.x
		var l: OmniLight3D = e.get_meta("lueur")
		l.light_energy = fort * (1.6 + 0.9 * vue.nuit) * (1.0 + 0.10 * sin(vue.horloge * 11.0) + 0.07 * sin(vue.horloge * 23.0))
		if e.has_meta("fumee"):
			e.get_meta("fumee").emitting = fort > 0.15


func _allumer(n: Node2D, foyer: bool) -> Node3D:
	var e := Node3D.new()
	add_child(e)
	if foyer:
		e.add_child(vue.scene("feu_tribu"))
	var l: Array = []
	var liste := n.get_children().filter(func(s): return s is AnimatedSprite2D)
	for i in liste.size():
		for k in 3 if foyer else 2:
			var m := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.center_offset = Vector3(0, 0.5, 0)
			m.mesh = qm
			var fm: ShaderMaterial = vue.matiere("flamme").duplicate()
			fm.set_shader_parameter("graine", i * 2.3 + k * 3.7)
			fm.set_shader_parameter("force", 0.8)
			m.material_override = fm
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var p: Vector2 = liste[i].position / vue.U
			m.position = Vector3(p.x + [0.0, 0.16, -0.12][k], 0.08, p.y + [0.0, 0.12, -0.08][k])
			if not foyer:
				m.position.y = vue.hauteur(n.position + liste[i].position) - vue.hauteur(n.position) + 0.05
			e.add_child(m)
			l.append([m, liste[i], Vector3(0.95, 1.25, 1.0) * [1.0, 0.72, 0.6][k] * (1.0 if foyer else [1.25, 0.85, 1.0][i % 3])])
	e.set_meta("flammes", l)
	var o := OmniLight3D.new()
	o.light_color = Color("ff9440")
	o.omni_range = 9.0 if foyer else 13.0
	o.position = Vector3(0, 0.9 if foyer else 1.6, 0)
	e.add_child(o)
	e.set_meta("lueur", o)
	if not foyer:
		var f: CPUParticles3D = vue.effets.bouffees("incendie", 26, 2.2)
		f.position.y = 0.9
		e.add_child(f)
		e.set_meta("fumee", f)
	return e


## Là où il y a des combattants à voir : un point par petit groupe, pour que les arbres s'écartent au-dessus d'eux.
func a_montrer() -> PackedVector3Array:
	var c := champ()
	var l := PackedVector3Array()
	if c == null or c.combat == null:
		return l
	var vus := {}
	for h in c.combat.b["hommes"]:
		var p := Vector2(float(h["x"]), float(h["y"]))
		var k := Vector2i((p / 40.0).floor())
		if not vus.has(k) and (int(h["c"]) == 0 or c.combat.visible(h)):
			vus[k] = true
			l.append(vue.vers3(p))
	return l
