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
const R := 11.0
const MARGE := Vector2(34, 6)

var _pos: Dictionary = {}       # id -> Vector2 (centre de la bulle)
var _montrees: Array = []        # ids affichés (connus ou devinés)
var _t := 0.0


var age := "prehistoire"
var habillage: Dictionary = {}    # ages[].interface : médaillon, encres, traits


func _c(cle: String, defaut: String) -> Color:
	return Donnees.couleur(habillage.get(cle, defaut))


func construire(age_onglet: String = "prehistoire") -> void:
	age = age_onglet
	_pos.clear()
	_montrees.clear()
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
	for r in racines:
		_placer(r, 0, enfants, rang)
	# pictogrammes des branches : des nœuds à part (dessinés au-dessus des bulles)
	for c in get_children():
		c.queue_free()
	for id in _pos:
		var br: Dictionary = Donnees.branches.get(Donnees.technologies_par_id[id].get("branche", ""), {})
		if Technologies.etat(id) == "cachee" or not br.has("picto"):
			continue
		var tr := TextureRect.new()
		tr.texture = Donnees.texture(br["picto"])
		tr.position = (_pos[id] - tr.texture.get_size() / 2).round()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tr)
	var taille := Vector2.ZERO
	for id in _pos:
		taille = taille.max(_pos[id])
	custom_minimum_size = taille + MARGE + Vector2(R + 64, R + 14)   # à droite : place du coût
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
func _placer(id: String, prof: int, enfants: Dictionary, rang: Array) -> float:
	var ys := []
	for e in enfants.get(id, []):
		if e in _montrees:
			ys.append(_placer(e, prof + 1, enfants, rang))
	var y: float
	if ys.is_empty():
		y = rang[0]
		rang[0] += 1.0
	else:
		y = (ys[0] + ys[-1]) / 2.0
	if id in _montrees:
		_pos[id] = MARGE + Vector2(R + prof * PAS_X, R + y * PAS_Y)
	return y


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
		var mx: float = round((a.x + b.x) / 2.0)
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
		if etat == "en_apprentissage":
			draw_arc(p, R + 4, -PI / 2, -PI / 2 + TAU * Technologies.avancement(id), 32, _c("progression", "vegetation_2"), 2.0)
		var nom: String = t["nom"]
		var w := police.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		draw_string(police, Vector2(round(p.x - w / 2), p.y + R + 10), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 9,
			_c("encre_pale" if etat == "eclairee" else "encre", "brun_2"))
		if etat == "eclairee":
			_dessiner_cout(p + Vector2(R + 5, 0), t["apprentissage"].get("cout", {}), police)


## Ce qu'il faut apporter pour lancer la recherche : une icône et un nombre par ressource, à droite
## du médaillon (un savoir éclairé n'a pas encore de branche fille, la place est libre). Ce qui
## manque encore au joueur est pâli, son nombre écrit à l'ocre rouge.
func _dessiner_cout(gauche: Vector2, cout: Dictionary, police: Font) -> void:
	if cout.is_empty():
		return
	var parts := []
	for id in cout:
		var n := str(int(cout[id]))
		parts.append([id, n, 10.0 + 1.0 + police.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x])
	var x: float = round(gauche.x)
	var centre := Vector2(x, round(gauche.y))
	for pa in parts:
		var a_assez: bool = Etat.possede({pa[0]: cout[pa[0]]})
		var chemin: String = Donnees.icone_ressource(pa[0])
		if chemin != "":
			draw_texture(Donnees.texture(chemin), Vector2(x, centre.y - 5), Color(1, 1, 1, 1.0 if a_assez else 0.6))
		draw_string(police, Vector2(x + 11, centre.y + 3), pa[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 8,
			_c("encre" if a_assez else "manque", "brun_2" if a_assez else "fruit_1"))
		x += pa[2] + 3.0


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
		var mx: float = round((a.x + b.x) / 2.0)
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
