extends RefCounted
## Aide des tests et des captures de caravanes : cherche le chemin d'un voisin et bâtit les ponts qui lui manquent.


## Rend le nombre de ponts bâtis, ou -1 si l'on ne peut pas y aller par la terre.
static func ouvrir_la_route(partie: Node, cle: String) -> int:
	var c: Node = partie.monde.cite.diplomatie.caravanes
	var batis := 0
	for essai in 8:
		c.finir(cle)
		var i: Dictionary = c.itineraire(cle)
		if i["etat"] == "pret":
			return batis
		if i["etat"] == "aucun":
			return -1
		for g in i["gues"]:
			var t: Dictionary = load("res://scripts/pont.gd").franchir(partie.monde, g["p"], partie.monde.cite.centre())
			if not t.has("a"):
				print("  pas de pont ici : ", g, " ", t)
				return -1
			partie.monde.poser_pont(t["a"], t["b"])
			partie.monde.maj_ponts()
			batis += 1
	return -1
