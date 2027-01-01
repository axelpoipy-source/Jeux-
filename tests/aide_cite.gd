extends RefCounted
## Pour les tests, les captures et le joueur automatique : dessiner des rues de cité comme le ferait
## un joueur pressé, dans un coin libre. Le jeu, lui, ne trace jamais rien tout seul.


## Des rues qui ondulent, l'une sous l'autre, dans ce rectangle.
static func rues_dans(cite: Node, type: String, r: Rect2) -> Array:
	var b: Array = cite.taille_boite(cite.quartier(type))
	var large: float = 2.0 * (float(b[1]) + float(b[2])) + 40.0
	var n := maxi(1, roundi(r.size.y / large))
	var res := []
	for i in n:
		var y := r.position.y + r.size.y * (i + 0.5) / n
		var brut := PackedVector2Array()
		var x := 0.0
		while x <= r.size.x:
			brut.append(Vector2(r.position.x + x, y + 12.0 * sin(x / 70.0 + i)))
			x += 12.0
		res.append(cite.adoucir(brut))
	return res


static func tracer(cite: Node, type: String, r: Rect2) -> int:
	var n := 0
	for rue in rues_dans(cite, type, r):
		n += cite.tracer(type, rue)
	return n


## Combien de bâtiments y tiendraient.
static func places(cite: Node, type: String, r: Rect2, gene: Array) -> int:
	var n := 0
	for rue in rues_dans(cite, type, r):
		n += cite.decouper(type, rue, gene)["parcelles"].filter(func(c): return c["ok"]).size()
	return n


## Le terrain de cette taille, entre ces distances du feu, où tient le plus de bâtiments ; vide s'il n'y en a pas.
static func site(cite: Node, type: String, taille: Vector2, d: Array) -> Rect2:
	var c: Vector2 = cite.centre()
	var gene: Array = cite.obstacles(Rect2(c, Vector2.ZERO).grow(float(d[1]) + taille.length()))
	var mieux := Rect2()
	var note := 0.0
	var r := float(d[0])
	while r <= float(d[1]):
		for i in 16:
			var z := Rect2((c + Vector2.from_angle(TAU * i / 16.0) * r * Vector2(1.0, 0.85) - taille / 2.0).round(), taille)
			var n := float(places(cite, type, z, gene)) - r * 0.004
			if n > note:
				note = n
				mieux = z
		r += 60.0
	return mieux


## Une ligne finie (« ligne_electrique » ou « arbre_transmission »), d'un trait qui passe par ces points ; ses numéros.
static func tirer(cite: Node, sorte: String, brut: PackedVector2Array) -> Dictionary:
	var l: Node = cite.ligne(sorte)
	if l.tracer(brut) <= 0:
		return {}
	var r: Dictionary = l.toutes()[-1]
	r["fait"] = cite.trait_de(r).size()
	l.montrer()
	return r


## Une ligne de chaque source à tout ce qui demande, rues comprises, comme le ferait un joueur qui relie tout : l'arbre
## suit la rue des ateliers, les fils vont au plus court en contournant ce qui gêne.
static func relier(cite: Node, sorte: String) -> void:
	var reseau: Node = cite.ligne(sorte).reseau
	if reseau.sources().is_empty():
		return
	var quartiers: Array = cite.get_node("/root/Etat").cite["quartiers"]
	if not reseau._eclaire_les_rues():
		for q in quartiers:
			if q["t"] in reseau.conf()["quartiers"]:
				var rue: PackedVector2Array = cite.trait_de(q)
				var m: Vector2 = reseau.sources()[0]["r"].get_center()
				if rue[-1].distance_to(m) < rue[0].distance_to(m):
					rue.reverse()
				tirer(cite, sorte, PackedVector2Array([reseau.bord(reseau.sources()[0]["r"], rue[0])]) + rue)
		return
	for passe in 2:
		for x in reseau.clients():
			if not reseau.relie(x["cle"]):
				_vers(cite, sorte, x["r"].get_center(), x["cle"])
		for q in quartiers:
			var rue: PackedVector2Array = cite.trait_de(q)
			if not rue.is_empty() and not reseau.groupes().any(func(g): return not g["sources"].is_empty() and g["rues"].any(func(y): return y["k"] == int(q["k"]))):
				_vers(cite, sorte, rue[rue.size() / 2], "r%d" % int(q["k"]))


static func _vers(cite: Node, sorte: String, but: Vector2, cle: String) -> void:
	var l: Node = cite.ligne(sorte)
	var departs := []                     # un bout de ce qui a déjà la force, du plus près au plus loin
	for g in l.reseau.groupes():
		if not g["sources"].is_empty():
			for b in g["bouts"]:
				if b.has("source"):
					for i in 8:
						departs.append(l.reseau.bord(b["r"].grow(24.0), b["r"].get_center() + Vector2.from_angle(TAU * i / 8.0) * 400.0))
				else:
					departs.append_array(Array(b["pts"]))
	departs.sort_custom(func(a, b): return a.distance_to(but) < b.distance_to(but))
	for de in departs.slice(0, 40):
		for d in [0.0, 70.0, -70.0, 140.0, -140.0]:
			var brut := PackedVector2Array([de, de.lerp(but, 0.5) + (but - de).normalized().orthogonal() * d, but])
			var cadre := Rect2(de, Vector2.ZERO).expand(brut[1]).expand(but)
			var pts: PackedVector2Array = l.preparer(brut, cite.batiments(cadre, 0, false))["pts"]
			if pts.size() >= int(l.conf()["points_min"]) and cle in l.touche(pts) and pts[0].distance_to(de) < 30.0:
				tirer(cite, sorte, brut)
				return


## Une petite ville de l'Antiquité autour d'une place, avec ses étals et ses passants ; rend le milieu de la place.
static func ville(partie: Node, jours := 14.0) -> Vector2:
	var arbre: SceneTree = partie.get_tree()
	var etat := arbre.root.get_node("Etat")
	var savoirs := arbre.root.get_node("Technologies")
	if partie.feu_tribu() == null:
		partie.monde.placer_objet("feu_tribu", (partie.humain.position + Vector2(40, 0)).round())
	partie.camp.zone_de_pose({})
	for r in ["batir_hutte_herbes", "batir_four_potier", "batir_puits", "batir_tas_bois"]:
		var rec: Dictionary = partie.camp.recette(r)
		var p: Vector2 = partie.camp.proposer_place(rec)
		if not is_nan(p.x):
			partie.monde.placer_objet(rec["place_objet"], p)
	etat.gestion_tribu = true
	etat.etat_tribu = 100.0
	for id in ["agriculture", "poterie", "maison_torchis", "hutte_herbes", "grenier", "puits", "bronze", "briques", "ecriture"]:
		savoirs.etats[id]["etat"] = "maitrisee"
	savoirs.progression_changee.emit()
	var cite: Node = partie.monde.cite
	cite._attente = 2.0
	for i in 60:
		await arbre.process_frame
	# une rue en boucle laisse une place au milieu
	var mieux := Vector2.INF
	var rue: PackedVector2Array
	var note := 5
	for k in 48:
		var ou: Vector2 = cite.centre() + Vector2.from_angle(TAU * k / 16.0) * (230.0 + 90.0 * (k / 16))
		var brut := PackedVector2Array()
		for i in 81:
			brut.append(ou + Vector2.from_angle(TAU * i / 80.0) * Vector2(150, 125))
		var trait_: PackedVector2Array = cite.adoucir(brut)
		var plan: Dictionary = cite.decouper("maisons", trait_, cite.obstacles(Rect2(ou, Vector2.ZERO).grow(600.0)))
		var n: int = plan["parcelles"].filter(func(c): return c["ok"]).size()
		if n > note and plan["place"].has_area():
			note = n
			mieux = plan["place"].get_center()
			rue = trait_
	if mieux == Vector2.INF:
		return mieux
	cite.tracer("maisons", rue)
	for i in int(jours * 60.0):
		cite.compter(1.0 / 60.0)
	return mieux
