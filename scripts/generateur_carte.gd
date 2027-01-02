class_name GenerateurCarte
extends RefCounted
## Carte vue de dessus : tout découle de la graine. Chaque sommet de la grille (i, j) reçoit un
## terrain et un biome, tirés de bruits FastNoiseLite (altitude, température, humidité, rivières,
## lacs) selon les seuils de data/carte/generation.json. Les morceaux de carte sont générés à la
## demande, dans n'importe quel ordre : un sommet donne toujours le même résultat.

var graine := 0
var conf: Dictionary
var case_u := 16.0
var n_morceau := 24
var terrains: Array = []           # définitions, dans l'ordre d'empilement
var index_terrain: Dictionary = {} # id -> rang
var _bruits: Dictionary = {}
var _climats: Array = []           # biomes choisis par le climat, dans l'ordre d'essai
var _plage: Dictionary = {}         # generation.json « plage », vide pour un monde commencé avant elles
var _bruit_plage := FastNoiseLite.new()
var _amplitude := 0.1              # force du bruit « melange »
var _ceinture: Dictionary = {}     # generation.json « ceinture_froide »
var _marquees: Array = []          # generation.json « climat_des_plantes »
var _milieux: Dictionary = {}      # generation.json « milieux »
var depart := Vector2.ZERO         # point de départ de la partie (aucun prédateur tout près)
var niveau := -1.0                 # du dernier sommet_brut : l'eau au-dessus de la rive, voir _rivage
var _cours := Vector2(-9, 0)       # du dernier sommet_brut : la rivière lue dans le réseau (Rivieres.lire)
var monts: Relief                   # collines, falaises et ravines des mondes en 3D, sinon null (scripts/relief.gd)
var reseau: Rivieres               # les rivières des mondes nés depuis « rivieres.depuis_version », sinon null
var vallees: Vallees                # la hauteur de leur eau dans le monde en relief, null sans elles
var fond := 0.0                    # et la profondeur de cette eau, 0 au bord, 1 au plus creux
const CODES_EAU := {"": 0, "douce": 1, "mer": 2, "riviere": 3, "fleuve": 4}


func _init(g: int) -> void:
	graine = g
	conf = Donnees.carte
	case_u = float(conf.get("taille_case", 16))
	n_morceau = int(conf.get("morceau_cases", 24))
	if not Donnees.grottes.is_empty():
		_j_sous_terre = (int(Donnees.grottes.get("rang_morceau", 1300)) - 4) * n_morceau
	if not Donnees.interieurs.is_empty():
		_j_interieurs = (int(Donnees.interieurs.get("rang_morceau", 1400)) - 4) * n_morceau
	terrains = conf.get("terrains", [])
	# un monde commencé avant une règle de climat garde le sien (generation.json « depuis_version »)
	_climats = conf["biomes"].filter(func(b): return int(b.get("depuis_version", 1)) <= Etat.version_monde)
	_ceinture = conf.get("ceinture_froide", {})
	if int(_ceinture.get("depuis_version", 1)) > Etat.version_monde:
		_ceinture = {}
	var cp: Dictionary = conf.get("climat_des_plantes", {})
	if int(cp.get("depuis_version", 1)) <= Etat.version_monde:
		_marquees = cp.get("regles", [])
	_milieux = conf.get("milieux", {})
	if int(_milieux.get("depuis_version", 1)) > Etat.version_monde:
		_milieux = {}
	for k in terrains.size():
		index_terrain[terrains[k]["id"]] = k
	var b: Dictionary = conf.get("bruits", {})
	for nom in b:
		if typeof(b[nom]) != TYPE_DICTIONARY:
			continue
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.seed = hash([graine, nom]) & 0x7fffffff
		var rb: Dictionary = b[nom].duplicate()
		var versions: Dictionary = rb.get("versions", {})
		for v in versions:                # un monde commencé avant garde la taille de ses pays
			if int(v) <= Etat.version_monde:
				rb.merge(versions[v], true)
		if nom == "melange":
			_amplitude = float(rb.get("amplitude", 0.1))
		n.frequency = float(rb.get("frequence", 0.01))
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = int(rb.get("octaves", 2))
		_bruits[nom] = n
	_plage = conf.get("plage", {})
	if int(_plage.get("depuis_version", 1)) > Etat.version_monde:
		_plage = {}
	else:
		_bruit_plage.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_bruit_plage.seed = hash([graine, "plage"]) & 0x7fffffff
		_bruit_plage.frequency = 1.0 / (float(_plage["long_cases"]) * case_u)
		_bruit_plage.fractal_type = FastNoiseLite.FRACTAL_NONE
	_gisements = int(Donnees.gisements.get("depuis_version", 1 << 30)) <= Etat.version_monde
	if int(conf.get("rivieres", {}).get("depuis_version", 1 << 30)) <= Etat.version_monde:
		reseau = Rivieres.new(self)
		vallees = Vallees.new(self)
	if reseau and int(conf.get("relief", {}).get("depuis_version", 1 << 30)) <= Etat.version_monde:
		monts = Relief.new(self)


# ------------------------------------------------------------------ intérieur des grottes
## Grottes dont la tribu s'est approchée, dans l'ordre (gardé dans la sauvegarde) :
## [{"cle", "x", "y", "biome", "habitee"}]. Leur rang donne leur place sous terre (data/carte/grottes.json).
var grottes: Array = []
var _galeries: Dictionary = {}       # rang -> GenerateurGrotte
var _j_sous_terre := 1 << 30         # première rangée de cases du sous-sol


## Rang de la grotte de cette entrée, -1 si elle n'est pas encore dans la liste.
func rang_ouverte(cle: String) -> int:
	for k in grottes.size():
		if grottes[k]["cle"] == cle:
			return k
	return -1


## Vrai pour une grotte ouverte avant le 23/12 : ce qui y vit a été tiré au hasard, il n'y change pas.
func grotte_ancienne(cle: String) -> bool:
	var k := rang_ouverte(cle)
	return k >= 0 and not grottes[k].has("habitee")


## Rang de la grotte ouverte par cette entrée (elle s'ajoute à la liste la première fois).
## habitee : l'espèce qui y vit (« tanieres »), ou "". mine : le minerai d'une galerie de mine (data/gisements.json).
func ouvrir_grotte(cle: String, p: Vector2, biome: String, habitee := "", mine := "") -> int:
	var deja := rang_ouverte(cle)
	if deja >= 0:
		return deja
	grottes.append({"cle": cle, "x": p.x, "y": p.y, "biome": biome, "habitee": habitee})
	if mine != "":
		grottes[-1].merge({"mine": mine, "creuse": 1})
	return grottes.size() - 1


func galerie(rang: int) -> GenerateurGrotte:
	if rang < 0 or rang >= grottes.size():
		return null
	while preparer_galerie(rang):
		pass
	return _galeries[rang]


var _gisements := false              # mondes dont les minerais sont sous la terre (data/gisements.json)
var _en_creusement: Dictionary = {}  # rang -> GenerateurGrotte pas encore fini


## Creuse les galeries de ce rang, une étape par appel (quelques millisecondes) ; vrai tant qu'il en reste.
func preparer_galerie(rang: int) -> bool:
	if _galeries.has(rang):
		return false
	if not _en_creusement.has(rang):
		var g: Dictionary = grottes[rang]
		var cg: Dictionary = Donnees.grottes
		var coin := Vector2i(rang * int(cg.get("pas_morceaux", 8)), int(cg.get("rang_morceau", 1300)))
		if g.has("mine"):
			_en_creusement[rang] = GenerateurMine.new(graine, str(g["cle"]), coin, case_u, n_morceau, str(g["mine"]), int(g["creuse"]))
		else:
			_en_creusement[rang] = GenerateurGrotte.new(graine, str(g["cle"]), coin, str(g["biome"]), case_u, n_morceau, true, g.get("habitee"))
		return true
	if _en_creusement[rang].avancer():
		return true
	_galeries[rang] = _en_creusement[rang]
	_en_creusement.erase(rang)
	return false


## Cette galerie a changé (une mine qui avance) : elle se recreusera à la prochaine lecture.
func oublier_galerie(rang: int) -> void:
	_galeries.erase(rang)
	_en_creusement.erase(rang)


## Ce rang est-il une mine ?
func est_mine(rang: int) -> bool:
	return rang >= 0 and rang < grottes.size() and grottes[rang].has("mine")


func sous_terre(p: Vector2) -> bool:
	return p.y >= _j_sous_terre * case_u and p.y < _j_interieurs * case_u


# ------------------------------------------------------------------ intérieur des habitations
## Habitations où l'on est entré au moins une fois, dans l'ordre (gardé dans la sauvegarde) :
## [{"id", "x", "y", "biome"}] (le bâtiment, son pied, son climat dehors). Leur rang donne la place de
## leur pièce, plus au sud que les grottes (data/carte/interieurs.json).
var interieurs: Array = []
var _j_interieurs := 1 << 30         # première rangée de cases des pièces


## p est-il dans une habitation ?
func dedans(p: Vector2) -> bool:
	return p.y >= _j_interieurs * case_u


## Rang de l'habitation où se trouve p, -1 dehors ou sous terre.
func rang_interieur(p: Vector2) -> int:
	if not dedans(p) or interieurs.is_empty():
		return -1
	var pas := int(Donnees.interieurs.get("pas_morceaux", 4)) * n_morceau * case_u
	return clampi(roundi(p.x / pas), 0, interieurs.size() - 1)


## Le milieu de la porte de cette pièce, au bord avant du sol : tout s'y mesure, et la pièce s'agrandit
## autour d'elle quand on améliore le bâtiment.
func porte(rang: int) -> Vector2:
	var c: Dictionary = Donnees.interieurs
	return Vector2(rang * int(c.get("pas_morceaux", 4)), int(c.get("rang_morceau", 1400))) * n_morceau * case_u


## Réglages de la pièce de ce rang (data/carte/interieurs.json « batiments »).
func piece(rang: int) -> Dictionary:
	if rang < 0 or rang >= interieurs.size():
		return {}
	var p := plan(rang)
	return p if not p.is_empty() else Donnees.interieurs["batiments"].get(str(interieurs[rang]["id"]), {})


# ------------------------------------------------------------------ les grands bâtiments, étage par étage
## Le monde se montre-t-il en relief ? Les étages et leurs escaliers n'existent qu'ainsi (scripts/vue3d/vue_3d.gd).
var en_relief := false
static var _plans: Dictionary = {}   # plan -> ses réglages, avec ceux de l'habitation
static var _solides: Dictionary = {} # plan -> {case de 32 unités: [rectangles]} et « ronds »


## Le plan de l'étage de ce rang (data/carte/plans_interieurs.json), vide pour une pièce d'un seul tenant.
func plan(rang: int) -> Dictionary:
	if not en_relief or rang < 0 or rang >= interieurs.size():
		return {}
	var e: Dictionary = interieurs[rang]
	var nom := str(e.get("plan", ""))
	if nom == "":
		return {}
	if not _plans.has(nom):
		var d: Dictionary = Donnees.interieurs["batiments"].get(str(e["id"]), {}).duplicate()
		d.erase("meubles")
		d.merge(Donnees.plans_interieurs["plans"].get(nom, {}), true)
		_plans[nom] = d
	return _plans[nom]


## Ce qui arrête dans cet étage : murs et meubles, rangés par cases (unités, depuis la porte).
func solides(nom: String) -> Dictionary:
	if _solides.has(nom):
		return _solides[nom]
	var p: Dictionary = Donnees.plans_interieurs["plans"][nom]
	var r := {"rects": [], "ronds": []}
	for m in p["murs"]:
		r["rects"].append(Rect2(m[0], m[1], m[2] - m[0], m[3] - m[1]))
	for m in p["mob"]:
		var k: Dictionary = Donnees.plans_interieurs["meubles"][m[0]]
		var t := Vector2(k["t"][0], k["t"][1])
		if int(m[3]) % 180 == 90:
			t = Vector2(t.y, t.x)
		if k["forme"] == "rect":
			r["rects"].append(Rect2(Vector2(m[1], m[2]) - t / 2.0, t))
		elif k["forme"] == "rond":
			r["ronds"].append([Vector2(m[1], m[2]), t.x * 0.48])
	var cases := {}
	for z in r["rects"]:
		for j in range(floori((z.position.y - 8.0) / 32.0), floori((z.end.y + 8.0) / 32.0) + 1):
			for i in range(floori((z.position.x - 8.0) / 32.0), floori((z.end.x + 8.0) / 32.0) + 1):
				cases.get_or_add(Vector2i(i, j), []).append(z)
	r["cases"] = cases
	_solides[nom] = r
	return r


func _sol_plan(nom: String, c: Dictionary, d: Vector2, marge: float) -> bool:
	if not c.has("sans_porte") and absf(d.x) <= float(Donnees.interieurs["porte"]["demi_largeur"]) - marge and d.y <= 2.0 and d.y > -16.0:
		return true
	if absf(d.x) > float(c["largeur"]) / 2.0 - marge or d.y > -marge or d.y < marge - float(c["hauteur"]):
		return false
	var s := solides(nom)
	for z in s["cases"].get(Vector2i(floori(d.x / 32.0), floori(d.y / 32.0)), []):
		if d.distance_squared_to(d.clamp(z.position, z.end)) < marge * marge or z.has_point(d):
			return false
	for o in s["ronds"]:
		if d.distance_squared_to(o[0]) < pow(o[1] + marge, 2.0):
			return false
	return true


## La hauteur du sol en p, dans un étage : 0, ou celle de la marche de l'escalier (m).
func haut_piece(p: Vector2, cote := 0) -> float:
	var c := plan(rang_interieur(p))
	if not c.has("escalier"):
		return 0.0
	var k: Array = Donnees.plans_interieurs["cage"]
	var d := p - porte(rang_interieur(p)) - Vector2(c["escalier"][0], c["escalier"][1])
	if d.y > 0.0 or d.y < -float(k[1]) - float(k[2]) or absf(d.x) > float(k[0]) / 2.0:
		return 0.0
	var demi := float(Donnees.plans_interieurs["niveau_m"]) / 2.0
	var t := minf(1.0, -d.y / float(k[1]))
	# l'image suit le marcheur d'un rien en retard : au palier, c'est le côté où il est vraiment qui dit la volée
	var x := d.x if cote == 0 else float(cote)
	return (demi if x < 0.0 else -demi) * t + 0.06 * sin(minf(1.0, t) * PI)


## p est-il sur le sol de sa pièce, à marge unités au moins des murs ? (même forme que son dessin)
func sol_piece(p: Vector2, marge := 0.0) -> bool:
	var rang := rang_interieur(p)
	var c := piece(rang)
	if c.is_empty():
		return false
	var d := p - porte(rang)
	if c.has("murs"):
		return _sol_plan(str(interieurs[rang]["plan"]), c, d, marge)
	var demi := Vector2(float(c["largeur"]), float(c["hauteur"])) / 2.0
	# la porte s'ouvre dans le mur de devant
	if absf(d.x) <= float(Donnees.interieurs["porte"]["demi_largeur"]) - marge and d.y <= 2.0 and d.y > -demi.y:
		return true
	var u := absf(d.x) / maxf(1.0, demi.x - marge)
	var v := absf(d.y + demi.y) / maxf(1.0, demi.y - marge)
	var n := float(c.get("exposant", 0))
	return maxf(u, v) <= 1.0 if n <= 0.0 else pow(u, n) + pow(v, n) <= 1.0


## Morceau de carte où sont des pièces : rien au sol (scripts/piece.gd les dessine), et leur porte.
func _morceau_interieur(cx: int, cy: int) -> Dictionary:
	var c: Dictionary = Donnees.interieurs
	var cote := n_morceau + 3
	var ter := PackedByteArray()
	ter.resize(cote * cote)
	ter.fill(index_terrain[c["terrain_sol"]])
	var eau := PackedByteArray()
	eau.resize(cote * cote)
	var biomes: Array = []
	biomes.resize(cote * cote)
	biomes.fill(str(c["biome"]))
	var res: Array = []
	var rang := cx / int(c["pas_morceaux"])
	if cy == int(c["rang_morceau"]) and posmod(cx, int(c["pas_morceaux"])) == 0 and rang >= 0:
		if not en_relief or rang >= interieurs.size() or int(interieurs[rang].get("etage", 0)) == 0:
			res.append({"id": str(c["porte"]["objet"]), "pos": porte(rang) + Vector2(0, 5), "cle": "porte%d" % rang})
	_passages_du_plan(Rect2(Vector2(cx, cy) * n_morceau * case_u, Vector2.ONE * n_morceau * case_u), res)
	return {"cx": cx, "cy": cy, "i0": cx * n_morceau - 1, "j0": cy * n_morceau - 1, "cote": cote, "terrains": ter,
		"eau": eau, "rive": eau, "biomes": biomes, "objets": res, "niveau": _au_sec(cote * cote)}


## Ce qu'on touche dans un étage : monter, descendre, l'ascenseur, et l'endroit où l'on se sert du bâtiment.
func _passages_du_plan(ou: Rect2, res: Array) -> void:
	if not en_relief:
		return
	var rang := rang_interieur(ou.get_center())
	var c := plan(rang)
	if c.is_empty():
		return
	var o := porte(rang)
	var l := []
	if c.has("escalier"):
		var e: Array = c["escalier"]
		var x := float(Donnees.plans_interieurs["cage"][0]) / 4.0
		if int(e[2]) == 1:
			l.append(["escalier_monter", Vector2(e[0] - x, e[1] + 8.0)])
		if int(e[3]) == 1:
			l.append(["escalier_descendre", Vector2(e[0] + x, e[1] + 8.0)])
	if c.has("ascenseur"):
		l.append(["ascenseur", Vector2(c["ascenseur"][0], c["ascenseur"][1] - 6.0)])
	for p in c.get("postes", []):
		l.append(["poste_interieur", Vector2(p[0], p[1])])
	for k in l.size():
		if ou.has_point(o + l[k][1]):
			res.append({"id": l[k][0], "pos": o + l[k][1], "cle": "etage%d:%d" % [rang, k]})


func _au_sec(taille: int) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	r.resize(taille)
	r.fill(-1.0)
	return r


## Rang de la grotte dont le réseau est autour de la case de colonne i (sous terre), sinon -1.
func rang_grotte(p: Vector2) -> int:
	return _rang_colonne(roundi(p.x / case_u)) if sous_terre(p) else -1


func _rang_colonne(i: int) -> int:
	var pas := int(Donnees.grottes.get("pas_morceaux", 8))
	var t: Array = Donnees.grottes.get("taille_morceaux", [4, 3])
	var marge := (pas - int(t[0])) * n_morceau / 2       # la roche entre deux grottes va à la plus proche
	return clampi(floori(float(i + marge) / (pas * n_morceau)), 0, maxi(0, grottes.size() - 1)) if not grottes.is_empty() else -1


## Ce qu'est le sommet (i, j) du sous-sol : GenerateurGrotte.SOL, ROCHE ou EAU.
func creux(i: int, j: int) -> int:
	var g := galerie(_rang_colonne(i))
	return g.a(i - g.origine.x, j - g.origine.y) if g != null else GenerateurGrotte.ROCHE


func _sommet_sous_terre(i: int, j: int) -> Array:
	var cg: Dictionary = Donnees.grottes
	var b: String = cg.get("biome", "grotte")
	match creux(i, j):
		GenerateurGrotte.SOL:
			return [index_terrain[cg.get("terrain_sol", "sol_grotte")], b, ""]
		GenerateurGrotte.EAU:
			return [index_terrain[cg.get("terrain_eau", "eau")], b, "douce"]
	return [index_terrain[cg.get("terrain_roche", "roche_grotte")], b, ""]


func _morceau_sous_terre(cx: int, cy: int) -> Dictionary:
	var n := n_morceau
	var i0 := cx * n - 1
	var j0 := cy * n - 1
	var cote := n + 3
	var ter := PackedByteArray()
	ter.resize(cote * cote)
	var eau := PackedByteArray()
	eau.resize(cote * cote)
	var rive := PackedByteArray()
	rive.resize(cote * cote)
	var biomes: Array = []
	biomes.resize(cote * cote)
	var res: Array = []
	var cg_roche: String = Donnees.grottes.get("terrain_roche", "roche_grotte")
	var pe := int(Donnees.grottes.get("reflets_par_cases", 8))
	for dj in cote:
		for di in cote:
			var s := _sommet_sous_terre(i0 + di, j0 + dj)
			var k := dj * cote + di
			ter[k] = s[0]
			biomes[k] = s[1]
			eau[k] = CODES_EAU[s[2]]
			if eau[k] != 0 and di >= 1 and dj >= 1 and di <= n and dj <= n and posmod(hash([graine, "reflet", i0 + di, j0 + dj]), pe) == 0:
				res.append({"id": "_reflet", "pos": Vector2(i0 + di, j0 + dj) * case_u, "cle": ""})
	# les nappes d'eau : à mi-chemin du sol, et jusque sous la roche quand elles la touchent
	var niveaux := _au_sec(cote * cote)
	var fonds := PackedFloat32Array()
	fonds.resize(cote * cote)
	var roche: int = index_terrain[cg_roche]
	for k in cote * cote:
		if eau[k] != 0:
			niveaux[k] = 1.0
			fonds[k] = 0.45
		elif ter[k] == roche:
			for d in [-1, 1, -cote, cote]:
				if k + d >= 0 and k + d < cote * cote and eau[k + d] != 0:
					niveaux[k] = 0.6
	var g := galerie(_rang_colonne(cx * n + n / 2))
	if g != null:
		for o in g.objets:
			if floori(o["pos"].x / (case_u * n)) == cx and floori(o["pos"].y / (case_u * n)) == cy:
				res.append(o)
	return {"cx": cx, "cy": cy, "i0": i0, "j0": j0, "cote": cote, "terrains": ter, "eau": eau,
		"rive": rive, "biomes": biomes, "objets": res, "niveau": niveaux, "fond": fonds, "lit": _lit(ter, eau, biomes, cote)}


## Ce poisson est-il dans l'eau de tout son corps (mêmes points que objet_carte.dans_l_eau_entier) ? La rive
## arrondie peut rogner la case d'un sommet dont un coin est à terre.
func _tient_dans_l_eau(o: Dictionary, niveaux: PackedFloat32Array, i0: int, j0: int, cote: int) -> bool:
	var t := FabriqueSprites.taille(Donnees.objets[o["id"]]["sprite"])
	for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0, -1), Vector2.ZERO]:
		var q: Vector2 = (o["pos"] + c * t) / case_u - Vector2(i0, j0)
		var k := floori(q.y) * cote + floori(q.x)
		var u := q.x - floorf(q.x)
		if lerpf(lerpf(niveaux[k], niveaux[k + 1], u), lerpf(niveaux[k + cote], niveaux[k + cote + 1], u), q.y - floorf(q.y)) <= 0.0:
			return false
	return true


## Terrain sous l'eau du bord : celui de la rive voisine se prolonge d'un sommet dans l'eau, pour que la
## rive passe où elle veut entre les sommets (assets/shaders/eau.gdshader). Loin du bord, l'eau elle-même.
func _lit(ter: PackedByteArray, eau: PackedByteArray, biomes: Array, cote: int) -> PackedByteArray:
	var res := ter.duplicate()
	for dj in range(1, cote - 1):
		for di in range(1, cote - 1):
			var k := dj * cote + di
			if eau[k] == 0:
				continue
			var t := 255
			for d in [-1, 1, -cote, cote, -cote - 1, -cote + 1, cote - 1, cote + 1]:
				var v: int = k + d
				if eau[v] != 0 or terrains[ter[v]].has("parois"):
					continue
				var tv: int = ter[v]
				if biomes[v] != "montagne" and not sous_terre_biome(biomes[v]):
					tv = index_terrain[conf["cote"]["terrain"] if eau[k] == 2 or biomes[v] == conf["cote"]["id"] else biome_def(biomes[v]).get("rive", "sable")]
				t = mini(t, tv)
			if t != 255:
				res[k] = t
	return res


func sous_terre_biome(b: String) -> bool:
	return b == str(Donnees.grottes.get("biome", "grotte"))


func _b(nom: String, x: float, y: float) -> float:
	return _bruits[nom].get_noise_2d(x, y)


## Rangée de la planche de tuiles du terrain t pour la case (i, j). Par défaut, la case de la
## texture périodique 4 x 4 (periodique). Terrain « variantes »: "wang" (sols PixelLab) : la rangée est
## le code de Wang des quatre coins de la case (bit 1 haut gauche, 2 haut droit, 4 bas gauche, 8 bas
## droit), chaque sommet tiré de la graine (part_wang de sommets « variés ») : les 16 tuiles se
## raccordent toujours et le sol ne se répète jamais en motif.
func variante_sol(t: int, i: int, j: int, periodique: int) -> int:
	var d: Dictionary = terrains[t]
	if d.get("variantes", "") != "wang":
		return periodique
	var seuil := int(float(d.get("part_wang", 0.5)) * 1000.0)
	var code := 0
	var k := 0
	for dj in 2:
		for di in 2:
			if posmod(hash([graine, t, i + di, j + dj]), 1000) < seuil:
				code |= 1 << k
			k += 1
	return code


## Code de Wang (0-15) d'une case pour une planche PixelLab qui n'est pas celle d'un terrain (nappes) :
## chaque sommet tiré de la graine et de la clé, « varié » avec la probabilité part ; les cases
## voisines partagent leurs sommets, donc leurs tuiles se raccordent.
func code_wang(cle, i: int, j: int, part: float = 0.5) -> int:
	var seuil := int(part * 1000.0)
	var code := 0
	var k := 0
	for dj in 2:
		for di in 2:
			if posmod(hash([graine, "wang", cle, i + di, j + dj]), 1000) < seuil:
				code |= 1 << k
			k += 1
	return code


## Biome et terrain « bruts » d'un sommet (sans les berges). Renvoie [rang du terrain, biome, eau].
## eau : "" (terre), "douce" (lac), "riviere" (petite rivière que l'on passe à gué), "fleuve"
## (grand fleuve, infranchissable à pied) ou "mer".
func sommet_brut(i: int, j: int) -> Array:
	niveau = -1.0
	fond = 0.0
	if j >= _j_interieurs:
		return [index_terrain[Donnees.interieurs["terrain_sol"]], str(Donnees.interieurs["biome"]), ""]
	if j >= _j_sous_terre:
		return _sommet_sous_terre(i, j)
	var x := i * case_u
	var y := j * case_u
	var bconf: Dictionary = conf["bruits"]
	var alt: Dictionary = conf["altitudes"]
	var m := _b("melange", x, y) * _amplitude
	# l'altitude est étirée (le bruit fractal reste le plus souvent entre -0,6 et 0,6)
	var a := _meler(_b("altitude", x, y) * float(conf["altitudes"].get("etirement", 1.3)), m)
	_rivage(x, y, a)
	if a < float(alt["mer_profonde"]):
		return [index_terrain["eau_profonde"], "mer", "mer"]
	if a < float(alt["mer"]):
		return [index_terrain["eau"], "mer", "mer"]
	var r: Dictionary = bconf["riviere"]
	if reseau:
		if _cours.x > 0.0:
			if _cours.y >= float(conf["rivieres"]["fleuve_au_dela"]):
				return [index_terrain["eau_profonde" if _cours.x > _cours.y * 0.55 else "eau"], "fleuve", "fleuve"]
			return [index_terrain["eau"], "riviere", "riviere"]
	elif a < float(r["altitude_max"]):
		# la rivière s'élargit en descendant vers la mer, et selon son débit (bruit lent) : en
		# plaine basse, elle devient un grand fleuve qu'on ne passe pas à pied
		var bas := clampf((float(r["altitude_max"]) - a) / (float(r["altitude_max"]) - float(alt["mer"])), 0.0, 1.0)
		var debit := clampf(_b("debit", x, y) * 1.6 * 0.5 + 0.5, 0.0, 1.0)
		var largeur := lerpf(float(r["largeur"]), float(r.get("largeur_max", r["largeur"])), bas * debit)
		var v := absf(_b("riviere", x, y))
		if v < largeur:
			if largeur >= float(r.get("fleuve_au_dela", 1e9)):
				# grand fleuve : chenal profond au milieu
				var t := "eau_profonde" if v < largeur * 0.45 else "eau"
				return [index_terrain[t], "fleuve", "fleuve"]
			return [index_terrain["eau"], "riviere", "riviere"]
	if a < float(alt["collines"]) and cases_de_lac(x, y, a) > 0.0:
		return [index_terrain["eau"], "lac", "douce"]
	var mo: Dictionary = conf["montagne"]
	if a > float(alt["neige"]):
		return [index_terrain[mo["neige"]], "montagne", ""]
	if a > float(alt["montagne"]):
		return [index_terrain[mo["terrain"]], "montagne", ""]
	if not _plage.is_empty() and a < float(alt["mer"]) + float(_plage["jusqu_a"]) and au_large(x, y).z > -largeur_plage(x, y):
		return [index_terrain[conf["cote"]["terrain"]], conf["cote"]["id"], ""]
	var t := _temperature(x, y, a, m)
	var h := _b("humidite", x, y) * 1.8 + m
	var biome: Dictionary = biome_climat(t, h)
	if a > float(alt["collines"]) and biome["id"] in ["plaine", "foret"]:
		return [index_terrain[biome["terrain"]], conf["collines"]["id"], ""]
	return [index_terrain[biome["terrain"]], biome["id"], ""]


## L'altitude que dessinent les rives et les biomes : le relief, brouillé par « melange ». Près de la mer le brouillage
## s'efface (mondes à plages) : la côte devient une ligne douce, que les vagues peuvent suivre.
func _meler(a: float, m: float) -> float:
	if _plage.is_empty():
		return a + m * 0.5
	var c: Array = _plage["calme"]
	return a + m * 0.5 * smoothstep(float(c[0]), float(c[1]), absf(a - float(conf["altitudes"]["mer"])))


## Vers le large : (x, y), la direction de la pleine mer, et z, à combien de cases on est de la ligne d'eau
## (positif en mer, négatif sur terre). Sûr tout près du rivage, approché plus loin.
func au_large(x: float, y: float) -> Vector3:
	var e := float(conf["altitudes"].get("etirement", 1.3))
	var pas := case_u * 2.0
	var g := Vector2(_b("altitude", x - pas, y) - _b("altitude", x + pas, y), _b("altitude", x, y - pas) - _b("altitude", x, y + pas)) * e / 4.0
	var l := maxf(g.length(), 0.0012)
	g /= l
	return Vector3(g.x, g.y, (float(conf["altitudes"]["mer"]) - _b("altitude", x, y) * e) / l)


## À combien de cases on est dans un lac (négatif : à terre), a étant l'altitude que dessinent les rives. Aucun ne
## naît sur la plage : il s'arrête derrière elle (« lac_cases »), sinon son lit creusait un trou à sec dans le sable.
func cases_de_lac(x: float, y: float, a: float) -> float:
	var c: Dictionary = conf["rivage"]
	var n := minf((_b("lac", x, y) - float(conf["bruits"]["lac"]["seuil"])) / float(c["pente_lac"]), (float(conf["altitudes"]["collines"]) - a) / float(c["pente_mer"]))
	if n > -10.0 and not _plage.is_empty():
		n = minf(n, -au_large(x, y).z - largeur_plage(x, y) - float(_plage["lac_cases"]))
	return n


## Largeur de la plage en ce point de la côte, en cases (generation.json « plage »).
func largeur_plage(x: float, y: float) -> float:
	var l: Array = _plage["largeur_cases"]
	var s: Array = _plage["seuils"]
	return lerpf(float(l[0]), float(l[1]), smoothstep(float(s[0]), float(s[1]), _bruit_plage.get_noise_2d(x, y))) \
		+ _b("melange", x, y) * float(_plage["bord_cases"])


## Forêt et prairie ne se mélangent pas (generation.json « milieux », Axel, 01/01 : « des biomes forêt avec
## uniquement des trucs qu'il y a dans la forêt et des biomes plaine sans arbre »). Le milieu d'un sommet est son
## biome ; des collines, on sépare celles où la forêt monte de celles où l'herbe continue (« selon_terrain »).
func milieu_de(s: Array) -> String:
	var t: Dictionary = _milieux.get("selon_terrain", {}).get(s[1], {})
	return str(t.get(terrains[s[0]]["id"], s[1])) if not t.is_empty() else str(s[1])


## Le milieu (i, j) et, s'il le faut, sa nuance : « lisiere » pour une prairie qui touche la forêt, « coeur_foret »
## pour une forêt loin de toute prairie. Les règles de peuplement à « milieux » s'en servent.
func _nuances(milieu: String, i: int, j: int) -> Array:
	var res := [milieu]
	for nom in _milieux.get("nuances", {}):
		var n: Dictionary = _milieux["nuances"][nom]
		if not (milieu in n["de"]):
			continue
		var d := int(n["cases"])
		var touche := false
		for e in [Vector2i(d, 0), Vector2i(-d, 0), Vector2i(0, d), Vector2i(0, -d)]:
			if milieu_de(sommet_brut(i + e.x, j + e.y)) in n["pres_de"]:
				touche = true
				break
		if touche != bool(n.get("loin", false)):
			res.append(nom)
	return res


## Ce que ce milieu n'accepte pas : une catégorie (arbres en plaine) ou une espèce (fleur des champs en forêt).
static func banni(milieu: String, def: Dictionary) -> bool:
	var m: Dictionary = Donnees.carte.get("milieux", {}).get("sans", {}).get(milieu, {})
	return not m.is_empty() and (def.get("categorie", "") in m.get("categories", []) or def.get("espece", def.get("id", "")) in m.get("especes", []))


## Niveau de l'eau en un sommet d'altitude a : positif dans l'eau, négatif sur la terre, d'environ une
## unité par case. Entre deux sommets, la rive passe où il s'annule : elle suit la courbe des bruits au
## lieu des marches de la grille (critique du 24/12). Mêmes seuils que sommet_brut, donc même signe.
func _rivage(x: float, y: float, a: float) -> void:
	var c: Dictionary = conf["rivage"]
	var alt: Dictionary = conf["altitudes"]
	var mer := float(alt["mer"])
	niveau = (mer - a) / float(c["pente_mer"])
	fond = clampf((mer - a) / (mer - float(alt["mer_profonde"])), 0.0, 1.0)
	var r: Dictionary = conf["bruits"]["riviere"]
	var haut := float(r["altitude_max"])
	var large := mer - 2.0 * float(c["pente_mer"])       # au-delà, la mer est pleine : inutile de chercher une embouchure
	if reseau:
		_cours = reseau.lire(x, y) if a > large else Vector2(-9.0, 0.0)
		niveau = maxf(niveau, _cours.x)
		fond = maxf(fond, clampf(_cours.x / float(conf["rivieres"]["largeur"][1]), 0.0, 1.0))
	elif a > large and a < haut + 0.1:
		var bas := clampf((haut - a) / (haut - mer), 0.0, 1.0)
		var debit := clampf(_b("debit", x, y) * 1.6 * 0.5 + 0.5, 0.0, 1.0)
		var largeur := lerpf(float(r["largeur"]), float(r.get("largeur_max", r["largeur"])), bas * debit)
		var v := absf(_b("riviere", x, y))
		niveau = maxf(niveau, minf((largeur - v) / float(c["pente_riviere"]), (haut - a) / float(c["pente_mer"])))
		fond = maxf(fond, clampf((largeur - v) / float(r.get("largeur_max", largeur)), 0.0, 1.0))
	var collines := float(alt["collines"])
	if a > large and a < collines + 0.1:
		var l := cases_de_lac(x, y, a)
		niveau = maxf(niveau, l)
		fond = maxf(fond, clampf(l * float(c["pente_lac"]) / float(c["creux_lac"]), 0.0, 1.0))
	niveau = clampf(niveau, 0.06, 2.0) if niveau > 0.0 else clampf(niveau, -2.0, -0.06)


## Température d'un sommet, celle qui choisit le biome (même calcul que sommet_brut).
func temperature(i: int, j: int) -> float:
	var x := i * case_u
	var y := j * case_u
	var m := _b("melange", x, y) * _amplitude
	var a := _meler(_b("altitude", x, y) * float(conf["altitudes"].get("etirement", 1.3)), m)
	return _temperature(x, y, a, m)


func _temperature(x: float, y: float, a: float, m: float) -> float:
	var t := _temperature_brute(x, y, a, m)
	# au pied des montagnes, il ne fait jamais chaud : le désert laisse la place à la savane, puis à la
	# prairie ou à la forêt, avant les premiers sapins
	if not _ceinture.is_empty() and t > float(_ceinture["paliers"][0][1]) + m:
		t = minf(t, _plafond(_loin_du_froid(x / case_u, y / case_u)) + m)
	return t


func _temperature_brute(x: float, y: float, a: float, m: float) -> float:
	return _b("temperature", x, y) * 1.8 + m - maxf(0.0, a) * 0.6   # il fait plus froid en altitude


## Le sommet (i, j) est-il dans un pays chaud, sans compter la fraîcheur des montagnes ? Sa montagne
## porte alors des pins et des cèdres plutôt que des sapins (generation.json « montagne_chaude »).
func pays_chaud(i: int, j: int) -> bool:
	return not _ceinture.is_empty() and _temperature_brute(i * case_u, j * case_u, altitude(i, j), 0.0) \
		> float(conf.get("montagne_chaude", {}).get("temperature_min", 9.0))


## Température la plus haute permise à d cases d'une montagne (generation.json « ceinture_froide »,
## « paliers » : [distance en cases, température]).
func _plafond(d: float) -> float:
	var p: Array = _ceinture["paliers"]
	for k in range(1, p.size()):
		if d < float(p[k][0]):
			return remap(d, float(p[k - 1][0]), float(p[k][0]), float(p[k - 1][1]), float(p[k][1]))
	return INF


var _hauts: Dictionary = {}          # nœud de la grille lâche -> en montagne ?
var _anneaux: Array[Vector2i] = []
var _loins: Dictionary = {}          # nœud de la grille lâche -> distance à la montagne (en cases)


## Distance (en cases) à la montagne la plus proche, lue sur une grille lâche de pas_cases et
## interpolée ; plafonnée au dernier palier.
func _loin_du_froid(i: float, j: float) -> float:
	var pas := float(_ceinture["pas_cases"])
	var u := i / pas
	var v := j / pas
	var a := floori(u)
	var b := floori(v)
	return lerpf(lerpf(_loin_noeud(a, b), _loin_noeud(a + 1, b), u - a),
		lerpf(_loin_noeud(a, b + 1), _loin_noeud(a + 1, b + 1), u - a), v - b)


func _loin_noeud(a: int, b: int) -> float:
	var cle := Vector2i(a, b)
	if _loins.has(cle):
		return _loins[cle]
	var pas := float(_ceinture["pas_cases"])
	var portee := float(_ceinture["paliers"][-1][0])
	if _anneaux.is_empty():
		# les nœuds à portée, du plus proche au plus lointain : le premier en montagne donne la distance
		var r := ceili(portee / pas)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if dx * dx + dy * dy < r * r:
					_anneaux.append(Vector2i(dx, dy))
		_anneaux.sort_custom(func(p, q): return p.length_squared() < q.length_squared())
	var d := portee
	for o in _anneaux:
		var c := cle + o
		if _hauts[c] if _hauts.has(c) else _haut(c):
			d = o.length() * pas
			break
	_loins[cle] = d
	return d


func _haut(c: Vector2i) -> bool:
	if not _hauts.has(c):
		var pas := int(_ceinture["pas_cases"])
		# un peu sous le seuil : un petit sommet peut tomber entre deux nœuds
		_hauts[c] = altitude(c.x * pas, c.y * pas) > float(conf["altitudes"]["montagne"]) - float(_ceinture.get("marge", 0.0))
	return _hauts[c]


## Humidité d'un sommet, celle qui choisit le biome (même calcul que sommet_brut).
func humidite(i: int, j: int) -> float:
	var x := i * case_u
	var y := j * case_u
	return _b("humidite", x, y) * 1.8 + _b("melange", x, y) * _amplitude


func biome_climat(t: float, h: float) -> Dictionary:
	if not _ceinture.is_empty():       # un cœur de désert très chaud reste un désert
		t = clampf(t, -1.0, 1.0)
		h = clampf(h, -1.0, 1.0)
	for b in _climats:
		if t >= float(b["temperature"][0]) and t <= float(b["temperature"][1]) \
				and h >= float(b["humidite"][0]) and h <= float(b["humidite"][1]):
			return b
	return _climats[-1]


func biome_def(id: String) -> Dictionary:
	for b in conf["biomes"]:
		if b["id"] == id:
			return b
	if id == conf["montagne"]["id"]:
		return conf["montagne"]
	return conf["collines"]


## Génère un morceau de carte (cx, cy) : terrains des sommets (avec une marge d'un sommet), biomes,
## berges, et la liste des objets à poser. Le résultat ne dépend que de la graine et de (cx, cy).
func morceau(cx: int, cy: int) -> Dictionary:
	# un autre morceau est peut-être à demi calculé (carte._calculer) : ses bêtes déjà posées sont mises de côté
	var betes := _betes_posees
	_betes_posees = []
	var d: Dictionary = Souffle.d_une_traite(morceau_etale.bind(cx, cy))
	_betes_posees = betes
	return d


## Le même, dont le calcul peut se partager entre plusieurs images (scripts/souffle.gd).
func morceau_etale(cx: int, cy: int) -> Dictionary:
	var n := n_morceau
	if cy * n >= _j_interieurs:
		return _morceau_interieur(cx, cy)
	if cy * n >= _j_sous_terre:
		return _morceau_sous_terre(cx, cy)
	var i0 := cx * n - 1
	var j0 := cy * n - 1
	var cote := n + 3          # sommets de i0 à i0 + n + 2
	var ter := PackedByteArray()
	ter.resize(cote * cote)
	var eau := PackedByteArray()     # 0 terre, 1 lac, 2 mer, 3 rivière (gué)
	eau.resize(cote * cote)
	var niveaux := PackedFloat32Array()
	niveaux.resize(cote * cote)
	var fonds := PackedFloat32Array()
	fonds.resize(cote * cote)
	var biomes: Array = []
	biomes.resize(cote * cote)
	var pays: Array = biomes if _milieux.is_empty() else biomes.duplicate()     # le biome, collines boisées ou nues à part
	if reseau:
		await reseau.preparer(Rect2(i0 * case_u, j0 * case_u, cote * case_u, cote * case_u))
	for dj in cote:
		if Souffle.trop():
			await Souffle.pause()
		for di in cote:
			var s := sommet_brut(i0 + di, j0 + dj)
			var k := dj * cote + di
			ter[k] = s[0]
			biomes[k] = s[1]
			eau[k] = CODES_EAU[s[2]]
			niveaux[k] = niveau
			if not _milieux.is_empty():
				pays[k] = milieu_de(s)
			fonds[k] = fond
	# berges : un sommet de terre voisin de l'eau prend le terrain de rive de son biome (sable sur
	# la côte et dans les pays secs, boue ailleurs)
	var rive := PackedByteArray()
	rive.resize(cote * cote)
	for dj in range(1, cote - 1):
		for di in range(1, cote - 1):
			var k := dj * cote + di
			if eau[k] != 0:
				continue
			var mer := false
			var douce := false
			for d in [-1, 1, -cote, cote, -cote - 1, -cote + 1, cote - 1, cote + 1]:
				if eau[k + d] == 2:
					mer = true
				elif eau[k + d] != 0:
					douce = true
			if mer or douce:
				rive[k] = 2 if mer else 1
				var bd := biome_def(biomes[k])
				var id_rive: String = conf["cote"]["terrain"] if mer else bd.get("rive", "sable")
				if biomes[k] != "montagne":
					ter[k] = index_terrain[id_rive]
				if mer and biomes[k] != "montagne":
					biomes[k] = conf["cote"]["id"]
					pays[k] = biomes[k]
	var objets: Array = await _peupler(cx, cy, i0, j0, cote, ter, eau, rive, biomes, pays)
	objets = objets.filter(func(o): return not Donnees.objets.get(o["id"], {}).has("aquatique") or _tient_dans_l_eau(o, niveaux, i0, j0, cote))
	if monts and en_relief:                 # rien ne pousse sur une paroi : ce qui y tombait se retrouve à son pied
		for o in objets:
			o["pos"] = monts.au_pied(o["pos"])
			for k in 3:                        # la carte arrondit la place : au ras du bord, l'arrondi la remettait dans la paroi
				if not monts.paroi(o["pos"].round()):
					break
				o["pos"] = monts.au_pied(o["pos"].round())
		await _tombes_de_la_falaise(cx, cy, i0, j0, cote, biomes, objets)
	return {"cx": cx, "cy": cy, "i0": i0, "j0": j0, "cote": cote, "terrains": ter, "eau": eau,
		"rive": rive, "biomes": biomes, "objets": objets,
		"niveau": niveaux, "fond": fonds, "lit": _lit(ter, eau, biomes, cote)}


## Au pied des falaises, les blocs et les pierres qui s'en sont détachés, de la roche du pays (« relief » « tombes »).
func _tombes_de_la_falaise(cx: int, cy: int, i0: int, j0: int, cote: int, biomes: Array, objets: Array) -> void:
	var l: Dictionary = conf["relief"]["tombes"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, "tombes", cx, cy])
	for dj in range(1, cote - 2, 2):
		if Souffle.trop():
			await Souffle.pause()
		for di in range(1, cote - 2, 2):
			var p := Vector2(i0 + di + rng.randf() * 2.0, j0 + dj + rng.randf() * 2.0) * case_u
			var chance := rng.randf()
			var v := monts.lire(p.x, p.y)
			if v.z < 0.3 or v.y > 0.5 or chance > v.z * float(l["chance"]):
				continue
			var ids: Array = l["roches"].get(socle_a(i0 + di, j0 + dj, biomes[dj * cote + di]), [])
			if ids.is_empty() or objets.any(func(o): return o["pos"].distance_squared_to(p) < 400.0):
				continue
			objets.append({"id": ids[rng.randi() % ids.size()], "pos": p.round(), "cle": "tombe:%d:%d" % [i0 + di, j0 + dj]})


# ------------------------------------------------------------------ peuplement
var _regles_cache: Array = []


## Règles de data/peuplement/ applicables à la carte (objets exclus retirés).
func regles() -> Array:
	if not _regles_cache.is_empty():
		return _regles_cache
	var p: Dictionary = conf.get("peuplement", {})
	var exclus: Array = p.get("exclus", [])
	var exclus_actions: Array = p.get("exclus_actions", [])
	var exclus_plans: Array = p.get("exclus_plans", [])
	var exclus_cat: Array = p.get("exclus_categories", [])
	var predateurs: bool = conf.get("predateurs", {}).get("actif", false)
	for r in Donnees.peuplement:
		if int(r.get("depuis_version", 1)) > Etat.version_monde:
			continue
		var de_predateurs := false
		for o in r.get("objets", []):
			if Donnees.objets.get(o.get("id", ""), {}).get("comportement", {}).has("predateur"):
				de_predateurs = true
		if de_predateurs and not predateurs:
			continue
		var objets := []
		for o in r.get("objets", []):
			var def: Dictionary = Donnees.objets.get(o.get("id", ""), {})
			if def.is_empty() or o["id"] in exclus or def.get("action", "") in exclus_actions \
					or def.get("plan", "") in exclus_plans \
					or def.get("categorie", "") in exclus_cat:
				continue
			objets.append(o)
		if not objets.is_empty():
			var r2: Dictionary = r.duplicate()
			r2["objets"] = objets
			r2["predateurs"] = de_predateurs
			r2["_rang"] = _regles_cache.size()     # clé du cache d'objets_permis
			_regles_cache.append(r2)
	return _regles_cache


var _permis_cache := {}


## Objets d'une règle qui poussent vraiment dans le biome de la zone : une plante, un arbre ou un
## rocher qui déclare ses « biomes » n'est posé que dans l'un d'eux (une règle commune à la forêt et
## au désert ne met pas de chêne dans le sable). generation.json « vegetation_biomes » dit quels
## biomes de la bibliothèque valent pour un biome de la carte, « vegetation_en_plus » et
## « vegetation_exclus » ajoutent ou retirent des espèces ; près de l'eau (règle « berge ») les
## plantes de rivière s'ajoutent.
##
## Géologie (generation.json « geologie_carte ») : chaque province a un socle (calcaire, granite,
## grès, basalte) tiré de la graine parmi ceux de son biome ; une roche d'une famille n'est posée
## que sur son socle (pas de granite au milieu de la craie), et le silex au sol ne se trouve que là
## où le socle en contient (craie, calcaire) ou parmi les galets des plages.
func objets_permis(r: Dictionary, biome: String, socle := "", chaud := false, marquees := 0, milieu := "") -> Array:
	var berge: bool = r.get("type", "sol") == "berge"
	var cle := "%d|%s|%s|%s|%d|%s" % [int(r.get("_rang", -1)), biome, socle, chaud, marquees, milieu]
	if _permis_cache.has(cle):
		return _permis_cache[cle]
	var vb: Dictionary = conf.get("vegetation_biomes", {})
	var permis: Array = vb.get(biome, [biome]).duplicate()
	if berge:
		permis.append("riviere")
	var en_plus: Array = conf.get("vegetation_en_plus", {}).get(biome, [])
	var exclus: Array = conf.get("vegetation_exclus", {}).get(biome, [])
	if chaud:
		exclus = exclus + conf["montagne_chaude"]["exclus"]
	for k in _marquees.size():
		if marquees & (1 << k):
			exclus = exclus + _marquees[k]["especes"]
	var geo: Dictionary = conf.get("geologie_carte", {})
	var familles: Dictionary = geo.get("roches", {})
	var silex: Dictionary = geo.get("silex", {})
	var res := []
	for o in r["objets"]:
		var def: Dictionary = Donnees.objets.get(o["id"], {})
		var espece: String = def.get("espece", o["id"])
		if espece in exclus or milieu != "" and banni(milieu, def):
			continue
		if socle != "":
			var hors_socle := false
			for f in familles:
				if espece in familles[f] and f != socle:
					hors_socle = true
			if espece in silex.get("especes", []) and not (socle in silex.get("socles", [])) \
					and not (r.get("type", "sol") in silex.get("types_regle", [])):
				hors_socle = true
			if hors_socle:
				continue
		if espece in en_plus:
			res.append(o)
			continue
		var bs: Array = def.get("biomes", [])
		if bs.is_empty():
			res.append(o)
			continue
		for b in bs:
			if b in permis:
				res.append(o)
				break
	_permis_cache[cle] = res
	return res


## Règles de « climat_des_plantes » dont les espèces n'ont pas leur place au sommet (i, j) : un bit par règle.
func plantes_deplacees(i: int, j: int) -> int:
	if _marquees.is_empty():
		return 0
	var t := _temperature(i * case_u, j * case_u, altitude(i, j), 0.0)
	var res := 0
	for k in _marquees.size():
		var r: Dictionary = _marquees[k]
		if t < float(r.get("min", -INF)) or t > float(r.get("max", INF)) \
				or Vector2(i, j).distance_to(depart / case_u) < float(r.get("loin_du_depart_cases", 0)):
			res |= 1 << k
	return res


## Socle rocheux de la province qui contient la case (i, j), pour le biome b : tiré de la graine
## parmi les socles permis du biome (poids), le même pour toute la province ; la province du
## départ a le socle « depart » (du silex à portée de main). "" si le biome n'en déclare pas.
func socle_a(i: int, j: int, b: String) -> String:
	var geo: Dictionary = conf.get("geologie_carte", {})
	var poids: Dictionary = geo.get("par_biome", {}).get(b, {})
	if poids.is_empty():
		return ""
	var t := float(geo.get("province_cases", 48))
	var pi := int(floor(i / t))
	var pj := int(floor(j / t))
	var d := Vector2i(int(floor(depart.x / case_u / t)), int(floor(depart.y / case_u / t)))
	if Vector2i(pi, pj) == d and geo.has("depart"):
		return geo["depart"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, "socle", pi, pj])
	var total := 0.0
	for k in poids:
		total += float(poids[k])
	var x := rng.randf() * total
	for k in poids:
		x -= float(poids[k])
		if x <= 0.0:
			return k
	return poids.keys()[-1]


func _tirer(rng: RandomNumberGenerator, objets: Array) -> String:
	var total := 0.0
	for o in objets:
		total += float(o.get("poids", 1.0))
	var t := rng.randf() * total
	for o in objets:
		t -= float(o.get("poids", 1.0))
		if t <= 0.0:
			return o["id"]
	return objets[-1]["id"]


## Une espèce voisine partage la règle d'une autre (objet « cousin » : le mouflon, une harde de bouquetins sur
## deux ; la pyrite, un rognon de silex sur quatre, n étant alors son rang). On la choisit après coup, sans aucun tirage : ni le nombre, ni la place, ni la clé de rien ne change
## dans un monde déjà joué.
func _cousin(id: String, cx: int, cy: int, n := -1) -> String:
	var c: Dictionary = Donnees.objets[id].get("cousin", {})
	if c.is_empty() or posmod(hash([graine, "cousin", id, cx, cy] + ([n] if n >= 0 else [])), 1000) >= 1000.0 * float(c["part"]):
		return id
	return str(c["id"])


func _peupler(cx: int, cy: int, i0: int, j0: int, cote: int, ter: PackedByteArray, eau: PackedByteArray,
		rive: PackedByteArray, biomes: Array, pays: Array) -> Array:
	var p: Dictionary = conf.get("peuplement", {})
	var z := int(p.get("zone_cases", 6))
	var mult := float(p.get("multiplicateur", 1.0))
	var ecart := float(p.get("ecart_min", 10))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, "carte", cx, cy])
	_betes_posees.clear()      # un calcul abandonné en route a pu en laisser
	var res: Array = []
	var poses: Array = []      # positions déjà prises
	var grands: Array = []     # [position, rayon] des grands éléments (arbres, gros rochers)
	var eg: Dictionary = p.get("ecart_grands", {})
	var larg_min := float(eg.get("largeur_min", 1e9))
	var f_grand := float(eg.get("facteur", 0.5))
	var n := n_morceau
	# prédateurs : rares, un au plus par territoire (data/carte/generation.json « predateurs »)
	var conf_pr: Dictionary = conf.get("predateurs", {})
	var predateur_permis := not conf_pr.is_empty() and morceau_elu(conf_pr, cx, cy)
	# autour de la grotte de départ, on garde de la place pour bâtir
	var au_depart := ((Vector2(cx, cy) + Vector2(0.5, 0.5)) * n).distance_to(depart / case_u)
	for zj in range(0, n, z):
		for zi in range(0, n, z):
			if Souffle.trop():
				await Souffle.pause()
			# biome de la zone : celui de son sommet central
			var kc := (1 + zj + z / 2) * cote + (1 + zi + z / 2)
			var biome_zone: String = biomes[kc]
			var chaud_zone := biome_zone in ["montagne", "collines"] and pays_chaud(i0 + 1 + zi + z / 2, j0 + 1 + zj + z / 2)
			var socle_zone := socle_a(i0 + 1 + zi + z / 2, j0 + 1 + zj + z / 2, biome_zone)
			var marquees := plantes_deplacees(i0 + 1 + zi + z / 2, j0 + 1 + zj + z / 2)
			var pays_zone: String = pays[kc]
			var nuances: Array = [] if _milieux.is_empty() else _nuances(pays_zone, i0 + 1 + zi + z / 2, j0 + 1 + zj + z / 2)
			for r in regles():
				if Souffle.trop():
					await Souffle.pause()
				if r.has("milieux"):
					if not r["milieux"].any(func(x): return x in nuances):
						continue
				elif not (biome_zone in r.get("biomes", [])):
					continue
				if r.has("loin_du_depart_cases") and au_depart < float(r["loin_du_depart_cases"]):
					continue
				if r.has("nappe") and not _dans_la_nappe(r["nappe"], i0 + 1 + zi + z / 2, j0 + 1 + zj + z / 2):
					continue
				var type: String = r.get("type", "sol")
				if type in ["crete", "falaise"] and biome_zone != "montagne" and biome_zone != "collines":
					continue
				if rng.randf() > float(r.get("chance", 1.0)) * mult:
					continue
				var permis := objets_permis(r, biome_zone, socle_zone, chaud_zone, marquees, "" if _milieux.is_empty() else pays_zone)
				if permis.is_empty():
					continue
				if r.get("predateurs", false) and not predateur_permis:
					continue
				var g: Array = r.get("grappe", [1, 1])
				var nb := rng.randi_range(int(g[0]), int(g[1]))
				for _q in nb:
					# une case de la zone, au hasard, qui convient à la règle
					for _essai in 6:
						var di := zi + rng.randi_range(0, z - 1)
						var dj := zj + rng.randi_range(0, z - 1)
						var k := (1 + dj) * cote + (1 + di)
						if eau[k] != 0 or pays[k] != pays_zone and biomes[k] != conf["cote"]["id"]:
							continue
						if (type == "berge") != (rive[k] != 0):
							continue
						if r.has("de_l_eau_cases"):      # sur la plage, à telle distance de la mer
							var loin := -au_large((i0 + 1 + di) * case_u, (j0 + 1 + dj) * case_u).z
							if loin < float(r["de_l_eau_cases"][0]) or loin > float(r["de_l_eau_cases"][1]):
								continue
						var pos := Vector2((i0 + 1 + di) * case_u + rng.randf_range(2.0, case_u - 2.0),
							(j0 + 1 + dj) * case_u + rng.randf_range(2.0, case_u - 2.0))
						var libre := true
						# (mondes récents : l'écart se juge plus bas, l'herbe n'empêche pas un arbre)
						if _ceinture.is_empty():
							for q in poses:
								if q.distance_to(pos) < ecart:
									libre = false
									break
						if not libre:
							continue
						if r.get("predateurs", false) and pos.distance_to(depart) < float(conf_pr.get("distance_depart_min_px", 0)):
							break
						var id := _tirer(rng, permis)
						if r.get("predateurs", false):
							predateur_permis = false      # un seul par territoire
						if Donnees.objets[id].has("comportement") and not Donnees.objets[id].get("comportement", {}).has("voler"):
							var betes: Array = await _placer_betes(id, pos, rng, res, cx, cy, biome_zone)
							if betes.is_empty():
								break
							var vrai := _cousin(id, cx, cy)
							for b in betes:
								b["id"] = vrai
								poses.append(b["pos"])
							res.append_array(betes)
							break
						if not _ceinture.is_empty():
							var rang := _plan_de(id)
							for q in res:
								if q["pos"].distance_to(pos) < ecart and _plan_de(q["id"]) == rang:
									libre = false
									break
							if not libre:
								continue
						# « largeur » : celle de l'ancien dessin, quand un nouveau l'a remplacé (assets_plantes_ancien_monde.py)
						var larg := float(Donnees.objets[id].get("largeur", Donnees.objets[id].get("sprite", {}).get("cadre", [0, 0])[0]))
						if larg >= larg_min:
							var r_g := larg * f_grand
							for q in grands:
								if q[0].distance_to(pos) < maxf(r_g, q[1]):
									libre = false
									break
							if not libre:
								continue
							grands.append([pos, r_g])
						poses.append(pos)
						res.append({"id": _cousin(id, cx, cy, res.size()) if Donnees.objets[id].has("cousin") else id, "pos": pos, "cle": "%d:%d:%d" % [cx, cy, res.size()]})
						break
	_betes_posees.clear()
	await _ordonner_plans(cx, cy, i0, j0, cote, eau, pays, res)
	_espacer(cx, cy, res)
	_feuilles_au_pied(cx, cy, i0, j0, cote, eau, res)
	for g in conf.get("rencontres", {}).get("groupes", []):
		if not sert(g):
			continue
		if Souffle.trop():
			await Souffle.pause()
		if Souffle.actif:       # la recherche du territoire, longue la première fois, se partage aussi
			var t := Vector2i(floori(float(cx) / maxi(1, int(g.get("territoire_morceaux", 8)))), floori(float(cy) / maxi(1, int(g.get("territoire_morceaux", 8)))))
			if g.has("sur_riviere"):
				await _chercher_morceau_de_riviere(g, t.x, t.y)
			elif g.get("chercher_biome", false):
				await _chercher_morceau_de_biome(g, t.x, t.y)
		_placer_rencontre(g, cx, cy, i0, j0, cote, eau, biomes, res)
	if Souffle.trop():
		await Souffle.pause()
	_peupler_eaux(cx, cy, i0, j0, cote, eau, biomes, rng, res)
	# éclats de lumière sur l'eau
	var pe := int(conf.get("reflets", {}).get("par_cases", 10))
	for dj in n:
		for di in n:
			var k := (1 + dj) * cote + (1 + di)
			if eau[k] != 0 and rng.randi() % pe == 0:
				res.append({"id": "_reflet", "pos": Vector2((i0 + 1 + di) * case_u + rng.randf_range(0, case_u),
					(j0 + 1 + dj) * case_u + rng.randf_range(0, case_u)), "cle": ""})
	if Souffle.actif and conf.has("tanieres"):
		var nt := int(conf["tanieres"].get("territoire_morceaux", 4))
		await _chercher_morceau_de_biome(conf["tanieres"], floori(float(cx) / nt), floori(float(cy) / nt))
	_tanieres(cx, cy, i0, j0, cote, eau, biomes, res)
	return res


var _nappes: Dictionary = {}


## Une règle à « nappe » (data/peuplement/vivant.json) ne joue que par îlots : là où un bruit tiré de la graine est haut.
func _dans_la_nappe(c: Dictionary, i: int, j: int) -> bool:
	var nom := str(c["bruit"])
	if not _nappes.has(nom):
		var b := FastNoiseLite.new()
		b.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		b.seed = hash([graine, "nappe", nom]) & 0x7fffffff
		b.frequency = 1.0
		b.fractal_type = FastNoiseLite.FRACTAL_NONE
		_nappes[nom] = b
	return _nappes[nom].get_noise_2d(i / float(c["long_m"]), j / float(c["long_m"])) > float(c["seuil"])


## Ce qui doit rester rare (generation.json « rares » : les ossements, critique du 24/12) : un morceau de
## carte sur « un_morceau_sur » en porte, un seul au plus. Retiré après coup : rien d'autre ne bouge.
func _espacer(cx: int, cy: int, res: Array) -> void:
	for cat in conf.get("rares", {}):
		var r = conf["rares"][cat]
		if not r is Dictionary:
			continue
		var reste := 1 if posmod(hash([graine, "rare", cat, cx, cy]), int(r.get("un_morceau_sur", 1))) == 0 else 0
		for k in range(res.size() - 1, -1, -1):
			if Donnees.objets.get(res[k]["id"], {}).get("categorie", "") != cat:
				continue
			if reste > 0:
				reste -= 1
			else:
				res.remove_at(k)


# ------------------------------------------------------------------ premier et second plan
enum {HERBE, PLANTE, TRONC, PIERRE, AU_SOL, BETE}
var _plans_ids: Dictionary = {}


## Place d'un objet dans l'ordre des plans (generation.json « plans »).
func _plan_de(id: String) -> int:
	if _plans_ids.has(id):
		return _plans_ids[id]
	var c: Dictionary = conf.get("plans", {})
	var def: Dictionary = Donnees.objets.get(id, {})
	var cat := str(def.get("categorie", ""))
	var p := HERBE
	if def.has("comportement") or def.has("aquatique") or def.is_empty():
		p = BETE
	elif def.get("action", "") == "miner" or cat in c.get("pierres", []):
		p = PIERRE
	elif id in c.get("au_sol", []):
		p = AU_SOL
	elif cat in c.get("troncs", []):
		p = TRONC
	elif cat in c.get("plantes", []):
		p = PLANTE
	_plans_ids[id] = p
	return p


## Boîte visible de l'objet posé en p (data/carte/emprises.json, sinon le cadre de son sprite).
func boite(id: String, p: Vector2) -> Rect2:
	var e: Array = Donnees.emprises.get(id, [])
	if e.is_empty():
		var c: Array = Donnees.objets.get(id, {}).get("sprite", {}).get("cadre", [8, 8])
		return Rect2(p.x - float(c[0]) / 2.0, p.y - float(c[1]), float(c[0]), float(c[1]))
	return Rect2(p.x + float(e[0]), p.y + float(e[1]), float(e[2]) - float(e[0]), float(e[3]) - float(e[1]))


## Ce qui touche le sol : le pied d'un tronc ou d'un buisson, le bas d'une pierre.
func base_au_sol(id: String, p: Vector2) -> Rect2:
	var c: Dictionary = conf["plans"]
	var b := boite(id, p)
	if _plan_de(id) == PIERRE:
		var h := b.size.y * float(c["profondeur"])
		return Rect2(b.position.x, b.end.y - h, b.size.x, h)
	var e: Array = Donnees.emprises.get(id, [])
	var l := (float(e[5]) - float(e[4]) if not e.is_empty() else b.size.x * 0.4) * float(c["base_arbre"])
	return Rect2(p.x - l / 2.0, p.y - l * 0.35, l, l * 0.35)


## Une pierre posée en p passe-t-elle par-dessus la plante q (dont le pied est plus haut sur la carte) ?
func pierre_sur_plante(id: String, p: Vector2, q: Dictionary) -> bool:
	if q["pos"].y > p.y:
		return false
	var a := boite(id, p)
	var b := boite(q["id"], q["pos"])
	return a.intersection(b).get_area() > float(conf["plans"]["couvre_max"]) * minf(a.get_area(), b.get_area())


## Deux gros éléments (troncs, pierres) sont-ils encastrés l'un dans l'autre ?
func encastres(a: Dictionary, b: Dictionary) -> bool:
	return base_au_sol(a["id"], a["pos"]).intersects(base_au_sol(b["id"], b["pos"]))


## Range le décor du morceau par plans : troncs et gros rochers côte à côte et non l'un dans l'autre,
## pierres derrière les arbres et les buissons, petits objets à ramasser devant. On déplace au plus
## court, sans changer de biome ni toucher l'eau ; rien n'est retiré, sauf une pierre sans aucune place.
func _ordonner_plans(cx: int, cy: int, i0: int, j0: int, cote: int, eau: PackedByteArray, biomes: Array, res: Array) -> void:
	var c: Dictionary = conf.get("plans", {})
	if c.is_empty() or conf.get("_sans_rangement", false):
		return
	var cote_u := n_morceau * case_u
	var zone := Rect2(cx * cote_u, cy * cote_u, cote_u, cote_u)
	var par_plan := {HERBE: [], PLANTE: [], TRONC: [], PIERRE: [], AU_SOL: [], BETE: []}
	for o in res:
		par_plan[_plan_de(o["id"])].append(o)
	var portee := float(c["portee_px"])
	var couvre := float(c["couvre_max"])
	var cache := float(c["cache_max"])
	var bord := float(c["bord_px"])
	# boîtes calculées une fois : les essais ne font que les décaler
	var bases: Array[Rect2] = []            # au sol : troncs, puis pierres déjà rangées
	for o in par_plan[TRONC]:
		if Souffle.trop():
			await Souffle.pause()
		var b0 := base_au_sol(o["id"], Vector2.ZERO)
		o["pos"] = _glisser(o, portee * 0.5, zone, i0, j0, cote, eau, biomes, func(p: Vector2) -> bool:
			var b := Rect2(b0.position + p, b0.size)
			if b.position.x < zone.position.x or b.end.x > zone.end.x or b.position.y < zone.position.y:
				return false
			for q in bases:
				if b.intersects(q):
					return false
			return true)[0]
		bases.append(Rect2(b0.position + o["pos"], b0.size))
	var plantes: Array = []                 # [boîte, pied, est un buisson, base]
	for o in par_plan[TRONC] + par_plan[PLANTE]:
		plantes.append([boite(o["id"], o["pos"]), o["pos"].y, _plan_de(o["id"]) == PLANTE, base_au_sol(o["id"], o["pos"])])
	var retires_ici: Array = []
	var rangees: Array[Rect2] = []          # boîtes des pierres rangées
	for o in par_plan[PIERRE]:
		if Souffle.trop():
			await Souffle.pause()
		var v0 := boite(o["id"], Vector2.ZERO)
		var b0 := base_au_sol(o["id"], Vector2.ZERO)
		var aire := v0.get_area()
		var champ := Rect2(v0.position + o["pos"], v0.size).grow(portee)
		var proches := plantes.filter(func(q): return champ.intersects(q[0]))
		var voisins := bases.filter(func(q): return champ.intersects(q))
		var g := _glisser(o, portee, zone, i0, j0, cote, eau, biomes, func(p: Vector2) -> bool:
			var v := Rect2(v0.position + p, v0.size)
			if v.position.x < zone.position.x + bord or v.end.x > zone.end.x - bord or v.position.y < zone.position.y:
				return false
			var b := Rect2(b0.position + p, b0.size)
			for q in voisins:
				if b.intersects(q):
					return false
			for q in proches:
				if q[1] > p.y and not q[2]:
					continue
				var commun: float = v.intersection(q[0]).get_area()
				if commun > 0.0 and commun > (couvre * minf(aire, q[0].get_area()) if q[1] <= p.y else cache * aire):
					return false
			return true)
		if g[1]:
			o["pos"] = g[0]
			bases.append(Rect2(b0.position + g[0], b0.size))
			rangees.append(Rect2(v0.position + g[0], v0.size))
		else:
			retires_ici.append(o)
	for o in par_plan[AU_SOL]:
		if Souffle.trop():
			await Souffle.pause()
		var v0 := boite(o["id"], Vector2.ZERO)
		var champ := Rect2(v0.position + o["pos"], v0.size).grow(portee * 0.6)
		# sous la ramure, oui ; ni dans le tronc, ni derrière un buisson ou une pierre
		var genes: Array = rangees.filter(func(q): return champ.intersects(q))
		for q in plantes:
			if champ.intersects(q[0]):
				genes.append(q[0] if q[2] else q[3])
		o["pos"] = _glisser(o, portee * 0.6, zone, i0, j0, cote, eau, biomes, func(p: Vector2) -> bool:
			var v := Rect2(v0.position + p, v0.size)
			for q in genes:
				if v.intersection(q).get_area() > 0.25 * v.get_area():
					return false
			return true)[0]
	for o in retires_ici:
		res.erase(o)
	# une bête ne naît pas dans une pierre ou un tronc qu'on vient de ranger là
	if not _milieux.is_empty():
		var faune: Dictionary = conf.get("faune", {})
		for o in par_plan[BETE]:
			if not Donnees.objets.get(o["id"], {}).has("comportement") or Donnees.objets[o["id"]].has("aquatique"):
				continue
			var p0: Vector2 = o["pos"]
			var en_harde: bool = Donnees.objets[o["id"]]["comportement"].has("troupeau")
			var rayon := int(faune.get("rayon_troupeau_cases", 10) if en_harde else faune.get("rayon_seul_cases", 5))
			for loin_px in [portee, portee * 3.0]:      # au milieu d'un chaos de rochers, il faut chercher plus loin
				var genes: Array = bases.filter(func(q): return q.grow(loin_px + 6.0).has_point(o["pos"])).map(func(q): return q.grow_side(SIDE_BOTTOM, q.size.x * 0.35).grow(6.0))      # en 3D, une pierre déborde devant son pied
				o["pos"] = _glisser(o, loin_px, zone, i0, j0, cote, eau, biomes, func(p: Vector2) -> bool:
					return not genes.any(func(q): return q.has_point(p)) and (p == p0 or not o.has("biome") \
						or part_du_biome(p, o["biome"], rayon) >= float(faune.get("part_min", 0.8))))[0]
				if not genes.any(func(q): return q.has_point(o["pos"])):
					break


## La place libre la plus proche de l'objet o (à portee au plus), jugée par convient : [position,
## trouvée]. Mêmes biome et terre ferme qu'au départ ; sa place d'origine si rien ne convient.
func _glisser(o: Dictionary, portee: float, zone: Rect2, i0: int, j0: int, cote: int, eau: PackedByteArray,
		biomes: Array, convient: Callable) -> Array:
	var p0: Vector2 = o["pos"]
	if convient.call(p0):
		return [p0, true]
	var k0 := (floori(p0.y / case_u) - j0) * cote + floori(p0.x / case_u) - i0
	var tour := float(posmod(hash([graine, o["cle"]]), 628)) / 100.0
	var r := 8.0
	while r <= portee:
		var nb := 8 if r < 24.0 else 12
		for a in nb:
			var p := (p0 + Vector2.from_angle(tour + TAU * a / nb) * r).round()
			if not zone.has_point(p):
				continue
			var k := (floori(p.y / case_u) - j0) * cote + floori(p.x / case_u) - i0
			if biomes[k] != biomes[k0] or eau[k] + eau[k + 1] + eau[k + cote] + eau[k + cote + 1] != 0:
				continue
			if convient.call(p):
				return [p, true]
		r += 8.0 if r < 32.0 else 12.0
	return [p0, false]


## Tas de feuilles au pied des arbres feuillus (generation.json « feuilles_au_pied ») : chacun de
## l'essence de son arbre. Hasard et clés à part, pour ne rien déplacer d'autre dans le monde.
func _feuilles_au_pied(cx: int, cy: int, i0: int, j0: int, cote: int, eau: PackedByteArray, res: Array) -> void:
	var f: Dictionary = conf.get("feuilles_au_pied", {})
	var par_espece: Dictionary = f.get("par_espece", {})
	if par_espece.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, "feuilles_au_pied", cx, cy])
	var lat: Array = f.get("cote_px", [10, 28])
	var dev: Array = f.get("devant_px", [2, 16])
	var ecart := float(f.get("ecart_px", 16))
	var tas: Array = []
	for r in res:
		var id: String = par_espece.get(Donnees.objets.get(r["id"], {}).get("espece", ""), "")
		if id == "" or rng.randf() > float(f.get("chance", 0.4)):
			continue
		for _essai in 4:
			var signe := -1.0 if rng.randf() < 0.5 else 1.0
			var pos: Vector2 = r["pos"] + Vector2(signe * rng.randf_range(float(lat[0]), float(lat[1])),
				rng.randf_range(float(dev[0]), float(dev[1])))
			var di := int(floor(pos.x / case_u)) - i0
			var dj := int(floor(pos.y / case_u)) - j0
			# dans le morceau, les quatre sommets de la case au sec
			if di < 1 or dj < 1 or di > n_morceau or dj > n_morceau:
				continue
			var k := dj * cote + di
			if eau[k] != 0 or eau[k + 1] != 0 or eau[k + cote] != 0 or eau[k + cote + 1] != 0:
				continue
			var libre := true
			for q in res + tas:
				if q["pos"].distance_to(pos) < ecart and q != r:
					libre = false
					break
			if libre:
				tas.append({"id": id, "pos": pos, "cle": "%d:%d:f%d" % [cx, cy, tas.size()]})
				break
	res.append_array(tas)


# ------------------------------------------------------------------ faune
var _betes_posees: Array = []   # [id, position] des bêtes posées dans ce morceau


## Part de terre du biome b autour de p (rayon en cases), par échantillons tous les 2 cases.
func part_du_biome(p: Vector2, b: String, rayon: int) -> float:
	var i0 := roundi(p.x / case_u)
	var j0 := roundi(p.y / case_u)
	var dans := 0
	var total := 0
	for dj in range(-rayon, rayon + 1, 2):
		for di in range(-rayon, rayon + 1, 2):
			if di * di + dj * dj > rayon * rayon:
				continue
			total += 1
			var s := sommet_brut(i0 + di, j0 + dj)
			if s[2] == "" and s[1] == b:
				dans += 1
	return float(dans) / maxf(1.0, float(total))


## Une bête seule ou un troupeau entier, posés autour de p, ou [] si le biome est trop petit, ou
## si une autre bête solitaire de la même espèce vit trop près.
func _placer_betes(id: String, p: Vector2, rng: RandomNumberGenerator, deja: Array, cx: int, cy: int, biome_regle := "") -> Array:
	var f: Dictionary = conf.get("faune", {})
	var c: Dictionary = Donnees.objets[id].get("comportement", {})
	var s := sommet_brut(roundi(p.x / case_u), roundi(p.y / case_u))
	if s[2] != "":
		return []
	var biome: String = s[1]
	# une bête ne vit que dans un biome où sa règle la met (le sommet le plus proche peut être d'un
	# autre biome que la zone)
	if biome_regle != "" and biome != biome_regle:
		return []
	var tr: Dictionary = c.get("troupeau", {})
	if not tr.is_empty():                  # demandé d'abord : compter le biome autour coûte bien plus cher
		# troupeau : une seule harde de cette espèce par territoire de n x n morceaux, dans le morceau
		# que la graine choisit
		var n_t := maxi(1, int(f.get("territoire_troupeau_morceaux", 2)))
		var choisi := posmod(hash([graine, id, floori(float(cx) / n_t), floori(float(cy) / n_t)]), n_t * n_t)
		if choisi != posmod(cx, n_t) + n_t * posmod(cy, n_t):
			return []
	var rayon := int(f.get("rayon_troupeau_cases", 10)) if not tr.is_empty() else int(f.get("rayon_seul_cases", 5))
	if part_du_biome(p, biome, rayon) < float(f.get("part_min", 0.8)):
		return []
	if tr.is_empty():
		var ecart := float(f.get("ecart_solitaires_px", 140))
		for b in _betes_posees:
			if b[0] == id and b[1].distance_to(p) < ecart:
				return []
		_betes_posees.append([id, p])
		return [{"id": id, "pos": p, "cle": "%d:%d:%d" % [cx, cy, deja.size()], "biome": biome}]
	for b in _betes_posees:
		if b[0] == id:
			return []
	_betes_posees.append([id, p])
	var g: Array = tr.get("taille", [3, 6])
	var n := rng.randi_range(int(g[0]), int(g[1]))
	var ecart_t := float(tr.get("ecart_px", 18))
	var cle_t := "t%d:%d:%s" % [cx, cy, id]
	var res := []
	for k in n:
		if Souffle.trop():                 # toute une harde d'un coup figeait l'image
			await Souffle.pause()
		for _essai in 8:
			var q := p + Vector2(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.6)) * ecart_t * sqrt(float(n))
			var sq := sommet_brut(roundi(q.x / case_u), roundi(q.y / case_u))
			if sq[2] != "" or sq[1] != biome or part_du_biome(q, biome, rayon) < float(f.get("part_min", 0.8)):
				continue
			res.append({"id": id, "pos": q, "cle": "%d:%d:%d" % [cx, cy, deja.size() + res.size()],
				"biome": biome, "troupeau": cle_t})
			break
	return res


## Une bête à tanière (l'ours) vit toujours dans une vraie grotte où l'on entre (Axel, 23/12 : « la
## tanière de l'ours est forcément dans une grotte ») : celle du pays s'il y en a une dans le morceau,
## sinon la sienne ; sans place pour elle, la bête n'est pas là.
func _tanieres(cx: int, cy: int, i0: int, j0: int, cote: int, eau: PackedByteArray, biomes: Array, res: Array) -> void:
	var c: Dictionary = conf.get("tanieres", {})
	if c.is_empty():
		return
	var especes: Dictionary = c.get("par_espece", {})
	for g in res.filter(func(o): return o["id"] == c["objet"]):
		_habiter(g, c, cx, cy, i0, j0, cote, eau, biomes, res)
	_bete_de_taniere(cx, cy, i0, j0, cote, eau, biomes, res, c)
	for bete in res.filter(func(o): return especes.has(o["id"]) and not o.has("taniere")):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([graine, "taniere", cx, cy, bete["cle"]])
		var p0: Vector2 = bete["pos"]
		var mieux := Vector2(INF, INF)
		var cede: Array = []
		for k in int(c.get("essais", 60)) if bete["biome"] in especes[bete["id"]]["biomes"] else 0:
			var p := (p0 + Vector2.from_angle(rng.randf() * TAU) * float(c.get("portee_px", 130)) * sqrt(float(k) / float(c.get("essais", 60)))).round()
			var v = _place_de_taniere(p, c, cx, cy, i0, j0, cote, eau, biomes, str(bete["biome"]), res)
			if v != null and (mieux.x == INF or v.size() < cede.size()):
				mieux = p
				cede = v
				if cede.is_empty():
					break
		if mieux.x == INF:
			res.erase(bete)
			continue
		var g := {"id": c["objet"], "pos": mieux, "cle": "%s:taniere" % bete["cle"], "emprise": _emprise_taniere(mieux, c)}
		res.append(g)
		_installer(bete, g, cede, c, rng, res, _terre_ferme.bind(cx, cy, i0, j0, cote, eau))


## La grotte du pays g est-elle habitée ? Oui si une bête à tanière rôde dans le morceau, sinon selon
## « part_des_grottes ».
func _habiter(g: Dictionary, c: Dictionary, cx: int, cy: int, i0: int, j0: int, cote: int, eau: PackedByteArray, biomes: Array, res: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, "habitee", cx, cy, g["cle"]])
	var p: Vector2 = g["pos"]
	var biome := str(biomes[(floori(p.y / case_u) - j0) * cote + floori(p.x / case_u) - i0])
	var permis: Array = c["par_espece"].keys().filter(func(e): return biome in c["par_espece"][e]["biomes"])
	if permis.is_empty() or p.distance_to(depart) < float(conf.get("predateurs", {}).get("distance_depart_min_px", 0)):
		return
	var tire := rng.randf()
	var id: String = permis[rng.randi_range(0, permis.size() - 1)]
	var cede = _place_de_taniere(p, c, cx, cy, i0, j0, cote, eau, biomes, biome, res)
	if cede == null:
		return
	var betes: Array = res.filter(func(o): return Donnees.objets.get(o["id"], {}).get("comportement", {}).has("predateur"))
	for b in betes:
		if b["id"] in permis and not b.has("taniere"):
			_installer(b, g, cede, c, rng, res, _terre_ferme.bind(cx, cy, i0, j0, cote, eau))
			return
	if betes.is_empty() and tire < float(c.get("part_des_grottes", 0.0)):
		var bete := {"id": id, "pos": p, "cle": "%s:bete" % g["cle"], "biome": biome}
		res.append(bete)
		_installer(bete, g, cede, c, rng, res, _terre_ferme.bind(cx, cy, i0, j0, cote, eau))


## La bête prend la grotte g : son seuil, la terre battue et les os devant. cede : ce qui s'efface.
func _installer(bete: Dictionary, g: Dictionary, cede: Array, c: Dictionary, rng: RandomNumberGenerator, res: Array, ferme: Callable) -> void:
	for o in cede:
		res.erase(o)
	var p: Vector2 = g["pos"]
	var emprise := _emprise_taniere(p, c)
	g["habitee"] = bete["id"]
	bete["taniere"] = p + Vector2(0, float(c["seuil_px"]))
	bete["pos"] = bete["taniere"]
	bete["emprise"] = emprise
	bete["chez"] = g["cle"]
	var n := 0
	var posees: Array = []
	for a in c["par_espece"][bete["id"]].get("autour", []):
		for _k in rng.randi_range(int(a["nombre"][0]), int(a["nombre"][1])):
			var q := p + Vector2(rng.randf_range(float(a["x_px"][0]), float(a["x_px"][1])) * (1.0 if n % 2 == 0 else -1.0),
				rng.randf_range(float(a["y_px"][0]), float(a["y_px"][1])))
			if posees.any(func(b): return b.distance_to(q) < float(c.get("ecart_px", 0))):
				continue
			posees.append(q)
			res.append({"id": a["objet"], "pos": q.round(), "cle": "%s:t%d" % [g["cle"], n], "emprise": emprise, "chez": g["cle"]})
			n += 1
	bete["piste"] = []
	var pi: Dictionary = c["par_espece"][bete["id"]].get("piste", {})
	if pi.is_empty():
		return
	# de quelques directions vers le bas et les côtés, celle où la piste va le plus loin
	var longue: Array = []
	var voulus := rng.randi_range(int(pi["nombre"][0]), int(pi["nombre"][1]))
	for _essai in 8:
		var a := rng.randf_range(-0.15, 1.15) * PI
		var q := p + Vector2(0, float(c["seuil_px"])) + Vector2.from_angle(a) * float(pi["depuis_px"])
		var pas: Array = []
		while pas.size() < voulus and ferme.call(q) and not emprise.has_point(q):
			pas.append([q.round(), posmod(roundi(a / (PI / 4.0)), 4)])
			a += rng.randf_range(-1, 1) * float(pi["derive"])
			q += Vector2.from_angle(a) * float(pi["pas_px"])
		if pas.size() > longue.size():
			longue = pas
	for k in longue.size():
		bete["piste"].append(longue[k][0])
		res.append({"id": str(pi["objet"]) % longue[k][1], "pos": longue[k][0], "cle": "%s:p%d" % [g["cle"], k], "emprise": emprise, "chez": g["cle"]})


## Un pas posé en q tient-il sur la terre ferme de ce morceau ?
func _terre_ferme(q: Vector2, cx: int, cy: int, i0: int, j0: int, cote: int, eau: PackedByteArray) -> bool:
	var cote_u := n_morceau * case_u
	if not Rect2(cx * cote_u, cy * cote_u, cote_u, cote_u).grow(-12.0).has_point(q):
		return false
	for d in [Vector2(-16, -12), Vector2(16, -12), Vector2(-16, 12), Vector2(16, 12)]:
		if eau[(roundi((q.y + d.y) / case_u) - j0) * cote + roundi((q.x + d.x) / case_u) - i0] != 0:
			return false
	return true


## Les ours nés du peuplement sont si rares qu'on n'en verrait presque jamais : la graine élit
## aussi un morceau par territoire (« territoire_morceaux », « chance ») où une bête à tanière s'installe,
## si son biome y est et qu'aucun prédateur n'y vit déjà.
func _bete_de_taniere(cx: int, cy: int, i0: int, j0: int, cote: int, eau: PackedByteArray, biomes: Array, res: Array, c: Dictionary) -> void:
	if not morceau_elu(c, cx, cy) or res.any(func(o): return Donnees.objets.get(o["id"], {}).get("comportement", {}).has("predateur")):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, "bete_de_taniere", cx, cy])
	var especes: Array = c["par_espece"].keys()
	var id: String = especes[rng.randi_range(0, especes.size() - 1)]
	var permis: Array = c["par_espece"][id]["biomes"]
	for _essai in 60:
		var di := rng.randi_range(4, n_morceau - 5)
		var dj := rng.randi_range(4, n_morceau - 5)
		var k := (1 + dj) * cote + 1 + di
		var p := Vector2(i0 + 1 + di, j0 + 1 + dj) * case_u
		if eau[k] != 0 or not (biomes[k] in permis) or p.distance_to(depart) < float(conf.get("predateurs", {}).get("distance_depart_min_px", 0)):
			continue
		if part_du_biome(p, biomes[k], int(conf.get("faune", {}).get("rayon_seul_cases", 5))) < float(conf.get("faune", {}).get("part_min", 0.8)):
			continue
		# un ours sans place pour sa grotte ne serait pas posé : on cherche ailleurs dans le morceau
		if _place_de_taniere(p, c, cx, cy, i0, j0, cote, eau, biomes, str(biomes[k]), res) == null:
			continue
		res.append({"id": id, "pos": p, "cle": "%d:%d:bete" % [cx, cy], "biome": biomes[k]})
		return


## Tout ce que prend une tanière posée en p : son dessin et ses abords.
func _emprise_taniere(p: Vector2, c: Dictionary) -> Rect2:
	var l := float(c["largeur_px"])
	return Rect2(p.x - l / 2.0, p.y - float(c["fond_px"]), l, float(c["fond_px"]) + float(c["devant_px"]))


## Ce qui devrait céder la place à une tanière en p ; null si la place ne convient pas (eau, autre
## biome, bord du morceau, ou quelque chose qu'on n'enlève pas : filon, campement, grotte…).
func _place_de_taniere(p: Vector2, c: Dictionary, cx: int, cy: int, i0: int, j0: int, cote: int,
		eau: PackedByteArray, biomes: Array, biome: String, res: Array):
	var r := _emprise_taniere(p, c)
	var cote_u := n_morceau * case_u
	# assez haut dans le morceau pour qu'aucun arbre du morceau d'en dessous ne cache l'entrée
	if not Rect2(cx * cote_u, cy * cote_u, cote_u, cote_u - float(c.get("marge_bas_px", 0)) + float(c["devant_px"])).encloses(r):
		return null
	for j in range(floori(r.position.y / case_u), ceili(r.end.y / case_u) + 1):
		for i in range(floori(r.position.x / case_u), ceili(r.end.x / case_u) + 1):
			var k := (j - j0) * cote + i - i0
			if eau[k] != 0 or biomes[k] != biome:
				return null
	var bouche := Rect2(p.x - float(c["bouche_px"]) / 2.0, p.y - float(c["bouche_haut_px"]), float(c["bouche_px"]), float(c["bouche_haut_px"]) + 14.0)
	var cede: Array = []
	for o in res:
		if o["id"] == "_reflet" or _plan_de(o["id"]) == BETE or (o["id"] == c["objet"] and o["pos"] == p):
			continue
		var gene: bool = r.has_point(o["pos"])
		if not gene and o["pos"].y > p.y:
			gene = boite(o["id"], o["pos"]).intersects(bouche)     # elle cacherait l'entrée
		if not gene:
			continue
		var def: Dictionary = Donnees.objets[o["id"]]
		if not (str(def.get("categorie", "")) in c["cedent"] or o["id"] in c["cedent"]):
			return null
		cede.append(o)
	return cede


# ------------------------------------------------------------------ poissons
## Poissons dans l'eau du morceau, espèces selon le milieu (rivière, lac, marais, mer : listes de
## data/monde/generation.json « poissons », partagées avec la vue de côté). L'eau se lit aux sommets de
## la grille : le poisson naît sur un sommet d'eau entouré d'eau, jamais au milieu d'une case de rive
## (Axel, 22/12 : « il y a un poisson sur ma terre ferme »).
func _peupler_eaux(cx: int, cy: int, i0: int, j0: int, cote: int, eau: PackedByteArray, biomes: Array,
		rng: RandomNumberGenerator, res: Array) -> void:
	var conf_p: Dictionary = conf.get("poissons", {})
	var par := int(conf_p.get("par_cases", 30))
	var milieux: Dictionary = conf_p.get("milieux", {})
	var especes: Dictionary = Donnees.generation.get("poissons", {})
	var n := n_morceau
	for dj in n:
		for di in n:
			var k := (1 + dj) * cote + (1 + di)
			if eau[k] == 0 or rng.randi() % par != 0:
				continue
			if eau[k - 1] == 0 or eau[k + 1] == 0 or eau[k - cote] == 0 or eau[k + cote] == 0:
				continue
			var milieu: String = milieux.get(str(eau[k]), "")
			if eau[k] == 1 and biomes[k] == conf_p.get("marais_si_biome", "marais"):
				milieu = "marais"
			var liste: Array = especes.get(milieu, {}).get("especes", [])
			if liste.is_empty():
				continue
			res.append({"id": _tirer(rng, liste), "pos": Vector2(i0 + 1 + di, j0 + 1 + dj) * case_u,
				"cle": "%d:%d:p%d" % [cx, cy, k]})


# ------------------------------------------------------------------ rencontres rares
## Le morceau élu de son territoire (n x n morceaux) par la graine pour ce groupe, ou faux.
func morceau_elu(g: Dictionary, cx: int, cy: int) -> bool:
	var n_t := maxi(1, int(g.get("territoire_morceaux", 8)))
	var tx := floori(float(cx) / n_t)
	var ty := floori(float(cy) / n_t)
	if g.has("sur_riviere"):
		return _morceau_de_riviere(g, tx, ty) == Vector2i(cx, cy)
	if g.get("chercher_biome", false):
		return _morceau_de_biome(g, tx, ty) == Vector2i(cx, cy)
	var choisi := posmod(hash([graine, g["id"], tx, ty]), n_t * n_t)
	if choisi != posmod(cx, n_t) + n_t * posmod(cy, n_t):
		return false
	var dmin := int(g.get("distance_depart_min_morceaux", 0))
	if absi(cx) < dmin and absi(cy) < dmin:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, g["id"], "chance", tx, ty])
	return rng.randf() < float(g.get("chance", 1.0))


var _rivieres_elues: Dictionary = {}   # [groupe, territoire] -> morceau élu (ou NUL)
var _biomes_elus: Dictionary = {}      # [groupe, territoire] -> morceau élu (ou NUL)


## Morceau élu pour une rencontre « chercher_biome » (filons des passages d'âge, 21/12 : un filon
## tiré au hasard tombait souvent hors des collines et n'était pas posé, la pierre verte restait
## introuvable) : le premier morceau, dans un ordre tiré de la graine, assez loin du départ et dont
## une bonne part de la terre est d'un biome permis. NUL si le territoire n'en a pas (ou si « chance »
## l'écarte). Gardé : on ne sonde qu'une fois par territoire.
func _morceau_de_biome(g: Dictionary, tx: int, ty: int) -> Vector2i:
	return Souffle.d_une_traite(_chercher_morceau_de_biome.bind(g, tx, ty))


## La même recherche, partagée entre les images (scripts/souffle.gd) ; le résultat est gardé.
func _chercher_morceau_de_biome(g: Dictionary, tx: int, ty: int) -> Vector2i:
	var cle := [g["id"], tx, ty]
	if _biomes_elus.has(cle):
		return _biomes_elus[cle]
	var elu := NUL
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, g["id"], "chance", tx, ty])
	if rng.randf() < float(g.get("chance", 1.0)):
		var n_t := maxi(1, int(g.get("territoire_morceaux", 8)))
		var dmin := int(g.get("distance_depart_min_morceaux", 0))
		var ordre: Array = []
		for q in n_t * n_t:
			ordre.append(q)
		rng.seed = hash([graine, g["id"], "biomes", tx, ty])
		for q in range(ordre.size() - 1, 0, -1):
			var r := rng.randi_range(0, q)
			var t = ordre[q]
			ordre[q] = ordre[r]
			ordre[r] = t
		var permis := _pays_de(g)
		var n := n_morceau
		for q in ordre:
			var cx: int = tx * n_t + q % n_t
			var cy: int = ty * n_t + q / n_t
			if absi(cx) < dmin and absi(cy) < dmin:
				continue
			# sondage grossier : au moins un tiers de la terre du morceau dans un biome permis
			var bons := 0
			var total := 0
			if Souffle.trop():
				await Souffle.pause()
			if Souffle.actif:
				await _preparer_rivieres(cx, cy)
			for dj in range(3, n - 10, 4):
				if Souffle.trop():
					await Souffle.pause()
				for di in range(3, n - 3, 4):
					var sb := sommet_brut(cx * n + di, cy * n + dj)
					if sb[2] != "":
						continue
					total += 1
					if sb[1] in permis:
						bons += 1
			if total > 0 and bons * 3 >= total:
				elu = Vector2i(cx, cy)
				break
	_biomes_elus[cle] = elu
	return elu
const NUL := Vector2i(1 << 30, 1 << 30)


## L'exemplaire le plus proche de p d'une rencontre élue par territoire (« chercher_biome » ou
## « sur_riviere » : filons et graviers des passages d'âge), sans charger la carte : {"pos", "cle"},
## ou {} s'il n'y en a pas alentour. exclus : clés d'objets épuisés, à passer. Un filon derrière la mer,
## un lac ou un fleuve passe après ceux que l'on rejoint à pied (détour de penalite_eau par unité d'eau).
func plus_proche(g: Dictionary, p: Vector2, exclus: Dictionary = {}, rayon := 2, penalite_eau := 6.0) -> Dictionary:
	var cote_m := n_morceau * case_u
	var candidats: Array = []
	for t in territoires(g, p, rayon):
		var elu := morceau_du_territoire(g, t)
		if elu == NUL:
			continue
		var c := (Vector2(elu) + Vector2(0.5, 0.5)) * cote_m
		candidats.append([p.distance_to(c) + penalite_eau * _eau_sur_la_ligne(p, c), elu])
	candidats.sort_custom(func(a, b): return a[0] < b[0])
	for c in candidats:
		var m: Vector2i = c[1]
		var debut := "r%d:%d:%s" % [m.x, m.y, g["id"]]
		for o in morceau(m.x, m.y)["objets"]:
			var cle := str(o.get("cle", ""))
			if cle.begins_with(debut) and not exclus.has(cle):
				return {"pos": o["pos"], "cle": cle, "note": c[0]}
	return {}


## Territoires d'un groupe de rencontres autour de p, à « rayon » territoires au plus.
func territoires(g: Dictionary, p: Vector2, rayon: int) -> Array:
	var cote := n_morceau * case_u * maxi(1, int(g.get("territoire_morceaux", 8)))
	var res: Array = []
	for dy in range(-rayon, rayon + 1):
		for dx in range(-rayon, rayon + 1):
			res.append(Vector2i(floori(p.x / cote) + dx, floori(p.y / cote) + dy))
	return res


func morceau_du_territoire(g: Dictionary, t: Vector2i) -> Vector2i:
	return _morceau_de_riviere(g, t.x, t.y) if g.has("sur_riviere") else _morceau_de_biome(g, t.x, t.y)


## Longueur d'eau infranchissable à pied (mer, lac, fleuve) entre a et b, en unités.
func _eau_sur_la_ligne(a: Vector2, b: Vector2) -> float:
	var pas := case_u * 2.0
	var n := maxi(1, ceili(a.distance_to(b) / pas))
	var total := 0.0
	for k in n:
		var q := a.lerp(b, float(k) / n) / case_u
		if sommet_brut(roundi(q.x), roundi(q.y))[2] in ["mer", "douce", "fleuve"]:
			total += pas
	return total


## Altitude d'un sommet, comme sommet_brut la calcule (bruit étiré, mélangé).
func altitude(i: int, j: int) -> float:
	return relief(i * case_u, j * case_u)


func relief(x: float, y: float) -> float:
	return _meler(_b("altitude", x, y) * float(conf["altitudes"].get("etirement", 1.3)), _b("melange", x, y) * _amplitude)


## Une case de berge d'une petite rivière (pas d'un lac, d'un fleuve ni de la mer), en terre d'un
## biome permis et assez haut, au pied des montagnes : là où le torrent dépose ses graviers.
func _berge_de_torrent(i: int, j: int, g: Dictionary) -> bool:
	var sr: Dictionary = g["sur_riviere"]
	var s := sommet_brut(i, j)
	if s[2] != "" or not (s[1] in g.get("biomes", [])):
		return false
	if altitude(i, j) < float(sr.get("altitude_min", 0.0)):
		return false
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if sommet_brut(i + d.x, j + d.y)[2] == "riviere":
			return true
	return false


## Morceau élu pour une rencontre « sur_riviere » dans le territoire (tx, ty) : le premier, dans un
## ordre tiré de la graine, assez loin du départ et traversé par un torrent de montagne. NUL si le
## territoire n'en a aucun. Le résultat est gardé : on ne sonde qu'une fois par territoire.
func _morceau_de_riviere(g: Dictionary, tx: int, ty: int) -> Vector2i:
	return Souffle.d_une_traite(_chercher_morceau_de_riviere.bind(g, tx, ty))


## La même recherche, partagée entre les images (scripts/souffle.gd) ; le résultat est gardé.
func _chercher_morceau_de_riviere(g: Dictionary, tx: int, ty: int) -> Vector2i:
	var cle := [g["id"], tx, ty]
	if _rivieres_elues.has(cle):
		return _rivieres_elues[cle]
	var n_t := maxi(1, int(g.get("territoire_morceaux", 8)))
	var dmin := int(g.get("distance_depart_min_morceaux", 0))
	var ordre: Array = []
	for q in n_t * n_t:
		ordre.append(q)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, g["id"], "rivieres", tx, ty])
	for q in range(ordre.size() - 1, 0, -1):
		var r := rng.randi_range(0, q)
		var t = ordre[q]
		ordre[q] = ordre[r]
		ordre[r] = t
	var elu := NUL
	var alt_min := float(g["sur_riviere"].get("altitude_min", 0.0))
	var alt_riv := float(conf["bruits"]["riviere"]["altitude_max"])
	var n := n_morceau
	for q in ordre:
		var cx: int = tx * n_t + q % n_t
		var cy: int = ty * n_t + q / n_t
		if absi(cx) < dmin and absi(cy) < dmin:
			continue
		# sondage grossier (une case sur deux) : une rivière dans la bonne tranche d'altitude
		var trouve := false
		if Souffle.trop():
			await Souffle.pause()
		if Souffle.actif:
			await _preparer_rivieres(cx, cy)
		for dj in range(3, n - 10, 2):
			if Souffle.trop():
				await Souffle.pause()
			for di in range(3, n - 3, 2):
				var i := cx * n + di
				var j := cy * n + dj
				var a := altitude(i, j)
				if a < alt_min or a > alt_riv:
					continue
				if sommet_brut(i, j)[2] == "riviere":
					trouve = true
					break
			if trouve:
				break
		if not trouve:
			continue
		# puis assez de berge de torrent pour y poser plusieurs bancs
		var nb: Array = g["sur_riviere"].get("nombre", [3, 4])
		if (await _chercher_bancs(g, cx, cy)).size() >= int(nb[0]):
			elu = Vector2i(cx, cy)
			break
	_rivieres_elues[cle] = elu
	return elu


## Positions des bancs de graviers d'un torrent (rencontre « sur_riviere ») dans le morceau
## (cx, cy) : des cases de berge, à la suite le long du courant, espacées d'au moins ecart_px.
func _bancs(g: Dictionary, cx: int, cy: int) -> Array:
	return Souffle.d_une_traite(_chercher_bancs.bind(g, cx, cy))


var _bancs_trouves: Dictionary = {}    # [groupe, morceau] -> positions


## Le réseau des rivières d'un morceau qu'on sonde, avant de le lire : calculé d'un coup, il figeait l'image.
func _preparer_rivieres(cx: int, cy: int) -> void:
	if reseau != null:
		var cote := n_morceau * case_u
		await reseau.preparer(Rect2(cx * cote, cy * cote, cote, cote).grow(case_u * 2.0))


func _chercher_bancs(g: Dictionary, cx: int, cy: int) -> Array:
	var cle := [g["id"], cx, cy]
	if not _bancs_trouves.has(cle):
		_bancs_trouves[cle] = await _sonder_bancs(g, cx, cy)
	return _bancs_trouves[cle]


func _sonder_bancs(g: Dictionary, cx: int, cy: int) -> Array:
	var sr: Dictionary = g["sur_riviere"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, g["id"], cx, cy])
	var n := n_morceau
	var berges: Array = []
	for dj in range(2, n - 8):
		if Souffle.trop():
			await Souffle.pause()
		for di in range(2, n - 2):
			if _berge_de_torrent(cx * n + di, cy * n + dj, g):
				berges.append(Vector2i(di, dj))
	if berges.is_empty():
		return []
	# en partant d'une berge tirée de la graine, les plus proches d'abord : les bancs se suivent
	var nb: Array = sr.get("nombre", [3, 4])
	var voulu := rng.randi_range(int(nb[0]), int(nb[1]))
	var ecart := float(sr.get("ecart_px", 48))
	var depart_b: Vector2i = berges[rng.randi_range(0, berges.size() - 1)]
	berges.sort_custom(func(a, b): return Vector2(a - depart_b).length_squared() < Vector2(b - depart_b).length_squared())
	var poses: Array = []
	for b in berges:
		if poses.size() >= voulu:
			break
		var p := Vector2((cx * n + b.x) * case_u + case_u * 0.5, (cy * n + b.y) * case_u + case_u * 0.5)
		var libre := true
		for q in poses:
			if q.distance_to(p) < ecart:
				libre = false
				break
		if libre:
			poses.append(p)
	return poses


## Pose les bancs de graviers du morceau élu ; les objets du peuplement trop proches leur laissent
## la place.
func _placer_sur_riviere(g: Dictionary, cx: int, cy: int, res: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, g["id"], "objets", cx, cy])
	var objets: Array = g["objets"]
	var deg := float(g.get("degagement_px", 20))
	var k := 0
	for p in _bancs(g, cx, cy):
		for q in range(res.size() - 1, -1, -1):
			if res[q].has("troupeau") or str(res[q]["id"]).begins_with("_"):
				continue
			if res[q]["pos"].distance_to(p) < deg:
				res.remove_at(q)
		res.append({"id": objets[rng.randi_range(0, objets.size() - 1)], "pos": p,
			"cle": "r%d:%d:%s:%d" % [cx, cy, g["id"], k]})
		k += 1


## Une rencontre rare (groupe de nomades, campement abandonné) posée sur une case de terre d'un
## biome permis du morceau élu ; les objets du peuplement trop proches lui laissent la place.
func _placer_rencontre(g: Dictionary, cx: int, cy: int, i0: int, j0: int, cote: int, eau: PackedByteArray,
		biomes: Array, res: Array) -> void:
	if not morceau_elu(g, cx, cy):
		return
	if g.has("sur_riviere"):
		_placer_sur_riviere(g, cx, cy, res)
		return
	if g.has("gisement") and _gisements:
		_placer_gisement(g, cx, cy, i0, j0, cote, eau, biomes, res)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, g["id"], cx, cy])
	var n := n_morceau
	for _essai in 40:
		var di := rng.randi_range(3, n - 4)
		# assez haut dans le morceau pour qu'aucun arbre du morceau d'en dessous ne la cache
		var dj := rng.randi_range(3, n - 11)
		var k := (1 + dj) * cote + (1 + di)
		var b: String = biomes[k]
		if not (b in g.get("biomes", [])):
			continue
		# toute la place autour doit être de la terre ferme
		var sec := true
		for d in [-2, 2, -2 * cote, 2 * cote, -cote - 1, cote + 1]:
			if eau[k + d] != 0:
				sec = false
				break
		if not sec:
			continue
		var p := Vector2((i0 + 1 + di) * case_u + case_u * 0.5, (j0 + 1 + dj) * case_u + case_u * 0.5)
		# la place est dégagée : rien ne pousse dessus, et aucun grand arbre posé devant (plus bas
		# sur la carte) ne la cache sous son feuillage
		var deg := float(g.get("degagement_px", 24))
		var zone := Rect2(p - Vector2(deg, deg), Vector2(deg * 2.0, deg * 1.5))
		for q in range(res.size() - 1, -1, -1):
			if res[q].has("troupeau") or res[q]["id"] == "_reflet":
				continue
			var cadre: Array = Donnees.objets[res[q]["id"]].get("sprite", {}).get("cadre", [8, 8])
			var qp: Vector2 = res[q]["pos"]
			var emprise := Rect2(qp.x - float(cadre[0]) / 2.0, qp.y - float(cadre[1]), float(cadre[0]), float(cadre[1]) + 2.0)
			if emprise.intersects(zone) or qp.distance_to(p) < deg:
				res.remove_at(q)
		if g.has("objets"):
			var objets: Array = g["objets"]
			res.append({"id": objets[rng.randi_range(0, objets.size() - 1)], "pos": p,
				"cle": "r%d:%d:%s" % [cx, cy, g["id"]]})
			return
		var membres: Array = g.get("membres", [])
		var t: Array = g.get("taille", [2, 3])
		var nb := mini(membres.size(), rng.randi_range(int(t[0]), int(t[1])))
		var cle_t := "r%d:%d:%s" % [cx, cy, g["id"]]
		for m in nb:
			var a := TAU * float(m) / float(nb) + rng.randf_range(-0.3, 0.3)
			res.append({"id": membres[m], "pos": p + Vector2(cos(a), sin(a) * 0.6) * 18.0,
				"cle": "%s:%d" % [cle_t, m], "troupeau": cle_t})
		return


## Un groupe « gisement » sans falaise n'existe que dans les mondes dont les minerais sont sous la terre.
func sert(g: Dictionary) -> bool:
	return _gisements or not g.has("gisement") or g.has("objets")


func _pays_de(g: Dictionary) -> Array:
	return g.get("biomes_gisement" if _gisements else "biomes", g.get("biomes", []))


## Un gisement (data/gisements.json) dans le morceau élu : son cœur, où l'on creuse, et les morceaux remontés
## alentour. Le tout tient dans le morceau, avec la fosse une fois finie.
func _placer_gisement(g: Dictionary, cx: int, cy: int, i0: int, j0: int, cote: int, eau: PackedByteArray, biomes: Array, res: Array) -> void:
	var c: Dictionary = Donnees.gisements
	var so: Dictionary = c["sortes"][g["gisement"]]
	var mo: Dictionary = c["morceaux"]
	var permis := _pays_de(g)
	var marge := int(mo["marge_cases"])
	var solides: Dictionary = conf.get("peuplement", {}).get("solides", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, g["id"], cx, cy])
	for essai in 90:
		var di := rng.randi_range(marge, n_morceau - 1 - marge)
		var dj := rng.randi_range(marge, n_morceau - 1 - marge)
		var k := (1 + dj) * cote + (1 + di)
		if not (biomes[k] in permis) or so.has("socle") and socle_a(i0 + 1 + di, j0 + 1 + dj, biomes[k]) != str(so["socle"]):
			continue
		var genre := "galerie" if so.has("galerie") and biomes[k] in c["galerie_dans"] else "fosse"
		# la terre ferme tout autour, moins exigeante quand la place manque
		var loin := (marge - 1 if essai < 60 else 4) if genre == "fosse" else 3
		var sec := true
		for a in 16:
			for part in [0.5, 1.0]:
				var v := Vector2.from_angle(TAU * a / 16.0) * loin * float(part)
				sec = sec and eau[k + roundi(v.y) * cote + roundi(v.x)] == 0
		if not sec:
			continue
		var p := Vector2((i0 + 1 + di) * case_u + case_u * 0.5, (j0 + 1 + dj) * case_u + case_u * 0.5)
		var deg := float(mo["degagement_u"][genre])
		if res.any(func(o): return (Donnees.objets.get(o["id"], {}).has("passage") or str(o.get("cle", "")).begins_with("r%d:%d:" % [cx, cy])) and o["pos"].distance_to(p) < deg + 60.0):
			continue
		var gros := []
		for q in range(res.size() - 1, -1, -1):
			if res[q].has("troupeau") or res[q]["id"] == "_reflet":
				continue
			var d: Dictionary = Donnees.objets[res[q]["id"]]
			var cadre: Array = d.get("sprite", {}).get("cadre", [8, 8])
			if not solides.has(d.get("categorie", "")) and float(cadre[0]) < 40.0 and not d.has("comportement"):
				continue
			# devant la bouche d'une galerie, rien de haut : on la voit de loin
			var e: Vector2 = res[q]["pos"] - p
			if e.length() < deg + float(cadre[0]) * 0.3 or genre == "galerie" and e.y > 0.0 and e.y < 130.0 and absf(e.x) < 40.0:
				res.remove_at(q)
			else:
				gros.append(res[q]["pos"])
		var cle := "r%d:%d:%s" % [cx, cy, g["id"]]
		res.append({"id": so[genre], "pos": p, "cle": cle})
		var nb := rng.randi_range(int(so["morceaux"][0]), int(so["morceaux"][1]))
		var bornes := Rect2(Vector2(cx, cy) * n_morceau * case_u, Vector2.ONE * n_morceau * case_u).grow(-case_u)
		var poses := [p]
		for _e in nb * 12:
			if poses.size() > nb:
				break
			var r := lerpf(float(mo["rayon_u"][0]), float(mo["rayon_u"][1]), pow(rng.randf(), float(mo["serre"])))
			var v := (p + Vector2.from_angle(rng.randf() * TAU) * r).round()
			var kv := (floori(v.y / case_u) - j0) * cote + floori(v.x / case_u) - i0
			if not bornes.has_point(v) or eau[kv] != 0 or eau[kv + 1] != 0 or eau[kv + cote] != 0 or poses.any(func(w): return w.distance_to(v) < float(mo["ecart_u"])) \
					or gros.any(func(w): return w.distance_to(v) < 16.0) or genre == "galerie" and absf(v.x - p.x) < 34.0 and v.y < p.y + 12.0:
				continue
			res.append({"id": so["eclat"], "pos": v, "cle": "m%d:%d:%s:%d" % [cx, cy, g["id"], poses.size()]})
			poses.append(v)
		return
