extends Node2D
## Un navire sur l'eau (data/marine.json, dessins de outils/assets_marine.py) : l'un des seize caps, voiles au vent
## ou serrées, un léger roulis, son ombre et son sillage ; en chantier, il se monte de la quille au mât. Ses canons
## tirent par bordées, avec leur fumée. Il passe sous les ponts, mâts abattus.

const VIRE := 0.9                  # part du chemin qui reste à virer, par seconde
const VOLEE := 1.6                 # durée d'une bordée

var type := ""
var canons := false
var serree := false
var cap := 0.0                     # l'angle de la proue à l'écran
var avance := 0.0                  # à quelle vitesse il va (0 à 1) : sillage
var fait := 1.0                    # part déjà bâtie
var filets := false                # une barque qui pêche
var naufrage: Naufrage = null      # il coule : tout le reste est à lui
var _d: Dictionary = {}
var _phase := 0.0
var _t := 0.0
var _bordee := -1.0
var _cote := 1.0
var _boulets: Array = []
var _feu := false                     # la bordée est de canons ; sinon, des flèches
var _bouffees: Array = []              # la fumée d'un vapeur : [place, âge, dérive]
var _souffle := 0.0
var _souffles := 0
var blason := 0                       # le fanion d'un voisin, 0 pour les nôtres, -1 pour des pirates


func configurer(id: String, graine: int) -> void:
	type = id
	_phase = float(graine % 628) / 100.0
	z_as_relative = false
	_choisir()


func _choisir() -> void:
	_d = Donnees.marine_planches["navires"][type + ("_canons" if canons else "")]


## Il coule depuis tant de secondes : il tourne à la dérive, puis son naufrage prend sa place.
func _sombrer(v: Dictionary, delta: float) -> void:
	var s := float(v["coule"])
	if naufrage == null:
		canons = v.get("canons", false)
		blason = int(v.get("blason", 0))
		serree = true
		_choisir()
		Sons.moment("naufrage", v["p"])
		naufrage = Naufrage.new()
		add_child(naufrage)
		naufrage.configurer(type, canons, int(v.get("graine", 1)), float(v["cap"]), v.get("eau", Callable()))
	naufrage.montrer(s)
	cap = naufrage.cap_a(s)
	avance = 0.0
	position = (v["p"] as Vector2).round()
	_t += delta
	_bordee = -1.0
	queue_redraw()


## Ce qu'on doit voir maintenant (scripts/flotte.gd le redit à chaque image) ; d_un_coup : sans virer peu à peu.
func montrer(v: Dictionary, delta: float, d_un_coup := false) -> void:
	if v.has("coule"):
		_sombrer(v, delta)
		return
	position = v["p"]
	var veut := float(v["cap"])
	cap = veut if d_un_coup or v.get("quai", false) and avance <= 0.0 else lerp_angle(cap, veut, minf(1.0, delta / VIRE * 2.0))
	avance = move_toward(avance, 0.0 if v.get("quai", false) or v.get("peche", false) or v.get("arret", false) else 1.0, delta * 0.8)
	filets = v.get("peche", false)
	fait = float(v.get("fait", 1.0))
	blason = int(v.get("blason", 0))
	serree = v.get("quai", false) or v.get("arret", false) or v.get("pont", false) or v.get("peche", false)
	z_index = Pont.Z - 1 if v.get("pont", false) else 0
	if canons != bool(v.get("canons", false)):
		canons = v.get("canons", false)
		_choisir()
	_t += delta
	_fumer(delta)
	if _bordee >= 0.0:
		_bordee += delta
		if _bordee > VOLEE:
			_bordee = -1.0
	queue_redraw()


func a_vapeur() -> bool:
	return Marine.type(type).has("fumee")


## La cheminée d'un vapeur (« fumee » de son type) souffle tant qu'il avance ; la fumée reste en arrière.
func _fumer(delta: float) -> void:
	var c: Dictionary = Marine.type(type).get("fumee", {})
	if c.is_empty():
		return
	for b in _bouffees:
		b[1] += delta
		b[0] += b[2] * delta
	_bouffees = _bouffees.filter(func(b): return b[1] < float(c["vie_s"]))
	_souffle -= delta
	if _souffle <= 0.0 and avance > 0.02 and fait >= 1.0:
		_souffle = float(c["tous_les_s"])
		_souffles += 1
		var v := Vector2.from_angle(cap) * float(c["x_u"])
		_bouffees.append([position + Vector2(v.x, v.y * 0.78 - float(c["haut_u"]) * 0.8), 0.0, Vector2(2.0 + (_souffles * 4) % 7, -8.0 - (_souffles * 5) % 9)])


func _fumee() -> void:
	if _bouffees.is_empty():
		return
	var c: Dictionary = Marine.type(type)["fumee"]
	var f: Dictionary = Donnees.trains["vapeur"]
	var e := float(Donnees.ECHELLE_ART)
	var cote := float(f["case"]) / e
	var image := Donnees.texture(str(f["planche"]))
	for b in _bouffees:
		var u: float = b[1] / float(c["vie_s"])
		var i := mini(int(f["images"]) - 1, int(u * int(f["images"])))
		draw_texture_rect_region(image, Rect2(((b[0] - position - Vector2.ONE * cote / 2.0) * e).round() / e, Vector2.ONE * cote),
			Rect2(Vector2(i * cote, 0), Vector2.ONE * cote), _couleur(str(c["teinte"]), 0.85))


## L'eau que brassent les roues à aubes (« roues » de son type).
func _remous(plat: Vector2) -> void:
	var r: Dictionary = Marine.type(type).get("roues", {})
	if r.is_empty() or avance <= 0.02:
		return
	var n := Vector2.from_angle(cap).orthogonal() * Vector2(1, 0.78)
	for cote in [-1.0, 1.0]:
		for i in 9:
			var u := fposmod(i / 9.0 + _t * 0.9, 1.0)
			var p: Vector2 = plat * (float(r["x_u"]) - 16.0 - u * 46.0) + n * cote * (float(r["y_u"]) + float((i * 5) % 7) - 4.0)
			draw_line(p.round(), (p - plat * (7.0 - u * 3.0)).round(), _couleur("neige_1", 0.75 * avance * (1.0 - u)), 2.0)


## Une bordée du côté de but : canons si le navire en porte, une volée de flèches sinon.
func tirer(but: Vector2) -> void:
	if _bordee >= 0.0 or fait < 1.0 or naufrage != null:
		return
	_feu = canons
	_bordee = 0.0
	Sons.moment("bordee" if _feu else "tir", position)
	var v := Vector2.from_angle(cap)
	_cote = signf(v.cross(but - position))
	if _cote == 0.0:
		_cote = 1.0
	_boulets = []
	var long := float(Marine.type(type)["long_u"])
	var n := clampi(int(Marine.type(type).get("canons", {}).get("n", 6)) / 3, 3, 8) if _feu else 7
	for i in n:
		var de := v * long * lerpf(-0.24, 0.26, float(i) / (n - 1)) + v.orthogonal() * _cote * 16.0
		_boulets.append([de * Vector2(1, 0.8) + Vector2(0, -8), to_local(but) + Vector2(((i * 37) % 60) - 30, ((i * 53) % 40) - 20), i * 0.05])


func _couleur(nom: String, a: float) -> Color:
	var c := Donnees.couleur(nom)
	c.a = a
	return c


func _region() -> Array:
	var suite := "_serree" if serree else ""
	var caps: Array = _d["caps" + suite]
	var n := caps.size() - 1                          # de haut en bas par la droite
	var a := wrapf(cap, -PI, PI)
	var gauche := cos(a) < -0.001
	if gauche:
		a = wrapf(PI - a, -PI, PI)
	var i := clampi(roundi((a + PI / 2.0) / PI * n), 0, n)
	var epoque := epoque_a_bord()
	return [caps[i], gauche, Donnees.texture(_d["planche" + suite]),
		Donnees.marine_planches["navires"][type]["gens" + suite][epoque][i], Donnees.texture("sprites/marine/equipages/%s%s_%s.png" % [type, suite, epoque])]


## L'habit de l'équipage : celui que l'on porte à terre (scripts/tenues_epoque.gd).
static func epoque_a_bord() -> String:
	var e := TenuesEpoque.actuelle()
	return e if e != "" else str(Donnees.marine_naufrages["epoques"][0])


func _draw() -> void:
	if _d.is_empty() or naufrage != null and naufrage.sombre() >= 0.0:
		return
	var t: Dictionary = Marine.type(type)
	var v := Vector2.from_angle(cap)
	var plat := Vector2(v.x, v.y * 0.78)
	var long := float(t["long_u"])
	var large := float(t["large_u"])
	var roulis := sin(_t * 1.3 + _phase) * (0.9 if long > 100.0 else 0.6)
	if fait >= 1.0:
		_sillage(plat, long, large)
		_remous(plat)
	# l'ombre de la coque sur l'eau
	var o := PackedVector2Array()
	for i in 20:
		var q := Vector2.from_angle(TAU * i / 20.0) * Vector2(long * 0.45, large * 0.45)
		var r := v * q.x + v.orthogonal() * q.y
		o.append(Vector2(r.x + 1.0, r.y * 0.78 + 3.0))
	draw_colored_polygon(o, _couleur("nuit_1", 0.26))
	var reg := _region()
	var l: Array = reg[0]
	var e := float(Donnees.ECHELLE_ART)
	var haut := float(l[3])
	var cache := 0.0                                   # ce qu'on ne voit pas encore, par le haut
	if fait < 1.0:
		cache = roundf(haut * (1.0 - lerpf(0.18, 1.0, fait)))
	var tranche := Rect2(float(l[0]), float(l[1]) + cache, float(l[2]), maxf(0.0, haut - cache))
	var coin := Vector2(float(l[4]), float(l[5]) + cache) / e + Vector2(0, roundf(roulis * e) / e)
	if reg[1]:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	if tranche.size.y > 0.0:
		draw_texture_rect_region(reg[2], Rect2(coin, tranche.size / e), Rect2(tranche.position / e, tranche.size / e))
	if fait >= 1.0:                                    # l'équipage, habillé comme on l'est à terre à cette époque
		var g: Array = reg[3]
		draw_texture_rect_region(reg[4], Rect2(Vector2(float(g[4]), float(g[5]) + roundf(roulis * e)) / e, Vector2(g[2], g[3]) / e), Rect2(Vector2(g[0], g[1]) / e, Vector2(g[2], g[3]) / e))
	draw_set_transform(Vector2.ZERO)
	if fait < 1.0:
		_etais(plat, long)
	if filets:
		_filet(plat)
	if blason < 0:                     # des pirates : une flamme noire en tête de mât
		var tete := (Vector2(coin.x + float(l[2]) / e / 2.0, coin.y) * Vector2(-1.0 if reg[1] else 1.0, 1.0)).round()
		draw_line(tete, tete + Vector2(0, -14), Donnees.couleur("terre_1"), 1.0)
		for i in 7:
			var y := roundf(sin(_t * 5.0 + i * 0.9) * i * 0.25)
			draw_rect(Rect2(tete + Vector2(1 + i * 2, -14 + y + i * 0.5), Vector2(2, 8 - i)), Donnees.couleur("nuit_1"))
	elif blason > 0:                     # à qui il est
		var b := Donnees.texture("ui/voisins/blason_%d.png" % blason)
		draw_texture_rect(b, Rect2((Vector2(coin.x + float(l[2]) / e / 2.0, coin.y - 18.0) * Vector2(-1.0 if reg[1] else 1.0, 1.0) - Vector2(9, 0)).round(), Vector2(18, 18)), false)
	_fumee()
	_tirs()


## L'eau ouverte par la proue, et la trace qui s'efface derrière.
func _sillage(plat: Vector2, long: float, large: float) -> void:
	var n := plat.orthogonal()
	var clair := "ciel_4"
	if avance > 0.02:
		for cote in [-1.0, 1.0]:
			for i in 7:
				var u := fposmod(i / 7.0 + _t * 0.35, 1.0)
				var p: Vector2 = plat * long * (0.42 - u * 1.25) + n * cote * (large * 0.3 + u * large * 0.55)
				var q: Vector2 = p - plat * (6.0 + u * 8.0) + n * cote * 2.5
				draw_line(p.round(), q.round(), _couleur(clair, 0.5 * avance * (1.0 - u)), 1.0)
		for i in 5:
			var u := fposmod(i / 5.0 + _t * 0.3, 1.0)
			var p: Vector2 = -plat * long * (0.5 + u * 0.5)
			var w := n * (large * 0.16 + u * 4.0)
			draw_line((p - w).round(), (p + w).round(), _couleur(clair, 0.42 * avance * (1.0 - u)), 1.0)
	else:
		# à l'ancre : un friselis contre la coque
		for i in 3:
			var u := fposmod(i / 3.0 + _t * 0.12 + _phase, 1.0)
			var p: Vector2 = plat * long * (0.36 - i * 0.34) + n * signf(n.y) * (large * 0.42 + u * 5.0)
			draw_line((p - plat * 7.0).round(), (p + plat * 7.0).round(), _couleur(clair, 0.32 * sin(u * PI)), 1.0)


## Le navire en chantier est tenu par des étais, jusqu'à ce qu'il flotte seul.
func _etais(plat: Vector2, long: float) -> void:
	var bois := Donnees.couleur("terre_2")
	var ecart := float(Marine.type(type)["large_u"]) * 0.42
	for i in 5:
		var p := plat * long * (-0.36 + i * 0.18)
		for cote in [-1.0, 1.0]:
			var q: Vector2 = p + plat.orthogonal() * cote * ecart
			draw_line(p + Vector2(0, -ecart * 0.55), q, bois, 2.0)


func _filet(plat: Vector2) -> void:
	var n := plat.orthogonal() * signf(plat.orthogonal().y)
	for i in 9:
		var a := lerpf(0.15, PI - 0.15, i / 8.0)
		var p := plat * cos(a) * 26.0 + n * (8.0 + sin(a) * 20.0)
		p.y += sin(_t * 1.6 + i) * 0.7
		draw_rect(Rect2(p.round() - Vector2(1, 1), Vector2(2, 2)), Donnees.couleur("roux_4"))
		if i > 0:
			var b := lerpf(0.15, PI - 0.15, (i - 1) / 8.0)
			draw_line((plat * cos(b) * 26.0 + n * (8.0 + sin(b) * 20.0)).round(), p.round(), _couleur("gris_4", 0.6), 1.0)


## La bordée : l'éclair, le boulet, la fumée qui dérive, la gerbe où il tombe.
func _tirs() -> void:
	if _bordee < 0.0:
		return
	for b in _boulets:
		var u := (_bordee - float(b[2])) / (VOLEE - 0.4)
		if u < 0.0 or u > 1.0:
			continue
		var de: Vector2 = b[0]
		var vers: Vector2 = b[1]
		var s := (vers - de).normalized()
		if not _feu:
			var part := u / 0.6
			if part < 1.0:
				var ou := de.lerp(vers, part) + Vector2(0, -sin(part * PI) * 38.0)
				var sens := (vers - de + Vector2(0, -cos(part * PI) * 38.0 * PI)).normalized()
				draw_line((ou - sens * 5.0).round(), (ou + sens * 4.0).round(), Donnees.couleur("terre_1"), 1.0)
			continue
		if u < 0.09:
			draw_circle(de + s * 5.0, 5.5, Donnees.couleur("feu_1"))
			draw_circle(de + s * 4.0, 3.0, Donnees.couleur("feu_2"))
		for i in 3:
			var r := 4.0 + u * (9.0 + i * 2.0)
			draw_circle((de + s * (3.0 + i * 4.0 + u * 9.0) + Vector2(u * 7.0, -u * 11.0)).round(), r, _couleur("lointain_3" if i == 1 else "neige_ombre", 0.75 * (1.0 - u)))
		var vol := u / 0.55
		if vol < 1.0:
			draw_circle((de.lerp(vers, vol) + Vector2(0, -sin(vol * PI) * 26.0)).round(), 2.4, Donnees.couleur("nuit_1"))
		elif u < 0.95:
			var g := (u - 0.55) / 0.4
			for i in 3:
				draw_line(vers.round(), (vers + Vector2((i - 1) * 5.0, -14.0 * sin(g * PI))).round(), _couleur("ciel_4", 0.8 * (1.0 - g)), 2.0)
