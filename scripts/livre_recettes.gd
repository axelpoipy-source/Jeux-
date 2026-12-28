extends Control
## Livre de recettes : chaque recette trouvée à l'atelier y est notée sur une page, en icônes
## (ce qu'on obtient, les ingrédients, le lieu). Deux pages par double page ; on tourne avec les
## coins, en glissant le doigt sur le livre ou avec les flèches du clavier. La feuille tourne
## autour de la reliure (animation). Toucher une page pose ses ingrédients au sol de l'atelier.

const TAILLE := Vector2(300, 176)
# la couverture déborde de 12 unités autour des pages
const PAGE := Vector2(132, 150)
const DUREE_DEMI_TOUR := 0.16

var hud: Node
var regle := true                 # lignes de réglure sur le parchemin
var recettes: Array = []          # celles du chapitre ouvert (toutes : « recettes_toutes »)
var recettes_toutes: Array = []
var chapitres: Array = []         # Repertoire.chapitres : ce que contient le sommaire
var chapitre := ""                # chapitre ouvert ; "" : le sommaire
var _coins: Array = []
var double := 0                   # indice de la double page affichée
var _pages: Array = []            # [gauche, droite] : conteneurs du contenu des pages
var _feuille: Control             # la feuille qui tourne
var _anime := false
var _appui := Vector2.ZERO


## Livre de recettes ouvert au chapitre « ou » ("" : au sommaire).
func ouvrir_recettes(h: Node, liste: Array, ou: String, depart: int) -> void:
	recettes_toutes = liste
	chapitres = Repertoire.chapitres("recettes", liste.map(func(r): return r["id"]))
	chapitre = ou if _rang(ou) >= 0 else ""
	_charger()
	construire(h, depart)


func construire(h: Node, depart := 0) -> void:
	hud = h
	custom_minimum_size = TAILLE
	mouse_filter = Control.MOUSE_FILTER_STOP
	double = clampi(depart, 0, nb_doubles() - 1)
	for i in 2:
		var p := VBoxContainer.new()
		p.position = _coin_page(i) + Vector2(6, 6)
		p.size = PAGE - Vector2(12, 12)
		p.alignment = BoxContainer.ALIGNMENT_CENTER
		p.add_theme_constant_override("separation", 3)
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(p)
		_pages.append(p)
	_feuille = Control.new()
	_feuille.size = PAGE
	_feuille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feuille.visible = false
	_feuille.draw.connect(func(): _dessiner_parchemin(_feuille, Rect2(Vector2.ZERO, PAGE), true))
	add_child(_feuille)
	# coins pour tourner : en bas de chaque page
	_coin("‹", -1)
	_coin("›", 1)
	_remplir()


## Doubles pages du chapitre ouvert (le sommaire en tient une).
func nb_doubles() -> int:
	return 1 if au_sommaire() else maxi(1, int(ceil(recettes.size() / 2.0)))


# ------------------------------------------------------------------ chapitres et sommaire
## Chapitres et sommaire (demande d'Axel, 23/12) : le livre s'ouvre sur le sommaire, toucher une
## ligne mène au chapitre ; en tournant les pages, on passe du sommaire au premier chapitre, puis d'un
## chapitre au suivant.
func au_sommaire() -> bool:
	return chapitre == "" and not chapitres.is_empty()


func _rang(id: String) -> int:
	for k in chapitres.size():
		if chapitres[k]["id"] == id:
			return k
	return -1


func contenu() -> Array:
	var k := _rang(chapitre)
	return chapitres[k]["contenu"] if k >= 0 else []


## Ce que montre le chapitre ouvert.
func _charger() -> void:
	var c := contenu()
	recettes = recettes_toutes.filter(func(r): return r["id"] in c)


func aller_au_chapitre(id: String) -> void:
	if id == chapitre or _anime:
		return
	_tourner_vers(-1 if id == "" or (chapitre != "" and _rang(id) < _rang(chapitre)) else 1, id, 0)


## Le sommaire : la moitié des chapitres sur chaque page (sept au plus), sous « Sommaire » à gauche et
## le nom de la partie à droite.
const HAUT_LIGNE := 17.0


func _page_sommaire(p: VBoxContainer, i: int) -> void:
	p.alignment = BoxContainer.ALIGNMENT_BEGIN
	p.add_theme_constant_override("separation", 0)
	var titre := str(Donnees.livre["sommaire"] if i == 0 else Donnees.livre["titres"][_partie()])
	_etiquette(p, titre, 9).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gauche := ceili(chapitres.size() / 2.0)
	for c in chapitres.slice(0, gauche) if i == 0 else chapitres.slice(gauche):
		var n: int = c["contenu"].size()
		var b := _ligne_livre(p, Donnees.texture(c["icone"]), str(c["nom"]), str(n), func(): aller_au_chapitre(c["id"]))
		b.set_meta("chapitre", c["id"])
		if c["contenu"].any(_est_neuf):
			_point_neuf(b)


## Le nom du chapitre en tête de page ; le toucher ramène au sommaire.
func _titre_chapitre(p: VBoxContainer) -> void:
	var k := _rang(chapitre)
	if k < 0:
		return
	var l := _etiquette(p, "‹ " + str(chapitres[k]["nom"]), 9)
	l.name = "Chapitre"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.au_toucher(l, aller_au_chapitre.bind(""))


## La partie du livre, clé de data/livre.json.
func _partie() -> String:
	return "recettes"


func _est_neuf(id: String) -> bool:
	return hud.recettes_neuves().has(id)


## Une ligne à toucher : image, nom, et un mot à droite.
func _ligne_livre(p: Control, tex: Texture2D, nom: String, fin: String, action: Callable, choisie := false) -> Control:
	var r := PanelContainer.new()
	r.custom_minimum_size = Vector2(PAGE.x - 16, HAUT_LIGNE)
	var st := StyleBoxFlat.new()
	st.bg_color = Donnees.couleur("sable_2") if choisie else Color.TRANSPARENT
	st.border_color = Donnees.couleur("sable_1" if choisie else "sable_2")
	st.border_width_bottom = 1
	st.content_margin_right = 4
	r.add_theme_stylebox_override("panel", st)
	p.add_child(r)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(h)
	var ic := TextureRect.new()
	ic.name = "Image"
	ic.texture = tex
	ic.custom_minimum_size = Vector2(18, HAUT_LIGNE - 1)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var tient := tex == null or (tex.get_width() <= 18 and tex.get_height() <= HAUT_LIGNE - 1)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED if tient else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var l := _etiquette(h, nom, 8)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if fin != "":
		_etiquette(h, fin, 7).add_theme_color_override("font_color", Donnees.couleur("roux_3"))
	hud.au_toucher(r, action)
	return r


func _etiquette(p: Control, texte: String, corps: int) -> Label:
	var l := Label.new()
	l.text = texte
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", corps)
	l.add_theme_color_override("font_color", Donnees.couleur("roux_2"))
	l.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return l


## Pastille verte : quelque chose de pas encore vu.
func _point_neuf(ligne: Control) -> void:
	var point := ColorRect.new()
	point.color = Donnees.couleur("vegetation_4")
	point.custom_minimum_size = Vector2(3, 3)
	point.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	point.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.get_child(0).add_child(point)


func _coin_page(i: int) -> Vector2:
	return Vector2(TAILLE.x / 2 - PAGE.x if i == 0 else TAILLE.x / 2, 12)


func _coin(texte: String, sens: int) -> void:
	var b := Button.new()
	b.text = texte
	b.size = Vector2(20, 18)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = Langue.t("Page précédente") if sens < 0 else Langue.t("Page suivante")
	b.pressed.connect(func(): tourner(sens))
	add_child(b)
	_coins.append(b)
	if hud._barre_tactile:
		b.add_theme_font_size_override("font_size", 14)
	# le coin tient sur la reliure, dans la marge de la page : quelle que soit la taille que l'habillage
	# lui donne, il ne dépasse pas en bas et ne couvre aucune ligne
	var caler := func():
		b.position.y = TAILLE.y - 10.0 - b.size.y
		b.position.x = _coin_page(0).x + 6.0 - b.size.x if sens < 0 else _coin_page(1).x + PAGE.x - 6.0
	b.resized.connect(caler)
	caler.call()


func _remplir() -> void:
	for i in 2:
		for c in _pages[i].get_children():
			_pages[i].remove_child(c)
			c.queue_free()
		_pages[i].alignment = BoxContainer.ALIGNMENT_CENTER
		_pages[i].add_theme_constant_override("separation", 3)
		if au_sommaire():
			_page_sommaire(_pages[i], i)
		else:
			_remplir_page(_pages[i], i)
	queue_redraw()
	# un coin ne se montre que s'il mène quelque part
	_coins[0].visible = not _page_voisine(-1).is_empty()
	_coins[1].visible = not _page_voisine(1).is_empty()


## Contenu d'une page : grande icône de ce qu'on obtient, son nom, les ingrédients, le lieu.
func _remplir_page(p: VBoxContainer, i: int) -> void:
	var k := double * 2 + i
	if k >= recettes.size():
		var vide := Label.new()
		vide.text = "?" if k == recettes.size() else ""
		vide.tooltip_text = Langue.t("Combine des ressources à l'atelier pour remplir le livre.")
		vide.mouse_filter = Control.MOUSE_FILTER_PASS
		vide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vide.add_theme_font_size_override("font_size", 16)
		vide.add_theme_color_override("font_color", Donnees.couleur("sable_1"))
		vide.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
		p.add_child(vide)
		return
	if i == 0:
		_titre_chapitre(p)
	var r: Dictionary = recettes[k]
	# ce qu'on obtient, dessiné comme sur la peau de l'atelier
	var produit: Dictionary = r.get("produit", {})
	var tex: Texture2D = Donnees.dessin_ressource(produit.keys()[0], "dessin") if not produit.is_empty() else null
	if tex == null:
		# un objet qui se pose (lit, feu…) : son vrai dessin, pas l'icône réduite qu'on regrossirait
		tex = hud.dessin_objet(str(r["place_objet"]), 40) if r.has("place_objet") else hud.icone_produit(r)
	var grand := TextureRect.new()
	grand.texture = tex
	grand.custom_minimum_size = Vector2(40, 40)
	grand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# à sa taille, pixels nets ; seule une petite icône est doublée
	var petite: bool = tex != null and maxf(tex.get_width(), tex.get_height()) <= 14.0
	if petite:
		grand.custom_minimum_size = tex.get_size() * 2.0
		grand.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if petite else TextureRect.STRETCH_KEEP_CENTERED
	grand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	grand.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(grand)
	var nom := Label.new()
	nom.text = r["nom"]
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nom.custom_minimum_size = Vector2(PAGE.x - 16, 0)
	nom.add_theme_font_size_override("font_size", 9)
	nom.add_theme_color_override("font_color", Donnees.couleur("roux_2"))
	nom.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	nom.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(nom)
	var ligne := HBoxContainer.new()
	ligne.alignment = BoxContainer.ALIGNMENT_CENTER
	ligne.add_theme_constant_override("separation", 4)
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(ligne)
	# les ingrédients, dessinés comme sur la peau de l'atelier, et leur nombre
	for id in r.get("cout", {}):
		var paire := HBoxContainer.new()
		paire.add_theme_constant_override("separation", 0)
		paire.tooltip_text = Donnees.nom_ressource(id)
		paire.mouse_filter = Control.MOUSE_FILTER_PASS
		hud.au_toucher(paire, hud.ouvrir_ressource.bind(id))    # comment obtenir cet ingrédient
		var t := Donnees.dessin_ressource(id)
		if t:
			var ic := TextureRect.new()
			ic.texture = t
			ic.mouse_filter = Control.MOUSE_FILTER_PASS
			ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			paire.add_child(ic)
		var nb := Label.new()
		nb.text = "×%d" % int(r["cout"][id])
		nb.add_theme_font_size_override("font_size", 9)
		nb.add_theme_color_override("font_color", Donnees.couleur("roux_2"))
		nb.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
		paire.add_child(nb)
		ligne.add_child(paire)
	hud.ajouter_icone_lieu(ligne, r)
	if Donnees.lieu_de_fabrication(r) != "":
		# se fait dans la fenêtre d'un bâtiment ou d'un feu, pas sur la peau : on dit où
		var ou := _etiquette(p, Donnees.ou_fabriquer(r), 8)
		ou.name = "Ou"
		ou.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ou.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ou.custom_minimum_size = Vector2(PAGE.x - 16, 0)
		_faire_briller(grand, r)
		return
	var prep := Button.new()
	prep.icon = Donnees.texture("ui/icone_fabriquer.png")
	prep.tooltip_text = Langue.t("Poser au sol")
	prep.custom_minimum_size = Vector2(30, 20)
	prep.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prep.focus_mode = Control.FOCUS_NONE
	prep.disabled = not Etat.possede(r.get("cout", {}))
	hud.expliquer(prep, func(): return Langue.t("Il manque : ") + Etat.manquants(r.get("cout", {})))
	prep.pressed.connect(func(): hud.preparer_recette(r))
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_PASS
	centre.add_child(prep)
	p.add_child(centre)
	_faire_briller(grand, r)


## Une recette toute neuve brille un instant.
func _faire_briller(grand: Control, r: Dictionary) -> void:
	if hud.recettes_neuves().has(r["id"]):
		var tw := grand.create_tween().set_loops(3)
		tw.tween_property(grand, "modulate", Donnees.couleur("ciel_3"), 0.25)
		tw.tween_property(grand, "modulate", Color.WHITE, 0.25)


## Tourne d'une double page (sens +1 ou -1) : la feuille pivote autour de la reliure, en deux
## demi-tours (elle se replie jusqu'à la tranche, le contenu change, elle se rabat de l'autre côté).
func tourner(sens: int) -> void:
	var v := _page_voisine(sens)
	if not _anime and not v.is_empty():
		_tourner_vers(sens, v[0], v[1])


## [chapitre, double page] qui suit ou précède, ou [] au bout du livre.
func _page_voisine(sens: int) -> Array:
	if not au_sommaire() and double + sens >= 0 and double + sens < nb_doubles():
		return [chapitre, double + sens]
	if chapitres.is_empty():
		return []
	if sens < 0:
		return [] if au_sommaire() else ["", 0]
	var k := _rang(chapitre) + 1
	return [chapitres[k]["id"], 0] if k < chapitres.size() else []


func _tourner_vers(sens: int, ou: String, cible: int) -> void:
	_anime = true
	Sons.interface("page")
	var depart := 1 if sens > 0 else 0          # la page qui se soulève
	var arrivee := 1 - depart
	_feuille.visible = true
	_feuille.position = _coin_page(depart)
	_feuille.pivot_offset = Vector2(0 if depart == 1 else PAGE.x, 0)
	_feuille.scale = Vector2.ONE
	_feuille.queue_redraw()
	_pages[depart].modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_feuille, "scale:x", 0.0, DUREE_DEMI_TOUR).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		chapitre = ou
		double = cible
		_charger()
		_remplir()
		_pages[arrivee].modulate.a = 0.0
		_pages[depart].modulate.a = 1.0
		_feuille.position = _coin_page(arrivee)
		_feuille.pivot_offset = Vector2(0 if arrivee == 1 else PAGE.x, 0))
	tw.tween_property(_feuille, "scale:x", 1.0, DUREE_DEMI_TOUR).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_feuille.visible = false
		_pages[arrivee].modulate.a = 1.0
		_anime = false)


func _gui_input(event: InputEvent) -> void:
	# glisser le doigt (ou la souris) sur le livre tourne la page
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_appui = event.position
		elif abs(event.position.x - _appui.x) > 30:
			tourner(-1 if event.position.x > _appui.x else 1)


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey) or not event.pressed:
		return
	if event.keycode in [KEY_RIGHT, KEY_D]:
		tourner(1)
		get_viewport().set_input_as_handled()
	elif event.keycode in [KEY_LEFT, KEY_Q]:
		tourner(-1)
		get_viewport().set_input_as_handled()


func _draw() -> void:
	# couverture de cuir ornée : frise de points d'ocre, coins d'os gravés, tranche des feuilles,
	# deux pages de parchemin, reliure au milieu
	var cx := TAILLE.x / 2
	var couv := Rect2(Vector2(cx - PAGE.x - 12, 0), Vector2(PAGE.x * 2 + 24, PAGE.y + 24))
	draw_rect(couv, Donnees.couleur("roux_1"))
	draw_rect(couv.grow(-1), Donnees.couleur("roux_2"))
	draw_rect(couv.grow(-2), Donnees.couleur("roux_3"))
	# couture le long du bord
	for x in range(int(couv.position.x) + 4, int(couv.end.x) - 4, 4):
		draw_rect(Rect2(x, couv.position.y + 3, 2, 1), Donnees.couleur("sable_1"))
		draw_rect(Rect2(x, couv.end.y - 4, 2, 1), Donnees.couleur("sable_1"))
	for y in range(int(couv.position.y) + 6, int(couv.end.y) - 6, 4):
		draw_rect(Rect2(couv.position.x + 3, y, 1, 2), Donnees.couleur("sable_1"))
		draw_rect(Rect2(couv.end.x - 4, y, 1, 2), Donnees.couleur("sable_1"))
	# frise de points d'ocre, comme sur les parois peintes
	for x in range(int(couv.position.x) + 14, int(couv.end.x) - 12, 8):
		draw_rect(Rect2(x, couv.position.y + 6, 2, 2), Donnees.couleur("roux_5"))
		draw_rect(Rect2(x, couv.end.y - 8, 2, 2), Donnees.couleur("roux_5"))
	# coins d'os : triangle gravé de deux traits
	for coin in [couv.position, Vector2(couv.end.x, couv.position.y), Vector2(couv.position.x, couv.end.y), couv.end]:
		var sx := 1.0 if coin.x < cx else -1.0
		var sy := 1.0 if coin.y < couv.get_center().y else -1.0
		var tri := PackedVector2Array([coin, coin + Vector2(14 * sx, 0), coin + Vector2(0, 14 * sy)])
		draw_colored_polygon(tri, Donnees.couleur("sable_3"))
		draw_polyline(PackedVector2Array([coin + Vector2(14 * sx, 0), coin + Vector2(0, 14 * sy)]), Donnees.couleur("terre_4"), 1.0)
		draw_line(coin + Vector2(8 * sx, 0), coin + Vector2(0, 8 * sy), Donnees.couleur("terre_4"), 1.0)
		draw_rect(Rect2(coin + Vector2(3 * sx - (1 if sx < 0 else 0), 3 * sy - (1 if sy < 0 else 0)), Vector2(2, 2)), Donnees.couleur("roux_3"))
	for i in 3:
		draw_rect(Rect2(Vector2(cx - PAGE.x - 3 + i, 9 + i), Vector2(PAGE.x * 2 + 6 - i * 2, PAGE.y + 6)), Donnees.couleur("sable_1" if i % 2 == 0 else "sable_2"))
	for i in 2:
		_dessiner_parchemin(self, Rect2(_coin_page(i), PAGE), false)
	draw_rect(Rect2(Vector2(cx - 1, 10), Vector2(2, PAGE.y + 4)), Donnees.couleur("roux_2"))


func _dessiner_parchemin(c: CanvasItem, r: Rect2, feuille: bool) -> void:
	c.draw_rect(r, Donnees.couleur("sable_3"))
	# ombre près de la reliure et lignes de réglure très claires
	var vers_reliure := r.position.x < TAILLE.x / 2 - 1 and not feuille
	var x_ombre := r.position.x + r.size.x - 6 if vers_reliure else r.position.x
	c.draw_rect(Rect2(Vector2(x_ombre, r.position.y), Vector2(6, r.size.y)), Donnees.couleur("sable_2"))
	for y in range(int(r.position.y) + 18, int(r.end.y) - 8, 14) if regle and not au_sommaire() else []:
		c.draw_rect(Rect2(Vector2(r.position.x + 10, y), Vector2(r.size.x - 20, 1)), Color(Donnees.couleur("sable_2"), 0.5))
	if feuille:
		c.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Donnees.couleur("sable_2"))
