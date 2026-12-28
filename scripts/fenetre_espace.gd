class_name FenetreEspace
extends FenetreVoisins
## Fenêtre de l'espace (data/espace.json) : le ciel peint, où l'on touche un astre et où passent les fusées,
## puis les missions qu'on y mène. On l'ouvre en touchant le centre spatial, ou depuis les expéditions.
## Argument : l'astre choisi (sinon le premier où il reste à faire). La logique est dans scripts/espace.gd.

const CIEL := Vector2(312, 108)

var e: Node
var mots: Dictionary


func _init(h: CanvasLayer) -> void:
	super(h)
	e = h.partie.monde.cite.espace
	mots = e.conf()["textes"]


func remplir(boite: Control, arg) -> void:
	boite.add_theme_constant_override("separation", 4)
	var choisi: String = arg if arg is String and arg != "" else _a_faire()
	_carte_du_ciel(boite, choisi)
	var astre: Dictionary = e.conf()["astres"].filter(func(a): return a["id"] == choisi)[0]
	_enseigne_astre(boite, astre)
	var defile := Defile.new()
	defile.name = "Liste"
	var liste := VBoxContainer.new()
	liste.add_theme_constant_override("separation", 3)
	defile.add_child(liste)
	boite.add_child(defile)
	var missions: Array = e.missions(choisi)
	missions.sort_custom(func(a, b): return int(e.faite(a["id"])) < int(e.faite(b["id"])))
	for m in missions:
		_mission(liste, m)
	if missions.is_empty():
		hud._ligne(liste, str(mots["rien"]), "ciel_3", LARGEUR).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	defile.custom_minimum_size = Vector2(LARGEUR + 8.0, maxf(72.0, hud.place_fenetre().y - CIEL.y - 82.0))
	_refaire(boite)


## Le premier astre où une mission attend.
func _a_faire() -> String:
	for a in e.conf()["astres"]:
		if e.missions(a["id"]).any(func(m): return not e.faite(m["id"]) and e.en_vol(m["id"]).is_empty()):
			return a["id"]
	return "terre"


func _refaire(boite: Control) -> void:
	var refaire := func():
		if is_instance_valid(boite) and hud._panneau_nom == "espace":
			hud._remplir(hud._panneau_arg)
	e.change.connect(refaire, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	boite.tree_exiting.connect(func():
		if e.change.is_connected(refaire):
			e.change.disconnect(refaire))


# ------------------------------------------------------------------ le ciel
func _carte_du_ciel(boite: Control, choisi: String) -> void:
	var ciel := _encadrer(boite, Donnees.texture(str(e.conf()["ciel"])))
	ciel.name = "Ciel"
	ciel.draw.connect(_tracer_les_vols.bind(ciel, choisi))
	var tic := Timer.new()              # les fusées avancent pendant qu'on regarde
	tic.wait_time = 0.2
	tic.autostart = true
	tic.timeout.connect(ciel.queue_redraw)
	ciel.add_child(tic)
	for a in e.conf()["astres"]:
		var t := Donnees.texture(e.image_de(a))
		var b := TextureButton.new()
		b.texture_normal = t
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
		var cote: float = hud.pour_agrandir(maxf(t.get_width(), 30.0))
		b.size = Vector2(cote, cote)
		b.position = (Vector2(a["x"], a["y"]) - b.size / 2.0).round()
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = str(a["nom"])
		b.set_meta("astre", a["id"])
		b.pressed.connect(func():
			Sons.interface("ouvrir")
			hud._panneau_arg = a["id"]
			hud._remplir(a["id"]))
		ciel.add_child(b)
		var nom := _petit(_mot(ciel, str(a["nom"]), "ciel_4"))
		nom.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
		nom.add_theme_color_override("font_outline_color", Donnees.couleur("nuit_1"))
		nom.add_theme_constant_override("outline_size", 4)
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nom.size = Vector2(80, 12)
		nom.position = Vector2(float(a["x"]) - 40.0, float(a["y"]) + t.get_height() / 2.0 - 1.0)
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _place(id: String) -> Array:
	for a in e.conf()["astres"]:
		if a["id"] == id:
			return [Vector2(a["x"], a["y"]), Donnees.texture(e.image_de(a)).get_width() / 2.0]
	return [Vector2.ZERO, 0.0]


## Le cercle de l'astre choisi, puis la route de chaque fusée et sa place aujourd'hui.
func _tracer_les_vols(ciel: Control, choisi: String) -> void:
	var c := _place(choisi)
	ciel.draw_arc(c[0], c[1] + 2.0, 0.0, TAU, 48, Donnees.couleur("neige_1"), 1.0)
	var terre := _place("terre")
	for v in e.etat()["vols"]:
		var m: Dictionary = e.mission(v["id"])
		var u := clampf(1.0 - float(v["reste"]) / maxf(0.001, float(v["total"])), 0.0, 1.0)
		if m.get("retour", false):              # l'aller, puis le retour
			u = 1.0 - absf(u * 2.0 - 1.0)
		var pts := PackedVector2Array()
		var vers := _place(m["astre"])
		for i in 33:
			var k := i / 32.0
			if m["astre"] == "terre":           # il tourne autour de la Terre
				pts.append(terre[0] + Vector2(cos(k * TAU - 0.6), sin(k * TAU - 0.6) * 0.45).rotated(-0.35) * (float(terre[1]) + 7.0))
			else:
				var p: Vector2 = (terre[0] as Vector2).lerp(vers[0], k)
				pts.append(p + Vector2(0, -26.0 * sin(k * PI)))
		for i in range(0, 32, 2):               # pointillés
			ciel.draw_line(pts[i], pts[i + 1], Donnees.couleur("lointain_3"), 1.0)
		var ou := pts[mini(int(u * 32.0), 31)].lerp(pts[mini(int(u * 32.0) + 1, 32)], fposmod(u * 32.0, 1.0)).round()
		ciel.draw_circle(ou, 3.0, Donnees.couleur("nuit_1"))
		ciel.draw_circle(ou, 2.0, Donnees.couleur("neige_1"))


## Le nom de l'astre, ce qu'on en sait, et ceux qui y vivent.
func _enseigne_astre(boite: Control, a: Dictionary) -> void:
	var l := _rangee(boite)
	var n: int = e.habitants(a["id"])
	_mots(l, str(a["nom"]) if n == 0 else "%s, %s" % [a["nom"], str(mots["habitants"]) % milliers(n)],
		str(mots["gagne"]) if e.etat()["gagne"] and n > 0 else str(a["aide"]), LARGEUR - 96.0)
	var vols := _petit(_mot(l, str(mots["vols"]) % [e.etat()["vols"].size(), int(e.conf()["vols_max"])], "ciel_3"))
	vols.size_flags_vertical = Control.SIZE_SHRINK_CENTER


static func milliers(n: int) -> String:
	return str(n) if n < 1000 else "%s %03d" % [milliers(int(n / 1000.0)), n % 1000]


# ------------------------------------------------------------------ les missions
func _mission(liste: Control, m: Dictionary) -> void:
	var carte := PanelContainer.new()
	carte.add_theme_stylebox_override("panel", _plaque())
	carte.custom_minimum_size.x = LARGEUR
	carte.set_meta("mission", m["id"])
	liste.add_child(carte)
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 6)
	carte.add_child(l)
	_encadrer(l, _sur_la_nuit(m["icone"]))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 0)
	l.add_child(col)
	var large := LARGEUR - 150.0
	_a_l_encre(hud._ligne(col, str(m["nom"]), "ciel_4", large)).add_theme_font_size_override("font_size", 10)
	_a_l_encre(_petit(hud._ligne(col, str(m["aide"]), "ciel_4", large)))
	var gestes := VBoxContainer.new()
	gestes.custom_minimum_size.x = 98
	gestes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_child(gestes)
	var vol: Dictionary = e.en_vol(m["id"])
	if e.faite(m["id"]) or not vol.is_empty():
		var dit := str(mots["faite"]) if vol.is_empty() else str(mots["en_vol"]) % _duree(float(vol["reste"]))
		var mot := _a_l_encre(_petit(_mot(gestes, dit)))
		mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	_chiffres(col, _ce_qu_elle_donne(m))
	var pourquoi: String = e.refus(m["id"])
	var b := _bouton(gestes, str(mots["lancer"]), 92, func():
		if e.lancer(m["id"]):
			Sons.interface("ouvrir"), pourquoi == "")
	b.set_meta("lancer", m["id"])
	if b.disabled:
		hud.expliquer(b, func(): return pourquoi)
	_cout(gestes, m["cout"])


## L'icône sur un carré de ciel noir : les fusées blanches y ressortent.
func _sur_la_nuit(chemin: String) -> Texture2D:
	var im := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	im.fill(Donnees.couleur("nuit_2"))
	var dessin: Image = Donnees.texture(chemin).get_image()
	dessin.convert(Image.FORMAT_RGBA8)
	im.blend_rect(dessin, Rect2i(0, 0, 48, 48), Vector2i.ZERO)
	var t := ImageTexture.create_from_image(im)
	t.set_size_override(Vector2i(24, 24))
	return t


func _duree(jours: float) -> String:
	return Langue.t("%d min") % maxi(1, ceili(jours * float(Donnees.population["tribu"]["duree_jour_s"]) / 60.0))


## Durée du voyage, gens à bord, effets, ce qu'elle rapporte : une petite image et un nombre chacun.
func _ce_qu_elle_donne(m: Dictionary) -> Array:
	var r := [["ui/temps.png", _duree(float(m["jours"]))]]
	if int(m.get("gens", 0)) > 0:
		r.append(["ui/mises_a_jour/village.png", str(int(m["gens"]))])
	var usages: Dictionary = Donnees.camp["usages"]
	for cle in m.get("effets", {}):
		var u: Dictionary = usages.get("cite_" + str(cle), {})
		r.append([str(u.get("icone", "ui/ressources/pieces.png")), "+%d %%" % roundi((float(m["effets"][cle]) - 1.0) * 100.0)])
	for quoi in ["rapporte", "par_jour"]:
		for id in m.get(quoi, {}):
			r.append([Donnees.icone_ressource(id), str(int(m[quoi][id])) + (Langue.t(" / jour") if quoi == "par_jour" else "")])
	return r


func _chiffres(boite: Control, paires: Array) -> void:
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 2)
	boite.add_child(l)
	for p in paires:
		if l.get_child_count() > 0:      # un peu d'air entre un nombre et l'image suivante
			var air := Control.new()
			air.custom_minimum_size.x = 2.0
			l.add_child(air)
		_image(l, p[0], 11.0)
		_a_l_encre(_petit(_mot(l, p[1]))).size_flags_vertical = Control.SIZE_SHRINK_CENTER
