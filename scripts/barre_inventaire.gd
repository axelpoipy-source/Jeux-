class_name BarreInventaire
extends HBoxContainer
## Barre d'inventaire du bas de l'écran (demande d'Axel, 22/12) : la case choisie est ce que le
## personnage a en main. Molette, touches 1 à 8 ou toucher pour choisir ; toucher encore la case
## choisie utilise ce qu'elle contient (manger une baie…). On glisse une chose d'une case à l'autre,
## et du sac vers la barre. Le contenu est dans Etat (« equipement », « case_main ») ; tailles :
## data/inventaire.json « barre ».

signal utiliser

const LEVEE := 3.0      # la case choisie dépasse vers le haut

var hud: Node
var _conf: Dictionary = {}
var _agrandi := 1       # agrandissement entier des icônes
var _cote := 22.0       # côté voulu d'une case
var _cases: Array = []


func _init(h: Node) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 1)


## Construit les cases ; tactile : la version agrandie pour le doigt.
func construire(tactile: bool) -> void:
	for c in _cases:
		remove_child(c)
		c.queue_free()
	_cases.clear()
	_conf = Donnees.inventaire.get("barre", {})
	var taille: Dictionary = _conf.get("tactile" if tactile else "pc", {})
	var cote := float(taille.get("taille", 22))
	_agrandi = int(taille.get("icone", 1))
	for e in Etat.emplacements():
		var b := Button.new()
		b.custom_minimum_size = Vector2(cote, cote + LEVEE)
		b.focus_mode = Control.FOCUS_NONE
		for etat in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
		b.set_meta("case", e)
		b.pressed.connect(_toucher.bind(e))
		b.draw.connect(_dessiner.bind(b))
		b.mouse_entered.connect(b.queue_redraw)
		b.mouse_exited.connect(b.queue_redraw)
		b.set_drag_forwarding(_prendre.bind(b), _peut_recevoir, _recevoir.bind(e))
		add_child(b)
		_cases.append(b)
	_cote = cote
	maj()


## Au milieu du bas de l'écran, entre la bulle d'aide et le bouton d'action (gauche et droite, en
## unités d'interface) : sur un écran étroit elle se décale, puis ses cases rétrécissent.
func placer(ecran: Vector2, gauche: float, droite: float) -> void:
	var n := _cases.size()
	var cote := minf(_cote, floorf((droite - gauche + 1) / n) - 1)
	for b in _cases:
		b.custom_minimum_size = Vector2(cote, cote + LEVEE)
	size = Vector2(n * (cote + 1) - 1, cote + LEVEE)
	var x := clampf((ecran.x - size.x) / 2, gauche, maxf(gauche, droite - size.x))
	position = Vector2(x, ecran.y - size.y - float(_conf.get("marge", 4))).round()


## Hauteur prise au bas de l'écran, marge comprise.
func hauteur() -> float:
	return size.y + float(_conf.get("marge", 4))


func maj() -> void:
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
	if e != Etat.case_main:
		Etat.choisir_case(e)
	else:
		utiliser.emit()


func _dessiner(b: Button) -> void:
	var choisie: bool = b.get_meta("case") == Etat.case_main
	var cote := b.size.x
	var r := Rect2(Vector2(0, 0.0 if choisie else LEVEE), Vector2(cote, cote))
	var st: StyleBoxTexture = hud._style_case(choisie)
	if b.is_hovered():
		st.modulate_color = Color(1.2, 1.15, 1.05)
	b.draw_style_box(st, r)
	var id := _contenu(b)
	var chemin := Donnees.icone_ressource(id) if id != "" else ""
	if chemin == "":
		return
	var t := Donnees.texture(chemin)
	if t:
		var taille := t.get_size() * _agrandi
		b.draw_texture_rect(t, Rect2((r.position + (r.size - taille) / 2).round(), taille), false)
	var n := Etat.quantite_sac(id)
	if n > 1:
		var police := b.get_theme_font("font")
		var corps := 8 if _agrandi == 1 else 10
		var large := police.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
		var p := (r.end - Vector2(large + 2, 3)).round()
		b.draw_string_outline(police, p, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, corps, 3, Donnees.couleur("nuit_1"))
		b.draw_string(police, p, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Donnees.couleur("ciel_4"))


# ------------------------------------------------------------------ glisser
## Ce qu'on fait glisser, de la barre ou du sac : {"ressource": id, "case": case d'origine ou ""}.
static func paquet(de: Control, id: String, e := "") -> Dictionary:
	var apercu := TextureRect.new()
	apercu.texture = Donnees.texture(Donnees.icone_ressource(id))
	apercu.scale = Vector2.ONE * 2
	de.set_drag_preview(apercu)
	return {"ressource": id, "case": e}


func _prendre(_p: Vector2, b: Control) -> Variant:
	var id := _contenu(b)
	return paquet(b, id, b.get_meta("case")) if id != "" else null


func _peut_recevoir(_p: Vector2, d: Variant) -> bool:
	return d is Dictionary and d.has("ressource")


func _recevoir(_p: Vector2, d: Variant, e: String) -> void:
	Etat.ranger_en_case(str(d["ressource"]), e)
