extends Node
## Entrer dans les bâtiments que la cité bâtit seule (Axel, 01/01/2027 : « je ne peux pas rentrer »), en relief seulement :
## près de la porte d'un lot, un objet invisible « porte_cite » la rend comme les autres, au doigt, à la touche ou en marchant
## dedans. Le lot garde le rang de sa pièce (« piece »), la pièce garde le numéro du lot (« lot ») : on visite, on ne s'y
## installe pas (scripts/etages.gd « logement »). Meubles des maisons : data/carte/interieurs.json « cite ».

var it: Node = null                    # scripts/interieurs.gd
var noeuds: Array = []                 # la porte la plus proche, que carte.autour voit comme un objet de la carte
var _attente := 0.0
var _lot := -1


func suivre(delta: float) -> void:
	_attente -= delta
	if _attente > 0.0:
		return
	_attente = 0.2
	var carte: Node = it.carte()
	var h: Node2D = it.partie.humain
	var l := {}
	var ou := Vector2.INF
	if carte != null and carte.gen.en_relief and h != null and not Etat.invite and not it.partie.vue_haute and carte.au_grand_air(h.position) and carte.cite != null and carte.cite.existe():
		var pres := float(Donnees.interieurs["cite"]["approche_u"])
		for a in carte.cite.lots():
			if absf(float(a["x"]) - h.position.x) > pres + 90.0 or absf(float(a["y"]) - h.position.y) > pres + 90.0 or not s_ouvre(a):
				continue
			var p := seuil(a)
			if p.distance_to(h.position) < pres:
				pres = p.distance_to(h.position)
				l = a
				ou = p
	if l.is_empty():
		oublier()
		return
	if _lot != int(l["k"]) or noeuds.is_empty() or not is_instance_valid(noeuds[0]):
		oublier()
		_lot = int(l["k"])
		noeuds = [carte._creer("porte_cite", "", ou)]
		noeuds[0].set_meta("lot", l)
	noeuds[0].position = ou
	var tour: float = carte.cite.tour(l)
	var d: Vector2 = (h.position - ou).rotated(-tour)
	var m: Dictionary = it.conf()["marche"]
	if h.pousse.rotated(-tour).y < -0.7 and absf(d.x) <= float(m["demi_largeur_px"]) and d.y >= -2.0 and d.y <= float(m["profondeur_px"]) and not h.occupe():
		entrer(noeuds[0])


func oublier() -> void:
	for o in noeuds:
		if is_instance_valid(o):
			o.queue_free()
	noeuds = []
	_lot = -1


func objet(l: Dictionary) -> String:
	var r: Dictionary = it.carte().cite._recettes.get(str(l["r"]), {})
	return str(r.get("place_objet", ""))


## Un bâtiment fini, dont on connaît l'intérieur.
func s_ouvre(l: Dictionary) -> bool:
	if not it.carte().cite.bati(l):
		return false
	var id := objet(l)
	return it.etages.vaut(id) or it.conf()["batiments"].has(id)


## Devant la porte du lot : au bord de sa façade telle qu'on la voit.
func seuil(l: Dictionary) -> Vector2:
	var p := Vector2(float(l["x"]), float(l["y"]))
	var a: float = it.carte().cite.tour(l)
	var ici: Vector2 = it.carte().cite.tourne(l, p)
	var avance := 0.0
	var v: Node = it.carte().vue3d
	if v != null:
		for f in v.formes._par.get("lot%d" % int(l["k"]), []):
			for q in f["f"]:
				for k in q.size():
					for t in [0.0, 0.25, 0.5, 0.75]:
						var c: Vector2 = (q[k].lerp(q[(k + 1) % q.size()], t) - ici).rotated(-a)
						if absf(c.x) < 8.0:
							avance = maxf(avance, c.y)
	return ici + Vector2(0, avance + 5.0).rotated(a)


func entrer(o: Node) -> void:
	if it.partie._passe or not o.has_meta("lot"):
		return
	var rang := ouvrir(o.get_meta("lot"))
	if rang >= 0:
		it.aller_dedans(rang, objet(o.get_meta("lot")), o.position)


func ouvrir(l: Dictionary) -> int:
	var gen: GenerateurCarte = it.carte().gen
	var liste: Array = gen.interieurs
	var id := objet(l)
	var p := seuil(l)
	var rang := int(l.get("piece", -1))
	if rang >= 0 and rang < liste.size() and int(liste[rang].get("lot", -1)) == int(l["k"]):
		liste[rang]["x"] = p.x             # le joueur a pu déplacer la maison
		liste[rang]["y"] = p.y - float(it.conf()["porte"]["dehors_px"]) + 12.0
		if str(liste[rang]["id"]) == id:
			for r in it.etages.niveaux(rang):
				liste[r]["x"] = liste[rang]["x"]
				liste[r]["y"] = liste[rang]["y"]
			it.etages.batir(rang)
			return rang
		for m in it.meubles(rang):         # la cité a rebâti : un autre bâtiment, d'autres meubles
			it.carte().retirer_objet(m)
		for r in it.etages.niveaux(rang):
			liste[r].erase("lot")
	liste.append({"id": id, "x": p.x, "y": p.y - float(it.conf()["porte"]["dehors_px"]) + 12.0, "biome": it.carte().biome_climat_a(p)})
	rang = liste.size() - 1
	l["piece"] = rang
	it.etages.batir(rang)
	for m in it.conf()["cite"]["meubles"].get(id, []):
		var r: Dictionary = it.partie.camp.recette(str(m[0]))
		if not r.is_empty():
			var q: Vector2 = it.proposer(r, gen.porte(rang) + Vector2(float(m[1]), float(m[2])))
			if q != Vector2.INF:
				it.carte().placer_objet(str(r["place_objet"]), q)
	liste[rang]["lot"] = int(l["k"])
	return rang
