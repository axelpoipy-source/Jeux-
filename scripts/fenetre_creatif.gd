class_name FenetreCreatif
extends RefCounted
## Fenêtres du mode créatif (demande d'Axel, 23/12) : le catalogue de tout ce qui existe, rangé en
## chapitres comme le livre, et les réglages du monde (heure, saison, ciel, allure, époque). Ouvertes par
## hud._remplir ; contenu : data/creatif.json ; règles : scripts/creatif.gd.

const CASE := Vector2(51, 43)
const COLONNES := 5
const LIGNE := Vector2(112, 17)

var hud: CanvasLayer
var onglet := ""                  # la partie ouverte du catalogue
var _chapitre: Dictionary = {}    # onglet -> chapitre ouvert
var _defile: Dictionary = {}      # liste -> où elle en est, d'une ouverture à l'autre


func _init(h: CanvasLayer) -> void:
	hud = h
	onglet = str(Creatif.conf()["onglets"][0]["id"])


func remplir(boite: Control, nom: String) -> void:
	if nom == "creatif":
		_catalogue(boite)
	else:
		_monde(boite)


# ------------------------------------------------------------------ catalogue
func _catalogue(boite: Control) -> void:
	Etat.monde_creatif["vu"] = true      # le sac et la tente cessent de faire signe (hud._faire_signe)
	var c := Creatif.conf()
	hud._titre(boite, Creatif.texte("catalogue"))
	var haut := HBoxContainer.new()
	haut.name = "Onglets"
	haut.alignment = BoxContainer.ALIGNMENT_CENTER
	haut.add_theme_constant_override("separation", 4)
	boite.add_child(haut)
	var ouvert: Dictionary = {}
	for o in c["onglets"]:
		var id := str(o["id"])
		if id == onglet:
			ouvert = o
		_onglet(haut, str(o["icone"]), str(o["nom"]), id == onglet, func():
			onglet = id
			Sons.interface("page")
			hud._remplir.call_deferred(null))
	var ecart := Control.new()
	ecart.custom_minimum_size.x = 8
	haut.add_child(ecart)
	if not hud._vue_haute():
		_onglet(haut, str(c["icone_gomme"]), Creatif.texte("gomme"), false, func():
			hud.fermer_panneau()
			hud.outils.commencer(true))
	_onglet(haut, str(c["icone_monde"]), Creatif.texte("monde"), false, func(): hud._ouvrir("monde_creatif"))
	_onglet(haut, "ui/icone_sac.png", Creatif.texte("sac"), false, func(): hud._ouvrir("sac"))

	var chapitres := Creatif.chapitres(ouvert)
	if not chapitres.any(func(x): return x["id"] == _chapitre.get(onglet, "")):
		_chapitre[onglet] = str(chapitres[0]["id"])
	var corps := HBoxContainer.new()
	corps.add_theme_constant_override("separation", 6)
	boite.add_child(corps)
	var hauteur: float = clampf(hud._taille_ecran().y - hud.barre.hauteur() - 134.0, 96.0, 220.0)
	var gauche := _liste(corps, "Sommaire", LIGNE.x + 6, hauteur)
	var droite := _liste(corps, "Grille:" + str(_chapitre[onglet]), COLONNES * (CASE.x + 2) + 6, hauteur)
	var grille := GridContainer.new()
	grille.name = "Catalogue"
	grille.columns = COLONNES
	grille.add_theme_constant_override("h_separation", 2)
	grille.add_theme_constant_override("v_separation", 2)
	droite.add_child(grille)
	for chap in chapitres:
		var id := str(chap["id"])
		_ligne(gauche, chap, id == _chapitre[onglet], func():
			_chapitre[onglet] = id
			Sons.interface("page")
			hud._remplir.call_deferred(null))
		if id == _chapitre[onglet]:
			for case in chap["contenu"]:
				grille.add_child(_case(case))


func _onglet(parent: Control, icone: String, nom: String, ouvert: bool, action: Callable) -> void:
	var b: Button = hud._tuile(parent, icone, nom, action)
	b.custom_minimum_size = Vector2(48, 34)
	b.self_modulate = Color(1.35, 1.25, 1.05) if ouvert else Color(0.8, 0.78, 0.78)


## Une liste qui défile et se rouvre là où on l'a laissée.
func _liste(parent: Control, nom: String, large: float, haut: float) -> VBoxContainer:
	var d := Defile.new()
	d.name = nom.get_slice(":", 0)
	d.custom_minimum_size = Vector2(large, haut)
	parent.add_child(d)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 0)
	d.add_child(l)
	var cle := onglet + "/" + nom
	d.ready.connect(func():
		await d.get_tree().process_frame
		if is_instance_valid(d):
			d.scroll_vertical = int(_defile.get(cle, 0))
			d.get_v_scroll_bar().value_changed.connect(func(v): _defile[cle] = v))
	return l


func _ligne(parent: Control, chap: Dictionary, ouvert: bool, ouvrir: Callable) -> void:
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(Donnees.couleur("sable_3"), 0.16 if ouvert else 0.0)
	fond.border_color = Color(Donnees.couleur("sable_3"), 0.7 if ouvert else 0.25)
	fond.border_width_bottom = 1
	fond.content_margin_left = 2
	var b := Button.new()
	b.set_meta("chapitre", chap["id"])
	b.text = str(chap["nom"])
	b.icon = Donnees.texture(str(chap["icone"])) if chap.has("icone") else hud._icone_objet(str(chap["objet"]), 13)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 13)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 8)
	b.custom_minimum_size = LIGNE
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	for e in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(e, fond)
	for e in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(e, hud._encre("sable_3" if ouvert else "ciel_4"))
	b.pressed.connect(ouvrir)
	parent.add_child(b)


## Une ressource vient dans la main (ou sur soi) ; une chose de la carte se tient au bout du pointeur,
## prête à être posée.
func _case(case: Dictionary) -> Button:
	var b: Button
	var nom := ""
	if case.has("ressource"):
		var id := str(case["ressource"])
		nom = Donnees.nom_ressource(id)
		var pris: bool = Etat.en_main() == id or id in Etat.tenue.values()
		b = hud._case_sac(Donnees.dessin_ressource(id), 0, pris, 44, func():
			Etat.mettre(id)
			Sons.interface("page")
			hud._remplir.call_deferred(null))
		b.set_meta("ressource", id)
	else:
		var objets: Array = case["objets"]
		nom = str(case["nom"])
		b = hud._case_sac(hud._icone_objet(str(objets[0]), 24), 0, false, 44, func():
			hud.fermer_panneau()
			hud.partie.commencer_placement(Creatif.a_poser(objets)))
		b.set_meta("objet", objets[0])
	b.custom_minimum_size = CASE
	b.clip_contents = true
	b.get_child(0).offset_bottom = -17
	b.tooltip_text = nom
	var mot := Label.new()
	mot.text = nom.left(1).to_upper() + nom.substr(1)
	mot.add_theme_font_size_override("font_size", 7)
	mot.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	mot.add_theme_constant_override("line_spacing", -3)
	mot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mot.position = Vector2(1, 25)
	mot.size = Vector2(CASE.x - 2, 16)
	mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(mot)
	return b


# ------------------------------------------------------------------ le monde
func _monde(boite: Control) -> void:
	var c := Creatif.conf()
	var libre := [null, str(c["icone_libre"]), Creatif.texte("libre")]
	hud._titre(boite, Creatif.texte("monde"))
	var m := Etat.monde_creatif
	_choix(boite, "heure", [libre] + c["heures"].map(func(h): return [h["heure"], h["icone"], h["nom"]]), m.get("heure"))
	_choix(boite, "saison", [libre] + Donnees.saisons["saisons"].map(func(s):
		return [s["id"], "ui/saison_%s.png" % s["id"], s.get("nom", s["id"])]), m.get("saison"))
	var temps := [libre]
	for id in Donnees.meteo["temps"]:
		var icone := "ui/temps_%s.png" % id
		temps.append([id, icone if ResourceLoader.exists("res://assets/" + icone) else str(c["icone_clair"]), Donnees.meteo["temps"][id].get("nom", id)])
	_choix(boite, "temps", temps, m.get("temps"))
	_choix(boite, "allure", c["allures"].map(func(a): return [a, "", "×%d" % int(a)]), m.get("allure"))
	_choix(boite, "epoque", Creatif.epoques().map(func(a): return [a["id"], "", a["nom"]]), m.get("epoque"))


## Un réglage : son nom, puis ses choix en images (en mots quand rien ne se dessine).
func _choix(boite: Control, cle: String, choix: Array, valeur) -> void:
	var rang := HBoxContainer.new()
	rang.name = cle.capitalize()
	rang.add_theme_constant_override("separation", 3)
	boite.add_child(rang)
	var l: Label = hud._ligne(rang, Creatif.texte(cle), "sable_3", 48)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for x in choix:
		var pris: bool = typeof(x[0]) == typeof(valeur) and x[0] == valeur or x[0] is float and valeur is float and is_equal_approx(x[0], valeur)
		var b: Button = hud._case_sac(Donnees.texture(x[1]) if x[1] != "" else null, 0, pris, 28, func():
			Creatif.regler(cle, x[0])
			Sons.interface("page")
			hud._remplir.call_deferred(null))
		b.tooltip_text = str(x[2])
		b.set_meta("valeur", x[0])
		if x[1] == "":
			b.text = str(x[2])
			b.add_theme_font_size_override("font_size", 9)
			b.add_theme_color_override("font_color", hud._encre("sable_3" if pris else "ciel_4"))
			b.custom_minimum_size.x = 0 if str(x[2]).length() > 3 else 28
		rang.add_child(b)
