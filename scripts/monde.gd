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
var _lointains: Dictionary = {}     # id de segment lointain -> Parallax2D
var _lointain_de: Dictionary = {}    # biome -> id de segment lointain
var _lointain_actuel := ""
var _milieu: Node2D
var _cadrage: Node2D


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
	var ciel := Parallax2D.new()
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
	# couche lointaine : un fond par biome (collines, dunes, forêts au loin), qui suit le biome
	# où se trouve le personnage ; fondu d'un fond à l'autre au changement de biome.
	var loin := Node2D.new()
	loin.name = "Lointain"
	loin.z_index = -20
	add_child(loin)
	_loin = loin
	_lointains.clear()
	_lointain_de.clear()
	var par_biome := {}
	for sg in Donnees.segments:
		if sg["couche"] != "loin":
			continue
		for b in sg.get("biomes_lointain", []):
			if not par_biome.has(b):
				par_biome[b] = []
			par_biome[b].append(sg["id"])
	for b in par_biome:
		var ids: Array = par_biome[b]
		var id: String = ids[hash([desc["graine"], b, "lointain"]) % ids.size()]
		_lointain_de[b] = id
		if _lointains.has(id):
			continue
		var p := Parallax2D.new()
		p.scroll_scale = Vector2(couches.get("loin", {}).get("defilement", 0.2), 1)
		p.repeat_size = Vector2(480, 0)
		p.repeat_times = 3
		var sp := Sprite2D.new()
		sp.texture = Donnees.texture(Donnees.segments_par_id[id]["image"])
		sp.centered = false
		p.add_child(sp)
		p.modulate.a = 0.0
		loin.add_child(p)
		_lointains[id] = p
	_lointain_actuel = _lointain_de.get(_biome_sol(float(desc.get("camp_x", 0))), "")
	if _lointain_actuel == "" and not _lointain_de.is_empty():
		_lointain_actuel = _lointain_de.values()[0]
	if _lointains.has(_lointain_actuel):
		_lointains[_lointain_actuel].modulate.a = 1.0

	# couche principale : les segments assemblés du monde, alignés sur le sol
	var milieu := Parallax2D.new()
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
	var p := Parallax2D.new()
	p.scroll_scale = Vector2(s, 1)
	p.z_index = 8
	for c in desc.get("cadrage", []):
		var def: Dictionary = Donnees.objets.get(c["id"], {})
		if def.is_empty():
			continue
		var sp := FabriqueSprites.creer(def["sprite"])
		sp.position = Vector2(round(float(c["x"]) * s), 272)
		p.add_child(sp)
	add_child(p)
	_cadrage = p


func hauteur_sol(x: float) -> float:
	return GenerateurMonde.hauteur_a(desc, x)


func _biome_segment(i: int) -> String:
	var seq: Array = desc["segments"]
	return Donnees.segments_par_id[seq[clampi(i, 0, seq.size() - 1)]]["biome"]


## Biome du sol en x. Dans un segment de transition, le sol passe d'un biome voisin à l'autre
## par tranches de 4 px tirées de la graine, de plus en plus souvent vers la droite : une lisière
## irrégulière plutôt qu'une coupure nette.
func _biome_sol(x: float) -> String:
	var i := int(x / 480.0)
	var biome := _biome_segment(i)
	if biome != "transition":
		return biome
	var t := clampf((x - i * 480.0 - 30.0) / 420.0, 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var tirage := float(hash([desc["graine"], "sol", int(x / 4.0)]) % 1000) / 1000.0
	return _biome_segment(i + 1) if tirage < t else _biome_segment(i - 1)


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
			var x1 := x0 + 4.0
			var y0: float = lerp(float(hs[c]), float(hs[c + 1]), float(k) / pas)
			var y1: float = lerp(float(hs[c]), float(hs[c + 1]), float(k + 4) / pas)
			var cols := _couleurs_sol(_biome_sol(x0))
			var herbe_claire: Color = cols[0]
			var herbe: Color = cols[1]
			var terre: Color = cols[2]
			var profonde: Color = cols[3]
			_sol.draw_colored_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, 300), Vector2(x0, 300)]), profonde)
			_sol.draw_colored_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, y1 + 22), Vector2(x0, y0 + 22)]), terre)
			_sol.draw_colored_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, y1 + 4), Vector2(x0, y0 + 4)]), herbe)
			_sol.draw_colored_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, y1 + 1), Vector2(x0, y0 + 1)]), herbe_claire)
			# touffes et cailloux réguliers, dérivés de la position (déterministes)
			var y: float = round(y0)
			var v := hash([desc["graine"], int(x0)]) % 11
			if v == 0:
				_sol.draw_rect(Rect2(x0, y - 2, 1, 2), herbe)
				_sol.draw_rect(Rect2(x0 + 2, y - 1, 1, 1), herbe_claire)
			elif v == 1:
				_sol.draw_rect(Rect2(x0, y + 9, 2, 1), profonde)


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


func _process(delta: float) -> void:
	if _eau:
		_eau.queue_redraw()
	_suivre_lointain(delta)


## Le lointain suit le biome sous la caméra ; une transition garde le fond précédent.
func _suivre_lointain(delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or _lointains.is_empty():
		return
	var b := _biome_sol(cam.get_screen_center_position().x)
	if _lointain_de.has(b):
		_lointain_actuel = _lointain_de[b]
	for id in _lointains:
		var p: Parallax2D = _lointains[id]
		p.modulate.a = move_toward(p.modulate.a, 1.0 if id == _lointain_actuel else 0.0, delta * 0.8)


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
