extends Node3D
## Un morceau de la carte en 3D : son sol, son eau, son herbe et son décor immobile. Tout vient des données du
## générateur (scripts/generateur_carte.gd) ; le travail se partage entre les images (scripts/souffle.gd).

var FIN := 2                       # sommets du sol par case (4 sous terre)
var vue: Node3D
var m: Vector2i
var donnees: Dictionary
var n := 24
var hauts := PackedFloat32Array()  # hauteur du sol, FIN sommets par case, n * FIN + 1 de côté
var niveaux := PackedFloat32Array()
var pret := false
var signature := ""
var _decor: Array = []
var _herbe: Array = []
var sous_terre := false


func batir(v: Node3D, ou: Vector2i, d: Dictionary) -> void:
	vue = v
	m = ou
	donnees = d
	n = vue.carte.n
	var cote: int = d["cote"]
	var alt := PackedFloat32Array()
	alt.resize(cote * cote)
	var u: float = vue.carte.case_u
	for j in cote:
		for i in cote:
			alt[j * cote + i] = vue.altitude((d["i0"] + i) * u, (d["j0"] + j) * u)
		if Souffle.trop():
			await Souffle.pause()
	var q := n * FIN + 1
	hauts.resize(q * q)
	niveaux.resize(q * q)
	_falaises.resize(q * q)
	var eau_y := PackedFloat32Array()
	eau_y.resize(q * q)
	var niv: PackedFloat32Array = d["niveau"]
	var fonds: PackedFloat32Array = d["fond"]
	var rl: Dictionary = vue.conf["relief"]
	_trous = vue.mines.trous(m, d)
	var assises: Array = vue.moulins.assises(m)
	var terrasses: Array = vue.moulins.terrasses(m)
	_remue.resize(q * q if not _trous.is_empty() else 0)
	for j in q:
		if Souffle.trop():
			await Souffle.pause()
		for i in q:
			var gx := 1.0 + float(i) / FIN
			var gy := 1.0 + float(j) / FIN
			var k := int(gy) * cote + int(gx)
			var a := gx - int(gx)
			var b := gy - int(gy)
			var nv := lerpf(lerpf(niv[k], niv[k + 1], a), lerpf(niv[k + cote], niv[k + cote + 1], a), b)
			var fd := lerpf(lerpf(fonds[k], fonds[k + 1], a), lerpf(fonds[k + cote], fonds[k + cote + 1], a), b)
			var base: float = vue.relief(lerpf(lerpf(alt[k], alt[k + 1], a), lerpf(alt[k + cote], alt[k + cote + 1], a), b))
			var x: float = (m.x * n + float(i) / FIN) * u
			var y: float = (m.y * n + float(j) / FIN) * u
			var h: float = base + vue.bosse(x, y) * float(rl["bosses_m"]) * smoothstep(0.0, 2.0, -nv)
			h -= float(rl["berge_m"]) * smoothstep(-1.3, 0.0, nv)
			if nv > 0.0:
				h -= minf(nv, 1.5) / 1.5 * lerpf(float(rl["gue_m"]), float(rl["creux_m"]), smoothstep(0.15, 0.8, fd))
			if nv < 0.0:
				var mo: Vector3 = vue.monts(x, y)
				h += mo.x
				_falaises[j * q + i] = mo.y + mo.z * 0.5
			if not terrasses.is_empty():
				h = vue.moulins.terrasser(terrasses, Vector2(x, y), h)
			if not vue.buttes.is_empty():
				h += vue.butte(Vector2(x, y))
			if not _trous.is_empty():
				var c: Vector3 = vue.mines.creux(_trous, Vector2(x, y))
				h -= c.x
				_remue[j * q + i] = c
			if not assises.is_empty():
				h = vue.moulins.sol(assises, Vector2(x, y), h)
			hauts[j * q + i] = h
			niveaux[j * q + i] = nv
			eau_y[j * q + i] = base - float(rl["berge_m"])
	_eau_y = eau_y
	await _sol(q)
	await _eau(q, eau_y)
	pret = true
	position = vue.vers3_plat(Vector2(m) * n * u)
	visible = true


var _eau_y := PackedFloat32Array()
var _falaises := PackedFloat32Array()   # 1 sur une falaise, moins sur l'éboulis de son pied
var _trous: Array = []                # fosses de mine de ce morceau (scripts/vue3d/mines_3d.gd)
var _remue := PackedVector3Array()    # ce qu'on y a creusé : mètres, terre à nu, paroi


func eau(p: Vector2) -> float:
	return _lire(_eau_y, p)


## À combien de cases on est de la rive (positif : dans l'eau).
func niveau(p: Vector2) -> float:
	return _lire(niveaux, p)


func hauteur(p: Vector2) -> float:          # p : unités du monde, dans ce morceau
	return _lire(hauts, p) - creux(p, vue.fosses.autour(p)).x if creusable else _lire(hauts, p)


## Le sol tel qu'il était avant qu'on y creuse un fossé ou un canal.
func plein(p: Vector2) -> float:
	return _lire(hauts, p)


func herbe_a(p: Vector2) -> float:
	var q := n * FIN + 1
	var g: Vector2 = (p / vue.carte.case_u - Vector2(m) * n) * FIN
	var k := clampi(roundi(g.y), 0, q - 1) * q + clampi(roundi(g.x), 0, q - 1)
	return _sol_u[k].x if k < _sol_u.size() else 1.0


func _lire(l: PackedFloat32Array, p: Vector2) -> float:
	var q := n * FIN + 1
	var g: Vector2 = (p / vue.carte.case_u - Vector2(m) * n) * FIN
	var i := clampi(int(g.x), 0, q - 2)
	var j := clampi(int(g.y), 0, q - 2)
	var a := clampf(g.x - i, 0.0, 1.0)
	var b := clampf(g.y - j, 0.0, 1.0)
	var k := j * q + i
	return lerpf(lerpf(l[k], l[k + 1], a), lerpf(l[k + q], l[k + q + 1], a), b)


## 1 en pays chaud, où il ne neige jamais ; un dégradé à la frontière.
func _chaleur(gx: float, gy: float) -> float:
	var cote: int = donnees["cote"]
	var bi: Array = donnees["biomes"]
	var k := int(gy + 1.0) * cote + int(gx + 1.0)
	var a := gx - int(gx)
	var b := gy - int(gy)
	var c := func(x: int) -> float: return 1.0 if vue.carte._pays_chaud(bi[x]) else 0.0
	if bi[k] == bi[k + 1] and bi[k] == bi[k + cote] and bi[k] == bi[k + cote + 1]:
		return c.call(k)
	return lerpf(lerpf(c.call(k), c.call(k + 1), a), lerpf(c.call(k + cote), c.call(k + cote + 1), a), b)


## Matière du sol au point (gx, gy) de la grille du morceau, en cases : la frontière de deux terrains ondule.
func _matiere(gx: float, gy: float, x: float, y: float) -> Array:
	var cote: int = donnees["cote"]
	var ter: PackedByteArray = donnees["terrains"]
	var dx: float = vue.trouble(x, y) * 0.75
	var dy: float = vue.trouble(y + 911.0, x - 377.0) * 0.75
	var fx := clampf(gx + 1.0 + dx, 0.0, cote - 1.01)
	var fy := clampf(gy + 1.0 + dy, 0.0, cote - 1.01)
	var k := int(fy) * cote + int(fx)
	var a := smoothstep(0.25, 0.75, fx - int(fx))
	var b := smoothstep(0.25, 0.75, fy - int(fy))
	var s: Array = vue.sols
	var c: Color = s[ter[k]][0].lerp(s[ter[k + 1]][0], a).lerp(s[ter[k + cote]][0].lerp(s[ter[k + cote + 1]][0], a), b)
	var h: float = lerpf(lerpf(s[ter[k]][1], s[ter[k + 1]][1], a), lerpf(s[ter[k + cote]][1], s[ter[k + cote + 1]][1], a), b)
	return [c, h]


var _roches: Dictionary = {}
## La couleur de la roche, selon le socle du pays : calcaire, granite, grès, basalte (data/vue3d.json « roche_du_pays ») ;
## d'un pays à l'autre, elle change en une dizaine de mètres.
func _roche_du_pays(gx: float, gy: float) -> Color:
	if sous_terre:
		return vue.sols[vue.rang_roche][0]
	var g := (Vector2(m) * n + Vector2(gx, gy)) / 6.0
	var c := Vector2i(g.floor())
	var f := g - Vector2(c)
	return _roche_en(c).lerp(_roche_en(c + Vector2i(1, 0)), f.x).lerp(_roche_en(c + Vector2i(0, 1)).lerp(_roche_en(c + Vector2i(1, 1)), f.x), f.y)


func _roche_en(c: Vector2i) -> Color:
	if not _roches.has(c):
		var l: Dictionary = vue.conf["roche_du_pays"]
		var s := Color(0, 0, 0)
		for v in [Vector2i(-3, -3), Vector2i(3, -3), Vector2i(-3, 3), Vector2i(3, 3)]:
			var q: Vector2i = c * 6 + v
			var nom: String = vue.carte.gen.socle_a(q.x, q.y, vue.carte.biome_a(Vector2(q) * vue.carte.case_u))
			s += (Color(str(l[nom])) if l.has(nom) else vue.sols[vue.rang_roche][0]) * 0.25
		_roches[c] = Color(s, 1.0)
	return _roches[c]


func _sol(q: int) -> void:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var us := PackedVector2Array()
	vs.resize(q * q)
	ns.resize(q * q)
	cs.resize(q * q)
	us.resize(q * q)
	var u: float = vue.carte.case_u
	var pas := 1.0 / FIN
	for j in q:
		if Souffle.trop():
			await Souffle.pause()
		for i in q:
			var k := j * q + i
			vs[k] = Vector3(i * pas, hauts[k], j * pas)
			var gx := hauts[k + (1 if i < q - 1 else 0)] - hauts[k - (1 if i > 0 else 0)]
			var gy := hauts[k + (q if j < q - 1 else 0)] - hauts[k - (q if j > 0 else 0)]
			ns[k] = Vector3(-gx / pas / (2.0 if i > 0 and i < q - 1 else 1.0), 1.0, -gy / pas / (2.0 if j > 0 and j < q - 1 else 1.0)).normalized()
			var mt := _matiere(i * pas, j * pas, (m.x * n + i * pas) * u, (m.y * n + j * pas) * u)
			var c: Color = mt[0]
			var raide := smoothstep(0.25, 0.55, 1.0 - ns[k].y)      # une pente trop raide montre la roche
			var greve := smoothstep(-0.9, 0.15, niveaux[k])
			raide *= 1.0 - smoothstep(0.2, 0.6, greve)
			if raide > 0.01:
				c = c.lerp(_roche_du_pays(i * pas, j * pas), raide)
			if not _trous.is_empty() and _remue[k].y > 0.0:
				c = c.lerp(vue.mines.teinte(_trous, Vector2((m.x * n + i * pas) * u, (m.y * n + j * pas) * u), _remue[k]), _remue[k].y)
				mt[1] *= 1.0 - _remue[k].y
				raide = 0.0
			c.a = greve
			cs[k] = c
			us[k] = Vector2(mt[1] * (1.0 - raide) * (1.0 - smoothstep(-1.0, -0.35, niveaux[k])), _chaleur(i * pas, j * pas))
	var idx := PackedInt32Array()
	idx.resize((q - 1) * (q - 1) * 6)
	var w := 0
	for j in q - 1:
		for i in q - 1:
			var k := j * q + i
			for e in [k, k + 1, k + q, k + 1, k + q + 1, k + q]:
				idx[w] = e
				w += 1
	_sol_c = cs
	_sol_u = us
	_sol_n = ns
	_ajouter(vs, ns, cs, us, idx, "sol_monde", true)
	creusable = true
	if Souffle.trop():
		await Souffle.pause()
	vue.fosses.relire()
	creuser()


# ------------------------------------------------------------------ fossés et canaux (scripts/vue3d/fosses_3d.gd)
var creusable := false                 # un sol de plein air, déjà posé
var canal: MeshInstance3D = null       # l'eau et les margelles de ce morceau
var _entame := false


## Ce qu'un fossé ôte ici (fosses_3d.creux_de) ; tout au bord de l'eau, la terre rejetée n'y fait pas de langue.
func creux(p: Vector2, pres: Array) -> Vector4:
	if pres.is_empty():
		return Vector4.ZERO
	var x: Vector4 = vue.fosses.creux_de(pres, p)
	return x * (1.0 - smoothstep(-1.5, -0.5, _lire(niveaux, p))) if x.x <= 0.0 else x


## Ouvre le sol là où passe un fossé ou un canal : ces carrés-là se redécoupent plus fin, les autres ne changent pas.
func creuser() -> void:
	if not creusable:
		return
	var q := n * FIN + 1
	var u: float = vue.carte.case_u
	var pas := u / FIN
	var coin := Vector2(m) * n * u
	var f: Node3D = vue.fosses
	var ouverts := {}
	var r: float = (f.portee() * 16.0 + pas + Enceinte.pas()) / pas
	for k in f._segs:
		var c := (Enceinte.centre_de(k) - coin) / pas
		if c.x < -r or c.y < -r or c.x > q + r or c.y > q + r:
			continue
		for s in f._segs[k]["l"]:
			var cadre := Rect2(s[0], Vector2.ZERO).expand(s[1]).grow(f.portee() * 16.0)
			var a := ((cadre.position - coin) / pas).floor().clamp(Vector2.ZERO, Vector2.ONE * (q - 1))
			var b := ((cadre.end - coin) / pas).ceil().clamp(Vector2.ZERO, Vector2.ONE * (q - 1))
			for j in range(int(a.y), int(b.y)):
				for i in range(int(a.x), int(b.x)):
					ouverts[j * q + i] = true
	if ouverts.is_empty() and not _entame:
		return
	_entame = not ouverts.is_empty()
	var l := ((get_child(0) as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)
	var vs: PackedVector3Array = l[Mesh.ARRAY_VERTEX].slice(0, q * q)
	var ns := _sol_n.duplicate()
	var cs := _sol_c.duplicate()
	var us := _sol_u.duplicate()
	var idx := PackedInt32Array()
	for j in q - 1:
		for i in q - 1:
			var k := j * q + i
			if not ouverts.has(k):
				idx.append_array([k, k + 1, k + q, k + 1, k + q + 1, k + q])
	var sub: int = f.SUB
	_fins = PackedVector3Array()
	for k in ouverts:
		var i: int = k % q
		var j: int = k / q
		var d0 := vs.size()
		var pres: Array = f._autour(Enceinte.case_de(coin + Vector2(i + 0.5, j + 0.5) * pas))
		for b in sub + 1:
			for a in sub + 1:
				var ta := float(a) / sub
				var tb := float(b) / sub
				var p := coin + Vector2(i + ta, j + tb) * pas
				var h := lerpf(lerpf(hauts[k], hauts[k + 1], ta), lerpf(hauts[k + q], hauts[k + q + 1], ta), tb)
				var nn := _sol_n[k].lerp(_sol_n[k + 1], ta).lerp(_sol_n[k + q].lerp(_sol_n[k + q + 1], ta), tb)
				var c := _sol_c[k].lerp(_sol_c[k + 1], ta).lerp(_sol_c[k + q].lerp(_sol_c[k + q + 1], ta), tb)
				var w := _sol_u[k].lerp(_sol_u[k + 1], ta).lerp(_sol_u[k + q].lerp(_sol_u[k + q + 1], ta), tb)
				var x := creux(p, pres)
				if x.y > 0.0 or x.x != 0.0:
					h -= x.x
					nn = Vector3(nn.x / maxf(nn.y, 0.2) + x.z, 1.0, nn.z / maxf(nn.y, 0.2) + x.w)
					var t: Color = f.teinte(pres, p, x.x)
					c = Color(c.lerp(t, x.y), c.a * (1.0 - x.y))
					w.x = lerpf(w.x, -1.0, x.y)        # sous zéro : de la terre qu'on vient d'ouvrir (sol_monde.gdshader)
				vs.append(Vector3(float(i + ta) / FIN, h, float(j + tb) / FIN))
				ns.append(nn.normalized())
				cs.append(c)
				us.append(w)
				_fins.append(Vector3(k, ta, tb))
		for b in sub:
			for a in sub:
				var e := d0 + b * (sub + 1) + a
				idx.append_array([e, e + 1, e + sub + 1, e + 1, e + sub + 2, e + sub + 1])
	var neuf := []
	neuf.resize(Mesh.ARRAY_MAX)
	neuf[Mesh.ARRAY_VERTEX] = vs
	neuf[Mesh.ARRAY_NORMAL] = ns
	neuf[Mesh.ARRAY_COLOR] = cs
	neuf[Mesh.ARRAY_TEX_UV] = us
	if not _nu.is_empty():
		neuf[Mesh.ARRAY_TEX_UV2] = _nu_partout()
	neuf[Mesh.ARRAY_INDEX] = idx
	_poser_le_sol(neuf)
	if canal != null:
		canal.queue_free()
		canal = null
	var me: ArrayMesh = f.canaux(self, m)
	if me != null:
		canal = MeshInstance3D.new()
		canal.mesh = me
		add_child(canal)


var _fins := PackedVector3Array()      # ce qui s'est ajouté au sol : son carré, et où il y est


func _nu_partout() -> PackedVector2Array:
	var q := n * FIN + 1
	var l := _nu.duplicate()
	for e in _fins:
		var k := int(e.x)
		l.append(_nu[k].lerp(_nu[k + 1], e.y).lerp(_nu[k + q].lerp(_nu[k + q + 1], e.y), e.z))
	return l


func _poser_le_sol(l: Array) -> void:
	var mi := get_child(0) as MeshInstance3D
	var neuf := ArrayMesh.new()
	neuf.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l)
	neuf.surface_set_material(0, mi.mesh.surface_get_material(0))
	mi.mesh = neuf


var _sol_c: PackedColorArray
var _sol_u: PackedVector2Array
var _sol_n: PackedVector3Array
var _nu := PackedVector2Array()        # en chaque sommet, à combien de mètres on est du bord d'un chemin de terre, de pavés (positif : dessus)
var chemins := 0                       # ce qui est déjà peint (scripts/vue3d/chemins_3d.gd)
var a_reherber := false
var connus: Dictionary = {}              # choses pleines déjà vues ici : l'herbe ne se refait que pour une nouvelle


## Peint les chemins dans le sol. points : (x, y, rayon) en unités du monde ; rayon négatif : des pavés ;
## sous -1000, du goudron (le rayon en plus), noté x = -3 : il l'emporte sur la terre et les pavés qu'il recouvre.
func battre(points: PackedVector3Array) -> void:
	var q := n * FIN + 1
	_nu.resize(q * q)
	_nu.fill(Vector2(-1, -1))
	var goudron := {}
	var u: float = vue.carte.case_u
	var pas := u / FIN
	var o := Vector2(m) * n * u
	for e in points:
		var r := fmod(absf(e.z), 1000.0)
		var g := Vector2(e.x, e.y) - o
		var a := ((g - Vector2.ONE * (r + 16.0)) / pas).ceil().clamp(Vector2.ZERO, Vector2.ONE * (q - 1))
		var b := ((g + Vector2.ONE * (r + 16.0)) / pas).floor().clamp(-Vector2.ONE, Vector2.ONE * (q - 1))
		for j in range(int(a.y), int(b.y) + 1):
			for i in range(int(a.x), int(b.x) + 1):
				var d: float = (r - g.distance_to(Vector2(i, j) * pas)) / u
				var k := j * q + i
				if e.z < -1000.0:
					goudron[k] = maxf(goudron.get(k, -1.0), d)
				elif e.z < 0.0:
					_nu[k].y = maxf(_nu[k].y, d)
				else:
					_nu[k].x = maxf(_nu[k].x, d)
	for k in goudron:
		_nu[k] = Vector2(-3.0, goudron[k])
	var me: ArrayMesh = (get_child(0) as MeshInstance3D).mesh
	var l := me.surface_get_arrays(0)
	l[Mesh.ARRAY_TEX_UV2] = _nu_partout()
	_poser_le_sol(l)
	a_reherber = not _herbe.is_empty()
	tapisse = false


## La distance au bord du chemin en g (cases du morceau) : l'herbe ne pousse pas dessus.
func _foule(g: Vector2) -> float:
	if _nu.is_empty():
		return -1.0
	var q := n * FIN + 1
	var i := mini(int(g.x * FIN), q - 2)
	var j := mini(int(g.y * FIN), q - 2)
	var a := g.x * FIN - i
	var b := g.y * FIN - j
	var k := j * q + i
	var v := _nu[k].lerp(_nu[k + 1], a).lerp(_nu[k + q].lerp(_nu[k + q + 1], a), b)
	return maxf(v.x, v.y)


func _eau(q: int, eau_y: PackedFloat32Array) -> void:
	var idx := PackedInt32Array()
	for j in q - 1:
		for i in q - 1:
			var k := j * q + i
			if maxf(maxf(niveaux[k], niveaux[k + 1]), maxf(niveaux[k + q], niveaux[k + q + 1])) > -0.8 and (_remue.is_empty() or maxf(maxf(_remue[k].x, _remue[k + 1].x), maxf(_remue[k + q].x, _remue[k + q + 1].x)) <= 0.0):      # l'eau d'à côté n'entre pas dans une fosse
				idx.append_array(PackedInt32Array([k, k + 1, k + q, k + 1, k + q + 1, k + q]))
	if idx.is_empty():
		return
	if Souffle.trop():
		await Souffle.pause()
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var us := PackedVector2Array()
	vs.resize(q * q)
	ns.resize(q * q)
	cs.resize(q * q)
	us.resize(q * q)
	var flux := await _courants(q, eau_y)
	for k in q * q:
		us[k] = Vector2(flux[k].x, flux[k].y)
		vs[k] = Vector3((k % q) / float(FIN), eau_y[k], (k / q) / float(FIN))
		ns[k] = Vector3.UP
		cs[k] = Color(clampf((eau_y[k] - hauts[k]) / 1.6, 0.0, 1.0), clampf((niveaux[k] + 0.25) / 3.0, 0.0, 1.0), flux[k].z)
	_ajouter(vs, ns, cs, us, idx, "eau", false)


## Le courant de chaque sommet de l'eau : (x, y) en m/s, et z, ses remous (0 à 1). L'eau accélère où le lit descend et où il se
## resserre, ralentit à plat, au bord et sur les grands fleuves (data/vue3d.json « courant »).
func _courants(q: int, eau_y: PackedFloat32Array) -> PackedVector3Array:
	var res := PackedVector3Array()
	res.resize(q * q)
	var gen = vue.carte.gen
	if not "reseau" in gen or gen.reseau == null or sous_terre:
		return res
	var u: float = vue.carte.case_u
	var c: Dictionary = vue.conf["courant"]
	var l := n + 1
	var gros := PackedVector3Array()          # un point par case ; entre eux, on fond
	gros.resize(l * l)
	for j in l:
		if Souffle.trop():
			await Souffle.pause()
		for i in l:
			if niveaux[(j * q + i) * FIN] < -1.6:
				continue
			var p := Vector2(m.x * n + i, m.y * n + j) * u
			gros[j * l + i] = vue.courant_brut(p, c)
	for j in q:
		for i in q:
			var gx := float(i) / FIN
			var gy := float(j) / FIN
			var a := mini(int(gx), n - 1)
			var b := mini(int(gy), n - 1)
			var k := b * l + a
			res[j * q + i] = gros[k].lerp(gros[k + 1], gx - a).lerp(gros[k + l].lerp(gros[k + l + 1], gx - a), gy - b)
	return res


func _ajouter(vs, ns, cs, us, idx, matiere: String, ombre: bool) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_NORMAL] = ns
	a[Mesh.ARRAY_COLOR] = cs
	a[Mesh.ARRAY_TEX_UV] = us
	a[Mesh.ARRAY_INDEX] = idx
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	me.surface_set_material(0, vue.matiere(matiere))
	var mi := MeshInstance3D.new()
	mi.mesh = me
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombre and false else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Hautes herbes, fleurs et fougères, par nappes (scripts/vue3d/tapis_3d.gd) ; l'ancien tapis reste jusqu'au nouveau.
const Tapis := preload("res://scripts/vue3d/tapis_3d.gd")
var tapis: Node3D = null
var tapisse := false


func tapisser() -> void:
	tapisse = true
	if sous_terre or not vue.conf.has("tapis") or vue.carte.dedans((Vector2(m) + Vector2(0.5, 0.5)) * n * vue.carte.case_u):
		return
	var neuf: Node3D = Tapis.new()
	neuf.visible = tapis == null
	add_child(neuf)
	await neuf.batir(self)
	if tapis != null:
		tapis.queue_free()
	tapis = neuf
	tapis.visible = true
	vue.touffes.perime = true


## L'herbe : par carrés de 8 cases, pour ne dessiner que ce qui est devant et tout près.
func herber(oui: bool) -> void:
	if not oui:
		for h in _herbe:
			h.queue_free()
		_herbe.clear()
		return
	if not _herbe.is_empty() and not a_reherber or not pret:
		return
	a_reherber = false
	var avant := _herbe                   # l'ancien tapis reste jusqu'à ce que le nouveau soit prêt
	_herbe = []
	var neufs := []
	var h: Dictionary = vue.conf["herbe"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([vue.carte.gen.graine, "herbe3d", m])
	var q := n * FIN + 1
	var noms: Array = h["modeles"]
	var creuses := {}                     # rien ne pousse sous les pieux croisés ; un fossé, un canal se demandent plus bas
	for sys in [vue.carte.canaux, vue.carte.fosses]:
		if sys != null:
			for k in sys.murs:
				if not vue.fosses.creuse(str(sys.murs[k]["famille"])):
					creuses[k] = true
	const PAN := 8
	for pj in n / PAN:
		for pi in n / PAN:
			if Souffle.trop():
				await Souffle.pause()
			var par := {}
			var pleins: Array = vue.formes.pleins((Vector2(m) * n + Vector2(pi, pj) * PAN) * float(vue.carte.case_u), PAN * float(vue.carte.case_u))
			for e in int(PAN * PAN * float(h["par_m2"]) * vue.densite):
				var g := Vector2(pi + rng.randf(), pj + rng.randf()) * PAN
				var nom: String = noms[rng.randi() % noms.size()]
				var ang := rng.randf() * TAU
				var ec := rng.randf_range(0.65, 1.2)
				var tire := rng.randf()
				var k := int(g.y * FIN) * q + int(g.x * FIN)
				var part: float = _sol_u[k].x
				if tire > part or _sol_n[k].y < 0.72 or vue.carte.nus.has(Vector2i(m.x * n + int(g.x), m.y * n + int(g.y))) or _foule(g) > -0.06 - 0.12 * ec:
					continue
				var p: Vector2 = (Vector2(m) * n + g) * float(vue.carte.case_u)
				if creuses.has(Enceinte.case_de(p)) or vue.fosses.creux(p).y > 0.12 or vue.formes.perce(pleins, p, 0.2 * ec * vue.U):      # l'herbe s'arrête au pied des roches, des troncs et des murs
					continue
				var tb := Basis(Vector3.UP, ang).scaled(Vector3(ec, ec * (0.7 + 0.55 * part) * (0.75 + 0.6 * vue.trouble(p.x * 0.6, p.y * 0.6)), ec))
				if not par.has(nom):
					par[nom] = []
				par[nom].append([Transform3D(tb, Vector3(g.x, hauteur(p), g.y)), Color(_sol_c[k], 1.0 - _sol_u[k].y)])      # a : ce que l'hiver y peut
			for nom in par:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_custom_data = true
				mm.mesh = vue.maillage(nom)
				mm.instance_count = par[nom].size()
				for e in par[nom].size():
					mm.set_instance_transform(e, par[nom][e][0])
					var c: Color = par[nom][e][1].srgb_to_linear()
					mm.set_instance_custom_data(e, c)
				var mi := MultiMeshInstance3D.new()
				mi.multimesh = mm
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.set_meta("milieu", Vector3(pi + 0.5, 0, pj + 0.5) * PAN)
				mi.visible = avant.is_empty()
				add_child(mi)
				neufs.append(mi)
				# au loin, les mêmes brins d'une seule pointe chacun : cinq fois moins à dessiner
				var ml := mi.duplicate() as MultiMeshInstance3D
				ml.multimesh = MultiMesh.new()
				ml.multimesh.transform_format = MultiMesh.TRANSFORM_3D
				ml.multimesh.use_custom_data = true
				ml.multimesh.mesh = vue.maillage(nom + "_loin")
				ml.multimesh.instance_count = mm.instance_count
				ml.multimesh.buffer = mm.buffer
				mi.add_to_group("herbe_3d")
				ml.add_to_group("herbe_3d")
				ml.set_meta("loin", true)
				vue.etendre_l_herbe(mi)
				vue.etendre_l_herbe(ml)
				add_child(ml)
				neufs.append(ml)
	for h0 in avant:
		h0.queue_free()
	for mi in neufs:
		mi.visible = true
	_herbe = neufs


## Le décor immobile : liste de [identifiant, place (unités du monde), clé]. Un modèle se dessine d'un seul trait
## pour tout le morceau ; une chose sans modèle garde son dessin.
## Ce qui peut se décaler d'un pas pour n'entrer dans rien : 0 jamais, 1 un arbre, un bloc, 2 une pierre, un buisson, des feuilles.
var _garni := 0                         # qui garnit en ce moment : un second passage fait taire le premier


func garnir(liste: Array) -> void:
	_garni += 1
	var moi := _garni
	for d in _decor:
		d.queue_free()
	_decor.clear()
	vue.formes.retirer(m)
	var par := {}
	# les arbres, les pans de roche et ce qu'on a bâti prennent leur place ; pierres et buissons s'en écartent
	liste.sort_custom(func(a, b): return vue.leger(a[2]) < vue.leger(b[2]))
	for o in liste:
		if Souffle.trop():
			await Souffle.pause()
			if not is_inside_tree() or moi != _garni:
				return
		var def: Dictionary = o[2]
		var ici := Vector3((o[1].x - vue.origine.x) / 16.0, hauteur(o[1]), (o[1].y - vue.origine.y) / 16.0)
		var nom: String = vue.modele_de(def, o[1])
		if nom == "":
			var s: Sprite3D = vue.dessin_de(def, o[1])
			if s != null:
				add_child(s)
				s.position = ici - position
				_decor.append(s)
			continue
		var t: Transform3D = vue.pose_de(def, nom, o[1], ici)
		if o.size() > 4 and is_instance_valid(o[4]) and "tour" in o[4] and o[4].tour != 0.0:
			t.basis = Basis(Vector3.UP, -float(o[4].tour)) * t.basis
		var fume: Node3D = vue.vapeur(str(def.get("id", "")))
		if fume != null:
			add_child(fume)
			fume.position = ici - position
			_decor.append(fume)
		var noeud: Node = o[4] if o.size() > 4 and is_instance_valid(o[4]) else null
		var place: Vector2 = o[1]
		if o.size() > 5 and o[5] != Vector2.ZERO:            # le pied l'a poussée jusque-là
			place += o[5]
			t = vue.pose_de(def, nom, o[1], Vector3((place.x - vue.origine.x) / 16.0, hauteur(place), (place.y - vue.origine.y) / 16.0), place)
			if noeud != null and "ecart_3d" in noeud:
				noeud.ecart_3d = o[5]
		elif vue.leger(def) > 0:
			place += vue.formes.ecart(str(o[0]), nom, o[1], t.basis)
			if vue.leger(def) > 1:
				place = vue.formes.hors_des_pleins(place, nom, t.basis)
			if place != o[1]:
				t = vue.pose_de(def, nom, o[1], Vector3((place.x - vue.origine.x) / 16.0, hauteur(place), (place.y - vue.origine.y) / 16.0), place)
			if noeud != null and "ecart_3d" in noeud:
				noeud.ecart_3d = place - o[1]
		vue.formes.poser(m, nom, place, t.basis, noeud, vue.leger(def))
		var g: Vector2 = o[1] / vue.carte.case_u - Vector2(m) * n
		var ch := _chaleur(clampf(g.x, 0.0, n - 0.01), clampf(g.y, 0.0, n - 0.01))
		for x in ([nom, nom + "_f"] if o[3] and vue.existe(nom + "_f") else [nom]):
			if not par.has(x):
				par[x] = []
			par[x].append([t, ch, noeud, absi(hash(str(o[0])))])
	if Souffle.trop():
		await Souffle.pause()
		if not is_inside_tree() or moi != _garni:
			return
	vue.decor.poser(m, par)
