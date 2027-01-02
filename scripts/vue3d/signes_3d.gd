extends RefCounted
## Les petits signes au-dessus des gens, des bêtes et des bâtiments, en 3D : ce qui manque à quelqu'un, la vigueur d'une
## bête qu'on chasse, les cœurs de celle qu'on nourrit, l'outil qu'il faut, l'atelier sans eau ou sans courant, l'espion
## dont on parle. Ils sont dessinés par le jeu lui-même (« dessiner_signes ») ; ici, on dit seulement où, à l'écran. Et
## l'anneau de lumière au pied de ce qu'on vise.

var vue: Node3D
var _anneaux: Dictionary = {}          # rayon arrondi, ou nom d'un bâtiment -> trait au sol
var _montre: MeshInstance3D = null
var _moi: MeshInstance3D = null


func dessiner(ci: Control) -> void:
	if vue.partie == null or vue.carte == null or not is_instance_valid(vue.carte):
		return
	for h in vue.carte.humains():
		if is_instance_valid(h) and h.visible and h.has_method("dessiner_signes") and _poser(ci, h.position, 0.0):
			h.dessiner_signes(ci)
		if is_instance_valid(h) and h.get("_sommeil") != null and _poser(ci, h.position, 0.0):
			_ronfler(ci, h)
	var vise = vue.partie.hud._selection if vue.partie.hud != null else null
	for a in vue._vifs:
		if not is_instance_valid(a):
			continue
		var o = a.double
		if a.visible and o != vise and is_instance_valid(o) and o.has_method("a_dire") and o.a_dire() and _poser(ci, o.position, _haut(o)):
			o.dessiner_signes(ci, 0.0)
	if vise != null and is_instance_valid(vise) and vise.has_method("a_dire") and vise.sprite != null:
		# à hauteur d'yeux, contre le tronc ou au-dessus de la chose : au sommet d'un chêne, le signe sortait de l'écran
		var vif: bool = vise.def.has("comportement") or vise.est_bati()
		if _poser(ci, vise.position, _haut(vise) if vif else minf(_haut(vise), 30.0)):
			vise.dessiner_signes(ci, 0.0)
			if not vif and vise.outil_manquant() == "" and (vise.def.get("ressource") is Dictionary or vise.def.has("entaille")):
				vise._dessiner_prochain_geste(ci)       # ce qu'on va en tirer
	var cite: Node = vue.carte.cite
	_tour += 1
	if cite != null and vue.carte.camp != null and _tour % 20 == 1:       # qui manque d'eau ou de courant : trois fois par seconde
		_manques.clear()
		for o in vue.carte.camp.batiments():
			if o.sprite == null or vue.partie.humain.position.distance_squared_to(o.position) > 640000.0 and not vue.partie.vue_haute:
				continue
			var t := ""
			if vue.carte.canaux.assoiffe(o):
				t = str(vue.carte.canaux.reglages()["signe"])
			elif cite.courant != null and cite.courant.coupe(o):
				t = str(cite.courant.conf()["signe_sec" if cite.courant.a_sec(o) else "signe"])
			if t != "":
				_manques.append([o, t])
	for x in _manques:
		if is_instance_valid(x[0]) and _poser(ci, x[0].position, _haut(x[0])):
			ObjetCarte_._pastille(ci, Donnees.texture(x[1]), Vector2(0, -10))
	for o in vue.intrus:
		if is_instance_valid(o) and o._signe != null and o._signe.visible and _poser(ci, o.position, 30.0):
			ObjetCarte_._pastille(ci, o._signe.texture, Vector2(0, -10.0 + 1.5 * sin(vue.horloge * 4.0)))
	ci.draw_set_transform(Vector2.ZERO)
	ci.remove_meta("place")


## Les z du dormeur, au-dessus de sa vraie tête ; dans une hutte, au-dessus du toit.
func _ronfler(ci: Control, h: Node2D) -> void:
	var a: Node3D = vue._acteurs.get(h.get_instance_id())
	var place: Transform2D = ci.get_meta("place")
	if a != null and a.visible:
		place.origin = vue.camera.unproject_position(a.ou_est_la_tete() + Vector3(0, 0.28, 0))
	else:
		place.origin = vue.vers_ecran(h.position, 34.0)
	ci.draw_set_transform_matrix(place)
	h._sommeil.dessiner_lisse(ci)


const ObjetCarte_ := preload("res://scripts/objet_carte.gd")
const Formes := preload("res://scripts/vue3d/formes_3d.gd")
var _tour := 0
var _manques: Array = []               # [bâtiment, signe]


## Le haut de la chose, en unités du monde.
func _haut(o: Node) -> float:
	var nom: String = vue.modele_de(o.def, o.position) if "def" in o else ""
	return (vue.maillage(nom).get_aabb().end.y * vue.echelle_de(o.def) if nom != "" and vue.existe(nom) else 1.8) * vue.U + 4.0


## L'écran se place au-dessus de p, une unité du monde y vaut toujours assez de pixels pour se lire.
func _poser(ci: Control, p: Vector2, haut: float) -> bool:
	if vue.camera.is_position_behind(vue.vers3(p, 1.0)):
		return false
	var q: Vector2 = vue.vers_ecran(p, haut)
	if not ci.get_rect().grow(20.0).has_point(q):
		return false
	var e := clampf(vue.vers_ecran(p, 16.0).distance_to(vue.vers_ecran(p)) / 16.0, 0.9, 2.6)
	var t := Transform2D(0.0, Vector2.ONE * e, 0.0, q)
	ci.set_meta("place", t)
	ci.draw_set_transform_matrix(t)
	return true


## L'anneau clair au pied de ce qu'on vise, à sa taille.
func entourer() -> void:
	var vise = vue.partie.hud._selection if vue.partie != null and vue.partie.hud != null else null
	if _montre != null:
		_montre.visible = false
	if vue.partie != null and vue.partie.par_ses_yeux():      # le point du milieu dit ce qu'on vise : rien au sol, sauf la case que la houe va ouvrir
		_marquer_la_case()
		return
	if vise == null or not is_instance_valid(vise) or not vue.partie.hud.visible or not vise.visible or not "def" in vise or vise.def.has("aquatique"):
		return
	var nom: String = vue.modele_de(vise.def, vise.position)
	if nom == "" or not vue.existe(nom):
		return
	var b: AABB = vue.maillage(nom).get_aabb()
	var e: float = vue.echelle_de(vise.def)
	var cle: Variant = nom
	if vise.est_bati() and not Formes.de(nom).get("f", []).is_empty():       # un bâtiment : un trait le long de ses murs
		if not _anneaux.has(cle):
			_anneaux[cle] = vue.effets.ruban("sable_3", _contour(nom, e), 0.07)
			vue.add_child(_anneaux[cle])
	else:
		var pied: float = maxf(b.size.x, b.size.z) * e * 0.5
		if b.size.y > 2.6 and not vise.est_bati():           # un arbre : le tour du tronc, pas de la ramure
			pied = 0.75
		cle = snappedf(clampf(pied + 0.14, 0.32, 5.0), 0.12)
		if not _anneaux.has(cle):
			_anneaux[cle] = vue.effets.anneau("sable_3", cle, 0.045 + 0.02 * float(cle))
			vue.add_child(_anneaux[cle])
	_montre = _anneaux[cle]
	_montre.visible = true
	_montre.position = vue.vers3(vise.position) + Vector3(0, 0.07, 0)
	_montre.rotation.y = -float(vise.angle_3d()) if vise.has_method("angle_3d") else 0.0
	_montre.scale = Vector3.ONE * (1.0 + (0.006 if cle is String else 0.025) * sin(vue.horloge * 4.0))


## Houe en main, le carré de terre que le clic gauche travaillera.
func _marquer_la_case() -> void:
	var p: Vector2 = vue.regard.visee.case_visee() if vue.partie.hud.visible else Vector2.INF
	if p == Vector2.INF:
		return
	if not _anneaux.has("case"):
		var c: float = vue.carte.case_u / vue.U / 2.0 - 0.04
		_anneaux["case"] = vue.effets.ruban("sable_3", PackedVector2Array([Vector2(-c, -c), Vector2(c, -c), Vector2(c, c), Vector2(-c, c)]), 0.05)
		vue.add_child(_anneaux["case"])
	_montre = _anneaux["case"]
	_montre.visible = true
	_montre.scale = Vector3.ONE
	_montre.position = vue.vers3(p) + Vector3(0, 0.07, 0)
	# couché sur la pente : deux mètres de pré penché cacheraient la moitié du carré
	var d: float = vue.carte.case_u / 2.0
	var x := Vector3(2.0 * d / vue.U, vue.hauteur(p + Vector2(d, 0)) - vue.hauteur(p - Vector2(d, 0)), 0).normalized()
	var z := Vector3(0, vue.hauteur(p + Vector2(0, d)) - vue.hauteur(p - Vector2(0, d)), 2.0 * d / vue.U).normalized()
	_montre.basis = Basis(x, z.cross(x).normalized(), z)


## Le tour de ce bâtiment au sol, à une main de ses murs.
func _contour(nom: String, e: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for l in Formes.de(nom)["f"]:
		for k in range(0, l.size(), 2):
			pts.append(Vector2(l[k], l[k + 1]) * e)
	var tour := Geometry2D.convex_hull(pts)
	tour.remove_at(tour.size() - 1)
	return Geometry2D.offset_polygon(tour, 0.22, Geometry2D.JOIN_ROUND)[0]
