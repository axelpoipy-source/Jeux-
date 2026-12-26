extends Node2D
## Un homme à cheval, ou deux hommes dans un char de guerre, sur le champ de bataille (idée 4 de la guerre, 26/12).
## scripts/champ_de_bataille.gd et scripts/convois.gd lui parlent comme à un soldat : l'homme en selle en est un
## (Troupe.Soldat), assis. Réglages : data/combat.json « montures » ; assise image par image : data/montures.json ;
## dessins : outils/assets_cavalerie.py.

const Troupe := preload("res://scripts/troupe.gd")
const ALLURES := {"repos": 0, "trot": 1, "galop": 2}

static var _images: Dictionary = {}              # feuille -> images partagées

var choisi := false:                             # le joueur l'a choisi : un anneau à ses pieds
	set(x):
		if x != choisi:
			choisi = x
			queue_redraw()
var _voulu: Dictionary = {}
var _c: Dictionary = {}
var _vue := "face"
var _chevaux: Array = []                         # [cheval, son tapis ou null]
var _char: AnimatedSprite2D = null
var _hommes: Array = []                          # le combattant, puis le cocher
var _pas := 0.0                                  # chemin parcouru par les sabots
var _dernier := Vector2.ZERO


static func conf() -> Dictionary:
	return Donnees.combat["montures"]


func configurer(graine: int, v: Dictionary, vitesse: float) -> void:
	_c = conf()["sortes"][str(v["monture"])]
	position = v.get("de", v["p"])
	_dernier = position
	var tapis := Donnees.couleur(str(conf()["tapis"].get(str(v.get("couleur", "")), conf()["tapis"][""])))
	for i in int(_c["chevaux"]):
		var s := _feuille("cheval_attele" if _c.has("char") else "cheval_monte")
		s.speed_scale = 1.0
		var t: AnimatedSprite2D = null
		if not _c.has("char"):
			t = _feuille("tapis")
			t.modulate = tapis
			s.add_child(t)
		var robes: Array = conf()["robes"]          # jamais deux bêtes tout à fait pareilles
		var robe: Array = robes[absi(hash([graine, "robe", i])) % robes.size()]
		s.self_modulate = Color(robe[0], robe[1], robe[2])
		add_child(s)
		_chevaux.append([s, t])
	if _c.has("char"):
		_char = FabriqueSprites.creer(load("res://scripts/convois.gd").Marcheur._decl_char(str(_c["char"])))
		_char.pause()
		add_child(_char)
	for i in int(_c["hommes"]):
		var h := Troupe.Soldat.new()
		add_child(h)
		var lui: Dictionary = v if i == 0 else v.merged({"outil": "", "bouclier": false, "etendard": null}, true)
		if i > 0:
			lui.erase("etendard")
		h.configurer(hash([graine, i]), lui.merged({"p": Vector2.ZERO, "de": Vector2.ZERO, "assis": true, "allure": 0.0}, true), vitesse)
		h.modulate.a = 1.0
		_hommes.append(h)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.5)
	vouloir(v)


## Une planche de cheval : trois allures, de profil, de face et de dos.
static func _feuille(nom: String) -> AnimatedSprite2D:
	var images: Dictionary = conf()["images"]
	var anims := {}
	var de_vue := {}
	for a in ALLURES:
		anims[a] = {"ligne": ALLURES[a], "frames": int(images[a][0]), "fps": 10}
		de_vue[a] = {"ligne": ALLURES[a], "frames": int(images[a][1]), "fps": 10}
	var dirs := {}
	for v in ["face", "dos"]:
		dirs[v] = {"feuille": "sprites/guerre/%s_%s.png" % [nom, v], "animations": de_vue}
	var s := FabriqueSprites.creer({"feuille": "sprites/guerre/%s.png" % nom, "cadre": images["cadre"], "animations": anims, "directions": dirs})
	if _images.has(nom):
		s.sprite_frames = _images[nom]
	else:
		_images[nom] = s.sprite_frames
	s.pause()
	return s


func vouloir(v: Dictionary) -> void:
	_voulu = v


func encaisser(issue: String, arme: String) -> void:
	_hommes[0].encaisser(issue, arme)
	if issue == "touche":
		for q in _chevaux:
			var teinte: Color = q[0].self_modulate
			q[0].self_modulate = teinte * Color(1.5, 1.35, 1.35)
			create_tween().tween_property(q[0], "self_modulate", teinte, 0.25)


## Tombé, il roule à terre et sa monture s'enfuit seule ; sinon ils s'effacent.
func partir() -> void:
	set_process(false)
	var t := create_tween()
	if str(_voulu.get("geste", "")) != "" and visible:
		choisi = false
		_voulu["ennemi"] = false
		queue_redraw()
		Sons.moment("guerrier_tombe", position)
		for h in _hommes:
			h.reparent(get_parent())
			h._voulu["assis"] = false
			h._patauger(1.0)
			h.position = position + Vector2(-8.0 if _cote() > 0.0 else 8.0, 2.0 + 5.0 * _hommes.find(h))
			h._voulu = h._voulu.merged({"geste": "lancer", "assis": false}, true)
			h.partir()
		if _char == null:                            # le cheval sans maître
			var la := position + Vector2(_cote() * float(conf()["fuite_u"]), -30.0)
			var seul := _feuille("cheval_attele")           # la même bête, sans les jambes de son maître
			_chevaux[0][0].sprite_frames = seul.sprite_frames
			seul.free()
			_chevaux[0][1].visible = false
			_vue = ""
			_chevaux[0][0].flip_h = _cote() < 0.0
			_chevaux[0][1].flip_h = _chevaux[0][0].flip_h
			t.tween_property(self, "position", la, float(conf()["fuite_u"]) / 110.0)
			t.parallel().tween_method(func(u: float): _image("galop", int(u)), 0.0, 24.0, float(conf()["fuite_u"]) / 110.0)
		else:                                        # le char verse
			t.tween_property(_char, "rotation", _cote() * -0.5, 0.4)
			t.tween_interval(3.0)
		t.parallel().tween_property(self, "modulate:a", 0.0, 1.0).set_delay(0.8)
	else:
		t.tween_property(self, "modulate:a", 0.0, 0.8)
	t.tween_callback(queue_free)


func _cote() -> float:
	return -1.0 if not _chevaux.is_empty() and _chevaux[0][0].flip_h else 1.0


func _process(delta: float) -> void:
	position = _voulu["p"]
	var d: Vector2 = _voulu["vers"]
	var vite := float(_voulu.get("allure", 0.0))
	_vue = FabriqueSprites.vue(d, _vue)
	_pas += vite * delta
	var allure := "repos" if vite < 4.0 else "trot" if vite < float(conf()["galop_u_s"]) else "galop"
	if allure == "repos":
		_pas += delta * 6.0                          # il souffle, il secoue la tête
	for i in _chevaux.size():
		if absf(d.x) > 0.1:
			_chevaux[i][0].flip_h = d.x < 0.0
		if _chevaux[i][1] != null:
			_chevaux[i][1].flip_h = _chevaux[i][0].flip_h
	_image(allure, int(_pas / float(conf()["foulee_u"])))
	_ranger(d, allure)
	for h in _hommes:
		h.vouloir(h._voulu.merged({"vers": d, "allure": 0.0, "part": float(_voulu.get("part", -1.0)) if h == _hommes[0] else -1.0, "geste": "lancer",
			"joie": _voulu.get("joie", false)}, true))


func _image(allure: String, n: int) -> void:
	for i in _chevaux.size():
		for s in _chevaux[i]:
			if s == null:
				continue
			var nom := FabriqueSprites.nom(s, allure, _vue)
			if s.animation != nom:
				s.animation = nom
			s.frame = (n + i * 3) % maxi(1, s.sprite_frames.get_frame_count(nom))


## Qui est devant qui : en selle, le cavalier passe derrière l'encolure de face, devant de dos ; un char suit ses bêtes.
func _ranger(d: Vector2, allure: String) -> void:
	var sens := -1.0 if _chevaux[0][0].flip_h else 1.0
	var v := "profil" if _vue == "" else _vue
	if _char == null:
		var suite: Array = Donnees.montures["assise"][allure][v]
		var p: Array = suite[_chevaux[0][0].frame % suite.size()]
		_hommes[0]._voulu["p"] = Vector2(float(p[0]) * sens, float(p[1]) + float(conf()["hanche_u"]))
		_hommes[0].z_index = 0
		move_child(_hommes[0], 0 if _vue == "face" else get_child_count() - 1)
		return
	var pl: Dictionary = _c["places"][v]
	for i in _chevaux.size():
		var q: Array = pl["chevaux"][i]
		_chevaux[i][0].position = Vector2(float(q[0]) * sens, float(q[1]))
	_char.flip_h = _chevaux[0][0].flip_h
	var nom := FabriqueSprites.nom(_char, "marche", _vue)
	if _char.animation != nom:
		_char.animation = nom
	_char.frame = int(_pas / float(Donnees.caravanes["convoi"]["tour_u"]) * _char.sprite_frames.get_frame_count(nom)) % _char.sprite_frames.get_frame_count(nom)
	_char.position = Vector2(float(pl["char"][0]) * sens, float(pl["char"][1]))
	for i in _hommes.size():
		var q: Array = pl["hommes"][i]
		_hommes[i]._voulu["p"] = Vector2(float(q[0]) * sens, float(q[1]) - (absf(sin(_pas * 0.35)) if allure == "galop" else 0.0))
	var ordre: Array = []
	for quoi in pl["ordre"]:                         # du plus loin au plus près
		ordre.append_array(_chevaux.map(func(q): return q[0]) if quoi == "chevaux" else _hommes if quoi == "hommes" else [_char])
	for i in ordre.size():
		if ordre[i].get_index() != i:
			move_child(ordre[i], i)


func _draw() -> void:
	var r := float(_c["rayon_u"])
	var o := Donnees.couleur("nuit_1")
	o.a = 0.28
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, r, o)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	if _voulu.get("ennemi", false):
		var c := Donnees.couleur("fruit_2")
		draw_arc(Vector2.ZERO, r + 1.0, 0.0, TAU, 32, c, 2.0)
		c.a = 0.35
		draw_circle(Vector2.ZERO, r + 1.0, c)
	if choisi:
		draw_arc(Vector2.ZERO, r + 2.0, 0.0, TAU, 32, Donnees.couleur("nuit_1"), 2.6)
		draw_arc(Vector2.ZERO, r + 2.0, 0.0, TAU, 32, Donnees.couleur("ciel_4"), 1.4)
