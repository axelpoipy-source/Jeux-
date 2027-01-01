extends SceneTree
## La force à gérer : la machine à vapeur et son arbre de transmission (data/vapeur.json), la centrale et ses lignes
## (data/courant.json). Ce qui est touché est servi, le reste attend ; priorités, extinction, combustible, fenêtres.
## Usage : godot --headless --path . -s tests/test_energie.gd

var _echecs := 0
var _p: Node
var aide: GDScript = load("res://tests/aide_cite.gd")


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_energie.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	_jouer.call_deferred()


func verifier(ok: bool, texte: String) -> void:
	print(("ok " if ok else "ÉCHEC ") + texte)
	if not ok:
		_echecs += 1


func images(n: int) -> void:
	for i in n:
		await process_frame


func _jouer() -> void:
	var etat = root.get_node("Etat")
	var techno = root.get_node("Technologies")
	var d = root.get_node("Donnees")
	await images(3)
	await _p.nouvelle_partie(11)
	await images(10)
	for id in techno.etats:
		techno.etats[id]["etat"] = "maitrisee"
	_p.monde.placer_objet("feu_tribu", (_p.humain.position + Vector2(40, 0)).round())
	etat.gestion_tribu = true
	etat.etat_tribu = 100.0
	var cite: Node = _p.monde.cite
	await images(80)
	if not cite.existe():
		cite.fonder()
	for id in ["houille", "petrole", "fer", "bois", "cable", "acier"]:
		etat.reserve[id] = 0

	# --- la vapeur : une rue d'usines, une machine, un arbre
	var v: Node = cite.vapeur
	aide.tracer(cite, "usines", aide.site(cite, "usines", Vector2(300, 130), [160, 600]))
	for l in cite.lots():
		if l["t"] == "usines":
			l["r"] = "batir_filature" if int(l["k"]) % 2 else "batir_atelier_machines"
			l["v"] = ""
			cite._indexer(l)
			cite._dessiner(l)
	cite._apres_changement()
	var ateliers: Array = v.clients()
	verifier(ateliers.size() >= 2, "les usines de la cité attendent un arbre (%d)" % ateliers.size())
	verifier(cite.fabriques().all(func(f): return f["elan"] == 1.0), "sans machine, elles vont à leur pas")
	var bout: PackedVector2Array = cite.trait_de(etat.cite["quartiers"][0])
	var machine: Node = _poser("batir_salle_machine", bout[0] - Vector2(100, 0))
	etat.reserve["houille"] = 30
	v.compter(1.0)
	var seuls: int = v.etat()["servis"].size()
	verifier(seuls < ateliers.size(), "sans arbre, la machine ne fait tourner que ce qui la touche (%d)" % seuls)
	etat.reserve["houille"] = 30
	v.etat()["du"] = {}
	aide.relier(cite, "arbre_transmission")
	verifier(not v.lignes.toutes().is_empty(), "un arbre part de la machine")
	v.compter(1.0)
	var b: Dictionary = v.etat()["bilan"]
	verifier(v.tourne(machine) and etat.reserve["houille"] == 27, "elle brûle trois de houille par journée (%d)" % etat.reserve["houille"])
	verifier(v.etat()["servis"].size() > seuls, "l'arbre entraîne des ateliers (%d sur %d)" % [v.etat()["servis"].size(), ateliers.size()])
	var demande: float = ateliers.reduce(func(s, x): return s + float(x["b"]["demande"]), 0.0)
	verifier(b["veut"] > demande, "l'arbre mange des chevaux en frottements (%.1f pour %.0f)" % [b["veut"], demande])
	cite._memo.clear()
	verifier(cite.fabriques().any(func(f): return f["elan"] > 1.0), "les ateliers entraînés travaillent plus vite")
	await images(70)
	verifier(v.lignes._appuis.values().any(func(a): return a.size() >= 2) and not v.lignes._liens.is_empty(), "l'arbre est sur ses colonnes, ses courroies descendent")
	var servi: String = v.etat()["servis"][0]
	v.regler(servi, 2)
	verifier(not v.sert(servi), "un atelier débrayé ne prend plus rien")
	v.regler(servi, 0)
	verifier(v.sert(servi), "et repart quand on l'embraye")
	v.regler(v.cle_de(machine), 0)
	verifier(not v.tourne(machine) and v.etat()["servis"].is_empty(), "on peut éteindre la machine")
	await images(40)
	verifier(not machine.sprite.is_playing(), "son volant s'arrête")
	v.regler(v.cle_de(machine), 1)
	verifier(v.tourne(machine), "et la rallumer")
	etat.reserve["houille"] = 4
	v.compter(0.1)
	verifier(v.autonomie(v.sources()[0]) < 2.0 and v.etat().get("alerte", false), "on est prévenu quand la houille va manquer")
	etat.reserve["houille"] = 0
	v.compter(1.0)
	verifier(not v.tourne(machine), "plus de houille : tout s'arrête")

	# --- le courant : relié ou pas, qui d'abord
	var c: Node = cite.courant
	etat.cite["population"] = 1000.0
	etat.cite["courant"] = {"v": 1}
	var maisons: int = aide.tracer(cite, "maisons", aide.site(cite, "maisons", Vector2(260, 130), [160, 700]))
	for l in cite.lots():
		if l["t"] == "maisons":
			l["r"] = "batir_immeuble"
			l["v"] = ""
			cite._indexer(l)
			cite._dessiner(l)
	cite._apres_changement()
	verifier(maisons > 0, "une rue d'immeubles")
	var centrale: Node = _poser("batir_centrale_electrique")
	etat.reserve["houille"] = 100
	var fonderie: Node = _poser("batir_fonderie_aluminium")
	c.compter(0.1)
	var seule: float = c.part()
	aide.relier(cite, "ligne_electrique")
	c.compter(0.1)
	verifier(c.part() == 1.0 and not c.coupe(fonderie), "la ligne tirée, rues et fonderie ont le courant (%.2f avant)" % seule)
	verifier(c.sous_tension(c.trait_milieu()) if c.has_method("trait_milieu") else c.sous_tension(centrale.position), "le courant se sent près de la centrale")
	verifier(not c.sous_tension(centrale.position + Vector2(9000, 0)), "et pas au bout du monde")
	etat.cite["population"] = 3800.0
	c.compter(0.1)
	verifier(not c.coupe(fonderie) and c.part() < 1.0, "quand il en manque, les bâtiments passent d'abord (%.2f)" % c.part())
	c.regler(c.cle_de(fonderie), 1)
	c.regler("rues", 0)
	verifier(c.coupe(fonderie) and c.part() == 1.0, "les rues d'abord, si on le veut")
	c.regler("rues", 2)
	verifier(c.part() == 0.0 and not c.coupe(fonderie), "couper les rues laisse tout aux usines")
	c.regler("rues", 1)
	etat.cite["population"] = 1000.0
	for r in c.lignes.toutes().duplicate():
		c.lignes.retirer(r)
	c.compter(0.1)
	verifier(c.part() == seule and c.part() < 1.0, "la ligne retirée, la ville s'éteint")
	verifier(float(etat.cite["stock"].get("cable", 0)) > 0.0, "ses câbles reviennent aux matières de la cité")

	# --- une ligne se paie tronçon par tronçon
	etat.cite["stock"]["cable"] = 1.0
	etat.cite["stock"]["acier"] = 1.0
	etat.reserve["cable"] = 0
	etat.reserve["acier"] = 0
	var m: Rect2 = c.sources()[0]["r"]
	var faite := false
	for i in 8:
		var de: Vector2 = c.bord(m.grow(20.0), m.get_center() + Vector2.from_angle(TAU * i / 8.0) * 400.0)
		faite = faite or c.lignes.tracer(PackedVector2Array([de, de + Vector2.from_angle(TAU * i / 8.0) * 320.0])) > 15
	verifier(faite, "une ligne se dessine")
	var r: Dictionary = c.lignes.toutes()[0]      # la première dessinée d'abord
	c.lignes.avancer(cite._puiser)
	verifier(int(r["fait"]) == 10, "un câble et un acier : dix pas de ligne (%d)" % r["fait"])
	verifier(not c.lignes.avancer(cite._puiser) and cite.manque.has("cable"), "plus de câble : elle attend, et le dit")

	# --- une partie d'avant les lignes : ses centrales servent encore toute la ville
	for q in c.lignes.toutes().duplicate():
		c.lignes.retirer(q)
	etat.cite["courant"] = {"usines": true, "part": 1.0, "du": {}}
	c.compter(0.1)
	verifier(c.part() == 1.0 and not c.coupe(fonderie), "une ville d'avant les lignes garde son courant")
	etat.cite["courant"] = {"v": 1}
	c.compter(0.1)

	await _soleil(c, centrale, fonderie, etat)
	etat.cite["courant"] = {"v": 1}
	c.compter(0.1)

	# --- les fenêtres
	for nom in ["vapeur", "courant"]:
		_p.hud._ouvrir(nom)
		await images(4)
		var boite: Node = _p.hud._panneau
		verifier(boite != null and _metas(boite, "source").size() == 1, "%s : sa source dans la fenêtre" % nom)
		verifier(_metas(boite, "client").size() >= 2, "%s : ceux qu'elle sert (%d)" % [nom, _metas(boite, "client").size()])
		var reseau: Node = cite.get(nom)
		var cle: String = reseau.sources()[0]["cle"]
		_metas(boite, "regler").filter(func(x): return x.get_meta("regler") == cle)[0].pressed.emit()
		verifier(not reseau.allumee(reseau.sources()[0]), "%s : son bouton l'éteint" % nom)
		await images(4)
		_p.hud.fermer_panneau()
	_p.hud._ouvrir("courant")
	await images(4)
	_metas(_p.hud._panneau, "tirer")[0].pressed.emit()
	await images(4)
	verifier(_p.hud.vue_cite.outil == "ligne_electrique", "« Tirer une ligne » met la ligne en main")

	# --- rien ne manque en créatif
	etat.creatif = true
	c.compter(0.1)
	verifier(not c.coupe(fonderie), "en créatif, le courant ne manque jamais")
	etat.creatif = false
	print("RÉUSSI" if _echecs == 0 else "ÉCHOUÉ (%d)" % _echecs)
	etat.effacer_sauvegarde()
	quit(1 if _echecs else 0)


## Le champ solaire s'arrête la nuit ; la salle d'accumulateurs garde le courant du jour (coordinateur, 01/01).
func _soleil(c: Node, centrale: Node, fonderie: Node, etat: Node) -> void:
	var jour: float = etat._tribu()["duree_jour_s"]
	var cite: Node = c.cite
	etat.cite["courant"] = {"v": 1, "anciennes": []}
	var champ: Node = _poser("batir_champ_solaire")
	c.compter(0.0)
	verifier(c.etat()["jour_et_nuit"] == [c.cle_de(champ)], "le champ solaire d'une partie d'avant")
	etat.temps_jeu = jour * 10.85
	verifier(c.produit_de(_source(c, champ)) == 1500.0, "donne jour et nuit, comme avant")
	etat.cite["courant"] = {"v": 2, "anciennes": [c.cle_de(champ)], "eteints": [c.cle_de(centrale)], "nuit_dite": true}
	etat.cite["population"] = 1000.0
	c.regler(c.cle_de(fonderie), 2)
	_marcher(c, etat, jour, 10.3, 10.4)
	verifier(c.part() == 1.0, "le jour, un champ solaire éclaire mille habitants (%.2f)" % c.part())
	_marcher(c, etat, jour, 10.8, 10.82)
	verifier(c.part() == 0.0 and c.attend_le_jour(_source(c, champ)), "la nuit, il ne donne rien")
	var salle: Node = _poser("batir_salle_accumulateurs")
	c.etat()["anciennes"].append(c.cle_de(salle))
	aide.relier(cite, "ligne_electrique")
	if c.groupes().filter(func(g): return not g["sources"].is_empty()).any(func(g): return g["sources"].any(func(x): return x["o"] == salle) and not g["sources"].any(func(x): return x["o"] == champ)):
		verifier(_unir(c, champ, salle), "une ligne du champ à la salle")
	_marcher(c, etat, jour, 11.0, 11.65)
	var x := _source(c, salle)
	verifier(c.charge(x) > 300.0 and c.charge(x) <= 600.0, "le jour, les accumulateurs se remplissent (%.0f sur 600)" % c.charge(x))
	var pleine: float = c.charge(x)
	_marcher(c, etat, jour, 11.72, 11.9)
	verifier(c.part() == 1.0 and c.charge(x) < pleine, "la nuit, ils éclairent la ville (%.0f)" % c.charge(x))
	_marcher(c, etat, jour, 11.9, 11.99)
	verifier(c.part() == 1.0, "jusqu'au matin (%.0f)" % c.charge(x))
	var avant: int = etat.reserve["houille"]
	c.etat()["charge"][x["cle"]] = 600.0
	c.regler(c.cle_de(centrale), 1)
	_marcher(c, etat, jour, 12.75, 12.8)
	verifier(etat.reserve["houille"] == avant and not c.tourne(centrale), "bien remplis, ils passent avant la centrale : elle ne brûle rien")
	c.etat()["charge"][x["cle"]] = 2.0
	etat.reserve["houille"] = 200
	var tours := 0
	var allumee: bool = c.tourne(centrale)
	for i in 40:
		_marcher(c, etat, jour, 12.8 + i * 0.001, 12.801 + i * 0.001, 0.001)
		tours += int(c.tourne(centrale) != allumee)
		allumee = c.tourne(centrale)
	verifier(tours <= 1, "vides, ils laissent la centrale travailler sans se relayer (%d)" % tours)
	verifier(c.charge(x) > 2.0, "et prennent ce qu'elle a en trop (%.0f)" % c.charge(x))
	_p.hud._ouvrir("courant")
	await images(4)
	verifier(_metas(_p.hud._panneau, "source").size() == 3 and _p.hud._panneau.find_children("Charge", "", true, false).size() == 1, "la fenêtre montre leur charge")
	_p.hud.fermer_panneau()
	await images(2)
	for q in c.lignes.toutes().duplicate():
		c.lignes.retirer(q)
	for o in [champ, salle]:
		_p.monde.retirer_objet(o)
	await images(2)


func _source(c: Node, o: Node) -> Dictionary:
	return c.sources().filter(func(x): return x["o"] == o)[0]


## Compte la cité d'un instant à l'autre (en journées), pas à pas.
func _marcher(c: Node, etat: Node, jour: float, de: float, a: float, pas := 0.01) -> void:
	var t := de
	while t < a:
		t += pas
		etat.temps_jeu = jour * t
		c.compter(pas)


func _unir(c: Node, a: Node, b: Node) -> bool:
	var ra: Rect2 = _source(c, a)["r"]
	var rb: Rect2 = _source(c, b)["r"]
	var p: Vector2 = c.bord(ra.grow(20.0), rb.get_center())
	return not aide.tirer(c.cite, "ligne_electrique", PackedVector2Array([p, c.bord(rb.grow(20.0), ra.get_center())])).is_empty()


func _metas(n: Node, nom: String) -> Array:
	return n.find_children("*", "", true, false).filter(func(x): return x.has_meta(nom) and not x.is_queued_for_deletion())


func _poser(recette: String, pres := Vector2.INF) -> Node:
	var rec: Dictionary = _p.camp.recette(recette)
	_p.camp._maj_rayon_cite()             # la cité vient de grandir
	var p: Vector2 = _p.camp.proposer_place(rec) if pres == Vector2.INF else _p.camp.proposer_place(rec, pres)
	verifier(not is_nan(p.x), "une place pour %s" % rec["place_objet"])
	return _p.monde.placer_objet(rec["place_objet"], p)
