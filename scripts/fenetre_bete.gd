class_name FenetreBete
extends RefCounted
## Fenêtre d'une bête d'élevage (Axel, 24/12) : son portrait, comment elle va en images, et ce qu'on peut faire
## d'elle. Ouverte par hud._remplir ; règles dans scripts/elevage.gd, mots et réglages dans data/elevage.json.

const LARGEUR := 210.0

var hud: CanvasLayer
var bete: Node


func _init(h: CanvasLayer, o: Node) -> void:
	hud = h
	bete = o


func remplir(boite: Control) -> void:
	var e: Dictionary = bete.etat
	boite.add_theme_constant_override("separation", 5)
	var nom: String = bete.nom_affiche()
	hud._titre(boite, nom.left(1).to_upper() + nom.substr(1))
	var haut := HBoxContainer.new()
	haut.alignment = BoxContainer.ALIGNMENT_CENTER
	haut.add_theme_constant_override("separation", 10)
	boite.add_child(haut)
	_portrait(hud._vignette(haut))
	var col := VBoxContainer.new()
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 4)
	haut.add_child(col)
	for l in etats():
		_etat(col, l[0], l[1], l[2])
	_aime(col)
	var bas := HBoxContainer.new()
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	bas.add_theme_constant_override("separation", 6)
	boite.add_child(bas)
	if int(e["suit"]) == Etat.meneur:
		_bouton(bas, "Rester", "ui/icone_barriere.png", "rester")
	else:
		_bouton(bas, "Suivre", "ui/icone_mener.png", "suivre")
	if bete.def["elevage"].has("toison") and not e["petit"]:
		var t := _bouton(bas, "Tondre", Donnees.icone_ressource(str(bete.def["elevage"]["toison"].keys()[0])), "tondre")
		t.disabled = not Elevage.tonte_possible(bete)
		hud.expliquer(t, func(): return Elevage.texte("pas_de_laine"))
	if bete.def["elevage"].has("lait") and e["femelle"] and not e["petit"] and Technologies.est_debloque("traire"):
		var b := _bouton(bas, "Traire", Donnees.icone_ressource(str(bete.donne().keys()[0])), "traire")
		b.disabled = not Elevage.traite_possible(bete)
		hud.expliquer(b, func(): return Elevage.texte("pas_de_lait"))
	if Elevage.confiable(bete):
		_bouton(bas, "Confier", Donnees.icone_ressource(str(bete.def["elevage"]["confier"]["donne"].keys()[0])), "confier")
	if bete.def["elevage"].has("butin"):
		_abattre(bas)


## Comment elle va, le plus pressant d'abord : [icône, phrase, encre].
func etats() -> Array:
	var e: Dictionary = bete.etat
	var res := []
	if int(e["faim"]) > 0:
		res.append(["ui/besoin_nourriture.png", Elevage.texte("faim"), "fruit_2"])
	if int(e["suit"]) >= 0:
		res.append(["ui/icone_mener.png", Elevage.texte("suit"), "ciel_4"])
	elif bete.en_enclos():
		res.append(["ui/icone_barriere.png", Elevage.texte("enclos"), "ciel_4"])
	elif Elevage.libre(bete):
		res.append(["ui/coeur.png", Elevage.texte("libre"), "ciel_4"])
	else:
		res.append(["ui/icone_barriere.png", Elevage.texte("sans_enclos"), "fruit_2"])
	if e["petit"]:
		res.append(["ui/coeur.png", Elevage.texte("petit"), "ciel_3"])
	elif bete.en_enclos() and e["femelle"]:
		var z := Elevage.enclos(bete.carte, bete.position)
		var avec := Elevage.betes(bete.carte).filter(func(b): return Elevage.memes_barrieres(z, b.position))
		if not Elevage.a_un_male(bete, avec):
			res.append(["ui/coeur.png", Elevage.texte("seule"), "ciel_3"])
		elif not Elevage.assez_de_place(z, avec.size() + 1):
			res.append(["ui/coeur.png", Elevage.texte("serre"), "fruit_2"])
		elif int(e["porte"]) > 0:
			res.append(["ui/coeur.png", Elevage.texte("porte"), "ciel_4"])
	return res


func _portrait(fond: TextureRect) -> void:
	var t := TextureRect.new()
	t.texture = Donnees.photo(str(bete.def["id"]), 44, 44)
	if t.texture == null:
		t.texture = image_de(bete.def["sprite"])
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	fond.add_child(t)


## Une bête de profil, sans le vide de sa case : elle remplit la vignette.
static func image_de(sp: Dictionary) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = Donnees.texture(sp["feuille"])
	var img: Image = Donnees.image_art(sp["feuille"]).get_region(Rect2i(0, 0, int(sp["cadre"][0]) * Donnees.ECHELLE_ART, int(sp["cadre"][1]) * Donnees.ECHELLE_ART))
	at.region = Rect2(Rect2(img.get_used_rect()).position / Donnees.ECHELLE_ART, Rect2(img.get_used_rect()).size / Donnees.ECHELLE_ART)
	return at


func _etat(parent: Control, icone: String, mots: String, encre: String) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 5)
	parent.add_child(r)
	_image(r, icone, 16.0)
	hud._ligne(r, mots, encre, LARGEUR - 21.0).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Ce qu'elle aime, en images : on touche une image pour savoir où en trouver.
func _aime(parent: Control) -> void:
	var r := HBoxContainer.new()
	r.name = "Aime"
	r.add_theme_constant_override("separation", 3)
	parent.add_child(r)
	hud._ligne(r, Elevage.texte("aime"), "ciel_3", 0).autowrap_mode = TextServer.AUTOWRAP_OFF
	for id in Elevage.conf("especes")[bete.def["elevage"]["de"]]["aime"]:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.icon = Donnees.texture(Donnees.icone_ressource(str(id)))
		b.tooltip_text = Donnees.nom_ressource(str(id))
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 16)
		for e in ["normal", "hover", "pressed", "focus"]:      # sans les marges du thème, l'image prend sa case
			b.add_theme_stylebox_override(e, StyleBoxEmpty.new())
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2.ONE * hud.pour_agrandir(22)
		b.pressed.connect(func(): hud.ouvrir_ressource(str(id)))
		r.add_child(b)


func _image(parent: Control, chemin: String, cote: float) -> void:
	var t := TextureRect.new()
	t.texture = Donnees.texture(chemin)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(cote, cote)
	parent.add_child(t)


func _bouton(parent: Control, nom: String, icone: String, geste: String) -> Button:
	var b := Button.new()
	b.name = nom
	b.icon = Donnees.texture(icone)
	b.text = Elevage.texte(geste)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(62, 26)
	b.pressed.connect(func(): _faire(geste))
	parent.add_child(b)
	return b


## Abattre se confirme d'un second toucher sur le même bouton.
func _abattre(parent: Control) -> void:
	var b := Button.new()
	b.name = "Abattre"
	b.icon = Donnees.texture(Donnees.icone_ressource("viande_crue"))
	b.text = Elevage.texte("abattre")
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(62, 26)
	b.pressed.connect(func():
		if b.has_meta("sur"):
			_faire("abattre")
			return
		b.set_meta("sur", true)
		b.text = Elevage.texte("sur")
		b.add_theme_color_override("font_color", hud._encre("fruit_2"))
		hud.rebondir(b))
	parent.add_child(b)


func _faire(geste: String) -> void:
	var o := bete
	hud.fermer_panneau()
	if is_instance_valid(o):
		Elevage.faire(o, geste, Etat.meneur)
