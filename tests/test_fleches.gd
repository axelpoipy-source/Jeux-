extends SceneTree
## Vraies flèches (demande d'Axel, 23/12) : on les taille à part, chaque tir à l'arc en use une, celles qui
## ne cassent pas se reprennent sur la bête ou par terre ; sans flèche, le jeu le dit ; les parties d'avant
## en reçoivent une provision ; un chasseur de la tribu prend les siennes dans la réserve.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_fleches.gd [-- dossier] (avec un dossier et
## un affichage : captures).
var _p: Node
var _ok := true
var E: Node
var _dossier := ""
var _lieu := Vector2.ZERO
var _refus := ""
var _garder := false       # le temps d'une capture de fenêtre
var C: GDScript            # scripts/chasse.gd, chargé une fois les autoloads en place


func _initialize() -> void:
	E = root.get_node("Etat")
	C = load("res://scripts/chasse.gd")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_fleches_test.json"
	E.effacer_sauvegarde()
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dossier = a[0]
		DirAccess.make_dir_recursive_absolute(_dossier)
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	_jouer.call_deferred()


func _v(c: bool, t: String) -> void:
	print(("ok " if c else "ÉCHEC ") + t)
	_ok = _ok and c


func _process(_d: float) -> bool:
	if paused and _p.hud and E.en_cours and not _garder:
		_p.hud.fermer_panneau()
	return false


func _attendre(cond: Callable, s: float) -> bool:
	var t := 0.0
	while t < s:
		if cond.call():
			return true
		await process_frame
		t += root.get_process_delta_time()
	return false


func _photo(nom: String) -> void:
	if _dossier != "":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_dossier + "/" + nom + ".png")


func _bete(id: String, dx: float) -> Node:
	for o in _p.monde.autour(_lieu, 520.0):
		if is_instance_valid(o) and o.cle != "":
			o.visible = false
			o.rayon_solide = 0.0
			o.process_mode = Node.PROCESS_MODE_DISABLED
			o.epuise = true
			o.restes = 0
	_p.humain.annuler()
	_p.humain.position = _lieu
	var o = _p.monde.placer_objet(id, _lieu + Vector2(dx, 0))
	o._rng.seed = 5
	return o


func _au_sol() -> Array:
	return _p.monde.places.filter(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion() and o.def["id"] == "fleche_sol")


func _jouer() -> void:
	for i in 3:
		await process_frame
	_p.nouvelle_partie(7)
	await _attendre(func(): return false, 1.0)
	_p.hud.fermer_panneau()
	if _p.hud.guide:
		_p.hud.guide.visible = false
	for id in ["taille_silex", "maitrise_feu", "emmanchement", "arc"]:
		root.get_node("Technologies").maitriser(id)
	_p.hud.fermer_panneau()
	E.refus.connect(func(t): _refus = t)
	for r in range(0, 900, 60):
		for k in 12:
			var q: Vector2 = _p.humain.position + Vector2.from_angle(TAU * k / 12.0) * r
			if _lieu == Vector2.ZERO and range(12).all(func(j): return [60.0, 160.0, 260.0].all(func(l): return not _p.monde.eau_bloque(q + Vector2.from_angle(TAU * j / 12.0) * l))):
				_lieu = q
	_p.humain.position = _lieu
	await _attendre(func(): return false, 1.0)
	var h = _p.humain
	var duree: float = float(root.get_node("Donnees").population["tribu"]["duree_jour_s"])
	E.temps_jeu = floor(E.temps_jeu / duree) * duree + 0.3 * duree

	# 1. l'arc donne l'idée des flèches ; elles se taillent à l'atelier
	E.ajouter({"arc": 1})
	E.equiper("arc")
	E.verifier_intuitions()
	_v(E.recette_connue("tailler_fleches"), "un arc en main : la recette des flèches se note dans le livre")
	var b := _bete("biche", 100.0)
	await process_frame
	_v(b.outil_manquant() == "fleche", "sans flèche, son image s'affiche au-dessus de la bête")
	b.selectionne = true
	await _photo("1_sans_fleche")
	_p.agir_sur(b)
	_v("flèches" in _refus and b.blessures == 0, "sans flèche, on ne tire pas : « %s »" % _refus)
	E.ajouter({"bois": 1, "eclat": 2, "fibres": 1})
	_p.combiner({"bois": 1, "eclat": 2, "fibres": 1}, true)
	await _attendre(func(): return E.quantite_sac("fleche") > 0, 1.0)
	_v(E.quantite_sac("fleche") == 6, "bois, éclats et fibres : %d flèches" % E.quantite_sac("fleche"))

	# 2. chaque trait qui touche est usé, et se reprend au dépeçage
	_v(b.outil_manquant() == "" and b.verifier()["ok"], "avec des flèches, on peut tirer")
	await _photo("2_avec_fleches")
	b._rng.seed = 1
	b.agir(h.membre_id)
	b.agir(h.membre_id)
	_v(b.abattue and E.quantite_sac("fleche") == 4, "deux tirs, deux flèches de moins")
	var plantees := int(b.traits.get("fleche", 0))
	b.agir(h.membre_id)
	_v(b.epuise and E.quantite_sac("fleche") == 4 + plantees, "%d flèche(s) reprise(s) en dépeçant" % plantees)
	_p.monde.retirer_objet(b)

	# 3. un trait qui manque se plante au-delà ; on le ramasse, il quitte la carte
	E.inventaire["fleche"] = 40
	b = _bete("biche", 100.0)
	for i in 40:
		C.perdre_trait(b, h)
	var n := _au_sol().size()
	_v(E.quantite_sac("fleche") == 0 and n > 20 and n < 40, "40 traits manqués : %d à reprendre, les autres brisés" % n)
	_p.monde.retirer_objet(b)
	var f = _au_sol()[0]
	f.agir(h.membre_id)
	_v(E.quantite_sac("fleche") == 1 and _au_sol().size() == n - 1, "ramassée, elle revient au sac et quitte la carte")
	for o in _au_sol():
		_p.monde.retirer_objet(o)

	# 4. la chasse entière, d'un seul toucher ; avec une seule flèche elle s'arrête et le dit
	E.inventaire["fleche"] = 12
	b = _bete("gazelle", 130.0)
	h.aller_agir(b)
	var t := 0.0
	while t < 40.0 and not b.epuise:
		await process_frame
		t += root.get_process_delta_time()
		if h.cible_objet == null and not h.occupe() and not b.epuise:
			h.aller_agir(b)
	_v(b.epuise and E.quantite_sac("fleche") <= 12, "gazelle chassée à l'arc en %.0f s, il reste %d flèches sur 12" % [t, E.quantite_sac("fleche")])
	_p.monde.retirer_objet(b)
	for o in _au_sol():
		_p.monde.retirer_objet(o)
	E.inventaire["fleche"] = 1
	b = _bete("renne", 90.0)
	b.def = b.def.duplicate(true)
	b.def["chasse"]["robustesse"] = 50
	_refus = ""
	h.aller_agir(b)
	_v(await _attendre(func(): return _refus != "", 20.0) and "flèches" in _refus and E.quantite_sac("fleche") == 0, "la dernière flèche partie, la chasse s'arrête : « %s »" % _refus)
	_v(not C.a_traquer(b), "il ne poursuit plus")

	# captures : quelques flèches autour d'un tir manqué, l'atelier et le livre
	if _dossier != "":
		E.inventaire["fleche"] = 6
		for i in 5:
			C.perdre_trait(b, h)
		await _attendre(func(): return false, 3.0)
		await _photo("3_plantees")
		for o in _au_sol():
			_p.monde.retirer_objet(o)
		_garder = true
		_p.hud.ouvrir_ressource("fleche")
		await create_timer(1.2, true).timeout
		await _photo("4_livre")
		_p.hud.fermer_panneau()
		_garder = false

	# 5. un chasseur de la tribu prend ses flèches dans la réserve, et laisse celles du meneur
	E.inventaire["fleche"] = 5
	E.capacite_reserve = 100.0
	E.reserve.erase("fleche")
	_v(C.arme(b.def, false) == "", "réserve sans flèche : le chasseur ne prend pas l'arc")
	E.reserve["fleche"] = 3
	_v(C.arme(b.def, false) == "arc", "des flèches dans la réserve : il chasse à l'arc")
	C.planter_trait(b, false)
	_v(E.reserve["fleche"] == 2 and E.quantite_sac("fleche") == 5, "son tir use une flèche de la réserve")
	_v(E.se_garde("fleche"), "vider son sac au camp garde ses flèches sur soi")
	_p.monde.retirer_objet(b)

	# 6. une partie d'avant les flèches
	var d: Dictionary = E.vers_dict()
	_v(d.has("munitions"), "la sauvegarde sait que les flèches existent")
	d.erase("munitions")
	d["inventaire"].erase("fleche")
	d["reserve"].erase("fleche")
	d["gestion_tribu"] = true
	E.depuis_dict(JSON.parse_string(JSON.stringify(d)))
	_v(E.quantite_sac("fleche") == 10 and int(E.reserve.get("fleche", 0)) == 10, "une partie en cours avec un arc reçoit 10 flèches, et sa réserve aussi")
	d = JSON.parse_string(JSON.stringify(E.vers_dict()))
	E.inventaire.clear()
	d["inventaire"]["fleche"] = 2
	E.depuis_dict(d)
	_v(E.quantite_sac("fleche") == 2, "elle ne les reçoit qu'une fois")
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
