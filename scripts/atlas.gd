class_name Atlas
extends RefCounted
## Carte du monde qui se dévoile (demande d'Axel du 21/12) : le personnage choisi découvre les
## cases autour de lui ; ce qu'il a vu reste dessiné sur la carte (terrain de chaque case, arbres et
## rochers à l'encre, berges, bord de l'inconnu irrégulier), avec les lieux remarquables vus de près
## et ce que la tribu a bâti. Réglages : data/carte/atlas.json. La carte est gardée dans la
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
var _images: Dictionary = {}        # morceau -> Image n x n (la carte dessinée de ce morceau)
var _sales: Dictionary = {}         # morceaux dont le dessin est à refaire
var _candidats: Dictionary = {}     # morceau -> [objets du morceau qui sont des lieux à marquer]
var _dernier := Vector2i(1 << 30, 0)
var _couleurs: Array = []           # rang du terrain -> Color
var _motifs: Array = []             # rang du terrain -> [Color, part] ou []
var _eau: Array = []                # rang du terrain -> vrai si c'est de l'eau
var _encre := Color.BLACK
var _encre_berge := Color.BLACK
const VOISINS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


func _init(c: Node) -> void:
	carte = c
	conf = Donnees.atlas
	n = c.n
	case_u = c.case_u
	var cl: Dictionary = conf.get("couleurs", {})
	var mt: Dictionary = conf.get("motifs", {})
	for t in c.gen.terrains:
		_couleurs.append(Donnees.couleur(str(cl.get(t["id"], "pierre_2"))))
		var m: Dictionary = mt.get(t["id"], {})
		_motifs.append([] if m.is_empty() else [Donnees.couleur(str(m["couleur"])), float(m.get("part", 0.1))])
		_eau.append(t.has("eau"))
	_encre = Donnees.couleur(str(conf.get("encre", "terre_1")))
	_encre_berge = Donnees.couleur(str(conf.get("encre_berge", "eau_1")))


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
	_dernier = c
	if carte.sous_terre(p):
		_decouvrir_galerie(c)
		return
	var r := float(conf.get("rayon_vue_cases", 15))
	var fr := float(conf.get("frange_cases", 2.5))
	var rr := int(ceil(r))
	var neufs := {}                  # morceau -> son tableau modifié
	for dj in range(-rr, rr + 1):
		for di in range(-rr, rr + 1):
			var d2 := float(di * di + dj * dj)
			if d2 > r * r:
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
		# le bord à l'encre dépend des voisins : leur dessin est à refaire aussi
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
		for dj in cote:
			for di in cote:
				s[dj * cote + di] = carte.gen.sommet_brut(i0 + di, j0 + dj)[0]
	_sols[m] = s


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


## Ce qu'il faut de temps, à pied et à cette vitesse, pour aller de a à b (« 3 min »).
func temps_de_marche(a: Vector2, b: Vector2, vitesse: float) -> String:
	return str(conf.get("marche", "%d min")) % maxi(1, ceili(a.distance_to(b) / maxf(1.0, vitesse) / 60.0))


## Dessine en tâche de fond les morceaux dont la carte a changé (budget en microsecondes).
func travailler(budget_us: int) -> void:
	if _sales.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	for m in _sales.keys():
		_dessiner(m)
		if Time.get_ticks_usec() - t0 > budget_us:
			break


## Le dessin du morceau m : une case de la carte par case du monde. Case vue : couleur de son
## terrain, motif (arbre, rocher) sur quelques cases, berge à l'encre bleue, et trait d'encre le long
## de l'inconnu. Case pas vue : transparente (le fond de la carte, la peau, se voit).
func _dessiner(m: Vector2i) -> void:
	_sales.erase(m)
	if not vus.has(m):
		return
	_retenir_sol(m)
	var b: PackedByteArray = vus[m]
	var s: PackedByteArray = _sols[m]
	var cote := n + 2
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var i0 := m.x * n
	var j0 := m.y * n
	for cj in n:
		for ci in n:
			if b[cj * n + ci] == 0:
				continue
			var i := i0 + ci
			var j := j0 + cj
			var t := s[(cj + 1) * cote + ci + 1]
			var col: Color = _couleurs[t]
			var bord := false
			var berge := false
			for v: Vector2i in VOISINS:
				var vi := ci + v.x
				var vj := cj + v.y
				var voisin_vu: bool
				if vi >= 0 and vi < n and vj >= 0 and vj < n:
					voisin_vu = b[vj * n + vi] != 0
				else:
					voisin_vu = vu(i + v.x, j + v.y)
				if not voisin_vu:
					bord = true
					break
				if not _eau[t] and _eau[s[(cj + 1 + v.y) * cote + ci + 1 + v.x]]:
					berge = true
			if bord:
				col = _encre
			elif berge:
				col = _encre_berge
			elif not _motifs[t].is_empty() and posmod(hash([i, j, "motif"]), 1000) < int(_motifs[t][1] * 1000.0):
				col = _motifs[t][0]
			img.set_pixel(ci, cj, col)
	_images[m] = img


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
	return {"vus": v, "lieux": lieux, "marques": marques,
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
	lieux = d.get("lieux", {})
	marques = d.get("marques", {})
	epingles = d.get("epingles", {})
	epingles_a_l_ecran = bool(d.get("epingles_a_l_ecran", true))
	_dernier = Vector2i(1 << 30, 0)
