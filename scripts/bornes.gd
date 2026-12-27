class_name Bornes
extends RefCounted
## Les terres tenues, telles qu'on les voit sur le terrain (scripts/territoires.gd) : la borne à la teinture de son
## maître, son étendard, quelques tentes et la garde. Rien n'est gardé ici : tout se déduit de l'état, chez l'hôte
## comme chez l'invité. Réglages : data/territoires.json « place ». Dessins : outils/assets_territoires.py.

const Troupe := preload("res://scripts/troupe.gd")

var diplo: Node
var _debout: Dictionary = {}          # terre -> {"b" blason, "noeuds"}


func _init(d: Node) -> void:
	diplo = d


static func conf() -> Dictionary:
	return Donnees.territoires["place"]


## Dresse ce qui se voit autour de ce point, défait le reste ; ajoute la garde à ceux que montre scripts/troupe.gd.
func suivre(vu: Vector2, voulus: Dictionary) -> void:
	var t: Territoires = diplo.terres
	for cle in _debout.keys():
		if t.terre(cle).is_empty() or t.blason(t.terre(cle)) != int(_debout[cle]["b"]) or Territoires.lieu(t.terre(cle)).distance_to(vu) > float(conf()["autour_u"]) * 1.2:
			for n in _debout[cle]["noeuds"]:
				if is_instance_valid(n):
					n.queue_free()
			_debout.erase(cle)
	var bataille: Dictionary = diplo.guerre.theatre.scene()
	for cle in t.terres():
		var x := t.terre(cle)
		if x["a"] == "" or Territoires.lieu(x).distance_to(vu) > float(conf()["autour_u"]):
			continue
		if not _debout.has(cle):
			_dresser(cle, x, t.blason(x))
		if bataille.is_empty() or diplo.campagne().get("terre", "") != cle:      # en pleine bataille, ils se battent
			_garder(cle, x, voulus)


func _dresser(cle: String, x: Dictionary, b: int) -> void:
	var ici := Territoires.lieu(x)
	var borne := Sprite2D.new()
	borne.texture = Donnees.texture("sprites/guerre/borne.png")
	borne.hframes = 11
	borne.frame = b if b >= 0 else 10
	borne.offset = Vector2(0, -borne.texture.get_height() / 2.0 + 3.0)
	borne.position = ici
	var noeuds: Array = [borne]
	var hampe := Troupe.Etendard.new(b)
	hampe.show_behind_parent = false
	hampe.position = ici + Vector2(conf()["etendard"][0], conf()["etendard"][1])
	noeuds.append(hampe)
	for p in conf()["pieces"]:
		var s := Sprite2D.new()
		s.texture = Donnees.texture("props/campement/%s.png" % str(p[0]))
		s.offset = Vector2(0, -s.texture.get_height() / 2.0 + 4.0)
		s.flip_h = p.size() > 3
		s.position = ici + Vector2(float(p[1]), float(p[2]))
		noeuds.append(s)
	for n in noeuds:
		diplo.cite.carte.objets.add_child(n)
	_debout[cle] = {"b": b, "noeuds": noeuds}


func _garder(cle: String, x: Dictionary, voulus: Dictionary) -> void:
	var places: Array = conf()["garde_u"]
	var ici := Territoires.lieu(x)
	var nous: bool = x["a"] == "nous"
	var n: int = mini(diplo.terres.gardes(cle), places.size()) if nous else places.size()
	var tenues: Array = diplo.armee.tenues(n, diplo.terres.garde(cle)).map(Troupe.habits) if nous and n > 0 else []
	for i in n:
		var p := ici + Vector2(places[i][0], places[i][1])
		var v := {"p": p, "de": p, "blason": diplo.terres.blason(x), "geste": "", "vers": Vector2.DOWN}
		v.merge(tenues[i] if i < tenues.size() else {"outil": str(diplo.conf()["troupe"]["outil_voisin"]), "bouclier": true})
		voulus["borne:%s:%s:%d" % [cle, str(x["a"]), i]] = v
