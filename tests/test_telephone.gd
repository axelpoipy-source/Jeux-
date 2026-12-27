extends SceneTree
## Lisible au téléphone (rapport « Longue partie », 24/12, remarques 4, 5 et 16) : ce qui se touche fait
## au moins 7 mm, le livre remplit l'écran, les savoirs du Moyen Âge se lisent sur un fond uni, et les
## phrases s'élident (« d'Arune »).
## Usage : godot --headless --path . -s tests/test_telephone.gd
## Avec un affichage et un dossier (-- dossier), y enregistre les fenêtres montrées.

const HAUT_MM := 65.0          # hauteur d'un téléphone tenu en largeur
const Aide := preload("res://tests/aide_cite.gd")
var p: Node
var ok := true
var dossier := ""


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	ok = ok and cond


func images(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		dossier = OS.get_cmdline_user_args()[0]
	var etat := root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://sauvegarde_test_telephone.json"
	etat.effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_jouer.call_deferred()


## Plus petit côté d'une chose à toucher, en millimètres.
func mm(c: Control) -> float:
	var t: Vector2 = c.get_global_transform_with_canvas().get_scale() * c.size
	return minf(t.x, t.y) * HAUT_MM / root.get_visible_rect().size.y


func tout_au_doigt(choses: Array, quoi: String) -> void:
	var petit := INF
	for c in choses:
		petit = minf(petit, mm(c))
	verifier(not choses.is_empty() and petit >= 7.0, "%s : au moins 7 mm (%d choses, %.1f mm)" % [quoi, choses.size(), petit])


func ouvrir(nom: String) -> Control:
	p.hud.fermer_panneau()
	await images(2)
	p.hud.basculer(nom)
	await images(8)
	return p.hud._panneau


func garder(nom: String) -> void:
	if dossier != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%d_%s.png" % [dossier, root.size.y, nom])


func _phrases() -> void:
	var D := root.get_node("Donnees")
	verifier(D.phrase("Une caravane de %s arrive.", "Arune") == "Une caravane d'Arune arrive.", "« d'Arune »")
	verifier(D.phrase("Un messager arrive de %s : %d.", ["Ebova", 3]) == "Un messager arrive d'Ebova : 3.", "« d'Ebova », et le nombre à sa place")
	verifier(D.phrase("Les greniers de %s. Tombés : %d.", ["Karden", 2]) == "Les greniers de Karden. Tombés : 2.", "« de Karden » ne change pas")
	verifier(D.phrase("%s cède : %d %% de %s", ["Osmar", 5, "Urka"]) == "Osmar cède : 5 % d'Urka", "plusieurs trous et un pour cent")
	verifier(D.phrase("De %s, rien.", "Arka") == "D'Arka, rien.", "en tête de phrase")
	for a in D.ages:
		if a["id"] == "ages_intermediaires":
			verifier(a["nom"] == "Moyen Âge" and a["court"] == a["nom"], "un seul nom pour le Moyen Âge")


func _jouer() -> void:
	_phrases()
	var etat := root.get_node("Etat")
	var tech := root.get_node("Technologies")
	await images(3)
	await p.nouvelle_partie(7)
	await images(5)
	var hud: Node = p.hud
	if hud.guide:
		hud.guide.visible = false
		hud.guide.process_mode = Node.PROCESS_MODE_DISABLED
	for id in ["silex", "bois", "peau", "os", "viande_cuite", "poisson_cru", "argile", "pierre"]:
		etat.ajouter({id: 6})
	verifier(hud.au_doigt(20) == (hud.au_doigt(28) if hud._barre_tactile else 20.0), "à la souris, rien ne change de taille")
	hud._taille_bouton_agir(true)
	hud._taille_barre(true)
	# la cité, pour ses métiers
	p.monde.placer_objet("feu_tribu", (p.humain.position + Vector2(40, 0)).round())
	etat.gestion_tribu = true
	etat.etat_tribu = 100.0
	for id in ["agriculture", "poterie", "maison_torchis", "hutte_herbes", "grenier", "puits", "bronze", "briques", "ecriture", "armee"]:
		tech.etats[id]["etat"] = "maitrisee"
	tech.progression_changee.emit()
	hud._maj_age()
	p.monde.cite._attente = 2.0
	for i in 120:
		await process_frame
		if p.monde.cite.existe():
			break
	verifier(p.monde.cite.existe(), "la cité est née")
	p.monde.cite.compter(0.1)
	p.monde.visible = false
	for t in [Vector2i(2400, 1080), Vector2i(1600, 720)]:
		if dossier == "":
			root.size = t
		elif root.size != t:
			continue
		await images(4)
		if is_instance_valid(hud._bandeau_age):
			hud._bandeau_age.free()
		print("-- écran ", root.size)
		await _livre()
		await _fenetres()
	await _gouvernement()
	# le Moyen Âge : le fond uni, sans fleurs, porte tout l'arbre
	for id in ["ecriture", "fer", "charrue_lourde", "moulin_eau"]:
		if tech.etats.has(id):
			tech.etats[id]["etat"] = "maitrisee"
	hud._maj_age()
	var f: Control = await ouvrir("arbre")
	var champ: Control = f.find_child("Champ", true, false)
	verifier(champ != null and champ.get_global_rect().encloses(hud._arbre.get_global_rect()), "l'arbre du Moyen Âge tient tout entier sur le fond uni")
	await garder("arbre_moyen_age")
	print("RÉUSSI" if ok else "ÉCHOUÉ")
	quit(0 if ok else 1)


func _livre() -> void:
	var hud: Node = p.hud
	hud.fermer_panneau()
	hud.ouvrir_ressource("viande_cuite")
	await images(8)
	var f: Control = hud._panneau
	var livre: Control = f.find_child("Livre", true, false)
	var ecran: Vector2 = hud._taille_ecran()
	var r := Rect2(f.position, f.size * f.scale)
	verifier(r.size.y >= ecran.y * 0.93 and Rect2(Vector2.ZERO, ecran).encloses(r), "le livre remplit la hauteur sans déborder (%s sur %s)" % [r.size, ecran])
	verifier(livre.size.x * f.scale.x >= ecran.x * 0.7, "et plus des deux tiers de la largeur")
	tout_au_doigt(f.find_child("Signets", true, false).get_children(), "signets du livre")
	tout_au_doigt(livre._coins, "coins du livre")
	tout_au_doigt([hud._croix], "croix")
	await garder("livre")


func _fenetres() -> void:
	var hud: Node = p.hud
	var f: Control = await ouvrir("fabriquer")
	var a: Control = f.find_child("Atelier", true, false)
	a.poser("silex", 2)
	await images(3)
	tout_au_doigt(a._stock.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("ressource") and not b.is_queued_for_deletion()), "cases de l'atelier")
	tout_au_doigt([a.find_child("Combiner", true, false), a.find_child("Livre", true, false)], "boutons de l'atelier")
	verifier(a._stock.get_global_rect().end.x <= a._zone.global_position.x, "le stock ne mord pas sur la peau")
	await garder("atelier")
	a.vider()
	f = await ouvrir("arbre")
	tout_au_doigt(hud._onglets.values(), "onglets de l'arbre")
	tout_au_doigt(f.find_children("*", "Button", true, false).filter(func(b): return b.icon != null), "zoom de l'arbre")
	await garder("arbre")
	f = await ouvrir("tribu")
	tout_au_doigt(f.find_children("*", "Button", true, false), "lignes de la tribu")
	await garder("tribu")
	p.ouvrir_vue_haute()
	await images(3)
	hud.fermer_panneau()
	await images(2)
	hud._phrase_sur = null
	hud._phrase_ou = p.monde.get_canvas_transform().affine_inverse() * (hud._taille_ecran() * float(root.get_node("Donnees").ECHELLE_ART))
	hud._dire_phrase("Un messager arrive d'Arune : une cité voisine s'est fait connaître.")
	verifier(hud.vue_cite._barre.is_visible_in_tree() and hud._phrase.position.y + hud._phrase.size.y <= hud.vue_cite._barre.position.y,
			"un message ne couvre pas les boutons de la cité")
	f = await ouvrir("metiers")
	tout_au_doigt(f.find_children("*", "Button", true, false), "− et + des métiers")
	await garder("metiers")
	# un « + » en bas de la liste ne la ramène pas en haut
	var listes := f.get_children().filter(func(c): return c is Defile)
	verifier(root.size.y != 1080 or not listes.is_empty(), "sept métiers défilent sur un petit écran")
	verifier(hud._taille_ecran().y + 1.0 >= f.size.y * f.scale.y and f.position.y >= 0, "la fenêtre des métiers tient dans l'écran")
	if not listes.is_empty():
		listes[0].scroll_vertical = 20
		await images(2)
		var y: int = listes[0].scroll_vertical
		hud._remplir(null)
		await images(6)
		listes = f.get_children().filter(func(c): return c is Defile)
		verifier(y > 0 and listes.size() == 1 and listes[0].scroll_vertical == y, "la liste des métiers reste où elle en était (%d)" % y)
	hud.fermer_panneau()


## Le règne, les expéditions, les héritiers, les voisins, l'armée et un poste de travail (Axel, 25/12) :
## faits pour la souris, ils s'agrandissent au doigt et tiennent dans l'écran.
func _gouvernement() -> void:
	var hud: Node = p.hud
	var etat := root.get_node("Etat")
	var regne: Node = p.monde.cite.regne
	for i in 3:
		etat.ajouter_membre(18.0 + i * 3)
	etat.cite["population"] = maxf(etat.cite["population"], regne.conf()["habitants_min"])
	regne.commencer()
	await images(5)
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.free()
	await _agrandie("regne")
	await _agrandie("expeditions")
	regne.etat()["fin_age"] = 0.0
	regne.compter(0.001)
	regne._a_annoncer = false
	await _agrandie("succession")
	await _agrandie("voisins", {"page": "armee"})
	var four: Node = p.monde.placer_objet("four_potier", (p.humain.position + Vector2(-60, 0)).round())
	await _agrandie("poste", four)


func _agrandie(nom: String, arg = null) -> void:
	var hud: Node = p.hud
	hud.fermer_panneau()
	await images(2)
	hud._ouvrir(nom, arg)
	await images(8)
	var f: Control = hud._panneau
	verifier(f != null and hud._panneau_nom == nom, "« %s » est ouverte" % nom)
	if f == null:
		return
	tout_au_doigt(f.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.is_queued_for_deletion()), nom)
	verifier(Rect2(Vector2.ZERO, hud._taille_ecran()).grow(1).encloses(Rect2(f.position, f.size * f.scale)), "%s tient dans l'écran" % nom)
	await garder(nom if arg == null else nom + "_2")
