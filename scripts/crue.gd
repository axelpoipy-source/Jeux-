extends Node2D
## L'eau d'une crue et la digue (data/perils.json « crue ») : la rivière se trouble, sort de son lit et
## couvre les terres basses autour de la cité, à une distance de la rive que donne scripts/perils.gd. La
## distance à l'eau qui coule est calculée une fois, par petites parts, dans une petite image que lit
## assets/shaders/crue.gdshader ; rien n'est dessiné tant qu'il n'y a ni crue ni digue.

var perils: Node = null
var _mat: ShaderMaterial = null
var _trempe: ShaderMaterial = null    # le bas d'un arbre, d'un rocher ou d'un mur, sous la surface
var _reflet: ShaderMaterial = null
var _sillage: ShaderMaterial = null
var _courant := Vector2.DOWN           # vers où court la rivière près de la cité
var _epaves: Array = []                # [dessin, place de départ] : troncs et branches emportés
var _temps := 0.0
var _noyes: Array = []                # [ce qui a le pied dans l'eau, ses deux dessins]
var _attente := 0.0
var _devant: Dictionary = {}          # numéro de lot -> l'eau devant ses murs, ou sur le champ noyé
var _zone := Rect2()
var _calcul: Souffle.Travail = null
var _pour := []                       # ce que montre le champ calculé : [lots, digue]
var _eau := 0.0                       # étendue montrée, qui rejoint celle du compte sans saut
var _trouble := 0.0
var _craque := 6.0                    # avant le prochain craquement de bois
var _deborde := -1                   # numéro de la crue dont on a entendu l'eau sortir du lit
var _image: Image = null


func configurer(p: Node) -> void:
	perils = p
	var d: Dictionary = perils.decl("crue")["dessin"]
	z_index = int(d["z"])
	z_as_relative = false
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://assets/shaders/crue.gdshader")
	for c in d["couleurs"]:
		_mat.set_shader_parameter(c, Donnees.couleur(str(d["couleurs"][c])))
	_mat.set_shader_parameter("etendue_max", float(perils.decl("crue")["etendue_u"][1]) + 16.0)
	_mat.set_shader_parameter("autour", float(perils.decl("crue")["digue"]["autour_u"]))
	material = _mat
	_trempe = _mat.duplicate()
	_trempe.set_shader_parameter("couche", 1)
	_trempe.set_shader_parameter("creux", float(d["mur_u"]))
	_reflet = _trempe.duplicate()
	_reflet.set_shader_parameter("couche", 2)
	_sillage = _trempe.duplicate()
	_sillage.set_shader_parameter("couche", 3)
	_regler("vitesse", float(d["courant_u_s"]))
	_regler("rempart", float(d["rempart_u"]))
	visible = false


func _process(delta: float) -> void:
	if Etat.cite.is_empty():
		visible = false
		return
	var crue: bool = perils.en_cours("crue")
	var digue: Dictionary = perils.etat()["digue"]
	if not crue and digue.is_empty() and _trouble <= 0.0:
		visible = false
		_suivre_les_pieds()
		_rendre_le_decor()
		return
	var pour := [perils.actif()["menaces"].duplicate() if crue else [], digue.get("k", []).duplicate()]
	if pour != _pour and (_calcul == null or not crue or _calcul.fini) and (crue or not digue.is_empty()):
		_pour = pour
		_calcul = Souffle.Travail.new(_champ.bind(_lots(pour[0] + pour[1]), _lots(pour[1])))
	if _calcul != null and not _calcul.fini:
		if _calcul.avancer(2.0) and _calcul.resultat is ImageTexture:
			_regler("champ", _calcul.resultat)
			_regler("courant", _courant)
			_regler("zone", Vector4(_zone.position.x, _zone.position.y, _zone.size.x, _zone.size.y))
			visible = true
			queue_redraw()
	elif _calcul != null:
		visible = true
	_eau = lerpf(_eau, perils.etendue(), minf(1.0, delta * 1.5))
	_trouble = move_toward(_trouble, 1.0 if crue else 0.0, delta / 12.0)
	_regler("eau", _eau)
	_mat.set_shader_parameter("trouble", _trouble)
	_regler("digue_l", float(digue.get("l", 0.0)))
	_regler("digue_n", float(digue.get("n", 0.0)))
	_suivre_les_pieds()
	_charrier(delta)
	_sonner(delta)
	_attente -= delta
	if _attente <= 0.0:
		_attente = 0.5
		_tremper_le_decor()


func _regler(nom: String, v) -> void:
	for m in [_mat, _trempe, _reflet, _sillage]:
		m.set_shader_parameter(nom, v)


# ------------------------------------------------------------------ ce qui se dresse dans l'eau
## Arbres, buissons, rochers et bâtiments ont le pied sous la surface, l'écume autour et leur reflet devant
## (Axel, 24/12 : « on dirait que les arbres sont au-dessus de l'eau »).
func _tremper_le_decor() -> void:
	var carte: Node2D = perils.cite.carte
	_noyes = _noyes.filter(func(x): return is_instance_valid(x[0]) and is_instance_valid(x[1]))
	if _eau < 6.0:
		if not _noyes.is_empty():
			_rendre_le_decor()
		return
	var deja := {}
	for x in _noyes:
		deja[x[0]] = true
	for o in carte.autour(carte.regard, 640.0):
		if deja.has(o) or o.sprite == null or not o.visible or o.def.has("comportement") or o.def.has("aquatique") or not mouille(o.position):
			continue
		var t: Texture2D = o.sprite.sprite_frames.get_frame_texture(o.sprite.animation, o.sprite.frame)
		if t == null:
			continue
		var e: Array = Donnees.emprises.get(str(o.def["id"]), [])
		var demi: float = maxf(absf(float(e[4])), absf(float(e[5]))) if e.size() > 5 else t.get_size().x * 0.3
		_tremper(o, t, o.sprite.offset, o.sprite.flip_h, demi)
		o.dans_la_crue = true
		o.queue_redraw()


func _tremper(o: Node2D, t: Texture2D, offset: Vector2, flip: bool, demi: float) -> void:
	var paire := []
	if demi >= 6.0:
		var n := Node2D.new()
		n.material = _sillage
		n.z_as_relative = false
		n.z_index = z_index + 1
		n.draw.connect(func(): n.draw_rect(Rect2(-demi - 60.0, -demi - 80.0, demi * 2.0 + 120.0, demi * 2.0 + 140.0), Color(clampf(demi, 2.0, 128.0) / 128.0, 1, 1)))
		o.add_child(n)
		paire.append(n)
	for m in [_reflet, _trempe]:
		var s := Sprite2D.new()
		s.centered = false
		s.texture = t
		s.offset = offset
		s.flip_h = flip
		s.material = m
		s.self_modulate = Color(clampf(demi, 2.0, 128.0) / 128.0, 1, 1)
		if m == _reflet:
			s.scale.y = -0.7
			s.position.y = -1.7 * float(perils.decl("crue")["dessin"]["mur_u"])      # il naît à la surface
			s.z_as_relative = false
			s.z_index = z_index + 1
		o.add_child(s)
		paire.append(s)
	_noyes.append([o] + paire)


func _rendre_le_decor() -> void:
	for x in _noyes:
		for s in x.slice(1):
			if is_instance_valid(s):
				s.queue_free()
		if is_instance_valid(x[0]) and "dans_la_crue" in x[0]:
			x[0].dans_la_crue = false
			x[0].queue_redraw()
	_noyes.clear()


func _lots(ks: Array) -> Array:
	return ks.map(func(k): return perils._lot(int(k))).filter(func(l): return not l.is_empty()).map(perils.emprise)


## Image de la région : rouge, la distance à l'eau qui coule ; vert, la distance aux bâtiments de la digue ;
## bleu, l'eau dormante
## (255 unités au plus). Deux passes de proche en proche, comme une tache qui s'étale.
func _champ(tous: Array, gardes: Array) -> ImageTexture:
	if tous.is_empty():
		return null
	var d: Dictionary = perils.decl("crue")["dessin"]
	var pas := float(d["pas_u"])
	var r: Rect2 = tous[0]
	for z in tous:
		r = r.merge(z)
	r = r.grow(float(d["bord_u"]))
	var i0 := floori(r.position.x / pas)
	var j0 := floori(r.position.y / pas)
	var w := ceili(r.end.x / pas) - i0 + 1
	var h := ceili(r.end.y / pas) - j0 + 1
	var carte: Node2D = perils.cite.carte
	var eaux: Array = perils.decl("crue")["eaux"]
	var dist := PackedFloat32Array()
	dist.resize(w * h)
	var calme := PackedByteArray()       # l'eau d'un lac ou de la mer, qui ne déborde pas
	calme.resize(w * h)
	for j in h:
		for i in w:
			var eau := int(carte.sommet(i0 + i, j0 + j)[1])
			dist[j * w + i] = 0.0 if float(eau) in eaux else 255.0
			calme[j * w + i] = 1 if eau != 0 and dist[j * w + i] > 0.0 else 0
		if Souffle.trop():
			await Souffle.pause()
	var biais := pas * sqrt(2.0)
	for sens in [1, -1]:
		for jj in h:
			var j: int = jj if sens == 1 else h - 1 - jj
			for ii in w:
				var i: int = ii if sens == 1 else w - 1 - ii
				var v := dist[j * w + i]
				if i - sens >= 0 and i - sens < w:
					v = minf(v, dist[j * w + i - sens] + pas)
				if j - sens >= 0 and j - sens < h:
					var y: int = (j - sens) * w
					v = minf(v, dist[y + i] + pas)
					if i > 0:
						v = minf(v, dist[y + i - 1] + biais)
					if i < w - 1:
						v = minf(v, dist[y + i + 1] + biais)
				dist[j * w + i] = v
			if Souffle.trop():
				await Souffle.pause()
	_mesurer_le_courant(dist, w)
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	for j in h:
		for i in w:
			var p := Vector2(i0 + i, j0 + j) * pas
			var g := 255.0
			for z in gardes:
				g = minf(g, p.distance_to(p.clamp(z.position, z.end)))
			img.set_pixel(i, j, Color(dist[j * w + i] / 255.0, g / 255.0, float(calme[j * w + i])))
		if Souffle.trop():
			await Souffle.pause()
	_zone = Rect2(Vector2(i0, j0) * pas, Vector2(w, h) * pas)
	_image = img
	return ImageTexture.create_from_image(img)


## La rivière coule dans sa longueur : l'axe de ses cases, descendant.
func _mesurer_le_courant(dist: PackedFloat32Array, w: int) -> void:
	var m := Vector2.ZERO
	var n := 0
	for k in dist.size():
		if dist[k] == 0.0:
			m += Vector2(k % w, k / w)
			n += 1
	if n < 3:
		return
	m /= n
	var xx := 0.0
	var yy := 0.0
	var xy := 0.0
	for k in dist.size():
		if dist[k] == 0.0:
			var q := Vector2(k % w, k / w) - m
			xx += q.x * q.x
			yy += q.y * q.y
			xy += q.x * q.y
	_courant = Vector2.from_angle(0.5 * atan2(2.0 * xy, xx - yy))
	if _courant.y < 0.0:
		_courant = -_courant


# ------------------------------------------------------------------ ce que l'eau emporte
func _charrier(delta: float) -> void:
	_temps += delta
	var d: Dictionary = perils.decl("crue")["dessin"]
	if _eau < 20.0 or not _zone.has_area():
		for x in _epaves:
			x[0].queue_free()
		_epaves.clear()
		return
	if _epaves.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([Etat.graine, "epaves", perils.actif().get("k", 0)])
		for i in int(d["epaves_max"]):
			var id := str(d["epaves"][i % d["epaves"].size()])
			var modele := FabriqueSprites.creer(Donnees.objets[id]["sprite"])
			var t := modele.sprite_frames.get_frame_texture(modele.animation, 0)
			modele.free()
			var s := Epave.new()
			s.preparer(t, float(d["epave_hors_de_l_eau"]), rng.randf() < 0.5)
			s.set_meta("modele3d", [id, rng.randf() * TAU, "flotte"])
			perils.cite.carte.objets.add_child(s)
			_epaves.append([s, Vector2(rng.randf(), rng.randf())])
	# ils filent autour de ce qu'on regarde, et reviennent par l'autre bord, hors de la vue
	var autour := Vector2(d["epaves_autour_u"][0], d["epaves_autour_u"][1])
	var coin: Vector2 = perils.cite.carte.regard - autour
	var murs := _murs_noyes()
	for x in _epaves:
		var p: Vector2 = coin + (x[1] * autour * 2.0 + _courant * _temps * float(d["courant_u_s"]) - coin).posmodv(autour * 2.0)
		x[0].position = p + Vector2(0, roundf(sin(_temps * 3.0 + p.x * 0.05) * 2.0) / 2.0)
		x[0].visible = hauteur(p) > 9.0
		if x[0].visible and murs.any(func(q): return absf(q.x - p.x) < 34.0 and absf(q.y - p.y) < 16.0):
			Sons.moment("debris", p)


## Un tronc ou une branche à demi noyé, son écume devant lui.
class Epave extends Node2D:
	var _t: Texture2D
	var _part := 0.6
	var _miroir := false

	func preparer(t: Texture2D, part: float, miroir: bool) -> void:
		_t = t
		_part = part
		_miroir = miroir

	func _draw() -> void:
		var h := roundf(_t.get_size().y * _part)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if _miroir else 1.0, 1.0))
		draw_texture_rect_region(_t, Rect2(-roundf(_t.get_size().x / 2.0), -h, _t.get_size().x, h), Rect2(0, 0, _t.get_size().x, h))
		var c := Donnees.couleur("sable_3")
		c.a = 0.8
		var l := _t.get_size().x * 0.36
		for i in 7:
			draw_rect(Rect2(roundf(-l + l * 2.0 * i / 6.0), -1.0 + (i % 2), l / 4.0, 1.0), c)


# ------------------------------------------------------------------ ce qu'on entend (scripts/sons.gd)
## Au milieu des bâtiments noyés les plus proches ; les champs n'ont pas de murs.
func _murs_noyes() -> Array:
	if not perils.en_cours("crue"):
		return []
	return perils.actif()["noyes"].filter(func(k): return perils.noye(int(k))).map(func(k): return perils._lot(int(k))) \
		.filter(func(l): return l["t"] != "champs").map(func(l): return perils.cite._pos(l))


## L'eau sort du lit une fois ; puis, de temps en temps, le bois craque ou un tronc cogne un mur.
func _sonner(delta: float) -> void:
	if not perils.en_cours("crue"):
		return
	var a: Dictionary = perils.actif()
	var monte := float(a["t"]) - float(perils.decl("crue")["annonce_s"])
	if _deborde != int(a["k"]) and monte > 3.0:
		_deborde = int(a["k"])
		if monte < 12.0 and grondement(perils.cite.carte.regard, 420.0) > 0.0:      # pas en rouvrant une partie
			Sons.moment("crue_deborde")
	_craque -= delta
	if _craque > 0.0:
		return
	_craque = Sons.prochain("bois_craque")
	var murs := _murs_noyes()
	if murs.is_empty():
		return
	var ici: Vector2 = perils.cite.carte.regard
	murs.sort_custom(func(x, y): return x.distance_squared_to(ici) < y.distance_squared_to(ici))
	Sons.moment("bois_craque", murs[0])


## Force du grondement à ce point : dès l'annonce, puis de plus en plus fort, tant qu'on est à portee de l'eau.
func grondement(p: Vector2, portee: float) -> float:
	if _image == null or not visible or _trouble <= 0.0:
		return 0.0
	var dedans := p.clamp(_zone.position, _zone.end)
	var c := _image.get_pixelv(Vector2i(((dedans - _zone.position) / float(perils.decl("crue")["dessin"]["pas_u"])).round()).clamp(Vector2i.ZERO, _image.get_size() - Vector2i.ONE))
	var loin := maxf(0.0, c.r8 - _eau) + p.distance_to(dedans)
	return _trouble * (0.35 + 0.65 * perils.niveau()) * clampf(1.0 - loin / portee, 0.0, 1.0)


## L'eau contre les murs d'une maison noyée proche.
func remous(p: Vector2, portee: float) -> float:
	var pres := portee
	for q in _murs_noyes():
		pres = minf(pres, p.distance_to(q))
	return 1.0 - pres / portee


## Hauteur de la crue sur un pied posé là, comme dans crue.gdshader.
func hauteur(p: Vector2) -> float:
	if not mouille(p):
		return 0.0
	var c := _image.get_pixelv(Vector2i(((p - _zone.position) / float(perils.decl("crue")["dessin"]["pas_u"])).round()).clamp(Vector2i.ZERO, _image.get_size() - Vector2i.ONE))
	var b := (p - _zone.position).min(_zone.end - p)
	return float(perils.decl("crue")["dessin"]["mur_u"]) * smoothstep(-6.0, 14.0, _eau * smoothstep(20.0, 150.0, minf(b.x, b.y)) - c.r8)


## À combien d'unités de l'eau est ce point : négatif s'il est déjà dedans, INF sans crue.
func recul(p: Vector2) -> float:
	if _image == null or not visible or _eau < 6.0 or not _zone.has_point(p):
		return INF
	var c := _image.get_pixelv(Vector2i(((p - _zone.position) / float(perils.decl("crue")["dessin"]["pas_u"])).round()).clamp(Vector2i.ZERO, _image.get_size() - Vector2i.ONE))
	return c.r8 - _eau if c.r8 < 255 and not _derriere_la_digue(c) else INF


## L'eau de la crue couvre-t-elle ce point (pour ceux qui y pataugent, scripts/dans_l_eau.gd) ?
func mouille(p: Vector2) -> bool:
	if _image == null or not visible or _eau < 12.0 or not _zone.has_point(p):
		return false
	var c := _image.get_pixelv(Vector2i(((p - _zone.position) / float(perils.decl("crue")["dessin"]["pas_u"])).round()).clamp(Vector2i.ZERO, _image.get_size() - Vector2i.ONE))
	return c.r8 > 0 and c.r8 < _eau - 6.0 and not _derriere_la_digue(c)


## Pour la 3D : [profondeur de l'eau en ce point, de 0 à 1 ; distance à son bord, en unités], sans à-coups d'une case à l'autre.
func nappe(p: Vector2) -> Vector2:
	if _image == null or not _zone.has_point(p):
		return Vector2.ZERO
	var g := (p - _zone.position) / float(perils.decl("crue")["dessin"]["pas_u"])
	var fin := _image.get_size() - Vector2i.ONE
	var a := Vector2i(g.floor()).clamp(Vector2i.ZERO, fin)
	var b := (a + Vector2i.ONE).clamp(Vector2i.ZERO, fin)
	var f := g - Vector2(a)
	var c := _image.get_pixelv(a).lerp(_image.get_pixel(b.x, a.y), f.x).lerp(_image.get_pixel(a.x, b.y).lerp(_image.get_pixelv(b), f.x), f.y)
	var bord := (p - _zone.position).min(_zone.end - p)
	var w := _eau * smoothstep(20.0, 150.0, minf(bord.x, bord.y)) - c.r8
	var digue: Dictionary = perils.etat()["digue"]
	if float(digue.get("n", 0.0)) >= 1.0:
		w = minf(w, maxf(float(digue["l"]) - c.r8, c.g8 - float(perils.decl("crue")["digue"]["autour_u"])))
	w -= 60.0 * smoothstep(0.2, 0.9, c.b)          # un lac ne déborde pas
	return Vector2(smoothstep(-6.0, 14.0, w), maxf(0.0, w + 6.0))


## Où passe la digue : des points de son talus, tous les pas_u unités, et la direction qu'elle y suit.
func talus(pas_u: float) -> Array:
	var digue: Dictionary = perils.etat()["digue"]
	if _image == null or digue.is_empty():
		return []
	var pas := float(perils.decl("crue")["dessin"]["pas_u"])
	var autour := float(perils.decl("crue")["digue"]["autour_u"])
	var loin := float(perils.decl("crue")["etendue_u"][1]) + 16.0
	var bord := func(q: Vector2i) -> float:              # positif : derrière la digue
		var c := _image.get_pixelv(q.clamp(Vector2i.ZERO, _image.get_size() - Vector2i.ONE))
		return minf(c.r8 - float(digue["l"]), autour - c.g8)
	var l: Array = []
	for j in _image.get_height() - 1:
		for i in _image.get_width() - 1:
			var v := [bord.call(Vector2i(i, j)), bord.call(Vector2i(i + 1, j)), bord.call(Vector2i(i + 1, j + 1)), bord.call(Vector2i(i, j + 1))]
			var coins := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
			var pts: Array = []
			for k in 4:
				var a: float = v[k]
				var b: float = v[(k + 1) % 4]
				if (a > 0.0) != (b > 0.0):
					pts.append((coins[k] as Vector2).lerp(coins[(k + 1) % 4], a / (a - b)))
			if pts.size() < 2:
				continue
			var de: Vector2 = _zone.position + pts[0] * pas
			var la: Vector2 = _zone.position + pts[1] * pas
			var c := _image.get_pixel(i, j)
			if c.r8 >= loin or c.r8 == 0 or c.b > 0.5:
				continue
			var n := maxi(1, roundi(de.distance_to(la) / pas_u))
			for k in n:
				l.append([de.lerp(la, (k + 0.5) / n), de.angle_to_point(la), de.distance_to(la) / n])
	return l


func _derriere_la_digue(c: Color) -> bool:
	var digue: Dictionary = perils.etat()["digue"]
	return float(digue.get("n", 0.0)) >= 1.0 and c.r8 > float(digue["l"]) and c.g8 < float(perils.decl("crue")["digue"]["autour_u"])


func _draw() -> void:
	if _zone.has_area():
		draw_rect(_zone.grow(-float(perils.decl("crue")["dessin"]["pas_u"])), Color.WHITE)


## Les murs ont les pieds dans l'eau, les champs sont dessous : une nappe posée sur le dessin du champ noyé,
## pour que ceux qui passent devant restent devant.
func _suivre_les_pieds() -> void:
	var noyes: Array = perils.actif().get("noyes", []) if perils.en_cours("crue") else []
	for k in noyes:
		var lot = perils.cite._noeuds.get(int(k))
		if not is_instance_valid(lot) or lot.texture == null or is_instance_valid(_devant.get(int(k))):
			continue
		if perils._lot(int(k)).get("t", "") == "champs":
			var n := Node2D.new()
			n.material = _mat
			n.draw.connect(_couvrir_le_champ.bind(n, int(k)))
			lot.add_child(n)
			_devant[int(k)] = n
		else:
			_tremper(lot, lot.texture, lot.offset, lot.flip_h, lot.texture.get_size().x * 0.42)
			_devant[int(k)] = _noyes[-1][-1]
	if noyes.is_empty() and not _devant.is_empty():
		for k in _devant:
			if is_instance_valid(_devant[k]):
				_devant[k].queue_free()
		_devant.clear()


func _couvrir_le_champ(n: Node2D, k: int) -> void:
	var l: Dictionary = perils._lot(k)
	if l.is_empty():
		return
	var r: Rect2 = perils.cite.zone_de(l)
	r.position -= perils.cite._pos(l)
	n.draw_rect(r, Color(1, 1, 1, 0.65))
