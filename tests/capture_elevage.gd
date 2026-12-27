extends SceneTree
## Captures de l'élevage (Axel, 24/12) : une bête qu'on nourrit, un enclos de barrières tressées et ses
## bêtes, la fenêtre d'une bête, un enclos en chantier.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --resolution 1920x1080 -s tests/capture_elevage.gd -- dossier [tactile]

var _p: Node
var _c: Node
var _el: GDScript
var _dossier := "/tmp"
var _tactile := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dossier = a[0]
	_tactile = a.size() > 1
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_elevage.json"
	root.get_node("Etat").effacer_sauvegarde()
	_el = load("res://scripts/elevage.gd")
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	_jouer.call_deferred()


func _images(n: int) -> void:
	for i in n:
		await process_frame


func _photo(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dossier.path_join(nom + ".png"))
	print("capture ", nom)


func _bete(id: String, p: Vector2, etat := {}) -> Node:
	return _el.accueillir(_c, id, p, etat)


## Un enclos de l x h cases dont le coin est la case k, le portillon au milieu du bas.
func _enclos(k: Vector2i, l: int, h: int, cote := false) -> void:
	var E: GDScript = load("res://scripts/enceinte.gd")
	for x in l:
		for y in h:
			if x in [0, l - 1] or y in [0, h - 1]:
				var porte := x == l / 2 and y == h - 1 or cote and x == l - 1 and y == h / 2
				_c.placer_objet("porte_barriere" if porte else "barriere", E.centre_de(k + Vector2i(x, y)))


func _jouer() -> void:
	var e := root.get_node("Etat")
	var hud: Node
	_p.nouvelle_partie(7)
	await _images(30)
	_c = _p.monde
	hud = _p.hud
	hud.fermer_panneau()
	paused = false
	if hud.guide:
		hud.guide.visible = false
	if _tactile:
		hud._taille_barre(true)
		hud._taille_bouton_agir(true)
	for id in ["elevage", "traite"]:
		root.get_node("Technologies").etats[id]["etat"] = "maitrisee"
	var h: Node2D = _p.humain
	var E: GDScript = load("res://scripts/enceinte.gd")
	var c0: Vector2i = E.case_de(h.position)
	h.position = E.centre_de(c0)
	for o in _c.autour(h.position, 420.0):
		var d: Vector2 = o.position - h.position
		if o.rayon_solide > 0.0 or o.def.has("comportement") or absf(d.x) < 125.0 and d.y < 0.0:
			_c.retirer_objet(o)
	_c.placer_objet("feu_tribu", h.position + Vector2(-150, 40))
	root.warp_mouse(Vector2(4, 600))
	e.ajouter({"herbes": 12, "bois": 30})
	e.equiper("herbes")

	# apprivoiser
	var b: Node = _c._creer("bouquetin", "", h.position + Vector2(26, 0))
	_c.places.append(b)
	b.confiance = 1
	b.mache = 60.0
	b.selectionne = true
	b.queue_redraw()
	await _images(25)
	b.selectionne = true
	await _photo("1_apprivoiser")
	_c.retirer_objet(b)

	# l'enclos, tracé au doigt
	hud._souris = not _tactile
	_p.commencer_placement(_p.camp.recette("batir_barriere"))
	await _images(60)
	hud.trace._retenir()
	for q in [Vector2(-90, -110), Vector2(-20, -130), Vector2(80, -110), Vector2(100, -50), Vector2(60, -20), Vector2(-90, -20), Vector2(-90, -110)]:
		hud.trace._tracer_jusqu_a(h.position + q)
	hud.trace._donner_une_porte()
	hud.trace._changer()
	await _images(10)
	await _photo("5_tracer")
	hud.trace.arreter()
	await _images(60)

	# l'enclos fini
	_enclos(c0 + Vector2i(-5, -6), 11, 6, true)
	var coin: Vector2 = E.centre_de(c0 + Vector2i(-5, -6))
	for l in [["chevre", 40, 40], ["chevre", 90, 75], ["cochon", 150, 45], ["cochon", 170, 80], ["vache", 60, 88], ["mouton", 25, 70], ["mouton", 45, 60], ["cheval_domestique", 115, 45]]:
		_bete(l[0], coin + Vector2(l[1], l[2]))
	for l in [["chevre", 65, 58], ["cochon", 128, 70], ["vache", 105, 84], ["mouton", 35, 90], ["cheval_domestique", 145, 90]]:
		_bete(l[0], coin + Vector2(l[1], l[2]), {"petit": true})
	var menee := _bete("chevre", h.position + Vector2(-22, 6), {"suit": h.membre_id, "ne": false})
	await _images(50)
	await _photo("2_enclos")

	# la fenêtre
	var chevre: Node = _el.betes(_c)[0]
	chevre.etat["lait"] = 2
	hud.ouvrir_bete(chevre)
	await _images(20)
	await _photo("3_fenetre")
	hud.fermer_panneau()
	paused = false
	hud.ouvrir_bete(menee)
	await _images(20)
	await _photo("4_fenetre_menee")
	hud.fermer_panneau()
	paused = false
	# le mouton prêt à tondre, le cheval et son écurie
	_c.placer_objet("ecurie", h.position + Vector2(160, 60))
	for l in [["mouton", "6_mouton"], ["cheval_domestique", "7_cheval"]]:
		var x: Node = _el.betes(_c).filter(func(q): return q.def["id"] == l[0] and not q.etat["petit"])[0]
		x.etat["toison"] = 2
		x.queue_redraw()
		hud.ouvrir_bete(x)
		await _images(20)
		await _photo(l[1])
		hud.fermer_panneau()
		paused = false
	# l'écurie et ses poulains, la charrette attelée
	for o in _el.betes(_c):
		_c.retirer_objet(o)
	for o in _c.places.duplicate():
		if o.def["id"] in ["ecurie", "barriere", "porte_barriere"]:
			_c.retirer_objet(o)
	e.inventaire["cheval"] = 4
	e.inventaire["herbes"] = 30
	var ec: Node = _c.placer_objet("ecurie", h.position + Vector2(-70, -45))
	ec.suivi["petits"] = [1, 0]
	load("res://scripts/ecuries.gd").montrer(ec)
	for x in [["vache", 95, -70], ["cheval_domestique", 95, -5]]:
		var ch: Node = _c.placer_objet("charrette", h.position + Vector2(x[1], x[2]))
		_bete(x[0], ch.position + Vector2(-20, 0))
		ch.agir(h.membre_id)
	await _images(30)
	await _photo("8_ecurie")
	hud.ouvrir_poste(ec)
	await _images(20)
	await _photo("9_fenetre_ecurie")
	hud.fermer_panneau()
	paused = false
	quit()
