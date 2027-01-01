extends VBoxContainer
## Fenêtre du marchand (caravane, convoi, comptoir). Axel, 24/12 : « C'est pas très clair les prix ».
## À gauche, l'étal : une case par marchandise. À droite, les prix de celle qu'on a choisie, un par
## rangée : ce que tu donnes (et ce que tu en as, en vert ou en rouge), une flèche, ce que tu reçois,
## et le bouton. Tout se déduit des offres du poste (data/commerce.json).

const CASE := 32.0
const RANGEE := 30.0

var hud: Node
var poste: Node


func construire(h: Node, p: Node) -> void:
	hud = h
	poste = p
	add_theme_constant_override("separation", 4)
	var nom := str(p.def.get("nom", Langue.t("Marchand")))
	hud._titre(self, nom.left(1).to_upper() + nom.substr(1))
	if hud.partie.monde.get("ames") != null and hud.partie.monde.ames.fiche(p) != null and not Etat.invite:
		var b := Button.new()
		b.name = "Parler"
		b.text = Langue.t("Parler")
		b.icon = Donnees.texture("ui/icone_aide.png")
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size = Vector2(70, hud.pour_agrandir(20))
		b.pressed.connect(func(): hud.ouvrir_causerie(p))
		add_child(b)
	var offres := sans_les_moins_bonnes(poste.offres())
	var marchandises := en_vente(offres)
	if marchandises.is_empty():
		return
	var choisie := str(p.get_meta("marchandise", ""))
	if not choisie in marchandises:
		# à l'ouverture, une marchandise qu'on a de quoi payer
		choisie = marchandises[0]
		for id in marchandises:
			if _payable(offres, id):
				choisie = id
				break

	var corps := HBoxContainer.new()
	corps.add_theme_constant_override("separation", 10)
	add_child(corps)

	var gauche := VBoxContainer.new()
	gauche.add_theme_constant_override("separation", 1)
	corps.add_child(gauche)
	var etal := GridContainer.new()
	etal.name = "Etal"
	etal.columns = 2
	etal.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	etal.add_theme_constant_override("h_separation", 3)
	etal.add_theme_constant_override("v_separation", 3)
	gauche.add_child(etal)
	for id in marchandises:
		var c: Button = hud._case_sac(null, 0, id == choisie, CASE, func():
			poste.set_meta("marchandise", id)
			poste.set_meta("defilement", 0)
			hud._remplir.call_deferred(poste))
		c.name = id
		c.tooltip_text = Donnees.nom_ressource(id)
		var ic := _image(id, CASE - 10)
		ic.position = Vector2(5, 5)
		ic.size = Vector2(CASE - 10, CASE - 10)
		c.add_child(ic)
		if not _payable(offres, id):
			ic.modulate = Color(1, 1, 1, 0.45)
		etal.add_child(c)
	# le nom de la marchandise choisie, et ce qu'on en a déjà
	var nom_choisie := _mot(gauche, Donnees.nom_ressource(choisie), 9, "ciel_4")
	nom_choisie.name = "Nom"
	nom_choisie.text = nom_choisie.text.left(1).to_upper() + nom_choisie.text.substr(1)
	var deja := _mot(gauche, Langue.t("tu as ") + _combien(choisie, Etat.disponible(choisie)), 8, "ciel_3")
	for l in [nom_choisie, deja]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = CASE * 2 + 3

	var droite := VBoxContainer.new()
	droite.add_theme_constant_override("separation", 3)
	corps.add_child(droite)
	var tete := HBoxContainer.new()
	droite.add_child(tete)
	_mot(tete, Langue.t("Tu donnes"), 9, "ciel_3").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mot(tete, Langue.t("Tu reçois"), 9, "ciel_3").custom_minimum_size.x = LARGEUR_RECU + 6 + LARGEUR_BOUTON

	var liste := VBoxContainer.new()
	liste.name = "Prix"
	liste.add_theme_constant_override("separation", 3)
	var prix := offres.filter(func(t): return t.get("sortie", {}).has(choisie))
	# d'abord ce qu'on peut payer ; à égalité, l'ordre de l'étal
	prix = prix.filter(func(t): return Etat.possede(t["entree"])) + prix.filter(func(t): return not Etat.possede(t["entree"]))
	for t in prix:
		liste.add_child(_rangee(t, choisie))
	var haut := prix.size() * (RANGEE + 3) - 3
	var place := maxf(RANGEE * 2, hud.place_fenetre().y - 105.0 - (4.0 + hud.pour_agrandir(20) if has_node("Parler") else 0.0))
	var defile := Defile.new()
	defile.custom_minimum_size = Vector2(LARGEUR + (10 if haut > place else 0), minf(haut, place))
	defile.add_child(liste)
	droite.add_child(defile)
	defile.suivre(int(p.get_meta("defilement", 0)), func(y): p.set_meta("defilement", y))


const LARGEUR := 330.0
const LARGEUR_RECU := 78.0
const LARGEUR_BOUTON := 62.0


## Un prix : ce qu'on donne -> ce qu'on reçoit, et le bouton qui conclut.
func _rangee(t: Dictionary, choisie: String) -> Control:
	var ok: bool = Etat.possede(t["entree"])
	var fond := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(Donnees.couleur("sable_3"), 0.13 if ok else 0.04)
	st.border_color = Color(Donnees.couleur("sable_3"), 0.4 if ok else 0.15)
	st.border_width_bottom = 1
	st.content_margin_left = 4
	st.content_margin_right = 4
	fond.add_theme_stylebox_override("panel", st)
	fond.custom_minimum_size = Vector2(LARGEUR, RANGEE)
	fond.mouse_filter = Control.MOUSE_FILTER_PASS
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	fond.add_child(r)

	var donne := HBoxContainer.new()
	donne.add_theme_constant_override("separation", 6)
	donne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(donne)
	for id in t["entree"]:
		var n := int(t["entree"][id])
		var a: int = Etat.disponible(id)
		_chose(donne, id, n, Langue.t("tu as ") + _combien(id, a), "vegetation_4" if a >= n or Etat.creatif else "fruit_2")

	var fleche := TextureRect.new()
	fleche.texture = Donnees.texture("ui/livre_fleche.png")
	fleche.self_modulate = Color(1.82, 2.6, 3.0)      # l'encre du livre, éclaircie en sable (l'orange reste au feu)
	fleche.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	fleche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(fleche)

	var recoit := HBoxContainer.new()
	recoit.add_theme_constant_override("separation", 4)
	recoit.custom_minimum_size.x = LARGEUR_RECU
	r.add_child(recoit)
	# la marchandise choisie d'abord, puis ce qui vient avec
	for id in [choisie] + t["sortie"].keys().filter(func(x): return x != choisie):
		_chose(recoit, id, int(t["sortie"][id]))

	var b := Button.new()
	b.name = "Echanger"
	b.text = Langue.t("Échanger")
	b.add_theme_font_size_override("font_size", 10)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(LARGEUR_BOUTON, hud.pour_agrandir(24))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not ok
	var manque := func() -> String: return Langue.t("Il manque : ") + Etat.manquants(t["entree"])
	b.tooltip_text = "" if ok else manque.call()
	hud.expliquer(b, manque)
	b.pressed.connect(func():
		if poste.echanger(t):
			Sons.interface("ouvrir")
		poste.set_meta("marchandise", choisie)
		hud._remplir.call_deferred(poste))
	r.add_child(b)
	return fond


## Une chose et sa quantité ; dessous, un petit mot (ce qu'on en a). La toucher ouvre sa page du livre.
func _chose(parent: Control, id: String, n: int, dessous := "", couleur := "") -> void:
	var paire := HBoxContainer.new()
	paire.add_theme_constant_override("separation", 2)
	paire.tooltip_text = Donnees.nom_ressource(id)
	parent.add_child(paire)
	hud.au_toucher(paire, hud.ouvrir_ressource.bind(id))
	paire.add_child(_image(id, 20))
	var mots := VBoxContainer.new()
	mots.alignment = BoxContainer.ALIGNMENT_CENTER
	mots.add_theme_constant_override("separation", -3)
	mots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paire.add_child(mots)
	_mot(mots, _combien(id, n), 12, "ciel_4")
	if dessous != "":
		_mot(mots, dessous, 8, couleur)


## « 3 », ou « 100 g » pour un métal qui se pèse.
func _combien(id: String, n: int) -> String:
	var pese := Donnees.texte_pese(id, n) if n > 0 else ""
	return pese if pese != "" else str(n)


func _image(id: String, cote: float) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = Donnees.dessin_ressource(id)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(cote, cote)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic


func _mot(parent: Control, texte: String, taille: int, couleur: String) -> Label:
	var l := Label.new()
	l.text = texte
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", hud._encre(couleur))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


static func _payable(offres: Array, id: String) -> bool:
	return offres.any(func(t): return t.get("sortie", {}).has(id) and Etat.possede(t.get("entree", {})))


## Ce que le marchand vend, dans l'ordre de ses offres.
static func en_vente(offres: Array) -> Array:
	var res := []
	for t in offres:
		for id in t.get("sortie", {}):
			if not id in res:
				res.append(id)
	return res


## Les offres, sans celles qu'une autre bat à tous les coups (elle demande moins des mêmes choses et
## rend au moins autant) : avec les poids, deux peaux valent l'étain qui en coûtait trois et un pot.
static func sans_les_moins_bonnes(offres: Array) -> Array:
	return offres.filter(func(t): return not offres.any(func(m): return _bat(m, t) and not _bat(t, m)))


static func _bat(m: Dictionary, t: Dictionary) -> bool:
	var em: Dictionary = m.get("entree", {})
	var et: Dictionary = t.get("entree", {})
	var sm: Dictionary = m.get("sortie", {})
	var ss: Dictionary = t.get("sortie", {})
	return em.keys().all(func(id): return int(em[id]) <= int(et.get(id, 0))) \
		and ss.keys().all(func(id): return int(ss[id]) <= int(sm.get(id, 0)))
