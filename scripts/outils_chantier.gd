extends Control
## Revenir sur une construction (demandes d'Axel du 23/12) : au-dessus d'un chantier, deux boutons
## autour du « ? » : le déplacer (rien n'est perdu) ou l'annuler (tout ce qui est déposé revient) ; et,
## pour un bâtiment fini, un mode « Déconstruire » où l'on touche celui dont on ne veut plus.
## Rien ne disparaît au premier toucher : une bulle montre ce qui sera rendu, et l'on confirme.
## Les règles sont dans scripts/camp.gd ; les réglages, dans data/camp.json « deconstruire ».

var hud: CanvasLayer = null
var actif := false                       # à pied, on choisit le bâtiment à déconstruire
var gomme := false                       # mode créatif : on efface tout ce qu'on touche, sans confirmer
var cible: Node = null                   # ce que la bulle propose de retirer
var boutons: Dictionary = {}             # "deplacer", "annuler" : autour du « ? » d'un chantier
var bulle: PanelContainer = null
var confirmer: Button = null
var croix: Button = null                 # quitte le mode
var _barre: HBoxContainer = null
var _mot: Label = null
var _marque: ZonePose = null             # teinte de rouge ce qui est visé


func conf() -> Dictionary:
	return Donnees.camp["deconstruire"]


func configurer(h: CanvasLayer) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var t: Dictionary = conf()["textes"]
	boutons["deplacer"] = _creer(self, conf()["icone_deplacer"], t["deplacer"], func():
		if is_instance_valid(hud._plan_vise):
			hud.partie.commencer_deplacement(hud._plan_vise))
	boutons["annuler"] = _creer(self, conf()["icone"], t["annuler"], func(): demander(hud._plan_vise))
	for b in boutons.values():
		b.visible = false
	_barre = HBoxContainer.new()
	_barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barre.add_theme_constant_override("separation", 6)
	_barre.visible = false
	add_child(_barre)
	croix = _creer(_barre, "ui/icone_annuler.png", t["quitter"], arreter)
	var mot := Label.new()
	mot.text = t["choisir"]
	mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mot.add_theme_font_size_override("font_size", 8)
	mot.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	mot.add_theme_stylebox_override("normal", hud._etiquette.get_theme_stylebox("panel"))
	_barre.add_child(mot)
	_mot = mot


func _creer(parent: Control, icone: String, aide: String, action: Callable) -> Button:
	var b := Button.new()
	b.icon = Donnees.texture(icone)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = aide
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func cote() -> float:
	return float(Donnees.camp["placement"]["bouton_souris" if hud._souris else "bouton_doigt"])


# ------------------------------------------------------------------ autour du « ? » d'un chantier
## Les deux boutons encadrent le « ? » (question : son rectangle) ; ils s'effacent pendant qu'on bâtit.
func suivre_plan(o: Node, question: Rect2) -> void:
	var montre: bool = o != null and not is_instance_valid(bulle) and not is_instance_valid(hud._bulle_plan) \
		and (hud._vue_haute() or not hud.partie.humain.occupe())
	# une amélioration garde la place du bâtiment qu'elle remplace
	boutons["deplacer"].visible = montre and not o.chantier.has("ancien") \
		and Enceinte.cloture_de(hud.partie.camp.recette(str(o.chantier["recette"]))).is_empty()
	boutons["annuler"].visible = montre
	if not montre:
		return
	var c := Vector2(cote(), cote())
	var y := question.end.y - c.y
	boutons["deplacer"].position = Vector2(question.position.x - c.x - 3, y).round()
	boutons["annuler"].position = Vector2(question.end.x + 3, y).round()
	for b in boutons.values():
		b.size = c


# ------------------------------------------------------------------ choisir un bâtiment à déconstruire
func commencer(avec_gomme := false) -> void:
	fermer()
	gomme = avec_gomme
	_mot.text = Creatif.texte("gommer") if gomme else str(conf()["textes"][("choisir_yeux_doigt" if hud._barre_tactile else "choisir_yeux") if hud.par_ses_yeux() else "choisir"])
	actif = true


## Ce que l'outil vise en ce point de l'écran.
func _sous(ecran: Vector2) -> Node:
	if hud.par_ses_yeux() and hud.partie.vue3d.regard.tenue():
		return hud._visee().a_retirer(gomme)
	var p: Vector2 = hud._point_du_monde(ecran)
	return Creatif.sous_la_gomme(hud.partie, p) if gomme else hud.partie.camp.bati_sous(p)


func _effacer(o: Node) -> void:
	if o == null:
		return
	var refus := Creatif.refus_de_gommer(hud.partie, o)
	if refus != "":
		hud.phrase_au_point(refus, o.position - Vector2(0, o.rect_clic().size.y))
		return
	_marquer(null)
	Sons.interface("fermer")
	Creatif.gommer(hud.partie, o)


func arreter() -> void:
	actif = false
	fermer()


## Appelée par hud._unhandled_input ; vrai si l'évènement est pris.
func entree(event: InputEvent) -> bool:
	if not actif or hud._panneau != null:
		return false
	if event is InputEventKey and event.pressed and not event.echo and event.is_action("menu"):
		arreter()
		return true
	if event is InputEventKey and event.pressed and not event.echo and event.is_action("agir") and hud.par_ses_yeux():
		if is_instance_valid(bulle):
			_confirmer()
		else:
			_choisir(hud._visee().a_retirer(gomme))
		return true
	if hud.par_ses_yeux() and not hud.partie.vue3d.regard.tenue() and event is InputEventMouse:
		return _au_doigt(event)
	if event is InputEventMouseMotion:
		if not is_instance_valid(bulle):
			_marquer(_sous(event.position))
		return true
	if not (event is InputEventMouseButton) or not event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return false
	if event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			arreter()
		else:
			_choisir(_sous(event.position))
	return true


func _choisir(o: Node) -> void:
	if gomme:
		_effacer(o)
	else:
		demander(o)


## Au doigt, par ses yeux : glisser tourne la tête, toucher désigne.
var _appui := Vector2.INF

func _au_doigt(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_appui = event.position
			return true
		if _appui != Vector2.INF and _appui.distance_to(event.position) <= float(Donnees.vue3d["yeux"]["glisse_px"]):
			_choisir(_sous(event.position))
		_appui = Vector2.INF
		return true
	if event is InputEventMouseMotion and _appui != Vector2.INF:
		hud.partie.vue3d.regard.tourner(event.relative * deg_to_rad(float(Donnees.vue3d["yeux"]["doigt_degres"])))
		return true
	return false


# ------------------------------------------------------------------ la bulle qui demande confirmation
## Propose de retirer o : son dessin, ce qui sera rendu, confirmer ou garder. Un refus se dit sur place.
func demander(o: Node) -> void:
	fermer()
	if not is_instance_valid(o):
		return
	var camp: Node = hud.partie.camp
	var v: Dictionary = camp.retirable(o)
	if not v["ok"]:
		hud.phrase_au_point(v["raison"], o.position - Vector2(0, o.rect_clic().size.y))
		return
	hud._fermer_bulle_plan()
	Sons.interface("ouvrir")
	cible = o
	_marquer(o)
	bulle = PanelContainer.new()
	bulle.theme = hud._theme
	if hud._theme.has_stylebox("panel", "TooltipPanel"):
		bulle.add_theme_stylebox_override("panel", hud._theme.get_stylebox("panel", "TooltipPanel"))
	add_child(bulle)
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 5)
	bulle.add_child(rangee)
	var id: String = o.def["id"] if o.chantier.is_empty() else str(camp.recette(str(o.chantier["recette"]))["place_objet"])
	_image(rangee, hud._icone_objet(id, 16), str(Donnees.objets[id].get("nom", "")))
	var rendu: Dictionary = camp.rendu(o)
	if not rendu.is_empty():
		_image(rangee, Donnees.texture(conf()["icone"]), conf()["textes"]["rendu"])
		# deux matières par ligne : une longue liste débordait d'un téléphone
		var lignes := VBoxContainer.new()
		lignes.alignment = BoxContainer.ALIGNMENT_CENTER
		lignes.add_theme_constant_override("separation", 0)
		rangee.add_child(lignes)
		var ids := rendu.keys()
		for k in range(0, ids.size(), 2):
			var part := {}
			for r in ids.slice(k, k + 2):
				part[r] = rendu[r]
			hud._rangee_ressources(lignes, part, "ciel_4")
	confirmer = _creer(rangee, "ui/icone_confirmer.png", conf()["textes"]["confirmer"], _confirmer)
	var garder := _creer(rangee, "ui/icone_annuler.png", conf()["textes"]["garder"], fermer)
	for b in [confirmer, garder]:
		b.custom_minimum_size = Vector2(cote(), cote())
	bulle.reset_size()
	_placer_bulle()


func _image(parent: Control, t: Texture2D, aide: String) -> void:
	var i := TextureRect.new()
	i.texture = t
	i.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	i.tooltip_text = aide
	parent.add_child(i)


func _confirmer() -> void:
	var o := cible
	fermer()
	if not is_instance_valid(o):
		return
	# le monde a pu changer depuis la question (la réserve s'est remplie)
	var v: Dictionary = hud.partie.camp.retirable(o)
	if not v["ok"]:
		hud.phrase_au_point(v["raison"], o.position)
		return
	Sons.interface("fermer")
	if o.chantier.is_empty():
		hud.partie.camp.deconstruire(o)
	else:
		hud.partie.camp.demonter(o)


func fermer() -> void:
	if is_instance_valid(bulle):
		bulle.queue_free()
	bulle = null
	confirmer = null
	cible = null
	_marquer(null)


func _marquer(o: Node) -> void:
	if o == null and not is_instance_valid(_marque):
		return
	if not is_instance_valid(_marque):
		_marque = ZonePose.new()
		_marque.z_index = 49
		hud.partie.monde.objets.add_child(_marque)
	_marque.designer(o)


func _placer_bulle() -> void:
	var e: Vector2 = hud._taille_ecran()
	var r: Rect2 = hud.partie.monde.rect_ecran(cible.rect_clic())
	var p := Vector2(r.get_center().x, r.position.y) / float(Donnees.ECHELLE_ART) - Vector2(bulle.size.x / 2.0, bulle.size.y + 4.0)
	bulle.position = p.clamp(Vector2(2, 2), (e - bulle.size - Vector2(2, 2)).max(Vector2(2, 2))).round()


func _process(_delta: float) -> void:
	if hud == null or hud.partie == null or hud.partie.monde == null or not ("placement" in hud.partie):
		return
	var ailleurs: bool = hud._panneau != null or not hud.partie.placement.is_empty()
	if actif and (ailleurs or hud._vue_haute()):
		arreter()
	_barre.visible = actif
	if actif and not is_instance_valid(bulle) and hud.par_ses_yeux() and Engine.get_process_frames() % 4 == 0:
		_marquer(hud._visee().a_retirer(gomme))      # ce que montre le point du milieu
	if actif:
		croix.custom_minimum_size = Vector2(cote(), cote())
		_barre.reset_size()
		var e: Vector2 = hud._taille_ecran()
		_barre.position = Vector2((e.x - _barre.size.x) / 2.0, e.y - 62.0).round()
	if not is_instance_valid(bulle):
		return
	# la chose n'est plus là, on regarde ailleurs, ou l'on s'est éloigné du chantier
	var outil_en_main: bool = actif or hud._vue_haute() and hud.vue_cite.outil == "effacer"
	if ailleurs or not is_instance_valid(cible) or cible.is_queued_for_deletion() or not outil_en_main and hud._plan_vise != cible:
		fermer()
		return
	_placer_bulle()
