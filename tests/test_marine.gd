extends SceneTree
## Le port, les navires, la pêche et les canons (data/marine.json, demande d'Axel du 24/12) : le port se pose sur la
## rive d'une grande eau, même loin de la ville, jamais dans l'eau ; il ne sert que relié par une route ; les
## barques nourrissent la cité ; les grands navires se lancent, s'arment quand l'âge le permet, et trouvent leur
## chemin sur l'eau sans jamais toucher terre. Tout survit à la sauvegarde.
## Usage : godot --headless --path . -s tests/test_marine.gd

const PAS := 1.0 / 360.0              # une seconde de jeu
const Aide := preload("res://tests/aide_cite.gd")
const Chemin := preload("res://tests/aide_port.gd")

var _partie: Node
var _ok := true
var _marine: GDScript               # scripts/marine.gd, une fois les données chargées
var _etat: Node
var _tech: Node


func _initialize() -> void:
	_etat = root.get_node("Etat")
	_tech = root.get_node("Technologies")
	_etat.FICHIER_SAUVEGARDE = "user://sauvegarde_marine_test.json"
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
	for id in ["bois", "argile", "pierre", "herbes", "brique"]:
		_etat.cite["stock"][id] = 900.0
	cite._memo.clear()


func _jouer() -> void:
	_marine = load("res://scripts/marine.gd")
	await images(5)
	await _partie.nouvelle_partie(7)
	await images(5)
	var cite: Node = _partie.monde.cite
	var carte: Node = _partie.monde
	var camp: Node = _partie.camp
	var m: Node = cite.marine
	var d: Node = cite.diplomatie
	_etat.gestion_tribu = true
	_etat.temps_jeu = 360.0 * 60.0
	carte.placer_objet("feu_tribu", (_partie.humain.position + Vector2(40, 0)).round())
	carte.vivant._eveiller(0.0)
	maitriser(["agriculture", "poterie", "maison_torchis", "hutte_herbes", "grenier", "puits", "bronze", "voile"])
	cite.set_process(false)
	cite.fonder()
	for q in [["maisons", Vector2(330, 190)], ["champs", Vector2(330, 190)]]:
		Aide.tracer(cite, q[0], Aide.site(cite, q[0], q[1], [100, 900]))
	for l in cite.lots():
		l["r"] = cite._mieux(l)
		cite._indexer(l)
	cite._apres_changement(-1)
	_peupler(cite, 400)

	# --- le port sur sa rive
	var r: Dictionary = camp.recette("batir_port")
	verifier(not cite.routes.connue() and not camp.recettes().any(func(x): return x["id"] == "batir_port"), "sans le savoir, ni port ni chemin")
	maitriser(["port"])
	verifier(cite.routes.connue() and not cite.routes.pavee() and camp.recettes().any(func(x): return x["id"] == "batir_port"), "le savoir du port ouvre le port et les chemins de terre")
	verifier(m.refus("barque") == str(_marine.conf()["refus"]["port"]), "pas de barque sans port")
	verifier(not camp.place_valide(r, cite.centre() + Vector2(150, 0))["ok"], "pas de port au milieu des terres")
	var t0 := Time.get_ticks_msec()
	var p: Vector2 = camp.proposer_place(r)
	print("  place proposée à %d unités du feu, en %d ms" % [p.distance_to(cite.centre()), Time.get_ticks_msec() - t0])
	verifier(not is_nan(p.x) and camp.place_valide(r, p)["ok"] and not camp.dans_l_eau(r, p), "une rive est proposée, au sec")
	var o: Node = camp.poser_chantier(r, p)
	verifier(o != null and cite.portee_du_regard() >= p.distance_to(cite.centre()), "le chantier se pose, et la vue d'en haut va jusqu'à lui")
	for i in 60:
		cite._batir(3.0)
	verifier(m.port() != null, "les bâtisseurs vont au loin et finissent le port")
	var q: Dictionary = m.quai()
	verifier(carte.eau_a(q["a"]) == 0 and carte.eau_bloque(q["b"]) and carte.sur_pont(q["a"].lerp(q["b"], 0.7)), "son ponton part de la rive et l'on y marche")
	verifier(q["grands"].size() >= 3 and q["petits"].size() >= 2, "%d grands navires et %d barques y tiennent" % [q["grands"].size(), q["petits"].size()])
	verifier(q["grands"].all(func(x): return carte.eau_bloque(x[0])) and q["petits"].all(func(x): return carte.eau_bloque(x[0])), "tous mouillent dans l'eau profonde")
	verifier(not camp.verifier(r)["ok"], "un seul port")

	# --- la route
	verifier(not m.relie() and m.refus("barque") == str(_marine.conf()["refus"]["relie"]), "isolé, il ne sert à rien")
	var pierres: int = cite.stock("pierre")
	verifier(Chemin.relier(cite, p) > 0, "un chemin se tire jusqu'à lui")
	for i in 300:
		if cite.routes.toutes().all(func(x): return cite.routes.finie(x)):
			break
		cite._batir(3.0)
	_etat.temps_jeu += 2.0
	verifier(m.relie(), "le chemin fini, le port est relié")
	verifier(cite.routes.toutes()[-1].get("terre", false) and cite.stock("pierre") == pierres, "un chemin de terre ne coûte aucune pierre")

	# --- la pêche
	_etat.reserve.merge({"voile": 30, "cordelette": 90, "bronze": 60, "fer": 60}, true)
	var avant: float = cite.rations_par_jour(cite.metiers())
	verifier(m.ordonner("construire", 0, "barque"), "une barque se met en chantier")
	verifier(m.rations_par_jour() == 0.0, "sur cale, elle ne pêche pas")
	for i in 80:
		m.compter(PAS)
	verifier(_marine.fini(m.navires()[0]), "elle est lancée")
	verifier(cite.postes("marin") == 3 and int(cite.metiers()["marin"]) == 3, "trois marins l'arment")
	verifier(cite.rations_par_jour(cite.metiers()) > avant - 14.0 and m.rations_par_jour() > 10.0, "elle nourrit la cité : %d rations par jour" % roundi(m.rations_par_jour()))
	var au_sec := 0
	var peche := false
	var loin := 0.0
	for i in 600:
		_etat.temps_jeu += 1.0
		var s: Dictionary = m.sortie(m.navires()[0])
		au_sec += 0 if carte.eau_a(s["p"]) != 0 else 1
		peche = peche or s["peche"]
		loin = maxf(loin, s["p"].distance_to(q["b"]))
	verifier(au_sec == 0 and peche and loin > 100.0, "elle sort, pêche et rentre sans toucher terre (jusqu'à %d unités)" % loin)

	# --- les grands navires et leurs canons
	verifier(m.refus("marchand") != "" and m.types_connus().size() == 1, "les grands navires attendent leur savoir")
	maitriser(["navire_marchand", "trireme", "boussole", "cogue", "haut_fourneau"])
	verifier(m.ordonner("construire", 0, "marchand") and m.ordonner("construire", 0, "triere"), "marchand et trière en chantier")
	for i in 500:
		m.compter(PAS)
	verifier(m.navires().all(func(n): return _marine.fini(n)), "l'un après l'autre, ils sont lancés")
	verifier(m.refus("galion") != "", "pas de galion avant les canons de bord")
	verifier(not m.ordonner("canons", int(m.navires()[2]["k"])), "une trière n'a pas de sabords")
	maitriser(["canons_de_bord"])
	verifier(m.ordonner("construire", 0, "galion"), "le galion se met en chantier")
	verifier(not m.ordonner("canons", int(m.navires()[-1]["k"])), "on ne l'arme pas sur cale")
	for i in 500:
		m.compter(PAS)
	var bronze: int = _etat.reserve["bronze"]
	verifier(m.ordonner("canons", int(m.navires()[-1]["k"])) and m.navires()[-1]["canons"], "à flot, il s'arme de canons")
	verifier(int(_etat.reserve["bronze"]) == bronze - 14, "ses canons coûtent du bronze")
	verifier(not m.ordonner("canons", int(m.navires()[-1]["k"])), "une seule fois")
	while m.ordonner("construire", 0, "nef"):
		pass
	verifier(m.navires().size() <= 1 + q["grands"].size(), "jamais plus de navires que de places")
	verifier(not camp.retirable(m.port())["ok"], "un port plein de navires ne se démonte pas")

	# --- le chemin vers les voisins
	d.etat()["messager"] = 0.0
	for j in 4:
		for i in 60:
			d.compter(PAS)
		d.etat()["messager"] = 0.0
	verifier(not d.voisins().is_empty(), "%d voisins connus" % d.voisins().size())
	t0 = Time.get_ticks_msec()
	var pire := 0
	for i in 4000:
		await process_frame
		if d.voisins().keys().all(func(cle): return m.cherchee(cle)):
			break
	print("  côtes reconnues en %d ms" % (Time.get_ticks_msec() - t0))
	verifier(d.voisins().keys().all(func(cle): return m.cherchee(cle)), "les marins ont reconnu les côtes")
	var joints: Array = d.voisins().keys().filter(func(cle): return not m.ligne(cle).is_empty())
	verifier(not joints.is_empty(), "%d voisins se joignent par l'eau" % joints.size())
	for cle in joints:
		var pts: PackedVector2Array = m.ligne(cle)
		var l: float = _marine.longueur(pts)
		for i in int(l / 12.0):
			pire += 0 if carte.eau_bloque(_marine.a_mi_chemin(pts, i * 12.0)) else 1
		print("  %s : %d unités, %d points" % [d.voisin(cle)["nom"], l, pts.size()])
	verifier(pire == 0, "aucun de ces chemins ne touche terre")

	# --- la sauvegarde
	var lignes: Dictionary = _etat.cite["marine"]["lignes"].duplicate(true)
	_partie.sauvegarder()
	var copie: Dictionary = _etat.lire_sauvegarde()
	await _partie.charger(copie)
	await images(5)
	verifier(_etat.cite["marine"]["navires"].size() >= 4 and _etat.cite["marine"]["navires"].any(func(n): return n["canons"]) and _etat.cite["marine"]["lignes"].size() == lignes.size(), "navires, canons et lignes sont gardés")
	_etat.effacer_sauvegarde()
	print("RÉUSSI" if _ok else "ÉCHEC")
	quit(0 if _ok else 1)
