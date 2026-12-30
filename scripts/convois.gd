extends Node2D
## Les caravanes qu'on voit sur les routes (scripts/caravanes.gd) : marchands, chevaux de bât, chars attelés et
## escorte, colonnes de guerre avec leurs machines, brigands qui les arrêtent, troupe ennemie qui approche. Rien
## n'est gardé ici : la place de chacun se déduit de l'envoi, chez l'hôte comme chez l'invité.
## Réglages : data/caravanes.json « attelages » et « convoi ». Dessins des chars : outils/assets_caravanes.py.

const Troupe := preload("res://scripts/troupe.gd")

var caravanes: Node = null
var _gens: Dictionary = {}            # clé -> Marcheur ou Troupe.Soldat
var _temps: Dictionary = {}           # numéro d'envoi -> l'instant montré, qui coule d'une image à l'autre
var _traits: Dictionary = {}          # numéro d'envoi -> [points, distances cumulées]


func configurer(c: Node) -> void:
	caravanes = c


func conf() -> Dictionary:
	return Donnees.caravanes["convoi"]


func _process(delta: float) -> void:
	var cite: Node2D = caravanes.cite
	if cite.carte == null or not cite.existe() or cite.partie.humain == null:
		return
	var liste: Array = caravanes.envois().filter(func(x): return x.has("par") and x.has("pts"))
	var a: Dictionary = cite.perils.actif()
	if a.get("pts", []).size() > 2:
		liste.append(_troupe_ennemie(a))
	liste = liste.filter(func(x): return not x.is_empty())
	_couler(liste, delta)
	var voulus := {}
	for x in liste:
		if x["par"] in ["route", "eau"] and x["pts"].size() > 2:
			_placer(x, voulus)
	_montrer(voulus)
	for m in caravanes.porteurs:
		if m != "route":
			caravanes.porteurs[m].montrer(liste.filter(func(x): return x["par"] == m))


## L'état avance par secondes ; ce qu'on voit, à chaque image.
func _couler(liste: Array, delta: float) -> void:
	var vus := {}
	for x in liste:
		var k := str(x["k"])
		vus[k] = true
		var t := float(x["t"])
		if not _temps.has(k) or absf(float(_temps[k]) - t) > 3.0:
			_temps[k] = t
		elif not arrete(x):
			# un peu plus vite ou plus lentement, pour rester avec lui sans à-coup
			_temps[k] = float(_temps[k]) + delta * clampf(1.0 + (t + 0.5 - float(_temps[k])) * 0.15, 0.7, 1.3)
	for k in _temps.keys():
		if not vus.has(k):
			_temps.erase(k)
			_traits.erase(k)


static func arrete(x: Dictionary) -> bool:
	return x.get("attend", false) or (x.has("bat") or x.has("siege")) and not x.has("fait") or float(x.get("halte", 0.0)) > 0.0


## Où en est cet envoi : l'instant montré.
func temps(x: Dictionary) -> float:
	return float(_temps.get(str(x["k"]), x["t"]))


func trait_de(x: Dictionary) -> Array:
	var k := str(x["k"])
	if not _traits.has(k):
		var pts: PackedVector2Array = caravanes.points(x)
		_traits[k] = [pts, caravanes.cumuler(pts)]
	return _traits[k]


## La tête du convoi : [distance de la cité, sens de la marche (1 : il s'éloigne)].
func tete(x: Dictionary) -> Array:
	var l: float = trait_de(x)[1][-1]
	var u := temps(x) / maxf(1.0, float(x["d"]))
	var aller := u < 1.0
	var s := l * (u if aller else 2.0 - u)
	if x.get("vient", false):
		s = l - s
		aller = not aller
	return [s, 1.0 if aller else -1.0]


## La troupe qui marche sur la cité, le temps qu'elle est sur la route (scripts/troupe.gd la montre ensuite).
func _troupe_ennemie(a: Dictionary) -> Dictionary:
	if not a["par"] in ["route", "eau"]:       # par la mer : scripts/flotte.gd
		return {}
	var diplo: Node = caravanes.diplo
	var p: Dictionary = diplo.cite.perils.decl("attaque")
	var v: float = float(Donnees.diplomatie["troupe"]["vitesse_u_s"])
	var reste := float(p["annonce_s"]) - float(a["t"]) - float(a["l"]) / v - 2.0
	if reste <= 0.0 or str(a["issue"]) != "":
		return {}
	var x := {"k": "a%d" % int(a["k"]), "v": a["v"], "par": a["par"], "pts": a["pts"], "id": "attaque", "n": a["n"], "vient": true, "ennemi": true}
	# la route s'arrête où ils se déploieront : devant la cité, pas dans ses rues
	if not _traits.has(x["k"]):
		var fin := Vector2(float(a["x"]), float(a["y"])) + Vector2(float(a["dx"]), float(a["dy"])) * float(a["l"])
		var pts: PackedVector2Array = caravanes.points(x)
		var i := 0
		for j in mini(pts.size(), 80):
			if pts[j].distance_to(fin) < pts[i].distance_to(fin):
				i = j
		pts = pts.slice(mini(i + 1, pts.size() - 1))
		pts.insert(0, fin)
		_traits[x["k"]] = [pts, caravanes.cumuler(pts)]
	x["d"] = float(_traits[x["k"]][1][-1]) / v
	x["t"] = maxf(0.0, float(x["d"]) - reste)
	return x


## Le pas d'une colonne en route, plus ou moins près (scripts/sons.gd).
func pas_de_troupe(p: Vector2, portee: float) -> float:
	return Troupe.troupe_en_marche(_gens, p, portee)


## Les chars (ou les bêtes) qui avancent en ce moment (scripts/sons.gd).
func attelages(chars: bool) -> Array:
	return _gens.values().filter(func(o): return is_instance_valid(o) and o is Marcheur and o.en_marche and o._char == chars)


# ------------------------------------------------------------------ qui marche, et où
func _placer(x: Dictionary, voulus: Dictionary) -> void:
	if x.get("scene", {}).get("joint", false) and not x.has("fait"):
		return                                 # ils sont sur le champ de bataille (scripts/champ_de_bataille.gd)
	var tr := trait_de(x)
	var tt := tete(x)
	var vu: Vector2 = caravanes.cite.carte.regard if caravanes.cite.partie.vue_haute else caravanes.cite.partie.humain.position
	var ici: Vector2 = caravanes.point_a(tr[0], tr[1], float(tt[0]))
	if ici.distance_to(vu) > float(conf()["autour_u"]) + 400.0:
		return
	var allure := 0.0 if arrete(x) else float(tr[1][-1]) / maxf(1.0, float(x["d"]))
	var recul := 0.0
	for m in _rang(x):
		recul += float(m["avant"])
		var s := float(tt[0]) - float(tt[1]) * recul
		recul += float(m["apres"])
		# il n'est pas encore parti, ou déjà arrivé
		if s < 0.0 or s > float(tr[1][-1]):
			continue
		var p: Vector2 = caravanes.point_a(tr[0], tr[1], s)
		if p.distance_to(vu) > float(conf()["autour_u"]):
			continue
		var devant: Vector2 = caravanes.point_a(tr[0], tr[1], s + float(tt[1]) * 14.0)
		var derriere: Vector2 = caravanes.point_a(tr[0], tr[1], s - float(tt[1]) * 14.0)
		var d := derriere.direction_to(devant)
		if d == Vector2.ZERO:
			d = Vector2.RIGHT * float(tt[1])
		var v := {"p": p + d.orthogonal() * float(m.get("cote", 0.0)), "vers": d, "allure": allure, "s": s, "qui": m}
		v["de"] = v["p"]
		var cle := "%s:%s" % [str(x["k"]), str(m["cle"])]
		if x["par"] == "eau":
			_passer_l_eau(cle, p, v, voulus)
		if m.has("outil"):
			v.merge(m)
			v["geste"] = "lancer" if x.has("assaut") else ""
		voulus[cle] = v
		if m.has("tire"):
			_atteler(cle, m, v, tr, tt, voulus)
	if x.has("assaut"):
		_brigands(x, ici, tr, tt, voulus)


## Sans pont : dans l'eau jusqu'aux genoux à un gué ; en eau profonde, chaque rang de deux sur son radeau.
func _passer_l_eau(cle: String, p: Vector2, v: Dictionary, voulus: Dictionary) -> void:
	var carte: Node = caravanes.cite.carte
	if carte.eau_a(p) == 0 or carte.sur_pont(p):
		return
	if not caravanes.porteurs["eau"].profond(p):
		v["eau"] = true
		return
	var c := Traversee.conf()
	var cote := signf(float(v["qui"].get("cote", 0.0)))
	v["p"] = p + Vector2(cote * float(c["cote_u"]), 0)
	v["de"] = v["p"]
	v["allure"] = 0.0
	if cote >= 0.0:
		voulus[cle + ":radeau"] = {"p": p - Vector2(0, 1), "qui": {"coque": c["embarcation"]}, "vers": v["vers"], "allure": 0.0}


## La bête attelée marche devant l'essieu ; vu de face ou de dos, le char est juste derrière elle.
func _atteler(cle: String, m: Dictionary, v: Dictionary, tr: Array, tt: Array, voulus: Dictionary) -> void:
	var avance := float(Donnees.caravanes["attelages"]["chars"][m["char"]]["avance_u"])
	var p: Vector2 = v["p"] + v["vers"] * avance * Vector2(1.0, 0.72)
	voulus[cle + ":bete"] = {"p": p, "vers": v["vers"], "allure": v["allure"], "s": v["s"], "qui": {"bete": m["tire"], "attelee": true}}


## L'ordre de marche : chacun avec la place qu'il prend (avant, apres) dans la file.
func _rang(x: Dictionary) -> Array:
	var c := conf()
	var e := float(c["ecart_u"])
	var ch := float(c["ecart_char_u"])
	if x["par"] == "eau":
		e = float(Traversee.conf()["rang_u"])
	var at: Dictionary = Donnees.caravanes["attelages"]
	var diplo: Node = caravanes.diplo
	var res := []
	if x.has("n"):
		var ennemi: bool = x.get("ennemi", false)
		var blason := int(diplo.voisin(x["v"]).get("blason", 1)) if ennemi else 0
		var n := clampi(ceili(int(x["n"]) / float(c["un_sur"])), mini(int(x["n"]), 2), int(c["soldats_max"]))
		var habits := _habits(n, x, ennemi)
		var machines := {}
		for g in at["guerre"]:
			if x["par"] != "eau" and diplo._maitrisee(g["technologie"]):      # ni chars ni béliers sur un radeau
				machines = g
				break
		if not machines.is_empty() and str(machines["chars"][0]) == "char_guerre":
			res.append({"cle": "char0", "char": machines["chars"][0], "tire": machines["tire"][0], "avant": 0.0, "apres": ch * 0.55})
		for i in n:
			res.append({"cle": "s%d" % i, "blason": blason, "avant": e if i % 2 == 0 else 0.0, "apres": 0.0, "cote": 6.5 if i % 2 == 0 else -6.5}.merged(habits[i]))
		for i in range(1, machines.get("chars", []).size()):
			res.append({"cle": "char%d" % i, "char": machines["chars"][i], "tire": machines["tire"][i], "avant": ch, "apres": ch * 0.4})
		if not ennemi:
			var a := _attelage()
			res.append({"cle": "vivres", "char": a["char"], "tire": a["tire"], "avant": ch, "apres": 0.0})
		return res
	var chez_eux: bool = x.get("vient", false)
	var blason := int(diplo.voisin(x["v"]).get("blason", 1)) if chez_eux else 0
	var soldats := int(x.get("escorte", 0))
	var montres := clampi(ceili(soldats / 2.0), mini(soldats, 2), 6)
	var habits := _habits(montres, x, chez_eux)
	for i in montres / 2:
		res.append({"cle": "s%d" % i, "blason": blason, "avant": 0.0 if i == 0 else e, "apres": 0.0, "cote": 6.0 if i % 2 == 0 else -6.0}.merged(habits[i]))
	if not x.has("terre"):                     # une garde en marche n'a que son char, avec la borne
		res.append({"cle": "marchand", "bete": at["marchand"], "avant": e, "apres": 0.0})
		res.append({"cle": "bat", "bete": at["bat"], "avant": e * 1.7, "apres": 0.0})
	var a: Dictionary = at["commerce"][clampi(int(x.get("attelage", 0)), 0, at["commerce"].size() - 1)]
	for i in int(x.get("chars", 1)):
		res.append({"cle": "char%d" % i, "char": a["char"], "tire": a["tire"], "avant": ch + (4.0 if i > 0 else 0.0), "apres": e * 0.6})
	for i in range(montres / 2, montres):
		res.append({"cle": "s%d" % i, "blason": blason, "avant": e, "apres": 0.0, "cote": 6.0 if i % 2 == 0 else -6.0}.merged(habits[i]))
	return res


## Les armes de ceux qui marchent : les nôtres portent leur équipement, les autres celui de leur peuple.
func _habits(n: int, x: Dictionary, chez_eux: bool) -> Array:
	var res: Array = [] if chez_eux else caravanes.diplo.armee.tenues(n, x).map(Troupe.habits)
	while res.size() < n:
		res.append({"outil": str(Donnees.diplomatie["troupe"]["outil_voisin"]) if chez_eux else ""})
	return res


func _attelage() -> Dictionary:
	return caravanes._selon_savoir(Donnees.caravanes["attelages"]["commerce"])


## Ils surgissent de part et d'autre de la tête du convoi.
func _brigands(x: Dictionary, ici: Vector2, tr: Array, tt: Array, voulus: Dictionary) -> void:
	var d: Vector2 = ici.direction_to(caravanes.point_a(tr[0], tr[1], float(tt[0]) + float(tt[1]) * 20.0))
	for i in mini(6, int(x["brigands"]["n"])):
		var cote := 1.0 if i % 2 == 0 else -1.0
		var p := ici + d * (16.0 - 24.0 * (i / 2)) + d.orthogonal() * cote * (24.0 + (i * 5) % 7)
		if caravanes.cite.carte.eau_a(p) == 0:
			voulus["%s:b%d" % [str(x["k"]), i]] = {"p": p, "de": p + d.orthogonal() * cote * 60.0, "vers": -d.orthogonal() * cote,
				"blason": -1, "outil": "epieu", "geste": "lancer", "qui": {"outil": "epieu"}}


## Ceux qui marchent contre nous, tels qu'on les voit sur la route (scripts/champ_de_bataille.gd les cache dans le brouillard).
func ennemis() -> Array:
	return _gens.keys().filter(func(cle): return str(cle).begins_with("a") and is_instance_valid(_gens[cle])).map(func(cle): return _gens[cle])


func _montrer(voulus: Dictionary) -> void:
	for cle in _gens.keys():
		if not is_instance_valid(_gens[cle]):
			_gens.erase(cle)
		elif not voulus.has(cle):
			_gens[cle].partir()
			_gens.erase(cle)
	for cle in voulus:
		var v: Dictionary = voulus[cle]
		if not _gens.has(cle):
			var o: Node2D
			if v["qui"].has("outil"):
				o = load("res://scripts/monte.gd").new() if str(v["qui"].get("monture", "")) != "" else Troupe.Soldat.new()
				caravanes.cite.carte.objets.add_child(o)
				o.configurer(hash([Etat.graine, "convoi", cle]), v, 40.0)
			elif v["qui"].has("coque"):
				o = Radeau.new()
				caravanes.cite.carte.objets.add_child(o)
				o.montrer(str(v["qui"]["coque"]), false, false)
			else:
				o = Marcheur.new()
				caravanes.cite.carte.objets.add_child(o)
				o.configurer(v["qui"])
			_gens[cle] = o
		_gens[cle].vouloir(v)


# ------------------------------------------------------------------ deux hommes sur leurs rondins
class Radeau extends "res://scripts/dans_l_eau.gd".Coque:
	func vouloir(v: Dictionary) -> void:
		position = v["p"]

	func partir() -> void:
		queue_free()


# ------------------------------------------------------------------ une bête, un marchand ou un char
class Marcheur extends Node2D:
	static var _images: Dictionary = {}       # bête ou char -> images partagées

	var _sprite: AnimatedSprite2D = null
	var _char := false
	var en_marche := false
	var _vue := "face"
	var _large := 6.0
	var _cadence := 34.0
	var quoi := ""                            # quel char ou quelle bête (scripts/vue3d/vehicules_3d.gd)
	var attelee := false
	var _decl: Dictionary = {}                # un marchand à pied : son corps en 3D
	var sprite: AnimatedSprite2D = null
	var _voulu: Dictionary = {}

	func configurer(qui: Dictionary) -> void:
		_char = qui.has("char")
		quoi = str(qui.get("char", qui.get("bete", "")))
		attelee = qui.has("attelee")
		var decl: Dictionary = _decl_char(str(qui["char"])) if _char else Donnees.objets[str(qui["bete"])]["sprite"]
		var cle := str(qui.get("char", qui.get("bete", "")))
		_sprite = FabriqueSprites.creer(decl)
		if _images.has(cle):
			_sprite.sprite_frames = _images[cle]
		else:
			_images[cle] = _sprite.sprite_frames
		var m: Dictionary = decl["animations"]["marche"]
		_cadence = float(m.get("pas_px", 26.0)) * float(m["fps"]) / float(m["frames"])
		_large = 15.0 if _char else float(decl["cadre"][0]) * 0.2
		if quoi == "marchand_convoi":
			_decl = decl
			sprite = _sprite
		add_child(_sprite)
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.5)

	## Un char : une planche de profil, une de face, une de dos ; ses roues tournent.
	static func _decl_char(id: String) -> Dictionary:
		var c: Dictionary = Donnees.caravanes["convoi"]["char"]
		var a := {"marche": {"ligne": 0, "frames": int(c["images"]), "fps": 8, "pas_px": float(Donnees.caravanes["convoi"]["tour_u"])}}
		var dirs := {}
		for v in ["face", "dos"]:
			dirs[v] = {"feuille": "sprites/caravanes/%s_%s.png" % [id, v], "animations": a}
		return {"feuille": "sprites/caravanes/%s.png" % id, "cadre": c["cadre"], "animations": a, "directions": dirs}

	func vouloir(v: Dictionary) -> void:
		_voulu = v
		position = v["p"]
		var d: Vector2 = v["vers"]
		_vue = FabriqueSprites.vue(d, _vue)
		if absf(d.x) > 0.1:
			_sprite.flip_h = d.x < 0.0
		var marche := float(v["allure"]) > 0.0
		en_marche = marche
		var nom := FabriqueSprites.nom(_sprite, "marche" if marche or _char else "idle", _vue)
		if _sprite.animation != nom:
			var image := _sprite.frame
			_sprite.play(nom)
			_sprite.frame = image % _sprite.sprite_frames.get_frame_count(nom)
		_sprite.speed_scale = float(v["allure"]) / _cadence if marche else 0.0 if _char else 1.0

	func partir() -> void:
		var t := create_tween()
		t.tween_property(self, "modulate:a", 0.0, 0.6)
		t.tween_callback(queue_free)

	func _draw() -> void:
		var o := Donnees.couleur("nuit_1")
		o.a = 0.28
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, _large, o)
