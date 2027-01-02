extends Node2D
## Carte vue de dessus : sol en tuiles (un calque par terrain, empilés de l'eau profonde à la
## neige), objets triés en profondeur, morceaux générés autour du personnage et oubliés quand il
## s'éloigne (ce qui a changé — arbre abattu, silex ramassé — est retenu par objet).
## Toutes les règles viennent de data/carte/generation.json et des objets de data/objets/.

const ObjetCarte := preload("res://scripts/objet_carte.gd")

var gen: GenerateurCarte
var sans_dessin := false             # en 3D : le sol plat ne se montre jamais, ses tuiles et son eau ne se créent donc pas
var vue3d: Node3D = null            # la vue en 3D (scripts/vue3d/vue_3d.gd), ou null : la carte plate se dessine
var heros: Node2D = null
var effets: Node2D = null        # particules des actions (scripts/effets.gd, data/effets.json)
var objets: Node2D                      # calque trié en profondeur (y)
var traces: Node2D                      # traces persistantes au ras du sol (scripts/traces.gd)
var _calques: Array = []                # un TileMapLayer par terrain
var _sol: Array = []                    # tous les calques du sol : terrains, nappes, détails
var _nappes: Array = []                 # [{calque, terrain (index), bruit, seuil}]
var _details: TileMapLayer               # petits détails posés sur les cases pleines
var _parois: Array = []                 # [{calque, plus_bas (cases sous le bord), terrain}] : parois des grottes
var _choix_details := {}
var _periodes: Array = []               # période de la texture de chaque terrain                # index de terrain -> {densite, choix: [[source, colonne]]}
var morceaux: Dictionary = {}           # Vector2i -> {"donnees", "noeuds": [], "solides": []}
var etats: Dictionary = {}              # clé d'objet -> état sauvegardé (épuisé, usages…)
var reperes: Reperes = null            # filons à chercher, marqués sur la carte (scripts/reperes.gd)
var retires: Dictionary = {}            # clé d'objet -> true (objet disparu pour de bon)
var nus: Dictionary = {}                # case du sol (Vector2i) -> true : dégagée au bâton à fouir, rien n'y revient
var embrases: Dictionary = {}           # arbres en feu (ils réchauffent), voir _abris
var repousse := Repousse.new(self)     # ce qu'on a ramassé revient ailleurs, plus tard (scripts/repousse.gd)
var places: Array = []                  # objets posés par le joueur (feu, abri…)
var camp: Node = null                   # système du campement (scripts/camp.gd), tenu par la partie
var champs: Champs = null               # la terre bêchée et ce qui y pousse (scripts/champs.gd)
var cite: Node2D = null                 # la cité : quartiers, habitants, rues (scripts/cite.gd)
var enceinte: Enceinte = null           # palissades et clôtures (scripts/enceinte.gd)
var canaux: Canaux = null               # canaux de pierre et leur eau (scripts/canaux.gd)
var fosses: Fosses = null               # fossés et pieux croisés devant la palissade (scripts/fosses.gd)
var ames: Node = null                   # la vie intérieure des gens et ce qu'ils se disent (scripts/ames.gd)
var maraude: Node = null                # la bête qui vole la nuit dans la réserve (scripts/maraude.gd)
var _poses_solides: Array = []          # parmi les objets posés, ceux qui barrent le passage
var vivant: Node = null                 # le monde vivant : tribus voisines, villages, routes (scripts/monde_vivant.gd)
var position_arrivee := Vector2(INF, INF)   # où apparaît la prochaine recrue (nomade rencontré)
var _a_charger: Array = []
var _a_effacer: Array = []              # [morceau, lot d'objets ou rangée de sol] à effacer
const LOT_DESTRUCTION := 24
var _en_attente: Array = []             # [morceau, objet] à poser dans les images qui viennent
var _sol_du: Dictionary = {}            # morceaux chargés dont le sol n'est pas encore tout posé
var _eau_douce: Node2D                  # eau où l'on boit (invisible, déplacée au bord voulu)
var _eau_salee: Node2D
var sol_a_nu: Node2D                    # petit décor du sol que le bâton à fouir balaie (scripts/defrichage.gd)
var _saison := ""
var cycle: Node = null                  # cycle du jour et des saisons (teinte de saison)
var _centre_masque := Vector2i(1 << 30, 0)
var _masque_sale := false               # un morceau est arrivé : réassembler le masque chaud
const FONDU_MASQUE := 4                  # le masque est lissé par blocs de 4 x 4 de ses pixels
var _chauds := {}                        # biome -> chaud ?
const PAS_MASQUE := 2                    # un pixel du masque chaud pour 2 x 2 cases
var case_u := 16.0
var n := 24
var atlas: Atlas = null                  # carte du monde qui se dévoile (scripts/atlas.gd)


func construire(graine: int) -> void:
	sans_dessin = Donnees.lisse
	gen = GenerateurCarte.new(graine)
	case_u = gen.case_u
	n = gen.n_morceau
	var conf_nappes: Array = Donnees.carte.get("nappes", [])
	for k in 0 if sans_dessin else gen.terrains.size():
		if Souffle.trop():
			await Souffle.pause()
		var t: Dictionary = gen.terrains[k]
		# parois verticales (roche des grottes) : les morceaux qui pendent sous le bord du terrain, le
		# plus bas d'abord, sous le dessus de la roche
		var pr: Array = t.get("parois", [])
		if not pr.is_empty() and _eaux == null:
			_creer_eaux()      # l'eau couvre les sols mais passe sous la roche des grottes
		for q in range(pr.size() - 1, -1, -1):
			_parois.append({"calque": _calque_sol(_jeu_de_tuiles(pr[q])), "plus_bas": q, "terrain": k})
		var tapis := float(t.get("tapis_neige", 0.0))
		_calques.append(_calque_sol(_jeu_de_tuiles(t["tuiles"]), tapis))
		# les nappes de ce terrain (taches d'un autre sol) passent juste au-dessus de lui, sous
		# les terrains plus hauts
		for nd in conf_nappes:
			if nd.get("sur", "") != t["id"]:
				continue
			if Souffle.trop():
				await Souffle.pause()
			var b := FastNoiseLite.new()
			b.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			b.seed = hash([graine, "nappe", nd["id"]]) & 0x7fffffff
			b.frequency = float(nd.get("frequence", 0.01))
			b.fractal_type = FastNoiseLite.FRACTAL_FBM
			b.fractal_octaves = 2
			var nappe := {"calque": _calque_sol(_jeu_de_tuiles(nd["tuiles"]), float(nd.get("tapis_neige", tapis))), "terrain": k,
				"bruit": b, "seuil": float(nd.get("seuil", 0.3)), "climat": nd.get("climat", {}),
				"au_sec": nd.get("loin_de_l_eau", false)}
			if nd.has("comme"):
				nappe["comme"] = gen.index_terrain[nd["comme"]]     # tuiles d'un terrain : mêmes raccords
			var nw: Dictionary = Donnees.carte.get("nappes_wang", {})
			if nd["tuiles"] in nw.get("tuiles", []):
				nappe["wang"] = float(nw.get("part", 0.5))           # planche PixelLab : rangée = code de Wang
			_nappes.append(nappe)
	if _eaux == null and not sans_dessin:
		_creer_eaux()
	if Souffle.trop():
		await Souffle.pause()
	await _construire_details()
	if Souffle.trop():
		await Souffle.pause()
	atlas = Atlas.new(self)
	enceinte = Enceinte.new()
	enceinte.configurer(self)
	add_child(enceinte)
	canaux = Canaux.new()
	canaux.configurer(self)
	add_child(canaux)
	fosses = Fosses.new()
	fosses.configurer(self)
	add_child(fosses)
	champs = Champs.new()
	champs.preparer(self)
	add_child(champs)
	# traces au ras du sol (souches, cendres, éboulis, pas, flaques) : sous les objets
	traces = preload("res://scenes/traces.tscn").instantiate()
	traces.monde = self
	traces.z_index = -3        # sous les petits objets posés à plat (generation.json « a_plat »)
	add_child(traces)
	objets = Node2D.new()
	objets.y_sort_enabled = true
	add_child(objets)
	objets.child_entered_tree.connect(func(n: Node): _pieds_dans_l_eau.call_deferred(n))
	if effets == null:
		effets = Node2D.new()
		effets.set_script(load("res://scripts/effets.gd"))
		effets.name = "Effets"
		add_child(effets)
	effets.configurer(self)
	_eau_douce = _objet_virtuel("point_eau")
	_eau_salee = _objet_virtuel("eau_mer")
	sol_a_nu = _objet_virtuel("sol_a_nu")


## L'eau : un seul nœud, un rectangle par morceau qui en a (assets/shaders/eau.gdshader, réglages
## data/carte/generation.json « rivage »).
var _eaux: Node2D = null
var _mares: Dictionary = {}             # morceau -> son rectangle d'eau


func _creer_eaux() -> void:
	_eaux = Node2D.new()
	_eaux.z_index = -10
	add_child(_eaux)
	var c: Dictionary = Donnees.carte["rivage"]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/eau.gdshader")
	for id in c["couleurs"]:
		mat.set_shader_parameter(id, Donnees.couleur(str(c["couleurs"][id])))
	mat.set_shader_parameter("case_u", case_u)
	var b := FastNoiseLite.new()
	b.seed = gen.graine & 0x7fffffff
	b.frequency = 1.0 / 16.0
	b.fractal_octaves = 2
	mat.set_shader_parameter("bruit", ImageTexture.create_from_image(b.get_seamless_image(128, 128)))
	_eaux.material = mat


## Rouge : le niveau de l'eau (0,5 à la rive) ; vert : sa profondeur ; bleu : la mer.
func _poser_eau(m: Vector2i, d: Dictionary) -> void:
	if sans_dessin:
		return
	_oter_eau(m)
	var eau: PackedByteArray = d["eau"]
	if not d.has("fond") or eau.count(0) == eau.size():
		return
	var cote: int = d["cote"]
	var o := PackedByteArray()
	o.resize(cote * cote * 3)
	for k in cote * cote:
		o[k * 3] = clampi(roundi(127.5 + d["niveau"][k] * 63.0), 0, 255)
		o[k * 3 + 1] = roundi(d["fond"][k] * 255.0)
		o[k * 3 + 2] = 255 if eau[k] == 2 else 0
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(Image.create_from_data(cote, cote, false, Image.FORMAT_RGB8, o))
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(1.5, 1.5, n, n)
	s.scale = Vector2.ONE * case_u
	s.position = Vector2(m * n) * case_u
	s.use_parent_material = true
	_eaux.add_child(s)
	_mares[m] = s


func _oter_eau(m: Vector2i) -> void:
	if _mares.has(m):
		_mares[m].queue_free()
		_mares.erase(m)


## Un calque du sol, dessiné en résolution d'art (32 px) pour une case de 16 unités.
func _calque_sol(ts: TileSet, tapis := 0.0) -> TileMapLayer:
	var calque := TileMapLayer.new()
	calque.set_meta("tapis", tapis)
	calque.tile_set = ts
	calque.scale = Vector2.ONE / Donnees.ECHELLE_ART
	calque.z_index = -10
	calque.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(calque)
	_sol.append(calque)
	return calque


## Planche de 16 colonnes (masques de coins) x k*k lignes (texture périodique de k x k cases).
func _jeu_de_tuiles(chemin: String) -> TileSet:
	var ts := TileSet.new()
	var t := int(case_u) * Donnees.ECHELLE_ART
	ts.tile_size = Vector2i(t, t)
	ts.add_source(_source(chemin, t), 0)
	return ts


func _source(chemin: String, t: int) -> TileSetAtlasSource:
	var src := TileSetAtlasSource.new()
	src.texture = load("res://assets/" + chemin)
	src.texture_region_size = Vector2i(t, t)
	for y in int(src.texture.get_height()) / t:
		for x in int(src.texture.get_width()) / t:
			src.create_tile(Vector2i(x, y))
	return src


## Période de la texture d'une planche : k pour k x k lignes de variantes.
func _periode(calque: TileMapLayer) -> int:
	var src: TileSetAtlasSource = calque.tile_set.get_source(0)
	return maxi(1, int(round(sqrt(src.get_atlas_grid_size().y))))


## Détails du sol (data/carte/generation.json « details ») : chaque planche est une ligne de cases
## de 32 px, de n'importe quelle longueur ; toutes les planches d'un terrain forment son choix.
func _construire_details() -> void:
	if sans_dessin:
		for id in Donnees.carte.get("details", {}):
			var dd: Dictionary = Donnees.carte["details"][id]
			if gen.index_terrain.has(id) and not dd.get("planches", []).is_empty():
				_choix_details[gen.index_terrain[id]] = {"densite": float(dd.get("densite", 0.1))}
		return
	var ts := TileSet.new()
	var t := int(case_u) * Donnees.ECHELLE_ART
	ts.tile_size = Vector2i(t, t)
	var conf: Dictionary = Donnees.carte.get("details", {})
	var id_src := 0
	for id in conf:
		if not gen.index_terrain.has(id):
			continue
		var d: Dictionary = conf[id]
		var choix: Array = []
		for chemin in d.get("planches", []):
			if Souffle.trop():
				await Souffle.pause()
			var src := _source(chemin, t)
			ts.add_source(src, id_src)
			for x in src.get_atlas_grid_size().x:
				for y in src.get_atlas_grid_size().y:
					choix.append([id_src, Vector2i(x, y)])
			id_src += 1
		if not choix.is_empty():
			_choix_details[gen.index_terrain[id]] = {"densite": float(d.get("densite", 0.1)), "choix": choix}
	_details = _calque_sol(ts, -1.0)


## Nappes du terrain t sur la case (gi, gj) : les coins couverts par t (ou par un terrain plus
## haut, qui la recouvre) où le bruit lent de la nappe passe son seuil. rives : coins qui touchent l'eau.
func _poser_nappes(t: int, gi: int, gj: int, c: Array, sommets: Dictionary, rives: int) -> void:
	for k in _nappes.size():
		var nd: Dictionary = _nappes[k]
		if nd["terrain"] != t:
			continue
		var masque := 0
		for b in 4:
			if c[b] < t or (nd["au_sec"] and rives & (1 << b)):
				continue
			var sv := Vector3i(gi + (b & 1), gj + (b >> 1), k)
			if not sommets.has(sv):
				# marge au-dessus du seuil ; près d'une frontière de climat, le seuil glisse avec la
				# température : les taches se serrent vers la frontière et se perdent en s'éloignant
				sommets[sv] = nd["bruit"].get_noise_2d(sv.x * case_u, sv.y * case_u) - _seuil_nappe(nd, sv.x, sv.y, sommets)
			if sommets[sv] > 0.0:
				masque |= 1 << b
		if masque != 0:
			var cq: TileMapLayer = nd["calque"]
			if not nd.has("periode"):
				nd["periode"] = _periode(cq)
			var p: int = nd["periode"]
			var rangee := posmod(gi, p) + p * posmod(gj, p)
			if nd.has("comme"):
				rangee = gen.variante_sol(nd["comme"], gi, gj, rangee)
			elif nd.has("wang"):
				rangee = gen.code_wang(k, gi, gj, nd["wang"])
			cq.set_cell(Vector2i(gi, gj), 0, Vector2i(masque, rangee))


func _seuil_nappe(nd: Dictionary, i: int, j: int, sommets: Dictionary) -> float:
	var cl: Dictionary = nd["climat"]
	if cl.is_empty():
		return nd["seuil"]
	var humide := cl.has("humidite")
	var st := Vector3i(i, j, -2 if humide else -1)
	if not sommets.has(st):
		sommets[st] = gen.humidite(i, j) if humide else gen.temperature(i, j)
	var tt: Array = cl["humidite"] if humide else cl["temperature"]
	return remap(clampf(sommets[st], tt[0], tt[1]), tt[0], tt[1], cl["seuil"][0], cl["seuil"][1])


func _objet_virtuel(id: String) -> Node2D:
	var o := ObjetCarte.new()
	o.invisible = true
	o.configurer(Donnees.objets[id], "_" + id, Vector2(-1e6, -1e6), self)
	add_child(o)
	return o


# ------------------------------------------------------------------ morceaux
func morceau_de(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / (case_u * n)), floori(p.y / (case_u * n)))


## Un endroit loin d'ici où le personnage ira peut-être d'un coup (l'intérieur de la grotte dont il
## s'approche) : ce qu'on y verra en arrivant se charge à l'avance, après ce qui l'entoure.
var bientot := Vector2(NAN, NAN)


func _voisins_de(p: Vector2) -> Array:
	var c := morceau_de(p)
	var res := []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			res.append(c + Vector2i(dx, dy))
	return res


## Le personnage arrive d'un coup en p : ce qui se voit est fini tout de suite (rien à faire si c'était
## chargé d'avance), le reste se charge et l'ancien lieu s'oublie image après image.
func arriver(p: Vector2) -> void:
	bientot = Vector2(NAN, NAN)
	var ici := _voisins_de(p)
	var suite := _en_attente
	_en_attente = suite.filter(func(a): return a[0] in ici)
	suite = suite.filter(func(a): return not (a[0] in ici))
	while not _en_attente.is_empty():
		_poser_suivant()
	_en_attente = suite
	for m in ici:
		if not morceaux.has(m):
			_charger(m)
	suivre(p)


## Vue d'en haut de la cité : le point regardé, loin du personnage (NAN : la caméra suit le personnage).
var regard := Vector2(NAN, NAN)


func point_vu() -> Vector2:
	return heros.position if is_nan(regard.x) else regard


## Charge les morceaux autour de p (le plus proche d'abord ; tout d'un coup si immediat) et oublie
## les lointains.
func suivre(p: Vector2, immediat := false) -> void:
	var c := morceau_de(p)
	_maj_masque_chaud(c)
	# tout est là et personne n'a changé de morceau : rien à refaire à chaque image
	var ailleurs: Array = autres_joueurs().map(func(h): return morceau_de(h.position))
	if not is_nan(theatre.x):               # notre armée, chez l'ennemi : sa carte reste là quand on regarde ailleurs
		ailleurs.append(morceau_de(theatre))
	var lieux := [c, bientot, morceaux.size()] + ailleurs
	if not immediat and str(lieux) == _lieux_suivis:
		return
	_lieux_suivis = ""
	var r := int(Donnees.carte.get("rayon_morceaux", 2))
	var voulus := {}
	for centre in [c] + ailleurs:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				voulus[centre + Vector2i(dx, dy)] = true
	if not immediat and not is_nan(bientot.x):
		for m in _voisins_de(bientot):
			voulus[m] = true
	# les morceaux lointains s'oublient un par image (tous d'un coup si immediat)
	for m in morceaux.keys():
		if not voulus.has(m):
			_decharger(m)
			if not immediat:
				break
	if immediat:
		_effacer_en_attente(1 << 40)
	if not immediat and _calcul == null and morceaux.size() == voulus.size() and voulus.keys().all(func(m): return morceaux.has(m)):
		_a_charger.clear()
		_lieux_suivis = str(lieux)
		return
	_a_charger.clear()
	if _calcul != null and (immediat or morceaux.has(_calcul_de) or not voulus.has(_calcul_de)):
		_oublier_calcul()
	for m in voulus:
		if not morceaux.has(m) and (_calcul == null or m != _calcul_de):
			_a_charger.append(m)
	_a_charger.sort_custom(func(a, b): return (a - c).length_squared() < (b - c).length_squared())
	if immediat:
		while not _a_charger.is_empty():
			_charger(_a_charger.pop_front())
	elif not _a_charger.is_empty():
		# celui du personnage tout de suite ; les autres un à la fois, une fois le précédent posé
		# (son sol par rangées et ses objets par lots, quelques millisecondes par image)
		if _a_charger[0] == c:
			_charger(_a_charger.pop_front())
		elif _en_attente.is_empty() and _calcul == null:
			_calcul_de = _a_charger.pop_front()
			_calcul = Souffle.Travail.new(gen.morceau_etale.bind(_calcul_de.x, _calcul_de.y))


var theatre := Vector2(NAN, NAN)       # le village que notre armée attaque (scripts/theatre.gd)
var _lieux_suivis := ""                 # où tout était déjà chargé, au dernier passage
var _calcul: Souffle.Travail = null     # le morceau qui se calcule par petites parts (jusqu'à 40 ms d'une traite)
var _calcul_de := Vector2i.ZERO


## Avance le calcul du prochain morceau ; une fois prêt, son sol et ses objets se posent dans les images suivantes.
func _calculer(budget_us: int) -> void:
	if _calcul.avancer(budget_us / 1000.0):
		var d: Dictionary = _calcul.resultat
		_calcul = null
		if not morceaux.has(_calcul_de):
			_charger(_calcul_de, true, d)


func _oublier_calcul() -> void:
	if _calcul != null:
		_calcul.abandonner()
		_calcul = null


func _exit_tree() -> void:
	_oublier_calcul()


## Ce qu'on voit a toujours son sol, même sur un appareil lent ou en vitesse ×2 (critique du 23/12 : de
## grands blocs bleus) : le sol des morceaux à l'écran se pose sans attendre son tour, et leurs objets
## passent devant ceux des autres.
func _finir_sol_en_vue() -> void:
	if _lieux_suivis != "" and _sol_du.is_empty():
		return
	var c := morceau_de(point_vu())
	var r := int(Donnees.carte.get("rayon_morceaux", 2))
	var vue := Rect2(point_vu(), Vector2.ZERO).grow(96.0) if en_3d() else _vue      # en 3D, personne ne voit ces tuiles : rien ne presse, sauf sous ses pieds
	var a := morceau_de(vue.position)
	var b := morceau_de(vue.end)
	var vus := {}
	for y in range(maxi(a.y, c.y - r), mini(b.y, c.y + r) + 1):
		for x in range(maxi(a.x, c.x - r), mini(b.x, c.x + r) + 1):
			var m := Vector2i(x, y)
			if not morceaux.has(m):
				_a_charger.erase(m)
				_charger(m, true)
			if _sol_du.has(m):
				vus[m] = true
	if vus.is_empty():
		return
	var devant := []
	var suite := []
	for e in _en_attente:
		if not vus.has(e[0]):
			suite.append(e)
		elif e[1] is int:
			_poser_rang(e[0], morceaux[e[0]], e[1])
		else:
			devant.append(e)
	_en_attente = devant + suite
	for m in vus:
		_sol_du.erase(m)


## Charge un à un les morceaux autour de p ; avancer(part de 0 à 1) est attendu après chacun.
func precharger(p: Vector2, avancer: Callable) -> void:
	var c := morceau_de(p)
	_maj_masque_chaud(c)
	var r := int(Donnees.carte.get("rayon_morceaux", 2))
	var total := (2 * r + 1) * (2 * r + 1)
	for k in total:
		var m := c + Vector2i(k % (2 * r + 1) - r, k / (2 * r + 1) - r)
		if not morceaux.has(m):
			await _charger_etale(m)
		await avancer.call(float(k + 1) / total)


## Charge le morceau m : tout de suite, ou (etale) son sol par rangées et ses objets par petits
## lots, image après image (_poser_en_attente), pour que la course ne saccade pas.
func _charger(m: Vector2i, etale := false, pret := {}) -> void:
	var d: Dictionary = gen.morceau(m.x, m.y) if pret.is_empty() else pret
	if _periodes.is_empty():
		for cq in _calques:
			_periodes.append(_periode(cq))
	var e := {"donnees": d, "noeuds": [], "solides": [], "rayon_solides": 0.0, "abris": [], "mobiles": [], "troupeaux": {}, "sommets": {}}
	morceaux[m] = e
	# revenu avant la fin de son effacement : son sol ne doit plus être effacé (ses anciens objets,
	# cachés, finissent d'être détruits)
	if not _a_effacer.is_empty():
		_a_effacer = _a_effacer.filter(func(a): return a[0] != m or a[1] is Array)
	_poser_eau(m, d)
	if cycle != null:
		e["chaud"] = _masque_morceau(d)
		_masque_sale = true
	if etale:
		# le sol par rangées et les objets par lots, dans les images qui viennent
		if not sans_dessin:
			_sol_du[m] = true
			for cj in n:
				_en_attente.append([m, cj])
		for o in d["objets"] + repousse.du_morceau(m):
			_en_attente.append([m, o])
		return
	for cj in 0 if sans_dessin else n:
		_poser_rang(m, e, cj)
	for o in d["objets"] + repousse.du_morceau(m):
		_poser(e, o)


## Charge le morceau m en partageant tout son travail entre les images (scripts/souffle.gd) : pendant la cinématique.
func _charger_etale(m: Vector2i) -> void:
	var d: Dictionary = await gen.morceau_etale(m.x, m.y)
	_charger(m, true, d)
	while not _en_attente.is_empty():
		_poser_suivant()
		if Souffle.trop():
			await Souffle.pause()


## Une rangée de cases du sol du morceau m (cj : rangée dans le morceau).
func _poser_rang(m: Vector2i, e: Dictionary, cj: int) -> void:
	if gen.dedans(Vector2(0, (m.y * n + cj) * case_u)):
		return      # une habitation : la pièce a son propre dessin (scripts/piece.gd)
	var d: Dictionary = e["donnees"]
	var cote: int = d["cote"]
	var ter: PackedByteArray = d["lit"]
	var eau: PackedByteArray = d["eau"]
	var rive: PackedByteArray = d["rive"]
	var sommets: Dictionary = e["sommets"]
	var sous_terre := gen.sous_terre(Vector2(0, (m.y * n + cj) * case_u))
	for ci in n:
		var gi := m.x * n + ci
		var gj := m.y * n + cj
		var k := (1 + cj) * cote + (1 + ci)
		var c := [ter[k], ter[k + 1], ter[k + cote], ter[k + cote + 1]]
		var bas: int = c.min()
		var rives := 0
		var mouille := false
		for b in 4:
			var kb := k + (b & 1) + (b >> 1) * cote
			mouille = mouille or eau[kb] != 0
			if rive[kb] != 0 or eau[kb] != 0:
				rives |= 1 << b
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
			var p: int = _periodes[t]
			_calques[t].set_cell(Vector2i(gi, gj), 0, Vector2i(masque, gen.variante_sol(t, gi, gj, posmod(gi, p) + p * posmod(gj, p))))
			_poser_nappes(t, gi, gj, c, sommets, rives)
		if sous_terre:
			_poser_parois(gi, gj)
		# un petit détail sur une part des cases pleines, tiré de la position et de la graine
		var haut: int = c.max()
		if bas == haut and not mouille and _choix_details.has(haut) and not nus.has(Vector2i(gi, gj)):
			var dd: Dictionary = _choix_details[haut]
			var h := hash([gen.graine, gi, gj]) & 0x7fffffff
			if float(h % 10000) / 10000.0 < dd["densite"]:
				var ch: Array = dd["choix"][(h / 10000) % dd["choix"].size()]
				_details.set_cell(Vector2i(gi, gj), ch[0], ch[1])


## Parois de la case (gi, gj), sous terre : ce qui pend du bord bas de la roche des cases au-dessus.
func _poser_parois(gi: int, gj: int) -> void:
	for p in _parois:
		var j: int = gj - int(p["plus_bas"])
		var masque := 0
		for b in 4:
			if gen.creux(gi + (b & 1), j + (b >> 1)) == GenerateurGrotte.ROCHE:
				masque |= 1 << b
		if masque == 0 or masque == 15:
			continue
		var cq: TileMapLayer = p["calque"]
		if not p.has("periode"):
			p["periode"] = (cq.tile_set.get_source(0) as TileSetAtlasSource).get_atlas_grid_size().y
		cq.set_cell(Vector2i(gi, gj), 0, Vector2i(masque, posmod(gi, int(p["periode"]))))


## Roche des grottes sous p, ou paroi qui se dresse juste au nord (elle cache le sol à son pied) :
## même raccord entre les coins que les tuiles.
func roche_bloque(p: Vector2) -> bool:
	if gen.dedans(p):
		return not gen.sol_piece(p, float(Donnees.interieurs.get("marge_corps_px", 4)))
	if not gen.sous_terre(p):
		return sur_une_paroi(p)
	var haut := float(Donnees.grottes.get("paroi_hauteur_px", 26))
	for dy in [0.0, haut / 3.0, haut * 2.0 / 3.0, haut]:
		if roche_en(p - Vector2(0, dy)):
			return true
	return false


## Une falaise du monde en relief (scripts/relief.gd), trop raide pour y marcher ou y bâtir.
func sur_une_paroi(p: Vector2) -> bool:
	return en_3d() and gen.monts != null and not gen.sous_terre(p) and gen.monts.paroi(p)


## Ce rectangle mord-il sur une falaise ?
func touche_une_paroi(r: Rect2) -> bool:
	if not en_3d() or gen.monts == null:
		return false
	var k := Vector2i((r.size / 14.0).ceil()).max(Vector2i.ONE)
	for j in k.y + 1:
		for i in k.x + 1:
			if sur_une_paroi(r.position + r.size * Vector2(float(i) / k.x, float(j) / k.y)):
				return true
	return false


## Le dessus de la roche des grottes couvre-t-il le point p ? (même courbe que ses tuiles)
func roche_en(p: Vector2) -> bool:
	var fx := p.x / case_u
	var fy := p.y / case_u
	var i := floori(fx)
	var j := floori(fy)
	var u := fx - i
	var v := fy - j
	u = u * u * (3 - 2 * u)
	v = v * v * (3 - 2 * v)
	var r := GenerateurGrotte.ROCHE
	var w := (float(gen.creux(i, j) == r) * (1 - u) + float(gen.creux(i + 1, j) == r) * u) * (1 - v) \
		+ (float(gen.creux(i, j + 1) == r) * (1 - u) + float(gen.creux(i + 1, j + 1) == r) * u) * v
	return w > 0.5


## Objets des morceaux chargés « par lots » : quelques millisecondes par image au plus.
## duree_image : durée vraie de l'image d'avant. Un appareil lent fait peu d'images : chacune en pose plus,
## pour que le monde avance aussi vite qu'ailleurs.
func _poser_en_attente(duree_image := 0.0) -> void:
	var t0 := Time.get_ticks_usec()
	var budget := _budget_chargement(duree_image)
	while not _en_attente.is_empty() and Time.get_ticks_usec() - t0 < budget:
		_poser_suivant()


## Microsecondes qu'une image donne au chargement du monde.
func _budget_chargement(duree_image: float) -> int:
	return int(maxf(float(Donnees.carte.get("chargement_ms_par_image", 3.0)) * 1000.0,
		minf(duree_image, 0.2) * 1e6 * float(Donnees.carte.get("chargement_part_image", 0.0)) * (0.5 if en_3d() else 1.0)))      # la 3D a ses propres travaux à faire tenir dans l'image


func _poser_suivant() -> void:
	var a: Array = _en_attente.pop_front()
	if morceaux.has(a[0]):
		if a[1] is int:
			_poser_rang(a[0], morceaux[a[0]], a[1])
			if a[1] == n - 1:
				_sol_du.erase(a[0])
		else:
			_poser(morceaux[a[0]], a[1])


func _poser(e: Dictionary, o: Dictionary) -> void:
	var noeuds: Array = e["noeuds"]
	var solides: Array = e["solides"]
	var troupeaux: Dictionary = e["troupeaux"]
	if o["id"] == "_reflet":
		var rf := Reflet.new()
		rf.position = o["pos"].round()
		rf.phase = fposmod(o["pos"].x * 0.37 + o["pos"].y * 0.11, 3.0)
		objets.add_child(rf)
		noeuds.append(rf)
		return
	if Donnees.sans_tas(o["id"]) or retires.has(o["cle"]) or repousse.reprendre_ancien(o):
		return
	# la place d'un bâtiment des voisins : la végétation n'y pousse pas (les bêtes passent)
	if vivant != null and vivant.reserve(o["pos"].round()) and not def_carte(o["id"]).has("comportement"):
		return
	if cite != null and cite.reserve(o["pos"]) and not def_carte(o["id"]).has("comportement") \
			and not def_carte(o["id"]).has("passage"):
		return
	# les pistes des caravanes restent dégagées
	if cite != null and cite.diplomatie != null and cite.diplomatie.caravanes.reserve(o["pos"], def_carte(o["id"])) \
			and not def_carte(o["id"]).has("comportement") and not def_carte(o["id"]).has("passage"):
		return
	# une tanière ne sort pas de terre au milieu d'un camp bâti avant elle, et nul ne s'installe dans une
	# grotte visitée quand elles n'avaient pas encore d'habitant attitré
	if o.has("emprise") and places.any(func(b): return is_instance_valid(b) and o["emprise"].has_point(b.position)):
		return
	if o.has("chez") and gen.grotte_ancienne(o["chez"]):
		return
	var obj := _creer(o["id"], o["cle"], o["pos"])
	obj.biome = o.get("biome", "")
	obj.habitee = o.get("habitee", "")
	if o.has("taniere"):
		obj.loger(o["taniere"], o.get("dedans", false))
		obj.piste = o.get("piste", [])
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
		# (une bête quitte son morceau : aussi loin qu'elle soit, ses voisins la regardent)
		e["rayon_solides"] = 1.0e6 if obj.def.has("comportement") else maxf(e["rayon_solides"], obj.rayon_solide)
	if obj.def.has("comportement") or obj.def.has("aquatique"):
		e["mobiles"].append(obj)
	if obj.def.has("abri"):
		e["abris"].append(obj)


func _decharger(m: Vector2i) -> void:
	var e: Dictionary = morceaux[m]
	if not _en_attente.is_empty():
		_en_attente = _en_attente.filter(func(a): return a[0] != m)
	# l'état des objets est gardé tout de suite ; ils disparaissent aussitôt, mais ne sont détruits
	# (et leur sol effacé) que par petits bouts, dans les images qui viennent (_effacer_en_attente)
	var lot: Array = []
	for o in e["noeuds"]:
		if is_instance_valid(o):
			if o is ObjetCarte and o.cle != "":
				noter_etat(o)
			o.visible = false
			o.process_mode = Node.PROCESS_MODE_DISABLED
			lot.append(o)
			if lot.size() >= LOT_DESTRUCTION:
				_a_effacer.append([m, lot])
				lot = []
	if not lot.is_empty():
		_a_effacer.append([m, lot])
	for cj in 0 if sans_dessin else n:
		_a_effacer.append([m, cj])
	_oter_eau(m)
	morceaux.erase(m)
	_sol_du.erase(m)


## Une mine avance (scripts/gisements.gd) : ses galeries se recreusent, et les morceaux déjà à l'écran se refont.
func refaire_la_galerie(rang: int) -> void:
	gen.oublier_galerie(rang)
	for m in morceaux.keys():
		var milieu := (Vector2(m) + Vector2(0.5, 0.5)) * n * case_u
		if not gen.sous_terre(milieu) or gen.rang_grotte(milieu) != rang:
			continue
		_decharger(m)
		for a in _a_effacer:
			if a[0] == m and a[1] is Array:
				for o in a[1]:
					if is_instance_valid(o):
						o.queue_free()
		_a_effacer = _a_effacer.filter(func(a): return a[0] != m)
		for calque in _sol:
			for cj in n:
				for ci in n:
					calque.erase_cell(Vector2i(m.x * n + ci, m.y * n + cj))
		_charger(m)
		if en_3d():
			vue3d.a_refaire[m] = true


## Détruit les objets et efface le sol des morceaux oubliés, quelques millisecondes par image.
func _effacer_en_attente(budget_us: int) -> void:
	var t0 := Time.get_ticks_usec()
	while not _a_effacer.is_empty() and Time.get_ticks_usec() - t0 < budget_us:
		var a: Array = _a_effacer.pop_front()
		var m: Vector2i = a[0]
		if a[1] is Array:
			for o in a[1]:
				if is_instance_valid(o):
					o.queue_free()
			continue
		# une rangée, calque par calque : reprise au calque suivant si le temps manque
		var gj: int = m.y * n + a[1]
		var k: int = a[2] if a.size() > 2 else 0
		while k < _sol.size():
			var c: TileMapLayer = _sol[k]
			for ci in n:
				c.erase_cell(Vector2i(m.x * n + ci, gj))
			k += 1
			if k < _sol.size() and Time.get_ticks_usec() - t0 >= budget_us:
				_a_effacer.push_front([m, a[1], k])
				return


func _creer(id: String, cle: String, pos: Vector2) -> Node2D:
	var d := def_carte(id)
	var o: ObjetCarte = load("res://scripts/bete_elevee.gd").new() if d.has("elevage") else ObjetCarte.new()
	objets.add_child(o)
	o.configurer(d, cle, pos, self)
	_teinter(o)
	_asseoir(o)
	return o


# ------------------------------------------------------------------ saisons
## Branche le cycle du jour et des saisons (scripts/cycle_jour.gd) : son matériau d'échange de
## couleurs teinte le sol et tout ce qui pousse ou est bâti (pas les bêtes ni les humains).
func brancher_cycle(c: Node) -> void:
	cycle = c
	for calque in _sol:
		calque.material = c.materiau_sol(calque.get_meta("tapis"))
	champs.brancher_cycle(c)
	if _sentiers:
		_sentiers.material = c.materiau_saison
	for o in _tous():
		if is_instance_valid(o) and o.has_method("maj_saison"):
			_teinter(o)
	_centre_masque = Vector2i(1 << 30, 0)
	if heros:
		_maj_masque_chaud(morceau_de(heros.position))


func _teinter(o: Node) -> void:
	if cycle == null or o.def.has("comportement") or o.def.has("aquatique") or o.sprite == null:
		return
	var toits: Array = Donnees.saisons.get("neige", {}).get("toits", [])
	var toit: bool = (str(o.def.get("categorie", "")) in toits or o.def["id"] in toits) \
		and not Enceinte.famille(str(o.def.get("cloture", {}).get("famille", ""))).get("au_sol", false)      # un canal est au ras du sol
	o.material = cycle.materiau_toit() if toit else cycle.materiau_saison
	o.sprite.use_parent_material = true


## Masque des zones chaudes autour du morceau c (désert, savane : l'hiver n'y blanchit rien), un
## pixel pour 2 x 2 cases, transmis au cycle. Chaque morceau calcule son bout de masque une fois, à
## son chargement (_masque_morceau) ; ici on ne fait que les assembler (rapide, même en courant).
func _maj_masque_chaud(c: Vector2i) -> void:
	if cycle == null:
		return
	if c == _centre_masque and not _masque_sale:
		return
	_centre_masque = c
	_masque_sale = false
	var r := int(Donnees.carte.get("rayon_morceaux", 2))
	var bout := n / PAS_MASQUE
	var cote := (2 * r + 1) * bout
	var i0 := (c.x - r) * n
	var j0 := (c.y - r) * n
	var img := Image.create(cote, cote, false, Image.FORMAT_L8)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var e: Dictionary = morceaux.get(c + Vector2i(dx, dy), {})
			if e.has("donnees") and not e.has("chaud"):
				e["chaud"] = _masque_morceau(e["donnees"])
			if e.has("chaud"):
				img.blit_rect(e["chaud"], Rect2i(0, 0, bout, bout), Vector2i(dx + r, dy + r) * bout)
	# lisière fondue : la neige se perd en plaques vers la terre chaude (saison.gdshader), jamais
	# sur une ligne nette
	img.resize(cote / FONDU_MASQUE, cote / FONDU_MASQUE, Image.INTERPOLATE_BILINEAR)
	img.resize(cote, cote, Image.INTERPOLATE_BILINEAR)
	cycle.maj_masque(ImageTexture.create_from_image(img),
		Rect2((Vector2(i0, j0) - Vector2(PAS_MASQUE, PAS_MASQUE) * 0.5) * case_u, Vector2(cote, cote) * PAS_MASQUE * case_u))


## Bout de masque chaud d'un morceau, tiré de ses propres sommets : chaud si la plupart des sommets
## voisins le sont (un sommet isolé de savane, aux lisières fondues, ne fait pas un carré vert au
## milieu de la neige). Les voisins hors du morceau sont pris au bord.
func _masque_morceau(d: Dictionary) -> Image:
	if _chauds.is_empty():
		for b in Donnees.biomes.get("biomes", {}):
			_chauds[b] = int(Donnees.biomes["biomes"][b].get("climat", {}).get("chaleur", 0)) > 0 \
				or Donnees.biomes["biomes"][b].get("sans_neige", false)
	var bout := n / PAS_MASQUE
	var cote: int = d["cote"]
	var biomes: Array = d["biomes"]
	var img := Image.create(bout, bout, false, Image.FORMAT_L8)
	var autour := [Vector2i(0, 0), Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]
	for y in bout:
		for x in bout:
			var nb := 0
			for a in autour:
				var di := clampi(1 + x * PAS_MASQUE + a.x, 0, cote - 1)
				var dj := clampi(1 + y * PAS_MASQUE + a.y, 0, cote - 1)
				var b: String = biomes[dj * cote + di]
				# eau et rivages n'ont pas de climat à eux : celui du pays (une côte de désert reste sans neige)
				if _chauds.get(b, false) or (b in ["cote", "mer", "lac", "riviere", "fleuve"] and gen.temperature(int(d["i0"]) + di, int(d["j0"]) + dj) > 0.18):
					nb += 1
			if nb >= 3:
				img.set_pixel(x, y, Color.WHITE)
	return img


## De combien glisse le sol quand le doigt va de a à b (écran).
func glisse(a: Vector2, b: Vector2) -> Vector2:
	return vue3d.glisse(a, b) if en_3d() else (a - b) / get_canvas_transform().get_scale()


## Largeur du pays que montre l'écran, en unités du monde.
func large_vue() -> float:
	if en_3d():
		var e := get_viewport_rect().size
		return vue3d.recul * 2.0 * tan(deg_to_rad(vue3d.camera.fov) / 2.0) * e.aspect() * vue3d.U
	return get_viewport_rect().size.x / get_canvas_transform().get_scale().x


var _t_reflets := 0.0
var _pas_reflets := 0.0


## La 3D est-elle à l'écran ? 
func en_3d() -> bool:
	return vue3d != null and vue3d.active


## Place à l'écran d'un point du monde, « haut » unités au-dessus du sol. Toute l'interface passe par ici.
func vers_ecran(p: Vector2, haut := 0.0) -> Vector2:
	if en_3d():
		return vue3d.vers_ecran(p, haut)
	return get_canvas_transform() * (p - Vector2(0, haut))


## Place à l'écran d'un rectangle du monde posé debout : en 3D, son bord bas est au sol et sa hauteur monte.
func rect_ecran(r: Rect2) -> Rect2:
	if not en_3d():
		return get_canvas_transform() * r
	var pied := Vector2(r.get_center().x, r.end.y)
	var e := Rect2(vers_ecran(pied), Vector2.ZERO)
	return e.expand(vers_ecran(pied, r.size.y)).expand(vers_ecran(Vector2(r.position.x, r.end.y))).expand(vers_ecran(Vector2(r.end.x, r.end.y)))


## Point du monde sous un point de l'écran ; en 3D, sur une chose, c'est le milieu de son dessin.
func vers_monde(q: Vector2, viser := true) -> Vector2:
	if en_3d():
		return vue3d.point_vise(q) if viser else vue3d.vers_monde(q)
	return get_canvas_transform().affine_inverse() * q


func _process(delta: float) -> void:
	if en_3d():
		var portee := 560.0 * lerpf(1.0, vue3d.finesse, 0.55) if is_nan(regard.x) else 900.0
		_vue = Rect2(point_vu(), Vector2.ZERO).grow(portee)      # on voit de tous les côtés
	else:
		_vue = (get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(96.0)
	_suivre_au_loin(delta)
	if heros:
		suivre(point_vu())
		_finir_sol_en_vue()
		atlas.decouvrir(point_vu())
		_maj_lieu()
	# un seul de ces travaux par image : tous à la fois, ils faisaient sauter des images à chaque morceau franchi
	var duree := delta / maxf(0.01, Engine.time_scale)
	if not _en_attente.is_empty():
		_poser_en_attente(duree)
	elif _calcul != null:
		_calculer(_budget_chargement(duree))
	elif not _a_effacer.is_empty():
		_effacer_en_attente(_budget_chargement(duree) / 2)
	elif not repousse.avancer():
		atlas.travailler(1500)
	# reflets de l'eau : une seule horloge, quelques fois par seconde
	_t_reflets += delta
	_pas_reflets += delta
	if _pas_reflets >= 0.2:
		_pas_reflets = 0.0
		get_tree().call_group("reflets", "maj", _t_reflets)
	# nouvelle saison : les plantes à fruits se dépouillent ou se couvrent de fruits
	var s: String = Etat.saison().get("id", "")
	if s != _saison:
		_saison = s
		for o in _tous():
			if is_instance_valid(o) and o.has_method("maj_saison"):
				o.maj_saison()


# ------------------------------------------------------------------ sous terre
var _lumiere_portee: Node2D = null     # torche du personnage dirigé (scripts/lumiere_portee.gd)


func sous_terre(p: Vector2) -> bool:
	return gen.sous_terre(p)


# ------------------------------------------------------------------ dans les habitations
var interieurs: Node = null            # ce qu'on y fait (scripts/interieurs.gd), tenu par la partie
var _piece: Node2D = null              # la pièce où se tient le personnage dirigé (scripts/piece.gd)


func dedans(p: Vector2) -> bool:
	return gen.dedans(p)


## Ni dans une grotte ni sous un toit : p est au grand air.
func au_grand_air(p: Vector2) -> bool:
	return not gen.sous_terre(p) and not gen.dedans(p)


## Le lieu où est p : le grand air, une grotte, une pièce (deux lieux différents ne se voient pas).
func lieu(p: Vector2) -> Vector2i:
	return Vector2i(gen.rang_grotte(p), gen.rang_interieur(p))


## Où est p pour qui regarde le monde : chez soi, c'est devant sa porte.
func position_dehors(p: Vector2) -> Vector2:
	var rang := gen.rang_interieur(p)
	if rang < 0:
		return p
	var e: Dictionary = gen.interieurs[rang]
	var d := Vector2(0, float(Donnees.interieurs["porte"]["dehors_px"]))
	return Vector2(float(e["x"]), float(e["y"])) + (d.rotated(float(e.get("tour", 0.0))) if en_3d() else d)


## Par où l'on sort, d'une grotte ou d'une habitation.
func issue(p: Vector2) -> Vector2:
	return gen.porte(gen.rang_interieur(p)) if gen.dedans(p) else gen.galerie(gen.rang_grotte(p)).sortie


## La pièce où entre le personnage dirigé se dessine, celle qu'il quitte s'efface.
func _maj_piece() -> void:
	var rang := gen.rang_interieur(heros.position)
	if not gen.plan(rang).is_empty():
		rang = -1                          # un étage n'existe qu'en relief : rien à peindre à plat
	elif rang >= 0 and not Donnees.interieurs["batiments"].has(str(gen.interieurs[rang]["id"])):
		rang = -1                          # un grand bâtiment qui n'a pas de pièce à plat
	var id := str(gen.interieurs[rang]["id"]) if rang >= 0 else ""
	if _piece != null and (_piece.rang != rang or _piece.id != id):
		_piece.queue_free()
		_piece = null
	if _piece == null and rang >= 0:
		_piece = preload("res://scripts/piece.gd").new()
		_piece.preparer(self, rang, id)
		add_child(_piece)


## Sous terre, il fait noir à toute heure (data/carte/grottes.json « obscurite ») ; la torche en main
## éclaire, dans les galeries comme la nuit dehors.
func _maj_lieu() -> void:
	var o: Dictionary = Donnees.grottes.get("obscurite", {})
	if o.is_empty():
		return
	_maj_piece()
	var dessous := sous_terre(heros.position)
	if cycle != null:
		cycle.obscurite = Color.html("#" + str(o.get("teinte", "3a3846"))) if dessous else (_piece.teinte() if _piece != null else null)
	if _lumiere_portee == null:
		_lumiere_portee = preload("res://scripts/lumiere_portee.gd").new()
		_lumiere_portee.carte = self
		add_child(_lumiere_portee)


# ------------------------------------------------------------------ terrain
var _sommets_loin: Dictionary = {}      # sommets calculés hors des morceaux chargés


## [rang du terrain, eau (0 terre, 1 lac, 2 mer, 3 rivière, 4 fleuve), biome, niveau de l'eau] du sommet (i, j).
func sommet(i: int, j: int) -> Array:
	var m := Vector2i(floori(float(i) / n), floori(float(j) / n))
	if morceaux.has(m):
		var d: Dictionary = morceaux[m]["donnees"]
		var k: int = (j - d["j0"]) * int(d["cote"]) + (i - d["i0"])
		return [d["terrains"][k], d["eau"][k], d["biomes"][k], d["niveau"][k]]
	# hors des morceaux chargés (villageois restés au camp pendant que le meneur explore) : le calcul
	# est lourd, on le garde
	var c := Vector2i(i, j)
	var garde = _sommets_loin.get(c)
	if garde != null:
		return garde
	if _sommets_loin.size() > 20000:
		_sommets_loin.clear()
	var s := gen.sommet_brut(i, j)
	var res := [s[0], GenerateurCarte.CODES_EAU[s[2]], s[1], gen.niveau]
	if s[2] != "" and res[3] <= 0.0:      # sous terre, l'eau n'a pas de courbe
		res[3] = 1.0
	_sommets_loin[c] = res
	return res


## Eau sous le point p : 0 terre, 1 lac, 2 mer, 3 rivière, 4 fleuve. Même rive que l'image
## (assets/shaders/eau.gdshader) : où le niveau s'annule entre les quatre coins de la case, à un ou deux pixels près.
func eau_a(p: Vector2) -> int:
	var fx := p.x / case_u
	var fy := p.y / case_u
	var i := floori(fx)
	var j := floori(fy)
	var u := fx - i
	var v := fy - j
	var m := Vector2i(floori(float(i) / n), floori(float(j) / n))
	if morceaux.has(m) and i - m.x * n < n - 1 and j - m.y * n < n - 1:      # le cas courant : la case entière est dans un morceau
		var d: Dictionary = morceaux[m]["donnees"]
		var cote: int = d["cote"]
		var k: int = (j - int(d["j0"])) * cote + i - int(d["i0"])
		var e: Variant = d["eau"]
		var a0: int = e[k]
		var a1: int = e[k + 1]
		var a2: int = e[k + cote]
		var a3: int = e[k + cote + 1]
		if a0 + a1 + a2 + a3 == 0:
			return 0
		var niv: PackedFloat32Array = d["niveau"]
		if lerpf(lerpf(niv[k], niv[k + 1], u), lerpf(niv[k + cote], niv[k + cote + 1], u), v) <= 0.0:
			return 0
		for c in [2, 1, 4, 3]:
			if a0 == c or a1 == c or a2 == c or a3 == c:
				return c
		return 0
	var s00 := sommet(i, j)
	var s10 := sommet(i + 1, j)
	var s01 := sommet(i, j + 1)
	var s11 := sommet(i + 1, j + 1)
	if s00[1] + s10[1] + s01[1] + s11[1] == 0 \
			or lerpf(lerpf(s00[3], s10[3], u), lerpf(s01[3], s11[3], u), v) <= 0.0:
		return 0
	var codes := [s00[1], s10[1], s01[1], s11[1]]
	for c in [2, 1, 4, 3]:
		if c in codes:
			return c
	return 0


## Ce rectangle touche-t-il l'eau, même d'un coin ou d'une flaque ? Tout ce qui se bâtit le demande
## (Axel, 24/12 : « Il ne doit pas être possible de construire dans l'eau »).
func touche_l_eau(r: Rect2) -> bool:
	var a := Vector2i((r.position / case_u).floor())
	var b := Vector2i((r.end / case_u).floor()) + Vector2i.ONE
	var mouille := false
	for j in range(a.y, b.y + 1):
		for i in range(a.x, b.x + 1):
			mouille = mouille or sommet(i, j)[1] != 0
	if touche_une_paroi(r):       # une falaise non plus ne porte pas de maison
		return true
	if not mouille:               # le cas courant : aucune eau autour, rien à sonder
		return false
	var n := Vector2i((r.size / 3.0).ceil()).max(Vector2i.ONE)
	for j in n.y + 1:
		for i in n.x + 1:
			if eau_a(r.position + r.size * Vector2(float(i) / n.x, float(j) / n.y)) != 0:
				return true
	# la rive est une courbe : une pointe d'eau peut passer entre deux sondes, mais elle entre par le bord
	var fin := Vector2i(r.size.ceil()).max(Vector2i.ONE)
	for i in fin.x + 1:
		var x := r.position.x + r.size.x * i / fin.x
		if eau_a(Vector2(x, r.position.y)) != 0 or eau_a(Vector2(x, r.end.y)) != 0:
			return true
	for j in fin.y + 1:
		var y := r.position.y + r.size.y * j / fin.y
		if eau_a(Vector2(r.position.x, y)) != 0 or eau_a(Vector2(r.end.x, y)) != 0:
			return true
	return false


## Eau qu'on ne peut pas traverser à pied (lac, mer, grand fleuve) ; la petite rivière se passe
## à gué, lentement.
func eau_bloque(p: Vector2) -> bool:
	var e := eau_a(p)
	return e == 1 or e == 2 or e == 4


## L'objet que montre la flèche du guide : un arbre qui le cache devient translucide (critique du 23/12).
var a_voir: Node2D = null


## Le point sec le plus proche de p, à r au plus (p lui-même s'il est sec) ; Vector2.INF s'il n'y en a pas.
func au_sec(p: Vector2, r: float) -> Vector2:
	if eau_a(p) == 0 and eau_a(p.round()) == 0:      # un objet se pose au pixel près
		return p
	var d := 6.0
	while d <= r:
		for i in 16:
			var q := (p + Vector2.from_angle(TAU * i / 16.0) * d).round()
			# le pied seul ne suffit pas : l'objet entier (une dizaine d'unités) tient sur la rive
			if [Vector2.ZERO, Vector2(8, 0), Vector2(-8, 0), Vector2(0, -6), Vector2(0, 4)].all(func(e): return eau_a(q + e) == 0):
				return q
		d += 6.0
	return Vector2.INF


func biome_a(p: Vector2) -> String:
	return sommet(roundi(p.x / case_u), roundi(p.y / case_u))[2]


## Biome dont p a le climat et le temps : le sien, sauf si son terrain en suit un autre (« climat_de »
## de data/carte/generation.json : les neiges éternelles des sommets, où il neige même l'été).
func biome_climat_a(p: Vector2) -> String:
	var s := sommet(roundi(p.x / case_u), roundi(p.y / case_u))
	return str(gen.terrains[s[0]].get("climat_de", s[2]))


## Facteur de vitesse du terrain sous p (marais, neige, gué… ralentissent).
func vitesse_a(p: Vector2) -> float:
	var e := eau_a(p)
	if e != 0 and sur_pont(p):
		return allure_du_temps(biome_climat_a(p))
	if e == 3:
		return float(Donnees.carte.get("gue_vitesse", 0.5))
	# une voile, une boussole au sac poussent l'embarcation (navigation.voile, navigation.boussole)
	if e == 1 or e == 2:
		var f := 1.0
		var nav: Dictionary = Donnees.carte.get("navigation", {})
		for cle in ["voile", "boussole"]:
			var aide: Dictionary = nav.get(cle, {})
			if not aide.is_empty() and Etat.quantite_sac(str(aide.get("ressource", ""))) > 0:
				f *= float(aide.get("facteur", 1.0))
		if f != 1.0:
			var t0: int = sommet(roundi(p.x / case_u), roundi(p.y / case_u))[0]
			return float(gen.terrains[t0].get("vitesse", 1.0)) * f
	var t: int = sommet(roundi(p.x / case_u), roundi(p.y / case_u))[0]
	var v := float(gen.terrains[t].get("vitesse", 1.0)) * allure_du_temps(biome_climat_a(p))
	if en_3d() and vue3d.formes.fourre(p):
		v *= float(Donnees.vue3d["demarche"]["fourre"])
	# voies pavées du camp (bloc camp « vitesse_pres_du_camp ») : plus vite à portée du feu
	var vc := float(Etat.camp_effets.get("vitesse_pres_du_camp", 1.0))
	if vc != 1.0 and p.distance_to(Etat.camp_effets.get("centre", Vector2.INF)) < float(Donnees.camp.get("rayon_camp_px", 200)):
		v *= vc
	elif cite != null:
		v *= cite.routes.vitesse(p)
	return v


func _pays_chaud(biome: String) -> bool:
	if _chauds.is_empty():
		for b in Donnees.biomes["biomes"]:
			_chauds[b] = int(Donnees.biomes["biomes"][b].get("climat", {}).get("chaleur", 0)) > 0 \
				or Donnees.biomes["biomes"][b].get("sans_neige", false)
	return _chauds.get(biome, false)


## La neige de l'hiver couvre-t-elle le sol en p (« traces_pas » : saisons_neige, neige_tenue, sans_neige) ?
## Jamais dans les pays chauds, ni sous terre.
func neige_d_hiver(p: Vector2) -> bool:
	var tp: Dictionary = Donnees.carte.get("traces_pas", {})
	var s := sommet(roundi(p.x / case_u), roundi(p.y / case_u))
	return str(Etat.saison().get("id", "")) in tp.get("saisons_neige", []) \
		and Etat.avancement_saison() >= float(tp.get("neige_tenue", 0.5)) \
		and not gen.terrains[s[0]]["id"] in tp.get("sans_neige", []) and not _pays_chaud(s[2]) and not gen.sous_terre(p)


## L'hiver cache-t-il ici les fleurs et les champignons (data/saisons.json « neige ») ?
func fane_l_hiver(p: Vector2) -> bool:
	return Etat.saison().get("neige", false) and not _pays_chaud(biome_a(p)) and not gen.sous_terre(p)


## Le sol de l'atelier quand on fabrique en p (data/ambiance, « atelier ») : la neige de l'hiver, sinon ce
## que dit « sol_par_terrain » pour « biome/terrain », le terrain, ou le biome (sur l'eau).
func sol_atelier(p: Vector2, decor: Dictionary) -> String:
	var s := sommet(roundi(p.x / case_u), roundi(p.y / case_u))
	var terrain: Dictionary = gen.terrains[s[0]]
	if not terrain.has("eau") and neige_d_hiver(p):
		return str(decor.get("sol_neige", ""))
	var par: Dictionary = decor.get("sol_par_terrain", {})
	for cle in ["%s/%s" % [s[2], terrain["id"]], terrain["id"], s[2]]:
		if par.has(cle):
			return str(par[cle])
	return ""


## Trace de pas laissée en p (data/carte/generation.json « traces_pas ») : selon le sol (neige,
## sable, vase), la neige de l'hiver sur les terres qui ne sont pas chaudes, la terre détrempée
## après la pluie. "" : le sol ne garde rien (herbe sèche, roche, eau).
func trace_de_pas(p: Vector2) -> String:
	var tp: Dictionary = Donnees.carte.get("traces_pas", {})
	if tp.is_empty() or eau_a(p) != 0:
		return ""
	var s := sommet(roundi(p.x / case_u), roundi(p.y / case_u))
	var terrain: String = gen.terrains[s[0]]["id"]
	var id: String = tp.get("terrains", {}).get(terrain, "")
	if neige_d_hiver(p):
		return str(tp.get("neige", id))
	var chaud := _pays_chaud(s[2])
	if id == "" and not chaud and not terrain in tp.get("sans_neige", []) and not terrain in tp.get("sans_boue", []):
		var m := Etat.meteo(biome_climat_a(p))
		if str(m.get("id", "")) in tp.get("meteo_boue", []) and float(m.get("force", 0.0)) >= 0.5:
			return str(tp.get("boue", ""))
	return id


## Point où une flaque peut se former après la pluie : terre (ni eau, ni sable, ni roche nue).
func flaque_possible(p: Vector2) -> bool:
	if eau_a(p) != 0 or not libre(p, 6.0):
		return false
	var s := sommet(roundi(p.x / case_u), roundi(p.y / case_u))
	return not gen.terrains[s[0]]["id"] in Donnees.carte.get("flaques", {}).get("sans", [])


## La neige et la boue ralentissent la marche : « vitesse » de la saison (data/saisons.json) et du
## temps qu'il fait (data/meteo.json, selon sa force).
func allure_du_temps(biome: String) -> float:
	var f := float(Etat.saison().get("vitesse", 1.0))
	var m := Etat.meteo(biome)
	if m.has("vitesse"):
		f *= lerpf(1.0, float(m["vitesse"]), float(m["force"]))
	return f


## Abri à portée de p (feu, grotte, hutte, source chaude, arbre en feu : objets dont l'abri a un
## rayon). Les abris se cumulent au mieux : le froid retiré est celui du plus chaud, la protection
## contre la pluie et la neige vient de n'importe lequel (un feu sous l'auvent d'une grotte chauffe et
## abrite). « rechauffe » : le feu le plus chaud qui rend des forces à qui a froid. {} si aucun.
func abri_ici(p: Vector2) -> Dictionary:
	var out := {}
	var retire := 0
	var chaud := -1
	if gen.dedans(p):
		# sous un toit : ni pluie ni neige, et les murs retiennent leur part de froid et de chaud
		var rang := gen.rang_interieur(p)
		out["meteo"] = true
		out["chaleur_retire"] = int(gen.piece(rang).get("chaleur_retire", 0))
		retire = int(Donnees.objets.get(str(gen.interieurs[rang]["id"]), {}).get("abri", {}).get("froid_retire", 0)) if rang >= 0 else 0
	for o in _abris():
		if not is_instance_valid(o) or not o.has_method("abri"):
			continue
		var ab: Dictionary = o.abri()
		if ab.is_empty() or o.position.distance_to(p) > float(ab.get("rayon_px", 30)):
			continue
		var r := int(ab.get("froid_retire", 0))
		retire = maxi(retire, r)
		if ab.get("meteo", false):
			out["meteo"] = true
		if ab.has("rechauffe") and r > chaud:
			chaud = r
			out["rechauffe"] = ab["rechauffe"]
			out["message"] = ab.get("message", "")
	if retire > 0:
		out["froid_retire"] = retire
	return out


## Objets qui peuvent abriter ou réchauffer : ceux dont la déclaration a un « abri », et les arbres
## en feu. Tenus à part au chargement des morceaux : parcourir toute la carte pour chaque membre,
## deux fois par seconde, faisait saccader le jeu dès que la tribu grandissait (Axel, 21/12).
func _abris() -> Array:
	var res := []
	for e in morceaux.values():
		res.append_array(e["abris"])
	for liste in [places, vivant.noeuds if vivant != null else []]:
		for o in liste:
			if is_instance_valid(o) and "def" in o and o.def.has("abri"):
				res.append(o)
	for o in embrases.keys():
		if not is_instance_valid(o) or not o.en_feu():
			embrases.erase(o)
		elif not o.def.has("abri"):
			res.append(o)
	return res


## Climat ressenti en p : biome, saison, temps qu'il fait, abri proche (Etat.climat_compose).
func climat_a(p: Vector2) -> Dictionary:
	return Etat.climat_compose(_biome_ressenti(p), abri_ici(p))


## Le climat d'une habitation est celui du pays où elle est bâtie (ses murs l'adoucissent : abri_ici).
func _biome_ressenti(p: Vector2) -> String:
	var rang := gen.rang_interieur(p)
	return str(gen.interieurs[rang]["biome"]) if rang >= 0 else biome_climat_a(p)


## Chaleur d'un feu qui rend des forces en p : {besoin, par_s, message} si un feu proche réchauffe
## quelqu'un qui aurait froid sans lui, sinon {}.
func rechauffe_a(p: Vector2) -> Dictionary:
	var ab := abri_ici(p)
	if not ab.has("rechauffe") or int(Etat.climat_compose(_biome_ressenti(p)).get("froid", 0)) <= 0:
		return {}
	var r: Dictionary = ab["rechauffe"].duplicate()
	if not r.has("message"):
		r["message"] = ab.get("message", "")
	return r


## Vrai si un corps de rayon r peut se tenir en p : pas d'eau, pas d'élément solide.
func libre(p: Vector2, r: float, ignore: Node = null) -> bool:
	if roche_bloque(p):
		return false
	var en3 := en_3d()
	if eau_bloque(p) and not sur_pont(p) and not (ignore != null and "membre_id" in ignore and (embarcation_a(p) != "" or en3 and ignore.peut_nager(p))):
		return false
	if en3 and not vue3d.formes.libre(p, r, ignore):
		return false               # en 3D, le contour vrai de ce qu'on voit
	var m := morceau_de(p)
	var cote := case_u * n
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var e = morceaux.get(m + Vector2i(dx, dy))
			if e == null:
				continue
			# un morceau voisin ne compte que si p est près de son bord
			if (dx != 0 or dy != 0) and not Rect2(Vector2(m + Vector2i(dx, dy)) * cote, Vector2(cote, cote)).grow(r + e["rayon_solides"]).has_point(p):
				continue
			for o in e["solides"]:
				if not is_instance_valid(o):
					continue
				var d: Vector2 = p - o.position
				d.y *= 2.0       # emprise au sol aplatie (vue 3/4)
				# la distance d'abord : elle écarte presque tout, à moindre frais (20 appels par image)
				if d.length() < r + o.rayon_solide and o != ignore and o.visible and not (en3 and (o.rayon_3d > 0.0 or vue3d.se_franchit(o))):
					return false
	for o in _poses_solides:
		if is_instance_valid(o) and o != ignore and o.rayon_solide > 0.0 and not (en3 and (o.rayon_3d > 0.0 or vue3d.se_franchit(o))):
			var d: Vector2 = p - o.position
			d.y *= 2.0
			if d.length() < r + o.rayon_solide:
				return false
	if vivant != null:
		for o in vivant.noeuds:
			if is_instance_valid(o) and o != ignore and o.rayon_solide > 0.0 and not (en3 and (o.rayon_3d > 0.0 or vue3d.se_franchit(o))):
				var d: Vector2 = p - o.position
				d.y *= 2.0
				if d.length() < r + o.rayon_solide:
					return false
	if enceinte.bloque(p, r, ignore):
		return false
	return cite == null or en3 or not cite.bloque(p, r)      # en 3D, les murs de la ville ont leur contour vrai


# ------------------------------------------------------------------ eau : bords, ponts, embarcations
var ponts: Array = []                   # [a, b] : tabliers posés d'une rive à l'autre
var quais: Array = []                   # [a, b] : le ponton du port, où l'on marche aussi (scripts/marine.gd)
var _bords_signales := {}
var _defs_carte: Dictionary = {}       # définitions vues par la carte (apparence, rochers à casser)


## Un membre bute sur une eau qu'il ne peut pas passer : cela éclaire pont, radeau ou pirogue
## (événements « bord_riviere », « bord_lac », « bord_mer », comme dans la vue de côté).
func signaler_bord(p: Vector2) -> void:
	var noms: Dictionary = Donnees.carte.get("bords", {})
	var type: String = noms.get(str(eau_a(p)), "")
	if type == "":
		return
	var maintenant := Etat.temps_jeu
	if maintenant - float(_bords_signales.get(type, -100.0)) < 20.0:
		return
	_bords_signales[type] = maintenant
	Etat.signaler("bord_" + type)
	if embarcation_a(p, false) != "" and embarcation_a(p) == "":
		# l'embarcation est au sac mais rien pour la faire avancer
		Etat.signaler("sans_pagaie")


## Embarcation du sac qui permet de naviguer sur l'eau en p (la plus simple d'abord), ou "".
## Il faut aussi la pagaie au sac (navigation.pagaie), sauf si avec_pagaie est faux.
func embarcation_a(p: Vector2, avec_pagaie := true) -> String:
	var nav: Dictionary = Donnees.carte.get("navigation", {})
	var pagaie: String = nav.get("pagaie", "")
	if avec_pagaie and pagaie != "" and Etat.quantite_sac(pagaie) <= 0:
		return ""
	for id in nav.get(str(eau_a(p)), []):
		if Etat.quantite_sac(id) > 0:
			return id
	return ""


func sur_pont(p: Vector2) -> bool:
	if ponts.is_empty() and quais.is_empty():
		return false
	var demi := float(Pont.conf()["largeur_px"]) * 0.5
	for pt in ponts + quais:
		if Geometry2D.get_closest_point_to_segment(p, pt[0], pt[1]).distance_to(p) <= demi:
			return true
	return false


## Un pont fini, de la rive a à la rive b.
func poser_pont(a: Vector2, b: Vector2) -> Node:
	Pont.degager(self, a, b)
	var o := placer_objet(str(Pont.conf()["objet"]), a)
	o.pont = [a.x, a.y, b.x, b.y]
	o.maj_pont()
	return o


## Les ponts finis parmi les objets posés (le leur dit chaque pont qui paraît ou s'en va).
func maj_ponts() -> void:
	ponts = places.filter(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion() and not o.pont.is_empty()).map(Pont.du)


## Par où passer pour aller de p à c quand une eau profonde les sépare : le bout du pont le plus commode,
## puis son autre bout ; c lui-même si rien ne barre la route ou si aucun pont n'aide.
func par_un_pont(p: Vector2, c: Vector2) -> Vector2:
	if ponts.is_empty() or lieu(p) != lieu(c):
		return c
	var note := INF
	var mouille := _eau_entre(p, c)
	if mouille == Vector2.INF:
		# un simple gué : on garde les pieds au sec si le pont est tout près
		if _eau_entre(p, c, true) == Vector2.INF:
			return c
		note = p.distance_to(c) * float(Pont.conf()["detour_gue"])
	elif embarcation_a(mouille) != "":
		return c
	var mieux := c
	for pt in ponts:
		for k in 2:
			var de: Vector2 = pt[k]
			var vers: Vector2 = pt[1 - k]
			var d := p.distance_to(de) + de.distance_to(vers) + vers.distance_to(c)
			if d >= note or d > float(Pont.conf()["detour_marche_px"]) + p.distance_to(c) * 2.0 \
					or _eau_entre(vers, c) != Vector2.INF:
				continue
			# déjà dessus : tout droit vers l'autre rive
			var dessus: bool = Geometry2D.get_closest_point_to_segment(p, de, vers).distance_to(p) <= 6.0
			if not dessus and _eau_entre(p, de) != Vector2.INF:
				continue
			note = d
			mieux = vers if dessus else de
	return mieux


## Le premier point d'eau profonde (ou de gué, si « gue »), hors des ponts, sur la ligne de p à q ; INF sinon.
func _eau_entre(p: Vector2, q: Vector2, gue := false) -> Vector2:
	var n_pas := ceili(p.distance_to(q) / 8.0)
	for i in range(1, n_pas):
		var r := p.lerp(q, float(i) / n_pas)
		if (eau_a(r) != 0 if gue else eau_bloque(r)) and not sur_pont(r):
			return r
	return Vector2.INF


## Définition d'un objet telle que la carte la montre : même logique de jeu, mais une apparence
## vue de dessus quand data/carte/generation.json « apparence_carte » en donne une (grotte…).
func def_carte(id: String) -> Dictionary:
	if _defs_carte.has(id):
		return _defs_carte[id]
	var d: Dictionary = Donnees.objets[id]
	var app: Dictionary = Donnees.carte.get("apparence_carte", {})
	if app.has(id):
		d = d.duplicate()
		d["sprite"] = app[id]
	# rochers du décor : sur la carte, ils se cassent comme des blocs
	var rm: Dictionary = Donnees.carte.get("rochers_minables", {})
	if str(d.get("categorie", "")) in rm.get("categories", []) and not d.has("action"):
		d = d.duplicate(true)
		d.merge(rm["modele"].duplicate(true), true)
		var larg := float(d.get("sprite", {}).get("cadre", [16, 16])[0])
		var c: Array = rm.get("coups", [1, 4])
		d["epuisement"]["apres_usages"] = clampi(roundi(larg / float(rm.get("coups_par_largeur_px", 16))), int(c[0]), int(c[1]))
	_defs_carte[id] = d
	return d


# ------------------------------------------------------------------ objets
func _tous() -> Array:
	var res := []
	for e in morceaux.values():
		res.append_array(e["noeuds"])
	res.append_array(places)
	if vivant != null:
		res.append_array(vivant.noeuds)
		res.append_array(vivant.murs)
	return res


## Les mêmes objets en groupes [distance minimale à p, objets], du plus proche au plus lointain : qui cherche
## le plus proche s'arrête dès que le groupe suivant est trop loin. Les bêtes, qui quittent leur morceau,
## sont dans le premier groupe.
func par_distance(p: Vector2) -> Array:
	var cote := case_u * n
	var libres := places.duplicate()
	if vivant != null:
		libres.append_array(vivant.noeuds)
	var res := [[0.0, libres]]
	for m in morceaux:
		libres.append_array(morceaux[m]["mobiles"])
		var r := Rect2(Vector2(m) * cote, Vector2(cote, cote))
		res.append([maxf(0.0, p.distance_to(p.clamp(r.position, r.end)) - 48.0), morceaux[m]["noeuds"]])
	res.sort_custom(func(a, b): return a[0] < b[0])
	return res


## La plus grande portée d'action déclarée par un objet (data/objets « portee_action_px »).
var _portee_max_u := -1.0
func _portee_max() -> float:
	if _portee_max_u < 0.0:
		_portee_max_u = 0.0
		for id in Donnees.objets:
			var chassable: bool = Donnees.objets[id].has("chasse")
			_portee_max_u = maxf(_portee_max_u, float(Donnees.objets[id].get("portee_action_px", 0)) + (Chasse.portee_max() if chassable else 0.0))
	return _portee_max_u


## Objets à moins de r de p (r compte aussi leur emprise) : seules les cases du décor proches de p sont
## parcourues. Les bêtes et les poissons, qui quittent leur morceau, sont toujours regardés.
## dessin : ne chercher que ce qui est dessiné sous p ou presque ; chacun compte jusqu'où va son dessin.
func autour(p: Vector2, r: float, dessin := false) -> Array:
	var res := []
	var cote := case_u * n
	var ici := Rect2(p, Vector2.ZERO)
	var candidats := []
	for m in morceaux:
		var e: Dictionary = morceaux[m]
		candidats.append_array(e["mobiles"])
		var cadre := Rect2(Vector2(m) * cote, Vector2(cote, cote))
		if not ici.grow(r + 48.0).intersects(cadre):
			continue
		var g := _rangement(e)
		if dessin:
			candidats.append_array(g["grands"])
		# un objet peut déborder un peu de son morceau : il est rangé où il est, pas où est son morceau
		var zone := ici.grow((minf(r, PETIT_DESSIN) if dessin else r) + float(g["rayon"]))
		var a := Vector2i((zone.position / CASE_RANGEMENT).floor()).max(g["de"])
		var b := Vector2i((zone.end / CASE_RANGEMENT).floor()).min(g["a"])
		for y in range(a.y, b.y + 1):
			for x in range(a.x, b.x + 1):
				var l = g["cases"].get(Vector2i(x, y))
				if l != null:
					candidats.append_array(l)
	candidats.append_array(places)
	if vivant != null:
		candidats.append_array(vivant.noeuds)
	if interieurs != null:
		candidats.append_array(interieurs.portes.noeuds)
		candidats.append_array(vivant.murs)
	# cette boucle passe des centaines d'objets plusieurs fois par image : l'emprise (objet_carte.emprise) s'y lit sans
	# appel, et la portée du dessin ne se demande qu'à ceux qui sont assez près
	var en3 := en_3d()
	for o in candidats:
		if not is_instance_valid(o) or not o is ObjetCarte:
			continue
		var loin: float = p.distance_to(o.position) - (maxf(o.rayon_solide, o.rayon_3d) if en3 else o.rayon_solide)
		if loin <= r and (not dessin or loin <= 0.0 or loin <= o.portee_dessin()):
			res.append(o)
	return res


## Le décor d'un morceau, rangé par cases : chercher autour d'un point relisait des milliers d'objets, plusieurs
## fois par seconde, et chacune de ces images arrivait en retard (Axel, 23/12 : « des petits à-coups »).
const CASE_RANGEMENT := 64.0
const PETIT_DESSIN := 140.0       # un dessin plus grand que cela est rangé à part
func _rangement(e: Dictionary) -> Dictionary:
	var l: Array = e["noeuds"]
	var g: Dictionary = e.get("rangement", {})
	if not g.is_empty() and g["n"] == l.size() and (l.is_empty() or g["dernier"] == l[-1]):
		return g
	# des objets ajoutés à la suite se rangent seuls ; après un retrait, tout se range de nouveau
	if g.is_empty() or g["n"] == 0 or g["n"] > l.size() or g["dernier"] != l[g["n"] - 1]:
		g = {"n": 0, "dernier": null, "cases": {}, "grands": [], "rayon": 0.0,
			"de": Vector2i(1 << 30, 1 << 30), "a": Vector2i(-(1 << 30), -(1 << 30))}
		e["rangement"] = g
	for i in range(g["n"], l.size()):
		var o = l[i]
		if not is_instance_valid(o) or not (o is ObjetCarte) or o.def.has("comportement") or o.def.has("aquatique"):
			continue          # (une bête est dans « mobiles »)
		if o.portee_dessin() > PETIT_DESSIN:
			g["grands"].append(o)
		var c := Vector2i((o.position / CASE_RANGEMENT).floor())
		if not g["cases"].has(c):
			g["cases"][c] = []
			g["de"] = c.min(g["de"])
			g["a"] = c.max(g["a"])
		g["cases"][c].append(o)
		g["rayon"] = maxf(g["rayon"], o.rayon_solide)
	g["n"] = l.size()
	g["dernier"] = l[-1] if not l.is_empty() else null
	return g


## Ce que montre l'écran, avec une marge : hors de là, les bêtes sont suivies de plus loin en plus
## loin dans le temps (objet_carte._process) au lieu de chaque image.
var _vue := Rect2()
func en_vue(p: Vector2) -> bool:
	return not _vue.has_area() or _vue.has_point(p)


## Bêtes et poissons hors de l'écran : [objet, instant de son dernier pas]. Chacun vit un pas toutes les PAS_AU_LOIN
## secondes, à tour de rôle ; à 144 images par seconde, le travail d'une image est d'autant plus petit.
const PAS_AU_LOIN := 0.4
var _au_loin: Array = []
var _rang_loin := 0
var _t_loin := 0.0
var _part_loin := 0.0
var _vue_loin := Rect2()


func endormir(o: ObjetCarte) -> void:
	_au_loin.append([o, _t_loin])


## Elle vit d'abord le temps passé depuis son dernier pas, sinon elle le perdrait en revenant à l'écran.
func _reveiller(e: Array) -> void:
	e[0].vivre_au_loin(_t_loin - float(e[1]))
	if is_instance_valid(e[0]) and not e[0].is_queued_for_deletion():
		e[0].reveiller()
	e[0] = null      # si elle se rendort avant son tour, une seule ligne la fait vivre : deux lui feraient faire deux fois le chemin


func _suivre_au_loin(delta: float) -> void:
	_t_loin += delta
	if _au_loin.is_empty():
		return
	# la vue a sauté (cité, grotte, dézoom) : tous ceux qu'elle montre se réveillent sans attendre leur tour
	if not _vue_loin.encloses(_vue.grow(-64.0)):
		_vue_loin = _vue
		for e in _au_loin:
			if is_instance_valid(e[0]) and e[0].au_loin and en_vue(e[0].position):
				_reveiller(e)
	_part_loin = minf(_part_loin + _au_loin.size() * delta / PAS_AU_LOIN, _au_loin.size())
	while _part_loin >= 1.0 and not _au_loin.is_empty():
		_part_loin -= 1.0
		_rang_loin = _rang_loin % _au_loin.size()
		var e: Array = _au_loin[_rang_loin]
		var o = e[0]
		if not is_instance_valid(o) or not o.au_loin or o.process_mode == Node.PROCESS_MODE_DISABLED:
			# partie, ou déjà réveillée : la dernière de la liste prend sa place
			_au_loin[_rang_loin] = _au_loin[-1]
			_au_loin.pop_back()
			continue
		if en_vue(o.position):
			_reveiller(e)
			continue
		var pas := _t_loin - float(e[1])
		e[1] = _t_loin
		_rang_loin += 1
		o.vivre_au_loin(pas)


## Un dessin qui occupe r se verrait-il à l'écran (marge comprise) ?
func montre(r: Rect2) -> bool:
	return _vue.has_area() and _vue.intersects(r)


## L'objet sur lequel agir près de p : le plus proche à portée, en préférant celui où l'action est
## possible puis la priorité d'action (boire passe après le reste). Le bord de l'eau compte. Ce que le
## joueur a choisi de ne pas ramasser est passé sous silence (scripts/tri_ramassage.gd).
func objet_proche(p: Vector2, portee: float, besoins: Dictionary = {}) -> Node:
	var meilleur: Node = null
	var note := -INF
	var vise := Etat.geste_vise()
	var vise_px := Etat.portee_visee(vise)
	for o in autour(p, maxf(maxf(portee, _portee_max()), vise_px) + 6.0):
		var d: float = p.distance_to(o.position)
		# trop loin pour tout : inutile de demander le reste, qui coûte plus cher
		if d > maxf(maxf(portee, o.portee()), vise_px) + o.emprise() + 6.0 and not o.def.has("portee_bouton_px"):
			continue
		if not o.offert() or not o.est_interactif() or TriRamassage.ecarte(o):
			continue
		var lim: float = maxf(portee, o.portee()) + o.emprise() + 6.0
		# l'entrée d'une grotte ne répond au bouton que devant sa bouche (au toucher, de partout)
		if o.def.has("portee_bouton_px"):
			lim = o.emprise() + float(o.def["portee_bouton_px"])
		var voulu: bool = repond_a(o, vise)
		if voulu:
			lim = maxf(lim, vise_px)
		if d > lim:
			continue
		var n_: float = -d - 1000.0      # l'herbe et les fleurs : seulement quand il n'y a rien d'autre à faire
		if voulu or not o.def.get("a_defaut", false):
			n_ = -d + (1000.0 if o.verifier()["ok"] else 0.0) + 100.0 * (priorite_action(o, besoins) + (3.0 if voulu else 0.0))
		if n_ > note:
			note = n_
			meilleur = o
	var eau := eau_proche(p, portee + 10.0)
	if not eau.is_empty():
		var o: Node2D = _eau_salee if eau["type"] == 2 else _eau_douce
		o.position = eau["pos"]
		var n_: float = -p.distance_to(eau["pos"]) + (1000.0 if o.verifier()["ok"] else 0.0) + 100.0 * priorite_action(o, besoins)
		if n_ > note and not _passe_avant_l_eau(meilleur, besoins):
			meilleur = o
	return meilleur


## Cet objet répond-il au geste que dit l'outil tenu (Etat.geste_vise) ?
func repond_a(o: Node, vise: String) -> bool:
	return vise != "" and (str(o.def.get("action", "")) == vise or (vise == Defrichage.GESTE and o is ObjetCarte and Defrichage.vise(o)))


## Ce qui, tout près, compte plus que de boire même si l'on ne peut rien en faire : quelqu'un (il dit ce
## qu'il attend), ou une chose que le sac trop plein empêche de prendre (la phrase le dit), sauf si l'on a soif.
func _passe_avant_l_eau(o: Node, besoins: Dictionary) -> bool:
	if o == null or o.def.get("a_defaut", false):
		return false
	if float(o.def.get("priorite_action", 0)) > 0.0:
		return true
	return o.verifier().get("trop_lourd", false) \
			and float(besoins.get("eau", 100.0)) >= float(Donnees.besoin("eau").get("prioritaire_sous", 0.0))


## Ramassage continu (touche d'action maintenue, façon Don't Starve) : l'objet le plus proche de p,
## dans le rayon r, dont le geste figure dans actions et réussirait tout de suite (outil en main…).
## exclus(o) -> bool écarte ceux qu'on n'a pas pu atteindre. Rien d'autre : ni l'eau, ni les bêtes.
var ramassage_trop_lourd := false     # la dernière recherche a laissé quelque chose, faute de place au sac


func objet_a_ramasser(p: Vector2, r: float, actions: Array, exclus: Callable) -> Node:
	var meilleur: Node = null
	var meilleure := INF
	ramassage_trop_lourd = false
	for o in autour(p, r):
		var d: float = p.distance_to(o.position) - o.emprise()
		if d > r:
			continue
		if o.def.get("a_defaut", false):
			d += r + 100.0      # l'herbe et les fleurs après tout le reste
		if d >= meilleure or not o.visible or not o.est_interactif():
			continue
		if not (str(o.def.get("action", "")) in actions) or exclus.call(o) or TriRamassage.ecarte(o):
			continue
		var v: Dictionary = o.verifier()
		if not v["ok"]:
			ramassage_trop_lourd = ramassage_trop_lourd or v.get("trop_lourd", false)
			continue
		meilleure = d
		meilleur = o
	return meilleur


## Le prédateur menaçant le plus proche de p, à moins de r. Chez un invité, l'humeur des bêtes n'est
## pas connue : tout prédateur debout et tout proche compte.
func predateur_menacant(p: Vector2, r: float) -> Node:
	var res: Node = null
	for o in autour(p, r):
		var d: float = p.distance_to(o.position)
		if d <= r and Chasse.est_predateur(o.def) and o.est_interactif() \
				and (o.menacant() or (Etat.invite and not o.abattue and not o.fuit())):
			r = d
			res = o
	return res


## Un prédateur debout et éveillé à moins de r de p, quelle que soit son humeur : on ne se baisse pas.
func fauve_tout_pres(p: Vector2, r: float) -> Node:
	for o in autour(p, r):
		if Chasse.est_predateur(o.def) and o.debout_eveille() and p.distance_to(o.position) <= r:
			return o
	return null


## Priorité d'action d'un objet : « priorite_action » de sa déclaration, sauf s'il comble un besoin
## (effet_besoins) tombé sous le seuil « prioritaire_sous » de data/besoins.json : il passe alors
## devant tout le reste (test en conditions réelles, 20/12 : debout dans la rivière, la soif au plus
## bas, le bouton d'action cueillait encore les merises de la berge au lieu de boire).
func priorite_action(o: Node, besoins: Dictionary) -> float:
	# un foyer éteint passe après la cueillette : on ne brûle pas son bois sans le vouloir
	var base := float(o.def.get("priorite_action", 0)) - (1.0 if "eteint" in o and o.eteint else 0.0)
	for b in o.def.get("effet_besoins", {}):
		var seuil := float(Donnees.besoin(str(b)).get("prioritaire_sous", -1.0))
		if besoins.has(b) and float(besoins[b]) < seuil:
			return maxf(base, 5.0)
	return base


## Ce qui gênerait un objet de cette taille posé en q : nombre de points de son dessin cachés par un
## élément placé devant lui, plus ceux où il en recouvrirait un autre. 0 : place dégagée.
## voisins : autour(q, 280), à passer quand on essaie plusieurs places de suite.
func gene_a_la_pose(q: Vector2, taille: Vector2, voisins: Array) -> float:
	var gene := 0.0
	for o in voisins:
		if not o.visible or o.sprite == null or not o.sprite.visible or o.def.has("comportement"):
			continue
		if o.def.get("plan", "") != "sol" and absf(o.position.x - q.x) < taille.x / 2.0 + o.rayon_solide \
				and absf(o.position.y - q.y) < maxf(6.0, o.rayon_solide):
			gene += 8.0
		if o.position.y <= q.y or o.def.get("plan", "") == "sol" or not o.rect_clic().intersects(Rect2(q - Vector2(taille.x / 2.0, taille.y), taille)):
			continue
		for i in 5:
			for j in 3:
				if FabriqueSprites.peint(o.sprite, q + Vector2((i - 2) * taille.x / 5.0, -(j + 0.5) * taille.y / 3.0)):
					gene += 1.0
	return gene


## Point d'eau le plus proche de p dans un rayon r : {"pos", "type"} ou {} s'il n'y en a pas.
func eau_proche(p: Vector2, r: float) -> Dictionary:
	if r > 64.0:
		return _eau_au_loin(p, r)
	# aucun sommet mouillé alentour : pas d'eau, inutile de sonder point par point
	var mouille := false
	for j in range(floori((p.y - r) / case_u), floori((p.y + r) / case_u) + 2):
		for i in range(floori((p.x - r) / case_u), floori((p.x + r) / case_u) + 2):
			if sommet(i, j)[1] != 0:
				mouille = true
				break
		if mouille:
			break
	if not mouille:
		return {}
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


## Eau la plus proche dans un grand rayon (villageois qui a soif) : on regarde les sommets du terrain,
## anneau par anneau depuis p, puis on marche vers le plus proche jusqu'au premier point d'eau.
## Fouiller tout le disque tous les 4 px coûtait 40 000 points : une saccade à chaque soif.
func _eau_au_loin(p: Vector2, r: float) -> Dictionary:
	var c := Vector2i(roundi(p.x / case_u), roundi(p.y / case_u))
	var cible := Vector2.INF
	var meilleure := r
	var k := 0
	while float(k) * case_u - case_u <= meilleure:
		for dy in range(-k, k + 1):
			# le bord du carré seulement : l'intérieur est déjà vu
			var pas_x := 1 if absi(dy) == k else maxi(1, 2 * k)
			for dx in range(-k, k + 1, pas_x):
				var q := Vector2(c.x + dx, c.y + dy) * case_u
				var d := p.distance_to(q)
				if d < meilleure and sommet(c.x + dx, c.y + dy)[1] != 0:
					meilleure = d
					cible = q
		k += 1
	if cible == Vector2.INF:
		return {}
	var n_pas := maxi(1, ceili(meilleure / 4.0))
	for i in n_pas + 1:
		var q := p.lerp(cible, float(i) / n_pas)
		var e := eau_a(q)
		if e != 0:
			return {"pos": q, "type": e}
	return {}


const MARGE_A_TRAVERS := 5.0     # unités : ce qu'on vise à travers un feuillage se touche un peu plus large

## L'objet touché au point p (le plus en avant), ou l'eau si l'on touche l'eau. Un arbre translucide
## laisse passer le toucher : il n'est pris que s'il n'y a ni objet ni eau à cet endroit (critique
## du 22/12 : en visant l'eau ou un silex, on touchait un chêne presque invisible).
func objet_sous(p: Vector2) -> Node:
	var voile: Node = null           # élément translucide sous le doigt
	var derriere: Node = null        # objet frôlé, qui ne compte que derrière un voile
	var meilleur: Node = null
	var brin: Node = null            # herbe ou fleur sous le doigt, qui ne cache jamais autre chose
	var note := 0
	# le nom au survol de la souris (PC) passe ici dix fois par seconde : seulement ce qui est assez
	# près pour que son dessin couvre p (la plus grande image, une grotte, fait 480 px de large)
	for o in autour(p, 280.0, true):
		if not o.offert() or not o.est_interactif():
			continue
		# au dessin près : le cadre d'un arbre déborde largement sur l'herbe et sur ce qui l'entoure
		var v: int = o.toucher_en(p)
		if o.def.get("a_defaut", false) and not Defrichage.vise(o):
			if v == 2 and (brin == null or o.position.y > brin.position.y):
				brin = o
			continue
		if o.translucide():
			if v > 0 and (voile == null or o.position.y > voile.position.y):
				voile = o
			continue
		if v == 0 and o.rect_clic().grow(MARGE_A_TRAVERS).has_point(p) and not o._peut_cacher() \
				and (derriere == null or o.position.distance_to(p) < derriere.position.distance_to(p)):
			derriere = o
		if v > note or (v > 0 and v == note and o.position.y > meilleur.position.y):
			meilleur = o
			note = v
	var culture: Node = champs.sous(p)
	if culture != null and (meilleur == null or meilleur.rayon_solide <= 0.0 and not places.has(meilleur) and not meilleur.def.has("comportement")):
		return culture
	if meilleur:
		return meilleur
	if voile and derriere:
		return derriere
	if brin:
		return brin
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
	return voile


## Sous p, l'objet qui ne donne rien pour l'instant et peut dire pourquoi (pourquoi_rien), ou null.
func objet_muet_sous(p: Vector2) -> Node:
	var meilleur: Node = null
	for o in autour(p, 280.0, true):
		if o is ObjetCarte and o.toucher_en(p) == 2 and o.pourquoi_rien() != "" \
				and (meilleur == null or o.position.y > meilleur.position.y):
			meilleur = o
	return meilleur


## Le plus proche de p à moins de r, pour le bouton d'action quand rien d'autre n'est à portée.
func objet_muet_proche(p: Vector2, r: float) -> Node:
	var meilleur: Node = null
	for o in autour(p, r):
		if o is ObjetCarte and o.pourquoi_rien() != "" \
				and (meilleur == null or o.position.distance_to(p) < meilleur.position.distance_to(p)):
			meilleur = o
	return meilleur


## eteints : chercher parmi les foyers sans feu, qui sinon ne servent à rien (ni cuire, ni tanner).
func objet_id_proche(id: String, p: Vector2, r: float, eteints := false) -> Node:
	# par identifiant d'abord, sinon par équivalence déclarée ou par catégorie : le grand feu de la tribu
	# et le foyer d'une hutte sont de la catégorie feu_camp et cuisent comme lui. La portée se compte du
	# bord de l'objet.
	if id in ["point_eau", "eau_mer"]:       # l'eau de la carte n'est pas un objet : on regarde la rive
		var eau := eau_proche(p, minf(r, 64.0))
		if eau.is_empty() or (eau["type"] == 2) != (id == "eau_mer"):
			return null
		var rive: Node2D = _eau_salee if id == "eau_mer" else _eau_douce
		rive.position = eau["pos"]
		return rive
	var meilleur: Node = null
	var note := INF
	for o in autour(p, r + 24.0):
		if not (o is ObjetCarte) or not is_instance_valid(o) or not o.visible or o.eteint != eteints:
			continue
		var exact: bool = o.def.get("id", "") == id
		if not exact and (o.epuise or not Donnees.tient_lieu(o.def, id)):
			continue
		var d: float = o.position.distance_to(p)
		if d - o.rayon_solide > r:
			continue
		if not exact:
			d += 10000.0
		if d < note:
			note = d
			meilleur = o
	return meilleur


func objet_place_proche(id: String, p: Vector2, r: float) -> Node:
	for o in places:
		if is_instance_valid(o) and o.def.get("id", "") == id and o.position.distance_to(p) <= r:
			return o
	return null


# ------------------------------------------------------------------ prédateurs
## Les membres de la tribu présents sur la carte.
func humains() -> Array:
	if heros == null or not is_instance_valid(heros) or heros.partie == null:
		return [] if heros == null else [heros]
	return heros.partie.humains.values()


## Le membre le plus proche de p à moins de r ; hors de toute protection si exposes.
func humain_proche(p: Vector2, r: float, exposes := false) -> Node2D:
	var meilleur: Node2D = null
	var d_min := r
	for h in humains():
		if not is_instance_valid(h):
			continue
		var d: float = p.distance_to(h.position)
		if d <= d_min and not (exposes and est_protege(h.position)):
			d_min = d
			meilleur = h
	return meilleur


## Chez l'hôte : les personnages des joueurs invités (le monde vit aussi autour d'eux).
var _autres: Array = []
var _autres_image := -1

func autres_joueurs() -> Array:
	if _autres_image != Engine.get_process_frames():
		_autres_image = Engine.get_process_frames()
		_autres = _chercher_autres_joueurs()
	return _autres.filter(func(h): return is_instance_valid(h))


func _chercher_autres_joueurs() -> Array:
	if Etat.sacs.is_empty() or heros == null or not is_instance_valid(heros) or heros.partie == null or Etat.invite:
		return []
	return Etat.diriges.keys().map(func(id): return heros.partie.humains.get(id)).filter(
		func(h): return h != null and is_instance_valid(h) and h.distant)


## Le joueur le plus proche de p (celui d'ici, ou un invité).
func joueur_proche(p: Vector2) -> Node2D:
	var res := heros
	for h in autres_joueurs():
		if res == null or p.distance_squared_to(h.position) < p.distance_squared_to(res.position):
			res = h
	return res


## Centre du repoussoir (feu, torche du meneur) qui couvre p, ou (INF, INF).
func repoussoir_proche(p: Vector2) -> Vector2:
	var reg: Dictionary = Donnees.carte.get("predateurs", {})
	var rep: Dictionary = reg.get("repoussoirs", {})
	for o in places:
		if not is_instance_valid(o) or o.eteint:
			continue
		# par identifiant, ou par catégorie (le foyer d'une hutte est de la catégorie feu_camp)
		var cle_r: String = o.def.get("id", "") if rep.has(o.def.get("id", "")) else str(o.def.get("categorie", ""))
		if rep.has(cle_r) and o.position.distance_to(p) <= float(rep[cle_r]):
			return o.position
	var t: Dictionary = reg.get("torche", {})
	if not t.is_empty() and heros != null and is_instance_valid(heros) and Etat.est_en_main(str(t.get("ressource", "torche"))) \
			and heros.position.distance_to(p) <= float(t.get("rayon_px", 70)):
		return heros.position
	if not t.is_empty():
		for h in autres_joueurs():
			var s: Dictionary = Etat.sacs.get(h.membre_id, {})
			if str(t.get("ressource", "torche")) == s.get("equipement", {}).get(s.get("case_main", "case1"), "") and h.position.distance_to(p) <= float(t.get("rayon_px", 70)):
				return h.position
	return Vector2(INF, INF)


func est_protege(p: Vector2) -> bool:
	return enceinte.protege(p) or repoussoir_proche(p).x != INF


## Qui tient cette famille de clôtures : les murs, ou ce qui est couché au sol.
func clotures(famille: String) -> Enceinte:
	return canaux if canaux.tient(famille) else fosses if fosses.tient(famille) else enceinte


func placer_objet(id: String, p: Vector2) -> Node:
	var o := _creer(id, "", p)
	places.append(o)
	_a_montrer(p)
	if o.rayon_solide > 0.0:
		_poses_solides.append(o)
	enceinte.a_refaire()
	canaux.a_refaire()
	fosses.a_refaire()
	_sentiers_a_refaire()
	return o


## Récolté : il quitte la carte et reviendra ailleurs (scripts/repousse.gd).
func laisser_repousser(o: Node) -> void:
	if o.cle != "" and Repousse.numero(o.cle) == 0:
		retires[o.cle] = true
	etats.erase(o.cle)
	o.visible = false
	enlever(o)


## Quitte la carte pour de bon : rien ne reviendra à sa place.
func retirer_objet(o: Node) -> void:
	# une habitation qui disparaît rend ce qu'elle contenait, et ses occupants ressortent
	if o is ObjetCarte and o.piece >= 0 and interieurs != null and not Etat.invite:
		interieurs.vider(o)
	if o is ObjetCarte:
		Ecuries.quitter(o)
	if o is ObjetCarte:      # (un reflet de l'eau n'a pas de clé)
		if o.cle != "" and Repousse.numero(o.cle) == 0:
			retires[o.cle] = true
		repousse.oter(o)
	if places.has(o):
		_sentiers_a_refaire()
	places.erase(o)
	# avec un arbre abattu part aussi sa souche
	if o is ObjetCarte and o.epuise:
		effacer_restes(o.position)
	enlever(o)


## Efface la souche ou l'éboulis laissé en p.
func effacer_restes(p: Vector2) -> void:
	if traces:
		for t in Donnees.camp.get("degager", {}).get("traces", []):
			traces.retirer_a(t, p.x, p.y)


func enlever(o: Node) -> void:
	_a_montrer(o.position)
	places.erase(o)
	if o is ObjetCarte and not o.pont.is_empty():
		maj_ponts()
	_poses_solides.erase(o)
	enceinte.a_refaire()
	canaux.a_refaire()
	fosses.a_refaire()
	for e in morceaux.values():
		e["noeuds"].erase(o)
		e["solides"].erase(o)
		e["abris"].erase(o)
		e["mobiles"].erase(o)
	o.queue_free()


## Les cases du sol que touche le cercle (p, r).
func _cases_du_cercle(p: Vector2, r: float) -> Array:
	var res := []
	var a := Vector2i(((p - Vector2(r, r)) / case_u).floor())
	var b := Vector2i(((p + Vector2(r, r)) / case_u).floor())
	for i in range(a.x, b.x + 1):
		for j in range(a.y, b.y + 1):
			var c := (Vector2(i, j) + Vector2(0.5, 0.5)) * case_u
			if c.distance_to(p) <= r + case_u * 0.4:
				res.append(Vector2i(i, j))
	return res


## Met à nu le sol autour de p : le petit décor des tuiles (cailloux, touffes, fleurs) s'en va, et ces
## cases restent dégagées pour de bon (bâton à fouir).
func denuder(p: Vector2, r: float) -> void:
	for c in _cases_du_cercle(p, r):
		if not nus.has(c) and _au_sec(c):
			_mettre_a_nu(c)


func _au_sec(c: Vector2i) -> bool:
	return eau_a((Vector2(c) + Vector2(0.5, 0.5)) * case_u) == 0


func _mettre_a_nu(c: Vector2i) -> void:
	nus[c] = true
	if _details != null:
		_details.erase_cell(c)


## Un petit détail du sol (caillou, touffe, fleur) sur la case c ? La même règle que _poser_rang.
func _a_un_detail(c: Vector2i) -> bool:
	if _details != null:
		return _details.get_cell_source_id(c) != -1
	var m := Vector2i(floori(float(c.x) / n), floori(float(c.y) / n))
	if nus.has(c) or not morceaux.has(m) or gen.dedans(Vector2(0, c.y * case_u)):
		return false
	var d: Dictionary = morceaux[m]["donnees"]
	var cote: int = d["cote"]
	var k := (1 + c.y - m.y * n) * cote + 1 + c.x - m.x * n
	var t: int = d["lit"][k]
	for v in [k, k + 1, k + cote, k + cote + 1]:
		if d["lit"][v] != t or d["eau"][v] != 0:
			return false
	return _choix_details.has(t) and float((hash([gen.graine, c.x, c.y]) & 0x7fffffff) % 10000) / 10000.0 < _choix_details[t]["densite"]


## Le sol a-t-il été dégagé en p ? Rien ne doit y repousser.
func degage_a(p: Vector2) -> bool:
	return nus.has(Vector2i((p / case_u).floor()))


## Le petit décor du sol encore là dans le cercle (centre, r), le plus près de depuis ; Vector2.INF sinon.
func detail_au_sol(centre: Vector2, r: float, depuis: Vector2) -> Vector2:
	var res := Vector2.INF
	for c in _cases_du_cercle(centre, r):
		if _a_un_detail(c) and _au_sec(c):
			var q := (Vector2(c) + Vector2(0.5, 0.5)) * case_u
			if res == Vector2.INF or q.distance_to(depuis) < res.distance_to(depuis):
				res = q
	return res


## Cases dégagées en une liste plate de nombres (sauvegarde, invités), et retour.
func _nus_en_liste(depuis := 0) -> Array:
	var res := []
	for c in nus.keys().slice(depuis):
		res.append(c.x)
		res.append(c.y)
	return res


func _nus_de_liste(l: Array) -> void:
	for k in range(0, l.size() - 1, 2):
		_mettre_a_nu(Vector2i(int(l[k]), int(l[k + 1])))


## Un objet de la carte a changé (épuisé, repoussé) : son état survivra au déchargement.
## En 3D, ce qui vient de changer ici se redessine sans attendre (scripts/vue3d/vue_3d.gd).
func _a_montrer(p: Vector2) -> void:
	if en_3d():
		vue3d.changes[morceau_de(p)] = true


func noter_etat(o: Node) -> void:
	_a_montrer(o.position)
	if o.cle == "" or o.cle.begins_with("_"):
		return
	# un objet intact renaît pareil de la graine : ne garder que ce qui a changé, sinon la sauvegarde
	# grossit à chaque pas et chaque sauvegarde automatique fige le jeu un peu plus longtemps
	if o.a_change():
		etats[o.cle] = o.vers_dict()
	else:
		etats.erase(o.cle)


# ------------------------------------------------------------------ jouer à plusieurs
var _dit: Dictionary = {}               # hôte : ce que les invités savent déjà du monde


## Ce qui a changé dans le monde depuis le dernier appel (constructions, objets disparus, épuisés ou
## repoussés, ponts, grottes ouvertes, villages voisins), pour les invités ; {} si rien n'a bougé.
## Un invité qui arrive reçoit d'abord le monde entier : lui redire un changement ne gêne pas.
func changements() -> Dictionary:
	var res := {}
	var p := []
	var s := []
	for o in places:
		if is_instance_valid(o) and not o.is_queued_for_deletion():
			p.append({"id": o.def["id"], "x": o.position.x, "y": o.position.y, "etat": o.vers_dict()})
			# un feu qu'on nourrit : l'heure où il s'éteindra recule
			# (une bête d'élevage bouge sans cesse : sa place passe par « betes_autour »)
			s.append([o.def["id"], o.etat if o.def.has("elevage") else o.position, o.epuise, o.abattue, o.eteint, o.chantier, o.contenu, o.piece, o.en_feu(), int((o.vie + Etat.temps_jeu) / 10.0) if o.vie > 0.0 else 0])
	if hash(s) != _dit.get("places", 0):
		_dit["places"] = hash(s)
		res["places"] = p
	var ep_dits: Dictionary = _dit.get_or_add("epuises", {})
	var ep := {}
	for c in etats:
		if etats[c].get("epuise", false) and ep_dits.get(c, -1) != int(etats[c].get("restes", 0)):
			ep[c] = etats[c]
			ep_dits[c] = int(etats[c].get("restes", 0))
	if not ep.is_empty():
		res["epuises"] = ep
	# arbres entaillés : la marque et la sève qui revient se voient chez tout le monde
	var en_dits: Dictionary = _dit.get_or_add("entailles", {})
	var en := {}
	for c in etats:
		if etats[c].has("entaille_a") and not etats[c].get("epuise", false) and en_dits.get(c, -1.0) != etats[c]["entaille_a"]:
			en[c] = etats[c]
			en_dits[c] = etats[c]["entaille_a"]
	if not en.is_empty():
		res["entailles"] = en
	# fosses et galeries de mine : chacun voit où l'on en est
	var mi_dits: Dictionary = _dit.get_or_add("mines", {})
	var mi := {}
	for c in etats:
		if c.begins_with("r") and int(etats[c].get("usages", 0)) > 0 and not etats[c].get("epuise", false) and mi_dits.get(c, 0) != int(etats[c]["usages"]):
			mi[c] = etats[c]
			mi_dits[c] = int(etats[c]["usages"])
	if not mi.is_empty():
		res["mines"] = mi
	var rep := []
	for c in ep_dits.keys():
		if not etats.get(c, {}).get("epuise", false):
			rep.append(c)
			ep_dits.erase(c)
	if not rep.is_empty():
		res["repousses"] = rep
	if retires.size() != _dit.get("retires", 0):
		res["retires"] = retires.keys().slice(_dit.get("retires", 0))
		_dit["retires"] = retires.size()
	if nus.size() != _dit.get("nus", 0):
		res["nus"] = _nus_en_liste(_dit.get("nus", 0))
		_dit["nus"] = nus.size()
	var ch := champs.changements()
	if not ch.is_empty():
		res["champs"] = ch
	var rv := repousse.changements()
	if not rv.is_empty():
		res["revenus"] = rv
	if hash(gen.grottes) != _dit.get("grottes", 0):
		_dit["grottes"] = hash(gen.grottes)
		res["grottes"] = gen.grottes
	if hash(gen.interieurs) != _dit.get("interieurs", 0):
		_dit["interieurs"] = hash(gen.interieurs)
		res["interieurs"] = gen.interieurs
	if vivant != null:
		var v: Dictionary = vivant.vers_dict()
		var hv := hash([v["eveil"], v["maitrises"]])
		if hv != _dit.get("vivant", 0):
			_dit["vivant"] = hv
			res["vivant"] = v
	return res


func appliquer_changements(d: Dictionary) -> void:
	if d.has("grottes"):
		var avant: Array = gen.grottes
		gen.grottes = d["grottes"].duplicate(true)
		for k in mini(avant.size(), gen.grottes.size()):
			if avant[k].get("creuse", 0) != gen.grottes[k].get("creuse", 0):
				refaire_la_galerie(k)
	if d.has("interieurs"):
		gen.interieurs = d["interieurs"].duplicate(true)
	if d.has("places"):
		_appliquer_places(d["places"])
	for c in d.get("retires", []):
		retires[c] = true
	_nus_de_liste(d.get("nus", []))
	champs.appliquer(d.get("champs", []))
	var ep: Dictionary = d.get("epuises", {})
	var rep: Array = d.get("repousses", [])
	var en: Dictionary = d.get("entailles", {})
	etats.merge(ep, true)
	etats.merge(en, true)
	var mi: Dictionary = d.get("mines", {})
	etats.merge(mi, true)
	for c in rep:
		etats.erase(c)
	if d.has("retires") or not ep.is_empty() or not rep.is_empty() or not en.is_empty() or not mi.is_empty():
		for m in morceaux.values():
			for o in m["noeuds"].duplicate():
				if not (o is ObjetCarte) or not is_instance_valid(o) or o.cle == "":
					continue
				if retires.has(o.cle):
					retirer_objet(o)
				elif ep.has(o.cle):
					if not o.epuise:
						o._epuiser()          # il tombe, laisse sa souche : comme chez l'hôte
					o.depuis_dict(ep[o.cle])
				elif en.has(o.cle):
					o.depuis_dict(en[o.cle])
				elif mi.has(o.cle):
					o.depuis_dict(mi[o.cle])
				elif o.epuise and o.cle in rep:
					o.repousse_restante = 0.01
	repousse.appliquer(d.get("revenus", {}))
	if d.has("vivant") and vivant != null:
		vivant.depuis_dict(d["vivant"])


func _appliquer_places(liste: Array) -> void:
	var restants := places.duplicate()
	for e in liste:
		var ici := Vector2(e["x"], e["y"])
		var trouve: Node = null
		for o in restants:
			if not is_instance_valid(o) or o.def["id"] != e["id"]:
				continue
			if int(o.etat["n"]) == int(e["etat"].get("elevage", {}).get("n", -1)) if o.def.has("elevage") else o.position.distance_to(ici) < 1.0:
				trouve = o
				break
		if trouve == null:
			trouve = placer_objet(e["id"], ici)
			trouve.depuis_dict(e["etat"])
			continue
		restants.erase(trouve)
		var et: Dictionary = e["etat"]
		if trouve.def.has("elevage"):
			trouve.depuis_dict(et)
			continue
		if trouve.epuise != bool(et.get("epuise", false)) or trouve.eteint != bool(et.get("eteint", false)) or trouve.chantier != et.get("chantier", {}) \
				or trouve.contenu != et.get("contenu", {}) or trouve.piece != int(et.get("piece", -1)) or trouve.en_feu() != et.has("brule") or absf(trouve.vie - float(et.get("vie", -1.0))) > 10.0:
			trouve.depuis_dict(et)
	for o in restants:
		if is_instance_valid(o):
			retirer_objet(o)


## Comment désigner un objet à un autre appareil : sa clé dans la carte, sinon ce qu'il est et où.
func reference(o: Node) -> Dictionary:
	return {"cle": o.cle, "id": o.def.get("id", ""), "pos": o.position, "n": o.etat["n"] if o.def.has("elevage") else 0}


## L'objet désigné par un invité. Son morceau de carte est chargé s'il ne l'est pas encore ici ; un
## convoi ou un village voisin, que chaque appareil fait vivre de son côté, est refait le temps du
## geste (« passager » : à détruire ensuite). null : il n'existe plus.
func trouver(r: Dictionary) -> Node:
	var cle := str(r.get("cle", ""))
	var id := str(r.get("id", ""))
	var p: Vector2 = r["pos"] if r.get("pos") is Vector2 and r["pos"].is_finite() else Vector2.INF
	if p == Vector2.INF or not Donnees.objets.has(id):
		return null
	if cle == "_parcelle":
		return champs.trouver(r)
	if cle.begins_with("_"):
		var eau: Node2D = _eau_salee if id == "eau_mer" else sol_a_nu if id == "sol_a_nu" else _eau_douce
		eau.position = p
		return eau
	if cle != "":
		if retires.has(cle):
			return null
		for essai in 2:
			for e in morceaux.values():
				for o in e["noeuds"]:
					if o is ObjetCarte and is_instance_valid(o) and o.cle == cle:
						return o
			# pas encore posé : tout de suite
			var m := morceau_de(p)
			if not morceaux.has(m):
				_charger(m)
			while not _en_attente.is_empty():
				_poser_en_attente()
		return null
	var meilleur: Node = null
	var d := 40.0
	for o in places + (vivant.noeuds if vivant != null else []):
		if is_instance_valid(o) and o is ObjetCarte and o.def.has("elevage") and int(o.etat["n"]) == int(r.get("n", 0)):
			return o
		if is_instance_valid(o) and o is ObjetCarte and not o.is_queued_for_deletion() and o.def.get("id", "") == id and o.position.distance_to(p) < d:
			d = o.position.distance_to(p)
			meilleur = o
	if meilleur == null and not def_carte(id).get("camp", {}).is_empty() and def_carte(id).get("camp", {}).get("choix", false):
		meilleur = _creer(id, "", p)
		meilleur.set_meta("passager", true)
	return meilleur


## Les bêtes à moins de r de p, telles que l'hôte les fait vivre : clé -> pour_reseau().
func betes_autour(p: Vector2, r: float) -> Dictionary:
	var res := {}
	for e in morceaux.values():
		for o in e["mobiles"]:
			if is_instance_valid(o) and o.cle != "" and not o.epuise and o.sprite and o.def.has("comportement") and o.position.distance_to(p) < r:
				res[o.cle] = o.pour_reseau()
	for o in Elevage.betes(self):
		if o.position.distance_to(p) < r:
			res["e:%d" % int(o.etat["n"])] = o.pour_reseau()
	return res


func placer_betes(d: Dictionary) -> void:
	for e in morceaux.values():
		for o in e["mobiles"]:
			if is_instance_valid(o) and d.has(o.cle):
				o.recevoir_position(d[o.cle])
	for o in Elevage.betes(self):
		if d.has("e:%d" % int(o.etat["n"])):
			o.recevoir_position(d["e:%d" % int(o.etat["n"])])


# ------------------------------------------------------------------ assises des bâtiments
## Demande d'Axel (18/12) : les bâtiments s'intègrent à ce qui les entoure. Sous chaque bâtiment
## (data/carte/generation.json « assises »), une plaque de sol tassé dans les teintes du terrain de
## la case, l'herbe couchée au bord ; une touffe (herbe, congère, sable, cailloux) à chaque pied des
## murs ; pas d'ombre (Axel, 24/12) ; une teinte du terrain à peine posée sur le bâtiment. Tout découle
## de la position et de la graine : rien à sauvegarder, l'assise revient avec le bâtiment.
var _sentiers: Node2D = null
var _sentiers_sales := false


func assise_reglages(o: Node) -> Dictionary:
	var a: Dictionary = Donnees.carte.get("assises", {})
	if a.is_empty() or o.sprite == null or o.invisible:
		return {}
	var id: String = o.def.get("id", "")
	if id in a.get("exclus", []):
		return {}
	if not (str(o.def.get("categorie", "")) in a.get("categories", []) or id in a.get("ids", [])):
		return {}
	return a


## Famille de dessins (herbe, sable, neige…) du terrain sous p.
func terrain_assise(p: Vector2, a: Dictionary) -> String:
	var t: String = gen.terrains[sommet(roundi(p.x / case_u), roundi(p.y / case_u))[0]]["id"]
	return str(a.get("terrains", {}).get(t, t if t in a.get("familles", []) else a.get("famille_defaut", "herbe")))


func _asseoir(o: Node) -> void:
	var a := assise_reglages(o)
	if a.is_empty():
		return
	var famille := terrain_assise(o.position, a)
	var h := hash([Etat.graine, "assise", o.position.round()])
	var tailles: Array = a.get("tailles", [64])
	var cible: float = o._largeur * float(a.get("largeur", 1.3))
	var k := 0
	for i in tailles.size():
		if absf(float(tailles[i]) - cible) < absf(float(tailles[k]) - cible):
			k = i
	# la plaque ne déborde jamais sur l'eau : plus petite près d'une rive
	var dec := float(a.get("decalage", -0.15))
	while k > 0:
		var w := float(tailles[k]) * 0.5
		var c: Vector2 = o.position + Vector2(0, round(w * 0.5 * 2.0 * dec))
		var mouille := false
		for d in [Vector2(w * 0.9, 0), Vector2(-w * 0.9, 0), Vector2(0, w * 0.45), Vector2(0, -w * 0.45)]:
			if eau_a(c + d) != 0:
				mouille = true
				break
		if not mouille:
			break
		k -= 1
	var lw := int(tailles[k])
	var lh := maxi(16, int(round(lw * 0.5 / 4.0)) * 4)
	var v := 1 + (h % int(a.get("variantes", 3)))
	var dossier: String = a.get("dossier", "props/carte/assises")
	var plaque := Sprite2D.new()
	plaque.name = "Assise"
	plaque.texture = Donnees.texture_du_monde("%s/%s_%d_%d.png" % [dossier, famille, lw, v])
	plaque.flip_h = (h >> 4) & 1 == 1
	plaque.position = Vector2(0, round(lh * dec))
	plaque.z_as_relative = false
	plaque.z_index = int(a.get("z", -7))
	plaque.use_parent_material = true
	o.add_child(plaque)
	o.set_meta("assise", Rect2(plaque.position - Vector2(lw, lh) * 0.5, Vector2(lw, lh)))
	# une touffe au pied de chaque mur, devant le bâtiment
	var tf: Dictionary = a.get("touffes", {})
	if not tf.is_empty() and not str(o.def.get("categorie", "")) in tf.get("sans", []):
		for cote in [-1, 1]:
			var t := Sprite2D.new()
			var ht := hash([h, cote])
			t.texture = Donnees.texture_du_monde("%s/touffe_%s_%d.png" % [dossier, famille, 1 + ht % int(tf.get("variantes", 4))])
			t.centered = true
			t.offset = Vector2(0, -t.texture.get_height() * 0.5 + 3)
			t.position = Vector2(round(cote * o._largeur * float(tf.get("ecart", 0.42))), float(tf.get("y", 1)))
			t.flip_h = cote > 0
			t.use_parent_material = true
			o.add_child(t)
	var teinte: Array = a.get("teintes", {}).get(famille, [])
	if teinte.size() == 4:
		var c := Color8(int(teinte[0]), int(teinte[1]), int(teinte[2]))
		var m: Color = Color.WHITE.lerp(c, float(teinte[3]))
		o.sprite.modulate = Color(m.r, m.g, m.b, o.sprite.modulate.a)


func _sentiers_a_refaire() -> void:
	if not _sentiers_sales:
		_sentiers_sales = true
		_refaire_sentiers.call_deferred()


## Sentiers foulés de chaque bâtiment au feu de la tribu (« assises.sentiers ») : un chapelet de
## petits bouts de sol nu, le long d'une courbe douce tirée de la graine, jamais dans l'eau.
func _refaire_sentiers() -> void:
	_sentiers_sales = false
	var a: Dictionary = Donnees.carte.get("assises", {})
	var cfg: Dictionary = a.get("sentiers", {})
	if cfg.is_empty():
		return
	if _sentiers == null:
		_sentiers = Sentiers.new()
		_sentiers.z_as_relative = false
		_sentiers.z_index = int(a.get("z", -7))
		add_child(_sentiers)
	if cycle:
		_sentiers.material = cycle.materiau_saison
	var marques := []
	var feux := []
	for o in places:
		if is_instance_valid(o) and o.def.get("id", "") in cfg.get("vers", []):
			feux.append(o)
	var dossier: String = a.get("dossier", "props/carte/assises")
	var pas := float(cfg.get("pas_u", 6.0))
	for o in places:
		if not is_instance_valid(o) or o in feux or not o.has_meta("assise"):
			continue
		var feu: Node = null
		for f in feux:
			var d: float = f.position.distance_to(o.position)
			if d <= float(cfg.get("portee_u", 260.0)) and (feu == null or d < feu.position.distance_to(o.position)):
				feu = f
		if feu == null:
			continue
		var r0: Rect2 = o.get_meta("assise")
		var r1: Rect2 = feu.get_meta("assise") if feu.has_meta("assise") else Rect2(-8, -4, 16, 8)
		var a0: Vector2 = o.position + r0.get_center()
		var a1: Vector2 = feu.position + r1.get_center()
		var h := hash([Etat.graine, "sentier", o.position.round()])
		var normale := (a1 - a0).orthogonal().normalized()
		var ctrl := (a0 + a1) * 0.5 + normale * a0.distance_to(a1) * (float(h % 100) / 100.0 - 0.5) * float(cfg.get("courbure", 0.3))
		var nb := int(a0.distance_to(a1) / pas)
		for i in range(1, nb):
			var t := float(i) / nb
			var p := a0.lerp(ctrl, t).lerp(ctrl.lerp(a1, t), t)
			p += normale * (float(hash([h, i]) % 5) - 2.0) * 0.5
			if _dans_assise(p, o, r0) or _dans_assise(p, feu, r1) or eau_a(p) != 0:
				continue
			var hi := hash([h, i, "v"])
			marques.append([Donnees.texture_du_monde("%s/sentier_%s_%d.png" % [dossier, terrain_assise(p, a), 1 + hi % int(cfg.get("variantes", 4))]),
				p.round(), hi & 16 == 16])
	_sentiers.marques = marques
	_sentiers.queue_redraw()


func _dans_assise(p: Vector2, o: Node, r: Rect2) -> bool:
	var q: Vector2 = (p - o.position - r.get_center()) / (r.size * 0.5 * 0.8)
	return q.length_squared() < 1.0


class Sentiers extends Node2D:
	var marques: Array = []

	func _draw() -> void:
		for m in marques:
			var tx: Texture2D = m[0]
			draw_set_transform(m[1], 0.0, Vector2(-1, 1) if m[2] else Vector2.ONE)
			draw_texture(tx, -tx.get_size() * 0.5)
		draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------ sauvegarde
func vers_dict() -> Dictionary:
	for e in morceaux.values():
		for o in e["noeuds"]:
			if is_instance_valid(o) and o is ObjetCarte:
				noter_etat(o)
	var p := []
	for o in places:
		if is_instance_valid(o):
			p.append({"id": o.def["id"], "x": o.position.x, "y": o.position.y, "etat": o.vers_dict()})
	return {"etats": etats, "retires": retires.keys(), "nus": _nus_en_liste(), "places": p, "traces": traces.vers_liste(), "repousse": repousse.vers_dict(),
		"atlas": atlas.vers_dict(), "grottes": gen.grottes, "interieurs": gen.interieurs, "depart": [gen.depart.x, gen.depart.y],
		"vivant": vivant.vers_dict() if vivant != null else {}, "maraude": maraude.vers_dict() if maraude != null else {}, "champs": champs.vers_dict(), "ames": ames.vers_dict() if ames != null else {}}


func depuis_dict(d: Dictionary) -> void:
	# les grottes d'abord : ce qu'on y a posé a besoin de leurs galeries
	gen.grottes = d.get("grottes", []).duplicate(true)
	gen.interieurs = d.get("interieurs", []).duplicate(true)
	etats = d.get("etats", {})
	# parties d'avant le 21/12 : l'état de tous les objets croisés, même intacts, y était gardé
	for c in etats.keys():
		if not ObjetCarte.etat_change(etats[c]):
			etats.erase(c)
	for c in d.get("retires", []):
		retires[c] = true
	_nus_de_liste(d.get("nus", []))
	repousse.depuis_dict(d.get("repousse", {}))
	champs.depuis_dict(d.get("champs", {}))
	for e in Enceinte.renouer(d.get("places", [])):
		if champs.reprendre_ancien(e):
			continue
		# un plan dont la recette n'existe plus (l'enclos tout fait d'avant le 24/12)
		var rec := str(e.get("etat", {}).get("chantier", {}).get("recette", ""))
		if rec != "" and not Donnees.recettes.any(func(r): return r["id"] == rec):
			continue
		var o := placer_objet(e["id"], Vector2(e["x"], e["y"]))
		o.depuis_dict(e.get("etat", {}))
	for pt in d.get("ponts", []):      # parties d'avant le 24/12 : les ponts n'étaient pas encore des objets
		poser_pont(Vector2(pt[0], pt[1]), Vector2(pt[2], pt[3]))
	traces.depuis_liste(d.get("traces", []))
	atlas.depuis_dict(d.get("atlas", {}))
	if vivant != null:
		vivant.depuis_dict(d.get("vivant", {}))
	if maraude != null:
		maraude.depuis_dict(d.get("maraude", {}))
	if ames != null:
		ames.depuis_dict(d.get("ames", {}))


## Tout ce qui marche (membres de la tribu, nomades, bêtes au sol) s'enfonce jusqu'aux genoux
## quand il passe une rivière à gué (scripts/dans_l_eau.gd).
func _pieds_dans_l_eau(n) -> void:   # non typé : le nœud a pu être détruit avant l'appel différé
	if not is_instance_valid(n) or not ("sprite" in n) or n.has_node("DansLEau"):
		return
	var marche: bool = "membre_id" in n
	if "def" in n:
		var c: Dictionary = n.def.get("comportement", {})
		marche = not c.is_empty() and not c.has("voler")
	if not marche:
		return
	var d := Node2D.new()
	d.set_script(load("res://scripts/dans_l_eau.gd"))
	d.name = "DansLEau"
	n.add_child(d)


## Éclat de lumière sur l'eau : deux petits traits qui scintillent tour à tour.
class Reflet extends Node2D:
	var phase := 0.0
	var _etat := -1

	func _ready() -> void:
		z_index = -5
		add_to_group("reflets")

	## Appelé par la carte (une horloge pour tous les reflets, pas un traitement par reflet).
	func maj(t: float) -> void:
		var e := int(t * 1.5 + phase) % 3
		if e != _etat:
			_etat = e
			queue_redraw()

	func _draw() -> void:
		if _etat == 2:
			return
		var c := Donnees.couleur("ciel_4" if _etat == 0 else "eau_2")
		draw_rect(Rect2(-2, 0, 3 + _etat, 0.5), c)
		draw_rect(Rect2(1, 1, 2, 0.5), Donnees.couleur("eau_2"))
