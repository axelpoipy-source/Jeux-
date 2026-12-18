extends Control
## Atelier de fabrication, en plein écran : une peau tendue sur le sol en terre devant le
## personnage, le stock rangé à gauche sur la terre. Les ressources posées sur la peau sont
## dessinées en grand, chaque pièce avec son propre aspect (data/ressources : « au_sol »,
## dessins et scène par outils/atelier_art.py).
## On pose des ressources sur la peau, où l'on veut : glisser depuis le stock et lâcher à
## l'endroit choisi (souris ou doigt), ou toucher une ressource pour en poser une. Chaque pièce
## se redéplace en la glissant ; la glisser vers le stock, ou la toucher, la reprend. Puis on combine. La bonne combinaison fabrique et inscrit la recette dans le livre ; une
## mauvaise ne fait rien : les ressources restent au joueur. Toucher un tas sur la peau le reprend.
## Rien n'est retiré du stock avant la réussite : la peau n'est qu'une réservation.

# l'atelier s'adapte à l'écran : la terre se répète, la peau (9 tranches) s'étire entre ses piquets
const MARGE_PEAU := 20                    # coins de la peau (piquets), unités d'interface
const PIECE := Vector2(80, 80)            # une pièce dessinée sur la peau (160 pixels fins)

var hud: Node
var partie: Node
var pieces: Array             # pièces posées sur la peau {id, pos (0..1 dans la peau), aspect} ; partagé avec le HUD
var _stock: Control             # emplacement du stock (grille du sac à dos)
var _zone: Control              # la peau : on y dépose
var _piles: Control
var _retour: TextureRect
var _retour_texte: Label
var _anime := false          # fabrication en cours d'animation sur la peau
var _apercu: Button           # coin de la peau : ce que la combinaison posée fabriquerait
var _apercu_icone: TextureRect
var _apercu_texte: Label
var _apercu_id := ""          # recette montrée (pour ne relancer l'animation qu'au changement)


func construire(h: Node, p: Node, s: Array, taille: Vector2) -> void:
	hud = h
	partie = p
	pieces = s
	# arrondi au-dessus : sur un écran de largeur ou hauteur impaire, l'interface (×2) tombe sur un
	# demi-point ; arrondir en dessous laissait une bande grise d'un pixel à droite et en bas
	taille = taille.ceil()
	custom_minimum_size = taille
	size = taille
	var terre := TextureRect.new()
	terre.texture = Donnees.texture("ui/atelier_terre.png")
	terre.stretch_mode = TextureRect.STRETCH_TILE
	terre.size = taille
	terre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(terre)

	# stock à gauche, sur la terre (même grille que le sac à dos)
	_stock = Control.new()
	_stock.position = Vector2(14, 22)
	_stock.size = Vector2(92, taille.y - 60)
	_stock.set_drag_forwarding(Callable(), _peut_reprendre, _deposer_au_stock)
	add_child(_stock)

	# la peau occupe le reste, au-dessus de la rangée de boutons
	var peau_r := Rect2(Vector2(112, 14), Vector2(taille.x - 112 - 12, taille.y - 14 - 38))
	var peau := NinePatchRect.new()
	peau.texture = Donnees.texture("ui/atelier_peau.png")
	for c in ["patch_margin_left", "patch_margin_right", "patch_margin_top", "patch_margin_bottom"]:
		peau.set(c, MARGE_PEAU)
	peau.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	peau.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE
	peau.position = peau_r.position
	peau.size = peau_r.size
	peau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(peau)
	_zone = Control.new()
	_zone.position = peau_r.position + Vector2(8, 8)
	_zone.size = peau_r.size - Vector2(16, 16)
	_zone.set_drag_forwarding(Callable(), _peut_poser, _deposer_au_sol)
	add_child(_zone)
	_piles = Control.new()
	_piles.position = _zone.position
	_piles.size = _zone.size
	_piles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_piles)
	var centre := peau_r.get_center()
	_retour = TextureRect.new()
	_retour.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_retour.size = Vector2(24, 24)
	_retour.position = (centre - Vector2(12, 12)).floor()
	_retour.pivot_offset = Vector2(12, 12)
	_retour.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_retour)
	_retour_texte = Label.new()
	_retour_texte.position = (centre - Vector2(5, 12)).floor()
	_retour_texte.add_theme_font_size_override("font_size", 16)
	_retour_texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_retour_texte)
	_construire_apercu(peau_r)

	# actions sous la peau : combiner, tout reprendre, livre de recettes, fermer
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	actions.position = Vector2(floor(centre.x - 65), taille.y - 32)
	add_child(actions)
	_bouton_icone(actions, "ui/icone_fabriquer.png", "Combiner", combiner).name = "Combiner"
	_bouton_icone(actions, "ui/icone_rendre.png", "Tout reprendre", vider)
	var livre := _bouton_icone(actions, "ui/icone_livre.png", "Livre de recettes", func(): hud.ouvrir_livre())
	livre.name = "Livre"
	if not hud.recettes_neuves().is_empty():
		var tw := livre.create_tween().set_loops(3)
		tw.tween_property(livre, "modulate", Donnees.couleur("ciel_3"), 0.25)
		tw.tween_property(livre, "modulate", Color.WHITE, 0.25)
	var fermer := Button.new()
	fermer.text = "×"
	fermer.tooltip_text = "Fermer"
	fermer.custom_minimum_size = Vector2(30, 22)
	fermer.focus_mode = Control.FOCUS_NONE
	fermer.pressed.connect(func(): hud.fermer_panneau())
	actions.add_child(fermer)

	# cadre de branches ligaturées autour de l'écran
	var cadre := NinePatchRect.new()
	cadre.texture = Donnees.texture("ui/atelier_cadre.png")
	cadre.patch_margin_left = 12
	cadre.patch_margin_right = 12
	cadre.patch_margin_top = 12
	cadre.patch_margin_bottom = 12
	cadre.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	cadre.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	cadre.draw_center = false
	cadre.size = taille
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cadre)
	maj()


## Aperçu, dans le coin haut droit de la peau : dès que les pièces posées sont exactement celles
## d'une recette permise par le savoir atteint, un « ? » (pas encore découverte) ou l'icône de
## l'objet (déjà dans le livre). Le toucher combine.
func _construire_apercu(peau_r: Rect2) -> void:
	_apercu = Button.new()
	_apercu.name = "Apercu"
	_apercu.focus_mode = Control.FOCUS_NONE
	_apercu.size = Vector2(30, 30)
	_apercu.position = Vector2(peau_r.end.x - 30 - 10, peau_r.position.y + 10)
	_apercu.pivot_offset = _apercu.size / 2
	var case: StyleBox = hud._style_case(true)
	for st in ["normal", "hover", "pressed", "focus"]:
		_apercu.add_theme_stylebox_override(st, case)
	_apercu.pressed.connect(combiner)
	_apercu.visible = false
	add_child(_apercu)
	_apercu_icone = TextureRect.new()
	_apercu_icone.size = _apercu.size
	_apercu_icone.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_apercu_icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apercu_icone.pivot_offset = _apercu.size / 2
	_apercu_icone.scale = Vector2(2, 2)     # icône d'inventaire doublée (échelle entière) : lisible au pouce
	_apercu.add_child(_apercu_icone)
	_apercu_texte = Label.new()
	_apercu_texte.text = "?"
	_apercu_texte.size = _apercu.size
	_apercu_texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apercu_texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apercu_texte.add_theme_font_size_override("font_size", 20)
	_apercu_texte.add_theme_color_override("font_color", Donnees.couleur("ciel_3"))
	_apercu_texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apercu.add_child(_apercu_texte)


## Recette que fabriquerait la peau telle qu'elle est (ou {}) ; met l'aperçu à jour.
func _maj_apercu() -> void:
	if _apercu == null:
		return
	var r: Dictionary = {} if _anime else partie.recette_exacte(compte())
	_apercu.visible = not r.is_empty()
	if r.is_empty():
		_apercu_id = ""
		return
	var connue: bool = Etat.recette_connue(r["id"])
	var tex: Texture2D = hud.icone_produit(r) if connue else null
	_apercu_icone.texture = tex
	_apercu_texte.visible = tex == null
	_apercu.tooltip_text = str(r.get("nom", "")) if connue else ""
	var cle := str(r["id"]) + (":c" if connue else ":?")
	if cle != _apercu_id:
		_apercu_id = cle
		_apercu.scale = Vector2(0.4, 0.4)
		var tw := _apercu.create_tween()
		tw.tween_property(_apercu, "scale", Vector2(1.25, 1.25), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_apercu, "scale", Vector2.ONE, 0.12)


func _bouton_icone(parent: Control, chemin: String, nom: String, action: Callable) -> Button:
	var b := Button.new()
	b.icon = Donnees.texture(chemin)
	b.tooltip_text = nom
	b.custom_minimum_size = Vector2(30, 22)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## Combien de chaque ressource est posé sur la peau.
func compte() -> Dictionary:
	var c := {}
	for pc in pieces:
		c[pc["id"]] = int(c.get(pc["id"], 0)) + 1
	return c


## Ce qu'il reste d'une ressource dans le stock, une fois retiré ce qui est posé sur la peau.
func reste(id: String) -> int:
	var n := 0
	for pc in pieces:
		if pc["id"] == id:
			n += 1
	return Etat.quantite(id) - n


## Pose n pièces ; sans position, elles se rangent d'elles-mêmes en spirale autour du centre.
func poser(id: String, n := 1, pos = null) -> void:
	n = mini(n, reste(id))
	for i in n:
		var p: Vector2 = pos if pos != null else _place_libre()
		var aspects: Array = Donnees.ressources.get(id, {}).get("au_sol", [])
		var deja := Etat.quantite(id) - reste(id)
		pieces.append({"id": id, "pos": p.clamp(Vector2.ZERO, Vector2.ONE), "aspect": (deja + absi(hash(id))) % maxi(1, aspects.size())})
	maj()


## Spirale dorée autour du centre de la peau : chaque nouvelle pièce prend la place suivante.
func _place_libre() -> Vector2:
	var k := pieces.size()
	var a := k * 2.39996
	var r := 0.2 * sqrt(float(k))
	return Vector2(0.5 + cos(a) * r * 0.75, 0.5 + sin(a) * r).clamp(Vector2(0.05, 0.08), Vector2(0.95, 0.92))


func deplacer(i: int, pos: Vector2) -> void:
	if i < 0 or i >= pieces.size():
		return
	var pc: Dictionary = pieces[i]
	pieces.remove_at(i)
	pc["pos"] = pos.clamp(Vector2.ZERO, Vector2.ONE)
	pieces.append(pc)                 # la pièce déplacée passe au-dessus des autres
	maj()


func reprendre_piece(i: int) -> void:
	if i >= 0 and i < pieces.size():
		pieces.remove_at(i)
	maj()


## Reprend n pièces d'une ressource (les dernières posées).
func reprendre(id: String, n := 1) -> void:
	for k in range(pieces.size() - 1, -1, -1):
		if n <= 0:
			break
		if pieces[k]["id"] == id:
			pieces.remove_at(k)
			n -= 1
	maj()


func vider() -> void:
	pieces.clear()
	maj()


## Pose sur la peau tous les ingrédients d'une recette du livre (s'il y en a assez).
func preparer(r: Dictionary) -> void:
	pieces.clear()
	for id in r.get("cout", {}):
		poser(id, int(r["cout"][id]))
	maj()


func combiner() -> void:
	if _anime:
		return
	var avant := pieces.duplicate(true)
	var res: Dictionary = partie.combiner(compte(), true)
	Sons.interface("reussi" if res["resultat"] in ["reussi", "lieu"] else "rate")
	match res["resultat"]:
		"reussi":
			_fabriquer_sur_la_peau(res["recette"], avant)
		"lieu":
			# bonne combinaison, notée dans le livre, mais pas au bon endroit : l'icône du lieu clignote
			_montrer(hud.icone_lieu_texture(res["recette"]), "")
			_clignoter(_retour)
		"proche":
			_montrer(null, "?")
			_secouer()
		"manque":
			maj()
			_secouer()
		"occupe", "vide":
			_secouer()
		_:
			_montrer(null, "×")
			_secouer()


func _montrer(tex: Texture2D, texte: String) -> void:
	_retour.texture = tex
	_retour.scale = Vector2.ONE
	_retour.modulate = Color.WHITE
	_retour_texte.text = texte
	_retour_texte.modulate = Color.WHITE
	if texte != "":
		var tw := create_tween()
		tw.tween_interval(0.8)
		tw.tween_property(_retour_texte, "modulate:a", 0.0, 0.3)


func _clignoter(c: CanvasItem) -> void:
	var tw := create_tween().set_loops(3)
	tw.tween_property(c, "modulate:a", 0.2, 0.15)
	tw.tween_property(c, "modulate:a", 1.0, 0.15)


## La fabrication se fait sous les yeux, sur la peau : les ingrédients se rassemblent, se fondent
## en un nuage de poussière, et le produit apparaît à leur place (posé sur la peau s'il s'agit
## d'une ressource, sinon son icône y brille un instant). La fenêtre reste ouverte.
func _fabriquer_sur_la_peau(r: Dictionary, avant: Array) -> void:
	_anime = true
	_apercu.visible = false
	var centre := Vector2(0.5, 0.5)
	if not avant.is_empty():
		centre = Vector2.ZERO
		for pc in avant:
			centre += pc["pos"]
		centre /= avant.size()
	pieces.clear()                    # les ingrédients sont consommés ; leurs images finissent de glisser
	var cible := (centre * _piles.size - PIECE / 2).floor()
	var tw := create_tween().set_parallel(true)
	for b in _piles.get_children():
		tw.tween_property(b, "position", cible, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(b, "modulate:a", 0.0, 0.12).set_delay(0.22)
	tw.chain().tween_callback(func(): _apparaitre(r, centre))


func _apparaitre(r: Dictionary, centre: Vector2) -> void:
	pieces.clear()
	var neufs := 0
	var produit: Dictionary = r.get("produit", {})
	for id in produit:
		if not Donnees.ressources.has(id):
			continue
		for k in int(produit[id]):
			var a := neufs * 2.39996
			var d := 0.14 * sqrt(float(neufs))
			pieces.append({"id": id, "pos": (centre + Vector2(cos(a) * d * 0.75, sin(a) * d)).clamp(Vector2(0.05, 0.08), Vector2(0.95, 0.92)),
				"aspect": (k + absi(hash(id))) % maxi(1, Donnees.ressources[id].get("au_sol", []).size())})
			neufs += 1
	maj()
	_poussiere(centre * _piles.size + _piles.position)
	if neufs > 0:
		_retour.texture = null
		for b in _piles.get_children():
			b.pivot_offset = PIECE / 2
			b.scale = Vector2(0.2, 0.2)
			var tw := create_tween()
			tw.tween_property(b, "scale", Vector2(1.4, 1.4), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(b, "scale", Vector2.ONE, 0.14)
	else:
		# un feu, une hutte, un pont… : cela se construit dans le monde ; son icône brille sur la peau
		_montrer(hud.icone_produit(r), "")
		var tw := create_tween()
		tw.tween_property(_retour, "scale", Vector2(1.6, 1.6), 0.18)
		tw.tween_property(_retour, "scale", Vector2.ONE, 0.18)
		tw.tween_interval(0.8)
		tw.tween_property(_retour, "modulate:a", 0.0, 0.4)
	_anime = false
	_maj_apercu()


## Petit nuage de poussière de terre là où la fabrication a eu lieu.
func _poussiere(p: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p)                  # purement décoratif, mais jamais d'aléatoire sans graine
	for i in 7:
		var g := ColorRect.new()
		g.color = Donnees.couleur("sable_3")
		g.size = Vector2(2, 2)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.position = p.floor()
		add_child(g)
		var a := i * TAU / 7.0 + rng.randf_range(-0.3, 0.3)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(g, "position", (p + Vector2(cos(a), sin(a) * 0.6) * rng.randf_range(10, 18)).floor(), 0.4).set_ease(Tween.EASE_OUT)
		tw.tween_property(g, "modulate:a", 0.0, 0.4).set_delay(0.1)
		tw.chain().tween_callback(g.queue_free)


## Combinaison sans effet : les tas tremblent sur le sol.
func _secouer() -> void:
	var x0 := _zone.position.x
	var tw := create_tween()
	for dx in [-3, 3, -2, 2, 0]:
		tw.tween_property(_piles, "position:x", x0 + float(dx), 0.04)


func maj() -> void:
	if _stock == null:
		return
	for c in _stock.get_children():
		c.queue_free()
	for c in _piles.get_children():
		c.queue_free()
	# même grille que le sac à dos ; on y voit ce qui reste hors de la peau
	var grille: GridContainer = hud.grille_inventaire(_stock, func(id): poser(id), reste, 4)
	grille.set_drag_forwarding(Callable(), _peut_reprendre, _deposer_au_stock)
	for b in grille.get_children():
		if not b.has_meta("ressource"):
			# case vide : on peut quand même y lâcher une pièce pour la reprendre
			b.set_drag_forwarding(Callable(), _peut_reprendre, _deposer_au_stock)
			continue
		var id: String = b.get_meta("ressource")
		b.set_drag_forwarding(func(_p): return _glisser(b, id, "ressource") if reste(id) > 0 else null, _peut_reprendre, _deposer_au_stock)
	for i in pieces.size():
		_piles.add_child(_piece(i))
	_maj_apercu()


## Une pièce sur la peau, là où le joueur l'a lâchée : la toucher la reprend, la glisser la
## déplace (ou la rend au stock si on la lâche dessus).
func _piece(i: int) -> Button:
	var pc: Dictionary = pieces[i]
	var id: String = pc["id"]
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = Donnees.nom_ressource(id)
	b.size = PIECE
	b.position = (pc["pos"] * _piles.size - PIECE / 2).floor()
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var tex := _aspect(id, int(pc["aspect"]))
	if tex:
		var r := TextureRect.new()
		r.texture = tex
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.position = ((PIECE - tex.get_size()) / 2).floor()
		b.add_child(r)
	b.pressed.connect(func(): reprendre_piece(i))
	# lâcher une ressource ou une pièce sur une autre pièce la pose à cet endroit de la peau
	b.set_drag_forwarding(func(_p): return _glisser(b, id, "piece", i, int(pc["aspect"])),
		func(p, d): return _peut_poser(p + b.position, d),
		func(p, d): _deposer_au_sol(p + b.position, d))
	return b


func _aspect(id: String, k: int) -> Texture2D:
	var aspects: Array = Donnees.ressources.get(id, {}).get("au_sol", [])
	if not aspects.is_empty():
		return Donnees.texture(aspects[k % aspects.size()])
	var ic := Donnees.icone_ressource(id)
	return Donnees.texture(ic) if ic != "" else null


## Ce qui suit le doigt pendant un glisser : la pièce telle qu'elle sera posée, centrée sous le doigt.
func _glisser(source: Control, id: String, sorte: String, i := -1, aspect := -1):
	var tex := _aspect(id, aspect if aspect >= 0 else (Etat.quantite(id) - reste(id) + absi(hash(id))))
	var apercu := Control.new()
	if tex:
		var r := TextureRect.new()
		r.texture = tex
		r.position = -tex.get_size() / 2
		apercu.add_child(r)
	# l'aperçu vit dans l'espace de l'écran : il prend l'échelle de l'interface
	apercu.scale = Vector2(Donnees.ECHELLE_ART, Donnees.ECHELLE_ART)
	source.set_drag_preview(apercu)
	if sorte == "piece":
		source.modulate.a = 0.3         # la pièce soulevée s'efface de la peau pendant le glisser
		return {"piece": i}
	return {sorte: id}


func _peut_poser(_p: Vector2, d) -> bool:
	return d is Dictionary and (d.has("ressource") or d.has("piece"))


## p : position dans la peau (unités d'interface) ; on garde une position relative à la peau.
func _deposer_au_sol(p: Vector2, d) -> void:
	var rel := p / _piles.size
	if d.has("piece"):
		deplacer(int(d["piece"]), rel)
	else:
		poser(d["ressource"], 1, rel)


func _peut_reprendre(_p: Vector2, d) -> bool:
	return d is Dictionary and d.has("piece")


func _deposer_au_stock(_p: Vector2, d) -> void:
	reprendre_piece(int(d["piece"]))


func _notification(what: int) -> void:
	# glisser abandonné (lâché hors de toute zone) : la pièce soulevée réapparaît
	if what == NOTIFICATION_DRAG_END and is_inside_tree():
		for c in _piles.get_children():
			c.modulate.a = 1.0
