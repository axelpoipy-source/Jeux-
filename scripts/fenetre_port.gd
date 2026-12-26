class_name FenetrePort
extends FenetreVoisins
## Fenêtre du port (data/marine.json) : ses navires, où ils en sont et ce qu'on peut en faire, puis ceux qu'on
## peut mettre en chantier. On l'ouvre en touchant le port, à pied ou d'en haut. Argument : null (tout), ou
## {"k": numéro} pour un navire. La logique est dans scripts/marine.gd.

const VIGNETTE := Vector2(96, 60)

var m: Node
var mots: Dictionary


func _init(h: CanvasLayer) -> void:
	super(h)
	m = h.partie.monde.cite.marine
	mots = Marine.conf()["voir"]


func remplir(boite: Control, _arg) -> void:
	boite.add_theme_constant_override("separation", 4)
	_tableau_du_port(boite)
	var defile := Defile.new()
	defile.name = "Liste"
	var liste := VBoxContainer.new()
	liste.add_theme_constant_override("separation", 3)
	defile.add_child(liste)
	boite.add_child(defile)
	var flotte: Array = m.navires().duplicate()
	flotte.reverse()
	if not flotte.is_empty():
		_intertitre(liste, str(mots["flotte"]))
	for n in flotte:
		_navire(liste, n)
	_intertitre(liste, str(mots["cale"]))
	var types: Array = m.types_connus()
	types.reverse()                             # le plus récent d'abord
	for t in types:
		_type(liste, t)
	defile.custom_minimum_size = Vector2(LARGEUR + 8.0, hud.place_fenetre().y - 136.0)
	_refaire_quand_ca_change(boite)


func _refaire_quand_ca_change(boite: Control) -> void:
	var refaire := func():
		if is_instance_valid(boite) and hud._panneau_nom == "port":
			hud._remplir(hud._panneau_arg)
	m.change.connect(refaire, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	boite.tree_exiting.connect(func():
		if m.change.is_connected(refaire):
			m.change.disconnect(refaire))


## Le port et sa flotte vus d'en haut, le nom écrit dessus ; sur la bande sombre du bas, les marins et la pêche.
func _tableau_du_port(boite: Control) -> void:
	var bas := _bandeau(boite, "ui/marine/tableau_port.png", str(mots["titre"]), 70.0, 18.0)
	_a_bord(bas.get_parent(), "tableau_port")
	var l := _rangee(bas, 0.0)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	if m.port() != null and not m.relie():
		_image(l, "ui/icone_route.png", 16.0)
		_mot_du_bas(l, str(Marine.conf()["refus"]["relie"]), "fruit_2")
		return
	var marins := int(m.cite.metiers().get("marin", 0))
	_image(l, "ui/marine/ancre_petit.png", 16.0)
	_mot_du_bas(l, str(mots["marins"]) % [marins, m.postes()], "ciel_4" if m.equipage() >= 1.0 else "fruit_2")
	_image(l, "ui/marine/poissons_petit.png", 16.0)
	_mot_du_bas(l, str(mots["peche"]) % roundi(m.rations_par_jour()), "ciel_4")


## Les gens de l'image, dans l'habit que l'on porte à terre à cette époque.
func _a_bord(vue: Control, nom: String) -> void:
	var gens := TextureRect.new()
	gens.name = "Gens"
	gens.texture = Donnees.texture("ui/marine/gens/%s_%s.png" % [nom, m.flotte.Navire.epoque_a_bord()])
	gens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vue.add_child(gens)
	vue.move_child(gens, 0)


func _mot_du_bas(l: Control, texte: String, couleur: String) -> void:
	_petit(_mot(l, texte, couleur)).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _intertitre(liste: Control, texte: String) -> void:
	var t: Label = hud._ligne(liste, texte, "sable_3", LARGEUR)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 9)


## Une carte claire : le navire peint en mer, deux lignes de mots, et de la place à droite pour les gestes.
func _carte_navire(liste: Control, id: String, canons: bool, haut: String, bas: String) -> Array:
	var carte := PanelContainer.new()
	carte.add_theme_stylebox_override("panel", _plaque())
	carte.custom_minimum_size.x = LARGEUR
	carte.set_meta("navire", id)
	liste.add_child(carte)
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 6)
	carte.add_child(l)
	var nom := "grand_%s%s" % [id, "_canons" if canons else ""]
	var vue := _encadrer(l, Donnees.texture("ui/marine/%s.png" % nom))
	vue.custom_minimum_size = VIGNETTE
	_a_bord(vue, nom)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 0)
	l.add_child(col)
	var large := LARGEUR - VIGNETTE.x - 118.0
	_a_l_encre(hud._ligne(col, haut, "ciel_4", large)).add_theme_font_size_override("font_size", 10)
	if bas != "":
		_a_l_encre(_petit(hud._ligne(col, bas, "ciel_4", large)))
	return [l, col]


func _navire(liste: Control, n: Dictionary) -> void:
	var t: Dictionary = Marine.type(n["t"])
	var x: Dictionary = m.en_voyage(n)
	var ou := str(mots["a_quai"])
	if not Marine.fini(n):
		ou = str(mots["en_chantier"]) % int(float(n["fait"]) * 100.0)
	elif not x.is_empty():
		ou = str(mots["en_mer"]) % str(diplo.voisin(x["v"]).get("nom", ""))
	elif t["genre"] == "peche":
		ou = str(mots["a_la_peche"]) if m.rations_par_jour() > 0.0 else str(mots["a_quai"])
	var arme: bool = n.get("canons", false)
	var c := _carte_navire(liste, n["t"], arme, str(t["nom"]), ou)
	_chiffres(c[1], _ce_qu_il_porte(t, arme))
	var gestes := VBoxContainer.new()
	gestes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c[0].add_child(gestes)
	if Marine.fini(n) and t["genre"] != "peche" and x.is_empty():       # vers qui : on le choisit parmi les voisins
		_bouton(gestes, str(mots["envoyer"]), 92, func(): hud._ouvrir("voisins")).set_meta("envoyer", int(n["k"]))
	if t.has("canons") and not arme:
		var pourquoi: String = m.refus_canons(n)
		var b := _bouton(gestes, str(mots["armer"]), 92, func():
			if m.ordonner("canons", int(n["k"])):
				Sons.interface("ouvrir"), pourquoi == "")
		b.icon = Donnees.texture("ui/marine/canon_petit.png")
		b.add_theme_constant_override("icon_max_width", 16)
		b.set_meta("canons", int(n["k"]))
		if b.disabled:
			hud.expliquer(b, func(): return pourquoi)
		_cout(gestes, t["canons"]["cout"])


func _type(liste: Control, t: Dictionary) -> void:
	var pourquoi: String = m.refus(t["id"])
	var c := _carte_navire(liste, t["id"], false, str(t["nom"]), str(t["aide"]))
	_chiffres(c[1], _ce_qu_il_porte(t, t.has("canons")))
	var gestes := VBoxContainer.new()
	gestes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c[0].add_child(gestes)
	var b := _bouton(gestes, str(mots["lancer"]), 92, func():
		if m.ordonner("construire", 0, t["id"]):
			Sons.interface("ouvrir"), pourquoi == "")
	b.set_meta("construire", t["id"])
	if b.disabled:
		hud.expliquer(b, func(): return pourquoi)
	_cout(gestes, t["cout"])


## Marins à bord, poisson, marchandises, soldats, canons : une petite image et un nombre chacun.
func _ce_qu_il_porte(t: Dictionary, canons: bool) -> Array:
	var r := [["ui/marine/ancre_petit.png", str(int(t["equipage"]))]]
	if t.has("rations"):
		r.append(["ui/marine/poissons_petit.png", str(mots["par_jour"]) % int(t["rations"])])
	if t.has("soute"):
		r.append(["ui/ressources/pot.png", str(int(t["soute"]))])
	if int(t.get("troupe", 0)) > 0:
		r.append(["ui/voisins/soldat.png", str(int(t["troupe"]))])
	if canons:
		r.append(["ui/marine/canon_petit.png", str(int(t["canons"]["n"]))])
	return r


func _chiffres(boite: Control, paires: Array) -> void:
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 6)
	boite.add_child(l)
	for p in paires:                                       # le nombre colle à son image, pas à la suivante
		var paire := HBoxContainer.new()
		paire.add_theme_constant_override("separation", 1)
		l.add_child(paire)
		_image(paire, p[0], 12.0 if "ressources" in p[0] else 16.0)
		_a_l_encre(_petit(_mot(paire, p[1]))).size_flags_vertical = Control.SIZE_SHRINK_CENTER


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
		var manque: bool = m.cite.perils.a_de_quoi(id) < int(cout[id])
		var r: HBoxContainer = hud._rangee_ressources(grille, {id: cout[id]}, "fruit_1" if manque else "brun_1", manque)
		for l in r.find_children("*", "Label", true, false):
			l.add_theme_font_size_override("font_size", 8)
			l.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
