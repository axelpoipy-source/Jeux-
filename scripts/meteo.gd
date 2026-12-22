extends Node2D
## Météo : pluie et neige (traits et flocons d'un pixel), ciel assombri, brouillard (les plans
## lointains s'effacent sur le ciel, sans voile tramé), orage avec éclairs et foudre qui peut
## embraser un arbre proche. Tout dérive de la graine et du temps de jeu (Etat.meteo()).
## Réglages : data/meteo.json.

var monde: Node
var cycle: Node
var _id := ""
var _t_prec := -1.0
var _eclair := 0.0            # 1 au moment de l'éclair, décroît vite
var _eclair_x := 0.0
var _eclair_y := 0.0
var _zones: Array = []
var _vent := 0.0               # inclinaison actuelle des plantes (ressort qui suit le vent)
var _vitesse_vent := 0.0
var _bruit := FastNoiseLite.new()


func configurer(m: Node, c: Node) -> void:
	monde = m
	cycle = c
	z_index = 7
	_zones = monde.zones_chaudes()
	Etat.biome_ici = monde._biome_sol(_vue().get_center().x)
	_id = Etat.meteo().get("id", "")
	_t_prec = Etat.temps_jeu
	_bruit.seed = hash([Etat.graine, "vent"])
	_bruit.frequency = 1.0


func _process(delta: float) -> void:
	# le temps qu'il fait suit le biome où se trouve le joueur (centre de la vue)
	Etat.biome_ici = monde._biome_sol(_vue().get_center().x)
	var m := Etat.meteo()
	if m["id"] != _id:
		_id = m["id"]
		if Etat.en_cours and Etat.temps_jeu > 1.0 and m.get("message", "") != "":
			Etat.dire(m["message"])
		Etat.signaler("meteo_" + _id)
	var force: float = m["force"]
	# brouillard : les plans s'effacent sur le ciel
	var b: Dictionary = m.get("brouillard", {})
	if monde._loin:
		monde._loin.modulate.a = lerpf(1.0, float(b.get("loin", 1.0)), force)
	if monde._milieu:
		monde._milieu.modulate.a = lerpf(1.0, float(b.get("milieu", 1.0)), force)
	# ciel assombri et éclair, transmis au cycle du jour
	if cycle:
		cycle.teinte_meteo = Color.WHITE.lerp(Color.html("#" + m.get("teinte", "ffffff")), force)
		cycle.eclair = _eclair
	_eclair = max(0.0, _eclair - delta * 4.0)
	_souffler(m, delta)
	_foudre(m)
	_t_prec = Etat.temps_jeu
	queue_redraw()


## Vent : sans vent, rien ne bouge ; des brises ponctuelles font plier les plantes puis elles
## reviennent en se balançant un peu ; en tempête, le vent établi les tient penchées d'un seul
## côté, avec des rafales qui accentuent l'inclinaison. Le sens dépend de la période (graine).
func _souffler(m: Dictionary, delta: float) -> void:
	var reglage: Dictionary = Donnees.meteo.get("vent", {})
	var v: Dictionary = m.get("vent", {})
	var sens := 1.0 if hash([Etat.graine, "sens_vent", m["periode"]]) % 2 == 0 else -1.0
	var t := Etat.temps_jeu / float(reglage.get("periode_rafale_s", 9.0))
	# une rafale = une bosse du bruit au-dessus d'un seuil : la plupart du temps, calme
	var b := _bruit.get_noise_1d(t)
	var rafale := clampf((b - 0.15) / 0.5, 0.0, 1.0)
	rafale = rafale * rafale * (0.85 + 0.15 * _bruit.get_noise_1d(t * 9.0 + 100.0))
	var cible := sens * float(m["force"]) * (float(v.get("force", 0.0)) + float(v.get("rafales", 0.0)) * rafale)
	var k := float(reglage.get("ressort", 10.0))
	var c := float(reglage.get("amorti", 2.2))
	var dt := minf(delta, 0.05)
	_vitesse_vent += (k * (cible - _vent) - c * _vitesse_vent) * dt
	_vent += _vitesse_vent * dt
	if cycle:
		cycle.vent = _vent


## Coups de foudre de la période : instants tirés de la graine ; un coup peut frapper un arbre
## proche de la caméra et y allumer un feu.
func _foudre(m: Dictionary) -> void:
	var f: Dictionary = m.get("foudre", {})
	if f.is_empty() or m["force"] < 0.5:
		return
	var d: float = Etat._duree_periode_meteo()
	var n: int = m["periode"]
	for k in int(f.get("coups", 3)):
		var g := hash([Etat.graine, "foudre", n, k])
		var t: float = (float(n) + 0.2 + 0.6 * float(g % 1000) / 1000.0) * d
		if _t_prec < t and t <= Etat.temps_jeu:
			_frapper(f, g)


func _frapper(f: Dictionary, g: int) -> void:
	var vue := _vue()
	var cx := vue.get_center().x
	_eclair = 1.0
	_eclair_x = vue.position.x + float((g / 1000) % 1000) / 1000.0 * vue.size.x
	var chance := float((g / 7) % 100) / 100.0
	if Etat.jour < int(f.get("jour_min", 0)):
		chance = 1.0             # les premiers jours, l'orage gronde sans rien embraser
	if chance < float(f.get("chance_arbre", 0.5)):
		var arbres := []
		for o in monde.tous_les_objets():
			if is_instance_valid(o) and o.def.get("categorie", "") == "arbre" \
					and abs(o.position.x - cx) <= float(f.get("portee_px", 200)):
				arbres.append(o)
		if not arbres.is_empty():
			arbres.sort_custom(func(a, b): return a.position.x < b.position.x)
			var cible: Node = arbres[(g / 13) % arbres.size()]
			_eclair_x = cible.position.x
			var id: String = f.get("objet", "feu_camp")
			if monde.objet_place_proche(id, cible.position.x, 60.0) == null:
				monde.placer_objet(id, cible.position.x)
				Etat.dire(f.get("message", ""))
				Etat.signaler(f.get("evenement", "foudre_tombee"))
	_eclair_y = monde.hauteur_sol(_eclair_x)


func maj_zones(zones: Array) -> void:
	_zones = zones


func _vue() -> Rect2:
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	return inv * get_viewport_rect()


func _dans_zone_chaude(x: float) -> bool:
	for z in _zones:
		if x >= z.x and x < z.y:
			return true
	return false


func _draw() -> void:
	var m := Etat.meteo()
	var p: Dictionary = m.get("precipitation", {})
	var vue := _vue()
	if not p.is_empty() and m["force"] > 0.0:
		var nb := int(float(p.get("gouttes", 100)) * m["force"])
		var neige: bool = p.get("type", "pluie") == "neige"
		var col := Donnees.couleur(p.get("couleur", "ciel_2"))
		var v := float(p.get("vitesse", 200))
		var vent := float(p.get("vent", 0))
		var t := Etat.temps_jeu
		var h := vue.size.y + 40.0
		var w := vue.size.x + 40.0
		# une goutte ne tombe que là où le biome a le même temps (pas de neige sur le désert voisin)
		var meme_temps := {}
		for i in nb:
			var g := hash([i, "goutte"])
			var vi := v * (0.8 + 0.4 * float(g % 100) / 100.0)
			var y := fposmod(float(g % 997) + vi * t, h) + vue.position.y - 20.0
			var x0 := float((g / 997) % 2000)
			var x := fposmod(x0 + vent * t * (vi / v) + vue.position.x * 0.0, w) + vue.position.x - 20.0
			if neige:
				x += sin(t * 1.5 + float(g % 31)) * 3.0
			x = round(x)
			y = round(y)
			if y > monde.hauteur_sol(x):
				continue
			var b: String = monde._biome_sol(x)
			if not meme_temps.has(b):
				meme_temps[b] = Etat.meteo(b).get("precipitation", {}).get("type", "") == p.get("type", "pluie")
			if not meme_temps[b]:
				continue
			if neige:
				# flocons : proches plus gros, lointains d'un seul pixel d'écran (demi-unité)
				var taille: float = [1.5, 1.0, 0.5][g % 3]
				draw_rect(Rect2(x, y, taille, taille), col)
			else:
				# goutte : traînée fine d'un pixel d'écran, penchée par le vent
				var dx := signf(vent) * 0.5
				for s in 7:
					draw_rect(Rect2(x - dx * float(s / 2), y - 0.5 * float(s), 0.5, 0.5), col)
	if _eclair > 0.6:
		_dessiner_eclair(vue)


## Éclair : une ligne brisée de pixels clairs, du haut de la vue jusqu'au sol.
func _dessiner_eclair(vue: Rect2) -> void:
	var col := Donnees.couleur("ciel_4")
	var x := _eclair_x
	var y := vue.position.y
	var k := 0
	while y < _eclair_y:
		var g := hash([int(_eclair_x), k])
		var dx := float(g % 5) - 2.0
		for s in 8:
			draw_rect(Rect2(round(x), round(y) + 0.5 * s, 0.5, 0.5), col)
		x += dx
		y += 4.0
		k += 1
