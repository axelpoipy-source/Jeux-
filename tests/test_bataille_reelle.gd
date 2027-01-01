extends SceneTree
## La bataille en temps réel devant la cité (data/combat.json, demande d'Axel du 25/12).
## Usage : godot --headless --path . -s tests/test_bataille_reelle.gd

const PAS := 1.0 / 360.0
const Aide := preload("res://tests/aide_cite.gd")


## Un terrain de papier : un rempart carré de 240 de côté, qu'une rivière traverse du nord au sud (eau : 0 rien, 1 à gué, 2 profonde).
class Papier extends Node:
	var enceinte: Node = self
	var fosses: Node = self
	var eau := 0
	var murs := {}

	func eau_a(p: Vector2) -> int:
		return eau if absf(p.x - 12.0) < 14.0 else 0

	func eau_bloque(p: Vector2) -> bool:
		return eau_a(p) == 2

	func bloque(p: Vector2, _r: float, _qui: Node = null, _portes := false) -> bool:
		return eau_a(p) == 0 and absf(maxf(absf(p.x), absf(p.y)) - 120.0) < 12.0

	func libre(p: Vector2, _r: float) -> bool:
		return not eau_bloque(p)

	func roche_bloque(_p: Vector2) -> bool:
		return false

	func sur_pont(_p: Vector2) -> bool:
		return false

	func piege(_p: Vector2) -> String:
		return ""

	func enclos_de(_p: Vector2, _defense := false) -> Dictionary:
		return {}

var _partie: Node
var _ok := true


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_combat_reel_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred()


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func images(n: int) -> void:
	for i in n:
		await process_frame


func _jouer() -> void:
	await images(5)
	var etat := root.get_node("Etat")
	var tech := root.get_node("Technologies")
	root.get_node("Etat").version_neuve = 5      # ce test suit les lieux d'un monde précis (rempart, champs, fossés)
	await _partie.nouvelle_partie(7)
	await images(5)
	for id in ["agriculture", "poterie", "bronze", "lance_bronze", "armee", "traites"]:
		tech.etats[id]["etat"] = "maitrisee"
	var cite: Node = _partie.monde.cite
	etat.gestion_tribu = true
	etat.temps_jeu = 360.0 * 60.0
	_partie.monde.placer_objet("feu_tribu", (_partie.humain.position + Vector2(40, 0)).round())
	_partie.monde.vivant._eveiller(0.0)
	cite.set_process(false)
	cite.fonder()
	Aide.tracer(cite, "maisons", Aide.site(cite, "maisons", Vector2(330, 190), [100, 900]))
	for l in cite.lots():
		l["r"] = cite._mieux(l)
		cite._indexer(l)
	cite._apres_changement(-1)
	etat.cite["population"] = 240.0
	etat.cite["vivres"] = 1400.0
	_partie.monde.placer_objet("caserne", (cite.centre() + Vector2(0, 150)).round())
	cite.fixer("soldat", 24)
	cite._memo.clear()
	Aide.tracer(cite, "champs", Aide.site(cite, "champs", Vector2(330, 190), [100, 900]))
	for l in cite.lots():
		if l["r"] == "":
			l["r"] = cite._mieux(l)
			cite._indexer(l)
	cite._apres_changement(-1)
	var d: Node = cite.diplomatie
	var e: Dictionary = d.etat()
	e["initiative"] = 1.0e6
	e["soldats"] = 24.0
	etat.reserve.merge({"lance_bronze": 12, "epee_bronze": 6, "arc": 6, "bouclier": 18}, true)
	var cle := ""
	while cle == "":
		e["messager"] = 0.0
		d.compter(PAS)
		for x in d.voisins():
			if cle == "" and load("res://tests/aide_caravanes.gd").ouvrir_la_route(_partie, x) >= 0:
				cle = x
	e["messager"] = 1.0e6
	d.voisin(cle).merge({"guerre": true, "relation": -60.0, "treve": 0.0, "perdus": 0.0, "guerriers_max": 60, "arme": 1.5, "temperament": "fier"}, true)
	d.armee.accorder()
	d.armee.equiper(0, "tout", "mieux")
	root.size = Vector2i(1920, 1080)
	await images(3)
	var hud: Node = _partie.hud
	var perils: Node = cite.perils
	perils.commencer("attaque")
	var a: Dictionary = perils.actif()
	a["n"] = 30
	perils.ordonner("milice")
	while d.troupe.bataille.combat == null and float(a["t"]) < 40.0:       # le terrain se relève peu à peu
		perils.compter(PAS)
		await process_frame
	_du_front(d, a)
	_le_nombre(d.troupe.bataille.combat)
	_les_gues()
	hud.commandement.ouvrir()
	await images(12)
	await _ordres(hud, d, a, perils)
	await _bataille(d, a, perils)
	_abri_et_feux(cite)
	_terrain_et_chef(cite)
	_defenses(cite, d)
	await _cavalerie(cite, d)
	await _palissade(d, perils)
	quit(0 if _ok else 1)


func vivre(perils: Node, s: float) -> void:
	for i in ceili(s):
		perils.compter(PAS)


func clic(hud: Node, monde_p: Vector2, bouton: int, appui: bool, doigt := false) -> void:
	var e := InputEventMouseButton.new()
	e.device = InputEvent.DEVICE_ID_EMULATION if doigt else 0
	e.button_index = bouton
	e.pressed = appui
	e.position = _partie.monde.get_canvas_transform() * monde_p
	hud._unhandled_input(e)


func glisser(hud: Node, monde_p: Vector2, doigt := false) -> void:
	var m := InputEventMouseMotion.new()
	m.device = InputEvent.DEVICE_ID_EMULATION if doigt else 0
	m.position = _partie.monde.get_canvas_transform() * monde_p
	hud._unhandled_input(m)


func milieu(gens: Array) -> Vector2:
	return gens.reduce(func(s, h): return s + Vector2(h["x"], h["y"]), Vector2.ZERO) / gens.size()


## Choisir et envoyer, à la souris puis au doigt, avant que l'ennemi soit là.
func _ordres(hud: Node, d: Node, a: Dictionary, perils: Node) -> void:
	var champ: Node = d.troupe.bataille
	var com: Control = hud.commandement
	verifier(com.actif and com.visible and _partie.vue_haute, "« Commander » ouvre la vue d'en haut et sa barre")
	verifier(champ.en_cours() and champ.combat.camp(0).size() >= 24, "les nôtres se rangent dès l'annonce : %d hommes" % champ.combat.camp(0).size())
	var ecran: Vector2 = hud._taille_ecran()
	verifier(com._barre.size.x <= ecran.x, "la barre tient sur l'écran (%s sur %s)" % [str(com._barre.size), str(ecran)])
	var gens: Array = champ.combat.camp(0)
	var cadre := Rect2(milieu(gens), Vector2.ZERO)
	for h in gens:
		cadre = cadre.expand(Vector2(h["x"], h["y"]))
	cadre = cadre.grow(20.0)
	clic(hud, cadre.position, MOUSE_BUTTON_LEFT, true)
	glisser(hud, cadre.get_center())
	glisser(hud, cadre.end)
	clic(hud, cadre.end, MOUSE_BUTTON_LEFT, false)
	verifier(champ.choisis.size() == gens.size(), "encadrer choisit les hommes entourés (%d)" % champ.choisis.size())
	champ.choisis.clear()
	com.choisir_sorte("epee")
	var epees: Array = gens.filter(func(h): return h["ty"] == "epee")
	verifier(champ.choisis.size() == epees.size() and not epees.is_empty(), "la case d'une sorte la choisit toute")
	var but: Vector2 = champ.sol.pres(milieu(epees) + Vector2(110, 0), 0)
	clic(hud, but, MOUSE_BUTTON_RIGHT, true)
	clic(hud, but, MOUSE_BUTTON_RIGHT, false)
	verifier(epees.all(func(h): return h["q"] == "aller"), "un clic droit les envoie")
	vivre(perils, 14)
	verifier(milieu(epees).distance_to(but) < 45.0, "ils y sont, en formation (à %.0f)" % milieu(epees).distance_to(but))
	com._former("coin")
	verifier(epees.all(func(h): return h["fo"] == "coin"), "on change leur formation")
	# au doigt : toucher une troupe, puis l'endroit ; glisser ne donne pas d'ordre, il promène la vue
	champ.choisis.clear()
	vivre(perils, 8)
	var e: Dictionary = epees[0]
	var la := Vector2(e["x"], e["y"] - 12.0)
	clic(hud, la, MOUSE_BUTTON_LEFT, true, true)
	clic(hud, la, MOUSE_BUTTON_LEFT, false, true)
	verifier(champ.choisis.size() >= epees.size() - 2 and champ.choisis.has(int(e["i"])), "toucher un homme choisit sa troupe (%d)" % champ.choisis.size())
	var ailleurs: Vector2 = champ.sol.pres(but + Vector2(0, 90), 0)
	clic(hud, ailleurs, MOUSE_BUTTON_LEFT, true, true)
	clic(hud, ailleurs, MOUSE_BUTTON_LEFT, false, true)
	verifier(e["q"] == "aller" and Vector2(e["ox"], e["oy"]).distance_to(ailleurs) < 70.0, "toucher le sol l'y envoie")
	var regard: Vector2 = _partie.monde.regard
	var avant := [e["ox"], e["oy"]]
	clic(hud, ailleurs, MOUSE_BUTTON_LEFT, true, true)
	glisser(hud, ailleurs + Vector2(60, 0), true)
	glisser(hud, ailleurs + Vector2(120, 0), true)
	clic(hud, ailleurs + Vector2(120, 0), MOUSE_BUTTON_LEFT, false, true)
	verifier(_partie.monde.regard.distance_to(regard) > 20.0 and [e["ox"], e["oy"]] == avant, "glisser le doigt promène la vue, sans ordre")
	# la barre tient aussi au doigt, sur un téléphone
	root.size = Vector2i(1600, 720)
	hud._barre_tactile = true
	com._signature = ""
	com._remplir(champ)
	await images(8)
	ecran = hud._taille_ecran()
	verifier(com._barre.size.x <= ecran.x and com._du_chef.visible and com._du_chef.position.y >= 0.0 and com._pouvoirs.size() == 2, "et sur un téléphone (%s sur %s)" % [str(com._barre.size), str(ecran)])


## L'ennemi arrive : on s'accroche, on se débande, on se rallie, et l'issue compte.
## Personne ne reste planté devant une caserne d'où l'on ne peut pas venir (une ville dépasse le champ de bataille).
func _du_front(d: Node, a: Dictionary) -> void:
	var c: RefCounted = d.troupe.bataille.combat
	var front: Vector2 = c.sol.pres(Vector2(a["x"], a["y"]), 0)
	verifier(c.camp(0).all(func(h): return c.sol.bout(Vector2(h["x"], h["y"]), front, 0).distance_to(front) < 20.0), "chacun des nôtres peut aller au front")
	var loin: Vector2 = c.sol.cadre.get_center() + c.sol.cadre.size * 0.7
	var ici: Vector2 = c.sol.d_ou_venir(loin, front, 0)
	verifier(c.sol.passe(ici, 0) and c.sol.bout(ici, front, 0).distance_to(front) < 20.0, "une caserne hors du champ de bataille envoie ses hommes par le bord")


## Une troupe de deux cents hommes ne vaut pas une troupe de quarante : chaque figure pèse ce qu'elle représente.
func _le_nombre(c: RefCounted) -> void:
	var h: Dictionary = c.camp(0)[0].duplicate()
	var e := h.duplicate()
	var forces := []
	for n in [1.0, 5.0]:
		e["p"] = n
		var s := 0.0
		for i in 60:
			s += c._force(h, e)
		forces.append(s / 60.0)
	verifier(forces[1] < forces[0] * 0.6, "contre cinq fois plus d'hommes, on frappe bien moins fort (%.2f, %.2f)" % forces)
	var x: Dictionary = c.camp(0).filter(func(q): return q["ty"] in c.SOLDATS)[0]      # les coups reçus se comptent aussi (27/12)
	var garde := [x["v"], x["p"]]
	x["p"] = 7.0
	x["v"] = 1.0
	var frais: float = c.pertes(0)
	x["v"] = 0.2
	verifier(c.pertes(0) > frais + 1.0, "ceux qui tiennent debout, blessés, comptent dans les pertes (%.1f, %.1f)" % [frais, c.pertes(0)])
	x["v"] = garde[0]
	x["p"] = garde[1]


## Une rivière à gué passe sous un rempart : il entoure quand même la place, et c'est par là qu'on entre.
func _les_gues() -> void:
	var pieux := []
	for i in 21:
		for q in [Vector2(-120, i * 12 - 120), Vector2(120, i * 12 - 120), Vector2(i * 12 - 120, -120), Vector2(i * 12 - 120, 120)]:
			pieux.append(q)
	var vus := []
	for eau in 3:
		var carte := Papier.new()
		carte.eau = eau
		var sol: RefCounted = load("res://scripts/sol_combat.gd").new(carte, Vector2(0, 400), 700.0)
		sol.chez = 1
		sol.finir()
		sol.entourer(Vector2(-40, 0), pieux)
		vus.append([sol.dedans(Vector2(-60, 60)), sol.dedans(Vector2(-200, 0)), sol.perce, sol.gue_ouvert.y > 0.0 and sol.gue_ouvert != Vector2.INF])
		carte.free()
	verifier(vus[0] == [true, false, false, false], "un rempart entier ferme la place %s" % [vus[0]])
	verifier(vus[1] == [true, false, true, true], "percé par un gué, il l'entoure et l'on entre par ce gué, du côté d'où l'on vient %s" % [vus[1]])
	verifier(vus[2] == [true, false, false, false], "une eau profonde le ferme %s" % [vus[2]])


func _bataille(d: Node, a: Dictionary, perils: Node) -> void:
	var champ: Node = d.troupe.bataille
	var combat: RefCounted = champ.combat
	while not combat.b["venus"] and float(a["t"]) < 300.0:
		perils.compter(PAS)
	vivre(perils, 1)
	var eux: Array = combat.camp(1)
	verifier(eux.size() == mini(30, int(Donnees_combat()["montres"])) + 1 and not combat.chef(1).is_empty(), "l'ennemi entre, son chef avec lui : %d hommes" % eux.size())
	verifier(["gros", "raid"].all(func(g): return eux.any(func(h): return h["g"] == g)), "un gros et des pillards")
	var nous: Array = combat.camp(0)
	var ids: Array = nous.map(func(h): return int(h["i"]))
	verifier(d.diriger("cite", ",".join(ids.map(func(i): return str(i))), "attaquer:%d" % eux[0]["i"]) and nous.all(func(h): return h["e"] == eux[0]["i"]), "on désigne l'ennemi à attaquer")
	verifier(d.diriger("cite", ",".join(ids.map(func(i): return str(i))), "tenir") and nous.all(func(h): return h["q"] == "tenir"), "ou l'on tient sa place")
	verifier(not d.diriger("cite", "%d" % eux[0]["i"], "tenir") or eux[0]["q"] != "tenir", "on ne commande pas les hommes d'en face")
	# la partie se garde et se reprend en pleine bataille
	var garde: Dictionary = JSON.parse_string(JSON.stringify(combat.b))
	var repris: RefCounted = combat.get_script().new(garde, champ.sol)
	repris.jusqu_a(float(garde["t"]) + 5.0)
	verifier(repris.camp(1).size() > 0 and absf(float(repris.b["t"]) - float(combat.b["t"]) - 5.0) < 0.2, "une bataille gardée reprend où elle en était")
	# des hommes qui n'en peuvent plus se sauvent, puis reviennent
	var h: Dictionary = nous[0]
	combat._moral(h, -100.0)
	verifier(h["fuit"], "sans moral, il s'enfuit")
	h["m"] = 90.0
	h["x"] = h["ox"]
	h["y"] = h["oy"]
	combat._fuir(h, combat.vif(int(h["i"])), Vector2(h["x"], h["y"]), float(combat.b["t"]))
	verifier(not h["fuit"], "à l'abri et calmé, il revient")
	d.diriger("cite", ",".join(ids.map(func(i): return str(i))), "charger")
	var fini := 0
	while a["issue"] == "" and fini < 400:
		perils.compter(PAS)
		fini += 1
	var b: Dictionary = a["bat"]
	verifier(a["issue"] in ["gagne", "perdu"] and float(b["choc"]) >= 0.0, "elle finit : %s en %d s, tombés %s" % [a["issue"], fini, str(b["tombes"])])
	verifier(float(b["tombes"][0]) + float(b["tombes"][1]) > 5.0 and fini > 12, "on s'est vraiment battu")
	verifier(root.get_node("Etat").cite["population"] > 150.0, "la cité reste debout")
	perils._finir("")


## Ce que les pillards atteignent brûle, pas ce qu'on garde ; une palissade tient puis cède.
func _abri_et_feux(cite: Node) -> void:
	var Combat_: GDScript = load("res://scripts/combat.gd")
	var Sol: GDScript = load("res://scripts/sol_combat.gd")
	var front: Vector2 = cite.centre() + Vector2(0, 150)
	var sol: RefCounted = Sol.new(cite.carte, front, 420.0)
	sol.finir()
	for garde in [false, true]:
		var b: Dictionary = Combat_.nouveau(5)
		b.merge({"venus": true, "entree": 0.0, "abris": [[front.x, front.y], [front.x + 300.0, front.y]], "brules_max": [2, 2]}, true)
		var c: RefCounted = Combat_.new(b, sol)
		var champ: Vector2 = sol.pres(front, 1)
		var brules := []
		c.cibles = func(): return [{"k": 77, "champ": true, "p": champ}]
		c.bruler = func(k): brules.append(k)
		var depart: Vector2 = sol.pres(front + Vector2(200, 40), 1)
		b["groupes"].append({"id": "raid", "fait": true, "x": depart.x, "y": depart.y, "ax": 1.0, "ay": 0.0, "cote": 1.0, "t": 0.0})
		for i in 4:
			c.entrer(1, {"ty": "lance", "f": 1.0, "b": false}, depart + Vector2(i * 12.0, 0), 70.0, "raid")
		for i in 12 if garde else 1:
			c.entrer(0, {"ty": "lance", "f": 1.5, "b": true}, (champ if garde else sol.pres(front + Vector2(-380, 0), 0)) + Vector2(i % 4 * 14.0, i / 4 * 14.0), 80.0)
			c.homme(int(b["suivant"]) - 1)["q"] = "tenir" if not garde else ""
		c.jusqu_a(45.0)
		verifier(brules.has(77) != garde, "des pillards %s" % ("arrêtés ne brûlent rien" if garde else "que personne n'arrête brûlent le champ"))


## Le terrain compte et le chef mène (Axel, 26/12) : on se cache dans les bois, on tire plus loin d'une butte, on peine
## dans l'eau ; le cri et l'étendard rendent courage, et la chute du chef en coûte.
func _terrain_et_chef(cite: Node) -> void:
	var Combat_: GDScript = load("res://scripts/combat.gd")
	var sol: RefCounted = load("res://scripts/sol_combat.gd").new(cite.carte, cite.centre() + Vector2(0, 150), 420.0)
	sol.finir()
	var ici: Vector2 = sol.pres(cite.centre() + Vector2(0, 150), 0)
	var neuf := func() -> RefCounted:
		var b: Dictionary = Combat_.nouveau(9)
		b.merge({"venus": true, "entree": 0.0, "abris": [[ici.x, ici.y + 300.0], [ici.x, ici.y - 300.0]]}, true)
		return Combat_.new(b, sol)
	var t: Dictionary = Donnees_combat()["terrain"]
	# les bois
	sol._bois.resize(sol.taille.x * sol.taille.y)
	sol._bois.fill(0)
	for y in range(-3, 4):
		for x in range(-3, 4):
			var k: Vector2i = sol.case_de(ici) + Vector2i(x, y)
			sol._bois[k.y * sol.taille.x + k.x] = 5
	var c: RefCounted = neuf.call()
	for i in 4:
		c.entrer(0, {"ty": "lance", "f": 1.0, "b": true}, ici + Vector2(i * 10.0, 0), 80.0)
	var loin: Dictionary = c.entrer(1, {"ty": "lance", "f": 1.0, "b": false}, sol.pres(ici + Vector2(260, 0), 1), 80.0)
	c.b["commande"] = true
	c._t_arbres = 1.0e6                 # notre bois d'essai, pas celui de la carte
	c.ordonner([loin["i"]], "tenir", Vector2.INF, 0, false)
	c.jusqu_a(5.0)
	verifier(c.camp(0).all(func(h): return c.tapi(h)) and c._le_plus_proche(Vector2(loin["x"], loin["y"]), 0, 900.0, true).is_empty(), "immobiles sous les arbres, on ne les voit pas")
	var dit := []
	c.dit.connect(func(quoi, _p): dit.append(quoi))
	var pres_: Vector2 = sol.pres(ici + Vector2(66, 0), 1)
	loin["x"] = pres_.x
	loin["y"] = pres_.y
	c.jusqu_a(20.0)
	verifier(dit.has("embuscade"), "et ils surgissent : une embuscade")
	sol._bois.fill(0)
	# une butte
	sol.tertres = [Vector2(ici)]
	verifier(sol.hauteur(ici) == 1.0 and sol.hauteur(ici + Vector2(t["tertre"]["rayon"][0], 0)) < 0.05 and sol.lieu(ici) == "tertre", "une butte se monte")
	c = neuf.call()
	sol.tertres = [Vector2(ici)]
	var arc: Dictionary = c.entrer(0, {"ty": "arc", "f": 1.0, "b": false}, ici, 80.0)
	c.entrer(1, {"ty": "lance", "f": 1.0, "b": false}, sol.pres(ici + Vector2(0, -400), 1), 80.0)
	c.jusqu_a(1.0)
	verifier(c.portee_de(arc, c.vif(int(arc["i"]))) > float(Combat_.type("arc")["portee"]) * 1.2, "d'en haut, on tire plus loin")
	sol.tertres = []
	# le chef
	c = neuf.call()
	var chef: Dictionary = c.entrer_le_chef(0, {"f": 1.0, "b": true}, ici, 80.0, {"nom": "Essai"})
	for i in 6:
		c.entrer(0, {"ty": "lance", "f": 1.0, "b": true}, ici + Vector2(20 + i * 10.0, 0), 50.0)
	c.entrer(1, {"ty": "lance", "f": 1.0, "b": false}, sol.pres(ici + Vector2(0, -400), 1), 80.0)
	c.b["commande"] = true
	c.jusqu_a(2.0)
	var h: Dictionary = c.camp(0)[2]
	var m := float(h["m"])
	verifier(c.vif(int(h["i"]))["aura"] and c.user_du_pouvoir(0, "cri") and float(h["m"]) > m + 10.0, "son cri rend courage")
	verifier(not c.user_du_pouvoir(0, "cri") and c.attente(0, "cri") > 60.0, "il faut attendre avant de recommencer")
	c._moral(h, -200.0)
	verifier(h["fuit"] and c.user_du_pouvoir(0, "rallier") and not h["fuit"], "à l'étendard, les fuyards reviennent")
	var avant := float(c.camp(0)[3]["m"])
	c._oter(chef)
	c._chef_tombe(chef)
	verifier(c.b["chef_tombe"][0] and float(c.camp(0)[2]["m"]) < avant and not c.user_du_pouvoir(0, "cri"), "lui tombé, les siens perdent courage")


## Ce qu'on a creusé et dressé devant la cité (idée 5, 26/12) : le fossé ralentit l'assaillant, les pieux le blessent, les
## tours tirent ; les nôtres n'en souffrent pas.
func _defenses(cite: Node, d: Node) -> void:
	var Combat_: GDScript = load("res://scripts/combat.gd")
	var En: GDScript = load("res://scripts/enceinte.gd")
	var carte: Node = cite.carte
	var sol: RefCounted = load("res://scripts/sol_combat.gd").new(carte, cite.centre() + Vector2(0, 150), 420.0)
	sol.finir()
	var ici: Vector2 = sol.pres(cite.centre() + Vector2(0, 150), 0)
	for ou in 200:                                  # une allée dégagée de trois cents pas
		var q: Vector2 = cite.centre() + Vector2.from_angle(ou * 2.4) * (60.0 + ou * 1.4)
		if sol.droit(q - Vector2(150, 0), q + Vector2(150, 0), 1, true) and sol.droit(q - Vector2(150, 0), q + Vector2(150, 0), 0, true):
			ici = q
			break
	var neuf := func() -> RefCounted:
		var b: Dictionary = Combat_.nouveau(9)
		b.merge({"venus": true, "entree": 0.0, "commande": true, "abris": [[ici.x, ici.y + 300.0], [ici.x, ici.y - 300.0]]}, true)
		var c: RefCounted = Combat_.new(b, sol)
		for camp in 2:                              # personne n'est seul : la bataille n'est pas finie
			c.ordonner([c.entrer(camp, {"ty": "lance", "f": 1.0, "b": false}, sol.pres(ici + Vector2(0, 330 if camp == 0 else -330), camp), 90.0)["i"]], "tenir", Vector2.INF, 0, false)
		return c
	var course := func(camp: int, ty := "lance", dure := 6.0) -> Dictionary:    # il traverse, et l'on regarde où il en est
		var c: RefCounted = neuf.call()
		var h: Dictionary = c.entrer(camp, {"ty": ty, "f": 1.0, "b": false}, ici - Vector2(140, 0), 90.0)
		c.ordonner([h["i"]], "aller", ici + Vector2(140, 0), 0, false)
		for i in int(dure * 2.0):
			c.jusqu_a(i * 0.5 + 0.5)
			h["mouille"] = h.get("mouille", false) or carte.fosses.piege(Vector2(h["x"], h["y"])) != ""
		return h
	var libre: Dictionary = course.call(1)
	var case: Vector2i = En.case_de(ici - Vector2(40, 0))
	var barrer := func(id: String) -> Array:
		var res := []
		for y in range(-12, 13):
			if carte.eau_a(En.centre_de(case + Vector2i(0, y))) == 0:
				res.append(carte.placer_objet(id, En.centre_de(case + Vector2i(0, y))))
		carte.fosses.a_jour()
		sol.relever(sol.taille.x * sol.taille.y)
		return res
	var trou: Array = barrer.call("fosse_defense")
	verifier(carte.fosses.murs.size() == trou.size() and carte.fosses.piege(En.centre_de(case)) == "fosse", "le fossé est creusé")
	verifier(carte.enceinte.murs.values().all(func(e): return e["famille"] != "fosse_defense") and carte.libre(En.centre_de(case), 4.0), "en temps de paix, il n'arrête personne")
	var eux: Dictionary = course.call(1)
	var nous: Dictionary = course.call(0)
	verifier(float(eux["x"]) < float(libre["x"]) - 12.0, "l'assaillant y perd du temps (%d au lieu de %d)" % [int(eux["x"] - ici.x), int(libre["x"] - ici.x)])
	verifier(absf(float(nous["x"]) - float(libre["x"])) < 4.0, "les nôtres ont leurs planches")
	_les_montures(course, ici, "fossé")
	verifier(d.defenses() > 0.0, "et la cité se sait plus forte")
	for o in trou:
		carte.retirer_objet(o)
	var pieux: Array = barrer.call("pieux_croises")
	eux = course.call(1)
	nous = course.call(0)
	verifier(float(eux["v"]) < 0.85 and float(nous["v"]) == 1.0, "les pieux blessent l'assaillant, pas les nôtres")
	_les_montures(course, ici, "pieux")
	carte.retirer_objet(pieux[pieux.size() / 2])      # un passage : elles le trouvent
	carte.retirer_objet(pieux[pieux.size() / 2 + 1])
	carte.retirer_objet(pieux[pieux.size() / 2 - 1])
	pieux = pieux.filter(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion())
	carte.fosses.a_jour()
	sol.relever(sol.taille.x * sol.taille.y)
	for camp in 2:
		var h: Dictionary = course.call(camp, "cavalier", 16.0)
		verifier(float(h["x"]) > ici.x + 100.0 and not h["mouille"], "un cavalier (camp %d) passe par le trou laissé (%d)" % [camp, int(h["x"] - ici.x)])
	for o in pieux:
		carte.retirer_objet(o)
	carte.fosses.a_jour()
	# la tour
	var tour: Node = carte.placer_objet("tour_guet", (cite.centre() + Vector2(90, 40)).round())
	verifier(tour in d.tours(), "une tour se compte dans la défense")
	var c: RefCounted = neuf.call()
	c.b["tours"] = [{"x": ici.x, "y": ici.y, "portee": 215.0, "haut": 52.0, "pret": 0.0}]
	var traits := []
	c.tir_de.connect(func(_de, _sur, _porte): traits.append(1))
	var cible: Dictionary = c.entrer(1, {"ty": "lance", "f": 1.0, "b": false}, ici + Vector2(120, 0), 90.0)
	c.ordonner([cible["i"]], "tenir", Vector2.INF, 0, false)
	c.jusqu_a(20.0)
	verifier(traits.size() >= 5 and (float(cible["v"]) < 1.0 or c.homme(int(cible["i"])).is_empty()), "ses archers tirent sur qui approche (%d flèches)" % traits.size())
	carte.retirer_objet(tour)


## Un fossé ou des pieux arrêtent toute monture, la nôtre comme la leur (Axel, 27/12).
func _les_montures(course: Callable, ici: Vector2, quoi: String) -> void:
	for ty in ["cavalier", "char"]:
		for camp in 2:
			var h: Dictionary = course.call(camp, ty)
			verifier(float(h["x"]) < ici.x - 40.0 and not h["mouille"], "%s : un %s (camp %d) reste devant (%d)" % [quoi, ty, camp, int(h["x"] - ici.x)])


## Chars et cavaliers (idée 4, 26/12) : rapides, ils enfoncent les archers et se brisent sur des lances qui attendent.
func _cavalerie(cite: Node, d: Node) -> void:
	var Combat_: GDScript = load("res://scripts/combat.gd")
	var tech := root.get_node("Technologies")
	var etat := root.get_node("Etat")
	var sol: RefCounted = load("res://scripts/sol_combat.gd").new(cite.carte, cite.centre() + Vector2(0, 150), 420.0)
	sol.finir()
	var ici: Vector2 = sol.pres(cite.centre() + Vector2(0, 150), 0)
	for ou in 300:
		var q: Vector2 = cite.centre() + Vector2.from_angle(ou * 2.4) * (60.0 + ou * 1.4)
		if [-40, 0, 40].all(func(y): return sol.droit(q + Vector2(-150, y), q + Vector2(150, y), 0, true) and sol.lieu(q + Vector2(0, y)) == ""):
			ici = q
			break
	var melee := func(eux: String, nous: String, ordre: String, graine: int, n := [6, 6]) -> Array:      # [combien restent chez nous, chez eux]
		var b: Dictionary = Combat_.nouveau(graine)
		b.merge({"venus": true, "entree": 0.0, "commande": true, "abris": [[ici.x + 380.0, ici.y], [ici.x - 380.0, ici.y]]}, true)
		var c: RefCounted = Combat_.new(b, sol)
		var l := [[], []]
		for camp in 2:
			for i in n[camp]:
				l[camp].append(c.entrer(camp, {"ty": [nous, eux][camp], "f": 1.0, "b": false}, ici + Vector2(120 if camp == 0 else -140, (i - 2.5) * 22.0), 80.0)["i"])
		c.ordonner(l[1], "charger", Vector2.INF, 0, false)
		c.ordonner(l[0], ordre, ici + Vector2(120, 0), 0, false)
		c.jusqu_a(45.0)
		return [c.camp(0).size(), c.camp(1).size()]
	var bilan := {}
	for x in [["cavalier", "arc"], ["cavalier", "lance"], ["cavalier", "epee"], ["char", "arc"], ["char", "epee"], ["char", "lance", [12, 6]]]:
		var s := [0, 0]
		for g in 6:
			var r: Array = melee.call(x[0], x[1], "tenir", 40 + g, x[2] if x.size() > 2 else [6, 6])
			s = [s[0] + r[0], s[1] + r[1]]
		bilan["%s/%s" % [x[0], x[1]]] = s
	verifier(bilan["char/lance"][0] > bilan["char/lance"][1] * 1.3, "deux lances par char, et ils ne passent pas")
	print("restent (nous à pied, eux montés), sur 36 : ", bilan)
	verifier(bilan["cavalier/arc"][1] > bilan["cavalier/arc"][0] * 2, "des cavaliers balaient des archers seuls")
	verifier(bilan["cavalier/lance"][0] > bilan["cavalier/lance"][1], "mais des lances qui les attendent les arrêtent")
	verifier(bilan["char/arc"][1] > bilan["char/arc"][0], "des chars aussi l'emportent sur des archers")
	verifier(bilan["cavalier/lance"][1] <= bilan["cavalier/epee"][1], "l'épée les arrête moins bien que la lance")
	# les nôtres : une monture se prend à l'entrepôt et fait d'un soldat un cavalier
	var A: GDScript = load("res://scripts/armee.gd")
	for id in ["roue", "char_guerre", "cavalerie"]:
		tech.etats[id]["etat"] = "maitrisee"
	d.etat()["soldats"] = 24.0
	d.armee.accorder()
	etat.reserve.merge({"cheval_selle": 3, "char_guerre": 2}, true)
	d.armee.equiper(0, "monture", "mieux")
	var sortes := {}
	for h in d.armee.tenues(24):
		sortes[A.sorte(h)] = int(sortes.get(A.sorte(h), 0)) + 1
	verifier(int(sortes.get("cavalier", 0)) == 3 and int(sortes.get("char", 0)) == 2, "trois chevaux et deux chars : %s" % [sortes])
	verifier(int(A.gens(d.armee.unites()).get("cavalier", {"n": 0})["n"]) == 3, "la bataille au loin les compte aussi")
	verifier(int(etat.reserve.get("cheval_selle", 0)) == 0, "ils ont quitté l'entrepôt")
	d.armee.equiper(0, "monture", "")
	verifier(int(etat.reserve.get("cheval_selle", 0)) == 3 and int(etat.reserve.get("char_guerre", 0)) == 2, "et y reviennent")
	# les voisins s'y mettent après nous
	var v: Dictionary = d.voisin(d.voisins().keys()[0])
	var viv: Node = cite.carte.vivant
	viv.maitrises["char_guerre"] = etat.temps_jeu
	verifier(not d.monte(v, "char"), "les voisins n'ont pas tout de suite des chars")
	viv.maitrises["char_guerre"] = etat.temps_jeu - 2.0 * viv.jour_s()
	viv.maitrises["cavalerie"] = etat.temps_jeu - 2.0 * viv.jour_s()
	var arme_: float = v["arme"]
	v["arme"] = 1.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var leurs: Array = d.guerriers_de(v, 30, 1.0, rng)
	verifier(leurs.size() == 30 and leurs.any(func(g): return g[0]["ty"] == "cavalier") and leurs.any(func(g): return g[0]["ty"] == "char"), "puis ils en ont")
	# et on les voit : montés, tombés, sans erreur
	var M: GDScript = load("res://scripts/monte.gd")
	for m in ["cheval_selle", "char_guerre"]:
		var s: Node2D = M.new()
		cite.carte.objets.add_child(s)
		s.configurer(4, {"p": ici, "vers": Vector2.RIGHT, "allure": 50.0, "outil": "lance", "bouclier": true, "blason": 0, "monture": m, "geste": "lancer", "part": -1.0}, 30.0)
		await images(4)
		s.encaisser("touche", "lance")
		s.partir()
		await images(4)
	v["arme"] = arme_
	viv.maitrises.erase("char_guerre")
	viv.maitrises.erase("cavalerie")


func Donnees_combat() -> Dictionary:
	return root.get_node("Donnees").combat


## Notre palissade arrête l'assaut (Axel, 25/12 : « que les palissades bloquent les attaques, les personnages, tout ») :
## l'ennemi doit l'abattre, personne n'est frappé à travers ; après la bataille, nos gens la relèvent.
func _palissade(d: Node, perils: Node) -> void:
	var carte: Node = _partie.monde
	var en: Node = carte.enceinte
	for o in d.troupe.casernes():                      # la première est de l'autre côté de la rivière
		carte.retirer_objet(o)
	carte.placer_objet("caserne", (d.cite.centre() + Vector2(-150, -40)).round())
	var c: Vector2i = en.case_de(d.cite.centre())
	var r := Vector2i(26, 18)
	var n := 0
	var grilles := 0
	for y in range(-r.y, r.y + 1):
		for x in range(-r.x, r.x + 1):
			if absi(x) != r.x and absi(y) != r.y:
				continue
			var p: Vector2 = en.centre_de(c + Vector2i(x, y))
			if carte.eau_bloque(p):
				continue
			var gue := x != 0 and (x + y) % 3 == 0                       # la grille d'eau tient le même siège (27/12)
			grilles += int(gue)
			carte.placer_objet("grille_eau" if gue else "porte_pieux" if x == 0 else "pieux", p)
			n += 1
	en.a_jour()
	var autour: Array = carte.fosses.tour([], d.cite.centre(), true)
	verifier(autour.size() > 60 and autour.all(func(k): return absi(k.x - c.x) > r.x or absi(k.y - c.y) > r.y) and not autour.any(func(k): return absi(k.x - c.x) < 2),
		"le fossé proposé fait le tour de la palissade et laisse passer devant ses portes")
	for x in d.voisins():
		d.voisin(x).merge({"guerre": true, "relation": -60.0, "treve": 0.0, "perdus": 0.0, "guerriers_max": 60}, true)
	d.etat()["soldats"] = 24.0
	verifier(not d.hostiles().is_empty(), "ils reviennent")
	perils.commencer("attaque")
	var a: Dictionary = perils.actif()
	a["n"] = 24
	while a.get("bat", {}).get("hommes", []).filter(func(h): return h["c"] == 1).is_empty() and float(a["t"]) < 300.0:
		perils.compter(PAS)
		await process_frame
	var champ: Node = d.troupe.bataille
	var combat: RefCounted = champ.combat
	verifier(not combat.sol._dedans.is_empty(), "le tour est fermé (%d sections, dont %d de grille d'eau)" % [n, grilles])
	var une: Vector2i = en.murs.keys().filter(func(k): return en.murs[k]["famille"] == "grille_eau")[0]
	verifier(combat.ouvrage("m:" + str(une)).get("nom", "") == "Grille d'eau", "la grille a son nom et ses points de vie")
	var perdu := {"traverse": 0, "coup": 0}
	combat.coup.connect(func(qui, sur, issue):
		var h: Dictionary = combat.homme(qui)
		var e: Dictionary = combat.homme(sur)
		if issue != "vide" and not h.is_empty() and not e.is_empty() and h["ty"] != "arc" and combat.sol.mur_entre(Vector2(h["x"], h["y"]), Vector2(e["x"], e["y"])):
			perdu["coup"] += 1)
	var cogne := false
	for i in 400:
		if a["issue"] != "":
			break
		perils.compter(PAS)
		if i % 10 == 0:
			await process_frame
		cogne = cogne or not combat.b["murs"].is_empty() or not combat.b["a_relever"].is_empty()
		if not combat.sol.perce and combat.camp(1).any(func(h): return combat.sol.dedans(Vector2(h["x"], h["y"]))):
			perdu["traverse"] += 1
	verifier(cogne, "l'ennemi s'en prend à la palissade")
	verifier(perdu["traverse"] == 0, "tant qu'elle tient, personne n'entre (%d)" % perdu["traverse"])
	verifier(perdu["coup"] == 0, "aucun coup ne la traverse (%d)" % perdu["coup"])
	verifier(a["issue"] != "", "la bataille finit (%s, %d sections abattues)" % [a["issue"], combat.b["a_relever"].size()])
	perils._finir("")
	for i in 40:
		perils.compter(PAS)
		await process_frame
	en.a_jour()
	verifier(champ.combat == null and en.murs.size() == n and en.murs.values().all(func(m): return float(m.get("pv", 1.0)) >= 1.0), "après, tout est relevé (%d sur %d)" % [en.murs.size(), n])
	verifier(en.murs.values().filter(func(m): return m["famille"] == "grille_eau").size() == grilles, "les grilles aussi (%d)" % grilles)
