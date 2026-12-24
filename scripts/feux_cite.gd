extends Node2D
## Ce qu'on voit des dangers sur les maisons de la cité (data/perils.json) : flammes, fumée et murs qui
## noircissent, ruines en attendant les bâtisseurs, signe au-dessus des maisons où l'on est malade. Suit
## l'état de scripts/perils.gd ; ne décide de rien.

const ObjetCarte := preload("res://scripts/objet_carte.gd")

var perils: Node = null
var _brasiers: Dictionary = {}        # numéro de lot -> {"lot": son dessin, "noeuds": flammes, fumée, lumière}
var _ruines: Dictionary = {}          # numéro de lot -> dessin de la ruine
var _signes: Node2D = null
var _malades: Array = []              # points où se dessine le signe
var _temps := 0.0


func configurer(p: Node) -> void:
	perils = p
	_signes = Node2D.new()
	_signes.z_index = 47
	_signes.z_as_relative = false
	_signes.draw.connect(_dessiner_signes)
	add_child(_signes)
	perils.change.connect(_suivre)
	perils.cite.changee.connect(_suivre)


func _process(delta: float) -> void:
	_temps += delta
	var cycle = perils.cite.carte.cycle
	var jour: float = cycle.force_des_feux() if cycle != null else 1.0      # en plein jour, une lueur seulement
	for k in _brasiers:
		var b: Dictionary = _brasiers[k]
		if is_instance_valid(b["lumiere"]):
			b["lumiere"].energy = b["energie"] * jour * (1.0 + 0.12 * sin(_temps * 11.0 + k) + 0.08 * sin(_temps * 6.7))
	if not _malades.is_empty():
		_signes.queue_redraw()


func _suivre() -> void:
	if Etat.cite.is_empty():
		return
	_suivre_feux()
	_suivre_ruines()
	_suivre_malades()


# ------------------------------------------------------------------ le feu
func _suivre_feux() -> void:
	var d: Dictionary = perils.decl("incendie")["dessin"]
	var vus := {}
	for f in perils.actif().get("feux", []):
		var k := int(f["k"])
		var maison = perils.cite._noeuds.get(k)
		if not is_instance_valid(maison) or maison.texture == null:
			continue
		vus[k] = true
		if _brasiers.has(k) and not is_instance_valid(_brasiers[k]["lumiere"]):
			_brasiers.erase(k)
		if not _brasiers.has(k):
			_brasiers[k] = _embraser(maison, k, d)
		# le feu grandit avec les dégâts et baisse sous les seaux
		var force := clampf(0.25 + float(f["b"]) * 1.6, 0.0, 1.0) * (1.0 - 0.75 * float(f["e"]))
		var flammes: Array = _brasiers[k]["flammes"]
		for i in flammes.size():
			flammes[i].visible = i == 0 or force > float(i) / flammes.size()
		_brasiers[k]["energie"] = float(d["lumiere"]["energie"]) * (0.4 + 0.6 * force)
		var n := 1.0 - float(d["noircir"]) * float(f["b"])
		maison.self_modulate = Color(n, n, n)
	for k in _brasiers.keys():
		if not vus.has(k):
			for x in _brasiers[k]["flammes"] + [_brasiers[k]["lumiere"], _brasiers[k]["fumee"]]:
				if is_instance_valid(x):
					x.queue_free()
			var maison = perils.cite._noeuds.get(k)
			if is_instance_valid(maison) and not perils.en_ruine(k):
				maison.create_tween().tween_property(maison, "self_modulate", Color.WHITE, 20.0)   # la suie part avec le temps
			_brasiers.erase(k)


func _embraser(maison: Sprite2D, k: int, d: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, "flammes", k])
	var t := maison.texture.get_size()
	var flammes := []
	# d'abord le faîte du toit, puis la porte et les coins
	for x in [[0.05, 0.62, "flamme"], [-0.26, 0.42, "petite"], [0.27, 0.45, "petite"], [-0.1, 0.12, "petite"], [0.2, 0.2, "flamme"], [-0.24, 0.66, "petite"]]:
		var s := ObjetCarte.sprite_flamme(str(d[x[2]]))
		s.position = Vector2((float(x[0]) + rng.randf_range(-0.04, 0.04)) * t.x, -float(x[1]) * t.y).round()
		s.frame = rng.randi_range(0, 7)
		s.flip_h = rng.randf() < 0.5
		maison.add_child(s)
		flammes.append(s)
	var fumee := CPUParticles2D.new()
	fumee.texture = Donnees.texture("sprites/perils/fumee.png")
	fumee.amount = 16
	fumee.lifetime = 3.6
	fumee.preprocess = 1.0
	fumee.position = Vector2(0, -t.y * 0.8)
	fumee.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	fumee.emission_rect_extents = Vector2(t.x * 0.25, 3)
	fumee.direction = Vector2(0.25, -1)
	fumee.spread = 14.0
	fumee.gravity = Vector2(5, -6)
	fumee.initial_velocity_min = 9.0
	fumee.initial_velocity_max = 16.0
	fumee.scale_amount_min = 0.6
	fumee.scale_amount_max = 1.2
	var fondu := Gradient.new()
	fondu.set_color(0, Color(1, 1, 1, 0.75))
	fondu.set_color(1, Color(1, 1, 1, 0.0))
	fumee.color_ramp = fondu
	fumee.z_index = 1
	maison.add_child(fumee)
	var l := PointLight2D.new()
	l.texture = _halo(int(d["lumiere"]["rayon_px"]))
	l.color = Donnees.couleur(str(d["lumiere"]["couleur"]))
	l.position = Vector2(0, -t.y * 0.4)
	l.energy = 0.0
	maison.add_child(l)
	return {"flammes": flammes, "fumee": fumee, "lumiere": l, "energie": 0.3}


static var _texture_halo: GradientTexture2D = null


static func _halo(r: int) -> GradientTexture2D:
	if _texture_halo == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		_texture_halo = GradientTexture2D.new()
		_texture_halo.gradient = g
		_texture_halo.fill = GradientTexture2D.FILL_RADIAL
		_texture_halo.fill_from = Vector2(0.5, 0.5)
		_texture_halo.fill_to = Vector2(1.0, 0.5)
		_texture_halo.width = r * 2
		_texture_halo.height = r * 2
	return _texture_halo


# ------------------------------------------------------------------ ce qui reste
## Une ruine se voit jusqu'à ce que les bâtisseurs reprennent la parcelle, ou que le joueur la retire.
func _suivre_ruines() -> void:
	var e: Dictionary = perils.etat()
	var cite: Node2D = perils.cite
	if not e["ruines"].is_empty():
		e["ruines"] = e["ruines"].filter(func(x):
			var l: Dictionary = perils._lot(int(x[0]))
			return not l.is_empty() and not cite.bati(l) and not cite.en_chantier(l))
	var vus := {}
	for x in e["ruines"]:
		var k := int(x[0])
		vus[k] = true
		if _ruines.has(k):
			continue
		var l: Dictionary = perils._lot(k)
		var s := Sprite2D.new()
		s.texture = Donnees.texture("sprites/perils/ruine_%s.png" % x[1])
		s.centered = false
		s.offset = Vector2(-int(s.texture.get_size().x) / 2, -s.texture.get_size().y)
		s.position = cite._pos(l)
		s.flip_h = l["f"]
		cite.carte.objets.add_child(s)
		_ruines[k] = s
		_montrer_le_plan(k, false)
	for k in _ruines.keys():
		if not vus.has(k):
			_ruines[k].queue_free()
			_ruines.erase(k)
			_montrer_le_plan(k, true)


## D'en haut, le plan de la maison à rebâtir ne cache pas la ruine.
func _montrer_le_plan(k: int, oui: bool) -> void:
	var plan = perils.cite._noeuds.get(k)
	if is_instance_valid(plan):
		plan.self_modulate = Color.WHITE if oui else Color(1, 1, 1, 0)


# ------------------------------------------------------------------ la maladie
func _suivre_malades() -> void:
	var avant := _malades.size()
	_malades = []
	if perils.en_cours("maladie"):
		# autant de maisons marquées qu'il y a de malades, et toujours les mêmes d'abord
		var maisons: Array = perils.cite.lots().filter(func(l): return l["t"] == "maisons" and perils.cite.bati(l))
		var k0 := int(perils.actif()["k"])
		maisons.sort_custom(func(a, b): return hash([int(a["k"]), k0]) < hash([int(b["k"]), k0]))
		for l in maisons.slice(0, ceili(maisons.size() * float(perils.actif()["m"]))):
			var n = perils.cite._noeuds.get(int(l["k"]))
			_malades.append(perils.cite._pos(l) - Vector2(0, (n.texture.get_size().y if is_instance_valid(n) and n.texture else 50.0) + 4.0))
	if avant != _malades.size():
		_signes.queue_redraw()


func _dessiner_signes() -> void:
	var t := Donnees.texture(str(perils.decl("maladie")["dessin"]["signe"]))
	for p in _malades:
		var haut := roundf(sin(_temps * 2.0 + p.x) * 3.0) / 2.0
		var c: Vector2 = p + Vector2(0, haut)
		_signes.draw_circle(c, 14.0, Donnees.couleur("brun_1"))
		_signes.draw_circle(c, 13.0, Donnees.couleur("sable_3"))
		_signes.draw_texture_rect(t, Rect2(c - Vector2(10, 11), Vector2(20, 20)), false)
