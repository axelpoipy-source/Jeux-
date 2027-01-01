class_name RoueAEau
## Un moulin à eau s'accroche à la rivière (Axel, 1er janvier 2027 : « que le moulin à eau s'accroche à la rivière, que la
## roue soit dans le sens de la rivière et que les berges s'adaptent »), en 3D. Le joueur montre un endroit, le moulin va à
## la rive la plus proche, son mur de roue face à l'eau : sa roue se trouve d'elle-même dans le fil du courant.
## Mesures, en mètres : bloc « roue_a_eau » de l'objet. La berge suit : scripts/vue3d/moulins_3d.gd.

const M := 16.0                        # unités du monde par mètre


static func de(def: Dictionary) -> Dictionary:
	return def.get("roue_a_eau", {})


## Cette recette, sur cette carte, s'accroche-t-elle à une rivière ? Les vieux mondes sans réseau gardent la règle d'avant.
static func suit(carte: Node, r: Dictionary) -> bool:
	return carte.en_3d() and not de(Donnees.objets.get(str(r.get("place_objet", "")), {})).is_empty() and carte.gen.reseau != null


## Un point du bâtiment (mètres, x vers l'eau, z le long du courant) sur la carte.
static func point(p: Vector2, tour: float, x: float, z: float) -> Vector2:
	return p + Vector2(x, z).rotated(tour) * M


static func moyeu(c: Dictionary, p: Vector2, tour: float) -> Vector2:
	return point(p, tour, float(c["axe_m"][0]), float(c["axe_m"][1]))


static func _coule(carte: Node, q: Vector2) -> Vector2:
	var f: Vector3 = carte.gen.reseau.courant(q.x, q.y)
	return Vector2(f.x, f.y)


## La rive d'une rivière la plus proche de p, à « loin » unités au plus, et le moulin qui s'y tient : {"p", "tour"}, ou {}.
static func accrocher(carte: Node, c: Dictionary, p: Vector2, loin := 260.0) -> Dictionary:
	var q := p
	if carte.eau_a(p) == 0:
		var e: Dictionary = carte.eau_proche(p, 60.0)
		if e.is_empty():
			e = carte.eau_proche(p, loin)
		if e.is_empty():
			return {}
		q = e["pos"]
	# la première place ne tient pas toujours (un coude, un gué trop mince) : on longe la rive, d'un côté puis de l'autre
	var premier := {}
	for k in 13:
		var ecart := float((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0) * 14.0
		var a := _a_la_rive(carte, c, q, p, ecart)
		if a.is_empty():
			continue
		if tient(carte, c, a["p"], a["tour"]) == "":
			return a
		if premier.is_empty():
			premier = a
	return premier


static func _a_la_rive(carte: Node, c: Dictionary, q: Vector2, p: Vector2, ecart: float) -> Dictionary:
	var d := _coule(carte, q)
	if d == Vector2.ZERO:
		return {}
	q += d * ecart
	var rive := Vector2.INF
	var n := Vector2.ZERO
	for fois in 3:                       # la rive trouvée donne un courant plus juste, qui donne une rive plus juste
		if d == Vector2.ZERO:
			return {}
		n = d.orthogonal()
		if n.dot(q - p) < 0.0 and fois == 0:
			n = -n
		elif fois > 0 and n.dot(q - rive) < 0.0:
			n = -n
		var s := q
		var pas := 0
		while carte.eau_a(s) != 0 and pas < 160:      # de l'eau vers la terre
			s -= n * 2.0
			pas += 1
		while carte.eau_a(s) == 0 and pas < 200:      # et retour jusqu'au premier pas mouillé
			s += n * 1.0
			pas += 1
		if pas >= 200:
			return {}
		rive = s
		q = s + n * 0.8 * M
		d = _coule(carte, q)
	var tour := n.angle()
	return {"p": (rive - Vector2(float(c["rive_m"]), float(c["axe_m"][1])).rotated(tour) * M).round(), "tour": tour}


## Ce moulin tient-il là ? "" si oui ; sinon "eau" (sa roue n'est pas dans une rivière), "rive" (son mur est dans l'eau).
static func tient(carte: Node, c: Dictionary, p: Vector2, tour: float) -> String:
	var r := float(c["rayon_m"])
	var w := moyeu(c, p, tour)
	if carte.eau_a(w) == 0 or _coule(carte, w) == Vector2.ZERO or carte.eau_a(point(p, tour, float(c["coursier_m"]), float(c["axe_m"][1]))) == 0:
		return "eau"
	for z in [-0.6, 0.6]:
		if carte.eau_a(point(p, tour, float(c["axe_m"][0]), float(c["axe_m"][1]) + r * z)) == 0:
			return "eau"
	var m: Array = c["maison_m"]          # x, z, large, profond
	for x in [0.0, 0.4, 0.75]:
		for z in [0.0, 0.5, 1.0]:
			if carte.eau_a(point(p, tour, float(m[0]) + float(m[2]) * x, float(m[1]) + float(m[3]) * z)) != 0:
				return "rive"
	return ""
