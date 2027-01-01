extends Node
## Les étages des grands bâtiments (Axel, 01/01/2027 : « ça devrait être une tour avec des escaliers et plein
## d'appartements »), en relief seulement. Chaque étage est une pièce de plus dans GenerateurCarte.interieurs (« plan »,
## « etage », « bas » : le rang du rez-de-chaussée, qui garde « niveaux » : tous ses rangs). On monte à pied : au milieu du
## palier, celui qui marche passe d'un étage à l'autre sans que rien ne saute à l'écran. Plans et meubles :
## data/carte/plans_interieurs.json, écrit par outils/modeles3d/plans_interieurs.py.

var it: Node = null                    # scripts/interieurs.gd
var _cote: Dictionary = {}             # personnage -> de quel côté du palier il était (-1, 1), ou 0 s'il n'y était pas
var _va: Dictionary = {}               # personnage -> [1 s'il monte tout seul, -1 s'il descend ; là où il va]


func carte() -> Node:
	return it.partie.monde


func conf() -> Dictionary:
	return Donnees.plans_interieurs


## Ce bâtiment a-t-il ses étages (et la 3D pour les montrer) ?
func vaut(id: String) -> bool:
	return carte() != null and carte().gen.en_relief and conf().get("batiments", {}).has(id)


func entree(rang: int) -> Dictionary:
	var l: Array = carte().gen.interieurs
	return l[rang] if rang >= 0 and rang < l.size() else {}


## Le rang du rez-de-chaussée du bâtiment où est ce rang : celui que porte le bâtiment (o.piece).
func bas(rang: int) -> int:
	return int(entree(rang).get("bas", rang))


func niveaux(rang: int) -> Array:
	return entree(bas(rang)).get("niveaux", [rang])


func etage(rang: int) -> int:
	return int(entree(rang).get("etage", 0))


## Donne ses étages à la pièce de ce rang : la première fois qu'on y entre, ou quand la partie vient d'une version où le
## bâtiment n'avait qu'une pièce. Ce qu'on y avait posé monte dans le logement du joueur.
func batir(rang: int) -> void:
	var l: Array = carte().gen.interieurs
	var e: Dictionary = l[rang]
	var id := str(e["id"])
	if e.has("plan") or not vaut(id):
		return
	var anciens: Array = it.meubles(rang)
	var plans: Array = conf()["batiments"][id]["etages"]
	var n := [rang]
	e["plan"] = plans[0]
	e["etage"] = 0
	for k in range(1, plans.size()):
		n.append(l.size())
		l.append({"id": id, "x": e["x"], "y": e["y"], "biome": e["biome"], "plan": plans[k], "etage": k, "bas": rang})
	e["niveaux"] = n
	ranger(anciens, rang)


## Le bâtiment de ce rang a changé (« id » déjà à jour) : ses étages sont ceux du nouveau, et chaque meuble retrouve une place.
func rebatir(rang: int) -> void:
	var e := entree(rang)
	var la := []
	for r in niveaux(rang):
		la.append_array(it.meubles(r))
		if r != rang:
			entree(r)["bas"] = -1          # cet étage n'existe plus ; son rang, lui, reste pris
			entree(r)["plan"] = ""
	for cle in ["plan", "etage", "niveaux"]:
		e.erase(cle)
	batir(rang)
	ranger(la.filter(func(m): return is_instance_valid(m)), rang)


func ranger(meubles: Array, rang: int) -> void:
	var z := zone(logement(rang))
	for m in meubles:
		if z.has_point(m.position):
			continue
		var r: Dictionary = it.recette_de(m)
		m.position = z.get_center()
		var q: Vector2 = it.proposer(r, z.get_center(), m) if not r.is_empty() else z.get_center()
		if q != Vector2.INF:
			m.position = q.round()


# ------------------------------------------------------------------ le logement du joueur
## Le rang de l'étage où l'on s'installe : celui de son appartement, -1 dans un bâtiment de la cité, la pièce elle-même ailleurs.
func logement(rang: int) -> int:
	var e := entree(bas(rang))
	if e.has("lot"):
		return -1                          # chez les gens de la cité
	if str(e.get("plan", "")) == "" or carte().gen.plan(bas(rang)).is_empty():
		return rang
	var c: Dictionary = conf()["batiments"][str(e["id"])]
	return int(niveaux(rang)[int(c["logement"]["etage"])]) if c.has("logement") else -1


## La place où l'on pose ses meubles, dans la pièce de ce rang.
func zone(rang: int) -> Rect2:
	var c: Dictionary = carte().gen.piece(rang)
	if c.is_empty():
		return Rect2()
	var p: Vector2 = carte().gen.porte(rang)
	if c.has("murs"):
		if logement(rang) != rang:
			return Rect2()
		var z: Array = conf()["batiments"][str(entree(rang)["id"])]["logement"]["zone"]
		return Rect2(p + Vector2(z[0], z[1]), Vector2(z[2] - z[0], z[3] - z[1]))
	return Rect2(p - Vector2(float(c["largeur"]) / 2.0, float(c["hauteur"])), Vector2(float(c["largeur"]), float(c["hauteur"])))


## Pourquoi rien ne se pose à cet étage (« » : on est chez soi).
func refus(rang: int) -> String:
	if logement(rang) == rang:
		return ""
	if logement(rang) < 0:
		return str(Donnees.interieurs["messages"]["cite"])
	return Langue.t("Ton appartement : %s, porte %d.") % [nom_d_etage(logement(rang)), int(conf()["batiments"][str(entree(rang)["id"])]["logement"]["numero"])]


func nom_d_etage(rang: int) -> String:
	var k := etage(rang)
	if carte().gen.plan(rang).get("plein_air", false):
		return Langue.t("Toit-terrasse")
	if k == 0:
		return Langue.t("Rez-de-chaussée")
	return Langue.t("1er étage") if k == 1 else Langue.t("%de étage") % k


# ------------------------------------------------------------------ monter, descendre
func _cage(rang: int) -> Array:
	return carte().gen.plan(rang).get("escalier", [])


## Chaque image : celui qui franchit le milieu du palier est à l'étage au-dessus, ou au-dessous.
func suivre() -> void:
	for h in it.partie.humains.values():
		if not is_instance_valid(h) or h.distant or not carte().gen.dedans(h.position):
			continue
		var rang: int = carte().gen.rang_interieur(h.position)
		var e := _cage(rang)
		if e.is_empty():
			continue
		var d: Vector2 = h.position - carte().gen.porte(rang) - Vector2(e[0], e[1])
		var k: Array = conf()["cage"]
		if d.y > -float(k[1]) or d.y < -float(k[1]) - float(k[2]) or absf(d.x) > float(k[0]) / 2.0:
			_cote.erase(h)
			continue
		var cote := 1 if d.x >= 0.0 else -1
		var avant := int(_cote.get(h, cote))
		_cote[h] = cote
		if cote != avant:
			_changer(h, rang, cote)


## De quel côté du palier il est (1 à droite, -1 à gauche), 0 s'il n'y est pas.
func cote(h: Node) -> int:
	return int(_cote.get(h, 0))


func _changer(h: Node2D, rang: int, sens: int) -> void:
	var n := niveaux(rang)
	var k := etage(rang) + sens
	if k < 0 or k >= n.size():
		return
	var autre := int(n[k])
	var d: Vector2 = carte().gen.porte(autre) - carte().gen.porte(rang)
	h.position += d
	if not is_nan(h.cible.x):
		h.cible += d
	if h == it.partie.humain:
		it.partie.annuler_placement()
		it.partie.glisser_d_etage(d)
	var va: Array = _va.get(h, [0, Vector2.INF])
	_va.erase(h)
	if va[0] == sens and not is_nan(h.cible.x) and h.cible.distance_to(va[1] + d) < 3.0:      # il finit la volée
		var e := _cage(autre)
		h.aller_vers(carte().gen.porte(autre) + Vector2(e[0] + sens * float(conf()["cage"][0]) / 4.0, e[1] + 12.0))


## On a touché l'escalier : il le prend tout seul.
func prendre(h: Node2D, sens: int) -> void:
	var rang: int = carte().gen.rang_interieur(h.position)
	var e := _cage(rang)
	if e.is_empty():
		return
	var k: Array = conf()["cage"]
	h.aller_vers(carte().gen.porte(rang) + Vector2(e[0] + sens * 8.0, e[1] - float(k[1]) - float(k[2]) / 2.0))
	_va[h] = [sens, h.cible]


## L'ascenseur : un fondu, et l'on est à l'étage choisi.
func ascenseur(rang: int) -> void:
	var p: Node = it.partie
	if p._passe or p.humain == null:
		return
	var a: Array = carte().gen.plan(rang)["ascenseur"]
	var f: Array = it.conf()["fondu_s"]
	Sons.moment("entrer", p.humain.position, str(entree(rang)["id"]))
	await p._traverser(carte().gen.porte(rang) + Vector2(a[0], a[1]), "etage_change", "", float(f[0]), float(f[1]), 4)


# ------------------------------------------------------------------ aller au doigt, par les portes
const PAS := 4.0
const LARGE := 3.6                     # la place d'un corps le long d'un mur
static var _grilles: Dictionary = {}   # plan -> AStarGrid2D
var _routes: Dictionary = {}           # personnage -> {"but", "pts"}


func _grille(nom: String, c: Dictionary) -> AStarGrid2D:
	if _grilles.has(nom):
		return _grilles[nom]
	var g := AStarGrid2D.new()
	var demi := int(float(c["largeur"]) / 2.0 / PAS)
	var fond := int(float(c["hauteur"]) / PAS)
	g.region = Rect2i(-demi, -fond, demi * 2 + 1, fond + 1)
	g.cell_size = Vector2.ONE * PAS
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	var s: Dictionary = carte().gen.solides(nom)
	for z in s["rects"]:
		var a := Vector2i(((z.position - Vector2.ONE * LARGE) / PAS).ceil())
		var b := Vector2i(((z.end + Vector2.ONE * LARGE) / PAS).floor())
		g.fill_solid_region(Rect2i(a, b - a + Vector2i.ONE).intersection(g.region))
	for o in s["ronds"]:
		var r: float = o[1] + LARGE
		for j in range(floori((o[0].y - r) / PAS), ceili((o[0].y + r) / PAS) + 1):
			for i in range(floori((o[0].x - r) / PAS), ceili((o[0].x + r) / PAS) + 1):
				if g.is_in_bounds(i, j) and (Vector2(i, j) * PAS).distance_to(o[0]) < r:
					g.set_point_solid(Vector2i(i, j))
	for i in range(-demi, demi + 1):
		for j in [0, -fond]:
			g.set_point_solid(Vector2i(i, j), not (j == 0 and absi(i) < 2 and not c.has("sans_porte")))
	for j in range(-fond, 1):
		g.set_point_solid(Vector2i(-demi, j))
		g.set_point_solid(Vector2i(demi, j))
	_grilles[nom] = g
	return g


## Le prochain pas de h vers but, sans passer par les murs : but lui-même dès que la voie est droite.
func vers(h: Node2D, but: Vector2) -> Vector2:
	var gen: GenerateurCarte = carte().gen
	var rang := gen.rang_interieur(h.position)
	var c := gen.plan(rang)
	if c.is_empty() or gen.rang_interieur(but) != rang:
		return but
	var o := gen.porte(rang)
	var g := _grille(str(entree(rang)["plan"]), c)
	var r: Dictionary = _routes.get(h, {})
	if r.is_empty() or r["but"].distance_to(but) > 3.0 or r["rang"] != rang:
		r = {"but": but, "rang": rang, "pts": _par_sa_volee(g, c, _va.get(h, []), h.position - o, but - o)}
		_routes[h] = r
	var pts: Array = r["pts"]
	while pts.size() > 1 and (h.position - o).distance_to(pts[0]) < 3.0:
		pts.pop_front()
	return o + pts[0] if pts.size() > 1 else but


## Le chemin ; vers l'étage voisin, il prend la bonne volée : à gauche on monte, à droite on descend.
func _par_sa_volee(g: AStarGrid2D, c: Dictionary, va: Array, a: Vector2, b: Vector2) -> Array:
	var k: Array = conf()["cage"]
	if va.is_empty() or not c.has("escalier") or a.y < float(c["escalier"][1]) or b.y > float(c["escalier"][1]) - float(k[1]):
		return _chemin(g, a, b)
	var x: float = float(c["escalier"][0]) - float(va[0]) * float(k[0]) / 4.0
	var y := float(c["escalier"][1])
	var bas_de_volee := Vector2(x, y + 7.0)
	return _chemin(g, a, bas_de_volee) + [Vector2(x, y - float(k[1]) - float(k[2]) / 2.0), b]


func _libre_pres(g: AStarGrid2D, p: Vector2) -> Vector2i:
	var c := Vector2i((p / PAS).round()).clamp(g.region.position, g.region.end - Vector2i.ONE)
	var mieux := c
	var d := INF
	for j in range(-8, 9):
		for i in range(-8, 9):
			var q := c + Vector2i(i, j)
			if g.is_in_boundsv(q) and not g.is_point_solid(q) and (Vector2(q) * PAS).distance_to(p) < d:
				d = (Vector2(q) * PAS).distance_to(p)
				mieux = q
	return mieux


func _chemin(g: AStarGrid2D, a: Vector2, b: Vector2) -> Array:
	var l: Array = Array(g.get_id_path(_libre_pres(g, a), _libre_pres(g, b), true))
	# on garde les seuls tournants utiles
	var r := []
	var i := 0
	while i < l.size() - 1:
		var j := l.size() - 1
		while j > i + 1 and not _droit(g, l[i], l[j]):
			j -= 1
		r.append(Vector2(l[j]) * PAS)
		i = j
	r.append(b)
	return r


func _droit(g: AStarGrid2D, a: Vector2i, b: Vector2i) -> bool:
	var n := ceili(Vector2(b - a).length() * 2.0)
	for k in n + 1:
		var q := Vector2i((Vector2(a).lerp(Vector2(b), float(k) / maxf(1.0, n))).round())
		if g.is_point_solid(q):
			return false
	return true
