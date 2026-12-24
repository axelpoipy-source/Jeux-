extends SceneTree
## Le pont qui s'adapte à la largeur de l'eau (Axel, 24/12) : il va seul d'une rive à l'autre, coûte tant
## par mètre, se monte à mesure qu'on y apporte de quoi, se passe à pied (nous, la tribu), se garde, se
## déplace et se déconstruit ; le mode créatif le pose d'un geste.
## Usage : godot --headless --path . -s tests/test_pont.gd

var p: Node
var echecs := 0
var Pont: GDScript          # chargés en cours de route : les autoloads ne sont pas prêts avant
var Creatif: GDScript


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_pont.json"
	root.get_node("Etat").effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_jouer()


func _images(n := 4) -> void:
	for i in n:
		await process_frame


## Attend que cond soit vraie, s secondes de jeu au plus.
func _attendre(cond: Callable, s: float) -> bool:
	var t := 0.0
	while t < s:
		if cond.call():
			return true
		await process_frame
		t += p.get_process_delta_time()
	return cond.call()


## Un point d'eau du type voulu où un pont se jette, de lmin à lmax unités de long.
func _passage(k: Node, type: int, lmin: float, lmax: float) -> Vector2:
	for r in range(2, 140):
		for a in 24:
			var q: Vector2 = (k.gen.depart + Vector2.from_angle(TAU * a / 24.0) * r * 24.0).round()
			if k.eau_a(q) != type:
				continue
			var t: Dictionary = Pont.franchir(k, q)
			if t.has("a"):
				var l: float = t["a"].distance_to(t["b"])
				if l >= lmin and l <= lmax:
					return q
	return Vector2.INF


func _aller(h: Node2D, q: Vector2) -> void:
	h.annuler()
	h.position = q
	p.monde.suivre(q, true)
	await _images(3)


func _jouer() -> void:
	await _images(3)
	Pont = load("res://scripts/pont.gd")
	Creatif = load("res://scripts/creatif.gd")
	var E = root.get_node("Etat")
	var T = root.get_node("Technologies")
	var D = root.get_node("Donnees")
	p.nouvelle_partie(7)
	await _images(8)
	p.hud.fermer_panneau()
	var k: Node = p.monde
	var h: Node2D = p.humain
	T.etats["pont_rondins"]["etat"] = "maitrisee"
	var r: Dictionary = p.camp.recette("construire_pont")
	verifier(r in p.camp.recettes(), "le pont est parmi les bâtiments")

	# --- il s'adapte : un passage étroit, un grand fleuve
	var etroit := _passage(k, 3, 30.0, 90.0)
	var large := _passage(k, 4, 110.0, 480.0)
	verifier(etroit != Vector2.INF and large != Vector2.INF, "un ruisseau et un grand fleuve à passer")
	var longueurs := []
	for q in [etroit, large]:
		await _aller(h, q)
		var t: Dictionary = Pont.franchir(k, q, h.position)
		var l: float = t["a"].distance_to(t["b"])
		var m: int = Pont.metres(l)
		var cout: Dictionary = Pont.recette(r, m)["cout"]
		longueurs.append(m)
		verifier(k.eau_a(t["a"]) == 0 and k.eau_a(t["b"]) == 0, "le pont de %d m a ses deux bouts au sec" % m)
		verifier(m == ceili(l / 16.0 - 0.01) and int(cout["bois"]) == 2 * m and int(cout["fibres"]) == m, "%d m : %d bois, %d fibres" % [m, cout["bois"], cout["fibres"]])
	verifier(longueurs[1] > longueurs[0], "plus l'eau est large, plus il est long")

	# --- le poser sur le fleuve, depuis la rive
	var t: Dictionary = Pont.franchir(k, large, h.position)
	var a: Vector2 = t["a"]
	var b: Vector2 = t["b"]
	var milieu := (a + b) / 2.0
	await _aller(h, a)
	verifier(not k.libre(milieu, 4.0, h), "sans pont, le fleuve arrête la marche")
	p.commencer_placement(r)
	verifier(p.placement["fantome"].get_script() == Pont, "le plan tenu est un pont")
	p.deplacer_placement(large)
	verifier(p.placement["ok"], "au-dessus du fleuve, il se tend (%s)" % p.placement["raison"])
	verifier(p.placement["metres"] == Pont.metres(a.distance_to(b)), "il annonce sa longueur")
	await _images(2)
	verifier(p.hud._placement_prix.visible, "la longueur et le prix se lisent à l'écran")
	p.valider_placement()
	await _images(2)
	var ch: Array = p.camp.chantiers()
	verifier(ch.size() == 1, "le chantier est posé")
	if ch.is_empty():
		print("ÉCHOUÉ")
		quit(1)
		return
	var o: Node = ch[0]
	h.annuler()
	var m: int = Pont.metres(a.distance_to(b))
	verifier(o.position.distance_to(h.position) < 12.0, "on le bâtit de notre rive")
	verifier(int(p.camp.manque(o)["bois"]) == 2 * m, "il demande le prix de ses %d m" % m)
	E.ajouter({"bois": 6, "fibres": 1})
	p.camp.avancer(o)
	verifier(p.camp.depose(o).get("bois", 0) == 3, "un geste pose un mètre et demi de rondins (%s)" % p.camp.depose(o))
	verifier(not k.libre(milieu, 4.0, h), "inachevé, il ne se passe pas")
	# la sauvegarde garde le chantier et sa longueur
	var garde: Dictionary = JSON.parse_string(JSON.stringify(o.vers_dict()))
	verifier(garde["chantier"]["pont"].size() == 4 and garde["chantier"]["recette"] == "construire_pont@%d" % m, "le chantier se garde avec sa longueur")
	for i in 200:
		E.ajouter({"bois": 2, "fibres": 1})
		if p.camp.avancer(o):
			break
	await _images(3)
	verifier(p.camp.chantiers().is_empty() and k.ponts.size() == 1, "fini, le pont est là")
	verifier(k.libre(milieu, 4.0, h) and k.sur_pont(milieu), "on peut marcher au milieu du fleuve")
	verifier(E.evenements_vus.has("pont_construit"), "le pont posé est signalé (savoir)")

	# --- on le passe, même en partant de travers ; la tribu suit
	var axe := (b - a).normalized()
	var but := Vector2.INF
	for d in [20.0, 30.0, 14.0, 40.0]:
		if k.libre(b + axe * d, 5.0, h) and k.eau_a(b + axe * d) == 0:
			but = b + axe * d
			break
	var cote := a
	for d in [50.0, 36.0, 24.0, 12.0]:
		for s in [1.0, -1.0]:
			var q: Vector2 = a - axe * 12.0 + axe.orthogonal() * d * s
			if cote == a and k.libre(q, 5.0, h) and k.eau_a(q) == 0:
				cote = q
	await _aller(h, cote)
	verifier(but != Vector2.INF, "de la place en face")
	h.aller_vers(but)
	var mouille := [false]
	await _attendre(func():
		mouille[0] = mouille[0] or h.get_node("DansLEau").profondeur > 3.0 or h.get_node("DansLEau").bateau != ""
		return is_nan(h.cible.x), 40.0)
	verifier(h.position.distance_to(but) < 6.0, "le meneur passe de l'autre côté par le pont (à %d)" % h.position.distance_to(but))
	verifier(not mouille[0], "sans patauger (au plus un pied au bord)")
	verifier(k.par_un_pont(cote, but).distance_to(a) < 1.0, "qui vient de l'autre rive est mené à l'entrée du pont")
	verifier(k.par_un_pont(a, but).distance_to(b) < 1.0 or k.par_un_pont(a, but) == but, "puis à sa sortie")

	# --- une route pavée de la cité le passe, et s'accroche à son bout
	if E.cite.get("quartiers") == null:
		E.cite["quartiers"] = []
	var routes: Node = k.cite.routes
	var trace_ := PackedVector2Array()
	for i in 21:
		trace_.append((a - axe * 30.0).lerp(b + axe * 14.0, i / 20.0))
	var plan: Dictionary = routes.preparer(trace_, [])
	verifier(plan["arret"] == "" and Array(plan["pts"]).any(func(q): return k.eau_bloque(q)), "une route pavée passe le pont")
	verifier(routes._accroche(a + axe.orthogonal() * 4.0).distance_to(a) < 1.0, "elle se raccorde au bout du pont")

	# --- sauvegarde : il reste ; une partie d'avant garde aussi ses ponts
	var d: Dictionary = JSON.parse_string(JSON.stringify(k.vers_dict()))
	verifier(d["places"].any(func(e): return e["id"] == "pont_rondins" and e["etat"]["pont"].size() == 4), "le pont est dans la sauvegarde")
	k.depuis_dict({"ponts": [[etroit.x - 40, etroit.y, etroit.x + 40, etroit.y]]})
	verifier(k.ponts.size() == 2 and k.sur_pont(etroit), "un pont d'une ancienne partie revient")
	for x in k.places.duplicate():
		if x.def["id"] == "pont_rondins" and x.position.distance_to(etroit) < 60.0:
			k.retirer_objet(x)
	verifier(k.ponts.size() == 1, "retiré, il n'est plus un passage")

	# --- jamais deux au même endroit ; on ne retire pas un pont sous les pieds de quelqu'un
	verifier(not p.camp.place_valide(r, large)["ok"], "pas de second pont sur le premier")
	var fini: Node = k.places.filter(func(x): return x.def["id"] == "pont_rondins")[0]
	verifier(p.camp.bati_sous(milieu) == fini, "on le touche en son milieu")
	h.position = milieu
	verifier(not p.camp.retirable(fini)["ok"], "on ne le défait pas sous les pieds de quelqu'un")
	h.position = a - axe * 40.0
	verifier(p.camp.retirable(fini)["ok"] and int(p.camp.rendu(fini)["bois"]) == m, "défait, il rend la moitié du bois de ses %d m (%s)" % [m, p.camp.rendu(fini)])
	p.camp.deconstruire(fini)
	await _images(2)
	verifier(k.ponts.is_empty() and not k.libre(milieu, 4.0, h), "déconstruit, l'eau barre de nouveau la route")

	# --- un chantier se déplace et change de longueur
	o = p.camp.poser_chantier(r, large)
	E.ajouter({"bois": 6})
	for i in 40:
		E.ajouter({"bois": 3})
		p.camp.avancer(o)
	var pose := int(p.camp.depose(o)["bois"])
	await _aller(h, etroit)
	var neuf: Node = p.camp.deplacer_chantier(o, etroit)
	verifier(neuf != null and int(p.camp.depose(neuf)["bois"]) == mini(pose, 2 * longueurs[0]), "déplacé sur le ruisseau, il ne garde que le bois qu'il lui faut (%d, puis %d)" % [pose, p.camp.depose(neuf)["bois"] if neuf else -1])
	if neuf:
		p.camp.demonter(neuf)

	# --- mode créatif : posé d'un geste
	E.creatif = true
	Creatif.poser(p, Creatif.a_poser(["pont_rondins"]), etroit)
	verifier(k.ponts.size() == 1, "en créatif, il se pose fini")
	E.creatif = false
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ")
	quit(echecs)
