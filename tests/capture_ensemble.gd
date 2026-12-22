extends SceneTree
## Captures du jeu à plusieurs : la fenêtre « Jouer ensemble » (seul, hôte, demande, voisins, échec), le panneau
## Réglages et deux joueurs avec leur plume. Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_ensemble.gd -- dossier [largeur] [hauteur]

var _partie: Node


func _prendre(nom: String) -> void:
	for i in 25:
		await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + nom + ".png")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(a[1]), int(a[2])))
	var E: Node = root.get_node("Etat")
	await process_frame
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_capture_ensemble.json"
	for i in 5:
		await process_frame
	_partie.nouvelle_partie(7)
	for i in 10:
		await process_frame
	var e: Node = _partie.ensemble
	e.directe = true
	_partie.hud.basculer("menu")
	await _prendre("reglages")
	_partie.hud.montrer_ensemble()
	await _prendre("inviter")
	e.code = "https://axelpoipy-source.github.io/Jeux-/?rejoindre=K7RMP2XW"
	var id: int = e._membre_de("capture", {})
	e._pairs[9] = {"membre": id, "rang": 1}
	var h: Node2D = _partie.humains[id]
	h.confier_a_un_joueur()
	h.position = _partie.humain.position + Vector2(34, 6)
	e._lister()
	e._liaison = load("res://scripts/liaison.gd").new()
	e.add_child(e._liaison)
	e._passer("hote")
	await _prendre("hote")
	e.demandes = [{"src": "x", "nom": "Oren"}]
	e.change.emit()
	await _prendre("demande")
	e.demandes = []
	_partie.hud.fermer_panneau()
	await _prendre("deux_joueurs")
	e._pairs.clear()
	e.joueurs = []
	e._nouveau_voisinage()
	e._voisins.parties = [{"src": "a", "nom": "Yna", "joueurs": 1}, {"src": "b", "nom": "Oren", "joueurs": 2}]
	e._passer("voisins")
	_partie.hud.montrer_ensemble()
	await _prendre("voisins")
	e._fermer_voisinage()
	e._passer("connexion")
	await _prendre("connexion")
	e.rouverte = true
	e._passer("ouverture")
	await _prendre("reouverture")
	e.raison = "introuvable"
	e._passer("echec")
	_partie.hud.montrer_ensemble()
	await _prendre("echec")
	quit()
