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
var _bord: Node2D = null          # le bord proche de la coque, devant lui
var _sillage: Array = []          # [âge, point de la poupe, travers de la route]
var bateau := ""
var _attente := 0.0               # temps avant de regarder à nouveau l'eau (hors de l'eau)
var _en_retard := 0.0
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
	_bord = Coque.new()
	_bord.devant = true
	_bord.z_index = 1        # le bord proche cache ses jambes : il est assis dans la coque
	corps.add_child.call_deferred(_coque)
	corps.add_child.call_deferred(_bord)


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
	var bete := not ("membre_id" in corps) and is_instance_valid(corps.get("carte"))
	if bete and not corps.carte.en_vue(corps.position):
		return
	if bete and corps.carte.en_3d():      # l'eau du modèle est celle du décor : ici, seulement les clapotis
		_en_retard += delta
		if (Engine.get_process_frames() + get_instance_id()) % 6 != 0:
			return
		delta = _en_retard
		_en_retard = 0.0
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
	if profondeur == 0.0 and bateau == "" and _rides.is_empty() and _sillage.is_empty() and corps.global_position == _avant:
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
	z_index = -2 if bateau != "" else 1      # le sillage passe sous l'embarcation
	# une voile au sac se hisse sur l'embarcation (navigation.voile)
	var gauche: bool = _sprite.flip_h
	if bateau != "" and absf(corps.position.x - _avant.x) > 0.05:
		gauche = corps.position.x < _avant.x
	for c in [_coque, _bord]:
		c.montrer(bateau, bateau != "" and voile_hissee(), gauche)
	var cible := _genoux() if dans else 0.0
	if dans and k.get("cite") != null and _sprite.sprite_frames:      # une crue monte jusqu'à la poitrine
		var t: Texture2D = _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0)
		cible = maxf(cible, minf(k.cite.perils.crue.hauteur(corps.position), (t.get_size().y if t else 32.0) * 0.4))
	var v := float(_reg.get("vitesse_px_s", 30))
	profondeur = move_toward(profondeur, cible, v * delta)
	var p := roundf(profondeur)
	_sprite.position.y = p
	_mat.set_shader_parameter("coupe", -p - 0.01 if p > 0.0 else 1000.0)
	# rides derrière celui qui avance dans l'eau
	var depl := corps.global_position.distance_to(_avant)
	var allure := corps.global_position - _avant
	_avant = corps.global_position
	_depuis_ride += delta
	if p > 0.0 and bateau == "" and depl > 0.05 and k.effets:
		k.effets.pas(corps, "gue")
	_suivre_sillage(delta, allure)
	if p > 0.0 and depl > 0.05 and _depuis_ride >= float(_reg.get("rides_s", 0.4)):
		_depuis_ride = 0.0
		_rides.append([0.0, corps.global_position])
	var vie := float(_reg.get("ride_vie_s", 1.2))
	for r in _rides:
		r[0] += delta
	_rides = _rides.filter(func(r): return r[0] < vie)
	if p > 0.0 or not _rides.is_empty() or not _sillage.is_empty():
		queue_redraw()
		_trace = true
	elif _trace:
		queue_redraw()      # une dernière fois, pour effacer
		_trace = false


## Vrai si une voile est au sac : elle se hisse sur l'embarcation, et l'on tient la barre au lieu de ramer.
static func voile_hissee() -> bool:
	var vo: Dictionary = Donnees.carte.get("navigation", {}).get("voile", {})
	return not vo.is_empty() and Etat.quantite_sac(str(vo.get("ressource", ""))) > 0


## Le sillage : la poupe laisse un point tous les « ecart_px », qui s'écarte des deux côtés puis s'efface.
func _suivre_sillage(delta: float, allure: Vector2) -> void:
	var r: Dictionary = Donnees.carte.get("navigation", {}).get("sillage", {})
	var vie := float(r.get("vie_s", 1.6))
	for q in _sillage:
		q[0] += delta
	while not _sillage.is_empty() and _sillage[0][0] >= vie:
		_sillage.pop_front()
	if bateau == "" or allure.length() < 0.02 or allure.length() > 40.0:
		return
	var d := allure.normalized()
	var demi: Array = r.get("demi_coque_px", [22, 5])
	var poupe := corps.global_position - Vector2(d.x * float(demi[0]), d.y * float(demi[1]))
	if _sillage.is_empty() or _sillage[-1][1].distance_to(poupe) >= float(r.get("ecart_px", 3)):
		_sillage.append([0.0, poupe, Vector2(-d.y, d.x * 0.6)])


func _dessiner_sillage(ecume: Color, clair: Color) -> void:
	if _sillage.is_empty():
		return
	var r: Dictionary = Donnees.carte["navigation"].get("sillage", {})
	var vie := float(r.get("vie_s", 1.6))
	var large := float(r.get("largeur_px", 9))
	for n in _sillage.size():
		var q: Array = _sillage[n]
		var t: float = q[0] / vie
		var o: Vector2 = q[1] - global_position
		for cote in [-1.0, 1.0]:
			# les deux lames qui s'ouvrent en V : claires près de la coque, puis brisées
			var bord: Vector2 = o + q[2] * cote * (2.0 + t * large)
			var c := clair if t < 0.35 else ecume
			c.a = 0.85 * (1.0 - t)
			if t < 0.45 or n % 2 == 0:
				draw_rect(Rect2(bord.round(), Vector2(3 if t < 0.6 else 2, 1)), c)
			# un remous plus pâle à l'intérieur
			if (n + int(cote)) % 3 == 0:
				c.a *= 0.5
				draw_rect(Rect2((o + q[2] * cote * (1.0 + t * large * 0.45)).round(), Vector2(2, 1)), c)
		if t < 0.3 and n % 2 == 0:      # l'écume de la poupe
			var e := clair
			e.a = 0.8 * (1.0 - t / 0.3)
			draw_rect(Rect2(o.round(), Vector2(2, 1)), e)


func _draw() -> void:
	if profondeur < 0.5 and _rides.is_empty() and _sillage.is_empty():
		return
	var ecume := Donnees.couleur("eau_2")
	var clair := Donnees.couleur("ciel_4")
	var vie := float(_reg.get("ride_vie_s", 1.2))
	_dessiner_sillage(ecume, clair)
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


## Radeau de rondins liés ou pirogue creusée dans un tronc, en deux couches prises dans la même
## feuille (outils/barque_relief.py) : la coque et la voile derrière le personnage, le bord le plus
## proche et l'aviron devant lui. Il est donc assis dedans, pas posé dessus (Axel, 24/12).
class Coque extends Node2D:
	var devant := false
	var type := ""
	var vers_gauche := false
	var voile := false
	var _tex: Texture2D = null      # gardée : une image dessinée puis lâchée devient un carré blanc
	var _image := 0
	var _temps := 0.0

	func montrer(t: String, hissee: bool, gauche: bool) -> void:
		if t == type and hissee == voile and gauche == vers_gauche:
			return
		type = t
		voile = hissee
		vers_gauche = gauche
		set_process(type != "" and voile)
		queue_redraw()

	func _ready() -> void:
		set_process(type != "" and voile)      # une par bête et par personne : rien à faire sans voile

	func _decl() -> Dictionary:
		return Donnees.carte.get("navigation", {}).get("coques", {}).get(type, {}).get("voile" if voile else "nue", {})

	## La voile se gonfle et bat au vent.
	func _process(delta: float) -> void:
		if type == "" or not voile:
			return
		var d := _decl()
		_temps += delta
		var im := int(_temps * float(d.get("fps", 6))) % maxi(1, int(d.get("images", 1)))
		if im != _image:
			_image = im
			queue_redraw()

	func _draw() -> void:
		var d := _decl()
		if d.is_empty():
			return
		var reg: Dictionary = Donnees.carte["navigation"]["coques"]
		var cadre := Vector2(reg["cadre"][0], reg["cadre"][1])
		_tex = load("res://assets/" + str(d["feuille"]))
		var im := _image % maxi(1, int(d.get("images", 1)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1 if vers_gauche else 1, 1))
		draw_texture_rect_region(_tex, Rect2(Vector2(-cadre.x / 2.0, float(reg["pied"]) - cadre.y), cadre),
			Rect2(Vector2(im, 1 if devant else 0) * cadre * Donnees.ECHELLE_ART, cadre * Donnees.ECHELLE_ART))
