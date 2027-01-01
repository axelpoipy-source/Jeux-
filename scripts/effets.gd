class_name Effets
extends Node2D
## Effets visuels des actions (demande d'Axel du 18/12, « discret, c'est du détail ») : éclats de
## pierre au minage, copeaux à l'abattage, feuilles à la cueillette, poussière de course et de
## fuite des bêtes, éclaboussures au gué, étincelles du kit d'allumage, buée du souffle par froid.
## Un seul système générique : chaque effet est décrit dans data/effets.json ; ce nœud tient toutes
## les particules de la carte et les dessine en un seul appel par image (petits carrés d'un pixel
## d'art, posés sur la grille fine, aux couleurs de la palette). Aléatoire dérivé de la graine.
## Vue 3/4 : une particule a une position sur le sol et une hauteur ; on la dessine à (x, y - h).

const MAX_PARTICULES := 400

var carte: Node = null
var _rng := RandomNumberGenerator.new()
# chaque particule : [pos sol, vitesse sol, hauteur, vitesse verticale, âge, vie, couleur, taille,
#                     déf. de l'effet, phase du balancement, posée au sol]
var _parts: Array = []
var _pas: Dictionary = {}       # id d'instance -> [dernière position, distance parcourue]
var _souffle: Dictionary = {}   # id d'instance -> temps restant avant la prochaine buée
var _froid_cache: Dictionary = {}   # biome -> [temps de jeu du calcul, froid ?]


func _init() -> void:
	z_index = 2            # au-dessus des personnages et des objets, sous l'interface
	texture_filter = Donnees.filtre()


func configurer(k: Node) -> void:
	carte = k
	_rng.seed = hash([Etat.graine, "effets"])


static func reglages() -> Dictionary:
	return Donnees.effets


## Émet l'effet id au point p (sur le sol). dir : direction privilégiée sur le sol (Vector2.ZERO :
## toutes directions, ou selon le cône « angle » autour de dir).
func emettre(id: String, p: Vector2, dir := Vector2.ZERO, hauteur_en_plus := 0.0) -> void:
	var d: Dictionary = Donnees.effets.get("effets", {}).get(id, {})
	if carte != null and carte.en_3d() and carte.vue3d.physique != null:
		carte.vue3d.physique.gerbe(id, p, dir)
	if d.is_empty() or _parts.size() >= MAX_PARTICULES:
		return
	var couleurs: Array = d.get("couleurs", ["pierre_2"])
	var n := _rng.randi_range(int(_plage(d, "nombre", [1, 1])[0]), int(_plage(d, "nombre", [1, 1])[1]))
	var cone := deg_to_rad(float(d.get("angle", 360)))
	var base := dir.angle() if dir != Vector2.ZERO else 0.0
	if dir == Vector2.ZERO:
		cone = TAU
	var disp := float(d.get("dispersion", 0))
	for i in n:
		var a := base + _rng.randf_range(-cone / 2.0, cone / 2.0)
		var v := _tirer(d, "vitesse_sol", [0, 0])
		var depart := p + Vector2(_rng.randf_range(-disp, disp), _rng.randf_range(-disp, disp) * 0.5)
		var c := Donnees.couleur(str(couleurs[_rng.randi() % couleurs.size()]))
		c.a = float(d.get("opacite", 1.0))
		var taille := _rng.randi_range(int(_plage(d, "taille_px", [1, 1])[0]), int(_plage(d, "taille_px", [1, 1])[1]))
		# vue 3/4 : le sol s'écrase de moitié en profondeur
		_parts.append([depart, Vector2(cos(a), sin(a) * 0.5) * v, float(d.get("hauteur", 0)) + hauteur_en_plus,
			_tirer(d, "elan", [0, 0]), 0.0, maxf(0.05, _tirer(d, "duree_s", [0.4, 0.4])), c,
			float(taille) / Donnees.ECHELLE_ART, d, _rng.randf() * TAU, false])
	set_process(true)


## Effet d'un geste : réglage de data/effets.json « gestes » (par animation) ou « recettes ».
static func du_geste(anim: String, recette := "") -> Dictionary:
	if recette != "" and Donnees.effets.get("recettes", {}).has(recette):
		return Donnees.effets["recettes"][recette]
	var g = Donnees.effets.get("gestes", {}).get(anim, {})
	return g if g is Dictionary else {}


## Appelé à chaque image où corps se déplace d'une certaine façon (« course », « fuite », « gue ») :
## l'effet tombe derrière lui tous les tous_les_px parcourus.
func pas(corps: Node2D, genre: String) -> void:
	var r: Dictionary = Donnees.effets.get("pas", {}).get(genre, {})
	if r.is_empty() or not _visible(corps.global_position):
		return
	if genre != "gue":
		var e := corps.get_node_or_null("DansLEau")
		if e and (e.profondeur > 0.5 or e.bateau != ""):
			return       # dans l'eau, ce sont les éclaboussures du gué qui parlent
	var cle := corps.get_instance_id()
	var etat: Array = _pas.get(cle, [corps.global_position, 0.0])
	var depl: Vector2 = corps.global_position - etat[0]
	if depl.length() > 40.0:          # téléporté (chargement) : on repart de là
		depl = Vector2.ZERO
	etat[0] = corps.global_position
	etat[1] = float(etat[1]) + depl.length()
	var pas_px := float(r.get("tous_les_px", 12))
	if etat[1] >= pas_px:
		etat[1] = fmod(etat[1], pas_px)
		emettre(r["effet"], corps.global_position, -depl.normalized() if depl != Vector2.ZERO else Vector2.ZERO)
	_pas[cle] = etat


## Buée du souffle par temps froid : appelé à chaque image par ce qui respire (personnages, bêtes).
## largeur, hauteur : taille de l'image du corps ; vers_gauche : sens du regard.
func souffler(corps: Node2D, delta: float, largeur: float, hauteur: float, vers_gauche: bool) -> void:
	var s: Dictionary = Donnees.effets.get("souffle", {})
	if s.is_empty() or not corps.visible:
		return
	var cle := corps.get_instance_id()
	var reste := float(_souffle.get(cle, _rng.randf_range(0.0, 2.0))) - delta
	if reste > 0.0:
		_souffle[cle] = reste
		return
	var iv: Array = s.get("intervalle_s", [3, 4])
	_souffle[cle] = _rng.randf_range(float(iv[0]), float(iv[1]))
	if carte == null or carte.heros == null or corps.global_position.distance_to(carte.heros.global_position) > float(s.get("portee_px", 260)):
		return
	if not froid_a(corps.global_position):
		return
	var t: Array = s.get("tete", [0.42, 0.78])
	var sens := -1.0 if vers_gauche else 1.0
	var p: Vector2 = corps.global_position + Vector2(sens * largeur * float(t[0]), 0)
	emettre(str(s.get("effet", "buee")), p, Vector2(sens, 0), hauteur * float(t[1]))


## Fait-il froid ici (biome, saison ou temps « froid » dans leur climat) ? Recalculé chaque seconde.
func froid_a(p: Vector2) -> bool:
	var biome: String = carte.biome_climat_a(p) if carte else ""
	var c: Array = _froid_cache.get(biome, [-INF, false])
	if Etat.temps_jeu - float(c[0]) < 1.0:
		return c[1]
	var froid := int(Donnees.biomes.get("biomes", {}).get(biome, {}).get("climat", {}).get("froid", 0)) > 0 \
		or int(Etat.saison().get("climat", {}).get("froid", 0)) > 0 \
		or int(Etat.meteo(biome).get("climat", {}).get("froid", 0)) > 0
	_froid_cache[biome] = [Etat.temps_jeu, froid]
	return froid


func nombre() -> int:
	return _parts.size()


func _visible(p: Vector2) -> bool:
	return carte == null or carte.heros == null or p.distance_to(carte.heros.global_position) < 400.0


func _plage(d: Dictionary, cle: String, defaut: Array) -> Array:
	var v = d.get(cle, defaut)
	return v if v is Array else [v, v]


func _tirer(d: Dictionary, cle: String, defaut: Array) -> float:
	var v := _plage(d, cle, defaut)
	return _rng.randf_range(float(v[0]), float(v[1]))


func _process(delta: float) -> void:
	if _parts.is_empty():
		set_process(false)
		queue_redraw()
		return
	var garde: Array = []
	for q in _parts:
		q[4] += delta
		if q[4] >= q[5]:
			continue
		var d: Dictionary = q[8]
		if not q[10]:
			var frein := exp(-float(d.get("frein", 0)) * delta)
			q[1] *= frein
			q[0] += q[1] * delta
			q[3] -= float(d.get("gravite", 0)) * delta
			q[2] += q[3] * delta
			if q[2] <= 0.0 and float(d.get("gravite", 0)) > 0.0:
				q[2] = 0.0
				if str(d.get("sol", "reste")) == "disparait":
					continue
				q[10] = true
		garde.append(q)
	_parts = garde
	queue_redraw()


func _draw() -> void:
	var grain := 1.0 / Donnees.ECHELLE_ART
	for q in _parts:
		var d: Dictionary = q[8]
		var c: Color = q[6]
		var vie: float = q[5]
		var fondu := float(d.get("fondu", 0.3)) * vie
		var reste: float = vie - q[4]
		if reste < fondu:
			c.a *= reste / maxf(0.001, fondu)
		var x: float = q[0].x
		var bal := float(d.get("balancement", 0))
		if bal > 0.0 and not q[10]:
			x += sin(q[4] * 6.0 + q[9]) * bal
		var p := Vector2(x, q[0].y - q[2]) - global_position
		# sur la grille des pixels d'art : jamais de demi-pixel flou
		p = (p / grain).floor() * grain
		draw_rect(Rect2(p, Vector2(q[7], q[7])), c)
