class_name FenetreCaravane
extends FenetreVoisins
## Avant le départ d'une caravane de commerce (data/caravanes.json) : ce qu'on emporte, ce qu'on rapporte, combien
## de chars, quelle escorte, et le chemin, avec les ponts qui manquent. Le choix en cours vit dans l'argument de la
## fenêtre : {"v", "page", "emporte", "rapporte", "chars", "escorte", "par"}. La logique est dans scripts/caravanes.gd.


func preparer(boite: Control, arg: Dictionary) -> void:
	var c: Node = diplo.caravanes
	var t: Dictionary = Donnees.caravanes["textes"]
	var cle := str(arg["v"])
	var x: Dictionary = diplo.voisin(cle)
	var o := _choix(cle, arg)
	boite.add_theme_constant_override("separation", 3)
	_enseigne(boite, x, c.mot(t, "titre", str(o["par"])) % x["nom"], 24.0)
	_etal(boite, str(t["emporte"]), "emporte", c.emportables(), x, o)
	_etal(boite, str(t["rapporte"]), "rapporte", c.demandables(x), x, o)

	var milieu := _rangee(boite)
	milieu.alignment = BoxContainer.ALIGNMENT_CENTER
	milieu.add_theme_constant_override("separation", 10)
	var mer: bool = o["par"] == "mer"
	_compteur(milieu, "chars", "ui/marine/ancre.png" if mer else "ui/voisins/caravane.png", str(t["navires" if mer else "chars"]), o, 1, 1, c.chars_max(o["par"]))
	if diplo.soldats() > 0:
		_compteur(milieu, "escorte", "ui/voisins/soldat_grand.png", str(t["escorte"]), o, int(Donnees.caravanes["commerce"]["escorte_pas"]), 0,
			mini(diplo.au_camp(), int(Donnees.caravanes["commerce"]["escorte_max"])))

	var m: Dictionary = c.marche(cle, o)
	_troc(boite, m)

	var par := str(o["par"])
	var suite := ""
	if c.porteurs[par].refus(cle) == "":
		var d: float = c.danger(cle, par, int(o["escorte"]))
		var e: Dictionary = Donnees.caravanes["embuscade"]
		suite = "%s  ·  %s" % [str(t["duree"]) % roundi(2.0 * c.duree(cle, par, {"chars": o["chars"]})), c.mot(t, "sure" if d <= float(e["sure"]) else "incertaine" if d <= float(e["risquee"]) else "dangereuse", par)]
	_chemin(boite, cle, par, o, suite)

	var pied := HBoxContainer.new()
	pied.alignment = BoxContainer.ALIGNMENT_CENTER
	pied.add_theme_constant_override("separation", 10)
	boite.add_child(pied)
	_bouton(pied, str(v["retour_liste"]), 80, func(): _aller({"v": cle}))
	var non: String = diplo.refus(cle, "caravane")
	if non == "":
		non = c.porteurs[par].refus(cle)
	if non == "" and int(m["m"]) <= 0:
		non = str(t["vide"])
	var partir := _bouton(pied, str(t["partir"]), 110, func():
		if diplo.agir(cle, "caravane", 0, {"par": par, "emporte": o["emporte"], "rapporte": o["rapporte"], "chars": o["chars"], "escorte": o["escorte"]}):
			Sons.interface("ouvrir")
			_aller({"v": cle}), non == "")
	partir.name = "Partir"
	if non != "":
		hud.expliquer(partir, func(): return non)
	_se_refaire(boite)


## Le choix de départ : ce qu'ils cherchent si l'on en a, leur spécialité au retour, un char, sans escorte.
func _choix(cle: String, arg: Dictionary) -> Dictionary:
	var c: Node = diplo.caravanes
	var x: Dictionary = diplo.voisin(cle)
	var o := arg.duplicate()
	if not o.has("emporte"):
		var riches: Array = c.emportables().filter(func(id): return id != x["specialite"])
		riches.sort_custom(func(a, b): return c.en_reserve(a) * c.prix(x, a) > c.en_reserve(b) * c.prix(x, b))
		var voulu: String = c.cherche(x)
		o["emporte"] = voulu if voulu in riches and c.en_reserve(voulu) >= 10 else riches[0]
	if not o.has("rapporte") or o["rapporte"] == o["emporte"]:
		o["rapporte"] = c.demandables(x).filter(func(id): return id != o["emporte"])[0]
	o["escorte"] = clampi(int(o.get("escorte", 0)), 0, diplo.au_camp())
	var moyens: Array = c.moyens(cle)
	if not o.get("par", "") in moyens:
		var ouverts: Array = moyens.filter(func(m): return c.porteurs[m].refus(cle) == "")
		o["par"] = ouverts[0] if not ouverts.is_empty() else moyens[0]
	o["chars"] = clampi(int(o.get("chars", 1)), 1, c.chars_max(o["par"]))
	return o


## Une rangée de marchandises à toucher ; dessous, combien on en a, ou ce qu'une charge en rapporte.
func _etal(boite: Control, titre: String, quoi: String, ids: Array, x: Dictionary, o: Dictionary) -> void:
	var c: Node = diplo.caravanes
	var t: Dictionary = Donnees.caravanes["textes"]
	var l := _rangee(boite)
	l.add_theme_constant_override("separation", 3)
	var mot: Label = hud._ligne(l, titre, "ciel_4", 72)
	mot.add_theme_font_size_override("font_size", 9)
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for id in ids:
		if quoi == "rapporte" and id == o["emporte"]:
			continue
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_pressed = id == o[quoi]
		b.custom_minimum_size = Vector2(38, 37)
		b.set_meta(quoi, id)
		b.tooltip_text = _nom(id)
		for etat in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(etat, _plaque("pressed" in etat))
		b.pressed.connect(func(): _aller(o.merged({quoi: id}, true)))
		l.add_child(b)
		var col := VBoxContainer.new()
		col.set_anchors_preset(Control.PRESET_FULL_RECT)
		col.offset_top = 1
		col.offset_bottom = -1
		col.add_theme_constant_override("separation", -1)
		b.add_child(col)
		_image(col, icone(id), 24.0)
		var n: int = c.en_reserve(id) if quoi == "emporte" else int(c.marche(str(o["v"]), o.merged({"rapporte": id}, true))["m"])
		var compte: Label = _a_l_encre(_petit(_mot(col, str(n), "ciel_4")))
		compte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if quoi == "emporte" and (id == c.cherche(x) or id == x["specialite"]):
			var signe := _image(b, "ui/voisins/%s.png" % ("signe_cherche" if id == c.cherche(x) else "signe_chez_eux"), 12.0)
			signe.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			signe.offset_left = -14
			signe.offset_right = -2
			signe.offset_top = 2
			signe.offset_bottom = 14
			b.tooltip_text = str(t["cherche_ici" if id == c.cherche(x) else "chez_eux"])
		_laisser_passer(b)


func _compteur(boite: Control, quoi: String, image: String, aide: String, o: Dictionary, pas: int, mini_: int, maxi_: int) -> void:
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 4)
	boite.add_child(l)
	var n := int(o[quoi])
	_image(l, image, 24.0, aide)
	var moins := _bouton(l, "−", 28, func(): _aller(o.merged({quoi: maxi(mini_, n - pas)}, true)), n > mini_)
	moins.name = "Moins_" + quoi
	var mot := _mot(l, str(n))
	mot.custom_minimum_size.x = 16
	mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var plus := _bouton(l, "+", 28, func(): _aller(o.merged({quoi: mini(maxi_, n + pas)}, true)), n < maxi_)
	plus.name = "Plus_" + quoi
