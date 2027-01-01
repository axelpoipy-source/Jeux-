extends "res://scripts/reseau_energie.gd"
## La force de la vapeur (docs/industriel.md, data/vapeur.json) : une machine à vapeur au charbon fait tourner un arbre
## de transmission ; ses poulies et ses courroies entraînent les ateliers qu'il longe, qui travaillent plus vite. Un
## atelier que rien n'entraîne travaille comme avant. L'arbre frotte : plus il est long, moins il reste de chevaux.


func conf() -> Dictionary:
	return Donnees.vapeur


func cle() -> String:
	return "vapeur"


## Les ateliers posés par le joueur, et ceux des rues de la cité, lot par lot.
func clients() -> Array:
	var res := super()
	for l in cite.lots():
		if not cite.bati(l) or not l["t"] in conf()["quartiers"]:
			continue
		var id := str(cite._recettes[l["r"]]["place_objet"])
		var b: Dictionary = Donnees.objets[id].get("camp", {}).get(cle(), {})
		if b.has("demande"):
			res.append({"cle": "l%d" % int(l["k"]), "lot": l, "id": id, "b": b, "r": cite._solide(l)})
	return res


## Un atelier sans courroie ne s'arrête pas : il va à son pas.
func coupe(_o: Node) -> bool:
	return false


func tourne(o: Node) -> bool:
	return connu() and cle_de(o) in etat().get("marche", [])


## Combien de fois plus vite va cet atelier de la cité.
func elan(l: Dictionary) -> float:
	return float(conf()["elan"]) if connu() and sert("l%d" % int(l["k"])) else 1.0


## Le travail du joueur et des villageois dans un atelier entraîné.
func facteur_duree(o: Node) -> float:
	return 1.0 / float(conf()["elan"]) if bloc(o).has("demande") and connu() and sert(cle_de(o)) else 1.0


## Une machine arrêtée ne bat plus et ne fume plus.
func _process(_delta: float) -> void:
	if cite == null or cite.carte == null or not cite.existe() or Engine.get_process_frames() % 20 != 0:
		return
	for o in partie.camp.batiments():
		if bloc(o).has("produit") and o.sprite is AnimatedSprite2D:
			var va := tourne(o)
			if o.sprite.is_playing() != va:
				if va:
					o.sprite.play()
				else:
					o.sprite.pause()
			for f in o._flammes:
				f["vive"].visible = va
