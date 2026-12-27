class_name Canaux
extends Enceinte
## Les canaux de pierre (demande d'Axel du 24/12 : « des canaux en pierre qui amènent l'eau au champ et
## au bâtiment qui en demande »). Un canal est une clôture couchée au sol : même grille, même tracé au
## doigt (scripts/trace_enceinte.gd), mêmes plans à monter ; mais il n'arrête personne. L'eau douce entre
## par le bout qui touche une rivière ou un lac, et court dans tout ce qui s'y raccorde.
## Réglages : data/clotures.json, famille « canal ». Dessins : outils/assets_canaux.py.

const DOUCES := [1, 3, 4]        # codes de carte.eau_a : lac, rivière, grand fleuve (jamais la mer)
const COLONNE := 36.0            # une case de la planche, en unités
const PRISE := 56.0

var coule: Dictionary = {}       # case -> vrai là où l'eau passe
var prises: Dictionary = {}      # case -> direction de l'eau où elle puise
var _servis: Dictionary = {}     # bâtiment -> a-t-il l'eau qu'il demande ?
var _t_eau := 0.0
var _t_servis := 0.0
var _image := 0
var _signes: Node2D = null

static var _masques: Array = []
static var _tuiles: Dictionary = {}


func configurer(k: Node) -> void:
	super.configurer(k)
	name = "Canaux"
	_signes = Node2D.new()
	_signes.z_index = 46
	_signes.draw.connect(_dessiner_signes)
	add_child(_signes)


func tient(f: String) -> bool:
	return f.begins_with("canal")


static func reglages() -> Dictionary:
	return famille("canal")


# ------------------------------------------------------------------ raccords et courant
func a_jour() -> void:
	if not _sale:
		return
	super.a_jour()
	var c := courant(murs)
	coule = c["coule"]
	for liste in [murs, plans]:
		for k in liste:
			_poser_dessin(k, liste[k])
	_servis.clear()
	if carte.champs != null:
		carte.champs.eau_a_change()


## La rivière, vue d'un bout de canal : la direction où puiser, ou zéro.
func puise(k: Vector2i, voisines: Array) -> Vector2i:
	if voisines.size() > 1:
		return Vector2i.ZERO
	var ordre: Array = QUATRE + HUIT.filter(func(d): return d.x != 0 and d.y != 0)
	if voisines.size() == 1:
		ordre = ordre.filter(func(d): return d.x * voisines[0].x + d.y * voisines[0].y <= 0)
		ordre.push_front(-voisines[0])
	for d in ordre:
		if carte.eau_a(centre_de(k + d)) in DOUCES:
			return d
	return Vector2i.ZERO


func liens(k: Vector2i, existe: Callable) -> Array:
	var res := _voisines(k, existe)
	var d := puise(k, res)
	if d != Vector2i.ZERO and not (d in res):
		res.append(d)
	return res


func _voisines(k: Vector2i, existe: Callable) -> Array:
	return voisines_de(k, existe)


static func voisines_de(k: Vector2i, existe: Callable) -> Array:
	var res := []
	for d in HUIT:
		if existe.call(k + d) and not (d.x != 0 and d.y != 0 and (existe.call(k + Vector2i(d.x, 0)) or existe.call(k + Vector2i(0, d.y)))):
			res.append(d)
	return res


## Où court l'eau dans cet ensemble de cases : {"coule": {case: vrai}, "prises": {case: direction}}.
func courant(cases: Dictionary) -> Dictionary:
	var res := {}
	var y_est := func(k): return cases.has(k)
	var ou := {}
	var file := []
	for k in cases:
		var d := puise(k, _voisines(k, y_est))
		if d != Vector2i.ZERO:
			ou[k] = d
			res[k] = true
			file.append(k)
	while not file.is_empty():
		var k: Vector2i = file.pop_back()
		for d in _voisines(k, y_est):
			if not res.has(k + d):
				res[k + d] = true
				file.append(k + d)
	return {"coule": res, "prises": ou}


## Un canal plein passe-t-il à moins de marge de ce rectangle ?
func sert(r: Rect2, marge: float) -> bool:
	a_jour()
	return _passe_pres(coule, r, marge)


static func _passe_pres(eau: Dictionary, r: Rect2, marge: float) -> bool:
	if eau.is_empty():
		return false
	var z := r.grow(marge)
	var a0 := Vector2i((z.position / pas()).ceil())
	var b := Vector2i((z.end / pas()).floor())
	for y in range(a0.y, b.y + 1):
		for x in range(a0.x, b.x + 1):
			if eau.has(Vector2i(x, y)):
				var p := centre_de(Vector2i(x, y))
				if p.distance_to(p.clamp(r.position, r.end)) <= marge:
					return true
	return false


## La terre en p boit-elle à un canal ? eau : un autre courant que le vrai (pendant le tracé).
func arrose(p: Vector2, eau := coule) -> bool:
	return _passe_pres(eau, Rect2(p, Vector2.ZERO), float(reglages()["arrose_u"]))


# ------------------------------------------------------------------ les bâtiments qui demandent de l'eau
## Ce que l'eau change pour ce bâtiment (bloc « camp.eau_courante »), {} s'il n'en demande pas.
static func demande(o: Node) -> Dictionary:
	var c = o.def.get("camp")
	return c.get("eau_courante", {}) if c is Dictionary else {}


## A-t-il son eau ? Un canal plein, sinon (selon ce qu'il déclare) une rive ou un puits tout proches.
func servi(o: Node) -> bool:
	var d := demande(o)
	if d.is_empty():
		return true
	a_jour()
	if not _servis.has(o):
		_servis[o] = _a_l_eau(o, d)
	return _servis[o]


func _a_l_eau(o: Node, d: Dictionary) -> bool:
	var t: Dictionary = o.def.get("sprite", {})
	var large := float(t.get("cadre", [32, 32])[0]) * 0.8
	var pied := Rect2(o.position.x - large / 2.0, o.position.y - 22.0, large, 22.0)
	if sert(pied, float(reglages()["dessert_u"])):
		return true
	if not d.get("puits", false):
		return false
	var r := float(reglages()["puits_u"])
	if not carte.eau_proche(o.position, minf(r, 60.0)).is_empty():
		return true
	return carte.places.any(func(q): return is_instance_valid(q) and q != o and q.def.get("camp") is Dictionary \
		and q.def["camp"].get("eau_potable", false) and demande(q).is_empty() and q.position.distance_to(o.position) <= r)


## Manque-t-il l'eau sans laquelle il ne sert à rien ?
func assoiffe(o: Node) -> bool:
	return demande(o).get("exige", false) and not servi(o)


## Un atelier qui a l'eau courante travaille plus vite.
func facteur_duree(o: Node) -> float:
	var d := demande(o)
	return float(d["duree"]) if d.has("duree") and servi(o) else 1.0


# ------------------------------------------------------------------ poser
func posable(k: Vector2i, partout := false, f := "") -> Dictionary:
	var v := super.posable(k, partout, f)
	if carte.fosses._existe(k):
		return {"ok": false, "raison": ""}
	if carte.eau_a(centre_de(k)) != 0:
		v["raison"] = ""         # on s'arrête au bord : la prise d'eau fait le reste
	return v


func degager(p: Vector2) -> void:
	super.degager(p)
	if carte.champs != null:
		carte.champs.effacer_dans(Rect2(p - Vector2(7, 7), Vector2(14, 14)))


func plantee(p: Vector2) -> void:
	degager(p)


# ------------------------------------------------------------------ dessin
## L'ordre des colonnes de la planche (outils/assets_canaux.py « masques »).
static func colonne(bras: Array) -> int:
	if _masques.is_empty():
		for m in 256:
			if [1, 3, 5, 7].all(func(i): return not (m >> i & 1) or not (m >> ((i + 1) % 8) & 1 or m >> (i - 1) & 1)):
				_masques.append(m)
	var masque := 0
	for d in bras:
		masque |= 1 << HUIT.find(d)
	return maxi(0, _masques.find(masque))


static func tuile(col: int, rangee: int, f := "canal") -> Texture2D:
	return region(str(famille(f)["dessins"]), col, rangee, COLONNE)


static func region(feuille: String, col: int, rangee: int, cote: float) -> Texture2D:
	var cle := [feuille, col, rangee]
	if not _tuiles.has(cle):
		var t := AtlasTexture.new()
		t.atlas = Donnees.texture(feuille)
		t.region = Rect2(col * cote, rangee * cote, cote, cote)
		_tuiles[cle] = t
	return _tuiles[cle]


## Les images d'une case : [dessin, coin], la prise d'eau en second. image : celle de l'eau qui court.
static func vues(k: Vector2i, bras: Array, plein: bool, prise: Vector2i, image: int, f := "canal") -> Array:
	var allure := absi(hash([k, "canal"])) % 2
	var res := [[tuile(colonne(bras), 2 + allure * 3 + image if plein else allure, f), Vector2.ONE * -COLONNE / 2.0]]
	if prise != Vector2i.ZERO:
		res.append([region(str(famille(f)["dessin_prise"]), HUIT.find(prise), image, PRISE), Vector2.ONE * -PRISE / 2.0])
	return res


func _habiller(_k: Vector2i, _e: Dictionary) -> void:
	pass          # il faut d'abord savoir où court l'eau : _poser_dessin


func _poser_dessin(k: Vector2i, e: Dictionary) -> void:
	var o: Node = e["o"]
	var plan: bool = not o.def.has("cloture")
	var prise := puise(k, _voisines(k, _existe))
	e["prise"] = prise
	var habit := [e["liens"], coule.has(k), prise, plan]
	if o.has_meta("habit") and o.get_meta("habit") == habit:
		return
	o.set_meta("habit", habit)
	var images := []
	for v in vues(k, e["liens"], coule.has(k) and not plan, prise, _image, e["famille"]):
		images.append([{"texture": v[0], "pied": -v[1]}, Vector2.ZERO])
	o.vetir_cloture(images, plan)
	o.z_index = int(Donnees.carte["a_plat"]["z"])
	for s in o._pieces:
		s.modulate.a = float(reglages()["plan_opacite"]) if plan else 1.0


func _process(delta: float) -> void:
	if carte == null:
		return
	a_jour()
	_t_servis -= delta
	if _t_servis <= 0.0:          # un puits creusé, un bâtiment neuf : on regarde de nouveau
		_t_servis = 2.0
		_servis.clear()
		_signes.queue_redraw()
	_t_eau -= delta
	if _t_eau > 0.0 or coule.is_empty():
		return
	_t_eau = float(reglages()["image_s"])
	_image = (_image + 1) % 3
	for k in coule:
		var e: Dictionary = murs.get(k, {})
		if e.is_empty() or not is_instance_valid(e["o"]) or e["o"]._pieces.is_empty():
			continue
		var v := vues(k, e["liens"], true, e["prise"], _image, e["famille"])
		for i in mini(v.size(), e["o"]._pieces.size()):
			e["o"]._pieces[i].texture = v[i][0]


## Une goutte au-dessus de ce qui attend son eau, une autre allure pour ce qui coule.
func _dessiner_signes() -> void:
	if carte.camp == null:
		return
	var t := Donnees.texture(str(reglages()["signe"]))
	for o in carte.camp.batiments():
		var d := demande(o)
		if d.is_empty() or o.sprite == null:
			continue
		var sec := assoiffe(o)
		if o.sprite.sprite_frames.has_animation("sec"):
			var voulue := "sec" if sec else "statique"
			if o.sprite.animation != voulue:
				o.sprite.play(voulue)
		if sec:
			var h := float(o.def["sprite"]["cadre"][1])
			_signes.draw_texture(t, (o.position - Vector2(t.get_width() / 2.0, h + t.get_height() + 2.0)).round())


func revoir() -> void:
	pass


func protege(_p: Vector2) -> bool:
	return false


func bloque(_p: Vector2, _r: float, _qui: Node = null, _portes_closes := false) -> bool:
	return false
