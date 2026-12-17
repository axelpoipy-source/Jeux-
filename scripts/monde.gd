extends Node2D
## Construit et affiche le monde décrit par GenerateurMonde : ciel, couches de parallaxe,
## segments de fonds assemblés, bande de sol, eau, objets, traces, cycle du jour.

const ScObjet := preload("res://scenes/objet_interactif.tscn")
const ScTraces := preload("res://scenes/traces.tscn")
const ScCycle := preload("res://scenes/cycle_jour.tscn")
const ScMeteo := preload("res://scenes/meteo.tscn")

var desc: Dictionary = {}
var objets: Array = []          # objets générés, par index
var places: Array = []          # objets posés par le joueur (feux)
var traces: Node2D = null
var largeur := 0
var position_arrivee := NAN    # où apparaît le prochain membre recruté

var _decor: Node2D
var _jeu: Node2D
var _sol: Node2D
var _eau: Node2D
var _etoiles: Sprite2D
var _loin: Node2D
var _cadrage_bas: Node2D
var _lointain_de: Dictionary = {}    # biome -> id de segment lointain
var _milieu: Node2D
var _cadrage: Node2D
var _parallaxes: Array = []           # couches suivies à la main (voir _suivre_parallaxes)


func construire(d: Dictionary) -> void:
	desc = d
	largeur = int(d["largeur_px"])
	for c in get_children():
		c.queue_free()
	objets.clear()
	places.clear()

	var amb := CanvasModulate.new()
	amb.color = Color.html("#" + _ambiance().get("modulation", "ffffff"))
	add_child(amb)

	_construire_fonds()

	_sol = Node2D.new()
	_sol.name = "Sol"
	_sol.z_index = 0
	_sol.draw.connect(_dessiner_sol)
	add_child(_sol)

	_decor = Node2D.new()
	_decor.name = "Decor"
	_decor.z_index = 1
	add_child(_decor)

	traces = ScTraces.instantiate()
	traces.monde = self
	traces.z_index = 2
	add_child(traces)

	_jeu = Node2D.new()
	_jeu.name = "Jeu"
	_jeu.z_index = 3
	add_child(_jeu)

	_eau = Node2D.new()
	_eau.name = "Eau"
	_eau.z_index = 5
	_eau.draw.connect(_dessiner_eau)
	add_child(_eau)

	_construire_cadrage()

	var cycle := ScCycle.instantiate()
	add_child(cycle)
	cycle.configurer(self, _ambiance(), amb, _etoiles)

	for o in d["objets"]:
		var def: Dictionary = Donnees.objets.get(o["id"], {})
		if def.is_empty():
			continue
		var n := ScObjet.instantiate()
		(_jeu if def.get("plan") == "jeu" else _decor).add_child(n)
		n.configurer(def, int(o["index"]), float(o["x"]), self)
		objets.append(n)

	# la saison teinte tout ce qui est posé (après la pose, pour que les objets en héritent)
	for n in [_loin, _milieu, _sol, _decor, _jeu, _cadrage]:
		if n:
			cycle.teinter(n)
	var meteo := ScMeteo.instantiate()
	add_child(meteo)
	meteo.configurer(self, cycle)


func _ambiance() -> Dictionary:
	return Donnees.ambiance


func _construire_fonds() -> void:
	# ciel fixe, répété en largeur pour les écrans plus larges que 16:9
	var ciel := _parallaxe()
	ciel.scroll_scale = Vector2(0, 0)
	ciel.repeat_size = Vector2(480, 0)
	ciel.repeat_times = 3
	ciel.z_index = -30
	var sc := Sprite2D.new()
	sc.texture = Donnees.texture(Donnees.fonds["ciel"])
	sc.centered = false
	ciel.add_child(sc)
	# étoiles, visibles la nuit (opacité réglée par le cycle du jour)
	_etoiles = Sprite2D.new()
	_etoiles.texture = Donnees.texture("backgrounds/etoiles.png")
	_etoiles.centered = false
	_etoiles.modulate.a = 0.0
	ciel.add_child(_etoiles)
	add_child(ciel)

	var couches: Dictionary = Donnees.fonds.get("couches", {})
	# couche lointaine : un fond par biome (collines, dunes, forêts au loin), posé dans le
	# paysage à l'endroit du biome. Il défile avec le décor : en marchant vers un désert, on voit
	# les dunes arriver à l'horizon. Entre deux biomes, une chaîne s'abaisse sous l'horizon pendant
	# que l'autre se lève (silhouettes superposées, sans fondu ni voile).
	var loin := Node2D.new()
	loin.name = "Lointain"
	loin.z_index = -20
	add_child(loin)
	_loin = loin
	_lointain_de.clear()
	var par_biome := {}
	for sg in Donnees.segments:
		if sg["couche"] != "loin":
			continue
		for bi in sg.get("biomes_lointain", []):
			if not par_biome.has(bi):
				par_biome[bi] = []
			par_biome[bi].append(sg["id"])
	for bi in par_biome:
		var ids: Array = par_biome[bi]
		_lointain_de[bi] = ids[hash([desc["graine"], bi, "lointain"]) % ids.size()]
	var defil: float = couches.get("loin", {}).get("defilement", 0.2)
	var p := _parallaxe()
	p.scroll_scale = Vector2(defil, 1)
	loin.add_child(p)
	for sp in _bande_lointaine(defil):
		p.add_child(sp)

	# couche principale : les segments assemblés du monde, alignés sur le sol
	var milieu := _parallaxe()
	milieu.scroll_scale = Vector2(couches.get("milieu", {}).get("defilement", 1.0), 1)
	milieu.z_index = -10
	var seq: Array = desc["segments"]
	for i in seq.size():
		var s := Sprite2D.new()
		s.texture = Donnees.texture(Donnees.segments_par_id[seq[i]]["image"])
		s.centered = false
		s.position = Vector2(i * 480, 0)
		milieu.add_child(s)
	# Les jointures restent nettes : tous les segments partagent la hauteur de leurs crêtes aux
	# bords, et les lisières entre biomes sont dessinées dans les segments de transition.
	# L'ancienne bande de brume tramée (backgrounds/brume.png) faisait une tache visible.
	add_child(milieu)
	_milieu = milieu


func _construire_cadrage() -> void:
	# Le premier plan défile plus vite que le jeu : un élément posé en x*s passe devant le joueur
	# quand la caméra est en x.
	var s: float = Donnees.fonds.get("couches", {}).get("cadrage", {}).get("defilement", 1.25)
	var p := _parallaxe()
	p.scroll_scale = Vector2(s, 1)
	p.z_index = 8
	# les éléments de cadrage restent collés au bas de l'écran, quelle que soit sa hauteur
	var bas := Node2D.new()
	p.add_child(bas)
	for c in desc.get("cadrage", []):
		var def: Dictionary = Donnees.objets.get(c["id"], {})
		if def.is_empty():
			continue
		var sp := FabriqueSprites.creer(def["sprite"])
		sp.position = Vector2(round(float(c["x"]) * s), 272)
		bas.add_child(sp)
	add_child(p)
	_cadrage = p
	_cadrage_bas = bas


## Bornes où l'on peut marcher : on s'arrête au bord de la mer (sans bateau).
func limite_gauche() -> float:
	var l := 8.0
	for e in desc.get("eaux", []):
		if e.get("mer", false) and float(e["x0"]) <= 0.0:
			l = max(l, float(e["x1"]) - 6.0)
	return l


func limite_droite() -> float:
	var l := float(largeur) - 8.0
	for e in desc.get("eaux", []):
		if e.get("mer", false) and float(e["x1"]) >= float(largeur):
			l = min(l, float(e["x0"]) + 6.0)
	return l


func hauteur_sol(x: float) -> float:
	return GenerateurMonde.hauteur_a(desc, x)


func _biome_segment(i: int) -> String:
	var seq: Array = desc["segments"]
	return Donnees.segments_par_id[seq[clampi(i, 0, seq.size() - 1)]]["biome"]


## Biome du sol en x. Dans un segment de transition, le sol change franchement au milieu :
## l'ancienne lisière tirée par tranches de 4 px dessinait des bandes verticales dans la terre.
func _biome_sol(x: float) -> String:
	var i := int(floor(x / 480.0))
	var biome := _biome_segment(i)
	if biome != "transition":
		return biome
	return _biome_segment(i - 1) if fposmod(x, 480.0) < 240.0 else _biome_segment(i + 1)


## Climat du biome en x : {chaleur: n} ou {froid: n} (data/biomes).
func climat_a(x: float) -> Dictionary:
	var c: Dictionary = Donnees.biomes["biomes"].get(_biome_sol(x), {}).get("climat", {}).duplicate()
	# la saison ajoute son froid ou sa chaleur ; au désert, l'hiver ne fait que tempérer
	var s: Dictionary = Etat.saison().get("climat", {})
	for type in s:
		c[type] = int(c.get(type, 0)) + int(s[type])
	# la pluie et la neige refroidissent, sauf dans les zones chaudes où elles ne tombent pas
	var m := Etat.meteo()
	var abri := abri_a(x)
	var ab: Dictionary = abri.def["abri"] if abri else {}
	if ab.has("froid_retire") and c.has("froid"):
		c["froid"] = int(c["froid"]) - int(ab["froid_retire"])
		if int(c["froid"]) <= 0:
			c.erase("froid")
	if m["force"] >= 0.5 and not est_zone_chaude(x) and not ab.get("meteo", false):
		var mc: Dictionary = m.get("climat", {})
		for type in mc:
			c[type] = int(c.get(type, 0)) + int(mc[type])
	if c.has("chaleur") and c.has("froid"):
		var net := int(c["chaleur"]) - int(c["froid"])
		c.erase("chaleur")
		c.erase("froid")
		if net > 0:
			c["chaleur"] = net
		elif net < 0:
			c["froid"] = -net
	return c


func est_zone_chaude(x: float) -> bool:
	return int(Donnees.biomes["biomes"].get(_biome_sol(x), {}).get("climat", {}).get("chaleur", 0)) > 0


## Intervalles [début, fin[ des zones chaudes (biomes avec chaleur), pour la neige de l'hiver.
func zones_chaudes() -> Array:
	var res := []
	var seq: Array = desc["segments"]
	for i in seq.size():
		var b: String = Donnees.segments_par_id[seq[i]]["biome"]
		if int(Donnees.biomes["biomes"].get(b, {}).get("climat", {}).get("chaleur", 0)) > 0:
			if not res.is_empty() and res[-1].y == i * 480.0:
				res[-1].y = (i + 1) * 480.0
			else:
				res.append(Vector2(i * 480.0, (i + 1) * 480.0))
	return res


func _couleurs_sol(biome: String) -> Array:
	var cs: Dictionary = Donnees.biomes["biomes"].get(biome, {}).get("couleurs_sol", Donnees.biomes["couleurs_sol"])
	return [Donnees.couleur(cs["herbe_claire"]), Donnees.couleur(cs["herbe"]), Donnees.couleur(cs["terre"]), Donnees.couleur(cs["terre_profonde"])]


func _dessiner_sol() -> void:
	var hs: Array = desc["hauteurs"]
	var pas: int = desc["pas_colonne"]
	for c in hs.size() - 1:
		for k in range(0, pas, 4):
			var x0 := float(c * pas + k)
			# chaque tranche déborde d'un pixel sur la suivante : aucune fente entre deux tranches,
			# même avec une mise à l'échelle non entière (fenêtre redimensionnée, écran Windows à 125 %)
			var x1 := x0 + 5.0
			var y0: float = lerp(float(hs[c]), float(hs[c + 1]), float(k) / pas)
			var y1: float = lerp(float(hs[c]), float(hs[c + 1]), float(k + 5) / pas)
			var cols := _couleurs_sol(_biome_sol(x0))
			var herbe_claire: Color = cols[0]
			var herbe: Color = cols[1]
			var terre: Color = cols[2]
			var profonde: Color = cols[3]
			_sol.draw_colored_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, 420), Vector2(x0, 420)]), profonde)
			_sol.draw_colored_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, y1 + 22), Vector2(x0, y0 + 22)]), terre)
			_sol.draw_colored_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, y1 + 4), Vector2(x0, y0 + 4)]), herbe)
			_sol.draw_colored_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, y1 + 1), Vector2(x0, y0 + 1)]), herbe_claire)
			# détails au pixel d'écran (demi-unité, Donnees.ECHELLE_ART) : brins d'herbe sur la crête,
			# mottes dans l'herbe, cailloux et racines dans la terre. Dérivés de la position (déterministes).
			var g := hash([desc["graine"], int(x0)])
			for j in 4:
				var bx := x0 + j
				var by: float = round(lerp(y0, y1, float(j) / 5.0) * 2.0) / 2.0
				var hb := (g >> (j * 3)) & 7
				if hb >= 3:
					var hauteur := 0.5 * float(hb - 2)
					_sol.draw_rect(Rect2(bx + 0.5 * float(j % 2), by - hauteur, 0.5, hauteur), herbe if hb % 2 else herbe_claire)
				if (g >> (12 + j)) & 3 == 0:
					_sol.draw_rect(Rect2(bx, by + 2.0 + 0.5 * float(j % 3), 0.5, 0.5), herbe_claire)
			var v := g % 11
			var y: float = round(y0)
			if v == 0:
				_sol.draw_rect(Rect2(x0, y - 2, 0.5, 2), herbe)
				_sol.draw_rect(Rect2(x0 + 1.5, y - 1.5, 0.5, 1.5), herbe_claire)
			elif v == 1:
				_sol.draw_rect(Rect2(x0, y + 9, 1.5, 1), profonde)
				_sol.draw_rect(Rect2(x0 + 0.5, y + 9, 0.5, 0.5), terre)
			elif v == 2:
				_sol.draw_rect(Rect2(x0 + 1, y + 14.5, 1, 0.5), profonde)
			elif v == 3:
				_sol.draw_rect(Rect2(x0 + 0.5, y + 26, 1, 0.5), terre)


func _dessiner_eau() -> void:
	var ce: Dictionary = Donnees.biomes["couleurs_eau"]
	var fond := Donnees.couleur(ce["fond"])
	var surface := Donnees.couleur(ce["surface"])
	for e in desc.get("eaux", []):
		var s := float(e["surface"])
		var x := float(e["x0"])
		while x < float(e["x1"]):
			var h := hauteur_sol(x)
			if h > s:
				_eau.draw_rect(Rect2(x, s, 2, h - s + 1), fond)
				if int(x / 2 + Time.get_ticks_msec() / 400) % 7 != 0:
					_eau.draw_rect(Rect2(x, s, 2, 1), surface)
			x += 2.0


## Parallax2D (Godot 4.4) ignore le zoom de la caméra (x2, Donnees.ECHELLE_ART) : chaque couche
## reçoit à la main le coin haut-gauche de la vue, en unités du monde.
func _parallaxe() -> Parallax2D:
	var p := Parallax2D.new()
	p.ignore_camera_scroll = true
	_parallaxes.append(p)
	return p


func _suivre_parallaxes() -> void:
	if not is_inside_tree():
		return
	var coin := get_viewport().get_canvas_transform().affine_inverse() * Vector2.ZERO
	for p in _parallaxes:
		if is_instance_valid(p):
			p.screen_offset = coin


func _process(delta: float) -> void:
	_suivre_parallaxes()
	if _eau:
		_eau.queue_redraw()
	if _cadrage_bas:
		var vue := get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
		_cadrage_bas.position.y = round(vue.end.y - 270.0)


## Fond lointain du biome qui se trouve sous une colonne de la bande lointaine.
func _lointain_colonne(xl: float, defil: float, demi_ecran: float) -> String:
	var x := (xl - demi_ecran * (1.0 - defil)) / defil   # x du monde vu au centre de l'écran
	var i := int(floor(x / 480.0))
	var bi := _biome_segment(i)
	if bi == "transition":
		bi = _biome_segment(i - 1) if fposmod(x, 480.0) < 240.0 else _biome_segment(i + 1)
	var id: String = _lointain_de.get(bi, "")
	if id == "" and not _lointain_de.is_empty():
		id = _lointain_de.values()[0]
	return id


## Construit la bande lointaine du monde, en morceaux de 2048 px : chaque colonne reprend le fond
## de son biome ; près d'une frontière, chaque fond n'est gardé que sous une ligne qui descend vers
## l'horizon à mesure que l'autre biome prend la place.
func _bande_lointaine(defil: float) -> Array:
	var res := []
	if _lointain_de.is_empty():
		return res
	var E := Donnees.ECHELLE_ART       # la bande est construite en résolution d'art
	var ecran := get_viewport().get_visible_rect().size.x / E if is_inside_tree() else 480.0
	var demi := ecran / 2.0
	var zone := 72.0          # largeur du passage d'une chaîne à l'autre (px de la bande)
	var debut := -demi
	var fin := largeur * defil + ecran * 1.5
	var images := {}
	var hauts := {}           # première ligne non vide de chaque fond (sommets)
	for id in _lointain_de.values():
		if not images.has(id):
			var img: Image = Donnees.image_art(Donnees.segments_par_id[id]["image"])
			images[id] = img
			hauts[id] = img.get_used_rect().position.y
	var h := 270 * E
	var x0 := int(floor(debut)) * E
	while x0 < int(fin) * E:
		var w: int = mini(2048, int(fin) * E - x0)
		var bande := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for c in w:
			var xl := float(x0 + c) / E
			# part de chaque fond dans la fenêtre autour de la colonne
			var part := {}
			for k in 9:
				var id := _lointain_colonne(xl + zone * (float(k) / 8.0 - 0.5), defil, demi)
				part[id] = part.get(id, 0.0) + 1.0 / 9.0
			var ordre: Array = part.keys()
			ordre.sort_custom(func(u, v): return part[u] < part[v])
			for id in ordre:
				var q: float = smoothstep(0.0, 1.0, part[id])
				var haut: int = hauts[id]
				var coupe := int(round(haut + (h - haut) * (1.0 - q)))   # en pixels d'art
				if coupe >= h:
					continue
				var src: Image = images[id]
				var sx := posmod(x0 + c, src.get_width())
				bande.blend_rect(src, Rect2i(sx, coupe, 1, h - coupe), Vector2i(c, coupe))
		var sp := Sprite2D.new()
		var tex := ImageTexture.create_from_image(bande)
		tex.set_size_override(Vector2i(w / E, h / E))
		sp.texture = tex
		sp.centered = false
		sp.position = Vector2(float(x0) / E, 0)
		res.append(sp)
		x0 += w
	return res


# ------------------------------------------------------------------ objets
func tous_les_objets() -> Array:
	return objets + places


func objet_proche(x: float, portee: float) -> Node:
	var meilleur: Node = null
	var dist := portee
	for o in tous_les_objets():
		if is_instance_valid(o) and o.est_interactif():
			var dx: float = abs(o.position.x - x)
			if dx <= max(dist, o.portee()) and dx <= max(portee, o.portee()):
				dist = dx
				meilleur = o
	return meilleur


func distance_humain(x: float) -> float:
	var d := INF
	for c in get_children():
		if "membre_id" in c:
			d = min(d, abs(c.position.x - x))
	return d


func humain_proche(x: float) -> Node:
	var meilleur: Node = null
	for c in get_children():
		if "membre_id" in c and (meilleur == null or abs(c.position.x - x) < abs(meilleur.position.x - x)):
			meilleur = c
	return meilleur


func position_humain_proche(x: float) -> float:
	var meilleur := INF
	var px := x
	for c in get_children():
		if "membre_id" in c and abs(c.position.x - x) < meilleur:
			meilleur = abs(c.position.x - x)
			px = c.position.x
	return px


func objet_type_proche(id: String, x: float) -> Node:
	var meilleur: Node = null
	for o in tous_les_objets():
		if is_instance_valid(o) and (o.def["id"] == id or o.def.get("categorie", "") == id) and o.est_interactif():
			if meilleur == null or abs(o.position.x - x) < abs(meilleur.position.x - x):
				meilleur = o
	return meilleur


func objet_sous(point: Vector2) -> Node:
	var meilleur: Node = null
	var dist := INF
	for o in tous_les_objets():
		if is_instance_valid(o) and o.est_interactif() and o.rect_clic().has_point(point):
			var d: float = abs(o.position.x - point.x)
			if d < dist:
				dist = d
				meilleur = o
	return meilleur


## Objet d'un type donné à portée, qu'il soit posé par le joueur ou né avec le monde.
func objet_id_proche(id: String, x: float, portee: float) -> Node:
	var o := objet_place_proche(id, x, portee)
	if o:
		return o
	for n in objets:
		if is_instance_valid(n) and n.def["id"] == id and abs(n.position.x - x) <= portee:
			return n
	return null


## Abri (grotte) qui couvre ce point, ou null.
func abri_a(x: float) -> Node:
	for n in objets:
		if is_instance_valid(n) and n.def.has("abri") and abs(n.position.x - x) <= float(n.def["abri"].get("rayon_px", 30)):
			return n
	return null


func objet_place_proche(id: String, x: float, portee: float) -> Node:
	for o in places:
		if is_instance_valid(o) and o.def["id"] == id and not o.epuise and abs(o.position.x - x) <= portee:
			return o
	return null


func placer_objet(id: String, x: float) -> Node:
	var n := ScObjet.instantiate()
	_jeu.add_child(n)
	n.configurer(Donnees.objets[id], -1, x, self)
	places.append(n)
	return n


func retirer_objet(o: Node) -> void:
	places.erase(o)
	o.queue_free()


# ------------------------------------------------------------------ sauvegarde
func vers_dict() -> Dictionary:
	var etats := {}
	for o in objets:
		if o.usages > 0 or o.epuise:
			etats[str(o.index)] = o.vers_dict()
	var p := []
	for o in places:
		if is_instance_valid(o):
			p.append({"id": o.def["id"], "etat": o.vers_dict()})
	return {"objets": etats, "places": p, "traces": traces.vers_liste()}


func depuis_dict(d: Dictionary) -> void:
	for cle in d.get("objets", {}):
		for o in objets:
			if o.index == int(cle):
				o.depuis_dict(d["objets"][cle])
	for p in d.get("places", []):
		var n := placer_objet(p["id"], float(p["etat"]["x"]))
		n.depuis_dict(p["etat"])
	traces.depuis_liste(d.get("traces", []))
