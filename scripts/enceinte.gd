class_name Enceinte
extends Node
## Clôtures : palissade du village, et toute autre famille déclarée dans data/clotures.json (demande
## d'Axel du 24/12 : « faut que ça se raccorde, faut qu'on puisse faire le tour, faut qu'il y ait une
## porte »). Chaque section tient dans une case d'une grille de pas_u unités et se dessine selon ses
## voisines : le mur est continu dans toutes les directions. Les gens passent les portes, jamais les
## bêtes. Une enceinte fermée autour du feu de la tribu la protège.
## Le tracé au doigt est dans scripts/trace_enceinte.gd ; la bête qui vole, dans scripts/maraude.gd.

signal changee

const HUIT := [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
const QUATRE := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const RAYON_CORPS := 4.0
const VUES_SIEGE := 9            # vues de la porte par côté, dans « vues_siege »

var carte: Node = null
var murs: Dictionary = {}        # case -> {"o", "famille", "porte", "liens": [case voisine], "axe": "face"/"cote", "ouverte"}
var plans: Dictionary = {}       # case -> la même chose, pour ce qui n'est encore qu'un plan
var fermee := false              # une enceinte défensive entoure-t-elle le feu de la tribu ?
var dedans: Dictionary = {}      # les cases qu'elle abrite
var _cadre := Rect2i()           # cases que couvrent les murs finis
var _sale := false
var _a_revoir := false           # l'enceinte du feu est à recalculer
var _t_portes := 0.0
var _t_ferme := 0.0
var _feu_case := Vector2i.ZERO
var _version := 0
var _barrages: Dictionary = {}   # case -> l'eau profonde ou la roche y arrête tout le monde
var _astar: AStarGrid2D = null
var _astar_version := -1
var _routes: Dictionary = {}     # marcheur -> {"but", "t", "version", "point"}


static func conf() -> Dictionary:
	return Donnees.clotures


static func pas() -> float:
	return float(conf()["pas_u"])


static func famille(id: String) -> Dictionary:
	return conf()["familles"].get(id, {})


## Le bloc « cloture » d'un objet, ou {}.
static func cloture(id: String) -> Dictionary:
	return Donnees.objets.get(id, {}).get("cloture", {})


## La clôture que bâtit cette recette (ou ce que pose le mode créatif), ou {}.
static func cloture_de(r: Dictionary) -> Dictionary:
	return cloture(str(r.get("place_objet", "")))


static func case_de(p: Vector2) -> Vector2i:
	return Vector2i((p / pas()).round())


static func centre_de(c: Vector2i) -> Vector2:
	return Vector2(c) * pas()


func configurer(k: Node) -> void:
	carte = k


## Ce système-ci tient-il cette famille ? Couchées au sol, elles ont le leur (scripts/canaux.gd, scripts/fosses.gd).
func tient(f: String) -> bool:
	return not famille(f).get("au_sol", false)


# ------------------------------------------------------------------ ce qui est bâti
## Un mur est posé, retiré ou avance : tout se raccorde à la prochaine image.
func a_refaire() -> void:
	_sale = true


## La clôture de l'objet o, chantier compris ({} si ce n'en est pas une).
func _de(o: Node) -> Dictionary:
	if o.def.has("cloture"):
		return o.def["cloture"]
	if not o.chantier.is_empty() and carte.camp != null:
		return cloture_de(carte.camp.recette(str(o.chantier.get("recette", ""))))
	return {}


func a_jour() -> void:
	if not _sale:
		return
	_sale = false
	var avant := murs
	murs = {}
	plans = {}
	var tous: Array = carte.places.duplicate()
	if carte.vivant != null:
		tous.append_array(carte.vivant.murs)
	for o in tous:
		if not is_instance_valid(o) or o.is_queued_for_deletion():
			continue
		var c := _de(o)
		if c.is_empty() or not tient(str(c["famille"])):
			continue
		var k := case_de(o.position)
		var e := {"o": o, "famille": str(c["famille"]), "porte": c["role"] == "porte", "liens": [], "axe": "face", "ouverte": false, "u": 0.0, "pv": 1.0}
		if not o.def.has("cloture"):
			plans[k] = e
		else:
			if avant.has(k) and avant[k]["o"] == o:
				for x in ["ouverte", "u", "pv"]:
					e[x] = avant[k][x]
			murs[k] = e
	_cadre = Rect2i()
	for k in murs:
		_cadre = Rect2i(k, Vector2i.ONE) if _cadre.size == Vector2i.ZERO else _cadre.merge(Rect2i(k, Vector2i.ONE))
	for liste in [murs, plans]:
		for k in liste:
			if liste[k]["porte"]:
				liste[k]["axe"] = _axe(k)
	for liste in [murs, plans]:
		for k in liste:
			liste[k]["liens"] = liens(k, _existe)
			_habiller(k, liste[k])
	_version += 1
	_routes.clear()
	_a_revoir = true
	changee.emit()


func _existe(k: Vector2i) -> bool:
	return murs.has(k) or plans.has(k)


func a(k: Vector2i) -> Dictionary:
	return murs.get(k, plans.get(k, {}))


## Une porte se met en travers du mur : de face s'il court d'est en ouest, de côté s'il descend.
func _axe(k: Vector2i) -> String:
	return axe_pour(k, _existe)


static func axe_pour(k: Vector2i, existe: Callable) -> String:
	var ew := int(existe.call(k + Vector2i(1, 0))) + int(existe.call(k + Vector2i(-1, 0)))
	var ns := int(existe.call(k + Vector2i(0, 1))) + int(existe.call(k + Vector2i(0, -1)))
	return "cote" if ns > ew else "face"


## Les cases voisines auxquelles la section k se raccorde : tout droit, et en biais seulement si aucune
## section n'arrondit déjà l'angle. Seule au bord de l'eau ou de la roche, elle va jusqu'à elles.
func liens(k: Vector2i, existe: Callable) -> Array:
	var res := []
	for d in HUIT:
		if not existe.call(k + d):
			continue
		if d.x != 0 and d.y != 0 and (existe.call(k + Vector2i(d.x, 0)) or existe.call(k + Vector2i(0, d.y))):
			continue
		res.append(d)
	if res.size() == 1:
		for d in [-res[0]] + QUATRE:
			if d.x * res[0].x + d.y * res[0].y <= 0 and not (d in res) and barrage(k + d):
				res.append(d)
				break
	return res


## Vers où vont les pieux de k : rien du côté d'une porte, dont le poteau tient déjà le bout.
func _bras(k: Vector2i, l: Array) -> Array:
	return l.filter(func(d): return not a(k + d).get("porte", false))


# ------------------------------------------------------------------ dessin
static var _textures: Dictionary = {}
static var _planches: Dictionary = {}


static func _planche(chemin: String) -> Image:
	if not _planches.has(chemin):
		_planches[chemin] = Donnees.image_art(chemin)
	return _planches[chemin]


static func _texture(img: Image) -> Texture2D:
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(img.get_size() / Donnees.ECHELLE_ART)
	return t


## Le dessin pâle d'un plan : le contour net, l'intérieur translucide, comme les autres chantiers.
static func _pale(img: Image) -> Image:
	var pc: Dictionary = Donnees.camp.get("plan", {})
	var base := Donnees.couleur(str(pc.get("fantome_couleur", "ciel_4")))
	var a_f := float(pc.get("fantome_opacite", 0.22))
	var a_c := float(pc.get("contour_opacite", 0.6))
	var w := img.get_width()
	var h := img.get_height()
	var res := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a < 0.1:
				continue
			var bord := x == 0 or y == 0 or x == w - 1 or y == h - 1 or img.get_pixel(x - 1, y).a < 0.1 \
				or img.get_pixel(x + 1, y).a < 0.1 or img.get_pixel(x, y - 1).a < 0.1 or img.get_pixel(x, y + 1).a < 0.1
			res.set_pixel(x, y, Color(base, a_c if bord else a_f * (0.6 + 0.4 * c.get_luminance())))
	return res


## Une section : des brins toutes les 5 unités, du milieu de la case vers chaque voisine. pied : où tombe
## le milieu de la case dans l'image, en pixels fins.
## etat : 0 intacte, 1 entamée, 2 près de céder, 3 abattue (des moignons).
static func dessin_section(f: String, bras: Array, variante: int, pale := false, etat := 0) -> Dictionary:
	var fam := famille(f)
	var bw := int(fam["brin_px"][0])
	var bh := int(fam["brin_px"][1])
	var demi := int(pas()) * Donnees.ECHELLE_ART / 2
	var pied := Vector2i(demi + bw / 2 + 2, demi + bh)
	var masque := 0
	for d in bras:
		masque |= 1 << HUIT.find(d)
	if not fam.has("brins_abimes"):
		etat = 0
	var cle := "%s:%d:%d:%s:%d" % [f, masque, variante, pale, etat]
	if not _textures.has(cle):
		var src := _planche(fam["brins"])
		var nb := src.get_width() / bw
		var pieds := []
		for d in (bras if not bras.is_empty() else [Vector2i(1, 0), Vector2i(-1, 0)]):
			for q in 2:
				var v: Vector2i = d * demi * (2 * q + 1) / 4
				if d.x == 0 and not fam.get("un_rang", false):      # vu de bout, un seul rang paraîtrait mince comme une corde : on en montre deux
					pieds.append(v + Vector2i(-5, -2))
					pieds.append(v + Vector2i(5, 3))
				else:
					pieds.append(v)
		pieds.sort_custom(func(m, n): return m.y < n.y or m.y == n.y and m.x < n.x)
		var img := Image.create(pied.x * 2, pied.y + demi + 4, false, Image.FORMAT_RGBA8)
		for i in pieds.size():
			var n := absi(hash([variante, pieds[i]])) % nb
			var de := src
			if etat > 0:                          # d'abord quelques pieux entamés, puis la moitié brisés
				var h := absi(hash([variante, pieds[i], "coups"])) % 100
				var pire := 2 if etat == 3 else 1 if etat == 2 and h < 55 else 0
				if etat > 1 or h < 65:
					de = _planche(fam["brins_abimes"])
					n += pire * nb
			img.blend_rect(de, Rect2i(n * bw, 0, bw, bh), pied + pieds[i] - Vector2i(bw / 2, bh - 2))
		_textures[cle] = _texture(_pale(img) if pale else img)
	return {"texture": _textures[cle], "pied": Vector2(pied) / Donnees.ECHELLE_ART}


## Une vue de la porte (voir data/clotures.json « vues_porte »).
static func dessin_porte(f: String, vue: int, pale := false, feuille := "vues_porte") -> Dictionary:
	var fam := famille(f)
	var t := Vector2i(int(fam["vue_px"][0]), int(fam["vue_px"][1]))
	var cle := "%s:%s:%d:%s" % [f, feuille, vue, pale]
	if not _textures.has(cle):
		var img := _planche(fam[feuille]).get_region(Rect2i(vue * t.x, 0, t.x, t.y))
		_textures[cle] = _texture(_pale(img) if pale else img)
	return {"texture": _textures[cle], "pied": Vector2(t.x / 2, t.y - int(fam["seuil_px"])) / Donnees.ECHELLE_ART}


## Les images d'une clôture : [[dessin, décalage au sol]], la seconde (poteau de devant) à part pour que
## l'on passe entre les deux.
## u : de combien la porte est ouverte (0 à 1) ; etat : ce que les coups lui ont fait (0 à 2).
static func images(f: String, porte: bool, bras: Array, axe: String, ouverte: bool, variante: int, pale: bool, etat := 0, u := -1.0) -> Array:
	if not porte:
		return [[dessin_section(f, bras, variante, pale, etat), Vector2.ZERO]]
	var devant := [] if axe == "face" else [[dessin_porte(f, 4, pale), Vector2(0, pas())]]
	if famille(f).has("vues_siege") and not pale:
		var pas_ := clampi(int(u * 4.0), 0, 3) if u > 0.0 and u < 1.0 else 0
		if etat > 0 and not ouverte or pas_ > 0:
			return [[dessin_porte(f, (0 if axe == "face" else VUES_SIEGE) + (pas_ - 1 if pas_ > 0 else 2 + etat), false, "vues_siege"), Vector2.ZERO]] + devant
	if axe == "face":
		return [[dessin_porte(f, 1 if ouverte else 0, pale), Vector2.ZERO]]
	return [[dessin_porte(f, 3 if ouverte else 2, pale), Vector2.ZERO]] + devant


func _habiller(k: Vector2i, e: Dictionary) -> void:
	var o: Node = e["o"]
	var plan: bool = not o.def.has("cloture")
	var bras := _bras(k, e["liens"])
	var etat := etat_de(e)
	var u := snappedf(float(e.get("u", 0.0)), 0.25)
	var habit := [bras, e["axe"], e["ouverte"], plan, etat, u]
	if o.has_meta("habit") and o.get_meta("habit") == habit:
		return
	o.set_meta("habit", habit)
	var variante := absi(hash([Etat.graine, "pieux", k])) % 6 if not plan else 0
	o.vetir_cloture(images(e["famille"], e["porte"], bras, e["axe"], e["ouverte"], variante, plan, etat, u), plan)


# ------------------------------------------------------------------ vie des portes, enceinte du feu
func _process(delta: float) -> void:
	if carte == null:
		return
	a_jour()
	if murs.is_empty():
		if fermee:
			_oublier()
		return
	_battre(delta)
	_t_portes -= delta
	if _t_portes <= 0.0:
		_t_portes = 0.12
		_ouvrir_portes()
	_t_ferme -= delta
	if _t_ferme <= 0.0:
		_t_ferme = 1.0
		revoir()


func _oublier() -> void:
	fermee = false
	dedans = {}


func _ouvrir_portes() -> void:
	var portes := murs.values().filter(func(e): return e["porte"])
	if portes.is_empty():
		return
	var gens := _passants()
	var r := float(conf()["porte_ouvre_u"])
	for e in portes:
		var o: Node = e["o"]
		if not is_instance_valid(o):
			continue
		var ouvre := gens.any(func(h): return is_instance_valid(h) and absf(h.position.x - o.position.x) < r and h.position.distance_squared_to(o.position) < r * r)
		if ouvre != e["ouverte"]:
			e["ouverte"] = ouvre
			if not famille(e["famille"]).has("vues_siege"):
				e["u"] = float(ouvre)
			_habiller(case_de(o.position), e)
			Sons.moment("porte_enceinte", o.position)


## Les battants tournent sur leurs gonds : la porte s'ouvre et se referme en porte_s secondes.
func _battre(delta: float) -> void:
	for k in murs:
		var e: Dictionary = murs[k]
		if e["porte"] and float(e["u"]) != float(e["ouverte"]) and is_instance_valid(e["o"]):
			e["u"] = move_toward(float(e["u"]), float(e["ouverte"]), delta / float(conf()["porte_s"]))
			_habiller(k, e)


## Ce que les coups ont fait à cette section : 0 intacte, 1 entamée, 2 près de céder.
static func etat_de(e: Dictionary) -> int:
	var pv := float(e.get("pv", 1.0))
	return 0 if pv > 0.85 else 1 if pv > 0.42 else 2


## Une section prend des coups (scripts/combat.gd) : pv, ce qu'il lui reste, de 0 à 1.
func abimer(k: Vector2i, pv: float) -> void:
	if murs.has(k):
		murs[k]["pv"] = pv
		_habiller(k, murs[k])


## Ceux devant qui les portes s'ouvrent : la tribu, les voisins qui vont et viennent, les passants de la cité.
func _passants() -> Array:
	var res: Array = carte.humains().duplicate()
	if carte.vivant != null:
		res.append_array(carte.vivant.noeuds.filter(func(o): return is_instance_valid(o) and o.def.has("comportement") and not bete(o)))
	if carte.cite != null:
		res.append_array(carte.cite._passants)
	res.append_array(get_tree().get_nodes_in_group("passe_portes"))      # les hommes d'armes de la place
	return res


## L'eau profonde, la mer ou la roche : personne n'y passe, une enceinte peut s'y appuyer.
func barrage(k: Vector2i) -> bool:
	if not _barrages.has(k):
		var p := centre_de(k)
		_barrages[k] = carte.eau_bloque(p) or carte.roche_bloque(p)
	return _barrages[k] and not carte.sur_pont(centre_de(k))


## Où mène un pas depuis la case k.
func _autour(k: Vector2i) -> Array:
	var res := _entre_deux(k)
	for d in QUATRE:
		res.append(k + d)
	return res


## Les cases où l'on passe depuis k en se faufilant entre deux coins d'eau (ou de roche) qui ne se touchent pas.
func _entre_deux(k: Vector2i) -> Array:
	var res := []
	for d in [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		if barrage(k + Vector2i(d.x, 0)) and barrage(k + Vector2i(0, d.y)) and not barrage(k + d):
			var coin := centre_de(k) + Vector2(d) * pas() * 0.5
			if not (carte.eau_bloque(coin) or carte.roche_bloque(coin)):
				res.append(k + d)
	return res


## L'enclos où se trouve p, toutes familles mêlées : {"ferme", "cases": {case: true}, "clotures": [objets]}.
## defense : ne compter que les familles qui défendent.
func enclos_de(p: Vector2, defense := false) -> Dictionary:
	a_jour()
	var res := {"ferme": false, "cases": {}, "clotures": []}
	var c0 := case_de(p)
	if not _cadre.has_point(c0) or murs.has(c0):
		return res
	var vues := {c0: true}
	var pile := [c0]
	var bord := {}
	while not pile.is_empty():
		var k: Vector2i = pile.pop_back()
		if not _cadre.has_point(k):
			return res
		for v in _autour(k):
			if vues.has(v):
				continue
			if murs.has(v) and (not defense or famille(murs[v]["famille"]).get("defense", false)):
				bord[v] = true
				continue
			if barrage(v):
				continue
			vues[v] = true
			pile.append(v)
	res["ferme"] = true
	res["cases"] = vues
	for k in bord:
		res["clotures"].append(murs[k]["o"])
	return res


## Le bord de l'enceinte qui entourerait p si toutes ces cases (existe) étaient plantées, [] si elle resterait
## ouverte.
func fermerait(p: Vector2, existe: Callable) -> Array:
	var c0 := case_de(p)
	var loin := int(1400.0 / pas()) if carte.cite != null and carte.cite.existe() else int(420.0 / pas())
	var vues := {c0: true}
	var pile := [c0]
	var bord := {}
	while not pile.is_empty():
		var k: Vector2i = pile.pop_back()
		if maxi(absi(k.x - c0.x), absi(k.y - c0.y)) > loin:
			return []
		for v in _autour(k):
			if vues.has(v):
				continue
			if existe.call(v):
				bord[v] = true
			elif not barrage(v):
				vues[v] = true
				pile.append(v)
	return bord.keys()


## Ce qu'un tracé enferme de lui-même (un enclos à bêtes, où qu'il soit) : {"cases", "bord"}, {} s'il reste
## ouvert. Un trait qui ne sépare rien, même au milieu d'un village clos, n'enferme rien. cases_min : moins
## que cela, ce n'est pas un enclos.
func enferme(trace: Array, existe: Callable, cases_min := 1) -> Dictionary:
	if trace.is_empty():
		return {}
	var cadre := Rect2i(trace[0], Vector2i.ONE)
	for k in trace:
		cadre = cadre.expand(k)
	cadre = cadre.grow(24)
	var vues := {}
	var cotes := 0
	var res := {}
	for t in trace:
		for d0 in QUATRE:
			var c0: Vector2i = t + d0
			if vues.has(c0) or existe.call(c0) or barrage(c0):
				continue
			cotes += 1
			var ferme := true
			var ici := {c0: true}
			var bord := {}
			var pile := [c0]
			vues[c0] = true
			while not pile.is_empty():
				var k: Vector2i = pile.pop_back()
				for v in _autour(k):
					if ici.has(v):
						continue
					if not cadre.has_point(v):
						ferme = false
					elif existe.call(v):
						bord[v] = true
					elif not barrage(v):
						ici[v] = true
						vues[v] = true
						pile.append(v)
			# une poche entre le trait et l'eau ou la roche n'est pas un enclos (critique du 24/12)
			if ferme and ici.size() >= cases_min and (res.is_empty() or ici.size() < res["cases"].size()):
				res = {"cases": ici, "bord": bord.keys()}
	return res if cotes > 1 else {}


## Le feu de la tribu est-il à l'abri ? Recalculé seulement quand un mur ou le feu a changé.
func revoir() -> void:
	var f: Node = carte.camp.feu() if carte.camp != null else null
	if f == null:
		_oublier()
		return
	var k := case_de(f.position)
	if not _a_revoir and k == _feu_case:
		return
	_a_revoir = false
	_feu_case = k
	var avant := fermee
	var e := enclos_de(f.position, true)
	fermee = e["ferme"]
	dedans = e["cases"]
	if fermee and not avant and _neuf:
		_neuf = false
		Etat.alerter(0, str(conf()["textes"]["close"]))
	if fermee != avant and carte.camp != null:
		carte.camp._maj_effets()


var _neuf := false          # une section vient d'être plantée (et non relue d'une sauvegarde)


## Une section de plus tient debout en p : la place se fait autour d'elle.
func plantee(p: Vector2) -> void:
	_neuf = true
	degager(p)


## Le meneur a fini une section : il passe de lui-même à la suivante, tant qu'il a de quoi.
func suite(p: Vector2) -> void:
	var h: Node2D = carte.heros
	if h == null or h.get("distant") == true or h.partie == null or h.partie.get("vue_haute") == true:
		return
	a_jour()
	var o: Node = null
	for k in plans:
		var q: Node = plans[k]["o"]
		if is_instance_valid(q) and not q.is_queued_for_deletion() and carte.camp.deposable(q) and q.position.distance_to(p) < pas() * 4.0 \
				and (o == null or q.position.distance_to(p) < o.position.distance_to(p)):
			o = q
	if o != null and not h.occupe() and h.cible_objet == null and is_nan(h.cible.x):
		h.partie.hud.marquer_cible(o)
		h.aller_agir(o)


## Derrière une palissade fermée, personne ne se fait attaquer.
func protege(p: Vector2) -> bool:
	return fermee and dedans.has(case_de(p))


## Les portes de l'enceinte fermée du feu : [{"porte": point, "dehors": direction, "devant": point}], la plus proche
## de p d'abord ; [] si rien n'est fermé ou s'il n'y a pas de porte. C'est là qu'attendent les marchands.
func devant_les_portes(p: Vector2) -> Array:
	a_jour()
	revoir()
	var res := []
	if not fermee:
		return res
	var recul := float(conf()["marchands"]["recul_u"])
	for k in murs:
		if not murs[k]["porte"]:
			continue
		var d := Vector2i(0, 1) if murs[k]["axe"] == "face" else Vector2i(1, 0)
		if dedans.has(k + d) == dedans.has(k - d):
			continue          # une porte d'une autre enceinte, ou entre deux cours
		if dedans.has(k + d):
			d = -d
		var c := centre_de(k)
		res.append({"porte": c, "dehors": Vector2(d), "devant": c + Vector2(d) * recul})
	res.sort_custom(func(x, y): return x["devant"].distance_squared_to(p) < y["devant"].distance_squared_to(p))
	return res


# ------------------------------------------------------------------ passer ou non
static func bete(o: Node) -> bool:
	return o != null and "def" in o and o.def.has("comportement") and not (o.def.get("categorie", "") in ["nomade", "caravane"])


## Ce mur arrête-t-il un corps de rayon r qui voudrait se tenir en p ? qui : le marcheur (une bête ne passe
## pas les portes, sauf celles qu'on mène : « passe_portes »).
## portes_closes : les compter toutes fermées, qui que ce soit.
func bloque(p: Vector2, r: float, qui: Node = null, portes_closes := false) -> bool:
	if murs.is_empty():
		return false
	var c := case_de(p)
	if not _cadre.grow(1).has_point(c):
		return false
	var marge := r + float(conf()["epaisseur_u"])
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var k := c + Vector2i(dx, dy)
			var e = murs.get(k)
			if e != null and _touche(p, marge, k, e, qui, portes_closes):
				return true
	return false


func _touche(p: Vector2, marge: float, k: Vector2i, e: Dictionary, qui: Node, portes_closes: bool) -> bool:
	var m := centre_de(k)
	if e["porte"]:
		var u := (Vector2(1, 0) if e["axe"] == "face" else Vector2(0, 1)) * pas()
		if portes_closes or qui != null and bete(qui) and not _la_laisse_passer(qui):
			return Geometry2D.get_closest_point_to_segment(p, m - u, m + u).distance_to(p) < marge
		return p.distance_to(m - u) < marge or p.distance_to(m + u) < marge
	var bras := _bras(k, e["liens"])
	if bras.is_empty() and p.distance_to(m) < marge + (0.0 if not e["liens"].is_empty() else 5.0):
		return true
	for d in bras:
		if Geometry2D.get_closest_point_to_segment(p, m, m + Vector2(d) * pas() * 0.5).distance_to(p) < marge:
			return true
	# contre l'eau profonde ou la roche, la clôture ferme jusqu'au bord : on ne se glisse pas entre les deux
	for d in HUIT:
		if barrage(k + d) and Geometry2D.get_closest_point_to_segment(p, m, m + Vector2(d) * pas()).distance_to(p) < marge:
			return true
	return false


## Une bête menée passe avec les siens ; un fauve enfermé avec la tribu trouve la sortie.
func _la_laisse_passer(qui: Node) -> bool:
	return ("passe_portes" in qui and qui.passe_portes) or (Chasse.est_predateur(qui.def) and protege(qui.position))


## Va-t-on de a à b sans traverser un mur ? (les longs pas d'une bête qui bondit, les routes)
func traverse(a0: Vector2, b: Vector2, r: float, qui: Node = null) -> bool:
	if murs.is_empty():
		return false
	var cadre := Rect2(centre_de(_cadre.position), Vector2(_cadre.size) * pas()).grow(pas())
	if not cadre.intersects(Rect2(a0, Vector2.ZERO).expand(b).grow(1.0)):
		return false
	var n := maxi(1, int(ceil(a0.distance_to(b) / 5.0)))
	for i in range(1, n + 1):
		if bloque(a0.lerp(b, float(i) / n), r, qui):
			return true
	return false


# ------------------------------------------------------------------ aller à la porte
## Vers où marcher pour rejoindre but : lui-même si rien ne barre la route, sinon la porte à prendre.
func vers(h: Node2D, but: Vector2) -> Vector2:
	if murs.is_empty():
		return but
	var t := Etat.temps_jeu
	var r = _routes.get(h)
	var kb := case_de(but)
	if r != null and r["version"] == _version and r["but"] == kb and t - r["t"] < 0.5 and h.position.distance_to(r["point"]) > 3.0:
		return but if r["droit"] else r["point"]
	var pt := _etape(h, but)
	_routes[h] = {"but": kb, "t": t, "version": _version, "point": pt, "droit": pt == but}
	return pt


func _etape(h: Node2D, but: Vector2) -> Vector2:
	if not traverse(h.position, but, 1.0):
		return but
	var chemin := route(h.position, but)
	if chemin.is_empty():
		return but
	# le point le plus loin du chemin qu'on rejoint tout droit
	var i := mini(chemin.size() - 1, 14)
	while i > 0 and traverse(h.position, chemin[i], RAYON_CORPS):
		i -= 1
	return chemin[i]


## Les étapes de a à b par les portes, ou [] s'il n'y a pas de passage. portes faux : seulement par les brèches.
func route(a0: Vector2, b: Vector2, portes := true) -> PackedVector2Array:
	if _astar_version != _version:
		_astar_version = _version
		_astar = AStarGrid2D.new()
		_astar.region = _cadre.grow(2)
		_astar.cell_size = Vector2(pas(), pas())
		_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_astar.update()
		for k in murs:
			_astar.set_point_solid(k, not murs[k]["porte"])
			for d in HUIT:      # on longe un mur à un pas, sans le frôler
				if _astar.region.has_point(k + d):
					_astar.set_point_weight_scale(k + d, 3.0)
		for y in range(_astar.region.position.y, _astar.region.end.y):
			for x in range(_astar.region.position.x, _astar.region.end.x):
				if barrage(Vector2i(x, y)):
					_astar.set_point_solid(Vector2i(x, y))
	_fermer_portes(not portes)
	var ka := _case_libre(a0)
	var kb := _case_libre(b)
	var res := PackedVector2Array([centre_de(ka)]) if ka == kb else _astar.get_point_path(ka, kb)
	_fermer_portes(false)
	return res


func _fermer_portes(closes: bool) -> void:
	for k in murs:
		if murs[k]["porte"]:
			_astar.set_point_solid(k, closes)


## Le même chemin, sans jamais traverser une clôture : par la porte si un trait la coupe (gens de la ville, porteurs).
func detour(de: Vector2, chemin: PackedVector2Array) -> PackedVector2Array:
	if murs.is_empty():
		return chemin
	var res := PackedVector2Array()
	for p in chemin:
		if traverse(de, p, 1.0):
			res.append_array(route(de, p))
		res.append(p)
		de = p
	return res


## La case d'où partir (ou où arriver) : celle de p, ou la plus proche du même côté du mur ; loin des murs,
## le bord de la région.
func _case_libre(p: Vector2) -> Vector2i:
	var reg := _astar.region
	var k := case_de(p).clamp(reg.position, reg.end - Vector2i.ONE)
	if not _astar.is_point_solid(k):
		return k
	var meilleur := k
	var note := INF
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var v := k + Vector2i(dx, dy)
			if not reg.has_point(v) or _astar.is_point_solid(v):
				continue
			var d := centre_de(v).distance_to(p) + (100.0 if traverse(p, centre_de(v), 0.0) else 0.0)
			if d < note:
				note = d
				meilleur = v
	return meilleur


# ------------------------------------------------------------------ tracer
## Peut-on planter une section de cette famille en k ? {"ok", "raison"}. libre : le mode créatif, partout.
func posable(k: Vector2i, partout := false, f := "") -> Dictionary:
	var p := centre_de(k)
	if not _tient_ici(p, f):
		return {"ok": false, "raison": str(famille(f).get("textes", {}).get("eau", conf()["textes"]["eau"]))}
	if carte.roche_bloque(p) or carte.sous_terre(p):
		return {"ok": false, "raison": ""}
	if not partout:
		var z := zone(f)
		if z.is_empty() or p.distance_to(z[0]) > float(z[1]):
			return {"ok": false, "raison": str(conf()["textes"]["trop_loin"])}
	if famille(f).get("defense", false) and carte.fosses._existe(k):
		return {"ok": false, "raison": ""}
	var pied := Rect2(p - Vector2(8, 8), Vector2(16, 16))
	if carte.champs.seme_dans(pied):
		return {"ok": false, "raison": Champs.texte("batir")}
	for q in _obstacles(p):
		if q.intersects(pied):
			return {"ok": false, "raison": ""}
	return {"ok": true, "raison": ""}


## Jamais dans l'eau, gué compris (Axel, 24/12), sauf la grille, qui ne tient que là : un gué sans pont (27/12).
func _tient_ici(p: Vector2, f: String) -> bool:
	return a_gue(case_de(p)) if famille(f).get("dans_l_eau", false) else carte.eau_a(p) == 0


var _gues: Dictionary = {}       # case -> eau peu profonde ou non : l'eau ne bouge pas


## Une case d'eau peu profonde où l'on passe à pied : c'est par là qu'une enceinte reste ouverte.
func a_gue(k: Vector2i) -> bool:
	if not _gues.has(k):
		_gues[k] = carte.eau_a(centre_de(k)) != 0
	return _gues[k] and not barrage(k) and not carte.sur_pont(centre_de(k))


## Les cases d'eau à barrer pour relier entre eux, ou à l'eau profonde, les bouts de ce rempart.
func passages_d_eau(f: String, partout := false) -> Array:
	a_jour()
	var murailles := (murs.keys() + plans.keys()).filter(func(k): return famille(a(k)["famille"]).get("defense", false))
	return gues_a_barrer(f, murailles, _existe, func(k): return posable(k, partout, f)["ok"])


## La même chose pour n'importe quel tracé (existe), là où pose(case) le permet.
func gues_a_barrer(f: String, murailles: Array, existe: Callable, pose: Callable) -> Array:
	var loin := int(famille(f)["trou_max"])
	var res := {}
	for k in murailles:
		var voisines := HUIT.filter(func(d): return existe.call(k + d)).size()
		if voisines > 3 or not HUIT.any(func(d): return a_gue(k + d)) or liens(k, existe).filter(func(d): return existe.call(k + d)).size() > 1 or HUIT.any(func(d): return res.has(k + d)):
			continue
		for q in _traversee(k, loin, existe, pose):
			res[q] = true
	return res.keys()


## Le plus court passage à gué de la section k à l'autre bout du rempart (une section qui n'y tient pas déjà), ou à
## l'eau profonde. [] : il n'y a rien à barrer.
func _traversee(k: Vector2i, loin: int, existe: Callable, pose: Callable) -> Array:
	var siens := {k: true}           # ce qui tient à k par la terre, à quelques cases : ce n'est pas l'autre rive
	var pile := [k]
	while not pile.is_empty() and siens.size() < 12:
		var s: Vector2i = pile.pop_front()
		for d in HUIT:
			if existe.call(s + d) and not siens.has(s + d):
				siens[s + d] = true
				pile.append(s + d)
	var vient := {}
	var pas_a := {k: 0}
	var file := [k]
	var i := 0
	while i < file.size():
		var c: Vector2i = file[i]
		i += 1
		if c != k and HUIT.any(func(d): return existe.call(c + d) and not siens.has(c + d) or QUATRE.has(d) and barrage(c + d)):
			var chemin := []
			while c != k:
				chemin.append(c)
				c = vient[c]
			return chemin
		if pas_a[c] >= loin:
			continue
		for d in QUATRE + HUIT:
			var v: Vector2i = c + d
			if not vient.has(v) and v != k and not existe.call(v) and a_gue(v) and pose.call(v):
				vient[v] = c
				pas_a[v] = pas_a[c] + 1
				file.append(v)
	return []


## Jusqu'où l'on peut clore : [centre, rayon]. Une famille peut aller plus loin (son « rayon_en_plus_u »).
func zone(fam := "") -> Array:
	var f: Node = carte.camp.feu()
	if f == null:
		return []
	var z: Array = carte.camp.zone_de_pose({"camp_seulement": true})
	return [f.position, float(z[2]) + float(famille(fam).get("rayon_en_plus_u", conf()["rayon_en_plus_u"]))] if not z.is_empty() else []


const DALLE := 240.0
var _obs: Dictionary = {}        # dalle du monde -> ce qui y gêne : un tour pose mille fois la même question
var _obs_t := -1


## Le pied de ce qui ne bouge pas autour de p : bâtiments, gros rochers, grottes, quartiers de la cité. Les
## arbres et les buissons, eux, se coupent quand la section se plante.
func _obstacles(p: Vector2) -> Array:
	if Time.get_ticks_msec() - _obs_t > 400:
		_obs_t = Time.get_ticks_msec()
		_obs = {}
	var d := Vector2i((p / DALLE).floor())
	if _obs.has(d):
		return _obs[d]
	var res := []
	var camp: Node = carte.camp
	var zone_d := Rect2(Vector2(d) * DALLE, Vector2(DALLE, DALLE)).grow(12.0)
	for o in carte.autour(zone_d.get_center(), DALLE * 0.71 + 150.0):
		if not o.visible or o.def.has("comportement") or o.def.has("meuble") or not _de(o).is_empty() or camp._a_plat(o):
			continue
		var r := Rect2()
		if camp.se_batit(o) or o.def.has("passage") or o.def.has("herite_de"):
			r = camp._rect_objet(o)
			r = Rect2(r.position.x, r.end.y - r.size.y * 0.5, r.size.x, r.size.y * 0.5)
		elif o.rayon_solide > 0.0 and not _se_coupe(o):
			r = camp._rect_objet(o)
		if r.size.x > 0.0 and r.intersects(zone_d):
			res.append(r)
	if carte.cite != null and carte.cite.existe():
		for l in carte.cite.lots():
			var r: Rect2 = carte.cite.zone_de(l)
			if r.intersects(zone_d):
				res.append(r)
	_obs[d] = res
	return res


static func _se_coupe(o: Node) -> bool:
	return o.def.get("action", "") in ["abattre", "cueillir", "ramasser"] or str(o.def.get("categorie", "")) in ["arbre", "fruitier", "buisson", "baies"]


## Arbres, buissons et herbes sur la ligne : la place se fait quand la section est plantée.
func degager(p: Vector2) -> void:
	var r := Rect2(p - Vector2(12, 9), Vector2(24, 18))
	carte.camp._faucher(r)
	for o in carte.autour(p, 16.0):
		if o.rayon_solide > 0.0 and _se_coupe(o) and not (o in carte.places) and not o.def.has("comportement"):
			carte.retirer_objet(o)


## Le tour : des cases qui se suivent autour de ces rectangles (bâtiments), fermé et sans détour inutile.
func tour(rects: Array, centre: Vector2, partout := false, marges := {}) -> Array:
	var t: Dictionary = conf()["tour"].merged(marges, true)
	var pts := PackedVector2Array()
	for i in 12:
		pts.append(centre + Vector2.from_angle(TAU * i / 12.0) * Vector2(1.0, 0.85) * float(t["rayon_min_u"]))
	for r in rects:
		var g: Rect2 = r.grow_individual(float(t["cotes_u"]), float(t["derriere_u"]), float(t["cotes_u"]), float(t["devant_u"]))
		for q in [g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)]:
			pts.append(q)
	var z := zone(str(marges.get("famille", "")))
	if not partout and not z.is_empty():      # on ne clôt pas plus loin que permis
		for i in pts.size():
			pts[i] = z[0] + (pts[i] - z[0]).limit_length(float(z[1]) - pas())
	var bord := Geometry2D.convex_hull(pts)
	var res := []
	for i in bord.size() - 1:
		_ligne(res, case_de(bord[i]), case_de(bord[i + 1]))
	return nettoyer(contourner(res, partout))


## Ajoute à liste les cases du segment a → b (sans répéter la dernière).
static func _ligne(liste: Array, a0: Vector2i, b: Vector2i) -> void:
	var n := maxi(absi(b.x - a0.x), absi(b.y - a0.y))
	for i in n + 1:
		var k := a0 if n == 0 else Vector2i((Vector2(a0) + Vector2(b - a0) * float(i) / n).round())
		if liste.is_empty() or liste[-1] != k:
			liste.append(k)


## Là où l'on ne peut pas planter, le tracé fait le tour de l'obstacle (par le dehors ou le dedans, au plus
## court) ; le long d'une eau profonde ou d'une paroi, il s'arrête : elle ferme l'enceinte à sa place. Il
## reste toujours au sec, un gué compris : une rivière qu'on passe à pied laisse donc un trou.
func contourner(boucle: Array, partout := false) -> Array:
	if boucle.size() < 4:
		return boucle
	var ok := boucle.map(func(k): return posable(k, partout)["ok"])
	if not (false in ok):
		return boucle
	var debut: int = ok.find(true)
	if debut < 0:
		return []
	var res := []
	var n := boucle.size()
	var i := 0
	while i < n:
		var k: Vector2i = boucle[(debut + i) % n]
		if ok[(debut + i) % n]:
			if res.is_empty() or res[-1] != k:
				res.append(k)
			i += 1
			continue
		var j := i
		while j < n and not ok[(debut + j) % n]:
			j += 1
		var but: Vector2i = boucle[(debut + j) % n]
		for v in _detour(res[-1], but, partout, range(i, j).map(func(q): return boucle[(debut + q) % n])):
			if res[-1] != v:
				res.append(v)
		i = j
	return res


## droit : les cases qu'on aurait voulu suivre ; le détour s'en écarte le moins possible, il longe donc une eau profonde au
## lieu de couper à travers la place.
func _detour(a0: Vector2i, b: Vector2i, partout: bool, droit := []) -> Array:
	var g := AStarGrid2D.new()
	g.region = Rect2i(a0, Vector2i.ONE).merge(Rect2i(b, Vector2i.ONE)).grow(7)
	g.cell_size = Vector2.ONE
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	g.update()
	for y in range(g.region.position.y, g.region.end.y):
		for x in range(g.region.position.x, g.region.end.x):
			var k := Vector2i(x, y)
			if not droit.is_empty():
				g.set_point_weight_scale(k, 1.0 + 0.5 * droit.reduce(func(m, q): return mini(m, maxi(absi(q.x - x), absi(q.y - y))), 99))
			if k != a0 and k != b and not posable(k, partout)["ok"]:
				g.set_point_solid(k)
	return Array(g.get_id_path(a0, b))


## Retire les redites et les pointes d'un tracé.
static func nettoyer(cases: Array) -> Array:
	var vues := {}
	for k in cases:
		vues[k] = true
	# une case qui ne tient qu'à une autre est un bout qui dépasse, dans une boucle
	return vues.keys()


## Où mettre les portes d'une enceinte neuve : au sud d'abord (c'est là qu'on regarde), puis en face, puis
## sur les côtés, toujours sur un bout droit. deja : le nombre de portes qu'elle a déjà.
func portes_pour(cases: Array, existe: Callable) -> Array:
	if cases.is_empty():
		return []
	var t: Dictionary = conf()["tour"]
	var nb := 4 if cases.size() >= int(t["tres_grand"]) else 2 if cases.size() >= int(t["grand"]) else 1
	var milieu := Vector2.ZERO
	for k in cases:
		milieu += Vector2(k)
	milieu /= cases.size()
	var res := []
	for dir in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
		if res.size() >= nb:
			break
		var meilleur := Vector2i.MAX
		var note := -INF
		for k in cases:
			if droite(k, existe) == "" or res.any(func(q): return maxi(absi(q.x - k.x), absi(q.y - k.y)) < 4):
				continue
			var v: Vector2 = Vector2(k) - milieu
			# de face, une porte se lit mieux que de côté
			var n: float = v.normalized().dot(dir) - (0.0 if droite(k, existe) == "face" else 0.25)
			if n > note:
				note = n
				meilleur = k
		if meilleur != Vector2i.MAX:
			res.append(meilleur)
	return res


## Une porte tient-elle en k ? "face" ou "cote" si le mur y est droit (une section de chaque côté), sinon "".
static func droite(k: Vector2i, existe: Callable) -> String:
	for axe in [["face", Vector2i(1, 0)], ["cote", Vector2i(0, 1)]]:
		var d: Vector2i = axe[1]
		if existe.call(k + d) and existe.call(k - d):
			var w := Vector2i(d.y, d.x)
			if not existe.call(k + w) and not existe.call(k - w):
				return axe[0]
	return ""


# ------------------------------------------------------------------ anciennes parties
## Avant le 24/12, la palissade était un panneau isolé : dans une partie d'avant, il devient quelques
## sections rangées sur la grille, à raccorder ; un plan prend la case la plus proche.
static func renouer(places: Array) -> Array:
	var res := []
	var prises := {}
	places = _renommer(places)
	for e in places:
		if not cloture(str(e["id"])).is_empty():
			prises[case_de(Vector2(e["x"], e["y"]))] = true
	for e in places:
		var plan: bool = str(e.get("etat", {}).get("chantier", {}).get("recette", "")) == "batir_palissade"
		if e["id"] != "palissade" and not plan:
			res.append(e)
			continue
		var c := case_de(Vector2(e["x"], e["y"]))
		for dx in ([0] if plan else [-1, 0, 1]):
			var k := c + Vector2i(dx, 0)
			if prises.has(k) and not (plan and centre_de(k) == Vector2(e["x"], e["y"])):
				continue
			prises[k] = true
			var p := centre_de(k)
			res.append({"id": "chantier" if plan else "pieux", "x": p.x, "y": p.y, "etat": e.get("etat", {})})
	return res


## Les objets et les recettes qui ont changé de nom (« ancien_id ») : l'aqueduc d'avant le 24/12 est devenu
## une fontaine, l'ancien canal d'une pièce une section de canal, posée sur la grille.
static func _renommer(places: Array) -> Array:
	var noms := {}
	for liste in [Donnees.objets.values(), Donnees.recettes]:
		for d in liste:
			if d.has("ancien_id") and not d.has("herite_de"):      # le « comme » d'un voisin le recopie
				noms[d["ancien_id"]] = d["id"]
	var res := []
	for e in places:
		var id := str(noms.get(e["id"], e["id"]))
		var rec := str(e.get("etat", {}).get("chantier", {}).get("recette", ""))
		var neuve := str(noms.get(rec, rec))
		var p := Vector2(e["x"], e["y"])
		if id == "canal" or neuve == "batir_canal":
			p = centre_de(case_de(p))
		if id != e["id"] or neuve != rec or p != Vector2(e["x"], e["y"]):
			e = e.duplicate(true)
			e["id"] = id
			e["x"] = p.x
			e["y"] = p.y
			if neuve != rec:
				e["etat"]["chantier"]["recette"] = neuve
		res.append(e)
	return res
