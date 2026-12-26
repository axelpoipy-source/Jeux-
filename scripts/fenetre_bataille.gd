class_name FenetreBataille
extends FenetreVoisins
## La fenêtre d'une bataille (Axel, 25/12) : le champ vu d'en haut, nos troupes à gauche, les leurs à droite. On
## touche une troupe, puis une place ou un ordre ; avant le choc, on choisit aussi la formation. La même pour la
## cité attaquée (« cite ») et pour une campagne (« campagne »). Règles : scripts/bataille.gd.

var t: Dictionary
var cle := ""
var plateau: Plateau
var _phrase: Label
var _bas: HBoxContainer
var _choisi := ""
var _dit := ""                         # ce que le joueur vient de demander à lire
var _dit_s := 0.0


func remplir(boite: Control, arg) -> void:
	t = Bataille.conf()["textes"]
	var q := _bataille(str(arg.get("cle", "")) if arg is Dictionary else "")
	if q.is_empty():
		hud.fermer_panneau.call_deferred()
		return
	cle = q["cle"]
	boite.add_theme_constant_override("separation", 3)
	hud._titre(boite, str(t["contre"]) % diplo.voisin(q["v"]).get("nom", ""))
	var haut := _rangee(boite)
	haut.add_theme_constant_override("separation", 3)
	_lieux(haut, q["b"])
	_phrase = _petit(_mot(haut, "", "ciel_4"))
	_phrase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phrase.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_phrase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phrase.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_phrase.custom_minimum_size = Vector2(120, 22)
	_phrase.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_phrase.add_theme_constant_override("line_spacing", -4)
	var avant: bool = float(q["avant"]) > 0.0 and q["b"]["issue"] == ""
	if cle == "cite":
		_bouton(haut, str(t["voir"]), 86, _y_aller).name = "Voir"
	elif avant:
		_bouton(haut, str(t["commencer"]), 70, func(): _ordonner("", "go")).name = "Commencer"
	var champ := _encadrer(boite, Donnees.texture("ui/bataille/champ_%s.png" % q["b"]["lieu"]))
	plateau = Plateau.new(self, q["b"])
	champ.mouse_filter = Control.MOUSE_FILTER_PASS
	plateau.name = "Plateau"
	champ.add_child(plateau)
	_bas = _rangee(boite)
	_bas.add_theme_constant_override("separation", 3)
	_bas.custom_minimum_size.y = 30
	_bas.alignment = BoxContainer.ALIGNMENT_CENTER
	_montrer_le_bas()
	var horloge := Timer.new()
	horloge.wait_time = 0.25
	horloge.autostart = true
	boite.add_child(horloge)
	horloge.timeout.connect(func():
		var ici := _bataille(cle)
		if ici.is_empty():                                # finie : on garde l'image du champ jusqu'à ce qu'il ferme
			_dire(plateau.b, 0.0)
			return
		if (float(ici["avant"]) > 0.0 and ici["b"]["issue"] == "") != avant:
			hud._remplir(hud._panneau_arg)
			return
		plateau.b = ici["b"]
		_dit_s -= 0.25
		_dire(ici["b"], float(ici["avant"])))
	_dire(q["b"], float(q["avant"]))


func _bataille(veut: String) -> Dictionary:
	var toutes: Array = diplo.batailles()
	for q in toutes:
		if q["cle"] == veut:
			return q
	return toutes[0] if veut == "" and not toutes.is_empty() else {}


## Ce que le lieu change : bois, hauteurs, eau, palissade, pluie. On touche pour lire.
func _lieux(l: Control, b: Dictionary) -> void:
	var c: Dictionary = Bataille.conf()["terrains"]
	var signes := [[str(c[b["lieu"]]["icone"]), "%s. %s" % [c[b["lieu"]]["nom"], c[b["lieu"]]["aide"]]]]
	if b["eau"].any(func(x): return x):
		signes.append(["ui/bataille/t_eau.png", str(t["aile_eau"])])
	if int(b["mur"]) >= 0:
		signes.append(["ui/bataille/t_mur.png", str(t["mur_nous" if int(b["mur"]) == 0 else "mur_eux"])])
	if b["pluie"]:
		signes.append(["ui/bataille/t_pluie.png", str(t["pluie"])])
	for s in signes:
		var x := _icone(l, s[0], 24.0, s[1])
		x.pressed.connect(func(): _lire(s[1]))


## Un bouton d'image sur la plaque claire de l'âge.
func _icone(l: Control, chemin: String, cote: float, aide: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(cote, cote)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = aide
	for e in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(e, _plaque(e == "hover"))
	l.add_child(b)
	var im := _image(b, petite(chemin), 16.0)
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	im.position = Vector2((cote - 16.0) / 2.0, (cote - 16.0) / 2.0)
	im.size = Vector2(16, 16)
	return b


func _lire(texte: String) -> void:
	_dit = texte
	_dit_s = 5.0
	_phrase.text = texte


func _dire(b: Dictionary, avant: float) -> void:
	if b["issue"] != "":
		_phrase.text = str(t["gagnee" if b["issue"] == "gagne" else "retraite" if b.get("retraite", false) else "perdue"])
	elif _dit_s > 0.0:
		_phrase.text = _dit
	elif not b["dits"].is_empty() and float(b["t"]) - float(b["dits"][-1][0]) < 5.0 and float(b["t"]) > 0.0:
		var e: Array = b["dits"][-1]
		var phrase := str(t["ev_" + str(e[1])])
		_phrase.text = phrase % Bataille.type(e[2])["nom"] if "%s" in phrase else phrase
	elif avant > 0.0:
		_phrase.text = str(t["preparer" if cle == "cite" else "prepare_campagne"]) % ceili(avant)
	else:
		_phrase.text = str(t["toucher"])


# ------------------------------------------------------------------ choisir et ordonner
func choisir(id: String) -> void:
	_choisi = "" if id == _choisi else id
	_dit_s = 0.0
	var x := Bataille.corps(plateau.b, _choisi)
	if not x.is_empty():
		var c: Dictionary = Bataille.type(x["type"])
		_lire((str(t["choisi"]) % [c["nom"], ceili(float(x["n"]))]) + ". " + str(c["aide"]))
	_montrer_le_bas()


func regarder_l_ennemi(x: Dictionary) -> void:
	if plateau.cache(1):
		_lire(str(t["caches"]))
		return
	_lire((str(t["choisi"]) % [Bataille.type(x["type"])["nom"], ceili(float(x["n"]))]) + ". " + str(Bataille.ordre(x["ordre"])["nom"]))


func placer(ou: int) -> void:
	if _choisi != "" and _ordonner(_choisi, "p%d" % ou):
		_choisi = ""
		_montrer_le_bas()


func _ordonner(id: String, quoi: String) -> bool:
	if not diplo.diriger(cle, id, quoi):
		return false
	Sons.interface("ouvrir")
	_dit_s = 0.0
	if not Etat.invite and is_instance_valid(plateau):
		plateau.queue_redraw()
	return true


## Une troupe choisie : ses ordres. Sinon, avant le choc : la formation de toute l'armée.
func _montrer_le_bas() -> void:
	for x in _bas.get_children():
		x.queue_free()
	var b := plateau.b
	if b["issue"] != "":
		return
	var x := Bataille.corps(b, _choisi)
	var liste: Array = []
	if not x.is_empty():
		liste = Bataille.conf()["ordres"]
	elif float(b["t"]) <= 0.0:
		liste = Bataille.conf()["formations"]
	else:                                             # à toute la ligne d'un coup
		for o in Bataille.conf()["ordres_tous"]:
			if cle == "campagne" or not o.get("campagne", false):
				_choix(o, false, "", func():
					if _ordonner("*", str(o["id"])):
						_lire(str(o["nom"]) + ". " + str(o["aide"])))
	for o in liste:
		var ordre: bool = not x.is_empty()
		var la: bool = (x["ordre"] == o["id"] and int(x["ou"]) != Bataille.ARRIERE or o["id"] == "replier" and int(x["ou"]) == Bataille.ARRIERE) if ordre else b["camps"][0]["formation"] == o["id"]
		var non := Bataille.refus(b, x, o["id"]) if ordre else "" if Bataille.peut_former(b["camps"][0], o["id"]) else "sans_boucliers"
		_choix(o, la, str(t[non]) if non != "" else "", func():
			if _ordonner(_choisi, str(o["id"]) if ordre else "f:" + str(o["id"])):
				_lire(str(o["nom"]) + ". " + str(o["aide"]))
				_montrer_le_bas())


func _choix(o: Dictionary, la: bool, non: String, action: Callable) -> void:
	var b := Button.new()
	b.name = "Choix_" + str(o["id"])
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2((LARGEUR - 9.0) / 4.0, 30)
	b.tooltip_text = str(o["aide"])
	if la:
		b.add_theme_stylebox_override("normal", hud._theme.get_stylebox("pressed", "Button"))
	_bas.add_child(b)
	var l := HBoxContainer.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 2
	l.add_theme_constant_override("separation", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	_pose(l, str(o["icone"]), 24.0)
	var nom: Label = _petit(hud._ligne(l, str(o["nom"]), "ciel_4" if non == "" else "sable_3", (LARGEUR - 9.0) / 4.0 - 28.0))
	nom.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nom.add_theme_constant_override("line_spacing", -4)
	_laisser_passer(l)
	if non != "":
		l.modulate.a = 0.6
		b.pressed.connect(func(): _lire(non))
	else:
		b.pressed.connect(action)


func _y_aller() -> void:
	FenetrePerils.new(hud).y_aller()


# ------------------------------------------------------------------ le champ
class Plateau extends Control:
	const TAILLE := Vector2(306, 128)
	const RANG := 42.0
	const PION := Vector2(41, 34)

	var fen: FenetreBataille
	var b: Dictionary
	var _la: Dictionary = {}               # « camp:id » -> où le pion est dessiné
	var _temps := 0.0
	var _socles := {}

	func _init(f: FenetreBataille, bataille: Dictionary) -> void:
		fen = f
		b = bataille
		size = TAILLE
		custom_minimum_size = TAILLE
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	## La place, dans le champ, d'une troupe de ce camp ; « i » parmi les « n » qui la partagent.
	static func zone(camp: int, ou: int) -> Rect2:
		var r := Rect2(2, 2, 46, TAILLE.y - 4) if ou == Bataille.ARRIERE else Rect2(54, 1 + ou * RANG, 90, RANG)
		if camp == 1:
			r.position.x = TAILLE.x - r.end.x
		return r

	func _but(camp: int, x: Dictionary) -> Vector2:
		var ou := int(x["ou"])
		var z := zone(camp, ou)
		var sens := 1.0 if camp == 0 else -1.0
		var ici: Array = b["camps"][camp]["corps"].filter(func(y): return int(y["ou"]) == ou and y["fuit"] == x["fuit"] and Bataille.en_detour(y) == Bataille.en_detour(x))
		var i := ici.find(x)
		if x["fuit"]:
			return Vector2(-70.0 if camp == 0 else TAILLE.x + 70.0, z.get_center().y)
		if Bataille.en_detour(x) and float(b["t"]) > 0.0:
			var u := clampf(float(x["tour"]) / Bataille.duree_du_detour(b, x), 0.0, 1.0)
			var bord := 18.0 if ou == 0 else TAILLE.y - 18.0
			var arrivee := Vector2(zone(1 - camp, ou).get_center().x + sens * 24.0, 42.0 if ou == 0 else TAILLE.y - 42.0)
			return Vector2(z.get_center().x, bord).lerp(Vector2(arrivee.x, bord), minf(1.0, u * 1.25)).lerp(arrivee, clampf(u * 5.0 - 4.0, 0.0, 1.0))
		if ou == Bataille.ARRIERE:
			var pas := minf(PION.y + 5.0, (z.size.y - PION.y) / maxf(1.0, ici.size() - 1.0))
			return Vector2(z.get_center().x, z.get_center().y + (i - (ici.size() - 1) / 2.0) * pas)
		# les premiers arrivés sont devant, contre l'ennemi ; un pas en avant pour qui charge
		var devant := z.get_center().x + sens * (z.size.x / 2.0 - PION.x / 2.0)
		var ecart := minf(PION.x + 2.0, (z.size.x - PION.x) / maxf(1.0, ici.size() - 1.0))
		var avance := 5.0 * sens if x["ordre"] == "charger" and float(b["t"]) > 0.0 else 0.0
		return Vector2(devant - sens * i * ecart + avance, z.get_center().y)

	func _process(delta: float) -> void:
		_temps += delta
		for camp in 2:
			for x in b["camps"][camp]["corps"]:
				var cle := "%d:%s" % [camp, x["id"]]
				var but := _but(camp, x)
				_la[cle] = but if not _la.has(cle) else _la[cle].move_toward(but, delta * maxf(30.0, _la[cle].distance_to(but) * 3.0))
		queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or b["issue"] != "":
			return
		accept_event()
		var pris := {}
		for camp in 2:
			for x in Bataille.debout(b["camps"][camp]):
				var p: Vector2 = _la.get("%d:%s" % [camp, x["id"]], _but(camp, x))
				if Rect2(p - PION / 2.0, PION).grow(1.0).has_point(e.position):
					pris = {"camp": camp, "x": x}
		if not pris.is_empty() and pris["camp"] == 0:
			fen.choisir(pris["x"]["id"])
		elif fen._choisi != "":
			for ou in [Bataille.ARRIERE, 0, 1, 2]:
				if zone(0, ou).grow(2.0).has_point(e.position):
					fen.placer(ou)
					return
		if not pris.is_empty() and pris["camp"] == 1:
			fen.regarder_l_ennemi(pris["x"])

	func cache(camp: int) -> bool:
		return camp == 1 and not b.get("vu", true) and float(b["t"]) <= 0.0

	func _socle(choisi: bool) -> StyleBox:
		if not _socles.has(choisi):
			_socles[choisi] = fen._plaque(choisi)
		return _socles[choisi]

	func _draw() -> void:
		for i in 2:
			if b["eau"][i]:                              # l'eau borde cette aile
				var y := 0.0 if i == 0 else TAILLE.y - 5.0
				draw_rect(Rect2(0, y, TAILLE.x, 5), Donnees.couleur("eau_1"))
				for k in 16:
					draw_rect(Rect2(fposmod(k * 20.0 + _temps * 6.0, TAILLE.x), y + 1.0 + k % 3, 8, 0.5), Donnees.couleur("eau_2"))
		if int(b["mur"]) >= 0:
			var x := zone(0, 0).position.x + 2.0 if int(b["mur"]) == 0 else zone(1, 0).end.x - 2.0
			for k in 26:
				draw_rect(Rect2(x - 2.0, k * 5.0, 4, 4.5), Donnees.couleur("terre_1"))
				draw_rect(Rect2(x - 1.5, k * 5.0, 2, 3.5), Donnees.couleur("terre_3"))
		if fen._choisi != "":
			for ou in 4:
				var s := StyleBoxFlat.new()
				s.bg_color = Color(Donnees.couleur("sable_3"), 0.16 + 0.07 * sin(_temps * 4.0))
				s.border_color = Color(Donnees.couleur("bronze_5"), 0.75)
				s.set_border_width_all(1)
				s.set_corner_radius_all(8)
				draw_style_box(s, zone(0, ou).grow(-1.0))
		var en_cours: bool = float(b["t"]) > 0.0 and b["issue"] == ""
		for camp in 2:
			for x in b["camps"][camp]["corps"]:
				_pion(camp, x, en_cours)
		if en_cours:
			for camp in 2:
				for x in Bataille.debout(b["camps"][camp]):
					_coup(camp, x)

	func _pion(camp: int, x: Dictionary, en_cours: bool) -> void:
		var p: Vector2 = _la.get("%d:%s" % [camp, x["id"]], _but(camp, x))
		var h := float(absi(hash(x["id"])) % 100) / 10.0
		if en_cours and Bataille.cible(b, camp, x)["par"] in ["face", "flanc", "dos"]:
			p.x += (1.0 if camp == 0 else -1.0) * 2.5 * maxf(0.0, sin(_temps * 5.0 + h))
		var r := Rect2((p - PION / 2.0).round(), PION)
		var choisi: bool = camp == 0 and fen._choisi == x["id"]
		draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(Donnees.couleur("nuit_1"), 0.35))
		draw_style_box(_socle(choisi), r)
		var bande := Donnees.couleur("garance_2" if camp == 0 else "guede_2")      # à qui elle est
		draw_rect(Rect2(r.position.x + 2.0, r.position.y + 2.0, r.size.x - 4.0, 2.5), bande)
		if cache(camp):                              # sans éclaireurs, on ne sait pas qui se tient là
			draw_texture_rect(Donnees.texture("ui/plan_question.png"), Rect2(r.position + Vector2(12, 8), Vector2(17, 17)), false)
			return
		var im := Donnees.texture(str(Bataille.type(x["type"]).get("icone_eux" if camp == 1 else "icone", Bataille.type(x["type"])["icone"])))
		draw_texture_rect(im, Rect2(r.position + Vector2(2, 5), Vector2(21, 21)), false)
		var police := get_theme_font("font", "Label")
		draw_string(police, r.position + Vector2(22, 17), str(ceili(float(x["n"]))), HORIZONTAL_ALIGNMENT_CENTER, 18, 9, Donnees.couleur("brun_1"))
		if int(x["ou"]) != Bataille.ARRIERE and x["ordre"] != "tenir":
			draw_texture_rect(Donnees.texture(FenetreVoisins.petite(str(Bataille.ordre(x["ordre"])["icone"]))), Rect2(r.position + Vector2(25, 18), Vector2(11, 11)), false)
		# son moral : plein et vert, puis bas et rouge
		var u := clampf(float(x["moral"]) / 100.0, 0.0, 1.0)
		var jauge := Rect2(r.position + Vector2(4, 28), Vector2(r.size.x - 8.0, 3))
		draw_rect(jauge, Donnees.couleur("nuit_1"))
		draw_rect(Rect2(jauge.position + Vector2(0.5, 0.5), Vector2((jauge.size.x - 1.0) * u, 2)), Donnees.couleur("vegetation_4" if u > 0.5 else "bronze_5" if u > 0.28 else "fruit_2"))

	## Une volée de flèches, ou des éclats là où l'on se frappe.
	func _coup(camp: int, x: Dictionary) -> void:
		var q := Bataille.cible(b, camp, x)
		if q["sur"].is_empty():
			return
		var de: Vector2 = _la.get("%d:%s" % [camp, x["id"]], Vector2.ZERO)
		var la: Vector2 = _la.get("%d:%s" % [1 - camp, q["sur"][0]["id"]], de)
		if q["par"] == "tir":
			for i in 5:
				var u := fposmod(_temps * 0.8 + i * 0.045, 1.0) * 1.5
				if u >= 1.0:
					continue
				var a := de + Vector2(0, (i - 2) * 4.0)
				var z := la + Vector2((i % 3 - 1) * 9.0, (i - 2) * 5.0)
				var ou := func(w: float) -> Vector2: return a.lerp(z, w) - Vector2(0, 26.0 * 4.0 * w * (1.0 - w))
				draw_line(ou.call(u), ou.call(minf(1.0, u + 0.05)), Donnees.couleur("lin_4"), 1.0)
			return
		var n := int(_temps * 5.0)
		var m := de.lerp(la, 0.5)
		for i in 3:
			var g := absi(hash([x["id"], camp, n, i]))
			var p := m + Vector2(g % 9 - 4, (g / 9) % 28 - 14)
			draw_line(p - Vector2(2, 2), p + Vector2(2, 2), Donnees.couleur("ciel_4"), 0.5)
			draw_line(p - Vector2(2, -2), p + Vector2(2, -2), Donnees.couleur("bronze_5"), 0.5)
