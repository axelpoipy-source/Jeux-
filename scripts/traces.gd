extends Node2D
## Système générique des traces persistantes (CLAUDE.md §6) : tout prop laissé par un événement
## ou une technologie passe ici. Une trace déclare un sprite, une durée de vie (0 = permanente)
## et un fondu d'effacement (data/traces/).

var monde: Node = null
var actives: Array = []   # {id, x, age, noeud}


func ajouter(id: String, x: float, age: float = 0.0) -> void:
	var def: Dictionary = Donnees.traces.get(id, {})
	if def.is_empty():
		push_warning("Trace inconnue : " + id)
		return
	var s := Sprite2D.new()
	s.texture = Donnees.texture(def["sprite"])
	s.centered = false
	s.offset = Vector2(-s.texture.get_width() / 2, -s.texture.get_height())
	s.position = Vector2(round(x), round(monde.hauteur_sol(x)) + 1 - float(def.get("hauteur_px", 0)))
	if def.get("devant", false):
		s.z_index = 2   # au-dessus de la couche de jeu (ex. peinture sur la paroi d'une grotte)
	add_child(s)
	var t := {"id": id, "x": x, "age": age, "noeud": s}
	actives.append(t)
	if age == 0.0:
		s.modulate.a = 0.0
		create_tween().tween_property(s, "modulate:a", 1.0, float(def.get("fondu_s", 1.0)))


func retirer_a(id: String, x: float) -> void:
	for t in actives:
		if t["id"] == id and abs(t["x"] - x) < 1.0:
			_effacer(t)
			return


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
		res.append({"id": t["id"], "x": t["x"], "age": t["age"]})
	return res


func depuis_liste(liste: Array) -> void:
	for t in liste:
		ajouter(t["id"], float(t["x"]), max(0.001, float(t["age"])))
