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
var _plan: Node2D = null               # les parcelles déjà tracées qui attendent leurs bâtisseurs
var _a_retirer := 0                    # numéro du lot touché une fois avec « Retirer » (0 : aucun)
var _ouverte_s := 0.0
var _decalage := 0.0                   # pixels : du milieu de l'écran au milieu de ce qui reste libre
var _tenu := false
var _appui := Vector2.INF              # écran : où le pointeur s'est posé, tant qu'il n'a pas glissé
var _brut := PackedVector2Array()      # monde : par où le doigt est passé
var _rue := PackedVector2Array()       # monde : la rue qu'il dessine, adoucie
var _place := Rect2()                  # la place que garderait une rue en boucle
var _dernier := Vector2.ZERO           # écran : dernier point du pointeur
var _gene: Array = []
var _parcelles: Array = []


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
	if is_instance_valid(_plan):
		partie.monde.cite.changee.disconnect(_plan.queue_redraw)
		_plan.queue_free()
	_plan = null
	if oui:
		_ouverte_s = 0.0
		_montrer_boutons()
		_habiller()
		_calque = Node2D.new()
		_calque.z_index = 48
		_calque.draw.connect(_dessiner_trace)
		partie.monde.add_child(_calque)
		_plan = Node2D.new()
		_plan.z_index = int(Donnees.cite["vue"]["plan_z"])
		_plan.draw.connect(_dessiner_plan)
		partie.monde.add_child(_plan)
		partie.monde.cite.changee.connect(_plan.queue_redraw)
		_maj()


## Un quartier se montre dès qu'on sait à quoi il sert (les ateliers avec les briques) ; gouverner et les expéditions viennent avec la troisième étape ; « Marcher » s'en va alors.
func _montrer_boutons() -> void:
	var g: bool = partie.gouverne()
	_boutons["regne"].visible = g
	_boutons["expeditions"].visible = g
	_boutons["retour"].visible = not g
	var connus: Array = partie.monde.cite.quartiers_connus()
	for q in Donnees.cite["quartiers"]:
		_boutons[q["id"]].visible = q in connus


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
	_a_retirer = 0
	lacher()
	if hud.outils:
		hud.outils.fermer()
	if is_instance_valid(_plan):
		_plan.queue_redraw()
	for k in _boutons:
		if _boutons[k].toggle_mode:
			_boutons[k].set_pressed_no_signal(k == outil)
	if visible:
		_maj()


func _process(delta: float) -> void:
	if not visible or partie == null or partie.monde == null:
		return
	_barre.visible = hud._panneau == null and partie.placement.is_empty()
	# la carte du guide garde le haut de l'écran ; avec un outil en main, sa phrase se lit dessous
	_tete.visible = hud._panneau == null and (outil != "" or not _guide_parle()) and not hud._bandeau_lu()
	_ouverte_s += delta
	if _ouverte_s < float(Donnees.cite["vue"]["cadrage_s"]):   # ensuite la terre ne bouge plus toute seule
		_mesurer_decalage()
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
		_retirer_sous(hud._point_du_monde(ecran))
	elif outil != "":
		_brut = PackedVector2Array([hud._point_du_monde(ecran)])
		_rue = PackedVector2Array()
		_gene = partie.monde.cite.obstacles(Rect2(_brut[0], Vector2.ZERO).grow(float(Donnees.cite["quartier_max_u"])))
		_tracer_jusqu_a(ecran)


## Premier toucher : le bâtiment se montre et la question se pose. Second toucher : il est retiré. Une
## parcelle où rien n'est commencé s'en va tout de suite, on n'y perd rien.
func _retirer_sous(p: Vector2) -> void:
	var cite: Node2D = partie.monde.cite
	var t: Dictionary = Donnees.cite["vue"]["textes"]
	var l: Dictionary = cite.lot_sous(p)
	hud.outils.fermer()
	if l.is_empty():
		_a_retirer = 0
		hud.outils.demander(partie.camp.bati_sous(p))      # un grand bâtiment : sa bulle demande confirmation
	elif int(l["k"]) != _a_retirer and (cite.bati(l) or cite.en_chantier(l)):
		_a_retirer = int(l["k"])
		hud.phrase_au_point(str(t["retirer_sur"]), p)
	else:
		_a_retirer = 0
		var rendu: bool = not cite._rendu(l).is_empty()
		cite.retirer(l)
		Sons.interface("fermer")
		hud.phrase_au_point(str(t["retire_rendu" if rendu else "retire"]), p)
	_calque.queue_redraw()
	_maj()


func _glisser(ecran: Vector2) -> void:
	if _appui != Vector2.INF and ecran.distance_to(_appui) > float(Donnees.cite["vue"]["toucher_px"]):
		_appui = Vector2.INF
	if outil == "":
		partie.deplacer_regard((_dernier - ecran) / partie.monde.get_canvas_transform().get_scale(), true)
	else:
		_tracer_jusqu_a(ecran)
	_dernier = ecran


func _relacher(ecran: Vector2) -> void:
	if outil == "" and _appui != Vector2.INF and partie.monde.cite.perils.toucher(hud._point_du_monde(ecran)):
		pass                               # une maison en feu : tout le monde aux seaux
	elif outil == "" and _appui != Vector2.INF:
		var o: Node = partie.camp.bati_sous(hud._point_du_monde(ecran))
		hud.viser_plan(o if o != null and not o.chantier.is_empty() else null)
		if partie.gouverne() and hud._plan_vise == null:
			partie.toucher_d_en_haut(hud._point_du_monde(ecran))
	if outil != "":
		_tracer_jusqu_a(ecran)
		var n: int = partie.monde.cite.tracer(outil, _rue)
		if n > 0:
			Sons.interface("ouvrir")
		else:
			hud.phrase_au_point(_refus() if _refus() != "" else str(Donnees.cite["vue"]["textes"]["tracer_rien"]), hud._point_du_monde(ecran))
	lacher()
	_maj()


## Le doigt quitte la terre (ou un deuxième doigt arrive pour zoomer) : le tracé en cours s'oublie.
func lacher() -> void:
	_tenu = false
	_appui = Vector2.INF
	_parcelles = []
	_brut = PackedVector2Array()
	_rue = PackedVector2Array()
	_place = Rect2()
	_gene = []
	_au_bord = {}
	if is_instance_valid(_calque):
		_calque.queue_redraw()


## La rue suit le doigt ; sans glisser, un seul bâtiment.
func _tracer_jusqu_a(ecran: Vector2) -> void:
	var p: Vector2 = hud._point_du_monde(ecran)
	if not _rue.is_empty() and p.distance_to(_brut[-1]) < 6.0:
		return
	if _appui == Vector2.INF:
		_brut.append(p)
	_rue = partie.monde.cite.adoucir(_brut)
	var plan: Dictionary = partie.monde.cite.decouper(outil, _rue, _gene)
	_parcelles = plan["parcelles"]
	_place = plan["place"]
	_calque.queue_redraw()
	_dire_trace()


func _dessiner_trace() -> void:
	if not is_instance_valid(_calque):
		return
	var cite: Node2D = partie.monde.cite
	for l in cite.lots():
		if int(l["k"]) == _a_retirer:
			_calque.draw_rect(cite.zone_de(l).grow(-2.0), Color(Donnees.couleur("ocre_rouge_4"), 0.35))
			_calque.draw_rect(cite.zone_de(l).grow(-2.0), Donnees.couleur("ocre_rouge_4"), false, 2.0)
	if _parcelles.is_empty() or outil == "":
		return
	var q: Dictionary = cite.quartier(outil)
	var bon := Donnees.couleur(str(q["couleur"]))
	var non := Donnees.couleur("ocre_rouge_4")
	if _rue.size() > 2:
		var demi: float = cite._demi_rue(outil)
		_calque.draw_polyline(_rue, Color(Donnees.couleur("brun_1"), 0.7), demi * 2.0 + 2.0)
		_calque.draw_polyline(_rue, Donnees.couleur("sable_3"), demi * 2.0 - 1.0)
	if _place.has_area():
		_calque.draw_rect(_place, Color(Donnees.couleur("sable_3"), 0.8))
		_calque.draw_rect(_place, Donnees.couleur("brun_1"), false, 1.0)
	for c in _parcelles:
		var z: Rect2 = cite.boite(q, c["p"]).grow(-2.0)
		if int(c["c"]) > 0:
			_calque.draw_rect(cite._cour(q, c["p"]).grow(-3.0), Color(bon, 0.25))
		var t: Color = bon if c["ok"] else non
		_calque.draw_rect(z, Color(t, 0.4 if c["ok"] else 0.3))
		_calque.draw_rect(z, Color(t, 0.9), false, 1.0)
		if c["ok"] and _inondable(c["p"]):          # la rivière peut venir jusqu'ici
			_calque.draw_texture_rect(Donnees.texture("ui/perils/crue.png"), Rect2(z.get_center() - Vector2(8, 8), Vector2(16, 16)), false)


## Par-dessus les arbres, chaque parcelle tracée qui attend : sa teinte, quatre piquets et le signe de son quartier.
## Avec un outil en main, les parcelles déjà bâties montrent aussi leur bord : on voit ce qui est pris.
func _dessiner_plan() -> void:
	if not is_instance_valid(_plan):
		return
	var cite: Node2D = partie.monde.cite
	var piquet := Donnees.couleur("brun_1")
	for l in cite.lots():
		var attend: bool = not cite.bati(l)
		if outil == "" and (not attend or cite.perils.en_ruine(int(l["k"]))):
			continue
		var q: Dictionary = cite.quartier(l["t"])
		var z: Rect2 = cite.zone_de(l).grow(-3.0)
		var teinte := Donnees.couleur(str(q["couleur"]))
		if attend and not cite.en_chantier(l):
			_plan.draw_rect(z, Color(teinte, 0.34))
		_plan.draw_rect(z.grow(1.0), Color(piquet, 0.55 if attend else 0.3), false, 4.0 if attend else 3.0)   # lisible sur le sable comme sur l'herbe
		_plan.draw_rect(z, Color(teinte, 0.95 if attend else 0.5), false, 2.0 if attend else 1.0)
		if not attend or cite.en_chantier(l):
			continue
		for coin in [z.position, Vector2(z.end.x, z.position.y), z.end, Vector2(z.position.x, z.end.y)]:
			_plan.draw_rect(Rect2(coin - Vector2(1, 5), Vector2(2, 6)), piquet)
		var signe := Donnees.texture(q["icone"])
		_plan.draw_texture_rect(signe, Rect2(z.get_center() - Vector2(14, 14), Vector2(28, 28)), false)


# ------------------------------------------------------------------ la barre
## Pixels du monde entre le milieu de l'écran et le milieu de ce que la vue laisse libre.
func decalage() -> float:
	return _decalage


func _mesurer_decalage() -> void:
	var haut := _bas_du_guide() if _guide_parle() else _tete.position.y + _tete.size.y
	var e: float = hud._taille_ecran().y
	var bas := _barre.position.y if _barre.size.y > 0.0 else e
	_decalage = (e / 2.0 - (haut + bas) / 2.0) * get_global_transform_with_canvas().get_scale().y


func _guide_parle() -> bool:
	return hud.guide != null and hud.guide._carte.is_visible_in_tree()


func _bas_du_guide() -> float:
	return hud.guide._carte.position.y + hud.guide._carte.size.y * hud.guide._carte.scale.y


func _placer() -> void:
	var e: Vector2 = hud._taille_ecran()
	_barre.position = Vector2((e.x - _barre.size.x) / 2.0, e.y - _barre.size.y - 3.0).round()
	_tete.reset_size()
	var place: Rect2 = hud.place_en_haut()
	var y := 4.0
	if _tete.size.x > place.size.x:       # écran étroit : sous les icônes, sans en couvrir une
		y = place.end.y + 2.0
		place = Rect2(0, 0, e.x, 0)
	if _guide_parle():
		y = maxf(y, _bas_du_guide() + 2.0)
	_tete.position = Vector2(place.get_center().x - _tete.size.x / 2.0, y).round()


func _dire_trace() -> void:
	var libres := _parcelles.filter(func(c): return c["ok"]).size()
	_parole.text = "%d × %s" % [libres, partie.monde.cite.quartier(outil)["nom"]]
	if libres < _parcelles.size():
		_parole.text += "   " + str(Donnees.cite["vue"]["textes"]["en_rouge"]) % _refus()
	elif _parcelles.any(func(c): return _inondable(c["p"])):
		_parole.text += "   " + str(Donnees.perils["voir"]["zone_trace"])
	_placer()


var _au_bord: Dictionary = {}          # parcelle -> craint-elle la rivière (déjà cherché)


func _inondable(p: Vector2) -> bool:
	if not _au_bord.has(p):
		_au_bord[p] = partie.monde.cite.perils.inondable(partie.monde.cite.boite(partie.monde.cite.quartier(outil), p))
	return _au_bord[p]


## Pourquoi il y a du rouge dans ce tracé (la parcelle refusée la plus proche du pointeur).
func _refus() -> String:
	var rouges := _parcelles.filter(func(c): return not c["ok"])
	if rouges.is_empty():
		return ""
	var ou: Vector2 = hud._point_du_monde(_dernier)
	rouges.sort_custom(func(a, b): return a["p"].distance_squared_to(ou) < b["p"].distance_squared_to(ou))
	return partie.monde.cite.refus_parcelle(outil, rouges[0]["p"])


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
	_parole.text = str(t["retirer_sur"] if _a_retirer != 0 else t["effacer"] if outil == "effacer" else t["tracer"])
	if outil == "":
		_parole.text = str(Donnees.regne["textes"]["declin"]) if partie.gouverne() and cite.regne.decline() and cite.frein() == "" else cite.parole()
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
	Etat.essayer("signal:cite_metiers")
	hud._titre(boite, t["metiers"])
	var tete: Label = hud._ligne(boite, str(t["au_travail"]) % [cite.actifs(), cite.population()], "ciel_3", 290)
	tete.autowrap_mode = TextServer.AUTOWRAP_OFF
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
		hud._ligne(mots, d["nom"], "ciel_4", 170).autowrap_mode = TextServer.AUTOWRAP_OFF
		var aide: Label = hud._ligne(mots, d["aide"], "ciel_3", 190)
		aide.add_theme_font_size_override("font_size", 8)
		aide.autowrap_mode = TextServer.AUTOWRAP_OFF      # une ligne qui se replie gonflait la fenêtre au-delà de l'écran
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
