extends CanvasLayer
## Début d'une nouvelle partie (demandes d'Axel, 21 et 22/12) : la cinématique d'ouverture se joue pendant
## que le monde se construit (cinematique.gd) ; à « Démarrer », le joueur compose son personnage
## (silhouette, peau, cheveux, vêtement, nom), et la partie commence. Contenu : data/apparence.json ;
## enchaînement : partie_carte.gd, ouvrir_creation.
## Par le lien d'un ami (partie_carte.gd, ouvrir_invitation), le même écran sans cinématique : la première
## fois on compose son personnage, ensuite un seul bouton, « Rejoindre », puis l'état en direct.

signal choisi(personne: Dictionary)
signal annule

const ScriptCinematique := preload("res://scripts/cinematique.gd")
const VUES := [["face", false], ["", false], ["dos", false], ["", true]]
const GRAND := 3.0              # agrandissement du personnage à composer

var hud: CanvasLayer            # pour son thème et ses cadres ornés
var creatif := false            # le mode choisi : survie ou créatif (data/creatif.json « modes »)
var ensemble: Node = null       # on arrive par le lien d'un ami (scripts/ensemble.gd)
var annulable := false          # une partie attend derrière : la croix y ramène
var personne: Dictionary = {}

var _rng := RandomNumberGenerator.new()
var _racine: Control
var _decor: Control
var _peint: Texture2D            # gardée ici : la cinématique oublie ses images en s'effaçant
var _herbe: Control             # l'herbe du décor devant ses pieds
var _scene: Node2D              # le personnage et son ombre
var _sprite: AnimatedSprite2D
var _corps: Portrait3D             # à la place du dessin, dans la version 3D
var _vue := 0
var _panneau: PanelContainer
var _croix: TextureButton
var _tourner: Button
var _nom: LineEdit
var _modes: Dictionary = {}      # id du mode -> bouton
var _dit_mode: Label             # ce que promet le mode choisi, ou la partie qu'il remplacerait
var _portraits: Dictionary = {}  # silhouette -> {"bouton", "image"}
var _pastilles: Dictionary = {}  # trait -> {id: bouton}
var _touches: Dictionary = {}    # traits réglés par le joueur : ils survivent au changement de silhouette
var _reg: Dictionary = {}
var _fini := false              # le personnage est choisi, ou l'on a renoncé
var _recit: Control             # la cinématique, tant qu'elle est là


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
	get_viewport().size_changed.connect(_placer)
	if ensemble:
		_connu = not dernier.is_empty()
		ensemble.change.connect(_suivre_liaison)
		_montrer_panneau()
		return
	_recit = ScriptCinematique.new()
	_recit.hud = hud
	_recit.choix_langue = not annulable and hud.partie.accueil
	_recit.personne = Apparence.completer({"silhouette": str(Donnees.cinematique["heros"])})
	_recit.fini.connect(_montrer_panneau, CONNECT_ONE_SHOT)
	_racine.add_child(_recit)
	_placer()


var _connu := false             # par un lien : le joueur a déjà un personnage, il le garde
var _attend := false            # par un lien : « Rejoindre » est touché, on attend l'hôte


## La fenêtre de l'invité : qui l'attend, le bouton « Rejoindre », puis où en est la liaison.
func _creer_panneau_lien() -> void:
	_nom = null
	_portraits.clear()
	_pastilles.clear()
	_panneau = PanelContainer.new()
	_racine.add_child(_panneau)
	var p := _panneau
	p.resized.connect(func(): hud._cuire_panneau(p))
	var boite := VBoxContainer.new()
	boite.add_theme_constant_override("separation", 6)
	p.add_child(boite)
	hud._titre(boite, ensemble.message("titre_lien"))
	var souci: bool = _attend and ensemble.raison != ""
	var t: String = ensemble.ou_en_est_on() if _attend else ensemble.message("invitation")
	hud._centrer(hud._ligne(boite, t, "sable_3" if souci else "ciel_4", 230))
	var echec: bool = ensemble.etat == "echec"
	if _attend and not echec:
		var points := HBoxContainer.new()      # le jeu cherche : trois braises qui respirent
		points.alignment = BoxContainer.ALIGNMENT_CENTER
		points.add_theme_constant_override("separation", 6)
		boite.add_child(points)
		for i in 3:
			var g := TextureRect.new()
			g.texture = Donnees.texture("ui/ressources/pierre.png")
			g.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			points.add_child(g)
			var tw := g.create_tween().set_loops()
			tw.tween_interval(0.25 * i)
			tw.tween_property(g, "modulate:a", 0.2, 0.4)
			tw.tween_property(g, "modulate:a", 1.0, 0.4)
			tw.tween_interval(0.25 * (2 - i))
		return
	var bas := HBoxContainer.new()
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	boite.add_child(bas)
	if echec and ensemble.a_recharger:
		_bouton_principal(bas, Langue.t("Recharger"), func(): ensemble.recharger())
	else:
		_bouton_principal(bas, Langue.t("Réessayer") if echec else Langue.t("Rejoindre"), commencer)


func _bouton_principal(parent: Control, mot: String, action: Callable) -> Button:
	var go := Button.new()
	go.name = "Commencer"
	go.text = mot
	go.icon = Donnees.texture("ui/icone_confirmer.png")
	go.add_theme_font_size_override("font_size", 13)
	go.custom_minimum_size = Vector2(120, 24)
	go.focus_mode = Control.FOCUS_NONE
	go.pressed.connect(action)
	parent.add_child(go)
	return go


## La liaison a changé d'état : la fenêtre le dit.
func _suivre_liaison() -> void:
	if not _attend or _panneau == null:
		return
	_panneau.queue_free()
	_creer_panneau_lien()
	_tourner.visible = false
	if _croix:
		_croix.visible = ensemble.etat != "invite"      # le monde se charge : plus de retour en route
		_racine.move_child(_croix, -1)
	_placer()
	await get_tree().process_frame
	if is_instance_valid(_panneau):
		_placer()


## « Démarrer » : l'écran de création paraît sous la cinématique qui s'efface.
func _montrer_panneau() -> void:
	_decor = Control.new()
	_decor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peint = Donnees.texture(_reg["decor"]["image"])
	_decor.draw.connect(func(): _dessiner_decor())
	_racine.add_child(_decor)
	_scene = Node2D.new()
	_scene.draw.connect(_dessiner_ombre)
	_racine.add_child(_scene)
	_herbe = Control.new()
	_herbe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_herbe.draw.connect(_dessiner_herbe)
	_racine.add_child(_herbe)
	if ensemble and _connu:
		_creer_panneau_lien()
	else:
		_creer_panneau()
	_creer_tourner()
	_tourner.visible = not (ensemble and _connu)
	if annulable:
		_creer_croix()
	if _recit:
		_racine.move_child(_recit, -1)
		var recit := _recit
		_recit = null
		var tw := create_tween()
		tw.tween_property(recit, "modulate:a", 0.0, 0.6)
		tw.tween_callback(recit.queue_free)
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
	if _recit:
		_recit.placer(e)
	if _panneau:
		_decor.size = e
		_panneau.reset_size()
		_panneau.position = Vector2(e.x - _panneau.size.x - 8, (e.y - _panneau.size.y) / 2).round()
		_scene.position = Vector2(_panneau.position.x / 2, _sol()).round()
		_decor.queue_redraw()
		_herbe.queue_redraw()
		_tourner.position = (_scene.position + Vector2(44, -_tourner.size.y)).round()
		if _croix:
			_croix.position = (_panneau.position + Vector2(_panneau.size.x - 21, -5)).max(Vector2(2, 2))


## Un décor de la cinématique derrière le personnage (Axel, 24/12), qui reste debout au même endroit du
## paysage quelle que soit la taille de l'écran : data/apparence.json « decor », « pieds » en pixels de l'image.
func _cadre_decor() -> Rect2:
	var d: Dictionary = _reg["decor"]
	var image := _peint.get_size() * Donnees.ECHELLE_ART
	# un nombre entier de vrais pixels d'écran par pixel peint, le plus petit qui couvre l'écran
	var par_unite := maxf(0.01, get_viewport().get_final_transform().get_scale().x * Donnees.ECHELLE_ART)
	var e := _decor.size
	var k := ceilf(maxf(e.x / image.x, e.y / image.y) * par_unite) / par_unite
	var coin := _scene.position - Vector2(d["pieds"][0], d["pieds"][1]) * k
	coin = coin.clamp(e - image * k, Vector2.ZERO)
	return Rect2((coin * par_unite).round() / par_unite, image * k)


func _dessiner_decor() -> void:
	_decor.draw_texture_rect(_peint, _cadre_decor(), false)


## L'herbe du décor, repeinte devant les pieds : la même découpe que dans la scène de la cinématique.
func _dessiner_herbe() -> void:
	var cadre := _cadre_decor()
	var image := _peint.get_size() * Donnees.ECHELLE_ART
	for s in Donnees.cinematique["scenes"]:
		if s["id"] != _reg["decor"]["scene"]:
			continue
		for c in s["couches"]:
			if not c.has("decoupe"):
				continue
			var forme := PackedVector2Array()
			var dans := PackedVector2Array()
			for q in c["points"]:
				dans.append(Vector2(q[0], q[1]) / image)
				forme.append(cadre.position + Vector2(q[0], q[1]) / image * cadre.size)
			_herbe.draw_colored_polygon(forme, Color.WHITE, dans, _peint)


## Hauteur où l'on marche : l'herbe au bas du décor, devant la grotte.
func _sol() -> float:
	return _ecran().y - 20.0


func _dessiner_ombre() -> void:
	var c := Color(str(_reg["decor"]["gens"]["ombre"]))
	c.a = 0.45
	var k: float = _sprite.scale.x if _sprite else GRAND
	if _corps:                          # une ombre aux bords fondus
		for i in 6:
			_scene.draw_set_transform(Vector2(-4 * signf(_reg["decor"]["gens"]["source"][0]), -0.6) * k, 0.0, Vector2(1.4, 0.24))
			_scene.draw_circle(Vector2.ZERO, (6.0 + i) * k, Color(c, 0.13), true, -1.0, true)
		return
	# couchée du côté opposé au soleil
	_scene.draw_set_transform(Vector2(-4 * signf(_reg["decor"]["gens"]["source"][0]), -0.6) * k, 0.0, Vector2(1.4, 0.24))
	_scene.draw_circle(Vector2.ZERO, 10.0 * k, c)


func _creer_panneau() -> void:
	_panneau = PanelContainer.new()
	_racine.add_child(_panneau)
	var p := _panneau
	p.resized.connect(func(): hud._cuire_panneau(p))
	var boite := VBoxContainer.new()
	boite.add_theme_constant_override("separation", 3)
	_panneau.add_child(boite)
	hud._titre(boite, ensemble.message("titre_lien") if ensemble else str(_reg["titre"]))
	if ensemble == null:
		_creer_modes(boite)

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
	_nom.tooltip_text = Langue.t("Ton nom")
	_nom.add_theme_color_override("font_color", Donnees.couleur("sable_3"))
	_nom.add_theme_color_override("caret_color", Donnees.couleur("ciel_4"))
	var h: Dictionary = hud._habillage()
	if h.has("fenetre_bouton_presse"):
		var st: StyleBoxTexture = hud._cuir(h["fenetre_bouton_presse"], 3)
		st.set_texture_margin_all(4)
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
	_bouton_icone(rn, "ui/creation/osselets.png", Langue.t("Un autre nom"), func():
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
		if Portrait3D.possible():
			im = Portrait3D.compose(personne.merged({"silhouette": s["id"]}, true), Vector2(40, 32), 22.0, true)
			im.position = Vector2(5, 3)
		else:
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
	_bouton_icone(bas, "ui/creation/osselets.png", Langue.t("Au hasard"), func():
		personne = Apparence.au_hasard(_rng)
		for r in _reg["rangees"]:
			_touches[r["trait"]] = true
		_maj())
	_bouton_principal(bas, Langue.t("Rejoindre") if ensemble else str(_reg["commencer"]), commencer)


## Survie ou créatif (demande d'Axel, 23/12).
func _creer_modes(boite: Control) -> void:
	var rang := HBoxContainer.new()
	rang.alignment = BoxContainer.ALIGNMENT_CENTER
	rang.add_theme_constant_override("separation", 4)
	boite.add_child(rang)
	for m in Donnees.creatif["modes"]:
		var b := Button.new()
		b.text = m["nom"]
		b.icon = Donnees.texture(m["icone"])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(86, 26)
		b.pressed.connect(func():
			creatif = m["id"] == "creatif"
			_maj_modes())
		rang.add_child(b)
		_modes[m["id"]] = b
	_dit_mode = hud._centrer(hud._ligne(boite, "", "ciel_4", 180))
	_dit_mode.autowrap_mode = TextServer.AUTOWRAP_OFF
	_dit_mode.add_theme_font_size_override("font_size", 8)
	_maj_modes()


func _maj_modes() -> void:
	for m in Donnees.creatif["modes"]:
		var choisi_: bool = creatif == (m["id"] == "creatif")
		_modes[m["id"]].self_modulate = Color(1.35, 1.25, 1.05) if choisi_ else Color(0.7, 0.68, 0.68)
		if choisi_:
			var prise := FileAccess.file_exists(Etat.fichier_du_mode(creatif))
			_dit_mode.text = Creatif.texte("remplace") % Langue.bas(str(m["nom"])) if prise else str(m["dit"])
			_dit_mode.add_theme_color_override("font_color", Donnees.couleur("ocre_rouge_4" if prise else "ciel_4"))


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
	_tourner = _bouton_icone(_racine, "ui/creation/tourner.png", Langue.t("Tourner"), func():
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
	_croix.tooltip_text = Langue.t("Revenir à la partie")
	_croix.pressed.connect(renoncer)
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
	if Donnees.lisse:
		return _galet_lisse(teintes, choisi)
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


## Le même galet en rond parfait, bombé, éclairé d'en haut à gauche (version 3D).
func _galet_lisse(teintes: Array, choisi: bool) -> Texture2D:
	const N := 72
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var bord := Donnees.couleur("nuit_1")
	var os := Donnees.couleur("sable_3")
	for y in N:
		for x in N:
			var p := Vector2(x + 0.5, y + 0.5) - Vector2(N, N) / 2.0
			var r := p.length()
			var q := p / 24.0
			var jour := clampf(0.5 - (q.x * 0.5 + q.y * 0.65) * 0.75, 0.0, 1.0)
			var c: Color = teintes[0].lerp(teintes[1], smoothstep(0.0, 0.5, jour)).lerp(teintes[2], smoothstep(0.62, 1.0, jour) * 0.8)
			c = c.lerp(Color.WHITE, 0.45 * (1.0 - smoothstep(2.0, 6.5, (p - Vector2(-8, -10)).length())))
			c = c.lerp(bord, smoothstep(23.0, 25.0, r))
			if choisi:
				c = c.lerp(os, smoothstep(27.0, 28.5, r)).lerp(bord, smoothstep(31.5, 33.0, r))
			c.a = 1.0 - smoothstep(34.0, 35.5, r) if choisi else 1.0 - smoothstep(26.5, 28.0, r)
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
	if _nom != null and _nom.text != personne["nom"]:
		_nom.text = personne["nom"]
	for id in _portraits:
		var p := personne.duplicate()
		p["silhouette"] = id
		if not _touches.has("cheveux"):
			p["cheveux"] = Apparence.silhouette(id)["defaut"]["cheveux"]
		if _portraits[id]["image"] is Portrait3D:
			_portraits[id]["image"].recomposer(p, 22.0)
		else:
			_portraits[id]["image"].material = Apparence.materiau(int(Apparence.silhouette(id)["variante"]), p)
		_portraits[id]["bouton"].self_modulate = Color(1.35, 1.25, 1.05) if id == personne["silhouette"] else Color(0.7, 0.68, 0.68)
	for t in _pastilles:
		for id in _pastilles[t]:
			var b: TextureButton = _pastilles[t][id]
			b.texture_normal = _galet(b.get_meta("teintes"), id == personne[t])
	_poser_sprite(GRAND)
	_poser_vue()


const ANGLES := [10.0, 76.0, 188.0, -76.0]        # les mêmes vues que VUES, en 3D


func _poser_sprite(taille: float) -> void:
	if Portrait3D.possible():
		if _corps == null:
			_corps = Portrait3D.compose(personne, Vector2(100, 110), ANGLES[_vue], false, Vector3(-40, 42, 0))
			_corps.position = Vector2(-50, -105)
			_scene.add_child(_corps)
			_scene.queue_redraw()
		else:
			_corps.recomposer(personne, ANGLES[_vue])
		return
	if _sprite:
		_sprite.queue_free()
	_sprite = Apparence.sprite(personne)
	_sprite.scale = Vector2(taille, taille)
	var gens: Dictionary = _reg["decor"]["gens"]
	ScriptCinematique.fondre(_sprite, gens, taille / Donnees.ECHELLE_ART)
	_sprite.material.set_shader_parameter("source", Vector2(gens["source"][0], gens["source"][1]).normalized())
	for cle in ["force", "face"]:
		_sprite.material.set_shader_parameter(cle, float(gens[cle]))
	_scene.add_child(_sprite)
	_scene.queue_redraw()


func _poser_vue() -> void:
	if _corps:
		_corps.tourner(ANGLES[_vue])
		return
	_sprite.flip_h = VUES[_vue][1]
	_sprite.material.set_shader_parameter("sens", -1.0 if _sprite.flip_h else 1.0)
	_sprite.play(FabriqueSprites.nom(_sprite, "idle", VUES[_vue][0]))


func commencer() -> void:
	if _fini or _panneau == null or _attend and ensemble.etat != "echec":
		return
	if ensemble == null and Suivi.a_demander():
		_demander_les_stats()
		return
	_fini = ensemble == null       # par un lien, l'écran reste : il dit où en est la liaison
	personne = Apparence.completer(personne)
	if personne["nom"] == "":
		personne["nom"] = Apparence.nom_au_hasard(_rng)
	Etat.garder_personnage(personne)
	Sons.interface("ouvrir")
	_attend = ensemble != null
	choisi.emit(personne)


## Une seule fois, avant la toute première partie : le joueur accepte-t-il d'envoyer où il en est (Suivi) ?
## Deux réponses de même taille, aucune d'avance ; la partie part ensuite dans les deux cas.
func _demander_les_stats() -> void:
	_panneau.queue_free()
	_nom = null
	_portraits.clear()
	_pastilles.clear()
	_modes.clear()
	_tourner.visible = false
	if _croix:
		_croix.visible = false
	_panneau = PanelContainer.new()
	_racine.add_child(_panneau)
	var p := _panneau
	p.resized.connect(func(): hud._cuire_panneau(p))
	var boite := VBoxContainer.new()
	boite.add_theme_constant_override("separation", 6)
	p.add_child(boite)
	hud._titre(boite, Suivi.texte("titre"))
	hud._centrer(hud._ligne(boite, Suivi.texte("question"), "ciel_4", 230))
	hud._centrer(hud._ligne(boite, Suivi.texte("promesse"), "sable_3", 230))
	var bas := HBoxContainer.new()
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	bas.add_theme_constant_override("separation", 8)
	boite.add_child(bas)
	for oui in [false, true]:
		var b := Button.new()
		b.name = "Oui" if oui else "Non"
		b.text = Suivi.texte("oui" if oui else "non")
		b.custom_minimum_size = Vector2(100, hud.au_doigt(26))
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			Suivi.repondre(oui)
			commencer())
		bas.add_child(b)
	_placer()
	await get_tree().process_frame
	if is_instance_valid(p):
		_placer()


func renoncer() -> void:
	if _fini or not annulable or _panneau == null or ensemble and ensemble.etat == "invite":
		return
	_fini = true
	annule.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if _fini or _panneau == null or not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_cancel") and annulable:
		get_viewport().set_input_as_handled()
		renoncer()
	elif event.is_action("ui_accept"):
		get_viewport().set_input_as_handled()
		commencer()


func _notification(what: int) -> void:
	# touche « retour » d'Android
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		renoncer()


# ------------------------------------------------------------------ chargement
## Le monde en est à part (0 à 1). À attendre : une image se dessine dès que le travail a pris sa part (souffle.gd).
func avancer(part: float) -> void:
	_recit.voulu = maxf(_recit.voulu, part)
	if Souffle.actif:
		if Souffle.trop():
			await Souffle.pause()
	else:
		await get_tree().process_frame


## Le monde est prêt : la cinématique peut proposer « Démarrer ».
func monde_pret() -> void:
	_recit.monde_pret()


func effacer() -> void:
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(_racine, "modulate:a", 0.0, 0.5)
	tw.tween_callback(queue_free)
