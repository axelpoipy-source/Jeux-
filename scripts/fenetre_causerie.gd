class_name FenetreCauserie
extends RefCounted
## Parler avec quelqu'un (Axel, 01/01/2027) : lui, vivant, son humeur et son caractère, ce qu'il répond, et les questions
## qu'on lui pose. Ouverte par hud.ouvrir_causerie ; ce qu'il pense : scripts/ame.gd, ses réponses : scripts/ames.gd.

const LARGE := 262.0
var hud: CanvasLayer
var fiche
var ames: Node
var _dit: Label
var _signe: TextureRect
var _humeur: TextureRect
var _portrait: Portrait3D = null


func _init(h: CanvasLayer, f) -> void:
	hud = h
	fiche = f
	ames = h.partie.monde.ames


func remplir(boite: Control) -> void:
	var a: Ame = fiche.ame
	boite.add_theme_constant_override("separation", 4)
	var metier: String = {"marchand": Langue.t("marchand")}.get(a.genre, "")
	hud._titre(boite, a.nom if metier == "" else "%s, %s" % [a.nom, metier])
	var haut := HBoxContainer.new()
	haut.alignment = BoxContainer.ALIGNMENT_CENTER
	haut.add_theme_constant_override("separation", 8)
	boite.add_child(haut)
	_montrer(haut)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = LARGE - 70.0
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 4)
	haut.add_child(col)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 5)
	col.add_child(r)
	_humeur = _image(r, str(Ame.conf()["humeurs"][a.visage()]), 20.0)
	_humeur.tooltip_text = Langue.t("Son humeur")
	_humeur.mouse_filter = Control.MOUSE_FILTER_PASS
	for t in a.traits:
		_plaque_mot(r, a.nom_trait(t))
	_parole(col, ames.accueil(fiche))
	_liens(col)
	_questions(boite)


## Lui, tel qu'il est dans le monde : en 3D quand le jeu s'y montre, sinon son dessin.
func _montrer(parent: Control) -> void:
	var fond := PanelContainer.new()
	fond.add_theme_stylebox_override("panel", Bulles.plaque(hud))
	parent.add_child(fond)
	var n: Node2D = fiche.n
	var cadre := Control.new()
	cadre.custom_minimum_size = Vector2(50, 76)
	cadre.clip_contents = true
	fond.add_child(cadre)
	if Portrait3D.possible():
		_portrait = Portrait3D.de(n, fiche.ame, Vector2(50, 76))
		cadre.add_child(_portrait)
		return
	var sp: AnimatedSprite2D = n.sprite if "sprite" in n and n.sprite != null else null
	if sp == null:
		return
	var t := TextureRect.new()
	t.material = sp.material
	var nom := FabriqueSprites.nom(sp, "idle", "face")
	t.texture = sp.sprite_frames.get_frame_texture(nom if sp.sprite_frames.has_animation(nom) else sp.animation, 0)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size = Vector2(96, 96)
	t.position = Vector2(-23, -20)
	cadre.add_child(t)


func _image(parent: Control, chemin: String, cote: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Donnees.texture(chemin)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(cote, cote)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _plaque_mot(parent: Control, mot: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Bulles.plaque(hud))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(p)
	_sombre(p, mot, 8)


func _sombre(parent: Control, mot: String, taille: int) -> Label:
	var l := Label.new()
	l.text = mot
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", Donnees.couleur("brun_1"))
	l.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	parent.add_child(l)
	return l


## Ce qu'il dit, sur sa plaque ; elle garde sa taille pour que rien ne saute d'une réponse à l'autre.
func _parole(parent: Control, texte: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Bulles.plaque(hud))
	p.custom_minimum_size = Vector2(LARGE - 70.0, 52)
	parent.add_child(p)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 5)
	p.add_child(r)
	_signe = _image(r, str(Ame.conf()["humeurs"][fiche.ame.visage()]), 16.0)
	_signe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dit = _sombre(r, texte, 9)
	_dit.name = "Dit"
	_dit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dit.add_theme_constant_override("line_spacing", -2)
	_ecrire(texte)


func _ecrire(texte: String) -> void:
	_dit.text = texte
	_dit.visible_ratio = 0.0
	var tw := _dit.create_tween()
	tw.tween_property(_dit, "visible_ratio", 1.0, clampf(texte.length() * 0.018, 0.25, 1.2))


## Qui il aime, qui il évite : un cœur ou une grimace, et un nom.
func _liens(parent: Control) -> void:
	var a: Ame = fiche.ame
	var r := HBoxContainer.new()
	r.name = "Liens"
	r.add_theme_constant_override("separation", 5)
	parent.add_child(r)
	var l := []
	if a.proche() != "":
		l.append(["ui/coeur.png", a.proche(), Donnees.phrase(Langue.t("Proche de %s"), a.proche())])
	if a.proche([], true) != "":
		l.append([str(Ame.conf()["humeurs"][1]), a.proche([], true), Donnees.phrase(Langue.t("En froid avec %s"), a.proche([], true))])
	l.append(["ui/tribu.png", Langue.t("Te connaît bien") if a.lien_joueur() > 12.0 else Langue.t("Ne te connaît pas encore"), ""])
	if a.genre == "membre":
		l.pop_back()
	for x in l:
		_image(r, x[0], 12.0)
		var m: Label = hud._ligne(r, x[1], "ciel_3", 0)
		m.autowrap_mode = TextServer.AUTOWRAP_OFF
		m.add_theme_font_size_override("font_size", 8)
		m.tooltip_text = x[2]
		m.mouse_filter = Control.MOUSE_FILTER_PASS if x[2] != "" else Control.MOUSE_FILTER_IGNORE


func _questions(boite: Control) -> void:
	var g := GridContainer.new()
	g.name = "Questions"
	g.columns = 2
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 4)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	boite.add_child(g)
	for q in Ame.conf()["parler"]["questions"]:
		var id := str(q["id"])
		var b := _bouton(g, id, str(q["icone"]), str(q["texte"]), func(): _demander(id))
		if id == "offrir":
			b.disabled = ames.a_offrir() == ""
			hud.expliquer(b, func(): return Langue.t("Tu n'as rien à lui offrir"))
	var n: Node2D = fiche.n
	var d: Dictionary = hud.partie.action_de(n)
	if not d.is_empty():
		_bouton(g, "action", d["icone"], d["texte"], func():
			hud.fermer_panneau()
			d["faire"].call())


func _bouton(parent: Control, nom: String, icone: String, texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = nom
	b.icon = Donnees.texture(icone)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 15)
	b.add_theme_font_size_override("font_size", 8)
	b.text = texte
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(LARGE / 2.0 - 3.0, hud.pour_agrandir(22))
	b.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _demander(id: String) -> void:
	var r: Dictionary = ames.offrir(fiche) if id == "offrir" else ames.repondre(fiche, id)
	if r.is_empty() or not is_instance_valid(_dit):
		return
	_ecrire(str(r["texte"]))
	_signe.texture = Donnees.texture(str(r["icone"]))
	_humeur.texture = Donnees.texture(str(Ame.conf()["humeurs"][fiche.ame.visage()]))
	hud.rebondir(_signe)
	if _portrait != null:
		_portrait.mimer(str(r["mimique"]))
	if id == "offrir":
		var b: Button = _dit.get_tree().root.find_child("offrir", true, false)
		if b != null:
			b.disabled = ames.a_offrir() == ""
