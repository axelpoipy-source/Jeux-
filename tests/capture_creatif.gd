extends SceneTree
## Captures du mode créatif : choix du mode, catalogue, pose, gomme, réglages du monde.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --fixed-fps 30 -s tests/capture_creatif.gd -- dossier_sortie [largeur] [hauteur] [fin]
## « fin » : seulement l'hiver à l'Antiquité et les Réglages, sans la cinématique (plus rapide).

var _args: PackedStringArray
var _p: Node
var _c: GDScript       # chargé une fois le jeu en route : la classe a besoin des données


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	_c = load("res://scripts/creatif.gd")
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_creatif_test.json"
	_jouer()


func _attendre(n: int) -> void:
	for i in n:
		await process_frame


func _photo(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_args[0].path_join(nom + ".png"))


func _case(objet: String) -> Button:
	for b in _p.hud._panneau.find_child("Catalogue", true, false).get_children():
		if b.get_meta("objet", b.get_meta("ressource", "")) == objet:
			return b
	return null


func _chapitre(onglet: String, chapitre: String) -> void:
	_p.hud.creatif.onglet = onglet
	_p.hud.creatif._chapitre[onglet] = chapitre
	_p.hud._ouvrir("creatif")
	await _attendre(30)


func _poser(onglet: String, objet: String, ou: Vector2, fois := 1) -> void:
	for o in _c.conf()["onglets"]:
		if o["id"] == onglet:
			for c in _c.chapitres(o):
				for x in c["contenu"]:
					if objet in x["objets"]:
						await _chapitre(onglet, c["id"])
						_case(x["objets"][0]).pressed.emit()
	for k in fois:
		_p.placement["pos"] = (_p.humain.position + ou + Vector2(45 * k, 0)).round()
		_p._maj_placement()
		if not _p.placement["ok"]:
			print("refus ", objet, " ", _p.placement["raison"])
		_p.valider_placement()
	_p.annuler_placement()


func _jouer() -> void:
	var etat: Node = root.get_node("Etat")
	await _attendre(5)
	while _p.humain == null:
		await process_frame
	await _attendre(5)
	if _args.size() > 3:
		_p._prendre_mode(true)
		_c.commencer()
		await _finir()
		return
	_p.ouvrir_creation(7, true)
	await _attendre(5)
	var c = _p.creation
	c._recit.passer()
	while not c._recit._demarrer.visible:
		await process_frame
	c._recit.demarrer()
	await _attendre(60)
	await _photo("1_choix_du_mode")
	c.commencer()
	while not _p.hud._phrase.visible:
		await process_frame
	await _attendre(20)
	await _photo("1b_debut")
	_p.hud.basculer("sac")
	await _attendre(30)
	await _photo("2_objets")
	for x in [["batiments", "abri"], ["nature", "arbres"], ["vivants", "troupeaux"]]:
		await _chapitre(x[0], x[1])
		await _photo("3_%s" % x[0])
	# un village posé en quelques gestes, au milieu des arbres
	await _poser("batiments", "feu_tribu", Vector2(0, 60))
	await _poser("batiments", "maison_torchis", Vector2(-90, 50), 1)
	await _poser("batiments", "maison_briques", Vector2(100, 60), 1)
	await _poser("vivants", "mammouth", Vector2(40, 130), 1)
	await _poser("nature", "pommier_1", Vector2(-60, 120), 3)
	_p.commencer_placement(_c.a_poser(["maison_briques"]))
	_p.placement["pos"] = (_p.humain.position + Vector2(-10, -40)).round()
	_p._maj_placement()
	await _attendre(3)
	await _photo("4_plan_en_main")
	_p.annuler_placement()
	await _attendre(30)
	await _photo("5_village")
	# au doigt, juste après avoir posé une maison : elle se voit, le plan est passé à côté
	_p.hud._souris = false
	for k in 200:
		var q: Vector2 = (_p.humain.position + Vector2.from_angle(k * 2.4) * (50.0 + 0.5 * k)).round()
		if _c.place_valide(_p, _c.a_poser(["hutte_herbes"]), q)["ok"]:
			_p.commencer_placement(_c.a_poser(["hutte_herbes"]))
			_p.placement["pos"] = q
			_p.valider_placement()
			break
	await _attendre(5)
	await _photo("5b_au_doigt")
	_p.annuler_placement()
	_p.hud.outils.commencer(true)
	await _attendre(5)
	await _photo("6_gomme")
	_p.hud.outils.arreter()
	_p.hud._ouvrir("monde_creatif")
	await _attendre(30)
	await _photo("7_monde")
	await _finir()


func _finir() -> void:
	_c.regler("heure", 0.85)
	_c.regler("saison", "hiver")
	_c.regler("epoque", "antiquite")
	_p.hud._ouvrir("creatif")
	await _attendre(30)
	await _photo("8_antiquite")
	_p.hud.fermer_panneau()
	await _attendre(60)
	await _photo("9_nuit_d_hiver")
	_p.hud.basculer("menu")
	await _attendre(30)
	await _photo("10_reglages")
	_p.hud._ouvrir("nouvelle")
	await _attendre(30)
	await _photo("11_nouvelle")
	_p.hud.fermer_panneau()
	_c.regler("heure", 0.3)
	_c.regler("epoque", "prehistoire")
	# la première place libre autour du personnage
	var maison: Node = null
	for k in 200:
		var r: Dictionary = _c.a_poser(["maison_briques"])
		var q: Vector2 = (_p.humain.position + Vector2.from_angle(k * 2.4) * (60.0 + 4.0 * k)).round()
		if _c.place_valide(_p, r, q)["ok"]:
			_c.poser(_p, r, q)
			maison = _p.monde.places[-1]
			break
	await _p.interieurs.entrer(maison)
	await _attendre(30)
	await _chapitre("batiments", "meubles")
	await _photo("12_meubles")
	for x in ["natte", "table_basse", "jarre_provisions"]:
		await _chapitre("batiments", "meubles")
		_case(x).pressed.emit()
		_p.valider_placement()
		_p.annuler_placement()
	await _attendre(60)
	await _photo("13_chez_soi")
	_p.hud.basculer("camp")
	await _attendre(30)
	await _photo("14_fenetre_maison")
	quit()
