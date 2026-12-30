class_name FenetreRegne
extends RefCounted
## Fenêtres du gouvernement (data/regne.json) : le souverain et ses décrets, les expéditions, la
## succession. Ouvertes par hud._remplir ; la logique est dans scripts/regne.gd.

const LARGEUR := 300.0

var hud: CanvasLayer
var regne: Node
var t: Dictionary


func _init(h: CanvasLayer) -> void:
	hud = h
	regne = h.partie.monde.cite.regne
	t = Donnees.regne["textes"]


func remplir(boite: Control, nom: String) -> void:
	if not regne.en_place() or regne.souverain().is_empty():
		hud.fermer_panneau.call_deferred()
		return
	boite.add_theme_constant_override("separation", 4)
	match nom:
		"regne":
			_souverain(boite)
		"expeditions":
			_expeditions(boite)
		"succession":
			_succession(boite)


# ------------------------------------------------------------------ morceaux communs
func _rangee(boite: Control) -> HBoxContainer:
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 6)
	l.custom_minimum_size.x = LARGEUR
	boite.add_child(l)
	return l


func _image(boite: Control, tex: Texture2D, cote: Vector2) -> void:
	var ic := TextureRect.new()
	ic.texture = tex
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = cote
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boite.add_child(ic)


func _mots(boite: Control, haut: String, bas: String, largeur: float) -> void:
	var mots := VBoxContainer.new()
	mots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mots.add_theme_constant_override("separation", -2)
	boite.add_child(mots)
	hud._ligne(mots, haut, "ciel_4", largeur).autowrap_mode = TextServer.AUTOWRAP_OFF
	for texte in bas.split("\n", false):
		var l: Label = hud._ligne(mots, texte, "ciel_3", largeur)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.add_theme_font_size_override("font_size", 8)


func _bouton(boite: Control, texte: String, large: float, action: Callable) -> Button:
	var b: Button = hud._bouton(boite, texte, action)
	b.custom_minimum_size = Vector2(large, hud.pour_agrandir(22))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	return b


## Quelqu'un tel qu'on le voit dans la ville, de face : son habit, ses teintes et ce qu'il a sur la tête.
func _portrait(boite: Control, m: Dictionary) -> void:
	var cadre := Control.new()
	cadre.custom_minimum_size = Vector2(32, 40)
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boite.add_child(cadre)
	if Portrait3D.possible():
		cadre.add_child(Portrait3D.corps(m, cadre.custom_minimum_size))
		return
	var sp := Apparence.sprite_membre(m, Etat.vetement_porte(m), Etat.est_adulte(m))
	sp.position = Vector2(16, 39)
	sp.play(FabriqueSprites.nom(sp, "idle", "face"))
	cadre.add_child(sp)


func _sous_titre(boite: Control, texte: String) -> void:
	var l: Label = hud._ligne(boite, texte, "sable_3", LARGEUR)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _duree(jours: float) -> String:
	var s := jours * float(Donnees.population["tribu"]["duree_jour_s"])
	return Langue.t("%d min") % maxi(1, ceili(s / 60.0))


# ------------------------------------------------------------------ le souverain
func _souverain(boite: Control) -> void:
	var m: Dictionary = regne.souverain()
	var titre: Dictionary = regne.titre()
	hud._titre(boite, "%s %s" % [regne.au_genre(titre, m), m["nom"]])
	var l := _rangee(boite)
	_portrait(l, m)
	var car: Dictionary = regne.trait_de(m)
	var ans := int(regne.annees_de_regne())
	var age := str(int(Etat.age(m)))
	_mots(l, str(t["regne"]) % [age, ans] if ans > 1 else str(t["regne_un" if ans == 1 else "regne_debut"]) % age,
		Langue.t("%s : %s") % [regne.au_genre(car, m), Langue.bas(str(car["aide"]))], LARGEUR - 80.0)
	_image(l, Donnees.texture(car["icone"]), Vector2(20, 20))
	var suite: String = str(t["declin"]) if regne.decline() else _titre_suivant(m)
	if suite != "":
		_sous_titre(boite, suite)
	var actifs: Array = regne.etat()["decrets"]
	var pied := _rangee(boite)
	hud._ligne(pied, str(t["decrets"]) % [actifs.size(), int(titre["decrets"])], "ciel_4", LARGEUR - 96.0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var marche := _bouton(pied, str(t["promener"]), 90, func():
		hud.fermer_panneau()
		regne.se_promener())
	marche.name = "Promener"
	marche.tooltip_text = str(t["aide_promener"])
	var grille := GridContainer.new()
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", 4)
	grille.add_theme_constant_override("v_separation", 4)
	boite.add_child(grille)
	for d in Donnees.regne["decrets"]:
		_decret(grille, d, d["id"] in actifs)
	var lignee: Array = regne.etat()["lignee"]
	if not lignee.is_empty():
		var avant := lignee.slice(-3).map(func(x): return "%s (%s)" % [x["nom"], Langue.n(int(x["ans"]), "%d an", "%d ans")])
		var bas: Label = hud._ligne(boite, str(t["lignee"]) % ", ".join(avant), "ciel_3", LARGEUR)
		bas.add_theme_font_size_override("font_size", 8)


func _titre_suivant(m: Dictionary) -> String:
	var titres: Array = Donnees.regne["titres"]
	for i in range(regne._rang(regne.titre()["id"]) - 1, -1, -1):
		if titres[i].has("habitants"):
			return str(t["titre_suivant"]) % [regne.au_genre(titres[i], m), int(titres[i]["habitants"])]
	return ""


func _decret(boite: Control, d: Dictionary, actif: bool) -> void:
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = actif
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2((LARGEUR - 4.0) / 2.0, 44)
	boite.add_child(b)
	var l := HBoxContainer.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 5
	l.offset_right = -4
	l.add_theme_constant_override("separation", 4)
	b.add_child(l)
	_image(l, Donnees.texture(d["icone"]), Vector2(20, 20))
	_mots(l, d["nom"], d["aide"], b.custom_minimum_size.x - 36.0)
	for c in l.find_children("*", "Control", true, false):
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not actif:
		l.modulate.a = 0.8
	b.pressed.connect(func():
		if not regne.decreter(d["id"]):
			var haut: bool = regne._rang(regne.titre()["id"]) == 0
			Etat.refuser(str(t["trop_decrets"] if haut or int(regne.titre()["decrets"]) > 1 else t["decret_plus"]))
			b.set_pressed_no_signal(false)
			return
		hud._remplir(null))


# ------------------------------------------------------------------ les expéditions
func _expeditions(boite: Control) -> void:
	hud._titre(boite, t["expeditions"])
	var dehors: Array = regne.etat()["expeditions"]
	_sous_titre(boite, str(t["parties"]) % [dehors.size(), int(regne.titre()["expeditions"])])
	if regne.cite.espace.connu():
		var mots: Dictionary = Donnees.espace["textes"]
		var ciel := _rangee(boite)
		_image(ciel, Donnees.texture("ui/espace/icone_fusee.png"), Vector2(20, 20))
		_mots(ciel, mots["titre"], mots["aide_ouvrir"], LARGEUR - 96.0)
		_bouton(ciel, mots["ouvrir"], 56, func(): hud.basculer("espace"))
	for e in regne.expeditions_connues():
		var l := _rangee(boite)
		_image(l, Donnees.texture(e["icone"]), Vector2(20, 20))
		var partie: Array = dehors.filter(func(x): return x["id"] == e["id"])
		var bas := "%s · %s" % [e["aide"], str(t["duree"]) % [int(e["gens"]), _duree(regne.jours_de(e))]]
		if not partie.is_empty():
			bas = str(t["en_route"]) % _duree(float(partie[0]["reste"]))
		_mots(l, e["nom"], bas, LARGEUR - 96.0)
		var pourquoi: String = regne.refus(e)
		var b := _bouton(l, t["envoyer"], 56, func():
			regne.envoyer(e["id"])
			hud._remplir(null))
		b.disabled = pourquoi != ""
		if pourquoi != "":
			hud.expliquer(b, func(): return pourquoi)


# ------------------------------------------------------------------ la succession
func _succession(boite: Control) -> void:
	var r: Dictionary = regne.etat()
	if r["lignee"].is_empty():
		return
	var d: Dictionary = r["lignee"][-1]
	hud._titre(boite, (Langue.t("%s %s %s") % [d["titre"], d["nom"], d["fin"]]).strip_edges())
	var regnant: Dictionary = regne.souverain()
	_sous_titre(boite, str(t["succession_texte"]) % regnant["nom"])
	for id in r.get("choix", []):
		var m := Etat.membre(int(id))
		if m.is_empty():
			continue
		var l := _rangee(boite)
		_portrait(l, m)
		var car: Dictionary = regne.trait_de(m)
		_mots(l, "%s, %s" % [m["nom"], Etat.age_en_clair(m)], Langue.t("%s : %s") % [regne.au_genre(car, m), Langue.bas(str(car["aide"]))], LARGEUR - 130.0)
		_image(l, Donnees.texture(car["icone"]), Vector2(20, 20))
		var regne_deja: bool = int(id) == int(regnant["id"])
		var b := _bouton(l, t["regne_deja"] if regne_deja else t["choisir"], 50, func():
			regne.choisir(int(id))
			hud._remplir(null))
		b.disabled = regne_deja
