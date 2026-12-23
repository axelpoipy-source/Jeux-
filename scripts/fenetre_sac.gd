extends VBoxContainer
## Fenêtre du sac (refaite à la demande d'Axel, 23/12) : à gauche le personnage tel qu'il est vêtu, avec
## un emplacement par partie du corps et ce que sa tenue arrête du froid et de la chaleur ; à droite ce
## que contient le sac, puis la fiche de la chose touchée. Toucher un vêtement l'enfile, toucher un
## emplacement l'enlève ; on peut aussi glisser. Réglages : data/inventaire.json « tenue ».

const NICHE := Vector2(84, 124)
const PIEDS := 111.0             # où le personnage pose les pieds dans la niche
const GRAND := 3.0

var hud: Node
var _conf: Dictionary = {}
var _grille: GridContainer
var _defile: ScrollContainer


func construire(h: Node) -> void:
	hud = h
	name = "Sac"
	_conf = Donnees.inventaire.get("tenue", {})
	add_theme_constant_override("separation", 3)
	_en_tete()
	add_child(hud._motif("ui/sac_frise.png", Vector2(0, 6)))
	var corps := HBoxContainer.new()
	corps.add_theme_constant_override("separation", 5)
	add_child(corps)
	var gauche := VBoxContainer.new()
	gauche.add_theme_constant_override("separation", 9)
	corps.add_child(gauche)
	_personnage(gauche)
	_protections(gauche)
	corps.add_child(hud._motif("ui/sac_cordon.png", Vector2(4, 0)))
	var droite := VBoxContainer.new()
	droite.add_theme_constant_override("separation", 4)
	corps.add_child(droite)
	_contenu(droite)
	_fiche(droite)


func _largeur_gauche() -> float:
	return NICHE.x + 2 * (_cote() + 4)


func _cote() -> float:
	return float(_conf.get("case", 26))


## Le nom du personnage au-dessus de lui ; le sac et ce qu'il pèse au-dessus du contenu.
func _en_tete() -> void:
	var tete := HBoxContainer.new()
	tete.add_theme_constant_override("separation", 6)
	add_child(tete)
	var nom := Label.new()
	nom.text = str(Etat.membre(Etat.id_meneur()).get("nom", ""))
	nom.custom_minimum_size.x = _largeur_gauche()
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom.clip_text = true
	nom.add_theme_color_override("font_color", Donnees.couleur(hud._habillage().get("titre", "ciel_4")))
	tete.add_child(nom)
	var ic := TextureRect.new()
	ic.texture = Donnees.texture("ui/icone_sac.png")
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.custom_minimum_size.x = 20
	tete.add_child(ic)
	tete.add_child(JaugePoids.creer("ui/poids.png", Etat.poids_sac(), Etat.capacite_sac(), "Poids porté", Donnees.couleur("sable_3"), 88.0))


# ------------------------------------------------------------------ le personnage et sa tenue
func _personnage(parent: Control) -> void:
	var scene := Control.new()
	scene.name = "Tenue"
	scene.custom_minimum_size = Vector2(_largeur_gauche(), NICHE.y)
	parent.add_child(scene)
	var fond := TextureRect.new()
	fond.texture = Donnees.texture("ui/tenue_niche.png")
	fond.position = Vector2(_cote() + 4, 0)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.add_child(fond)
	var ou := Vector2(_largeur_gauche() / 2, PIEDS)
	fond.draw.connect(func():
		var c := Donnees.couleur("nuit_1")
		c.a = 0.4
		fond.draw_set_transform(ou - fond.position - Vector2(0, 2), 0.0, Vector2(1.0, 0.28))
		fond.draw_circle(Vector2.ZERO, 21.0, c))
	var m := Etat.membre(Etat.id_meneur())
	if not m.is_empty():
		var sp := Apparence.sprite_membre(m, Etat.vetement_porte(m), Etat.est_adulte(m))
		sp.position = ou
		sp.scale = Vector2(GRAND, GRAND)
		sp.play(FabriqueSprites.nom(sp, "idle", "face"))
		scene.add_child(sp)
	for cote in ["gauche", "droite"]:
		var places: Array = Etat.emplacements_tenue().filter(func(e): return e["cote"] == cote)
		var pas := NICHE.y / places.size()
		for i in places.size():
			var c := _emplacement(places[i])
			c.position = Vector2(0.0 if cote == "gauche" else _largeur_gauche() - _cote(), pas * (i + 0.5) - _cote() / 2).round()
			scene.add_child(c)


func _emplacement(e: Dictionary) -> Button:
	var id := str(Etat.tenue.get(e["id"], ""))
	if id != "" and not Etat.est_porte(id):
		id = ""
	var c: Button = hud._case_sac(Donnees.dessin_ressource(id) if id != "" else Donnees.texture(e["vide"]), 0, id != "", _cote(), _toucher_emplacement.bind(e))
	c.name = "Emplacement_" + str(e["id"])
	c.size = c.custom_minimum_size
	c.set_meta("emplacement", e["id"])
	c.tooltip_text = "%s · %s" % [e["nom"], Donnees.nom_ressource(id)] if id != "" else str(e["nom"])
	if id == "":
		c.get_child(0).modulate.a = 0.4
	c.set_drag_forwarding(
		func(_p):
			if id == "":
				return null
			var d := BarreInventaire.paquet(c, id)
			d["emplacement"] = e["id"]
			return d,
		func(_p, d): return d is Dictionary and Etat.se_porte(str(d.get("ressource", ""))) == e["id"],
		func(_p, d): _enfiler(str(d["ressource"])))
	return c


## Toucher un emplacement garni enlève ce qu'il porte. Vide, il montre dans le sac ce qui s'y met.
func _toucher_emplacement(e: Dictionary) -> void:
	var id := str(Etat.tenue.get(e["id"], ""))
	if Etat.est_porte(id):
		_enlever(e["id"])
		return
	var vues := false
	for c in _grille.get_children():
		if c.has_meta("ressource") and Etat.se_porte(c.get_meta("ressource")) == e["id"]:
			if not vues:
				_defile.ensure_control_visible(c)
			vues = true
			var tw: Tween = c.create_tween().set_loops(3)
			tw.tween_property(c, "modulate", Color(1.7, 1.6, 1.3), 0.14)
			tw.tween_property(c, "modulate", Color.WHITE, 0.14)
	if not vues:
		Etat.refuser(str(e.get("rien", "")))


func _enlever(e: String) -> void:
	hud._sac_choix = str(Etat.tenue.get(e, ""))
	if Etat.enlever(e):
		Sons.interface("fermer")


func _enfiler(id: String) -> void:
	hud._sac_choix = id
	if Etat.porter(id):
		Sons.interface("ouvrir")


## Froid et chaleur : une pastille par niveau que la tenue arrête, cerclée de rouge pour un niveau qui
## passe en ce moment.
func _protections(parent: Control) -> void:
	var m := Etat.membre(Etat.id_meneur())
	if m.is_empty():
		return
	var rang := HBoxContainer.new()
	rang.name = "Protections"
	rang.alignment = BoxContainer.ALIGNMENT_CENTER
	rang.add_theme_constant_override("separation", 10)
	parent.add_child(rang)
	for type in ["froid", "chaleur"]:
		var tenu := Etat.protection_portee(m, type)
		var ici := int(Etat.climat_membres.get(int(m["id"]), {}).get(type, 0))
		var p := Pastilles.new()
		p.icone = Donnees.texture("ui/ressenti_%s.png" % type)
		p.tenu = tenu
		p.ici = ici
		p.total = maxi(int(_conf.get("niveaux", 3)), maxi(tenu, ici))
		p.teinte = "eau_2" if type == "froid" else "sable_2"
		p.custom_minimum_size = Vector2(13 + p.total * 9, 12)
		var mot := "froid" if type == "froid" else "chaleur"
		p.tooltip_text = "Ta tenue te protège de tout le %s d'ici" % mot if type == "froid" else "Ta tenue te protège de toute la chaleur d'ici"
		if ici > tenu:
			p.tooltip_text = "Il fait trop %s ici pour ta tenue" % ("froid" if type == "froid" else "chaud")
		elif ici == 0:
			p.tooltip_text = "Protection contre %s" % ("le froid" if type == "froid" else "la chaleur")
		rang.add_child(p)


class Pastilles extends Control:
	var icone: Texture2D
	var tenu := 0
	var ici := 0
	var total := 3
	var teinte := "eau_2"

	func _draw() -> void:
		draw_texture(icone, Vector2(0, roundf((size.y - icone.get_height()) / 2)))
		for i in total:
			var r := Rect2(13 + i * 9, 2, 7, 8)
			var manque := i >= tenu and i < ici
			draw_rect(r, Donnees.couleur("ocre_rouge_4" if manque else "nuit_1"))
			draw_rect(r.grow(-1), Donnees.couleur(teinte if i < tenu else ("ocre_rouge_1" if manque else "terre_1")))
			if i < tenu:
				draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(5, 1)), Donnees.couleur("ciel_4"))


# ------------------------------------------------------------------ le contenu du sac
func _contenu(parent: Control) -> void:
	var cote := float(Donnees.inventaire.get("case", 23))
	_defile = ScrollContainer.new()
	_defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(_defile)
	_grille = hud.grille_inventaire(_defile, hud._toucher_sac, Callable(), -1, null, cote)
	var mieux := Etat.vetement_conseille()
	for c in _grille.get_children():
		var id := str(c.get_meta("ressource", ""))
		# du sac à la barre du bas ou sur le personnage, et retour au sac, en glissant
		c.set_drag_forwarding(func(_p): return BarreInventaire.paquet(c, id) if id != "" else null,
			func(_p, d): return d is Dictionary and (d.get("case", "") != "" or d.has("emplacement")), _recevoir)
		if id == "":
			continue
		hud.appui_long(c, hud._vers_la_barre.bind(id))
		if id == mieux:
			c.add_child(_fleche(cote))
	var colonnes := _grille.columns
	var rangs := ceili(_grille.get_child_count() / float(colonnes))
	var visibles := mini(rangs, int(Donnees.inventaire.get("rangs_visibles", 5)))
	var barre := 10.0 if rangs > visibles else 0.0
	_defile.custom_minimum_size = Vector2(colonnes * (cote + 2) - 2 + barre, visibles * (cote + 2) - 2)
	# la fenêtre se refait à chaque geste : la liste reste où on l'avait laissée
	_defile.get_v_scroll_bar().value_changed.connect(func(v): hud._sac_defile = int(v))
	_rendre_place.call_deferred(hud._sac_defile)


func _rendre_place(v: int) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(_defile):
		_defile.scroll_vertical = v


func _recevoir(_p: Vector2, d: Dictionary) -> void:
	if d.has("emplacement"):
		_enlever(d["emplacement"])
	else:
		Etat.desequiper(d["case"])


## Petite flèche verte : ce vêtement irait mieux au temps qu'il fait.
func _fleche(cote: float) -> Control:
	var f := Control.new()
	f.name = "Mieux"
	f.size = Vector2(cote, cote)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.draw.connect(func():
		var o := Vector2(cote - 10, 2)
		for passe in [["nuit_1", 1.0], ["vegetation_5", 0.0]]:
			var g: float = passe[1]
			var c := Donnees.couleur(passe[0])
			for i in 4:
				f.draw_rect(Rect2(o + Vector2(3 - i, i), Vector2(1 + 2 * i, 1)).grow(g), c)
			f.draw_rect(Rect2(o + Vector2(2, 4), Vector2(3, 3)).grow(g), c))
	return f


# ------------------------------------------------------------------ la chose touchée
## Son nom, son poids et à quoi elle sert ; à droite, de quoi s'alléger. Au camp : tout ranger, ouvrir la
## réserve ; ailleurs : poser à terre la chose touchée (une à une, toute la pile avec Ctrl ou un appui
## long).
func _fiche(parent: Control) -> void:
	var pied := HBoxContainer.new()
	pied.name = "PiedDuSac"
	pied.add_theme_constant_override("separation", 4)
	parent.add_child(pied)
	var id: String = hud._sac_choix if Etat.quantite_sac(hud._sac_choix) > 0 else ""
	var texte := VBoxContainer.new()
	texte.add_theme_constant_override("separation", -2)
	texte.custom_minimum_size = Vector2(0, 32)
	texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pied.add_child(texte)
	if id != "":
		var nom := Donnees.nom_ressource(id)
		_ecrire(texte, "%s · %s" % [nom.left(1).to_upper() + nom.substr(1), JaugePoids.en_clair(Etat.poids(id))], 10, "sable_3", 1)
		_ecrire(texte, str(Donnees.ressources.get(id, {}).get("description", "")), 8, "ciel_4", 2)
	pied.child_entered_tree.connect(func(b): b.size_flags_vertical = Control.SIZE_SHRINK_CENTER)
	var partie: Node = hud.partie
	if partie == null or not ("camp" in partie) or partie.camp == null:
		return
	if Etat.au_camp:
		hud._bouton_pied(pied, "Vider", "ui/reserve_vider.png", "Vider son sac dans la réserve (sauf outils et vêtements)", func(_n):
			return hud.vider_le_sac())
		hud._bouton_pied(pied, "Reserve", "ui/reserve_ouvrir.png", "Ouvrir la réserve du camp", func(_n):
			var zones: Array = partie.camp.depots()
			if not zones.is_empty():
				hud.ouvrir_reserve.call_deferred(zones[0])
			return true)
		return
	var libre := id != "" and Etat.quantite_libre(id) > 0
	var b: Button = hud._bouton_pied(pied, "Poser", "ui/poser_a_terre.png",
		"Poser à terre : " + Donnees.nom_ressource(id) if libre else "Touche une chose du sac pour la poser à terre", func(n):
			return partie.camp.poser_a_terre(id, mini(n, Etat.quantite_libre(id))))
	b.disabled = not libre
	b.modulate.a = 1.0 if libre else 0.5
	hud.expliquer(b, func(): return hud.mot_refus("poser" if id == "" else "deja_porte"))


func _ecrire(parent: Control, texte: String, corps: int, couleur: String, lignes: int) -> void:
	if texte == "":
		return
	var l := Label.new()
	l.text = texte
	l.add_theme_font_size_override("font_size", corps)
	l.add_theme_color_override("font_color", hud._encre(couleur))
	l.add_theme_constant_override("line_spacing", -2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if lignes > 1 else TextServer.AUTOWRAP_OFF
	l.max_lines_visible = lignes
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(l)
