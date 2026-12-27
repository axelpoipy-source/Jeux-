extends Node
## Certaines nuits, une bête affamée vient voler dans la réserve de la tribu (demande d'Axel du 24/12 :
## la palissade doit « servir à quelque chose »). Elle ne mord personne : dès que quelqu'un d'éveillé
## s'approche, elle détale. Une enceinte fermée l'arrête ; elle rôde devant, puis renonce. Si le meneur est
## loin, tout se règle sans lui. Réglages et textes : data/clotures.json « maraude ». La nuit et l'heure de
## sa venue sortent de la graine.

var partie: Node = null
var dernier := -100                 # jour de la dernière venue (sauvegardé)
var decide := -1                    # jour déjà tiré au sort
var bete: Node2D = null             # celle qu'on voit, ou null
var _sprite: AnimatedSprite2D = null
var _but := Vector2.ZERO
var _etat := ""                     # "vient", "rode", "mange", "part"
var _t := 0.0
var _depuis := Vector2.ZERO         # d'où elle est venue
var _pris := false
var _attente := 1.0


func conf() -> Dictionary:
	return Donnees.clotures["maraude"]


func configurer(p: Node) -> void:
	partie = p


func _process(delta: float) -> void:
	if partie == null or partie.monde == null or partie.humain == null:
		return
	if bete != null:
		_vivre(delta)
		return
	_attente -= delta
	if _attente <= 0.0:
		_attente = 1.0
		_guetter()


# ------------------------------------------------------------------ vient-elle cette nuit ?
func vivres() -> int:
	var n := 0
	for id in Etat.reserve:
		if Donnees.ressources.get(id, {}).has("aliment"):
			n += int(Etat.reserve[id])
	return n


func possible() -> bool:
	return not Etat.creatif and not Etat.invite and Technologies.etat(str(conf()["technologie"])) != Technologies.CACHEE \
		and partie.camp.feu() != null and vivres() >= int(conf()["vivres_min"]) and _reserve() != null


func _reserve() -> Node:
	for o in partie.camp.depots():
		if partie.monde.au_grand_air(o.position):
			return o
	return null


func _guetter() -> void:
	var c := conf()
	if decide == Etat.jour or Etat.jour - dernier < int(c["repit_jours"]) or not possible():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, "maraude", Etat.jour])
	var vient := rng.randf() < float(c["chance"])
	var h := rng.randf_range(float(c["heure"][0]), float(c["heure"][1]))
	if Etat.heure() < h:
		return
	decide = Etat.jour
	if vient and Etat.heure() < h + 0.1:
		venir(rng)


func venir(rng: RandomNumberGenerator) -> void:
	dernier = Etat.jour
	var c := conf()
	var o := _reserve()
	_but = o.position
	var h: Vector2 = partie.monde.position_dehors(partie.humain.position)
	if not partie.monde.au_grand_air(partie.humain.position) or h.distance_to(_but) > float(c["depart_u"]) * 2.0:
		if not _arretee() and Elevage.chien(partie.monde, _but, float(Elevage.conf("chien")["garde_px"])) == null:
			_voler()
		return
	var a := rng.randf() * TAU
	_depuis = Vector2.INF
	for k in 12:
		var q: Vector2 = _but + Vector2.from_angle(a + TAU * k / 12.0) * float(c["depart_u"])
		if partie.monde.libre(q, 4.0) and not partie.monde.enceinte.protege(q) and (_arretee() or not _chemin(q).is_empty()):
			_depuis = q
			break
	if _depuis == Vector2.INF:
		return          # l'eau de tous les côtés : personne ne vient
	var betes: Dictionary = c["betes"]
	var id := str(betes.get(partie.monde.biome_a(_depuis), betes["defaut"]))
	bete = Node2D.new()
	bete.position = _depuis
	_sprite = FabriqueSprites.creer(Donnees.objets[id]["sprite"])
	bete.add_child(_sprite)
	partie.monde.objets.add_child(bete)
	_etat = "vient"
	_pris = false
	_t = 0.0
	Etat.alerter(0, str(c_texte("rode")))


func c_texte(cle: String) -> String:
	return str(Donnees.clotures["textes"][cle])


func _arretee() -> bool:
	var en: Enceinte = partie.monde.enceinte
	en.revoir()
	return en.protege(_but)


## Par où elle entre : tout droit, ou par la brèche ; [] s'il n'y a pas de passage.
func _chemin(p: Vector2) -> PackedVector2Array:
	var en: Enceinte = partie.monde.enceinte
	if not en.traverse(p, _but, 3.0):
		return PackedVector2Array([_but])
	return en.route(p, _but, false)


# ------------------------------------------------------------------ sa visite
func _vivre(delta: float) -> void:
	var c := conf()
	_t += delta
	var peur := _qui_approche()
	if _etat != "part" and peur != null:
		if not _pris:
			Etat.alerter(0, c_texte("chassee"))
		_partir(peur.position)
	match _etat:
		"vient":
			var chemin := _chemin(bete.position) if not _arretee() else PackedVector2Array([_but])
			var but: Vector2 = chemin[mini(1, chemin.size() - 1)] if not chemin.is_empty() else _but
			if not _avancer(but, float(c["vitesse_u_s"]) * delta) or chemin.is_empty():
				_etat = "rode"
				_t = 0.0
			elif bete.position.distance_to(_but) < 16.0:
				_etat = "mange"
				_t = 0.0
			elif _t > 40.0:
				_partir(_but)
		"rode":
			# elle longe le mur, d'un côté puis de l'autre
			var v := (_but - bete.position).normalized().orthogonal() * (1.0 if fmod(_t, 4.0) < 2.0 else -1.0)
			_avancer(bete.position + v * 20.0, float(c["vitesse_u_s"]) * 0.6 * delta)
			if _t > float(c["renonce_s"]):
				if _arretee():
					Etat.alerter(0, c_texte("arretee"))
				_partir(_but)
		"mange":
			_jouer("idle")
			if _t > float(c["mange_s"]):
				_voler()
				_partir(_but)
		"part":
			var v := (bete.position - _but).normalized() if bete.position.distance_to(_but) > 1.0 else Vector2.RIGHT
			if partie.monde.enceinte.traverse(bete.position, bete.position + v * 8.0, 3.0):
				var ch: PackedVector2Array = partie.monde.enceinte.route(bete.position, _depuis, false)
				if ch.size() > 1:
					v = (ch[1] - bete.position).normalized()
			bete.position += v * float(c["fuite_u_s"]) * delta
			_tourner(v)
			_jouer("fuite")
			if _t > 1.5:
				bete.modulate.a = move_toward(bete.modulate.a, 0.0, delta)
			if bete.modulate.a <= 0.01 or _t > 8.0:
				bete.queue_free()
				bete = null


func _partir(depuis: Vector2) -> void:
	_etat = "part"
	_t = 0.0
	if bete.position == depuis:
		bete.position.x += 1.0


## Quelqu'un d'éveillé, assez près pour qu'elle le voie.
func _qui_approche() -> Node2D:
	for h in partie.monde.humains():
		if is_instance_valid(h) and not h.dort() and h.position.distance_to(bete.position) < float(conf()["fuit_a_u"]) \
				and not partie.monde.enceinte.traverse(h.position, bete.position, 1.0):
			return h
	var ch: Node2D = Elevage.chien(partie.monde, bete.position, float(Elevage.conf("chien")["garde_px"]))
	if ch != null and _etat != "part" and not partie.monde.enceinte.traverse(ch.position, bete.position, 1.0):
		ch.aboyer(bete.position)
		return ch
	return null


func _avancer(but: Vector2, pas: float) -> bool:
	var v := (but - bete.position).normalized()
	for a in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var q: Vector2 = bete.position + v.rotated(a) * pas
		if partie.monde.libre(q, 3.0) and not partie.monde.enceinte.bloque(q, 3.0, null, true):
			_tourner(q - bete.position)
			bete.position = q
			_jouer("marche")
			return true
	return bete.position.distance_to(_but) < 24.0


func _tourner(v: Vector2) -> void:
	if absf(v.x) > 0.01:
		_sprite.flip_h = v.x < 0.0


func _jouer(nom: String) -> void:
	if _sprite.sprite_frames.has_animation(nom) and _sprite.animation != nom:
		_sprite.play(nom)


## Elle emporte un peu de ce qu'il y a le plus, jamais tout.
func _voler() -> void:
	var c := conf()
	var reste := mini(int(c["max"]), int(ceil(vivres() * float(c["part"]))))
	var pris := {}
	while reste > 0:
		var mieux := ""
		for id in Etat.reserve:
			if Donnees.ressources.get(id, {}).has("aliment") and int(Etat.reserve[id]) > (int(Etat.reserve[mieux]) if mieux != "" else 0):
				mieux = id
		if mieux == "":
			break
		Etat.reserve[mieux] = int(Etat.reserve[mieux]) - 1
		if int(Etat.reserve[mieux]) <= 0:
			Etat.reserve.erase(mieux)
		pris[mieux] = int(pris.get(mieux, 0)) + 1
		reste -= 1
	_pris = true
	if pris.is_empty():
		return
	Etat.inventaire_change.emit()
	Etat.signaler("maraude")
	Etat.alerter(0, c_texte("vol") % Donnees.texte_cout(pris))


# ------------------------------------------------------------------ sauvegarde
func vers_dict() -> Dictionary:
	return {"dernier": dernier, "decide": decide}


func depuis_dict(d: Dictionary) -> void:
	dernier = int(d.get("dernier", -100))
	decide = int(d.get("decide", -1))
