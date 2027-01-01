extends SceneTree
## Le chemin de fer (docs/industriel.md) : des rails tirés du doigt d'une gare à un arrêt, payés au tronçon,
## un train qui va et vient, l'arrêt desservi qui rend davantage, le commerce par le rail.
## Usage : godot --headless --path . -s tests/test_chemin_de_fer.gd

const Aide := preload("res://tests/aide_cite.gd")
const AideCaravanes := preload("res://tests/aide_caravanes.gd")
var _partie: Node
var _ok := true
var E: Node
var T: Node
var D: Node


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_fer_test.json"
	E.effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred()


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func navette() -> Dictionary:
	var n: Dictionary = _partie.monde.cite.voies._navettes
	return n.values()[0] if not n.is_empty() else {}


func images(n: int) -> void:
	for i in n:
		await process_frame


func maitriser(id: String) -> void:
	for pere in D.technologies_par_id[id].get("prerequis", []):
		maitriser(pere)
	T.maitriser(id)


func _ligne(a: Vector2, b: Vector2, creux := 0.0) -> PackedVector2Array:
	var res := PackedVector2Array()
	for i in 60:
		res.append(a.lerp(b, i / 59.0) + Vector2(0, creux * sin(i / 59.0 * PI)))
	return res


func _jouer() -> void:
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
	maitriser("machine_vapeur")
	maitriser("commerce_etain")
	var cite: Node = carte.cite
	if not cite.existe():
		cite.fonder()
	cite.set_process(false)
	await images(80)
	var v: Node = cite.voies
	var c: Vector2 = cite.centre()

	# --- le savoir et l'outil
	cite.partie.ouvrir_vue_haute()
	await images(3)
	hud.vue_cite.choisir("route")
	await images(3)
	verifier(not v.connue() and not hud.vue_cite._sorte.visible, "avant le savoir, « Route » ne propose que la route")
	T.maitriser("chemin_de_fer")
	hud.fermer_panneau()                 # la fiche du savoir
	await images(3)
	verifier(v.connue() and hud.vue_cite._sorte.visible, "après, elle propose aussi la voie ferrée")
	hud.vue_cite.choisir("voie_ferree")
	await images(3)
	verifier(hud.vue_cite._sorte.visible and hud.vue_cite.outil == "voie_ferree", "on la prend en main")
	hud.vue_cite.choisir("")
	cite.partie.fermer_vue_haute()

	# --- le tracé
	var gare: Node = carte.placer_objet("gare", (c + Vector2(-260, 235)).round())
	var mine: Node = carte.placer_objet("houillere", (c + Vector2(420, 250)).round())
	await images(3)
	var quai: Vector2 = gare.position + Vector2(0, 17)
	verifier(v.preparer(_ligne(quai, quai + Vector2(60, 0)), [])["pts"].size() < int(v.conf()["points_min"]) and v.tracer(_ligne(quai, quai + Vector2(60, 0))) == 0, "trop court, rien n'est tracé")
	E.invite = true
	var demandes := []
	var noter := func(quoi, args, _r): demandes.append([quoi, args])
	E.pour_hote.connect(noter)
	v.tracer(_ligne(quai + Vector2(20, 12), mine.position + Vector2(-15, 25), 90.0))
	E.pour_hote.disconnect(noter)
	E.invite = false
	verifier(v.toutes().is_empty() and demandes.size() == 1, "à plusieurs, un invité demande sa ligne à l'hôte (%s)" % [demandes.map(func(x): return x[0])])
	var n: int = v.tracer(_ligne(quai + Vector2(20, 12), mine.position + Vector2(-15, 25), 90.0))
	verifier(n > 30, "la ligne se trace (%d points)" % n)
	var r: Dictionary = v.toutes()[0]
	var pts: PackedVector2Array = cite.trait_de(r)
	verifier(pts[0].distance_to(quai) < 2.0 and pts[-1].distance_to(mine.position + Vector2(0, 17)) < 12.0, "ses deux bouts se calent devant les quais")
	var virage := 0.0
	for i in range(2, pts.size()):
		virage = maxf(virage, absf((pts[i] - pts[i - 1]).angle_to(pts[i - 1] - pts[i - 2])))
	verifier(virage < 0.5, "sans virage sec (%.0f degrés au plus)" % rad_to_deg(virage))
	verifier(not v.en_service() and v.desservis().is_empty(), "tant qu'elle n'est pas posée, rien ne roule")

	# --- la pose
	verifier(not v.avancer(func(_id): return false) and int(r["fait"]) == 0 and cite.manque.has("fer"), "sans fer, les bâtisseurs attendent et le disent")
	var pris := {}
	var puiser := func(id):
		pris[id] = int(pris.get(id, 0)) + 1
		return true
	while v.avancer(puiser):
		pass
	verifier(pris == {"fer": v.troncons(n), "bois": v.troncons(n)}, "elle coûte ce qui est annoncé (%s)" % [pris])
	var gene: Array = carte.autour(pts[pts.size() / 2], 60.0).filter(func(o): return cite.naturel(o) and o.rayon_solide > 0.0 and o.position.distance_to(pts[pts.size() / 2]) < 20.0)
	verifier(gene.is_empty(), "plus un arbre sur les rails")
	verifier(v.en_service() and v.desservis().values() == ["houillere"], "en service, le train dessert la houillère")
	verifier(v.sous(pts[10]) == r and cite.dans_un_quartier(pts[10]), "rien ne se bâtit ni ne repousse dessus")

	# --- la navette
	h.position = c
	var etapes := {}
	var loin := 0.0
	var saut := 0.0
	var avant := -1.0
	for i in 2400:
		v._process(0.05)
		var nv: Dictionary = navette()
		if nv.has("s"):
			etapes[nv["etape"]] = true
			loin = maxf(loin, nv["s"])
			if avant >= 0.0:
				saut = maxf(saut, absf(nv["s"] - avant))
			avant = nv["s"]
		if int(nv.get("n", 0)) > 0:
			break
	verifier(etapes.size() == 4 and int(navette().get("n", 0)) == 1, "le train part, s'arrête à la mine et revient")
	verifier(loin >= v.au_sol(pts)[-1] - 1.0 and saut < 64.0 * 0.05 + 0.1, "jusqu'au bout de la voie, sans jamais sauter (%.1f u au plus)" % saut)
	v._process(0.05)
	verifier(v._trains.size() == 1 and v._trains.values()[0].size() == 5, "une locomotive, son tender et trois wagons")
	for i in 400:
		v._process(0.05)
		if navette()["etape"] == 1 and navette()["v"] > 20.0:
			break
	var sons: Node = root.get_node("Sons")
	verifier(sons._moments.has("train_part"), "on l'a entendu quitter la gare")
	var loco: Node2D = v._trains.values()[0][0]
	var oreille := func(p: Vector2): return v.en_marche().reduce(func(x, t): return maxf(x, sqrt(t[0]) * sons._le_plus_proche(t[1], p, 320.0)), 0.0)
	verifier(oreille.call(loco.position) > 0.5 and oreille.call(loco.position + Vector2(0, 2000)) == 0.0, "il s'entend rouler de près, plus du tout au loin")
	verifier(sons._scene("train", 1e5) > 0.0 and sons._scene("vapeur", 1e5) == 0.0, "l'ambiance le suit, et aucun vapeur ne passe")
	var bateau: Node2D = load("res://scripts/navire.gd").new()
	bateau.type = "vapeur"
	var vapeur: bool = bateau.a_vapeur()
	bateau.type = "cogue"
	verifier(vapeur and not bateau.a_vapeur(), "seul le vapeur à roues a une machine")
	bateau.free()
	h.position = v.place(navette()["pts"], navette()["cumul"], navette()["s"] + 90.0)
	for i in 160:
		v._process(0.05)
	verifier(navette()["v"] == 0.0 and navette()["etape"] == 1 and v.place(navette()["pts"], navette()["cumul"], navette()["s"]).distance_to(h.position) > 5.0, "il s'arrête devant qui se tient sur la voie")
	verifier(v.en_marche().is_empty(), "arrêté, il se tait")
	h.position = c

	# --- le commerce
	var k: Node = cite.diplomatie.caravanes
	k.set_process(false)
	for i in 6:
		cite.diplomatie.etat()["messager"] = 0.0
		for j in 60:
			cite.diplomatie.compter(1.0)
	var chez := ""
	for x in cite.diplomatie.voisins():
		k.finir(x)
		var i: Dictionary = k.itineraire(x)
		if i["etat"] == "pont":
			AideCaravanes.ouvrir_la_route(_partie, x)
			i = k.itineraire(x)
		if i["etat"] == "pret" and (chez == "" or i["longueur"] < k.itineraire(chez)["longueur"]):
			chez = x
	verifier(chez != "", "un voisin est joignable")
	if chez != "":
		verifier(not "fer" in k.moyens(chez), "sans rails jusqu'à lui, pas de train")
		k.finir(chez)                      # un pont bâti pour un autre a remis les chemins en question
		var route: PackedVector2Array = k.itineraire(chez)["pts"]
		var ville: Dictionary = cite.diplomatie.voisin(chez)
		# la ligne suit la piste, ajoutée d'un bloc : le tracé au doigt est vérifié plus haut
		var ligne := PackedVector2Array([quai])
		for p in route:
			if p.distance_to(ligne[-1]) > 10.0:
				ligne.append(p)
		var plat := []
		for p in ligne:
			plat.append_array([p.x, p.y])
		v.toutes().append({"k": 77, "pts": plat, "fait": ligne.size()})
		cite._memo.clear()
		verifier(v.reseau()["chemins"].has(chez) and v.reseau()["chemins"].size() == 2, "la ligne vers %s est du même réseau" % ville["nom"])
		verifier("fer" in k.moyens(chez), "on peut partir par le rail")
		ville["relation"] = 40.0
		E.reserve["bois"] = 400
		var donne := {"par": "fer", "emporte": "bois", "rapporte": k.demandables(ville).filter(func(x): return x != "bois")[0], "chars": 3, "escorte": 0}
		hud._ouvrir("voisins", {"v": chez, "page": "caravane", "par": "fer"})
		await images(4)
		verifier(hud._panneau.size.y <= hud._taille_ecran().y, "la fenêtre du départ tient sur l'écran (%s)" % hud._panneau.size)
		hud.fermer_panneau()
		verifier(cite.diplomatie.agir(chez, "caravane", 0, donne), "le train de commerce part %s" % cite.diplomatie.refus(chez, "caravane"))
		var envois: Array = cite.diplomatie.etat()["envois"]
		verifier(envois.size() == 1 and envois[0].get("par", "") == "fer" and not envois[0].has("brigands"), "aucun brigand ne l'attend")
		k.convois._process(0.1)
		v._process(0.1)
		verifier(v._trains.size() == 1 and v._trains.keys()[0].begins_with("e") and v._trains.values()[0].size() == 5, "il porte trois wagons, et la navette lui laisse la voie %s" % [v._trains.keys()])
		v.retirer(v.toutes()[1])
		verifier(v.toutes().size() == 2, "on ne démonte pas la voie sous un train")
		envois.clear()
		k.convois._process(0.1)
		v.retirer(v.toutes()[1])

	# --- garder et démonter
	_partie.sauvegarder()
	var copie: Dictionary = E.lire_sauvegarde()
	await _partie.charger(copie)
	await images(20)
	cite = _partie.monde.cite
	v = cite.voies
	cite.set_process(false)
	v._process(0.1)
	verifier(v.en_service() and v.finie(v.toutes()[0]), "partie rouverte, elle est toujours en service")
	var fer := float(E.cite["stock"].get("fer", 0.0))
	v.retirer(v.toutes()[0])
	v._process(0.1)
	verifier(float(E.cite["stock"]["fer"]) - fer == v.troncons(n) and v._trains.is_empty() and v.desservis().is_empty(), "démontée, elle rend son fer et le train s'en va")
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	E.effacer_sauvegarde()
	quit(0 if _ok else 1)
