extends SceneTree
## Images du Moyen Âge complété : ses grands bâtiments dans la vue du ciel, puis ses fenêtres (postes, arbre, livre,
## savoirs, expéditions). Usage (avec un affichage) :
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s tests/capture_moyen_age.gd -- dossier [tactile]

const BATIS := [["cathedrale", -190, -110], ["chateau_fort", 20, -120], ["monastere", 220, -100], ["universite", -210, 50],
	["hotel_de_ville", -70, 40], ["halle", 70, 40], ["hotel_dieu", 225, 50], ["draperie", -160, 145], ["nitriere", -50, 140], ["bombarde", 40, 130],
	["maison_colombages", 120, 145], ["maison_colombages", 215, 145]]
const FENETRES := ["poste:monastere", "poste:draperie", "poste:nitriere", "savoir:poudre_noire", "savoir:cathedrale", "b:batir_chateau_fort", "b:batir_hotel_dieu",
	"r:poudre_noire", "r:soufre", "r:drap", "r:manuscrit", "camp", "arbre", "livre", "expeditions"]
var _p: Node
var _dossier := "/tmp"
var _tactile := false
var _postes := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	_tactile = "tactile" in args
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_moyen_age_%s.json" % _tactile
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	_jouer.call_deferred()


func images(n: int) -> void:
	for i in n:
		await process_frame


func prendre(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [_dossier, "tel_" if _tactile else "", nom])
	print(nom)


## La clairière la plus proche où tout tient loin de l'eau.
func _au_sec(depart: Vector2) -> Vector2:
	for r in range(0, 60):
		for a in 16:
			var c := depart + Vector2.from_angle(TAU * a / 16.0) * r * 90.0
			if not _p.monde.touche_l_eau(Rect2(c - Vector2(360, 260), Vector2(720, 460))):
				return c
	return depart


func _jouer() -> void:
	Input.warp_mouse(Vector2(4, 400))
	var etat := root.get_node("Etat")
	var tech := root.get_node("Technologies")
	await images(3)
	await _p.nouvelle_partie(7)
	await images(5)
	var hud: Node = _p.hud
	if hud.guide:
		hud.guide.visible = false
		hud.guide.process_mode = Node.PROCESS_MODE_DISABLED
	if _tactile:
		hud._taille_bouton_agir(true)
		hud._taille_barre(true)
	var h: Vector2 = _au_sec(_p.humain.position)
	_p.humain.position = h
	_p._recadrer()
	await images(60)
	_p.monde.placer_objet("feu_tribu", (h + Vector2(40, 0)).round())
	etat.gestion_tribu = true
	for id in tech.etats:
		if int(root.get_node("Donnees").technologies_par_id[id].get("il_y_a_ans", 0)) > 560:
			tech.etats[id]["etat"] = "maitrisee"
	tech.progression_changee.emit()
	hud._maj_age()
	await images(20)
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.queue_free()
	for o in _p.monde.autour(h, 420.0):
		if "def" in o and o.def["id"] != "feu_tribu":
			o.visible = false
	for b in BATIS:
		_postes[b[0]] = _p.monde.placer_objet(b[0], (h + Vector2(b[1], b[2])).round())
	_p.humain.position = h + Vector2(-10, 95)
	_p._recadrer()
	await images(40)
	await prendre("ville_a_pied")
	hud.basculer("camp")
	await images(40)
	hud.fermer_panneau()
	_p.deplacer_regard(h - _p.monde.regard, true)
	await images(20)
	await prendre("ville")
	for c in 2:
		_p.zoomer(-1)
		await images(20)
	await prendre("ville_de_loin")
	_p.fermer_vue_haute()
	await images(10)
	var cite: Node = _p.monde.cite
	if not cite.existe():
		cite.fonder()
	etat.cite["population"] = maxf(etat.cite["population"], cite.regne.conf()["habitants_min"])
	cite.compter(1.0 / 60.0)
	await images(30)
	etat.ajouter({"cuir": 3, "ocre": 3, "fibres": 9, "herbes": 4, "argile": 2, "bois": 6, "salpetre": 3, "soufre": 1})
	for v in FENETRES:
		hud.fermer_panneau()
		var q: PackedStringArray = v.split(":")
		match q[0]:
			"poste":
				hud.ouvrir_poste(_postes[q[1]])
			"savoir":
				hud._ouvrir("savoir", q[1])
			"b":
				hud.ouvrir_batiment(q[1])
			"r":
				hud.ouvrir_ressource(q[1])
			"livre":
				hud.ouvrir_livre()
			"expeditions":
				hud._ouvrir("expeditions")
			_:
				hud.basculer(v)
		await images(25)
		await prendre("f_" + v.replace(":", "_"))
	quit()
