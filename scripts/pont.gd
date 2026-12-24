class_name Pont
extends Node2D
## Pont de rondins qui s'adapte à la largeur de l'eau (demande d'Axel, 24/12) : on le montre au-dessus de
## l'eau, il va seul d'une rive à l'autre au plus court, et coûte tant de matière par mètre. Un nœud
## dessine un pont (fini, en plan ou en chantier) avec les pièces d'un mètre de outils/assets_pont.py ;
## les fonctions statiques cherchent la traversée et comptent les mètres.
## Réglages : data/carte/generation.json « pont » ; prix d'un mètre : le coût de la recette.

const Z := -4                     # sur l'eau et les traces, sous tout ce qui marche

var a := Vector2.ZERO             # la rive d'où l'on bâtit
var b := Vector2.ZERO
var bois := -1                    # rondins posés, liens noués : -1, tout y est
var liens := -1
var fantome := false              # le plan pâle, sous ce qui est déjà posé
var _vise := Vector2i(-1, -1)     # là où en est le dépôt : les pièces arrivent l'une après l'autre
var _attente := 0.0
var _tas: Array = []              # ressources déposées qui ne peuvent pas encore se poser


static func conf() -> Dictionary:
	return Donnees.carte["pont"]


## La recette ou l'objet pose-t-il un pont ?
static func est(r: Dictionary) -> bool:
	return Donnees.objets.get(str(r.get("place_objet", "")), {}).get("traverse", false)


static func metres(d: float) -> int:
	return maxi(1, ceili(d / float(conf()["metre_px"]) - 0.01))


## La recette r pour un pont de m mètres. Son identifiant garde la longueur (« construire_pont@7 ») :
## le chantier, sa bulle, sa sauvegarde et ce qu'il rend comptent donc juste.
static func recette(r: Dictionary, m: int) -> Dictionary:
	var res := r.duplicate()
	res["id"] = "%s@%d" % [str(r["id"]).get_slice("@", 0), m]
	res["metres"] = m
	res["cout"] = {}
	for id in r["cout"]:
		res["cout"][id] = int(r["cout"][id]) * m
	res["chantier"] = {"gestes": m}
	return res


## Les pièces dans l'ordre du montage : tous les rondins d'une rive à l'autre, puis ce qui les lie.
static func pieces(r: Dictionary) -> Array:
	var res := []
	for id in r["cout"]:
		for i in int(r["cout"][id]):
			res.append({"ressource": id})
	return res


# ------------------------------------------------------------------ d'une rive à l'autre
## La traversée la plus courte qui passe par p, ou tout près si p est sur la berge : {"a", "b"}, a du
## côté de « depuis » ; sinon {"raison"}.
static func franchir(carte: Node, p: Vector2, depuis := Vector2.INF, sauf: Node = null) -> Dictionary:
	var c := conf()
	var mots: Dictionary = c["textes"]
	if carte.sous_terre(p) or carte.dedans(p):
		return {"raison": mots["dehors"]}
	if carte.eau_a(p) == 0:
		p = _eau_pres_de(carte, p, float(c["portee_px"]))
		if p == Vector2.INF:
			return {"raison": mots["eau"]}
	var sens: int = Donnees.pont_pieces["sens"].size()
	var lmax := float(c["longueur_max_px"])
	var appui := float(c["appui_px"])
	var trouvees := []
	for i in sens:
		var d := Vector2.from_angle(PI * i / sens)
		var ta := _rive(carte, p, -d, lmax)
		if ta < 0.0:
			continue
		var tb := _rive(carte, p, d, lmax - ta)
		if tb >= 0.0:
			trouvees.append([ta + tb, p - d * (ta + appui), p + d * (tb + appui), d])
	if trouvees.is_empty():
		return {"raison": mots["large"]}
	trouvees.sort_custom(func(x, y): return x[0] < y[0])
	var raison: String = mots["rive"]
	for t in trouvees:
		if t[0] > trouvees[0][0] * float(c["detour_max"]) + 16.0:
			break           # bien plus long que le plus court : le joueur ne l'a pas voulu
		if not _d_une_rive_a_l_autre(carte, t):
			continue
		var pris := _gene(carte, t[1], t[2], sauf)
		if pris != "":
			raison = mots[pris]
			continue
		var pres: bool = depuis == Vector2.INF or depuis.distance_squared_to(t[1]) <= depuis.distance_squared_to(t[2])
		return {"a": (t[1] if pres else t[2]).round(), "b": (t[2] if pres else t[1]).round()}
	return {"raison": raison}


static func _eau_pres_de(carte: Node, p: Vector2, portee: float) -> Vector2:
	var r := 4.0
	while r <= portee:
		for k in 16:
			var d := Vector2.from_angle(TAU * k / 16.0)
			if carte.eau_a(p + d * r) != 0:
				# un peu au large : au ras de la berge, on couperait un simple coin d'eau
				return p + d * (r + 8.0) if carte.eau_a(p + d * (r + 8.0)) != 0 else p + d * r
		r += 4.0
	return Vector2.INF


## À combien de p commence la terre dans la direction d, ou -1 si c'est plus loin que lmax.
static func _rive(carte: Node, p: Vector2, d: Vector2, lmax: float) -> float:
	var t := 0.0
	while carte.eau_a(p + d * t) != 0:
		t += 8.0
		if t > lmax:
			return -1.0
	for pas in [4.0, 2.0, 1.0]:
		if carte.eau_a(p + d * (t - pas)) == 0:
			t -= pas
	return maxf(t, 0.0)


## Un vrai passage : de chaque côté du milieu, l'eau continue. Sinon on coupe un simple coin de berge.
static func _d_une_rive_a_l_autre(carte: Node, t: Array) -> bool:
	var m: Vector2 = (t[1] + t[2]) / 2.0
	var n: Vector2 = t[3].orthogonal() * maxf(4.0, t[0] * float(conf()["coin_part"]))
	return carte.eau_a(m) != 0 and carte.eau_a(m + n) != 0 and carte.eau_a(m - n) != 0


## Ce qui empêche de poser ce pont : "rive" (un arbre, un rocher ou une maison y est), "pont", ou "".
static func _gene(carte: Node, p: Vector2, q: Vector2, sauf: Node) -> String:
	var demi := float(conf()["largeur_px"]) / 2.0
	var d := (q - p).normalized() * 8.0
	if carte.eau_a(p - d) != 0 or carte.eau_a(q + d) != 0 or carte.roche_bloque(p - d) or carte.roche_bloque(q + d):
		return "rive"
	for o in carte.places:
		if not is_instance_valid(o) or o == sauf or o.is_queued_for_deletion():
			continue
		var autre := du(o)
		if not autre.is_empty():
			var l := Geometry2D.get_closest_points_between_segments(p, q, autre[0], autre[1])
			if l[0].distance_to(l[1]) < demi * 2.0 + 6.0:
				return "pont"
	for o in carte.autour((p + q) / 2.0, p.distance_to(q) / 2.0 + 40.0):
		if o == sauf or not o.visible or o.rayon_solide <= 0.0:
			continue
		if Geometry2D.get_closest_point_to_segment(o.position, p - d, q + d).distance_to(o.position) < o.rayon_solide + 6.0:
			return "rive"
	for bout in [p, q]:
		if carte.cite != null and carte.cite.occupe(Rect2(bout, Vector2.ZERO).grow(demi)):
			return "rive"
		for o in carte.camp.batiments() + carte.camp.chantiers() if carte.camp != null else []:
			if o != sauf and du(o).is_empty() and carte.camp._rect_objet(o).grow(2.0).has_point(bout):
				return "rive"
	return ""


## Les deux bouts du pont que porte cet objet (fini ou en chantier), ou [].
static func du(o: Node) -> Array:
	var l: Array = o.chantier.get("pont", []) if not o.chantier.is_empty() else o.pont
	return [Vector2(l[0], l[1]), Vector2(l[2], l[3])] if l.size() == 4 else []


## Peut-on poser un pont en p, et lequel ? {"ok", "raison", "a", "b"}. Comme on marche jusqu'à la rive, il
## se pose à portée de voix d'un des nôtres, ou partout où va le camp.
static func place_valide(partie: Node, r: Dictionary, p: Vector2, sauf: Node = null) -> Dictionary:
	var c := conf()
	var h: Node2D = partie.humain
	var pres: bool = Etat.creatif or partie.humains.values().any(func(x): return is_instance_valid(x) and x.position.distance_to(p) <= float(c["distance_px"]))
	if not pres:
		var z: Array = partie.camp.zone_de_pose(r)
		pres = not z.is_empty() and p.distance_to(z[0]) <= z[2]
	if not pres:
		return {"ok": false, "raison": c["textes"]["loin"]}
	var t := franchir(partie.monde, p, h.position if h != null and not partie.vue_haute else _feu(partie), sauf)
	t["ok"] = t.has("a")
	t["raison"] = str(t.get("raison", ""))
	return t


static func _feu(partie: Node) -> Vector2:
	var f: Node = partie.camp.feu()
	return f.position if f != null else Vector2.INF


## Où tenir d'abord le plan : l'eau la plus proche qu'on peut franchir, ou NAN.
static func proposer(partie: Node, r: Dictionary, p: Vector2) -> Vector2:
	var pas := 24.0
	for k in range(1, int(float(conf()["distance_px"]) / pas) + 1):
		var n := maxi(8, int(TAU * k * pas / 40.0))
		for i in n:
			var q := (p + Vector2.from_angle(TAU * i / n) * k * pas).round()
			if partie.monde.eau_a(q) != 0 and place_valide(partie, r, q)["ok"]:
				return q
	return Vector2(NAN, NAN)


## Herbes, roseaux et petites choses sous le tablier et devant ses deux bouts laissent la place.
static func degager(carte: Node, p: Vector2, q: Vector2) -> void:
	var demi := float(conf()["largeur_px"]) / 2.0 + 3.0
	for o in carte.autour((p + q) / 2.0, p.distance_to(q) / 2.0 + 20.0):
		if o.rayon_solide <= 0.0 and not (o in carte.places) and not o.def.has("comportement") and not o.def.has("aquatique") \
				and not o.def.get("recrue", false) and not o.def.has("passage") \
				and Geometry2D.get_closest_point_to_segment(o.position, p, q).distance_to(o.position) <= demi:
			carte.retirer_objet(o)


# ------------------------------------------------------------------ dessin
func _init() -> void:
	z_as_relative = false
	z_index = Z


## Le pont va de p à q ; son nœud se tient en « pied » (l'objet qui le porte).
func tendre(p: Vector2, q: Vector2, pied: Vector2) -> void:
	if a == p - pied and b == q - pied:
		return
	a = p - pied
	b = q - pied
	queue_redraw()


## Ce qui est déposé sur le chantier (camp.montage) ; tout_de_suite : rien ne se pose sous nos yeux.
func montrer(r: Dictionary, montage: Dictionary, tout_de_suite: bool) -> void:
	var n := Vector2i.ZERO
	var liste := pieces(r)
	for i in montage["posees"]:
		if liste[i]["ressource"] == r["cout"].keys()[0]:
			n.x += 1
		else:
			n.y += 1
	_tas = montage["attente"]
	fantome = true
	_vise = n
	if tout_de_suite:
		bois = n.x
		liens = n.y
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if _vise.x < 0 or bois == _vise.x and liens == _vise.y:
		set_process(false)
		return
	_attente -= delta
	if _attente > 0.0:
		return
	_attente = float(Donnees.camp["plan"]["pose_s"])
	if bois != _vise.x:
		bois += signi(_vise.x - bois)
	else:
		liens += signi(_vise.y - liens)
	queue_redraw()


## Ce point (en unités du monde) est-il sur le pont ?
func contient(p: Vector2, marge := 0.0) -> bool:
	p -= global_position
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= float(conf()["largeur_px"]) / 2.0 + marge


func cadre() -> Rect2:
	return Rect2(global_position + a, Vector2.ZERO).expand(global_position + b).grow(float(conf()["largeur_px"]) / 2.0)


func _draw() -> void:
	if a == b:
		return
	var sens: Array = Donnees.pont_pieces["sens"]
	var s := posmod(roundi((b - a).angle() / PI * sens.size()), sens.size())
	# on dessine toujours du haut vers le bas de l'écran : le rondin de devant couvre celui de derrière
	var droit := (b - a).dot(Vector2.from_angle(PI * s / sens.size())) > 0.0
	var debut := a if droit else b
	var m := metres(a.distance_to(b))
	var pas := (b - a if droit else a - b) / m
	var demi := pas.normalized().orthogonal() * float(conf()["largeur_px"]) / 2.0
	var bas := Vector2(0, float(conf()["ombre_px"]))
	var ombre := Donnees.couleur("nuit_1")
	ombre.a = 0.12 if fantome and bois < 2 * m else 0.32
	draw_colored_polygon(PackedVector2Array([debut + demi + bas, debut + pas * m + demi + bas, debut + pas * m - demi + bas, debut - demi + bas]), ombre)
	if fantome:
		_poser(sens[s], debut, pas, m, droit, 2 * m, m, Color(1.25, 1.2, 1.1, float(Donnees.camp["plan"]["fantome_opacite"])))
	_poser(sens[s], debut, pas, m, droit, bois if bois >= 0 else 2 * m, liens if liens >= 0 else m, Color.WHITE)
	var n := mini(_tas.size(), int(Donnees.camp["plan"]["attente_max"]))
	for i in n:
		var t := Donnees.texture(Donnees.icone_ressource(str(_tas[i])))
		draw_texture(t, (a - t.get_size() / 2.0 + Vector2((i - (n - 1) / 2.0) * 6.0, -4.0 - (i % 2) * 2.0)).round())


## Les nb premiers demi-mètres de rondins et les nl premiers mètres liés, en partant de la rive a.
func _poser(p: Dictionary, debut: Vector2, pas: Vector2, m: int, droit: bool, nb: int, nl: int, teinte: Color) -> void:
	var pose := func(nom: String, i: int): _piece(p[nom], debut + pas * i, teinte)
	var rang := func(i: int) -> int: return i if droit else m - 1 - i
	var varie := func(i: int) -> int: return posmod(i * 7 + 3 * (i / 3), int(Donnees.pont_pieces["variantes"]))
	for i in m:
		if nb > 2 * rang.call(i):
			pose.call("poutre", i)
	for i in range(1, m, 2):
		if nb > 2 * rang.call(i):
			pose.call("pieu", i)
	for i in m:
		for k in 2:
			if nb > 2 * rang.call(i) + (k if droit else 1 - k):
				pose.call("rondins_%d_%d" % [k, varie.call(i)], i)
	for i in m:
		if nl > rang.call(i):
			pose.call("lisse", i)
			pose.call("lien", i)
	for i in range(1, m, 2):
		if nb > 2 * rang.call(i):
			pose.call("tete", i)


func _piece(l: Array, ici: Vector2, teinte: Color) -> void:
	var e := float(Donnees.ECHELLE_ART)
	var coin := ((ici * e).round() + Vector2(l[4], l[5])) / e
	draw_texture_rect_region(Donnees.texture(Donnees.pont_pieces["planche"]), Rect2(coin, Vector2(l[2], l[3]) / e),
		Rect2(Vector2(l[0], l[1]) / e, Vector2(l[2], l[3]) / e), teinte)
