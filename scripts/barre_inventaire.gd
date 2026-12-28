class_name BarreInventaire
extends HBoxContainer
## Barre d'inventaire du bas de l'écran (demande d'Axel, 22/12) : la case choisie est ce que le
## personnage a en main. Molette, touches 1 à 8 ou toucher pour choisir ; toucher encore la case
## choisie utilise ce qu'elle contient (manger une baie…). On glisse une chose d'une case à l'autre,
## et du sac vers la barre ; sac ouvert, Ctrl + clic ou un appui long renvoie la chose au sac. Le contenu est dans Etat (« equipement », « case_main ») ; tailles :
## data/inventaire.json « barre ».

signal utiliser
signal boire

const LEVEE := 3.0      # la case choisie dépasse vers le haut

var hud: Node
var _conf: Dictionary = {}
var _corps := 8         # taille des nombres
var _cote := 22.0       # côté voulu d'une case
var _cases: Array = []
var _gourde: Button     # au bout de la barre : la gourde portée au cou, à toucher pour boire


func _init(h: Node) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 1)
	Etat.vivres_vieillis.connect(func(_dj):
		for b in _cases:
			b.queue_redraw())


## Taille des cases ; tactile : la version agrandie pour le doigt.
func construire(tactile: bool) -> void:
	if _cases.is_empty():
		for e in Etat.emplacements():
			_ajouter_case(e)
		_ajouter_gourde()
	_conf = Donnees.inventaire.get("barre", {})
	var taille: Dictionary = _conf.get("tactile" if tactile else "pc", {})
	_cote = float(taille.get("taille", 22))
	_corps = int(taille.get("nombre", 8))
	maj()


func _ajouter_case(e: String) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for etat in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	b.set_meta("case", e)
	b.pressed.connect(_toucher.bind(e))
	hud.appui_long(b, _appuyer_longtemps.bind(e))
	b.draw.connect(_dessiner.bind(b))
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	b.set_drag_forwarding(_prendre.bind(b), _peut_recevoir, _recevoir.bind(e))
	add_child(b)
	_cases.append(b)


## La gourde du personnage (demande d'Axel, 24/12) : une case à part, visible seulement quand il en a
## une au cou. Son eau baisse à chaque gorgée.
func _ajouter_gourde() -> void:
	_gourde = Button.new()
	_gourde.name = "Gourde"
	_gourde.focus_mode = Control.FOCUS_NONE
	for etat in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		_gourde.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	_gourde.pressed.connect(func(): boire.emit())
	_gourde.draw.connect(_dessiner_gourde)
	_gourde.mouse_entered.connect(_gourde.queue_redraw)
	_gourde.mouse_exited.connect(_gourde.queue_redraw)
	add_child(_gourde)


func gourde() -> Control:
	return _gourde


func _dessiner_gourde() -> void:
	var id := Etat.gourde_portee()
	if id == "":
		return
	var cote := _gourde.size.y - LEVEE
	var r := Rect2(Vector2(_gourde.size.x - cote, LEVEE), Vector2(cote, cote))
	var st: StyleBoxTexture = hud._style_case(false)
	if _gourde.is_hovered():
		st.modulate_color = Color(1.2, 1.15, 1.05)
	_gourde.draw_style_box(st, r)
	var t := Donnees.dessin_ressource(id)
	var n := Etat.gorgees()
	_gourde.draw_texture(t, (r.position + (r.size - t.get_size()) / 2 - Vector2(2, 0)).round(), Color.WHITE if n > 0 else Color(1, 1, 1, 0.55))
	# l'eau qui reste, une goutte d'épaisseur par gorgée
	var total := int(Donnees.ressources[id]["gourde"]["gorgees"])
	var tube := Rect2(r.end.x - 6, r.position.y + 3, 3, cote - 6)
	_gourde.draw_rect(tube.grow(0.5), Donnees.couleur("nuit_1"))
	for i in n:
		var h := tube.size.y / total
		_gourde.draw_rect(Rect2(tube.position.x, tube.end.y - h * (i + 1) + 0.5, tube.size.x, h - 0.5), Donnees.couleur("eau_2"))


## Au milieu du bas de l'écran, entre la bulle d'aide et le bouton d'action (gauche et droite, en
## unités d'interface) : sur un écran étroit elle se décale, puis ses cases rétrécissent.
func placer(ecran: Vector2, gauche: float, droite: float) -> void:
	var n := _cases.size()
	var plus := 1 if _gourde.visible else 0
	var cote := minf(_cote, floorf((droite - gauche + 1) / (n + plus)) - 1 - plus)
	for b in _cases:
		b.custom_minimum_size = Vector2(cote, cote + LEVEE)
	_gourde.custom_minimum_size = Vector2(cote + 3, cote + LEVEE)
	size = Vector2(n * (cote + 1) - 1 + plus * (cote + 4), cote + LEVEE)
	var x := clampf((ecran.x - size.x) / 2, gauche, maxf(gauche, droite - size.x))
	position = Vector2(x, ecran.y - size.y - float(_conf.get("marge", 4))).round()


## Hauteur prise au bas de l'écran, marge comprise.
func hauteur() -> float:
	return size.y + float(_conf.get("marge", 4))


func maj() -> void:
	var g := Etat.gourde_portee()
	if _gourde.visible != (g != ""):
		_gourde.visible = g != ""
		hud._placer_barre.call_deferred()
	if g != "":
		_gourde.tooltip_text = Langue.t("Boire : %s (gorgées : %d)") % [Donnees.nom_ressource(g), Etat.gorgees()]
		_gourde.queue_redraw()
	for i in _cases.size():
		var b: Button = _cases[i]
		var id := _contenu(b)
		b.tooltip_text = "" if id == "" else "%s (%d)" % [Donnees.nom_ressource(id), i + 1]
		b.queue_redraw()


func case_de(e: String) -> Control:
	for b in _cases:
		if b.get_meta("case") == e:
			return b
	return null


## La case attire l'œil : c'est là qu'est l'outil qu'il faudrait prendre en main.
func signaler(e: String) -> void:
	var b := case_de(e)
	if b:
		var tw := b.create_tween().set_loops(3)
		tw.tween_property(b, "modulate", Color(1.7, 1.6, 1.3), 0.14)
		tw.tween_property(b, "modulate", Color.WHITE, 0.14)


func _contenu(b: Control) -> String:
	var id := str(Etat.equipement.get(b.get_meta("case"), ""))
	return id if id != "" and Etat.quantite_sac(id) > 0 else ""


func _toucher(e: String) -> void:
	if hud.sac_ouvert() and hud.pile_demandee():
		Etat.desequiper(e)
	elif e != Etat.case_main:
		Etat.choisir_case(e)
	else:
		utiliser.emit()


func _appuyer_longtemps(e: String) -> void:
	if hud.sac_ouvert():
		Etat.desequiper(e)
	else:
		_toucher(e)      # sac fermé, un appui qui traîne reste un toucher


func _dessiner(b: Button) -> void:
	var choisie: bool = b.get_meta("case") == Etat.case_main
	var cote := b.size.x
	var r := Rect2(Vector2(0, 0.0 if choisie else LEVEE), Vector2(cote, cote))
	var st: StyleBoxTexture = hud._style_case(choisie)
	if b.is_hovered():
		st.modulate_color = Color(1.2, 1.15, 1.05)
	b.draw_style_box(st, r)
	var id := _contenu(b)
	if id == "":
		return
	var t := Donnees.dessin_ressource(id)
	if t:
		# agrandi d'un nombre entier, tant qu'il tient dans la case : pixels nets
		var taille := t.get_size() * maxf(1.0, floorf((cote - 2.0) / maxf(t.get_width(), t.get_height())))
		b.draw_texture_rect(t, Rect2((r.position + (r.size - taille) / 2).round(), taille), false)
	Conservation.dessiner(b, r, "sac", id)
	var n := Etat.quantite_sac(id)
	# l'arc montre ses flèches, même quand il n'en reste aucune
	var trait_ := str(Chasse.munition(id).get("ressource", ""))
	if trait_ != "":
		n = Etat.quantite_sac(trait_)
	if n > 1 or trait_ != "":
		var police := b.get_theme_font("font")
		var corps := _corps
		var large := police.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
		var p := (r.end - Vector2(large + 2, 3)).round()
		b.draw_string_outline(police, p, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, corps, 3, Donnees.couleur("nuit_1"))
		b.draw_string(police, p, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Donnees.couleur("ciel_4" if n > 0 else "ocre_rouge_4"))


# ------------------------------------------------------------------ glisser
## Ce qu'on fait glisser, de la barre ou du sac : {"ressource": id, "case": case d'origine ou ""}.
static func paquet(de: Control, id: String, e := "") -> Dictionary:
	var apercu := TextureRect.new()
	apercu.texture = Donnees.dessin_ressource(id)
	de.set_drag_preview(apercu)
	return {"ressource": id, "case": e}


func _prendre(_p: Vector2, b: Control) -> Variant:
	var id := _contenu(b)
	return paquet(b, id, b.get_meta("case")) if id != "" else null


func _peut_recevoir(_p: Vector2, d: Variant) -> bool:
	return d is Dictionary and d.has("ressource")


func _recevoir(_p: Vector2, d: Variant, e: String) -> void:
	Etat.ranger_en_case(str(d["ressource"]), e)
