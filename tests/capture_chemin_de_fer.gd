extends SceneTree
## Images du chemin de fer (docs/industriel.md) : le tracé vu d'en haut, le train à quai, en route et devant la
## houillère. « film » : les images d'un aller, pour une vidéo.
## Usage : xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 --fixed-fps 30 -s tests/capture_chemin_de_fer.gd -- dossier [tactile] [film]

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
	E.FICHIER_SAUVEGARDE = "user://capture_fer_%d.json" % OS.get_process_id()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred(args)


## On n'affiche rien en attendant : seule la dernière image compte.
func images(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		await process_frame
	RenderingServer.render_loop_enabled = true
	await process_frame


func prendre(nom: String) -> void:
	if is_instance_valid(_partie.hud._bandeau_age):
		_partie.hud._bandeau_age.free()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [_dossier, "tel_" if _tactile else "", nom])
	print(nom)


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
		if D.technologies_par_id[id]["age"] != "industriel" or id in ["fonte_coke", "pompe_a_feu", "machine_vapeur", "metier_mecanique", "chemin_de_fer", "telegraphe", "acier_bessemer", "puits_petrole", "dynamo", "pile_electrique", "vaccination"]:
			T.etats[id]["etat"] = "maitrisee"
	hud._maj_age()
	var carte: Node = _partie.monde
	carte.placer_objet("feu_tribu", (_partie.humain.position + Vector2(40, 0)).round())
	E.gestion_tribu = true
	E.etat_tribu = 100.0
	for i in 4:
		E.ajouter_membre(18.0 + i * 3)
	var cite: Node = carte.cite
	if not cite.existe():
		cite.fonder()
	E.cite["population"] = 900.0
	await images(80)
	var c: Vector2 = cite.centre()
	var gare: Node = carte.placer_objet("gare", (c + Vector2(-260, 235)).round())
	var mine: Node = carte.placer_objet("houillere", (c + Vector2(420, 250)).round())
	carte.placer_objet("bureau_telegraphe", (c + Vector2(-20, 190)).round())
	await images(4)
	var v: Node = cite.voies
	var brut := PackedVector2Array()
	for i in 80:
		var u := i / 79.0
		brut.append(gare.position.lerp(mine.position, u) + Vector2(0, 17.0 + 95.0 * sin(u * PI) * (1.0 - 0.5 * u) - 70.0 * sin(u * TAU)))
	_partie.ouvrir_vue_haute()
	await images(60)
	_partie.deplacer_regard(Vector2(0, 260), true)
	await images(20)
	hud.vue_cite.choisir("voie_ferree")
	var vue: Node = hud.vue_cite
	vue._gene = cite.batiments(Rect2(c, Vector2.ZERO).grow(1500), 0, false)
	vue._route = v.preparer(brut, vue._gene)
	vue._calque.queue_redraw()
	vue._dire_trace()
	await images(2)
	await prendre("trace")
	vue.choisir("")
	var n: int = v.tracer(brut)
	print("points ", n, " refus ", v.preparer(brut, [])["arret"])
	var r: Dictionary = v.toutes()[0]
	for i in 5:
		v.avancer(func(_id): return true)
	v.montrer()
	await images(5)
	await prendre("chantier")
	while v.avancer(func(_id): return true):
		pass
	v.montrer()
	print("service ", v.en_service(), " ", v.reseau()["stops"].keys(), " mineur ", cite.apport("mineur"))
	await images(120)
	await prendre("vue_du_ciel")
	_partie.fermer_vue_haute()
	_partie.humain.position = gare.position + Vector2(40, 60)
	await images(40)
	await prendre("gare")
	if "film" in args:
		_partie.humain.position = gare.position + Vector2(230, 120)
		for i in 300:
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/f_%04d.jpg" % [_dossier, i], 0.9)
	for k in 5:
		await images(75)
		var nv: Dictionary = v._navette
		if nv.has("pts"):
			_partie.humain.position = v.place(nv["pts"], nv["cumul"], nv["s"]) + Vector2(20, 60)
		await images(12)
		await prendre("train_%d" % k)
	var p: Vector2 = _sec(c)
	var i := 0
	var ici := []
	for id in ["hopital", "cabinet_physique", "bureau_telegraphe", "acierie", "puits_petrole", "halle_dynamos"]:
		var q: Vector2 = p + Vector2(-200 + 200 * (i % 3), -80 + 180 * (i / 3))
		for o in carte.autour(q + Vector2(0, 30), 150.0):
			if cite.naturel(o):
				carte.retirer_objet(o)
		ici.append(carte.placer_objet(id, q.round()))
		i += 1
	_partie.humain.position = p + Vector2(20, -30)
	await images(60)
	await prendre("batiments_1")
	_partie.humain.position = p + Vector2(20, 130)
	await images(60)
	await prendre("batiments_2")
	E.ajouter({"fer": 8, "houille": 8, "bois": 10})
	for o in [ici[3], ici[4], ici[0]]:
		hud.fermer_panneau()
		hud.ouvrir_poste(o)
		await images(20)
		await prendre("fenetre_" + str(o.def["id"]))
	hud.fermer_panneau()
	hud.ouvrir_ressource("acier")
	await images(20)
	await prendre("livre_acier")
	hud.fermer_panneau()
	T.points = 120
	hud.basculer("arbre")
	hud._arbre.aller_a_l_age("industriel")
	await images(40)
	await prendre("arbre")
	for k in 2:
		hud._arbre.zoomer(-1)
	hud._arbre.aller_a_l_age("industriel")
	await images(40)
	await prendre("arbre_entier")
	E.effacer_sauvegarde()
	quit()


## Un grand terrain sec, pour y montrer les bâtiments côte à côte.
func _sec(c: Vector2) -> Vector2:
	for r in range(400, 2600, 100):
		for a in 16:
			var q := c + Vector2(r, 0).rotated(a * TAU / 16.0)
			if not _partie.monde.touche_l_eau(Rect2(q - Vector2(330, 230), Vector2(660, 400))):
				return q
	return c
