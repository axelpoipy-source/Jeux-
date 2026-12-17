extends Node2D
## Objet de la carte vue de dessus : un élément de data/objets/ posé à plat sur la carte, pied au
## sol (origine en bas au centre), trié en profondeur par sa position y. Même logique de jeu que
## l'objet de la vue de côté (verifier, agir, épuisement, repousse), lue dans les mêmes données ;
## seuls le placement et les déplacements des bêtes passent en deux dimensions.

var def: Dictionary = {}
var cle := ""                 # identifiant stable dans la carte (morceau:rang), "" si posé par le joueur
var carte: Node = null
var sprite: AnimatedSprite2D = null
var usages := 0
var epuise := false
var repousse_restante := 0.0
var restes := 0
var vie := -1.0
var selectionne := false : set = _set_selectionne
var rayon_solide := 0.0       # rayon de l'emprise au sol qui bloque le passage (0 : aucune)
var invisible := false        # eau où l'on boit : pas de dessin
var _origine := Vector2.ZERO
var _cible := Vector2.ZERO
var _pause := 0.0
var _peur := "calme"
var _cache := 0.0
var _rng := RandomNumberGenerator.new()
var _lumiere: PointLight2D = null
var _largeur := 16.0
var index := 0                # pour la géologie (scripts/minage.gd)
var gisement: Dictionary = {}
var minage_reste: Dictionary = {}


func configurer(d: Dictionary, c: String, pos: Vector2, k: Node) -> void:
	def = d
	cle = c
	carte = k
	position = pos.round()
	_origine = position
	_cible = position
	_rng.seed = hash([Etat.graine, "objet", c, d.get("id", "")])
	if def.has("sprite") and not invisible:
		sprite = FabriqueSprites.creer(def["sprite"])
		_largeur = float(def["sprite"]["cadre"][0])
		add_child(sprite)
		# les variantes d'une même espèce se tournent au hasard, pour la diversité
		if def.has("comportement") or _rng.randf() < 0.5:
			sprite.flip_h = _rng.randf() < 0.5
		sprite.frame = _rng.randi_range(0, maxi(0, sprite.sprite_frames.get_frame_count(sprite.animation) - 1))
	var solides: Dictionary = Donnees.carte.get("peuplement", {}).get("solides", {})
	for cle_s in [def.get("categorie", ""), def.get("id", "")]:
		if solides.has(cle_s):
			rayon_solide = _largeur * float(solides[cle_s])
	index = hash(c) & 0xffffff
	if def.has("minage") and sprite:
		Minage.preparer(self)
	if def.has("duree_vie_s"):
		vie = float(def["duree_vie_s"]) * Technologies.modificateur(def.get("modificateur_duree", ""))
	if def.has("lumiere"):
		_creer_lumiere(def["lumiere"])
	_revoir_traitement()
	queue_redraw()


## Seuls les objets qui changent d'eux-mêmes (bêtes, feu qui s'éteint, plante qui repousse, grand
## élément qui peut cacher le personnage) sont traités à chaque image.
func _revoir_traitement() -> void:
	set_process(def.has("comportement") or vie > 0.0 or repousse_restante > 0.0 or (sprite != null and _largeur > 40.0))


func est_interactif() -> bool:
	if epuise:
		return restes > 0
	if def.get("plan", "") != "jeu" or not def.has("action") or _peur == "cache":
		return false
	if def.has("saisons_recolte") and not (Etat.saison().get("id", "") in def["saisons_recolte"]):
		return false
	var p: String = def.get("periode", "")
	return p == "" or (p == "nuit") == Etat.est_nuit()


func portee() -> float:
	return float(def.get("portee_action_px", 0))


## Rectangle touchable (coordonnées du monde).
func rect_clic() -> Rect2:
	if sprite == null:
		return Rect2(position - Vector2(8, 8), Vector2(16, 16))
	var t := FabriqueSprites.taille(def["sprite"])
	return Rect2(position.x - t.x / 2 - 3, position.y - t.y - 3, t.x + 6, t.y + 6)


func verifier() -> Dictionary:
	if epuise:
		return {"ok": restes > 0, "raison": ""}
	if def.has("minage"):
		var vm := Minage.verifier(self)
		if not vm["ok"]:
			return vm
	var req: Dictionary = def.get("requiert", {})
	if req.has("debloque") and not Technologies.est_debloque(req["debloque"]):
		return {"ok": false, "raison": req.get("message", "Impossible pour l'instant.")}
	if req.has("technologie") and not (Technologies.etat(req["technologie"]) in req["etats"]):
		return {"ok": false, "raison": req.get("message", "Impossible pour l'instant.")}
	if req.has("outil") and not Etat.est_equipe(req["outil"]) and Etat.outil_equipe_pour(str(def.get("action", ""))) == "":
		if Etat.possede({req["outil"]: 1}):
			Etat.essayer("echec:outil_au_sac")
			return {"ok": false, "raison": Donnees.inventaire.get("message_outil_au_sac", "L'outil est au sac.")}
		return {"ok": false, "raison": req.get("message_outil", "Il manque un outil.")}
	var geste: String = def.get("action", "")
	var go: Dictionary = Donnees.inventaire.get("gestes_outilles", {}).get(geste, {})
	if not go.is_empty() and not def.has("minage") and Etat.outil_equipe_pour(geste) == "":
		if Etat.possede_outil_pour(geste):
			Etat.essayer("echec:outil_au_sac")
			return {"ok": false, "raison": Donnees.inventaire.get("message_outil_au_sac", "L'outil est au sac.")}
		return {"ok": false, "raison": go.get("message", "Il manque un outil.")}
	var cout: Dictionary = def.get("cout", {})
	if not Etat.possede(cout):
		return {"ok": false, "raison": "Il manque : " + Etat.manquants(cout)}
	return {"ok": true, "raison": ""}


func duree_usage() -> float:
	if epuise and restes > 0:
		return float(def.get("epuisement", {}).get("restes", {}).get("duree_usage", 1.0))
	var f: float = Etat.effet_outils(str(def.get("action", "")))["duree"]
	return float(def.get("duree_usage", 1.0)) * (Minage.facteur_duree() if def.has("minage") else 1.0) * f


func _recolte() -> Dictionary:
	var ef: Dictionary = Etat.effet_outils(str(def.get("action", "")))
	var r := {}
	for id in def.get("ressource", {}):
		r[id] = int(ceil(int(def["ressource"][id]) * float(ef["rendement"]) - 0.001))
	if def.has("ressource"):
		for id in ef["bonus"]:
			r[id] = int(r.get(id, 0)) + int(ef["bonus"][id])
	return r


func agir(acteur_id: int) -> void:
	if not est_interactif() or not verifier()["ok"]:
		return
	if epuise:
		var rs: Dictionary = def.get("epuisement", {}).get("restes", {})
		Etat.ajouter(rs.get("ressource", {}))
		Etat.essayer("fait:restes")
		restes -= 1
		if restes <= 0:
			self.selectionne = false
		return
	Etat.retirer(def.get("cout", {}))
	var recolte := _recolte()
	Etat.ajouter(recolte)
	Etat.essayer("fait:" + str(def.get("action", "")))
	Etat.appliquer_besoins(def.get("effet_besoins", {}), acteur_id)
	if def.has("prolongation_s"):
		vie += float(def["prolongation_s"]) * Technologies.modificateur(def.get("modificateur_duree", ""))
	if not recolte.is_empty():
		Etat.dire("+ " + Donnees.texte_cout(recolte))
	if def.has("minage"):
		Minage.coup(self)
	if def.has("evenement"):
		Etat.signaler(def["evenement"])
	var ep: Dictionary = def.get("epuisement", {})
	if not ep.is_empty():
		usages += 1
		if usages >= int(ep.get("apres_usages", 1)):
			_epuiser()
	if def.has("minage") and not epuise:
		Minage.apparence(self)


func _epuiser() -> void:
	var ep: Dictionary = def.get("epuisement", {})
	epuise = true
	self.selectionne = false
	restes = int(ep.get("restes", {}).get("usages", 0)) if ep.has("animation_epuise") else 0
	if ep.has("repousse_s"):
		repousse_restante = float(ep["repousse_s"])
	_revoir_traitement()
	if ep.has("animation_epuise") and sprite and sprite.sprite_frames.has_animation(ep["animation_epuise"]):
		sprite.play(ep["animation_epuise"])
	else:
		visible = false
	carte.noter_etat(self)


func _process(delta: float) -> void:
	if epuise and repousse_restante > 0.0:
		repousse_restante -= delta
		if repousse_restante <= 0.0:
			epuise = false
			usages = 0
			visible = true
			if sprite:
				sprite.play(sprite.sprite_frames.get_animation_names()[0])
			carte.noter_etat(self)
	if vie > 0.0:
		vie -= delta
		if vie <= 0.0:
			carte.retirer_objet(self)
			return
	if def.has("comportement") and not epuise and sprite:
		_bouger(delta)
	if sprite:
		# un grand élément qui cache le personnage devient translucide
		var h: Node2D = carte.heros
		var cache := h != null and h.position.y < position.y - 2 and rect_clic().has_point(h.position - Vector2(0, 10)) \
			and _largeur > 40.0
		var a := 0.5 if cache else 1.0
		sprite.modulate.a = move_toward(sprite.modulate.a, a, delta * 3.0)


# ------------------------------------------------------------------ bêtes
## Errance en deux dimensions autour du lieu d'origine ; une bête craintive fuit le personnage
## (data : comportement.craintif) et, si elle a un terrier, s'y cache un moment.
func _bouger(delta: float) -> void:
	var c: Dictionary = def["comportement"]
	var cr: Dictionary = c.get("craintif", {})
	var h: Node2D = carte.heros
	if _peur == "cache":
		_cache -= delta
		if _cache <= 0.0:
			_peur = "calme"
			visible = true
		return
	if not cr.is_empty() and h != null:
		var d := position.distance_to(h.position)
		if d < float(cr.get("fuite_px", 40)) or (_peur == "fuite" and d < float(cr.get("alerte_px", 80)) * 1.4):
			_peur = "fuite"
			var dir := (position - h.position).normalized()
			if dir == Vector2.ZERO:
				dir = Vector2.RIGHT
			var p := position + dir * float(cr.get("vitesse_fuite_px_s", 60)) * delta
			if carte.libre(p, 3.0, self):
				position = p
			else:
				var lat := Vector2(-dir.y, dir.x)
				p = position + lat * float(cr.get("vitesse_fuite_px_s", 60)) * delta
				if carte.libre(p, 3.0, self):
					position = p
			_animer("fuite", dir.x)
			if cr.has("terrier") and d > float(cr.get("fuite_px", 40)) * 1.3 and _rng.randf() < delta * 0.6:
				_peur = "cache"
				_cache = float(cr.get("cache_s", 10))
				visible = false
				selectionne = false
			return
		if _peur == "fuite":
			_peur = "calme"
			_origine = position
	_pause -= delta
	if _pause > 0.0:
		_animer("idle", 0.0)
		return
	var v := float(c.get("vitesse_px_s", 15))
	var vers := _cible - position
	if vers.length() < 2.0:
		var ps: Array = c.get("pause_s", [1.5, 4.0])
		_pause = _rng.randf_range(float(ps[0]), float(ps[1]))
		var r := float(c.get("rayon_px", 60))
		_cible = _origine + Vector2(_rng.randf_range(-r, r), _rng.randf_range(-r, r) * 0.6)
		return
	var p := position + vers.normalized() * minf(v * delta, vers.length())
	if carte.libre(p, 3.0, self):
		position = p
		_animer("marche", vers.x)
	else:
		_cible = position


func _animer(anim: String, dx: float) -> void:
	if not sprite.sprite_frames.has_animation(anim):
		anim = "marche" if anim == "fuite" and sprite.sprite_frames.has_animation("marche") else sprite.sprite_frames.get_animation_names()[0]
	if sprite.animation != anim:
		sprite.play(anim)
	if absf(dx) > 0.1:
		# les feuilles des bêtes regardent vers la droite
		sprite.flip_h = dx < 0.0


# ------------------------------------------------------------------ dessin
func _set_selectionne(v: bool) -> void:
	selectionne = v
	if sprite:
		# lueur de sélection : l'objet visé s'éclaircit
		sprite.self_modulate = Color(1.3, 1.25, 1.1) if v else Color.WHITE
	queue_redraw()


## Ombre au sol, ellipse pixelisée sous le pied ; anneau sous l'objet visé.
func _draw() -> void:
	if sprite == null:
		return
	var l := clampf(_largeur * 0.32, 4.0, 30.0)
	var hh := maxf(2.0, round(l * 0.35))
	var ombre := Donnees.couleur("nuit_1")
	ombre.a = 0.28
	var pts := PackedVector2Array()
	for k in 16:
		var ang := TAU * k / 16.0
		pts.append(Vector2(round(cos(ang) * l), round(sin(ang) * hh - 1)))
	draw_colored_polygon(pts, ombre)
	if selectionne:
		var c := Donnees.couleur("sable_3")
		for k in 16:
			if k % 2 == 0:
				draw_line(pts[k] * 1.25, pts[(k + 1) % 16] * 1.25, c, 1.0)


func _creer_lumiere(l: Dictionary) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = int(l["rayon_px"]) * 2
	tex.height = int(l["rayon_px"]) * 2
	_lumiere = PointLight2D.new()
	_lumiere.texture = tex
	_lumiere.color = Donnees.couleur(l["couleur"])
	_lumiere.energy = float(l["energie"])
	_lumiere.position = Vector2(0, -8)
	add_child(_lumiere)


func vers_dict() -> Dictionary:
	return {"usages": usages, "epuise": epuise, "repousse": repousse_restante, "restes": restes, "vie": vie}


func depuis_dict(d: Dictionary) -> void:
	usages = int(d.get("usages", 0))
	repousse_restante = float(d.get("repousse", 0.0))
	restes = int(d.get("restes", 0))
	vie = float(d.get("vie", vie))
	_revoir_traitement()
	if d.get("epuise", false):
		epuise = true
		var ep: Dictionary = def.get("epuisement", {})
		if ep.has("animation_epuise") and sprite and sprite.sprite_frames.has_animation(ep["animation_epuise"]):
			sprite.play(ep["animation_epuise"])
		else:
			visible = false
