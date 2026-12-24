extends SceneTree
## Une bête qui fuit ne reste pas bloquée contre l'eau (Axel, 21/12) : poursuivie vers une rive,
## elle la longe ou file à côté de son poursuivant. Le meneur la suit à pied, 8 secondes, sur
## plusieurs rives de plusieurs graines ; on compte le temps passé sur place alors qu'il est tout près.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_fuite_eau.gd

const GRAINES := [7, 21, 99]
const RIVES := 8          # rives essayées par graine
const DUREE := 480        # images par poursuite (8 s)
const PRES := 38.0        # à cette distance, la bête doit bouger

var _p: Node
var _n := 0
var _ok := true
var _graine := 0
var _essais: Array = []
var _bete: Node = null
var _t := 0
var _avant := Vector2.ZERO
var _fige := 0
var _pire := 0
var _essai_fige := 0
var _bloquees := 0
var _total := 0
var _dans_eau := 0
var _attente := 0


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_fuite_eau_test.json"
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


## Des couples [bête sur la terre, poursuivant] avec l'eau juste derrière la bête, près du départ.
func _rives() -> Array:
	var out := []
	var c: Vector2 = _p.humain.position
	var monde: Node = _p.monde
	for r in range(60, 1500, 30):
		for k in 36:
			var dir := Vector2.RIGHT.rotated(TAU * k / 36.0)
			var b := (c + dir * r).round()      # à l'unité près, comme le jeu pose la bête
			var h := b - dir * 36.0
			if monde.eau_bloque(b + dir * 14.0) and monde.eau_bloque(b + dir * 40.0) and monde.libre(b, 3.0) and monde.libre(h, 4.0):
				var loin := true
				for e in out:
					if e[0].distance_to(b) < 90.0:
						loin = false
				if loin:
					out.append([b, h])
				if out.size() >= RIVES:
					return out
	return out


func _suivante() -> void:
	if _bete and is_instance_valid(_bete):
		_p.monde.retirer_objet(_bete)
		_total += 1
		if _essai_fige > 60:
			_bloquees += 1
			print("  figée %.1f s : graine %d, %s" % [_essai_fige / 60.0, GRAINES[_graine - 1], _bete.position])
	_bete = null
	_essai_fige = 0
	_fige = 0
	_t = 0
	if _essais.is_empty():
		return
	var e: Array = _essais.pop_front()
	_p.humain.position = e[1]
	_p.monde.suivre(e[1], true)
	_bete = _p.monde.placer_objet("cerf" if _essais.size() % 2 else "lapin", e[0])
	_avant = _bete.position
	if _p.monde.eau_bloque(_avant):
		print("  départ dans l'eau : prévu %s, posée %s, libre %s" % [e[0], _avant, _p.monde.libre(e[0], 3.0)])


func _process(_delta: float) -> bool:
	_n += 1
	if _n < 3:
		return false
	if _attente == 0 and _bete == null and _essais.is_empty():
		if _graine >= GRAINES.size():
			verifier(_total >= 12, "assez de rives essayées (%d)" % _total)
			verifier(_bloquees == 0, "aucune bête figée plus d'une seconde contre l'eau (%d sur %d, pire %.1f s)" % [_bloquees, _total, _pire / 60.0])
			verifier(_dans_eau == 0, "aucune bête dans l'eau (%d images)" % _dans_eau)
			print("RÉUSSI" if _ok else "ÉCHOUÉ")
			quit(0 if _ok else 1)
			return true
		_p.nouvelle_partie(GRAINES[_graine])
		_p.hud.fermer_panneau()
		_graine += 1
		_attente = 20      # l'ancien monde finit de s'effacer
		return false
	if _attente > 0:
		_attente -= 1
		if _attente == 0:
			_essais = _rives()
		return false
	if _bete == null:      # (ou retirée par le jeu)
		_suivante()
		return false
	_t += 1
	if _t > DUREE or not is_instance_valid(_bete):
		_suivante()
		return false
	# le poursuivant marche droit sur la bête (il s'arrête à l'eau)
	var vers: Vector2 = _bete.position - _p.humain.position
	if vers.length() > 10.0:
		var q: Vector2 = _p.humain.position + vers.normalized() * 0.75
		if not _p.monde.eau_bloque(q):
			_p.humain.position = q
	if _p.monde.eau_bloque(_bete.position):
		_dans_eau += 1
	# figée : moins de 6 unités parcourues en une demi-seconde, poursuivant tout près
	if _t % 30 == 0:
		if _bete.visible and _bete.position.distance_to(_avant) < 6.0 and vers.length() < PRES:
			_fige += 30
			_essai_fige = maxi(_essai_fige, _fige)
			_pire = maxi(_pire, _fige)
		else:
			_fige = 0
		_avant = _bete.position
	return false
