class_name PorteurDeSeau
extends RefCounted
## Un habitant de la chaîne de seaux (Axel, 24/12 : « je veux voir les villageois avec des seaux d'eau dans les
## mains ») : il court au point d'eau, remplit son seau, revient devant la maison en feu, jette l'eau, et
## recommence. Il mène un passant (scripts/passant.gd) tant que scripts/perils.gd lui prête un seau. Son geste
## est le mouvement « jeter_seau » de data/outils_en_main.json.

const VITESSE := 42.0
const PUISER_S := 1.1

var _p: Node2D                         # le passant
var _main := Sprite2D.new()
var _sources: Dictionary = {}
var _offset := Vector2.ZERO
var _but: Dictionary = {}              # la maison qui brûle
var _plein := false
var _attente := 0.0                    # il remplit son seau
var _jet := -1.0                       # instant de son geste, -1 : il ne jette pas
var _suivi: Array = []
var _parti := false                    # l'eau de ce geste est partie
var _chemin := PackedVector2Array()


func _init(passant: Node2D) -> void:
	_p = passant
	_sources = FabriqueSprites.sources(_p._decl)
	_offset = _p.sprite.offset
	var at := AtlasTexture.new()
	_main.texture = at
	_p.add_child(_main)
	_choisir("seau_vide")
	_attente = 0.0


func finir() -> void:
	_main.queue_free()
	_p.sprite.offset = _offset
	_p.sprite.speed_scale = 1.0


func mener(delta: float) -> void:
	if _jet >= 0.0:
		_jeter(delta)
		return
	if _attente > 0.0:
		_attente -= delta
		_p.sprite.speed_scale = 1.0
		_p._jouer("cueillir" if _p.sprite.sprite_frames.has_animation("cueillir") else "idle", _vers_eau())
		_main.visible = false
		if _attente <= 0.0:
			_plein = true
			_choisir("seau_plein")
			_chemin = PackedVector2Array()
		return
	var feu: Dictionary = _p.cite.perils.a_secourir(_p.position)
	if feu.is_empty():
		return
	if _but.is_empty() or int(_but["k"]) != int(feu["k"]):
		_but = feu
		_chemin = PackedVector2Array()
	if _chemin.is_empty():
		_chemin = _route(_place() if _plein else _au_bord())
	var pas: float = VITESSE * delta
	while not _chemin.is_empty() and _p.position.distance_to(_chemin[0]) <= pas:
		_p.position = _chemin[0]
		_chemin.remove_at(0)
	if _chemin.is_empty():
		if _plein:
			_jet = 0.0
			_parti = false
			_suivi = []
		else:
			_attente = PUISER_S
			Sons.moment("seau_remplir", _p.global_position)
		return
	var d := _chemin[0] - _p.position
	_p.position += d.normalized() * pas
	_p._jouer("marche", d)
	_p.sprite.speed_scale = VITESSE / _p._cadence
	_tenir()


## Sa place devant la maison : en arc, chacun la sienne.
func _place() -> Vector2:
	var r: int = _p.cite.perils.rang_du_porteur(_p)
	return _p.cite._pos(_but) + Vector2(((r * 3) % 7 - 3) * 10.0, 9.0 + (r / 7) * 9.0)


## Au bord de l'eau, côte à côte et les pieds au sec.
func _au_bord() -> Vector2:
	var r: int = _p.cite.perils.rang_du_porteur(_p)
	var q: Vector2 = _p.cite.perils.point_d_eau(_but) + Vector2((r % 3 - 1) * 5.0, (r % 5 - 1) * 8.0)
	var maison: Vector2 = _p.cite._pos(_but) + Vector2(0, 6)
	for i in 12:
		if _p.cite.carte.eau_a(q) == 0:
			break
		q = q.move_toward(maison, 5.0)
	return q


func _vers_eau() -> Vector2:
	return Vector2(1.0 if _p.position.x < _p.cite.perils.point_d_eau(_but).x else -1.0, 0.0) if not _but.is_empty() else Vector2.DOWN


## Tout droit si rien ne barre, sinon par la rue du quartier.
func _route(but: Vector2) -> PackedVector2Array:
	var n := maxi(2, int(_p.position.distance_to(but) / 8.0))
	var libre := true
	for i in range(1, n):
		var q: Vector2 = _p.position.lerp(but, float(i) / n)
		libre = libre and not _p.cite.bloque(q, 3.0) and _p.cite.carte.eau_a(q) == 0
	var rue: Node2D = _p.cite.rue_de(int(_but["q"])) if not libre else null
	return _p.cite.carte.enceinte.detour(_p.position, PackedVector2Array([but]) if rue == null else rue.trajet(_p.position, but))


# ------------------------------------------------------------------ le seau en main
func _choisir(id: String) -> void:
	(_main.texture as AtlasTexture).atlas = Donnees.texture(str(Outillage.dessin(id)["feuille"]))


## En marche, il pend au bout du bras.
func _tenir() -> void:
	var s: AnimatedSprite2D = _p.sprite
	s.offset = _offset
	var src: Array = _sources.get(str(s.animation), [])
	var suivi: Array = Donnees.outils_en_main["repos"].get(TenuesEpoque.origine(str(src[0])), {}).get(str(src[1]), []) if not src.is_empty() else []
	_main.visible = s.frame < suivi.size()
	if _main.visible:
		_placer(float(suivi[s.frame][0]), float(suivi[s.frame][1]), 90.0)


func _placer(x: float, y: float, angle: float) -> void:
	var s: AnimatedSprite2D = _p.sprite
	Outillage.orienter(_main, "seau_plein", angle, s.flip_h)
	_main.position = s.position + Vector2(-x if s.flip_h else x, y)
	_main.show_behind_parent = false


func _jeter(delta: float) -> void:
	var s: AnimatedSprite2D = _p.sprite
	var cible := _cible()
	var d := cible - _p.position
	_p._vue = FabriqueSprites.vue(d, _p._vue)
	s.flip_h = d.x < 0.0
	var m := Outillage.reglages("jeter_seau")
	if _suivi.is_empty():
		var feuille := str(_p._decl["feuille"]) if _p._vue == "" else str(_p._decl["directions"][_p._vue]["feuille"])
		_suivi = Outillage.preparer(s, feuille, "jeter_seau", _p._vue)
	_jet += delta
	if not _suivi.is_empty():
		var nom := Outillage.nom_anim("jeter_seau", _p._vue)
		if s.animation != nom:
			s.play(nom)
		s.pause()
		var i := mini(int(_jet / float(m["duree"]) * _suivi.size()), _suivi.size() - 1)
		s.frame = i
		var c: Vector2 = _suivi[i]["corps"]
		s.offset = _offset + Vector2(-c.x if s.flip_h else c.x, c.y)
		_main.visible = true
		_placer(float(_suivi[i]["x"]), float(_suivi[i]["y"]), float(_suivi[i]["angle"]))
	if not _parti and _jet >= float(m["impact"]):
		_parti = true
		_plein = false
		_choisir("seau_vide")
		Sons.moment("seau_jeter", _p.global_position)
		var eau := EauJetee.new()
		_p.get_parent().add_child(eau)
		eau.lancer(_p.position + _main.position, cible, maxf(_p.position.y, _p.cite._pos(_but).y) + 1.0, hash([_p.position, _jet]))
	if _jet >= float(m["duree"]):
		_jet = -1.0
		s.offset = _offset
		_chemin = PackedVector2Array()


## Là où l'eau tombe : les murs et le bas du toit.
func _cible() -> Vector2:
	var r: int = _p.cite.perils.rang_du_porteur(_p)
	return _p.cite._pos(_but) + Vector2(((r * 5) % 7 - 3) * 6.0, -16.0 - (r % 3) * 7.0)


## Une gerbe d'eau qui vole du seau au feu, puis un peu de vapeur.
class EauJetee extends Node2D:
	const VOL := 0.45
	const VAPEUR := 1.1
	var _a := Vector2.ZERO
	var _b := Vector2.ZERO
	var _gouttes: Array = []           # [retard, écart à l'arrivée, hauteur de l'arc, taille]
	var _t := 0.0

	func lancer(a: Vector2, b: Vector2, y: float, graine: int) -> void:
		position = Vector2(a.x, y)       # devant la maison, dans le tri du décor
		_a = a - position
		_b = b - position
		var rng := RandomNumberGenerator.new()
		rng.seed = graine
		for i in 34:
			_gouttes.append([rng.randf_range(0.0, 0.16), Vector2(rng.randf_range(-9, 9), rng.randf_range(-6, 6)), rng.randf_range(7.0, 15.0), 1.0 if i % 3 else 2.0])

	func _process(delta: float) -> void:
		if _t < VOL and _t + delta >= VOL:
			Sons.moment("feu_siffle", global_position + _b)
		_t += delta
		queue_redraw()
		if _t > VOL + VAPEUR + 0.2:
			queue_free()

	func _draw() -> void:
		var teintes := [Donnees.couleur("eau_2"), Donnees.couleur("ciel_4"), Donnees.couleur("eau_1")]
		for i in _gouttes.size():
			var g: Array = _gouttes[i]
			var u: float = (_t - g[0]) / VOL
			if u > 0.0 and u < 1.0:
				var q: Vector2 = _a.lerp(_b + g[1], u) - Vector2(0, 4.0 * u * (1.0 - u) * g[2])
				draw_rect(Rect2((q * 2.0).round() / 2.0, Vector2(g[3], g[3])), teintes[i % 3])
			elif u >= 1.0 and i % 4 == 0:
				var w: float = (_t - g[0] - VOL) / VAPEUR
				if w < 1.0:
					var v: Color = teintes[1]
					v.a = 0.55 * (1.0 - w)
					var r := 1.5 + 3.0 * w
					draw_circle(((_b + g[1] + Vector2(sin(w * 4.0 + i) * 2.0, -16.0 * w)) * 2.0).round() / 2.0, r, v)
