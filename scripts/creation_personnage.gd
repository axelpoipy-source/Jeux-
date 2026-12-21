extends CanvasLayer
## Début d'une nouvelle partie (demande d'Axel, 21/12) : le joueur compose son personnage (silhouette,
## peau, cheveux, vêtement, nom), puis un petit chargement le montre qui traverse la plaine pendant que
## le monde se dessine. Tout le contenu est dans data/apparence.json ; le monde n'est construit
## qu'une fois le personnage choisi (partie_carte.gd, _construire_et_lancer).

signal choisi(personne: Dictionary)
signal annule

const VUES := [["face", false], ["", false], ["dos", false], ["", true]]
const GRAND := 3.0              # agrandissement du personnage à composer
const PETIT := 2.0              # et de celui qui marche pendant le chargement

var hud: CanvasLayer            # pour son thème et ses cadres ornés
var annulable := false          # une partie attend derrière : la croix y ramène
var personne: Dictionary = {}

var _rng := RandomNumberGenerator.new()
var _racine: Control
var _decor: Control
var _scene: Node2D              # le personnage et son ombre
var _sprite: AnimatedSprite2D
var _vue := 0
var _panneau: PanelContainer
var _croix: TextureButton
var _tourner: Button
var _nom: LineEdit
var _portraits: Dictionary = {}  # silhouette -> {"bouton", "image"}
var _pastilles: Dictionary = {}  # trait -> {id: bouton}
var _touches: Dictionary = {}    # traits réglés par le joueur : ils survivent au changement de silhouette
var _reg: Dictionary = {}
# chargement
var _charge := false
var _voulu := 0.0
var _part := 0.0
var _phrase: Label
var _corde: Control


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	scale = Vector2(Donnees.ECHELLE_ART, Donnees.ECHELLE_ART)
	_reg = Donnees.apparence
	# hasard de l'écran seulement (tirer un personnage) : le monde, lui, ne dépend que de sa graine
	_rng.seed = Etat.graine_neuve()
	var dernier: Dictionary = Etat.dernier_personnage()
	personne = Apparence.par_defaut() if dernier.is_empty() else Apparence.completer(dernier)
	if personne["nom"] == "":
		personne["nom"] = Apparence.nom_au_hasard(_rng)
	if not dernier.is_empty():
		for r in _reg["rangees"]:
			_touches[r["trait"]] = true
	_racine = Control.new()
	_racine.theme = hud._theme
	_racine.mouse_filter = Control.MOUSE_FILTER_STOP     # rien ne passe à la partie derrière
	add_child(_racine)
	_decor = Control.new()
	_decor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_decor.draw.connect(_dessiner_decor)
	_racine.add_child(_decor)
	_scene = Node2D.new()
	_scene.draw.connect(_dessiner_ombre)
	_racine.add_child(_scene)
	_creer_panneau()
	_creer_tourner()
	if annulable:
		_creer_croix()
	get_viewport().size_changed.connect(_placer)
	_maj()
	_placer()
	await get_tree().process_frame     # la fenêtre connaît sa taille une fois mise en page
	_placer()


func _ecran() -> Vector2:
	return get_viewport().get_visible_rect().size / float(Donnees.ECHELLE_ART)


# ------------------------------------------------------------------ mise en place
func _placer() -> void:
	var e := _ecran()
	_racine.size = e
	_decor.size = e
	_decor.queue_redraw()
	if _panneau:
		_panneau.reset_size()
		_panneau.position = Vector2(e.x - _panneau.size.x - 8, (e.y - _panneau.size.y) / 2).round()
		_scene.position = Vector2(_panneau.position.x / 2, _sol()).round()
		_tourner.position = (_scene.position + Vector2(-_tourner.size.x / 2, 8)).round()
		if _croix:
			_croix.position = (_panneau.position + Vector2(_panneau.size.x - 21, -5)).max(Vector2(2, 2))
	if _corde:
		_corde.position = Vector2(e.x * 0.15, e.y - 22).round()
		_corde.size = Vector2(e.x * 0.7, 12).round()
		_phrase.position = Vector2(0, e.y - 44)
		_phrase.size = Vector2(e.x, 16)


## Hauteur où l'on marche : l'herbe du premier plan.
func _sol() -> float:
	return _ecran().y - 50.0


## La plaine à l'aube : ciel, puis le fond PixelLab, prolongé par son miroir sur les écrans larges.
func _dessiner_decor() -> void:
	var e := _decor.size
	_decor.draw_rect(Rect2(Vector2.ZERO, e), Donnees.couleur("ciel_1"))
	for chemin in [["backgrounds/ciel_aube.png", "backgrounds/ciel_aube.png"],
			["backgrounds/loin_pl_plaine_a.png", "backgrounds/loin_pl_plaine_b.png"]]:
		var x := 0.0
		var k := 0
		while x < e.x:
			var t := Donnees.texture(chemin[k % 2])
			_decor.draw_texture(t, Vector2(x, e.y - t.get_size().y))
			x += t.get_size().x
			k += 1


func _dessiner_ombre() -> void:
	var c := Donnees.couleur("nuit_1")
	c.a = 0.4
	var k: float = _sprite.scale.x if _sprite else GRAND
	_scene.draw_set_transform(Vector2(0, -k), 0.0, Vector2(1.0, 0.28))
	_scene.draw_circle(Vector2.ZERO, 10.0 * k, c)


func _creer_panneau() -> void:
	_panneau = PanelContainer.new()
	_racine.add_child(_panneau)
	var p := _panneau
	p.resized.connect(func(): hud._cuire_panneau(p))
	var boite := VBoxContainer.new()
	boite.add_theme_constant_override("separation", 3)
	_panneau.add_child(boite)
	hud._titre(boite, str(_reg["titre"]))

	# le nom : écrit par le joueur, ou tiré aux osselets
	var rn := HBoxContainer.new()
	rn.alignment = BoxContainer.ALIGNMENT_CENTER
	rn.add_theme_constant_override("separation", 4)
	boite.add_child(rn)
	_nom = LineEdit.new()
	_nom.max_length = int(_reg.get("nom_max", 12))
	_nom.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nom.custom_minimum_size = Vector2(110, 18)
	_nom.select_all_on_focus = true
	_nom.tooltip_text = "Ton nom"
	_nom.add_theme_color_override("font_color", Donnees.couleur("sable_3"))
	_nom.add_theme_color_override("caret_color", Donnees.couleur("ciel_4"))
	var h: Dictionary = hud._habillage()
	if h.has("fenetre_bouton_presse"):
		var st: StyleBoxTexture = hud._cuir(h["fenetre_bouton_presse"], 3)
		st.set_texture_margin_all(8)
		for etat in ["normal", "focus", "read_only"]:
			_nom.add_theme_stylebox_override(etat, st)
	_nom.text_changed.connect(func(t): personne["nom"] = t)
	_nom.text_submitted.connect(func(_t): _nom.release_focus())
	# clavier du téléphone : il ne sait pas remplacer un mot sélectionné, on part d'un champ vide
	# (l'ancien nom reste en filigrane, et revient si on n'écrit rien)
	_nom.editing_toggled.connect(func(oui):
		if oui and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) and Donnees.appareil_tactile():
			_nom.placeholder_text = _nom.text
			_nom.text = ""
			DisplayServer.virtual_keyboard_show("", _nom.get_global_rect(), DisplayServer.KEYBOARD_TYPE_DEFAULT, _nom.max_length))
	_nom.focus_exited.connect(func():
		if _nom.text.strip_edges() == "" and _nom.placeholder_text != "":
			_nom.text = _nom.placeholder_text
			personne["nom"] = _nom.text)
	rn.add_child(_nom)
	_bouton_icone(rn, "ui/creation/osselets.png", "Un autre nom", func():
		personne["nom"] = Apparence.nom_au_hasard(_rng, personne["nom"])
		_nom.text = personne["nom"])

	var rs := HBoxContainer.new()
	rs.alignment = BoxContainer.ALIGNMENT_CENTER
	rs.add_theme_constant_override("separation", 4)
	boite.add_child(rs)
	for s in _reg["silhouettes"]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(50, 38)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = s["nom"]
		b.pressed.connect(func(): _choisir_silhouette(s["id"]))
		rs.add_child(b)
		var im := TextureRect.new()
		im.texture = _buste(int(s["variante"]))
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_SCALE
		im.position = Vector2(5, 3)
		im.size = im.texture.get_size() * 2.0
		im.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(im)
		_portraits[s["id"]] = {"bouton": b, "image": im}

	for r in _reg["rangees"]:
		var rang := HBoxContainer.new()
		rang.add_theme_constant_override("separation", 2)
		boite.add_child(rang)
		var ic := TextureRect.new()
		ic.texture = Donnees.texture(r["icone"])
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.custom_minimum_size = Vector2(18, 20)
		ic.tooltip_text = r["nom"]
		rang.add_child(ic)
		var t: String = r["trait"]
		_pastilles[t] = {}
		for c in r["choix"]:
			var b := TextureButton.new()
			b.custom_minimum_size = Vector2(20, 20)
			b.ignore_texture_size = true
			b.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
			b.focus_mode = Control.FOCUS_NONE
			b.tooltip_text = c["nom"]
			b.set_meta("teintes", r["pastille"].map(func(i): return Color(str(c["teintes"][int(i)]))))
			b.pressed.connect(func():
				personne[t] = c["id"]
				_touches[t] = true
				_maj())
			rang.add_child(b)
			_pastilles[t][c["id"]] = b

	var bas := HBoxContainer.new()
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	bas.add_theme_constant_override("separation", 6)
	boite.add_child(bas)
	_bouton_icone(bas, "ui/creation/osselets.png", "Au hasard", func():
		personne = Apparence.au_hasard(_rng)
		for r in _reg["rangees"]:
			_touches[r["trait"]] = true
		_maj())
	var go := Button.new()
	go.name = "Commencer"
	go.text = str(_reg["commencer"])
	go.icon = Donnees.texture("ui/icone_confirmer.png")
	go.add_theme_font_size_override("font_size", 13)
	go.custom_minimum_size = Vector2(120, 24)
	go.focus_mode = Control.FOCUS_NONE
	go.pressed.connect(commencer)
	bas.add_child(go)


func _bouton_icone(parent: Control, icone: String, mot: String, action: Callable) -> Button:
	var b := Button.new()
	b.icon = Donnees.texture(icone)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = mot
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(24, 18)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _creer_tourner() -> void:
	_tourner = _bouton_icone(_racine, "ui/creation/tourner.png", "Tourner", func():
		_vue = (_vue + 1) % VUES.size()
		_poser_vue())
	_tourner.reset_size()


func _creer_croix() -> void:
	_croix = TextureButton.new()
	_croix.name = "CroixFermer"
	_croix.texture_normal = Donnees.texture("ui/fermer_croix.png")
	_croix.texture_pressed = Donnees.texture("ui/fermer_croix_presse.png")
	_croix.ignore_texture_size = true
	_croix.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
	_croix.custom_minimum_size = Vector2(26, 26)
	_croix.focus_mode = Control.FOCUS_NONE
	_croix.tooltip_text = "Revenir à la partie"
	_croix.pressed.connect(func(): annule.emit())
	_racine.add_child(_croix)


## Tête et épaules de la première image de face.
func _buste(variante: int) -> Texture2D:
	var d: Dictionary = Donnees.population["variantes"][variante]["tenues"][""]
	var at := AtlasTexture.new()
	at.atlas = Donnees.texture(d["directions"]["face"]["feuille"])
	at.region = Rect2(9, 6, 20, 16)
	return at


## Un galet de la teinte, cerclé d'os s'il est choisi (pixels d'art).
func _galet(teintes: Array, choisi: bool) -> Texture2D:
	var img := Image.create(36, 36, false, Image.FORMAT_RGBA8)
	var bord := Donnees.couleur("nuit_1")
	var os := Donnees.couleur("sable_3")
	for y in 36:
		for x in 36:
			var p := Vector2(x - 17.5, y - 17.5)
			var r := p.length()
			var c := Color(0, 0, 0, 0)
			if r < 12.0:
				c = teintes[1]
				if (p - Vector2(-3, -4)).length() > 11.0:
					c = teintes[0]
				elif (p - Vector2(-4, -5)).length() < 4.0:
					c = teintes[2]
			elif r < 13.6:
				c = bord
			elif choisi and r < 16.2:
				c = os
			elif choisi and r < 17.6:
				c = bord
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(Vector2i(18, 18))
	return t


# ------------------------------------------------------------------ choix
func _choisir_silhouette(id: String) -> void:
	personne["silhouette"] = id
	var defaut: Dictionary = Apparence.silhouette(id)["defaut"]
	for t in defaut:
		if not _touches.has(t):
			personne[t] = defaut[t]
	_maj()


func _maj() -> void:
	if _nom.text != personne["nom"]:
		_nom.text = personne["nom"]
	for id in _portraits:
		var p := personne.duplicate()
		p["silhouette"] = id
		if not _touches.has("cheveux"):
			p["cheveux"] = Apparence.silhouette(id)["defaut"]["cheveux"]
		_portraits[id]["image"].material = Apparence.materiau(int(Apparence.silhouette(id)["variante"]), p)
		_portraits[id]["bouton"].self_modulate = Color(1.35, 1.25, 1.05) if id == personne["silhouette"] else Color(0.7, 0.68, 0.68)
	for t in _pastilles:
		for id in _pastilles[t]:
			var b: TextureButton = _pastilles[t][id]
			b.texture_normal = _galet(b.get_meta("teintes"), id == personne[t])
	_poser_sprite(GRAND)
	_poser_vue()


func _poser_sprite(taille: float) -> void:
	if _sprite:
		_sprite.queue_free()
	_sprite = Apparence.sprite(personne)
	_sprite.scale = Vector2(taille, taille)
	_scene.add_child(_sprite)
	_scene.queue_redraw()


func _poser_vue() -> void:
	_sprite.flip_h = VUES[_vue][1]
	_sprite.play(FabriqueSprites.nom(_sprite, "idle", VUES[_vue][0]))


func commencer() -> void:
	if _charge:
		return
	personne = Apparence.completer(personne)
	if personne["nom"] == "":
		personne["nom"] = Apparence.nom_au_hasard(_rng)
	Etat.garder_personnage(personne)
	Sons.interface("ouvrir")
	_montrer_chargement()
	choisi.emit(personne)


func _unhandled_key_input(event: InputEvent) -> void:
	if _charge or not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_cancel") and annulable:
		get_viewport().set_input_as_handled()
		annule.emit()
	elif event.is_action("ui_accept"):
		get_viewport().set_input_as_handled()
		commencer()


func _notification(what: int) -> void:
	# touche « retour » d'Android
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and annulable and not _charge:
		annule.emit()


# ------------------------------------------------------------------ chargement
func _montrer_chargement() -> void:
	_charge = true
	for n in [_panneau, _tourner, _croix]:
		if n:
			n.queue_free()
	_panneau = null
	_croix = null
	_phrase = Label.new()
	_phrase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phrase.add_theme_font_size_override("font_size", 12)
	_phrase.add_theme_color_override("font_outline_color", Donnees.couleur("nuit_1"))
	_phrase.add_theme_constant_override("outline_size", 4)
	_racine.add_child(_phrase)
	_corde = Control.new()
	_corde.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corde.draw.connect(_dessiner_corde)
	_racine.add_child(_corde)
	_poser_sprite(PETIT)
	_sprite.play("marche")
	_placer()
	_avancer_marcheur()


## Le chargement en est à part (0 à 1). À attendre : laisse une image se dessiner.
func avancer(part: float, etape := "") -> void:
	_voulu = maxf(_voulu, part)
	var mots: Dictionary = _reg["chargement"]["etapes"]
	if mots.has(etape):
		_phrase.text = mots[etape]
	await get_tree().process_frame


## Attend que le personnage soit arrivé au bout, puis l'écran s'efface sur la partie.
func finir() -> void:
	_voulu = 1.0
	while _part < 1.0:
		await get_tree().process_frame


func effacer() -> void:
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(_racine, "modulate:a", 0.0, 0.5)
	tw.tween_callback(queue_free)


func _process(delta: float) -> void:
	if not _charge or _part >= 1.0:
		return
	# une image longue (le monde se construit) ne fait pas bondir le personnage
	var pas := minf(delta, 0.1) / float(_reg["chargement"]["duree_min_s"])
	_part = move_toward(_part, _voulu, pas)
	_avancer_marcheur()


func _avancer_marcheur() -> void:
	_scene.position = Vector2(_corde.position.x + _corde.size.x * _part, _sol()).round()
	_corde.queue_redraw()


## La piste : une cordelette tendue entre deux chevilles d'os, et les pas déjà faits.
func _dessiner_corde() -> void:
	var l := _corde.size.x
	var y := 6.0
	var ombre := Donnees.couleur("nuit_1")
	_corde.draw_rect(Rect2(-1, y - 2, l + 2, 4), ombre)
	var x := 0.0
	while x < l:
		var fait := x <= l * _part
		_corde.draw_rect(Rect2(x, y - 1, minf(3, l - x), 2), Donnees.couleur("sable_3" if fait else "terre_1"))
		_corde.draw_rect(Rect2(x + 2, y - 1, 1, 2), Donnees.couleur("sable_1" if fait else "nuit_2"))
		x += 3.0
	for bout in [0.0, l]:
		_corde.draw_rect(Rect2(bout - 3, y - 5, 6, 10), ombre)
		_corde.draw_rect(Rect2(bout - 2, y - 4, 4, 8), Donnees.couleur("sable_3"))
		_corde.draw_rect(Rect2(bout + 1, y - 4, 1, 8), Donnees.couleur("sable_1"))
