class_name Atlas
extends RefCounted
## Carte du monde qui se dévoile (demande d'Axel du 21/12) : le personnage choisi découvre les
## cases autour de lui ; ce qu'il a vu reste dessiné sur la carte (terrain et relief de chaque case,
## arbres, monts, dunes et vagues semés dessus), avec les lieux remarquables vus de près, les routes et
## ce que la tribu a bâti. Ce script dit quoi montrer ; scripts/vue_atlas.gd le peint. Réglages : data/carte/atlas.json. La carte est gardée dans la
## sauvegarde de la carte (carte.vers_dict « atlas »).
##
## D'autres systèmes (villages, routes, marchands du monde vivant…) posent leurs propres repères
## par marquer(cle, icone, position) / oublier(cle) : la carte les montre sans rien savoir d'eux.

var carte: Node                     # scripts/carte.gd
var conf: Dictionary
var n := 24                         # cases par côté de morceau
var case_u := 16.0
## morceau -> PackedByteArray de n x n cases (1 = vue)
var vus: Dictionary = {}
## clé d'objet -> {"id", "x", "y"} : lieux remarquables vus (grotte, filon, campement abandonné…)
var lieux: Dictionary = {}
## clé -> {"icone", "x", "y"} : repères posés par d'autres systèmes
var marques: Dictionary = {}
## clé -> {"symbole", "x", "y", "ecran"} : repères posés par le joueur lui-même (demande d'Axel du
## 23/12) ; ecran : montré aussi à l'écran de jeu (scripts/epingles_ecran.gd)
var epingles: Dictionary = {}
## Tous les repères du joueur cachés d'un coup à l'écran de jeu, sans toucher au choix de chacun
var epingles_a_l_ecran := true
var _grandes: Dictionary = {}       # chemin -> dessin de repère deux fois plus grand (téléphone)
var _sols: Dictionary = {}          # morceau -> PackedByteArray (n + 2)² : rang du terrain, marge d'une case
var _images: Dictionary = {}        # morceau -> Image n x n (rang du terrain, lumière du relief, vue)
var _lumieres: Dictionary = {}      # morceau -> PackedByteArray n x n : relief éclairé du nord-ouest
var _semis: Dictionary = {}         # morceau -> symboles semés sur ses cases vues (voir semis)
## clé -> {"points": [x, y, x, y…], "pavee"} : routes du monde vivant déjà vues
var chemins: Dictionary = {}
var _sales: Dictionary = {}         # morceaux dont le dessin est à refaire
var _candidats: Dictionary = {}     # morceau -> [objets du morceau qui sont des lieux à marquer]
var _dernier := Vector2i(1 << 30, 0)
var _eau: Array = []                # rang du terrain -> vrai si c'est de l'eau
const VOISINS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


func _init(c: Node) -> void:
	carte = c
	conf = Donnees.atlas
	n = c.n
	case_u = c.case_u
	for t in c.gen.terrains:
		_eau.append(t.has("eau"))


func case_de(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / case_u), floori(p.y / case_u))


func morceau_de_case(i: int, j: int) -> Vector2i:
	return Vector2i(floori(float(i) / n), floori(float(j) / n))


## La case (i, j) a-t-elle été vue ?
func vu(i: int, j: int) -> bool:
	var m := morceau_de_case(i, j)
	if not vus.has(m):
		return false
	return vus[m][(j - m.y * n) * n + (i - m.x * n)] != 0


func vu_a(p: Vector2) -> bool:
	var c := case_de(p)
	return vu(c.x, c.y)


## Le personnage est en p : les cases à portée de vue se dévoilent (rien à faire s'il n'a pas
## changé de case). Le bord est irrégulier mais fixe : chaque case de la frange a son seuil.
func decouvrir(p: Vector2, force := false) -> void:
	p = carte.position_dehors(p)      # chez soi, on est toujours au même endroit de la carte
	var c := case_de(p)
	if c == _dernier and not force:
		return
	var pres: bool = not force and maxi(absi(c.x - _dernier.x), absi(c.y - _dernier.y)) == 1 and not carte.sous_terre(p)
	_dernier = c
	if carte.sous_terre(p):
		_decouvrir_galerie(c)
		return
	var r := float(conf.get("rayon_vue_cases", 15))
	var fr := float(conf.get("frange_cases", 2.5))
	var rr := int(ceil(r))
	var neufs := {}                  # morceau -> son tableau modifié
	var deja := maxf(0.0, r - fr - 1.5) if pres else 0.0      # d'une case à côté, le cœur du cercle a déjà été vu
	for dj in range(-rr, rr + 1):
		for di in range(-rr, rr + 1):
			var d2 := float(di * di + dj * dj)
			if d2 > r * r or d2 < deja * deja:
				continue
			var i := c.x + di
			var j := c.y + dj
			if d2 > (r - fr) * (r - fr):
				var h := float(posmod(hash([i, j, "atlas"]), 1000)) / 1000.0
				if sqrt(d2) > r - fr * h:
					continue
			var m := morceau_de_case(i, j)
			var b: PackedByteArray
			if neufs.has(m):
				b = neufs[m]
			elif vus.has(m):
				b = vus[m]
			else:
				b = PackedByteArray()
				b.resize(n * n)
			var k := (j - m.y * n) * n + (i - m.x * n)
			if b[k] == 0:
				b[k] = 1
				neufs[m] = b
	_garder(neufs, c)


## Sous terre, on ne voit pas à travers la roche : la vue suit les galeries de case en case, et
## s'arrête à leurs parois (data/carte/grottes.json « carte »).
func _decouvrir_galerie(c: Vector2i) -> void:
	var r := int(Donnees.grottes.get("carte", {}).get("rayon_vue_cases", 9))
	var neufs := {}
	var file: Array = [c]
	var faits := {c: true}
	while not file.is_empty():
		var q: Vector2i = file.pop_front()
		var m := morceau_de_case(q.x, q.y)
		var b: PackedByteArray
		if neufs.has(m):
			b = neufs[m]
		elif vus.has(m):
			b = vus[m]
		else:
			b = PackedByteArray()
			b.resize(n * n)
		var k := (q.y - m.y * n) * n + (q.x - m.x * n)
		if b[k] == 0:
			b[k] = 1
			neufs[m] = b
		if carte.gen.creux(q.x, q.y) == GenerateurGrotte.ROCHE and q != c:
			continue
		for v: Vector2i in VOISINS:
			var s := q + v
			if not faits.has(s) and (s - c).length_squared() <= r * r:
				faits[s] = true
				file.append(s)
	_garder(neufs, c)


## Retient les cases nouvellement vues (morceau -> tableau) et prépare leur dessin.
func _garder(neufs: Dictionary, c: Vector2i) -> void:
	for m in neufs:
		vus[m] = neufs[m]
		_retenir_sol(m)
		# le bord de l'inconnu s'arrondit d'après les cases voisines : leur dessin est à refaire aussi
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if vus.has(m + Vector2i(dx, dy)):
					_sales[m + Vector2i(dx, dy)] = true
	if not neufs.is_empty():
		_noter_lieux(morceau_de_case(c.x, c.y))


## Garde le terrain des cases du morceau m (pris dans le morceau chargé, sinon recalculé de la graine).
func _retenir_sol(m: Vector2i) -> void:
	if _sols.has(m):
		return
	var cote := n + 2
	var s := PackedByteArray()
	s.resize(cote * cote)
	if carte.morceaux.has(m):
		var d: Dictionary = carte.morceaux[m]["donnees"]
		var dc := int(d["cote"])
		var t: PackedByteArray = d["terrains"]
		for dj in cote:
			for di in cote:
				s[dj * cote + di] = t[dj * dc + di]
	else:
		var i0 := m.x * n - 1
		var j0 := m.y * n - 1
		var bruts := []
		for dj in cote:
			for di in cote:
				var v: Array = carte.gen.sommet_brut(i0 + di, j0 + dj)
				bruts.append(v)
				s[dj * cote + di] = v[0]
		_poser_rives(s, bruts, cote)
	_sols[m] = s
	_lumieres[m] = _eclairer(m)


## Les rives d'un morceau recalculé, comme le générateur les pose (generateur_carte.morceau_etale) :
## sans elles, la carte d'une partie rechargée perdait ses plages.
func _poser_rives(s: PackedByteArray, bruts: Array, cote: int) -> void:
	var gen = carte.gen
	for k in s.size():
		if str(bruts[k][2]) != "" or str(bruts[k][1]) == "montagne":
			continue
		var mer := false
		var douce := false
		for dj in range(maxi(0, k / cote - 1), mini(cote, k / cote + 2)):
			for di in range(maxi(0, k % cote - 1), mini(cote, k % cote + 2)):
				var e := str(bruts[dj * cote + di][2])
				mer = mer or e == "mer"
				douce = douce or (e != "" and e != "mer")
		if mer:
			s[k] = gen.index_terrain[gen.conf["cote"]["terrain"]]
		elif douce:
			s[k] = gen.index_terrain[gen.biome_def(str(bruts[k][1])).get("rive", "sable")]


## La lumière du relief, du nord-ouest, case par case (128 : à plat). L'altitude n'est prise qu'une
## case sur trois : le dessin l'adoucit entre deux.
func _eclairer(m: Vector2i) -> PackedByteArray:
	var res := PackedByteArray()
	res.resize(n * n)
	res.fill(128)
	if region(m) >= 0:
		return res
	var pas := 3
	var cote := n / pas + 2
	var h := PackedFloat32Array()
	h.resize(cote * cote)
	for y in cote:
		for x in cote:
			h[y * cote + x] = carte.gen.altitude(m.x * n + (x - 1) * pas, m.y * n + (y - 1) * pas)
	var force := float(conf.get("relief", 900.0))
	for cj in n:
		for ci in n:
			var k := (cj / pas + 1) * cote + ci / pas + 1
			res[cj * n + ci] = clampi(128 + int((2.0 * h[k] - h[k - 1] - h[k - cote]) * force), 0, 255)
	return res


## Lieux remarquables des morceaux chargés autour de la case du personnage, dès qu'ils sont vus.
func _noter_lieux(centre: Vector2i) -> void:
	var conf_lieux: Dictionary = conf.get("lieux", {})
	if conf_lieux.is_empty():
		return
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var m := centre + Vector2i(dx, dy)
			if not carte.morceaux.has(m):
				continue
			if not _candidats.has(m):
				var l := []
				for o in carte.morceaux[m]["donnees"]["objets"]:
					if conf_lieux.has(o["id"]):
						l.append(o)
				_candidats[m] = l
			for o in _candidats[m]:
				if lieux.has(o["cle"]) or carte.retires.has(o["cle"]):
					continue
				if vu_a(o["pos"]):
					lieux[o["cle"]] = {"id": o["id"], "x": o["pos"].x, "y": o["pos"].y}


## Un repère posé par un autre système (village, route, marchand…) : icone = chemin sous assets/
## ou id d'objet (son dessin en petit). au_bord : hors de la vue, il reste au bord de la carte, du
## côté où aller (un lieu à chercher, pas encore vu).
func marquer(cle: String, icone: String, p: Vector2, au_bord := false) -> void:
	marques[cle] = {"icone": icone, "x": p.x, "y": p.y}
	if au_bord:
		marques[cle]["au_bord"] = true


func oublier(cle: String) -> void:
	marques.erase(cle)


## Le joueur pose un repère : symbole = id dans data/carte/atlas.json « epingles.symboles ». Rend sa clé,
## ou "" si la carte en porte déjà autant que permis.
func epingler(symbole: String, p: Vector2) -> String:
	if epingles.size() >= int(conf.get("epingles", {}).get("max", 40)):
		return ""
	var k := 1
	while epingles.has("e%d" % k):
		k += 1
	var cle := "e%d" % k
	epingles[cle] = {"symbole": symbole, "x": p.x, "y": p.y, "ecran": true}
	return cle


func retirer_epingle(cle: String) -> void:
	epingles.erase(cle)


## Montre ou cache ce repère à l'écran de jeu. En montrer un alors que tous étaient cachés rouvre
## l'œil de tous : sinon le toucher ne ferait rien de visible.
func montrer_epingle(cle: String, oui: bool) -> void:
	if epingles.has(cle):
		epingles[cle]["ecran"] = oui
		if oui:
			epingles_a_l_ecran = true


## Le dessin d'un repère du joueur, ou null si son symbole n'existe plus. grand : deux fois plus grand,
## pour un téléphone.
func dessin_epingle(cle: String, grand := false) -> Texture2D:
	for s in conf.get("epingles", {}).get("symboles", []):
		if s["id"] == epingles[cle]["symbole"]:
			return image_epingle(str(s["icone"]), grand)
	return null


func image_epingle(chemin: String, grand := false) -> Texture2D:
	var t := Donnees.texture(chemin)
	if not grand or t == null:
		return t
	if not _grandes.has(chemin):
		var g := ImageTexture.create_from_image(t.get_image())
		g.set_size_override(Vector2i(t.get_size()) * 2)
		_grandes[chemin] = g
	return _grandes[chemin]


## La distance de a à b, en mètres (« 340 m ») : une case du monde fait un mètre, le personnage en
## fait près de deux de haut. Arrondie, pour que le nombre ne tremble pas à chaque pas.
func distance_dite(a: Vector2, b: Vector2) -> String:
	var d: Dictionary = conf.get("distance", {})
	var m := a.distance_to(b) / maxf(0.1, float(d.get("unites_par_metre", 16)))
	var pas := int(d.get("pas_pres", 5) if m < 100.0 else d.get("pas_loin", 10))
	var n := str(maxi(pas, roundi(m / pas) * pas))
	if n.length() > 3:
		n = n.left(-3) + " " + n.right(3)
	return str(d.get("mot", "%s m")) % n


## Dessine en tâche de fond les morceaux dont la carte a changé (budget en microsecondes).
func travailler(budget_us: int) -> void:
	if _sales.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	for m in _sales.keys():
		_dessiner(m)
		if Time.get_ticks_usec() - t0 > budget_us:
			break


## L'image du morceau m : un point par case, vue ou transparente. R : rang du terrain, G : lumière du
## relief ; les couleurs, les bords arrondis et l'encre viennent de assets/shaders/carte_monde.gdshader.
func _dessiner(m: Vector2i) -> void:
	_sales.erase(m)
	_semis.erase(m)
	if not vus.has(m):
		return
	_retenir_sol(m)
	var b: PackedByteArray = vus[m]
	var s: PackedByteArray = _sols[m]
	var l: PackedByteArray = _lumieres[m]
	var cote := n + 2
	var o := PackedByteArray()
	o.resize(n * n * 4)
	for cj in n:
		for ci in n:
			var k := cj * n + ci
			# une case vue isolée s'efface, un trou d'une case se comble : le bord reste net
			var autour := 0
			if ci > 0 and ci < n - 1 and cj > 0 and cj < n - 1:
				autour = b[k - 1] + b[k + 1] + b[k - n] + b[k + n]
			else:
				for v: Vector2i in VOISINS:
					autour += int(vu(m.x * n + ci + v.x, m.y * n + cj + v.y))
			if autour >= 3 or (b[k] != 0 and autour >= 2):
				o[k * 4] = s[(cj + 1) * cote + ci + 1]
				o[k * 4 + 1] = l[k]
				o[k * 4 + 3] = 255
	_images[m] = Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, o)


# ------------------------------------------------------------------ symboles semés
## Ce qui est semé sur les cases vues du morceau m, du plus loin au plus près :
## [[nom du symbole, hachage, position en cases]…]. Un symbole naît d'un hachage de sa case : il ne
## bouge jamais. Réglages : data/carte/atlas.json « semis » (une grille par taille de symbole).
func semis(m: Vector2i) -> Array:
	if _sales.has(m):
		_dessiner(m)
	if _semis.has(m):
		return _semis[m]
	var res := []
	if vus.has(m):
		var b: PackedByteArray = vus[m]
		var s: PackedByteArray = _sols[m]
		var cote := n + 2
		var froids := _froids(m)
		for g in conf.get("semis", []):
			var px := int(g["pas"][0])
			var py := int(g["pas"][1])
			for gy in range(floori(float(m.y * n) / py), ceili(float((m.y + 1) * n) / py) + 1):
				for gx in range(floori(float(m.x * n) / px), ceili(float((m.x + 1) * n) / px) + 1):
					var h := absi(hash([gx, gy, px, "semis"]))
					var i := gx * px + h % px - m.x * n
					var j := gy * py + (h >> 4) % py - m.y * n
					if i < 0 or j < 0 or i >= n or j >= n or b[j * n + i] == 0:
						continue
					var t := s[(j + 1) * cote + i + 1]
					var regles: Array = g["terrains"].get(carte.gen.terrains[t]["id"], [])
					if regles.is_empty() or not _au_large(m, i, j, t, int(g.get("marge", 1))):
						continue
					var f := Vector2(i, j) / n
					var froid: bool = lerpf(lerpf(froids[0], froids[1], f.x), lerpf(froids[2], froids[3], f.x), f.y) + float((h >> 8) % 100) / 400.0 < float(conf.get("froid_sous", 0.0))
					var tirage := float((h >> 12) % 1000) / 1000.0
					for r in regles:
						if Etat.version_monde > int(r.get("jusqu_a_version", 1 << 30)):      # plus d'arbre en plaine
							continue
						tirage -= float(r["part"])
						if tirage < 0.0:
							res.append([str(r.get("froid", r["symbole"])) if froid else str(r["symbole"]), h >> 5,
								Vector2(m * n) + Vector2(i, j) + Vector2(float((h >> 7) % 8), float((h >> 10) % 8)) / 8.0])
							break
		res.sort_custom(func(x, y): return x[2].y < y[2].y)
	_semis[m] = res
	return res


## La case (i, j) du morceau est-elle à marge cases d'un autre milieu (terre ou eau) ? Un arbre ne
## cache pas la rivière qui passe derrière lui.
func _au_large(m: Vector2i, i: int, j: int, t: int, marge: int) -> bool:
	for d: Vector2i in [Vector2i(-marge, 0), Vector2i(marge, 0), Vector2i(0, -marge), Vector2i(0, -2 * marge), Vector2i(0, 1)]:
		var c := Vector2i(i, j) + d
		var mv := m + Vector2i(floori(float(c.x) / n), floori(float(c.y) / n))
		if not _sols.has(mv):
			continue
		var q := c - (mv - m) * n
		if _eau[_sols[mv][(q.y + 1) * (n + 2) + q.x + 1]] != _eau[t]:
			return false
	return true


## La température aux quatre coins du morceau : sapins et neige au froid, chênes au chaud.
func _froids(m: Vector2i) -> Array:
	if region(m) >= 0:
		return [1.0, 1.0, 1.0, 1.0]
	var g = carte.gen
	return [g.temperature(m.x * n, m.y * n), g.temperature((m.x + 1) * n, m.y * n),
		g.temperature(m.x * n, (m.y + 1) * n), g.temperature((m.x + 1) * n, (m.y + 1) * n)]


## Retient les routes du monde vivant tracées en ce moment autour du personnage : la carte s'en
## souvient quand on s'éloigne. La vue n'en montre que ce qui passe par des cases vues.
func noter_routes() -> void:
	var v = carte.get("vivant")
	if v == null or not is_instance_valid(v):
		return
	var t: float = Etat.temps_jeu
	var pas := maxi(1, int(conf.get("routes", {}).get("un_point_sur", 6)))
	for r in v.routes_connues:
		var f: float = v.avancement_route(r, t)
		if f <= 0.0:
			continue
		var chemin: PackedVector2Array = r["points"][0]
		var pts := []
		for k in range(0, chemin.size(), pas):
			var u := float(k) / maxf(1.0, chemin.size() - 1)
			# une route se trace des deux bouts vers le milieu : son milieu manque d'abord
			if u <= f * 0.5 or u >= 1.0 - f * 0.5:
				pts.append_array([roundi(chemin[k].x), roundi(chemin[k].y)])
			elif pts.size() > 0 and pts[-1] != null:
				pts.append_array([null, null])
		chemins[r["cle"]] = {"points": pts, "pavee": t >= float(r["pavee"])}


## Le monde (-1) ou la grotte (son rang) où se trouve le morceau m : chacun a sa propre carte.
func region(m: Vector2i) -> int:
	return carte.gen.rang_grotte((Vector2(m) + Vector2(0.5, 0.5)) * n * case_u)


## La carte assemblée autour de la case centre (au plus vue_max_morceaux morceaux de chaque côté) :
## [Image, case du coin haut gauche]. Rien de vu : [null, centre].
func assembler(centre: Vector2i) -> Array:
	for m in _sales.keys():
		_dessiner(m)
	if vus.is_empty():
		return [null, centre]
	var cm := morceau_de_case(centre.x, centre.y)
	var lim := int(conf.get("vue_max_morceaux", 24))
	var lieu := region(cm)
	var mn := Vector2i(1 << 30, 1 << 30)
	var mx := -mn
	for m in vus:
		if absi(m.x - cm.x) > lim or absi(m.y - cm.y) > lim or region(m) != lieu:
			continue
		mn = Vector2i(mini(mn.x, m.x), mini(mn.y, m.y))
		mx = Vector2i(maxi(mx.x, m.x), maxi(mx.y, m.y))
	if mn.x > mx.x:
		return [null, centre]
	var img := Image.create((mx.x - mn.x + 1) * n, (mx.y - mn.y + 1) * n, false, Image.FORMAT_RGBA8)
	for m in vus:
		if m.x < mn.x or m.x > mx.x or m.y < mn.y or m.y > mx.y or not _images.has(m) or region(m) != lieu:
			continue
		img.blit_rect(_images[m], Rect2i(0, 0, n, n), (m - mn) * n)
	return [img, mn * n]


## Nombre de cases vues (pour les tests et, plus tard, une statistique d'exploration).
func cases_vues() -> int:
	var total := 0
	for m in vus:
		for v in vus[m]:
			total += v
	return total


# ------------------------------------------------------------------ sauvegarde
## Cases vues compactées en bits (base64 par morceau), lieux et repères.
func vers_dict() -> Dictionary:
	var v := {}
	for m in vus:
		var b: PackedByteArray = vus[m]
		var bits := PackedByteArray()
		bits.resize((n * n + 7) / 8)
		for k in n * n:
			if b[k] != 0:
				bits[k >> 3] |= 1 << (k & 7)
		v["%d,%d" % [m.x, m.y]] = Marshalls.raw_to_base64(bits)
	return {"vus": v, "lieux": lieux, "marques": marques, "chemins": chemins,
		"epingles": epingles, "epingles_a_l_ecran": epingles_a_l_ecran}


func depuis_dict(d: Dictionary) -> void:
	vus.clear()
	_sales.clear()
	_images.clear()
	var v: Dictionary = d.get("vus", {})
	for cle in v:
		var xy: PackedStringArray = str(cle).split(",")
		var m := Vector2i(int(xy[0]), int(xy[1]))
		var bits := Marshalls.base64_to_raw(str(v[cle]))
		var b := PackedByteArray()
		b.resize(n * n)
		for k in mini(n * n, bits.size() * 8):
			if bits[k >> 3] & (1 << (k & 7)):
				b[k] = 1
		vus[m] = b
		_sales[m] = true
	_semis.clear()
	lieux = d.get("lieux", {})
	chemins = d.get("chemins", {})
	marques = d.get("marques", {})
	epingles = d.get("epingles", {})
	epingles_a_l_ecran = bool(d.get("epingles_a_l_ecran", true))
	_dernier = Vector2i(1 << 30, 0)
