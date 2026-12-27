extends SceneTree
## Les caravanes de commerce et de guerre (data/caravanes.json, demande d'Axel du 24/12) : elles suivent un chemin
## au sec, il leur faut un pont à chaque passage d'eau ; ce qui part est payé, ce qui rentre est livré ; l'escorte
## repousse les brigands ; les voisins envoient les leurs ; sans pont, personne ne passe, pas même une armée.
## Usage : godot --headless --path . -s tests/test_caravanes.gd

const PAS := 1.0 / 360.0              # une seconde de jeu
const Aide := preload("res://tests/aide_cite.gd")
const AideCaravanes := preload("res://tests/aide_caravanes.gd")

var _partie: Node
var _ok := true
var _etat: Node
var _tech: Node


func _initialize() -> void:
	_etat = root.get_node("Etat")
	_tech = root.get_node("Technologies")
	_etat.FICHIER_SAUVEGARDE = "user://sauvegarde_caravanes_test.json"
	_etat.effacer_sauvegarde()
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


func maitriser(ids: Array) -> void:
	for id in ids:
		_tech.etats[id]["etat"] = "maitrisee"
		_partie.monde.vivant.maitrises[id] = 0.0
	_partie.monde.vivant.invalider()


func _peupler(cite: Node, habitants: int) -> void:
	_etat.cite["population"] = float(habitants)
	_etat.cite["vivres"] = habitants * 6.0
	for id in _etat.cite["stock"]:
		_etat.cite["stock"][id] = 200.0
	cite._memo.clear()


func secondes(d: Node, n: int) -> void:
	for i in n:
		d.compter(PAS)


func _jouer() -> void:
	await images(5)
	await _partie.nouvelle_partie(7)
	await images(5)
	root.size = Vector2i(1920, 1080)
	var hud: Node = _partie.hud
	var cite: Node = _partie.monde.cite
	var d: Node = cite.diplomatie
	_etat.gestion_tribu = true
	_etat.temps_jeu = 360.0 * 60.0
	_partie.monde.placer_objet("feu_tribu", (_partie.humain.position + Vector2(40, 0)).round())
	_partie.monde.vivant._eveiller(0.0)
	maitriser(["agriculture", "poterie", "maison_torchis", "hutte_herbes", "grenier", "puits", "palissade", "bronze", "lance_bronze", "ecriture"])
	cite.set_process(false)
	cite.fonder()
	for q in [["maisons", Vector2(330, 190)], ["champs", Vector2(330, 190)], ["maisons", Vector2(330, 190)]]:
		Aide.tracer(cite, q[0], Aide.site(cite, q[0], q[1], [100, 900]))
	for l in cite.lots():
		l["r"] = cite._mieux(l)
		cite._indexer(l)
	cite._apres_changement(-1)
	_peupler(cite, 240)

	var c: Node = d.caravanes
	c.set_process(false)
	d.etat()["messager"] = 0.0
	for i in 3:
		secondes(d, 60)
		d.etat()["messager"] = 0.0
	for k in ["messager", "initiative", "visite"]:
		d.etat()[k] = 1.0e6
	maitriser(["commerce_etain", "armee"])

	# --- le chemin et ses ponts
	var cle := ""                              # un voisin de l'autre côté d'une eau
	var sec := ""                              # un autre qu'on rejoint à pied sec
	for x in d.voisins():
		verifier(c.itineraire(x)["etat"] == "cherche" and c.refus(x) != "", "le chemin vers %s se cherche encore" % d.voisin(x)["nom"])
		c.finir(x)
		var i: Dictionary = c.itineraire(x)
		if i["etat"] == "pont":
			cle = x
		elif i["etat"] == "pret":
			sec = x
	verifier(cle != "", "un voisin est de l'autre côté de l'eau")
	var it: Dictionary = c.itineraire(cle)
	verifier(it["gues"].all(func(g): return _partie.monde.eau_a(g["p"]) != 0), "les ponts manquants sont signalés sur l'eau")
	var v: Dictionary = d.voisin(cle)
	v["relation"] = 30.0
	var o := {"emporte": "bois", "rapporte": "cuivre", "chars": 2, "escorte": 0}
	verifier("pont" in c.refus(cle) and not d.agir(cle, "caravane", 0, o) and cite.stock("bois") == 200, "sans pont, la caravane ne part pas")
	d.etat()["soldats"] = 24.0
	_etat.reserve["lance_bronze"] = 24
	d.armee.equiper(0, "arme", "lance_bronze")
	_partie.monde.placer_objet("caserne", (cite.centre() + Vector2(0, 150)).round())
	cite._memo.clear()
	cite.fixer("soldat", 24 - int(cite.metiers()["soldat"]))
	verifier(not d.agir(cle, "piller", 10) and not v["guerre"], "l'armée non plus")
	v["relation"] = -60.0
	v["guerriers_max"] = 60
	v["treve"] = 0.0
	verifier(cle in d.hostiles() and d._venues(cle) == ["eau"], "eux passent l'eau sans pont pour attaquer (Axel, 27/12)")
	_passer_l_eau(d, cle)
	v["relation"] = 30.0
	hud._ouvrir("voisins", {"v": cle, "page": "caravane"})
	await images(4)
	verifier(hud._panneau.find_child("Marquer", true, false) != null and hud._panneau.find_child("Partir", true, false).disabled, "la fenêtre montre qu'il manque un pont")
	verifier(hud._panneau.size.y <= hud._taille_ecran().y, "et tient sur l'écran (%s sur %s)" % [hud._panneau.size, hud._taille_ecran()])
	hud._panneau.find_child("Marquer", true, false).pressed.emit()
	hud._panneau.find_child("Marquer", true, false).pressed.emit()
	verifier(_partie.monde.atlas.epingles.size() == it["gues"].size(), "« Montrer où » pose une croix par pont, une seule fois")
	hud.fermer_panneau()
	verifier(AideCaravanes.ouvrir_la_route(_partie, cle) == it["gues"].size(), "les ponts bâtis, la route est ouverte")
	it = c.itineraire(cle)
	verifier(c.passe(it["pts"]) and it["pts"][0].distance_to(cite.centre()) < 60.0, "le chemin reste au sec de la cité à chez eux (%d u)" % it["longueur"])

	# --- un aller et retour
	var cuivre := int(_etat.tout_le_stock().get("cuivre", 0))
	var m: Dictionary = c.marche(cle, o)
	verifier(int(m["n"]) == 40 and int(m["m"]) > 0, "deux chars portent 40 bois, contre %d cuivre" % m["m"])
	verifier(c.prix(v, c.cherche(v)) > c.valeur(c.cherche(v)) and c.prix(v, v["specialite"]) < c.valeur(v["specialite"]), "ce qu'ils cherchent se vend mieux que ce qu'ils ont")
	hud._ouvrir("voisins", {"v": cle, "page": "caravane", "emporte": "bois", "rapporte": "cuivre", "chars": 2})
	await images(4)
	verifier(hud._panneau.size.y <= hud._taille_ecran().y, "la fenêtre du départ tient sur l'écran (%s)" % hud._panneau.size)
	hud._panneau.find_child("Partir", true, false).pressed.emit()
	hud.fermer_panneau()
	verifier(d.etat()["envois"].size() == 1 and cite.stock("bois") == 160, "« Partir » l'envoie, le bois quitte la réserve")
	verifier(not d.agir(cle, "caravane", 0, o), "une seule caravane à la fois vers eux")
	var e: Dictionary = d.etat()["envois"][0]
	e.erase("brigands")
	var relation := float(v["relation"])
	var duree := float(e["d"])
	secondes(d, ceili(duree) + 1)
	verifier(e.has("fait") and float(v["relation"]) > relation, "arrivée, le marché les rapproche")
	verifier(int(_etat.tout_le_stock().get("cuivre", 0)) == cuivre, "rien n'est livré avant le retour")
	secondes(d, ceili(duree) + 1)
	verifier(d.etat()["envois"].is_empty() and int(_etat.tout_le_stock().get("cuivre", 0)) == cuivre + int(m["m"]), "elle rentre avec le cuivre")

	# --- la piste
	_partie.monde.vivant.invalider()
	verifier(c.pistes().size() == 1 and c.pistes()[0]["points"][1].size() > 20, "la piste reste marquée au sol")
	var pts: PackedVector2Array = c.itineraire(cle)["pts"]
	var genes := 0
	for x in range(1, pts.size() - 1):
		for ob in _partie.monde.autour(pts[x], 8.0):
			if cite.naturel(ob) and ob.position.distance_to(pts[x]) < 9.0 and not ob.is_queued_for_deletion():
				genes += 1
	verifier(genes == 0, "aucun arbre au milieu (%d)" % genes)

	# --- l'escorte et les brigands
	verifier(c.danger(cle, "route", 12) < c.danger(cle, "route", 0), "l'escorte rend la route plus sûre")
	for essai in [[0, false], [12, true]]:
		_etat.cite["stock"]["bois"] = 200.0
		var camp: int = d.au_camp()
		verifier(d.agir(cle, "caravane", 0, o.merged({"escorte": essai[0]}, true)) and d.au_camp() == camp - essai[0], "départ avec %d soldats" % essai[0])
		e = d.etat()["envois"][0]
		e["brigands"] = {"t": 5.0, "n": 6, "u": 0.5}
		var charge := int(e["marche"]["m"])
		secondes(d, 7)
		verifier(e.has("assaut") and float(e["t"]) < 6.0, "les brigands l'arrêtent")
		secondes(d, 12)
		verifier(not e.has("assaut") and (int(e["marche"]["m"]) == charge) == essai[1], "%s" % ("l'escorte les repousse" if essai[1] else "sans escorte, une part est perdue"))
		secondes(d, 2 * ceili(duree) + 2)
		verifier(d.etat()["envois"].is_empty() and d.au_camp() == camp, "elle rentre, ses soldats aussi")

	# --- un pont perdu en route
	_etat.cite["stock"]["bois"] = 200.0
	d.agir(cle, "caravane", 0, o)
	e = d.etat()["envois"][0]
	e.erase("brigands")
	var pont: Node = _partie.monde.places.filter(func(p): return is_instance_valid(p) and not p.pont.is_empty())[0]
	var bouts: Array = pont.pont.duplicate()
	_partie.monde.retirer_objet(pont)
	_partie.monde.maj_ponts()
	c._verifier_les_ponts()
	secondes(d, 5)
	verifier(e["attend"] and float(e["t"]) == 0.0, "le pont disparu, elle attend")
	_partie.monde.poser_pont(Vector2(bouts[0], bouts[1]), Vector2(bouts[2], bouts[3]))
	_partie.monde.maj_ponts()
	c.finir(cle)
	secondes(d, 5)
	verifier(float(e["t"]) > 3.0, "rebâti, elle repart")

	# --- ce qu'on voit
	_partie.humain.position = c.points(e)[0]
	await images(6)
	verifier(c.convois._gens.keys().any(func(k): return "char0" in k), "ses chars roulent sur la route (%d dans le convoi)" % c.convois._gens.size())
	verifier(JSON.parse_string(JSON.stringify(_etat.cite["diplomatie"]))["envois"][0]["pts"].size() == e["pts"].size(), "elle survit à la sauvegarde")
	d.etat()["envois"].clear()

	# --- la caravane d'un voisin
	d.etat()["visite"] = 0.0
	for x in d.voisins():
		d.voisin(x)["relation"] = 30.0 if x == cle else -20.0
	secondes(d, 1)
	verifier(d.etat()["envois"].size() == 1 and d.etat()["envois"][0].get("vient", false), "un voisin bien disposé envoie la sienne")
	d.etat()["visite"] = 1.0e6
	e = d.etat()["envois"][0]
	secondes(d, ceili(float(e["d"])) + 1)
	verifier(d.demande().get("id", "") == "marche", "arrivée, elle propose un marché")
	hud._ouvrir("voisins", {"v": cle})
	await images(4)
	verifier(hud._panneau.size.y <= hud._taille_ecran().y and hud._panneau.find_child("Troc", true, false) != null, "sa proposition se lit en images")
	hud.fermer_panneau()
	var avant := {"donne": 0, "prend": 0}
	var compte := func(id): return int(_etat.cite["vivres"]) if id == "vivres" else int(_etat.cite["stock"][id]) if _etat.cite["stock"].has(id) else int(_etat.tout_le_stock().get(id, 0))
	var q: Dictionary = d.demande().duplicate()
	for k in avant:
		avant[k] = compte.call(q[k])
	verifier(d.agir(cle, "oui") and absi(compte.call(q["donne"]) - avant["donne"] - int(q["dn"])) <= 1 and absi(avant["prend"] - compte.call(q["prend"]) - int(q["pn"])) <= 1, "accepté : %d %s contre %d %s" % [q["dn"], q["donne"], q["pn"], q["prend"]])
	secondes(d, ceili(float(e["d"])) + 6)
	verifier(d.etat()["envois"].is_empty(), "puis elle repart chez elle")

	# --- la guerre par la route
	v["alliance"] = false
	verifier(d.agir(cle, "piller", 10) and d.campagne()["pts"].size() > 4, "l'armée prend la route et ses ponts")
	d.etat()["envois"].clear()
	v["relation"] = -60.0
	v["treve"] = 0.0
	v["perdus"] = 0.0
	v["guerriers_max"] = 60
	verifier(cle in d.hostiles() and d._venues(cle).has("route") and not d._venues(cle).has("eau"), "le pont leur ouvre aussi le passage")
	cite.perils.commencer("attaque")
	var a: Dictionary = cite.perils.actif()
	verifier(a.get("v", "") == cle and a["pts"].size() > 4 and not c.convois._troupe_ennemie(a).is_empty(), "leur troupe marche sur la route")
	cite.perils._finir("")

	# --- à plusieurs, en créatif
	v["relation"] = 30.0
	v["guerre"] = false
	var envoyes := []
	_etat.pour_hote.connect(func(nom, args, _m): envoyes.append([nom, args]))
	_etat.invite = true
	verifier(d.agir(cle, "caravane", 0, o) and envoyes.size() == 1 and envoyes[0][0] == "envoyer" and d.etat()["envois"].is_empty(), "un invité le demande à l'hôte")
	_etat.invite = false
	_etat.creatif = true
	_etat.cite["stock"]["bois"] = 0.0
	verifier(c.danger(cle, "route", 0) == 0.0 and d.agir(cle, "caravane", 0, o) and cite.stock("bois") == 0, "en créatif, ni brigands ni manque")
	_etat.creatif = false
	_etat.effacer_sauvegarde()
	print("RÉUSSITE" if _ok else "ÉCHEC")
	quit(0 if _ok else 1)


## Sans pont, un voisin hostile vient à gué ou sur des radeaux ; ni ses marchands, ni nous (Axel, 27/12).
func _passer_l_eau(d: Node, cle: String) -> void:
	var c: Node = d.caravanes
	var eau: Node = c.porteurs["eau"]
	verifier(not eau.peut_visiter(cle) and not "eau" in c.moyens(cle), "ce passage ne sert ni au commerce ni à nos armées")
	var envie: float = d.envie()
	verifier(envie < 1.0, "une cité que l'eau protège est attaquée moins souvent (%.2f)" % envie)
	var a := {"id": "attaque", "k": 1, "t": 0.0}
	d.preparer_attaque(a)
	verifier(a["v"] == cle and a["par"] == "eau" and a["n"] >= 5, "ils sont %d à passer l'eau" % a["n"])
	verifier(a["pts"].size() > 4, "ils ont un chemin")
	verifier(_partie.monde.eau_a(Vector2(a["x"], a["y"])) == 0, "la bataille se joue au sec")
	verifier(("radeaux" in eau.alerte(cle)) == eau.radeaux(cle), "l'alerte dit comment ils viennent")
	var x: Dictionary = c.convois._troupe_ennemie(a.merged({"t": 20.0}, true))
	verifier(not x.is_empty() and c.convois._rang(x).all(func(m): return not m.has("char")), "on les voit venir, sans chars ni machines")
	# chaque homme a les pieds au sec, dans un gué, ou sur un radeau
	var tr: Array = c.convois.trait_de(x)
	var fautes := 0
	var vus := {}
	for i in 200:
		var p: Vector2 = c.point_a(tr[0], tr[1], float(tr[1][-1]) * i / 199.0)
		var v := {"p": p, "qui": {"cote": 6.5}, "vers": Vector2.RIGHT, "allure": 26.0}
		var autres := {}
		c.convois._passer_l_eau("k", p, v, autres)
		var profond: bool = eau.profond(p)
		vus["radeau" if profond else "gué" if v.has("eau") else "sec"] = true
		fautes += int(profond != autres.has("k:radeau") or v.has("eau") and profond)
	verifier(fautes == 0 and vus.size() > 1, "l'eau se passe à gué ou sur un radeau (%s)" % ", ".join(vus.keys()))
