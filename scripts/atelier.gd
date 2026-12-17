extends Control
## Atelier de fabrication, en plein écran : une peau tendue sur le sol en terre devant le
## personnage, le stock rangé à gauche sur la terre. Les ressources posées sur la peau sont
## dessinées en grand, chaque pièce avec son propre aspect (data/ressources : « au_sol »,
## dessins et scène par outils/atelier_art.py).
## On pose des ressources sur la peau (glisser-déposer, ou toucher une ressource pour en poser
## une), puis on combine. La bonne combinaison fabrique et inscrit la recette dans le livre ; une
## mauvaise ne fait rien : les ressources restent au joueur. Toucher un tas sur la peau le reprend.
## Rien n'est retiré du stock avant la réussite : la peau n'est qu'une réservation.

# l'atelier s'adapte à l'écran : la terre se répète, la peau (9 tranches) s'étire entre ses piquets
const MARGE_PEAU := 20                    # coins de la peau (piquets), unités d'interface
# place de chaque pièce dans un tas ; les tas se rangent en 3 x 2 sur la peau
const DANS_TAS := [Vector2(0, 0), Vector2(-12, 6), Vector2(12, -4), Vector2(-4, -11), Vector2(7, 11), Vector2(-17, -6), Vector2(18, 7), Vector2(-8, 14)]
const TAS := Vector2(80, 58)

var hud: Node
var partie: Node
var sol: Dictionary            # partagé avec le HUD : survit au rafraîchissement du panneau
var _stock: Control             # emplacement du stock (grille du sac à dos)
var _zone: Control              # la peau : on y dépose
var _piles: Control
var _retour: TextureRect
var _retour_texte: Label


func construire(h: Node, p: Node, s: Dictionary, taille: Vector2) -> void:
	hud = h
	partie = p
	sol = s
	taille = taille.floor()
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


## Ce qu'il reste d'une ressource dans le stock, une fois retiré ce qui est posé au sol.
func reste(id: String) -> int:
	return Etat.quantite(id) - int(sol.get(id, 0))


func poser(id: String, n := 1) -> void:
	n = mini(n, reste(id))
	if n <= 0:
		return
	sol[id] = int(sol.get(id, 0)) + n
	maj()


func reprendre(id: String, n := 1) -> void:
	if not sol.has(id):
		return
	sol[id] = int(sol[id]) - n
	if int(sol[id]) <= 0:
		sol.erase(id)
	maj()


func vider() -> void:
	sol.clear()
	maj()


## Pose au sol tous les ingrédients d'une recette du livre (s'il y en a assez).
func preparer(r: Dictionary) -> void:
	sol.clear()
	for id in r.get("cout", {}):
		poser(id, int(r["cout"][id]))
	maj()


func combiner() -> void:
	var res: Dictionary = partie.combiner(sol.duplicate())
	match res["resultat"]:
		"reussi":
			var r: Dictionary = res["recette"]
			sol.clear()
			maj()
			_montrer(hud.icone_produit(r), "")
			var tw := create_tween()
			tw.tween_property(_retour, "scale", Vector2(1.6, 1.6), 0.18)
			tw.tween_property(_retour, "scale", Vector2.ONE, 0.18)
			tw.tween_interval(0.35)
			tw.tween_callback(func(): hud.fermer_panneau())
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
			continue
		var id: String = b.get_meta("ressource")
		b.set_drag_forwarding(func(_p): return _glisser(b, id, "ressource") if reste(id) > 0 else null, _peut_reprendre, _deposer_au_stock)
	var k := 0
	for id in sol:
		if k >= 6:
			break
		var place := (Vector2([0.2, 0.5, 0.8][k % 3], [0.3, 0.72][k / 3]) * _piles.size).floor()
		var b := _tas(id, int(sol[id]), place)
		b.pressed.connect(func(): reprendre(id))
		b.set_drag_forwarding(func(_p): return _glisser(b, id, "pile"), Callable(), Callable())
		_piles.add_child(b)
		k += 1


## Un tas sur la peau : chaque pièce dessinée en grand, avec un aspect qui varie d'une pièce à
## l'autre ; au-delà de huit pièces, le nombre s'affiche à côté. Toucher le tas en reprend une.
func _tas(id: String, n: int, centre: Vector2) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = Donnees.nom_ressource(id)
	b.size = TAS
	b.position = centre - TAS / 2
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var aspects: Array = Donnees.ressources.get(id, {}).get("au_sol", [])
	var decal := absi(hash(id))
	for i in mini(n, DANS_TAS.size()):
		var tex: Texture2D
		if aspects.is_empty():
			tex = Donnees.texture(Donnees.icone_ressource(id)) if Donnees.icone_ressource(id) != "" else null
		else:
			tex = Donnees.texture(aspects[(i + decal) % aspects.size()])
		if tex == null:
			continue
		var r := TextureRect.new()
		r.texture = tex
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.position = TAS / 2 + DANS_TAS[i] - tex.get_size() / 2
		b.add_child(r)
	if n > DANS_TAS.size() or aspects.is_empty():
		var l := Label.new()
		l.text = "×%d" % n
		l.position = Vector2(TAS.x - 14, TAS.y - 14)
		l.add_theme_font_size_override("font_size", 10)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	return b


func _glisser(source: Control, id: String, sorte: String):
	var apercu := TextureRect.new()
	var chemin := Donnees.icone_ressource(id)
	if chemin != "":
		apercu.texture = Donnees.texture(chemin)
	# l'aperçu suit le doigt dans l'espace de l'écran : il prend l'échelle de l'interface
	apercu.scale = Vector2(Donnees.ECHELLE_ART, Donnees.ECHELLE_ART)
	source.set_drag_preview(apercu)
	return {sorte: id}


func _peut_poser(_p: Vector2, d) -> bool:
	return d is Dictionary and d.has("ressource")


func _deposer_au_sol(_p: Vector2, d) -> void:
	poser(d["ressource"])


func _peut_reprendre(_p: Vector2, d) -> bool:
	return d is Dictionary and d.has("pile")


func _deposer_au_stock(_p: Vector2, d) -> void:
	reprendre(d["pile"])
