extends RefCounted
## Ce que partagent tests/test_canaux.gd et tests/capture_canaux.gd : trouver une rive, y creuser un canal.

## Le bout de rive le plus proche de depart d'où un canal de n cases file droit dans les terres, avec
## large cases de terre bonne à travailler de chaque côté : {"tete": case, "dir": pas vers les terres}.
static func rive(carte: Node, depart: Vector2, n: int, large := 3, dirs := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]) -> Dictionary:
	var k0 := Enceinte.case_de(depart)
	for r in range(2, 140, 2):
		for a in range(0, 360, maxi(2, 200 / r)):
			var k := k0 + Vector2i((Vector2.from_angle(deg_to_rad(a)) * r).round())
			if carte.eau_a(Enceinte.centre_de(k)) != 0:
				continue
			for d in dirs:
				if carte.eau_a(Enceinte.centre_de(k - d)) in Canaux.DOUCES and _sec(carte, k, d, n, large):
					return {"tete": k, "dir": d}
	return {}


static func _sec(carte: Node, k: Vector2i, d: Vector2i, n: int, large: int) -> bool:
	var cote := Vector2i(-d.y, d.x)
	for i in n:
		for j in range(-large, large + 1):
			if i < 2 and j != 0:
				continue
			var p := Enceinte.centre_de(k + d * i + cote * j)
			if carte.eau_a(p) != 0 or carte.gen.terrains[carte.sommet(roundi(p.x / carte.case_u), roundi(p.y / carte.case_u))[0]]["id"] in Champs.conf()["terrains_interdits"]:
				return false
	return true


static func vider(carte: Node, p: Vector2, r: float) -> void:
	for o in carte.autour(p, r):
		if o.def["id"] != "feu_tribu" and not carte.canaux._de(o).has("role"):
			carte.retirer_objet(o)


static func creuser(carte: Node, cases: Array) -> void:
	for k in cases:
		carte.placer_objet("canal", Enceinte.centre_de(k))
		carte.canaux.plantee(Enceinte.centre_de(k))
	carte.canaux.a_refaire()
	carte.canaux.a_jour()
