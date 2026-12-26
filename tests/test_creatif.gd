extends SceneTree
## Mode créatif (demande d'Axel, 23/12 : « comme dans Minecraft ») : tout est connu et sans fin, rien ne
## blesse, tout se pose et s'efface ; sa sauvegarde ne touche jamais celle de la survie ; et la survie
## garde ses règles.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_creatif.gd

const FICHIER := "user://sauvegarde_test_mode.json"

var _ok := true
var _refus := ""        # pourquoi la dernière chose n'a pas pu être posée
var p: Node
var E: Node
var D: Node
var T: Node
var C: GDScript


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	_ok = _ok and cond


func _initialize() -> void:
	E = root.get_node("Etat")
	D = root.get_node("Donnees")
	T = root.get_node("Technologies")
	C = load("res://scripts/creatif.gd")
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	E.FICHIER_SAUVEGARDE = FICHIER
	_jouer()


## Attend secondes de jeu, ou que quand soit vrai.
func _attendre(secondes: float, quand := Callable()) -> void:
	var t := 0.0
	while t < secondes and not (quand.is_valid() and quand.call()):
		await process_frame
		t += root.get_process_delta_time()


func _poser(objets: Array, d: Vector2) -> Node:
	p.commencer_placement(C.a_poser(objets))
	if p.hud.trace.actif:            # une clôture se trace, section par section
		var fin: Node = p.monde.places[-1]
		var tr: Control = p.hud.trace
		tr.neuf = {}
		tr._trait = []
		tr._ajouter(load("res://scripts/enceinte.gd").case_de(p.humain.position + d))
		tr._changer()
		tr.valider()
		tr.arreter()
		return p.monde.places[-1] if p.monde.places[-1] != fin else null
	p.placement["pos"] = (p.humain.position + d).round()
	var v: Dictionary = C.place_valide(p, p.placement["recette"], p.placement["pos"])
	_refus = "%s %s" % [v["raison"], v["gene"].def["id"] if v.get("gene") else ""]
	var avant: Node = p.monde.places[-1]
	p.valider_placement()
	p.annuler_placement()
	return p.monde.places[-1] if p.monde.places[-1] != avant else null


func _jouer() -> void:
	for f in [FICHIER, FICHIER.replace(".json", "_creatif.json")]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	var option: bool = E.option("creatif")
	await _attendre(0.2)
	await p.nouvelle_partie(7)
	await _attendre(0.3)
	_survie()
	p.sauvegarder()
	var en_survie := FileAccess.get_file_as_string(FICHIER)
	p._prendre_mode(true)
	C.commencer()
	_tout_est_a_soi()
	_catalogue()
	await _poser_et_effacer()
	await _sans_danger()
	await _gestes()
	await _rien_ne_s_epuise()
	await _chez_soi()
	_le_monde()
	await _cite()
	await _sauvegardes(en_survie)
	await _apres_la_pose()
	await _fenetres()
	E.effacer_sauvegarde()
	E.FICHIER_SAUVEGARDE = FICHIER
	E.effacer_sauvegarde()
	E.regler_option("creatif", option)
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)


func _survie() -> void:
	verifier(not E.creatif and E.quantite("bois") == 0 and not E.possede({"bois": 1}), "en survie, on ne possède que ce qu'on a trouvé")
	E.mettre("biface")
	verifier(E.quantite_sac("biface") == 0, "en survie, rien n'apparaît dans le sac")
	verifier(E.poids("pierre") > 0.0 and T.etat("bronze") != T.MAITRISEE, "en survie, les choses pèsent et les savoirs restent à découvrir")


func _tout_est_a_soi() -> void:
	verifier(D.technologies.all(func(t): return T.etat(t["id"]) == T.MAITRISEE), "tous les savoirs sont acquis")
	verifier(E.possede({"bronze": 500}) and E.retirer({"bronze": 500}) and E.possede({"bronze": 500}), "les ressources ne s'usent jamais")
	E.mettre("hache_polie")
	verifier(E.en_main() == "hache_polie", "l'objet touché vient dans la main")
	for id in D.ressources:
		E.mettre(id)
	verifier(D.ressources.keys().all(func(id): return E.quantite_sac(id) > 0) and not E.trop_charge(), "tout tient dans le sac, qui ne pèse rien")
	T.gagner(5)
	verifier(T.points == 0, "plus de points de savoir à gagner")


func _catalogue() -> void:
	for o in C.conf()["onglets"]:
		var ch: Array = C.chapitres(o)
		verifier(not ch.is_empty() and ch.all(func(c): return not c["contenu"].is_empty()), "%s : aucun chapitre vide" % o["nom"])
		verifier(ch.all(func(c): return c.has("icone") or D.objets.has(c["objet"])), "%s : chaque chapitre a son image" % o["nom"])
		for c in ch:
			for id in c.get("ids", []):
				verifier(D.objets.has(id), "%s : %s existe" % [c["nom"], id])
	var ranges := []
	for c in C.chapitres(C.conf()["onglets"][0]):
		ranges.append_array(c["contenu"].map(func(x): return x["ressource"]))
	verifier(D.ressources.keys().all(func(id): return ranges.count(id) == 1), "chaque ressource est au catalogue, une seule fois")
	var batis := []
	for c in C.chapitres(C.conf()["onglets"][1]):
		for x in c["contenu"]:
			batis.append_array(x["objets"])
	verifier(D.recettes.all(func(r): return not r.get("camp", false) or r.get("hors_menu", false) or not r.has("place_objet") or r["place_objet"] in batis), "tous les bâtiments sont au catalogue (%d)" % batis.size())
	verifier(D.recettes.all(func(r): return not r.get("interieur", false) or r["place_objet"] in batis), "tous les meubles aussi")


func _poser_et_effacer() -> void:
	var m: Node = p.monde
	# chaque chose du catalogue se pose pour de vrai, sur un terrain vidé, loin de l'entrée de la grotte
	for k in 400:
		var q: Vector2 = p.humain.position + Vector2.from_angle(k * 2.4) * (150.0 + k)
		if [Vector2.ZERO, Vector2(-100, 0), Vector2(100, 0), Vector2(0, 100), Vector2(-80, 80), Vector2(80, 80)].all(func(d): return m.eau_a(q + d) == 0) \
				and m.autour(q, 260.0).all(func(o): return not o.def.has("passage")):
			p.humain.position = q
			break
	m.suivre(p.humain.position, true)
	for o in m.autour(p.humain.position, 400.0):
		if not o.def.has("passage"):
			m.retirer_objet(o)
	var refus := []
	var poses := 0
	for o in C.conf()["onglets"].slice(1):
		for c in C.chapitres(o):
			for x in c["contenu"]:
				for id in x["objets"]:
					if D.objets[id].has("aquatique") or C._recette_de(id).has("pres_d_eau") \
							or D.objets[id].has("cloture"):      # elle se trace (tests/test_palissade.gd)
						continue
					var n := _poser([id], Vector2(0, 40))
					if n == null:
						refus.append("%s : %s" % [id, _refus])
						continue
					poses += 1
					if id != "feu_tribu":
						C.gommer(p, n)
					else:
						n.position += Vector2(0, 400)
			await process_frame
	verifier(refus.is_empty() and poses > 200, "%d choses posées puis effacées, refusées : %s" % [poses, refus])
	verifier(p.feu_tribu() != null and E.gestion_tribu, "le feu de la tribu posé fixe la tribu")
	verifier(_poser(["feu_tribu"], Vector2(60, 0)) == null, "un seul feu de la tribu")
	var arbre := _poser(["chene_1"], Vector2(0, 60))
	var maison := _poser(["maison_briques"], Vector2(0, 62))
	await process_frame
	verifier(maison != null and maison.chantier.is_empty() and not is_instance_valid(arbre), "la maison se pose finie, l'arbre lui laisse la place (%s)" % _refus)
	verifier(_poser(["maison_briques"], Vector2(10, 62)) == null, "jamais deux bâtiments l'un sur l'autre")
	verifier(_poser(["poisson"], Vector2(0, 100)) == null or m.eau_a(p.humain.position + Vector2(0, 100)) != 0, "un poisson ne se pose pas sur l'herbe")
	verifier(C.sous_la_gomme(p, maison.position - Vector2(0, 10)) == maison, "la gomme vise ce que l'on touche")
	C.gommer(p, maison)
	await process_frame
	verifier(not is_instance_valid(maison), "la gomme efface")
	var grotte: Array = m.places.filter(func(o): return is_instance_valid(o) and o.def.has("passage"))
	verifier(not grotte.is_empty() and not C.gommable(p, grotte[0]), "l'entrée d'une grotte reste")
	p.commencer_placement(C.a_poser(["chene_1", "chene_2"]))
	p.placement["pos"] = p.humain.position + Vector2(-60, 40)
	p.valider_placement()
	verifier(not p.placement.is_empty() and p.placement["recette"]["place_objet"] == "chene_2", "le plan reste en main, avec la variante suivante")
	p.annuler_placement()


func _sans_danger() -> void:
	var id: int = p.humain.membre_id
	E.membre(id)["besoins"]["sante"] = 5.0
	E.blesser(id, 1000.0, "test")
	await _attendre(0.2)
	verifier(E.vivant and E.membre(id)["besoins"].values().all(func(v): return v >= 99.0), "aucun besoin ne baisse, aucune blessure")
	C.regler("heure", 0.85)
	verifier(E.est_nuit(), "il fait nuit quand on le veut")
	verifier(not p.hud.guide.actif(), "le guide de la survie se tait")
	var loup := _poser(["loup"], Vector2(30, 0))
	await _attendre(6.0)
	verifier(is_instance_valid(loup) and loup._proie == null, "la nuit, un loup tout près n'attaque pas")
	C.gommer(p, loup)
	var mammouth := _poser(["mammouth"], Vector2(40, 0))
	verifier(mammouth.verifier()["ok"], "un mammouth se chasse seul")
	C.gommer(p, mammouth)


## L'outil vient dans la main tout seul.
func _gestes() -> void:
	E.choisir_case(E.emplacements()[0])
	E.equipement[E.case_main] = "baies"
	var arbre := _poser(["chene_1"], Vector2(16, 0))
	verifier(arbre.verifier()["ok"], "un arbre s'abat sans chercher sa hache")
	p.agir_sur(arbre)
	verifier(E.en_main_pour("abattre") != "", "la hache est venue dans la main")
	await _attendre(20.0, func(): return arbre.epuise)
	verifier(arbre.epuise, "l'arbre est abattu")


## Ce qu'on cueille reste ; ce qu'on abat ne revient pas ailleurs ; jeter vide bien le sac.
func _rien_ne_s_epuise() -> void:
	var m: Node = p.monde
	verifier(m.repousse.fiches.is_empty(), "l'arbre abattu ne reviendra pas ailleurs")
	for id in ["silex_sol", "branches_sol", "feuilles_mortes", "buisson_vert_1"]:
		var o := _poser([id], Vector2(20, 10))
		if not D.objets[id].has("action"):
			C.gommer(p, o)
			continue
		for k in 6:
			o.agir(p.humain.membre_id)
		verifier(is_instance_valid(o) and not o.is_queued_for_deletion() and o.visible and not o.epuise, "%s : on en prend autant qu'on veut, il reste là" % id)
		C.gommer(p, o)
	verifier(m.repousse.fiches.is_empty(), "rien n'attend de revenir ailleurs")
	E.mettre("bois")
	E.jeter("bois", E.quantite_libre("bois"))
	verifier(E.quantite_sac("bois") == 0 and E.possede({"bois": 50}), "le tas de rebut vide le sac, le bois reste sans fin")
	await process_frame


## On entre chez soi et on s'installe sans rien payer.
func _chez_soi() -> void:
	var m: Node = p.monde
	var dehors: Vector2 = p.humain.position
	var maison := _poser(["maison_briques"], Vector2(0, 70))
	await p.interieurs.entrer(maison)
	await _attendre(0.6)
	verifier(m.dedans(p.humain.position), "on entre dans la maison posée")
	p.commencer_placement(C.a_poser(["table_basse"]))
	verifier(p.placement["ok"], "la table a tout de suite une place (%s)" % p.placement.get("raison", ""))
	var avant: int = m.places.size()
	p.valider_placement()
	p.annuler_placement()
	verifier(m.places.size() == avant + 1, "la table est posée chez soi")
	var table: Node = m.places[-1]
	verifier(_poser(["chene_1"], Vector2(0, -10)) == null and _poser(["maison_briques"], Vector2(0, -10)) == null, "ni arbre ni maison dans la maison")
	verifier(m._tous().filter(func(o): return "def" in o and o.def["id"] == "sortie_maison").all(func(o): return not C.gommable(p, o)), "la porte ne s'efface pas")
	p.hud.basculer("camp")
	await _attendre(0.9)
	verifier(p.hud._panneau_nom == "camp" and p.hud._panneau.find_child("APoser", true, false) != null, "chez soi, Bâtiments montre la fenêtre de la maison")
	p.hud.fermer_panneau()
	C.gommer(p, table)
	await process_frame
	verifier(not is_instance_valid(table), "la gomme marche aussi chez soi")
	var ballots := func(): return m.places.filter(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion() and not o.contenu.is_empty()).size()
	var n: int = ballots.call()
	C.gommer(p, maison)
	await _attendre(0.3)
	verifier(not m.dedans(p.humain.position), "la maison effacée, on se retrouve dehors")
	verifier(ballots.call() == n, "sans laisser de ballot")
	p.humain.position = dehors


func _le_monde() -> void:
	C.regler("heure", 0.3)
	verifier(not E.est_nuit(), "le jour revient")
	for s in D.saisons["saisons"]:
		C.regler("saison", s["id"])
		verifier(E.saison()["id"] == s["id"] and is_equal_approx(E.heure(), 0.3), "saison choisie : %s" % s["id"])
	for t in D.meteo["temps"]:
		C.regler("temps", t)
		verifier(E.meteo()["id"] == t, "ciel choisi : %s" % t)
	C.regler("heure", null)
	C.regler("saison", null)
	C.regler("temps", null)
	verifier(is_equal_approx(E.temps_ciel(), E.temps_jeu), "le temps passe de nouveau")
	for a in C.epoques():
		C.regler("epoque", a["id"])
		verifier(T.age_courant() == a["id"], "époque choisie : %s" % a["nom"])
	C.regler("epoque", "prehistoire")


func _cite() -> void:
	verifier(not p.monde.cite.peut_naitre(), "pas de cité tant qu'on reste à la préhistoire")
	C.regler("epoque", "antiquite")
	verifier(p.monde.cite.peut_naitre(), "à l'Antiquité, la cité peut naître")
	verifier(not p.monde.cite.regne.peut_commencer(), "on garde toujours son personnage")
	C.regler("epoque", "prehistoire")


func _sauvegardes(en_survie: String) -> void:
	_poser(["maison_torchis"], Vector2(0, 70))
	var maisons := func(): return p.monde.places.filter(func(o): return is_instance_valid(o) and o.def["id"] == "maison_torchis").size()
	verifier(maisons.call() == 1, "une maison dans la partie créative")
	verifier(E.FICHIER_SAUVEGARDE != FICHIER, "le créatif a son propre fichier")
	await p.changer_mode()
	verifier(not E.creatif and E.quantite("bois") == 0 and T.etat("bronze") != T.MAITRISEE and maisons.call() == 0, "retour en survie : la partie est intacte")
	verifier(FileAccess.get_file_as_string(FICHIER) == en_survie, "la sauvegarde de survie n'a pas bougé")
	await p.changer_mode()
	verifier(E.creatif and T.etat("bronze") == T.MAITRISEE and maisons.call() == 1, "retour en créatif : la maison y est toujours")


func _cliquer(ecran: Vector2) -> void:
	for bas in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = bas
		e.position = ecran
		p.hud._input(e)
		p.hud._entree_placement(e)


## Ce qu'on vient de poser se voit : jamais un plan rouge par-dessus (essai du 23/12).
func _apres_la_pose() -> void:
	p.hud.fermer_panneau()
	var ici: Vector2 = Vector2.INF
	for k in 300:
		var q: Vector2 = (p.humain.position + Vector2.from_angle(k * 2.4) * (30.0 + 0.4 * k)).round()
		if C.place_valide(p, C.a_poser(["maison_torchis"]), q)["ok"]:
			ici = q
			break
	verifier(ici != Vector2.INF, "une place pour l'essai")
	# au doigt : le plan passe à côté, ou s'en va s'il n'y a plus de place
	p.hud._souris = false
	p.commencer_placement(C.a_poser(["maison_torchis"]))
	p.placement["pos"] = ici
	p.valider_placement()
	var maison: Node = p.monde.places[-1]
	verifier(maison.position == ici, "au doigt, la maison est posée")
	verifier(p.placement.is_empty() or p.placement["ok"] and p.placement["pos"] != ici, "au doigt, le plan ne reste pas dessus")
	p.annuler_placement()
	C.gommer(p, maison)
	await _attendre(0.2)
	# à la souris : il se cache jusqu'à ce qu'elle s'écarte
	p.commencer_placement(C.a_poser(["maison_torchis"]))
	var t: Transform2D = p.monde.get_canvas_transform()
	var ecran: Vector2 = t * (ici - Vector2(0, p.rect_placement().size.y / 2.0))
	_cliquer(ecran)
	await process_frame
	maison = p.monde.places[-1]
	verifier(maison.def["id"] == "maison_torchis" and maison.position.distance_to(ici) < 3.0, "à la souris, la maison est posée")
	verifier(not p.placement.is_empty() and not p.placement["fantome"].visible and not p.hud._placement_raison.visible, "le plan suivant se cache, sans refus")
	p.hud._pointeur = ecran + Vector2(200, 0)
	await process_frame
	verifier(p.placement["fantome"].visible, "il revient dès que la souris s'écarte")
	p.annuler_placement()
	C.gommer(p, maison)
	await process_frame


func _fenetres() -> void:
	E.monde_creatif.erase("vu")
	await _attendre(0.5)
	verifier(p.hud._signe, "le sac fait signe tant qu'on n'a rien ouvert")
	p.hud.basculer("sac")
	await _attendre(0.9)
	verifier(p.hud._panneau_nom == "creatif", "le sac s'ouvre sur le catalogue")
	verifier(not p.hud._signe and p.hud._bouton_sac.scale == Vector2.ONE, "puis il se calme")
	for o in C.conf()["onglets"]:
		p.hud.creatif.onglet = o["id"]
		p.hud._ouvrir("creatif")
		await _attendre(0.3)
		var g: Node = p.hud._panneau.find_child("Catalogue", true, false)
		verifier(g != null and g.get_child_count() > 0, "%s : des cases à toucher" % o["nom"])
	p.hud._panneau.find_child("Catalogue", true, false).get_child(0).pressed.emit()
	await process_frame
	verifier(p.hud._panneau == null and not p.placement.is_empty(), "toucher une bête la prend en main, prête à poser")
	p.annuler_placement()
	p.hud._ouvrir("nouvelle")
	await _attendre(0.9)
	verifier(p.hud._panneau.find_children("*", "Label", true, false).any(func(l): return l.text == C.texte("nouvelle")), "« Nouvelle » dit quelle partie sera perdue")
	p.hud.fermer_panneau()
	p.hud._ouvrir("monde_creatif")
	await _attendre(0.9)
	for b in p.hud._panneau.find_child("Saison", true, false).get_children():
		if b.has_meta("valeur") and b.get_meta("valeur") == "hiver":
			b.pressed.emit()
	verifier(E.saison()["id"] == "hiver", "la saison se choisit dans la fenêtre")
	p.hud.fermer_panneau()
