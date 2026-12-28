extends Control
## Arbre des savoirs, tout en longueur : une progression qui descend d'un âge au suivant (demande
## d'Axel, 22/12). Au milieu, le tronc : la suite de savoirs qui mène au dernier passage d'âge connu.
## De chaque côté, les autres savoirs pendent sous celui dont ils découlent.
## La vue se déplace en gardant le clic (ou un doigt) appuyé, zoome à la molette, aux boutons, aux
## touches + / - ou en pinçant à deux doigts. Un appui bref sur une bulle émet bulle_touchee(id).
## Branches (pictogramme, couleur) et crans de zoom : data/technologies/branches.json.
## Habillage (médaillon, encres, traits) : « ages[].interface » du même fichier, passé par le HUD ;
## sans habillage, des bulles sobres.
## Positions en unités d'interface au zoom 1 ; la vue les met à l'échelle au moment de dessiner.

signal bulle_touchee(id: String)
signal survol(id: String)          # la souris passe sur un savoir nommé ("" : elle en part)
signal age_montre(id: String)      # l'âge au centre de la vue a changé (onglets du HUD)

const R := 11.0
const COLONNE := 88.0           # écart entre deux colonnes
const LARGEUR_NOM := 80.0       # un nom plus long passe à la ligne
const LIGNE := 10.0             # hauteur d'une ligne de nom
const ECART := 12.0             # espace libre sous un savoir avant le suivant
const BANDEAU := 26.0           # hauteur du titre d'un âge
const TAILLE_NOM := 9
const RANG_DEBLOQUE := 17.0     # la rangée d'images de ce qu'un savoir débloque
const PAS_DEBLOQUE := 16.0
const DEBLOQUE_MAX := 4         # au-delà, « + » : la fenêtre du savoir dit tout
const SEUIL_GLISSE := 5.0       # au-delà, l'appui déplace la vue au lieu de toucher une bulle

var habillage: Dictionary = {}    # ages[].interface : médaillon, encres, traits
var agrandi := 1.0                # au doigt sur un petit écran, l'arbre s'ouvre à un cran plus proche
var champ := Color(0, 0, 0, 0)    # teinte unie du fond, quand l'habillage en a un (« arbre_champ »)
var limites := Rect2()           # tout l'arbre, noms compris

var _pos: Dictionary = {}       # id -> Vector2 (centre de la bulle)
var _parent: Dictionary = {}     # id -> savoir montré dont il découle ("" si aucun)
var _noms: Dictionary = {}       # id -> lignes du nom écrit sous la bulle
var _enfants: Dictionary = {}    # id -> savoirs montrés qui en découlent, dans son âge
var dessins: Callable           # id -> images de ce que le savoir débloque (HUD)
var _debloque: Dictionary = {}   # id -> ces images, rangées sous le nom
var _tronc: Dictionary = {}      # id -> true pour les savoirs du tronc
var _bas: Dictionary = {}        # colonne (0 = tronc, négatif à gauche) -> premier y libre
var _ages: Array = []            # {"id", "nom", "y", "ouvert"} : un titre par âge montré
var _t := 0.0

var _centre := Vector2.ZERO      # point de l'arbre au centre de la vue
var _zoom := 1.0
var _place := false              # la vue a été placée (sinon : là où en est le joueur)
var _age_vu := ""
var _survole := ""               # savoir nommé sous la souris
var _appui := false
var _glisse := false
var _depart := Vector2.ZERO
var _doigts: Dictionary = {}     # doigts posés : index -> position dans la vue
var _pincement := false
var _pince_ecart := 1.0
var _pince_zoom := 1.0
var _pince_point := Vector2.ZERO # point de l'arbre tenu entre les deux doigts


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	resized.connect(func(): _viser(_centre))
	mouse_exited.connect(func(): _survoler(""))


func _c(cle: String, defaut: String) -> Color:
	return Donnees.couleur(habillage.get(cle, defaut))


# ------------------------------------------------------------------ disposition
func construire() -> void:
	for d in [_pos, _parent, _noms, _enfants, _tronc, _bas, _debloque]:
		d.clear()
	_ages.clear()
	_trouver_tronc()
	var par_age := {}
	for t in Donnees.technologies:
		var id: String = t["id"]
		var pr: Array = t.get("prerequis", [])
		var mere: String = pr[0] if not pr.is_empty() else ""
		# connu, ou deviné (« ? ») quand le savoir dont il découle est maîtrisé
		if Technologies.etat(id) == "cachee" and (mere == "" or Technologies.etat(mere) != "maitrisee"):
			continue
		var a: String = t.get("age", "prehistoire")
		if not Technologies.age_ouvert(a):
			continue
		_noms[id] = _couper(str(t["nom"])) if Technologies.etat(id) != "cachee" else []
		_debloque[id] = dessins.call(id) if dessins.is_valid() and Technologies.etat(id) != "cachee" else []
		_parent[id] = mere
		if mere != "" and Donnees.technologies_par_id[mere].get("age", "prehistoire") == a:
			_ajouter(_enfants, mere, id)
		else:
			_ajouter(par_age, a, id)
	var y := 0.0
	for a in Donnees.ages:
		var ouvert: bool = Technologies.age_ouvert(a["id"])
		_ages.append({"id": a["id"], "nom": a["nom"], "y": y + BANDEAU / 2, "ouvert": ouvert})
		y += BANDEAU + 4.0
		if not ouvert:
			y += 2 * R + ECART    # l'âge suivant, encore fermé : son titre et un « ? »
			break
		y = _poser_age(par_age.get(a["id"], []), y)
	limites = Rect2(Vector2.ZERO, Vector2.ZERO)
	for id in _pos:
		limites = limites.merge(Rect2(_pos[id].x - COLONNE / 2, _pos[id].y - R, COLONNE, R + _dessous(id)))
	limites = limites.merge(Rect2(-COLONNE, 0, 2 * COLONNE, y))
	queue_redraw()


func _ajouter(d: Dictionary, cle: String, v: String) -> void:
	if not d.has(cle):
		d[cle] = []
	d[cle].append(v)


## Le tronc : le savoir d'entrée du dernier âge qui en déclare un, et tous ceux dont il découle.
func _trouver_tronc() -> void:
	var id := ""
	for a in Donnees.ages:
		if Donnees.technologies_par_id.has(a.get("entree_id", "")):
			id = a["entree_id"]
	while id != "" and not _tronc.has(id):
		_tronc[id] = true
		var pr: Array = Donnees.technologies_par_id[id].get("prerequis", [])
		id = pr[0] if not pr.is_empty() else ""


## Pose les savoirs d'un âge sous y ; renvoie le premier y libre dessous.
func _poser_age(racines: Array, y: float) -> float:
	_bas.clear()
	var tronc := ""
	var y_branche := y
	for id in racines:
		if _tronc.has(id):
			tronc = id
	for id in racines:
		if id != tronc:
			var c := _poser_cote(id, y + R)
			# une branche qui part du tronc de l'âge d'avant : le tronc continue plus bas
			if _tronc.has(_parent[id]):
				y_branche = maxf(y_branche, c + ECART)
	var suivant := y_branche + R
	while tronc != "":
		_pos[tronc] = Vector2(0, maxf(suivant, _libre(0) + R))
		_bas[0] = _pos[tronc].y + _dessous(tronc) + ECART
		suivant = _bas[0] + R
		var apres := ""
		for e in _enfants.get(tronc, []):
			if _tronc.has(e):
				apres = e
			else:
				suivant = maxf(suivant, _poser_cote(e, _bas[0] + R) + ECART + R)
		_bas[0] = maxf(_bas[0], suivant - R)
		tronc = apres
	var bas := y
	for k in _bas:
		bas = maxf(bas, _bas[k])
	return bas + 6.0


## Pose une branche du côté du tronc où il reste le plus de place ; renvoie le y de sa bulle.
func _poser_cote(id: String, y: float) -> float:
	return _poser(id, 1 if _libre(1) < _libre(-1) else -1, y)


## Pose un savoir et ce qui en découle : la plus longue suite continue dessous, dans la même colonne,
## les autres partent dans la colonne d'à côté, vers l'extérieur. Renvoie le y de la bulle.
func _poser(id: String, colonne: int, y: float) -> float:
	var ici := maxf(y, _libre(colonne) + R)
	_pos[id] = Vector2(colonne * COLONNE, ici)
	var bas: float = ici + _dessous(id) + ECART
	_bas[colonne] = bas
	var principal := ""
	for e in _enfants.get(id, []):
		if principal == "" or _compter(e) > _compter(principal):
			principal = e
	var suivant := bas + R
	for e in _enfants.get(id, []):
		if e != principal:
			suivant = maxf(suivant, _poser(e, colonne + signi(colonne), bas + R) + ECART + R)
	_bas[colonne] = suivant - R if suivant > bas + R else bas
	if principal != "":
		_poser(principal, colonne, suivant)
	return ici


func _libre(colonne: int) -> float:
	return _bas.get(colonne, -INF)


func _compter(id: String) -> int:
	var n := 1
	for e in _enfants.get(id, []):
		n += _compter(e)
	return n


## Hauteur occupée sous le centre de la bulle : le nom, ce qu'il débloque, puis le prix d'un savoir
## à découvrir.
func _dessous(id: String) -> float:
	return _sous_nom(id) + (RANG_DEBLOQUE if not _debloque[id].is_empty() else 0.0) \
		+ (12.0 if Technologies.etat(id) == "eclairee" else 0.0)


func _sous_nom(id: String) -> float:
	return R + 2.0 + _noms[id].size() * LIGNE


## Coupe un nom en lignes qui tiennent dans la colonne (la parenthèse passe toujours à la ligne).
func _couper(nom: String) -> Array:
	var lignes := []
	for partie in nom.replace(" (", "\n(").replace("（", "\n（").split("\n"):
		var ligne := ""
		for mot in Langue.morceaux(partie):
			var essai := ligne + mot
			if ligne != "" and largeur(essai.strip_edges()) > LARGEUR_NOM:
				lignes.append(ligne.strip_edges())
				ligne = mot
			else:
				ligne = essai
		lignes.append(ligne.strip_edges())
	return lignes


func largeur(texte: String, corps := TAILLE_NOM) -> float:
	return ThemeDB.fallback_font.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x


# ------------------------------------------------------------------ vue
func _conf() -> Dictionary:
	return Donnees.vue_arbre


func _zooms() -> Array:
	return _conf().get("zooms", [0.5, 1, 1.5, 2])


## Là où en est le joueur : le prochain savoir du tronc, sinon le premier à découvrir, sinon le
## dernier maîtrisé.
func point_d_interet() -> Vector2:
	for etat in ["eclairee", "en_apprentissage"]:
		for id in _pos:
			if _tronc.has(id) and Technologies.etat(id) == etat:
				return _pos[id]
	for id in _pos:
		if Technologies.etat(id) in ["eclairee", "en_apprentissage"]:
			return _pos[id]
	var p := Vector2.ZERO
	for id in _pos:
		if _pos[id].y > p.y:
			p = _pos[id]
	return p


func recentrer() -> void:
	# le tronc reste au milieu : on ne suit le savoir de côté que s'il sortirait de la vue
	var p := point_d_interet()
	var bord := maxf(0.0, size.x / 2 / _zoom - COLONNE / 2 - 8.0)
	_viser(Vector2(signf(p.x) * maxf(0.0, absf(p.x) - bord), p.y))


## Montre le début d'un âge ; un âge encore fermé mène au bas de l'arbre.
func aller_a_l_age(id: String) -> void:
	var y: float = limites.end.y
	for a in _ages:
		if a["id"] == id:
			y = a["y"] - BANDEAU / 2 + size.y / 2 / _zoom
	_viser(Vector2(0, y))


## Position et zoom, à rendre à replacer() quand la fenêtre se rouvre.
func vue() -> Dictionary:
	return {"centre": _centre, "zoom": _zoom}


func replacer(v: Dictionary) -> void:
	_zoom = float(v.get("zoom", float(_conf().get("zoom_defaut", 1)) * agrandi))
	if not v.has("zoom"):
		_zoom = float(_zooms()[_cran()])
	if v.has("centre"):
		_viser(v["centre"])
	else:
		recentrer()


func zoomer(sens: int) -> void:
	_zoomer_vers(sens, size / 2)


## Cran de zoom suivant (+1) ou précédent (-1) ; le point de la vue donné ne bouge pas.
func _zoomer_vers(sens: int, p: Vector2) -> void:
	var crans := _zooms()
	var i := _cran() + sens
	if i >= 0 and i < crans.size():
		_regler_zoom(float(crans[i]), p, a_l_arbre(p))


## Cran le plus proche du zoom actuel.
func _cran() -> int:
	var i := 0
	for k in _zooms().size():
		if absf(float(_zooms()[k]) - _zoom) < absf(float(_zooms()[i]) - _zoom):
			i = k
	return i


## Change le zoom en gardant le point « tenu » de l'arbre sous le point p de la vue.
func _regler_zoom(z: float, p: Vector2, tenu: Vector2) -> void:
	_zoom = clampf(z, float(_zooms()[0]), float(_zooms()[-1]))
	_viser(tenu - (p - size / 2) / _zoom)


## Le centre de la vue reste toujours sur l'arbre : on ne peut pas le perdre.
func _viser(c: Vector2) -> void:
	_centre = c.clamp(limites.position, limites.end)
	_place = true
	_survoler("")      # l'arbre bouge sous la souris
	queue_redraw()
	var vu := ""
	for a in _ages:
		if vu == "" or a["y"] - BANDEAU / 2 <= _centre.y:
			vu = a["id"]
	if vu != _age_vu:
		_age_vu = vu
		age_montre.emit(vu)


func a_l_arbre(p: Vector2) -> Vector2:
	return _centre + (p - size / 2) / _zoom


## Coin de la vue où tombe l'origine de l'arbre, calé sur les pixels d'écran.
func _origine() -> Vector2:
	var e := float(Donnees.ECHELLE_ART)
	return ((size / 2 - _centre * _zoom) * e).round() / e


func a_l_ecran(p: Vector2) -> Vector2:
	return _origine() + p * _zoom


# ------------------------------------------------------------------ commandes
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_appui = not _pincement
				_glisse = false
				_depart = event.position
			else:
				if _appui and not _glisse:
					_toucher(event.position)
				_appui = false
				_glisse = false
			accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoomer_vers(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1, event.position)
			accept_event()
	elif event is InputEventMouseMotion and not _appui:
		# un doigt ne survole pas : au toucher, la fenêtre du savoir montre la même chose
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			var id := _bulle_sous(event.position)
			_survoler(id)
	elif event is InputEventMouseMotion and _appui:
		if not _glisse and event.position.distance_to(_depart) > SEUIL_GLISSE:
			_glisse = true
			_viser(_centre - (event.position - _depart) / _zoom)
		elif _glisse:
			_viser(_centre - event.relative / _zoom)
		accept_event()
	elif event is InputEventMagnifyGesture:
		_regler_zoom(_zoom * event.factor, event.position, a_l_arbre(event.position))
		accept_event()
	elif event is InputEventPanGesture:
		_viser(_centre + event.delta * 8.0 / _zoom)
		accept_event()


func _toucher(p: Vector2) -> void:
	var id := _bulle_sous(p)
	if id != "":
		bulle_touchee.emit(id)


func _survoler(id: String) -> void:
	if id != _survole:
		_survole = id
		survol.emit(id)


## La bulle connue sous un point de la vue, ou "".
func _bulle_sous(p: Vector2) -> String:
	var q := a_l_arbre(p)
	# vue de loin, la zone de toucher ne rétrécit pas sous la taille d'un doigt
	var rayon := maxf(R + 6, 12.0 / _zoom)
	var choix := ""
	for id in _pos:
		if Technologies.etat(id) == "cachee":
			continue
		var d := q.distance_to(_pos[id])
		if d <= rayon and (choix == "" or d < q.distance_to(_pos[choix])):
			choix = id
	return choix


## Pincer à deux doigts. Suivi ici et non dans _gui_input : Godot ne traduit en souris que le premier
## doigt, et le second peut se poser ou se lever hors de la vue.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var p: Vector2 = make_input_local(event).position
		if event.pressed:
			if event.index == 0:      # premier doigt : aucun autre n'est posé (oubli d'un relâché)
				_doigts.clear()
				_pincement = false
			if Rect2(Vector2.ZERO, size).has_point(p):
				_doigts[event.index] = p
			if _doigts.size() == 2:
				_pincement = true
				_appui = false        # le premier doigt ne glisse plus et ne touchera aucune bulle
				_glisse = false
				var d: Array = _doigts.values()
				_pince_ecart = maxf(1.0, d[0].distance_to(d[1]))
				_pince_zoom = _zoom
				_pince_point = a_l_arbre((d[0] + d[1]) / 2)
		else:
			if _pincement and _doigts.size() == 2 and _doigts.has(event.index):
				# au relâché, le zoom se cale sur le cran le plus proche : pixels nets
				var d: Array = _doigts.values()
				_regler_zoom(float(_zooms()[_cran()]), (d[0] + d[1]) / 2, _pince_point)
			_doigts.erase(event.index)
			if _doigts.is_empty():
				_pincement = false
	elif event is InputEventScreenDrag and _doigts.has(event.index):
		_doigts[event.index] = make_input_local(event).position
		if _pincement and _doigts.size() == 2:
			var d: Array = _doigts.values()
			_regler_zoom(_pince_zoom * d[0].distance_to(d[1]) / _pince_ecart, (d[0] + d[1]) / 2, _pince_point)


## Clavier : les directions déplacent la vue, + / - zooment (comme la carte du monde).
func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey) or not event.pressed:
		return
	for a in [["gauche", Vector2.LEFT], ["droite", Vector2.RIGHT], ["haut", Vector2.UP], ["bas", Vector2.DOWN]]:
		if event.is_action(a[0]):
			_viser(_centre + a[1] * 40.0 / _zoom)
			get_viewport().set_input_as_handled()
			return
	for a in [["zoom_plus", 1], ["zoom_moins", -1]]:
		if event.is_action(a[0]):
			zoomer(a[1])
			get_viewport().set_input_as_handled()
			return


# ------------------------------------------------------------------ dessin
func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if not _place:
		return
	# les traits et les médaillons à l'échelle de la vue…
	var visible_ici := Rect2(a_l_arbre(Vector2.ZERO), size / _zoom).grow(COLONNE)
	draw_set_transform(_origine(), 0.0, Vector2(_zoom, _zoom))
	if champ.a > 0.0:
		for id in _pos:
			if visible_ici.has_point(_pos[id]):
				_degager(id)
	for id in _pos:
		_dessiner_lien(id)
	for id in _pos:
		if visible_ici.has_point(_pos[id]):
			_dessiner_bulle(id)
	for a in _ages:
		_dessiner_filets(a)
	# … puis les textes, écrits à leur taille finale pour rester nets
	draw_set_transform(Vector2.ZERO)
	for id in _pos:
		if visible_ici.has_point(_pos[id]):
			_dessiner_textes(id)
	for a in _ages:
		_ecrire(a["nom"], Vector2(0, a["y"] + 4), 11, _c("encre" if a["ouvert"] else "esquisse", "ciel_4"))
		if not a["ouvert"]:
			_ecrire("?", Vector2(0, a["y"] + BANDEAU / 2 + R + 9), 16, _c("esquisse", "ciel_2"))


## Un savoir posé sur un motif du bord (gratte-ciel, antenne) : la teinte du fond revient derrière lui, en bord
## fondu, pour que son nom se lise. Ailleurs, elle se confond avec le fond.
func _degager(id: String) -> void:
	var large := 0.0
	for l in _noms[id]:
		large = maxf(large, largeur(l))
	var r := Rect2(_pos[id] - Vector2(maxf(large / 2, R), R), Vector2(maxf(large, R * 2), R + _dessous(id)))
	for k in [8.0, 5.0, 2.0]:
		draw_rect(r.grow(k), Color(champ, 0.5))


## Texte centré sur un point de l'arbre (ligne de base).
func _ecrire(texte: String, p: Vector2, corps: int, couleur: Color) -> void:
	var c := maxi(1, roundi(corps * _zoom))
	var q := a_l_ecran(p) - Vector2(largeur(texte, c) / 2, 0)
	# sur un fond sombre ou travaillé, chaque lettre est cernée d'une teinte du fond
	if habillage.has("encre_ombre"):
		draw_string_outline(ThemeDB.fallback_font, q.round(), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, c, maxi(2, roundi(3 * _zoom)), _c("encre_ombre", "brun_1"))
	draw_string(ThemeDB.fallback_font, q.round(), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, c, couleur)


## La branche qui mène à un savoir : elle descend sous le nom de celui dont il découle, puis part de
## côté jusqu'à la bulle. Maîtrisée : ocre ligaturée ; sinon : esquisse au charbon.
func _dessiner_lien(id: String) -> void:
	var mere: String = _parent[id]
	# un savoir qui découle d'une branche de côté d'un âge passé : rien à relier de si loin
	if not _pos.has(mere) or not (id in _enfants.get(mere, []) or _tronc.has(mere)):
		return
	var a: Vector2 = _pos[mere] + Vector2(0, _dessous(mere) + 2)
	var b: Vector2 = _pos[id]
	var pts := []
	if is_equal_approx(a.x, b.x):
		pts = [[a, b - Vector2(0, R)]]
	else:
		var coude := Vector2(a.x, b.y)
		pts = [[a, coude], [coude, b - Vector2(R * signf(b.x - a.x), 0)]]
	# le titre d'un âge interrompt la branche qui le traverse
	for t in _ages:
		var haut: float = t["y"] - 9
		var bas: float = t["y"] + 9
		var s: Array = pts[0]
		if s[0].y < haut and s[1].y > bas:
			pts.append([Vector2(s[0].x, bas), s[1]])
			pts[0] = [s[0], Vector2(s[0].x, haut)]
			break
	if Technologies.etat(id) != "maitrisee":
		for s in pts:
			draw_dashed_line(s[0], s[1], _c("esquisse", "pierre_1"), 1.0, 3.0)
		return
	for s in pts:
		draw_line(s[0], s[1], _c("trait_ombre", "terre_2"), 4.0)
	for s in pts:
		draw_line(s[0], s[1], _c("trait", "terre_3"), 2.0)
	if pts.size() > 1 and not is_equal_approx(a.x, b.x):
		# ligature au coude : trois tours de lanière
		for k in 3:
			draw_line(Vector2(a.x - 2, b.y - 2 + k * 1.5), Vector2(a.x + 2, b.y - 3 + k * 1.5), _c("ligature", "sable_1"), 1.0)


func _dessiner_bulle(id: String) -> void:
	var t: Dictionary = Donnees.technologies_par_id[id]
	var etat: String = Technologies.etat(id)
	var p: Vector2 = _pos[id]
	var br: Dictionary = Donnees.branches.get(t.get("branche", ""), {})
	if etat == "cachee":
		# savoir deviné : cercle esquissé au charbon
		draw_arc(p, R - 2, 0, TAU, 20, _c("esquisse", "pierre_1"), 1.0)
		return
	if etat == "eclairee":
		# un savoir à découvrir : le médaillon luit doucement
		var l := _c("lueur", "ciel_4")
		l.a = 0.35 + 0.3 * sin(_t * 4.0)
		draw_circle(p, R + 3, l)
	draw_circle(p, 8.5, Donnees.couleur(br.get("couleur", "pierre_1")) if etat == "maitrisee" else _c("creux", "nuit_1"))
	if habillage.has("arbre_medaillon"):
		_dessiner_image(Donnees.texture(habillage["arbre_medaillon"]), p)
	else:
		draw_arc(p, R - 1, 0, TAU, 32, Donnees.couleur("ciel_4"), 1.0)
	if etat == "en_apprentissage":
		draw_arc(p, R + 4, -PI / 2, -PI / 2 + TAU * Technologies.avancement(id), 32, _c("progression", "vegetation_2"), 2.0)
	# un savoir à découvrir garde son « ? » (demande d'Axel : un point d'interrogation sur la suite)
	if etat == "maitrisee" and br.has("picto"):
		_dessiner_image(Donnees.texture(br["picto"]), p)
	elif etat == "eclairee":
		_dessiner_prix(id)
	_dessiner_debloque(id, etat == "eclairee")


## Sous le nom, sur un galet sombre : l'image de chaque chose que le savoir débloque (demande d'Axel,
## 23/12), pâlie tant qu'il n'est pas appris.
func _dessiner_debloque(id: String, a_venir: bool) -> void:
	var liste: Array = _debloque[id]
	if liste.is_empty():
		return
	var n := mini(liste.size(), DEBLOQUE_MAX)
	var large := n * PAS_DEBLOQUE + (7.0 if liste.size() > n else 0.0)
	var coin := Vector2(_pos[id].x - large / 2, _pos[id].y + _sous_nom(id) + 1)
	var fond := Donnees.couleur("nuit_1")
	fond.a = 0.6
	draw_rect(Rect2(coin - Vector2(1, 0), Vector2(large + 2, 15)), fond)
	draw_rect(Rect2(coin + Vector2(0, -1), Vector2(large, 17)), fond)
	for i in n:
		var tex: Texture2D = liste[i]
		var t := tex.get_size()
		t *= minf(1.0, 14.0 / maxf(t.x, t.y))
		var c := coin + Vector2((i + 0.5) * PAS_DEBLOQUE, 7.5)
		draw_texture_rect(tex, Rect2((c - t / 2).round(), t), false, Color(1, 1, 1, 0.85 if a_venir else 1.0))


func _dessiner_image(tex: Texture2D, p: Vector2) -> void:
	draw_texture(tex, (p - tex.get_size() / 2).round())


func _dessiner_textes(id: String) -> void:
	var etat: String = Technologies.etat(id)
	var p: Vector2 = _pos[id]
	if etat == "cachee":
		_ecrire("?", p + Vector2(0, 4), 11, _c("esquisse", "pierre_2"))
		return
	if etat == "eclairee":
		_ecrire("?", p + Vector2(0, 5), 13, _c("titre", "sable_3"))
	var y := p.y + R + LIGNE
	for l in _noms[id]:
		_ecrire(l, Vector2(p.x, y), TAILLE_NOM, _c("encre_pale" if etat == "eclairee" else "encre", "ciel_4"))
		y += LIGNE
	if _debloque[id].size() > DEBLOQUE_MAX:
		_ecrire("+", Vector2(p.x + DEBLOQUE_MAX * PAS_DEBLOQUE / 2, y + 2), 9, _c("encre", "ciel_4"))
	if not _debloque[id].is_empty():
		y += RANG_DEBLOQUE
	if etat == "eclairee":
		var x := p.x - _largeur_prix(id) / 2
		if not Technologies.decouverte_faite(id):
			x += _largeur_a_trouver(id)
			_ecrire("?", Vector2(x - 5, y), 9, _c("manque", "fruit_1"))
		var n := Technologies.prix(id)
		if n > 3:
			var assez: bool = Technologies.points >= n
			_ecrire("×%d" % n, Vector2(x + 41, y), 8, _c("encre" if assez else "manque", "ciel_4" if assez else "fruit_1"))


## Prix du savoir en points de savoir, sous son nom : une étincelle par point, pâlie tant qu'on ne
## l'a pas ; un passage d'âge dont le matériau n'est pas trouvé montre l'icône de ce qu'il faut
## chercher (les chiffres et le « ? » sont écrits par _dessiner_textes).
func _dessiner_prix(id: String) -> void:
	var ic := Donnees.texture(str(Technologies.conf().get("icone", "ui/point_savoir.png")))
	var x: float = _pos[id].x - _largeur_prix(id) / 2
	var y: float = _pos[id].y + _dessous(id) - 11
	if not Technologies.decouverte_faite(id):
		var chemin := _icone_a_trouver(id)
		if chemin != "":
			draw_texture(Donnees.texture(chemin), Vector2(x, y), Color(1, 1, 1, 0.8))
		x += _largeur_a_trouver(id)
	for i in mini(Technologies.prix(id), 3):
		draw_texture_rect(ic, Rect2(Vector2(x + i * 11, y), Vector2(10, 10)), false, Color(1, 1, 1, 1.0 if i < Technologies.points else 0.35))


func _icone_a_trouver(id: String) -> String:
	var r := str(Donnees.technologies_par_id[id].get("a_trouver_ressource", ""))
	return Donnees.icone_ressource(r) if r != "" else ""


func _largeur_a_trouver(id: String) -> float:
	return 22.0 if _icone_a_trouver(id) != "" else 10.0


func _largeur_prix(id: String) -> float:
	var n := Technologies.prix(id)
	return mini(n, 3) * 11.0 + (18.0 if n > 3 else 0.0) \
		+ (0.0 if Technologies.decouverte_faite(id) else _largeur_a_trouver(id))


## Titre d'un âge : un filet de chaque côté du nom, terminé par un petit losange.
func _dessiner_filets(a: Dictionary) -> void:
	var c := _c("trait" if a["ouvert"] else "esquisse", "terre_3")
	var demi := largeur(a["nom"], 11) / 2 + 8
	for s in [-1.0, 1.0]:
		draw_line(Vector2(s * demi, a["y"]), Vector2(s * (demi + 60), a["y"]), c, 1.0)
		var p := Vector2(s * demi, a["y"])
		draw_colored_polygon(PackedVector2Array([p + Vector2(-3, 0), p + Vector2(0, -3), p + Vector2(3, 0), p + Vector2(0, 3)]), c)
