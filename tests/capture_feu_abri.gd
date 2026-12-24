extends SceneTree
## Captures du feu dans l'abri en branches et du râtelier à outils (Axel, 24/12) : l'avertissement, les
## murs qui prennent, l'abri qui brûle vu du dehors, les cendres ; le râtelier garni et sa fenêtre.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_feu_abri.gd -- dossier_de_sortie [tactile]

var _partie: Node
var _dossier := "user://"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_feu_abri.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer(args.size() > 1)


func _capture(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier.path_join(nom + ".png"))
	print("capture ", nom)


func _attendre(s: float) -> void:
	await create_timer(s).timeout


func _planter(id: String) -> Node:
	var k: Node = _partie.monde
	var p: Vector2 = k.gen.depart
	for o in k.autour(p, 110.0):
		k.retirer_objet(o)
	var o: Node = k.placer_objet(id, p)
	_partie.humain.annuler()
	_partie.humain.position = p + Vector2(0, o.rayon_solide + 14.0)
	return o


func _poser(id: String, ou: Vector2) -> Node:
	var it: Node = _partie.interieurs
	var r: Dictionary = _partie.camp.recette(id)
	for m in r["cout"]:
		root.get_node("Etat").inventaire[m] = 10
	return it.poser(r, it.proposer(r, _partie.monde.gen.porte(it.rang_ici()) + ou))


func _jouer(tactile: bool) -> void:
	for i in 3:
		await process_frame
	_partie.nouvelle_partie(7)
	await _attendre(0.5)
	var etat: Node = root.get_node("Etat")
	var hud: Node = _partie.hud
	var it: Node = _partie.interieurs
	if tactile:
		hud._taille_barre(true)
		hud._taille_bouton_agir(true)
		_partie.joystick._montre = true
		_partie.joystick.queue_redraw()
	hud.fermer_panneau()
	var savoirs: Node = root.get_node("Technologies")
	for s in savoirs.etats:
		savoirs.etats[s]["etat"] = "maitrisee"
	# ---- le râtelier, dans une hutte
	it.entrer(_planter("hutte_herbes"))
	await _attendre(1.5)
	var ratelier: Node = _poser("poser_ratelier", Vector2(18, -40))
	etat.inventaire.clear()
	for id in ["lance", "epieu", "hache_polie", "pic_pierre", "biface", "faucille", "arc", "racloir", "panier"]:
		etat.inventaire[id] = 1
	for id in ["lance", "epieu", "hache_polie", "pic_pierre", "biface", "faucille"]:
		it.pendre(ratelier, id)
	hud.guide.visible = false
	await _attendre(0.5)
	_capture("ratelier")
	hud.ouvrir_ratelier(ratelier)
	await _attendre(1.0)
	_capture("ratelier_fenetre")
	hud.fermer_panneau()
	it.sortir()
	await _attendre(1.5)
	# ---- l'abri en branches
	for o in _partie.monde.places.duplicate():
		if o.def["id"] == "ballot":
			_partie.monde.retirer_objet(o)
	var abri := _planter("abri_branches")
	it.entrer(abri)
	await _attendre(1.5)
	for m in _partie.camp.recette("poser_foyer")["cout"]:
		etat.inventaire[m] = 10
	hud.basculer("camp")
	await _attendre(1.0)
	root.find_child("poser_foyer", true, false).pressed.emit()
	await _attendre(0.6)
	_capture("avertissement")
	hud.fermer_panneau()
	_poser("poser_foyer", Vector2(16, -22))
	while not abri.en_feu():
		await process_frame
	for i in 3:
		await _attendre(4.5)
		_capture("dedans_%d" % i)
	while _partie.monde.dedans(_partie.humain.position):
		await process_frame
	await _attendre(1.5)
	_partie.humain.position = abri.position + Vector2(20, 24)
	hud.guide.visible = false
	await _attendre(6.0)
	_capture("dehors")
	while is_instance_valid(abri):
		await process_frame
	await _attendre(2.5)
	_capture("cendres")
	quit()
