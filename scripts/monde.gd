extends Node2D
## Construit et affiche le monde décrit par GenerateurMonde : ciel, couches de parallaxe,
## segments de fonds assemblés, bande de sol, eau, objets, traces, cycle du jour.

const ScObjet := preload("res://scenes/objet_interactif.tscn")
const ScTraces := preload("res://scenes/traces.tscn")
const ScCycle := preload("res://scenes/cycle_jour.tscn")
const ScMeteo := preload("res://scenes/meteo.tscn")
## Fond du sous-sol dessiné (unités du monde) : assez profond pour l'écran le plus haut au dézoom maximal.
const PROFONDEUR_VUE := 1000.0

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
var _lointain_suite: Dictionary = {} # id lointain -> id de sa moitié retournée (motif A|B)
var _milieu: Node2D
var _fixes: Array[Parallax2D] = []  # ciel et nuages : collés à l'écran, à la même taille quel que soit le zoom
var _cadrage: Node2D
var _cycle: Node = null
var _meteo: Node = null
var _etats_en_attente: Dictionary = {}   # index -> état sauvegardé d'un objet pas encore chargé
var _bords_signales: Dictionary = {}     # type d'eau -> instant du dernier signal
var _parallaxes: Array = []           # couches suivies à la main (voir _suivre_parallaxes)
var _cache_biome_sol: Dictionary = {}  # x entier -> biome du sol (mélange compris)
var _frontieres: Array = []             # frontières entre biomes du monde connu (GenerateurMonde.frontieres)
var _lisieres: Dictionary = {}        # i -> vrai : lisière posée entre les segments i-1 et i
var _images_art: Dictionary = {}      # chemin -> [image, image retournée] (lisières)


func construire(d: Dictionary) -> void:
	desc = d
	_cache_biome_sol.clear()
	_frontieres = []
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
	_cache_biome_sol.clear()   # les bords du monde connu ont changé
	_frontieres = []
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
		sol.set_meta("galeries", _galeries(i * seg, (i + 1) * seg))
		sol.draw.connect(_dessiner_sol.bind(sol))
		_sol.add_child(sol)
		_poser_taupes(sol)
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
	# au-dessus de l'image, la couleur du haut du ciel la prolonge (dézoom sur un écran haut)
	var haut_ciel := Polygon2D.new()
	haut_ciel.polygon = PackedVector2Array([Vector2(0, -4000), Vector2(480, -4000), Vector2(480, 0.5), Vector2(0, 0.5)])
	haut_ciel.color = Donnees.image_art(Donnees.fonds["ciel"]).get_pixel(0, 0)
	ciel.add_child(haut_ciel)
	# étoiles, visibles la nuit (opacité réglée par le cycle du jour)
	_etoiles = Sprite2D.new()
	_etoiles.texture = Donnees.texture("backgrounds/etoiles.png")
	_etoiles.centered = false
	_etoiles.modulate.a = 0.0
	ciel.add_child(_etoiles)
	add_child(ciel)
	_fixes = [ciel]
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
		_fixes.append(nu)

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
	_lointain_suite.clear()
	var par_biome := {}
	# deux fonds lointains qui se déclarent l'un l'autre comme seul voisin de droite (A et A
	# retourné) forment un seul motif A|B qui se répète sans couture : on ne tire que A.
	for sg in Donnees.segments:
		var dr = sg.get("bords", {}).get("droit", [])
		if sg["couche"] == "loin" and dr is Array and dr.size() == 1 and dr[0] != sg["id"]:
			var autre: Dictionary = Donnees.segments_par_id.get(dr[0], {})
			if autre.get("bords", {}).get("droit", []) == [sg["id"]] and str(sg["id"]) < str(dr[0]):
				_lointain_suite[sg["id"]] = dr[0]
	for sg in Donnees.segments:
		if sg["couche"] != "loin" or sg["id"] in _lointain_suite.values():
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
## Avec le mélange progressif (data/biomes « melange ») : près d'une frontière, des plaques du biome
## voisin apparaissent, de plus en plus nombreuses (ex. du sable dans la plaine avant le désert).
func _biome_sol(x: float) -> String:
	var cle := int(floor(x))
	if _cache_biome_sol.has(cle):
		return _cache_biome_sol[cle]
	if _frontieres.is_empty():
		_frontieres = GenerateurMonde.frontieres(desc["segments"], int(desc["seg0"]), Donnees)
	var b := GenerateurMonde.biome_melange(desc["segments"], int(desc["seg0"]), _frontieres, float(cle), int(desc["graine"]), Donnees)
	_cache_biome_sol[cle] = b
	return b


## Biome du sol sans le mélange (la terre sous la surface) : change au milieu des transitions.
func _biome_pur(x: float) -> String:
	return GenerateurMonde.biome_pur(desc["segments"], int(desc["seg0"]), x, Donnees)


## Climat du biome en x : {chaleur: n} ou {froid: n} (data/biomes).
func climat_a(x: float) -> Dictionary:
	var c: Dictionary = Donnees.biomes["biomes"].get(_biome_sol(x), {}).get("climat", {}).duplicate()
	# la saison ajoute son froid ou sa chaleur ; au désert, l'hiver ne fait que tempérer
	var s: Dictionary = Etat.saison().get("climat", {})
	for type in s:
		c[type] = int(c.get(type, 0)) + int(s[type])
	# la pluie et la neige refroidissent, sauf dans les zones chaudes où elles ne tombent pas
	var m := Etat.meteo(_biome_sol(x))
	var abri := abri_a(x)
	var ab: Dictionary = abri.def["abri"] if abri else {}
	if ab.has("froid_retire") and c.has("froid"):
		c["froid"] = int(c["froid"]) - int(ab["froid_retire"])
		if int(c["froid"]) <= 0:
			c.erase("froid")
	if m["force"] >= 0.5 and not ab.get("meteo", false):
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
	# la terre suit le biome « pur » : les plaques du mélange ne touchent que la surface
	var cs: Array = _couleurs_sol(_biome_pur(x - 6.0 - profondeur * 0.8), x)
	return cs[2] if profondeur < 22.0 else cs[3]


func _tranche_sol(n: Pinceau, x0: float, x1: float, y0: float, y1: float, d0: float, d1: float, c: Color) -> void:
	n.quad(PackedVector2Array([Vector2(x0, y0 + d0), Vector2(x1, y1 + d0), Vector2(x1, minf(y1 + d1, PROFONDEUR_VUE)), Vector2(x0, minf(y0 + d1, PROFONDEUR_VUE))]), c)


## Couches du sous-sol dans une colonne : [couleur de départ, [profondeur, couleur suivante]…].
func _couches_sous_sol(x: float, fond: float) -> Array:
	var c0: Color = _couleur_sous_sol(x, 0.0)
	var res: Array = [c0]
	var dy := 1.0
	while dy < fond:
		var c: Color = _couleur_sous_sol(x, dy)
		if c != c0:
			res.append([dy, c])
			c0 = c
		dy += 1.0
	return res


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
		var terre: Color = _couleurs_sol(_biome_pur(x0 + ond * 1.5 - 14.0), x0)[2]
		var profonde: Color = _couleurs_sol(_biome_pur(x0 + ond * 2.0 - 30.0), x0)[3]
		# sous l'herbe, la limite entre deux sols descend en biais régulier jusqu'au fond (jamais une
		# coupure verticale ni des blocs) : chaque tranche de 3 unités prend le biome un peu plus
		# loin ; les tranches voisines de même couleur sont fusionnées en un seul polygone
		# Les limites entre couches sont cherchées aux deux bords de la colonne : quand elles se
		# correspondent, chaque couche est un quadrilatère à bords penchés (biais lisse, sans marches).
		var fond: float = 420.0 - minf(y0, y1)
		var ond1 := 5.0 * sin(x1 * 0.043) + 3.0 * sin(x1 * 0.17)
		var ga: Array = _couches_sous_sol(x0 + ond, fond)
		var dr: Array = _couches_sous_sol(x1 + ond1, fond)
		var memes: bool = ga.size() == dr.size() and ga[0] == dr[0]
		for k in range(1, mini(ga.size(), dr.size())):
			memes = memes and ga[k][1] == dr[k][1]
		if memes:
			var dg := 0.0
			var dd := 0.0
			var c: Color = ga[0]
			for k in range(1, ga.size() + 1):
				var fg: float = PROFONDEUR_VUE - minf(y0, y1) if k == ga.size() else float(ga[k][0])
				var fd: float = PROFONDEUR_VUE - minf(y0, y1) if k == dr.size() else float(dr[k][0])
				n.quad(PackedVector2Array([Vector2(x0, y0 + dg), Vector2(x1, y1 + dd), Vector2(x1, minf(y1 + fd, PROFONDEUR_VUE)), Vector2(x0, minf(y0 + fg, PROFONDEUR_VUE))]), c)
				if k < ga.size():
					c = ga[k][1]
				dg = fg
				dd = fd
		else:
			var d0 := 0.0
			var c0: Color = ga[0]
			for k in range(1, ga.size()):
				_tranche_sol(n, x0, x1, y0, y1, d0, float(ga[k][0]), c0)
				d0 = float(ga[k][0])
				c0 = ga[k][1]
			# la dernière couche descend jusqu'à PROFONDEUR_VUE (écran dézoomé)
			_tranche_sol(n, x0, x1, y0, y1, d0, PROFONDEUR_VUE - minf(y0, y1), c0)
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
	_dessiner_sous_sol(n, xa, xb, noeud.get_meta("galeries", []))
	n.finir(noeud)


## Vie du sous-sol (data/biomes, « sous_sol ») : vers de terre, galeries de taupe avec taupinière et
## parfois la taupe, cailloux. Dessinée après toute la terre, au pixel d'écran (demi-unité).
func _dessiner_sous_sol(n: Pinceau, xa: float, xb: float, galeries: Array) -> void:
	var ss: Dictionary = Donnees.biomes.get("sous_sol", {})
	if ss.is_empty():
		return
	var cc: Dictionary = ss["couleurs"]
	var col := func(nom: String) -> Color: return Donnees.couleur(cc[nom])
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
		x0 += 4.0
	for g in galeries:
		_dessiner_galerie(n, g, col)


## Galeries de taupe d'un morceau de sol (même tirage que les vers et cailloux : une chance par
## tranche de 4 unités). Chaque galerie a son propre plan, tiré de la graine et de sa position.
func _galeries(xa: float, xb: float) -> Array:
	# une case de « case_px » au plus par galerie, la galerie reste dans sa case : jamais deux
	# galeries qui se touchent ou se croisent, même d'un morceau de sol à l'autre
	var ss: Dictionary = Donnees.biomes.get("sous_sol", {})
	var res := []
	if ss.is_empty() or not ss.has("galerie"):
		return res
	var cg: Dictionary = ss["galerie"]
	var case_px := float(cg.get("case_px", 160))
	var marge := float(cg.get("marge_px", 20))
	var sans_taupe: Array = ss.get("biomes_sans_taupe", [])
	var c := ceilf(xa / case_px)
	while c * case_px < xb:
		var x_case := c * case_px
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([desc["graine"], int(c), "case_galerie"])
		if rng.randf() < float(cg.get("chance_par_case", 0.3)):
			var place := case_px - 2.0 * marge
			var longueur := minf(_entre(rng, cg["longueur"]), place - 4.0)
			var sens := 1.0 if rng.randf() < 0.5 else -1.0
			var x0 := x_case + marge + rng.randf_range(0.0, place - longueur)
			if sens < 0.0:
				x0 += longueur
			if not (_biome_sol(x0) in sans_taupe) and not (_biome_sol(x0 + sens * longueur) in sans_taupe) \
					and not _pres_de_l_eau(x0, 30.0) and not _pres_de_l_eau(x0 + sens * longueur, 30.0):
				res.append(_plan_galerie(x0, ss, sens, longueur))
		c += 1.0
	return res


func _pres_de_l_eau(x: float, marge: float) -> bool:
	for e in desc.get("eaux", []):
		if x >= float(e["x0"]) - marge and x <= float(e["x1"]) + marge:
			return true
	return false


func _entre(rng: RandomNumberGenerator, v: Array) -> float:
	return rng.randf_range(float(v[0]), float(v[1]))


## Plan d'une galerie : tunnel principal ondulé, branches qui montent ou descendent, parfois un
## étage plus profond, puits vers des taupinières, chambres (nid, réserve de vers, cul-de-sac).
func _plan_galerie(x0: float, ss: Dictionary, sens: float, longueur: float) -> Dictionary:
	var cg: Dictionary = ss["galerie"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([desc["graine"], int(x0), "galerie"])
	var prof := _entre(rng, cg["profondeur"])
	var amp := rng.randf_range(0.5, 3.5)
	var freq := rng.randf_range(0.02, 0.12)
	var phase := rng.randf() * TAU
	var derive := rng.randf_range(-0.12, 0.12)
	var tunnels := []
	var principal := PackedVector2Array()
	var x := x0
	var k := 0
	while absf(x - x0) <= longueur:
		var y := hauteur_sol(x0) + prof + amp * sin(float(k) * freq + phase) + derive * absf(x - x0)
		y = maxf(y, hauteur_sol(x) + 12.0)
		principal.append(Vector2(x, round(y * 2.0) / 2.0))
		x += 0.5 * sens
		k += 1
	tunnels.append({"points": principal, "largeur": rng.randf_range(2.0, 3.0)})
	var bouts := [principal[-1]]
	# branches
	for b in rng.randi_range(int(cg["branches"][0]), int(cg["branches"][1])):
		var depart: Vector2 = principal[rng.randi_range(principal.size() / 5, principal.size() - 1)]
		var sb := sens if rng.randf() < 0.6 else -sens
		var pente := rng.randf_range(-0.7, 0.7)
		var courbe := rng.randf_range(-0.02, 0.02)
		var pts := PackedVector2Array()
		var p := depart
		for j in int(_entre(rng, cg["longueur_branche"]) * 2.0):
			p += Vector2(0.5 * sb, 0.5 * (pente + courbe * j))
			p.y = maxf(p.y, hauteur_sol(p.x) + 12.0)
			pts.append(Vector2(p.x, round(p.y * 2.0) / 2.0))
		if pts.size() > 2:
			tunnels.append({"points": pts, "largeur": rng.randf_range(1.5, 2.5)})
			bouts.append(pts[-1])
	# étage plus profond, relié par un puits
	var puits := []
	if rng.randf() < float(cg.get("etage_chance", 0.0)):
		var depart: Vector2 = principal[rng.randi_range(0, principal.size() - 1)]
		var bas := depart.y + rng.randf_range(8.0, 14.0)
		tunnels.append({"points": _puits_courbe(rng, depart.x, depart.y, depart.x + rng.randf_range(-6.0, 6.0), bas), "largeur": 1.5})
		var pts := PackedVector2Array()
		var se := -sens if rng.randf() < 0.5 else sens
		for j in int(rng.randf_range(20.0, 60.0)):
			pts.append(Vector2(depart.x + 0.5 * se * j, round((bas + sin(j * 0.09) * 1.0) * 2.0) / 2.0))
		tunnels.append({"points": pts, "largeur": rng.randf_range(1.5, 2.5)})
		bouts.append(pts[-1])
	# taupinières et leurs puits
	var taupinieres := []
	for t in rng.randi_range(int(cg["taupinieres"][0]), int(cg["taupinieres"][1])):
		var cible: Vector2 = principal[0] if t == 0 else principal[rng.randi_range(0, principal.size() - 1)]
		# la taupinière est décalée : le puits descend en biais et en courbe jusqu'au tunnel
		var xt := cible.x - sens * rng.randf_range(4.0, 12.0) if t > 0 else cible.x + sens * rng.randf_range(4.0, 10.0)
		tunnels.append({"points": _puits_courbe(rng, xt, hauteur_sol(xt) + 0.5, cible.x, cible.y), "largeur": 1.5})
		taupinieres.append([xt, rng.randf_range(2.5, 4.5), rng.randf_range(1.0, 2.2)])
	# chambres au bout des tunnels : la première est le nid
	var chambres := []
	var types := ["reserve", "cul_de_sac", "reserve"]
	for c in mini(rng.randi_range(int(cg["chambres"][0]), int(cg["chambres"][1])), bouts.size()):
		chambres.append({"c": bouts[c], "rx": rng.randf_range(4.0, 7.0), "ry": rng.randf_range(2.5, 3.5),
			"type": "nid" if c == 0 else types[rng.randi_range(0, types.size() - 1)], "graine": rng.randi()})
	# chemin de la taupe : du nid (bout du tunnel principal) vers l'entrée, un point par unité
	var chemin := PackedVector2Array()
	for i in range(principal.size() - 1, -1, -2):
		chemin.append(principal[i])
	return {"tunnels": tunnels, "puits": puits, "taupinieres": taupinieres, "chambres": chambres,
		"chemin": chemin, "taupe": rng.randf() < float(ss.get("taupe_dans_galerie", 0.5)), "graine": rng.randi()}


## Puits de taupe : descend de (xa, ya) à (xb, yb) en S (jamais une ligne droite), un point par
## demi-unité de hauteur.
func _puits_courbe(rng: RandomNumberGenerator, xa: float, ya: float, xb: float, yb: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(2, int((yb - ya) * 2.0))
	var bosse := rng.randf_range(-4.0, 4.0)
	for i in n + 1:
		var u := float(i) / float(n)
		var e := u * u * (3.0 - 2.0 * u)          # départ et arrivée en douceur
		var x := lerpf(xa, xb, e) + bosse * sin(u * PI)
		pts.append(Vector2(round(x * 2.0) / 2.0, round(lerpf(ya, yb, u) * 2.0) / 2.0))
	return pts


func _dessiner_galerie(n: Pinceau, g: Dictionary, col: Callable) -> void:
	var fond: Color = col.call("galerie_fond")
	var bord: Color = col.call("galerie")
	for t in g["taupinieres"]:
		var x: float = t[0]
		var demi: float = t[1]
		var haut: float = t[2]
		var y0 := hauteur_sol(x)
		var terre: Color = _couleurs_sol(_biome_sol(x), x)[2]
		var k := -demi
		while k <= demi:
			var h: float = round(haut * (1.0 - (k / demi) * (k / demi)) * 2.0) / 2.0 + 0.5
			n.draw_rect(Rect2(x + k, y0 - h + 0.5, 0.5, h), terre)
			k += 0.5
	# tunnels ronds : terre tassée claire tout autour (paroi), creux sombre au centre
	for p in g["puits"]:
		n.draw_rect(Rect2(p[0] - 0.5, p[1], 2.0, p[2] - p[1] + 0.5), bord)
	for t in g["tunnels"]:
		var w: float = t["largeur"]
		for q in t["points"]:
			n.draw_rect(Rect2(q.x - w * 0.5 - 0.5, q.y - w * 0.5 - 0.5, w + 1.0, w + 1.0), bord)
	for p in g["puits"]:
		n.draw_rect(Rect2(p[0], p[1], 1.0, p[2] - p[1] + 0.5), fond)
	for t in g["tunnels"]:
		var w: float = t["largeur"]
		for q in t["points"]:
			n.draw_rect(Rect2(q.x - w * 0.5, q.y - w * 0.5, w, w), fond)
	for c in g["chambres"]:
		var centre: Vector2 = c["c"]
		var rx: float = c["rx"]
		var ry: float = c["ry"]
		var yy := -ry - 0.5
		while yy <= ry + 0.5:
			var l: float = round((rx + 0.5) * sqrt(maxf(0.0, 1.0 - (yy / (ry + 0.5)) * (yy / (ry + 0.5)))) * 2.0) / 2.0
			n.draw_rect(Rect2(centre.x - l, centre.y + yy, l * 2.0 + 0.5, 0.5), bord)
			yy += 0.5
		yy = -ry
		while yy <= ry:
			var l: float = round(rx * sqrt(maxf(0.0, 1.0 - (yy / ry) * (yy / ry))) * 2.0) / 2.0
			n.draw_rect(Rect2(centre.x - l, centre.y + yy, l * 2.0 + 0.5, 0.5), fond)
			yy += 0.5
		var r := RandomNumberGenerator.new()
		r.seed = int(c["graine"])
		if c["type"] == "nid":
			# litière d'herbe sèche au fond du nid
			for i in int(rx * 3.0):
				var px := centre.x - rx + 0.5 + r.randf() * (rx * 2.0 - 1.0)
				n.draw_rect(Rect2(round(px * 2.0) / 2.0, centre.y + ry - 0.5 - 0.5 * r.randi_range(0, 1), 0.5, 0.5), col.call("nid") if r.randf() < 0.5 else col.call("nid_sec"))
		elif c["type"] == "reserve":
			# réserve de vers de terre, mordus pour qu'ils ne fuient pas
			for i in r.randi_range(2, 4):
				var vx: float = round((centre.x - rx + 1.0 + r.randf() * (rx * 2.0 - 2.5)) * 2.0) / 2.0
				var vy: float = round((centre.y + r.randf_range(-ry * 0.5, ry * 0.5)) * 2.0) / 2.0
				n.draw_rect(Rect2(vx, vy, 1.0, 0.5), col.call("ver"))
				n.draw_rect(Rect2(vx + 1.0, vy + 0.5 * r.randi_range(-1, 1), 0.5, 0.5), col.call("ver_ombre"))


## Taupes vivantes des galeries d'un morceau de sol (enfants du nœud de sol, dessinées par-dessus).
func _poser_taupes(sol: Node2D) -> void:
	var ss: Dictionary = Donnees.biomes.get("sous_sol", {})
	var cc: Dictionary = ss.get("couleurs", {})
	for g in sol.get_meta("galeries", []):
		if not g["taupe"] or g["chemin"].size() < 2:
			continue
		var t := Node2D.new()
		t.set_script(load("res://scripts/taupe.gd"))
		t.chemin = g["chemin"]
		t.conf = ss.get("taupe", {})
		t.couleurs = {"taupe": Donnees.couleur(cc["taupe"]), "taupe_clair": Donnees.couleur(cc["taupe_clair"]), "museau": Donnees.couleur(cc["museau"]), "oeil": Donnees.couleur(cc.get("oeil", "nuit_1"))}
		t.preparer(int(g["graine"]))
		sol.add_child(t)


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


##
## Zoom de la caméra (partie.gd) : les couches du paysage reçoivent le coin qu'aurait la vue au zoom
## normal pour le même centre, si bien que montagnes lointaines et biomes au loin restent à leur
## place quand on zoome. Le ciel et les nuages, eux, restent collés à l'écran à la même taille.
func _suivre_parallaxes() -> void:
	if not is_inside_tree():
		return
	var vue := _vue()
	var normale := get_viewport().get_visible_rect().size / float(Donnees.ECHELLE_ART)
	var coin := vue.get_center() - normale / 2.0
	var k := vue.size.x / normale.x       # 1 au zoom normal, 2 au dézoom maximal
	# Le ciel suit le haut de l'écran, mais descend toujours au moins jusqu'au pied du paysage
	# lointain (y = 270) : sinon, au dézoom d'un écran haut, un vide s'ouvrirait sous l'horizon.
	var haut_ciel := vue.position.y
	var pied := minf(vue.end.y, 270.0)
	if haut_ciel + 270.0 * k < pied:
		haut_ciel = pied - 270.0 * k
	for p in _parallaxes:
		if not is_instance_valid(p):
			continue
		if p in _fixes:
			p.scale = Vector2(k, k)
			p.screen_offset = Vector2(vue.position.x, haut_ciel)
		else:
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
	# tirage par continent, sans le biome : la plaine et ses rivières (mêmes fonds possibles)
	# gardent le même horizon au lieu d'en changer à chaque cours d'eau
	return ids[hash([desc["graine"], _continent_de(i), "lointain"]) % ids.size()]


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
	# au dézoom maximal (partie.zoom_min) l'écran couvre plus de monde : la bande déborde d'autant
	var ecran := get_viewport().get_visible_rect().size.x / Donnees.zoom_min() if is_inside_tree() else 480.0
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
		if _lointain_suite.has(id):
			var b: Image = Donnees.image_art(Donnees.segments_par_id[_lointain_suite[id]]["image"])
			var ab := Image.create(img.get_width() + b.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
			ab.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
			ab.blit_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(img.get_width(), 0))
			img = ab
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
	var rang_meilleur := []
	for o in tous_les_objets():
		if not is_instance_valid(o):
			continue
		# la distance d'abord (simple soustraction) : est_interactif() n'est appelé que pour les
		# objets à portée, au lieu des centaines d'objets du monde à chaque image
		var dx: float = abs(o.position.x - x)
		var po: float = o.portee()
		if dx > max(portee, po) or not o.est_interactif():
			continue
		# Entre plusieurs objets à portée, on préfère celui dont l'action est possible, puis le
		# plus prioritaire (« priorite_action », 0 par défaut : boire au bord vaut -1 pour ne pas
		# passer devant le poisson qu'on veut harponner), puis le plus proche.
		var rang := [1 if o.verifier()["ok"] else 0, float(o.def.get("priorite_action", 0)), -dx]
		if meilleur == null or _devant(rang, rang_meilleur):
			meilleur = o
			rang_meilleur = rang
	return meilleur


## Ordre lexicographique de deux rangs [possible, priorité, -distance].
static func _devant(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i] != b[i]:
			return a[i] > b[i]
	return false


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
