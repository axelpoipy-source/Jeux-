extends "res://scripts/vue3d/terrain_3d.gd"
## Un morceau de grotte en 3D : le sol inégal, l'eau des lacs, et des parois de roche qui montent se perdre dans le noir.
## La paroi se dresse là où le jeu arrête déjà le personnage (carte.roche_bloque) : on touche ce qu'on voit.
## Le toit ne se dessine pas ; une paroi vue de dos non plus, on regarde donc toujours dans la galerie.

const MARGE := 3                       # cases lues autour du morceau
const NIVEAUX := 11                    # étages d'une paroi, du pied au noir
static var _relief: FastNoiseLite = null
var _roche := PackedFloat32Array()     # sommets de roche (1) ou non, avec leur marge
var _lac := PackedFloat32Array()
var _cote := 0


func batir(v: Node3D, ou: Vector2i, d: Dictionary) -> void:
	vue = v
	m = ou
	donnees = d
	n = vue.carte.n
	FIN = 4
	sous_terre = true
	set_meta("sans_herbe", true)
	if _relief == null:
		_relief = FastNoiseLite.new()
		_relief.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_relief.frequency = 0.42
		_relief.fractal_octaves = 3
	var gen: GenerateurCarte = vue.carte.gen
	_cote = n + 2 * MARGE + 2
	_roche.resize(_cote * _cote)
	_lac.resize(_cote * _cote)
	var plein := true
	for j in _cote:
		for i in _cote:
			var c := gen.creux(m.x * n - MARGE + i, m.y * n - MARGE + j)
			_roche[j * _cote + i] = float(c == GenerateurGrotte.ROCHE)
			_lac[j * _cote + i] = float(c == GenerateurGrotte.EAU)
			plein = plein and c == GenerateurGrotte.ROCHE
	if Souffle.trop():
		await Souffle.pause()
	# l'eau continue sous la roche qu'elle touche
	var baigne := _lac.duplicate()
	for j in range(1, _cote - 1):
		for i in range(1, _cote - 1):
			var k := j * _cote + i
			if _roche[k] > 0.5 and maxf(maxf(_lac[k - 1], _lac[k + 1]), maxf(_lac[k - _cote], _lac[k + _cote])) > 0.5:
				baigne[k] = 1.0
	_lac = baigne
	var q := n * FIN + 1
	hauts.resize(q * q)
	niveaux.resize(q * q)
	_eau_y.resize(q * q)
	var w := PackedFloat32Array()
	w.resize(q * q)
	var pan: float = float(Donnees.grottes.get("paroi_hauteur_px", 26)) / vue.carte.case_u
	for j in q:
		if Souffle.trop():
			await Souffle.pause()
		for i in q:
			var k := j * q + i
			var x: float = float(i) / FIN
			var y: float = float(j) / FIN
			w[k] = 1.0 if plein else maxf(maxf(_lire_case(_roche, x, y), _lire_case(_roche, x, y - pan / 3.0)), maxf(_lire_case(_roche, x, y - pan * 2.0 / 3.0), _lire_case(_roche, x, y - pan)))
			var e := 0.0 if plein else _lire_case(_lac, x, y)
			var gx: float = m.x * n + x - vue.origine.x / U
			var gy: float = m.y * n + y - vue.origine.y / U
			niveaux[k] = clampf((e - 0.35) * 5.0, -2.0, 1.6)
			_eau_y[k] = -0.16
			hauts[k] = _relief.get_noise_2d(gx * 0.7, gy * 0.7) * 0.05 * (1.0 - e) - 0.62 * smoothstep(0.15, 0.8, e)
	pret = true
	position = vue.vers3_plat(Vector2(m) * n * vue.carte.case_u)
	if not plein:
		await _sol_de_pierre(q, w)
		await _parois(q, w)
		await _eau(q, _eau_y)
	visible = true


const U := 16.0


## Champ des sommets l au point (x, y) du morceau, en cases : même courbe que carte.roche_en.
func _lire_case(l: PackedFloat32Array, x: float, y: float) -> float:
	x += MARGE
	y += MARGE
	var i := int(x)
	var j := int(y)
	var a := smoothstep(0.0, 1.0, x - i)
	var b := smoothstep(0.0, 1.0, y - j)
	var k := j * _cote + i
	return lerpf(lerpf(l[k], l[k + 1], a), lerpf(l[k + _cote], l[k + _cote + 1], a), b)


## UV.x : part mouillée ; UV.y : hauteur sur la paroi, de 0 au pied à 1 dans le noir ; COLOR.rgb : la teinte de la pierre.
func _sol_de_pierre(q: int, w: PackedFloat32Array) -> void:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var us := PackedVector2Array()
	for l in [vs, ns, cs, us]:
		l.resize(q * q)
	_sol_u.resize(q * q)
	_sol_c.resize(q * q)
	var idx := PackedInt32Array()
	var pas := 1.0 / FIN
	for j in q:
		if Souffle.trop():
			await Souffle.pause()
		for i in q:
			var k := j * q + i
			vs[k] = Vector3(i * pas, hauts[k], j * pas)
			var gx: float = hauts[k + (1 if i < q - 1 else 0)] - hauts[k - (1 if i > 0 else 0)]
			var gy: float = hauts[k + (q if j < q - 1 else 0)] - hauts[k - (q if j > 0 else 0)]
			ns[k] = Vector3(-gx / pas * 0.5, 1.0, -gy / pas * 0.5).normalized()
			cs[k] = Color(1, 1, 1, smoothstep(0.15, 0.6, w[k]))          # a : le pied de la paroi est dans l'ombre
			us[k] = Vector2(smoothstep(-1.75, -0.4, niveaux[k]), 0.0)
			if i < q - 1 and j < q - 1 and minf(minf(w[k], w[k + 1]), minf(w[k + q], w[k + q + 1])) < 0.93:
				idx.append_array([k, k + 1, k + q, k + 1, k + q + 1, k + q])
	if not idx.is_empty():
		_ajouter(vs, ns, cs, us, idx, "galerie", false)


## La paroi suit le bord de la roche (w = 0,58) ; chaque point du bord porte une colonne qui se creuse et se bombe.
func _parois(q: int, w: PackedFloat32Array) -> void:
	const BORD := 0.58
	var vs := PackedVector3Array()
	var us := PackedVector2Array()
	var idx := PackedInt32Array()
	var cols := {}                      # arête de la grille -> premier sommet de sa colonne
	var vers := {}                      # et le côté où est la galerie
	for j in q - 1:
		if Souffle.trop():
			await Souffle.pause()
		for i in q - 1:
			var k := j * q + i
			var a := w[k]
			var b := w[k + 1]
			var c := w[k + q + 1]
			var d := w[k + q]
			var masque := int(a > BORD) | int(b > BORD) << 1 | int(c > BORD) << 2 | int(d > BORD) << 3
			if masque == 0 or masque == 15:
				continue
			var bouts := []
			for ar in [[a, b, k * 2, Vector2(i, j), Vector2(1, 0)], [b, c, (k + 1) * 2 + 1, Vector2(i + 1, j), Vector2(0, 1)],
					[d, c, (k + q) * 2, Vector2(i, j + 1), Vector2(1, 0)], [a, d, k * 2 + 1, Vector2(i, j), Vector2(0, 1)]]:
				if (ar[0] > BORD) == (ar[1] > BORD):
					continue
				if not cols.has(ar[2]):
					var p: Vector2 = ar[3] + ar[4] * clampf((BORD - ar[0]) / (ar[1] - ar[0]), 0.04, 0.96)
					cols[ar[2]] = vs.size()
					vers[ar[2]] = _colonne(p / FIN, vs, us)
				bouts.append(ar[2])
			if bouts.size() == 4:           # deux coins opposés : chacun son bout de paroi
				bouts = [bouts[0], bouts[1], bouts[2], bouts[3]] if a > BORD else [bouts[0], bouts[3], bouts[1], bouts[2]]
			for e in range(0, bouts.size() - 1, 2):
				var u: int = cols[bouts[e]]
				var v: int = cols[bouts[e + 1]]
				var t := (vs[v] - vs[u]).cross(Vector3.UP)
				if t.dot(vers[bouts[e]] + vers[bouts[e + 1]]) > 0.0:
					var x: float = u
					u = v
					v = x
				for z in NIVEAUX - 1:
					idx.append_array([u + z, v + z, u + z + 1, v + z, v + z + 1, u + z + 1])
	if idx.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_TEX_UV] = us
	arr[Mesh.ARRAY_INDEX] = idx
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	var me := st.commit()
	me.surface_set_material(0, vue.matiere("galerie"))
	var mi := MeshInstance3D.new()
	mi.mesh = me
	mi.name = "Parois"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)


## Une colonne de paroi au point p (en cases du morceau). Rend le côté de la galerie.
func _colonne(p: Vector2, vs: PackedVector3Array, us: PackedVector2Array) -> Vector3:
	var g := Vector2(_w(p + Vector2(0.12, 0)) - _w(p - Vector2(0.12, 0)), _w(p + Vector2(0, 0.12)) - _w(p - Vector2(0, 0.12)))
	var no := -g.normalized() if g.length_squared() > 1e-8 else Vector2(0, 1)
	var x: float = m.x * n + p.x - vue.origine.x / U
	var y: float = m.y * n + p.y - vue.origine.y / U
	var bas: float = _lire(hauts, (Vector2(m) * n + p) * U) - 0.12
	var haut: float = 3.3 + 0.7 * _relief.get_noise_2d(x * 0.35 + 90.0, y * 0.35)
	for z in NIVEAUX:
		var t := float(z) / (NIVEAUX - 1)
		var bosse := _relief.get_noise_3d(x * 0.8, t * haut * 1.25, y * 0.8) * 0.42 + _relief.get_noise_3d(x * 2.6, t * haut * 3.0, y * 2.6) * 0.14
		# le pied s'évase en éboulis, le haut se referme en voûte
		var off := bosse * smoothstep(0.0, 0.12, t) + 0.10 * (1.0 - smoothstep(0.0, 0.16, t)) + 0.62 * pow(t, 3.0) - 0.10
		vs.append(Vector3(p.x + no.x * off, bas + t * haut, p.y + no.y * off))
		us.append(Vector2(0.0, maxf(t, 0.001)))
	return Vector3(no.x, 0, no.y)


func _w(p: Vector2) -> float:
	var pan: float = float(Donnees.grottes.get("paroi_hauteur_px", 26)) / U
	return maxf(maxf(_lire_case(_roche, p.x, p.y), _lire_case(_roche, p.x, p.y - pan / 3.0)), maxf(_lire_case(_roche, p.x, p.y - pan * 2.0 / 3.0), _lire_case(_roche, p.x, p.y - pan)))


func _chaleur(_gx: float, _gy: float) -> float:
	return 1.0                          # jamais de neige sous terre


func herber(_oui: bool) -> void:
	pass
