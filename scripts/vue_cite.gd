extends Control
## La vue d'en haut (demande d'Axel du 23/12 : construire « un peu comme si on était un dieu ») : la
## barre du bas (quartiers à tracer, grands bâtiments, métiers, retour au personnage), le tracé des
## quartiers au doigt ou à la souris, et la promenade du regard. Le compte de la cité est dans
## scripts/cite.gd ; les réglages, dans data/cite.json « vue ».

var hud: CanvasLayer = null
var partie: Node = null
var outil := ""                        # quartier à tracer, "effacer", ou "" : on se promène
var _barre: PanelContainer = null
var _tete: VBoxContainer = null
var _boutons: Dictionary = {}
var _etat: HBoxContainer = null
var _parole: Label = null
var _calque: Node2D = null             # les parcelles qu'on est en train de tracer, dans le monde
var _tenu := false
var _appui := Vector2.INF              # écran : où le pointeur s'est posé, tant qu'il n'a pas glissé
var _depuis := Vector2.ZERO            # monde : où le tracé a commencé
var _dernier := Vector2.ZERO           # écran : dernier point du pointeur
var _gene: Array = []
var _parcelles: Array = []
var _cadre := Rect2()


func configurer(h: CanvasLayer) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_barre = PanelContainer.new()
	add_child(_barre)
	_barre.resized.connect(func(): hud._cuire_panneau(_barre); _placer())
	# le compte de la cité et sa phrase, en haut, entre les besoins et les icônes
	_tete = VBoxContainer.new()
	_tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tete.add_theme_constant_override("separation", 2)
	add_child(_tete)
	var cartouche: StyleBox = hud._etiquette.get_theme_stylebox("panel")
	var cadre := PanelContainer.new()
	cadre.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cadre.add_theme_stylebox_override("panel", cartouche)
	_tete.add_child(cadre)
	_etat = HBoxContainer.new()
	_etat.add_theme_constant_override("separation", 6)
	cadre.add_child(_etat)
	_parole = Label.new()
	_parole.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_parole.add_theme_font_size_override("font_size", 8)
	_parole.add_theme_stylebox_override("normal", cartouche)
	_parole.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	_parole.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tete.add_child(_parole)
	var rangee := HBoxContainer.new()
	rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	rangee.add_theme_constant_override("separation", 2)
	_barre.add_child(rangee)
	var c: Dictionary = Donnees.cite["vue"]
	var t: Dictionary = c["textes"]
	for q in Donnees.cite["quartiers"]:
		_bouton(rangee, q["id"], q["icone"], q["nom"], q["aide"], func(): choisir(q["id"]))
	_bouton(rangee, "effacer", c["icone_effacer"], t["retirer"], t["effacer"], func(): choisir("effacer"))
	_bouton(rangee, "grands", c["icone_grands"], t["grands"], t["aide_grands"], func(): choisir(""); hud.basculer("camp"))
	_bouton(rangee, "metiers", c["icone_metiers"], t["metiers"], t["aide_metiers"], func(): choisir(""); hud.basculer("metiers"))
	var g: Dictionary = Donnees.regne["textes"]
	_bouton(rangee, "expeditions", "ui/branche_voyage.png", g["expeditions"], g["aide_expeditions"], func(): choisir(""); hud.basculer("expeditions"))
	_bouton(rangee, "regne", "ui/couronne.png", g["gouverner"], g["aide_gouverner"], func(): choisir(""); hud.basculer("regne"))
	_bouton(rangee, "retour", c["icone_retour"], t["retour"], t["aide_retour"], func(): partie.fermer_vue_haute())


func _bouton(parent: Control, id: String, icone: String, nom: String, aide: String, action: Callable) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = id == "effacer" or not Donnees.cite["quartiers"].filter(func(q): return q["id"] == id).is_empty()
	b.icon = Donnees.texture(icone)
	b.text = nom
	b.tooltip_text = aide
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", 7)
	b.add_theme_constant_override("icon_max_width", 14)
	b.custom_minimum_size = Vector2(46, 27)
	b.pressed.connect(action)
	parent.add_child(b)
	_boutons[id] = b


func montrer(oui: bool) -> void:
	partie = hud.partie
	visible = oui
	choisir("")
	if is_instance_valid(_calque):
		_calque.queue_free()
	_calque = null
	if oui:
		_montrer_boutons()
		_habiller()
		_calque = Node2D.new()
		_calque.z_index = 48
		_calque.draw.connect(_dessiner_trace)
		partie.monde.add_child(_calque)
		_maj()


## Gouverner et les expéditions viennent avec la troisième étape ; « Marcher » s'en va alors.
func _montrer_boutons() -> void:
	var g: bool = partie.gouverne()
	_boutons["regne"].visible = g
	_boutons["expeditions"].visible = g
	_boutons["retour"].visible = not g


## La barre prend l'habillage de l'âge où l'on est, sur un bord plus fin que les fenêtres.
func _habiller() -> void:
	_barre.remove_theme_stylebox_override("panel")
	var s: StyleBox = _barre.get_theme_stylebox("panel").duplicate()
	s.set_content_margin_all(float(Donnees.cite["vue"]["marge_barre"]))
	_barre.set_meta("style_source", s)
	hud._cuire_panneau(_barre)
	for b in _boutons.values():
		for etat in ["normal", "hover", "pressed", "hover_pressed"]:
			var f: StyleBox = hud._theme.get_stylebox("pressed" if etat == "hover_pressed" else etat, "Button").duplicate()
			f.set_content_margin_all(2)
			b.add_theme_stylebox_override(etat, f)
	_barre.reset_size()


func choisir(id: String) -> void:
	outil = "" if id == outil else id
	lacher()
	for k in _boutons:
		if _boutons[k].toggle_mode:
			_boutons[k].set_pressed_no_signal(k == outil)
	if visible:
		_maj()


func _process(delta: float) -> void:
	if not visible or partie == null or partie.monde == null:
		return
	_barre.visible = hud._panneau == null and partie.placement.is_empty()
	_tete.visible = hud._panneau == null and (hud.guide == null or not hud.guide._carte.is_visible_in_tree()) and not hud._bandeau_lu()
	if Engine.get_process_frames() % 30 == 0:
		_maj()
	if hud._panneau != null:
		return
	var d := Input.get_vector("gauche", "droite", "haut", "bas") if InputMap.has_action("haut") else Vector2.ZERO
	if d != Vector2.ZERO:
		var large: float = get_viewport_rect().size.x / partie.monde.get_canvas_transform().get_scale().x
		partie.deplacer_regard(d * large * float(Donnees.cite["vue"]["vitesse"]) * delta / maxf(0.01, Engine.time_scale))


# ------------------------------------------------------------------ entrées
## Appelée par hud._unhandled_input ; vrai si l'évènement est pris.
func entree(event: InputEvent) -> bool:
	if hud._panneau != null:
		return false
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				choisir("")
			return true
		if event.button_index != MOUSE_BUTTON_LEFT:
			return false
		if event.pressed:
			_presser(event.position)
		elif _tenu:
			_relacher(event.position)
		return true
	if event is InputEventMouseMotion:
		if _tenu:
			_glisser(event.position)
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action("menu"):
			if outil != "":
				choisir("")
			else:
				if partie.gouverne():
					hud.basculer("menu")
				partie.fermer_vue_haute()
			return true
		for a in ["agir", "utiliser", "suivant"]:
			if event.is_action(a):
				return true
	return false


func _presser(ecran: Vector2) -> void:
	_tenu = true
	_dernier = ecran
	_appui = ecran
	if outil == "effacer":
		_tenu = false
		var l: Dictionary = partie.monde.cite.lot_sous(hud._point_du_monde(ecran))
		if not l.is_empty():
			partie.monde.cite.retirer(l)
			_maj()
	elif outil != "":
		_depuis = hud._point_du_monde(ecran)
		_gene = partie.monde.cite.obstacles(Rect2(_depuis, Vector2.ZERO).grow(float(Donnees.cite["quartier_max_u"])))
		_tracer_jusqu_a(ecran)


func _glisser(ecran: Vector2) -> void:
	if _appui != Vector2.INF and ecran.distance_to(_appui) > float(Donnees.cite["vue"]["toucher_px"]):
		_appui = Vector2.INF
	if outil == "":
		partie.deplacer_regard((_dernier - ecran) / partie.monde.get_canvas_transform().get_scale(), true)
	else:
		_tracer_jusqu_a(ecran)
	_dernier = ecran


func _relacher(ecran: Vector2) -> void:
	if outil == "" and _appui != Vector2.INF and partie.gouverne():
		partie.toucher_d_en_haut(hud._point_du_monde(ecran))
	if outil != "":
		_tracer_jusqu_a(ecran)
		var n: int = partie.monde.cite.tracer(outil, _cadre)
		if n > 0:
			Sons.interface("ouvrir")
		else:
			hud.phrase_au_point(str(Donnees.cite["vue"]["textes"]["tracer_rien"]), hud._point_du_monde(ecran))
	lacher()
	_maj()


## Le doigt quitte la terre (ou un deuxième doigt arrive pour zoomer) : le tracé en cours s'oublie.
func lacher() -> void:
	_tenu = false
	_appui = Vector2.INF
	_parcelles = []
	_gene = []
	if is_instance_valid(_calque):
		_calque.queue_redraw()


## Du point de départ jusqu'au pointeur, en parcelles entières ; sans glisser, une seule parcelle.
func _tracer_jusqu_a(ecran: Vector2) -> void:
	var p: Vector2 = hud._point_du_monde(ecran)
	var q: Dictionary = partie.monde.cite.quartier(outil)
	var t := Vector2(float(q["pas_u"][0]), float(q["pas_u"][1]))
	var max_u := float(Donnees.cite["quartier_max_u"])
	var v := (p - _depuis).clamp(Vector2(-max_u, -max_u), Vector2(max_u, max_u))
	var r := Rect2(_depuis, v).abs()
	if r.size.x < t.x:
		r = Rect2(_depuis.x - t.x / 2.0, r.position.y, t.x, r.size.y)
	if r.size.y < t.y:
		r = Rect2(r.position.x, _depuis.y - t.y / 2.0, r.size.x, t.y)
	r = Rect2(r.position.round(), r.size.floor())
	if r == _cadre and not _parcelles.is_empty():
		return
	_cadre = r
	_parcelles = partie.monde.cite.decouper(outil, r, _gene)
	_calque.queue_redraw()
	_dire_trace()


func _dessiner_trace() -> void:
	if _parcelles.is_empty() or outil == "":
		return
	var cite: Node2D = partie.monde.cite
	var q: Dictionary = cite.quartier(outil)
	var bon := Donnees.couleur(str(q["couleur"]))
	var non := Donnees.couleur("ocre_rouge_4")
	for c in _parcelles:
		var z: Rect2 = cite._parcelle(q, c["p"]).grow(-3.0)
		var t: Color = bon if c["ok"] else non
		_calque.draw_rect(z, Color(t, 0.4 if c["ok"] else 0.3))
		_calque.draw_rect(z, Color(t, 0.9), false, 1.0)


# ------------------------------------------------------------------ la barre
func hauteur() -> float:
	return _barre.size.y


func _placer() -> void:
	var e: Vector2 = hud._taille_ecran()
	_barre.position = Vector2((e.x - _barre.size.x) / 2.0, e.y - _barre.size.y - 3.0).round()
	_tete.reset_size()
	var place: Rect2 = hud.place_en_haut()
	var y := 4.0
	if _tete.size.x > place.size.x:       # écran étroit : sous les icônes, sans en couvrir une
		y = place.end.y + 2.0
		place = Rect2(0, 0, e.x, 0)
	_tete.position = Vector2(place.get_center().x - _tete.size.x / 2.0, y).round()


func _dire_trace() -> void:
	var libres := _parcelles.filter(func(c): return c["ok"]).size()
	_parole.text = "%d × %s" % [libres, partie.monde.cite.quartier(outil)["nom"]]
	_placer()


## Habitants et places, jours de vivres, matières en stock, et ce qui freine la cité.
func _maj() -> void:
	if partie == null or partie.monde == null or not partie.monde.cite.existe():
		return
	var cite: Node2D = partie.monde.cite
	for e in _etat.get_children():
		_etat.remove_child(e)
		e.queue_free()
	var places: int = cite.places()
	_compte(str(Donnees.cite["vue"]["icone_habitants"]), str(cite.population()), "Habitants de la cité", "ciel_4")
	_compte("ui/icone_logement.png", str(places), "Places dans les maisons", "ciel_4" if places >= cite.population() else "fruit_2")
	var j: float = cite.jours_de_vivres()
	_compte("ui/vivres.png", "%s j" % JaugePoids.nombre(floorf(j * 10.0) / 10.0), "Jours de vivres", "ciel_4" if j >= 1.5 else "fruit_2")
	var matieres := {}
	for d in cite.metiers_connus():
		for id in d.get("produit", {}):
			matieres[id] = cite.stock(id)
	var rangee: HBoxContainer = hud._rangee_ressources(_etat, matieres, "ciel_4")
	for l in rangee.find_children("*", "Label", true, false):
		l.add_theme_font_size_override("font_size", 8)
		l.add_theme_color_override("font_color", Donnees.couleur("ciel_3"))
	if not _parcelles.is_empty():
		return
	var t: Dictionary = Donnees.cite["vue"]["textes"]
	_parole.text = cite.parole() if outil == "" else str(t["effacer"] if outil == "effacer" else t["tracer"])
	_placer()


func _compte(icone: String, texte: String, aide: String, couleur: String) -> void:
	var paire := HBoxContainer.new()
	paire.add_theme_constant_override("separation", 2)
	paire.tooltip_text = aide
	paire.mouse_filter = Control.MOUSE_FILTER_PASS
	_etat.add_child(paire)
	var ic := TextureRect.new()
	ic.texture = Donnees.texture(icone)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(10, 10)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paire.add_child(ic)
	var l := Label.new()
	l.text = texte
	l.add_theme_font_size_override("font_size", 9)
	l.add_theme_color_override("font_color", Donnees.couleur(couleur))
	paire.add_child(l)


# ------------------------------------------------------------------ fenêtre des métiers
## Combien d'habitants à chaque métier : la cité s'arrange seule ; « + » et « − » fixent un nombre, et
## la flèche le rend à la cité.
func remplir_metiers(boite: Control) -> void:
	var cite: Node2D = partie.monde.cite
	var t: Dictionary = Donnees.cite["vue"]["textes"]
	hud._titre(boite, t["metiers"])
	var tete: Label = hud._ligne(boite, str(t["au_travail"]) % [cite.actifs(), cite.population()], "ciel_3", 290)
	tete.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var m: Dictionary = cite.metiers()
	var fixes: Dictionary = Etat.cite["fixes"]
	for d in cite.metiers_connus():
		var id: String = d["id"]
		var l := HBoxContainer.new()
		l.add_theme_constant_override("separation", 5)
		boite.add_child(l)
		var ic := TextureRect.new()
		ic.texture = Donnees.texture(d["icone"])
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.custom_minimum_size = Vector2(16, 24)
		l.add_child(ic)
		var mots := VBoxContainer.new()
		mots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mots.add_theme_constant_override("separation", -2)
		l.add_child(mots)
		hud._ligne(mots, d["nom"], "ciel_4", 170)
		var aide: Label = hud._ligne(mots, d["aide"], "ciel_3", 190)
		aide.add_theme_font_size_override("font_size", 8)
		var n := Label.new()
		n.text = str(int(m.get(id, 0)))
		n.custom_minimum_size = Vector2(28, 0)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		n.add_theme_color_override("font_color", hud._encre("ciel_4"))
		l.add_child(n)
		var pas := maxi(1, cite.actifs() / 20)
		for s in [-1, 1]:
			var b: Button = hud._bouton(l, "−" if s < 0 else "+", func(): cite.fixer(id, s * pas); hud._remplir(null),
				int(m.get(id, 0)) > 0 or s > 0)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.custom_minimum_size = Vector2(24, 24)
			b.focus_mode = Control.FOCUS_NONE
		var auto: Button = hud._bouton(l, t["auto"], func(): cite.rendre_auto(id); hud._remplir(null), fixes.has(id))
		auto.custom_minimum_size = Vector2(34, 24)
		auto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		auto.focus_mode = Control.FOCUS_NONE
		auto.tooltip_text = t["aide_auto"]
