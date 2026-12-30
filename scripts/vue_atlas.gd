extends Control
## La carte du monde dans sa fenêtre (hud._remplir_carte) : la peau où la tribu a tracé ce qu'elle a
## vu (scripts/atlas.gd), les lieux remarqués, ce qu'elle a bâti, ses membres et le personnage choisi.
## Glisser (doigt ou souris) la déplace ; molette, boutons ou touches + / - zooment ; les touches de
## direction la font défiler. Le fond (assets/shaders/carte_monde.gdshader), les symboles semés dessus et
## les routes se peignent dans un atelier à part (SubViewport), seulement quand la carte bouge. Toucher la carte y pose un repère, toucher un repère du joueur le change,
## le montre ou le cache à l'écran de jeu, ou le retire. Les repères gardent leur taille quel que soit le zoom.

## Un repère du joueur a changé (l'œil sous la carte s'accorde).
signal epingles_changees

var atlas: Atlas
var hud: Node
var partie: Node
var _tex: ImageTexture = null
var _coin := Vector2i.ZERO          # case du monde au coin haut gauche de l'image
var _centre := Vector2.ZERO         # case (fractionnaire) au centre de la vue
var _region := -1                   # le monde (-1) ou la grotte (son rang) que montre la carte
var _zoom_i := 1
var _glisse := false
var _appui := Vector2.ZERO          # où le doigt s'est posé
var _bouge := false                 # il a glissé depuis : ce n'est plus un toucher
var _bulle: PanelContainer = null   # choix du symbole d'un repère
var _point := Vector2.ZERO          # là où il sera posé (unités du monde)
var _epingle := ""                  # clé du repère que l'on change ("" : un nouveau)
var _textures := {}
var _groupes: Array = []            # portraits rangés ensemble au dernier dessin : {place, gens}
var _bords: Array = []              # places déjà prises par les portraits et les repères rangés au bord
var _distances: Array = []          # celles à écrire : {c, place}, puis « boite » une fois écrite
var _encre := Color.BLACK
var _atelier: SubViewport = null    # la carte peinte au pixel fin, sans les repères
var _sol: ColorRect = null
var _calque: Node2D = null          # symboles et routes ; se déplace avec la carte
var _semes: Dictionary = {}         # morceau -> son dessin de symboles, au zoom courant
var _traces: Node2D = null          # routes
var _planche: Texture2D = null
var _pays: ColorRect = null          # les terres de chacun (assets/shaders/territoires.gdshader)
const FOND := preload("res://assets/shaders/carte_monde.gdshader")
const FOND_LISSE := preload("res://assets/shaders/carte_monde_lisse.gdshader")
const PAYS := preload("res://assets/shaders/territoires.gdshader")


func preparer(a: Atlas, h: Node, p: Node) -> void:
	atlas = a
	hud = h
	partie = p
	texture_filter = Donnees.filtre()
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	var conf: Dictionary = Donnees.atlas
	_encre = Donnees.couleur(str(conf.get("encre", "terre_1")))
	_zoom_i = clampi(int(conf.get("zoom_defaut", 1)), 0, _zooms().size() - 1)
	var ici := _ici()
	var ci := atlas.case_de(ici)
	_region = atlas.region(atlas.morceau_de_case(ci.x, ci.y))
	var r := atlas.assembler(atlas.case_de(ici))
	if r[0] != null:
		_tex = ImageTexture.create_from_image(r[0])
		_coin = r[1]
	if _region < 0:
		atlas.noter_routes()
	_monter_atelier()
	resized.connect(queue_redraw)
	recentrer()


func _zooms() -> Array:
	return Donnees.atlas.get("zooms", [0.5, 1, 2, 3])


func _zoom() -> float:
	return float(_zooms()[_zoom_i])


## Position du personnage choisi (unités du monde).
func _ici() -> Vector2:
	if partie and partie.humain and is_instance_valid(partie.humain):
		return partie.monde.position_dehors(partie.humain.position)
	return Vector2.ZERO


func recentrer() -> void:
	_fermer_bulle()
	_centre = _ici() / atlas.case_u
	queue_redraw()


func zoomer(sens: int) -> void:
	var z := clampi(_zoom_i + sens, 0, _zooms().size() - 1)
	if z != _zoom_i:
		_zoom_i = z
		_ramasser()
		_fermer_bulle()
		Sons.interface("ouvrir")
		queue_redraw()


## Point de la vue (unités d'interface) où se trouve la case (fractionnaire) c, calé sur les
## pixels d'écran.
func _a_l_ecran(c: Vector2) -> Vector2:
	var e := float(Donnees.ECHELLE_ART)
	return ((size / 2 + (c - _centre) * _zoom()) * e).round() / e


## L'atelier : le sol au pinceau du shader, puis les symboles et les routes.
func _monter_atelier() -> void:
	var conf: Dictionary = Donnees.atlas
	_atelier = SubViewport.new()
	_atelier.disable_3d = true
	_atelier.gui_disable_input = true
	_atelier.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR if Donnees.lisse else Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_atelier.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_atelier)
	_sol = ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = FOND_LISSE if Donnees.lisse else FOND
	for c in [["fond", "peau_5"], ["grain_sombre", "peau_4"], ["grain_clair", "sable_3"], ["encre", "terre_1"],
			["encre_berge", "eau_1"], ["hachure", "peau_3"]]:
		mat.set_shader_parameter(c[0], Donnees.couleur(str(conf.get(c[0], c[1]))))
	mat.set_shader_parameter("grain_part", float(conf.get("grain_part", 0.04)))
	# une ligne de teintes par terrain : base, clair, sombre, touche
	var terrains: Array = atlas.carte.gen.terrains
	var teintes := Image.create(4, terrains.size(), false, Image.FORMAT_RGBA8)
	var parts: Array[Vector4] = []
	for k in terrains.size():
		var d: Dictionary = conf["terrains"].get(terrains[k]["id"], {})
		var l: Array = d.get("teintes", ["pierre_2", "pierre_2", "pierre_2", "pierre_2"])
		for x in 4:
			teintes.set_pixel(x, k, Donnees.couleur(str(l[x])))
		parts.append(Vector4(1.0 if terrains[k].has("eau") else 0.0, float(d.get("part", 0.0)), float(d.get("relief", 0.0)), 0.0))
	parts.resize(16)
	mat.set_shader_parameter("teintes", ImageTexture.create_from_image(teintes))
	mat.set_shader_parameter("parts", parts)
	if _tex:
		mat.set_shader_parameter("cases", _tex)
	else:
		mat.set_shader_parameter("cases", ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8)))
	_sol.material = mat
	_atelier.add_child(_sol)
	_teindre_les_pays(parts)
	_calque = Node2D.new()
	_atelier.add_child(_calque)
	_planche = ImageTexture.create_from_image(Donnees.pixels(Donnees.texture(str(Donnees.symboles_carte["feuille"]))))


## Les terres entre les cités, et qui les tient (scripts/territoires.gd) ; null hors d'une cité ou sous terre.
func _terres() -> Territoires:
	if partie == null or _region >= 0 or partie.monde.get("cite") == null or not partie.monde.cite.existe():
		return null
	var t: Territoires = partie.monde.cite.diplomatie.terres
	return t if t != null and t.ouvertes() else null


## Un calque de plus sur le sol et ce qui y est semé : la teinture de chaque cité, là où elle pèse.
func _teindre_les_pays(parts: Array) -> void:
	var t := _terres()
	if t == null or _tex == null:
		return
	var c: Dictionary = Territoires.conf()["influence"]
	var mat := ShaderMaterial.new()
	mat.shader = PAYS
	mat.set_shader_parameter("cases", _tex)
	mat.set_shader_parameter("parts", parts)
	mat.set_shader_parameter("encre", Donnees.couleur(str(c["encre"])))
	mat.set_shader_parameter("couleurs", PackedColorArray(c["couleurs"].map(func(x): return Donnees.couleur(str(x)))))
	var l: Array[Vector4] = []
	for s in t.sources():
		var p: Vector2 = s[0] / atlas.case_u - Vector2(_coin)
		l.append(Vector4(p.x, p.y, float(s[1]) / atlas.case_u, float(s[2])))
	mat.set_shader_parameter("nombre", l.size())
	l.resize(24)
	mat.set_shader_parameter("sources", l)
	_pays = ColorRect.new()
	_pays.material = mat
	_pays.z_index = 3999               # par-dessus les arbres semés, sous les routes
	_atelier.add_child(_pays)


## Pixels fins par case, au zoom courant.
func _finesse() -> float:
	return _zoom() * _fin()


## Pixels peints par unité d'interface : la carte lisse est deux fois plus fine.
func _fin() -> int:
	return Donnees.FINESSE_LISSE if Donnees.lisse else Donnees.ECHELLE_ART


## Peint la carte là où elle est : le sol, puis ce qui y est semé dans les morceaux en vue (chacun
## n'est semé qu'une fois par zoom, ensuite le calque ne fait que glisser).
func _peindre() -> void:
	var toile := Vector2i(size * _fin())
	if toile.x < 2 or toile.y < 2:
		return
	var f := _finesse()
	var coin := (_a_l_ecran(Vector2(_coin)) * _fin()).round()
	_atelier.size = toile
	_sol.size = Vector2(toile)
	var mat: ShaderMaterial = _sol.material
	mat.set_shader_parameter("toile", Vector2(toile))
	mat.set_shader_parameter("coin", coin)
	mat.set_shader_parameter("px", f)
	_calque.position = coin
	if _pays != null:
		_pays.size = Vector2(toile)
		_pays.material.set_shader_parameter("toile", Vector2(toile))
		_pays.material.set_shader_parameter("coin", coin)
		_pays.material.set_shader_parameter("px", f)
		_pays.material.set_shader_parameter("fin", _fin() / Donnees.ECHELLE_ART)
	if _tex:
		var cote := atlas.n * f
		# un morceau de plus en bas : la cime d'un mont dépasse du sien
		var de := Vector2i((-coin / cote).floor())
		var a := Vector2i(((Vector2(toile) - coin) / cote).floor()) + Vector2i(0, 1)
		var m0 := atlas.morceau_de_case(_coin.x, _coin.y)
		for y in range(maxi(0, de.y), mini(_tex.get_height() / atlas.n - 1, a.y) + 1):
			for x in range(maxi(0, de.x - 1), mini(_tex.get_width() / atlas.n - 1, a.x + 1) + 1):
				var m := m0 + Vector2i(x, y)
				if not _semes.has(m) and atlas.vus.has(m) and atlas.region(m) == _region:
					_semer(m, y)
		if _traces == null and _region < 0 and not atlas.chemins.is_empty():
			_traces = Node2D.new()
			_traces.z_index = 4000
			_traces.draw.connect(_tracer_routes)
			_calque.add_child(_traces)
	_atelier.render_target_update_mode = SubViewport.UPDATE_ONCE


## Sème les symboles du morceau m ; rang : sa rangée, les plus basses devant.
func _semer(m: Vector2i, rang: int) -> void:
	var no := Node2D.new()
	no.z_index = mini(rang, 3999)
	var f := _finesse()
	var plus := _fin() / Donnees.ECHELLE_ART       # les symboles lisses ont deux fois plus de pixels
	var niveau := str(maxi(2, int(f / plus)))
	var plan: Dictionary = Donnees.symboles_carte["symboles"]
	# de très loin, un symbole sur quelques-uns suffit
	var garde := float(Donnees.atlas.get("semis_de_loin", 0.25)) if f / plus < 2.0 else 1.0
	no.draw.connect(func():
		for s in atlas.semis(m):
			if garde < 1.0 and float((s[1] >> 3) % 100) >= garde * 100.0:
				continue
			var l: Array = plan[s[0]][niveau]
			var r: Array = l[s[1] % l.size()]
			var p: Vector2 = ((s[2] - Vector2(_coin)) * f).round() - Vector2(int(r[2]) / 2, int(r[3])) * plus
			no.draw_texture_rect_region(_planche, Rect2(p, Vector2(r[2], r[3]) * plus), Rect2(Vector2(r[0], r[1]) * plus, Vector2(r[2], r[3]) * plus)))
	_calque.add_child(no)
	_semes[m] = no


## Les routes vues : une piste en pointillé, une voie pavée d'un trait plein bordé d'encre.
func _tracer_routes() -> void:
	var conf: Dictionary = Donnees.atlas.get("routes", {})
	var f := _finesse()
	var epais := maxf(1.0, roundf(f * float(conf.get("largeur_cases", 0.4))))
	var bord := Donnees.couleur(str(conf.get("bord", "terre_1")))
	var piste := Donnees.couleur(str(conf.get("piste", "terre_2")))
	var pave := Donnees.couleur(str(conf.get("pavee", "sable_3")))
	for cle in atlas.chemins:
		var ch: Dictionary = atlas.chemins[cle]
		var pts: Array = ch["points"]
		var marques: Array[Vector2] = []
		var reste := 0.0
		for k in range(0, pts.size() - 3, 2):
			if pts[k] == null or pts[k + 2] == null:
				continue
			var a := Vector2(pts[k], pts[k + 1])
			var b := Vector2(pts[k + 2], pts[k + 3])
			var ecart := (epais if ch["pavee"] else epais * 2.5) * atlas.case_u / f
			var d := reste
			while d < a.distance_to(b):
				var p := a.move_toward(b, d)
				if atlas.vu_a(p):
					marques.append((((p / atlas.case_u) - Vector2(_coin)) * f).round())
				d += ecart
			reste = d - a.distance_to(b)
		if f >= 2.0:
			for p in marques:
				_traces.draw_rect(Rect2(p - Vector2.ONE, Vector2(epais, epais) + Vector2(2, 2)), bord if ch["pavee"] else pave)
		for p in marques:
			_traces.draw_rect(Rect2(p, Vector2(epais, epais)), pave if ch["pavee"] else piste)


## Oublie ce qui est semé : le zoom a changé.
func _ramasser() -> void:
	for m in _semes:
		_semes[m].queue_free()
	_semes.clear()
	if _traces != null:
		_traces.queue_free()
	_traces = null


func _draw() -> void:
	_peindre()
	draw_texture_rect(_atelier.get_texture(), Rect2(Vector2.ZERO, size), false)
	var cu: float = atlas.case_u
	_ranger_tribu(cu)       # avant tout le reste : les repères du bord leur laissent la place
	var tailles: Array = Donnees.atlas.get("tailles_icones", [10])
	var t_ic := int(tailles[mini(_zoom_i, tailles.size() - 1)])
	# lieux remarqués (grotte, filon, campement abandonné…)
	var conf_lieux: Dictionary = Donnees.atlas.get("lieux", {})
	for cle in atlas.lieux:
		var l: Dictionary = atlas.lieux[cle]
		if not conf_lieux.has(l["id"]):
			continue
		_repere(_texture(str(conf_lieux.get(l["id"], "")), str(l["id"]), t_ic), Vector2(l["x"], l["y"]) / cu)
	# repères des autres systèmes (villages, routes…)
	for cle in atlas.marques:
		var mq: Dictionary = atlas.marques[cle]
		var ic := str(mq["icone"])
		_repere(_texture(ic if ic.ends_with(".png") else "", ic, t_ic), Vector2(mq["x"], mq["y"]) / cu, false, mq.get("au_bord", false))
	_montrer_les_terres(cu)
	# ce que la tribu a bâti, le feu de la tribu en dernier (par-dessus)
	var conf_places: Dictionary = Donnees.atlas.get("places", {}).duplicate()
	if _zoom_i >= int(Donnees.atlas.get("places_de_pres_zoom", 3)):
		for id in Donnees.atlas.get("places_de_pres", []):
			conf_places[id] = ""
	var camp_id: String = Donnees.population["tribu"].get("camp_objet", "feu_tribu")
	var feux := []
	for o in atlas.carte.places:
		if not is_instance_valid(o) or not conf_places.has(o.def["id"]):
			continue
		if o.def["id"] == camp_id:
			feux.append(o)
			continue
		_repere(_texture(str(conf_places[o.def["id"]]), o.def["id"], t_ic), o.position / cu)
	for o in feux:
		_repere(_texture(str(conf_places[camp_id]), camp_id, t_ic), o.position / cu)
	for k in range(_groupes.size() - 1, -1, -1):
		_groupe(_groupes[k])
	_ecrire_distances(cu)
	# les repères du joueur, par-dessus tout ; pâles s'ils ne se montrent pas à l'écran de jeu
	for cle in atlas.epingles:
		var ep: Dictionary = atlas.epingles[cle]
		var montre: bool = ep["ecran"] and atlas.epingles_a_l_ecran
		_repere(atlas.dessin_epingle(cle, hud._barre_tactile), Vector2(ep["x"], ep["y"]) / cu, false, false, 1.0 if montre else 0.6)
	if _bulle != null and _epingle == "":
		var v := _a_l_ecran(_point / cu)
		for d: Vector2 in [Vector2(3, 3), Vector2(3, -3)]:
			draw_line(v - d, v + d, _encre, 1.5)
	# filet d'encre autour de la peau
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), _encre, false, 1.0)


## Chaque terre : ce qu'elle donne, et le blason de qui la tient ; les villages voisins portent le leur.
func _montrer_les_terres(cu: float) -> void:
	var t := _terres()
	if t == null:
		return
	for v in t.diplo.voisins().values():
		_repere(Donnees.texture("ui/voisins/blason_%d_petit.png" % int(v["blason"])), Vector2(float(v["x"]), float(v["y"]) - 90.0) / cu)
	for cle in t.terres():
		var x: Dictionary = t.terre(cle)
		var p := Territoires.lieu(x)
		var b := t.blason(x)
		_repere(Donnees.texture(FenetreVoisins.petite(str(Territoires.sorte(x)["icone"]))), p / cu, true, false, 1.0 if b >= 0 else 0.8)
		if t.litige().get("terre", "") == cle:
			_repere(Donnees.texture("ui/territoires/litige_petit.png"), p / cu - Vector2(0, 8.0 / _zoom()))


## La terre sous ce point de la vue, ou "".
func terre_a(p: Vector2) -> String:
	var t := _terres()
	for cle in t.terres() if t != null else {}:
		var q := Territoires.lieu(t.terre(cle))
		if _a_l_ecran(q / atlas.case_u).distance_to(p) < (16.0 if hud._barre_tactile else 11.0):
			return cle
	return ""


## Pose un repère : sa base sur le point (centré s'il est rond), s'il est dans la vue.
## au_bord : hors de la vue, il se range contre le bord, du côté où il se trouve.
func _repere(tex: Texture2D, c: Vector2, centre := false, au_bord := false, force := 1.0) -> void:
	if tex == null or atlas.region(atlas.morceau_de_case(floori(c.x), floori(c.y))) != _region:
		return
	var p := _a_l_ecran(c)
	var t := tex.get_size()
	var pos := p - Vector2(t.x / 2, t.y / 2 if centre else t.y)
	if au_bord:
		var dedans := pos.clamp(Vector2(2, 2), size - t - Vector2(2, 2))
		if dedans.distance_to(pos) > 1.0:
			# il se décale vers le milieu plutôt que de se cacher sous un autre
			var vers := (size / 2.0 - dedans).sign() * Vector2(1, 0) * (t.x / 2.0)
			for k in 12:
				if not _bords.any(func(o): return o.intersects(Rect2(dedans, t))):
					break
				dedans += vers
			_bords.append(Rect2(dedans, t))
			_loin(c, Rect2(dedans, t))
		pos = dedans
	if pos.x + t.x < 0 or pos.y + t.y < 0 or pos.x > size.x or pos.y > size.y:
		return
	var e := float(Donnees.ECHELLE_ART)
	draw_texture(tex, (pos * e).round() / e, Color(1, 1, 1, force))


## Le personnage choisi et sa tribu : le visage de chacun (scripts/portrait.gd), la pointe à l'endroit
## où il se tient. Ceux qui se recouvriraient (au camp, ou de loin) se rangent côte à côte derrière le
## premier, le personnage choisi toujours devant ; les plus nombreux se comptent.
func _ranger_tribu(cu: float) -> void:
	_groupes = []
	_bords = []
	_distances = []
	if partie == null:
		return
	var r := Portrait.reglages()
	var gens := []
	for id in partie.humains:
		var h = partie.humains[id]
		if not is_instance_valid(h):
			continue
		var c: Vector2 = (_ici() if h == partie.humain else h.position) / cu
		if atlas.region(atlas.morceau_de_case(floori(c.x), floori(c.y))) != _region:
			continue
		var cercle := str(r.get("cercle_tribu", "sable_2"))
		if h.couleur_joueur != "":
			cercle = h.couleur_joueur       # un compagnon à plusieurs : la couleur de sa plume
		elif h == partie.humain:
			cercle = str(r.get("cercle_heros", "ocre_rouge_2"))
		var g := {"h": h, "c": c, "cercle": cercle, "rang": 0 if h == partie.humain else (1 if h.couleur_joueur != "" else 2)}
		if Portrait.de(h, cercle, true, hud._barre_tactile) != null:
			gens.append(g)
	# à rang égal, l'ordre de la tribu : un groupe ne change pas de tête à chaque pas
	gens.sort_custom(func(a, b): return a["rang"] < b["rang"] or a["rang"] == b["rang"] and a["h"].membre_id < b["h"].membre_id)
	for g in gens:
		var t: Vector2 = Portrait.de(g["h"], g["cercle"], true, hud._barre_tactile).get_size()
		var pos := _a_l_ecran(g["c"]) - Vector2(t.x / 2, t.y)
		var dedans := pos.clamp(Vector2(2, 2), size - t - Vector2(2, 2))
		g["loin"] = dedans.distance_to(pos) > 1.0
		var place := Rect2(dedans, t)
		var pris := false
		for gr in _groupes:
			if gr["place"].position.distance_to(dedans) < t.x * 0.9:
				gr["gens"].append(g)
				pris = true
				break
		if not pris:
			_groupes.append({"place": place, "gens": [g]})
	for gr in _groupes:
		_mesurer(gr, r)
		_bords.append(gr["etendue"])


## La place que prend un groupe : combien de visages, de quel côté, et le nombre des autres.
func _mesurer(gr: Dictionary, r: Dictionary) -> void:
	var place: Rect2 = gr["place"]
	var gens: Array = gr["gens"]
	var n := mini(gens.size(), int(r.get("visibles", 3)))
	var pas := place.size.x * float(r.get("serre", 0.7))
	var reste := gens.size() - n
	var police := get_theme_default_font()
	var corps := int(r.get("taille_nombre", 8)) * (2 if hud._barre_tactile else 1)
	var mot := "+%d" % reste
	var l := police.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x if reste > 0 else 0.0
	# vers la droite, ou vers la gauche s'il n'y a plus la place
	var sens := 1.0
	if place.end.x + pas * (n - 1) + l + 2.0 > size.x:
		sens = -1.0
	var long := place.size.x + pas * (n - 1) + (l + 1.0 if reste > 0 else 0.0)
	var x0 := place.position.x if sens > 0.0 else place.end.x - long
	gr.merge({"n": n, "pas": pas * sens, "corps": corps, "mot": mot if reste > 0 else "",
		"mot_x": x0 + long - l if sens > 0.0 else x0, "etendue": Rect2(x0, place.position.y, long, place.size.y)}, true)


func _groupe(gr: Dictionary) -> void:
	var e := float(Donnees.ECHELLE_ART)
	var place: Rect2 = gr["place"]
	var gens: Array = gr["gens"]
	for k in range(gr["n"] - 1, -1, -1):
		var g: Dictionary = gens[k]
		var tex := Portrait.de(g["h"], g["cercle"], k == 0 and not g["loin"], hud._barre_tactile)
		var pos := place.position + Vector2(gr["pas"] * k, 0)
		draw_texture(tex, (pos * e).round() / e)
	if gr["mot"] != "":
		_ecrire(get_theme_default_font(), Vector2(gr["mot_x"], place.position.y + place.size.x / 2.0 + gr["corps"] * 0.35).round(), gr["mot"], gr["corps"])
	if gens[0]["loin"]:
		# la distance à côté du groupe entier, à hauteur des visages
		var et: Rect2 = gr["etendue"]
		_loin(gens[0]["c"], Rect2(et.position, Vector2(et.size.x, place.size.x)))


## Repère hors de la vue : à côté, la distance en mètres (Axel, 23/12). Sans elle, collé au bord, il
## paraissait tout proche (critique du 23/12). Écrite une fois tous les repères posés.
func _loin(c: Vector2, place: Rect2) -> void:
	_distances.append({"c": c, "place": place})


## Les distances du bord : chacune à côté de son repère, vers l'intérieur de la carte, sinon là où elle
## ne recouvre ni un autre repère ni une autre distance (critique du 23/12). Sans place, elle se tait.
func _ecrire_distances(cu: float) -> void:
	var police := get_theme_default_font()
	if partie == null or partie.humain == null or police == null:
		return
	var corps := int(Donnees.atlas.get("taille_distance", 7))
	var pris := _bords.duplicate()
	for cle in atlas.epingles:
		var ep: Dictionary = atlas.epingles[cle]
		var t: Vector2 = atlas.dessin_epingle(cle, hud._barre_tactile).get_size()
		pris.append(Rect2(_a_l_ecran(Vector2(ep["x"], ep["y"]) / cu) - Vector2(t.x / 2.0, t.y), t))
	var vue := Rect2(Vector2.ONE, size - Vector2(2, 2))
	# le dernier posé est le plus en vue : il choisit d'abord
	for k in range(_distances.size() - 1, -1, -1):
		var d: Dictionary = _distances[k]
		var r: Rect2 = d["place"]
		var mot := atlas.distance_dite(_ici(), d["c"] * cu)
		var t := Vector2(police.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x + 2.0, corps + 2.0)
		var m := r.get_center()
		var cotes := [Vector2(r.position.x - t.x - 1.0, m.y - t.y / 2.0), Vector2(r.end.x + 1.0, m.y - t.y / 2.0)]
		if m.x < size.x / 2.0:
			cotes.reverse()
		var hauts := [Vector2(m.x - t.x / 2.0, r.position.y - t.y - 1.0), Vector2(m.x - t.x / 2.0, r.end.y + 1.0)]
		if m.y < size.y / 2.0:
			hauts.reverse()
		# au-dessus ou au-dessous : au milieu, sinon calée sur un côté du repère
		var places := cotes.duplicate()
		for p: Vector2 in hauts:
			for x: float in [p.x, r.end.x - t.x, r.position.x]:
				places.append(Vector2(clampf(x, 1.0, size.x - t.x - 1.0), p.y))
		for p: Vector2 in places:
			var boite := Rect2(p.round(), t)
			if vue.encloses(boite) and not pris.any(func(o): return o.intersects(boite)):
				d["boite"] = boite
				pris.append(boite)
				_ecrire(police, boite.position + Vector2(1.0, corps * 0.85 + 1.0), mot, corps)
				break


## Un mot clair cerné de sombre : il se lit sur l'eau, la neige ou la peau nue.
func _ecrire(police: Font, p: Vector2, mot: String, corps: int) -> void:
	var r := Portrait.reglages()
	draw_string_outline(police, p, mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, 4, Donnees.couleur(str(r.get("encre", "terre_1"))))
	draw_string(police, p, mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Donnees.couleur(str(r.get("fond", "sable_3"))))


## Icône d'un repère : l'image donnée, sinon le dessin de l'objet en petit.
func _texture(chemin: String, id: String, taille: int) -> Texture2D:
	var cle := "%s|%s|%d" % [chemin, id, taille]
	if not _textures.has(cle):
		var t: Texture2D = null
		if chemin != "":
			t = Donnees.texture(chemin)
		else:
			t = _miniature(id, taille)
		_textures[cle] = _cerner(t) if t != null else null
	return _textures[cle]


## Le dessin d'un objet réduit à cette taille (unités d'interface), en moyennant ses pixels : les bords
## restent francs, sans les trous d'une réduction au plus proche.
func _miniature(id: String, taille: int) -> Texture2D:
	var sp: Dictionary = atlas.carte.def_carte(id).get("sprite", {}) if Donnees.objets.has(id) else {}
	if not sp.has("feuille"):
		return null
	var img := Donnees.rendu(id)
	if img:
		var tient := float(taille * Donnees.FINESSE_LISSE) / maxi(img.get_width(), img.get_height())
		img.resize(maxi(1, roundi(img.get_width() * tient)), maxi(1, roundi(img.get_height() * tient)), Image.INTERPOLATE_LANCZOS)
		return Donnees.texture_composee(img, Donnees.FINESSE_LISSE)
	img = Donnees.image_art(str(sp["feuille"]))
	var e := Donnees.ECHELLE_ART
	if sp.has("cadre"):
		img = img.get_region(Rect2i(0, 0, int(sp["cadre"][0]) * e, int(sp["cadre"][1]) * e))
	var util := img.get_used_rect()
	if util.size.x > 0 and util.size.y > 0:
		img = img.get_region(util)
	var k := float(taille * e) / maxi(img.get_width(), img.get_height())
	if k < 1.0:
		img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_TRILINEAR)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c, 1.0) if c.a > 0.3 else Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


## Le même dessin cerné d'un pixel clair : il se détache des arbres semés autour.
func _cerner(t: Texture2D) -> Texture2D:
	var src := t.get_image()
	src.convert(Image.FORMAT_RGBA8)
	var clair := Donnees.couleur(str(Donnees.atlas.get("cerne_icones", "ciel_4")))
	var l := src.get_width() + 2
	var h := src.get_height() + 2
	var img := Image.create(l, h, false, Image.FORMAT_RGBA8)
	var silhouette := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	silhouette.fill(clair)
	var tout := Rect2i(Vector2i.ZERO, src.get_size())
	for d: Vector2i in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 0), Vector2i(1, 2)]:
		img.blit_rect_mask(silhouette, src, tout, d)
	# les creux au milieu du dessin ne sont pas un bord : on les laisse sombres
	var creux := Donnees.couleur(str(Donnees.atlas.get("encre", "terre_1")))
	for y in range(1, src.get_height() - 1):
		for x in range(1, src.get_width() - 1):
			if src.get_pixel(x, y).a < 0.5 and src.get_pixel(x - 1, y).a + src.get_pixel(x + 1, y).a \
					+ src.get_pixel(x, y - 1).a + src.get_pixel(x, y + 1).a > 2.5:
				img.set_pixel(x + 1, y + 1, creux)
	img.blend_rect(src, tout, Vector2i.ONE)
	var res := ImageTexture.create_from_image(img)
	res.set_size_override(Vector2i(l, h) / Donnees.ECHELLE_ART)
	return res


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_glisse = event.pressed
			if event.pressed:
				_appui = event.position
				_bouge = false
			elif not _bouge:
				_toucher(event.position)
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoomer(1)
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoomer(-1)
			accept_event()
	elif event is InputEventMouseMotion and _glisse:
		# un doigt tremble toujours un peu : en deçà de ce seuil, c'est un toucher
		if not _bouge and event.position.distance_to(_appui) > float(_conf_epingles().get("seuil_glisser", 5)):
			_bouge = true
			_fermer_bulle()
			_centre -= (event.position - _appui) / _zoom()
		elif _bouge:
			_centre -= event.relative / _zoom()
		queue_redraw()
		accept_event()
	elif event is InputEventMagnifyGesture:
		zoomer(1 if event.factor > 1.0 else -1)
		accept_event()


# ------------------------------------------------------------------ repères du joueur
func _conf_epingles() -> Dictionary:
	return Donnees.atlas.get("epingles", {})


## La carte est touchée : un choix ouvert se referme ; un repère du joueur s'ouvre ; ailleurs, on
## choisit le symbole d'un nouveau repère.
func _toucher(p: Vector2) -> void:
	if _bulle != null:
		_fermer_bulle()
		return
	var cle := epingle_a(p)
	if cle == "" and terre_a(p) != "":
		hud._ouvrir("voisins", {"page": "terres", "terre": terre_a(p)})
		return
	if cle != "":
		var ep: Dictionary = atlas.epingles[cle]
		_choisir(Vector2(ep["x"], ep["y"]), cle)
	else:
		_choisir(((p - size / 2) / _zoom() + _centre) * atlas.case_u)


## Le repère du joueur sous ce point de la vue (le plus proche si plusieurs se touchent), ou "".
func epingle_a(p: Vector2) -> String:
	var res := ""
	var mieux := INF
	for cle in atlas.epingles:
		var tex := atlas.dessin_epingle(cle, hud._barre_tactile)
		var ep: Dictionary = atlas.epingles[cle]
		var c := Vector2(ep["x"], ep["y"]) / atlas.case_u
		if tex == null or atlas.region(atlas.morceau_de_case(floori(c.x), floori(c.y))) != _region:
			continue
		var t := tex.get_size()
		var r := Rect2(_a_l_ecran(c) - Vector2(t.x / 2, t.y), t)
		var d := r.get_center().distance_to(p)
		if d < mieux and r.grow(float(_conf_epingles().get("marge_toucher", 4))).has_point(p):
			res = cle
			mieux = d
	return res


## Poser un repère là où se trouve le personnage (bouton sous la carte).
func epingler_ici() -> void:
	recentrer()
	_choisir(_ici())


## Montre ou cache d'un coup tous les repères à l'écran de jeu.
func basculer_epingles() -> void:
	atlas.epingles_a_l_ecran = not atlas.epingles_a_l_ecran
	if _epingle != "":
		_choisir(_point, _epingle)
	_epingles_ont_change()


func _epingles_ont_change() -> void:
	epingles_changees.emit()
	queue_redraw()


func _fermer_bulle() -> void:
	if _bulle != null:
		_bulle.queue_free()
	_bulle = null
	_epingle = ""
	queue_redraw()


## Le choix du symbole, à côté du point ; pour un repère déjà posé, l'œil (le montrer à l'écran de
## jeu ou non) et le retirer en plus.
func _choisir(p: Vector2, cle := "") -> void:
	_fermer_bulle()
	_point = p
	_epingle = cle
	_bulle = PanelContainer.new()
	_bulle.name = "ChoixRepere"
	var cadre := _bulle
	cadre.resized.connect(func(): hud._cuire_panneau(cadre))
	var rang := HBoxContainer.new()
	rang.add_theme_constant_override("separation", 4)
	_bulle.add_child(rang)
	var symboles: Array = _conf_epingles().get("symboles", [])
	var grille := GridContainer.new()
	grille.columns = ceili(symboles.size() / 2.0)
	grille.add_theme_constant_override("h_separation", 1)
	grille.add_theme_constant_override("v_separation", 1)
	rang.add_child(grille)
	for s in symboles:
		var id := str(s["id"])
		var b := _bouton_bulle(grille, id, str(s["icone"]), str(s["nom"]), func(): _prendre(id))
		b.toggle_mode = true
		b.set_pressed_no_signal(cle != "" and atlas.epingles[cle]["symbole"] == id)
	if cle != "":
		var cote := VBoxContainer.new()
		cote.add_theme_constant_override("separation", 1)
		rang.add_child(cote)
		var montre: bool = atlas.epingles[cle]["ecran"] and atlas.epingles_a_l_ecran
		_bouton_bulle(cote, "oeil", icone_oeil(montre), nom_oeil(montre), func():
			atlas.montrer_epingle(cle, not montre)
			_choisir(p, cle)
			_epingles_ont_change())
		_bouton_bulle(cote, "retirer", str(_conf_epingles()["icone_retirer"]), str(_conf_epingles()["nom_retirer"]), func():
			atlas.retirer_epingle(cle)
			_fermer_bulle()
			_epingles_ont_change())
	add_child(_bulle)
	_bulle.reset_size()
	_bulle.position = _place_bulle(_a_l_ecran(p / atlas.case_u), _bulle.get_combined_minimum_size(), cle)


## Où ouvrir le choix pour voir encore l'endroit visé, et qui s'y trouve : au-dessus, dessous, sinon à
## côté ; jamais hors de la carte.
func _place_bulle(v: Vector2, t: Vector2, cle: String) -> Vector2:
	var m := float(_conf_epingles().get("degagement", 9)) * (2.0 if hud._barre_tactile else 1.0)
	var libre := Rect2(v, Vector2.ZERO).grow(m)
	if cle != "":
		var d := atlas.dessin_epingle(cle, hud._barre_tactile).get_size()
		libre = libre.merge(Rect2(v - Vector2(d.x / 2.0, d.y), d).grow(2.0))
	var fin := (size - t - Vector2(2, 2)).max(Vector2(2, 2))
	var mieux := Vector2.ZERO
	var cache := INF
	for place: Vector2 in [Vector2(v.x - t.x / 2.0, libre.position.y - t.y), Vector2(v.x - t.x / 2.0, libre.end.y),
			Vector2(libre.end.x, v.y - t.y / 2.0), Vector2(libre.position.x - t.x, v.y - t.y / 2.0)]:
		var q := place.clamp(Vector2(2, 2), fin).round()
		var couvert := Rect2(q, t).intersection(libre).get_area()
		if couvert < cache - 1.0:
			cache = couvert
			mieux = q
	return mieux


func icone_oeil(ouvert: bool) -> String:
	return str(_conf_epingles()["icone_montrer" if ouvert else "icone_cacher"])


func nom_oeil(ouvert: bool) -> String:
	return str(_conf_epingles()["nom_montrer" if ouvert else "nom_cacher"])


func _bouton_bulle(parent: Control, nom: String, icone: String, infobulle: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = nom
	b.icon = atlas.image_epingle(icone, hud._barre_tactile)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	var cote := float(_conf_epingles().get("bouton_tactile" if hud._barre_tactile else "bouton_pc", 24))
	b.custom_minimum_size = Vector2(cote, cote)
	b.tooltip_text = infobulle
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## Un symbole est choisi : le repère se pose (et son œil apparaît), ou change de symbole.
func _prendre(symbole: String) -> void:
	var cle := _epingle
	if cle == "":
		cle = atlas.epingler(symbole, _point)
		if cle == "":
			Etat.refuser(str(_conf_epingles().get("trop", "")))
			_fermer_bulle()
			return
		Sons.interface("ouvrir")
	else:
		atlas.epingles[cle]["symbole"] = symbole
	_choisir(_point, cle)
	_epingles_ont_change()


## Clavier : les directions font défiler la carte, + / - zooment.
func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey) or not event.pressed:
		return
	var pas := 48.0 / _zoom()
	var d := Vector2.ZERO
	for a in [["gauche", Vector2.LEFT], ["droite", Vector2.RIGHT], ["haut", Vector2.UP], ["bas", Vector2.DOWN]]:
		if InputMap.has_action(a[0]) and event.is_action(a[0]):
			d = a[1]
	if d != Vector2.ZERO:
		_fermer_bulle()
		_centre += d * pas
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif InputMap.has_action("zoom_plus") and event.is_action("zoom_plus"):
		zoomer(1)
		get_viewport().set_input_as_handled()
	elif InputMap.has_action("zoom_moins") and event.is_action("zoom_moins"):
		zoomer(-1)
		get_viewport().set_input_as_handled()
