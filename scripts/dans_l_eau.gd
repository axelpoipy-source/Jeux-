extends Node2D
## Pieds dans l'eau (demande d'Axel du 18/12) : quand un personnage ou une bête traverse une
## rivière à gué, il s'enfonce jusqu'aux genoux. Le bas du corps passe sous la surface (le sprite
## descend et un shader cache ce qui dépasse sous la ligne d'eau), une couronne d'écume entoure
## les jambes et des rides s'élargissent derrière lui quand il avance.
## Posé par carte.gd sur tout ce qui marche (membres de la tribu, nomades, bêtes au sol) ;
## réglages dans data/carte/generation.json « patauger ».

const SHADER := """
shader_type canvas_item;
uniform float coupe = 1000.0;     // ordonnée locale du sprite sous laquelle on ne voit plus rien
uniform vec4 eau : source_color;
varying float ly;
void vertex() { ly = VERTEX.y; }
void fragment() {
	if (ly > coupe) { discard; }
	// le corps se teinte d'eau juste au-dessus de la surface
	float d = coupe - ly;
	if (d < 1.5) { COLOR.rgb = mix(COLOR.rgb, eau.rgb, 0.45 * COLOR.a); }
}
"""

static var _shader: Shader = null

var corps: Node2D = null          # le personnage ou la bête (il porte « sprite » et « carte »)
var profondeur := 0.0             # enfoncement actuel (unités du monde)
var _rides: Array = []            # [âge, position où la ride est née]
var _depuis_ride := 0.0
var _avant := Vector2.ZERO
var _sprite: AnimatedSprite2D = null
var _mat: ShaderMaterial = null
var _reg: Dictionary = {}
var _temps := 0.0
var _coque: Node2D = null         # radeau ou pirogue sous un membre qui navigue
var bateau := ""
var _attente := 0.0               # temps avant de regarder à nouveau l'eau (hors de l'eau)
var _trace := false               # quelque chose est dessiné (écume, rides)


func _ready() -> void:
	corps = get_parent()
	_reg = Donnees.carte.get("patauger", {})
	_avant = corps.global_position
	z_index = 1          # l'écume passe devant les jambes du porteur
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_coque = Coque.new()
	_coque.z_index = -1      # sous le personnage, sur l'eau
	# le rameur s'agenouille près du bord avant : sa pagaie plonge dans l'eau, pas sur les rondins
	_coque.position.y = -float(Donnees.carte.get("navigation", {}).get("recul_coque_px", 7))
	_coque.z_as_relative = true
	corps.add_child.call_deferred(_coque)


## Hauteur des genoux pour ce corps : une part de la taille de son image, plafonnée.
func _genoux() -> float:
	var h := 32.0
	if _sprite and _sprite.sprite_frames:
		var t: Texture2D = _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0)
		if t:
			h = t.get_size().y
	return minf(float(_reg.get("genoux_px", 7)), h * float(_reg.get("part_max", 0.3)))


func _process(delta: float) -> void:
	_temps += delta
	# une bête hors de l'écran : personne ne voit ses pattes
	if not ("membre_id" in corps) and is_instance_valid(corps.get("carte")) and not corps.carte.en_vue(corps.position):
		return
	var sp: AnimatedSprite2D = corps.get("sprite")
	if sp != _sprite:
		# nouvelle tenue, nouvelle image : on reprend le shader
		_sprite = sp
		if _sprite:
			_mat = _sprite.material as ShaderMaterial
			# un personnage aux teintes choisies a déjà un matériau, qui sait aussi couper à la ligne d'eau
			if _mat == null or _mat.shader != Apparence.SHADER:
				_mat = ShaderMaterial.new()
				_mat.shader = _shader
			_mat.set_shader_parameter("eau", Donnees.couleur("eau_1"))
			_sprite.material = _mat
	if _sprite == null or not is_instance_valid(corps.get("carte")):
		return
	# hors de l'eau et immobile : on ne regarde l'eau sous ses pieds que quelques fois par seconde
	if profondeur == 0.0 and bateau == "" and _rides.is_empty() and corps.global_position == _avant:
		_attente -= delta
		if _attente > 0.0:
			return
		_attente = 0.25
	var k: Node = corps.carte
	var dans: bool = corps.visible and (k.eau_a(corps.position) == 3 or k.get("cite") != null and k.cite.perils.crue.mouille(corps.position)) \
			and not k.sur_pont(corps.position)
	bateau = ""
	if "membre_id" in corps and k.eau_bloque(corps.position) and not k.sur_pont(corps.position):
		bateau = corps.bateau_du_reseau() if corps.get("distant") == true and Etat.diriges.has(corps.membre_id) else k.embarcation_a(corps.position)
	if _coque.type != bateau:
		_coque.type = bateau
		z_index = -2 if bateau != "" else 1      # les rides passent sous l'embarcation
		corps.queue_redraw()
		_coque.queue_redraw()
	# une voile au sac se hisse sur l'embarcation (navigation.voile)
	var vo: Dictionary = Donnees.carte.get("navigation", {}).get("voile", {})
	var hissee: bool = bateau != "" and not vo.is_empty() and Etat.quantite_sac(str(vo.get("ressource", ""))) > 0
	if _coque.voile != hissee:
		_coque.voile = hissee
		_coque.queue_redraw()
	if bateau != "" and absf(corps.position.x - _avant.x) > 0.05:
		_coque.vers_gauche = corps.position.x < _avant.x
		_coque.queue_redraw()
	var cible := _genoux() if dans else 0.0
	var v := float(_reg.get("vitesse_px_s", 30))
	profondeur = move_toward(profondeur, cible, v * delta)
	var p := roundf(profondeur)
	_sprite.position.y = p
	_mat.set_shader_parameter("coupe", -p - 0.01 if p > 0.0 else 1000.0)
	# rides derrière celui qui avance dans l'eau
	var depl := corps.global_position.distance_to(_avant)
	_avant = corps.global_position
	_depuis_ride += delta
	if p > 0.0 and bateau == "" and depl > 0.05 and k.effets:
		k.effets.pas(corps, "gue")
	if (p > 0.0 or bateau != "") and depl > 0.05 and _depuis_ride >= float(_reg.get("rides_s", 0.4)):
		_depuis_ride = 0.0
		_rides.append([0.0, corps.global_position])
	var vie := float(_reg.get("ride_vie_s", 1.2))
	for r in _rides:
		r[0] += delta
	_rides = _rides.filter(func(r): return r[0] < vie)
	if p > 0.0 or not _rides.is_empty():
		queue_redraw()
		_trace = true
	elif _trace:
		queue_redraw()      # une dernière fois, pour effacer
		_trace = false


func _draw() -> void:
	if profondeur < 0.5 and _rides.is_empty():
		return
	var ecume := Donnees.couleur("eau_2")
	var clair := Donnees.couleur("ciel_4")
	var vie := float(_reg.get("ride_vie_s", 1.2))
	# rides qui s'élargissent et s'effacent, là où elles sont nées
	for r in _rides:
		var t: float = r[0] / vie
		var c := ecume
		c.a = 0.9 * (1.0 - t)
		var o: Vector2 = r[1] - global_position
		_ellipse(o, 5.0 + t * 9.0, 2.0 + t * 3.5, c, 2)
	if profondeur < 0.5:
		return
	# couronne d'écume autour des jambes, qui scintille
	var largeur := clampf(float(_reg.get("ecume_px", 6)) * (_largeur_corps() / 16.0), 4.0, 16.0)
	var a := clampf(profondeur / maxf(1.0, _genoux()), 0.0, 1.0)
	var c1 := ecume
	c1.a = 0.85 * a
	_ellipse(Vector2.ZERO, largeur, largeur * 0.38, c1, 1)
	# l'eau qui bute contre les jambes, devant : un trait plus clair
	var c3 := clair
	c3.a = 0.75 * a
	for x in range(-int(largeur * 0.5), int(largeur * 0.5) + 1):
		draw_rect(Rect2(Vector2(x, round(largeur * 0.38) - 1 + (1 if (x + int(_temps * 4.0)) % 3 == 0 else 0)), Vector2.ONE), c3)
	var c2 := clair
	c2.a = 0.9 * a
	var n := 16
	for k in n:
		# quelques points clairs qui tournent lentement autour des jambes
		if (k + int(_temps * 6.0)) % 5 != 0:
			continue
		var ang := TAU * k / n
		draw_rect(Rect2(Vector2(round(cos(ang) * largeur), round(sin(ang) * largeur * 0.38)), Vector2.ONE), c2)


func _largeur_corps() -> float:
	if _sprite and _sprite.sprite_frames:
		var t: Texture2D = _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0)
		if t:
			return minf(t.get_size().x, 48.0) * 0.6
	return 16.0


## Ellipse en pointillés pixelisés (pas = 1 : trait plein, 2 : un point sur deux).
func _ellipse(o: Vector2, rx: float, ry: float, c: Color, pas: int) -> void:
	var n := maxi(12, int(rx * 2.5))
	for k in n:
		if k % pas != 0:
			continue
		var ang := TAU * k / n
		draw_rect(Rect2((o + Vector2(cos(ang) * rx, sin(ang) * ry)).round(), Vector2.ONE), c)


## Radeau de rondins liés ou pirogue creusée dans un tronc, vus de dessus, sous les pieds.
class Coque extends Node2D:
	var type := ""
	var vers_gauche := false
	var voile := false

	## Mât planté vers la proue et voile carrée de lin rayée de garance, gonflée par le vent
	## (dessinée sous le rameur : elle dépasse derrière lui).
	func _hisser(mat_x: float, pied_y: float) -> void:
		var s := -1.0 if vers_gauche else 1.0
		var bois := Donnees.couleur("terre_2")
		var sombre := Donnees.couleur("terre_1")
		var lin := Donnees.couleur("lin_3")
		var lin_clair := Donnees.couleur("lin_4")
		var lin_ombre := Donnees.couleur("lin_2")
		var raie := Donnees.couleur("garance_2")
		var ombre := Donnees.couleur("nuit_1")
		ombre.a = 0.22
		var x0 := mat_x * s
		draw_rect(Rect2(x0 - 1, pied_y - 40, 2, 40), sombre)                     # mât
		draw_rect(Rect2(x0, pied_y - 40, 1, 40), bois)
		var haut := pied_y - 36.0
		var bas := pied_y - 12.0
		var g := x0 - 9.0
		var d := x0 + 9.0
		draw_rect(Rect2(g - 1, haut - 2, d - g + 2, 2), sombre)                   # vergue
		for y in range(int(haut), int(bas)):
			var u := (y - haut) / (bas - haut)
			var ventre := roundf(sin(u * PI) * 2.0) * s                             # la toile se gonfle
			var c := lin if u > 0.25 else lin_clair
			if absf(u - 0.55) < 0.07:
				c = raie
			draw_rect(Rect2(g + ventre, y, d - g, 1), c)
			if c != raie:
				for xs in [g + 5.0, g + 11.0]:                                    # coutures des lés
					draw_rect(Rect2(xs + ventre, y, 1, 1), lin_ombre if u > 0.25 else lin)
			if u > 0.75:
				draw_rect(Rect2(g + ventre, y, d - g, 1), Color(lin_ombre, 0.35 * (u - 0.75) * 4.0))
			draw_rect(Rect2((d if s > 0 else g) + ventre - (1 if s > 0 else 0), y, 1, 1), lin_ombre)
		draw_rect(Rect2(g + 2, bas, d - g, 2), ombre)                               # ombre de la toile
		for x in [g, d - 1]:
			draw_line(Vector2(x, bas), Vector2(x0 - 6 * s if x == g else x0 + 6 * s, pied_y - 2), lin_ombre, 1.0)   # écoutes

	func _draw() -> void:
		if type == "":
			return
		var clair := Donnees.couleur("terre_3")
		var bois := Donnees.couleur("terre_2")
		var sombre := Donnees.couleur("terre_1")
		var lien := Donnees.couleur("sable_2")
		var ombre := Donnees.couleur("nuit_1")
		ombre.a = 0.3
		if type == "radeau":
			# cinq rondins côte à côte, liés par deux cordes
			draw_rect(Rect2(-13, -4, 26, 11), ombre)
			for k in 5:
				var y := -5 + k * 2
				draw_rect(Rect2(-13 + (k % 2), y, 26 - (k % 2), 2), sombre)
				draw_rect(Rect2(-12 + (k % 2), y, 24 - (k % 2), 1), clair if k % 2 == 0 else bois)
			for x in [-8, 7]:
				draw_rect(Rect2(x, -5, 1, 10), lien)
			if voile:
				_hisser(9.0, 0.0)
			return
		# pirogue : coque allongée, bord clair, creux sombre, proue du côté où l'on va
		var s := -1.0 if vers_gauche else 1.0
		var pts := PackedVector2Array()
		var creux := PackedVector2Array()
		for k in 20:
			var a := TAU * k / 20.0
			var x := cos(a) * 18.0
			var y := sin(a) * 4.5
			if x * s > 10.0:
				y *= 0.6       # proue effilée
			pts.append(Vector2(round(x), round(y + 1)))
			creux.append(Vector2(round(cos(a) * 14.0), round(sin(a) * 2.5 + 1)))
		draw_colored_polygon(pts, sombre)
		var bord := PackedVector2Array()
		for q in pts:
			bord.append(q * 0.94)
		draw_colored_polygon(bord, bois)
		draw_colored_polygon(creux, sombre)
		draw_line(Vector2(-12, -2), Vector2(12, -2), clair, 1.0)
		if voile:
			_hisser(10.0, 0.0)
