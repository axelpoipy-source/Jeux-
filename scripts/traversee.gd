class_name Traversee
extends Node
## Le moyen « eau » de scripts/caravanes.gd : un voisin que rien ne relie à nous vient quand même se battre (Axel,
## 27/12 : « il doit pouvoir venir »). Sa troupe suit le chemin où il manque un pont : elle passe les gués à pied, l'eau
## profonde sur des radeaux, sans chars ni machines. Personne d'autre ne voyage ainsi : nos caravanes, nos armées et
## leurs marchands attendent toujours un pont. Réglages : data/caravanes.json « traversee ».

var route: Node = null                 # le moyen « route », qui cherche les chemins


static func conf() -> Dictionary:
	return Donnees.caravanes["traversee"]


func propose(_cle: String) -> bool:
	return false


func refus(_cle: String) -> String:
	return str(Donnees.caravanes["textes"]["pont"])


func peut_visiter(_cle: String) -> bool:
	return false


func peut_venir(cle: String) -> bool:
	return route.itineraire(cle)["etat"] in ["pont", "aucun"]


## Le chemin de la route, ses eaux comprises ; s'il n'y en a aucun, tout droit.
func itineraire(cle: String) -> Dictionary:
	var pts: PackedVector2Array = route.itineraire(cle)["pts"]
	if pts.is_empty():
		var de: Vector2 = route.cite.centre()
		var vers: Vector2 = route._lieu(cle)
		var n := maxi(3, ceili(de.distance_to(vers) / 60.0))
		for i in n + 1:
			pts.append(de.lerp(vers, float(i) / n))
	var l := 0.0
	for i in range(1, pts.size()):
		l += pts[i].distance_to(pts[i - 1])
	return {"etat": "pret", "pts": pts, "longueur": l, "gues": []}


## Lui faut-il des radeaux, ou passe-t-il partout à gué ?
func radeaux(cle: String) -> bool:
	var gues: Array = route.itineraire(cle)["gues"]
	return gues.is_empty() or gues.any(func(g): return profond(g["p"]))


func profond(p: Vector2) -> bool:
	var carte: Node = route.cite.carte
	return carte.eau_bloque(p) and not carte.sur_pont(p)


func alerte(cle: String) -> String:
	return str(conf()["alerte_radeaux" if radeaux(cle) else "alerte_gue"])


func vitesse(_o := {}) -> float:
	return route.vitesse()


func equiper(_cle: String, _o: Dictionary) -> Dictionary:
	return {}


## Tout ce qu'on en voit sort de scripts/convois.gd.
func montrer(_envois: Array) -> void:
	pass
