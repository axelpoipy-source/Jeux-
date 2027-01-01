extends Node3D
## Un étage d'un grand bâtiment, en relief : ses murs (piece_<plan>.glb), ses meubles (mob_<sorte>.glb) fondus en un seul
## maillage par matière pour que le téléphone n'ait que trois ou quatre choses à dessiner, ses roues qui tournent, ses lampes.
## Plans : data/carte/plans_interieurs.json ; modèles : outils/modeles3d/grands_interieurs.py et mobilier.py.

static var _faits: Dictionary = {}     # plan -> {"mesh", "tourne"}
static var _en_cours: Dictionary = {}  # plan -> {"k", "outils": {matière: SurfaceTool}, "tourne"}
const LAMPES := 4

var vue: Node3D
var nom := ""
var plan: Dictionary = {}
var _roues: Array = []
var _lampes: Array = []
var _force := 1.0


static func conf() -> Dictionary:
	return Donnees.plans_interieurs


## Assemble les meubles de ce plan, un peu à chaque appel ; vrai quand c'est fait.
static func preparer(v: Node3D, n: String, ms := 1e9) -> bool:
	if _faits.has(n):
		return true
	var p: Dictionary = conf()["plans"][n]
	var t0 := Time.get_ticks_usec()
	if not _en_cours.has(n):
		_en_cours[n] = {"k": 0, "outils": {}, "tourne": []}
	var e: Dictionary = _en_cours[n]
	var l: Array = p["mob"]
	var u := float(v.U)
	while e["k"] < l.size():
		var m: Array = l[e["k"]]
		e["k"] += 1
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(float(m[3]))), Vector3(float(m[1]) / u, 0.0, float(m[2]) / u))
		if conf()["meubles"][m[0]].has("tourne"):
			e["tourne"].append([m[0], t])
			continue
		var me: Mesh = v.maillage("mob_" + str(m[0]))
		for s in me.get_surface_count():
			var mat := me.surface_get_material(s)
			if not e["outils"].has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				e["outils"][mat] = st
			e["outils"][mat].append_from(me, s, t)
		if (Time.get_ticks_usec() - t0) / 1000.0 > ms:
			return false
	var r: ArrayMesh = null
	for mat in e["outils"]:
		r = e["outils"][mat].commit(r)
		r.surface_set_material(r.get_surface_count() - 1, mat)
	_faits[n] = {"mesh": r, "tourne": e["tourne"]}
	_en_cours.erase(n)
	return true


## Les murs ne portent pas d'ombre : la clarté traverse le plafond qu'on ne voit pas, et le téléphone dessine deux fois moins.
func _sans_ombre(n: Node3D) -> Node3D:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is MeshInstance3D:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func batir(v: Node3D, n: String, p: Dictionary) -> void:
	vue = v
	nom = n
	plan = p
	preparer(vue, n)
	add_child(_sans_ombre(vue.scene("piece_" + n)))
	var f: Dictionary = _faits[n]
	if f["mesh"] != null:
		var mi := MeshInstance3D.new()
		mi.name = "Meubles"
		mi.mesh = f["mesh"]
		add_child(mi)
	for q in f["tourne"]:
		var k: Array = conf()["meubles"][q[0]]["tourne"]
		var mi := MeshInstance3D.new()
		var me: Mesh = vue.maillage("mob_" + str(q[0]))
		mi.mesh = me
		var axe := Node3D.new()                    # il tourne autour de son axe, pas de son pied
		axe.transform = q[1] * Transform3D(Basis(), Vector3(0, float(k[3]), 0))
		mi.position = Vector3(0, -float(k[3]), 0)
		var pivot := Node3D.new()
		pivot.add_child(mi)
		axe.add_child(pivot)
		add_child(axe)
		_roues.append([pivot, Vector3(k[0], k[1], k[2]), deg_to_rad(float(k[4]))])
	if plan.has("escalier"):
		var e: Array = plan["escalier"]
		var h := float(conf()["niveau_m"])
		for y in ([0.0] if int(e[2]) == 1 else []) + ([-h] if int(e[3]) == 1 else []):
			var s: Node3D = vue.scene("escalier_" + str(plan["marches"]))
			s.position = Vector3(float(e[0]) / vue.U, y, float(e[1]) / vue.U)
			add_child(_sans_ombre(s))
	for k in mini(LAMPES, plan.get("lampes", []).size()):
		var l := OmniLight3D.new()
		l.light_color = Color(str(plan.get("teinte_lampe", "ffdcae")))
		l.omni_range = 6.5
		l.omni_attenuation = 1.1
		l.light_energy = 0.0
		l.set_meta("place", -1)
		add_child(l)
		_lampes.append(l)


## jour : 0 en plein jour, 1 la nuit ; les lampes les plus proches du personnage éclairent, les autres se taisent en douceur.
func suivre(delta: float, heros: Vector3, nuit: float) -> void:
	for r in _roues:
		r[0].rotate(r[1], r[2] * delta)
	var c: Dictionary = vue.conf["interieur"]
	_force = lerpf(float(c["lampe_force"][0]), float(c["lampe_force"][1]), nuit) * (nuit if plan.get("plein_air", false) else 1.0)
	var l: Array = plan.get("lampes", [])
	if _lampes.is_empty():
		return
	var ici := Vector2(heros.x - position.x, heros.z - position.z)
	var rangs := range(l.size())
	var d := func(k: int) -> float: return ici.distance_squared_to(Vector2(l[k][0], l[k][1]) / vue.U)
	rangs.sort_custom(func(a, b): return d.call(a) < d.call(b))
	var voulues: Array = rangs.slice(0, _lampes.size())
	var tenues: Array = _lampes.map(func(x): return x.get_meta("place"))
	for o in _lampes:
		var k: int = o.get_meta("place")
		if not k in voulues:
			o.light_energy = move_toward(o.light_energy, 0.0, delta * _force * 4.0)
			if o.light_energy > 0.01 and k >= 0:
				continue
			var libre: Array = voulues.filter(func(q): return not q in tenues)
			if libre.is_empty():
				continue
			k = libre[0]
			tenues.append(k)
			o.set_meta("place", k)
			o.position = Vector3(float(l[k][0]) / vue.U, 2.35, float(l[k][1]) / vue.U)
		o.light_energy = move_toward(o.light_energy, _force, delta * _force * 3.0 + 0.001)


## À l'ouverture, pas d'attente : les lampes sont déjà allumées.
func allumer(heros: Vector3, nuit: float) -> void:
	for i in 2:
		suivre(10.0, heros, nuit)
