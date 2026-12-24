class_name Naufrage
extends Node2D
## Un navire qui coule (demande d'Axel du 24/12 : une animation par bateau, plusieurs même, avec du détail et bien
## intégrée au décor). Il part à la dérive et tourne, puis sombre d'une de ses trois façons, image par image
## (data/marine_naufrages.json, outils/assets_naufrages.py) : ce qui a passé la surface se voit à travers l'eau.
## Autour : l'équipage saute et nage, l'eau bouillonne, des ronds s'élargissent, puis restent des planches, des
## tonneaux et des bulles. Réglages : data/marine.json « naufrage ». Tout découle de l'instant et d'une graine.

const PLAT := 0.78                   # la vue penchée du jeu, comme les navires
const CASE := 80.0                   # une case de gens.png, en pixels fins
const DEBRIS := "sprites/marine/naufrages/debris.png"

var facon := ""
var retourne := false
var cap_final := 0.0
var _d: Dictionary = {}
var _type := ""
var _canons := false
var _graine := 0
var _s := 0.0                        # secondes depuis le coup fatal
var _depart := 0.0
var _eau: Callable                   # une place est-elle dans l'eau ?
var _planches: Dictionary = {}       # « dessus », « dessous », « canons » -> image, chargée pendant qu'il dérive
var _rangs := 0                      # la première rangée de l'époque dans gens.png
var _epaves: Array = []


static func conf() -> Dictionary:
	return Donnees.marine["naufrage"]


static func duree() -> float:
	return float(conf()["derive_s"]) + float(conf()["sombre_s"]) + float(conf()["reste_s"])


## Le cap numéro i d'une planche : 0 vers le haut de l'écran, 8 vers le bas, par la droite.
static func angle(i: int) -> float:
	return -PI / 2.0 + PI * i / 8.0


static func facons(type: String) -> Array:
	return Donnees.marine_naufrages["navires"].get(type, {}).keys()


func configurer(type: String, canons: bool, graine: int, cap: float, eau: Callable) -> void:
	_type = type
	_graine = graine
	_eau = eau
	_depart = cap
	var choix := facons(type)
	facon = choix[absi(hash([graine, "facon"])) % choix.size()]
	choisir(facon)
	_canons = canons and _d.has("canons")
	_rangs = maxi(0, Donnees.marine_naufrages["epoques"].find(TenuesEpoque.actuelle())) * int(Donnees.marine_naufrages["gens"])
	for cle in ["dessus", "dessous"] + (["canons"] if _canons else []):
		ResourceLoader.load_threaded_request(_chemin(cle))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, type, "epaves"])
	var long := float(Marine.type(type)["long_u"])
	for i in int(conf()["debris"][0]) + int(long / float(conf()["debris"][1])):
		var a := rng.randf() * TAU
		_epaves.append({"i": rng.randi() % 8, "de": Vector2(rng.randf_range(-0.34, 0.34) * long, rng.randf_range(-10.0, 10.0)),
			"vers": Vector2(cos(a), sin(a) * PLAT) * rng.randf_range(18.0, 34.0 + long * 0.24), "t": rng.randf_range(0.42, 0.98),
			"phase": rng.randf() * TAU, "miroir": rng.randf() < 0.5})


func choisir(f: String) -> void:
	facon = f
	_d = Donnees.marine_naufrages["navires"][_type][f]
	# de la planche ou de son miroir, celui qui demande le moins de tourner
	var a := angle(int(_d["cap"]))
	retourne = absf(angle_difference(_depart, PI - a)) < absf(angle_difference(_depart, a))
	cap_final = PI - a if retourne else a


func _chemin(cle: String) -> String:
	return "res://assets/sprites/marine/naufrages/%s_%s%s.png" % [_type, facon, "" if cle == "dessus" else "_" + cle]


func _planche(cle: String) -> Texture2D:
	if not _planches.has(cle):
		var chemin := _chemin(cle)
		var pret := ResourceLoader.load_threaded_get_status(chemin) == ResourceLoader.THREAD_LOAD_LOADED
		_planches[cle] = ResourceLoader.load_threaded_get(chemin) if pret else load(chemin)
	return _planches[cle]


## Le cap du navire tant qu'il dérive.
func cap_a(s: float) -> float:
	return lerp_angle(_depart, cap_final, smoothstep(0.0, float(conf()["derive_s"]), s))


func montrer(s: float) -> void:
	_s = s
	queue_redraw()


## 0 quand il commence à sombrer, 1 quand l'eau s'est refermée ; négatif tant qu'il dérive.
func sombre() -> float:
	return (_s - float(conf()["derive_s"])) / float(conf()["sombre_s"])


func image() -> int:
	return clampi(int(sombre() * float(Donnees.marine_naufrages["images"])), 0, _d["dessus"].size() - 1)


func _c(nom: String, a: float) -> Color:
	var c := Donnees.couleur(nom)
	c.a = clampf(a, 0.0, 1.0)
	return c


## Un hasard qui ne change pas d'une image à l'autre, de 0 à 1.
func _h(a: int, b := 0) -> float:
	return float(absi(hash([_graine, a, b])) % 10007) / 10007.0


func _draw() -> void:
	var u := sombre()
	var long := float(Marine.type(_type)["long_u"])
	var fin := duree() - _s
	_ronds(u, long)
	if u >= 0.0:
		var i := image()
		var passe: bool = u * float(Donnees.marine_naufrages["images"]) < _d["dessus"].size() + 1
		if passe:
			_poser("dessous", i, Color(0.7, 0.95, 1.2, float(conf()["sous_l_eau"])))
		_bouillon(u, long)
		_flotter(u, minf(1.0, fin / 2.5))
		if passe:
			_poser("dessus", i, Color.WHITE)
			if _canons:
				_poser("canons", i, Color.WHITE)
	_fumee(u, long)
	_equipage(u, long, minf(1.0, fin / 2.0))


func _poser(cle: String, i: int, teinte: Color) -> void:
	var l: Array = _d[cle][i]
	if int(l[2]) < 2:
		return
	var e := float(Donnees.ECHELLE_ART)
	if retourne:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	draw_texture_rect_region(_planche(cle), Rect2(Vector2(l[4], l[5]) / e, Vector2(l[2], l[3]) / e), Rect2(l[0], l[1], l[2], l[3]), teinte)
	draw_set_transform(Vector2.ZERO)


## Où il disparaît, en ce moment : le bas de ce qui perce encore la surface.
func _foyer() -> Vector2:
	var l: Array = _d["dessus"][image()]
	if int(l[2]) < 8:                                    # plus rien ne perce
		return Vector2(0, 4)
	var p := Vector2(float(l[4]) + float(l[2]) / 2.0, float(l[5]) + float(l[3]) * 0.75) / float(Donnees.ECHELLE_ART)
	return Vector2(-p.x if retourne else p.x, clampf(p.y, -30.0, 30.0))


## Des ronds dans l'eau, déchirés comme les vagues du jeu, de plus en plus larges.
func _ronds(u: float, long: float) -> void:
	var pas := 0.95
	for k in range(maxi(0, int((_s - 4.2) / pas)), int(_s / pas) + 1):
		var age := _s - k * pas
		var part := age / 4.2
		var ne := (k * pas - float(conf()["derive_s"])) / float(conf()["sombre_s"])        # quand il est né
		if part <= 0.0 or part >= 1.0 or ne > 1.25:
			continue
		var force := 0.35 if ne < 0.0 else 0.85 if ne < 1.0 else 0.6
		var r := long * (0.3 + 0.12 * _h(k)) * (1.0 - 0.45 * clampf(ne, 0.0, 1.0)) + part * (34.0 + long * 0.16)
		var n := 34 + int(r / 5.0)
		for j in n:
			if _h(k, j) < 0.34 + part * 0.4:
				continue
			var a := TAU * (j + 0.4 * _h(j, k)) / n
			var v := Vector2.from_angle(cap_final)
			var p := Vector2(cos(a) * r, sin(a) * r * 0.62)
			p = Vector2(p.x, p.y * lerpf(0.72, 1.0, absf(v.y)))
			var l := roundf(3.0 + 5.0 * _h(j, k + 9))
			draw_rect(Rect2((p - Vector2(l / 2.0, 0)).round(), Vector2(l, 1)), _c("neige_ombre" if part < 0.4 else "eau_2", force * (1.0 - part) * 0.8))


## L'eau qui bouillonne là où il s'enfonce ; ensuite, une nappe blanche qui se défait et des bulles qui crèvent.
func _bouillon(u: float, long: float) -> void:
	var fort := clampf(u * 3.0, 0.0, 1.0) * (1.0 - smoothstep(1.0, 1.9, u))
	if fort <= 0.0:
		return
	var ici := _foyer() if u < 1.0 else Vector2(0, 4)
	var large := Vector2(long * lerpf(0.42, 0.3, clampf(u, 0.0, 1.0)), 9.0 + long * 0.11)
	for i in int(70 + long * 0.55):
		var vie := 0.7 + 0.8 * _h(i, 1)
		var tour := _s / vie + _h(i, 2)
		var k := int(tour)
		var part := tour - k
		if _h(i, k + 20) > fort:
			continue
		var a := TAU * _h(i, k + 40)
		var r := pow(_h(i, k + 60), 0.6) * (0.8 + part * 0.4)
		var p := (ici + Vector2(cos(a) * large.x, sin(a) * large.y) * r).round()
		var t := 1.0 + float(int(_h(i, 3) * 3.0)) * (1.0 if part < 0.6 else 0.5)
		var c := _c("ciel_4" if i % 3 == 0 else "neige_ombre" if i % 3 == 1 else "eau_2", fort * sin(PI * part) * 0.85)
		if i % 4 == 0 and u > 0.45:                        # une bulle : un rond clair, puis plus rien
			draw_rect(Rect2(p - Vector2(t, 0), Vector2(1, t)), c)
			draw_rect(Rect2(p + Vector2(t, 0), Vector2(1, t)), c)
			draw_rect(Rect2(p - Vector2(t - 1, 1), Vector2(t * 2 - 1, 1)), c)
		else:
			draw_rect(Rect2(p, Vector2(t + 1.0, t * 0.5 + 0.5)), c)


## Ce qui remonte et flotte : planches, tonneaux, ballots, rames, un pan de voile. Chacun s'éloigne en se
## balançant, puis s'imbibe et s'en va.
func _flotter(u: float, reste: float) -> void:
	var image_: Texture2D = Donnees.texture(DEBRIS)
	for e in _epaves:
		var t := (u - float(e["t"])) * float(conf()["sombre_s"])
		if t <= 0.0:
			continue
		var p := _ou_flotte(e, t)
		var monte := clampf(t / 0.5, 0.0, 1.0)
		var bas := 16.0 * monte                              # il sort de l'eau par le haut
		if e["miroir"]:
			draw_set_transform(Vector2(p.x * 2.0, 0), 0.0, Vector2(-1, 1))
		draw_texture_rect_region(image_, Rect2(p + Vector2(-16, -16.0 + (1.0 - monte) * 5.0), Vector2(32, 8.0 + bas)), Rect2(int(e["i"]) * 32.0, 0, 32, 8.0 + bas), Color(1, 1, 1, reste * monte))
		draw_set_transform(Vector2.ZERO)
		if t < 0.7:                                        # l'éclaboussure
			for j in 5:
				var q := t / 0.7
				draw_rect(Rect2((p + Vector2((j - 2) * 6.0 * q, -11.0 * sin(PI * q) * (0.6 + 0.4 * _h(j, int(e["i"]))))).round(), Vector2(1, 2)), _c("neige_ombre", 1.0 - q))


func _ou_flotte(e: Dictionary, t: float) -> Vector2:
	return ((e["de"] as Vector2) + (e["vers"] as Vector2) * (1.0 - exp(-t * 0.42)) + Vector2(0, sin(_s * 1.7 + float(e["phase"])) * 0.9)).round()


## La fumée des coups qu'il a reçus, tant qu'il est sur l'eau.
func _fumee(u: float, long: float) -> void:
	if not _canons or u > 0.55:
		return
	for i in 16:
		var tour := _s / 2.6 + i / 16.0
		var part := fposmod(tour, 1.0)
		var de := Vector2.from_angle(cap_a(_s)) * long * (0.18 if i % 2 else -0.14) * Vector2(1, PLAT)
		var p := de + Vector2(part * 26.0 + sin(part * 7.0 + i) * 3.0, -14.0 - part * 52.0)
		draw_circle(p.round(), 3.0 + part * 8.0, _c("lointain_3" if i % 3 else "gris_4", 0.42 * sin(PI * minf(1.0, part * 1.15 + 0.05)) * (1.0 - smoothstep(0.2, 0.55, u))))


## Ceux qui étaient à bord : debout tant qu'il tient, puis le saut, et la nage loin du remous.
func _equipage(u: float, long: float, reste: float) -> void:
	if u < 0.0:
		return
	var image_: Texture2D = Donnees.texture("sprites/marine/naufrages/gens.png")
	var gens: Array = _d["gens"]
	var saut := float(Donnees.marine_naufrages["saut"]) * float(conf()["sombre_s"])
	var t0 := u * float(conf()["sombre_s"])
	for k in gens.size():
		var g: Array = gens[k]
		var de := Vector2(-float(g[0]) if retourne else float(g[0]), float(g[1]))
		var t := t0 - saut * (0.35 + 0.9 * k / maxf(1.0, gens.size() - 1.0))
		var cote := signf(de.x + 0.5) if k % 2 == 0 else -signf(de.x + 0.5)
		var vers := Vector2(de.x + cote * (16.0 + 18.0 * _h(k, 5)), 20.0 + float(Marine.type(_type)["large_u"]) * 0.36 + 36.0 * _h(k, 6))
		var case := 0
		var p := de
		if t > 0.8:                                          # à la nage, vers le large d'abord, puis plus lentement
			var nage := t - 0.8
			p = vers + Vector2(cote * (nage * 9.0 + 6.0 * _h(k, 7)), minf(nage, 4.0) * 3.0 * _h(k, 8))
			case = 2 + int(nage * 4.0 + k) % 4
			if _eau.is_valid() and not _eau.call(global_position + p):
				case = 0                                     # il a repris pied
			else:
				p.y += roundf(sin(_s * 2.2 + k)) * 0.5
				for j in 3:                                   # son sillage
					draw_rect(Rect2((p + Vector2(-cote * (8.0 + j * 5.0 + fposmod(_s * 5.0, 5.0)), -2.0 + (j % 2) * 3.0)).round(), Vector2(4, 1)), _c("neige_ombre", reste * (0.6 - j * 0.17)))
			if nage < 0.6:                                   # le plongeon
				var q := nage / 0.6
				for j in 9:
					draw_rect(Rect2((vers + Vector2((j - 4) * 4.2 * q, -18.0 * sin(PI * q) * (0.4 + 0.6 * _h(j, k)))).round(), Vector2(1, 2)), _c("ciel_4" if j % 2 else "neige_ombre", 1.0 - q))
		elif t > 0.0:
			var q := t / 0.8
			p = de.lerp(vers, q) + Vector2(0, -26.0 * sin(PI * q) * (1.0 - q * 0.3))
			case = 1
		p = p.round()
		if cote < 0.0:
			draw_set_transform(Vector2(p.x * 2.0, 0), 0.0, Vector2(-1, 1))
		draw_texture_rect_region(image_, Rect2(p - Vector2(20, 38.5 if case < 2 else 37.0), Vector2(40, 40)), Rect2(case * 40.0, (_rangs + int(g[2])) * 40.0, 40, 40), Color(1, 1, 1, reste))
		draw_set_transform(Vector2.ZERO)
