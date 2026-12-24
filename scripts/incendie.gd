class_name Incendie
extends RefCounted
## Arbre en feu qui épouse sa forme (demande d'Axel du 20/12 : « adapter le feu aux branches, aux
## troncs », pas « une image posée sur une image »). Le feu est tiré de l'image de l'arbre lui-même :
##  - on lit chaque pixel (feuillage vert ou bois) ;
##  - quelques foyers (un au pied, les autres dans le feuillage) donnent une zone qui brûle, au bord
##    déchiqueté par un bruit, que le bois prolonge le long des branches ;
##  - dans cette zone, les pixels de l'arbre deviennent braise (selon leur clarté : la texture des
##    feuilles et de l'écorce reste lisible) ou charbon ;
##  - des langues de flammes montent du haut de la zone, là où l'arbre s'arrête (le contour du
##    feuillage, le dessus des branches), plus quelques-unes de l'intérieur.
## Le feu gagne l'arbre en plusieurs étapes (zones de plus en plus grandes, mêmes foyers). Tout
## découle de la graine. Calculé par petits bouts d'au plus « budget_ms » par image de jeu (aussi
## dans le navigateur, sans fils) : rien ne fige le jeu ; chaque étape s'affiche dès qu'elle est prête.
## Réglages : data/flammes.json « incendie_arbre ».

const TONS := ["feu_5", "feu_3", "feu_1", "feu_2", "feu_4"]   # du bord vers le cœur

var _arbre: Node
var _budget_us := 3000
var _t0 := 0
var abandon := false      # l'arbre a fini de brûler (ou a disparu) : on arrête


func _init(arbre: Node, budget_ms: float) -> void:
	_arbre = arbre
	_budget_us = int(budget_ms * 1000.0)


## Les teintes qu'il lui faut, d'après la palette.
static func couleurs() -> Dictionary:
	var res := {}
	for nom in TONS + ["nuit_1", "brun_1", "brun_2"]:
		res[nom] = Donnees.couleur(nom)
	return res


## Une étape prête devient l'animation « etape_<rang> ».
static func ajouter_etape(sf: SpriteFrames, rang: int, images: Array, fps: float) -> void:
	var nom := "etape_%d" % rang
	sf.add_animation(nom)
	sf.set_animation_speed(nom, fps)
	for im: Image in images:
		var tex := ImageTexture.create_from_image(im)
		tex.set_size_override(Vector2i(im.get_width() / Donnees.ECHELLE_ART, im.get_height() / Donnees.ECHELLE_ART))
		sf.add_frame(nom, tex)


## Joue l'étape où en est le feu (part : de 0 à 1), parmi celles déjà prêtes.
static func jouer_etape(s: AnimatedSprite2D, conf: Dictionary, part: float) -> void:
	var debuts: Array = conf.get("debut_etapes", [0.0])
	var voulue := ""
	for k in debuts.size():
		if part >= float(debuts[k]) and s.sprite_frames.has_animation("etape_%d" % k):
			voulue = "etape_%d" % k
	if voulue != "" and s.animation != voulue:
		var f := s.frame
		s.play(voulue)
		s.frame = f


## Rend la main au jeu quand le budget de l'image est dépensé. Vrai s'il faut tout arrêter.
func _souffler() -> bool:
	if Time.get_ticks_usec() - _t0 > _budget_us:
		if not is_instance_valid(_arbre) or not _arbre.is_inside_tree():
			abandon = true
			return true
		await _arbre.get_tree().process_frame
		_t0 = Time.get_ticks_usec()
	return abandon or not is_instance_valid(_arbre)


## Construit les images de chaque étape et les passe à pret.call(rang de l'étape, [Image, …]) dès
## que chacune est prête. image : image de l'arbre en résolution d'art ; couleurs : {nom: Color} ;
## conf : bloc incendie_arbre.
func construire(image: Image, graine: int, conf: Dictionary, couleurs: Dictionary, pret: Callable) -> void:
	_t0 = Time.get_ticks_usec()
	var W := image.get_width()
	var H0 := image.get_height()
	var marge := int(conf.get("marge", 24))
	var H := H0 + marge
	var rng := RandomNumberGenerator.new()
	rng.seed = graine
	# --- classes et clarté des pixels : 0 vide, 1 feuillage, 2 bois (ou écorce claire, fruits…)
	var cl := PackedByteArray()
	cl.resize(W * H0)
	var lum := PackedFloat32Array()
	lum.resize(W * H0)
	var pts: Array = []
	var bas: Array = []
	for y in H0:
		for x in W:
			var c := image.get_pixel(x, y)
			if c.a8 == 0:
				continue
			var feuille := c.h > 0.17 and c.h < 0.5 and c.s > 0.18 and c.g >= c.r * 0.9
			cl[y * W + x] = 1 if feuille else 2
			lum[y * W + x] = 0.3 * c.r + 0.59 * c.g + 0.11 * c.b
			if x % 2 == 0 and y % 2 == 0:
				pts.append(Vector2i(x, y))
				if not feuille and y > H0 * 0.55:
					bas.append(Vector2i(x, y))
		if await _souffler():
			return
	if pts.is_empty():
		return
	# --- foyers : un au pied (le tronc), les autres écartés dans l'arbre
	var taille := sqrt(float(W * H0))
	var foyers: Array = []
	if not bas.is_empty():
		foyers.append(bas[rng.randi_range(0, bas.size() - 1)])
	var essais := 0
	while foyers.size() < int(conf.get("foyers", 5)) and essais < 400:
		essais += 1
		var p: Vector2i = pts[rng.randi_range(0, pts.size() - 1)]
		var loin := true
		for q in foyers:
			if Vector2(p - q).length() < W * 0.22:
				loin = false
				break
		if loin or rng.randf() < 0.05:
			foyers.append(p)
	var rayons: Array = []
	var r_min: float = float(conf.get("rayon", [0.12, 0.24])[0])
	var r_max: float = float(conf.get("rayon", [0.12, 0.24])[1])
	for _f in foyers:
		rayons.append(rng.randf_range(r_min, r_max) * taille)
	var b_zone := _Bruit.new(graine * 7 + 5, W, H0, 7.0)
	var b1 := _Bruit.new(graine * 7 + 1, W, H, 6.0)
	var b2 := _Bruit.new(graine * 7 + 2, W, H, 3.0)
	var b3 := _Bruit.new(graine * 7 + 3, W, H, 4.0)
	# distance de chaque pixel au foyer le plus proche (relative à son rayon), bord déchiqueté
	var dist := PackedFloat32Array()
	dist.resize(W * H0)
	for y in H0:
		for x in W:
			var i := y * W + x
			if cl[i] == 0:
				continue
			var d := INF
			for k in foyers.size():
				var f: Vector2i = foyers[k]
				d = minf(d, Vector2(x - f.x, (y - f.y) * 1.25).length() / rayons[k])
			dist[i] = d + (b_zone.v(x, y) - 0.5) * 0.9 - (0.12 if cl[i] == 2 else 0.0)
		if await _souffler():
			return
	var c_tons: Array = []
	for t in TONS:
		c_tons.append(couleurs[t])
	var charbon: Color = couleurs["nuit_1"]
	var braise_eteinte: Color = couleurs["brun_1"]
	var roussi: Color = couleurs["brun_2"]
	var seuils: Array = conf.get("seuils", [0.22, 0.34, 0.5, 0.7, 0.92])
	var n := int(conf.get("images", 8))
	var echelle := clampf(H0 / 180.0, 0.7, 1.6)
	var rang := 0
	for etendue in conf.get("etapes", [0.6, 0.85, 1.1]):
		var e := float(etendue)
		# zone qui brûle à cette étape : 1 - distance / étendue ; on ne parcourt ensuite que ses pixels
		var reg := PackedFloat32Array()
		reg.resize(W * H0)
		var zone := PackedInt32Array()
		for i in W * H0:
			if cl[i] != 0:
				reg[i] = 1.0 - dist[i] / e
				if reg[i] > 0.12:
					zone.append(i)
		if await _souffler():
			return
		# pieds des flammes : le dessus de l'arbre dans la zone, plus quelques-uns de l'intérieur
		var langues: Array = []
		for i in zone:
			var x := i % W
			var y := i / W
			if y >= 1:
				var s := reg[i]
				var k := 0.0
				if cl[(y - 1) * W + x] == 0 and rng.randf() < 0.5:
					k = 1.0
				elif s > 0.35 and x % 4 == 0 and y % 5 == 0 and rng.randf() < 0.15:
					k = 0.45
				if k > 0.0:
					langues.append([float(x), float(y + marge), rng.randf_range(8.0, 22.0) * echelle * (0.4 + minf(1.0, s)) * k,
						rng.randf_range(2.5, 5.0) * echelle * (0.6 + 0.4 * k), rng.randf() * TAU, rng.randf_range(0.6, 2.0)])
		var images: Array = []
		for f in n:
			var ph := TAU * f / n
			var defile := float(H) * f / n
			var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
			# l'arbre lui-même : braise selon la clarté du pixel, charbon au cœur, roussi au bord
			for i in zone:
				var x := i % W
				var y := i / W
				var s := reg[i]
				var v := s * 0.9 + lum[i] * 0.55 + b3.v(x, y + marge + defile * 0.5) * 0.45 - 0.62
				if v > 0.30:
					img.set_pixel(x, y + marge, c_tons[mini(4, int((v - 0.30) / 0.12))])
				elif s > 0.3:
					img.set_pixel(x, y + marge, braise_eteinte if lum[i] > 0.25 else charbon)
				elif s > 0.2 and lum[i] < 0.35:
					img.set_pixel(x, y + marge, roussi)
			if await _souffler():
				return
			# langues de flammes, fondues en nappe là où elles se touchent
			var champ := PackedFloat32Array()
			champ.resize(W * H)
			var touches := PackedInt32Array()
			var nl := 0
			for l in langues:
				nl += 1
				if nl % 16 == 0 and await _souffler():
					return
				var hh: float = l[2] * (1.0 + 0.12 * sin(ph + l[4]) + 0.06 * sin(2.0 * ph + 2.0 * l[4]))
				var base: float = l[1]
				for y in range(maxi(0, int(base - hh) - 1), int(base) + 1):
					var vv := (base - y) / hh
					if vv < 0.0 or vv > 1.0:
						continue
					var hw: float = l[3] * pow(1.0 - vv, 0.8) + 0.5
					var cx: float = l[0] + l[5] * pow(vv, 1.5) * sin(ph + l[4] + vv * 2.6)
					for x in range(maxi(0, int(cx - hw) - 1), mini(W, int(cx + hw) + 2)):
						var d := absf(x + 0.5 - cx) / hw
						if d >= 1.0:
							continue
						var h := (1.0 - pow(d, 1.6)) * (1.0 - 0.5 * pow(vv, 1.4))
						var j := y * W + x
						if champ[j] == 0.0:
							touches.append(j)
						if h > champ[j]:
							champ[j] = h
			if await _souffler():
				return
			for j in touches:
				var h := champ[j]
				var x := j % W
				var y := j / W
				h = h - 0.55 * (0.65 * b1.v(x, y + defile) + 0.35 * b2.v(x, y + 2.0 * defile)) + 0.18
				for t in range(4, -1, -1):
					if h > float(seuils[t]):
						img.set_pixel(x, y, c_tons[t])
						break
			images.append(img)
			if await _souffler():
				return
		pret.call(rang, images)
		rang += 1


## Bruit de valeur lissé, périodique en y : en défilant d'une période sur la boucle, la dernière
## image raccorde la première.
class _Bruit:
	var pas := 1.0
	var nx := 1
	var ny := 1
	var py := 1.0
	var t := PackedFloat32Array()

	func _init(graine: int, largeur: int, periode: int, p: float) -> void:
		pas = p
		nx = int(largeur / p) + 3
		ny = maxi(1, roundi(periode / p))
		py = ny * p
		var r := RandomNumberGenerator.new()
		r.seed = graine
		t.resize(nx * ny)
		for i in nx * ny:
			t[i] = r.randf()

	func v(x: float, y: float) -> float:
		var fx := x / pas
		var fy := fposmod(y, py) / pas
		var ix := clampi(int(fx), 0, nx - 2)
		var iy := int(floor(fy))
		var tx := fx - ix
		var ty := fy - iy
		tx = tx * tx * (3.0 - 2.0 * tx)
		ty = ty * ty * (3.0 - 2.0 * ty)
		var y0 := (iy % ny) * nx
		var y1 := ((iy + 1) % ny) * nx
		var a := lerpf(t[y0 + ix], t[y0 + ix + 1], tx)
		var b := lerpf(t[y1 + ix], t[y1 + ix + 1], tx)
		return lerpf(a, b, ty)
