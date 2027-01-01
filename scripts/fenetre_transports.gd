class_name FenetreTransports
extends FenetreVoisins
## Fenêtre des gares (data/transports.json) : les lignes de trains, puis celles des camions et des bus ; pour
## chacune, la rame qu'on compose voiture par voiture, ce qu'on y charge et ce qu'on échange avec un voisin.
## On l'ouvre en touchant une gare, à pied ou d'en haut. Argument : null, {"lieu": clé du bâtiment touché} ou
## {"moyen", "ligne": clé, "choix": "wagons", "engin", "vend", "achete" ou "quai"}.
## La logique est dans scripts/transports.gd.

static var _y := 0                  # où en est la liste, d'un geste à l'autre

var tr: Node
var mots: Dictionary


func _init(h: CanvasLayer) -> void:
	super(h)
	tr = h.partie.monde.cite.transports
	mots = tr.conf()["textes"]


func remplir(boite: Control, arg) -> void:
	boite.add_theme_constant_override("separation", 3)
	var a: Dictionary = _d_ou_l_on_vient(arg if arg is Dictionary else {})
	var moyen := str(a["moyen"])
	if tr.roulant(moyen).desservis().has(a.get("ligne", "")):
		_une_ligne(boite, moyen, str(a["ligne"]), str(a.get("choix", "")))
	else:
		_les_lignes(boite, moyen)
	_se_tenir_a_jour(boite, moyen, str(a.get("ligne", "")))


func _connus() -> Array:
	var res := ["fer"] if tr.cite.voies.connue() else []
	if tr.cite.routier.connue():
		res.append("route")
	return res if not res.is_empty() else ["fer"]


## Un arrêt touché ouvre sa ligne ; un dépôt (gare, gare routière) ouvre les siennes.
func _d_ou_l_on_vient(a: Dictionary) -> Dictionary:
	if a.has("moyen") and a["moyen"] in _connus():
		return a
	var cle := str(a.get("lieu", ""))
	for m in _connus():
		if cle.begins_with(str(tr.conf()["moyens"][m]["depart"]) + "@"):
			return {"moyen": m}
	for m in _connus():
		if tr.roulant(m).desservis().has(cle):
			return {"moyen": m, "ligne": cle}
	return {"moyen": _connus()[0]}


## Ce qui change pendant qu'on lit (à plusieurs, le temps court) se voit, mais jamais sous le doigt.
func _se_tenir_a_jour(boite: Control, moyen: String, cle: String) -> void:
	var vu := _empreinte(moyen, cle)
	var h := Timer.new()
	h.wait_time = 1.0
	h.autostart = true
	h.timeout.connect(func():
		if hud._panneau_nom == "transports" and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _empreinte(moyen, cle) != vu:
			hud._remplir(hud._panneau_arg))
	boite.add_child(h)


func _empreinte(moyen: String, cle: String) -> int:
	var l: Dictionary = tr.lignes(moyen).get(cle, {})
	return hash([tr.roulant(moyen).desservis(), l.get("wagons"), l.get("engin"), l.get("actif"), l.get("vend"), l.get("achete"), l.get("dernier"), _attend(cle).values().map(func(n): return int(n))])


# ------------------------------------------------------------------ toutes les lignes
func _les_lignes(boite: Control, moyen: String) -> void:
	_bandeau(boite, "ui/transports/tableau.png", str(mots["titre"]), 50.0)
	var connus := _connus()
	if connus.size() > 1:
		var onglets := HBoxContainer.new()
		onglets.alignment = BoxContainer.ALIGNMENT_CENTER
		onglets.add_theme_constant_override("separation", 6)
		boite.add_child(onglets)
		for m in connus:
			var d: Dictionary = tr.conf()["moyens"][m]
			var b := _bouton(onglets, str(d["nom"]), 130, func(): _aller({"moyen": m}))
			b.name = "Moyen_" + m
			b.icon = Donnees.texture(str(d["icone"]))
			b.add_theme_constant_override("icon_max_width", 24)
			b.toggle_mode = true
			b.set_pressed_no_signal(m == moyen)
	var la: Dictionary = tr.roulant(moyen).desservis()
	if la.is_empty():
		hud._ligne(boite, str(mots["rien_" + moyen]), "ciel_4", LARGEUR).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	var liste := _liste_qui_defile(boite, 96.0 if connus.size() > 1 else 68.0)
	for cle in la:
		_carte_de_ligne(liste, moyen, cle, tr.ligne(moyen, cle, str(la[cle])))
	_mesurer(liste)


func _liste_qui_defile(boite: Control, pris: float) -> VBoxContainer:
	var defile := Defile.new()
	defile.name = "Liste"
	var liste := VBoxContainer.new()
	liste.add_theme_constant_override("separation", 3)
	defile.add_child(liste)
	boite.add_child(defile)
	defile.set_meta("haut_max", hud.place_fenetre().y - pris - 34.0)
	defile.suivre(_y, func(y): _y = y)
	return liste


## La liste pleine : sa hauteur, sans passer le bas de l'écran.
func _mesurer(liste: Control) -> void:
	var d: Control = liste.get_parent()
	d.custom_minimum_size = Vector2(LARGEUR + 8.0, minf(liste.get_combined_minimum_size().y, d.get_meta("haut_max")))


func _carte_de_ligne(liste: Control, moyen: String, cle: String, l: Dictionary) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(LARGEUR, 52)
	b.set_meta("ligne", cle)
	for etat in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(etat, _plaque(etat == "pressed"))
	b.pressed.connect(func():
		_y = 0
		_aller({"moyen": moyen, "ligne": cle}))
	liste.add_child(b)
	var r := HBoxContainer.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.offset_left = 6
	r.offset_right = -6
	r.add_theme_constant_override("separation", 6)
	b.add_child(r)
	_ou(r, cle, str(l["id"]), 36.0)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 0)
	r.add_child(col)
	var haut := _rangee(col, 0.0)
	var nom: Label = _a_l_encre(_mot(haut, _nom_de(cle, str(l["id"]))))
	nom.add_theme_font_size_override("font_size", 10)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.clip_text = true
	var non: String = tr.empeche(moyen, cle, l)
	var etat: Label = _petit(_mot(haut, str(mots["roule"]) if non == "" else non))
	etat.add_theme_color_override("font_color", Donnees.couleur("vegetation_1" if non == "" else "fruit_1"))
	etat.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	etat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	etat.clip_text = non.length() > 30
	etat.custom_minimum_size.x = 130.0 if etat.clip_text else 0.0
	var bas := _rangee(col, 0.0)
	bas.add_theme_constant_override("separation", 1)
	for d in _de_la_queue_a_la_tete(moyen, l):
		_voiture(bas, d, 0.8)
	_laisser_passer(b)


func _nom_de(cle: String, arret: String) -> String:
	if arret == "voisin":
		return str(diplo.voisin(cle).get("nom", ""))
	return str(mots["ligne_bus"]) if cle == "bus" else str(Donnees.objets[arret]["nom"])


## L'arrêt en image : le blason du voisin, sinon le bâtiment lui-même.
func _ou(boite: Control, cle: String, arret: String, cote: float) -> void:
	if arret == "voisin":
		_image(boite, blason(diplo.voisin(cle)), cote)
		return
	_image(boite, "ui/plan_question.png", cote).texture = FenetreBete.image_de(Donnees.objets[arret]["sprite"])


func _de_la_queue_a_la_tete(moyen: String, l: Dictionary) -> Array:
	var rame: Array = tr.rame(moyen, l)
	rame.reverse()
	return rame


## Une voiture vue de côté, à sa vraie longueur parmi les autres.
func _voiture(boite: Control, dessin: String, k := 1.0) -> TextureRect:
	var t: Texture2D = Donnees.texture("ui/transports/rame/%s.png" % dessin.trim_prefix("-"))
	var v := TextureRect.new()
	v.texture = t
	v.flip_h = dessin.begins_with("-")
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.custom_minimum_size = t.get_size() * k
	v.size_flags_vertical = Control.SIZE_SHRINK_END
	boite.add_child(v)
	return v


# ------------------------------------------------------------------ une ligne
func _une_ligne(boite: Control, moyen: String, cle: String, choix: String) -> void:
	var l: Dictionary = tr.ligne(moyen, cle, str(tr.roulant(moyen).desservis()[cle]))
	var tete := _rangee(boite)
	_bouton(tete, str(mots["retour"]), 52, func():
		_y = 0
		_aller({"moyen": moyen})).name = "Retour"
	_ou(tete, cle, str(l["id"]), 24.0)
	var nom: Label = hud._ligne(tete, _nom_de(cle, str(l["id"])), "ciel_4", 120)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var marche := _bouton(tete, str(mots["marche" if l["actif"] else "arret"]), 104, func(): _ordonner(moyen, cle, "actif", ""))
	marche.name = "Marche"
	marche.add_theme_font_size_override("font_size", 9)
	_la_rame(boite, moyen, cle, l, choix)
	var non: String = tr.empeche(moyen, cle, l)
	if non == "" and l["wagons"].is_empty():
		non = str(mots["vide_" + moyen])
	if non == "" and str(l["id"]) == "voisin" and l["vend"] != "" and tr.place_pour(moyen, l, l["vend"]) == 0 and l["wagons"].any(func(w): return tr.modele(moyen, w).has("porte")):
		non = str(mots["wagon_manque"])
	var dit: Label = _petit(hud._ligne(boite, non if non != "" else str(mots["retirer" if moyen == "fer" else "retirer_route"]), "fruit_2" if non != "" else "ciel_3", LARGEUR))
	dit.name = "Dit"
	dit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var a_porter := _ce_qu_on_porte(boite, moyen, cle, l, choix)
	var liste := _liste_qui_defile(boite, 126.0 if a_porter else 90.0)
	match choix:
		"engin":
			_intertitre(liste, str(mots["machine"]))
			for d in tr.engins(moyen):
				_modele(liste, moyen, cle, l, d, "engin")
		"vend":
			_etaler(liste, moyen, cle, l, "vend", tr.a_vendre(moyen, l, false))
		"achete":
			_etaler(liste, moyen, cle, l, "achete", tr.a_acheter(moyen, cle, l))
		"quai":
			_etaler(liste, moyen, cle, l, "quai", tr.choix_du_quai(cle).map(func(c): return c["id"]))
		_:
			_intertitre(liste, str(mots["ajouter_" + moyen]))
			for d in tr.voitures(moyen, l):
				if moyen == "route" or not tr._mal_assorti(tr.modele(moyen, str(l["engin"])), d):
					_modele(liste, moyen, cle, l, d, "ajouter")
	_mesurer(liste)


func _intertitre(liste: Control, texte: String) -> void:
	var t: Label = hud._ligne(liste, texte, "sable_3", LARGEUR)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 9)


func _ordonner(moyen: String, cle: String, quoi: String, arg: String) -> void:
	var non: String = tr.ordonner(moyen, cle, quoi, arg)
	if non != "":
		Etat.refuser(non)
	else:
		Sons.interface("ouvrir")
	hud._remplir(hud._panneau_arg)


## Le train sur ses rails, ou la file des camions sur la route : chaque voiture se touche.
func _la_rame(boite: Control, moyen: String, cle: String, l: Dictionary, choix: String) -> void:
	var sol := Sol.new(moyen == "fer")
	sol.name = "Rame"
	sol.custom_minimum_size = Vector2(LARGEUR, 36)
	boite.add_child(sol)
	var r := HBoxContainer.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.offset_bottom = -4
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 1)
	sol.add_child(r)
	var rame: Array = tr.rame(moyen, l)
	var avant: int = tr.modele(moyen, str(l["engin"])).get("dessins", []).size()
	var tout: float = rame.reduce(func(s, d): return s + Donnees.texture("ui/transports/rame/%s.png" % d.trim_prefix("-")).get_width() + 1.0, 0.0)
	var k := minf(1.0, (LARGEUR - 8.0) / maxf(1.0, tout))
	for i in range(rame.size() - 1, -1, -1):
		var rang := i - avant
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		for etat in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		r.add_child(b)
		var v := _voiture(b, str(rame[i]), k)
		b.custom_minimum_size.x = v.custom_minimum_size.x
		v.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		v.offset_top = -v.custom_minimum_size.y
		v.offset_right = v.custom_minimum_size.x
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.mouse_entered.connect(func(): v.modulate = Color(1.15, 1.15, 1.15))
		b.mouse_exited.connect(func(): v.modulate = Color.WHITE)
		if rang >= 0 and rang < l["wagons"].size():
			b.name = "Voiture_%d" % rang
			b.tooltip_text = str(tr.modele(moyen, l["wagons"][rang])["nom"])
			b.pressed.connect(func(): _ordonner(moyen, cle, "retirer", str(rang)))
		else:
			b.name = "Machine_%d" % i
			b.tooltip_text = str(tr.modele(moyen, str(l["engin"]))["nom"])
			b.pressed.connect(func(): _choisir(moyen, cle, "" if choix == "engin" else "engin"))


func _choisir(moyen: String, cle: String, choix: String) -> void:
	_y = 0
	_aller({"moyen": moyen, "ligne": cle, "choix": choix})


## Ce qui attend sur le quai de cet arrêt : {matière : n}.
func _attend(cle: String) -> Dictionary:
	var q: Dictionary = tr.etat()["quais"].get(cle, {})
	var res := {}
	for id in q.get("tas", {}):
		if float(q["tas"][id]) >= 1.0:
			res[id] = int(q["tas"][id])
	return res


## Sous la rame : ce qu'on vend et rapporte, ou ce qui attend sur le quai, et ce qu'a porté le dernier voyage.
func _ce_qu_on_porte(boite: Control, moyen: String, cle: String, l: Dictionary, choix: String) -> bool:
	var arret := str(l["id"])
	var r := _rangee(boite)
	r.name = "Porte"
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	if arret == "voisin":
		var v1: Dictionary = diplo.voisin(cle)
		var vend := str(l["vend"])
		_choix_de(r, moyen, cle, "vend", str(mots["vend_court"]), vend, choix)
		if vend != "" and l["achete"] != "":
			var n: int = tr.place_pour(moyen, l, vend)
			_image(r, "ui/voisins/troc.png", 24.0)
			_choix_de(r, moyen, cle, "achete", str(mots["achete_court"]), str(l["achete"]), choix,
				int(n * tr.prix(cle, v1, vend) / diplo.caravanes.valeur(str(l["achete"]))))
	elif arret == str(tr.conf()["quais"]["ramassage"]["objet"]):
		tr.choix_du_quai(cle)
		var veut := str(tr.quai(cle)["veut"])
		_choix_de(r, moyen, cle, "quai", str(mots["sur_quai"]), veut, choix, int(tr.quai(cle)["tas"].get(veut, 0.0)))
	elif not _attend(cle).is_empty() or tr.conf()["quais"]["metiers"].has(arret):
		_petit(_mot(r, str(mots["sur_quai"]), "ciel_4")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_tas(r, _attend(cle))
	elif arret in ["gare", "arret_bus"]:
		_image(r, "ui/icone_logement.png", 16.0)
		_petit(_mot(r, str(mots["voyageurs"]) % l["wagons"].reduce(func(s, w): return s + int(tr.modele(moyen, w).get("places", 0)), 0), "ciel_4")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return true
	var rapporte: Dictionary = l["dernier"].get("rapporte", {})
	if not rapporte.is_empty():
		_petit(_mot(r, str(mots["dernier"]), "ciel_3")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_tas(r, rapporte)
	return true


func _tas(r: Control, quoi: Dictionary) -> void:
	if quoi.is_empty():
		_petit(_mot(r, str(mots["rien"]), "ciel_3")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for id in quoi:
		_image(r, icone(id), 20.0, _nom(id))
		_petit(_mot(r, str(int(quoi[id])), "ciel_4")).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Une marchandise choisie, sur sa plaque : la toucher ouvre le choix dans la liste du bas.
func _choix_de(r: Control, moyen: String, cle: String, quoi: String, titre: String, id: String, choix: String, n := -1) -> void:
	_petit(_mot(r, titre, "ciel_4")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var b := _case(r, icone(id) if id != "" else "ui/plan_question.png", str(n) if n >= 0 else "", choix == quoi)
	b.name = "Choix_" + quoi
	b.tooltip_text = _nom(id) if id != "" else str(mots["rien"])
	b.pressed.connect(func(): _choisir(moyen, cle, "" if choix == quoi else quoi))


## Une case à toucher : l'image, et un nombre dessous.
func _case(boite: Control, chemin: String, compte: String, choisie: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.set_pressed_no_signal(choisie)
	b.custom_minimum_size = Vector2(38, 34 if compte != "" else 30)
	for etat in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(etat, _plaque("pressed" in etat))
	boite.add_child(b)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_top = 1
	col.offset_bottom = -1
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", -2)
	b.add_child(col)
	_image(col, chemin, 22.0).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if compte != "":
		_a_l_encre(_petit(_mot(col, compte))).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_laisser_passer(b)
	return b


## Toutes les marchandises possibles ; dessous, combien on en a, combien il en vient, ou ce qu'une rame en rapporte.
func _etaler(liste: Control, moyen: String, cle: String, l: Dictionary, quoi: String, ids: Array) -> void:
	_intertitre(liste, str(mots["charge" if quoi == "quai" else quoi]))
	var grille := GridContainer.new()
	grille.columns = 7
	grille.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grille.add_theme_constant_override("h_separation", 4)
	grille.add_theme_constant_override("v_separation", 3)
	liste.add_child(grille)
	var par_jour := {}
	for c in tr.choix_du_quai(cle) if quoi == "quai" else []:
		par_jour[c["id"]] = float(c["par_jour"])
	for id in ids:
		var compte := str(int(tr._en_cite(id)))
		if quoi == "quai":
			compte = str(mots["par_jour"]) % roundi(par_jour[id])
		elif quoi == "achete":
			compte = ""
			if l["vend"] != "":
				compte = str(int(tr.place_pour(moyen, l, l["vend"]) * tr.prix(cle, diplo.voisin(cle), l["vend"]) / diplo.caravanes.valeur(id)))
		var b := _case(grille, icone(id), compte, id == (str(tr.quai(cle)["veut"]) if quoi == "quai" else str(l[quoi])))
		b.set_meta("matiere", id)
		b.tooltip_text = _nom(id)
		if quoi == "vend" and not tr.porte(moyen, l, id):       # aucune voiture d'ici ne le porte encore
			b.modulate.a = 0.6
		b.pressed.connect(func():
			hud._panneau_arg = {"moyen": moyen, "ligne": cle, "choix": ""}
			_y = 0
			_ordonner(moyen, cle, quoi, id))


## Une machine ou une voiture qu'on peut prendre : son image, ce qu'elle porte, ce qu'elle coûte.
func _modele(liste: Control, moyen: String, cle: String, l: Dictionary, d: Dictionary, quoi: String) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(LARGEUR, 38)
	b.set_meta("modele", d["id"])
	var deja: bool = quoi == "engin" and d["id"] == l["engin"]
	for etat in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(etat, _plaque(deja or etat == "pressed"))
	liste.add_child(b)
	var r := HBoxContainer.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.offset_left = 5
	r.offset_right = -5
	r.add_theme_constant_override("separation", 6)
	b.add_child(r)
	_image(r, str(d["icone"]), 30.0).custom_minimum_size = Vector2(42, 30)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", -2)
	r.add_child(col)
	_a_l_encre(hud._ligne(col, str(d["nom"]), "ciel_4", 158)).add_theme_font_size_override("font_size", 9)
	var role: Label = _a_l_encre(hud._ligne(col, str(d["role"]), "ciel_4", 158))
	role.add_theme_font_size_override("font_size", 7)
	role.add_theme_constant_override("line_spacing", -4)
	_laisser_passer(b)
	if deja:
		_a_l_encre(_petit(_mot(r, str(mots["en_tete"])))).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	elif tr.au_depot(moyen, d["id"]) > 0:
		_a_l_encre(_petit(_mot(r, str(mots["au_depot"]) % tr.au_depot(moyen, d["id"])))).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		_cout(r, d["cout"])
		if r.get_child(-1) is GridContainer:
			r.get_child(-1).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func():
		if not deja:
			_ordonner(moyen, cle, quoi, d["id"]))


# ------------------------------------------------------------------ sous les roues
## Deux rails sur leurs traverses, ou une bande de route.
class Sol extends Control:
	var _rails := true

	func _init(rails: bool) -> void:
		_rails = rails

	func _draw() -> void:
		var y := size.y - 5.0
		if not _rails:
			draw_rect(Rect2(0, y, size.x, 5), Donnees.couleur("pierre_2"))
			draw_rect(Rect2(0, y, size.x, 0.5), Donnees.couleur("gris_5"))
			return
		draw_rect(Rect2(0, y + 1, size.x, 4), Donnees.couleur("pierre_2"))
		for i in int(size.x / 5.0):
			draw_rect(Rect2(i * 5.0 + 1.0, y + 1.5, 2.5, 2.5), Donnees.couleur("brun_2"))
		draw_rect(Rect2(0, y, size.x, 1), Donnees.couleur("gris_5"))
		draw_rect(Rect2(0, y + 1, size.x, 0.5), Donnees.couleur("gris_1"))
