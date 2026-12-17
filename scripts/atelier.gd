extends VBoxContainer
## Atelier de fabrication : une peau tendue sur le sol en terre devant le personnage, le stock
## sur le côté. Les ressources posées y sont dessinées en grand, chaque pièce avec son propre
## aspect (data/ressources : « au_sol », dessins par outils/atelier_art.py).
## On pose des ressources au sol (glisser-déposer, ou toucher une ressource pour en poser une),
## puis on combine. La bonne combinaison fabrique et inscrit la recette dans le livre ; une
## mauvaise ne fait rien : les ressources restent au joueur. Toucher un tas au sol le reprend.
## Rien n'est retiré du stock avant la réussite : le sol n'est qu'une réservation.

const TAILLE_SOL := Vector2(248, 124)
# emplacements des tas sur la peau (unités d'interface) et place de chaque pièce dans un tas
const PLACES := [Vector2(72, 48), Vector2(124, 46), Vector2(176, 48), Vector2(72, 86), Vector2(124, 88), Vector2(176, 86)]
const DANS_TAS := [Vector2(0, 0), Vector2(-9, 4), Vector2(9, -3), Vector2(-3, -8), Vector2(5, 8), Vector2(-12, -5), Vector2(13, 5), Vector2(-6, 10)]
const TAS := Vector2(56, 40)

var hud: Node
var partie: Node
var sol: Dictionary            # partagé avec le HUD : survit au rafraîchissement du panneau
var _grille: GridContainer
var _zone: Control
var _piles: Control
var _retour: TextureRect
var _retour_texte: Label


func construire(h: Node, p: Node, s: Dictionary) -> void:
	hud = h
	partie = p
	sol = s
	add_theme_constant_override("separation", 4)
	var corps := HBoxContainer.new()
	corps.add_theme_constant_override("separation", 6)
	add_child(corps)

	# stock à gauche : une case par ressource, son icône et ce qu'il en reste hors du sol
	_grille = GridContainer.new()
	_grille.columns = 3
	_grille.add_theme_constant_override("h_separation", 2)
	_grille.add_theme_constant_override("v_separation", 2)
	_grille.custom_minimum_size = Vector2(84, TAILLE_SOL.y)
	_grille.set_drag_forwarding(Callable(), _peut_reprendre, _deposer_au_stock)
	corps.add_child(_grille)

	var droite := VBoxContainer.new()
	droite.add_theme_constant_override("separation", 4)
	corps.add_child(droite)
	# le sol : terre, herbe, cailloux ; les tas posés dessus
	_zone = Control.new()
	_zone.custom_minimum_size = TAILLE_SOL
	_zone.clip_contents = true
	var fond := TextureRect.new()
	fond.texture = Donnees.texture("ui/atelier_sol.png")
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone.add_child(fond)
	_zone.set_drag_forwarding(Callable(), _peut_poser, _deposer_au_sol)
	droite.add_child(_zone)
	_piles = Control.new()
	_piles.size = TAILLE_SOL
	_piles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone.add_child(_piles)
	_retour = TextureRect.new()
	_retour.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_retour.size = Vector2(24, 24)
	_retour.position = Vector2(TAILLE_SOL.x / 2 - 12, TAILLE_SOL.y / 2 - 12)
	_retour.pivot_offset = Vector2(12, 12)
	_retour.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone.add_child(_retour)
	_retour_texte = Label.new()
	_retour_texte.position = Vector2(TAILLE_SOL.x / 2 - 5, TAILLE_SOL.y / 2 - 12)
	_retour_texte.add_theme_font_size_override("font_size", 16)
	_retour_texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone.add_child(_retour_texte)

	# actions : combiner, tout reprendre, ouvrir le livre de recettes, fermer
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 4)
	droite.add_child(actions)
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
	fermer.custom_minimum_size = Vector2(22, 22)
	fermer.focus_mode = Control.FOCUS_NONE
	fermer.pressed.connect(func(): hud.fermer_panneau())
	actions.add_child(fermer)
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
	var tw := create_tween()
	for dx in [-3, 3, -2, 2, 0]:
		tw.tween_property(_piles, "position:x", float(dx), 0.04)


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
