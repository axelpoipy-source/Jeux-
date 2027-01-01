extends SceneTree
## Les transports réguliers (docs/transports.md) : composer un train, charger aux quais, livrer, commercer avec un
## voisin, et la même chose par la route en camion et en bus. Rien ne roule sans carburant ni courant.
## Usage : godot --headless --path . -s tests/test_transports.gd

var _partie: Node
var _ok := true
var Transports: GDScript             # chargé après les données, que le script appelle par leur nom
var E: Node
var T: Node
var D: Node
var cite: Node
var tr: Node


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	Transports = load("res://scripts/transports.gd")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_transports_test.json"
	E.effacer_sauvegarde()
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


## Une voie ou une route déjà posée, d'un point à un autre.
func poser(liste: Array, k: int, a: Vector2, b: Vector2) -> void:
	var plat := []
	var n := int(a.distance_to(b) / 11.0)
	for i in n + 1:
		var p := a.lerp(b, i / float(n))
		plat.append_array([p.x, p.y])
	liste.append({"k": k, "pts": plat, "fait": n + 1})
	cite._memo.clear()


func rouler(s: float) -> void:
	for i in int(s / 0.05):
		cite.voies._process(0.05)
		cite.routier._process(0.05)


func _jouer() -> void:
	_les_donnees()
	await images(5)
	await _partie.nouvelle_partie(12)
	await images(5)
	var carte: Node = _partie.monde
	var h: Node2D = _partie.humain
	var hud: Node = _partie.hud
	E.gestion_tribu = true
	E.temps_jeu = 360.0 * 60.0
	carte.placer_objet("feu_tribu", (h.position + Vector2(40, 0)).round())
	carte.vivant._eveiller(0.0)
	for id in D.technologies_par_id:
		if not D.technologies_par_id[id]["age"] in ["moderne", "futur"]:
			T.etats[id]["etat"] = "maitrisee"
	cite = carte.cite
	if not cite.existe():
		cite.fonder()
	cite.set_process(false)
	await images(80)
	tr = cite.transports
	var c: Vector2 = cite.centre()
	h.position = c
	for id in ["fer", "bois", "acier", "cuivre", "houille", "petrole", "moteur", "aluminium"]:
		E.cite["stock"][id] = 0.0
		E.reserve[id] = 0
	E.cite["population"] = 900.0

	# --- une ligne de chemin de fer
	var gare: Node = carte.placer_objet("gare", (c + Vector2(-260, 235)).round())
	var mine: Node = carte.placer_objet("houillere", (c + Vector2(200, 235)).round())
	await images(3)
	var q := Vector2(0, 17)
	poser(E.cite.get_or_add(cite.voies.cle(), []), 1, gare.position + q, mine.position + q)
	var cle: String = Transports.cle_de(mine)
	verifier(cite.voies.desservis() == {cle: "houillere"}, "la mine est desservie")
	var l: Dictionary = tr.ligne("fer", cle, "houillere")
	verifier(l["wagons"].size() == 3 and l["engin"] == "vapeur", "la ligne s'ouvre avec sa rame (%s)" % [l["wagons"]])
	verifier(tr.ordonner("fer", cle, "ajouter", "plat") != "" and l["wagons"].size() == 3, "sans matière, pas de wagon de plus")
	E.cite["stock"]["bois"] = 200.0
	E.cite["stock"]["fer"] = 200.0
	verifier(tr.ordonner("fer", cle, "ajouter", "plat") == "" and l["wagons"].size() == 4 and is_equal_approx(E.cite["stock"]["bois"], 197.0), "un wagon se paie et s'attelle")
	tr.ordonner("fer", cle, "ajouter", "voyageurs")
	verifier(tr.ordonner("fer", cle, "ajouter", "plat") != "", "la locomotive à vapeur n'en tire pas plus de cinq")
	verifier(tr.ordonner("fer", cle, "ajouter", "frigorifique") != "" and not tr.voitures("fer", l).any(func(d): return d["id"] == "frigorifique"), "pas de wagon d'un savoir à venir")
	tr.ordonner("fer", cle, "retirer", "4")
	var bois := float(E.cite["stock"]["bois"])
	tr.ordonner("fer", cle, "ajouter", "voyageurs")
	verifier(float(E.cite["stock"]["bois"]) == bois and l["wagons"].size() == 5, "un wagon rangé au dépôt ressort sans rien payer")
	tr.ordonner("fer", cle, "retirer", "4")
	tr.ordonner("fer", cle, "retirer", "3")

	# --- il va chercher la houille
	E.cite["metiers"] = E.cite.get("metiers", {})
	tr.quai(cle)["tas"]["houille"] = 60.0
	E.cite["stock"]["houille"] = 10.0
	var avant := float(E.cite["stock"]["houille"])
	for i in 90:
		rouler(1.0)
		if l["dernier"].get("rapporte", {}).has("houille") and l["bord"].is_empty():
			break
	verifier(int(l["dernier"].get("rapporte", {}).get("houille", 0)) > 40, "le train a chargé la houille du quai (%s)" % [l["dernier"]])
	verifier(float(E.cite["stock"]["houille"]) > avant + 40.0 and float(tr.quai(cle)["tas"]["houille"]) < 10.0, "et l'a rentrée à la cité (%.0f)" % E.cite["stock"]["houille"])
	tr.ordonner("fer", cle, "actif", "")
	verifier(tr.empeche("fer", cle, l) != "", "une ligne arrêtée le dit")
	tr.ordonner("fer", cle, "actif", "")

	# --- la route
	verifier(not cite.routier.en_service(), "sans moteur, aucun camion")
	T.etats["moteur_explosion"]["etat"] = "maitrisee"
	T.etats["electricite"]["etat"] = "maitrisee"
	var depot: Node = carte.placer_objet("gare_routiere", (c + Vector2(-240, 90)).round())
	var quai: Node = carte.placer_objet("quai_marchandises", (c + Vector2(260, 90)).round())
	await images(3)
	poser(E.cite.get_or_add(cite.routes.cle(), []), 901, depot.position + Vector2(0, 24), quai.position + Vector2(0, 24))
	var k2: String = Transports.cle_de(quai)
	verifier(cite.routier.desservis().get(k2, "") == "quai_marchandises", "la route dessert le quai (%s)" % [cite.routier.desservis()])
	var r: Dictionary = tr.ligne("route", k2, "quai_marchandises")
	verifier(r["wagons"] == ["benne", "plateau"], "deux camions pour commencer")
	verifier(tr.empeche("route", k2, r) != "", "sans pétrole, ils restent au dépôt : %s" % tr.empeche("route", k2, r))
	E.cite["stock"]["petrole"] = 60.0
	var choix: Array = tr.choix_du_quai(k2)
	verifier(choix.size() >= 2, "le quai propose ce qui l'entoure (%s)" % [choix])
	verifier(tr.ordonner("route", k2, "quai", choix[-1]["id"]) == "" and tr.quai(k2)["veut"] == choix[-1]["id"], "on choisit ce qu'on y charge")
	tr.ordonner("route", k2, "quai", "bois")
	tr.compter(1.0)
	tr.quai(k2)["tas"] = {"bois": 40.0}
	bois = float(E.cite["stock"]["bois"])
	rouler(70.0)
	verifier(float(E.cite["stock"]["bois"]) >= bois + 15.0, "le camion à ridelles rentre le bois (%.0f → %.0f)" % [bois, E.cite["stock"]["bois"]])
	verifier(float(E.cite["stock"]["petrole"]) < 60.0 or r["du"].get("petrole", 0.0) > 0.0, "et brûle du pétrole")
	_le_bus(carte, c, depot)
	_la_file(r, k2)

	# --- l'électricité
	E.cite["stock"]["acier"] = 200.0
	E.cite["stock"]["cuivre"] = 200.0
	verifier(tr.ordonner("fer", cle, "engin", "electrique") == "" and l["engin"] == "electrique" and tr.au_depot("fer", "vapeur") == 1, "la locomotive à vapeur laisse la place à l'électrique")
	verifier(tr.empeche("fer", cle, l) == str(tr.conf()["textes"]["sans_courant"]), "qui attend le courant de la cité")
	verifier(tr.ordonner("fer", cle, "engin", "vapeur") == "" and tr.au_depot("fer", "electrique") == 1, "on peut revenir à la vapeur")

	await _le_marche(hud)
	await _la_fenetre(hud, cle, k2)
	await _garder(cle)
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	E.effacer_sauvegarde()
	quit(0 if _ok else 1)


## Chaque voiture a son dessin, son icône, son savoir et un prix dans des matières qui existent.
func _les_donnees() -> void:
	var faux := []
	for m in D.transports["moyens"]:
		var decl: Dictionary = D.transports["moyens"][m]
		for d in decl.get("engins", []) + decl["wagons"]:
			var dessins: Array = d.get("dessins", [d.get("dessin", "")]) + d.get("charges", {}).values()
			for x in dessins:
				if not D.trains["vehicules"].has(x) or not ResourceLoader.exists("res://assets/ui/transports/rame/%s.png" % x):
					faux.append("%s : dessin %s" % [d["id"], x])
			if not ResourceLoader.exists("res://assets/" + str(d["icone"])):
				faux.append("%s : icône" % d["id"])
			if not D.technologies_par_id.has(d["technologie"]):
				faux.append("%s : savoir %s" % [d["id"], d["technologie"]])
			for id in d["cout"].keys() + d.get("brule", {}).keys() + d.get("porte", []).filter(func(i): return i != "vivres"):
				if not D.ressources.has(id):
					faux.append("%s : matière %s" % [d["id"], id])
			if not d.has("dessins") and not (d.has("charge") or d.has("places") or d.has("poste")):
				faux.append("%s ne sert à rien" % d["id"])
	verifier(faux.is_empty(), "chaque machine a son dessin, son savoir et son usage %s" % [faux])


func _le_bus(carte: Node, c: Vector2, depot: Node) -> void:
	for x in [-60, 120]:
		carte.placer_objet("arret_bus", (Vector2(c.x + x, depot.position.y + 10)).round())
	cite._memo.clear()
	verifier(cite.routier.desservis().get("bus", "") == "arret_bus", "deux arrêts font une ligne de bus (%s)" % [cite.routier.desservis()])
	var l: Dictionary = tr.ligne("route", "bus", "arret_bus")
	rouler(90.0)
	verifier(l["wagons"] == ["autobus"] and tr.apport("arrivees") > 1.0 and tr.apport("matieres") > 1.0, "l'autobus passe, la cité y gagne (×%.3f, ×%.3f)" % [tr.apport("arrivees"), tr.apport("matieres")])
	E.temps_jeu += 360.0 * 3.0
	verifier(tr.apport("matieres") == 1.0, "et n'y gagne plus s'il ne passe plus")


## Six camions et un bus sur la même route : ils font la queue au quai et se croisent, jamais l'un dans l'autre.
func _la_file(r: Dictionary, k2: String) -> void:
	r["wagons"] = ["benne", "plateau", "bache", "camion_citerne", "betaillere", "semi"]
	E.creatif = true
	var mele := {}
	var tours := {}
	var avant := {}
	for i in 4800:
		tr.quai(k2)["tas"]["bois"] = 90.0
		cite.routier._process(0.05)
		var f: Dictionary = cite.routier._flotte
		for cle in f:
			if int(avant.get(cle, 0)) == 2 and f[cle]["etape"] == 1:
				tours[cle] = int(tours.get(cle, 0)) + 1
			avant[cle] = f[cle]["etape"]
		if i % 4 == 0:
			var w: Array = f.keys().filter(func(q): return f[q]["w"] != null)
			for a in w.size():
				for b in a:
					if _se_touchent(f[w[a]]["w"], f[w[b]]["w"]):
						var nom := "%s et %s" % [w[b], w[a]]
						mele[nom] = mele.get(nom, []) + [[i / 20, int(f[w[b]]["s"]), int(f[w[a]]["s"])]]
	for q in mele:
		print("  mêlés : ", q, " ", mele[q].size(), " fois, ", mele[q].slice(0, 3))
	verifier(mele.is_empty(), "aucun camion n'en traverse un autre")
	verifier(tours.size() == 7, "et chacun fait sa tournée (%s)" % [tours])
	E.creatif = false


func _se_touchent(a: Node2D, b: Node2D) -> bool:
	var coins := func(w) -> PackedVector2Array:
		var v := Vector2.from_angle(w.a)
		var c: Vector2 = w.position / Vector2(1, 0.78)
		var l: Vector2 = v * (w._long / 2.0 - 3.0)
		var t: Vector2 = v.orthogonal() * 4.5
		return PackedVector2Array([c + l + t, c + l - t, c - l - t, c - l + t])
	return not Geometry2D.intersect_polygons(coins.call(a), coins.call(b)).is_empty()


## Le commerce : ce qu'on vend contre ce qu'on rapporte, au prix du voisin, qui se lasse puis s'en remet.
func _le_marche(_hud: Node) -> void:
	cite.diplomatie.caravanes.set_process(false)
	for i in 6:
		cite.diplomatie.etat()["messager"] = 0.0
		for j in 60:
			cite.diplomatie.compter(1.0)
	var chez := str(cite.diplomatie.voisins().keys()[0])
	var v: Dictionary = cite.diplomatie.voisin(chez)
	var l: Dictionary = tr.ligne("fer", chez, "voisin")
	verifier(l["wagons"].size() == 3 and l["achete"] == v["specialite"], "la ligne d'un voisin s'ouvre avec des wagons couverts")
	tr.ordonner("fer", chez, "ajouter", "plat")
	tr.ordonner("fer", chez, "ajouter", "plat")
	tr.ordonner("fer", chez, "vend", "bois")
	verifier(l["vend"] == "bois" and tr.place_pour("fer", l, "bois") == 48, "on leur vend du bois, deux wagons pleins")
	E.cite["stock"]["bois"] = cite.stock_max()
	var prix: float = tr.prix(chez, v, "bois")
	tr.partir("fer", chez, l, "t", 800.0)
	verifier(Transports._somme(l["bord"]["t"]) == {"bois": 48} and float(E.cite["stock"]["bois"]) == cite.stock_max() - 48.0, "le bois monte à bord")
	tr.arriver("fer", chez, l, "t")
	var gagne: int = Transports._somme(l["bord"]["t"]).get(v["specialite"], 0)
	verifier(gagne > 0 and absf(gagne * cite.diplomatie.caravanes.valeur(v["specialite"]) + l["avoir"] - 48 * prix) < 0.01, "ils donnent la même valeur en %s (%d)" % [v["specialite"], gagne])
	verifier(tr.prix(chez, v, "bois") < prix, "et paieront un peu moins le prochain train")
	tr.rentrer("fer", chez, l, "t")
	verifier(l["bord"].is_empty(), "tout est rentré")
	tr.compter(3.0)
	verifier(tr.etat()["lasse"].is_empty() and tr.prix(chez, v, "bois") >= prix, "puis l'envie leur revient")
	v["guerre"] = true
	verifier(tr.refus("fer", chez, l, "t", 800.0) == str(tr.conf()["textes"]["guerre"]), "en guerre, personne ne part")
	v["guerre"] = false


func _la_fenetre(hud: Node, mine: String, quai: String) -> void:
	for arg in [null, {"lieu": mine}, {"lieu": quai}, {"moyen": "route"}, {"moyen": "fer", "ligne": mine, "choix": "engin"}, {"moyen": "route", "ligne": quai, "choix": "quai"}]:
		hud._ouvrir("transports", arg)
		await images(4)
		verifier(hud._panneau.size.y <= hud._taille_ecran().y and hud._panneau.size.x < 360.0, "la fenêtre tient sur l'écran (%s, %s)" % [arg, hud._panneau.size])
	hud._ouvrir("transports", {"lieu": mine})
	await images(4)
	var l: Dictionary = tr.ligne("fer", mine, "houillere")
	var n: int = l["wagons"].size()
	hud._panneau.find_child("Voiture_0", true, false).pressed.emit()
	await images(4)
	verifier(l["wagons"].size() == n - 1, "toucher un wagon le range")
	for b in hud._panneau.find_children("*", "Button", true, false):
		if b.get_meta("modele", "") == "tombereau":
			b.pressed.emit()
			break
	await images(4)
	verifier(l["wagons"].size() == n and l["wagons"][-1] == "tombereau", "toucher un modèle l'attelle")
	hud.fermer_panneau()


func _garder(cle: String) -> void:
	_partie.sauvegarder()
	var copie: Dictionary = E.lire_sauvegarde()
	await _partie.charger(copie)
	await images(20)
	cite = _partie.monde.cite
	cite.set_process(false)
	tr = cite.transports
	verifier(tr.lignes("fer")[cle]["wagons"].size() == 3 and tr.au_depot("fer", "electrique") == 1, "partie rouverte, les rames sont les mêmes")
	rouler(5.0)
	verifier(cite.voies._trains.size() == 1, "et le train repart")
	var o: Node = null
	for x in cite.carte.places:
		if is_instance_valid(x) and Transports.cle_de(x) == cle:
			o = x
	cite.carte.retirer_objet(o)
	tr._ranger_ce_qui_a_disparu()
	verifier(not tr.lignes("fer").has(cle) and tr.au_depot("fer", "tombereau") >= 3, "la mine rasée, ses wagons rentrent au dépôt")
