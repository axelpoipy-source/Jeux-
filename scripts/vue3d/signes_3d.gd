extends RefCounted
## Les petits signes au-dessus des gens, des bêtes et des bâtiments, en 3D : ce qui manque à quelqu'un, la vigueur d'une
## bête qu'on chasse, les cœurs de celle qu'on nourrit, l'outil qu'il faut, l'atelier sans eau ou sans courant, l'espion
## dont on parle. Ils sont dessinés par le jeu lui-même (« dessiner_signes ») ; ici, on dit seulement où, à l'écran. Et
## l'anneau de lumière au pied de ce qu'on vise.

var vue: Node3D
var _anneaux: Dictionary = {}          # rayon arrondi -> anneau
var _montre: MeshInstance3D = null
var _moi: MeshInstance3D = null


func dessiner(ci: Control) -> void:
	if vue.partie == null or vue.carte == null or not is_instance_valid(vue.carte):
		return
	for h in vue.carte.humains():
		if is_instance_valid(h) and h.visible and h.has_method("dessiner_signes") and _poser(ci, h.position, 0.0):
			h.dessiner_signes(ci)
	var vise = vue.partie.hud._selection if vue.partie.hud != null else null
	for id in vue._acteurs:
		var a: Node3D = vue._acteurs[id]
		var o = a.double
		if a.visible and o != vise and is_instance_valid(o) and o.has_method("a_dire") and o.a_dire() and _poser(ci, o.position, _haut(o)):
			o.dessiner_signes(ci, 0.0)
	if vise != null and is_instance_valid(vise) and vise.has_method("a_dire") and vise.sprite != null:
		if _poser(ci, vise.position, _haut(vise)):
			vise.dessiner_signes(ci, 0.0)
		if vise._symbole != null and _poser(ci, vise.position, 26.0):
			vise._dessiner_prochain_geste(ci)
	var cite: Node = vue.carte.cite
	if cite != null and vue.carte.camp != null:
		for o in vue.carte.camp.batiments():
			if o.sprite == null or vue.partie.humain.position.distance_squared_to(o.position) > 640000.0 and not vue.partie.vue_haute:
				continue
			var t := ""
			if vue.carte.canaux.assoiffe(o):
				t = str(vue.carte.canaux.reglages()["signe"])
			elif cite.courant != null and cite.courant.coupe(o):
				t = str(cite.courant.conf()["signe_sec" if cite.courant.a_sec(o) else "signe"])
			if t != "" and _poser(ci, o.position, _haut(o)):
				ObjetCarte_._pastille(ci, Donnees.texture(t), Vector2(0, -10))
	for o in vue.carte.objets.get_children():
		if o is Intrus_ and o._signe != null and o._signe.visible and _poser(ci, o.position, 30.0):
			ObjetCarte_._pastille(ci, o._signe.texture, Vector2(0, -10.0 + 1.5 * sin(vue.horloge * 4.0)))
	ci.draw_set_transform(Vector2.ZERO)
	ci.remove_meta("place")


const ObjetCarte_ := preload("res://scripts/objet_carte.gd")
const Intrus_ := preload("res://scripts/intrus.gd")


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
	if vise == null or not is_instance_valid(vise) or not vise.visible or not "def" in vise or vise.def.has("aquatique"):
		return
	var nom: String = vue.modele_de(vise.def, vise.position)
	if nom == "" or not vue.existe(nom):
		return
	var b: AABB = vue.maillage(nom).get_aabb()
	var pied: float = maxf(b.size.x, b.size.z) * vue.echelle_de(vise.def) * 0.5
	if b.size.y > 2.6 and not vise.est_bati():               # un arbre : le tour du tronc, pas de la ramure
		pied = 0.75
	var r := snappedf(clampf(pied + 0.14, 0.32, 5.0), 0.12)
	if not _anneaux.has(r):
		_anneaux[r] = vue.effets.anneau("sable_3", r, 0.045 + 0.02 * r)
		vue.add_child(_anneaux[r])
	_montre = _anneaux[r]
	_montre.visible = true
	_montre.position = vue.vers3(vise.position) + Vector3(0, 0.07, (b.get_center().z if vise.est_bati() else 0.0))
	_montre.scale = Vector3.ONE * (1.0 + 0.025 * sin(vue.horloge * 4.0))
