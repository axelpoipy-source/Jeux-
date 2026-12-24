extends Node2D
## L'eau d'une crue et la digue (data/perils.json « crue ») : la rivière se trouble, sort de son lit et
## couvre les terres basses autour de la cité, à une distance de la rive que donne scripts/perils.gd. La
## distance à l'eau qui coule est calculée une fois, par petites parts, dans une petite image que lit
## assets/shaders/crue.gdshader ; rien n'est dessiné tant qu'il n'y a ni crue ni digue.

var perils: Node = null
var _mat: ShaderMaterial = null
var _devant: Dictionary = {}          # numéro de lot -> l'eau devant ses murs, ou sur le champ noyé
var _zone := Rect2()
var _calcul: Souffle.Travail = null
var _pour := []                       # ce que montre le champ calculé : [lots, digue]
var _eau := 0.0                       # étendue montrée, qui rejoint celle du compte sans saut
var _trouble := 0.0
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
		return
	var pour := [perils.actif()["menaces"].duplicate() if crue else [], digue.get("k", []).duplicate()]
	if pour != _pour and (_calcul == null or not crue or _calcul.fini) and (crue or not digue.is_empty()):
		_pour = pour
		_calcul = Souffle.Travail.new(_champ.bind(_lots(pour[0] + pour[1]), _lots(pour[1])))
	if _calcul != null and not _calcul.fini:
		if _calcul.avancer(2.0) and _calcul.resultat is ImageTexture:
			_mat.set_shader_parameter("champ", _calcul.resultat)
			_mat.set_shader_parameter("zone", Vector4(_zone.position.x, _zone.position.y, _zone.size.x, _zone.size.y))
			visible = true
			queue_redraw()
	elif _calcul != null:
		visible = true
	_eau = lerpf(_eau, perils.etendue(), minf(1.0, delta * 1.5))
	_trouble = move_toward(_trouble, 1.0 if crue else 0.0, delta / 12.0)
	_mat.set_shader_parameter("eau", _eau)
	_mat.set_shader_parameter("trouble", _trouble)
	_mat.set_shader_parameter("digue_l", float(digue.get("l", 0.0)))
	_mat.set_shader_parameter("digue_n", float(digue.get("n", 0.0)))
	_suivre_les_pieds()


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


## L'eau de la crue couvre-t-elle ce point (pour ceux qui y pataugent, scripts/dans_l_eau.gd) ?
func mouille(p: Vector2) -> bool:
	if _image == null or not visible or _eau < 12.0 or not _zone.has_point(p):
		return false
	var c := _image.get_pixelv(Vector2i(((p - _zone.position) / float(perils.decl("crue")["dessin"]["pas_u"])).round()).clamp(Vector2i.ZERO, _image.get_size() - Vector2i.ONE))
	var digue: Dictionary = perils.etat()["digue"]
	if float(digue.get("n", 0.0)) >= 1.0 and c.r8 > float(digue["l"]) and c.g8 < float(perils.decl("crue")["digue"]["autour_u"]):
		return false
	return c.r8 > 0 and c.r8 < _eau - 6.0


func _draw() -> void:
	if _zone.has_area():
		draw_rect(_zone.grow(-float(perils.decl("crue")["dessin"]["pas_u"])), Color.WHITE)


## Les murs ont les pieds dans l'eau, les champs sont dessous : une bande d'eau par bâtiment noyé, posée sur
## son dessin pour que ceux qui passent devant restent devant.
func _suivre_les_pieds() -> void:
	var noyes: Array = perils.actif().get("noyes", []) if perils.en_cours("crue") else []
	for k in noyes:
		var maison = perils.cite._noeuds.get(int(k))
		if is_instance_valid(maison) and not is_instance_valid(_devant.get(int(k))):
			var n := Node2D.new()
			n.material = _mat
			n.draw.connect(_dessiner_devant.bind(n, int(k)))
			maison.add_child(n)
			_devant[int(k)] = n
	if noyes.is_empty() and not _devant.is_empty():
		for k in _devant:
			if is_instance_valid(_devant[k]):
				_devant[k].queue_free()
		_devant.clear()


func _dessiner_devant(n: Node2D, k: int) -> void:
	var l: Dictionary = perils._lot(k)
	if l.is_empty():
		return
	var champ: bool = l["t"] == "champs"
	var r: Rect2 = perils.cite.zone_de(l)
	r.position -= perils.cite._pos(l)
	if not champ:
		var haut := float(perils.decl("crue")["dessin"]["mur_u"])
		r = Rect2(r.position.x, -haut, r.size.x, haut + 2.0)
	n.draw_rect(r, Color(1, 1, 1, 0.65 if champ else 1.0))
