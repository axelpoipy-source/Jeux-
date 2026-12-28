class_name FenetreArmee
extends FenetreVoisins
## La fenêtre de l'armée (Axel, 24/12) : chaque soldat, puis chaque escouade ou bataillon, avec ce qu'il porte ;
## toucher une place montre ce que l'entrepôt contient pour elle. Le choix en cours vit dans l'argument de la
## fenêtre : {"page": "armee"}, plus {"k": unité (0 : toute l'armée), "place"} pour une place. Logique : scripts/armee.gd.

const HAUT := 44.0

const Troupe := preload("res://scripts/troupe.gd")

var armee: Armee
var t: Dictionary


func montrer(boite: Control, arg: Dictionary) -> void:
	armee = diplo.armee
	t = Donnees.armee["textes"]
	armee.accorder()
	boite.add_theme_constant_override("separation", 4)
	var k := int(arg.get("k", 0))
	if arg.has("place") and (k == 0 and diplo.au_camp() > 0 or not armee.unite(k).is_empty()):
		_une_place(boite, k, str(arg["place"]))
	else:
		_tous(boite, arg)
	_se_refaire(boite)


# ------------------------------------------------------------------ toute l'armée
func _tous(boite: Control, arg: Dictionary) -> void:
	var bas := _enseigne(boite, {"tableau": Donnees.armee["tableau"]}, str(t["titre"]), 48.0, 20.0)
	var l := _rangee(bas, LARGEUR - 6.0)
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	l.position.y = 2
	_image(l, "ui/armee/armee_petit.png", 16.0)
	var dit := str(t["compte"]) % [diplo.soldats(), diplo.places_de_soldats()]
	if diplo.soldats() > 0:
		dit += "  ·  " + str(t["force"]) % roundi(diplo.force_au_camp())
	if diplo._dehors() == 0 and diplo.en_formation():
		dit += "  ·  " + str(t["formation"]) % diplo.formes_par_jour()
	if diplo._dehors() > 0:
		dit += "  ·  " + str(t["dehors"]) % diplo._dehors()
	_petit(_mot(l, dit)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var unites := armee.unites()
	if unites.is_empty():
		var pourquoi := str(t["vide"])
		if not diplo._maitrisee("armee"):
			pourquoi = str(v["sans_savoir"])
		elif diplo.places_de_soldats() == 0:
			pourquoi = str(v["sans_caserne"])
		hud._ligne(boite, pourquoi, "ciel_3", LARGEUR).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		var defile := Defile.new()
		defile.name = "Unites"
		var liste := VBoxContainer.new()
		liste.add_theme_constant_override("separation", 3)
		defile.add_child(liste)
		boite.add_child(defile)
		_tenir(liste)                         # tout défile : au téléphone, il reste de la place pour les unités
		_chef(liste)
		if unites.size() > 1:
			_unite(liste, {"k": 0, "n": Armee.hommes(unites)}, unites)
		for u in unites:
			_unite(liste, u, [u])
		var haut: float = hud.place_fenetre().y - 140.0
		defile.custom_minimum_size = Vector2(LARGEUR + 8.0, minf(liste.get_child_count() * (HAUT + 3.0), haut))
		defile.suivre(int(arg.get("y", 0)), func(y): arg["y"] = y)
	var pied := HBoxContainer.new()
	pied.alignment = BoxContainer.ALIGNMENT_CENTER
	pied.add_theme_constant_override("separation", 8)
	boite.add_child(pied)
	_bouton(pied, str(v["titre"]), 80, func(): _aller(null)).name = "Voisins"
	if not unites.is_empty():
		var b := _bouton(pied, str(t["mieux"]), 150, func():
			if armee.equiper(0, Armee.TOUT, Armee.MIEUX):
				Sons.interface("ouvrir"))
		b.name = "Mieux"
		b.tooltip_text = str(t["aide_mieux"])


## Tenir une armée (data/bataille.json, « armee ») : son moral, son expérience, ce qu'elle mange, ses blessés, et
## les deux gestes qui y changent quelque chose.
func _tenir(boite: Control) -> void:
	var m: Dictionary = Bataille.conf()["textes"]
	var l := _rangee(boite)
	l.name = "Tenir"
	l.add_theme_constant_override("separation", 4)
	for x in [["moral", armee.moral() / 100.0, Armee.rang("moraux", armee.moral())],
			["metier", armee.metier() / float(Armee.tenue()["metier_max"]), Armee.rang("metiers", armee.metier())]]:
		_image(l, "ui/bataille/%s.png" % x[0], 24.0, str(m[x[0]]))
		var col := VBoxContainer.new()
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		col.add_theme_constant_override("separation", 0)
		l.add_child(col)
		_petit(_mot(col, str(x[2]))).custom_minimum_size.x = 50
		col.add_child(Niveau.new(float(x[1])))
	var vit := VBoxContainer.new()
	vit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vit.add_theme_constant_override("separation", 0)
	l.add_child(vit)
	for x in [["ui/vivres.png", str(m["par_jour"]) % ceili(armee.rations())], ["ui/bataille/blesses_petit.png", str(m["blesses"]) % armee.blesses() if armee.blesses() > 0 else ""]]:
		if x[1] != "":
			var r := HBoxContainer.new()
			r.add_theme_constant_override("separation", 2)
			vit.add_child(r)
			_image(r, x[0], 12.0)
			_petit(_mot(r, x[1], "sable_3"))
	_soin(l, "exercices", armee.en_exercice(), "", str(m["aide_exercices"]))
	_soin(l, "festin", false, armee.refus_du_festin(), str(m["aide_festin"]) % armee.cout_du_festin())


## Le chef de guerre (scripts/chef_de_guerre.gd), son caractère, et les boucliers des vaincus.
func _chef(boite: Control) -> void:
	var c: ChefDeGuerre = diplo.chef
	if c.etat().is_empty():
		return
	var l := _rangee(boite)
	l.name = "Chef"
	_pose(l, "ui/bataille/chef.png", 24.0)
	var n := int(c.etat()["victoires"])
	var ou := ChefDeGuerre.mot("parti") if c.parti() else ChefDeGuerre.mot("blesse") if not c.valide() else ChefDeGuerre.mot("aucune") if n == 0 else ChefDeGuerre.mot("une") if n == 1 else ChefDeGuerre.mot("victoires") % n
	var trait_ := c.caractere()
	_mots(l, "%s, %s" % [c.nom(), Langue.bas(str(c.rang()["nom"]))], "%s. %s" % [trait_["nom"], ou], 130.0)
	l.tooltip_text = str(trait_["aide"])
	var pris: Array = diplo.gloire.trophees()
	for i in mini(4, pris.size()):
		_image(l, "ui/voisins/blason_%d_petit.png" % int(pris[i]["b"]), 16.0, Gloire.mot("trophees"))
	if not c.parti():
		var b := _bouton(l, ChefDeGuerre.mot("autre"), 56, func():
			if armee.gerer("chef"):
				Sons.interface("ouvrir"))
		b.name = "AutreChef"
		b.tooltip_text = ChefDeGuerre.mot("aide_autre")


func _soin(l: Control, id: String, la: bool, non: String, aide: String) -> void:
	var b := Button.new()
	b.name = id.capitalize()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(36, 32)
	b.tooltip_text = str(Bataille.conf()["textes"][id]) + ". " + aide
	for e in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(e, _plaque(la or e == "hover"))
	l.add_child(b)
	var im := _image(b, "ui/bataille/%s.png" % id, 24.0)
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	im.position = Vector2(6, 4)
	im.size = Vector2(24, 24)
	im.modulate.a = 1.0 if non == "" else 0.45
	b.pressed.connect(func():
		if non != "":
			hud._dire_phrase(str(Donnees.diplomatie["refus"][non]))
		elif armee.gerer(id):
			Sons.interface("ouvrir")
			hud._dire_phrase(b.tooltip_text))


## Une unité (ou toute l'armée, k = 0) : on la voit, on lit sa force, et ses quatre places se touchent.
func _unite(liste: Control, u: Dictionary, de: Array) -> void:
	var cadre := PanelContainer.new()
	cadre.set_meta("unite", int(u["k"]))
	cadre.custom_minimum_size = Vector2(LARGEUR, HAUT)
	cadre.add_theme_stylebox_override("panel", _fond())
	liste.add_child(cadre)
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 5)
	cadre.add_child(l)
	var n := int(u["n"])
	l.add_child(Montres.new(_montres(de, n), hash([int(u["k"])])))
	var solo: bool = int(armee.palier()["taille"]) == 1 and int(u["k"]) != 0
	_libelle(l, str(t["tous"]) if int(u["k"]) == 0 else armee.nom(u), (str(t["homme"]) if solo else str(t["groupe"]) % n), 84.0)
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 2)
	l.get_child(-1).add_child(f)
	f.add_child(Puissance.new(Armee.force(de) / maxi(1, n)))
	_anciens(f, de, n)
	for p in Donnees.armee["places"]:
		_place(l, u, de, p, n)


## La phalère du plus haut rang de l'unité, et combien d'anciens elle compte.
func _anciens(l: Control, de: Array, n: int) -> void:
	var dit := []
	var haut := 0
	var tous := 0
	for r in range(1, Armee.rangs().size()):
		var k: int = de.reduce(func(s, u): return s + Armee.grades(u, r), 0)
		if k > 0:
			haut = r
			tous += k
			dit.append(str(t["anciens"]) % [Armee.rangs()[r]["nom"], k])
	if haut == 0:
		return
	var im := _image(l, str(Armee.rangs()[haut]["icone"]) + "_petit.png", 12.0, "\n".join(dit))
	im.name = "Anciens"
	if n > 1:
		_petit(_mot(l, str(tous), "sable_3")).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Un nom et sa ligne en dessous, assez claire pour le cuir et le bronze des rangées.
func _libelle(l: Control, haut: String, bas: String, large: float) -> void:
	_mots(l, haut, bas, large)
	if bas != "":
		l.get_child(-1).get_child(1).add_theme_color_override("font_color", hud._encre("sable_3"))


func _fond() -> StyleBox:
	var s: StyleBox = hud._theme.get_stylebox("normal", "Button").duplicate()
	s.set_content_margin_all(3)
	return s


## Trois hommes au plus pour toute l'unité, du mieux au moins bien équipé.
func _montres(de: Array, n: int) -> Array:
	return armee.tenues(mini(3, n), {"unites": de})


func _place(l: Control, u: Dictionary, de: Array, p: Dictionary, n: int) -> void:
	var compte := _compte(de, str(p["id"]))
	var porte: int = compte.values().reduce(func(s, x): return s + x, 0)
	var ids := compte.keys()
	ids.sort_custom(func(a, b): return compte[a] > compte[b])
	var b := Button.new()
	b.name = "Place_" + str(p["id"])
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(36, 36)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = str(p["nom"])
	for etat in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(etat, _plaque(etat == "hover"))
	b.pressed.connect(func(): _aller({"page": "armee", "k": int(u["k"]), "place": str(p["id"]), "y": hud._panneau_arg.get("y", 0) if hud._panneau_arg is Dictionary else 0}))
	l.add_child(b)
	var im := _image(b, _dessin(ids[0]) if porte > 0 else str(p["vide"]), 18.0)
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if n == 1:
		im.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		im.position = Vector2(6, 6)
		im.size = Vector2(24, 24)
		return
	im.position = Vector2(9, 2)
	im.size = Vector2(18, 18)
	var mot := _a_l_encre(_petit(_mot(b, _sur(porte, n))))
	mot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	mot.offset_top = -14
	mot.offset_bottom = -2
	mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if porte < n and porte > 0:
		mot.add_theme_color_override("font_color", Donnees.couleur("garance_1"))


## « 7 / 10 » ; au-delà de quelques dizaines, une part se lit mieux que deux grands nombres.
func _sur(porte: int, n: int) -> String:
	return str(t["sur"]) % [porte, n] if n < 100 else "%d %%" % floori(100.0 * porte / n)


static func _compte(de: Array, place: String) -> Dictionary:
	var res := {}
	for u in de:
		for id in u["eq"].get(place, {}):
			res[id] = int(res.get(id, 0)) + int(u["eq"][place][id])
	return res


static func _dessin(id: String) -> String:
	return str(Donnees.ressources[id].get("dessin_sac", Donnees.icone_ressource(id)))


# ------------------------------------------------------------------ une place : ce que l'entrepôt propose
func _une_place(boite: Control, k: int, place: String) -> void:
	var de: Array = armee.unites() if k == 0 else [armee.unite(k)]
	var n := Armee.hommes(de)
	var nom_place := ""
	for p in Donnees.armee["places"]:
		if p["id"] == place:
			nom_place = str(p["nom"])
	hud._titre(boite, str(t["choisir"]) % [str(t["tous"]) if k == 0 else armee.nom(de[0]), nom_place])
	var compte := _compte(de, place)
	var defile := Defile.new()
	defile.name = "Pieces"
	var liste := VBoxContainer.new()
	liste.add_theme_constant_override("separation", 3)
	defile.add_child(liste)
	boite.add_child(defile)
	for id in armee.connues(place):
		_piece(liste, k, place, id, int(compte.get(id, 0)), n)
	if liste.get_child_count() == 0:
		hud._ligne(liste, _a_apprendre(place), "ciel_3", LARGEUR)
	defile.custom_minimum_size = Vector2(LARGEUR + 8.0, minf(liste.get_child_count() * (HAUT + 3.0), hud.place_fenetre().y - 130.0))
	if place == "bouclier" and de.all(func(u): return Armee.capacite(u, place) == 0):
		_petit(hud._ligne(boite, str(t["deux_mains"]), "sable_3", LARGEUR)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pied := HBoxContainer.new()
	pied.alignment = BoxContainer.ALIGNMENT_CENTER
	pied.add_theme_constant_override("separation", 8)
	boite.add_child(pied)
	_bouton(pied, str(v["retour_liste"]), 80, _revenir).name = "Retour"
	if not compte.is_empty():
		_bouton(pied, str(t["rendre"]), 80, func():
			armee.equiper(k, place, "")
			_revenir()).name = "Rendre"


func _revenir() -> void:
	_aller({"page": "armee", "y": hud._panneau_arg.get("y", 0) if hud._panneau_arg is Dictionary else 0})


func _a_apprendre(place: String) -> String:
	var ids := Armee.pieces_de(place)
	var savoir := str(Armee.recette_de(ids[-1]).get("requiert", {}).get("technologie", ""))
	return str(t["apprendre"]) % str(Donnees.technologies_par_id.get(savoir, {}).get("nom", ""))


## Une pièce : ce qu'il y en a, sa force ; on l'équipe, ou on la commande aux artisans de la cité.
func _piece(liste: Control, k: int, place: String, id: String, portees: int, n: int) -> void:
	var dispo := armee.dispo(id)
	var cadre := PanelContainer.new()
	cadre.set_meta("piece", id)
	cadre.custom_minimum_size = Vector2(LARGEUR, HAUT)
	cadre.add_theme_stylebox_override("panel", _fond())
	liste.add_child(cadre)
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 5)
	cadre.add_child(l)
	var socle := PanelContainer.new()
	socle.add_theme_stylebox_override("panel", _plaque(portees > 0))
	socle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_child(socle)
	_image(socle, _dessin(id), 24.0)
	var nom := Donnees.nom_ressource(id)
	var bas := str(t["entrepot"]) % dispo if dispo > 0 else str(t["rien"])
	if Etat.creatif:
		bas = ""
	var commande := int(armee.commandes().get(id, 0))
	if commande > 0:
		var non := armee.empeche(id)
		bas = str(t["commande"]) % commande
		if non.has("lieu"):
			bas = str(t["attend_lieu"]) % str(Donnees.objets.get(non["lieu"], {}).get("nom", non["lieu"]))
		elif non.has("manque"):
			bas = str(t["attend"]) % ", ".join(non["manque"].map(func(m): return Donnees.nom_ressource(m)))
	_libelle(l, nom.left(1).to_upper() + nom.substr(1), bas, 118.0)
	l.get_child(-1).add_child(Puissance.new(Armee.force_piece(id) if place == "arme" else Armee.force_piece(id) * 4.0))
	if portees > 0 and n > 1:
		_petit(_mot(l, _sur(portees, n), "sable_3")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var manque := n - portees - (0 if Etat.creatif else dispo)
	if (commande > 0 or manque > 0) and Armee.recette_connue(id) and not Etat.creatif:
		var c := _bouton(l, str(t["annuler"]) if commande > 0 else str(t["commander"]) % manque, 74, func():
			armee.commander(id, 0 if commande > 0 else manque)
			_consigner(k, place, id, commande == 0))
		c.name = "Commander"
		_petit_bouton(c)
	if dispo > 0 and portees < n:
		var b := _bouton(l, str(t["equiper"]), 58, func():
			if armee.equiper(k, place, id):
				Sons.interface("ouvrir")
				_revenir())
		b.name = "Equiper"


## Ce qu'on commande est destiné à cette unité : elle le prendra à mesure que les artisans le livrent.
func _consigner(k: int, place: String, id: String, oui: bool) -> void:
	if oui:
		armee.equiper(k, place, id)


func _petit_bouton(b: Button) -> void:
	b.add_theme_font_size_override("font_size", 8)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# ------------------------------------------------------------------ ce que vaut un homme : des lames, une à une
class Puissance extends Control:
	const PAS := 7.0
	var _f := 1.0

	func _init(f: float) -> void:
		_f = f
		custom_minimum_size = Vector2(PAS * 5.0, 5)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in 5:                        # une barre pour un demi-homme bien armé
			var plein := clampf(_f * 2.0 - i, 0.0, 1.0)
			draw_rect(Rect2(i * PAS, 1, PAS - 1.5, 3), Donnees.couleur("nuit_1"))
			if plein > 0.0:
				draw_rect(Rect2(i * PAS + 0.5, 1.5, (PAS - 2.5) * plein, 2), Donnees.couleur("bronze_5"))


## Une jauge pleine de 0 à 1 : verte, dorée, puis rouge.
class Niveau extends Control:
	var _u := 0.0

	func _init(u: float) -> void:
		_u = clampf(u, 0.0, 1.0)
		custom_minimum_size = Vector2(46, 5)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(0, 1, 46, 4), Donnees.couleur("nuit_1"))
		draw_rect(Rect2(0.5, 1.5, 45.0 * _u, 3), Donnees.couleur("vegetation_4" if _u > 0.5 else "bronze_5" if _u > 0.28 else "fruit_2"))


# ------------------------------------------------------------------ les soldats, tels qu'on les verra se battre
class Montres extends Control:
	func _init(tenues: Array, graine: int) -> void:
		custom_minimum_size = Vector2(26 if tenues.size() == 1 else 46, 38)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		for i in range(tenues.size() - 1, -1, -1):
			var s := Troupe.Soldat.new()
			var p := Vector2(13 + i * 10.0, 36 - (i % 2) * 2.0)
			if tenues.any(func(h): return int(h.get("rang", 0)) > 0):      # la place de leurs panaches
				p.y += 6.0
			add_child(s)
			s.configurer(hash([graine, i]), {"p": p, "de": p, "blason": 0, "geste": "", "vers": Vector2.DOWN}.merged(Troupe.habits(tenues[i])), 0.0)
			s.modulate.a = 1.0
