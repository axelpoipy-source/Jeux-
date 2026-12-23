class_name EpinglesEcran
extends Control
## Les repères que le joueur a posés sur la carte du monde (scripts/vue_atlas.gd), montrés à l'écran
## de jeu quand leur œil est ouvert (demande d'Axel du 23/12). En vue : le repère est planté à sa
## place. Hors de vue : il se range au bord de l'écran, du côté où aller, avec le temps de marche.
## Il ne prend jamais le doigt : toucher à travers lui vise la carte. Réglages : data/carte/atlas.json
## « epingles.ecran ».

var hud: Node = null
var _montres: Array[Dictionary] = []   # {cle, tex, pied: Vector2, bord: vers quel bord (nul : en vue), dir: Vector2, mot, force}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(_delta: float) -> void:
	var avant := _montres.size()
	_montres = _placer()
	if avant > 0 or not _montres.is_empty():
		queue_redraw()


## Ce qui est montré en ce moment (pour les tests).
func montres() -> Array[Dictionary]:
	return _montres


func _placer() -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	var atlas: Atlas = hud._atlas() if hud else null
	if atlas == null or not atlas.epingles_a_l_ecran or atlas.epingles.is_empty() or hud._panneau != null:
		return res
	var h: Node2D = hud.partie.humain
	if h == null or not is_instance_valid(h):
		return res
	var conf: Dictionary = Donnees.atlas["epingles"]["ecran"]
	var e := float(Donnees.ECHELLE_ART)
	var ici := h.position
	var region := _region(atlas, ici)
	var vers_ecran: Transform2D = get_viewport().get_canvas_transform()
	var ecran: Vector2 = hud._taille_ecran()
	var cadre := _cadre(ecran, conf)
	for cle in atlas.epingles:
		var ep: Dictionary = atlas.epingles[cle]
		var p := Vector2(ep["x"], ep["y"])
		# une grotte et le dehors ont chacun leur carte : on ne montre que ceux d'ici
		if not ep["ecran"] or _region(atlas, p) != region:
			continue
		var tex := atlas.dessin_epingle(cle, hud._barre_tactile)
		if tex == null:
			continue
		var pied: Vector2 = vers_ecran * p / e
		if Rect2(Vector2.ZERO, ecran).grow_individual(0, -tex.get_height(), 0, 0).has_point(pied):
			var pres: bool = ici.distance_to(p) < float(conf.get("pres_u", 40)) and not hud._vue_haute()
			res.append({"cle": cle, "tex": tex, "pied": pied, "bord": Vector2.ZERO, "dir": Vector2.ZERO, "mot": "",
				"force": float(conf.get("pres_force", 0.35)) if pres else 1.0})
		elif not hud._vue_haute():      # vue d'en haut, personne ne marche : pas de repères au bord
			var centre := ecran / 2.0
			var dir := (pied - centre).normalized()
			var place: Vector2 = Guide._au_bord(centre, dir, cadre)
			res.append({"cle": cle, "tex": tex, "pied": place, "bord": _bord(place, cadre), "dir": dir,
				"mot": atlas.temps_de_marche(ici, p, h.vitesse), "force": 1.0})
	_ecarter(res, cadre, conf)
	return res


func _region(atlas: Atlas, p: Vector2) -> int:
	var c := atlas.case_de(p)
	return atlas.region(atlas.morceau_de_case(c.x, c.y))


## Où se rangent les repères hors de vue : à l'écart des icônes du haut, de la carte du guide et de
## la barre d'inventaire.
func _cadre(ecran: Vector2, conf: Dictionary) -> Rect2:
	var m := float(conf.get("marge", 16)) * _echelle()
	var haut := float(conf.get("marge_haut", 30)) + m
	if hud.guide and hud.guide._carte.visible:
		haut = maxf(haut, hud.guide._carte.get_rect().end.y + m)
	haut = minf(haut, ecran.y / 2.0 - 1.0)
	var bas: float = float(conf.get("marge_bas", 2)) + m + (hud.barre.hauteur() if hud.barre.visible else 0.0)
	return Rect2(m, haut, ecran.x - m * 2.0, maxf(1.0, ecran.y - haut - bas))


## Sur téléphone, tout est deux fois plus grand, comme les icônes du haut.
func _echelle() -> float:
	return 2.0 if hud._barre_tactile else 1.0


## Le bord du cadre où se trouve ce point : gauche, droite, haut ou bas.
func _bord(p: Vector2, cadre: Rect2) -> Vector2:
	if absf(p.x - cadre.position.x) < 1.0:
		return Vector2.LEFT
	if absf(p.x - cadre.end.x) < 1.0:
		return Vector2.RIGHT
	return Vector2.UP if absf(p.y - cadre.position.y) < 1.0 else Vector2.DOWN


## Deux repères rangés au même bord ne se recouvrent pas : le suivant glisse le long de ce bord.
func _ecarter(liste: Array[Dictionary], cadre: Rect2, conf: Dictionary) -> void:
	var places: Array[Vector2] = []
	for m in liste:
		var bord: Vector2 = m["bord"]
		if bord == Vector2.ZERO:
			continue
		var ecart := float(conf.get("ecart", 34)) * _echelle()
		var sens := Vector2(absf(bord.y), absf(bord.x))
		var p: Vector2 = m["pied"]
		var essai := p
		for k in range(1, 60):
			if not places.any(func(q: Vector2): return q.distance_to(essai) < ecart):
				break
			# d'un côté puis de l'autre, de plus en plus loin
			var pas := ecart * 0.5 * ceili(k / 2.0) * (1.0 if k % 2 == 1 else -1.0)
			essai = (p + sens * pas).clamp(cadre.position, cadre.end)
		places.append(essai)
		m["pied"] = essai


func _draw() -> void:
	var e := float(Donnees.ECHELLE_ART)
	var k := _echelle()
	var police := get_theme_default_font()
	var corps := int(Donnees.atlas.get("taille_marche", 7)) + (3 if k > 1.0 else 0)
	var clair := Donnees.couleur("ciel_4")
	var sombre := Donnees.couleur("nuit_1")
	for m in _montres:
		var tex: Texture2D = m["tex"]
		var t := tex.get_size()
		var pied: Vector2 = m["pied"]
		var bord: Vector2 = m["bord"]
		# au bord, le repère est centré sur sa place, une petite pointe du côté où aller
		var pos := pied - (Vector2(t.x / 2.0, t.y) if bord == Vector2.ZERO else t / 2.0)
		draw_texture(tex, (pos * e).round() / e, Color(1, 1, 1, m["force"]))
		if bord == Vector2.ZERO:
			continue
		var dir: Vector2 = m["dir"]
		var bout := pied + dir * 13.0 * k
		var aile := dir.orthogonal() * 3.0 * k
		draw_colored_polygon(PackedVector2Array([bout + dir * 1.5 * k, bout - dir * 4.5 * k + aile * 1.5, bout - dir * 4.5 * k - aile * 1.5]), sombre)
		draw_colored_polygon(PackedVector2Array([bout, bout - dir * 3.5 * k + aile, bout - dir * 3.5 * k - aile]), clair)
		if police:
			# le temps de marche, à l'opposé de la pointe : sous le repère, ou au-dessus s'il faut descendre
			var mot: String = m["mot"]
			var l := police.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
			var ecart := t.y / 2.0 + 1.0 + corps / 2.0
			var o := pied + Vector2(-l / 2.0, corps * 0.35 + (-ecart if dir.y > 0.0 else ecart))
			draw_string_outline(police, o.round(), mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, 3, sombre)
			draw_string(police, o.round(), mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, clair)
