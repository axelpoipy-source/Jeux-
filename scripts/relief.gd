class_name Relief
## Collines, falaises et ravines (Axel, 1er janvier 2027 : « de l'érosion à la carte », « des falaises avec des flancs de
## falaise, des collines »), pour le monde en relief. Tout découle de la graine ; réglages : generation.json « relief ».
## lire(x, y) donne, en unités du monde, ce que le sol gagne en mètres, et où une falaise arrête le pas.
##
## Le calcul se fait en deux temps : ce qui varie lentement (distance à l'eau, pays plat ou vallonné, hauteur des falaises)
## est gardé tous les quatre mètres ; le reste (la colline, le fil de la falaise, ses ravines) se lit en chaque point.

const PAS := 64.0                      # quatre mètres
var gen: GenerateurCarte
var c: Dictionary
var _lent: Dictionary = {}             # case de quatre mètres -> Vector3(hauteur des collines, des falaises, ravines)
var _n: Dictionary = {}


func _init(g: GenerateurCarte) -> void:
	gen = g
	c = g.conf["relief"]
	var k := 0
	for nom in c["bruits"]:
		var b: Dictionary = c["bruits"][nom]
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.seed = hash([g.graine, "relief", nom]) & 0x7fffffff
		n.frequency = 1.0 / (float(b["long_m"]) * g.case_u)
		n.fractal_type = FastNoiseLite.FRACTAL_FBM if int(b.get("octaves", 1)) > 1 else FastNoiseLite.FRACTAL_NONE
		n.fractal_octaves = int(b.get("octaves", 1))
		_n[nom] = n
		k += 1


## À combien de mètres est l'eau la plus proche, à peu près (30 au plus).
func _eau(x: float, y: float) -> float:
	var conf: Dictionary = gen.conf
	var alt: Dictionary = conf["altitudes"]
	var a: float = gen._b("altitude", x, y) * float(alt.get("etirement", 1.3)) + gen._b("melange", x, y) * gen._amplitude * 0.5
	var d := (a - float(alt["mer"])) / float(conf["rivage"]["pente_mer"])
	if a < float(alt["collines"]) + 0.1:
		d = minf(d, maxf((float(conf["bruits"]["lac"]["seuil"]) - gen._b("lac", x, y)) / float(conf["rivage"]["pente_lac"]), (a - float(alt["collines"])) / float(conf["rivage"]["pente_mer"])))
	return minf(minf(d, gen.reseau.loin(x, y, 30.0)), 30.0)


func _lente(i: int, j: int) -> Vector3:
	var k := Vector2i(i, j)
	var v = _lent.get(k)
	if v != null:
		return v
	if _lent.size() > 30000:
		_lent.clear()
	var x := i * PAS
	var y := j * PAS
	var res := Vector3.ZERO
	var loin: Array = c["eau_m"]
	var w := smoothstep(float(loin[0]), float(loin[1]), _eau(x, y))
	if gen.depart != Vector2.ZERO:
		w *= smoothstep(float(c["depart_m"][0]), float(c["depart_m"][1]), Vector2(x, y).distance_to(gen.depart) / gen.case_u)
	if w > 0.0:
		var pays: float = _n["pays"].get_noise_2d(x, y)
		var vallonne := smoothstep(float(c["pays"][0]), float(c["pays"][1]), pays)
		var mont := smoothstep(float(c["mont"][0]), float(c["mont"][1]), gen.altitude(i * 4, j * 4))
		var haut: Array = c["collines_m"]            # en plaine, en pays vallonné, en montagne
		var fal: Array = c["falaises_m"]
		var banc := smoothstep(float(c["bancs"][0]), float(c["bancs"][1]), _n["bancs"].get_noise_2d(x, y))
		res = Vector3(lerpf(lerpf(float(haut[0]), float(haut[1]), vallonne), float(haut[2]), mont),
			lerpf(lerpf(float(fal[0]), float(fal[1]), vallonne), float(fal[2]), mont) * banc,
			maxf(vallonne, mont)) * w
	_lent[k] = res
	return res


## Ce qu'ajoute le relief en ce point : x, des mètres ; y, de 0 à 1, à quel point c'est une paroi ; z, éboulis au pied.
func lire(x: float, y: float) -> Vector3:
	var fx := x / PAS
	var fy := y / PAS
	var i := floori(fx)
	var j := floori(fy)
	var v := _lente(i, j).lerp(_lente(i + 1, j), fx - i).lerp(_lente(i, j + 1).lerp(_lente(i + 1, j + 1), fx - i), fy - j)
	if v.x + v.y < 0.05:
		return Vector3.ZERO
	var s: float = _n["colline"].get_noise_2d(x, y)
	var t := clampf(s * 0.62 + 0.5, 0.0, 1.0)
	var h := v.x * t * t * (3.0 - 2.0 * t)
	if v.z > 0.05:                         # l'eau de pluie a creusé des ravines, d'autant plus que la pente est forte
		var r := absf(_n["ravine"].get_noise_2d(x + 40.0 * s, y - 40.0 * s))
		var creuse := 1.0 - smoothstep(0.0, float(c["ravine_large"]), r)
		h -= creuse * creuse * float(c["ravine_m"]) * v.z * smoothstep(0.15, 0.45, t) * (1.0 - smoothstep(0.75, 0.95, t))
	if v.y < 0.4:
		return Vector3(h, 0.0, 0.0)
	# la falaise suit une courbe de niveau de la colline, découpée par l'érosion
	var bord := float(c["bord"])
	var e: float = s + _n["fil"].get_noise_2d(x, y) * float(c["fil"]) - bord
	if absf(e) > 0.22:
		return Vector3(h + (v.y if e > 0.0 else 0.0), 0.0, 0.0)
	var gx: float = _n["colline"].get_noise_2d(x + 16.0, y) - s
	var gy: float = _n["colline"].get_noise_2d(x, y + 16.0) - s
	var d: float = e / maxf(sqrt(gx * gx + gy * gy), 0.006)       # mètres, vers le haut
	var eb := float(c["eboulis_m"])
	var pied := float(c["eboulis_part"]) * smoothstep(-eb, 0.0, d) * smoothstep(-eb, 0.0, d)
	# deux bancs de roche, une vire étroite entre eux quand la paroi est haute
	var vire := smoothstep(5.0, 7.0, v.y) * 0.9
	var p := smoothstep(0.0, 1.15, d) if vire <= 0.0 else 0.52 * smoothstep(0.0, 0.8, d) + 0.48 * smoothstep(0.8 + vire, 1.7 + vire, d)
	return Vector3(h + v.y * lerpf(pied, 1.0, p), 1.0 if d > -0.1 and d < 1.25 + vire * 1.4 and v.y > float(c["arrete_m"]) else 0.0, pied / float(c["eboulis_part"]) * (1.0 - p) * clampf(v.y / 4.0, 0.0, 1.0))


## Une paroi trop raide pour y marcher, y bâtir ou y pousser.
func paroi(p: Vector2) -> bool:
	return lire(p.x, p.y).y > 0.5


## Le point sans paroi le plus proche de p, vers le bas de la pente ; p lui-même s'il est bon.
func au_pied(p: Vector2) -> Vector2:
	for k in 8:
		if not paroi(p):
			return p
		var h := lire(p.x, p.y).x
		var bas := Vector2(h - lire(p.x + 16.0, p.y).x, h - lire(p.x, p.y + 16.0).x)
		p += (bas.normalized() if bas != Vector2.ZERO else Vector2.DOWN) * 16.0
	return p
