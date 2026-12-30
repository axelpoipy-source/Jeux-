extends VBoxContainer
## Fenêtre d'un bâtiment de production ou de transformation (foyer, séchoir, four, champ, moulin…),
## ouverte quand le personnage l'utilise (demande d'Axel du 19/12) : elle montre le bâtiment au
## travail. À gauche, une case par ressource brute (ce qu'il faut, ce qu'on a) ; au milieu le
## bâtiment et une flèche qui se remplit pendant le travail ; à droite, une case par ressource
## produite. Les pièces volent des cases d'entrée vers le bâtiment, le produit en sort vers sa case.
## Quand le poste sait faire plusieurs choses, une rangée de vignettes permet de choisir.
## Tout le contenu vient des données (bloc « camp.transformations » des objets) ; réglages dans
## data/camp.json, « fenetre_poste ».

const CASE := 30.0

var hud: Node
var poste: Node
var _conf: Dictionary = {}
var _choix := 0                   # transformation choisie parmi celles que la tribu connaît
var _restant := 0                 # gestes encore à faire (« Tout »)
var _progres := 0.0               # 0..1 pendant un geste
var _duree := 1.0
var _en_cours := false
var _faits := 0                   # gestes faits depuis l'ouverture
var _entrees: Array = []          # {id, case, mot}
var _sorties: Array = []
var _batiment: TextureRect
var _fleche: Fleche
var _etat: Label
var _b_un: Button
var _b_tout: Button
var _rng := RandomNumberGenerator.new()


func construire(h: Node, p: Node) -> void:
	hud = h
	poste = p
	_conf = Donnees.camp.get("fenetre_poste", {})
	_choix = int(p.get_meta("choix_fenetre", 0))
	_rng.seed = int(p.get_instance_id())   # étincelles seulement : rien qui touche au monde
	var serre: bool = hud.pour_agrandir(1.0) > 1.0      # au téléphone, chaque unité de hauteur compte
	add_theme_constant_override("separation", 2 if serre else 4)
	var nom := str(p.def.get("nom", Langue.t("Atelier")))
	hud._titre(self, nom.left(1).to_upper() + nom.substr(1))
	if Ecuries.a_un_haras(p):
		_haras(p)
	if not p.has_meta("choix_fenetre"):
		# à la première ouverture, ce qu'on a déjà de quoi faire
		var o := _options()
		for i in o.size():
			if Etat.possede(o[i].get("entree", {})):
				_choix = i
				break
	var t := _transformation()
	if t.is_empty():
		if not Ecuries.a_un_haras(p):
			hud._ligne(self, "…", "ciel_3", 200)
		return

	# la machine : entrées | bâtiment + flèche | sorties
	var machine := HBoxContainer.new()
	machine.alignment = BoxContainer.ALIGNMENT_CENTER
	machine.add_theme_constant_override("separation", 10)
	add_child(machine)
	var g := _colonne(machine)
	_entrees = _cases(g, t.get("entree", {}), true)
	if _entrees.is_empty():
		# un champ : rien à apporter, la terre et la saison font le travail
		var ic := _icone_saison()
		if ic:
			g.add_child(ic)

	var centre := VBoxContainer.new()
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_theme_constant_override("separation", 2)
	machine.add_child(centre)
	_batiment = TextureRect.new()
	_batiment.texture = _image_batiment()
	_batiment.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_batiment.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tb := FabriqueSprites.taille(p.def["sprite"])
	var haut := float(_conf.get("hauteur_batiment", 46))
	if serre and _options().size() > int(_conf.get("choix_par_rang", 11)):
		haut *= 0.7      # deux rangées de vignettes : le bâtiment leur laisse la place
	var k := clampf(haut / tb.y, 0.35, 2.0)
	_batiment.custom_minimum_size = (tb * k).round()
	_batiment.tooltip_text = nom
	centre.add_child(_batiment)
	_fleche = Fleche.new()
	_fleche.feu = p.def.has("lumiere")
	_fleche.custom_minimum_size = Vector2(maxf(54.0, _batiment.custom_minimum_size.x), 14)
	_fleche.tooltip_text = "%d s" % int(ceil(_duree_geste()))
	centre.add_child(_fleche)

	var d := _colonne(machine)
	_sorties = _cases(d, t.get("sortie", {}), false)

	# plusieurs savoir-faire : une vignette par transformation (ce qui entre -> ce qui sort)
	var connues := _options()
	if connues.size() > 1:
		var rang := GridContainer.new()
		rang.name = "Choix"
		rang.columns = mini(connues.size(), int(_conf.get("choix_par_rang", 11)))
		rang.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		rang.add_theme_constant_override("h_separation", 3)
		rang.add_theme_constant_override("v_separation", 3)
		add_child(rang)
		for i in connues.size():
			rang.add_child(_vignette(connues[i], i))

	_etat = hud._ligne(self, "", "ciel_3", 200)
	_etat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var bas := HBoxContainer.new()
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	bas.add_theme_constant_override("separation", 6)
	add_child(bas)
	_b_un = _bouton_icone(bas, "ui/icone_agir.png", "×1", func(): lancer(1))
	_b_tout = _bouton_icone(bas, "ui/icone_agir.png", Langue.t("Tout"), func(): lancer(_possibles()))
	if p.geste_propre():
		# le feu garde son geste : le nourrir, s'y réchauffer
		var cout: Dictionary = p.cout_action()
		var ic := Donnees.icone_ressource(cout.keys()[0]) if not cout.is_empty() else "ui/icone_camp.png"
		var b := _bouton_icone(bas, ic, str(p.def.get("mot_fenetre", "")), func():
			if not _en_cours and hud.partie.geste_au_lieu(poste):
				hud.rebondir(_batiment)
				_maj())
		b.name = "Geste"
		b.tooltip_text = str(p.def.get("libelle_action", ""))
	# sa page du livre : à quoi il sert, avec quoi il fait quoi
	var bat := Repertoire.recette_de(str(p.def.get("id", "")))
	if bat.get("camp", false):
		_bouton_icone(bas, "ui/icone_livre.png", "?", func(): hud.ouvrir_batiment(str(bat["id"]))).name = "Livre"
	hud.expliquer(_b_un, _pourquoi)
	hud.expliquer(_b_tout, _pourquoi)
	_maj()


## Les chevaux de l'écurie et leurs poulains, et ce qui manque pour qu'il en vienne d'autres.
func _haras(p: Node) -> void:
	var r := HBoxContainer.new()
	r.name = "Haras"
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 5)
	add_child(r)
	var h: Dictionary = p.def["camp"]["haras"]
	for x in [[str(h["bete"]), "%d / %d" % [Ecuries.chevaux(p), int(h["places"])], 24.0], [str(h["bete"]), str(Ecuries.poulains(p)), 15.0]]:
		var t := TextureRect.new()
		t.texture = Donnees.texture(Donnees.icone_ressource(x[0]))
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(x[2], x[2])
		r.add_child(t)
		hud._ligne(r, x[1], "ciel_4", 0).autowrap_mode = TextServer.AUTOWRAP_OFF
	var non := Ecuries.empeche(p)
	var mot: Label = hud._ligne(self, Elevage.texte(non if non != "" else "haras_va"), "fruit_2" if non != "" else "ciel_4", 220)
	mot.name = "EtatHaras"
	mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## La transformation choisie (parmi celles que la tribu sait faire à ce poste).
func _transformation() -> Dictionary:
	var c := _options()
	if c.is_empty():
		return {}
	_choix = clampi(_choix, 0, c.size() - 1)
	return c[_choix]


## Les savoir-faire du poste, sans ceux qu'un meilleur remplace : de deux transformations aux
## mêmes ressources brutes qui donnent la même chose (le champ irrigué, puis labouré à la charrue),
## seule la première, la plus avancée, est proposée. Deux pots et six briques prennent la même
## argile : les deux restent au choix.
func _options() -> Array:
	var res := []
	for t in poste.offres():
		var remplacee := res.any(func(m): return m.get("entree", {}) == t.get("entree", {}) \
			and t.get("sortie", {}).keys().any(func(id): return m.get("sortie", {}).has(id)))
		if not remplacee:
			res.append(t)
	return res


## Combien de gestes le stock permet (au plus « repetitions_max »).
func _possibles() -> int:
	var t := _transformation()
	var e: Dictionary = t.get("entree", {})
	if e.is_empty():
		return 1           # un champ : une récolte à la fois
	var n := int(_conf.get("repetitions_max", 20))
	for id in e:
		n = mini(n, Etat.quantite(id) / maxi(1, int(e[id])))
	return n


func _saison_ok() -> bool:
	var c: Dictionary = poste._camp()      # un feu n'en a pas
	return not c.has("saisons") or Etat.saison().get("id", "") in c["saisons"]


## Durée affichée d'un geste : celle du bâtiment, ramenée à une attente confortable devant la
## fenêtre (le monde est en pause pendant qu'elle est ouverte).
func _duree_geste() -> float:
	var dm: Array = _conf.get("duree_s", [1.0, 3.0])
	return clampf(float(_transformation().get("duree", poste.duree_usage())) * float(_conf.get("facteur_duree", 0.5)), float(dm[0]), float(dm[1]))


## Lance n gestes de suite (n = 1, ou tout ce que le stock permet).
func lancer(n: int) -> void:
	if _en_cours or n <= 0 or not _peut():
		if _b_un:
			hud.secouer(_b_un)
		return
	_restant = n
	_commencer()


## Pourquoi le bouton touché est grisé.
func _pourquoi() -> String:
	if _en_cours:
		return hud.mot_refus("combine_occupe")
	if not _saison_ok():
		return Langue.t("Pas en cette saison")
	if not _peut():
		return _ce_qui_manque()
	return hud.mot_refus("une_fois")


func _peut() -> bool:
	var t := _transformation()
	return not t.is_empty() and _saison_ok() and Etat.outil_recette_manquant(t) == "" and Etat.possede(t.get("entree", {}))


## Un outil d'abord (un pot pour la soupe : il ne s'use pas), puis les ressources.
func _ce_qui_manque() -> String:
	var outil := Etat.outil_recette_manquant(_transformation())
	return outil if outil != "" else Langue.t("Il manque : ") + Etat.manquants(_transformation().get("entree", {}))


func _commencer() -> void:
	_en_cours = true
	Sons.au_travail = [str(poste.def["id"])] + _transformation().get("sortie", {}).keys()
	_progres = 0.0
	_duree = _duree_geste()
	Sons.interface("ouvrir")
	# les pièces quittent leurs cases et entrent dans le bâtiment
	for e in _entrees:
		_voler(e["case"], _batiment, Donnees.dessin_ressource(e["id"]), true)
	_maj()


func _exit_tree() -> void:
	Sons.au_travail = []


func _process(delta: float) -> void:
	if not _en_cours:
		return
	if not is_instance_valid(poste):
		hud.fermer_panneau()
		return
	_progres = minf(1.0, _progres + delta / maxf(0.1, _duree))
	_fleche.progres = _progres
	_fleche.queue_redraw()
	# le bâtiment travaille : il frémit (et rougeoie quand il y a du feu)
	var s := 1.0 + 0.03 * sin(_progres * TAU * 4.0)
	_batiment.pivot_offset = _batiment.size * Vector2(0.5, 1.0)
	_batiment.scale = Vector2(1.0 / s, s)
	if _fleche.feu:
		var lueur := 1.0 + 0.12 * absf(sin(_progres * TAU * 3.0 + _rng.randf() * 0.4))
		_batiment.modulate = Color(lueur, 0.96 + (lueur - 1.0) * 0.4, 0.92)
	if _progres >= 1.0:
		_finir()


func _finir() -> void:
	_en_cours = false
	_batiment.scale = Vector2.ONE
	_batiment.modulate = Color.WHITE
	_fleche.progres = 0.0
	_fleche.queue_redraw()
	if not poste.transformer(_transformation()):
		_restant = 0
		Sons.au_travail = []
		_maj()
		return
	_faits += 1
	# le produit sort du bâtiment vers sa case
	for s in _sorties:
		_voler(_batiment, s["case"], Donnees.dessin_ressource(s["id"]), false)
	_restant -= 1
	if _restant > 0 and _peut():
		_commencer()
	else:
		_restant = 0
		Sons.au_travail = []
		_maj()


## Une icône vole d'un contrôle à l'autre (entrée -> bâtiment, ou bâtiment -> sortie).
func _voler(de: Control, vers: Control, dessin: Texture2D, entre: bool) -> void:
	if dessin == null or not is_instance_valid(de) or not is_instance_valid(vers):
		return
	var ic := TextureRect.new()
	ic.texture = dessin
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.top_level = true
	ic.z_index = 5
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var taille := Vector2(CASE - 12, CASE - 12)   # l'icône garde sa taille de case en vol
	ic.size = taille
	ic.scale = get_global_transform().get_scale()
	add_child(ic)
	var debut := de.get_global_rect().get_center() - taille * ic.scale / 2
	var fin := vers.get_global_rect().get_center() - taille * ic.scale / 2
	ic.global_position = debut
	var tw := create_tween().set_parallel()
	var t := float(_conf.get("vol_s", 0.35))
	tw.tween_property(ic, "global_position", fin, t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if entre else Tween.EASE_OUT)
	if entre:
		tw.tween_property(ic, "modulate:a", 0.0, t * 0.4).set_delay(t * 0.6)
	tw.chain().tween_callback(func():
		ic.queue_free()
		if not entre and is_instance_valid(vers):
			hud.rebondir(vers)
			_maj())


## Remet à jour les nombres, les couleurs (ce qui manque en rouge) et les boutons.
func _maj() -> void:
	var t := _transformation()
	var e: Dictionary = t.get("entree", {})
	for c in _entrees:
		var a := Etat.quantite(c["id"])
		var il_faut := int(e.get(c["id"], 0))
		c["mot"].text = "%d/%d" % [a, il_faut]
		c["mot"].add_theme_color_override("font_color", hud._encre("vegetation_4" if a >= il_faut else "fruit_2"))
	for c in _sorties:
		c["mot"].text = str(Etat.quantite(c["id"]))
		c["mot"].tooltip_text = Langue.t("En réserve")
	var n := _possibles()
	var ok := _peut()
	if _b_un:
		_b_un.disabled = _en_cours or not ok
		_b_tout.disabled = _en_cours or not ok or n < 2
		_b_tout.text = Langue.t("Tout ×%d") % n if n >= 2 else Langue.t("Tout")
		_b_tout.visible = not t.get("entree", {}).is_empty()     # un champ : une récolte à la fois
	if _etat:
		if not _saison_ok():
			_etat.text = Langue.t("Pas en cette saison.")
		elif _en_cours:
			_etat.text = (Langue.t("Au travail… (%d)") % _restant) if _restant > 1 else Langue.t("Au travail…")
		elif not ok:
			_etat.text = _ce_qui_manque()
		elif _faits > 0:
			_etat.text = "+ " + Donnees.texte_cout(t.get("sortie", {})) + (" ×%d" % _faits if _faits > 1 else "")
		else:
			_etat.text = ""


# ------------------------------------------------------------------ pièces de la fenêtre
func _colonne(parent: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	parent.add_child(v)
	return v


## Une case cousue par ressource (icône en grand, quantité par geste), un mot dessous
## (entrées : en réserve / il faut ; sorties : en réserve). Plus de deux : sur deux colonnes.
func _cases(parent: Control, q: Dictionary, entree: bool) -> Array:
	var res := []
	var grille := GridContainer.new()
	grille.columns = 2 if q.size() > 2 else 1
	if q.size() > 2 and hud._barre_tactile:      # au doigt, un seul rang : les boutons du bas restent à l'écran
		grille.columns = 3
	grille.add_theme_constant_override("h_separation", 3)
	grille.add_theme_constant_override("v_separation", 1)
	parent.add_child(grille)
	for id in q:
		var bloc := VBoxContainer.new()
		bloc.add_theme_constant_override("separation", 0)
		grille.add_child(bloc)
		var dessin := Donnees.dessin_ressource(id)
		var c: Button = hud._case_sac(null, 0, not entree, CASE, Callable())
		c.disabled = false
		c.mouse_filter = Control.MOUSE_FILTER_PASS
		c.tooltip_text = Donnees.nom_ressource(id)
		if dessin:
			var ic := TextureRect.new()
			ic.texture = dessin
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.set_anchors_preset(Control.PRESET_FULL_RECT)
			ic.offset_left = 6
			ic.offset_top = 6
			ic.offset_right = -6
			ic.offset_bottom = -6
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.add_child(ic)
		if int(q[id]) > 1:
			var l := Label.new()
			l.text = "×%d" % int(q[id])
			l.add_theme_font_size_override("font_size", 8)
			l.position = Vector2(CASE - 4 - 5 * l.text.length(), CASE - 11)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.add_child(l)
		hud.poser_sur_socle(c, not entree)
		bloc.add_child(c)
		var mot := Label.new()
		mot.add_theme_font_size_override("font_size", 9)
		mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mot.custom_minimum_size = Vector2(CASE, 0)
		bloc.add_child(mot)
		res.append({"id": id, "case": c, "mot": mot})
	return res


## Vignette de choix : ce qui sort (en grand) ; la vignette choisie a le liseré clair.
func _vignette(t: Dictionary, i: int) -> Button:
	var sortie: Dictionary = t.get("sortie", {})
	var id: String = sortie.keys()[0] if not sortie.is_empty() else ""
	var dessin := Donnees.dessin_ressource(id)
	var b: Button = hud._case_sac(null, 0, i == _choix, int(hud.pour_agrandir(24)), func():
		if _en_cours:
			return
		poste.set_meta("choix_fenetre", i)     # gardé pour la prochaine ouverture aussi
		hud._remplir.call_deferred(poste))
	if dessin:
		var ic := TextureRect.new()
		ic.texture = dessin
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 3
		ic.offset_top = 3
		ic.offset_right = -3
		ic.offset_bottom = -3
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
	hud.poser_sur_socle(b, i == _choix)
	var noms := []
	for s in sortie:
		noms.append(Donnees.nom_ressource(s))
	b.tooltip_text = ", ".join(noms) if t.get("entree", {}).is_empty() else "%s ‹ %s" % [", ".join(noms), Donnees.texte_cout(t["entree"])]
	# deux façons de faire la même chose (colle d'écorce ou de résine) : ce qui entre, dans le coin
	if _options().any(func(o): return o != t and o.get("sortie", {}).keys() == sortie.keys()) and not t.get("entree", {}).is_empty():
		var coin := TextureRect.new()
		coin.texture = Donnees.dessin_ressource(t["entree"].keys()[0])
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin.position = Vector2(13, 13)
		coin.size = Vector2(11, 11)
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(coin)
	if not Etat.possede(t.get("entree", {})) or Etat.outil_recette_manquant(t) != "":
		hud._signe_empeche(b, 8.0)      # le dessin reste entier, jamais pâli
	return b


func _bouton_icone(parent: Control, icone: String, texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.icon = Donnees.texture(icone)
	b.text = texte
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(hud.pour_agrandir(30), hud.pour_agrandir(20))
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## Première image du bâtiment (feuille du sprite).
func _image_batiment() -> Texture2D:
	var sp: Dictionary = poste.def["sprite"]
	var photo := Donnees.photo(str(poste.def["id"]), float(sp["cadre"][0]), float(sp["cadre"][1]))
	if photo:
		return photo
	var at := AtlasTexture.new()
	at.atlas = Donnees.texture(sp["feuille"])
	at.region = Rect2(0, 0, float(sp["cadre"][0]), float(sp["cadre"][1]))
	return at


func _icone_saison() -> TextureRect:
	var id := str(Etat.saison().get("id", ""))
	var chemin := "ui/saison_%s.png" % id
	if not ResourceLoader.exists("res://assets/" + chemin):
		return null
	var ic := TextureRect.new()
	ic.texture = Donnees.texture(chemin)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.custom_minimum_size = Vector2(CASE, CASE)
	ic.tooltip_text = str(Etat.saison().get("nom", id))
	return ic


## Flèche de travail : une hampe ornée qui se remplit de gauche à droite (braise quand le
## bâtiment a du feu, grain doré sinon), couleurs de la palette.
class Fleche extends Control:
	var progres := 0.0
	var feu := false

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cy := floorf(h / 2)
		var tete := 9.0
		var x1 := w - tete
		var contour := Donnees.couleur("terre_1")
		var fond := Donnees.couleur("peau_2")
		var clair := Donnees.couleur("sable_2")
		# hampe : contour, fond sombre, liseré clair en haut
		draw_rect(Rect2(1, cy - 3, x1, 7), contour)
		draw_rect(Rect2(2, cy - 2, x1 - 1, 5), fond)
		var pt := PackedVector2Array([Vector2(x1, cy - 7), Vector2(w - 1, cy + 0.5), Vector2(x1, cy + 8)])
		draw_colored_polygon(pt, contour)
		var pi := PackedVector2Array([Vector2(x1 + 1, cy - 5), Vector2(w - 3, cy + 0.5), Vector2(x1 + 1, cy + 6)])
		draw_colored_polygon(pi, fond)
		# remplissage
		var plein := (w - 3) * progres
		if plein > 0.0:
			var c1 := Donnees.couleur("feu_3" if feu else "sable_1")
			var c2 := Donnees.couleur("feu_1" if feu else "sable_2")
			var c3 := Donnees.couleur("feu_2" if feu else "sable_3")
			var xs := minf(plein, x1 - 2)
			draw_rect(Rect2(2, cy - 2, xs, 5), c1)
			draw_rect(Rect2(2, cy - 2, xs, 3), c2)
			draw_rect(Rect2(2, cy - 2, xs, 1), c3)
			if plein > x1 - 2:
				var f := clampf((plein - (x1 - 2)) / tete, 0.0, 1.0)
				var xt := x1 + 1 + (w - 4 - x1) * f
				var hh := 5.0 * (1.0 - f) + 0.5
				draw_colored_polygon(PackedVector2Array([Vector2(x1 + 1, cy - 5), Vector2(xt, cy - hh + 0.5), Vector2(xt, cy + hh + 0.5), Vector2(x1 + 1, cy + 6)]), c2)
			# petites braises / grains au bout de la flamme
			var bout := 2.0 + plein
			for i in 3:
				var dx := fmod(progres * 97.0 + i * 13.0, 6.0)
				draw_rect(Rect2(bout - dx - 1, cy - 5 - fmod(progres * 53.0 + i * 7.0, 4.0), 1, 1), c3)
		# nœuds de cordelette sur la hampe (ornement)
		for x in [6.0, floorf(x1 / 2), x1 - 4]:
			draw_rect(Rect2(x, cy - 3, 2, 7), clair if progres * (w - 3) < x else contour)
