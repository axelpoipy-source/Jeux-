class_name Campement
extends RefCounted
## Le campement d'une armée, tel qu'on le voit (scripts/combat.gd dit où il en est) : le feu, puis les tentes et le reste, l'un après l'autre à mesure qu'on le monte. Il s'efface quand on lève le camp. Réglages :
## data/combat.json « campement » « pieces ». Dessins : outils/assets_campement.py.

const ObjetCarte := preload("res://scripts/objet_carte.gd")

var diplo: Node
var _ou := Vector2.INF
var _pieces: Array = []


func _init(d: Node) -> void:
	diplo = d


func suivre(k: Dictionary) -> void:
	var ici := Vector2(float(k["x"]), float(k["y"])) if not k.is_empty() else Vector2.INF
	if ici != _ou:
		_lever()
		_ou = ici
	if ici == Vector2.INF:
		return
	var liste: Array = Donnees.combat["campement"]["pieces"]
	while _pieces.size() < mini(liste.size(), 1 + int(float(k["u"]) * liste.size())):
		_pieces.append(_dresser(liste[_pieces.size()], ici))


func _dresser(p: Array, ici: Vector2) -> Node2D:
	var carte: Node2D = diplo.cite.carte
	var n := Node2D.new()
	n.position = ici + Vector2(float(p[1]), float(p[2]))
	carte.objets.add_child(n)
	if p[0] == "feu":
		var s := ObjetCarte.sprite_flamme("foyer")
		n.add_child(s)
		s.play("flammes")
		n.add_child(Lueur.creer(Donnees.combat["campement"]["lueur"]))
	else:
		var t: Texture2D = Donnees.texture("props/campement/%s.png" % str(p[0]))
		var s := Sprite2D.new()
		s.texture = t
		s.offset = Vector2(0, -t.get_height() / 2.0 + 4.0)
		s.flip_h = p.size() > 3
		n.add_child(s)
	n.modulate.a = 0.0
	n.scale = Vector2(1.0, 0.6)
	var monte := n.create_tween().set_parallel()
	monte.tween_property(n, "modulate:a", 1.0, 0.5)
	monte.tween_property(n, "scale:y", 1.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return n


func _lever() -> void:
	for n in _pieces:
		if is_instance_valid(n):
			var t: Tween = n.create_tween()
			t.tween_property(n, "modulate:a", 0.0, 0.8)
			t.tween_callback(n.queue_free)
	_pieces.clear()
