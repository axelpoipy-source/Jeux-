extends Node2D
## Un membre de la tribu : marche sur la bande de sol, joue ses animations à états
## (idle, marche, action) et exécute des gestes. Le membre sélectionné obéit au joueur ;
## les autres vivent seuls (boire, manger, rester près du camp) selon data/population.json.

signal geste_termine

var membre_id := 0
var monde: Node = null
var partie: Node = null
var sprite: AnimatedSprite2D = null
var vitesse := 56.0
var portee := 22.0
var selectionne := false : set = _set_selectionne

var cible_x := NAN
var cible_objet: Node = null
var _geste_restant := 0.0
var _geste_fin: Callable
var _ombre: Color
var _marque: Color
var _rng := RandomNumberGenerator.new()
var _reflexion := 0.0
var _enfant := false
var _tenue := ""
var _revoir_tenue := 0.0
var _bateau: Sprite2D = null      # embarcation sous les pieds quand on navigue
var _bateau_id := ""
var court := false               # course : plus vite, plus de fatigue (personnage.course)
var _course_cadence := 0.0
var _course_fps := 1.0
var _marche_cadence := 0.0       # images de marche par unité parcourue (0 : vitesse d'animation fixe)
var _marche_fps := 1.0
var _en_file := false             # marche en file derrière le meneur (avant le feu de la tribu)
var _cote := 0                    # côté du meneur où l'on se tient (-1 gauche, 1 droite)
var _anims: Dictionary = {}       # animations déclarées de la feuille portée (projectiles)
var _cible_geste: Node = null     # objet visé par le geste en cours (où vole la lance)


func configurer(m: Node, p: Node, id: int, x: float) -> void:
	monde = m
	partie = p
	membre_id = id
	var perso: Dictionary = Donnees.personnage
	vitesse = float(perso.get("vitesse_px_s", 56))
	portee = float(perso.get("portee_action_px", 22))
	_ombre = Donnees.couleur("nuit_1")
	_ombre.a = 0.3
	_marque = Donnees.couleur("ciel_4")
	_rng.seed = hash([Etat.graine, "autonomie", id])
	z_index = 4
	position = Vector2(round(x), round(monde.hauteur_pas(x)))
	mettre_a_jour_apparence()
	annuler()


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
	# une variante est une feuille au même découpage que le personnage, une déclaration de
	# sprite complète (feuille, cadre, animations), ou des « tenues » : une déclaration par
	# vêtement porté (clé = ressource vêtement, "" = sans vêtement)
	if v is Dictionary and v.has("tenues"):
		v = v["tenues"].get(tenue, v["tenues"][""])
	if v is Dictionary:
		decl = v.duplicate(true)
	else:
		decl["feuille"] = v
	# « pas_px » : distance parcourue pendant un cycle de marche. La cadence des images suit
	# alors la vitesse réelle, pour que les pieds ne glissent pas sur le sol.
	var m_anim: Dictionary = decl.get("animations", {}).get("marche", {})
	_marche_fps = float(m_anim.get("fps", 1))
	_marche_cadence = float(m_anim.get("frames", 1)) / float(m_anim["pas_px"]) if m_anim.has("pas_px") else 0.0
	var c_anim: Dictionary = decl.get("animations", {}).get("course", {})
	_course_fps = float(c_anim.get("fps", 1))
	_course_cadence = float(c_anim.get("frames", 1)) / float(c_anim["pas_px"]) if c_anim.has("pas_px") else 0.0
	var ancien := sprite
	_anims = decl.get("animations", {})
	sprite = FabriqueSprites.creer(decl)
	sprite.frame_changed.connect(_sur_image)
	if ancien:
		sprite.flip_h = ancien.flip_h
		sprite.material = ancien.material
		if sprite.sprite_frames.has_animation(ancien.animation):
			sprite.play(ancien.animation)
		ancien.queue_free()
	add_child(sprite)


func placer(x: float) -> void:
	annuler()
	position = Vector2(round(x), round(monde.hauteur_pas(x)))


func peut_travailler() -> bool:
	var m := Etat.membre(membre_id)
	return not m.is_empty() and Etat.est_adulte(m)


func occupe() -> bool:
	return _geste_restant > 0.0


func annuler() -> void:
	cible_x = NAN
	cible_objet = null
	_set_court(false)


func aller_vers(x: float, en_courant: bool = false) -> void:
	if occupe():
		return
	cible_objet = null
	cible_x = clamp(x, monde.limite_gauche(), monde.limite_droite())
	_set_court(en_courant)


func aller_agir(o: Node, en_courant: bool = false) -> void:
	if occupe():
		return
	cible_objet = o
	cible_x = o.position.x
	_set_court(en_courant)


## Facteur de vitesse de la course (data/objets : personnage.course.facteur_vitesse).
func facteur_course() -> float:
	return float(Donnees.personnage.get("course", {}).get("facteur_vitesse", 1.0)) if court else 1.0


func _set_court(v: bool) -> void:
	court = v
	var m := Etat.membre(membre_id)
	if not m.is_empty():
		m["court"] = v


## Lance un geste de durée donnée ; fin est appelée à la fin du geste. anim : animation à jouer
## (cueillir, abattre…), « action » si la feuille de ce membre ne l'a pas.
func geste(duree: float, fin: Callable, vers_x: float = NAN, anim: String = "action", cible: Node = null) -> void:
	annuler()
	if not is_nan(vers_x):
		sprite.flip_h = vers_x < position.x
	_geste_restant = max(0.05, duree)
	_geste_fin = fin
	_cible_geste = cible
	if not sprite.sprite_frames.has_animation(anim):
		anim = Donnees.personnage.get("gestes", {}).get("_repli", {}).get(anim, "action")
	sprite.play(anim if sprite.sprite_frames.has_animation(anim) else "action")


## À l'image déclarée (« projectile » de l'animation), l'objet tenu part : une lance vole de la
## main jusqu'à la bête visée, s'y plante un instant puis s'efface.
func _sur_image() -> void:
	var pr: Dictionary = _anims.get(sprite.animation, {}).get("projectile", {})
	if pr.is_empty() or sprite.frame != int(pr.get("image", 0)) or not occupe():
		return
	var sens := -1.0 if sprite.flip_h else 1.0
	var main: Array = pr.get("main", [0, -12])
	var depart := position + Vector2(float(main[0]) * sens, float(main[1]))
	var arrivee := depart + Vector2(60.0 * sens, 4.0)
	if _cible_geste != null and is_instance_valid(_cible_geste):
		arrivee = _cible_geste.position + Vector2(0, -FabriqueSprites.taille(_cible_geste.def["sprite"]).y * 0.5)
	var l := Lance.new()
	l.preparer(pr, depart, arrivee)
	get_parent().add_child(l)


## Lance en vol (dessinée en code, couleurs de la palette déclarées dans les données).
class Lance extends Node2D:
	var _a := Vector2.ZERO
	var _b := Vector2.ZERO
	var _duree := 0.3
	var _fleche := 6.0
	var _t := 0.0
	var _plantee := 0.6
	var _efface := 0.3
	var _long := 26.0
	var _moment := ""             # ce qu'on entend quand elle se plante (data/sons.json)
	var _c: Dictionary = {}

	func preparer(pr: Dictionary, a: Vector2, b: Vector2) -> void:
		_a = a
		_b = b
		var d := a.distance_to(b)
		_duree = clampf(d / float(pr.get("vitesse", 260)), 0.12, 0.7)
		_fleche = minf(float(pr.get("fleche_max", 10)), d * 0.12)
		_plantee = float(pr.get("plantee_s", 0.6))
		_efface = float(pr.get("effacement_s", 0.3))
		_long = float(pr.get("longueur", 26))
		_moment = str(pr.get("moment", ""))
		for k in ["hampe", "contour", "pointe"]:
			_c[k] = Donnees.couleur(pr.get("couleurs", {}).get(k, "nuit_1"))
		z_index = 5
		_placer(0.0)

	func _placer(u: float) -> void:
		var p := _a.lerp(_b, u) + Vector2(0, -_fleche * 4.0 * u * (1.0 - u))
		var dp := (_b - _a) + Vector2(0, -_fleche * 4.0 * (1.0 - 2.0 * u))
		position = p.round()
		rotation = dp.angle()

	func _process(delta: float) -> void:
		if _moment != "" and _t < _duree and _t + delta >= _duree:
			Sons.moment(_moment, _b)
		_t += delta
		if _t < _duree:
			_placer(_t / _duree)
		else:
			_placer(1.0)
			var reste := _t - _duree - _plantee
			if reste > 0.0:
				modulate.a = 1.0 - reste / maxf(0.01, _efface)
				if reste >= _efface:
					queue_free()
		queue_redraw()

	func _draw() -> void:
		# la pointe est à l'origine (elle se plante dans la cible), la hampe derrière
		var px := 0.5
		draw_rect(Rect2(-_long, -px * 1.5, _long - 3.0, px * 3.0), _c["contour"])
		draw_rect(Rect2(-_long + px, -px * 0.5, _long - 3.0 - px * 2.0, px), _c["hampe"])
		draw_colored_polygon(PackedVector2Array([Vector2(1, 0), Vector2(-3.5, -1.5), Vector2(-3.5, 1.5)]), _c["contour"])
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(-3, -0.75), Vector2(-3, 0.75)]), _c["pointe"])


## Animation du geste fait sur un objet, d'après « gestes » du personnage (data/objets) :
## d'abord l'identifiant de l'objet, puis sa catégorie, puis son action.
static func anim_geste(def: Dictionary) -> String:
	if def.has("minage"):
		# le geste suit l'outil vraiment tenu (galet percuteur, pic de pierre, pic en bois de cerf)
		var a: String = Minage.outil(true, def).get("anim", "")
		if a != "":
			return a
	var g: Dictionary = Donnees.personnage.get("gestes", {})
	for cle in [def.get("id", ""), def.get("categorie", ""), def.get("action", "")]:
		if g.has(cle):
			return g[cle]
	return "action"


func _process(delta: float) -> void:
	if monde == null or sprite == null:
		return
	if sprite.animation != "marche" and sprite.animation != "course":
		sprite.speed_scale = 1.0
	# la tenue suit les vêtements du stock et le climat du moment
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
			geste_termine.emit()
		return

	if selectionne:
		var dir := Input.get_axis("gauche", "droite") if InputMap.has_action("gauche") else 0.0
		if dir != 0.0:
			annuler()
			_set_court(InputMap.has_action("courir") and Input.is_action_pressed("courir"))
			_deplacer(dir * vitesse * facteur_course() * delta)
			return
	else:
		var rang: int = partie.rang_dans_la_file(self)
		if rang >= 0:
			# en marche avec la tribu : on boit et mange au besoin, sinon on suit
			_reflexion -= delta
			if _reflexion <= 0.0:
				_reflexion = _rng.randf_range(1.0, 3.0)
				_besoins_urgents(float(Donnees.population["suite"].get("boire_portee_px", 240)))
			if cible_objet == null and not occupe():
				_suivre(rang)
		elif is_nan(cible_x):
			_reflexion -= delta
			if _reflexion <= 0.0:
				_reflexion = _rng.randf_range(1.0, 3.0)
				_decider()

	if cible_objet != null and (not is_instance_valid(cible_objet) or not cible_objet.est_interactif()):
		annuler()
	if not is_nan(cible_x):
		var arret := 1.0
		if cible_objet != null:
			arret = cible_objet.portee() * 0.9 if cible_objet.portee() > 0.0 else portee * 0.6
		var dx := cible_x - position.x
		if abs(dx) <= arret:
			var o := cible_objet
			annuler()
			# en file derrière un meneur qui marche, on ne s'arrête pas d'une image à l'autre
			if not (_en_file and _chef_marche()):
				sprite.play("idle")
			if o != null:
				partie.agir_sur(o, self)
		else:
			var facteur := float(Donnees.personnage.get("autonome", {}).get("vitesse_facteur", 1.0))
			if _en_file:
				facteur = float(Donnees.population["suite"].get("vitesse_facteur", 1.0))
			var v := vitesse * facteur_course() * (1.0 if selectionne else facteur)
			_deplacer(sign(dx) * min(abs(dx), v * delta))
		return
	if sprite.animation != "idle":
		sprite.play("idle")


## Suit celui que le joueur dirige, en file derrière lui : le rang 0 marche juste derrière,
## les suivants s'espacent (data/population.json « suite »). Quand le meneur s'arrête,
## chacun reste du côté où il était.
func _suivre(rang: int) -> void:
	var chef: Node2D = partie.humain
	var suite: Dictionary = Donnees.population["suite"]
	if _chef_marche():
		_cote = 1 if chef.sprite.flip_h else -1
	elif _cote == 0:
		_cote = 1 if position.x > chef.position.x else -1
	var place: float = chef.position.x + _cote * (float(suite["ecart_px"]) + rang * float(suite["espacement_px"]))
	# on repart quand le meneur marche ou s'est éloigné ; sinon on reste où l'on est
	if not is_nan(cible_x) or _chef_marche() or absf(place - position.x) > float(suite["depart_px"]):
		cible_x = place
		_en_file = true


func _chef_marche() -> bool:
	var chef: Node2D = partie.humain
	return chef != null and is_instance_valid(chef) and chef.sprite != null and chef.sprite.animation == "marche"


## Boire (eau à moins de portee_eau) et manger quand le besoin presse. Renvoie vrai si un geste ou une marche est lancé.
func _besoins_urgents(portee_eau := INF) -> bool:
	var m := Etat.membre(membre_id)
	if m.is_empty():
		return false
	var auto: Dictionary = Donnees.population["autonomie"]
	if Etat.gestion_tribu:
		m = {"besoins": {}}   # la tribu se nourrit sur le stock chaque jour
	if m["besoins"].get("eau", 100.0) < float(auto["boire_sous"]):
		var eau: Node = monde.objet_type_proche("point_eau", position.x)
		if eau and absf(eau.position.x - position.x) <= portee_eau:
			aller_agir(eau)
			return true
	if m["besoins"].get("nourriture", 100.0) < float(auto["manger_sous"]):
		var nom := Etat.manger(membre_id)
		if nom != "":
			geste(1.0, Callable())
			return true
	if m["besoins"].get("sommeil", 100.0) < float(auto.get("dormir_sous", 25)):
		# vue de côté : le villageois fatigué s'assoupit sur place
		var sol: Dictionary = auto.get("dormir_par_terre", {})
		if not sol.is_empty():
			var id := membre_id
			geste(float(sol.get("duree_s", 6.0)), func(): Etat.appliquer_besoins(sol.get("effet_besoins", {}), id))
			return true
	return false


## Comportement autonome : boire, manger, puis flâner près du camp.
func _decider() -> void:
	_en_file = false
	if _besoins_urgents():
		return
	var auto: Dictionary = Donnees.population["autonomie"]
	var camp: float = partie.position_camp()
	var r := float(auto["rayon_errance_px"])
	if abs(position.x - camp) > r or _rng.randf() < 0.3:
		aller_vers(camp + _rng.randf_range(-r, r))


func _deplacer(dx: float) -> void:
	var voulu := position.x + dx
	# l'eau qu'on ne sait pas encore franchir arrête la marche (pont, radeau, pirogue)
	var x: float = monde.borner(position.x, voulu)
	sprite.flip_h = dx < 0
	if absf(x - voulu) > 0.01:
		if selectionne:
			monde.signaler_bord(x)
		if absf(x - position.x) < 0.01:
			annuler()
			sprite.play("idle")
			return
	var anim := "course" if court and sprite.sprite_frames.has_animation("course") else "marche"
	if sprite.animation != anim:
		sprite.play(anim)
	var cadence := _course_cadence if anim == "course" else _marche_cadence
	var fps := _course_fps if anim == "course" else _marche_fps
	var dt := get_process_delta_time()
	if cadence > 0.0 and dt > 0.0:
		sprite.speed_scale = clampf(absf(x - position.x) / dt * cadence / fps, 0.25, 2.5)
	# hauteur arrondie au pixel d'écran (demi-unité) : la montée d'une pente se fait pixel par pixel
	position = Vector2(x, round(monde.hauteur_pas(x) * Donnees.ECHELLE_ART) / Donnees.ECHELLE_ART)
	_maj_bateau(x)


## Dessine sous le membre l'embarcation qui le porte sur un lac ou la mer.
func _maj_bateau(x: float) -> void:
	var id: String = monde.embarcation_a(x)
	if id == _bateau_id:
		if _bateau:
			_bateau.flip_h = sprite.flip_h
		return
	_bateau_id = id
	if _bateau:
		_bateau.queue_free()
		_bateau = null
	var r: Dictionary = Donnees.ressources.get(id, {})
	if r.has("sprite"):
		_bateau = Sprite2D.new()
		_bateau.texture = Donnees.texture(r["sprite"])
		_bateau.centered = true
		_bateau.offset = Vector2(0, -_bateau.texture.get_height() / 2.0 + 3.0)
		_bateau.flip_h = sprite.flip_h
		add_child(_bateau)


func _set_selectionne(v: bool) -> void:
	selectionne = v
	if v:
		annuler()
	queue_redraw()


func rect_clic() -> Rect2:
	return Rect2(global_position.x - 9, global_position.y - 28, 18, 30)


func _draw() -> void:
	# ombre portée au sol, douce (pas de barre) ; la marque du membre dirigé n'apparaît que
	# lorsqu'il y a plusieurs membres à distinguer
	draw_rect(Rect2(-4, -0.5, 8, 1), _ombre)
	draw_rect(Rect2(-2.5, -1, 5, 0.5), _ombre)
	if selectionne and Etat.membres.size() > 1:
		draw_rect(Rect2(-3, 2, 6, 0.5), _marque)
