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
	root.get_node("Etat").version_neuve = 7      # ce test suit les lieux d'un monde précis (le port et sa bataille)
	await _partie.nouvelle_partie(3)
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
	var terres := _loin_de_l_eau(cite.centre())
	verifier(terres.is_finite() and not _marine.place_valide(_partie.monde, terres)["ok"] and not camp.place_valide(r, terres)["ok"], "pas de port au milieu des terres")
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
	# une barque qui sort ne passe sous aucun des grands navires à l'ancre
	var libres := 0
	for x in q["petits"]:
		var touche := 0
		for ch in x[2]:
			for g in q["grands"]:
				var v := Vector2.from_angle(g[1]) * 81.0
				for p0 in ch:
					if Geometry2D.get_closest_point_to_segment(p0, g[0] - v, g[0] + v).distance_to(p0) < 31.0 + 8.0:
						touche += 1
		if touche == 0 and not x[2].is_empty():
			libres += 1
		print("  barque : ", x[0], x[1], " ", x[2].size(), " chemins, ", touche, " points contre une coque")
	verifier(libres == q["petits"].size(), "les barques contournent les grands navires")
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
	_etat.reserve.merge({"voile": 30, "cordelette": 90, "bronze": 60, "fer": 60, "poudre_noire": 12}, true)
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
		if carte.eau_a(s["p"]) == 0:
			au_sec += 1
			if au_sec < 4:
				print("  à terre : ", s["p"], " ", s, " mouillage ", m.mouillage(m.navires()[0]), " ponton ", q["b"])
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
	verifier(int(_etat.reserve["bronze"]) == bronze - 14 and int(_etat.reserve.get("poudre_noire", 0)) == 4, "ses canons coûtent du bronze et de la poudre")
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

	# --- par la mer, pour commercer
	var k: Node = d.caravanes
	maitriser(["ecriture", "commerce_etain", "lance_bronze", "armee", "traites"])
	var chez: String = joints.reduce(func(a, b): return b if _marine.longueur(m.ligne(b)) > _marine.longueur(m.ligne(a)) else a)      # le plus loin : le voyage dure assez
	d.voisin(chez)["relation"] = 40.0
	d.voisin(chez)["guerre"] = false
	cite.fixer("marin", 40)
	_etat.cite["population"] = 700.0
	cite._memo.clear()
	verifier("mer" in k.moyens(chez) and m.refus(chez) == "", "on peut partir par la mer vers %s %s" % [d.voisin(chez)["nom"], m.refus(chez)])
	verifier(m.charge(1) == 65 or m.charge(1) == 50 or m.charge(1) == 30, "la plus grande cale : %d" % m.charge(1))
	var donne := {"par": "mer", "emporte": "bois", "rapporte": k.demandables(d.voisin(chez)).filter(func(x): return x != "bois")[0], "chars": 2, "escorte": 0}
	var bois: int = cite.stock("bois")
	verifier(d.agir(chez, "caravane", 0, donne), "deux navires lèvent l'ancre")
	var x: Dictionary = d.etat()["envois"][-1]
	x.erase("brigands")
	verifier(x["par"] == "mer" and x["navires"].size() == 2 and cite.stock("bois") < bois, "ils emportent %d bois" % (bois - cite.stock("bois")))
	verifier(m.navires().filter(func(n): return not m.en_voyage(n).is_empty()).size() == 2, "ils ne sont plus à quai")
	var fl: Node2D = m.flotte
	var terre := 0
	var saut := 0.0
	var ici := {}
	for i in int(float(x["d"]) * 2.0) - 1:
		x["t"] = float(i)
		k.convois._temps[str(x["k"])] = float(i)
		for j in 2:
			var v: Dictionary = fl.ou("n:%d" % int(x["navires"][j]))
			terre += 0 if carte.eau_bloque(v["p"]) else 1
			if ici.has(j):
				saut = maxf(saut, ici[j].distance_to(v["p"]))
			ici[j] = v["p"]
	verifier(terre == 0 and saut < 140.0, "ils vont et viennent sans toucher terre ni sauter (%d u par seconde au plus)" % saut)
	x["t"] = 0.0
	for i in 400:
		d.compter(PAS)
		if not d.etat()["envois"].has(x):
			break
	verifier(not d.etat()["envois"].has(x) and m.a_quai().size() >= 3, "ils rentrent au port avec leur cargaison")

	# --- des pirates
	d.agir(chez, "caravane", 0, donne)
	x = d.etat()["envois"][-1]
	x["brigands"] = {"t": 5.0, "n": 6, "u": 0.5}
	for i in 7:
		d.compter(PAS)
	verifier(x.has("assaut") and not fl._pirate(x).is_empty(), "des pirates les abordent")
	d.etat()["envois"].clear()

	# --- la guerre par la mer
	carte.placer_objet("caserne", cite.centre() + Vector2(-120, 60))
	cite._memo.clear()
	cite.fixer("soldat", 20)
	d.etat()["soldats"] = 20.0
	verifier(m.troupe_max() >= 20, "nos navires portent %d soldats" % m.troupe_max())
	verifier(m.force_pour(20) > 0.0 and d.chance(d.voisin(chez), "piller", 20, m.force_pour(20)) > d.chance(d.voisin(chez), "piller", 20), "leurs canons ajoutent %d de force" % m.force_pour(20))
	verifier(d.agir(chez, "piller", 20, {"par": "mer"}), "la flotte de guerre part %s" % d.refus(chez, "piller"))
	x = d.campagne()
	verifier(x["navires"].any(func(z): return m.navire(z)["canons"]), "le galion en est")
	for i in 400:
		d.compter(PAS)
		if x.has("fait"):
			break
	verifier(float(x.get("halte", 0.0)) > 0.0, "ses canons battent la ville")
	for i in 400:
		d.compter(PAS)
	verifier(d.campagne().is_empty() and not m.a_quai().is_empty(), "elle revient au port")

	# --- ils viennent par la mer
	for cle in d.voisins():
		d.voisin(cle)["guerre"] = cle == chez
		d.voisin(cle)["relation"] = -80.0 if cle == chez else 30.0
		d.voisin(cle)["treve"] = 0.0
		d.voisin(cle)["perdus"] = 0.0
	verifier(m.peut_venir(chez), "ils savent venir par la mer")
	_marine.conf()["guerre"]["part"] = 1.0
	var n0: int = m.navires().size()
	cite.perils.commencer("attaque")
	var a: Dictionary = cite.perils.actif()
	verifier(a.get("par", "") == "mer", "leur flotte est annoncée")
	var ancres: Array = fl._ancrages(a)
	verifier(ancres.size() == fl._combien(a) and ancres.all(func(z): return carte.eau_bloque(z[0])), "%d navires ennemis jettent l'ancre au large" % ancres.size())
	verifier(d.rapport_de_defense(a) > d.rapport_de_defense(a.merged({"par": "route"}, true)), "nos navires de guerre défendent le port")
	for i in 130:
		cite.perils.compter(PAS)
		if a["issue"] != "":
			break
	verifier(a["issue"] == "gagne" and a.has("coule"), "ils sont repoussés, un navire coule : " + str(a.get("texte", "")))
	verifier(m.navires().size() == n0, "nous n'en perdons aucun")
	verifier(m.epaves().size() == 1 and fl._ennemi(0).is_empty() and fl._voulus().has("c:%d" % int(m.epaves()[0]["k"])), "on le voit sombrer, et il ne repart pas")
	await _les_naufrages(m)
	a.merge({"par": "mer", "issue": "", "k": 99}, true)
	var dit: String = m.apres_le_combat(a, false)
	verifier(m.navires().size() >= n0 - 1, "une défaite coûte un navire au plus" + dit)
	for i in 30:
		cite.perils.compter(PAS)

	# --- leurs marchands
	d.voisin(chez)["guerre"] = false
	d.voisin(chez)["relation"] = 40.0
	d.etat()["envois"].clear()
	d.etat()["demande"] = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	k.faire_venir(chez, rng, "mer")
	x = d.etat()["envois"][-1]
	verifier(x.has("navire") and not x.has("navires"), "un navire de chez eux fait voile vers nous")
	for i in 400:
		d.compter(PAS)
		if d.demande().get("id", "") == "marche":
			break
	k.convois._temps[str(x["k"])] = float(x["d"])
	verifier(d.demande().get("id", "") == "marche" and fl._visiteur(x).get("quai", false), "il s'amarre et propose son marché")
	d.agir(chez, "oui")

	# --- la sauvegarde
	var lignes: Dictionary = _etat.cite["marine"]["lignes"].duplicate(true)
	_partie.sauvegarder()
	var copie: Dictionary = _etat.lire_sauvegarde()
	await _partie.charger(copie)
	await images(5)
	verifier(_etat.cite["marine"]["navires"].size() >= 3 and _etat.cite["marine"]["navires"].any(func(n): return n["canons"]) and _etat.cite["marine"]["lignes"].size() == lignes.size(), "navires, canons et lignes sont gardés")
	_etat.effacer_sauvegarde()
	print("RÉUSSI" if _ok else "ÉCHEC")
	quit(0 if _ok else 1)


## Un point dont l'eau est à plus de 200 unités de tous côtés.
## Chaque navire a ses façons de couler, avec leurs images et leurs gens ; l'épave finit par disparaître.
func _les_naufrages(m: Node) -> void:
	var d: Dictionary = root.get_node("Donnees").marine_naufrages
	for t in _marine.conf()["navires"]:
		var f: Dictionary = d["navires"].get(t["id"], {})
		verifier(f.size() >= 2, "%s : %d façons de couler" % [t["nom"], f.size()])
		for nom in f:
			var suites := ["", "_dessous"] + (["_canons"] if t.has("canons") else [])
			var la: bool = suites.all(func(s): return ResourceLoader.exists("res://assets/sprites/marine/naufrages/%s_%s%s.png" % [t["id"], nom, s]))
			verifier(la and f[nom]["dessus"].size() == f[nom]["dessous"].size() and f[nom]["dessus"].size() > 24 and not f[nom]["gens"].is_empty(),
				"%s, %s : %d images" % [t["nom"], nom, f[nom]["dessus"].size()])
	for t in _marine.conf()["navires"]:
		for tour in 2:
			var b: Node2D = m.flotte.Navire.new()
			root.add_child(b)
			b.configurer(t["id"], 3)
			for i in 12:
				b.montrer({"p": Vector2.ZERO, "cap": 2.0 + tour, "canons": tour == 1 and t.has("canons"), "coule": i * 1.8, "graine": tour * 7 + i / 12, "blason": 0}, 0.1)
				await process_frame
			verifier(b.naufrage != null and absf(angle_difference(b.cap, 2.0 + tour)) < 2.4, "%s sombre après avoir tourné" % t["nom"])
			b.free()
	var e: Dictionary = m.etat()["epaves"][0]
	e["a"] = float(e["a"]) - load("res://scripts/naufrage.gd").duree() - 1.0
	verifier(m.epaves().is_empty(), "puis l'eau se referme")


func _loin_de_l_eau(de: Vector2) -> Vector2:
	for d in range(100, 1600, 60):
		for i in 16:
			var p := (de + Vector2.from_angle(TAU * i / 16.0) * d).round()
			var sec := true
			for k in 16:
				for e in [40, 80, 120, 160, 200]:
					if _partie.monde.eau_a(p + Vector2.from_angle(TAU * k / 16.0) * e) != 0:
						sec = false
			if sec:
				return p
	return Vector2(INF, INF)
