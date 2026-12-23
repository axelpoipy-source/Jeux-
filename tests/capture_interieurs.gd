extends SceneTree
## Captures des intérieurs pour la validation visuelle : chaque habitation à l'arrivée puis meublée, de
## jour et de nuit, un meuble qu'on pose, la fenêtre « Chez soi ».
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_interieurs.gd -- dossier_de_sortie [première] [combien] [tactile]

var _partie: Node
var _n := 0
var _dossier := "user://"
var _attente := 0
var _etape := 0
var _i := 0
var _maison: Node
var _fin := 6
var _tactile := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0]
	if args.size() > 2:
		_i = int(args[1])
		_fin = _i + int(args[2])
	_tactile = args.size() > 3
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_interieurs.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _capture(nom: String) -> void:
	var img := root.get_texture().get_image()
	if img:
		img.save_png(_dossier.path_join(nom + ".png"))
	print("capture ", nom)


func _meubler() -> void:
	var it: Node = _partie.interieurs
	var etat: Node = root.get_node("Etat")
	var c: Dictionary = _partie.monde.gen.piece(it.rang_ici())
	var porte: Vector2 = _partie.monde.gen.porte(it.rang_ici())
	var coins := [Vector2(-0.35, -0.6), Vector2(0.35, -0.6), Vector2(0, -0.9), Vector2(0.4, -0.3), Vector2(-0.4, -0.3), Vector2(0, -0.5)]
	var k := 0
	for r in it.recettes():
		if it.refus(r, it.rang_ici()) != "":
			continue
		var but: Vector2 = porte + coins[k % coins.size()] * Vector2(float(c["largeur"]), float(c["hauteur"]))
		var p: Vector2 = it.proposer(r, but)
		k += 1
		if p != Vector2.INF:
			for m in r.get("cout", {}):
				etat.inventaire[m] = 20
			it.poser(r, p)


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 6000:
		quit(1)
		return true
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n < 12:
		return false
	if _tactile and _n == 13:
		_partie.hud._taille_barre(true)
		_partie.hud._taille_bouton_agir(true)
		_partie.joystick._montre = true
		_partie.joystick.queue_redraw()
	_attente -= 1
	if _attente > 0:
		return false
	var etat: Node = root.get_node("Etat")
	var k: Node = _partie.monde
	var h: Node2D = _partie.humain
	var ids: Array = root.get_node("Donnees").interieurs["batiments"].keys()
	match _etape:
		0:
			_partie.hud.fermer_panneau()
			var t: Node = root.get_node("Technologies")
			for s in t.etats:
				t.etats[s]["etat"] = "maitrisee"
			for o in k.autour(k.gen.depart, 110.0):
				k.retirer_objet(o)
			_maison = k.placer_objet(ids[_i], k.gen.depart)
			h.position = k.gen.depart + Vector2(0, 30)
			_partie.agir_sur(_maison)
			_attente = 90
			_etape = 1
		1:
			_capture("%d_%s_arrivee" % [_i + 1, ids[_i]])
			_meubler()
			h.position += Vector2(0, -8)
			_attente = 25
			_etape = 2
		2:
			_capture("%d_%s_meuble" % [_i + 1, ids[_i]])
			if _i == 0 or _i == 4:
				etat.inventaire.merge({"bois": 8, "branches": 8, "fibres": 8, "pierre": 3}, true)
				_partie.hud.basculer("camp")
				_attente = 60
				_etape = 3
			else:
				_etape = 5
		3:
			_capture("%d_fenetre" % (_i + 1))
			var liste: Node = _partie.hud.find_child("APoser", true, false).get_parent().get_parent()
			if liste is ScrollContainer:
				liste.scroll_vertical = 9999
			_attente = 10
			_etape = 8
		8:
			_capture("%d_fenetre_bas" % (_i + 1))
			_partie.hud.fermer_panneau()
			_partie.commencer_meuble(_partie.interieurs.recettes()[0])
			_attente = 25
			_etape = 4
		4:
			_capture("%d_pose" % (_i + 1))
			_partie.annuler_placement()
			# la nuit : la clarté de la porte bleuit, les flammes éclairent seules
			etat.temps_jeu += 0.75 * float(etat._tribu()["duree_jour_s"])
			_attente = 25
			_etape = 7
		7:
			_capture("%d_nuit" % (_i + 1))
			_etape = 5
		5:
			_partie.interieurs.sortir()
			_attente = 50
			_etape = 6
		6:
			_i += 1
			_etape = 0
			if _i >= _fin:
				quit()
				return true
	return false
