class_name Ecuries
extends RefCounted
## Les bêtes à leur travail (Axel, 27/12 : « fais des écuries pour reproduire et faire des chevaux », « lui atteler
## une vache de l'enclos »). L'écurie : les chevaux qu'on lui confie y font des poulains, qui deviennent les chevaux
## de guerre et ceux des chars. La charrette : une bête à nous s'y attelle d'un toucher, et s'en détache d'un autre.
## Ce qui se passe est gardé sur le bâtiment (objet_carte.suivi) ; réglages : data/elevage.json « haras » et
## « attelage », blocs « camp.haras » et « camp.cycle_jour.attelage » des objets.


static func a_un_haras(o: Node) -> bool:
	return o.def.get("camp") is Dictionary and o.def["camp"].has("haras")


static func s_attelle(o: Node) -> bool:
	return o.def.get("camp") is Dictionary and o.def["camp"].get("cycle_jour", {}).has("attelage")


# ------------------------------------------------------------------ l'écurie
## Les chevaux de la réserve, répartis dans les écuries selon leurs places : combien dans celle-ci.
static func chevaux(o: Node) -> int:
	var h: Dictionary = o.def["camp"]["haras"]
	var reste: int = Chasse._pour_la_tribu(func(): return Etat.quantite(str(h["bete"])))
	for e in o.carte.places:
		if not a_un_haras(e):
			continue
		var ici := clampi(reste, 0, int(e.def["camp"]["haras"]["places"]))
		if e == o:
			return ici
		reste -= ici
	return 0


static func poulains(o: Node) -> int:
	return o.suivi.get("petits", []).size()


## Ce qui empêche un poulain de venir (un mot de data/elevage.json « textes »), sinon "".
static func empeche(o: Node) -> String:
	var h: Dictionary = o.def["camp"]["haras"]
	if chevaux(o) < 2:
		return "haras_seul"
	if chevaux(o) + poulains(o) >= int(h["places"]):
		return "haras_plein"
	return "" if Chasse._pour_la_tribu(func(): return Etat.possede(h["mange"])) else "haras_faim"


## Chaque aube : les poulains grandissent, et chaque couple nourri en attend un.
static func jour(carte: Node) -> void:
	for o in carte.places.duplicate():
		if not a_un_haras(o):
			continue
		var h: Dictionary = o.def["camp"]["haras"]
		var c := Elevage.conf("haras")
		var petits: Array = o.suivi.get("petits", []).map(func(j): return int(j) + 1)
		var grands: int = petits.filter(func(j): return j >= int(c["grandit_jours"])).size()
		petits = petits.filter(func(j): return j < int(c["grandit_jours"]))
		var porte := int(o.suivi.get("porte", 0))
		o.suivi["petits"] = petits
		if empeche(o) == "":
			Chasse._pour_la_tribu(func():
				Etat.retirer(h["mange"])
				return true)
			porte += 1
			if porte >= int(c["porte_jours"]):
				porte = 0
				var nes := mini(chevaux(o) / 2, int(h["places"]) - chevaux(o) - petits.size())
				for i in nes:
					petits.append(0)
				Etat.dire(Elevage.texte("haras_ne"))
				Etat.signaler("poulain_ne")
		o.suivi["porte"] = porte
		if grands > 0:
			Chasse._pour_la_tribu(func():
				Etat.ajouter({str(h["bete"]): grands})
				return true)
			Etat.dire(Elevage.texte("haras_grandi"))
		montrer(o)


# ------------------------------------------------------------------ la charrette
static func attelee(o: Node) -> bool:
	return o.suivi.has("tire")


## La bête la plus proche qui sait tirer : celle qu'on mène d'abord, puis celles de nos enclos.
static func bete_a_atteler(o: Node, acteur: int) -> Node:
	var l := Elevage.betes(o.carte).filter(func(b): return b.def["elevage"].get("trait", false) and not b.etat["petit"] and int(b.etat["suit"]) in [-1, acteur])
	var mieux: Node = null
	for b in l:
		var rang := func(x): return x.position.distance_to(o.position) + (0.0 if int(x.etat["suit"]) == acteur else 1e6)
		if mieux == null or rang.call(b) < rang.call(mieux):
			mieux = b
	return mieux


static func atteler_ou_deteler(o: Node, acteur: int) -> void:
	if attelee(o):
		var libre := rendre(o)
		if libre != null:
			libre.etat["suit"] = acteur
			libre.passe_portes = true
		Etat.dire(Elevage.texte("deteler_fait"))
		return
	var b := bete_a_atteler(o, acteur)
	if b != null:
		o.suivi["tire"] = {"id": b.def["id"], "etat": b.etat.duplicate()}
		o.carte.retirer_objet(b)
	elif Chasse._pour_la_tribu(func(): return Etat.quantite("cheval")) > 0:      # l'un des nôtres, sorti de l'écurie
		Chasse._pour_la_tribu(func():
			Etat.retirer({"cheval": 1})
			return true)
		o.suivi["tire"] = {"id": "cheval_domestique", "etat": {"n": 0, "ne": true, "femelle": posmod(hash([Etat.graine, o.cle, Etat.jour]), 2) == 0}}
	else:
		Etat.dire(Elevage.texte("atteler_rien"))
		return
	montrer(o)
	Etat.dire(Elevage.texte("atteler_fait"))
	Etat.signaler("bete_attelee")


## La bête reprend sa liberté à côté (dételée, ou la charrette disparaît).
static func rendre(o: Node) -> Node:
	if not attelee(o):
		return null
	var t: Dictionary = o.suivi["tire"]
	o.suivi.erase("tire")
	var e: Dictionary = t["etat"].duplicate()
	for k in e:
		if e[k] is float:
			e[k] = int(e[k])
	e.merge({"suit": -1, "faim": 0, "sauvage": 0, "jour": Elevage.jour()}, true)
	if int(e.get("n", 0)) == 0:
		e.erase("n")
	var p: Vector2 = o.position + _place(Elevage.conf("attelage")["place_px"])
	montrer(o)
	return Elevage.accueillir(o.carte, str(t["id"]), o.carte.au_sec(p, 60.0) if o.carte.au_sec(p, 60.0) != Vector2.INF else p, e)


## Un bâtiment qui s'en va rend ses bêtes.
static func quitter(o: Node) -> void:
	if o.suivi.is_empty() or Etat.invite:
		return
	rendre(o)
	if poulains(o) > 0:
		var n := poulains(o)
		o.suivi.clear()
		Chasse._pour_la_tribu(func():
			Etat.ajouter({str(o.def["camp"]["haras"]["bete"]): n})
			return true)


static func libelle(o: Node) -> String:
	return Elevage.texte("deteler" if attelee(o) else "atteler")


# ------------------------------------------------------------------ ce qu'on voit
static func _place(p: Array) -> Vector2:
	return Vector2(float(p[0]), float(p[1]))


static func _sprite(id: String, petit: bool, n: int, ne := true) -> AnimatedSprite2D:
	var d: Dictionary = Donnees.objets[id]
	var el: Dictionary = d["elevage"]
	var decl: Dictionary = Donnees.objets[el["de"]]["sprite"]
	if ne:
		var robes: Array = el["robes_petit" if petit else "robes"]
		decl = d["sprite"].merged(el["sprite_petit"] if petit else {}, true).merged(robes[hash([Etat.graine, "robe", n]) % robes.size()], true)
	return FabriqueSprites.creer(decl)


## Devant l'écurie, un cheval sorti et les poulains ; devant la charrette, la bête qui tire.
static func montrer(o: Node) -> void:
	var anciennes: Node = o.get_node_or_null("betes")
	if anciennes != null:
		o.remove_child(anciennes)
		anciennes.queue_free()
	var l := []
	if s_attelle(o) and attelee(o):
		var t: Dictionary = o.suivi["tire"]
		l.append([_sprite(str(t["id"]), false, int(t["etat"].get("n", 0)), bool(t["etat"].get("ne", true))), Elevage.conf("attelage")["place_px"], true])
	elif a_un_haras(o):
		var c := Elevage.conf("haras")
		var bete := str(c["bete"])
		if chevaux(o) >= int(c["dehors_des"]):
			l.append([_sprite(bete, false, int(o.position.x)), c["dehors_px"], false])
		for i in mini(poulains(o), c["poulains_px"].size()):
			l.append([_sprite(bete, true, int(o.position.x) + i + 1), c["poulains_px"][i], i % 2 == 1])
	if l.is_empty():
		return
	var g := Node2D.new()
	g.name = "betes"
	o.add_child(g)
	for x in l:
		var sp: AnimatedSprite2D = x[0]
		sp.position = _place(x[1])
		sp.flip_h = x[2]
		sp.frame = posmod(hash(sp.position), 6)
		g.add_child(sp)
	var ombre := Donnees.couleur("nuit_1")
	ombre.a = 0.28
	g.draw.connect(func():      # posées au sol, comme les autres bêtes (objet_carte._draw)
		for sp in g.get_children():
			var demi := absf(sp.offset.x) * 0.55
			var pts := PackedVector2Array()
			for k in 20:
				pts.append(sp.position + Vector2(cos(TAU * k / 20) * demi, sin(TAU * k / 20) * demi * 0.36))
			g.draw_colored_polygon(pts, ombre))
