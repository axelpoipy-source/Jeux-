extends Control
## Atelier de fabrication, en plein écran : une peau tendue sur le sol en terre devant le
## personnage, le stock rangé à gauche sur la terre. Les ressources posées sur la peau sont
## dessinées en grand, chaque pièce avec son propre aspect (data/ressources : « au_sol »,
## dessins et scène par outils/atelier_art.py).
## On pose des ressources sur la peau (glisser-déposer, ou toucher une ressource pour en poser
## une), puis on combine. La bonne combinaison fabrique et inscrit la recette dans le livre ; une
## mauvaise ne fait rien : les ressources restent au joueur. Toucher un tas sur la peau le reprend.
## Rien n'est retiré du stock avant la réussite : la peau n'est qu'une réservation.

const SCENE := Vector2(480, 270)          # la scène dessinée (unités d'interface)
const PEAU := Rect2(134, 36, 322, 196)    # la peau dans la scène, là où l'on pose
# emplacements des tas sur la peau (dans la scène) et place de chaque pièce dans un tas
const PLACES := [Vector2(210, 96), Vector2(296, 92), Vector2(382, 96), Vector2(210, 170), Vector2(296, 174), Vector2(382, 170)]
const DANS_TAS := [Vector2(0, 0), Vector2(-12, 6), Vector2(12, -4), Vector2(-4, -11), Vector2(7, 11), Vector2(-17, -6), Vector2(18, 7), Vector2(-8, 14)]
const TAS := Vector2(80, 58)

var hud: Node
var partie: Node
var sol: Dictionary            # partagé avec le HUD : survit au rafraîchissement du panneau
var _grille: GridContainer
var _zone: Control
var _piles: Control
var _retour: TextureRect
var _retour_texte: Label


func construire(h: Node, p: Node, s: Dictionary, taille: Vector2) -> void:
	hud = h
	partie = p
	sol = s
	custom_minimum_size = taille
	size = taille
	# la terre déborde si l'écran est plus large que la scène ; la scène reste au pixel près, centrée
	var fond_terre := ColorRect.new()
	fond_terre.color = Donnees.couleur("terre_2")
	fond_terre.size = taille
	fond_terre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fond_terre)
	var o := ((taille - SCENE) / 2).floor()
	var scene := TextureRect.new()
	scene.texture = Donnees.texture("ui/atelier_sol.png")
	scene.position = o
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scene)

	# stock à gauche, sur la terre : une case par ressource, ce qu'il en reste hors de la peau
	_grille = GridContainer.new()
	_grille.columns = 4
	_grille.add_theme_constant_override("h_separation", 2)
	_grille.add_theme_constant_override("v_separation", 2)
	_grille.position = o + Vector2(12, 30)
	_grille.custom_minimum_size = Vector2(112, 190)
	_grille.set_drag_forwarding(Callable(), _peut_reprendre, _deposer_au_stock)
	add_child(_grille)

	# la peau : zone où l'on dépose, et les tas
	_zone = Control.new()
	_zone.position = o + PEAU.position
	_zone.size = PEAU.size
	_zone.set_drag_forwarding(Callable(), _peut_poser, _deposer_au_sol)
	add_child(_zone)
	_piles = Control.new()
	_piles.position = o
	_piles.size = SCENE
	_piles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_piles)
	var centre := o + PEAU.get_center()
	_retour = TextureRect.new()
	_retour.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_retour.size = Vector2(24, 24)
	_retour.position = centre - Vector2(12, 12)
	_retour.pivot_offset = Vector2(12, 12)
	_retour.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_retour)
	_retour_texte = Label.new()
	_retour_texte.position = centre - Vector2(5, 12)
	_retour_texte.add_theme_font_size_override("font_size", 16)
	_retour_texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_retour_texte)

	# actions sous la peau : combiner, tout reprendre, livre de recettes, fermer
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	actions.position = o + Vector2(PEAU.get_center().x - 64, PEAU.end.y + 8)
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
	var x0 := ((size - SCENE) / 2).floor().x
	var tw := create_tween()
	for dx in [-3, 3, -2, 2, 0]:
		tw.tween_property(_piles, "position:x", x0 + float(dx), 0.04)


func maj() -> void:
	if _grille == null:
		return
	for c in _grille.get_children():
		c.queue_free()
	for c in _piles.get_children():
		c.queue_free()
	var ids := Etat.inventaire.keys()
	ids.sort()
	for id in ids:
		var n := reste(id)
		if n <= 0 and not sol.has(id):
			continue
		var b := _case(id, n)
		b.disabled = n <= 0
		b.pressed.connect(func(): poser(id))
		b.set_drag_forwarding(func(_p): return _glisser(b, id, "ressource") if reste(id) > 0 else null, Callable(), Callable())
		_grille.add_child(b)
	var k := 0
	for id in sol:
		if k >= PLACES.size():
			break
		var b := _tas(id, int(sol[id]), PLACES[k])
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


## Case d'une ressource : son icône et un nombre, rien d'autre (le nom en infobulle).
func _case(id: String, n: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(26, 22)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = Donnees.nom_ressource(id)
	var chemin := Donnees.icone_ressource(id)
	if chemin != "":
		b.icon = Donnees.texture(chemin)
		b.text = str(n)
	else:
		b.text = "%d %s" % [n, Donnees.nom_ressource(id).substr(0, 4)]
	b.add_theme_font_size_override("font_size", 9)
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
