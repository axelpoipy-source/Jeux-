class_name Theatre
extends RefCounted
## La guerre chez l'ennemi, sur la vraie carte (Axel, 25/12 : « la possibilité de faire un campement, des sièges, des
## escarmouches pour brûler les champs ») : l'armée arrivée, on la rejoint et on la commande devant le vrai village,
## avec ses murs, ses maisons et ses champs. Même combat que devant la cité (scripts/combat.gd), rôles inversés.
## Tout tient dans l'envoi : x["scene"] = {"k", "v", "loin", "joint", "x", "y" (où l'on arrive), "vx", "vy" (le
## village), "dx", "dy" (vers le dehors), "r" (jusqu'où il s'étend), "t", "issue", "texte", "bat"}. Tant qu'on ne l'a
## pas rejointe, l'armée se débrouille seule (scripts/campagne.gd). Réglages : data/combat.json « loin », « campement ».

const ENGINS := ["echelles", "belier", "catapulte", "trebuchet", "bombarde"]      # ce qu'on construit au campement (data/combat.json)
const NUMERO := 1000000                       # les batailles d'ici et de là-bas n'ont jamais le même numéro

var diplo: Node


func _init(d: Node) -> void:
	diplo = d


static func conf() -> Dictionary:
	return Donnees.combat["loin"]


static func petite(x: Dictionary) -> bool:
	return x.get("id", "") == "escarmouche"


## La bataille que mène le joueur chez l'ennemi, ou {} (scripts/champ_de_bataille.gd, attaque).
func scene() -> Dictionary:
	var x: Dictionary = diplo.campagne()
	return x["scene"] if x.has("scene") and x["scene"]["joint"] and not x.has("fait") and not Etat.invite else {}


## L'armée est devant chez eux et l'on peut la rejoindre.
func possible() -> bool:
	return not Etat.invite and not diplo.guerre.siege().is_empty()


## L'armée est en vue du village : la carte se charge autour, et il se bâtit.
func eveiller(x: Dictionary) -> void:
	var carte: Node = diplo.cite.carte
	var v: Dictionary = diplo.but(str(x.get("terre", x["v"])))
	if carte.vivant == null or Etat.invite or carte.theatre == Vector2(float(v["x"]), float(v["y"])):
		return
	carte.vivant.theatre = str(x["v"]) if not x.has("terre") else ""      # autour d'une borne, aucun village
	carte.theatre = Vector2(float(v["x"]), float(v["y"]))
	if not x.has("scene"):
		x["scene"] = {"k": NUMERO + int(x["k"]), "v": x["v"], "loin": true, "joint": false, "x": v["x"], "y": v["y"], "vx": v["x"], "vy": v["y"],
			"dx": 0.0, "dy": 1.0, "r": 0.0, "t": 0.0, "n": 0, "issue": "", "texte": "", "ouvert": false}


## Plus rien ne se passe là-bas.
func endormir() -> void:
	var carte: Node = diplo.cite.carte
	if carte.vivant != null and not is_nan(carte.theatre.x):
		carte.vivant.delaisser()
		carte.theatre = Vector2(NAN, NAN)


## Le joueur prend la tête de son armée. Vrai s'il y est.
func rejoindre() -> bool:
	if not possible():
		return not scene().is_empty()
	var x: Dictionary = diplo.campagne()
	eveiller(x)
	var s: Dictionary = x["scene"]
	if s["joint"]:
		return true
	var carte: Node = diplo.cite.carte
	carte.suivre(carte.point_vu(), true)
	if not x.has("terre"):
		carte.vivant.batir(str(x["v"]))
		carte.vivant.vider_les_rues(str(x["v"]))
	var siege: Dictionary = x["siege"]
	s["ouvert"] = x.get("surpris", false) or siege.get("trahi", false)
	var f := _arrivee(x, Vector2(float(s["vx"]), float(s["vy"])))
	s.merge({"joint": true, "r": f[2], "x": f[0].x, "y": f[0].y, "dx": f[1].x, "dy": f[1].y, "t": 0.0}, true)
	siege["ordre"] = "siege"
	siege["attente"] = 0.0
	diplo.change.emit()
	return true


## Où l'armée débouche : du côté d'où elle vient, au sec et bien en vue. [lieu, direction vers le dehors, d'ici à leurs murs]
func _arrivee(x: Dictionary, c: Vector2) -> Array:
	var vers: Vector2 = c.direction_to(diplo.cite.centre())
	if x.get("pts", []).size() > 1:
		var pts: PackedVector2Array = diplo.caravanes.points(x)
		var i := pts.size() - 1
		while i > 0 and pts[i].distance_to(c) < 500.0:
			i -= 1
		vers = c.direction_to(pts[i])
	var mieux := [c + vers * 340.0, vers, 130.0]
	var note := -INF
	var champs: Array = _batiments(x).filter(func(o): return str(o.def["id"]) in conf()["champs"])
	for i in 24:
		var d := vers.rotated((1 if i % 2 == 0 else -1) * ceilf(i / 2.0) * TAU / 24.0)
		var r := _etendue(x, d)
		var loin := r + float(conf()["ecart_u"])
		var m := c + d * loin
		while loin < r + 400.0 and champs.any(func(o): return o.position.distance_to(m) < float(conf()["champ_raid_u" if petite(x) else "champ_u"])):
			loin += 30.0                             # pas les pieds dans leur blé : on arrive derrière
			m = c + d * loin
		var n: float = -absf(vers.angle_to(d)) / PI - 3.0 * diplo._encombre(m)
		for k in 6:                                  # de là, on marche à sec jusqu'à eux
			n -= 0.4 if diplo.cite.carte.eau_a(c + d * (r + (loin - r) * k / 5.0)) != 0 else 0.0
		for k in 15:                                 # et l'armée se range à pied sec
			var p := m + d * (30.0 * (k / 5) + 10.0) + d.orthogonal() * 35.0 * (k % 5 - 2)
			n -= 0.25 if diplo.cite.carte.eau_a(p) != 0 else 0.0
		if n > note:
			note = n
			mieux = [m.round(), d, r]
	return mieux


## Ce qu'ils ont bâti là, et jusqu'où ; une terre n'a que sa borne et quelques tentes.
func _batiments(x: Dictionary) -> Array:
	return diplo.cite.carte.vivant.batiments(str(x.get("v", ""))) if not x.has("terre") else []


## Les pieux de leur rempart, [] autour d'une borne.
func pieux(x: Dictionary) -> Array:
	return diplo.cite.carte.vivant.pieux(str(x["v"])) if not x.has("terre") else []


func _etendue(x: Dictionary, d: Vector2) -> float:
	return diplo.cite.carte.vivant.etendue(str(x["v"]), d) if not x.has("terre") else float(conf()["borne_u"])


# ------------------------------------------------------------------ le champ de bataille
## Le terrain et les règles, une fois pour toutes.
func ranger(s: Dictionary, sol: SolCombat) -> void:
	var x: Dictionary = diplo.campagne()
	var siege: Dictionary = x["siege"]
	var venue: Vector2 = sol.pres(Vector2(float(s["x"]), float(s["y"])) + Vector2(float(s["dx"]), float(s["dy"])) * 70.0, 0)
	sol.entourer(Vector2(float(s["vx"]), float(s["vy"])), pieux(x))
	var canons: float = diplo.caravanes.porteurs[x.get("par", "route")].force(x)
	s["bat"].merge({"chez": 1, "mode": "escarmouche" if petite(x) else "campagne", "pluie": diplo.il_pleut(),
		"abris": [[venue.x, venue.y], [s["vx"], s["vy"]]], "venue": [venue.x, venue.y], "entree": 0.0, "venus": true, "rayon": 260.0, "brules_max": [99, 99],
		"vu": not petite(x), "nuit": Etat.est_nuit(), "engins": ENGINS.filter(func(e): return not Donnees.combat[e].has("technologie") or diplo.guerre.sait(e)),
		"tertres": _buttes(s, sol), "mur": float(siege["mur"]), "sape": (float(conf()["belier"]) if diplo.guerre.belier() else 1.0) * (1.0 + canons / 12.0)}, true)


## Ce qu'un engin coûte sort de la réserve quand on le commence ; sans de quoi en refaire un, on n'en propose plus.
func fournir(engin: String, b: Dictionary) -> void:
	var cout: Dictionary = Donnees.combat[engin].get("cout", {})
	if cout.is_empty() or Etat.creatif:
		return
	for m in cout:
		for i in int(cout[m]):
			diplo.cite._puiser(m)
	if b.has("engins") and not diplo.guerre.sait(engin):
		b["engins"].erase(engin)


## Les buttes d'où l'on domine leur rempart : à portée d'arc, au sec, quelques arbres au plus. [[x, y]].
func _buttes(s: Dictionary, sol: SolCombat) -> Array:
	var c: Dictionary = Donnees.combat["terrain"]["tertre"]
	var res := []
	var carte: Node = diplo.cite.carte
	var coeur := Vector2(float(s["vx"]), float(s["vy"]))
	var r := Vector2(float(c["rayon"][0]), float(c["rayon"][1]))
	var rng: RandomNumberGenerator = diplo._hasard(["butte", str(s["v"])])
	for i in 90:
		if res.size() >= int(c["nombre"]) or petite(diplo.campagne()):
			break
		var d := Vector2(float(s["dx"]), float(s["dy"])).rotated(rng.randf_range(-1.25, 1.25))
		var p := (coeur + d * (_etendue(diplo.campagne(), d) + rng.randf_range(float(c["au_mur_u"][0]), float(c["au_mur_u"][1])))).round()
		var libre: bool = res.all(func(q): return Vector2(q[0], q[1]).distance_to(p) > r.x * 2.4) and carte.autour(p, r.x + 20.0).all(func(o): return not str(o.def["id"]) in conf()["champs"] and not str(o.def.get("categorie", "")) in ["roche", "filon"])
		var gene := 0
		for y in 5:
			for x in 5:
				var u := Vector2(x / 2.0 - 1.0, y / 2.0 - 1.0)
				if u.length() < 1.2:
					var q := p + r * u
					gene += 0 if sol.passe(q, 0) else 1
					libre = libre and not sol.dedans(q) and carte.eau_a(q) == 0
		if libre and gene <= int(c["gene"]) and sol.passe(p, 0):
			res.append([p.x, p.y])
	return res


func faire_entrer(s: Dictionary, combat: Combat) -> void:
	var x: Dictionary = diplo.campagne()
	var v: Dictionary = diplo.voisin(s["v"])
	var max_ := int(Donnees.combat["montres"])
	var d := Vector2(float(s["dx"]), float(s["dy"]))
	var front := Vector2(float(s["x"]), float(s["y"]))
	var n := int(x["n"])
	var montres := mini(n, max_)
	var moral: float = diplo.armee.ardeur() + float(Campagne.marche(str(x.get("allure", "jour")))["moral"])
	var liste: Array = diplo.armee.tenues(montres, x)
	combat.b["metier"] = diplo.armee.metier()
	for i in liste.size():
		diplo._entrer_un(combat, 0, diplo.soldat_de(liste[i], float(n) / montres), front + d * 70.0, moral, i)
	var amis := int(x.get("allies", 0))
	for i in mini(amis, max_ / 2):
		diplo._entrer_un(combat, 0, {"ty": "allie", "f": 1.0, "b": true, "p": float(amis) / mini(amis, max_ / 2), "h": {"blason": int(diplo.voisin(diplo.allies()[0])["blason"]) if not diplo.allies().is_empty() else 0,
			"outil": "lance", "bouclier": true}}, front + d * 100.0, moral, i)
	if x.get("chef", false):
		diplo.chef.entrer(combat, front + d * 84.0, moral)
	combat.ordonner(combat.camp(0).map(func(h): return h["i"]), "aller", combat.sol.pres(front, 0), 0, false)
	# --- ceux d'en face, derrière leur mur
	var c := Vector2(float(s["vx"]), float(s["vy"]))
	var rng: RandomNumberGenerator = diplo._hasard(["plan", int(x["k"])])
	n = diplo.guerre.hommes(x, roundi(diplo.guerriers(v) * float(diplo.action(x["id"]).get("difficulte", 1.0))))
	s["n"] = n
	montres = mini(n, max_)
	var ronde := maxi(2, roundi(montres * float(conf()["patrouille"]))) if petite(x) else 0
	var ici := c + d * float(s["r"]) * 0.4
	var base := 64.0 + 12.0 * rng.randf() - (float(Campagne.conf()["surprise"]["moral"]) if x.get("surpris", false) else 0.0)
	var gens: Array = diplo.guerriers_de(v, montres, float(n) / montres, rng)
	for i in gens.size():
		var h: Dictionary = diplo._entrer_un(combat, 1, gens[i][0], ici, base + 8.0 * rng.randf(), i, "patrouille" if i >= gens.size() - ronde else "garde")
		h["fo"] = gens[i][1]
	if not petite(x):
		ChefDeGuerre.entrer_eux(combat, v, n, ici, base, "garde")
	if petite(x):
		_poster(gens.slice(0, mini(int(Donnees.combat["discretion"]["guetteurs"]), gens.size() - 1)), combat, c, d)
	for id in ["garde", "patrouille", "guet"]:
		combat.b["groupes"].append({"id": id, "fait": false, "x": ici.x, "y": ici.y, "hx": ici.x, "hy": ici.y, "t": 0.0})


## Les guetteurs, dehors, chacun sa ronde : d'un champ à l'autre et le long du mur. liste : ce qu'ils portent.
func _poster(liste: Array, combat: Combat, c: Vector2, d: Vector2) -> void:
	var champs: Array = a_bruler().filter(func(q): return q["champ"] and not combat.sol.dedans(q["p"])).map(func(q): return q["p"])
	champs.sort_custom(func(p, q): return p.distance_to(c + d * 300.0) < q.distance_to(c + d * 300.0))
	for i in liste.size():
		var pts := []
		for j in 2:
			var p: Vector2 = champs[(i + j) % champs.size()] if not champs.is_empty() else c + d.rotated((i * 2 + j) * 0.5 - 0.7) * 220.0
			var cote := c.direction_to(p).orthogonal() * (58.0 if (i + j) % 2 == 0 else -58.0)
			for q in [p + cote, p + c.direction_to(p) * 44.0, p - cote * 0.8]:
				var ou := combat.sol.pres(q, 0)          # la grille des nôtres : jamais derrière le mur
				if not combat.sol.dedans(ou):
					pts.append([ou.x, ou.y])
		if pts.is_empty():
			continue
		var h: Dictionary = combat.entrer(1, liste[i][0], Vector2(pts[0][0], pts[0][1]), 80.0, "guet")
		h["fo"] = "ouverte"
		h["ronde"] = pts
		h["ri"] = 0


## Ce qui brûle, chez eux : les champs, et les toits.
func a_bruler() -> Array:
	var res := []
	var liste: Array = _batiments(diplo.campagne())
	for i in liste.size():
		var o: Node2D = liste[i]
		var champ: bool = str(o.def["id"]) in conf()["champs"]
		if champ or conf()["toits"].any(func(p): return str(o.def["id"]).begins_with(p)):
			res.append({"k": i, "champ": champ, "p": o.position + (Vector2(0, -10) if champ else Vector2.ZERO)})
	return res


func bruler(k: int) -> void:
	var liste: Array = _batiments(diplo.campagne())
	if k < liste.size() and is_instance_valid(liste[k]):
		if not str(liste[k].def["id"]) in conf()["champs"]:
			detruire(k, "brulee")
			return
		liste[k].create_tween().tween_property(liste[k], "modulate", Donnees.couleur("brun_2").lerp(Color.WHITE, 0.15), 2.5)


## Un bâtiment s'écroule : il en reste une ruine, jusqu'à ce qu'ils rebâtissent.
func detruire(k: int, comment := "boue") -> void:
	var liste: Array = _batiments(diplo.campagne())
	if k >= liste.size() or not is_instance_valid(liste[k]) or liste[k].has_meta("ruine"):
		return
	var o: Node2D = liste[k]
	var s := Sprite2D.new()
	s.texture = Donnees.texture("sprites/perils/ruine_%s_%d.png" % [comment, int(conf()["ruines"].get(str(o.def["id"]), 1))])
	s.offset = Vector2(0, -s.texture.get_height() / 2.0)
	s.position = o.position
	s.modulate.a = 0.0
	o.set_meta("ruine", s)
	o.get_parent().add_child(s)
	o.tree_exiting.connect(s.queue_free)
	var t := o.create_tween()
	t.tween_property(o, "scale:y", 0.35, 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(o, "modulate:a", 0.0, 0.7)
	t.parallel().tween_property(s, "modulate:a", 1.0, 0.6)


# ------------------------------------------------------------------ le temps
## L'armée qu'on commande : la faim, la sape, la bataille. x["fait"] quand tout est fini.
func suivre(x: Dictionary, dt: float) -> void:
	if diplo.cite.perils.actif().has("dx"):          # la cité est attaquée : on ne mène qu'une bataille à la fois
		return
	eveiller(x)
	var s: Dictionary = x["scene"]
	s["t"] = float(s["t"]) + dt
	var champ: Node2D = diplo.troupe.bataille
	champ.preparer(s, float(s["t"]) > 10.0)
	if champ.combat == null:
		return
	var combat: Combat = champ.combat
	combat.jusqu_a(float(s["t"]) - 1.0)
	if s["issue"] != "":
		if float(s["t"]) >= float(s["fin"]) + float(conf()["fin_s"]):
			x["fait"] = true
			diplo.change.emit()
		return
	var b: Dictionary = s["bat"]
	if b["issue"] != "":
		trancher(x, str(b["issue"]))
	elif b.get("leve", false):
		if combat.camp(0).all(func(h): return combat._le_plus_proche(Combat.lieu(h), 1, 130.0).is_empty()) or float(s["t"]) > float(s["leve_t"]) + float(conf()["leve_s"]):
			trancher(x, "leve")
	elif petite(x):
		if float(s["t"]) > float(conf()["duree_s"]):
			lever()
	else:
		_assieger(x, s, combat, dt)


func _assieger(x: Dictionary, s: Dictionary, combat: Combat, dt: float) -> void:
	var b: Dictionary = s["bat"]
	var siege: Dictionary = x["siege"]
	var c: Dictionary = Campagne.conf()["siege"]
	if b["camp"].is_empty() and not b.get("sans_camp", false) and float(s["t"]) > float(conf()["camp_seul_s"]) and not combat.au_contact():
		b["sans_camp"] = true                          # personne n'a rien dit : ils campent là où ils sont
		combat.poser_le_camp(combat.sol.pres(Vector2(float(s["x"]), float(s["y"])) + Vector2(float(s["dx"]), float(s["dy"])) * 40.0, 0))
	if combat.campe():                                 # sans campement, pas de siège : ils passent où ils veulent
		diplo.guerre._assieger(x, diplo.voisin(x["v"]), dt / diplo._jour_s())
		if s["issue"] != "":
			return
	if x.get("sortie", false) and not b["sortie"]:
		b["sortie"] = true
	b["mur"] = float(siege["mur"])
	b["faim"] = float(siege["faim"])
	if float(siege["mur"]) <= 0.05 and not b.get("breche", false) and diplo.voisin(x["v"]).get("mur", false):
		b["breche"] = true
		_ouvrir_la_breche(s, combat)
	for h in b["hommes"]:
		if int(h["c"]) == 1:
			h["m"] = minf(float(h["m"]), maxf(30.0, 100.0 - float(siege["faim"]) * (float(c["faim_moral"]) + 25.0)))
		elif float(x["sac"]) <= 0.0 and not Etat.creatif:
			h["m"] = maxf(18.0, float(h["m"]) - float(Campagne.conf()["vivres"]["faim_jour"]) * dt / diplo._jour_s())


func _ouvrir_la_breche(s: Dictionary, combat: Combat) -> void:
	var b: Dictionary = s["bat"]
	var de := Vector2(float(b["camp"].get("x", s["x"])), float(b["camp"].get("y", s["y"])))
	for i in 2:
		var m := combat.sol.mur_pres_de(de, 900.0)
		if m.is_empty():
			return
		de = diplo.cite.carte.enceinte.centre_de(m["k"])
		combat.sol.percer(m)
	combat.dit.emit("breche", de)


## Ils ont mis le feu au campement : la moitié des vivres est perdue.
func perdre_le_camp() -> void:
	var x: Dictionary = diplo.campagne()
	x["sac"] = float(x.get("sac", 0.0)) * (1.0 - float(Donnees.combat["campement"]["vivres_brules"]))


## Tout le monde se retire : on rentre dès que personne ne nous talonne.
func lever() -> bool:
	var s := scene()
	if s.is_empty() or s["issue"] != "" or not s.has("bat") or s["bat"].get("leve", false) or diplo.troupe.bataille.combat == null:
		return false
	var combat: Combat = diplo.troupe.bataille.combat
	s["leve_t"] = s["t"]
	combat.ordonner(combat.camp(0).map(func(h): return h["i"]), "repli", Vector2(float(s["bat"]["venue"][0]), float(s["bat"]["venue"][1])))
	s["bat"]["leve"] = true
	return true


## issue : "gagne", "perdu", "leve" (on rentre) ou "rendu" (ils ont ouvert leurs portes).
func trancher(x: Dictionary, issue: String) -> void:
	var s: Dictionary = x["scene"]
	var b: Dictionary = s["bat"]
	s["issue"] = issue
	s["fin"] = float(s["t"])
	if b["issue"] == "":
		diplo.troupe.bataille.combat._finir("gagne" if issue != "perdu" else "perdu", 1 if issue != "perdu" else 0)
	var tombes := mini(int(x["n"]), roundi(diplo.troupe.bataille.combat.pertes(0)))
	if petite(x):
		s["texte"] = diplo.guerre.apres_l_escarmouche(x, int(b["brules"][0]), int(b["brules"][1]), tombes, diplo.troupe.bataille.combat.pertes(1))
		diplo.cite.prevenir(s["texte"])
	else:
		s["texte"] = diplo.solder(x, issue, tombes, diplo.troupe.bataille.combat.pertes(1))
	diplo.change.emit()
