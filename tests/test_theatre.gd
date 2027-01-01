extends SceneTree
## La guerre chez l'ennemi, sur la carte (scripts/theatre.gd, demande d'Axel du 25/12) : rejoindre son armée,
## camper, assiéger, percer le rempart, brûler les champs.
## Usage : godot --headless --path . -s tests/test_theatre.gd

const PAS := 1.0 / 360.0
const Aide := preload("res://tests/aide_cite.gd")

var _partie: Node
var C: GDScript
var _ok := true


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_theatre_test.json"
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
	C = load("res://scripts/combat.gd")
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
	root.size = Vector2i(1920, 1080)
	await images(3)
	await _essais(d, cle)
	print("RÉUSSI" if _ok else "ÉCHEC")
	quit(0 if _ok else 1)


## tests/test_siege.gd joue autre chose sur la même scène.
func _essais(d: Node, cle: String) -> void:
	await _siege(d, cle)
	await _assaut(d, cle)
	await _escarmouche(d, cle)


func vivre(d: Node, s: float) -> void:
	for i in ceili(s):
		d.compter(PAS)
		if i % 3 == 0:
			await process_frame


## L'armée part, arrive devant chez eux, et le joueur la rejoint.
func rejoindre(d: Node, cle: String, id: String, n: int, garde: int) -> Dictionary:
	var v: Dictionary = d.voisin(cle)
	v.merge({"treve": 0.0, "perdus": 0.0, "guerriers_max": garde, "stade": "village", "vassal": false, "alliance": false, "guerre": true, "affame": 0.0}, true)
	d.etat()["soldats"] = 24.0
	d.etat()["moral"] = 70.0
	d.armee.accorder()
	d.armee.equiper(0, "tout", "mieux")
	_partie.monde.vivant.maitrises["palissade"] = 0.0
	verifier(d.agir(cle, id, n, {"jours": 2}), "l'armée part : " + id)
	var x: Dictionary = d.campagne()
	x["piege"] = false
	x["surpris"] = false
	while not x.has("siege"):
		v["mur"] = true
		d._avancer_les_envois(2.0)
	x["siege"]["sortie"] = -1.0
	verifier(d.guerre.theatre.possible() and d.troupe.bataille.attaque().is_empty(), "arrivée, elle attend qu'on la rejoigne")
	v["guerriers_max"] = garde
	_partie.hud.commandement.ouvrir()
	await images(4)
	verifier(_partie.hud.commandement.actif and _partie.monde.regard.distance_to(Vector2(v["x"], v["y"])) < 420.0, "la vue est là-bas")
	for i in 30:
		if d.troupe.bataille.combat == null:
			v["guerriers_max"] = garde
			await vivre(d, 1.0)
	verifier(d.troupe.bataille.combat != null, "la bataille est en place")
	for h in d.troupe.bataille.combat.camp(1).slice(0, maxi(0, d.troupe.bataille.combat.camp(1).size() - garde)):          # autant qu'on en veut pour l'essai
		d.troupe.bataille.combat._oter(h)
	d.troupe.bataille.combat.b["n0"][1] = float(garde)
	x["scene"]["n"] = garde
	return x


func _siege(d: Node, cle: String) -> void:
	var x: Dictionary = await rejoindre(d, cle, "piller", 20, 16)
	var champ: Node2D = d.troupe.bataille
	var c: RefCounted = champ.combat
	var s: Dictionary = x["scene"]
	var hud: Node = _partie.hud
	var murs: int = _partie.monde.vivant.murs.filter(func(o): return is_instance_valid(o)).size()
	var coeur := Vector2(s["vx"], s["vy"])
	verifier(murs > 20 and c.sol.dedans(coeur), "leur village est là, derrière son rempart (%d sections, rayon %d)" % [murs, s["r"]])
	print(c.camp(0).size(), " ", c.camp(1).size(), " ", c.camp(1).filter(func(h): return not c.sol.dedans(C.lieu(h))).map(func(h): return C.lieu(h) - coeur), " ", s["r"])
	verifier(c.camp(0).size() == 21 and c.camp(1).size() == int(s["n"]) and c.camp(1).all(func(h): return c.sol.dedans(C.lieu(h))), "nos 20 hommes et leur chef dehors, leurs %d dedans" % int(s["n"]))
	verifier(c.sol.bout(C.lieu(c.camp(0)[0]), coeur, 0).distance_to(coeur) > 60.0 and c.sol.bout(Vector2(s["x"], s["y"]), coeur, 1).distance_to(coeur) < 30.0, "leurs portes ne s'ouvrent qu'à eux")
	print(d.guerre.theatre.a_bruler().map(func(q): return [q["k"], q["champ"], (q["p"] - coeur).length()]))
	print("buttes ", c.b["tertres"])
	verifier(c.b["tertres"].size() >= 1 and c.b["tertres"].all(func(q): return not c.sol.dedans(Vector2(q[0], q[1])) and c.sol.hauteur(Vector2(q[0], q[1])) == 1.0), "une butte domine leur rempart")
	var champs: Array = d.guerre.theatre.a_bruler().filter(func(q): return q["champ"])
	verifier(champs.size() >= 2 and champs.any(func(q): return not c.sol.dedans(q["p"])), "leurs champs sont dehors (%d)" % champs.size())
	await images(8)
	verifier(hud.commandement._loin.visible and hud.commandement._boutons_loin.size() == 7 and hud.commandement._aide.text != "", "la barre du siège : " + hud.commandement._aide.text)
	verifier(not c.chef(0).is_empty() and d.chef.parti() and hud.commandement._pouvoirs.size() == 2, "%s mène l'armée, ses deux ordres sont là" % d.chef.nom())
	_brouillard(champ, c, s, coeur)
	# --- le campement
	await vivre(d, 10.0)
	verifier(float(x["siege"]["faim"]) == 0.0, "sans campement, pas de siège")
	var ou: Vector2 = c.sol.pres(Vector2(s["x"], s["y"]) + Vector2(s["dx"], s["dy"]) * 30.0, 0)
	hud.commandement._geste_loin("camp")
	hud.commandement.envoyer(ou)
	verifier(not c.b["camp"].is_empty(), "on pose le campement où l'on veut")
	await vivre(d, 45.0)
	verifier(c.campe() and champ._camp._pieces.size() == Donnees_("combat")["campement"]["pieces"].size(), "il est dressé (%.2f)" % float(c.b["camp"].get("u", 0.0)))
	var h: Dictionary = c.camp(0)[0]
	c.ordonner([h["i"]], "aller", c.sol.pres(ou + Vector2(0, 30), 0))
	h["v"] = 0.5
	h["m"] = 40.0
	await vivre(d, 25.0)
	verifier(float(h["v"]) > 0.6 and float(h["m"]) > 55.0, "on s'y repose (vie %.2f, moral %d)" % [h["v"], h["m"]])
	verifier(float(x["siege"]["faim"]) > 0.05, "et la faim commence (%.2f)" % float(x["siege"]["faim"]))
	# --- un champ brûle
	for i in c.camp(0):
		champ.choisis[int(i["i"])] = true
	var q: Dictionary = champs.filter(func(y): return not c.sol.dedans(y["p"]))[0]
	hud.commandement.envoyer(q["p"])
	verifier(c.camp(0).all(func(y): return y["q"] != "bruler"), "toucher un champ y mène, sans l'allumer")
	for i in 40:
		if not c.a_portee_de_torche(champ.choisis.keys()).is_empty():
			break
		await vivre(d, 1.0)
	await images(3)
	verifier(not hud.commandement._boutons_loin["feu"].disabled, "près du champ, « Mettre le feu » s'allume")
	hud.commandement._geste_loin("feu")
	verifier(c.camp(0).any(func(y): return y["q"] == "bruler"), "ils prennent leurs torches")
	await vivre(d, 40.0)
	verifier(int(c.b["brules"][0]) == 1, "il brûle")
	# --- une partie rouverte en plein siège
	var copie: Dictionary = JSON.parse_string(JSON.stringify(x))
	d.etat()["envois"] = [copie]
	champ._fermer()
	await images(3)
	await vivre(d, 15.0)
	x = d.campagne()
	verifier(champ.combat != null and champ.combat.camp(0).size() >= 18 and champ.combat.campe(), "une partie rouverte reprend le siège (%d)" % (champ.combat.camp(0).size() if champ.combat != null else -1))
	print(x.keys(), x["scene"]["bat"]["tombes"], x["scene"]["issue"])
	c = champ.combat
	await _le_belier(d, x)
	# --- la brèche
	x["siege"]["mur"] = 0.04
	x["siege"]["pense"] = 1.0e6
	await vivre(d, 3.0)
	verifier(c.b.get("breche", false) and c.sol.bout(Vector2(s["x"], s["y"]), coeur, 0).distance_to(coeur) < 60.0, "sapé, le rempart s'ouvre")
	# --- affamés, ils se rendent
	x["siege"]["faim"] = 1.0
	x["siege"]["pense"] = 0.0
	x["siege"]["t"] = 1.0
	c.ordonner(c.camp(0).map(func(y): return y["i"]), "repli", Vector2(c.b["camp"]["x"], c.b["camp"]["y"]))
	for i in 30:                                     # jamais au milieu d'une mêlée : on attend qu'elle retombe
		if x["scene"]["issue"] == "":
			await vivre(d, 3.0)
	verifier(x["scene"]["issue"] == "rendu" and x.has("pris"), "affamés, ils se rendent (%s)" % x["scene"]["issue"])
	await vivre(d, 10.0)
	verifier(x.has("fait") and not hud.commandement.actif and _partie.monde.regard.distance_to(_partie.monde.cite.centre()) < 900.0, "tout est dit : la vue revient à la cité")
	verifier(is_nan(_partie.monde.theatre.x), "le village retourne à sa vie")
	await finir(d)


## Le rempart arrête tout ; un bélier abat la porte, qui se fend d'abord ; un toit a aussi ses points de vie.
func _le_belier(d: Node, x: Dictionary) -> void:
	var champ: Node2D = d.troupe.bataille
	var c: RefCounted = champ.combat
	var en: Node = _partie.monde.enceinte
	var coeur := Vector2(x["scene"]["vx"], x["scene"]["vy"])
	x["siege"]["pense"] = 1.0e6
	x["siege"]["sortie"] = -1.0
	var porte := ""
	for k in en.murs:
		if en.murs[k]["porte"] and k_centre(k).distance_to(coeur) < 420.0:
			porte = "m:" + str(k)
	verifier(porte != "" and c.ouvrage(porte)["max"] == Donnees_("combat")["ouvrages"]["porte"]["pv"], "leur porte a ses points de vie")
	var p: Vector2 = c.ouvrage(porte)["p"]
	verifier(c.sol.mur_entre(p + Vector2(0, 14), p - Vector2(0, 14)) or c.sol.mur_entre(p + Vector2(14, 0), p - Vector2(14, 0)), "on ne frappe pas à travers")
	verifier(d.diriger("cite", str(int(c.camp(0)[0]["i"])), "belier") and not c.b["chantier"].is_empty(), "on charpente un bélier")
	for i in 80:
		if c.beliers() > 0:
			break
		await vivre(d, 1.0)
	await images(3)
	var h: Dictionary = c.b["hommes"].filter(func(y): return y["ty"] == "belier")[0] if c.beliers() > 0 else {}
	verifier(not h.is_empty() and champ.gens.has(int(h["i"])), "il sort du campement")
	verifier(champ.ouvrage_sous(p + Vector2(0, -16), true) == porte, "la porte se touche du doigt")
	champ.choisis.clear()
	champ.choisis[int(h["i"])] = true
	_partie.hud.commandement.envoyer(p + Vector2(0, -16))
	verifier(h["q"] == "abattre" and h["o"] == porte, "le bélier va à la porte")
	var fendue := false
	var t := 0
	while not c.ouvrage(porte).is_empty() and t < 160:
		await vivre(d, 1.0)
		t += 1
		var e: Dictionary = en.murs.get(str_to_var("Vector2i" + porte.substr(2)), {})
		fendue = fendue or float(e.get("pv", 1.0)) < 0.6 and c.pv(porte) > 0.0
		if t == 20:
			verifier(c.sol.separes(C.lieu(h), coeur), "tant qu'elle tient, personne n'entre")
	verifier(fendue, "elle se fend sous les coups")
	verifier(c.ouvrage(porte).is_empty(), "puis elle tombe (%d s)" % t)
	verifier(not champ.ouvrages._debris.is_empty(), "il en reste les débris")
	verifier(not c.sol.separes(Vector2(x["scene"]["x"], x["scene"]["y"]), coeur), "et le passage est ouvert")


func k_centre(k: Vector2i) -> Vector2:
	return load("res://scripts/enceinte.gd").centre_de(k)


func finir(d: Node) -> void:
	for i in 1500:
		if d.campagne().is_empty():
			break
		d.compter(PAS)
	verifier(d.campagne().is_empty(), "l'armée est rentrée")
	await images(2)


func _assaut(d: Node, cle: String) -> void:
	var x: Dictionary = await rejoindre(d, cle, "piller", 24, 8)
	var c: RefCounted = d.troupe.bataille.combat
	var murs: int = _partie.monde.vivant.murs.filter(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion()).size()
	verifier(d.diriger("siege", "", "assaut"), "à l'assaut")
	var t := 0
	while x["scene"]["issue"] == "" and t < 400:
		await vivre(d, 5.0)
		t += 5
	var reste: int = _partie.monde.vivant.murs.filter(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion()).size()
	verifier(reste < murs, "ils ont enfoncé le rempart (%d sections, puis %d)" % [murs, reste])
	verifier(x["scene"]["issue"] == "gagne" and x.has("pris"), "à trois contre un, la place tombe en %d s (%s ; %s contre %s)" % [t, x["scene"]["issue"], str(c.b["tombes"]), str(c.b["n0"])])
	verifier(int(x["n"]) == 24 - roundi(c.pertes(0)) and c.pertes(0) >= float(c.b["soldats"]), "les morts sont comptés, et une part des coups reçus par les autres (%.1f, dont %.0f tombés)" % [c.pertes(0), c.b["soldats"]])
	await vivre(d, 10.0)
	await _butin(d, x, cle)
	await finir(d)


## Ce que rapporte la victoire (Axel, 26/12) : les armes des vaincus, une récompense au choix, un trophée, un triomphe.
func _butin(d: Node, x: Dictionary, cle: String) -> void:
	var etat := root.get_node("Etat")
	var hud: Node = _partie.hud
	verifier(not x["pris"]["armes"].is_empty() and x["pris"]["choix"] == "", "des armes ramassées, un butin à choisir : %s" % str(x["pris"]))
	verifier(d.gloire.trophees().any(func(q): return q["v"] == cle) and d.gloire.fierte() > 0.0, "leur bouclier est à nous")
	verifier(d.chef.etat()["victoires"] >= 1, "son chef a gagné")
	await images(4)
	hud._ouvrir("voisins", {"v": cle, "page": "victoire"})
	await images(4)
	var b: Array = hud.find_children("Choix_*", "Button", true, false)
	verifier(b.size() == 3, "trois récompenses, une seule à prendre")
	b.filter(func(q): return q.name == "Choix_artisan")[0].pressed.emit()
	verifier(x["pris"]["choix"] == "artisan" and not d.gloire.choisir(cle, "greniers"), "choisie, on ne revient pas dessus")
	hud.fermer_panneau()
	var id: String = x["pris"]["armes"].keys()[0]
	var n := int(etat.reserve.get(id, 0))
	await finir(d)
	verifier(int(etat.reserve.get(id, 0)) > n and d.gloire.armuriers() == 1 and d.gloire.forge() > 1.0, "au retour, les armes sont à l'entrepôt et l'armurier chez nous")
	verifier(d.etat().has("triomphe"), "et la cité fête le triomphe")


## On ne voit que ce que voient nos hommes (Axel, 25/12 : « il faut un brouillard de guerre »).
func _brouillard(champ: Node2D, c: RefCounted, s: Dictionary, coeur: Vector2) -> void:
	var brume: RefCounted = c.brume
	brume.regarder(c, true)
	verifier(brume != null and champ.embrume() and champ._voile.visible, "le brouillard couvre le champ de bataille")
	var moi: Dictionary = c.camp(0)[0]
	verifier(brume.voit(C.lieu(moi)) and not brume.voit(coeur), "on voit autour de soi, pas derrière leur rempart")
	var eux: Dictionary = c.camp(1)[0]
	verifier(not c.visible(eux) and c._le_plus_proche(C.lieu(eux), 1, 30.0) != {}, "ceux de dedans sont cachés")
	verifier(_partie.hud.commandement._homme_sous(champ, C.lieu(eux), 1).is_empty(), "on ne peut pas les viser")
	champ._process(1.0)
	verifier(not champ.gens[int(eux["i"])].visible, "ni les voir")
	var ou := [eux["x"], eux["y"]]
	eux["x"] = float(moi["x"]) + 60.0
	eux["y"] = float(moi["y"])
	verifier(c.visible(eux), "qui s'approche sort du brouillard")
	eux["x"] = ou[0]
	eux["y"] = ou[1]
	c.vif(int(eux["i"]))["trahi"] = c.b["t"]
	verifier(c.repere(eux) and not c.visible(eux), "on riposte à qui tire de derrière son mur, sans le voir")
	c.vif(int(eux["i"]))["trahi"] = -99.0
	var avant: int = brume.connus.count(255)
	var pas := [moi["x"], moi["y"]]
	var la := Vector2(moi["x"], moi["y"]) + Vector2(s["dx"], s["dy"]) * 150.0
	moi["x"] = la.x
	moi["y"] = la.y
	brume.regarder(c, true)
	verifier(brume.connus.count(255) > avant, "avancer découvre du terrain (%d cases, puis %d)" % [avant, brume.connus.count(255)])
	moi["x"] = pas[0]
	moi["y"] = pas[1]
	c.b["t"] += 1.0
	brume.regarder(c, true)
	verifier(brume.connait(la) and c.b["connu"] != "", "et l'on s'en souvient")
	var relu: RefCounted = load("res://scripts/brouillard.gd").new(c.sol, c.b["connu"], [], false)
	verifier(relu.connus == brume.connus, "même après une sauvegarde")
	relu = load("res://scripts/brouillard.gd").new(c.sol, "", [], true)
	verifier(relu.connait(la) and not relu.connait(coeur), "des éclaireurs ont fait le tour, ils n'ont rien vu derrière les murs")
	# --- derrière les murailles (Axel, 26/12)
	var pied := _pied_du_mur(c, C.lieu(moi), coeur)
	moi["x"] = pied.x
	moi["y"] = pied.y
	brume.regarder(c, true)
	var dedans := 0
	for i in brume.connus.size():
		dedans += 1 if brume.connus[i] == 255 and c.sol.dedans(brume.centre(i)) else 0
	verifier(brume.voit(pied) and dedans == 0, "au pied du rempart, rien de ce qu'il cache (%d cases)" % dedans)
	champ._cacher_les_toits()
	var toits: Array = _partie.monde.vivant.batiments(str(s["v"])).filter(func(o): return c.sol.dedans(o.position))
	verifier(toits.size() > 2 and toits.all(func(o): return not o.visible), "pas un toit ne dépasse (%d)" % toits.size())
	var d: Node = _partie.monde.cite.diplomatie
	d.voisin(str(s["v"]))["trouves"] = [[toits[0].position.x, toits[0].position.y]]
	relu = load("res://scripts/brouillard.gd").new(c.sol, "", [], false, d.guerre.espions.places_connues(str(s["v"])))
	verifier(relu.connait(toits[0].position + Vector2(0, -8)) and not relu.voit(toits[0].position) and not relu.connait(toits[-1].position), "un espion ne montre que ce qu'il a trouvé")
	d.voisin(str(s["v"])).erase("trouves")
	# --- par une brèche, on ne voit que ce qu'elle découvre
	c.sol.perce = true
	var m: Dictionary = c.sol.mur_pres_de(pied, 200.0)
	var garde: Dictionary = _partie.monde.enceinte.murs[m["k"]]
	_partie.monde.enceinte.murs.erase(m["k"])
	brume.regarder(c, true)
	var par_la := 0
	var tout := 0
	for i in brume.vus.size():
		if c.sol.dedans(brume.centre(i)) and brume.centre(i).distance_to(pied) < 170.0:
			tout += 1
			par_la += 1 if brume.vus[i] == 255 else 0
	verifier(par_la > 0 and par_la < tout * 0.7, "par la brèche, un pan seulement (%d cases sur %d)" % [par_la, tout])
	_partie.monde.enceinte.murs[m["k"]] = garde
	c.sol.perce = false
	moi["x"] = pas[0]
	moi["y"] = pas[1]
	c.b["connu"] = ""
	c.brume = load("res://scripts/brouillard.gd").new(c.sol, "", [], true)
	c.brume.regarder(c, true)


## Juste devant leur rempart, en venant de là.
func _pied_du_mur(c: RefCounted, de: Vector2, coeur: Vector2) -> Vector2:
	var p := de
	while p.distance_to(coeur) > 20.0 and not _partie.monde.enceinte.bloque(p.move_toward(coeur, 26.0), 4.0, null, true):
		p = p.move_toward(coeur, 6.0)
	return p


func _escarmouche(d: Node, cle: String) -> void:
	verifier(not d.agir(cle, "escarmouche", 20, {}), "une escarmouche se mène à quelques-uns")
	var x: Dictionary = await rejoindre(d, cle, "escarmouche", 8, 16)
	var champ: Node2D = d.troupe.bataille
	var c: RefCounted = champ.combat
	verifier(c.b["mode"] == "escarmouche" and x["pris"] == null if x.has("pris") else true, "huit hommes devant leurs champs")
	var s: Dictionary = x["scene"]
	await images(9)
	verifier(c.a_couvert() and not c.guetteurs().is_empty() and _partie.hud.commandement._boutons_loin.has("discret"), "leurs guetteurs font leur ronde (%d)" % c.guetteurs().size())
	_partie.hud.commandement._geste_loin("discret")
	verifier(c.b["discret"], "à pas de loup")
	var g: Dictionary = c.guetteurs()[0]
	var moi: Dictionary = c.camp(0)[0]
	var garde := [moi["x"], moi["y"]]
	var devant: Vector2 = C.lieu(g) + c.vif(int(g["i"]))["vers"] * 40.0
	verifier(c.vue_du_guetteur(g, devant) > 2.0 * c.vue_du_guetteur(g, C.lieu(g) - c.vif(int(g["i"]))["vers"] * 40.0), "un guetteur voit mal dans son dos")
	verifier(c.se_voit(moi) < 0.8, "accroupi, on se voit moins")
	moi["x"] = devant.x
	moi["y"] = devant.y
	await vivre(d, 1.0)
	verifier(c.b["repere"] > 0.0, "devant lui, il se méfie (%.2f)" % float(c.b["repere"]))
	moi["x"] = garde[0]
	moi["y"] = garde[1]
	for q in d.guerre.theatre.a_bruler().filter(func(y): return y["champ"] and not c.sol.dedans(y["p"])).slice(0, 2):
		d.diriger("cite", ",".join(c.camp(0).map(func(h): return str(int(h["i"])))), "bruler:%d" % int(q["k"]))
		var deja: int = c.b["brules"][0]
		for i in 35:
			if int(c.b["brules"][0]) > deja:
				break
			await vivre(d, 1.0)
		if c.b["groupes"][1]["fait"]:            # leur patrouille arrive : on n'attend pas le second champ
			break
	verifier(int(c.b["brules"][0]) >= 1, "des champs brûlent (%d)" % int(c.b["brules"][0]))
	verifier(c.b["groupes"][1]["fait"], "leur patrouille s'est réveillée")
	verifier(d.diriger("siege", "", "lever"), "on se retire")
	await vivre(d, 40.0)
	verifier(s["issue"] == "leve" and x.has("fait") or s["issue"] == "perdu", "on est repartis (%s) : %s" % [s["issue"], s["texte"]])
	verifier(d.guerre.affame(d.voisin(cle)) > 0.1, "ils ont faim (%.2f)" % d.guerre.affame(d.voisin(cle)))
	await finir(d)
	# --- sans personne pour la commander
	d.voisin(cle)["affame"] = 0.0
	verifier(d.agir(cle, "escarmouche", 8, {}), "une autre part")
	x = d.campagne()
	for i in 900:
		if x.has("fait"):
			break
		d.compter(PAS)
	verifier(x.has("fait") and not x.has("bat") and int(x["n"]) >= 3, "seule, elle se débrouille")
	await finir(d)


func Donnees_(nom: String) -> Dictionary:
	return root.get_node("Donnees").get(nom)
