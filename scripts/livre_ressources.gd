extends "res://scripts/livre_recettes.gd"
## Livre des ressources et des bâtiments (demande d'Axel, 22/12 : « un petit livre avec toutes les
## ressources débloquées, et l'explication de comment l'avoir »). Au sommaire, les chapitres ; à
## gauche, ce que contient le chapitre ouvert ; à droite, la page de la chose touchée : comment l'obtenir (image de ce qui la donne,
## outil, lieux, recette) ou à quoi sert le bâtiment. Toucher un ingrédient ou un outil mène à sa
## page. Contenu déduit des données : scripts/repertoire.gd.

const PAR_PAGE := 7          # lignes d'un chapitre par page, assez hautes pour un doigt
const LARGEUR := 118.0
const BOUTON_SUITE := 13.0

var genre := "ressources"      # ou « batiments »
var ids: Array = []            # ressources (id) ou bâtiments (id de recette)
var choix := ""
var a_venir: Dictionary = {}   # bâtiments d'un savoir à découvrir : leur page se lit d'avance
var neuves: Dictionary = {}    # pages pas encore vues : pastille sur leur case


func ouvrir(h: Node, le_genre: String, liste: Array, choisi: String, a_signaler: Array) -> void:
	genre = le_genre
	ids = liste
	for id in a_signaler:
		neuves[id] = true
	regle = false                  # pages denses : le texte se lit mieux sans lignes
	chapitres = Repertoire.chapitres(genre, ids)
	hud = h
	if choisi in ids:
		choix = choisi
		chapitre = Repertoire.chapitre_de(genre, choix)
	construire(h, maxi(0, contenu().find(choix)) / PAR_PAGE)


## Ouvre la page d'une ressource ou d'un bâtiment, dans son chapitre.
func montrer(id: String) -> void:
	choix = id
	chapitre = Repertoire.chapitre_de(genre, id)
	double = maxi(0, contenu().find(id)) / PAR_PAGE
	_remplir()


func nb_doubles() -> int:
	return 1 if au_sommaire() else maxi(1, ceili(contenu().size() / float(PAR_PAGE)))


func _lignes() -> Array:
	return contenu().slice(double * PAR_PAGE, (double + 1) * PAR_PAGE)


## Après avoir tourné : la page de droite montre la première chose de la liste.
func _charger() -> void:
	if au_sommaire():
		choix = ""
	elif not (choix in _lignes()) and not _lignes().is_empty():
		choix = str(_lignes()[0])
		neuves.erase(choix)


func _partie() -> String:
	return genre


func _est_neuf(id: String) -> bool:
	return neuves.has(id)


func _remplir_page(p: VBoxContainer, i: int) -> void:
	p.alignment = BoxContainer.ALIGNMENT_BEGIN
	if i == 0:
		_index(p)
	elif choix == "":
		_texte(p, "?", 16, "sable_1", true)
	elif genre == "ressources":
		_page_ressource(p)
	else:
		_page_batiment(p)


# ------------------------------------------------------------------ page de gauche : le chapitre
## Le contenu du chapitre, une ligne par chose : son image et son nom.
func _index(p: VBoxContainer) -> void:
	p.add_theme_constant_override("separation", 0)
	_titre_chapitre(p)
	for id in _lignes():
		var c := _ligne_livre(p, _icone(id), _majuscule(_nom(id)), "", _choisir.bind(id), id == choix)
		c.tooltip_text = _majuscule(_nom(id))
		c.set_meta("page", id)
		if a_venir.has(id):
			c.modulate = Color(1, 1, 1, 0.55)      # pas encore appris : pâle
		if neuves.has(id):
			_point_neuf(c)


func _choisir(id: String) -> void:
	neuves.erase(id)
	if id != choix:
		Sons.interface("page")
	choix = id
	_remplir.call_deferred()


func _icone(id: String) -> Texture2D:
	if genre == "batiments":
		return hud.dessin_objet(str(_recette(id).get("place_objet", "")), 15)
	return Donnees.dessin_ressource(id)


func _nom(id: String) -> String:
	if genre == "batiments":
		return str(Donnees.objets.get(str(_recette(id).get("place_objet", "")), {}).get("nom", id))
	return Donnees.nom_ressource(id)


func _recette(id: String) -> Dictionary:
	for r in Donnees.recettes:
		if r["id"] == id:
			return r
	return {}


# ------------------------------------------------------------------ page de droite : une ressource
func _page_ressource(p: VBoxContainer) -> void:
	_entete(p, Donnees.dessin_ressource(choix, "dessin"), 30)
	# un aliment dit d'abord comment le conserver ; ce qui ne tient pas passe à la suite
	var blocs := [_garde(p)] if Conservation.jours(choix) > 0.0 else []
	var facons := Repertoire.facons(choix)
	if facons.is_empty():
		_texte(p, str(_mots("inconnu")), 7, "roux_2", true)
	for f in facons:
		var bloc := _colonne(p, LARGEUR)
		bloc.add_theme_constant_override("separation", 2)
		bloc.set_meta("facon", true)
		_filet(bloc)
		if f["savoir"] != "":
			_facon_savoir(bloc, f["savoir"])
		elif f["genre"] == "nature":
			_facon_nature(bloc, f)
		elif f["genre"] == "atelier":
			_facon_atelier(bloc, f["recette"])
		else:
			_facon_camp(bloc, f)
		if not blocs.is_empty():
			blocs.append(bloc)
	if blocs.is_empty():
		_tenir_dans_la_page(p)
		return
	for b in blocs:
		b.modulate.a = 0.0           # montré une fois à sa place (_repartir)
	_repartir(p, blocs)


## Un aliment : comment mieux le conserver (demande d'Axel, 24/12), en une ligne par moyen, le meilleur
## d'abord, puis ce qu'il tient dans le sac et par terre.
func _garde(p: VBoxContainer) -> VBoxContainer:
	var mots: Dictionary = Donnees.conservation["messages"]["livre"]
	var duree := Conservation.jours(choix)
	var bloc := _colonne(p, LARGEUR)
	bloc.name = "Garde"
	bloc.add_theme_constant_override("separation", 1)
	_filet(bloc)
	_texte(bloc, str(mots["titre"]), 8, "roux_2", true)
	var conseils := Conservation.conseils(choix)
	for c in conseils:
		var temps := Conservation.en_clair(c["jours"])
		var r := _rangee(bloc)
		r.alignment = BoxContainer.ALIGNMENT_BEGIN
		var fait: bool = c.has("ressource")
		_image(r, Donnees.dessin_ressource(c["ressource"], "icone") if fait else hud.dessin_objet(c["objet"], 14), Vector2(15, 14))
		var col := _colonne(r, 100)
		_texte(col, str(mots["changer"]) % [c["nom"], temps] if fait else str(mots["ranger"]) % [_majuscule(c["nom"]), temps], 7)
		if c["savoir"] != "":
			_texte(col, str(mots["a_apprendre"]) % str(Donnees.technologies_par_id[c["savoir"]]["nom"]).get_slice(" (", 0), 7, "roux_3")
			hud.au_toucher(r, func(): hud._ouvrir("savoir", c["savoir"]))
		elif fait:
			hud.au_toucher(r, hud.ouvrir_ressource.bind(c["ressource"]))
		else:
			hud.au_toucher(r, hud.ouvrir_batiment.bind(str(Repertoire.recette_de(c["objet"])["id"])))
	var rg: Dictionary = Donnees.conservation["rangement"]
	var bas := _rangee(bloc)
	bas.alignment = BoxContainer.ALIGNMENT_BEGIN
	_image(bas, Donnees.texture("ui/icone_sac.png"), Vector2(15, 14))
	_texte(_colonne(bas, 100), str(mots["sac"]) % [Conservation.en_clair(duree / float(rg["sac"])), Conservation.en_clair(duree / float(rg["terre"]))], 7, "roux_3")
	if conseils.is_empty() and duree < float(mots["vite_jours"]):
		_texte(bloc, str(mots["rien"]), 7, "roux_3")
	return bloc


## Les façons sont rangées de la plus simple à la plus détournée : celles qui déborderaient du bas
## de la page ne sont pas montrées (la première l'est toujours).
func _tenir_dans_la_page(p: VBoxContainer) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(p):
		return
	var blocs := p.get_children().filter(func(c): return c.has_meta("facon") and not c.is_queued_for_deletion())
	for k in range(blocs.size() - 1, 0, -1):
		if blocs[k].position.y + blocs[k].size.y > PAGE.y - 8:
			blocs[k].visible = false


## Dans la nature : l'image de ce qui la donne, l'outil qu'il faut en main, le geste et les lieux.
func _facon_nature(p: VBoxContainer, f: Dictionary) -> void:
	var r := _rangee(p)
	_image(r, hud.dessin_objet(f["objets"][0], 26), Vector2(28, 26))
	# les étapes d'une récolte en plusieurs temps disent déjà l'outil
	var outil: String = f["outil"] if f["etapes"].is_empty() else ""
	var col := _colonne(r, 65.0 if outil != "" else 86.0)
	var noms: Array = f["noms"].slice(0, int(_mots("noms_max")))
	var verbe := str(Donnees.pistes.get("verbes", {}).get(f["action"], f["action"]))
	_texte(col, (Langue.t("%s : %s%s") % [_majuscule(verbe), ", ".join(noms), "…" if f["noms"].size() > noms.size() else ""]).strip_edges(), 7)
	if not f["lieux"].is_empty():
		_texte(col, ", ".join(f["lieux"].slice(0, int(_mots("lieux_max")))), 7, "roux_3")
	if outil != "":
		_texte(col, str(_mots("outil")) % Donnees.nom_ressource(outil), 7, "roux_3")
		_ressource(r, outil, 0)
	if not f["etapes"].is_empty():
		var suite := _colonne(p, LARGEUR)
		suite.add_theme_constant_override("separation", 0)
		_etapes(suite, f["etapes"])


## Une récolte en plusieurs temps (entailler, attendre, revenir) : une ligne numérotée par geste,
## l'attente en minutes de jeu.
func _etapes(p: VBoxContainer, etapes: Array) -> void:
	var n := 0
	for e in etapes:
		n += 1
		var r := _rangee(p)
		_image(r, Donnees.texture(str(e.get("icone", "ui/temps.png"))), Vector2(12, 12))
		var mot := "%d. %s" % [n, e.get("texte", "")]
		if float(e.get("attente_s", 0)) > 0.0:
			mot += " (%s)" % _duree(float(e["attente_s"]))
		if e.has("quantite"):
			mot += " (×%d)" % int(e["quantite"])
		_texte(_colonne(r, 102), mot, 7)


func _duree(s: float) -> String:
	return "%d s" % int(s) if s < 60.0 else Langue.t("%d min") % roundi(s / 60.0)


## À l'atelier : ce qu'on pose sur la peau, et le lieu ou l'outil demandés.
func _facon_atelier(p: VBoxContainer, rec: Dictionary) -> void:
	var r := _rangee(p)
	var poste := Donnees.lieu_de_fabrication(rec)
	if poste != "":
		# dans la fenêtre du bâtiment ou du feu
		_image(r, hud.dessin_objet(poste, 24), Vector2(28, 26))
		_quantites(r, rec.get("cout", {}))
		_texte(p, Donnees.ou_fabriquer(rec), 7, "roux_3", true)
		return
	_image(r, Donnees.texture("ui/icone_fabriquer.png"), Vector2(16, 20))
	_quantites(r, rec.get("cout", {}))
	var outil := str(rec.get("requiert", {}).get("outil", ""))
	if outil != "":
		_ressource(r, outil, 0)
	var lieu := str(rec.get("remplace", rec.get("pres_de", "")))
	var mot := str(_mots("atelier"))
	if rec.has("pres_d_eau"):
		mot += ", " + str(_mots("pres_d_eau"))
	elif lieu != "":
		mot += ", " + str(_mots("pres_de")) % str(Donnees.objets.get(lieu, {}).get("nom", lieu))
		_image(r, hud.dessin_objet(lieu, 16), Vector2(18, 18))
	_texte(p, mot, 7, "roux_3", true)


## Au camp : le bâtiment, et ce qu'il lui faut.
func _facon_camp(p: VBoxContainer, f: Dictionary) -> void:
	var r := _rangee(p)
	var im := _image(r, hud.dessin_objet(f["objet"], 24), Vector2(28, 26))
	var bat := Repertoire.recette_de(f["objet"])
	if not bat.is_empty():
		hud.au_toucher(im, hud.ouvrir_batiment.bind(str(bat["id"])))
	_quantites(r, f["entree"])
	_texte(p, _majuscule(str(f["nom"])) + (", " + str(_mots("chaque_jour")) if f["chaque_jour"] else ""), 7, "roux_3", true)


## Une façon qu'on ne sait pas encore faire : le savoir qui l'ouvrira, s'il est déjà entrevu.
func _facon_savoir(p: VBoxContainer, tech: String) -> void:
	var r := _rangee(p)
	_image(r, Donnees.texture("ui/icone_arbre.png"), Vector2(16, 16))
	var entrevu := Technologies.etat(tech) != Technologies.CACHEE
	var col := _colonne(r, 94)
	_texte(col, str(_mots("savoir")) % Donnees.technologies_par_id[tech]["nom"] if entrevu else str(_mots("savoir_cache")), 7)
	if entrevu:
		hud.au_toucher(r, func(): hud._ouvrir("savoir", tech))


# ------------------------------------------------------------------ page de droite : un bâtiment
## Ce qu'il est et ce qu'il coûte, ce qu'il fait en une phrase, puis avec quoi il fait quoi (demande
## d'Axel, 23/12). Ce qui ne tient pas sur la page passe à la suite : rien n'est caché.
func _page_batiment(p: VBoxContainer) -> void:
	var rec := _recette(choix)
	var objet := str(rec.get("place_objet", ""))
	var tete := _rangee(p)
	tete.add_theme_constant_override("separation", 4)
	_image(tete, hud.dessin_objet(objet, 32), Vector2(40, 32))
	var col := _colonne(tete, 74)
	col.add_theme_constant_override("separation", 1)
	_texte(col, _majuscule(_nom(choix)), 9)
	var cout: Dictionary = rec.get("cout", {})
	var rang: HBoxContainer = null
	var pris := 0.0
	for id in cout:
		var large := 15.0 + ThemeDB.fallback_font.get_string_size("×%d" % int(cout[id]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		if rang == null or pris + large > 74.0:      # la suite du prix passe dessous
			rang = _rangee(col)
			rang.alignment = BoxContainer.ALIGNMENT_BEGIN
			rang.add_theme_constant_override("separation", 2)
			pris = 0.0
		pris += large
		_ressource(rang, id, int(cout[id]), true)
	if Pont.est(rec):
		_texte(rang, str(Pont.conf()["textes"]["par_metre"]), 8)
	_texte(p, Repertoire.role(objet), 7)
	var manque := Repertoire.savoir_manquant(rec) if not Etat.savoir_atteint(rec) else ""
	if manque != "":
		_lien_savoir(p, str(_mots("a_apprendre")), manque)
	_filet(p)
	var blocs := []
	for u in Repertoire.usages(objet):
		blocs.append(_bloc_usage(p, u))
	_repartir(p, blocs)


## Un usage : son icône et ses mots ; ce qui entre et ce qui sort, en images puis en toutes lettres.
func _bloc_usage(p: VBoxContainer, u: Dictionary) -> VBoxContainer:
	var bloc := _colonne(p, LARGEUR)
	bloc.set_meta("usage", true)
	bloc.modulate.a = 0.0           # montré une fois à sa place (_repartir)
	if u.has("savoir"):
		_lien_savoir(bloc, str(_mots("avec_savoir")), u["savoir"])
	if u["texte"] != "":
		var r := _rangee(bloc)
		r.alignment = BoxContainer.ALIGNMENT_BEGIN
		if u["icone"] != "":
			_image(r, Donnees.texture(u["icone"]), Vector2(14, 14))
		_texte(_colonne(r, 100.0 if u["icone"] != "" else LARGEUR), u["texte"], 7)
	for id in u.get("liste", []):
		var rangs := bloc.get_children().filter(func(c): return c.has_meta("liste") and c.get_child_count() < 8)
		var r: HBoxContainer = rangs[0] if not rangs.is_empty() else _rangee(bloc)
		r.set_meta("liste", true)
		_ressource(r, id, 0, true)
	if not u.get("sortie", {}).is_empty():
		var entree: Dictionary = u.get("entree", {})
		var r := _rangee(bloc)
		for q in [entree, u["sortie"]]:
			if q == u["sortie"] and not entree.is_empty():
				_image(r, Donnees.texture("ui/livre_fleche.png"), Vector2(10, 10))
			for id in q:
				_ressource(r, id, int(q[id]), true)
		var noms := func(q: Dictionary) -> String: return ", ".join(q.keys().map(func(id): return Donnees.nom_ressource(id)))
		var mot: String = noms.call(u["sortie"]) if entree.is_empty() else "%s › %s" % [noms.call(entree), noms.call(u["sortie"])]
		_texte(bloc, _majuscule(mot), 7, "roux_3", true)
	return bloc


## Le savoir qui manque : toucher la ligne ouvre sa fenêtre.
func _lien_savoir(p: Control, mot: String, tech: String) -> void:
	var r := _rangee(p)
	_image(r, Donnees.texture("ui/icone_arbre.png"), Vector2(14, 14))
	_texte(_colonne(r, 100), mot % str(Donnees.technologies_par_id[tech]["nom"]).get_slice(" (", 0), 7, "roux_3")
	hud.au_toucher(r, func(): hud._ouvrir("savoir", tech))


## Répartit les usages entre la page et ses suites, d'après leur hauteur réelle.
func _repartir(p: VBoxContainer, blocs: Array) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(p) or blocs.is_empty() or not is_instance_valid(blocs[0]) or blocs[0].is_queued_for_deletion():
		return
	var ecart := p.get_theme_constant("separation")
	var debut: float = blocs[0].position.y
	var bas := PAGE.y - 14.0
	var total := debut - ecart
	for b in blocs:
		total += b.size.y + ecart
	var parts := [blocs]
	if total > bas:
		bas = PAGE.y - 6.0 - BOUTON_SUITE - 2.0      # le bouton tient dans la marge du bas
		parts = [[]]
		var y := debut
		for b in blocs:
			if y + b.size.y > bas and not parts[-1].is_empty():
				parts.append([])
				y = debut
			parts[-1].append(b)
			y += b.size.y + ecart
	for b in blocs:
		b.modulate.a = 1.0
	if parts.size() == 1:
		return
	var suite := Button.new()
	suite.name = "Suite"
	suite.focus_mode = Control.FOCUS_NONE
	suite.add_theme_font_size_override("font_size", 8)
	for e in ["normal", "hover", "pressed"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Donnees.couleur("sable_1" if e == "pressed" else "sable_2")
		st.border_color = Donnees.couleur("roux_3")
		st.set_border_width_all(1)
		st.set_corner_radius_all(3)
		suite.add_theme_stylebox_override(e, st)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		suite.add_theme_color_override(c, Donnees.couleur("roux_2"))
	suite.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	add_child(suite)
	suite.size = Vector2(64, BOUTON_SUITE)
	suite.position = _coin_page(1) + Vector2((PAGE.x - 64) / 2, PAGE.y - BOUTON_SUITE - 1)
	p.tree_exiting.connect(suite.queue_free)
	blocs[0].tree_exiting.connect(suite.queue_free)      # une autre page : sa suite s'en va avec elle
	var etat := {"n": 0}
	var montrer := func():
		for k in parts.size():
			for b in parts[k]:
				b.visible = k == etat["n"]
		suite.text = "%s %d/%d" % [_mots("suite"), etat["n"] + 1, parts.size()]
	suite.pressed.connect(func():
		etat["n"] = (etat["n"] + 1) % parts.size()
		Sons.interface("page")
		montrer.call())
	montrer.call()


# ------------------------------------------------------------------ morceaux de page
func _mots(cle: String):
	return Donnees.pistes.get("livre", {}).get(cle, "")


func _majuscule(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


func _entete(p: VBoxContainer, tex: Texture2D, haut: float) -> void:
	_image(p, tex, Vector2(LARGEUR, haut))
	_texte(p, _majuscule(_nom(choix)), 9, "roux_2", true)


func _filet(p: VBoxContainer) -> void:
	var f := ColorRect.new()
	f.color = Donnees.couleur("sable_1")
	f.custom_minimum_size = Vector2(LARGEUR - 20, 1)
	f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(f)


func _rangee(p: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 3)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(r)
	return r


func _colonne(r: Control, large: float) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", -1)
	c.custom_minimum_size = Vector2(large, 0)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	r.add_child(c)
	return c


func _image(parent: Control, tex: Texture2D, taille: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.custom_minimum_size = taille
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# à sa taille, pixels nets ; un dessin plus grand que sa place est réduit
	var tient := tex == null or (tex.get_width() <= taille.x and tex.get_height() <= taille.y)
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED if tient else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(t)
	return t


func _texte(parent: Control, mot: String, taille: int, couleur := "roux_2", centre := false) -> Label:
	var l := Label.new()
	l.text = mot
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", Donnees.couleur(couleur))
	l.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	l.add_theme_constant_override("line_spacing", -1)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	if parent is VBoxContainer:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(LARGEUR if parent.custom_minimum_size.x == 0 else parent.custom_minimum_size.x, 0)
	if centre:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _quantites(r: Control, q: Dictionary) -> void:
	for id in q:
		_ressource(r, id, int(q[id]), q.size() >= 3)     # trois et plus : en petit, pour tenir


## Une ressource citée : son icône et son nombre ; la toucher ouvre sa page.
func _ressource(r: Control, id: String, n: int, petit := false) -> void:
	var paire := HBoxContainer.new()
	paire.add_theme_constant_override("separation", 0)
	paire.tooltip_text = Donnees.nom_ressource(id)
	paire.mouse_filter = Control.MOUSE_FILTER_PASS
	paire.set_meta("ressource", id)
	r.add_child(paire)
	_image(paire, Donnees.dessin_ressource(id, "icone" if petit else "dessin_sac"), Vector2(13, 14) if petit else Vector2(18, 18))
	if n > 0:
		_texte(paire, "×%d" % n, 8)
	hud.au_toucher(paire, hud.ouvrir_ressource.bind(id))
