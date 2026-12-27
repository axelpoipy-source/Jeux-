extends SceneTree
## Images des Temps modernes et de la révolution industrielle (docs/industriel.md) : la falaise à houille, la
## ville d'usines vue d'en haut et à pied, l'arbre, l'annonce de l'âge, les fenêtres.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s tests/capture_industriel.gd -- dossier [tactile] [ville|fenetres|falaise]

const Aide := preload("res://tests/aide_cite.gd")
var _partie: Node
var _dossier := "/tmp"
var _tactile := false
var E: Node
var T: Node
var D: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	_tactile = "tactile" in args
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://capture_industriel_%d.json" % OS.get_process_id()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred(args)


func images(n: int) -> void:
	for i in n:
		await process_frame


func prendre(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [_dossier, "tel_" if _tactile else "", nom])
	print(nom)


func maitriser(id: String) -> void:
	for pere in D.technologies_par_id[id].get("prerequis", []):
		maitriser(pere)
	T.etats[id]["etat"] = "maitrisee"


func sans_annonce() -> void:
	if is_instance_valid(_partie.hud._bandeau_age):
		_partie.hud._bandeau_age.free()


func avancer(cite: Node, jours: float) -> void:
	for i in int(jours * 60.0):
		E.cite["vivres"] = cite.vivres_max()
		cite.compter(1.0 / 60.0)
		if i % 20 == 0:
			for id in ["brique", "bois", "pierre", "fer", "herbes", "houille", "argile"]:
				E.cite["stock"][id] = 400.0
			await process_frame


func _jouer(args: Array) -> void:
	Input.warp_mouse(Vector2(4, 400))
	await images(3)
	await _partie.nouvelle_partie(7)
	await images(5)
	var hud: Node = _partie.hud
	if hud.guide:
		hud.guide.visible = false
		hud.guide.process_mode = Node.PROCESS_MODE_DISABLED
	if _tactile:
		hud._taille_bouton_agir(true)
		hud._taille_barre(true)
	for id in D.technologies_par_id:
		var age: String = D.technologies_par_id[id]["age"]
		if age != "industriel":
			T.etats[id]["etat"] = "maitrisee"
	for id in ["metier_mecanique", "assolement_quadriennal", "methode_scientifique", "fonte_coke"]:
		maitriser(id)
	hud._maj_age()
	if "falaise" in args:
		await _falaise()
	if "ville" in args:
		await _ville(hud)
	if "fenetres" in args:
		await _fenetres(hud)
	E.effacer_sauvegarde()
	quit()


func _falaise() -> void:
	var g: Dictionary = D.carte["rencontres"]["groupes"].filter(func(x): return x["id"] == "filon_houille")[0]
	var t: Dictionary = _partie.monde.gen.plus_proche(g, Vector2.ZERO)
	_partie.humain.position = t["pos"] + Vector2(20, 60)
	await images(200)
	sans_annonce()
	await prendre("falaise")


func _ville(hud: Node) -> void:
	var carte: Node = _partie.monde
	carte.placer_objet("feu_tribu", (_partie.humain.position + Vector2(40, 0)).round())
	carte.placer_objet("puits", _partie.camp.proposer_place(_partie.camp.recette("batir_puits")))
	E.gestion_tribu = true
	E.etat_tribu = 100.0
	for i in 4:
		E.ajouter_membre(18.0 + i * 3)
	var cite: Node = carte.cite
	if not cite.existe():
		cite.fonder()
	E.cite["population"] = 900.0
	for q in [["maisons", Vector2(420, 290)], ["usines", Vector2(460, 270)], ["maisons", Vector2(420, 290)], ["champs", Vector2(330, 240)]]:
		Aide.tracer(cite, q[0], Aide.site(cite, q[0], q[1], [150, 1000]))
	await images(80)
	for r in ["batir_houillere", "batir_pompe_a_feu", "batir_haut_fourneau_coke", "batir_observatoire"]:
		carte.placer_objet(r.trim_prefix("batir_"), _partie.camp.proposer_place(_partie.camp.recette(r)))
		await images(2)
	await avancer(cite, 14.0)
	await images(100)
	sans_annonce()
	await prendre("ville_1")
	var usines: Array = cite.lots().filter(func(l): return l["t"] == "usines" and cite.bati(l))
	print("%d usines, %d habitants" % [usines.size(), cite.population()])
	if not usines.is_empty():
		_partie.humain.position = cite._noeuds[int(usines[usines.size() / 2]["k"])].position + Vector2(0, 26)
		await images(200)
		sans_annonce()
		await prendre("usines")
	for id in ["houillere", "pompe_a_feu", "haut_fourneau_coke", "observatoire"]:
		for o in carte.places:
			if is_instance_valid(o) and o.def["id"] == id:
				_partie.humain.position = o.position + Vector2(-30, 26)
				await images(150)
				sans_annonce()
				await prendre(id)
	hud.basculer("camp")
	await images(60)
	await prendre("vue_du_ciel")


func _fenetres(hud: Node) -> void:
	T.points = 120
	T.progression_changee.emit()
	hud._sur_maitrise("machine_vapeur")
	await images(60)
	await prendre("annonce")
	sans_annonce()
	hud.basculer("arbre")
	hud._arbre.aller_a_l_age("industriel")
	await images(40)
	await prendre("arbre")
	hud.basculer("arbre")
	E.ajouter({"houille": 8, "fer": 4, "hematite": 6, "fibres": 8, "bois": 10})
	var carte: Node = _partie.monde
	var x := -300
	for id in ["houillere", "haut_fourneau_coke", "atelier_machines", "filature"]:
		var o: Node = carte.placer_objet(id, _partie.humain.position + Vector2(x, 60))
		x += 200
		hud.fermer_panneau()
		hud.ouvrir_poste(o)
		await images(20)
		await prendre("fenetre_" + id)
	hud.fermer_panneau()
	hud.ouvrir_ressource("houille")
	await images(20)
	await prendre("livre_houille")
