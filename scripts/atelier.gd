extends Control
## Atelier de fabrication, en plein écran : une peau de bête déroulée par terre,
## sur le sol du biome où l'on se trouve, où de petites bêtes se promènent (et se cachent sous les
## pièces posées) ; le stock rangé à gauche. Décor de l'âge : data/ambiance/<âge>.json, « atelier ». Les ressources posées sur la peau sont
## dessinées en grand, chaque pièce avec son propre aspect (data/ressources : « au_sol »,
## dessins et scène par outils/atelier_art.py).
## On pose des ressources sur la peau, où l'on veut : glisser depuis le stock et lâcher à
## l'endroit choisi (souris ou doigt), ou toucher une ressource pour en poser une. Chaque pièce
## se redéplace en la glissant ; la glisser vers le stock, ou la toucher, la reprend. À droite de
## la peau, des cases proposent ce que les pièces peuvent fabriquer (4 silex : « ×4 » éclats d'un
## coup ; plusieurs recettes possibles : une case par recette) ; ou bien on combine. La bonne combinaison fabrique et inscrit la recette dans le livre ; une
## mauvaise ne fait rien : les ressources restent au joueur. Toucher un tas sur la peau le reprend.
## Toute la pile d'un coup : Ctrl (action « pile » de data/controles.json) en touchant ou en lâchant une
## ressource, ou un appui long au doigt ; pareil sur une pièce posée pour reprendre toutes ses semblables.
## Rien n'est retiré du stock avant la réussite : la peau n'est qu'une réservation.

# l'atelier s'adapte à l'écran : la terre se répète, la peau (9 tranches) s'étire entre ses piquets
const PIECE := Vector2(80, 80)            # une pièce dessinée sur la peau (160 pixels fins)

var hud: Node
var partie: Node
var pieces: Array             # pièces posées sur la peau {id, pos (0..1 dans la peau), aspect, n (pile)} ; partagé avec le HUD
var _case := CASE              # côtés des cases du stock et de celles des choix
var _cote_choix := 30.0
var _stock: Defile              # emplacement du stock (grille du sac à dos), qui défile quand il déborde
var _zone: Control              # la peau : on y dépose
var _piles: Control
var _retour: TextureRect
var _retour_texte: Label
var _anime := false          # fabrication en cours d'animation sur la peau
var _choix: VBoxContainer     # à droite de la peau : ce que les pièces posées peuvent fabriquer
var _choix_cle := ""          # choix montrés (pour ne relancer l'animation qu'au changement)
var choix: Array = []         # [{recette, fois, exacte}] de Partie.choix_possibles(), dans l'ordre des cases
const CHOIX_MAX := 4
const COLONNES := 4
const CASE := 20.0             # une case du stock, à la souris (au doigt : hud.au_doigt)
const PILE_MIN := 5            # à partir de ce nombre, un lot fabriqué se pose en une seule pile
var _peau: TextureRect        # la peau de bête
var _betes_calque: Control    # petites bêtes : sous les pièces (elles s'y cachent), sur la peau et l'herbe
var _betes: Array = []        # {noeud, images (8 directions x 2), pos, cap, vitesse, etat, cible, minuteur, pas}
var _rng := RandomNumberGenerator.new()


func construire(h: Node, p: Node, s: Array, taille: Vector2) -> void:
	hud = h
	partie = p
	pieces = s
	# arrondi au-dessus : sur un écran de largeur ou hauteur impaire, l'interface (×2) tombe sur un
	# demi-point ; arrondir en dessous laissait une bande grise d'un pixel à droite et en bas
	taille = taille.ceil()
	custom_minimum_size = taille
	size = taille
	var decor: Dictionary = Donnees.ambiance.get("atelier", {})
	var terre := TextureRect.new()
	var pays := _sol_du_pays(decor)
	terre.texture = Donnees.texture(pays.get("sol", decor.get("sol", "ui/atelier_prairie.png")))
	terre.stretch_mode = TextureRect.STRETCH_TILE
	terre.size = taille
	terre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(terre)

	# stock à gauche, sur l'herbe (même grille que le sac à dos)
	# des rangs entiers jusqu'au bas de l'écran, et la place de la barre de défilement à droite
	_stock = Defile.new()
	_stock.name = "Stock"
	_stock.position = Vector2(14, 22)
	_case = hud.au_doigt(CASE)
	_cote_choix = hud.au_doigt(30)
	var bouton := Vector2(hud.au_doigt(30), hud.au_doigt(22))
	var rang := _case + 2
	_stock.size = Vector2(COLONNES * rang - 2 + 10, floorf((taille.y - 36 - bouton.y) / rang) * rang - 2)
	_stock.set_drag_forwarding(Callable(), _peut_reprendre, _deposer_au_stock)
	add_child(_stock)

	# la peau de bête, centrée dans la place libre au-dessus de la rangée de boutons
	_peau = TextureRect.new()
	_peau.texture = Donnees.texture(decor.get("peau", "ui/atelier_peau_bete.png"))
	_peau.size = _peau.texture.get_size()
	var gauche := _stock.position.x + _stock.size.x + 2
	var libre := Rect2(Vector2(gauche, 2), Vector2(taille.x - gauche - 4, taille.y - 2 - bouton.y - 14))
	_peau.position = (libre.get_center() - _peau.size / 2).floor()
	_peau.position.x = maxf(_peau.position.x, gauche - 6)
	_peau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_peau)
	# l'ombre de la peau, et l'herbe, le sable ou la neige qui repasse sur son bord
	if pays.has("bord"):
		var bord := TextureRect.new()
		bord.name = "Bord"
		bord.texture = Donnees.texture(pays["bord"])
		bord.size = _peau.size
		bord.position = _peau.position
		bord.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bord)
	# le dos de la peau, où l'on pose : rectangle donné en pixels fins de l'image
	var z: Array = decor.get("zone", [0, 0, _peau.size.x * Donnees.ECHELLE_ART, _peau.size.y * Donnees.ECHELLE_ART])
	var peau_r := Rect2(_peau.position + Vector2(z[0], z[1]) / Donnees.ECHELLE_ART, Vector2(z[2], z[3]) / Donnees.ECHELLE_ART)
	_betes_calque = Control.new()
	_betes_calque.size = taille
	_betes_calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_betes_calque)
	_zone = Control.new()
	_zone.position = peau_r.position
	_zone.size = peau_r.size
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
	_construire_apercu(Rect2(_peau.position + Vector2(0, 6), _peau.size - Vector2(24, 0)))
	_lacher_betes(decor, Rect2(Vector2(gauche - 4, 0), taille - Vector2(gauche - 4, 0)), pays)

	# actions sous la peau : combiner, tout reprendre, livre de recettes (la croix rouge, en haut à droite, ferme)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	actions.position = Vector2(floor(centre.x - bouton.x * 1.5 - 3), taille.y - 10 - bouton.y)
	add_child(actions)
	_bouton_icone(actions, "ui/atelier/bouton_fabriquer.png", Langue.t("Combiner"), combiner).name = "Combiner"
	_bouton_icone(actions, "ui/atelier/bouton_rendre.png", Langue.t("Tout reprendre"), vider)
	var livre := _bouton_icone(actions, "ui/atelier/bouton_livre.png", Langue.t("Livre de recettes"), func(): hud.ouvrir_livre())
	livre.name = "Livre"
	if not hud.recettes_neuves().is_empty():
		var tw := livre.create_tween().set_loops(3)
		tw.tween_property(livre, "modulate", Donnees.couleur("ciel_3"), 0.25)
		tw.tween_property(livre, "modulate", Color.WHITE, 0.25)

	# cadre de branches ligaturées autour de l'écran
	# (cuit à la taille de l'écran : la répétition par la carte graphique zébrait l'écran des téléphones)
	var cadre: TextureRect = hud.cadre_cuit("ui/atelier_cadre.png", 12 * Donnees.ECHELLE_ART, taille, false)
	add_child(cadre)
	maj()


## Le sol du pays où se tient le personnage (demande d'Axel du 23/12), pris dans « atelier.sols » :
## {sol, bord, bestioles}. Vide quand l'âge a son propre atelier (terre battue, forge, cour, pavé : outils/atelier_ages.py).
func _sol_du_pays(decor: Dictionary) -> Dictionary:
	if Donnees.habillage_textures.has(decor.get("sol", "")):
		return {}
	var id := ""
	if partie.monde != null and partie.monde.has_method("sol_atelier") and partie.humain != null:
		id = partie.monde.sol_atelier(partie.humain.position, decor)
	var sols: Dictionary = decor.get("sols", {})
	return sols.get(id, sols.get(str(decor.get("sol_defaut", "")), {}))


## Choix, en colonne de petites cases dans le coin haut droit de la peau : tout ce que les pièces
## posées peuvent fabriquer. Pile une recette, ou plusieurs fois une recette (4 silex : « ×4 »
## éclats), même pas encore découverte : un « ? » tant qu'elle n'est pas dans le livre, l'icône
## de l'objet ensuite. Puis les recettes du livre qui ne prennent qu'une partie des pièces (case
## plus pâle). Toucher une case fabrique ce choix-là.
func _construire_apercu(peau_r: Rect2) -> void:
	_choix = VBoxContainer.new()
	_choix.name = "Choix"
	_choix.add_theme_constant_override("separation", 4)
	_choix.position = Vector2(peau_r.end.x - _cote_choix - 10, peau_r.position.y + 10)
	_choix.size = Vector2.ONE * _cote_choix
	add_child(_choix)


func _case_choix(i: int, c: Dictionary) -> Button:
	var r: Dictionary = c["recette"]
	var b := Button.new()
	b.name = "Choix%d" % i
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2.ONE * _cote_choix
	b.pivot_offset = b.custom_minimum_size / 2
	var case: StyleBox = _ecuelle("atelier_case_choix")
	if case == null:
		case = hud._style_case(c["exacte"])
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, case)
	b.pressed.connect(func(): combiner(i))
	var connue: bool = Etat.recette_connue(r["id"])
	b.tooltip_text = str(r.get("nom", "")) if connue else ""
	var tex: Texture2D = hud.dessin_produit(r) if connue else null
	if tex:
		var ic := TextureRect.new()
		ic.name = "Icone"
		ic.texture = tex
		ic.size = b.custom_minimum_size
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
	else:
		var q := Label.new()
		q.name = "Inconnu"
		q.text = "?"
		q.size = b.custom_minimum_size
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		q.add_theme_font_size_override("font_size", 20)
		q.add_theme_color_override("font_color", Donnees.couleur("ciel_3"))
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(q)
	# combien de fois : « ×4 » dans le coin, en encre claire cernée de sombre (lisible sur l'icône)
	var n := int(c["fois"]) * int(_premier_produit(r))
	if n > 1 or c.has("manque"):
		var x := Label.new()
		x.name = "Fois"
		x.text = "%d/%d" % [c["manque"]["pose"], c["manque"]["faut"]] if c.has("manque") else "×%d" % n
		x.add_theme_font_size_override("font_size", 8)
		x.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
		x.add_theme_color_override("font_outline_color", Donnees.couleur("nuit_1"))
		x.add_theme_constant_override("outline_size", 3)
		x.size = Vector2(_cote_choix, 12)
		x.position = Vector2(-1, _cote_choix - 11)
		x.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		x.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(x)
	if c.has("lieu"):
		var ou := TextureRect.new()
		ou.name = "Lieu"
		ou.texture = hud.icone_lieu_texture(r)
		ou.position = Vector2.ONE * (_cote_choix - 14)
		ou.size = Vector2(12, 12)
		ou.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ou.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ou)
		b.tooltip_text = Donnees.ou_fabriquer(r)
	if not c["exacte"]:
		b.modulate = Color(1, 1, 1, 0.55 if c.has("manque") else 0.85)
	return b


## Depuis le bronze, une chose du stock n'est pas dans une case carrée mais dans une corbeille ou une
## écuelle de l'époque (Axel, 24/12 : « très carré, très quadrillé ») : image donnée par l'habillage,
## « atelier_case » de data/technologies/branches.json. Rien à la préhistoire, qui garde ses poches de cuir.
func _ecuelle(cle: String) -> StyleBoxTexture:
	var h: Dictionary = hud._habillage()
	if not h.has(cle):
		return null
	var s := StyleBoxTexture.new()
	s.texture = Donnees.texture(h[cle])
	return s


## Le stock dans ses écuelles : la chose tenue en main se détache, et les cases vides ne se dessinent pas.
func _dresser(grille: GridContainer) -> void:
	var plat := _ecuelle("atelier_case")
	if plat == null:
		return
	var vif := plat.duplicate()
	vif.modulate_color = Color(1.3, 1.25, 1.1)
	for b in grille.get_children():
		if not b.has_meta("ressource"):
			b.hide()                   # on rend une pièce en la lâchant n'importe où sur le stock
			continue
		var tenue := Etat.est_en_main(b.get_meta("ressource"))
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, vif if tenue or st in ["hover", "pressed"] else plat)


## Au doigt, la chose grossit avec sa case.
func _grossir(grille: GridContainer) -> void:
	if _case <= CASE:
		return
	for b in grille.get_children():
		for ic in b.get_children():
			if ic is TextureRect:
				var t: Vector2 = ic.texture.get_size() * _case / CASE
				ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ic.stretch_mode = TextureRect.STRETCH_SCALE
				ic.set_anchors_preset(Control.PRESET_TOP_LEFT)
				ic.size = t
				ic.position = ((Vector2(_case, _case) - t) / 2).round()


## Nombre d'objets que donne une fois la recette (2 pour une recette qui en fait deux).
func _premier_produit(r: Dictionary) -> int:
	for id in r.get("produit", {}):
		return maxi(1, int(r["produit"][id]))
	return 1


## Ce que la peau, telle qu'elle est, peut fabriquer ; met la colonne de choix à jour.
func _maj_apercu() -> void:
	if _choix == null:
		return
	choix = [] if _anime else partie.choix_possibles(compte()).slice(0, CHOIX_MAX)
	if choix.is_empty() and not _anime:
		# rien encore, mais une recette du livre n'attend plus qu'un peu de la même chose : on la montre
		for m in partie.presque_possibles(compte()).slice(0, CHOIX_MAX):
			choix.append({"recette": m["recette"], "fois": 0, "exacte": false, "manque": m})
	if choix.is_empty() and not _anime and not pieces.is_empty():
		# cela se fait dans la fenêtre d'un bâtiment ou d'un feu : la case montre où
		var ailleurs: Dictionary = partie.recette_ailleurs(compte())
		if not ailleurs.is_empty():
			choix.append({"recette": ailleurs, "fois": 0, "exacte": false, "lieu": true})
	var cle := ""
	for c in choix:
		cle += "%s:%d:%s:%s:%s;" % [c["recette"]["id"], c["fois"], c["exacte"], Etat.recette_connue(c["recette"]["id"]), c.get("manque", {}).get("pose", "")]
	if cle == _choix_cle:
		return
	_choix_cle = cle
	for e in _choix.get_children():
		_choix.remove_child(e)
		e.queue_free()
	for i in choix.size():
		var b := _case_choix(i, choix[i])
		_choix.add_child(b)
		b.scale = Vector2(0.4, 0.4)
		var tw := b.create_tween()
		tw.tween_interval(0.04 * i)
		tw.tween_property(b, "scale", Vector2(1.25, 1.25), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE, 0.12)


func _bouton_icone(parent: Control, chemin: String, nom: String, action: Callable) -> Button:
	var b := Button.new()
	b.icon = Donnees.texture(chemin)
	b.tooltip_text = nom
	b.custom_minimum_size = Vector2(hud.au_doigt(30), hud.au_doigt(22))
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## Combien de chaque ressource est posé sur la peau.
func compte() -> Dictionary:
	var c := {}
	for pc in pieces:
		c[pc["id"]] = int(c.get(pc["id"], 0)) + _nombre(pc)
	return c


## Ce qu'il reste d'une ressource dans le stock, une fois retiré ce qui est posé sur la peau.
func reste(id: String) -> int:
	var n := 0
	for pc in pieces:
		if pc["id"] == id:
			n += _nombre(pc)
	return Etat.quantite(id) - n


## Pose n pièces ; sans position, elles se rangent d'elles-mêmes en spirale autour du centre.
func poser(id: String, n := 1, pos = null) -> void:
	for i in mini(n, reste(id)):
		_ajouter_piece(id, pos if pos != null else _place_libre())
	maj()


func _ajouter_piece(id: String, p: Vector2) -> void:
	var aspects: Array = Donnees.ressources.get(id, {}).get("au_sol", [])
	var deja := Etat.quantite(id) - reste(id)
	pieces.append({"id": id, "pos": p.clamp(Vector2.ZERO, Vector2.ONE), "aspect": (deja + absi(hash(id))) % maxi(1, aspects.size())})


## Pose toute la ressource d'un coup : une seule pièce qui porte leur nombre (« n »), pour que rien
## ne se chevauche ; les pièces semblables déjà posées la rejoignent. Sans position, elle va à
## l'endroit le plus dégagé de la peau.
func poser_pile(id: String, pos = null) -> void:
	if reste(id) <= 0:
		return
	var semblables := pieces.filter(func(pc): return pc["id"] == id)
	for pc in semblables:
		pieces.erase(pc)
	_ajouter_piece(id, pos if pos != null else _place_de_pile())
	pieces[-1]["n"] = Etat.quantite(id)
	maj()


## Nombre d'objets que porte une pièce posée (1, sauf une pile).
func _nombre(pc: Dictionary) -> int:
	return int(pc.get("n", 1))


## La place la plus dégagée de la peau, parmi six où les pièces tiennent sans se toucher.
func _place_de_pile() -> Vector2:
	var mieux := Vector2(0.5, 0.2)
	var loin := -1.0
	for p in [Vector2(0.5, 0.2), Vector2(0.5, 0.82), Vector2(0.14, 0.2), Vector2(0.86, 0.82), Vector2(0.14, 0.82), Vector2(0.86, 0.2)]:
		var d := 1000.0
		for pc in pieces:
			var e: Vector2 = ((pc["pos"] - p) * _piles.size).abs()
			d = minf(d, maxf(e.x, e.y))
		if d > loin:
			loin = d
			mieux = p
	return mieux


## Le joueur demande-t-il toute la pile ? (touche tenue pendant le toucher ou le lâcher)
func _pile_demandee() -> bool:
	return Input.is_action_pressed("pile")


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


## Reprend une pièce ; d'une pile, un seul objet, ou toute la pile (entiere).
func reprendre_piece(i: int, entiere := false) -> void:
	if i >= 0 and i < pieces.size():
		_retirer(i, _nombre(pieces[i]) if entiere else 1)
	maj()


## Retire n objets de la pièce i, qui disparaît quand il n'en reste plus.
func _retirer(i: int, n: int) -> void:
	var r := _nombre(pieces[i]) - n
	if r > 0:
		pieces[i]["n"] = r
	else:
		pieces.remove_at(i)


## Reprend n pièces d'une ressource (les dernières posées).
func reprendre(id: String, n := 1) -> void:
	for k in range(pieces.size() - 1, -1, -1):
		if n <= 0:
			break
		if pieces[k]["id"] == id:
			var q := mini(n, _nombre(pieces[k]))
			_retirer(k, q)
			n -= q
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


## Sans choix (bouton « Combiner ») : la peau doit être une recette, ou plusieurs fois une recette.
## Avec le numéro d'une case de choix : ce choix-là, même s'il ne prend qu'une partie des pièces.
func combiner(i := -1) -> void:
	if _anime:
		return
	var c: Dictionary = choix[i] if i >= 0 and i < choix.size() else {}
	if c.has("manque"):
		Sons.interface("rate")
		_dire_manque(c["manque"])
		_secouer()
		return
	var res: Dictionary = partie.combiner(compte(), true, {} if c.has("lieu") else c)
	Sons.interface("reussi" if res["resultat"] in ["reussi", "lieu"] else "rate")
	match res["resultat"]:
		"reussi":
			_fabriquer_sur_la_peau(res["recette"], int(res.get("fois", 1)))
		"lieu":
			# bonne combinaison, notée dans le livre, mais pas au bon endroit : l'icône du lieu clignote
			Etat.refuser(str(res.get("raison", "")))
			_montrer(hud.icone_lieu_texture(res["recette"]), "")
			_clignoter(_retour)
			_choix_cle = ""
			_maj_apercu()
		"proche":
			var presque: Array = partie.presque_possibles(compte())
			if presque.is_empty():
				Etat.refuser_pour("combine_proche")
			else:
				_dire_manque(presque[0])
			_montrer(null, "?")
			_secouer()
		"manque":
			Etat.refuser_pour("combine_manque")
			maj()
			_secouer()
		"occupe", "vide":
			var enfant: bool = partie.humain != null and not partie.humain.peut_travailler()
			Etat.refuser_pour("combine_vide" if res["resultat"] == "vide" else ("enfant" if enfant else "combine_occupe"))
			_secouer()
		_:
			Etat.refuser_pour("combine_rate" if partie.recette_a_apprendre(compte()).is_empty() else "combine_savoir")
			_montrer(null, "×")
			_secouer()


## « Résine : il en faut 2, tu en as posé 1 ».
func _dire_manque(m: Dictionary) -> void:
	var nom := Donnees.nom_ressource(str(m["manque"]))
	Etat.refuser(hud.mot_refus("combine_manque_de") % [nom.left(1).to_upper() + nom.substr(1), m["faut"], m["pose"]])


## Ce que prend la recette faite fois fois : {indice de pièce: nombre d'objets}, les dernières posées
## d'abord ; une famille du coût (« cereales ») prend n'importe lequel de ses membres.
func pieces_prises(r: Dictionary, fois: int) -> Dictionary:
	var prises := {}
	var cout: Dictionary = r.get("cout", {})
	for cle in cout:
		var n := int(cout[cle]) * fois
		for k in range(pieces.size() - 1, -1, -1):
			if n <= 0:
				break
			var id: String = pieces[k]["id"]
			if k in prises or not (id == cle or (not cout.has(id) and Donnees.famille(id) == cle)):
				continue
			prises[k] = mini(n, _nombre(pieces[k]))
			n -= prises[k]
	return prises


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
func _fabriquer_sur_la_peau(r: Dictionary, fois := 1) -> void:
	_anime = true
	_maj_apercu()
	var prises := pieces_prises(r, fois)
	var centre := Vector2(0.5, 0.5)
	if not prises.is_empty():
		centre = Vector2.ZERO
		for k in prises:
			centre += pieces[k]["pos"]
		centre /= prises.size()
	var boutons := _piles.get_children()
	var gardees: Array = []           # les pièces que la recette ne prend pas restent sur la peau
	for k in pieces.size():
		var reste_n: int = _nombre(pieces[k]) - int(prises.get(k, 0))
		if reste_n > 0:
			if pieces[k].has("n"):
				pieces[k]["n"] = reste_n
			gardees.append(pieces[k])
	pieces.clear()                    # les ingrédients sont consommés ; leurs images finissent de glisser
	pieces.append_array(gardees)
	var cible := (centre * _piles.size - PIECE / 2).floor()
	var tw := create_tween().set_parallel(true)
	tw.tween_interval(0.01)
	for k in prises:
		if k < boutons.size():
			var b: Control = boutons[k]
			tw.tween_property(b, "position", cible, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(b, "modulate:a", 0.0, 0.12).set_delay(0.22)
	tw.chain().tween_callback(func(): _apparaitre(r, centre, fois))


func _apparaitre(r: Dictionary, centre: Vector2, fois := 1) -> void:
	var neufs := 0
	var avant := pieces.size()
	var produit: Dictionary = r.get("produit", {})
	for id in produit:
		if not Donnees.ressources.has(id):
			continue
		var combien := int(produit[id]) * fois
		var en_pile := combien >= PILE_MIN
		for k in 1 if en_pile else combien:
			var a := neufs * 2.39996
			var d := 0.14 * sqrt(float(neufs))
			pieces.append({"id": id, "pos": (centre + Vector2(cos(a) * d * 0.75, sin(a) * d)).clamp(Vector2(0.05, 0.08), Vector2(0.95, 0.92)),
				"aspect": (k + absi(hash(id))) % maxi(1, Donnees.ressources[id].get("au_sol", []).size())})
			if en_pile:
				pieces[-1]["n"] = combien
			neufs += 1
	maj()
	_poussiere(centre * _piles.size + _piles.position)
	if neufs > 0:
		_retour.texture = null
		var boutons := _piles.get_children().filter(func(n): return not n.is_queued_for_deletion())
		for k in range(avant, boutons.size()):
			var b: Control = boutons[k]
			b.pivot_offset = PIECE / 2
			b.scale = Vector2(0.2, 0.2)
			var tw := create_tween()
			tw.tween_interval(0.05 * (k - avant))
			tw.tween_property(b, "scale", Vector2(1.4, 1.4), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(b, "scale", Vector2.ONE, 0.14)
	else:
		# un feu, une hutte, un pont… : cela se construit dans le monde ; son icône brille sur la peau
		_montrer(hud.dessin_produit(r), "")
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
		c.hide()                    # la liste ne mesure plus que la nouvelle grille, et reste où elle en était
		c.queue_free()
	for c in _piles.get_children():
		c.queue_free()
	# même grille que le sac à dos ; on y voit ce qui reste hors de la peau
	var grille: GridContainer = hud.grille_inventaire(_stock, _toucher_stock, reste, COLONNES, null, _case)
	_grossir(grille)
	_dresser(grille)
	grille.set_drag_forwarding(Callable(), _peut_reprendre, _deposer_au_stock)
	for b in grille.get_children():
		if not b.has_meta("ressource"):
			# case vide : on peut quand même y lâcher une pièce pour la reprendre
			b.set_drag_forwarding(Callable(), _peut_reprendre, _deposer_au_stock)
			continue
		var id: String = b.get_meta("ressource")
		b.set_drag_forwarding(func(_p): return _glisser(b, id, "ressource") if reste(id) > 0 and not Defile.en_cours(b) else null, _peut_reprendre, _deposer_au_stock)
		hud.appui_long(b, poser_pile.bind(id))
	for i in pieces.size():
		_piles.add_child(_piece(i))
	_maj_apercu()


func _toucher_stock(id: String) -> void:
	if _pile_demandee():
		poser_pile(id)
	else:
		poser(id)


func _toucher_piece(i: int) -> void:
	if _pile_demandee() and i < pieces.size():
		reprendre(pieces[i]["id"], Etat.quantite(pieces[i]["id"]))
	else:
		reprendre_piece(i)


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
	if _nombre(pc) > 1:
		var x := Label.new()
		x.name = "Nombre"
		x.text = "×%d" % _nombre(pc)
		x.add_theme_font_size_override("font_size", 16)
		x.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
		x.add_theme_color_override("font_outline_color", Donnees.couleur("nuit_1"))
		x.add_theme_constant_override("outline_size", 4)
		x.size = Vector2(PIECE.x, 20)
		x.position = Vector2(-4, PIECE.y - 26)
		x.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		x.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(x)
	b.pressed.connect(_toucher_piece.bind(i))
	hud.appui_long(b, func(): reprendre(id, Etat.quantite(id)))
	# lâcher une ressource ou une pièce sur une autre pièce la pose à cet endroit de la peau
	b.set_drag_forwarding(func(_p): return _glisser(b, id, "piece", i, int(pc["aspect"])),
		func(p, d): return _peut_poser(p + b.position, d),
		func(p, d): _deposer_au_sol(p + b.position, d))
	return b


func _aspect(id: String, k: int) -> Texture2D:
	var aspects: Array = Donnees.ressources.get(id, {}).get("au_sol", [])
	if not aspects.is_empty():
		return Donnees.texture(aspects[k % aspects.size()])
	return Donnees.dessin_ressource(id)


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
	elif _pile_demandee():
		poser_pile(d["ressource"], rel)
	else:
		poser(d["ressource"], 1, rel)


func _peut_reprendre(_p: Vector2, d) -> bool:
	return d is Dictionary and d.has("piece")


func _deposer_au_stock(_p: Vector2, d) -> void:
	reprendre_piece(int(d["piece"]), true)


func _notification(what: int) -> void:
	# glisser abandonné (lâché hors de toute zone) : la pièce soulevée réapparaît
	if what == NOTIFICATION_DRAG_END and is_inside_tree():
		for c in _piles.get_children():
			c.modulate.a = 1.0


# ------------------------------------------------------------------ petites bêtes
## Fourmis, scarabée, cloportes (data/ambiance, « atelier.bestioles ») : elles errent dans l'herbe,
## traversent parfois la peau et vont se cacher un moment sous une pièce posée. Décor pur, mais
## leurs tirages ont une graine (celle de la partie), jamais d'aléatoire nu.
var _terrain_betes: Rect2
var _decor_betes: Dictionary


func _lacher_betes(decor: Dictionary, terrain: Rect2, pays: Dictionary) -> void:
	_decor_betes = decor
	_terrain_betes = terrain.grow(-6)
	_rng.seed = hash([Etat.graine, "atelier"])
	var case_px: int = int(decor.get("case_bestiole", 24))
	for b in decor.get("bestioles", []):
		var images := _images_bete(str(b["planche"]), case_px)
		if images.is_empty():
			continue
		var v: Array = b.get("vitesse", [10, 20])
		for i in int(pays.get("bestioles", {}).get(b["id"], b.get("nombre", 1))):
			var n := TextureRect.new()
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
			n.size = Vector2(case_px, case_px) / Donnees.ECHELLE_ART
			_betes_calque.add_child(n)
			var bete := {"noeud": n, "images": images, "pos": _point_litiere(), "cap": _rng.randf() * TAU,
				"vitesse": _rng.randf_range(float(v[0]), float(v[1])), "etat": "erre", "cible": Vector2.ZERO,
				"minuteur": _rng.randf_range(1.0, 5.0), "pas": 0.0, "image": 0}
			_betes.append(bete)
			_placer_bete(bete)


func _images_bete(chemin: String, case_px: int) -> Array:
	var tex = load("res://assets/" + chemin)
	if tex == null:
		return []
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	var res := []
	for d in 8:
		for f in 2:
			var it := ImageTexture.create_from_image(img.get_region(Rect2i(f * case_px, d * case_px, case_px, case_px)))
			it.set_size_override(Vector2i(case_px, case_px) / Donnees.ECHELLE_ART)
			res.append(it)
	return res


## Un point de l'herbe, hors de la peau.
func _point_litiere() -> Vector2:
	for essai in 12:
		var p := Vector2(_rng.randf_range(_terrain_betes.position.x, _terrain_betes.end.x), _rng.randf_range(_terrain_betes.position.y, _terrain_betes.end.y))
		if not Rect2(_peau.position, _peau.size).grow(-10).has_point(p):
			return p
	return _terrain_betes.position + Vector2(4, 4)


## Où se cacher : sous une pièce posée (son centre, en coordonnées de l'atelier), sinon de l'autre côté de la peau.
func _cachette() -> Dictionary:
	var choix := []
	for b in _piles.get_children():
		if not b.is_queued_for_deletion():
			choix.append(_piles.position + b.position + PIECE / 2)
	if not choix.is_empty() and _rng.randf() < 0.75:
		return {"cible": choix[_rng.randi() % choix.size()], "cache": true}
	return {"cible": _point_litiere(), "cache": false}


func _process(delta: float) -> void:
	if _betes.is_empty() or not is_visible_in_tree():
		return
	var cachette: Array = _decor_betes.get("cachette_s", [2.5, 7.0])
	for b in _betes:
		b["minuteur"] -= delta
		match b["etat"]:
			"cache":
				if b["minuteur"] <= 0:
					b["etat"] = "va"
					b["cible"] = _point_litiere()
					b["cache"] = false
				continue
			"erre":
				b["cap"] += _rng.randf_range(-2.5, 2.5) * delta
				if not _terrain_betes.has_point(b["pos"]):
					b["cap"] = (_terrain_betes.get_center() - b["pos"]).angle()
				if b["minuteur"] <= 0:
					b["minuteur"] = _rng.randf_range(3.0, 8.0)
					if _rng.randf() < float(_decor_betes.get("traversee", 0.35)):
						var c := _cachette()
						b["etat"] = "va"
						b["cible"] = c["cible"]
						b["cache"] = c["cache"]
			"va":
				var vers: Vector2 = b["cible"] - b["pos"]
				if vers.length() < 2.0:
					if b.get("cache", false):
						b["etat"] = "cache"
						b["minuteur"] = _rng.randf_range(float(cachette[0]), float(cachette[1]))
					else:
						b["etat"] = "erre"
					continue
				b["cap"] = lerp_angle(b["cap"], vers.angle(), clampf(delta * 6.0, 0, 1))
		b["pos"] += Vector2.from_angle(b["cap"]) * b["vitesse"] * delta
		b["pas"] += delta
		if b["pas"] > 0.11:
			b["pas"] = 0.0
			b["image"] = 1 - int(b["image"])
		_placer_bete(b)


func _placer_bete(b: Dictionary) -> void:
	var n: TextureRect = b["noeud"]
	# planche : direction 0 = vers le haut, puis sens horaire par 45°
	var d := int(round(fposmod(b["cap"] + PI / 2, TAU) / (PI / 4))) % 8
	n.texture = b["images"][d * 2 + int(b["image"])]
	n.position = (b["pos"] - n.size / 2).round()
