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
var recettes: Array = []
var double := 0                   # indice de la double page affichée
var _pages: Array = []            # [gauche, droite] : conteneurs du contenu des pages
var _feuille: Control             # la feuille qui tourne
var _anime := false
var _appui := Vector2.ZERO


func construire(h: Node, liste: Array, depart := 0) -> void:
	hud = h
	recettes = liste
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
	_coin(Vector2(_coin_page(0).x + 2, TAILLE.y - 22), "‹", -1)
	_coin(Vector2(_coin_page(1).x + PAGE.x - 22, TAILLE.y - 22), "›", 1)
	_remplir()


func nb_doubles() -> int:
	return maxi(1, int(ceil(recettes.size() / 2.0)))


func _coin_page(i: int) -> Vector2:
	return Vector2(TAILLE.x / 2 - PAGE.x if i == 0 else TAILLE.x / 2, 12)


func _coin(pos: Vector2, texte: String, sens: int) -> void:
	var b := Button.new()
	b.text = texte
	b.position = pos
	b.size = Vector2(20, 18)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Page précédente" if sens < 0 else "Page suivante"
	b.pressed.connect(func(): tourner(sens))
	add_child(b)


func _remplir() -> void:
	for i in 2:
		for c in _pages[i].get_children():
			c.queue_free()
		_remplir_page(_pages[i], i)


## Contenu d'une page : grande icône de ce qu'on obtient, son nom, les ingrédients, le lieu.
func _remplir_page(p: VBoxContainer, i: int) -> void:
	var k := double * 2 + i
	if k >= recettes.size():
		var vide := Label.new()
		vide.text = "?" if k == recettes.size() else ""
		vide.tooltip_text = "Combine des ressources à l'atelier pour remplir le livre."
		vide.mouse_filter = Control.MOUSE_FILTER_PASS
		vide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vide.add_theme_font_size_override("font_size", 16)
		vide.add_theme_color_override("font_color", Donnees.couleur("sable_1"))
		vide.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
		p.add_child(vide)
		return
	var r: Dictionary = recettes[k]
	var tex: Texture2D = _aspect(r.get("produit", {}).keys()[0] if r.has("produit") else "")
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
		var t := _aspect(id)
		if t == null and Donnees.icone_ressource(id) != "":
			t = Donnees.texture(Donnees.icone_ressource(id))
		if t:
			var ic := TextureRect.new()
			ic.texture = t
			ic.mouse_filter = Control.MOUSE_FILTER_PASS
			# les dessins de la peau sont grands : dans la liste des ingrédients, à demi-taille
			ic.custom_minimum_size = Vector2(20, 20)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			paire.add_child(ic)
		var nb := Label.new()
		nb.text = "×%d" % int(r["cout"][id])
		nb.add_theme_font_size_override("font_size", 9)
		nb.add_theme_color_override("font_color", Donnees.couleur("roux_2"))
		nb.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
		paire.add_child(nb)
		ligne.add_child(paire)
	hud.ajouter_icone_lieu(ligne, r)
	var prep := Button.new()
	prep.icon = Donnees.texture("ui/icone_fabriquer.png")
	prep.tooltip_text = "Poser au sol"
	prep.custom_minimum_size = Vector2(30, 20)
	prep.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prep.focus_mode = Control.FOCUS_NONE
	prep.disabled = not Etat.possede(r.get("cout", {}))
	prep.pressed.connect(func(): hud.preparer_recette(r))
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_PASS
	centre.add_child(prep)
	p.add_child(centre)
	if hud.recettes_neuves().has(r["id"]):
		var tw := grand.create_tween().set_loops(3)
		tw.tween_property(grand, "modulate", Donnees.couleur("ciel_3"), 0.25)
		tw.tween_property(grand, "modulate", Color.WHITE, 0.25)


## Dessin d'une ressource telle qu'on la pose sur la peau, en version réduite pour le livre, ou null.
func _aspect(id: String) -> Texture2D:
	var petit: String = Donnees.ressources.get(id, {}).get("au_sol_petit", "")
	return Donnees.texture(petit) if petit != "" else null


## Tourne d'une double page (sens +1 ou -1) : la feuille pivote autour de la reliure, en deux
## demi-tours (elle se replie jusqu'à la tranche, le contenu change, elle se rabat de l'autre côté).
func tourner(sens: int) -> void:
	var cible := double + sens
	if _anime or cible < 0 or cible >= nb_doubles():
		return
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
		double = cible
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
	for y in range(int(r.position.y) + 18, int(r.end.y) - 8, 14) if regle else []:
		c.draw_rect(Rect2(Vector2(r.position.x + 10, y), Vector2(r.size.x - 20, 1)), Color(Donnees.couleur("sable_2"), 0.5))
	if feuille:
		c.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Donnees.couleur("sable_2"))
