extends Node2D
## Système générique des traces persistantes (CLAUDE.md §6) : tout prop laissé par un événement
## ou une technologie passe ici. Une trace déclare un sprite, une durée de vie (0 = permanente)
## et un fondu d'effacement (data/traces/).
##
## Il sert aux deux vues : sur la bande de sol de la vue de côté, la trace est posée à une abscisse
## (le sol donne la hauteur) ; sur la carte vue de dessus, à un point (x, y), avec l'image vue de
## dessus de la trace (« sprite_carte », ou une des « variantes_carte » choisie par la position).
## Une trace « carte »: false n'a pas de sens vu de dessus (peinture sur une paroi) et n'y est pas
## posée. « max » limite le nombre de traces d'un même genre (traces de pas) : la plus vieille
## s'efface quand une nouvelle arrive.

var monde: Node = null
var actives: Array = []   # {id, x, y, age, noeud}


## Vrai sur la carte vue de dessus (pas de bande de sol).
func a_plat() -> bool:
	return monde != null and not monde.has_method("hauteur_sol")


## angle : sens de la trace sur la carte (empreinte tournée dans le sens de la marche).
func ajouter(id: String, x: float, age: float = 0.0, y: float = NAN, angle: float = NAN) -> void:
	var def: Dictionary = Donnees.traces.get(id, {})
	if def.is_empty():
		push_warning("Trace inconnue : " + id)
		return
	var deux_d := a_plat()
	if deux_d and not def.get("carte", true):
		return
	var chemin: String = def["sprite"]
	if deux_d:
		chemin = def.get("sprite_carte", chemin)
		var vs: Array = def.get("variantes_carte", [])
		if not vs.is_empty():
			chemin = vs[absi(hash([id, roundi(x), roundi(y)])) % vs.size()]
	var s := Sprite2D.new()
	s.texture = Donnees.texture(chemin)
	s.centered = false
	s.offset = Vector2(-s.texture.get_width() / 2, -s.texture.get_height())
	if deux_d:
		s.position = Vector2(round(x), round(y))
		# les variantes d'une trace au ras du sol se tournent au hasard (pas toujours le même sens)
		s.flip_h = absi(hash([id, roundi(y), roundi(x)])) % 2 == 0
		if not is_nan(angle):
			s.offset = Vector2(-s.texture.get_width() / 2, -s.texture.get_height() / 2)
			s.rotation = angle
	else:
		s.position = Vector2(round(x), round(monde.hauteur_sol(x)) + 1 - float(def.get("hauteur_px", 0)))
		if def.get("devant", false):
			s.z_index = 2   # au-dessus de la couche de jeu (ex. peinture sur la paroi d'une grotte)
	add_child(s)
	var t := {"id": id, "x": x, "y": y, "age": age, "noeud": s}
	actives.append(t)
	if def.has("max"):
		var meme := actives.filter(func(a): return a["id"] == id and not a.has("efface"))
		if meme.size() > int(def["max"]):
			_effacer(meme[0])
	if age == 0.0:
		s.modulate.a = 0.0
		create_tween().tween_property(s, "modulate:a", float(def.get("opacite", 1.0)), float(def.get("fondu_entree_s", def.get("fondu_s", 1.0))))
	else:
		s.modulate.a = float(def.get("opacite", 1.0))


## Retire la trace id posée en x (et en y sur la carte), par exemple la souche quand l'arbre repousse.
func retirer_a(id: String, x: float, y: float = NAN) -> void:
	for t in actives:
		if t["id"] == id and abs(t["x"] - x) < 1.0 and (is_nan(y) or is_nan(float(t["y"])) or abs(t["y"] - y) < 1.0):
			_effacer(t)
			return


## Efface les traces de ces genres posées dans cette région (une souche sous un bâtiment neuf).
func effacer_dans(r: Rect2, ids: Array) -> void:
	for t in actives.duplicate():
		if t["id"] in ids and r.has_point(Vector2(t["x"], t["y"])):
			_effacer(t)


## Le dessin de la trace d'un de ces genres posée en p, ou null.
func dessin_a(ids: Array, p: Vector2) -> Sprite2D:
	for t in actives:
		if t["id"] in ids and absf(t["x"] - p.x) < 1.0 and absf(t["y"] - p.y) < 1.0:
			return t["noeud"]
	return null


func nombre(id: String) -> int:
	return actives.filter(func(a): return a["id"] == id).size()


func _process(delta: float) -> void:
	for t in actives.duplicate():
		t["age"] += delta
		var def: Dictionary = Donnees.traces[t["id"]]
		var duree := float(def.get("duree_s", 0))
		if duree > 0.0 and t["age"] >= duree and not t.has("efface"):
			_effacer(t)


func _effacer(t: Dictionary) -> void:
	t["efface"] = true
	var def: Dictionary = Donnees.traces[t["id"]]
	var tw := create_tween()
	tw.tween_property(t["noeud"], "modulate:a", 0.0, float(def.get("fondu_s", 1.0)))
	tw.tween_callback(t["noeud"].queue_free)
	actives.erase(t)


func vers_liste() -> Array:
	var res := []
	for t in actives:
		var e := {"id": t["id"], "x": t["x"], "age": t["age"]}
		if not is_nan(float(t["y"])):
			e["y"] = t["y"]
		res.append(e)
	return res


func depuis_liste(liste: Array) -> void:
	for t in liste:
		ajouter(t["id"], float(t["x"]), max(0.001, float(t["age"])), float(t.get("y", NAN)))
