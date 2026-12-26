class_name FenetreEspions
extends FenetreCampagne
## Les fenêtres des espions (Axel, 25/12) : ce que voit le nôtre et ce qu'on lui demande ({"v", "page": "espion"}),
## le guet de la cité ({"page": "guet"}), le sort d'un espion pris ({"v", "page": "prisonnier"}),
## et leur journal ({"page": "journal"}, "v" pour un seul voisin).
## Règles : scripts/espions.gd.

var espions: Espions
var mots: Dictionary


func _init(h: CanvasLayer) -> void:
	super(h)
	espions = guerre.espions
	mots = Espions.conf()["textes"]


## Une ligne : une image, quelques mots.
func _note(boite: Control, chemin: String, texte: String, couleur := "ciel_4") -> void:
	var l := _groupe(boite, 0.0)
	l.alignment = BoxContainer.ALIGNMENT_BEGIN
	_image(l, petite(chemin), 16.0)
	var m := _petit(_mot(l, texte, couleur))
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _large(boite: Control, nom: String, icone_: String, titre: String, aide: String, non: String, action: Callable, large := LARGEUR) -> void:
	var b := Button.new()
	b.name = nom
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(large, 32)
	boite.add_child(b)
	_contenu(b, icone_, titre, non if non != "" else aide, large - 50.0)
	if non != "":
		b.get_child(0).modulate.a = 0.7
	b.pressed.connect(action)


func _pied(boite: Control, arg) -> void:
	var pied := _groupe(boite, LARGEUR)
	_bouton(pied, str(v["retour_liste"]), 80, func(): _aller(arg))
	_se_refaire(boite)


# ------------------------------------------------------------------ le nôtre, chez eux
func montrer(boite: Control, cle: String) -> void:
	var x: Dictionary = diplo.voisin(cle)
	if not x.has("espion"):
		_aller.call_deferred({"v": cle})
		return
	var e: Dictionary = x["espion"]
	var image := _enseigne(boite, x, str(mots["titre"]) % x["nom"], 48.0)
	_image(image, blason(x), 32.0).position = Vector2(8, 4)
	_image(image, "ui/campagne/retourne.png" if e["double"] else "ui/campagne/espion.png", 32.0).position = Vector2(LARGEUR - 50.0, 4)
	var a: Dictionary = diplo.cite.perils.actif()
	var vient: bool = a.get("v", "") == cle
	_note(boite, "ui/voisins/soldat.png", str(mots["voit"]) % diplo.guerriers(x) + " · " + str(mots["mur" if x.get("mur", false) else "sans_mur"]))
	var deux := GridContainer.new()
	deux.columns = 2
	deux.add_theme_constant_override("h_separation", 14)
	deux.add_theme_constant_override("v_separation", 2)
	boite.add_child(deux)
	_note(deux, "ui/voisins/attaque.png" if vient else "ui/voisins/paix.png", str(mots["prepare_attaque" if vient else "calme"]), "fruit_2" if vient else "ciel_4")
	if guerre.affame(x) > 0.25:
		_note(deux, "ui/campagne/faim.png", str(mots["affames"]))
	_note(deux, "ui/campagne/guet.png", (str(mots["double"]) + " · " if e["double"] else "") + str(mots["risque"]) % roundi(espions.risque(x) * 100.0), "sable_3")
	var grille := GridContainer.new()
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", 4)
	grille.add_theme_constant_override("v_separation", 3)
	boite.add_child(grille)
	for g in Espions.conf()["chez_eux"]["gestes"]:
		var id := str(g["id"])
		var non := espions.refus(x, id)
		var titre := str(g["nom"])
		if e["geste"] == id:
			non = str(mots["en_cours"]) % ceili((float(e["fin"]) - diplo.jour()) * diplo._jour_s())
		elif g.has("chance"):
			titre = str(mots["chance"]) % [titre, roundi(espions.chance(x, id) * 100.0)]
		_large(grille, "Espion_" + id, str(g["icone"]), titre, str(g["aide"]), non, func():
			if diplo.agir(cle, "espion:" + id):
				Sons.interface("ouvrir"), (LARGEUR - 4.0) / 2.0)
	_large(grille, "Espion_journal", "ui/campagne/journal.png", str(mots["journal_court"]), str(mots["journal"]), "", func():
		Sons.interface("page")
		_aller({"v": cle, "page": "journal"}), (LARGEUR - 4.0) / 2.0)
	_pied(boite, {"v": cle})


# ------------------------------------------------------------------ leur journal
## Ce qu'ils ont vu, jour après jour : des images et des nombres (Axel, 26/12).
func lire(boite: Control, cle: String) -> void:
	hud._titre(boite, str(mots["journal"]))
	var notes := espions.journal(cle)
	_petit(hud._ligne(boite, str(mots["aide_journal"] if not notes.is_empty() else mots["journal_vide" if cle == "" else "journal_vide_ici"]), "ciel_3", LARGEUR)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not notes.is_empty():
		var defile := Defile.new()
		defile.name = "Journal"
		var liste := VBoxContainer.new()
		liste.add_theme_constant_override("separation", 3)
		defile.add_child(liste)
		boite.add_child(defile)
		for n in notes:
			_page(liste, n)
		defile.custom_minimum_size = Vector2(LARGEUR + 8.0, minf(notes.size() * 45.0, hud.place_fenetre().y - 142.0))
	_pied(boite, {"v": cle} if cle != "" and not diplo.voisin(cle).is_empty() else null)


func _page(liste: Control, n: Dictionary) -> void:
	var x: Dictionary = diplo.voisin(str(n["v"]))
	var fond := PanelContainer.new()
	fond.add_theme_stylebox_override("panel", _plaque())
	fond.custom_minimum_size = Vector2(LARGEUR, 42)
	fond.mouse_filter = Control.MOUSE_FILTER_PASS
	liste.add_child(fond)
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 5)
	fond.add_child(l)
	_image(l, blason(x, true), 24.0, str(x.get("nom", "")))
	var age := floori(diplo.jour() - float(n["j"]))
	var quand := VBoxContainer.new()
	quand.custom_minimum_size.x = 74
	quand.alignment = BoxContainer.ALIGNMENT_CENTER
	quand.add_theme_constant_override("separation", -3)
	l.add_child(quand)
	_petit(_a_l_encre(_mot(quand, str(mots["note_jour"]) if age <= 0 else str(mots["note_hier"]) % age)))
	_petit(_a_l_encre(_mot(quand, str(mots["note_gens"]) % int(n["n"]) if n.has("n") else str(mots["note_bats"]))))
	var quoi: Dictionary = n.get("gens", n.get("bats", {}))
	for id in quoi:
		if n.has("n"):
			_image(l, str(Espions.conf()["journal"]["icones"][id]), 24.0)
		else:
			_dessin(l, str(id))
		var m := _petit(_a_l_encre(_mot(l, "× %d" % int(quoi[id]))))
		m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_laisser_passer(fond)


## Le bâtiment tel qu'il est, en petit.
func _dessin(boite: Control, id: String) -> void:
	var d: Dictionary = Donnees.objets.get(id, {})
	var t := TextureRect.new()
	t.texture = FenetreBete.image_de(d["sprite"])
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(36, 32)
	t.tooltip_text = str(d["nom"])
	boite.add_child(t)


# ------------------------------------------------------------------ le guet
func veiller(boite: Control) -> void:
	hud._titre(boite, str(mots["guet"]))
	var c: Dictionary = Espions.conf()["guet"]
	var n: int = espions.guet()
	var l := _rangee(boite)
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	_pose(l, "ui/campagne/guet.png", 24.0)
	var regler := func(m: int):
		if diplo.agir("", "guet", m):
			Sons.interface("ouvrir")
	_bouton(l, "-", 30, regler.bind(n - 1), n > 0).name = "Moins"
	for i in int(c["max"]):                          # un veilleur, une silhouette
		_image(l, "ui/voisins/soldat.png", 16.0).modulate.a = 1.0 if i < n else 0.25
	_bouton(l, "+", 30, regler.bind(n + 1), n < int(c["max"])).name = "Plus"
	_petit(hud._ligne(boite, str(mots["aide_guet"]) % int(c["rations_jour"]), "ciel_3", LARGEUR)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_petit(hud._ligne(boite, str(mots["guet_dit"]) % [n, roundi(minf(1.0, n * float(c["trouve_jour"])) * 100.0)] if n > 0 else str(mots["guet_vide"]), "sable_3", LARGEUR)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rode: bool = espions.intrus().get("dit", false)
	_note(boite, "ui/campagne/contre_espion.png", str(mots["ville_rode" if rode else "ville_calme"]), "fruit_2" if rode else "ciel_4")
	if rode and is_instance_valid(espions.figure):
		var ici := _groupe(boite, LARGEUR)
		_bouton(ici, str(mots["montrer"]), 100, func(): espions.aller_voir()).name = "Voir"
	_pied(boite, null)


# ------------------------------------------------------------------ un espion pris
func juger(boite: Control, cle: String) -> void:
	if espions.prisonnier().get("v", "") != cle:
		_aller.call_deferred(null)
		return
	var x: Dictionary = diplo.voisin(cle)
	var image := _enseigne(boite, x, Donnees.phrase(str(mots["titre_pris"]), x["nom"]), 34.0)
	_image(image, blason(x), 28.0).position = Vector2(8, 3)
	_image(image, "ui/campagne/contre_espion.png", 28.0).position = Vector2(LARGEUR - 46.0, 3)
	hud._ligne(boite, str(mots["pris_dit"]), "ciel_4", LARGEUR).add_theme_font_size_override("font_size", 9)
	for q in Espions.conf()["prisonnier"]["choix"]:
		var id := str(q["id"])
		var aide := str(q["aide"])
		if id == "rancon":
			aide = aide % espions.rancon(x)
		elif id == "retourner":
			aide = aide % roundi(float(q["chance"]) * 100.0)
		_large(boite, "Prisonnier_" + id, str(q["icone"]), str(q["nom"]), aide, "", func():
			if diplo.agir(cle, "espion:" + id):
				Sons.interface("ouvrir")
				_aller({"v": cle}))
	_pied(boite, {"v": cle})
