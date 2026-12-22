extends Control
## Arbre des savoirs dessiné en branches : une bulle par technologie, reliée à son premier
## prérequis (sa branche mère). Bulle « ? » pour un savoir encore caché dont la branche mère
## est connue. Toucher une bulle émet bulle_touchee(id).
## Branches (pictogramme, couleur) : data/technologies/branches.json.
## Habillage (médaillon, encres, traits) : « ages[].interface » du même fichier, passé par le HUD.
## Sans habillage, l'arbre garde son dessin sobre d'origine (bulles sur fond sombre).

signal bulle_touchee(id: String)

const PAS_X := 86.0
const PAS_Y := 38.0
const ECART_NOMS := 14.0        # espace libre entre les noms de deux colonnes voisines
const R := 11.0
const MARGE := Vector2(34, 6)

var _pos: Dictionary = {}       # id -> Vector2 (centre de la bulle)
var _montrees: Array = []        # ids affichés (connus ou devinés)
var _coude: Dictionary = {}      # id -> x du coude de la branche qui mène à cette bulle
var _t := 0.0


var age := "prehistoire"
var habillage: Dictionary = {}    # ages[].interface : médaillon, encres, traits


func _c(cle: String, defaut: String) -> Color:
	return Donnees.couleur(habillage.get(cle, defaut))


func construire(age_onglet: String = "prehistoire") -> void:
	age = age_onglet
	_pos.clear()
	_montrees.clear()
	_coude.clear()
	var enfants := {}
	var racines := []
	var techs := []
	for t in Donnees.technologies:
		if t.get("age", "prehistoire") == age:
			techs.append(t)
	for t in techs:
		var pr: Array = t.get("prerequis", [])
		# racine de l'onglet : pas de prérequis, ou un prérequis d'un âge précédent
		if pr.is_empty() or Donnees.technologies_par_id[pr[0]].get("age", "") != age:
			racines.append(t["id"])
		else:
			if not enfants.has(pr[0]):
				enfants[pr[0]] = []
			enfants[pr[0]].append(t["id"])
	for t in techs:
		var id: String = t["id"]
		if Technologies.etat(id) != "cachee":
			_montrees.append(id)
		else:
			var pr: Array = t.get("prerequis", [])
			if not pr.is_empty() and Technologies.etat(pr[0]) == "maitrisee":
				_montrees.append(id)   # deviné : bulle « ? »
	var rang := [0.0]
	var prof := {}
	for r in racines:
		_placer(r, 0, enfants, rang, prof)
	var demi_droite := _placer_colonnes(prof)
	# pictogrammes des branches : des nœuds à part (dessinés au-dessus des bulles)
	for c in get_children():
		c.queue_free()
	for id in _pos:
		var br: Dictionary = Donnees.branches.get(Donnees.technologies_par_id[id].get("branche", ""), {})
		# un savoir à découvrir garde son « ? » (demande d'Axel : un point d'interrogation sur la suite)
		if Technologies.etat(id) != "maitrisee" or not br.has("picto"):
			continue
		var tr := TextureRect.new()
		tr.texture = Donnees.texture(br["picto"])
		tr.position = (_pos[id] - tr.texture.get_size() / 2).round()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tr)
	var taille := Vector2.ZERO
	for id in _pos:
		taille = taille.max(_pos[id])
	custom_minimum_size = taille + Vector2(maxf(MARGE.x + R + 64, demi_droite + 8), MARGE.y + R + 14)   # à droite : place du coût
	queue_redraw()


## Point à montrer en premier : le savoir en cours d'apprentissage, sinon le premier à rechercher,
## sinon la racine de l'onglet.
func point_d_interet() -> Vector2:
	for etat in ["en_apprentissage", "eclairee"]:
		for id in _pos:
			if Technologies.etat(id) == etat:
				return _pos[id]
	return _pos.values()[0] if not _pos.is_empty() else Vector2.ZERO


## Disposition en arbre : les feuilles prennent des rangs successifs, chaque parent se place au
## milieu de ses enfants. Renvoie le rang vertical du nœud.
func _placer(id: String, prof: int, enfants: Dictionary, rang: Array, profs: Dictionary) -> float:
	var ys := []
	for e in enfants.get(id, []):
		if e in _montrees:
			ys.append(_placer(e, prof + 1, enfants, rang, profs))
	var y: float
	if ys.is_empty():
		y = rang[0]
		rang[0] += 1.0
	else:
		y = (ys[0] + ys[-1]) / 2.0
	if id in _montrees:
		_pos[id] = Vector2(0, MARGE.y + R + y * PAS_Y)
		profs[id] = prof
	return y


## Écarte les colonnes selon les noms écrits sous les bulles : deux noms voisins ne se touchent
## jamais, et la branche passe entre eux. Renvoie la demi-largeur des noms de la dernière colonne.
func _placer_colonnes(prof: Dictionary) -> float:
	var police := ThemeDB.fallback_font
	var demi: Array = []          # colonne -> demi-largeur du plus long nom
	for id in prof:
		while demi.size() <= prof[id]:
			demi.append(R)
		if Technologies.etat(id) != "cachee":
			var w := police.get_string_size(str(Donnees.technologies_par_id[id]["nom"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			demi[prof[id]] = maxf(demi[prof[id]], ceilf(w / 2.0))
	var xs: Array = []
	for k in demi.size():
		xs.append(maxf(MARGE.x + R, demi[k] + 4.0) if k == 0 else xs[k - 1] + maxf(PAS_X, demi[k - 1] + demi[k] + ECART_NOMS))
	for id in prof:
		var k: int = prof[id]
		_pos[id].x = xs[k]
		if k > 0:
			# au milieu de l'espace libre entre les noms des deux colonnes
			_coude[id] = roundf((xs[k - 1] + demi[k - 1] + xs[k] - demi[k]) / 2.0)
	return demi[-1] if not demi.is_empty() else R


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if habillage.has("arbre_medaillon"):
		_dessiner_orne()
		return
	_dessiner_sobre()


## Arbre peint sur la peau : branches d'ocre ligaturées pour ce qui est maîtrisé, esquisses au
## charbon pour le reste ; chaque savoir porté par un médaillon d'os.
func _dessiner_orne() -> void:
	var police := ThemeDB.fallback_font
	var med := Donnees.texture(habillage["arbre_medaillon"])
	for id in _pos:
		var pr: Array = Donnees.technologies_par_id[id].get("prerequis", [])
		if pr.is_empty() or not _pos.has(pr[0]):
			continue
		var a: Vector2 = _pos[pr[0]]
		var b: Vector2 = _pos[id]
		var mx: float = _coude.get(id, round((a.x + b.x) / 2.0))
		var pts := [Vector2(a.x + R, a.y), Vector2(mx, a.y), Vector2(mx, b.y), Vector2(b.x - R, b.y)]
		if Technologies.etat(id) == "maitrisee":
			for k in 3:
				draw_line(pts[k], pts[k + 1], _c("trait_ombre", "terre_2"), 4.0)
			for k in 3:
				draw_line(pts[k], pts[k + 1], _c("trait", "roux_4"), 2.0)
			# ligature au coude : trois tours de lanière
			for k in 3:
				draw_line(Vector2(mx - 2, b.y - 2 + k * 1.5), Vector2(mx + 2, b.y - 3 + k * 1.5), _c("ligature", "sable_1"), 1.0)
		else:
			for k in 3:
				draw_dashed_line(pts[k], pts[k + 1], _c("esquisse", "gris_3"), 1.0, 3.0)
	for id in _pos:
		var t: Dictionary = Donnees.technologies_par_id[id]
		var etat: String = Technologies.etat(id)
		var p: Vector2 = _pos[id]
		var br: Dictionary = Donnees.branches.get(t.get("branche", ""), {})
		if etat == "cachee":
			# savoir deviné : cercle esquissé au charbon et un point d'interrogation
			draw_arc(p, R - 2, 0, TAU, 20, _c("esquisse", "gris_3"), 1.0)
			draw_string(police, p + Vector2(-3, 4), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, _c("esquisse", "gris_3"))
			continue
		if etat == "eclairee":
			# un savoir à rechercher : le médaillon luit doucement
			var l := _c("lueur", "ciel_4")
			l.a = 0.35 + 0.3 * sin(_t * 4.0)
			draw_circle(p, R + 3, l)
		var creux := Donnees.couleur(br.get("couleur", "pierre_1")) if etat == "maitrisee" else _c("creux", "roux_2")
		draw_circle(p, 8.5, creux)
		draw_texture(med, (p - med.get_size() / 2).round())
		if etat == "eclairee":
			var q := "?"
			var wq := police.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(police, Vector2(round(p.x - wq / 2), p.y + 5), q, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, _c("titre", "sable_3"))
		if etat == "en_apprentissage":
			draw_arc(p, R + 4, -PI / 2, -PI / 2 + TAU * Technologies.avancement(id), 32, _c("progression", "vegetation_2"), 2.0)
		var nom: String = t["nom"]
		var w := police.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		draw_string(police, Vector2(round(p.x - w / 2), p.y + R + 10), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 9,
			_c("encre_pale" if etat == "eclairee" else "encre", "brun_2"))
		if etat == "eclairee":
			_dessiner_prix(p + Vector2(R + 5, 0), id, police)


## Prix du savoir en points de savoir, à droite du médaillon (un savoir à découvrir n'a pas encore
## de branche fille, la place est libre) : une étincelle par point, pâlie tant qu'on ne l'a pas ;
## un passage d'âge dont le matériau n'est pas trouvé montre l'icône de ce qu'il faut chercher.
func _dessiner_prix(gauche: Vector2, id: String, police: Font) -> void:
	var n := Technologies.prix(id)
	var ic := Donnees.texture(str(Technologies.conf().get("icone", "ui/point_savoir.png")))
	var x: float = round(gauche.x)
	var y: float = round(gauche.y)
	if not Technologies.decouverte_faite(id):
		var r := str(Donnees.technologies_par_id[id].get("a_trouver_ressource", ""))
		var chemin := Donnees.icone_ressource(r) if r != "" else ""
		if chemin != "":
			draw_texture(Donnees.texture(chemin), Vector2(x, y - 10), Color(1, 1, 1, 0.8))
		draw_string(police, Vector2(x + (11 if chemin != "" else 0), y - 2), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, _c("manque", "fruit_1"))
		y += 6
	if ic == null:
		draw_string(police, Vector2(x, y + 3), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, _c("encre", "brun_2"))
		return
	var montres := mini(n, 3)
	for i in montres:
		var a_assez := i < Technologies.points
		draw_texture_rect(ic, Rect2(Vector2(x + i * 11, y - 5), Vector2(10, 10)), false, Color(1, 1, 1, 1.0 if a_assez else 0.35))
	if n > montres:
		draw_string(police, Vector2(x + montres * 11 + 2, y + 3), "×%d" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8,
			_c("encre" if Technologies.points >= n else "manque", "brun_2" if Technologies.points >= n else "fruit_1"))


func _dessiner_sobre() -> void:
	var police := ThemeDB.fallback_font
	# branches
	for id in _pos:
		var pr: Array = Donnees.technologies_par_id[id].get("prerequis", [])
		if pr.is_empty() or not _pos.has(pr[0]):
			continue
		var a: Vector2 = _pos[pr[0]]
		var b: Vector2 = _pos[id]
		var c := Donnees.couleur("terre_3" if Technologies.etat(id) == "maitrisee" else "pierre_1")
		var mx: float = _coude.get(id, round((a.x + b.x) / 2.0))
		draw_line(Vector2(a.x + R, a.y), Vector2(mx, a.y), c, 2.0)
		draw_line(Vector2(mx, a.y), Vector2(mx, b.y), c, 2.0)
		draw_line(Vector2(mx, b.y), Vector2(b.x - R, b.y), c, 2.0)
	# bulles
	for id in _pos:
		var t: Dictionary = Donnees.technologies_par_id[id]
		var etat: String = Technologies.etat(id)
		var p: Vector2 = _pos[id]
		var br: Dictionary = Donnees.branches.get(t.get("branche", ""), {})
		if etat == "cachee":
			draw_circle(p, R - 2, Donnees.couleur("nuit_2"))
			draw_arc(p, R - 2, 0, TAU, 24, Donnees.couleur("pierre_1"), 1.0)
			draw_string(police, p + Vector2(-3, 4), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Donnees.couleur("pierre_2"))
			continue
		var fond := Donnees.couleur(br.get("couleur", "pierre_1")) if etat == "maitrisee" else Donnees.couleur("nuit_1")
		draw_circle(p, R, fond)
		var bord := Donnees.couleur("ciel_4")
		if etat == "eclairee":
			# bulle qui pulse : un savoir à rechercher
			bord = Donnees.couleur("ciel_3").lerp(Donnees.couleur("ciel_4"), 0.5 + 0.5 * sin(_t * 4.0))
		draw_arc(p, R, 0, TAU, 32, bord, 1.0)
		if etat == "en_apprentissage":
			draw_arc(p, R + 2, -PI / 2, -PI / 2 + TAU * Technologies.avancement(id), 32, Donnees.couleur("vegetation_4"), 2.0)
		var nom: String = t["nom"]
		var w := police.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		draw_string(police, Vector2(round(p.x - w / 2), p.y + R + 10), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 9,
			Donnees.couleur("ciel_4" if etat != "eclairee" else "ciel_3"))


func _gui_input(event: InputEvent) -> void:
	var appui: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if not appui:
		return
	for id in _pos:
		if event.position.distance_to(_pos[id]) <= R + 6 and Technologies.etat(id) != "cachee":
			accept_event()
			bulle_touchee.emit(id)
			return
