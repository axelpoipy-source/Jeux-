class_name Sommeil
extends Node2D
## Celui qui dort (demandes d'Axel du 23/12) : posé sur un personnage de la carte par
## heros_carte._coucher, retiré à son réveil. Il plie les genoux, bascule sur le flanc sans à-coup,
## se blottit et respire ; son ombre creuse le lit sous lui. Dans une hutte il disparaît à
## l'intérieur. De petits z montent au-dessus de lui. Au réveil, le même mouvement à l'envers.
## Réglages : data/sommeil.json ; dessins : outils/assets_sommeil.py.

const ANIM := "sommeil"

var _corps: Node2D = null
var _reglage: Dictionary = {}
var _duree := INF
var _t := 0.0
var _ombres: Array[Sprite2D] = []    # large, puis de contact : sous le dormeur, sur le lit
var _tenue := 0                     # ligne de sa tenue sur ses feuilles
var _z: Texture2D = null
var _offset_debout := Vector2.ZERO
var _flip_debout := false
var _miroir := false                # la tête à droite
var _coucher := 0.0                 # durée du coucher, puis du réveil
var _reveil := 0.0
var lit_ou := Vector2.INF           # où est le lit, la hutte
var _images_s := 0.0                # durée des images du coucher


## Où en est le coucher : 0 debout, 1 allongé (la vue en 3D).
func part() -> float:
	if _t > _duree - _reveil:
		return clampf((_duree - _t) / maxf(0.01, _reveil), 0.0, 1.0)
	return clampf(_t / maxf(0.01, _coucher), 0.0, 1.0)


func commencer(corps: Node2D, lit: Node2D, reglage: Dictionary, duree: float) -> void:
	_corps = corps
	lit_ou = lit.position if lit != null else corps.position
	_reglage = reglage if not reglage.is_empty() else Donnees.sommeil.get("sol", {})
	_duree = duree
	_z = Donnees.texture(str(_conf("z").get("image", "")))
	_flip_debout = corps.sprite.flip_h
	# un lit posé en miroir a l'oreiller à droite : le dormeur se tourne comme lui ; par terre, il
	# se couche du côté où il regardait (sur la feuille du dormeur, il regarde à gauche)
	_miroir = lit.sprite.flip_h if lit != null and lit.get("sprite") != null else not _flip_debout
	for d in _conf("coucher").get("durees_s", []):
		_coucher += float(d)
	_images_s = _coucher
	_reveil = _coucher * float(_conf("coucher").get("reveil_facteur", 1.0))
	if corps.carte != null and corps.carte.en_3d():      # en 3D, on voit tout le corps : il y met le temps qu'il faut
		_coucher = minf(float(_conf("coucher")["en_3d_s"]), duree * 0.4)
		_reveil = minf(float(_conf("coucher")["reveil_3d_s"]), duree * 0.3)
	if not _reglage.get("dedans", false):
		for o in _conf("ombre").get("opacites", []):
			var s := Sprite2D.new()
			s.centered = false
			s.region_enabled = true
			s.visible = false
			s.modulate = Color(1, 1, 1, float(o))
			_ombres.append(s)
			corps.add_child(s)
	rhabiller()


## Prend le personnage tel qu'il est vêtu : au coucher, et si sa tenue change pendant qu'il dort.
func rhabiller() -> void:
	var sp: AnimatedSprite2D = _corps.sprite
	_offset_debout = sp.offset
	var src: Array = TenuesEpoque.dormeur(_corps.feuille())
	if src.is_empty():
		return
	var feuilles := _conf("feuilles")
	_tenue = int(src[1])
	if not sp.sprite_frames.has_animation(ANIM):
		var cadre := _cadre()
		FabriqueSprites._ajouter(sp.sprite_frames, ANIM, {"ligne": _tenue, "frames": _conf("images")["colonnes"].size(), "fps": 1},
			Donnees.texture_du_monde(str(feuilles["dormeur"]) % src[0]), int(cadre.x), int(cadre.y))
	for o in _ombres:
		o.texture = Donnees.texture_du_monde(str(feuilles["ombre"]) % src[0])
		_corps.move_child(o, 0)          # sous le personnage
	_montrer()


## Endormi dans une hutte : on ne le voit plus.
func dedans() -> bool:
	return _reglage.get("dedans", false)


func finir() -> void:
	# retiré seulement en fin d'image : sans cet arrêt, il reposerait sa scène sur le personnage déjà
	# levé (invisible au sortir d'une hutte, décalé au sortir d'un lit)
	set_process(false)
	var sp: AnimatedSprite2D = _corps.sprite
	sp.offset = _offset_debout
	sp.flip_h = _flip_debout
	sp.visible = true
	sp.play(_corps._nom_repos())
	for o in _ombres:
		o.queue_free()
	_ombres.clear()
	queue_free()


func _process(delta: float) -> void:
	_t += delta
	_montrer()
	queue_redraw()


## Choisit l'image de l'instant, et la force de l'ombre.
func _montrer() -> void:
	var sp: AnimatedSprite2D = _corps.sprite
	if _reglage.get("dedans", false):
		sp.visible = false
		return
	if not sp.sprite_frames.has_animation(ANIM):
		return
	var images: Dictionary = _conf("images")
	var geste: Array = images["coucher"]
	var nom := ""
	var couche := 1.0                    # 0 debout, 1 allongé
	var t := _t
	if _t > _duree - _reveil:            # il se relève : on remonte le temps du coucher
		t = maxf(0.0, _duree - _t) * _coucher / maxf(0.01, _reveil)
	if t < _coucher:
		var durees: Array = _conf("coucher")["durees_s"]
		var k := 0
		var reste := t * _images_s / maxf(0.01, _coucher)
		while k < geste.size() - 1 and reste >= float(durees[k]):
			reste -= float(durees[k])
			k += 1
		nom = geste[k]
		couche = float(k) / float(geste.size() - 1)
	else:
		nom = _souffle(t - _coucher)
	var pos: Array = _reglage.get("decalage", [0, 0])
	sp.speed_scale = 0.0
	sp.flip_h = _miroir
	# il glisse vers sa place pendant qu'il s'allonge
	sp.offset = _offset_debout + (Vector2(pos[0], pos[1]) * couche * Donnees.ECHELLE_ART).round() / Donnees.ECHELLE_ART
	sp.animation = ANIM
	sp.frame = int(images["colonnes"][nom])
	var cadre := _cadre()
	var opacites: Array = _conf("ombre")["opacites"]
	for i in _ombres.size():
		var o := _ombres[i]
		o.region_rect = Rect2(Vector2(i, _tenue) * cadre, cadre)
		o.offset = sp.offset
		o.flip_h = _miroir
		o.modulate.a = float(opacites[i]) * clampf(couche * 2.0 - 1.0, 0.0, 1.0)
		o.visible = couche > 0.5


## L'image du souffle : le flanc monte, puis redescend plus lentement.
func _souffle(t: float) -> String:
	var u := fmod(t / float(_conf("souffle").get("periode_s", 3.0)), 1.0)
	var h := sin(u / 0.4 * PI / 2.0) if u < 0.4 else cos((u - 0.4) / 0.6 * PI / 2.0)
	return "expire" if h < 0.35 else ("mi" if h < 0.8 else "inspire")


func _conf(bloc: String) -> Dictionary:
	return Donnees.sommeil.get(bloc, {})


func _cadre() -> Vector2:
	return -Vector2(_offset_debout.x * 2.0, _offset_debout.y)


## Les z : chacun naît près de la tête, monte en se balançant et s'efface. Rend [place, force] pour chacun.
func _les_z() -> Array:
	var c := _conf("z")
	var res := []
	if _t > _duree - _reveil:
		return res
	var pas := float(c.get("toutes_les_s", 1.2))
	var vie := float(c.get("vie_s", 2.0))
	for n in range(maxi(0, int((_t - _coucher - vie) / pas)), int(maxf(-1.0, (_t - _coucher) / pas)) + 1):
		var age := (_t - _coucher - n * pas) / vie
		if age >= 0.0 and age <= 1.0:
			res.append([Vector2(sin(age * TAU) * float(c.get("balance_px", 2.0)) + age * 3.0, -age * float(c.get("montee_px", 13))),
				clampf(minf(age * 6.0, (1.0 - age) * 2.5), 0.0, 1.0), age])
	return res


func _draw() -> void:
	if _z == null:
		return
	var o: Array = _reglage.get("z", _conf("z").get("tete", [-10, -14]))
	var pose: Array = _reglage.get("decalage", [0, 0])
	for z in _les_z():
		var p: Vector2 = Vector2(-o[0] if _miroir else o[0], o[1]) + Vector2(pose[0], pose[1]) + z[0]
		draw_texture(_z, (p * Donnees.ECHELLE_ART).round() / Donnees.ECHELLE_ART, Color(1, 1, 1, z[1]))


## Les mêmes z d'un trait lisse, pour la vue en 3D : ci est déjà posé à la tête du dormeur.
func dessiner_lisse(ci: CanvasItem) -> void:
	for z in _les_z():
		var e: float = 2.0 + 1.6 * float(z[2])
		var trait_ := PackedVector2Array()
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			trait_.append(z[0] + q * e * Vector2(0.85, 1.0))
		for t in [["terre_1", 1.9], ["sable_3", 0.95]]:
			var teinte: Color = Donnees.couleur(t[0])
			teinte.a = z[1]
			ci.draw_polyline(trait_, teinte, t[1], true)
			for q in trait_:                      # des bouts ronds
				ci.draw_circle(q, float(t[1]) / 2.0, teinte, true, -1.0, true)
