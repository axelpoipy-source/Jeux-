extends Node2D
## Un habitant de la cité qu'on voit passer (scripts/cite.gd) : il va d'une porte à l'autre par les
## rues, travaille un moment dans un champ ou sur un chantier, puis repart. Il n'a ni besoins ni nom :
## ses gestes montrent ce que font les habitants comptés. Réglages : data/cite.json « passants ».

static var _corps: Dictionary = {}      # feuille portée -> images partagées par tous les passants

var cite: Node2D = null
var sprite: AnimatedSprite2D = null
var enfant := false
var _epoque := ""                       # époque de son habit : il en change en repartant
var _rng := RandomNumberGenerator.new()
var _chemin := PackedVector2Array()
var _geste := ""                        # ce qu'il fait une fois arrivé ("" : il souffle)
var _pause := 0.0
var _vitesse := 15.0
var _vue := "face"
var _cadence := 34.5                    # unités par seconde où ses pieds ne glissent pas
var _ecart := Vector2.ZERO              # son côté de la rue : on ne marche pas en file
var _porteur: PorteurDeSeau = null       # il court éteindre un incendie
var _decl: Dictionary = {}
var _vers := Vector2.ZERO               # par où il fuit
var _fuit := false                       # l'eau monte, ou l'on se bat : il court se mettre à l'abri
var _lot := -1                          # d'où il part


func configurer(c: Node2D, rang: int) -> void:
	cite = c
	_rng.seed = hash([Etat.graine, "passant", rang, Etat.jour])
	var conf: Dictionary = cite.conf()["passants"]
	enfant = rang % int(conf["enfants_un_sur"]) == int(conf["enfants_un_sur"]) - 1
	_habiller()
	_ecart = Vector2(_rng.randf_range(-4.0, 4.0), _rng.randf_range(-3.0, 3.0))
	_vitesse = _rng.randf_range(float(conf["vitesse_u_s"][0]), float(conf["vitesse_u_s"][1]))
	var l := _au_hasard(func(a): return cite.bati(a) and a["t"] != "champs")
	if l.is_empty():
		l = _au_hasard(func(a): return cite.bati(a) or cite.en_chantier(a))
	if l.is_empty():
		position = cite.centre() + Vector2.from_angle(_rng.randf() * TAU) * 34.0
	else:
		_lot = int(l["k"])
		position = _porte(l)
	_pause = _rng.randf_range(0.0, 3.0)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.8)


## Il sort d'une de ces maisons.
func sortir_de(maisons: Array) -> void:
	var l: Dictionary = maisons[_rng.randi_range(0, maisons.size() - 1)]
	_lot = int(l["k"])
	position = _porte(l)
	_chemin = PackedVector2Array()
	_geste = ""
	_pause = _rng.randf_range(0.2, 3.0)
	sprite.speed_scale = 1.0
	_jouer("idle", Vector2.DOWN)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.8)


func _habiller() -> void:
	var p := Apparence.au_hasard(_rng)
	var v := int(Apparence.silhouette(p["silhouette"])["variante"])
	_epoque = TenuesEpoque.actuelle()
	var tenue: String = "vetement_chaud" if Etat.saison().get("id", "") == "hiver" else ("vetement_leger" if _rng.randf() < 0.7 else "")
	var pop: Dictionary = Donnees.population
	var tenues: Dictionary = (pop["variante_enfant"] if enfant else pop["variantes"][v])["tenues"]
	var decl := TenuesEpoque.choisir(tenues, tenue, _epoque)
	_decl = decl
	var cle := str(decl["feuille"])
	if _corps.has(cle):
		sprite = AnimatedSprite2D.new()
		sprite.sprite_frames = _corps[cle]
		sprite.centered = false
		sprite.offset = Vector2(-int(decl["cadre"][0]) / 2, -int(decl["cadre"][1]))
	else:
		sprite = FabriqueSprites.creer(decl, true)
		_corps[cle] = sprite.sprite_frames
	sprite.material = Apparence.materiau(v, p, _epoque) if not enfant else Apparence.materiau(-1, {"vetement": p["vetement"]} if _epoque != "" else {}, _epoque)
	var m: Dictionary = decl["animations"].get("marche", {})
	_cadence = float(m.get("pas_px", 20)) * float(m.get("fps", 10)) / maxf(1.0, float(m.get("frames", 8)))
	add_child(sprite)
	if not enfant:
		Coiffe.poser(sprite, decl, TenuesEpoque.coiffe(_epoque, _rng.randi(), "femme" in str(decl["feuille"])))
	_jouer("idle", Vector2.DOWN)


func _draw() -> void:
	var o := Donnees.couleur("nuit_1")
	o.a = 0.28
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 3.5 if enfant else 5.0, o)


func _process(delta: float) -> void:
	if not enfant and cite.perils.donner_un_seau(self):
		if _porteur == null:
			_porteur = PorteurDeSeau.new(self)
		_porteur.mener(delta)
		return
	if _porteur != null:                    # le feu est éteint : il pose son seau et reprend sa journée
		_porteur.finir()
		_porteur = null
		_chemin = PackedVector2Array()
		_geste = ""
		_pause = _rng.randf_range(0.5, 2.0)
		_jouer("idle", Vector2.DOWN)
	if _fuir_le_danger(delta):
		return
	if cite.carte.ames != null and cite.carte.ames.tenir(self, delta):
		return
	if _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0:
			_repartir()
		return
	if _chemin.is_empty():
		_arriver()
		return
	var cote: Vector2 = cite.routier.se_ranger(position)     # un camion arrive : il se range au bord
	if cote != Vector2.ZERO and not cite.carte.eau_bloque(position + cote * 8.0) and not cite.bloque(position + cote * 8.0, 3.0):
		position += cote * 30.0 * delta
	var d := _chemin[0] - position
	var pas: float = _vitesse * cite.routes.vitesse(position) * delta
	if d.length() <= pas:
		position = _chemin[0]
		_chemin.remove_at(0)
		return
	position += d.normalized() * pas
	_jouer("marche", d)
	sprite.speed_scale = _vitesse / _cadence


func rect_clic() -> Rect2:
	return Rect2(global_position.x - 8, global_position.y - (22 if enfant else 30), 16, 24 if enfant else 32)


## À quelle distance d'un danger se trouve ce point : l'eau d'une crue, ou deux armées qui se battent.
func _recul(p: Vector2) -> float:
	return minf(cite.perils.crue.recul(p), cite.diplomatie.troupe.ecart(p))


## Le danger approche : il lâche tout et court du côté où il est le plus loin.
func _fuir_le_danger(delta: float) -> bool:
	var c: Dictionary = cite.conf()["passants"]
	var recul := _recul(position)
	if recul >= float(c["fuite_u"][1 if _fuit else 0]):
		if _fuit:
			_fuit = false
			_chemin = PackedVector2Array()
			_geste = ""
			_pause = _rng.randf_range(1.0, 3.0)
			sprite.speed_scale = 1.0
			_jouer("idle", Vector2.DOWN)
		return false
	_fuit = true
	var ou := Vector2.ZERO
	var mieux := -INF
	for i in 12:
		var v := Vector2.from_angle(TAU * i / 12.0)
		var note: float = minf(_recul(position + v * 32.0), 999.0) + v.dot(_vers) * 6.0      # sans zigzag
		if cite.bloque(position + v * 8.0, 2.0) or cite.carte.enceinte.bloque(position + v * 8.0, 3.0) or cite.carte.eau_a(position + v * 8.0) != 0:
			note -= 200.0
		if note > mieux:
			mieux = note
			ou = v
	_vers = ou
	var allure := float(c["fuite_u_s"])
	position += ou * allure * delta
	_jouer("marche", ou)
	sprite.speed_scale = allure / _cadence
	return true


func _arriver() -> void:
	var c: Dictionary = cite.conf()["passants"]
	sprite.speed_scale = 1.0
	if _geste != "":
		_jouer(_geste, Vector2(1.0 if _rng.randf() < 0.5 else -1.0, 0.2))
		_pause = _rng.randf_range(float(c["geste_s"][0]), float(c["geste_s"][1]))
	else:
		_jouer("idle", Vector2.DOWN)
		_pause = _rng.randf_range(float(c["pause_s"][0]), float(c["pause_s"][1]))


## Où aller maintenant : un chantier, un champ, ou une porte de son quartier.
func _repartir() -> void:
	if _epoque != TenuesEpoque.actuelle():
		sprite.queue_free()
		_habiller()
	_geste = ""
	_chemin = PackedVector2Array()
	var ici := _lot_de(_lot)
	var but := {}
	var tirage := _rng.randf()
	var feu: Dictionary = cite.perils.a_secourir(position)
	if not enfant and not feu.is_empty() and tirage < 0.4:      # sans seau, on bat les flammes
		but = feu
		_geste = "frapper"
	elif not enfant and tirage < 0.3:
		but = _au_hasard(cite.en_chantier)
		_geste = "frapper"
	elif not enfant and tirage < 0.65:
		but = _au_hasard(func(l): return l["t"] == "champs" and cite.bati(l))
		_geste = "cueillir"
	elif tirage > 0.85 and not ici.is_empty() and _flaner(ici):
		return
	elif tirage > 0.65 and tirage < 0.8 and not ici.is_empty() and _prendre_la_route(ici):
		return
	if but.is_empty():
		_geste = ""
		but = _au_hasard(func(l): return l["t"] != "champs" and cite.bati(l) and (ici.is_empty() or int(l["q"]) == int(ici["q"]) or _rng.randf() < 0.15))
	if but.is_empty():
		_pause = 3.0
		return
	var arrivee := _porte(but)
	if but["t"] == "champs" and _geste != "":
		arrivee = Vector2(float(but["x"]) + _rng.randf_range(-24, 24), float(but["y"]) - _rng.randf_range(6, 34))
	var route := _route(ici, but, arrivee)
	if not _au_sec(route):
		_pause = 2.0
		return
	_chemin = _a_son_cote(route)
	_lot = int(but["k"])


## Un tour sur la place de son quartier, devant les étals.
func _flaner(ici: Dictionary) -> bool:
	var rue: Node2D = cite.rue_de(int(ici["q"]))
	if rue == null or not rue.place.has_area():
		return false
	var z: Rect2 = rue.place
	var route: PackedVector2Array = rue.trajet(position, Vector2(_rng.randf_range(z.position.x + 8.0, z.end.x - 8.0), z.end.y - _rng.randf_range(0.0, 8.0)))
	if not _au_sec(route):
		return false
	for i in 9:                           # rien entre la rue et la place
		if cite.bloque(route[-2].lerp(route[-1], i / 8.0), 2.0):
			return false
	_chemin = _a_son_cote(route)
	return true


## Un aller et retour sur la route pavée qui part de sa rue.
func _prendre_la_route(ici: Dictionary) -> bool:
	var rue: Node2D = cite.rue_de(int(ici["q"]))
	var c: Dictionary = cite.conf()["passants"]
	var tour: PackedVector2Array = cite.routes.promenade(rue, _rng.randi_range(int(c["route_points"][0]), int(c["route_points"][1]))) if rue != null else PackedVector2Array()
	if tour.is_empty():
		return false
	var route: PackedVector2Array = rue.trajet(position, tour[0])
	route.append_array(tour)
	if not _au_sec(route):
		return false
	_chemin = _a_son_cote(route)
	return true


func _a_son_cote(route: PackedVector2Array) -> PackedVector2Array:
	for i in route.size() - 1:           # sauf la porte où il va
		route[i] += _ecart
	return cite.carte.enceinte.detour(position, route)      # par les portes, jamais à travers les pieux


## Par les rues de son quartier jusqu'au bord, puis par celles de l'autre.
func _route(ici: Dictionary, but: Dictionary, arrivee: Vector2) -> PackedVector2Array:
	var rue_a: Node2D = cite.rue_de(int(ici["q"])) if not ici.is_empty() else null
	var rue_b: Node2D = cite.rue_de(int(but["q"]))
	if rue_a != null and rue_a == rue_b:
		return rue_a.trajet(position, arrivee)
	var res := PackedVector2Array()
	if rue_a != null:
		res.append_array(rue_a.trajet(position, rue_a.chemin[0]))
	if rue_b != null:
		res.append_array(rue_b.trajet(rue_b.chemin[0], arrivee))
	else:
		res.append(arrivee)
	return res


func _au_sec(route: PackedVector2Array) -> bool:
	var a := position
	for b in route:
		var n := maxi(1, int(a.distance_to(b) / 14.0))
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			if cite.carte.eau_a(p) != 0 or cite.perils.crue.recul(p) < float(cite.conf()["passants"]["fuite_u"][0]) + 6.0:
				return false
		a = b
	return true


## Devant sa porte ; une maison qui tourne le dos à la rue ou la borde de côté : au bord de la rue.
func _porte(l: Dictionary) -> Vector2:
	if l.has("s") and float(l["s"][1]) < float(l["y"]) + 2.0:
		return Vector2(float(l["s"][0]), float(l["s"][1])) + _ecart
	return Vector2(float(l["x"]) + _rng.randf_range(-10.0, 10.0), float(l["y"]) + 4.0)


func _lot_de(k: int) -> Dictionary:
	for l in cite.lots():
		if int(l["k"]) == k:
			return l
	return {}


func _au_hasard(filtre: Callable) -> Dictionary:
	var bons: Array = cite.lots().filter(func(l): return filtre.call(l) and not cite.perils.noye(int(l["k"])))
	return bons[_rng.randi_range(0, bons.size() - 1)] if not bons.is_empty() else {}


func _jouer(anim: String, d: Vector2) -> void:
	if not sprite.sprite_frames.has_animation(anim):
		anim = "idle"
	_vue = FabriqueSprites.vue(d, _vue)
	var nom := FabriqueSprites.nom(sprite, anim, _vue)
	if sprite.animation != nom or not sprite.is_playing():
		sprite.play(nom)
	if absf(d.x) > 0.1:
		sprite.flip_h = d.x < 0.0
