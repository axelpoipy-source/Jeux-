class_name FenetreVoisins
extends RefCounted
## Fenêtre des voisins de la cité (data/diplomatie.json) : la liste de ceux qu'on connaît, puis pour chacun
## son humeur, ce qui nous lie et ce qu'on peut faire ; avant une campagne, les forces en présence.
## Ouverte par hud._remplir avec un argument : null (la liste), {"v": clé}, {"v": clé, "campagne": id} ou
## {"v": clé, "page": "caravane"} (scripts/fenetre_caravane.gd).
## La logique est dans scripts/diplomatie.gd.

const LARGEUR := 312.0

var hud: CanvasLayer
var diplo: Node
var v: Dictionary


func _init(h: CanvasLayer) -> void:
	hud = h
	diplo = h.partie.monde.cite.diplomatie
	v = Donnees.diplomatie["voir"]


func remplir(boite: Control, arg) -> void:
	boite.add_theme_constant_override("separation", 4)
	if arg is Dictionary and arg.get("page", "") == "armee":
		FenetreArmee.new(hud).montrer(boite, arg)
	elif arg is Dictionary and not diplo.voisin(str(arg.get("v", ""))).is_empty():
		if arg.has("page"):
			FenetreCaravane.new(hud).preparer(boite, arg)
		elif arg.has("campagne"):
			_campagne(boite, str(arg["v"]), str(arg["campagne"]), str(arg.get("par", "")))
		else:
			_un_voisin(boite, str(arg["v"]))
	else:
		_liste(boite)


func _aller(arg) -> void:
	hud._panneau_arg = arg
	hud._remplir(arg)


# ------------------------------------------------------------------ morceaux communs
func _rangee(boite: Control, large := LARGEUR) -> HBoxContainer:
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 6)
	l.custom_minimum_size.x = large
	boite.add_child(l)
	return l


func _image(boite: Control, chemin: String, cote: float, aide := "") -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = Donnees.texture(chemin)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(cote, cote)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.tooltip_text = aide
	boite.add_child(ic)
	return ic


func _mots(boite: Control, haut: String, bas: String, large: float) -> void:
	var mots := VBoxContainer.new()
	mots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mots.add_theme_constant_override("separation", -2)
	boite.add_child(mots)
	hud._ligne(mots, haut, "ciel_4", large).autowrap_mode = TextServer.AUTOWRAP_OFF
	if bas != "":
		_petit(hud._ligne(mots, bas, "ciel_3", large))


## Quelques mots sur une seule ligne. hud._ligne sans largeur se replierait lettre à lettre le temps d'une image,
## et la fenêtre, mesurée à ce moment-là, deviendrait géante.
func _mot(boite: Control, texte: String, couleur := "ciel_4") -> Label:
	var l := Label.new()
	l.text = texte
	l.add_theme_color_override("font_color", hud._encre(couleur))
	boite.add_child(l)
	return l


func _petit(l: Label) -> Label:
	l.add_theme_font_size_override("font_size", 8)
	return l


func _bouton(boite: Control, texte: String, large: float, action: Callable, actif := true) -> Button:
	var b: Button = hud._bouton(boite, texte, action, actif)
	b.custom_minimum_size = Vector2(large, 26)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	return b


func _laisser_passer(c: Control) -> void:
	for x in c.find_children("*", "Control", true, false):
		x.mouse_filter = Control.MOUSE_FILTER_IGNORE


## La fenêtre se refait quand quelque chose arrive pendant qu'on la lit (à plusieurs, le temps court).
func _se_refaire(boite: Control) -> void:
	var refaire := func():
		if is_instance_valid(boite) and hud._panneau_nom == "voisins":
			hud._remplir(hud._panneau_arg)
	diplo.change.connect(refaire, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	boite.tree_exiting.connect(func():
		if diplo.change.is_connected(refaire):
			diplo.change.disconnect(refaire))


static func blason(x: Dictionary, petit := false) -> String:
	return petite("ui/voisins/blason_%d.png" % int(x["blason"]), petit)


## La même image dessinée pour une petite place (outils/assets_voisins.py) : une grande, réduite, perdrait ses traits.
static func petite(chemin: String, oui := true) -> String:
	var p := chemin.replace(".png", "_petit.png")
	return p if oui and ResourceLoader.exists("res://assets/" + p) else chemin


func _liens(boite: Control, x: Dictionary) -> void:
	for id in ["commerce", "alliance", "vassal", "guerre"]:
		if x[id]:
			_image(boite, "ui/voisins/%s_petit.png" % {"vassal": "tribut"}.get(id, id), 16.0, str(v[id]))


# ------------------------------------------------------------------ habillage de l'intérieur
## Le décor peint d'un voisin (data/diplomatie.json, « tableaux ») dans un cadre aux couleurs de l'âge. Rend
## l'image, sur laquelle on pose le reste.
func _tableau(boite: Control, x: Dictionary, taille: Vector2, coin := "coin") -> TextureRect:
	if x.has("tableau"):                   # un décor donné d'avance (un danger)
		return _decor(boite, x["tableau"], taille, coin)
	var choix: Array = Donnees.diplomatie["tableaux"].get(x["stade"], Donnees.diplomatie["tableaux"]["village"])
	return _decor(boite, choix[int(x["blason"]) % choix.size()], taille, coin)


func _decor(boite: Control, d: Dictionary, taille: Vector2, coin := "coin") -> TextureRect:
	var vue := AtlasTexture.new()
	vue.atlas = Donnees.texture(str(d["image"]))
	# la texture compte en unités : deux pixels d'art par unité
	vue.region = Rect2(Vector2(d[coin][0], d[coin][1]) / float(Donnees.ECHELLE_ART), taille)
	if coin == "coin":
		vue.region.position.y += roundf((84.0 - taille.y) * 0.6)      # un bandeau bas montre les toits plutôt que le ciel
	return _encadrer(boite, vue)


## N'importe quelle image dans le cadre de l'âge, à trois filets.
func _encadrer(boite: Control, vue: Texture2D) -> TextureRect:
	var h: Dictionary = hud._habillage()
	var parent := boite
	for teinte in [h.get("trait_ombre", "brun_1"), h.get("trait", "terre_4"), h.get("trait_ombre", "brun_1")]:
		var filet := StyleBoxFlat.new()
		filet.bg_color = Donnees.couleur(str(teinte))
		filet.set_content_margin_all(1)
		var cadre := PanelContainer.new()
		cadre.add_theme_stylebox_override("panel", filet)
		cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cadre.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		parent.add_child(cadre)
		parent = cadre
	var image := TextureRect.new()
	image.texture = vue
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image


## Une page s'ouvre sur le décor du voisin, son nom écrit dessus ; « bandeau » : la hauteur de la bande sombre
## du bas, où se lisent les détails (rendue, avec ses marges).
func _enseigne(boite: Control, x: Dictionary, titre: String, haut: float, bandeau := 0.0) -> Control:
	return _titrer(_tableau(boite, x, Vector2(LARGEUR - 6.0, haut)), titre, haut, bandeau)


## La même, sur une image à nous : le port vu du large.
func _bandeau(boite: Control, chemin: String, titre: String, haut: float, bandeau := 0.0) -> Control:
	return _titrer(_encadrer(boite, Donnees.texture(chemin)), titre, haut, bandeau)


func _titrer(image: TextureRect, titre: String, haut: float, bandeau: float) -> Control:
	image.name = "Enseigne"
	var h: Dictionary = hud._habillage()
	var mot := Label.new()
	mot.text = titre
	mot.add_theme_font_size_override("font_size", 16)
	mot.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	mot.add_theme_color_override("font_outline_color", Donnees.couleur(str(h.get("ombre_texte", "brun_1"))))
	mot.add_theme_constant_override("outline_size", 5)
	mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mot.set_anchors_preset(Control.PRESET_TOP_WIDE)
	mot.offset_top = minf(3.0, roundf((haut - 23.0) / 2.0))
	image.add_child(mot)
	if bandeau <= 0.0:
		return image
	var bas := ColorRect.new()
	bas.color = Color(Donnees.couleur("nuit_1"), 0.8)
	bas.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bas.offset_top = -bandeau
	bas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.add_child(bas)
	var filet := ColorRect.new()
	filet.color = Donnees.couleur(str(h.get("trait", "terre_4")))
	filet.set_anchors_preset(Control.PRESET_TOP_WIDE)
	filet.offset_bottom = 1
	bas.add_child(filet)
	return bas


## La plaque claire de l'âge (branches.json, « fenetre_socle »), où une marchandise ou un geste se détache.
func _plaque(choisie := false) -> StyleBoxTexture:
	var h: Dictionary = hud._habillage()
	var s := StyleBoxTexture.new()
	s.texture = Donnees.texture(str(h.get("fenetre_socle_choisi" if choisie else "fenetre_socle", "ui/voisins/socle_bronze.png")))
	s.set_texture_margin_all(6)
	s.set_content_margin_all(2)
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return s


## Une image posée sur sa plaque.
func _pose(boite: Control, chemin: String, cote: float, aide := "") -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _plaque())
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boite.add_child(p)
	_image(p, chemin, cote, aide)
	return p


## Un mot écrit sur une plaque claire : encre sombre, sans ombre.
func _a_l_encre(l: Label) -> Label:
	l.add_theme_color_override("font_color", Donnees.couleur("brun_1"))
	l.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	return l


static func icone(id: String) -> String:
	return "ui/vivres.png" if id == "vivres" else Donnees.icone_ressource(id)


static func _nom(id: String) -> String:
	return "vivres" if id == "vivres" else Donnees.nom_ressource(id)


## Le prix, deux matières par rang ; ce qui manque se voit en rouge et se touche (comment l'obtenir).
func _cout(boite: Control, cout: Dictionary) -> void:
	if Etat.creatif:
		return
	var grille := GridContainer.new()
	grille.columns = 2
	grille.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grille.add_theme_constant_override("h_separation", 6)
	grille.add_theme_constant_override("v_separation", 0)
	boite.add_child(grille)
	for id in cout:
		var manque: bool = diplo.cite.perils.a_de_quoi(id) < int(cout[id])
		var r: HBoxContainer = hud._rangee_ressources(grille, {id: cout[id]}, "fruit_1" if manque else "brun_1", manque)
		for l in r.find_children("*", "Label", true, false):
			l.add_theme_font_size_override("font_size", 8)
			l.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)


## Ce qui part contre ce qui vient : {"emporte", "n", "rapporte", "m"}.
func _troc(boite: Control, m: Dictionary) -> void:
	var plaque := PanelContainer.new()
	plaque.name = "Troc"
	plaque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var fond := _plaque()
	fond.content_margin_left = 6
	fond.content_margin_right = 8
	plaque.add_theme_stylebox_override("panel", fond)
	boite.add_child(plaque)
	var troc := _rangee(plaque, 0.0)
	for k in [["emporte", "n"], ["rapporte", "m"]]:
		if k[1] == "m":
			_image(troc, "ui/voisins/troc.png", 24.0)
		_image(troc, icone(m[k[0]]), 24.0, _nom(m[k[0]]))
		_a_l_encre(_mot(troc, str(int(m[k[1]])))).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _genre(x: Dictionary) -> String:
	return str(Donnees.diplomatie["genre"].get(x["stade"], ""))


## Nos soldats, en une ligne : combien, et ce qui manque pour en avoir.
func _nos_soldats(boite: Control) -> void:
	var l := _rangee(boite)
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	_image(l, "ui/voisins/soldat.png", 16.0)
	var texte := str(v["soldats"]) % [diplo.soldats(), diplo.places_de_soldats()]
	if not diplo._maitrisee("armee"):
		texte = str(v["sans_savoir"])
	elif diplo.places_de_soldats() == 0:
		texte = str(v["sans_caserne"])
	elif not diplo.campagne().is_empty():
		texte += " · " + str(v["dehors"]) % int(diplo.campagne()["n"])
	var mot: Label = _petit(_mot(l, texte, "sable_3"))
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if diplo.soldats() > 0:                    # ce que portent les soldats (scripts/fenetre_armee.gd)
		_bouton(l, str(Donnees.armee["textes"]["titre"]), 60, func(): _aller({"page": "armee"})).name = "Armee"


# ------------------------------------------------------------------ la liste
func _liste(boite: Control) -> void:
	hud._titre(boite, str(v["titre"]))
	_nos_soldats(boite)
	var cles: Array = diplo.voisins().keys()
	if cles.is_empty():
		hud._ligne(boite, str(v["aucun"]), "ciel_3", LARGEUR)
	else:
		var d: Dictionary = diplo.demande()
		cles.sort_custom(func(a, b):
			if a == d.get("v", "") or b == d.get("v", ""):
				return a == d.get("v", "")
			return diplo.duree_vers(diplo.voisin(a)) < diplo.duree_vers(diplo.voisin(b)))
		var defile := Defile.new()
		defile.name = "Liste"
		var liste := VBoxContainer.new()
		liste.add_theme_constant_override("separation", 3)
		defile.add_child(liste)
		boite.add_child(defile)
		for cle in cles:
			_carte(liste, cle)
		defile.custom_minimum_size = Vector2(LARGEUR + 8.0, minf(cles.size() * 45.0, hud.place_fenetre().y - 128.0))
	if hud.partie.gouverne():
		var pied := HBoxContainer.new()
		pied.alignment = BoxContainer.ALIGNMENT_CENTER
		boite.add_child(pied)
		_bouton(pied, str(v["expeditions"]), 100, func(): hud.basculer("expeditions"))


func _carte(liste: Control, cle: String) -> void:
	var x: Dictionary = diplo.voisin(cle)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(LARGEUR, 42)
	b.set_meta("voisin", cle)
	b.pressed.connect(func(): _aller({"v": cle}))
	liste.add_child(b)
	var l := HBoxContainer.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 7
	l.offset_right = -8
	l.add_theme_constant_override("separation", 6)
	b.add_child(l)
	var vue := _tableau(l, x, Vector2(80, 30), "vignette")
	var ecu := _image(vue, blason(x, true), 28.0)
	ecu.position = Vector2(1, 1)
	_mots(l, str(x["nom"]), str(v["habitants"]) % [_genre(x), int(x["habitants"])], 110.0)
	var d: Dictionary = diplo.demande()
	if d.get("v", "") == cle:
		_image(l, petite(str(diplo.initiative(d["id"])["icone"])), 16.0)
		_image(l, "ui/plan_question.png", 16.0)
	_liens(l, x)
	_image(l, str(diplo.humeur(x)["icone"]), 24.0)
	_laisser_passer(l)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


# ------------------------------------------------------------------ un voisin
func _un_voisin(boite: Control, cle: String) -> void:
	var x: Dictionary = diplo.voisin(cle)
	var h: Dictionary = diplo.humeur(x)
	var bas := _enseigne(boite, x, str(x["nom"]), 76.0 if diplo.demande().get("v", "") == cle else 84.0, 42.0)
	_image(bas, blason(x), 40.0).position = Vector2(6, -14)
	var mots := VBoxContainer.new()
	mots.position = Vector2(52, 2)
	mots.add_theme_constant_override("separation", -2)
	bas.add_child(mots)
	var haut: Label = hud._ligne(mots, "%s %s" % [_genre(x), str(Donnees.diplomatie["gouvernement"].get(x["stade"], ""))], "ciel_4", 170)
	haut.autowrap_mode = TextServer.AUTOWRAP_OFF
	haut.add_theme_font_size_override("font_size", 9)
	_petit(hud._ligne(mots, str(diplo.temperament(x)["nom"]), "ciel_3", 170))
	var compte := _rangee(mots, 170.0)
	compte.add_theme_constant_override("separation", 3)
	for paire in [["ui/icone_logement.png", str(int(x["habitants"]))], ["ui/voisins/soldat.png", str(diplo.guerriers(x))],
			[Donnees.icone_ressource(str(x["specialite"])), "%d / j" % int(x["specialite_n"])]]:
		_image(compte, paire[0], 16.0 if "soldat" in paire[0] else 12.0)
		var mot: Label = _petit(_mot(compte, paire[1] + "  ", "ciel_4"))
		mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_humeur(bas, x, h)
	var route: Array = diplo.etat()["envois"].filter(func(e): return e["v"] == cle)
	for e in route:
		_en_route(boite, e)
	var d: Dictionary = diplo.demande()
	if d.get("v", "") == cle:
		_demande(boite)
	else:
		var grille := GridContainer.new()
		grille.columns = 2
		grille.add_theme_constant_override("h_separation", 4)
		grille.add_theme_constant_override("v_separation", 3)
		var defile := Defile.new()              # six gestes ne tiennent pas en hauteur sur un écran de PC
		defile.add_child(grille)
		boite.add_child(defile)
		var gestes: Array = diplo.actions(x)
		for a in gestes:
			_geste(grille, cle, a)
		var haut_max: float = hud.place_fenetre().y - 172.0 - 20.0 * route.size()
		defile.custom_minimum_size = Vector2(LARGEUR + 8.0, minf(ceilf(gestes.size() / 2.0) * 41.0, haut_max))
	var pied := HBoxContainer.new()
	pied.alignment = BoxContainer.ALIGNMENT_CENTER
	pied.add_theme_constant_override("separation", 6)
	boite.add_child(pied)
	_bouton(pied, str(v["retour_liste"]), 80, func(): _aller(null))
	_se_refaire(boite)


## L'humeur : son visage, son nom, et une jauge de la guerre à l'amitié.
func _humeur(boite: Control, x: Dictionary, h: Dictionary) -> void:
	_image(boite, str(h["icone"]), 24.0).position = Vector2(LARGEUR - 6.0 - 53.0, -12)
	var haut := HBoxContainer.new()
	haut.position = Vector2(LARGEUR - 6.0 - 80.0 - 58.0, 23)
	haut.custom_minimum_size = Vector2(54, 16)
	haut.alignment = BoxContainer.ALIGNMENT_END
	haut.add_theme_constant_override("separation", 2)
	boite.add_child(haut)
	_liens(haut, x)
	var mot: Label = _petit(hud._ligne(boite, str(v["guerre"]) if x["guerre"] else str(h["nom"]), "ciel_4", 78))
	mot.position = Vector2(LARGEUR - 6.0 - 80.0, 12)
	mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var jauge := Jauge.new((float(x["relation"]) + 100.0) / 200.0)
	jauge.position = Vector2(LARGEUR - 6.0 - 78.0, 27)
	boite.add_child(jauge)


func _en_route(boite: Control, e: Dictionary) -> void:
	var a: Dictionary = diplo.action(e["id"])
	var l := _rangee(boite)
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	_image(l, petite(str(a["icone"])), 16.0)
	var reste := float(e["d"]) - float(e["t"])
	if e["id"] == "caravane" or e.get("attend", false):
		_petit(_mot(l, _dit_caravane(e, reste), "sable_3"))
		return
	var texte := str(v["en_route"]) % [str(a["nom"]).to_lower(), ceili(reste)] if reste > 0.0 else str(v["retour" if e.has("n") else "retour_messager"]) % ceili(reste + float(e["d"]))
	_petit(_mot(l, texte, "sable_3"))


func _dit_caravane(e: Dictionary, reste: float) -> String:
	var t := func(cle: String) -> String: return diplo.caravanes.mot(Donnees.caravanes["textes"], cle, str(e.get("par", "route")))
	if e.get("attend", false):
		return t.call("attend")
	if e.get("vient", false):
		return t.call("vient") % ceili(reste) if reste > 0.0 else t.call("sejour" if float(e.get("halte", 0.0)) > 0.0 else "repart")
	return t.call("aller") % ceili(reste) if reste > 0.0 else t.call("retour") % ceili(reste + float(e["d"]))


## Par où passer : la route ou la mer si l'on a les deux, et ce qui barre le chemin. Un pont manquant se montre
## sur la carte. Rend le moyen retenu.
func _chemin(boite: Control, cle: String, par: String, arg: Dictionary, suite := "") -> String:
	var c: Node = diplo.caravanes
	var t: Dictionary = Donnees.caravanes["textes"]
	var moyens: Array = c.moyens(cle)
	if not par in moyens:
		var ouverts: Array = moyens.filter(func(m): return c.porteurs[m].refus(cle) == "")
		par = str(ouverts[0] if not ouverts.is_empty() else moyens[0])
	c.regarder(cle)
	var non: String = c.porteurs[par].refus(cle)
	var gues: Array = c.porteurs[par].itineraire(cle)["gues"]
	var l := _rangee(boite)
	l.name = "Chemin"
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	for m in moyens if moyens.size() > 1 else []:
		var decl: Dictionary = Donnees.caravanes["moyens"][m]
		var b := _bouton(l, "", 30, func(): _aller(arg.merged({"par": m}, true)))
		b.name = "Par_" + m
		b.toggle_mode = true
		b.button_pressed = m == par
		b.tooltip_text = str(decl["nom"])
		b.icon = Donnees.texture(str(decl["icone"]))
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not gues.is_empty():
		_image(l, "ui/voisins/pont_manque.png", 24.0)
	if non != "" or suite != "":
		var mot: Label = _petit(_mot(l, non if non != "" else suite, "sable_3" if non != "" else "ciel_4"))
		mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not gues.is_empty():
		_bouton(l, str(t["marquer"]), 70, func(): _marquer(gues)).name = "Marquer"
	return par


## Une croix sur la carte à chaque passage d'eau sans pont.
func _marquer(gues: Array) -> void:
	var atlas: RefCounted = hud.partie.monde.atlas
	for g in gues:
		if not atlas.epingles.values().any(func(e): return Vector2(e["x"], e["y"]).distance_to(g["p"]) < 60.0):
			atlas.epingler("croix", g["p"])
	hud.partie.monde.cite.prevenir(str(Donnees.caravanes["textes"]["marque" if gues.size() == 1 else "marques"]))


func _demande(boite: Control) -> void:
	var i: Dictionary = diplo.initiative(diplo.demande()["id"])
	var l := _rangee(boite)
	_pose(l, str(i["icone"]).replace("attaque.png", "attaque_petit.png"), 24.0)
	var q: Label = hud._ligne(l, diplo.question(), "ciel_4", LARGEUR - 40.0)
	q.add_theme_font_size_override("font_size", 10)
	var d: Dictionary = diplo.demande()
	if d["id"] == "marche":
		_troc(boite, {"emporte": d["prend"], "n": d["pn"], "rapporte": d["donne"], "m": d["dn"]})
	var b := HBoxContainer.new()
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_theme_constant_override("separation", 8)
	boite.add_child(b)
	var cle: String = diplo.demande()["v"]
	var oui := _bouton(b, str(v["accepter"]), 90, func(): diplo.agir(cle, "oui"), diplo.peut_accepter())
	if oui.disabled:
		hud.expliquer(oui, func(): return str(Donnees.diplomatie["refus"]["manque"]) % _nom(d["prend"]) if d["id"] == "marche" else str(Donnees.diplomatie["refus"]["vivres"]))
	_bouton(b, str(v["refuser"]), 90, func(): diplo.agir(cle, "non"))


func _geste(grille: Control, cle: String, a: Dictionary) -> void:
	var pourquoi: String = diplo.refus(cle, a["id"])
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2((LARGEUR - 4.0) / 2.0, 38)
	b.disabled = pourquoi != ""
	b.set_meta("geste", a["id"])
	grille.add_child(b)
	var l := HBoxContainer.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 5
	l.offset_right = -5
	l.add_theme_constant_override("separation", 5)
	b.add_child(l)
	_pose(l, str(a["icone"]), 24.0)
	var mots := VBoxContainer.new()
	mots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mots.add_theme_constant_override("separation", -2)
	l.add_child(mots)
	var nom: Label = hud._ligne(mots, str(a["nom"]), "ciel_4", 100)
	nom.autowrap_mode = TextServer.AUTOWRAP_OFF
	nom.add_theme_font_size_override("font_size", 9)
	var aide: Label = hud._ligne(mots, pourquoi if pourquoi != "" else str(a["aide"]), "sable_3" if pourquoi != "" else "ciel_3", 100)
	aide.add_theme_font_size_override("font_size", 7)
	aide.add_theme_constant_override("line_spacing", -4)
	_laisser_passer(l)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if pourquoi != "":
		l.modulate.a = 0.85
		hud.expliquer(b, func(): return pourquoi)
	b.pressed.connect(func():
		if a.get("campagne", false):
			_aller({"v": cle, "campagne": a["id"]})
		elif a.get("page", false):
			_aller({"v": cle, "page": a["id"]})
		elif diplo.agir(cle, a["id"]):
			Sons.interface("ouvrir"))


# ------------------------------------------------------------------ avant une campagne
func _campagne(boite: Control, cle: String, id: String, par: String) -> void:
	var x: Dictionary = diplo.voisin(cle)
	var a: Dictionary = diplo.action(id)
	var image := _enseigne(boite, x, "%s : %s" % [a["nom"], x["nom"]], 76.0, 19.0)
	var l := _rangee(image, LARGEUR - 6.0)
	l.position = Vector2(0, -41)
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	l.add_theme_constant_override("separation", 14)
	for camp in [["ui/voisins/blason_0.png", str(v["nous"]), diplo.au_camp()], ["", "", 0], [blason(x), str(v["eux"]), diplo.guerriers(x)]]:
		if camp[0] == "":
			_image(l, "ui/voisins/guerre_grand.png", 40.0)
			continue
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		l.add_child(col)
		_image(col, camp[0], 40.0)
		var n: Label = hud._ligne(col, "%s : %d" % [camp[1], camp[2]], "ciel_4", 80)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_butin(boite, diplo.butin(x, id, diplo.au_camp()))
	var mal_armes: bool = diplo.au_camp() > 0 and diplo.force_au_camp() < diplo.au_camp() * 0.8
	var bas: Label = _petit(hud._ligne(boite, str(v["mal_armes"]) if mal_armes else str(v["defense_vide"]) % diplo.formes_par_jour(), "sable_3", LARGEUR))
	bas.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	par = _chemin(boite, cle, par, {"v": cle, "campagne": id})
	bas.visible = mal_armes or boite.get_child(-1).get_child_count() == 0      # sur un petit écran, le chemin prend sa place
	var pourquoi: String = diplo.refus(cle, id)
	if pourquoi == "":
		pourquoi = diplo.caravanes.porteurs[par].refus(cle)
	var mini_: int = int(Donnees.diplomatie["campagne"]["soldats_min"])
	var choix := HBoxContainer.new()
	choix.alignment = BoxContainer.ALIGNMENT_CENTER
	choix.add_theme_constant_override("separation", 8)
	boite.add_child(choix)
	var porteur: Node = diplo.caravanes.porteurs[par]
	var places: int = mini(diplo.au_camp(), porteur.troupe_max()) if pourquoi == "" else diplo.au_camp()
	if places < diplo.au_camp():
		bas.text += " " + str(Marine.conf()["refus"]["troupe"]) % places
	for c in [["moitie", places / 2], ["tous", places]]:
		var n := int(c[1])
		var col := VBoxContainer.new()
		choix.add_child(col)
		var b := _bouton(col, str(v[c[0]]) % n, 120, func():
			if diplo.agir(cle, id, n, {"par": par}):
				Sons.interface("ouvrir")
				_aller({"v": cle}), pourquoi == "" and n >= mini_)
		if b.disabled:
			var texte := pourquoi if pourquoi != "" else str(Donnees.diplomatie["refus"]["soldats"]) % mini_
			hud.expliquer(b, func(): return texte)
		var p: float = diplo.chance(x, id, n, porteur.force_pour(n)) if n > 0 else 0.0
		var dit: Label = _petit(hud._ligne(col, str(v["chances"]) % roundi(p * 100.0), "vegetation_5" if p > 0.6 else "sable_3" if p > 0.4 else "fruit_2", 120))
		dit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pied := HBoxContainer.new()
	pied.alignment = BoxContainer.ALIGNMENT_CENTER
	boite.add_child(pied)
	_bouton(pied, str(v["retour_liste"]), 80, func(): _aller({"v": cle}))
	_se_refaire(boite)


## Ce qu'une victoire rapporterait, en images : vivres, métal, bêtes, savoir.
func _butin(boite: Control, p: Dictionary) -> void:
	var l := _rangee(boite)
	l.name = "Butin"
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	l.add_theme_constant_override("separation", 5)
	_mot(l, str(v["butin"]), "sable_3").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for g in [["ui/vivres.png", int(p["vivres"]), str(v["vivres"])],
			[Donnees.icone_ressource(p["metal"]) if p["metal"] != "" else "", int(p["metal_n"]), Donnees.nom_ressource(p["metal"]) if p["metal"] != "" else ""],
			["bete", int(p["betes"]), str(Donnees.objets.get(p["bete"], {}).get("nom", ""))],
			["ui/point_savoir.png", 0 if Etat.creatif else int(p["savoir"]), str(v["savoir"])]]:
		if int(g[1]) <= 0:
			continue
		var socle := PanelContainer.new()
		var fond := _plaque()
		fond.content_margin_right = 5
		socle.add_theme_stylebox_override("panel", fond)
		socle.tooltip_text = "%s : %d" % [g[2], g[1]]
		socle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.add_child(socle)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 3)
		socle.add_child(r)
		if g[0] == "bete":
			var im := _image(r, "ui/vivres.png", 20.0)
			im.custom_minimum_size.x = 26
			im.texture = FenetreBete.image_de(Donnees.objets[p["bete"]]["sprite"])
		else:
			_image(r, g[0], 20.0)
		_a_l_encre(_petit(_mot(r, str(g[1])))).size_flags_vertical = Control.SIZE_SHRINK_CENTER


# ------------------------------------------------------------------ la jauge d'humeur
class Jauge extends Control:
	var _u := 0.5

	func _init(u: float) -> void:
		_u = clampf(u, 0.0, 1.0)
		custom_minimum_size = Vector2(74, 12)
		size = custom_minimum_size

	func _draw() -> void:
		draw_texture(Donnees.texture("ui/voisins/jauge.png"), Vector2(0, 1))
		draw_texture(Donnees.texture("ui/voisins/curseur.png"), Vector2(roundf(66.0 * _u) - 2.0, 0))
