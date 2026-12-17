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
var position_arrivee := NAN    # où apparaît le prochain membre recruté
var ponts: Dictionary = {}      # id d'étendue d'eau -> true : rivières franchies par un pont

var _decor: Node2D
var _jeu: Node2D
var _sol: Node2D
var _eau: Node2D
var _etoiles: Sprite2D
var _loin: Node2D
var _loin_p: Parallax2D
var _cadrage_bas: Node2D
var _lointain_de: Dictionary = {}    # biome -> ids de segments lointains possibles
var _milieu: Node2D
var _cadrage: Node2D
var _cycle: Node = null
var _meteo: Node = null
var _etats_en_attente: Dictionary = {}   # index -> état sauvegardé d'un objet pas encore chargé
var _bords_signales: Dictionary = {}     # type d'eau -> instant du dernier signal
var _parallaxes: Array = []           # couches suivies à la main (voir _suivre_parallaxes)
var _lisieres: Dictionary = {}        # i -> vrai : lisière posée entre les segments i-1 et i
var _images_art: Dictionary = {}      # chemin -> [image, image retournée] (lisières)


func construire(d: Dictionary) -> void:
	desc = d
	for c in get_children():
		c.queue_free()
	objets.clear()
	places.clear()
	ponts.clear()
	_etats_en_attente.clear()

	var amb := CanvasModulate.new()
	amb.color = Color.html("#" + _ambiance().get("modulation", "ffffff"))
	add_child(amb)

	_construire_fonds()

	_sol = Node2D.new()
	_sol.name = "Sol"
	_sol.z_index = 0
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
	_cycle = cycle

	for t in d["troncons"]:
		_poser_troncon(t)

	# la saison teinte tout ce qui est posé (les tronçons suivants en héritent à leur pose)
	for n in [_loin, _milieu, _sol, _decor, _jeu, _cadrage]:
		if n:
			cycle.teinter(n)
	var meteo := ScMeteo.instantiate()
	add_child(meteo)
	meteo.configurer(self, cycle)
	_meteo = meteo
	# les terres voisines sont générées tout de suite : on voit l'océan des deux côtés
	etendre(1)
	etendre(-1)


## Génère et pose le tronçon voisin (continent suivant et son océan), à l'est ou à l'ouest.
func etendre(sens: int) -> void:
	var t := GenerateurMonde.etendre(desc, Donnees, sens)
	var r: Dictionary = desc["troncons"][-1] if sens > 0 else desc["troncons"][0]
	r["objets"] = t["objets"]
	r["cadrage"] = t["cadrage"]
	var noeuds := _poser_troncon(r)
	_maj_zone_active(true)
	if _cycle:
		for n in noeuds:
			_cycle.teinter_enfant(n)
		_cycle.maj_zones(zones_chaudes())
	if _meteo:
		_meteo.maj_zones(zones_chaudes())


## Pose à l'écran un tronçon de desc : fonds, sol, lointain, objets et cadrage. Renvoie les nœuds créés.
func _poser_troncon(r: Dictionary) -> Array:
	var seg := float(desc["largeur_segment"])
	var x0 := float(r["seg_debut"]) * seg
	var x1 := float(r["seg_fin"]) * seg
	var noeuds := []
	for i in range(int(r["seg_debut"]), int(r["seg_fin"])):
		var s := Sprite2D.new()
		s.texture = Donnees.texture(Donnees.segments_par_id[GenerateurMonde.segment_a(desc, i)]["image"])
		s.centered = false
		s.position = Vector2(i * seg, 0)
		_milieu.add_child(s)
		noeuds.append(s)
	# lisières : entre deux biomes, une frontière sinueuse au lieu d'une coupure droite
	for i in range(int(r["seg_debut"]), int(r["seg_fin"]) + 1):
		var l := _lisiere(i)
		if l:
			_milieu.add_child(l)
			noeuds.append(l)
	# le sol est dessiné en morceaux d'un segment : le moteur ne dessine que ceux qui sont à l'écran
	# (un seul morceau par continent envoyait des dizaines de milliers d'ordres de dessin par image)
	for i in range(int(r["seg_debut"]), int(r["seg_fin"])):
		var sol := Node2D.new()
		sol.set_meta("x0", i * seg)
		sol.set_meta("x1", (i + 1) * seg)
		sol.draw.connect(_dessiner_sol.bind(sol))
		_sol.add_child(sol)
		noeuds.append(sol)
	var defil: float = Donnees.fonds.get("couches", {}).get("loin", {}).get("defilement", 0.2)
	for sp in _bande_lointaine(defil, x0, x1, r["k"] == desc["k_min"], r["k"] == desc["k_max"]):
		_loin_p.add_child(sp)
		noeuds.append(sp)
	var liste: Array = r.get("objets", desc["objets"])
	for o in liste:
		if float(o["x"]) < x0 or float(o["x"]) >= x1:
			continue
		var def: Dictionary = Donnees.objets.get(o["id"], {})
		if def.is_empty():
			continue
		var n := ScObjet.instantiate()
		(_jeu if def.get("plan") == "jeu" else _decor).add_child(n)
		n.configurer(def, int(o["index"]), float(o["x"]), self)
		objets.append(n)
		noeuds.append(n)
		var cle := str(o["index"])
		if _etats_en_attente.has(cle):
			n.depuis_dict(_etats_en_attente[cle])
			_etats_en_attente.erase(cle)
	noeuds.append_array(_poser_cadrage(r.get("cadrage", desc["cadrage"]), x0, x1))
	return noeuds


## Lisière entre les segments i-1 et i quand leurs biomes diffèrent : une bande qui chevauche la
## jointure, où chaque ligne de pixels passe d'un paysage à l'autre sur une frontière sinueuse
## (déterministe, tirée de la graine). Au-delà de son bord, chaque paysage se prolonge en miroir.
## Réglages dans data/fonds (« lisiere »).
func _lisiere(i: int) -> Sprite2D:
	var conf: Dictionary = Donnees.fonds.get("lisiere", {})
	if conf.is_empty() or _lisieres.has(i):
		return null
	var seg0 := int(desc["seg0"])
	if i - 1 < seg0 or i >= seg0 + desc["segments"].size():
		return null                       # le voisin n'est pas encore généré
	var ga: Dictionary = Donnees.segments_par_id[GenerateurMonde.segment_a(desc, i - 1)]
	var dr: Dictionary = Donnees.segments_par_id[GenerateurMonde.segment_a(desc, i)]
	var exclus: Array = conf.get("biomes_exclus", [])
	if ga["biome"] == dr["biome"] or ga["biome"] in exclus or dr["biome"] in exclus:
		return null
	_lisieres[i] = true
	var E := Donnees.ECHELLE_ART
	var Z := int(conf.get("demi_largeur_px", 64)) * E
	var A := float(conf.get("amplitude_px", 40)) * E
	var gauche: Array = _image_art(ga["image"])
	var droite: Array = _image_art(dr["image"])
	var Wi: int = gauche[0].get_width()
	var H: int = gauche[0].get_height()
	var bande := Image.create(2 * Z, H, false, Image.FORMAT_RGBA8)
	var g := hash([desc["graine"], i, "lisiere"])
	var p1 := float(g % 1000) / 159.0
	var p2 := float((g / 1000) % 1000) / 159.0
	var p3 := float((g / 1000000) % 1000) / 159.0
	for y in H:
		var t := float(y)
		var b := Z + int(round(A * (0.5 * sin(t / 37.0 + p1) + 0.3 * sin(t / 9.0 + p2) + 0.2 * sin(t / 3.1 + p3))))
		b = clampi(b, 0, 2 * Z)
		# paysage de gauche : sa fin, puis son miroir au-delà de la jointure
		var n := mini(b, Z)
		if n > 0:
			bande.blit_rect(gauche[0], Rect2i(Wi - Z, y, n, 1), Vector2i(0, y))
		if b > Z:
			bande.blit_rect(gauche[1], Rect2i(0, y, b - Z, 1), Vector2i(Z, y))
		# paysage de droite : son miroir avant la jointure, puis son début
		if b < Z:
			bande.blit_rect(droite[1], Rect2i(Wi - Z + b, y, Z - b, 1), Vector2i(b, y))
		var d0 := maxi(b, Z)
		bande.blit_rect(droite[0], Rect2i(d0 - Z, y, 2 * Z - d0, 1), Vector2i(d0, y))
	var tex := ImageTexture.create_from_image(bande)
	tex.set_size_override(Vector2i(2 * Z / E, H / E))
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.centered = false
	sp.position = Vector2(float(i) * float(desc["largeur_segment"]) - float(Z / E), 0)
	return sp


## Image d'un fond en résolution d'art et sa copie retournée (miroir), gardées pour les lisières.
func _image_art(chemin: String) -> Array:
	if not _images_art.has(chemin):
		var img := Donnees.image_art(chemin)
		var mir := img.duplicate()
		mir.flip_x()
		_images_art[chemin] = [img, mir]
	return _images_art[chemin]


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
	# nuages : couche à part qui défile très lentement avec le paysage
	var conf_nuages: Dictionary = Donnees.fonds.get("nuages", {})
	if not conf_nuages.is_empty():
		var nu := _parallaxe()
		var v := float(conf_nuages.get("defilement", 0.05))
		nu.scroll_scale = Vector2(v, 0)
		nu.repeat_size = Vector2(480, 0)
		nu.repeat_times = 3
		nu.z_index = -29
		var sn := Sprite2D.new()
		sn.texture = Donnees.texture(conf_nuages["image"])
		sn.centered = false
		nu.add_child(sn)
		add_child(nu)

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
	# chaque biome a ses fonds lointains possibles ; chaque continent tire le sien
	_lointain_de = par_biome
	for bi in _lointain_de:
		_lointain_de[bi].sort()
	var defil: float = couches.get("loin", {}).get("defilement", 0.2)
	_loin_p = _parallaxe()
	_loin_p.scroll_scale = Vector2(defil, 1)
	loin.add_child(_loin_p)

	# couche principale : les segments assemblés du monde, alignés sur le sol (posés par tronçon)
	# Les jointures restent nettes : tous les segments partagent la hauteur de leurs crêtes aux
	# bords, et les lisières entre biomes sont dessinées dans les segments de transition.
	var milieu := _parallaxe()
	milieu.scroll_scale = Vector2(couches.get("milieu", {}).get("defilement", 1.0), 1)
	milieu.z_index = -10
	add_child(milieu)
	_milieu = milieu


func _construire_cadrage() -> void:
	# Le premier plan défile plus vite que le jeu : un élément posé en x*s passe devant le joueur
	# quand la caméra est en x.
	var s: float = Donnees.fonds.get("couches", {}).get("cadrage", {}).get("defilement", 1.25)
	var p := _parallaxe()
	p.scroll_scale = Vector2(s, 1)
	p.z_index = 8
	p.visible = bool(Donnees.fonds.get("couches", {}).get("cadrage", {}).get("visible", true))
	# les éléments de cadrage restent collés au bas de l'écran, quelle que soit sa hauteur
	var bas := Node2D.new()
	p.add_child(bas)
	add_child(p)
	_cadrage = p
	_cadrage_bas = bas


func _poser_cadrage(liste: Array, x0: float, x1: float) -> Array:
	var s: float = Donnees.fonds.get("couches", {}).get("cadrage", {}).get("defilement", 1.25)
	var res := []
	for c in liste:
		if float(c["x"]) < x0 or float(c["x"]) >= x1:
			continue
		var def: Dictionary = Donnees.objets.get(c["id"], {})
		if def.is_empty():
			continue
		var sp := FabriqueSprites.creer(def["sprite"])
		sp.position = Vector2(round(float(c["x"]) * s), 272)
		_cadrage_bas.add_child(sp)
		res.append(sp)
	return res


## Bornes où l'on peut marcher : tout le monde chargé (l'eau arrête la marche, voir borner()).
func limite_gauche() -> float:
	return GenerateurMonde.x_min(desc) + 8.0


func limite_droite() -> float:
	return GenerateurMonde.x_max(desc) - 8.0


# ------------------------------------------------------------------ eau : gués, ponts, bateaux
## Peut-on passer cette étendue d'eau ? Les gués et les mares se passent à pied, une rivière
## profonde demande un pont, un lac ou la mer une embarcation dans le stock (data/monde).
## avec_embarcation : faux pour les animaux, qui ne prennent pas le bateau.
func franchissable(e: Dictionary, avec_embarcation := true) -> bool:
	match String(e.get("traversee", "libre")):
		"libre":
			return true
		"pont":
			return ponts.has(e["id"])
		"bateau":
			if not avec_embarcation:
				return false
			return embarcation_pour(e) != ""
	return false


## Embarcation du stock qui permet de naviguer sur cette eau (la plus simple d'abord), ou "".
func embarcation_pour(e: Dictionary) -> String:
	for id in e.get("embarcations", []):
		if Etat.quantite(id) > 0:
			return id
	return ""


## Où s'arrête une marche de x0 vers x1 : au bord de la première eau infranchissable.
## Si l'on est déjà dans l'eau (débarqué d'un tronçon chargé, embarcation perdue), on peut en sortir.
func borner(x0: float, x1: float, avec_embarcation := true) -> float:
	var x := clampf(x1, limite_gauche(), limite_droite())
	for e in desc.get("eaux", []):
		if franchissable(e, avec_embarcation):
			continue
		var g := float(e["rive_g"]) - 4.0
		var d := float(e["rive_d"]) + 4.0
		if x0 <= g and x > g:
			x = g
		elif x0 >= d and x < d:
			x = d
	return x


## Signale (une fois de temps en temps) qu'un membre bute sur une eau : éclaire pont ou bateau.
func signaler_bord(x: float) -> void:
	var e := {}
	for eau in desc.get("eaux", []):
		if x >= float(eau["rive_g"]) - 10.0 and x <= float(eau["rive_d"]) + 10.0:
			e = eau
	if e.is_empty():
		return
	var type: String = e["type"]
	var maintenant := Time.get_ticks_msec() / 1000.0
	if maintenant - float(_bords_signales.get(type, -100.0)) < 20.0:
		return
	_bords_signales[type] = maintenant
	Etat.signaler("bord_" + type)


## Hauteur où se tient un humain en x : sur le pont, dans l'embarcation, sinon sur le sol.
func hauteur_pas(x: float) -> float:
	var e := GenerateurMonde.eau_a(desc, x)
	var sol := hauteur_sol(x)
	if e.is_empty() or sol <= float(e["surface"]):
		return sol
	if e["traversee"] == "pont" and ponts.has(e["id"]):
		return float(e["surface"]) - float(Donnees.generation["pont"]["hauteur_tablier_px"])
	if e["traversee"] == "bateau":
		return float(e["surface"]) + 1.0
	return sol


## Embarcation à dessiner sous un humain en x, ou "".
func embarcation_a(x: float) -> String:
	var e := GenerateurMonde.eau_a(desc, x)
	if e.is_empty() or e["traversee"] != "bateau" or hauteur_sol(x) <= float(e["surface"]):
		return ""
	return embarcation_pour(e)


## Rivière sans pont à portée (pour la construction d'un pont), ou un dictionnaire vide.
func eau_a_ponter(x: float, portee: float) -> Dictionary:
	for e in desc.get("eaux", []):
		if e["traversee"] == "pont" and not ponts.has(e["id"]) and x >= float(e["rive_g"]) - portee and x <= float(e["rive_d"]) + portee:
			return e
	return {}


func poser_pont(e: Dictionary) -> void:
	ponts[e["id"]] = true
	if Donnees.generation["pont"].has("trace"):
		traces.ajouter(Donnees.generation["pont"]["trace"], float(e["rive_g"]) - 6.0)
	_eau.queue_redraw()


func hauteur_sol(x: float) -> float:
	return GenerateurMonde.hauteur_a(desc, x)


func _biome_segment(i: int) -> String:
	return Donnees.segments_par_id[GenerateurMonde.segment_a(desc, i)]["biome"]


## Biome du sol en x. Dans un segment de transition, le sol change franchement au milieu :
## l'ancienne lisière tirée par tranches de 4 px dessinait des bandes verticales dans la terre.
func _biome_sol(x: float) -> String:
	var seg := float(desc["largeur_segment"])
	var i := int(floor(x / seg))
	var biome := _biome_segment(i)
	if biome != "transition":
		return biome
	return _biome_segment(i - 1) if fposmod(x, seg) < seg / 2.0 else _biome_segment(i + 1)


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
	var seg := float(desc["largeur_segment"])
	var seq: Array = desc["segments"]
	for j in seq.size():
		var i := j + int(desc["seg0"])
		var b: String = Donnees.segments_par_id[seq[j]]["biome"]
		if int(Donnees.biomes["biomes"].get(b, {}).get("climat", {}).get("chaleur", 0)) > 0:
			if not res.is_empty() and res[-1].y == i * seg:
				res[-1].y = (i + 1) * seg
			else:
				res.append(Vector2(i * seg, (i + 1) * seg))
	return res


func _couleurs_sol(biome: String, x: float = NAN) -> Array:
	var bd: Dictionary = Donnees.biomes["biomes"].get(biome, {})
	var cs: Dictionary = bd.get("couleurs_sol", Donnees.biomes["couleurs_sol"])
	# neige des sommets : au-dessus d'une altitude, le sol du biome blanchit (data/biomes)
	if bd.has("neige") and not is_nan(x):
		var alt := float(Donnees.biomes["hauteur_base_px"]) - hauteur_sol(x)
		var seuil := float(bd["neige"]["altitude_min_px"])
		# lisière irrégulière, dérivée de la position (déterministe) ; la neige ne couvre que le dessus
		seuil += 4.0 * sin(x * 0.031) + 2.0 * sin(x * 0.17)
		if alt >= seuil:
			cs = cs.duplicate()
			cs.merge(bd["neige"]["couleurs_sol"], true)
	return [Donnees.couleur(cs["herbe_claire"]), Donnees.couleur(cs["herbe"]), Donnees.couleur(cs["terre"]), Donnees.couleur(cs["terre_profonde"])]


## Pinceau du sol : rassemble rectangles et quadrilatères d'un morceau de sol en une seule liste de
## triangles, envoyée au moteur en UN appel de dessin (au lieu d'un appel par forme : le sol en
## coûtait des milliers par image, ce qui faisait ramer le jeu sur téléphone).
class Pinceau:
	var points := PackedVector2Array()
	var couleurs := PackedColorArray()
	var indices := PackedInt32Array()

	func quad(pts: PackedVector2Array, c: Color) -> void:
		var i := points.size()
		points.append_array(pts)
		couleurs.append_array(PackedColorArray([c, c, c, c]))
		indices.append_array(PackedInt32Array([i, i + 1, i + 2, i, i + 2, i + 3]))

	func draw_rect(r: Rect2, c: Color) -> void:
		quad(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), c)

	func finir(n: CanvasItem) -> void:
		if not indices.is_empty():
			RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), indices, points, couleurs)


## Couleur du sous-sol à une profondeur donnée (unités sous la surface) : terre sur 22 unités,
## puis terre profonde ; le biome est pris en biais (0,8 unité vers la gauche par unité de profondeur).
func _couleur_sous_sol(x: float, profondeur: float) -> Color:
	var cs: Array = _couleurs_sol(_biome_sol(x - 6.0 - profondeur * 0.8), x)
	return cs[2] if profondeur < 22.0 else cs[3]


func _tranche_sol(n: Pinceau, x0: float, x1: float, y0: float, y1: float, d0: float, d1: float, c: Color) -> void:
	n.quad(PackedVector2Array([Vector2(x0, y0 + d0), Vector2(x1, y1 + d0), Vector2(x1, minf(y1 + d1, 420.0)), Vector2(x0, minf(y0 + d1, 420.0))]), c)


func _dessiner_sol(noeud: Node2D) -> void:
	var n := Pinceau.new()
	var xa: float = noeud.get_meta("x0")
	var xb: float = noeud.get_meta("x1")
	var x0 := xa
	while x0 < xb:
		# chaque tranche déborde d'un pixel sur la suivante : aucune fente entre deux tranches,
		# même avec une mise à l'échelle non entière (fenêtre redimensionnée, écran Windows à 125 %)
		var x1 := x0 + 5.0
		var y0: float = hauteur_sol(x0)
		var y1: float = hauteur_sol(x0 + 5.0)
		# entre deux biomes, chaque couche du sol change à un endroit différent (plus loin en
		# profondeur, avec une ondulation) : la limite descend en biais au lieu d'une coupure droite
		var ond := 5.0 * sin(x0 * 0.043) + 3.0 * sin(x0 * 0.17)
		var herbe_claire: Color = _couleurs_sol(_biome_sol(x0 + ond), x0)[0]
		var herbe: Color = _couleurs_sol(_biome_sol(x0 + ond - 4.0), x0)[1]
		var terre: Color = _couleurs_sol(_biome_sol(x0 + ond * 1.5 - 14.0), x0)[2]
		var profonde: Color = _couleurs_sol(_biome_sol(x0 + ond * 2.0 - 30.0), x0)[3]
		# sous l'herbe, la limite entre deux sols descend en biais régulier jusqu'au fond (jamais une
		# coupure verticale ni des blocs) : chaque tranche de 3 unités prend le biome un peu plus
		# loin ; les tranches voisines de même couleur sont fusionnées en un seul polygone
		var fond: float = 420.0 - minf(y0, y1)
		var d0 := 0.0
		var c0: Color = _couleur_sous_sol(x0 + ond, 0.0)
		var dy := 3.0
		while dy < fond:
			var c: Color = _couleur_sous_sol(x0 + ond, dy)
			if c != c0:
				_tranche_sol(n, x0, x1, y0, y1, d0, dy, c0)
				d0 = dy
				c0 = c
			dy += 3.0
		_tranche_sol(n, x0, x1, y0, y1, d0, fond, c0)
		n.quad(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, y1 + 4), Vector2(x0, y0 + 4)]), herbe)
		n.quad(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, y1 + 1), Vector2(x0, y0 + 1)]), herbe_claire)
		# détails au pixel d'écran (demi-unité, Donnees.ECHELLE_ART) : brins d'herbe sur la crête,
		# mottes dans l'herbe, cailloux et racines dans la terre. Dérivés de la position (déterministes).
		var g := hash([desc["graine"], int(x0)])
		for j in 4:
			var bx := x0 + j
			var by: float = round(lerp(y0, y1, float(j) / 5.0) * 2.0) / 2.0
			var hb := (g >> (j * 3)) & 7
			if hb >= 3:
				var hauteur := 0.5 * float(hb - 2)
				n.draw_rect(Rect2(bx + 0.5 * float(j % 2), by - hauteur, 0.5, hauteur), herbe if hb % 2 else herbe_claire)
			if (g >> (12 + j)) & 3 == 0:
				n.draw_rect(Rect2(bx, by + 2.0 + 0.5 * float(j % 3), 0.5, 0.5), herbe_claire)
		var v := g % 11
		var y: float = round(y0)
		if v == 0:
			n.draw_rect(Rect2(x0, y - 2, 0.5, 2), herbe)
			n.draw_rect(Rect2(x0 + 1.5, y - 1.5, 0.5, 1.5), herbe_claire)
		elif v == 1:
			n.draw_rect(Rect2(x0, y + 9, 1.5, 1), profonde)
			n.draw_rect(Rect2(x0 + 0.5, y + 9, 0.5, 0.5), terre)
		elif v == 2:
			n.draw_rect(Rect2(x0 + 1, y + 14.5, 1, 0.5), profonde)
		elif v == 3:
			n.draw_rect(Rect2(x0 + 0.5, y + 26, 1, 0.5), terre)
		x0 += 4.0
	_dessiner_sous_sol(n, xa, xb)
	n.finir(noeud)


## Vie du sous-sol (data/biomes, « sous_sol ») : vers de terre, galeries de taupe avec taupinière et
## parfois la taupe, cailloux. Dessinée après toute la terre, au pixel d'écran (demi-unité).
func _dessiner_sous_sol(n: Pinceau, xa: float, xb: float) -> void:
	var ss: Dictionary = Donnees.biomes.get("sous_sol", {})
	if ss.is_empty():
		return
	var cc: Dictionary = ss["couleurs"]
	var col := func(nom: String) -> Color: return Donnees.couleur(cc[nom])
	var sans_taupe: Array = ss.get("biomes_sans_taupe", [])
	var x0 := xa
	while x0 < xb:
		var y0 := hauteur_sol(x0)
		var g := hash([desc["graine"], int(x0), "sous_sol"])
		var r1 := float(g % 10000) / 10000.0
		var r2 := float((g / 10000) % 10000) / 10000.0
		var eau := false
		for e in desc.get("eaux", []):
			if x0 >= float(e["x0"]) - 8.0 and x0 <= float(e["x1"]) + 8.0:
				eau = true
		if eau:
			x0 += 4.0
			continue
		if r1 < float(ss["ver_chance"]):
			# ver de terre : corps annelé qui ondule, à faible profondeur
			var yv: float = round((y0 + 7.0 + r2 * 10.0) * 2.0) / 2.0
			for k in 6:
				var dy := 0.5 * float(int(round(sin(float(k) * 1.3 + r2 * 6.0))))
				n.draw_rect(Rect2(x0 + 0.5 * k, yv + dy, 0.5, 0.5), col.call("ver") if k % 2 else col.call("ver_ombre"))
		elif r1 < float(ss["ver_chance"]) + float(ss["caillou_chance"]):
			# caillou : galet aplati, éclairé par-dessus
			var yc: float = round((y0 + 10.0 + r2 * 40.0) * 2.0) / 2.0
			var lc: float = 1.0 + floor(r2 * 3.0) * 0.5
			n.draw_rect(Rect2(x0, yc, lc + 0.5, 1.0), col.call("caillou"))
			n.draw_rect(Rect2(x0 + 0.5, yc - 0.5, lc - 0.5, 0.5), col.call("caillou_clair"))
		elif r1 > 1.0 - float(ss["galerie_chance"]) and not (_biome_sol(x0) in sans_taupe):
			_dessiner_galerie(n, x0, y0, r2, col, float(ss["taupe_dans_galerie"]))
		x0 += 4.0


## Galerie de taupe : un puits depuis la taupinière, puis un tunnel qui serpente à l'horizontale.
func _dessiner_galerie(n: Pinceau, x0: float, y0: float, r: float, col: Callable, chance_taupe: float) -> void:
	var fond: Color = col.call("galerie_fond")
	var bord: Color = col.call("galerie")
	# taupinière : petit monticule de terre fraîche sur la surface
	var t: Color = _couleurs_sol(_biome_sol(x0), x0)[2]
	for k in 7:
		var h := 0.5 * float(3 - absi(k - 3))
		n.draw_rect(Rect2(x0 - 1.5 + 0.5 * k, y0 - h, 0.5, h + 0.5), t)
	# puits
	var prof := 9.0 + r * 10.0
	n.draw_rect(Rect2(x0, y0 + 1.0, 1.0, prof), fond)
	# tunnel
	var longueur := 18.0 + r * 22.0
	var sens := 1.0 if r < 0.5 else -1.0
	var x := x0
	var y := y0 + prof
	var k := 0
	while absf(x - x0) < longueur:
		var yy: float = round((y + sin(float(k) * 0.06 + r * 5.0) * 2.0) * 2.0) / 2.0
		n.draw_rect(Rect2(x, yy, 0.5, 1.5), fond)
		n.draw_rect(Rect2(x, yy - 0.5, 0.5, 0.5), bord)
		x += 0.5 * sens
		k += 1
	# chambre au bout, parfois avec sa taupe
	var cx := x
	var cy: float = round((y + sin(float(k) * 0.06 + r * 5.0) * 2.0) * 2.0) / 2.0
	n.draw_rect(Rect2(cx - 2.5, cy - 0.5, 5.0, 2.5), fond)
	n.draw_rect(Rect2(cx - 2.0, cy - 1.0, 4.0, 0.5), fond)
	if fmod(r * 7.0, 1.0) < chance_taupe:
		var s := sens
		var taupe: Color = col.call("taupe")
		n.draw_rect(Rect2(cx - 1.5, cy, 3.0, 1.5), taupe)                     # corps
		n.draw_rect(Rect2(cx - 1.0, cy - 0.5, 2.0, 0.5), taupe)
		n.draw_rect(Rect2(cx - 1.0, cy, 1.5, 0.5), col.call("taupe_clair"))   # reflet du pelage
		n.draw_rect(Rect2(cx + (1.5 if s > 0 else -2.0), cy + 0.5, 0.5, 0.5), col.call("museau"))
		n.draw_rect(Rect2(cx + (0.5 if s > 0 else -1.0), cy + 1.5, 0.5, 0.5), col.call("museau"))  # patte fouisseuse


func _vue() -> Rect2:
	return get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()


func _dessiner_eau() -> void:
	var ce: Dictionary = Donnees.biomes["couleurs_eau"]
	var fond := Donnees.couleur(ce["fond"])
	var surface := Donnees.couleur(ce["surface"])
	var vue := _vue().grow(16.0)
	for e in desc.get("eaux", []):
		var s := float(e["surface"])
		var x := maxf(float(e["x0"]), floor(vue.position.x / 2.0) * 2.0)
		var fin := minf(float(e["x1"]), vue.end.x)
		while x < fin:
			var h := hauteur_sol(x)
			if h > s:
				_eau.draw_rect(Rect2(x, s, 2, h - s + 1), fond)
				if int(x / 2 + Time.get_ticks_msec() / 400) % 7 != 0:
					_eau.draw_rect(Rect2(x, s, 2, 1), surface)
			x += 2.0
		if ponts.has(e["id"]) and float(e["rive_d"]) >= vue.position.x and float(e["rive_g"]) <= vue.end.x:
			_dessiner_pont(e)


## Pont de rondins : tablier posé d'une rive à l'autre, piles plantées dans le lit (couleurs en data).
func _dessiner_pont(e: Dictionary) -> void:
	var cp: Dictionary = Donnees.generation["pont"]
	var bois := Donnees.couleur(cp["couleurs"]["bois"])
	var clair := Donnees.couleur(cp["couleurs"]["bois_clair"])
	var ombre := Donnees.couleur(cp["couleurs"]["ombre"])
	var y := float(e["surface"]) - float(cp["hauteur_tablier_px"])
	var g := float(e["rive_g"]) - 10.0
	var d := float(e["rive_d"]) + 10.0
	var x := g + 12.0
	while x < d - 8.0:
		_eau.draw_rect(Rect2(x, y + 2, 2, hauteur_sol(x) - y - 2), ombre)
		x += float(cp["ecart_piles_px"])
	_eau.draw_rect(Rect2(g, y, d - g, 3), bois)
	_eau.draw_rect(Rect2(g, y, d - g, 1), clair)
	x = g
	while x < d:
		_eau.draw_rect(Rect2(x, y, 1, 3), ombre)
		x += 5.0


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


## Zone active : seuls les objets proches de l'écran ou d'un membre de la tribu sont animés à
## chaque image (errance, nage, repousse) ; les autres dorment et rattrapent le temps écoulé à
## leur réveil. Avec des centaines d'objets par continent, c'est ce qui garde 60 images/s.
var _actifs_centre := INF


func _maj_zone_active(forcer := false) -> void:
	var vue := _vue()
	var c := vue.get_center().x
	if not forcer and Engine.get_process_frames() % 15 != 0 and absf(c - _actifs_centre) < 120.0:
		return
	_actifs_centre = c
	var marge := maxf(vue.size.x, 480.0)
	var zones := [Vector2(vue.position.x - marge, vue.end.x + marge)]
	var rayon_membre := float(Donnees.generation.get("zone_active_membre_px", 320))
	for m in get_children():
		if "membre_id" in m:
			zones.append(Vector2(m.position.x - rayon_membre, m.position.x + rayon_membre))
	for o in objets:
		if not is_instance_valid(o):
			continue
		var x: float = o.position.x
		var actif := false
		for z in zones:
			if x >= z.x and x <= z.y:
				actif = true
				break
		o.mettre_en_veille(not actif)


func _process(delta: float) -> void:
	_suivre_parallaxes()
	_maj_zone_active()
	if _eau:
		_eau.queue_redraw()
	# monde sans fin : on génère le continent suivant quand la caméra ou un membre s'en approche
	if Engine.get_process_frames() % 15 == 0 and not desc.is_empty():
		var rayon := float(Donnees.generation["continents"]["rayon_chargement_px"])
		var vue := _vue()
		var xa := vue.position.x
		var xb := vue.end.x
		for c in get_children():
			if "membre_id" in c:
				xa = minf(xa, c.position.x)
				xb = maxf(xb, c.position.x)
		if xb + rayon > GenerateurMonde.x_max(desc):
			etendre(1)
		elif xa - rayon < GenerateurMonde.x_min(desc):
			etendre(-1)
	if _cadrage_bas:
		var vue := get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
		_cadrage_bas.position.y = round(vue.end.y - 270.0)


## Fond lointain du biome qui se trouve sous une colonne de la bande lointaine. Chaque continent
## tire le sien parmi ceux du biome (volcans au loin sur certaines montagnes, pas sur d'autres).
func _lointain_colonne(xl: float, defil: float, demi_ecran: float) -> String:
	var seg := float(desc["largeur_segment"])
	var x := (xl - demi_ecran * (1.0 - defil)) / defil   # x du monde vu au centre de l'écran
	var i := int(floor(x / seg))
	var bi := _biome_segment(i)
	if bi == "transition":
		bi = _biome_segment(i - 1) if fposmod(x, seg) < seg / 2.0 else _biome_segment(i + 1)
	var ids: Array = _lointain_de.get(bi, [])
	if ids.is_empty():
		ids = _lointain_de.get("plaine", _lointain_de.values()[0])
	return ids[hash([desc["graine"], bi, _continent_de(i), "lointain"]) % ids.size()]


func _continent_de(i: int) -> int:
	for r in desc["troncons"]:
		if i >= int(r["seg_debut"]) and i < int(r["seg_fin"]):
			return int(r["k"])
	return 0


## Construit la bande lointaine d'un tronçon (du monde en xa à xb), en morceaux de 2048 px :
## chaque colonne reprend le fond de son biome ; près d'une frontière, chaque fond n'est gardé que
## sous une ligne qui descend vers l'horizon à mesure que l'autre biome prend la place.
## La bande est construite en résolution d'art (Donnees.ECHELLE_ART) et affichée à sa taille logique.
func _bande_lointaine(defil: float, xa: float, xb: float, bord_gauche: bool, bord_droit: bool) -> Array:
	var res := []
	if _lointain_de.is_empty():
		return res
	var E := Donnees.ECHELLE_ART       # la bande est construite en résolution d'art
	var ecran := get_viewport().get_visible_rect().size.x / E if is_inside_tree() else 480.0
	var demi := ecran / 2.0
	var zone := 72.0          # largeur du passage d'une chaîne à l'autre (px de la bande)
	var debut: float = floor(xa * defil + demi * (1.0 - defil))
	var fin: float = floor(xb * defil + demi * (1.0 - defil))
	if bord_gauche:
		debut -= ecran
	if bord_droit:
		fin += ecran
	var images := {}
	var hauts := {}           # première ligne non vide de chaque fond (sommets)
	var tous := []
	for ids in _lointain_de.values():
		for id in ids:
			if not (id in tous):
				tous.append(id)
	for id in tous:
		var img: Image = Donnees.image_art(Donnees.segments_par_id[id]["image"])
		images[id] = img
		hauts[id] = img.get_used_rect().position.y
	var h := 270 * E
	var x0 := int(floor(debut)) * E
	while x0 < int(fin) * E:
		var w: int = mini(2048, int(fin) * E - x0)
		var bande := Image.create(w, h, false, Image.FORMAT_RGBA8)
		# Les 17 points de la fenêtre d'une colonne tombent tous sur la grille des pixels d'art
		# (pas de zone/16 = 4,5 unités = 9 pixels) : le fond de chaque point de la grille n'est
		# calculé qu'une fois, au lieu de 17 fois par colonne.
		var pas_k := int(round(zone / 16.0 * E))
		var avant := int(round(zone / 2.0 * E))
		var grille := []
		grille.resize(w + 16 * pas_k)
		for g in grille.size():
			grille[g] = _lointain_colonne(float(x0 + g - avant) / E, defil, demi)
		# loin des frontières, une colonne n'a qu'un fond : les colonnes voisines dans ce cas
		# sont copiées d'un seul bloc
		var serie_id := ""
		var serie_debut := 0
		var serie_sx := 0
		for c in w + 1:
			var seul := ""
			if c < w:
				seul = grille[c]
				for k in range(1, 17):
					if grille[c + k * pas_k] != seul:
						seul = ""
						break
			var sx_c := posmod(x0 + c, images[seul].get_width()) if seul != "" else 0
			var suite := seul != "" and seul == serie_id and sx_c == serie_sx + (c - serie_debut)
			if not suite and serie_id != "":
				var src_s: Image = images[serie_id]
				var hs: int = hauts[serie_id]
				bande.blend_rect(src_s, Rect2i(serie_sx, hs, c - serie_debut, h - hs), Vector2i(serie_debut, hs))
				serie_id = ""
			if seul != "":
				if not suite:
					serie_id = seul
					serie_debut = c
					serie_sx = sx_c
				continue
			if c >= w:
				break
			# part de chaque fond dans la fenêtre autour de la colonne
			var part := {}
			for k in 17:
				var id: String = grille[c + k * pas_k]
				part[id] = part.get(id, 0.0) + 1.0 / 17.0
			var ordre: Array = part.keys()
			ordre.sort_custom(func(u, v): return part[u] < part[v])
			for id in ordre:
				var q: float = smoothstep(0.0, 1.0, part[id])
				var haut: int = hauts[id]
				# la chaîne s'enfonce entière sous l'horizon (décalée vers le bas) au lieu d'être
				# coupée à l'horizontale : ses crêtes gardent leur forme, sans sommets tranchés à plat
				var decal := int(round((h - haut) * (1.0 - q)))   # en pixels d'art
				if haut + decal >= h:
					continue
				var src: Image = images[id]
				var sx := posmod(x0 + c, src.get_width())
				bande.blend_rect(src, Rect2i(sx, haut, 1, h - haut - decal), Vector2i(c, haut + decal))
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
		if not is_instance_valid(o):
			continue
		# la distance d'abord (simple soustraction) : est_interactif() n'est appelé que pour les
		# objets à portée, au lieu des centaines d'objets du monde à chaque image
		var dx: float = abs(o.position.x - x)
		var po: float = o.portee()
		if dx <= max(dist, po) and dx <= max(portee, po) and o.est_interactif():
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
		if is_instance_valid(o) and absf(o.position.x - point.x) < 200.0 and o.rect_clic().has_point(point) and o.est_interactif():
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


## Abri (grotte, hutte, maison) qui couvre ce point, ou null.
func abri_a(x: float) -> Node:
	for n in objets + places:
		if is_instance_valid(n) and n.def.has("abri") and abs(n.position.x - x) <= float(n.def["abri"].get("rayon_px", 30)):
			return n
	return null


## Membre de la tribu que le joueur dirige, ou null.
func membre_selectionne() -> Node:
	for c in get_children():
		if "membre_id" in c and c.selectionne:
			return c
	return null


## Poste de travail d'un bâtiment (foyer, couche, établi…) : un objet posé, rattaché au bâtiment,
## recréé avec lui (il n'est pas sauvegardé à part).
func placer_poste(id: String, x: float, bat: Node) -> Node:
	var n := placer_objet(id, x)
	n.abri_de = bat
	return n


func objet_place_proche(id: String, x: float, portee: float) -> Node:
	for o in places:
		if is_instance_valid(o) and (o.def["id"] == id or o.def.get("categorie", "") == id) and not o.epuise and abs(o.position.x - x) <= portee:
			return o
	return null


func placer_objet(id: String, x: float) -> Node:
	var n := ScObjet.instantiate()
	_jeu.add_child(n)
	n.configurer(Donnees.objets[id], -1, x, self)
	places.append(n)
	return n


func retirer_objet(o: Node) -> void:
	if o.batiment:
		o.batiment.retirer()
	places.erase(o)
	o.queue_free()


# ------------------------------------------------------------------ sauvegarde
func vers_dict() -> Dictionary:
	var etats := _etats_en_attente.duplicate()
	for o in objets:
		if is_instance_valid(o) and (o.usages > 0 or o.epuise):
			etats[str(o.index)] = o.vers_dict()
	var p := []
	for o in places:
		if is_instance_valid(o) and o.abri_de == null:
			p.append({"id": o.def["id"], "etat": o.vers_dict()})
	return {"objets": etats, "places": p, "traces": traces.vers_liste(), "ponts": ponts.keys(),
		"k_min": desc["k_min"], "k_max": desc["k_max"]}


func depuis_dict(d: Dictionary) -> void:
	# on regénère les continents déjà explorés, puis on rend aux objets leur état
	while int(desc["k_max"]) < int(d.get("k_max", desc["k_max"])):
		etendre(1)
	while int(desc["k_min"]) > int(d.get("k_min", desc["k_min"])):
		etendre(-1)
	var etats: Dictionary = d.get("objets", {})
	var par_index := {}
	for o in objets:
		par_index[str(o.index)] = o
	for cle in etats:
		if par_index.has(cle):
			par_index[cle].depuis_dict(etats[cle])
		else:
			_etats_en_attente[cle] = etats[cle]
	for p in d.get("places", []):
		var n := placer_objet(p["id"], float(p["etat"]["x"]))
		n.depuis_dict(p["etat"])
	for id in d.get("ponts", []):
		ponts[id] = true
	traces.depuis_liste(d.get("traces", []))
