extends RefCounted
## Relier un port à la ville dans les tests et les captures, comme un joueur : un chemin tiré du port jusqu'au feu,
## en contournant l'eau et les bâtiments.


## Renvoie le nombre de points tracés, 0 si aucun chemin n'existe.
static func relier(cite: Node2D, port: Vector2) -> int:
	var pas := 16.0
	var feu: Vector2 = cite.centre()
	var zone := Rect2(port, Vector2.ZERO).expand(feu).grow(700.0)
	var demi: float = cite.routes.conf()["demi_u"]
	var murs: Array = cite.batiments(zone, 0, false).map(func(g): return g.grow(demi * 0.6 + 3.0))
	var grille := AStarGrid2D.new()
	grille.region = Rect2i(Vector2i.ZERO, Vector2i((zone.size / pas).ceil()))
	grille.cell_size = Vector2(pas, pas)
	grille.offset = zone.position
	grille.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grille.update()
	for y in grille.region.size.y:
		for x in grille.region.size.x:
			if cite.routes._refus(zone.position + Vector2(x, y) * pas, murs) != "":
				grille.set_point_solid(Vector2i(x, y))
	var chemin := grille.get_point_path(_libre(grille, port + Vector2(0, 14)), _libre(grille, feu + Vector2(0, 30)))
	return cite.tracer("route", chemin) if chemin.size() > 1 else 0


## La case libre la plus proche.
static func _libre(grille: AStarGrid2D, p: Vector2) -> Vector2i:
	var ici := Vector2i(((p - grille.offset) / grille.cell_size).round())
	var mieux := ici
	var pres := INF
	for y in range(-12, 13):
		for x in range(-12, 13):
			var c := ici + Vector2i(x, y)
			if grille.is_in_boundsv(c) and not grille.is_point_solid(c) and Vector2(x, y).length() < pres:
				pres = Vector2(x, y).length()
				mieux = c
	return mieux
