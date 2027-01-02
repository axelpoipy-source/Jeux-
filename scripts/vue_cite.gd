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
var _pastille: TextureRect = null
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
var _route: Dictionary = {}            # la route ou la voie ferrée qu'on tire (routes_cite.preparer)
var _sorte: PanelContainer = null      # au-dessus de « Route » : pavée, ou ferrée une fois qu'on sait
var _porte_lot: Dictionary = {}        # le bâtiment qu'on déplace
var _porte_ou := Vector2.ZERO          # monde : où il serait posé
var _porte_prise := Vector2.ZERO       # du doigt à son pied
var _porte_refus := ""
var _parcelles: Array = []


const LIGNES := ["route", "arbre_transmission", "voie_ferree", "ligne_electrique"]     # ce qui se tire d'un point à un autre


## Ce qui trace avec l'outil en main (routes_cite.gd, voies_ferrees.gd, ligne_energie.gd).
func _lignes() -> Node2D:
	return partie.monde.cite.ligne(outil)


static func _reglages(sorte: String) -> Dictionary:
	match sorte:
		"arbre_transmission":
			return Donnees.vapeur["ligne"]
		"ligne_electrique":
			return Donnees.courant["ligne"]
	return Donnees.cite[sorte]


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
	_sorte = PanelContainer.new()
	add_child(_sorte)
	_sorte.resized.connect(func(): hud._cuire_panneau(_sorte); _placer())
	var choix := HBoxContainer.new()
	choix.add_theme_constant_override("separation", 2)
	_sorte.add_child(choix)
	for id in LIGNES:
		var d: Dictionary = _reglages(id)
		_bouton(choix, "sorte_" + id, d["icone"], d["nom"], d["aide"], func():
			if outil != id:
				choisir(id)
			else:
				_boutons["sorte_" + id].set_pressed_no_signal(true))
	var tr: Dictionary = Donnees.transports["textes"]
	_bouton(choix, "transports", "ui/transports/train.png", tr["bouton"], tr["bouton_aide"], func(): choisir(""); hud.basculer("transports"))
	var c: Dictionary = Donnees.cite["vue"]
	var t: Dictionary = c["textes"]
	for q in Donnees.cite["quartiers"]:
		_bouton(rangee, q["id"], q["icone"], q["nom"], q["aide"], func(): choisir(q["id"]))
	var rt: Dictionary = Donnees.cite["route"]
	_bouton(rangee, "route", rt["icone"], rt["nom"], rt["aide"], func(): choisir("" if outil in LIGNES else "route"))
	_bouton(rangee, "deplacer", c["icone_deplacer"], t["deplacer"], t["aide_deplacer"], func(): choisir("deplacer"))
	_bouton(rangee, "effacer", c["icone_effacer"], t["retirer"], t["effacer"], func(): choisir("effacer"))
	_bouton(rangee, "grands", c["icone_grands"], t["grands"], t["aide_grands"], func(): choisir(""); hud.basculer("camp"))
	_bouton(rangee, "metiers", c["icone_metiers"], t["metiers"], t["aide_metiers"], func(): choisir(""); hud.basculer("metiers"))
	var vo: Dictionary = c["voisins"]
	_bouton(rangee, "voisins", vo["icone"], vo["nom"], vo["aide"], func(): choisir(""); hud.basculer("voisins"))
	_pastille = TextureRect.new()               # un voisin attend une réponse
	_pastille.texture = Donnees.texture("ui/plan_question.png")
	_pastille.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pastille.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pastille.size = Vector2(12, 12)
	_pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boutons["voisins"].add_child(_pastille)
	var g: Dictionary = Donnees.regne["textes"]
	_bouton(rangee, "expeditions", "ui/branche_voyage.png", g["expeditions"], g["aide_expeditions"], func(): choisir(""); hud.basculer("expeditions"))
	_bouton(rangee, "regne", "ui/couronne.png", g["gouverner"], g["aide_gouverner"], func(): choisir(""); hud.basculer("regne"))
	var te: Dictionary = Territoires.conf()["textes"]
	_bouton(rangee, "terre", "ui/territoires/terres.png", te["titre"], te["aide_terres"], func(): hud._ouvrir("voisins", {"page": "terres", "terre": partie.terre_vue}))
	_bouton(rangee, "cite", te["icone_cite"], te["cite"], te["aide_cite"], func(): partie.regarder_terre(""))
	_bouton(rangee, "retour", c["icone_retour"], t["retour"], t["aide_retour"], func(): partie.fermer_vue_haute())


func _bouton(parent: Control, id: String, icone: String, nom: String, aide: String, action: Callable) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = id in ["effacer", "deplacer", "route"] or id.begins_with("sorte_") or not Donnees.cite["quartiers"].filter(func(q): return q["id"] == id).is_empty()
	b.icon = Donnees.texture(icone)
	b.text = nom
	b.tooltip_text = aide
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", 7)
	b.add_theme_constant_override("icon_max_width", 14)
	b.custom_minimum_size = Vector2(42, 27)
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


## On regarde une terre lointaine, ou de nouveau la cité : la barre n'offre que ce qui se fait là.
func changer_de_lieu() -> void:
	_montrer_boutons()
	_barre.reset_size()
	_placer()


## Un quartier se montre dès qu'on sait à quoi il sert (les ateliers avec les briques) ; gouverner et les expéditions viennent avec la troisième étape ; « Marcher » s'en va alors.
func _montrer_boutons() -> void:
	for b in _boutons.values():
		b.visible = true
	if partie.terre_vue != "":
		for id in _boutons:
			_boutons[id].visible = id in ["terre", "cite"]
			_boutons[id].custom_minimum_size.x = 42.0
		return
	_boutons["terre"].visible = false
	_boutons["cite"].visible = false
	var g: bool = partie.gouverne()
	_boutons["regne"].visible = g
	_boutons["expeditions"].visible = g
	_boutons["retour"].visible = not g
	var connus: Array = partie.monde.cite.quartiers_connus()
	for q in Donnees.cite["quartiers"]:
		_boutons[q["id"]].visible = q in connus
	for id in LIGNES:
		_boutons["sorte_" + id].visible = partie.monde.cite.ligne(id).connue()
	_boutons["route"].visible = LIGNES.any(func(id): return partie.monde.cite.ligne(id).connue())
	# la barre pleine (onze boutons quand on gouverne) tient encore sur l'écran du PC
	var serre: bool = _boutons.values().filter(func(b): return b.visible and _barre.is_ancestor_of(b)).size() > int(Donnees.cite["vue"]["boutons_larges_max"])
	for b in _boutons.values():
		b.custom_minimum_size.x = 38.0 if serre else 42.0


## La barre prend l'habillage de l'âge où l'on est, sur un bord plus fin que les fenêtres.
func _habiller() -> void:
	_barre.remove_theme_stylebox_override("panel")
	var s: StyleBox = _barre.get_theme_stylebox("panel").duplicate()
	s.set_content_margin_all(float(Donnees.cite["vue"]["marge_barre"]))
	_barre.set_meta("style_source", s)
	hud._cuire_panneau(_barre)
	_sorte.add_theme_stylebox_override("panel", s.duplicate())
	_sorte.set_meta("style_source", s)
	for b in _boutons.values():
		for etat in ["normal", "hover", "pressed", "hover_pressed"]:
			var f: StyleBox = hud._theme.get_stylebox("pressed" if etat == "hover_pressed" else etat, "Button").duplicate()
			f.set_content_margin_all(2)
			b.add_theme_stylebox_override(etat, f)
	_barre.reset_size()
	_sorte.reset_size()
	hud._cuire_panneau(_sorte)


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
			_boutons[k].set_pressed_no_signal(k.trim_prefix("sorte_") == outil or k == "route" and outil in LIGNES)
	if visible:
		_maj()


func _process(delta: float) -> void:
	if not visible or partie == null or partie.monde == null:
		return
	_barre.visible = hud._panneau == null and partie.placement.is_empty() and not hud.trace.actif and not hud.commandement.actif
	var choisir_la_voie: bool = _barre.visible and outil in LIGNES and LIGNES.filter(func(id): return partie.monde.cite.ligne(id).connue()).size() > 1
	if choisir_la_voie != _sorte.visible:
		_sorte.visible = choisir_la_voie
		_sorte.reset_size()
		_placer.call_deferred()
	# la carte du guide garde le haut de l'écran ; avec un outil en main, sa phrase se lit dessous
	_tete.visible = partie.terre_vue == "" and hud._panneau == null and not hud.commandement.actif and (outil != "" or not _guide_parle()) and not hud._bandeau_lu()
	_ouverte_s += delta
	if _ouverte_s < float(Donnees.cite["vue"]["cadrage_s"]):   # ensuite la terre ne bouge plus toute seule
		_mesurer_decalage()
	if Engine.get_process_frames() % 30 == 0:
		_maj()
	if hud._panneau != null:
		return
	if _tenu and outil != "" and _appui == Vector2.INF:
		_suivre_le_bord(delta)
	var d := Input.get_vector("gauche", "droite", "haut", "bas") if InputMap.has_action("haut") else Vector2.ZERO
	if d != Vector2.ZERO:
		var large: float = partie.monde.large_vue()
		if partie.monde.en_3d():
			d = partie.vue3d.tourner(d)
		partie.deplacer_regard(d * large * float(Donnees.cite["vue"]["vitesse"]) * delta / maxf(0.01, Engine.time_scale))


## Le doigt qui dessine arrive au bord de l'écran : la terre défile, et le trait continue.
func _suivre_le_bord(delta: float) -> void:
	var e := get_viewport_rect().size
	var bord := float(Donnees.cite["vue"]["bord_px"]) * get_global_transform_with_canvas().get_scale().y
	var d := Vector2(float(_dernier.x > e.x - bord) - float(_dernier.x < bord), float(_dernier.y > e.y - bord) - float(_dernier.y < bord))
	if d != Vector2.ZERO:
		if partie.monde.en_3d():
			d = partie.vue3d.tourner(d)
		partie.deplacer_regard(d * 160.0 * delta / maxf(0.01, Engine.time_scale), true)
		if outil == "deplacer":
			_porter(hud._point_du_monde(_dernier))
		elif outil != "effacer":
			_tracer_jusqu_a(_dernier)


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
		if event.pressed and not _porte_lot.is_empty() and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			return _tourner(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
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
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_R and not _porte_lot.is_empty():
		return _tourner(-1 if event.shift_pressed else 1)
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
	elif outil == "deplacer":
		_prendre(hud._point_du_monde(ecran))
	elif outil != "":
		_brut = PackedVector2Array([hud._point_du_monde(ecran)])
		_rue = PackedVector2Array()
		var large := Rect2(_brut[0], Vector2.ZERO).grow(float(_reglages(outil)["max_u"] if outil in LIGNES else Donnees.cite["quartier_max_u"]))
		_gene = partie.monde.cite.batiments(large, 0, false) if outil in LIGNES else partie.monde.cite.obstacles(large)
		_tracer_jusqu_a(ecran)


## Premier toucher : le bâtiment se montre et la question se pose. Second toucher : il est retiré. Une
## parcelle où rien n'est commencé s'en va tout de suite, on n'y perd rien.
func _retirer_sous(p: Vector2) -> void:
	var cite: Node2D = partie.monde.cite
	var t: Dictionary = Donnees.cite["vue"]["textes"]
	var l: Dictionary = cite.lot_sous(p)
	hud.outils.fermer()
	var libre: bool = l.is_empty() and partie.camp.bati_sous(p) == null
	var route: Dictionary = {}
	var lignes: Node2D = cite.routes
	for sorte in ["ligne_electrique", "arbre_transmission", "voie_ferree", "route"]:      # ce qui passe au-dessus d'abord
		if libre and route.is_empty():
			lignes = cite.ligne(sorte)
			route = lignes.sous(p)
	if not route.is_empty() and int(route["k"]) != _a_retirer:
		_a_retirer = int(route["k"])
		hud.phrase_au_point(str(t["retirer_sur"]), p)
	elif not route.is_empty():
		_a_retirer = 0
		lignes.retirer(route)
		Sons.interface("fermer")
		hud.phrase_au_point(str(t["retire_rendu"]), p)
	elif l.is_empty():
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
		partie.deplacer_regard(partie.monde.glisse(_dernier, ecran), true)
	elif outil == "deplacer":
		_porter(hud._point_du_monde(ecran))
	else:
		_tracer_jusqu_a(ecran)
	_dernier = ecran


## Déplacer : on prend le bâtiment touché, il suit le doigt et se pose où on le lâche.
func _prendre(p: Vector2) -> void:
	var cite: Node2D = partie.monde.cite
	_porte_lot = cite.lot_sous(p)
	if not _porte_lot.is_empty():
		_porte_prise = cite._pos(_porte_lot) - p
		_a_tourne = false
		_porter(p)
		_plan.queue_redraw()
		return
	_tenu = false
	var o: Node = partie.camp.bati_sous(p)
	if o != null and not o.chantier.is_empty():
		choisir("")
		partie.commencer_deplacement(o)
	else:
		hud.phrase_au_point(str(Donnees.cite["vue"]["textes"]["deplacer_rien" if o == null else "deplacer_grand"]), p)


func _porter(p: Vector2) -> void:
	if _porte_lot.is_empty():
		return
	var cite: Node2D = partie.monde.cite
	_porte_ou = cite.place_visee(_porte_lot, p + _porte_prise)
	# à peine soulevé, il est encore chez lui : rien à lui reprocher
	_porte_refus = cite.refus_deplacer(_porte_lot, _porte_ou) if _porte_ou.distance_to(cite._pos(_porte_lot)) > 2.0 else ""
	var t: Dictionary = Donnees.cite["vue"]["textes"]
	_parole.text = _aide_deplacer() if _porte_refus == "" else str(t["pas_ici"]) % _porte_refus
	_placer()
	_calque.queue_redraw()


## Il tourne sous la main (3D) : molette ou R pendant qu'on le tient, ou un simple toucher au doigt.
func _tourner(n: int) -> bool:
	if not partie.monde.en_3d():
		return false
	if partie.monde.cite.tourner(_porte_lot, n):
		Sons.interface("ouvrir")
		_a_tourne = true
		_porter(_dernier_monde())
	return true


var _a_tourne := false


func _aide_deplacer() -> String:
	return str(Donnees.cite["vue"]["textes"]["aide_deplacer_3d" if partie.monde.en_3d() else "aide_deplacer"])


func _dernier_monde() -> Vector2:
	return hud._point_du_monde(_dernier)


func _poser_porte(ecran: Vector2) -> void:
	var cite: Node2D = partie.monde.cite
	if not _porte_lot.is_empty() and partie.monde.en_3d() and not _a_tourne and ecran.distance_to(_appui) < 8.0:
		_tourner(1)
		return
	if not _porte_lot.is_empty() and _porte_ou.distance_to(cite._pos(_porte_lot)) > 2.0:
		if _porte_refus == "" and cite.deplacer(_porte_lot, _porte_ou):
			Sons.interface("ouvrir")
		else:
			hud.phrase_au_point(str(Donnees.cite["vue"]["textes"]["pas_ici"]) % _porte_refus, hud._point_du_monde(ecran))


func _relacher(ecran: Vector2) -> void:
	if outil == "" and _appui != Vector2.INF and partie.monde.cite.perils.toucher(hud._point_du_monde(ecran)):
		pass                               # une maison en feu : tout le monde aux seaux
	elif outil == "" and _appui != Vector2.INF:
		var o: Node = partie.camp.bati_sous(hud._point_du_monde(ecran))
		hud.viser_plan(o if o != null and not o.chantier.is_empty() else null)
		if hud._plan_vise == null:
			partie.toucher_d_en_haut(hud._point_du_monde(ecran))
		elif o != null and o.chantier.is_empty() and o.def.has("fenetre"):     # le port, au loin
			hud._ouvrir(str(o.def["fenetre"]), {"lieu": Transports.cle_de(o)})
	if outil == "deplacer":
		_poser_porte(ecran)
	elif outil != "":
		_tracer_jusqu_a(ecran)
		var n: int = partie.monde.cite.tracer(outil, _brut if outil in LIGNES else _rue)
		if n > 0:
			Sons.interface("ouvrir")
		elif outil in LIGNES:
			hud.phrase_au_point(_texte("courte"), hud._point_du_monde(ecran))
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
	_route = {}
	_porte_lot = {}
	if is_instance_valid(_plan):
		_plan.queue_redraw()
	_gene = []
	_au_bord = {}
	if is_instance_valid(_calque):
		_calque.queue_redraw()


## La rue suit le doigt ; sans glisser, un seul bâtiment.
func _tracer_jusqu_a(ecran: Vector2) -> void:
	var p: Vector2 = hud._point_du_monde(ecran)
	if (not _rue.is_empty() or not _route.is_empty()) and p.distance_to(_brut[-1]) < 6.0:
		return
	if _appui == Vector2.INF:
		_brut.append(p)
	if outil in LIGNES:
		_route = _lignes().preparer(_brut, _gene)
		_calque.queue_redraw()
		_dire_trace()
		return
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
	var non := Donnees.couleur("ocre_rouge_4")
	for l in cite.lots():
		if int(l["k"]) == _a_retirer:
			_silhouette(_calque, l, cite._pos(l), Color(non, 0.85), l["f"])
	if not _porte_lot.is_empty():
		_silhouette(_calque, _porte_lot, _porte_ou, Color(1, 1, 1, 0.85) if _porte_refus == "" else Color(non, 0.85), _porte_lot["f"])
	if outil in LIGNES:
		_dessiner_route()
		return
	if _parcelles.is_empty() or outil == "":
		return
	if _rue.size() > 2:
		_ruban(_rue, cite._demi_rue(outil), Donnees.couleur("sable_3"))
	if _place.has_area():
		_calque.draw_rect(_place, Color(Donnees.couleur("sable_3"), 0.7))
	var suite := _parcelles.duplicate()
	var k := int(Etat.cite["prochain"]) + 1      # les numéros qu'auront ces bâtiments : la même allure qu'une fois posés
	for c in suite:
		c["k"] = k
		k += 1
	suite.sort_custom(func(a, b): return a["p"].y < b["p"].y)
	for c in suite:
		_silhouette(_calque, {"t": outil, "k": c["k"]}, c["p"], Color(1.1, 1.1, 1.1, 0.68) if c["ok"] else Color(non, 0.8))
		if c["ok"] and _inondable(c["p"]):          # la rivière peut venir jusqu'ici
			_calque.draw_texture_rect(Donnees.texture("ui/perils/crue_petit.png"), Rect2(c["p"] - Vector2(8, 34), Vector2(16, 16)), false)


## La phrase de l'outil en main, route ou voie ferrée.
func _texte(id: String) -> String:
	return str(Donnees.cite["vue"]["textes"]["route_" + id] if outil == "route" else _reglages(outil)["textes"][id])


## Une rue ou une route qu'on est en train de tirer.
func _ruban(pts: PackedVector2Array, demi: float, teinte: Color) -> void:
	_calque.draw_polyline(pts, Color(Donnees.couleur("brun_1"), 0.7), demi * 2.0 + 2.0)
	_calque.draw_polyline(pts, teinte, demi * 2.0 - 1.0)
	for i in range(0, pts.size(), 2):      # le pas des dalles, pour ne pas voir un simple trait
		_calque.draw_circle(pts[i], 1.0, Donnees.couleur("sable_1"))


func _dessiner_route() -> void:
	var pts: PackedVector2Array = _route.get("pts", PackedVector2Array())
	if pts.size() < 2:
		return
	var demi := float(_lignes().conf()["demi_u"])
	_ruban(pts, demi, Donnees.couleur("sable_3" if outil == "route" else "gris_4"))
	for bout in [0, 1]:                  # un bout raccordé porte un rond plein, un bout libre un rond vide
		var p: Vector2 = pts[-bout]
		_calque.draw_circle(p, demi + 3.0, Donnees.couleur("brun_1"))
		_calque.draw_circle(p, demi + 1.0, Donnees.couleur("vegetation_5" if _route["accroches"][bout] != Vector2.INF else "sable_3"))
	if _route["arret"] != "":
		_calque.draw_circle(pts[-1], demi, Donnees.couleur("ocre_rouge_4"))
	if outil in ["arbre_transmission", "ligne_electrique"]:      # le signe de la force sur tout ce que la ligne servirait
		var l: Node2D = _lignes()
		var servis: Array = l.touche(pts)
		for x in l.reseau.clients():
			if x["cle"] in servis:
				_calque.draw_texture(Donnees.texture(str(l.reseau.conf()["icone"])), Vector2(x["r"].get_center().x, x["r"].end.y) + Vector2(-6, -40))


## Le bâtiment tel qu'il sera, en transparence : aucun cadre, aucun quadrillage (Axel, 24/12).
func _silhouette(sur: Node2D, l: Dictionary, pied: Vector2, teinte: Color, retourne := false) -> void:
	var t: Texture2D = Donnees.a_montrer(partie.monde.cite.apercu(l))
	var r := Rect2(pied - Vector2(int(t.get_size().x) / 2, t.get_size().y), t.get_size())
	if retourne:
		r.size.x = -r.size.x
	sur.draw_texture_rect(t, r, false, teinte)


## Par-dessus les arbres, chaque bâtiment qui attend ses bâtisseurs, en transparence.
func _dessiner_plan() -> void:
	if not is_instance_valid(_plan):
		return
	var cite: Node2D = partie.monde.cite
	var voile := Color(1, 1, 1, float(Donnees.cite["vue"]["plan_opacite"]))
	for l in cite.lots():
		if not cite.bati(l) and not cite.en_chantier(l) and not cite.perils.en_ruine(int(l["k"])) and l != _porte_lot:
			_silhouette(_plan, l, cite._pos(l), voile, l["f"])


# ------------------------------------------------------------------ la barre
## Pixels du monde entre le milieu de l'écran et le milieu de ce que la vue laisse libre.
func decalage() -> float:
	return _decalage


## Où commence la barre du bas ; le bas de l'écran quand elle n'est pas montrée.
func haut_de_la_barre() -> float:
	return _barre.position.y if _barre.is_visible_in_tree() else hud._taille_ecran().y


func bas_de_la_tete() -> float:
	return _tete.position.y + _tete.size.y if _tete.is_visible_in_tree() else 0.0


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
	if _sorte.visible:                   # posée sur la barre, au-dessus de son bouton
		var b: Control = _boutons["route"]
		var x: float = _barre.position.x + b.get_parent().position.x + b.position.x + b.size.x / 2.0 - _sorte.size.x / 2.0
		_sorte.position = Vector2(clampf(x, 3.0, e.x - _sorte.size.x - 3.0), _barre.position.y - _sorte.size.y - 1.0).round()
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
	if outil in LIGNES:
		var t: Dictionary = Donnees.cite["vue"]["textes"]
		var c: Dictionary = Donnees.cite["route"]
		if outil in ["arbre_transmission", "ligne_electrique"]:
			_dire_la_force()
		elif outil == "voie_ferree":
			var n: int = _lignes().troncons(_route["pts"].size())
			_parole.text = _texte("matieres") % [n * int(_lignes().conf()["matieres"]["fer"]), n * int(_lignes().conf()["matieres"]["bois"])]
		else:
			_parole.text = str(t["route_pierres"]) % ceili(_route["pts"].size() / float(c["points_par_pierre"])) if partie.monde.cite.routes.pavee() else str(t["route_terre"])
		if _route["arret"] != "":
			_parole.text += "   " + _texte("arret") % str(Donnees.cite["vue"]["refus"][_route["arret"]])
		_placer()
		return
	var libres := _parcelles.filter(func(c): return c["ok"]).size()
	_parole.text = "%d × %s" % [libres, partie.monde.cite.quartier(outil)["nom"]]
	if libres < _parcelles.size():
		_parole.text += "   " + str(Donnees.cite["vue"]["textes"]["en_rouge"]) % _refus()
	elif _parcelles.any(func(c): return _inondable(c["p"])):
		_parole.text += "   " + str(Donnees.perils["voir"]["zone_trace"])
	_placer()


## Ce que coûte la ligne qu'on tire, et ce qu'elle toucherait.
func _dire_la_force() -> void:
	var n: int = _lignes().troncons(_route["pts"].size())
	var cout: Dictionary = _lignes().conf()["matieres"]
	_parole.text = ", ".join(cout.keys().map(func(id): return "%d %s" % [n * int(cout[id]), Langue.bas(Donnees.nom_ressource(id))]))
	_parole.text += "   " + _texte("relie") % _lignes().touche(_route["pts"]).size()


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
	_pastille.visible = not cite.diplomatie.demande().is_empty()
	for e in _etat.get_children():
		_etat.remove_child(e)
		e.queue_free()
	var places: int = cite.places()
	_compte(str(Donnees.cite["vue"]["icone_habitants"]), str(cite.population()), Langue.t("Habitants de la cité"), "ciel_4")
	_compte("ui/icone_logement.png", str(places), Langue.t("Places dans les maisons"), "ciel_4" if places >= cite.population() else "fruit_2")
	var j: float = cite.jours_de_vivres()
	_compte("ui/vivres.png", Langue.t("%s j") % JaugePoids.nombre(floorf(j * 10.0) / 10.0), Langue.t("Jours de vivres"), "ciel_4" if j >= 1.5 else "fruit_2")
	if cite.vapeur.connu() and not cite.vapeur.sources().is_empty():
		var b: Dictionary = cite.vapeur.etat().get("bilan", {})
		var tient: bool = float(b.get("donne", 0.0)) >= float(b.get("veut", 0.0))
		_compte(str(Donnees.vapeur["icone"]), "%d" % roundi(float(b.get("donne", 0.0))), str(Donnees.vapeur["textes"]["aide"]), "ciel_4" if tient else "fruit_2", "vapeur")
	if cite.courant.connu():
		_compte(str(Donnees.courant["icone"]), "%d %%" % roundi(100.0 * cite.courant.part()), str(Donnees.courant["textes"]["aide"]), "ciel_4" if cite.courant.part() >= 0.95 else "fruit_2", "courant")
	var matieres := {}
	for id in cite.matieres_suivies():
		matieres[id] = cite.stock(id)
	var rangee: HBoxContainer = hud._rangee_ressources(_etat, matieres, "ciel_4")
	for l in rangee.find_children("*", "Label", true, false):
		l.add_theme_font_size_override("font_size", 8)
		l.add_theme_color_override("font_color", Donnees.couleur("ciel_3"))
	if not _parcelles.is_empty() or not _route.is_empty() or not _porte_lot.is_empty():
		return
	var t: Dictionary = Donnees.cite["vue"]["textes"]
	_parole.text = _aide_deplacer() if outil == "deplacer" else str(t["retirer_sur"] if _a_retirer != 0 else t[{"effacer": "effacer", "deplacer": "aide_deplacer", "route": "tracer_route"}.get(outil, "tracer")])
	if outil in ["arbre_transmission", "ligne_electrique"]:
		_parole.text = _texte("tracer")
	elif outil == "voie_ferree":
		_parole.text = _texte("tracer") if cite.voies.conseil() == "" else cite.voies.conseil()
	if outil == "":
		_parole.text = str(Donnees.regne["textes"]["declin"]) if partie.gouverne() and cite.regne.decline() and cite.frein() == "" else cite.parole()
	_placer()


## fenetre : celle que ce compte ouvre quand on le touche.
func _compte(icone: String, texte: String, aide: String, couleur: String, fenetre := "") -> void:
	var paire := HBoxContainer.new()
	if fenetre != "":
		paire.set_meta("fenetre", fenetre)
		paire.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				paire.accept_event()
				hud._ouvrir(fenetre))
	paire.add_theme_constant_override("separation", 2)
	paire.tooltip_text = aide
	paire.mouse_filter = Control.MOUSE_FILTER_PASS if fenetre == "" else Control.MOUSE_FILTER_STOP
	paire.custom_minimum_size = Vector2.ZERO if fenetre == "" else Vector2(hud.au_doigt(20.0), 12.0) if hud.has_method("au_doigt") else Vector2(20, 12)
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
		mots.alignment = BoxContainer.ALIGNMENT_CENTER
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
			b.custom_minimum_size = Vector2.ONE * hud.pour_agrandir(24)
			b.focus_mode = Control.FOCUS_NONE
		var auto: Button = hud._bouton(l, t["auto"], func(): cite.rendre_auto(id); hud._remplir(null), fixes.has(id))
		auto.custom_minimum_size = Vector2(34, hud.pour_agrandir(24))
		auto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		auto.focus_mode = Control.FOCUS_NONE
		auto.tooltip_text = t["aide_auto"]
