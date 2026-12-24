extends SceneTree
## Défauts relevés par le critique pendant sa longue partie (23/12), pour qu'ils ne reviennent pas :
##  - après un changement d'âge, le cadre du guide se recuit à sa taille, sans se répéter sur le texte ;
##  - deux membres de la tribu ne portent jamais le même nom ;
##  - l'annonce d'un nouvel âge attend que la fiche du savoir soit fermée ;
##  - harpon en main, la touche d'action prend le poisson, pas le caillou d'à côté ;
##  - à deux, on n'est pas une « Cité » ;
##  - les filons de fer, d'or et d'argent ont leur dessin vu de dessus ;
##  - la peau de l'atelier est vide au début d'une partie ;
##  - les braises d'un arbre brûlé sur la rive ne tombent pas à l'eau ;
##  - ce qui est à l'écran a toujours son sol, même si le chargement n'avance pas ;
##  - au bord de l'eau, la touche d'action parle au marchand et dit que le sac est plein, au lieu de boire.
## Usage : godot --headless --path . -s tests/test_longue_partie.gd

var echecs := 0
var p: Node
var E: Node
var T: Node
var D: Node


func verifier(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "ÉCHEC ") + msg)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_longue_partie.json"
	E.effacer_sauvegarde()
	E.regler_option("guide", true)
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_tout()


func _tout() -> void:
	for i in 3:
		await process_frame
	await p.nouvelle_partie(7)
	p.hud.fermer_panneau()
	_filons()
	_peche()
	_noms()
	_appellations()
	await _age()
	await _au_bord_de_l_eau()
	await _braises()
	await _sol_en_vue()
	await _peau()
	E.effacer_sauvegarde()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d" % echecs)
	quit(1 if echecs else 0)


func _filons() -> void:
	for id in ["flanc_fer", "flanc_or", "flanc_argent"]:
		var a: Dictionary = D.carte["apparence_carte"].get(id, {})
		var veines: Array = D.objets[id]["sprite"]["animations"].keys()
		verifier(not a.is_empty() and str(a["feuille"]).begins_with("sprites/carte/") and D.texture(a["feuille"]) != null, "%s : dessin vu de dessus" % id)
		verifier(veines.all(func(v): return a.get("animations", {}).has(v)), "%s : toutes ses veines" % id)


func _peche() -> void:
	var h: Node2D = p.humain
	var ici: Vector2 = h.position
	for o in p.monde.autour(ici, 120.0):
		if o.est_interactif():
			p.monde.retirer_objet(o)
	var poisson: Node = p.monde.placer_objet("poisson_saumon", ici + Vector2(40, 0))
	var caillou := ""
	for id in D.objets:
		if D.objets[id].get("action", "") == "ramasser" and D.objets[id].get("ressource", {}).has("silex"):
			caillou = id
			break
	var silex: Node = p.monde.placer_objet(caillou, ici + Vector2(-8, 0))
	poisson.set_process(false)
	T.etats["peche"] = {"etat": T.MAITRISEE}
	verifier(p.objet_a_portee(h) == silex, "mains vides, la touche prend le caillou")
	E.ajouter({"harpon": 1})
	E.prendre_en_main_neuf({"harpon": 1})
	verifier(E.en_main() == "harpon", "harpon en main")
	verifier(E.geste_vise() == "pecher" and p.objet_a_portee(h) == poisson, "harpon en main, la touche vise le poisson")
	poisson.position = ici + Vector2(62, 0)
	verifier(p.objet_a_portee(h) == poisson, "même un peu plus loin que le bras")
	p.agir_le_plus_proche()
	verifier(h.cible_objet == poisson, "et on s'en approche")
	h.annuler()
	h.cible_objet = null
	p.ramasser_autour()
	verifier(h.cible_objet == poisson, "touche tenue : on pêche avant de ramasser")
	h.annuler()
	h.cible_objet = null
	poisson.position = ici + Vector2(30, 0)
	p.agir_le_plus_proche()
	verifier(h.occupe(), "le geste de pêche commence")
	h.annuler()
	p.monde.retirer_objet(poisson)
	p.monde.retirer_objet(silex)


func _noms() -> void:
	for graine in 40:
		E.nouvelle_partie(graine)
		E.membres[0]["nom"] = "Lio"
		for k in 8:
			E.ajouter_membre(-1.0)
		var noms: Array = E.membres.map(func(m): return m["nom"])
		for n in noms:
			if noms.count(n) > 1:
				verifier(false, "graine %d : deux « %s »" % [graine, n])
				return
	verifier(true, "40 tribus de neuf : tous les noms sont différents")
	for k in 30:
		E.ajouter_membre(-1.0)
	verifier(E.membres.size() == 39, "plus de membres que de noms : la tribu grandit quand même")


func _appellations() -> void:
	E.nouvelle_partie(7)
	E.ajouter_membre(-1.0)
	T.etats["ecriture"] = {"etat": T.MAITRISEE}
	verifier(p.hud.appellation_tribu() == "Famille", "à deux, même avec l'écriture : %s" % p.hud.appellation_tribu())
	while E.membres.size() < 10:
		E.ajouter_membre(-1.0)
	verifier(p.hud.appellation_tribu() == "Cité", "à dix avec l'écriture : %s" % p.hud.appellation_tribu())


func _age() -> void:
	await p.nouvelle_partie(7)
	var h: Node = p.hud
	h.fermer_panneau()
	for i in 5:
		await process_frame
	var carte: Control = h.guide._carte
	verifier(carte.is_visible_in_tree(), "le guide est affiché")
	T.etats["bronze"] = {"etat": T.MAITRISEE}
	h._ouvrir("savoir", "bronze")
	h._sur_maitrise("bronze")
	for i in 5:
		await process_frame
	verifier(not h._bandeau_age.visible, "la fiche du savoir ouverte : l'annonce de l'âge attend")
	h.fermer_panneau()
	for i in 5:
		await process_frame
	verifier(h._bandeau_age.visible, "la fiche fermée : l'annonce se montre")
	verifier(not carte.is_visible_in_tree() or not carte.get_global_rect().intersects(h._bandeau_age.get_global_rect()), "elle ne couvre pas le guide")
	for etape in 3:
		h.guide._parole.text = "Les vivres ne tiendront pas jusqu'à demain. ".repeat(etape + 1)
		h.guide._parole.visible = true
		carte.reset_size()
		await process_frame
		var sb: StyleBoxTexture = carte.get_theme_stylebox("panel")
		var source: StyleBoxTexture = carte.get_meta("style_source")
		verifier(source.texture == h._theme.get_stylebox("panel", "PanelContainer").texture, "le cadre du guide est celui du nouvel âge")
		var voulu: Vector2 = Vector2(ceilf(carte.size.x), ceilf(carte.size.y))
		verifier(sb.texture.get_size() == voulu, "cadre à la taille de la carte (%s pour %s)" % [sb.texture.get_size(), voulu])


func _peau() -> void:
	p.hud.pieces_atelier.append({"id": "percuteur", "pos": Vector2(0.5, 0.5), "aspect": 0})
	await p.nouvelle_partie(7)
	verifier(p.hud.pieces_atelier.is_empty(), "nouvelle partie : la peau de l'atelier est vide")


func _braises() -> void:
	# un point d'eau à gué, au bord de la terre ferme
	var c = p.monde
	var rive := Vector2.INF
	for m in c.morceaux:
		for k in 24 * 24:
			var q: Vector2 = (Vector2(m) * 24.0 + Vector2(k % 24, k / 24)) * c.case_u
			if rive == Vector2.INF and c.eau_a(q) != 0 and c.au_sec(q, 24.0) != Vector2.INF:      # un arbre a au plus le pied dans l'eau
				rive = q
	verifier(rive != Vector2.INF, "une rive près du départ")
	var essence: String = D.objets.keys().filter(func(id): return D.objets[id].get("categorie", "") == "arbre")[0]
	var arbre = c.placer_objet(essence, rive)
	await process_frame
	c.places.erase(arbre)      # un arbre de la carte, pas un bâtiment posé (qui finirait en cendres)
	arbre.embraser(D.flammes["incendie_arbre"])
	arbre._brule = 0.001
	arbre._bruler(1.0)
	var foyer: Node = c.objet_id_proche("feu_camp", rive, 60.0)
	verifier(foyer != null and c.eau_a(foyer.position) == 0, "les braises d'un arbre de la rive restent au sec")


func _sol_en_vue() -> void:
	var c = p.monde
	var part = D.carte["chargement_part_image"]
	var ms = D.carte["chargement_ms_par_image"]
	D.carte["chargement_part_image"] = 0.0
	D.carte["chargement_ms_par_image"] = 0.0        # un appareil si lent que rien ne se charge
	var h: Node2D = p.humain
	var trous := 0
	var x0 := h.position.x
	while h.position.x < x0 + 1600.0:
		h.position.x += 40.0
		p._cam = h.position
		p.camera.position = h.position
		await process_frame
		var v: Rect2 = c.get_canvas_transform().affine_inverse() * c.get_viewport_rect()
		for coin in [v.position, v.end, Vector2(v.position.x, v.end.y), Vector2(v.end.x, v.position.y)]:
			var k := Vector2i((coin / c.case_u).floor())
			if not c._calques.any(func(q): return q.get_cell_source_id(k) != -1):
				trous += 1
	verifier(trous == 0, "le sol à l'écran est toujours là (%d trous)" % trous)
	D.carte["chargement_part_image"] = part
	D.carte["chargement_ms_par_image"] = ms


func _au_bord_de_l_eau() -> void:
	var c = p.monde
	var h: Node2D = p.humain
	var avant := h.position
	var rive := Vector2.INF
	for m in c.morceaux:
		for k in 24 * 24:
			var q: Vector2 = (Vector2(m) * 24.0 + Vector2(k % 24, k / 24)) * c.case_u
			if rive == Vector2.INF and c.eau_a(q) == 0 and c.libre(q, 10.0) and c.eau_proche(q, 16.0).get("type", 2) != 2 \
					and not c.autour(q, 50.0).any(func(o): return o.est_interactif()):
				rive = q
	verifier(rive != Vector2.INF, "une berge dégagée")
	h.position = rive
	var b: Dictionary = E.membres[0]["besoins"]
	var sac: Dictionary = E.inventaire.duplicate()
	b["eau"] = 95.0
	verifier(p.objet_a_portee(h).def["action"] == "boire", "seul au bord de l'eau, la touche fait boire")
	var silex = c.placer_objet("silex_sol", rive + Vector2(16, 0))
	E.inventaire["pierre"] = 900
	await process_frame
	verifier(silex.verifier().get("trop_lourd", false) and p.objet_a_portee(h) == silex, "sac plein : la touche vise ce qu'on ne peut plus porter")
	var dits := []
	var note := func(): dits.append(1)
	E.sac_plein.connect(note)
	p.agir_le_plus_proche()
	E.sac_plein.disconnect(note)
	verifier(dits.size() == 1, "… et dit que le sac est plein")
	b["eau"] = 30.0
	verifier(p.objet_a_portee(h).def["action"] == "boire", "… mais quand on a soif, elle fait boire")
	c.retirer_objet(silex)
	E.inventaire.clear()
	E.inventaire.merge(sac)
	var marchand = c.placer_objet("caravane_marchande_1", rive + Vector2(20, 0))
	await process_frame
	verifier(p.objet_a_portee(h) == marchand, "un marchand passe avant l'eau, même quand on a soif")
	c.retirer_objet(marchand)
	b["eau"] = 95.0
	h.position = avant
