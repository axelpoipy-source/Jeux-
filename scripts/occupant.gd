class_name Occupant
extends "res://scripts/passant.gd"
## Quelqu'un chez soi, ou un marchand à son étal (Axel, 01/01/2027 : « même le marchand et les personnages dans les
## bâtiments »). Il va d'un coin à l'autre de la pièce, s'occupe, s'assoit, dort la nuit, et parle comme les autres.
## Posé par scripts/occupants.gd ; ce qui le réunit aux autres : scripts/ames.gd.

const ASSIS := ["assis", "chaise", "table"]      # par terre, sur un siège, à une table

var carte: Node = null
var cle := ""
var genre := "habitant"
var femme := false
var fixe := false                # il reste à sa place (étal, guichet)
var ecart_client := Vector2.ZERO # où l'on se met pour lui parler
var rang := -1
var places: Array = []           # [où, geste, vers] : les coins où l'on peut se tenir
var dort := false
var ma_place := -1               # la sienne dans « places » : personne d'autre ne la prend
var _but := Vector2.INF
var _fait := ""
var _sens := Vector2.DOWN
var _bloque := 0.0


func installer(c: Node, k: String, graine: int, petit := false) -> void:
	carte = c
	cle = k
	_rng.seed = graine
	enfant = petit
	_habiller()
	femme = "femme" in str(_decl.get("feuille", ""))
	_vitesse = _rng.randf_range(13.0, 17.0)
	_pause = _rng.randf_range(0.5, 4.0)
	_epoque = TenuesEpoque.actuelle()


func fait_ici() -> String:
	return str(places[ma_place][1]) if ma_place >= 0 and ma_place < places.size() else ""


## Installé à sa place, assis ou à l'ouvrage : on vient lui parler, il ne se lève pas pour cela.
func tient() -> bool:
	return (fait_ici() in ASSIS or fait_ici() == "travaille") and position.distance_to(places[ma_place][0]) < 2.0


## Il y est dès qu'on entre.
func s_installer(k: int) -> void:
	ma_place = k
	position = places[k][0]
	_sens = places[k][2]
	_fait = {"debout": ""}.get(str(places[k][1]), str(places[k][1]))
	_s_occuper()


func _process(delta: float) -> void:
	if carte == null or carte.ames == null:
		return
	if carte.ames.tenir(self, delta):
		_but = Vector2.INF
		return
	if fixe:
		if not has_meta("vivant"):
			_poser("", _sens)
		return
	_pause -= delta
	if _pause > 0.0:
		return
	if _but == Vector2.INF:
		_choisir()
		return
	var d := _but - position
	if ma_place >= 0 and d.length() < 24.0 and (_bloque > 0.2 or d.length() < 9.0):
		position = position.move_toward(_but, _vitesse * 1.6 * delta)      # le dernier pas, jusque sur la chaise
		if position.distance_to(_but) < 0.5:
			_s_occuper()
		return
	if d.length() < 1.5 or _bloque > 0.6:
		if ma_place >= 0:                   # pas de chemin jusque-là
			ma_place = -1
			_fait = ""
		_s_occuper()
		return
	dort = false
	remove_meta("vivant")
	var pas := minf(_vitesse * delta, d.length())
	var bouge := false
	for a in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var q := position + d.normalized().rotated(a) * pas
		if carte.gen.sol_piece(q, 4.0) and carte.libre(q, 3.0, self):
			position = q
			bouge = true
			break
	_bloque = 0.0 if bouge else _bloque + delta
	_jouer("marche", d)
	sprite.speed_scale = _vitesse / _cadence


func _choisir() -> void:
	_bloque = 0.0
	if places.is_empty() and Etat.est_nuit() and (enfant or _rng.randf() < 0.5):
		_fait = "couche"
	else:
		_fait = ["", "", "assis", "travaille"][_rng.randi_range(0, 3)]
	if not places.is_empty() and _fait != "couche":
		if not (tient() and _rng.randf() < 0.8):           # qui travaille ou se repose ne se lève pas sans cesse
			var k: int = carte.ames.occupants.place_libre(places, _rng, self)
			if k < 0:
				_pause = 4.0
				return
			ma_place = k
		var p: Array = places[ma_place]
		_but = p[0]
		_fait = {"debout": ""}.get(str(p[1]), str(p[1]))
		_sens = p[2]
		return
	ma_place = -1
	var c: Dictionary = carte.gen.piece(rang)
	for essai in (0 if c.is_empty() else 14):
		var q: Vector2 = carte.gen.porte(rang) + Vector2(_rng.randf_range(-0.42, 0.42) * float(c["largeur"]), -_rng.randf_range(0.18, 0.88) * float(c["hauteur"]))
		if carte.gen.sol_piece(q, 9.0) and carte.libre(q, 6.0, self):
			_but = q
			_sens = Vector2(_rng.randf_range(-1.0, 1.0), 1.0)
			return
	_pause = 2.0


func _s_occuper() -> void:
	_but = Vector2.INF
	sprite.speed_scale = 1.0
	dort = _fait == "couche"
	_poser(_fait, _sens)
	_pause = _rng.randf_range(16.0, 30.0) if dort else _rng.randf_range(4.0, 11.0)


func _poser(quoi: String, sens: Vector2) -> void:
	_jouer("cueillir" if quoi == "travaille" else "idle", sens)
	set_meta("vivant", {"geste": "ouvrage" if quoi == "travaille" else "", "vers": position + sens * 30.0, "depuis": Etat.temps_jeu, "pose": quoi if quoi in ASSIS or quoi == "couche" else "", "court": false})
