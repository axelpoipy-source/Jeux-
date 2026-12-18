extends Node2D
## Le personnage sur la carte vue de dessus : il marche dans les huit directions (clavier) ou
## vers le point touché (toucher, souris), contourne l'eau et les éléments solides en glissant le
## long, et exécute les gestes (ramasser, abattre, boire…) avec les animations de sa feuille.

var membre_id := 0
var carte: Node = null
var partie: Node = null
var sprite: AnimatedSprite2D = null
var vitesse := 56.0
var portee := 22.0
var selectionne := true
var court := false
var cible := Vector2(NAN, NAN)       # point où l'on marche (NAN : aucun)
var cible_objet: Node = null
var _geste_restant := 0.0
var _geste_fin: Callable
var _enfant := false
var _tenue := ""
var _revoir_tenue := 0.0
var _marche_cadence := 0.0
var _marche_fps := 1.0
var _course_fps := 1.0
var _course_cadence := 0.0
var _bloque := 0.0


func configurer(k: Node, p: Node, id: int, pos: Vector2) -> void:
	carte = k
	partie = p
	membre_id = id
	var perso: Dictionary = Donnees.personnage
	vitesse = float(perso.get("vitesse_px_s", 56))
	portee = float(perso.get("portee_action_px", 22))
	position = pos
	mettre_a_jour_apparence()


## Feuille du membre selon son âge et le vêtement porté (même règle que la vue de côté).
func mettre_a_jour_apparence() -> void:
	var m := Etat.membre(membre_id)
	if m.is_empty():
		return
	var enfant := not Etat.est_adulte(m)
	var tenue := Etat.vetement_porte(m)
	if sprite != null and enfant == _enfant and tenue == _tenue:
		return
	_enfant = enfant
	_tenue = tenue
	var pop: Dictionary = Donnees.population
	var decl: Dictionary = Donnees.personnage["sprite"].duplicate(true)
	var v: Variant = pop["variante_enfant"] if enfant else pop["variantes"][int(m["variante"]) % pop["variantes"].size()]
	if v is Dictionary and v.has("tenues"):
		v = v["tenues"].get(tenue, v["tenues"][""])
	if v is Dictionary:
		decl = v.duplicate(true)
	else:
		decl["feuille"] = v
	var m_anim: Dictionary = decl.get("animations", {}).get("marche", {})
	_marche_fps = float(m_anim.get("fps", 1))
	_marche_cadence = float(m_anim.get("frames", 1)) / float(m_anim["pas_px"]) if m_anim.has("pas_px") else 0.0
	var c_anim: Dictionary = decl.get("animations", {}).get("course", {})
	_course_fps = float(c_anim.get("fps", 1))
	_course_cadence = float(c_anim.get("frames", 1)) / float(c_anim["pas_px"]) if c_anim.has("pas_px") else 0.0
	var ancien := sprite
	sprite = FabriqueSprites.creer(decl)
	if ancien:
		sprite.flip_h = ancien.flip_h
		ancien.queue_free()
	add_child(sprite)
	sprite.play("idle")


func peut_travailler() -> bool:
	var m := Etat.membre(membre_id)
	return not m.is_empty() and Etat.est_adulte(m)


func occupe() -> bool:
	return _geste_restant > 0.0


func annuler() -> void:
	cible = Vector2(NAN, NAN)
	cible_objet = null
	court = false


func aller_vers(p: Vector2, en_courant := false) -> void:
	if occupe():
		return
	cible_objet = null
	cible = p
	court = en_courant


func aller_agir(o: Node, en_courant := false) -> void:
	if occupe():
		return
	cible_objet = o
	cible = o.position
	court = en_courant


static func anim_geste(def: Dictionary) -> String:
	var g: Dictionary = Donnees.personnage.get("gestes", {})
	for c in [def.get("id", ""), def.get("categorie", ""), def.get("action", "")]:
		if g.has(c):
			return g[c]
	return "action"


## Geste de duree secondes ; fin est appelé à la fin. vers : point regardé.
func geste(duree: float, fin: Callable, vers = null, anim := "action") -> void:
	annuler()
	_geste_restant = maxf(0.05, duree)
	_geste_fin = fin
	if vers is Vector2 and absf(vers.x - position.x) > 1.0:
		sprite.flip_h = vers.x < position.x
	if not sprite.sprite_frames.has_animation(anim):
		anim = Donnees.personnage.get("gestes", {}).get("_repli", {}).get(anim, "action")
	if not sprite.sprite_frames.has_animation(anim):
		anim = "action"
	sprite.speed_scale = 1.0
	sprite.play(anim)


func _process(delta: float) -> void:
	if sprite == null:
		return
	_revoir_tenue -= delta
	if _revoir_tenue <= 0.0:
		_revoir_tenue = 1.0
		mettre_a_jour_apparence()
	if occupe():
		_geste_restant -= delta
		if _geste_restant <= 0.0:
			_geste_restant = 0.0
			sprite.play("idle")
			var f := _geste_fin
			_geste_fin = Callable()
			if f.is_valid():
				f.call()
		return
	# les autres membres ne prennent pas les commandes : ils suivent celui qu'on dirige
	if partie and partie.humain != self:
		_suivre_meneur(delta)
		return
	# clavier : huit directions
	var dir := Vector2.ZERO
	if InputMap.has_action("haut"):
		dir = Input.get_vector("gauche", "droite", "haut", "bas")
	if dir != Vector2.ZERO:
		annuler()
		court = InputMap.has_action("courir") and Input.is_action_pressed("courir")
		_marcher(dir.normalized(), delta)
		return
	# manette virtuelle (téléphone) : la poussée règle l'allure, au bord on court
	var j: Control = partie.joystick if partie and "joystick" in partie else null
	if j and j.direction != Vector2.ZERO:
		annuler()
		var f: float = j.direction.length()
		court = f >= float(Donnees.joystick.get("course_au_dela", 0.92))
		_marcher(j.direction.normalized(), delta, INF, 1.0 if court else clampf(f / 0.9, 0.35, 1.0))
		return
	if cible_objet != null and (not is_instance_valid(cible_objet) or not cible_objet.est_interactif()):
		annuler()
	if not is_nan(cible.x):
		if cible_objet != null:
			cible = cible_objet.position
			var arret: float = maxf(portee, cible_objet.portee()) * 0.8 + cible_objet.rayon_solide + 2.0
			if position.distance_to(cible) <= arret:
				var o := cible_objet
				annuler()
				sprite.play("idle")
				partie.agir_sur(o)
				return
		var vers := cible - position
		if vers.length() < 1.5:
			annuler()
			sprite.play("idle")
			return
		var avant := position
		_marcher(vers.normalized(), delta, vers.length())
		# coincé contre un obstacle : on agit si l'objet est assez près, sinon on renonce
		if position.distance_to(avant) < 0.05:
			_bloque += delta
			if _bloque > 0.3:
				_bloque = 0.0
				var o := cible_objet
				annuler()
				sprite.play("idle")
				if o and position.distance_to(o.position) <= maxf(portee, o.portee()) + o.rayon_solide + 14.0:
					partie.agir_sur(o)
		else:
			_bloque = 0.0
		return
	if sprite.animation != "idle":
		sprite.play("idle")


## Avant le feu de la tribu, un membre recruté marche en file derrière celui que le joueur dirige
## (data/population.json « suite ») ; après, il reste au camp.
func _suivre_meneur(delta: float) -> void:
	var m: Node2D = partie.humain
	if m == null or partie.feu_tribu() != null:
		if sprite.animation != "idle":
			sprite.play("idle")
		return
	var su: Dictionary = Donnees.population.get("suite", {})
	var rang := 1
	for h in partie.humains.values():
		if h == self:
			break
		if h != m:
			rang += 1
	var ecart := float(su.get("ecart_px", 14)) + float(su.get("espacement_px", 13)) * (rang - 1)
	var vers := m.position - position
	if vers.length() <= ecart:
		if sprite.animation != "idle":
			sprite.play("idle")
		return
	court = vers.length() > ecart * 3.0
	_marcher(vers.normalized(), delta, vers.length() - ecart, float(su.get("vitesse_facteur", 1.2)))


## Avance dans la direction dir (unitaire), en glissant le long des obstacles. allure : part de la
## vitesse de marche (manette à demi poussée).
func _marcher(dir: Vector2, delta: float, max_d := INF, allure := 1.0) -> void:
	var f := float(Donnees.personnage.get("course", {}).get("facteur_vitesse", 1.6)) if court else allure
	var pas := minf(vitesse * f * carte.vitesse_a(position) * delta, max_d)
	var voulu := position + dir * pas
	var r := 4.0
	var p := position
	if carte.libre(voulu, r, self):
		p = voulu
	elif absf(dir.x) > 0.01 and carte.libre(position + Vector2(signf(dir.x) * pas, 0), r, self):
		p = position + Vector2(signf(dir.x) * pas, 0)
	elif absf(dir.y) > 0.01 and carte.libre(position + Vector2(0, signf(dir.y) * pas), r, self):
		p = position + Vector2(0, signf(dir.y) * pas)
	if absf(dir.x) > 0.2:
		sprite.flip_h = dir.x < 0.0
	var anim := "course" if court and sprite.sprite_frames.has_animation("course") else "marche"
	if sprite.animation != anim:
		sprite.play(anim)
	var cadence := _course_cadence if anim == "course" else _marche_cadence
	var fps := _course_fps if anim == "course" else _marche_fps
	if cadence > 0.0 and delta > 0.0:
		sprite.speed_scale = clampf(p.distance_to(position) / delta * cadence / fps, 0.25, 2.5)
	position = p


func rect_clic() -> Rect2:
	return Rect2(global_position.x - 9, global_position.y - 28, 18, 30)


func _draw() -> void:
	var ombre := Donnees.couleur("nuit_1")
	ombre.a = 0.3
	var pts := PackedVector2Array()
	for k in 12:
		var a := TAU * k / 12.0
		pts.append(Vector2(round(cos(a) * 6.0), round(sin(a) * 2.0) - 0.5))
	draw_colored_polygon(pts, ombre)
