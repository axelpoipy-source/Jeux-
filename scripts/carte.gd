extends Node2D
## Carte vue de dessus : sol en tuiles (un calque par terrain, empilés de l'eau profonde à la
## neige), objets triés en profondeur, morceaux générés autour du personnage et oubliés quand il
## s'éloigne (ce qui a changé — arbre abattu, silex ramassé — est retenu par objet).
## Toutes les règles viennent de data/carte/generation.json et des objets de data/objets/.

const ObjetCarte := preload("res://scripts/objet_carte.gd")

var gen: GenerateurCarte
var heros: Node2D = null
var objets: Node2D                      # calque trié en profondeur (y)
var _calques: Array = []                # un TileMapLayer par terrain
var morceaux: Dictionary = {}           # Vector2i -> {"donnees", "noeuds": [], "solides": []}
var etats: Dictionary = {}              # clé d'objet -> état sauvegardé (épuisé, usages…)
var retires: Dictionary = {}            # clé d'objet -> true (objet disparu pour de bon)
var places: Array = []                  # objets posés par le joueur (feu, abri…)
var camp: Node = null                   # système du campement (scripts/camp.gd), tenu par la partie
var position_arrivee := Vector2(INF, INF)   # où apparaît la prochaine recrue (nomade rencontré)
var _a_charger: Array = []
var _eau_douce: Node2D                  # eau où l'on boit (invisible, déplacée au bord voulu)
var _eau_salee: Node2D
var case_u := 16.0
var n := 24


func construire(graine: int) -> void:
	gen = GenerateurCarte.new(graine)
	case_u = gen.case_u
	n = gen.n_morceau
	for k in gen.terrains.size():
		var t: Dictionary = gen.terrains[k]
		var calque := TileMapLayer.new()
		calque.tile_set = _jeu_de_tuiles(t["tuiles"])
		# tuiles dessinées en résolution d'art (32 px) pour une case de 16 unités
		calque.scale = Vector2.ONE / Donnees.ECHELLE_ART
		calque.z_index = -10
		calque.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(calque)
		_calques.append(calque)
	objets = Node2D.new()
	objets.y_sort_enabled = true
	add_child(objets)
	objets.child_entered_tree.connect(func(n: Node): _pieds_dans_l_eau.call_deferred(n))
	_eau_douce = _objet_virtuel("point_eau")
	_eau_salee = _objet_virtuel("eau_mer")


func _jeu_de_tuiles(chemin: String) -> TileSet:
	var ts := TileSet.new()
	var t := int(case_u) * Donnees.ECHELLE_ART
	ts.tile_size = Vector2i(t, t)
	var src := TileSetAtlasSource.new()
	src.texture = load("res://assets/" + chemin)
	src.texture_region_size = Vector2i(t, t)
	for y in 16:
		for x in 16:
			src.create_tile(Vector2i(x, y))
	ts.add_source(src, 0)
	return ts


func _objet_virtuel(id: String) -> Node2D:
	var o := ObjetCarte.new()
	o.invisible = true
	o.configurer(Donnees.objets[id], "_" + id, Vector2(-1e6, -1e6), self)
	add_child(o)
	return o


# ------------------------------------------------------------------ morceaux
func morceau_de(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / (case_u * n)), floori(p.y / (case_u * n)))


## Charge les morceaux autour de p (le plus proche d'abord ; tout d'un coup si immediat) et oublie
## les lointains.
func suivre(p: Vector2, immediat := false) -> void:
	var c := morceau_de(p)
	var r := int(Donnees.carte.get("rayon_morceaux", 2))
	var voulus := {}
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			voulus[c + Vector2i(dx, dy)] = true
	for m in morceaux.keys():
		if not voulus.has(m):
			_decharger(m)
	_a_charger.clear()
	for m in voulus:
		if not morceaux.has(m):
			_a_charger.append(m)
	_a_charger.sort_custom(func(a, b): return (a - c).length_squared() < (b - c).length_squared())
	if immediat:
		while not _a_charger.is_empty():
			_charger(_a_charger.pop_front())
	elif not _a_charger.is_empty():
		# le morceau sous le personnage passe tout de suite, les autres un par image
		_charger(_a_charger.pop_front())


func _charger(m: Vector2i) -> void:
	var d := gen.morceau(m.x, m.y)
	var cote: int = d["cote"]
	var ter: PackedByteArray = d["terrains"]
	for cj in n:
		for ci in n:
			var gi := m.x * n + ci
			var gj := m.y * n + cj
			var k := (1 + cj) * cote + (1 + ci)
			var c := [ter[k], ter[k + 1], ter[k + cote], ter[k + cote + 1]]
			var bas: int = c.min()
			var var_ := posmod(gi, 4) + 4 * posmod(gj, 4)
			var faits := {}
			for t in c:
				if faits.has(t):
					continue
				faits[t] = true
				var masque := 15
				if t != bas:
					masque = 0
					for b in 4:
						if c[b] >= t:
							masque |= 1 << b
				_calques[t].set_cell(Vector2i(gi, gj), 0, Vector2i(masque, var_))
	var noeuds: Array = []
	var solides: Array = []
	var troupeaux := {}
	for o in d["objets"]:
		if o["id"] == "_reflet":
			var rf := Reflet.new()
			rf.position = o["pos"].round()
			rf.phase = fposmod(o["pos"].x * 0.37 + o["pos"].y * 0.11, 3.0)
			objets.add_child(rf)
			noeuds.append(rf)
			continue
		if retires.has(o["cle"]):
			continue
		var obj := _creer(o["id"], o["cle"], o["pos"])
		obj.biome = o.get("biome", "")
		if o.has("troupeau"):
			if not troupeaux.has(o["troupeau"]):
				troupeaux[o["troupeau"]] = {"centre": o["pos"], "cible": o["pos"], "membres": [], "fuite": -1.0,
					"menace": Vector2.ZERO, "pause": 0.0}
			obj.troupeau = troupeaux[o["troupeau"]]
			obj.troupeau["membres"].append(obj)
		if etats.has(o["cle"]):
			obj.depuis_dict(etats[o["cle"]])
		noeuds.append(obj)
		if obj.rayon_solide > 0.0:
			solides.append(obj)
	morceaux[m] = {"donnees": d, "noeuds": noeuds, "solides": solides}


func _decharger(m: Vector2i) -> void:
	var e: Dictionary = morceaux[m]
	for o in e["noeuds"]:
		if is_instance_valid(o):
			if o is ObjetCarte and o.cle != "":
				etats[o.cle] = o.vers_dict()
			o.queue_free()
	for cj in n:
		for ci in n:
			var cell := Vector2i(m.x * n + ci, m.y * n + cj)
			for c in _calques:
				c.erase_cell(cell)
	morceaux.erase(m)


func _creer(id: String, cle: String, pos: Vector2) -> Node2D:
	var o := ObjetCarte.new()
	objets.add_child(o)
	o.configurer(Donnees.objets[id], cle, pos, self)
	return o


func _process(_delta: float) -> void:
	if heros:
		suivre(heros.position)


# ------------------------------------------------------------------ terrain
## [rang du terrain, eau (0 terre, 1 lac, 2 mer, 3 rivière, 4 fleuve), biome] du sommet (i, j).
func sommet(i: int, j: int) -> Array:
	var m := Vector2i(floori(float(i) / n), floori(float(j) / n))
	if morceaux.has(m):
		var d: Dictionary = morceaux[m]["donnees"]
		var k: int = (j - d["j0"]) * int(d["cote"]) + (i - d["i0"])
		return [d["terrains"][k], d["eau"][k], d["biomes"][k]]
	var s := gen.sommet_brut(i, j)
	return [s[0], GenerateurCarte.CODES_EAU[s[2]], s[1]]


## Eau sous le point p : 0 terre, 1 lac, 2 mer, 3 rivière, 4 fleuve. Même raccord que les tuiles (lissé
## entre les quatre coins de la case), à quelques pixels près.
func eau_a(p: Vector2) -> int:
	var fx := p.x / case_u
	var fy := p.y / case_u
	var i := floori(fx)
	var j := floori(fy)
	var u := fx - i
	var v := fy - j
	u = u * u * (3 - 2 * u)
	v = v * v * (3 - 2 * v)
	var s00 := sommet(i, j)
	var s10 := sommet(i + 1, j)
	var s01 := sommet(i, j + 1)
	var s11 := sommet(i + 1, j + 1)
	var w := (1.0 if s00[1] else 0.0) * (1 - u) * (1 - v) + (1.0 if s10[1] else 0.0) * u * (1 - v) \
		+ (1.0 if s01[1] else 0.0) * (1 - u) * v + (1.0 if s11[1] else 0.0) * u * v
	if w <= 0.5:
		return 0
	var codes := [s00[1], s10[1], s01[1], s11[1]]
	for c in [2, 1, 4, 3]:
		if c in codes:
			return c
	return 0


## Eau qu'on ne peut pas traverser à pied (lac, mer, grand fleuve) ; la petite rivière se passe
## à gué, lentement.
func eau_bloque(p: Vector2) -> bool:
	var e := eau_a(p)
	return e == 1 or e == 2 or e == 4


func biome_a(p: Vector2) -> String:
	return sommet(roundi(p.x / case_u), roundi(p.y / case_u))[2]


## Facteur de vitesse du terrain sous p (marais, neige, gué… ralentissent).
func vitesse_a(p: Vector2) -> float:
	if eau_a(p) == 3:
		return float(Donnees.carte.get("gue_vitesse", 0.5))
	var t: int = sommet(roundi(p.x / case_u), roundi(p.y / case_u))[0]
	return float(gen.terrains[t].get("vitesse", 1.0))


## Vrai si un corps de rayon r peut se tenir en p : pas d'eau, pas d'élément solide.
func libre(p: Vector2, r: float, ignore: Node = null) -> bool:
	if eau_bloque(p):
		return false
	var m := morceau_de(p)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var e = morceaux.get(m + Vector2i(dx, dy))
			if e == null:
				continue
			for o in e["solides"]:
				if o == ignore or not is_instance_valid(o) or not o.visible:
					continue
				var d: Vector2 = p - o.position
				d.y *= 2.0       # emprise au sol aplatie (vue 3/4)
				if d.length() < r + o.rayon_solide:
					return false
	for o in places:
		if is_instance_valid(o) and o != ignore and o.rayon_solide > 0.0:
			var d: Vector2 = p - o.position
			d.y *= 2.0
			if d.length() < r + o.rayon_solide:
				return false
	return true


# ------------------------------------------------------------------ objets
func _tous() -> Array:
	var res := []
	for e in morceaux.values():
		res.append_array(e["noeuds"])
	res.append_array(places)
	return res


## L'objet sur lequel agir près de p : le plus proche à portée, en préférant celui où l'action est
## possible puis la priorité d'action (boire passe après le reste). Le bord de l'eau compte.
func objet_proche(p: Vector2, portee: float) -> Node:
	var meilleur: Node = null
	var note := -INF
	for o in _tous():
		if not (o is ObjetCarte) or not is_instance_valid(o) or not o.visible or not o.est_interactif():
			continue
		var d: float = p.distance_to(o.position)
		var lim: float = maxf(portee, o.portee()) + o.rayon_solide + 6.0
		if d > lim:
			continue
		var n_: float = -d + (1000.0 if o.verifier()["ok"] else 0.0) + 100.0 * float(o.def.get("priorite_action", 0))
		if n_ > note:
			note = n_
			meilleur = o
	var eau := eau_proche(p, portee + 10.0)
	if not eau.is_empty():
		var o: Node2D = _eau_salee if eau["type"] == 2 else _eau_douce
		o.position = eau["pos"]
		var n_: float = -p.distance_to(eau["pos"]) + (1000.0 if o.verifier()["ok"] else 0.0) + 100.0 * float(o.def.get("priorite_action", 0))
		if n_ > note:
			meilleur = o
	return meilleur


## Point d'eau le plus proche de p dans un rayon r : {"pos", "type"} ou {} s'il n'y en a pas.
func eau_proche(p: Vector2, r: float) -> Dictionary:
	var res := {}
	var meilleure := r
	var pas := 4.0
	var k := int(ceil(r / pas))
	for dy in range(-k, k + 1):
		for dx in range(-k, k + 1):
			var q := p + Vector2(dx, dy) * pas
			var dist := p.distance_to(q)
			if dist >= meilleure:
				continue
			var e := eau_a(q)
			if e != 0:
				meilleure = dist
				res = {"pos": q, "type": e}
	return res


## L'objet touché au point p (le plus en avant), ou l'eau si l'on touche l'eau.
func objet_sous(p: Vector2) -> Node:
	var meilleur: Node = null
	for o in _tous():
		if not (o is ObjetCarte) or not is_instance_valid(o) or not o.visible or not o.est_interactif():
			continue
		if o.rect_clic().has_point(p) and (meilleur == null or o.position.y > meilleur.position.y):
			meilleur = o
	if meilleur:
		return meilleur
	var e := eau_a(p)
	if e != 0 and heros:
		# on boit au bord : le point d'eau est la première eau entre le personnage et le doigt
		var dir := (p - heros.position)
		var q := heros.position
		for s in int(dir.length() / 3.0) + 1:
			q = heros.position + dir.normalized() * s * 3.0
			if eau_a(q) != 0:
				break
		var o: Node2D = _eau_salee if eau_a(q) == 2 else _eau_douce
		o.position = q
		return o
	return null


func objet_id_proche(id: String, p: Vector2, r: float) -> Node:
	for o in _tous():
		if o is ObjetCarte and is_instance_valid(o) and o.visible and o.def.get("id", "") == id \
				and o.position.distance_to(p) <= r:
			return o
	return null


func objet_place_proche(id: String, p: Vector2, r: float) -> Node:
	for o in places:
		if is_instance_valid(o) and o.def.get("id", "") == id and o.position.distance_to(p) <= r:
			return o
	return null


func placer_objet(id: String, p: Vector2) -> Node:
	var o := _creer(id, "", p)
	places.append(o)
	return o


func retirer_objet(o: Node) -> void:
	if o.cle != "":
		retires[o.cle] = true
	places.erase(o)
	for e in morceaux.values():
		e["noeuds"].erase(o)
		e["solides"].erase(o)
	o.queue_free()


## Un objet de la carte a changé (épuisé, repoussé) : son état survivra au déchargement.
func noter_etat(o: Node) -> void:
	if o.cle != "" and not o.cle.begins_with("_"):
		etats[o.cle] = o.vers_dict()


# ------------------------------------------------------------------ sauvegarde
func vers_dict() -> Dictionary:
	for e in morceaux.values():
		for o in e["noeuds"]:
			if o is ObjetCarte and is_instance_valid(o) and o.cle != "" and (o.epuise or o.usages > 0):
				etats[o.cle] = o.vers_dict()
	var p := []
	for o in places:
		if is_instance_valid(o):
			p.append({"id": o.def["id"], "x": o.position.x, "y": o.position.y, "etat": o.vers_dict()})
	return {"etats": etats, "retires": retires.keys(), "places": p}


func depuis_dict(d: Dictionary) -> void:
	etats = d.get("etats", {})
	for c in d.get("retires", []):
		retires[c] = true
	for e in d.get("places", []):
		var o := placer_objet(e["id"], Vector2(e["x"], e["y"]))
		o.depuis_dict(e.get("etat", {}))


## Éclat de lumière sur l'eau : deux petits traits qui scintillent tour à tour.
## Tout ce qui marche (membres de la tribu, nomades, bêtes au sol) s'enfonce jusqu'aux genoux
## quand il passe une rivière à gué (scripts/dans_l_eau.gd).
func _pieds_dans_l_eau(n: Node) -> void:
	if not is_instance_valid(n) or not ("sprite" in n) or n.has_node("DansLEau"):
		return
	var marche := "membre_id" in n
	if "def" in n:
		var c: Dictionary = n.def.get("comportement", {})
		marche = not c.is_empty() and not c.has("voler")
	if not marche:
		return
	var d := Node2D.new()
	d.set_script(load("res://scripts/dans_l_eau.gd"))
	d.name = "DansLEau"
	n.add_child(d)


class Reflet extends Node2D:
	var phase := 0.0
	var _t := 0.0
	var _etat := -1

	func _ready() -> void:
		z_index = -5

	func _process(delta: float) -> void:
		_t += delta
		var e := int(_t * 1.5 + phase) % 3
		if e != _etat:
			_etat = e
			queue_redraw()

	func _draw() -> void:
		if _etat == 2:
			return
		var c := Donnees.couleur("ciel_4" if _etat == 0 else "eau_2")
		draw_rect(Rect2(-2, 0, 3 + _etat, 0.5), c)
		draw_rect(Rect2(1, 1, 2, 0.5), Donnees.couleur("eau_2"))
