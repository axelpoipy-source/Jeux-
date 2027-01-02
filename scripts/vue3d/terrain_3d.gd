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
	_falaises.resize(q * q + 1)             # le dernier sert aux points du dehors
	var eau_y := PackedFloat32Array()
	eau_y.resize(q * q)
	var niv: PackedFloat32Array = d["niveau"]
	var fonds: PackedFloat32Array = d["fond"]
	var rl: Dictionary = vue.conf["relief"]
	_trous = vue.mines.trous(m, d)
	var assises: Array = vue.moulins.assises(m)
	var terrasses: Array = vue.moulins.terrasses(m)
	await _reperer_la_mer(cote, alt)
	await _reperer_l_eau_douce(cote)
	var mer_y := -float(rl["berge_m"])
	_remue.resize(q * q + 1 if not _trous.is_empty() else 0)
	_ourlet.resize(q * 4)
	for j in range(-1, q + 1):
		if Souffle.trop():
			await Souffle.pause()
		for i in range(-1, q + 1):
			# un rang de plus tout autour : la pente au bord se lit comme chez le voisin, sans pli d'un morceau à l'autre
			var dehors := i < 0 or j < 0 or i == q or j == q
			if dehors and (i < 0 or i == q) and (j < 0 or j == q):
				continue
			var ou_k := q * q if dehors else j * q + i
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
			var h: float
			var ey: float
			if _eaux.is_empty():
				h = base + vue.bosse(x, y) * float(rl["bosses_m"]) * smoothstep(0.0, 2.0, -nv)
				h -= float(rl["berge_m"]) * smoothstep(-1.3, 0.0, nv)
				if nv > 0.0:
					h -= minf(nv, 1.5) / 1.5 * lerpf(float(rl["gue_m"]), float(rl["creux_m"]), smoothstep(0.15, 0.8, fd))
				ey = base - float(rl["berge_m"])
			else:
				var eau := _modeler(k, a, b, base, x, y, nv, fd, ou_k)
				h = eau.x
				ey = eau.y
				nv = eau.z
			if not _mer.is_empty():
				var me := _mer[k].lerp(_mer[k + 1], a).lerp(_mer[k + cote].lerp(_mer[k + cote + 1], a), b)      # (x, y) vers le large, mètres, part d'embouchure
				var lac := 0.0                   # un lac derrière la dune garde son niveau
				if not _nappes.is_empty():
					lac = smoothstep(-3.0, -1.0, maxf(maxf(_nappes[k].x, _nappes[k + 1].x), maxf(_nappes[k + cote].x, _nappes[k + cote + 1].x)))
				if _plages and me.z > -7.0:      # tout près de la mer, une rivière est déjà à son niveau
					var y0 := ey
					ey = lerpf(ey, mer_y, smoothstep(-7.0, 0.5, me.z) * (1.0 - lac))
					h += minf(ey - y0, 0.0) * smoothstep(-1.5, 0.0, nv)
				if me.w < 1.0 and me.z > -30.0:
					var ici := (1.0 - me.w) * (1.0 - lac)
					var pl: Dictionary = vue.conf["vagues"]
					var lit := h                 # devant une embouchure, le lit de la rivière continue : pas de seuil de sable en travers
					if me.z > 0.0:
						h = lerpf(h, mer_y - float(pl["fond_m"]) * (1.0 - exp(-me.z * float(pl["fond_pente"]) / float(pl["fond_m"]))), ici)
					else:
						h = lerpf(h, mer_y - me.z * float(pl["plage_pente"]) + vue.bosse(x * 3.0, y * 3.0) * 0.22 * smoothstep(3.0, 9.0, -me.z), ici * (1.0 - smoothstep(8.0, 24.0, -me.z)))
					if not _eaux.is_empty():
						h = lerpf(h, minf(h, lit), smoothstep(0.0, 1.5, minf(minf(_eaux[k].x, _eaux[k + 1].x), minf(_eaux[k + cote].x, _eaux[k + cote + 1].x))))
					ey = lerpf(ey, mer_y, ici * (1.0 - smoothstep(20.0, 30.0, -me.z)))
					nv = lerpf(nv, clampf(me.z * 0.5, -2.0, 2.0), ici * (1.0 - smoothstep(6.0, 12.0, -me.z)))
				_large[ou_k] = me
			if nv < 0.0:
				var mo: Vector3 = vue.monts(x, y)
				h += mo.x
				_falaises[ou_k] = mo.y + mo.z * 0.5
			if not terrasses.is_empty():
				h = vue.moulins.terrasser(terrasses, Vector2(x, y), h)
			if not vue.buttes.is_empty():
				h += vue.butte(Vector2(x, y))
			if not _trous.is_empty():
				var c: Vector3 = vue.mines.creux(_trous, Vector2(x, y))
				h -= c.x
				_remue[ou_k] = c
			if not assises.is_empty():
				h = vue.moulins.sol(assises, Vector2(x, y), h)
			if dehors:
				_ourlet[j if i < 0 else q + j if i == q else q * 2 + i if j < 0 else q * 3 + i] = h
				continue
			hauts[ou_k] = h
			niveaux[ou_k] = nv
			eau_y[ou_k] = ey
	_eau_y = eau_y
	await _sol(q)
	await _eau(q, eau_y)
	pret = true
	position = vue.vers3_plat(Vector2(m) * n * u)
	visible = true


# --------------------------------------------------------- l'eau douce : son niveau, son lit, sa berge
var _eaux := PackedVector4Array()        # aux sommets des cases : cases dans la rivière, niveau de son eau (m), demi-largeur, pente ; vide loin de l'eau
var _tours := PackedFloat32Array()       # la rivière tourne-t-elle, et de quel côté en est-on : 1 rive creusée, -1 rive où elle dépose
var _nappes := PackedVector2Array()      # cases dans un lac, niveau du lac (m)
var _lit := PackedVector4Array()         # à chaque sommet du sol : vitesse du fil de l'eau (m/s), part de rivière, grève où elle dépose (1) ou rive qu'elle creuse (-1), pente de l'eau


## Rivières et lacs à portée de ce morceau (scripts/vallees.gd) ; rien ne se remplit s'il n'y en a pas.
func _reperer_l_eau_douce(cote: int) -> void:
	var gen = vue.carte.gen
	if sous_terre or not "vallees" in gen or gen.vallees == null:
		return
	var v: Vallees = gen.vallees
	var u: float = vue.carte.case_u
	var coin := Vector2(donnees["i0"], donnees["j0"]) * u
	var traits: Array = gen.reseau.traits_autour(Rect2(coin, Vector2.ONE * (cote - 1) * u))
	var eaux := PackedVector4Array()
	var nappes := PackedVector2Array()
	eaux.resize(cote * cote)
	nappes.resize(cote * cote)
	_tours.resize(cote * cote)
	_tours.fill(0.0)
	var rien := true
	for j in cote:
		for i in cote:
			if Souffle.trop():
				await Souffle.pause()
			var k := j * cote + i
			v.lire(coin.x + i * u, coin.y + j * u, traits)
			eaux[k] = Vector4(v.n, v.niveau, v.large, v.pente)
			nappes[k] = Vector2(v.n_lac, v.niveau_lac)
			rien = rien and v.n < -v.LARGE and v.n_lac < -v.LAC
	if rien:
		return
	_eaux = eaux
	_nappes = nappes
	for j in cote:                          # de quel côté elle tourne : elle creuse la rive du dehors, dépose sur celle du dedans
		for i in cote:
			var k := j * cote + i
			if _eaux[k].x < -5.0:
				continue
			if Souffle.trop():
				await Souffle.pause()
			var p := coin + Vector2(i, j) * u
			var ici: Vector3 = gen.reseau.courant(p.x, p.y)
			if ici.z <= 0.0:
				# sur la berge, le courant ne se lit plus : on le prend un peu plus loin, dans l'eau
				var g := Vector2(gen.reseau.lire(p.x + 8.0, p.y).x - gen.reseau.lire(p.x - 8.0, p.y).x, gen.reseau.lire(p.x, p.y + 8.0).x - gen.reseau.lire(p.x, p.y - 8.0).x)
				if g.length_squared() < 0.01:
					continue
				p += g.normalized() * (-_eaux[k].x + 0.5) * u
				ici = gen.reseau.courant(p.x, p.y)
				if ici.z <= 0.0:
					continue
			var d := Vector2(ici.x, ici.y)
			var bras := maxf(4.0, ici.z * 2.0) * u
			var avant: Vector3 = gen.reseau.courant(p.x - d.x * bras, p.y - d.y * bras)
			var apres: Vector3 = gen.reseau.courant(p.x + d.x * bras, p.y + d.y * bras)
			if avant.z <= 0.0 or apres.z <= 0.0:
				continue
			var vire := Vector2(avant.x, avant.y).cross(Vector2(apres.x, apres.y))      # positif : vers la droite de l'écran
			# de quel côté du fil est-on : la berge la plus proche est-elle à droite ou à gauche du courant ?
			var w := d.orthogonal() * 8.0
			var c0: float = gen.reseau.lire(p.x + w.x, p.y + w.y).x - gen.reseau.lire(p.x - w.x, p.y - w.y).x
			_tours[k] = -clampf(vire * 2.2, -1.0, 1.0) * clampf(c0, -1.0, 1.0)
	var q := n * FIN + 1
	_lit.resize(q * q + 1)


## La terre et l'eau en un sommet du sol (m) : le versant, la berge et le lit, selon la pente, la largeur et le tournant.
func _modeler(k: int, a: float, b: float, base: float, x: float, y: float, nv: float, fd: float, ou: int) -> Vector3:
	var cote: int = donnees["cote"]
	var e := _eaux[k].lerp(_eaux[k + 1], a).lerp(_eaux[k + cote].lerp(_eaux[k + cote + 1], a), b)
	# là où la rivière sort de portée d'un des quatre coins, son niveau ne veut plus rien dire : on ne garde que ceux qui la voient
	if e.x < -18.0:
		var s := Vector4.ZERO
		var poids := 0.0
		for z in [[k, (1.0 - a) * (1.0 - b)], [k + 1, a * (1.0 - b)], [k + cote, (1.0 - a) * b], [k + cote + 1, a * b]]:
			if _eaux[z[0]].x > -17.0:
				s += _eaux[z[0]] * float(z[1])
				poids += float(z[1])
		e = Vector4(-99, 0, 0, 0) if poids < 0.001 else Vector4(minf(s.x / poids, -15.5), s.y / poids, s.z / poids, s.w / poids)
	var l := Vector2(-99, 0)
	if maxf(maxf(_nappes[k].x, _nappes[k + 1].x), maxf(_nappes[k + cote].x, _nappes[k + cote + 1].x)) > -50.0:
		var s := Vector2.ZERO
		var poids := 0.0
		for z in [[k, (1.0 - a) * (1.0 - b)], [k + 1, a * (1.0 - b)], [k + cote, (1.0 - a) * b], [k + cote + 1, a * b]]:
			if _nappes[z[0]].x > -50.0:
				s += _nappes[z[0]] * float(z[1])
				poids += float(z[1])
		if poids > 0.001:
			l = Vector2(s.x / poids if poids > 0.999 else minf(s.x / poids, -8.5), s.y / poids)
	var rl: Dictionary = vue.conf["relief"]
	var c: Dictionary = vue.conf["lits"]
	var v: Vallees = vue.carte.gen.vallees
	var berge := float(rl["berge_m"])
	var riviere := smoothstep(-2.0, 1.0, e.x - l.x) * float(e.x > -Vallees.LARGE)
	var pente := e.w
	var niveau := e.y
	if riviere > 0.0:                       # où la pente est forte, l'eau descend de marche en marche
		var m := Vallees.marche(niveau + berge, pente, c)
		pente *= m.y
		niveau = m.x - berge
	var eau := lerpf(l.y, niveau, riviere)
	if riviere <= 0.0 and l.x < -Vallees.LAC:
		eau = base - berge                   # aucune eau ici
	var h := v.vallee(v.vallee(base, e.x, niveau), l.x, l.y, Vallees.LAC)
	if nv < -1.4:                           # le générateur s'arrête à deux cases de la rive ; ici on voit plus loin
		nv = minf(nv, maxf(e.x, l.x))
	elif e.x > 1.0:                         # à l'embouchure, la ligne d'eau de la mer ne barre pas la rivière d'un seuil de sable
		nv = maxf(nv, minf(e.x - 1.0, 4.0))
	# le bord hésite : la berge n'est jamais tirée au cordeau, mais l'eau reste où le jeu la croit
	var mx: float = x / vue.carte.case_u     # en mètres : un bord qui ondule sur six mètres, des creux tous les douze
	var my: float = y / vue.carte.case_u
	var t: float = vue.trouble(mx * 5.0, my * 5.0)
	var t2: float = vue.trouble(mx * 1.7 + 311.0, my * 1.7)
	var tour := lerpf(lerpf(_tours[k], _tours[k + 1], a), lerpf(_tours[k + cote], _tours[k + cote + 1], a), b) * riviere
	var bord := nv + float(c["hesite"]) * t * smoothstep(3.0, 0.5, absf(nv))
	h += vue.bosse(x, y) * float(rl["bosses_m"]) * smoothstep(0.0, 3.0, -bord)
	# rive creusée : un talus raide, parfois un peu plus haut que le pré ; rive où l'eau dépose : une grève en pente douce
	var creuse := clampf(tour + t2 * 0.8 * (1.0 - absf(tour)), -1.0, 1.0)
	var talus := lerpf(1.3, 0.8, creuse) if creuse > 0.0 else lerpf(1.3, 4.2, -creuse)
	# le sol passe sous l'eau un peu avant la rive : c'est l'eau qui dessine son bord (eau.gdshader), bien plus fin que les mailles
	bord += float(c["avance_m"]) * maxf(riviere, smoothstep(-3.0, -1.0, l.x))
	h -= berge * clampf((bord + talus) / talus, 0.0, 1.0)
	h += float(c["bourrelet_m"]) * maxf(creuse, 0.0) * smoothstep(-0.4, -0.9, bord) * smoothstep(-4.0, -1.2, bord)
	var fond := 0.0
	var vite := 0.0
	if bord > 0.0:
		var lac := minf(bord, 4.0) / 4.0 * lerpf(float(rl["gue_m"]), float(rl["creux_m"]), smoothstep(0.1, 0.5, fd)) if riviere < 1.0 else 0.0
		if riviere > 0.0:
			var p := profondeur_de(e.z, pente, c)
			vite = p.y
			# mouilles et radiers : des creux et des hauts-fonds se suivent
			var creux := p.x * (1.0 + float(c["mouilles"]) * clampf(vue.trouble(mx * 2.8, my * 2.8 + 77.0) * 1.8, -1.0, 1.0))
			vite *= p.x / creux
			var part := clampf(bord / maxf(e.z, 0.6), 0.0, 1.0)
			var forme := 1.0 - pow(1.0 - part, lerpf(2.0, 5.0, creuse) if creuse > 0.0 else lerpf(2.0, 1.15, -creuse))
			fond = creux * forme * 1.25
			fond = minf(fond, bord * lerpf(berge / talus + 0.1, 2.5, smoothstep(0.4, 1.3, bord)))
		fond = lerpf(lac, fond, riviere)
		h -= fond
	_lit[ou] = Vector4(vite, riviere, -creuse, pente)
	return Vector3(h, eau, nv)


## Ce que le débit donne dans un lit de cette largeur et de cette pente (formule de Manning) : profondeur (m) et vitesse
## (m/s). Plus la pente est forte, plus l'eau est mince et rapide ; à plat, elle s'étale et ralentit.
static func profondeur_de(large: float, pente: float, c: Dictionary) -> Vector2:
	var l := maxf(large, 0.6) / 1.2
	var h0 := float(c["profond_m"]) * pow(l, 1.2)
	var s0 := float(c["pente_calme"]) * pow(l, -1.6)
	var h := h0 * pow(s0 / maxf(pente, s0), 0.3)
	h = maxf(h, float(c["mince_m"]))
	var v := sqrt(s0) * pow(h0, 1.6667) / float(c["rugueux"]) / h
	if pente > s0:                          # dans une forte pente l'eau garde un peu d'épaisseur pour se voir ; elle n'en court pas moins
		v = maxf(v, sqrt(v * sqrt(pente) / float(c["rugueux"]) * pow(h, 0.6667)))
	return Vector2(h, v)


var _mer := PackedVector4Array()         # aux sommets des cases, vide loin de la mer : vers le large (x, y), mètres de la ligne d'eau, part d'embouchure
var _plages := false                      # le monde a ses plages : la mer y monte en nappes sur le sable
var _large := PackedVector4Array()       # la même chose à chaque sommet du sol


## Où est la mer : sans elle, rien. Dans un monde d'avant les plages (generation.json « plage »), seule l'eau a ses vagues.
func _reperer_la_mer(cote: int, alt: PackedFloat32Array) -> void:
	var gen = vue.carte.gen
	if sous_terre:
		return
	_plages = not gen._plage.is_empty()
	var mer := float(gen.conf["altitudes"]["mer"])
	var haut := mer + float(gen.conf["plage"]["jusqu_a"])
	var bas := INF
	for a in alt:
		bas = minf(bas, a)
	if bas > haut:
		return
	_mer.resize(cote * cote)
	_mer.fill(Vector4(0, 0, -999, 1))
	_large.resize((n * FIN + 1) * (n * FIN + 1) + 1)
	_large.fill(Vector4(0, 0, -999, 1))
	var u: float = vue.carte.case_u
	for j in cote:
		if Souffle.trop():
			await Souffle.pause()
		for i in cote:
			var x: float = (donnees["i0"] + i) * u
			var y: float = (donnees["j0"] + j) * u
			var l: Vector3 = gen.au_large(x, y)
			var e := 0.0 if _plages else 1.0
			if _plages and l.z < 12.0 and gen.reseau != null:
				e = smoothstep(-4.0, -0.8, gen.reseau.lire(x, y).x) * (1.0 - smoothstep(4.0, 12.0, l.z))
			_mer[j * cote + i] = Vector4(l.x, l.y, clampf(l.z, -60.0, 400.0), e)


## La place de p par rapport à la mer, comme _large ; z vaut -999 loin d'elle.
func large(p: Vector2) -> Vector4:
	if _large.is_empty():
		return Vector4(0, 0, -999, 1)
	var q := n * FIN + 1
	var g: Vector2 = (p / vue.carte.case_u - Vector2(m) * n) * FIN
	var i := clampi(int(g.x), 0, q - 2)
	var j := clampi(int(g.y), 0, q - 2)
	var k := j * q + i
	return _large[k].lerp(_large[k + 1], g.x - i).lerp(_large[k + q].lerp(_large[k + q + 1], g.x - i), g.y - j)


var _eau_y := PackedFloat32Array()
var _falaises := PackedFloat32Array()   # 1 sur une falaise, moins sur l'éboulis de son pied
var _trous: Array = []                # fosses de mine de ce morceau (scripts/vue3d/mines_3d.gd)
var _ourlet := PackedFloat32Array()  # hauteurs juste au-delà des quatre bords : gauche, droite, haut, bas
var _remue := PackedVector3Array()    # ce qu'on y a creusé : mètres, terre à nu, paroi


func eau(p: Vector2) -> float:
	return _lire(_eau_y, p)


## Part du débit que l'eau suit en p : 1 dans une rivière, 0 dans un lac ou la mer (même calcul dans eau.gdshader).
func riviere(p: Vector2) -> float:
	if _lit.is_empty():
		return 0.0
	var q := n * FIN + 1
	var g: Vector2 = (p / vue.carte.case_u - Vector2(m) * n) * FIN
	var k := clampi(roundi(g.y), 0, q - 1) * q + clampi(roundi(g.x), 0, q - 1)
	return _lit[k].y * clampf((_eau_y[k] - hauts[k] + 0.25) * 2.0, 0.0, 1.0)      # un filet d'eau ne monte ni ne baisse comme un fleuve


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


func x3(i: int, pas: float, morceau: int) -> float:       # pour un bord qui hésite tous les deux ou trois mètres
	return (morceau * n + i * pas) * 16.0 * 6.0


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
			var gx := (hauts[k + 1] if i < q - 1 else _ourlet[q + j]) - (hauts[k - 1] if i > 0 else _ourlet[j])
			var gy := (hauts[k + q] if j < q - 1 else _ourlet[q * 3 + i]) - (hauts[k - q] if j > 0 else _ourlet[q * 2 + i])
			ns[k] = Vector3(-gx / pas * 0.5, 1.0, -gy / pas * 0.5).normalized()
			var mt := _matiere(i * pas, j * pas, (m.x * n + i * pas) * u, (m.y * n + j * pas) * u)
			var c: Color = mt[0]
			var raide := smoothstep(0.25, 0.55, 1.0 - ns[k].y)      # une pente trop raide montre la roche
			var depot := _lit[k].z if not _lit.is_empty() else 0.0      # la grève où la rivière dépose ses galets ; en face, l'herbe va jusqu'au bord
			var greve := smoothstep((-0.9 - 2.6 * depot if depot > 0.0 else -0.9 - 0.55 * depot) + 0.5 * vue.trouble(x3(i, pas, m.x), x3(j, pas, m.y)), 0.15, niveaux[k])
			if _plages and not _large.is_empty() and _large[k].z > -40.0:
				greve *= _large[k].w                         # le sable de la mer n'est pas le limon d'une rivière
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
	var cu := PackedFloat32Array()
	if _plages and not _large.is_empty() or not _lit.is_empty():
		cu.resize(q * q * 2)
		for k in q * q:
			if not _large.is_empty() and _plages and _large[k].z > -40.0:      # même en pleine embouchure : d'un sommet à l'autre, la distance ne saute pas
				cu[k * 2] = clampf(40.0 + _large[k].z, 0.0, 80.0)
				cu[k * 2 + 1] = 1.0 - _large[k].w
			elif not _lit.is_empty():             # des galets : sur la grève, et sur le fond là où l'eau court
				var l := _lit[k]
				l.z = maxf(l.z, 0.0)
				cu[k * 2 + 1] = l.y * maxf(smoothstep(-0.7 - 2.8 * l.z, 0.1 - 1.2 * l.z, niveaux[k]) * smoothstep(0.1, 0.5, l.z), smoothstep(-0.5, 0.4, niveaux[k]) * smoothstep(0.01, 0.05, l.w))
	_ajouter(vs, ns, cs, us, idx, "sol_monde", true, cu, Mesh.ARRAY_CUSTOM_RG_FLOAT)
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
	var plage: bool = l[Mesh.ARRAY_CUSTOM0] != null      # la mer et les galets (sol_monde.gdshader), à garder sur les carrés plus fins
	var cu: PackedFloat32Array = l[Mesh.ARRAY_CUSTOM0].slice(0, q * q * 2) if plage else PackedFloat32Array()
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
				if plage:
					for z in 2:
						cu.append(lerpf(lerpf(cu[k * 2 + z], cu[k * 2 + 2 + z], ta), lerpf(cu[(k + q) * 2 + z], cu[(k + q) * 2 + 2 + z], ta), tb) * (1.0 - float(z) * clampf(x.y, 0.0, 1.0)))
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
	if plage:
		neuf[Mesh.ARRAY_CUSTOM0] = cu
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
	neuf.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l, [], {}, 0 if l[Mesh.ARRAY_CUSTOM0] == null else Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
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
			if (maxf(maxf(niveaux[k], niveaux[k + 1]), maxf(niveaux[k + q], niveaux[k + q + 1])) > -0.8 or not _eaux.is_empty() and niveaux[k] > -7.0 and maxf(maxf(eau_y[k] - hauts[k], eau_y[k + 1] - hauts[k + 1]), maxf(eau_y[k + q] - hauts[k + q], eau_y[k + q + 1] - hauts[k + q + 1])) > -0.3 or not _large.is_empty() and _large[k].z > -8.0 and _large[k].w < 1.0) and (_remue.is_empty() or maxf(maxf(_remue[k].x, _remue[k + 1].x), maxf(_remue[k + q].x, _remue[k + q + 1].x)) <= 0.0):      # l'eau d'à côté n'entre pas dans une fosse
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
		var gx := eau_y[mini(k + 1, q * q - 1) if k % q < q - 1 else k] - eau_y[k - 1 if k % q > 0 else k]
		var gy := eau_y[k + q if k < q * (q - 1) else k] - eau_y[k - q if k >= q else k]
		ns[k] = Vector3(-gx * FIN * (0.5 if k % q > 0 and k % q < q - 1 else 1.0), 1.0, -gy * FIN * (0.5 if k >= q and k < q * (q - 1) else 1.0)).normalized()
		cs[k] = Color(clampf((eau_y[k] - hauts[k] + 0.4) / 2.4, 0.0, 1.0), clampf((niveaux[k] + 0.75) / 3.5, 0.0, 1.0), flux[k].z, _lit[k].y if not _lit.is_empty() else 0.0)
	var cu := PackedFloat32Array()
	cu.resize(q * q * 4)                   # toujours là : sans elle, la carte graphique lit (0, 0, 0, 1), une vague au bord du sable
	if not _large.is_empty():
		for k in q * q:
			var l := _large[k]
			var v := Vector2(l.x, l.y).normalized() * ((1.0 - l.w) if _plages else smoothstep(0.3, 1.5, niveaux[k]) * smoothstep(0.0, 4.0, l.z)) if l.z > -40.0 else Vector2.ZERO
			cu[k * 4] = l.z
			cu[k * 4 + 1] = hauts[k] - eau_y[k]
			cu[k * 4 + 2] = v.x
			cu[k * 4 + 3] = v.y
	_ajouter(vs, ns, cs, us, idx, "eau", false, cu, Mesh.ARRAY_CUSTOM_RGBA_FLOAT)


var _flux := PackedVector3Array()        # le courant de chaque sommet : (x, y) en m/s, et z, son écume


## L'écoulement de l'eau, calculé sur le vrai lit, un point tous les demi-mètres. On part de ce que donnent le débit, la
## pente et la profondeur (_modeler, formule de Manning), puis on corrige jusqu'à ce que l'eau ne naisse ni ne disparaisse
## nulle part : elle contourne les pierres, accélère où le lit se resserre, dort derrière un obstacle.
## L'écume naît où elle court plus vite que ses propres vagues (nombre de Froude) ou se déchire, puis part avec le courant.
func _courants(q: int, eau_y: PackedFloat32Array) -> PackedVector3Array:
	var res := PackedVector3Array()
	res.resize(q * q)
	_flux = res
	if _lit.is_empty() or _eaux.is_empty():
		return res
	var gen = vue.carte.gen
	var u: float = vue.carte.case_u
	var c: Dictionary = vue.conf["courant"]
	var l := n + 1
	var sens := PackedVector2Array()          # où va l'eau, un point par case ; entre eux, on fond
	sens.resize(l * l)
	for j in l:
		for i in l:
			if niveaux[(j * q + i) * FIN] < -1.6:
				continue
			if Souffle.trop():
				await Souffle.pause()
			var f: Vector3 = gen.reseau.courant((m.x * n + i) * u, (m.y * n + j) * u)
			sens[j * l + i] = Vector2(f.x, f.y)
	var creux := PackedFloat32Array()          # mètres d'eau, 0 où l'eau ne passe pas
	creux.resize(q * q)
	var vs := PackedVector2Array()
	vs.resize(q * q)
	var la := PackedInt32Array()
	for j in q:
		if Souffle.trop():
			await Souffle.pause()
		for i in q:
			var k := j * q + i
			var p := eau_y[k] - hauts[k]
			if p <= 0.02 or _lit[k].y <= 0.0 or not _large.is_empty() and _large[k].w < 0.3 and _large[k].z > 4.0:
				continue
			var gx := float(i) / FIN
			var gy := float(j) / FIN
			var a := mini(int(gx), n - 1)
			var b := mini(int(gy), n - 1)
			var g := b * l + a
			var d := sens[g].lerp(sens[g + 1], gx - a).lerp(sens[g + l].lerp(sens[g + l + 1], gx - a), gy - b)
			if d.length_squared() < 0.01:
				continue
			creux[k] = p
			la.append(k)
			# près du bord l'eau est mince et traîne ; au large d'une embouchure elle se perd
			var moyen := maxf(Vector2(_lit[k].x, 0).x, 0.0)
			var perdu := 1.0 - smoothstep(-2.0, 10.0, _large[k].z) if not _large.is_empty() and _large[k].z > -20.0 else 1.0
			vs[k] = d.normalized() * minf(moyen * pow(clampf(p / maxf(_moyenne(k), 0.05), 0.05, 1.6), 0.6667), float(c["rapide"])) * _lit[k].y * perdu
	if la.is_empty():
		return res
	for o in _obstacles():                   # (x, y) en sommets, rayon en sommets
		var r: float = o.z + 0.3
		for j in range(maxi(0, ceili(o.y - r)), mini(q - 1, floori(o.y + r)) + 1):
			for i in range(maxi(0, ceili(o.x - r)), mini(q - 1, floori(o.x + r)) + 1):
				if Vector2(i - o.x, j - o.y).length() <= r:
					creux[j * q + i] = 0.0
					vs[j * q + i] = Vector2.ZERO
	# la correction : un potentiel, par relaxations successives, sur les seuls points mouillés
	var dedans := PackedInt32Array()
	for k in la:
		if creux[k] > 0.0 and k % q > 0 and k % q < q - 1 and k >= q and k < q * (q - 1):
			dedans.append(k)
	var nb := dedans.size()
	var est := PackedFloat32Array()
	var sud := PackedFloat32Array()
	est.resize(q * q)
	sud.resize(q * q)
	var manque := PackedFloat32Array()
	manque.resize(q * q)
	for k in la:                             # ce qui passe d'un point au suivant, à mi-chemin
		var p := creux[k]
		if p <= 0.0:
			continue
		if k % q < q - 1 and creux[k + 1] > 0.0:
			est[k] = minf(p, creux[k + 1])
		if k < q * (q - 1) and creux[k + q] > 0.0:
			sud[k] = minf(p, creux[k + q])
	if Souffle.trop():
		await Souffle.pause()
	for k in dedans:
		manque[k] = est[k] * (vs[k].x + vs[k + 1].x) * 0.5 - est[k - 1] * (vs[k].x + vs[k - 1].x) * 0.5 \
			+ sud[k] * (vs[k].y + vs[k + q].y) * 0.5 - sud[k - q] * (vs[k].y + vs[k - q].y) * 0.5
	var po := PackedFloat32Array()
	po.resize(q * q)
	var elan := 1.7
	for tour in int(c["tours"]):
		if Souffle.trop():
			await Souffle.pause()
		for k in dedans:
			var e := est[k]
			var w := est[k - 1]
			var s := sud[k]
			var o := sud[k - q]
			var t := e + w + s + o
			if t > 0.0:
				po[k] += elan * ((e * po[k + 1] + w * po[k - 1] + s * po[k + q] + o * po[k - q] - manque[k]) / t - po[k])
	if Souffle.trop():
		await Souffle.pause()
	var rapide := float(c["rapide"])
	for k in la:
		if creux[k] <= 0.0:
			continue
		var i := k % q
		var j := k / q
		var v := vs[k]
		if i > 0 and i < q - 1 and j > 0 and j < q - 1:
			var gx := (po[k + 1] - po[k] if est[k] > 0.0 else 0.0) + (po[k] - po[k - 1] if est[k - 1] > 0.0 else 0.0)
			var gy := (po[k + q] - po[k] if sud[k] > 0.0 else 0.0) + (po[k] - po[k - q] if sud[k - q] > 0.0 else 0.0)
			var bord := smoothstep(0.0, 4.0, float(mini(mini(i, q - 1 - i), mini(j, q - 1 - j))))      # d'un morceau à l'autre, sans couture
			v -= Vector2(gx, gy) * 0.5 * bord
			if est[k] == 0.0 and v.x > 0.0 or est[k - 1] == 0.0 and v.x < 0.0:
				v.x *= 0.2
			if sud[k] == 0.0 and v.y > 0.0 or sud[k - q] == 0.0 and v.y < 0.0:
				v.y *= 0.2
			v = v.limit_length(rapide)
			# l'eau qui bute monte un peu, celle qui file baisse (Bernoulli)
			eau_y[k] += clampf((vs[k].length_squared() - v.length_squared()) / 19.6, -0.25 * minf(creux[k], 0.5), 0.14) * bord
		res[k] = Vector3(v.x, v.y, 0.0)
	if Souffle.trop():
		await Souffle.pause()
	var ec: Array = c["remous"]
	var nait := PackedFloat32Array()
	nait.resize(q * q)
	for k in la:
		var v := Vector2(res[k].x, res[k].y)
		var e := smoothstep(float(ec[0]), float(ec[1]), v.length() / sqrt(9.81 * maxf(creux[k], 0.06))) * smoothstep(0.5, 1.2, v.length())
		if k % q > 0 and k % q < q - 1 and k >= q and k < q * (q - 1):
			var tord := absf(res[k + 1].y - res[k - 1].y - res[k + q].x + res[k - q].x)
			if creux[k - 1] > 0.0 and creux[k + 1] > 0.0 and creux[k - q] > 0.0 and creux[k + q] > 0.0:
				e = maxf(e, smoothstep(0.7, 2.2, tord) * 0.8)
			elif niveaux[k] > 0.6:
				e = maxf(e, smoothstep(0.3, 1.2, vs[k].length()) * 0.75)      # contre une pierre
		nait[k] = e
	var mousse := nait.duplicate()
	for tour in 7:                            # elle part avec l'eau et se défait
		if Souffle.trop():
			await Souffle.pause()
		var neuf := nait.duplicate()
		for k in la:
			var v := Vector2(res[k].x, res[k].y)
			var d := v.length()
			if d < 0.2:
				continue
			v *= 1.4 / d
			var x := clampf(k % q - v.x, 0.0, q - 1.001)
			var y := clampf(k / q - v.y, 0.0, q - 1.001)
			var g := int(y) * q + int(x)
			var a := x - int(x)
			var b := y - int(y)
			neuf[k] = maxf(neuf[k], lerpf(lerpf(mousse[g], mousse[g + 1], a), lerpf(mousse[g + q], mousse[g + q + 1], a), b) * 0.84)
		mousse = neuf
	for k in la:
		res[k].z = mousse[k]
	_flux = res
	return res


## La profondeur d'eau (m) pour laquelle la vitesse du fil est donnée : la moyenne du lit à cet endroit.
func _moyenne(k: int) -> float:
	var i := k % (n * FIN + 1)
	var j := k / (n * FIN + 1)
	var e := _eaux[(1 + j / FIN) * int(donnees["cote"]) + 1 + i / FIN]
	return Vector2(profondeur_de(e.z, _lit[k].w, vue.conf["lits"])).x


## Les pierres qui dépassent de l'eau de ce morceau, en sommets du sol (x, y, rayon).
func _obstacles() -> Array:
	var res := []
	for o in donnees.get("objets", []):
		var def: Dictionary = Donnees.objets.get(o["id"], {})
		if str(def.get("categorie", "")) not in ["rocher", "bloc_mine", "craie_mine"]:
			continue
		var g: Vector2 = (o["pos"] / vue.carte.case_u - Vector2(m) * n) * FIN
		if g.x < -3 or g.y < -3 or g.x > n * FIN + 3 or g.y > n * FIN + 3 or eau(o["pos"]) < hauteur(o["pos"]):
			continue
		var nom: String = vue.modele_de(def, o["pos"])
		if nom == "" or not vue.existe(nom):
			continue
		var b: AABB = vue.maillage(nom).get_aabb()
		var e: float = vue.pose_de(def, nom, o["pos"], Vector3.ZERO).basis.get_scale().x
		if b.end.y * e > eau(o["pos"]) - hauteur(o["pos"]) - 0.1:      # une pierre noyée ne barre rien
			res.append(Vector3(g.x, g.y, (b.size.x + b.size.z) * 0.25 * e * FIN))
	return res


## Le courant en p, tel qu'il a été calculé (m/s).
func courant(p: Vector2) -> Vector2:
	if _flux.is_empty():
		return Vector2.ZERO
	var q := n * FIN + 1
	var g: Vector2 = (p / vue.carte.case_u - Vector2(m) * n) * FIN
	var i := clampi(int(g.x), 0, q - 2)
	var j := clampi(int(g.y), 0, q - 2)
	var k := j * q + i
	var v := _flux[k].lerp(_flux[k + 1], g.x - i).lerp(_flux[k + q].lerp(_flux[k + q + 1], g.x - i), g.y - j)
	return Vector2(v.x, v.y)


func _ajouter(vs, ns, cs, us, idx, matiere: String, ombre: bool, cu := PackedFloat32Array(), sorte := 0) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_NORMAL] = ns
	a[Mesh.ARRAY_COLOR] = cs
	a[Mesh.ARRAY_TEX_UV] = us
	a[Mesh.ARRAY_INDEX] = idx
	if not cu.is_empty():
		a[Mesh.ARRAY_CUSTOM0] = cu
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, 0 if cu.is_empty() else sorte << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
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
