class_name Sommeil
extends Node2D
## Celui qui dort (demande d'Axel du 23/12) : posé sur un personnage de la carte par
## heros_carte._coucher, retiré à son réveil. Il s'accroupit, se blottit sur le flanc et respire ;
## dans un lit, la tête sur l'oreiller, il tire la couverture sur ses jambes ; dans une hutte il disparaît à l'intérieur. De petits z montent au-dessus de lui.
## Réglages et dessins : data/sommeil.json ; dessins : outils/assets_sommeil.py.

const ANIM := "sommeil"

var _corps: Node2D = null
var _reglage: Dictionary = {}
var _duree := INF
var _t := 0.0
var _couverture: Sprite2D = null
var _tenue := 0                     # ligne de sa tenue sur la feuille de la couverture
var _z: Texture2D = null
var _offset_debout := Vector2.ZERO
var _flip_debout := false
var _miroir := false                # la tête à droite


func commencer(corps: Node2D, lit: Node2D, reglage: Dictionary, duree: float) -> void:
	_corps = corps
	_reglage = reglage if not reglage.is_empty() else Donnees.sommeil.get("sol", {})
	_duree = duree
	_z = Donnees.texture(str(_conf("z").get("image", "")))
	_flip_debout = corps.sprite.flip_h
	# un lit posé en miroir a l'oreiller à droite : le dormeur se tourne comme lui
	_miroir = lit != null and lit.get("sprite") != null and lit.sprite.flip_h
	if reglage.has("couverture"):
		_couverture = Sprite2D.new()
		_couverture.centered = false
		_couverture.region_enabled = true
		_couverture.visible = false
		add_child(_couverture)
	rhabiller()


## Prend le personnage tel qu'il est vêtu : au coucher, et si sa tenue change pendant qu'il dort.
func rhabiller() -> void:
	var sp: AnimatedSprite2D = _corps.sprite
	_offset_debout = sp.offset
	var src: Array = Donnees.sommeil.get("gens", {}).get(_corps.feuille(), [])
	if src.is_empty():
		return
	var feuilles := _conf("feuilles")
	if _couverture:
		_couverture.texture = Donnees.texture(str(feuilles["couverture"]) % [_reglage["couverture"], src[0]])
		_tenue = int(src[1])
	if not sp.sprite_frames.has_animation(ANIM):
		var cadre := _cadre()
		FabriqueSprites._ajouter(sp.sprite_frames, ANIM, {"ligne": src[1], "frames": Donnees.sommeil["images"].size(), "fps": 1},
			Donnees.texture(str(feuilles["dormeur"]) % src[0]), int(cadre.x), int(cadre.y))
	_corps.move_child(self, -1)          # la couverture passe devant lui
	_montrer()


func finir() -> void:
	var sp: AnimatedSprite2D = _corps.sprite
	sp.offset = _offset_debout
	sp.flip_h = _flip_debout
	sp.visible = true
	sp.play(_corps._nom_repos())
	queue_free()


func _process(delta: float) -> void:
	_t += delta
	_montrer()
	queue_redraw()


## Choisit les images de l'instant : le corps, et la couverture par-dessus.
func _montrer() -> void:
	var sp: AnimatedSprite2D = _corps.sprite
	if _reglage.get("dedans", false):
		sp.visible = false
		return
	var c := _conf("coucher")
	var accroupi := float(c.get("accroupi_s", 0.35))
	var tire := accroupi + float(c.get("couverture_s", 0.5))
	var reveil := _duree - float(c.get("reveil_s", 0.6))      # INF : il dort jusqu'à ce qu'on le lève
	sp.speed_scale = 0.0
	var pos: Array = _reglage.get("decalage", [0, 0])
	var decal := Vector2(pos[0], pos[1])
	if not sp.sprite_frames.has_animation(ANIM):
		return
	if _t < accroupi or _t > _duree - accroupi * 0.5:
		# il plie les genoux avant de s'allonger, et se redresse de même
		sp.animation = "action"
		sp.frame = mini(int(c.get("accroupi_image", 4)), sp.sprite_frames.get_frame_count(sp.animation) - 1)
		sp.flip_h = _flip_debout
		sp.offset = _offset_debout + decal
		if _couverture:
			_couverture.visible = false
		return
	sp.flip_h = _miroir
	sp.offset = _offset_debout + decal
	sp.animation = ANIM
	var pli := "inspire" if _inspire(_t - tire) else "expire"
	var eveil := _t < tire or _t > reveil
	_corps.sprite.frame = int(Donnees.sommeil["images"]["ouvert" if eveil else pli])
	if _couverture == null:
		return
	if eveil:
		var k := (_t - accroupi) / (tire - accroupi) if _t < tire else (_duree - _t) / (_duree - reveil)
		pli = "moitie" if k < 0.4 else ("monte" if k < 0.8 else "expire")
	var cadre := _cadre()
	_couverture.region_rect = Rect2(Vector2(int(Donnees.sommeil["couverture"][pli]), _tenue) * cadre, cadre)
	_couverture.offset = sp.offset
	_couverture.flip_h = _miroir
	_couverture.visible = true


func _inspire(t: float) -> bool:
	var s := _conf("souffle")
	var p := float(s.get("periode_s", 2.4))
	return t > 0.0 and fmod(t, p) < p * float(s.get("part_haute", 0.45))


func _conf(bloc: String) -> Dictionary:
	return Donnees.sommeil.get(bloc, {})


func _cadre() -> Vector2:
	return -Vector2(_offset_debout.x * 2.0, _offset_debout.y)


## Les z : chacun naît près de la tête, monte en se balançant et s'efface.
func _draw() -> void:
	var c := _conf("z")
	var debut := float(_conf("coucher").get("accroupi_s", 0.35)) + float(_conf("coucher").get("couverture_s", 0.5))
	if _z == null or _t > _duree - float(_conf("coucher").get("reveil_s", 0.6)):
		return
	var pas := float(c.get("toutes_les_s", 1.2))
	var vie := float(c.get("vie_s", 2.0))
	var o: Array = _reglage.get("z", c.get("tete", [-10, -14]))
	var pose: Array = _reglage.get("decalage", [0, 0])
	var decal := Vector2(pose[0], pose[1])
	for n in range(maxi(0, int((_t - debut - vie) / pas)), int(maxf(-1.0, (_t - debut) / pas)) + 1):
		var age := (_t - debut - n * pas) / vie
		if age < 0.0 or age > 1.0:
			continue
		var p := Vector2(-o[0] if _miroir else o[0], o[1]) + decal + Vector2(sin(age * TAU) * float(c.get("balance_px", 2.0)) + age * 3.0, -age * float(c.get("montee_px", 13)))
		var teinte := Color(1, 1, 1, clampf(minf(age * 6.0, (1.0 - age) * 2.5), 0.0, 1.0))
		draw_texture(_z, (p * Donnees.ECHELLE_ART).round() / Donnees.ECHELLE_ART, teinte)
