extends SceneTree
## Captures du vrai jeu en 3D (scripts/vue3d/).
## xvfb-run -s "-screen 0 1920x1080x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 -s tests/capture_3d.gd -- \
##   sortie.png graine "dx,dy,zoom,heure,lacet,plongée[,marche_s]" ["…" …]
## dx, dy : écart au départ (unités du monde) ; angles en degrés ; marche_s : le personnage marche ce temps-là vers la droite.
## Le dessin est coupé pendant l'attente (render_loop_enabled) : demande --fixed-fps, et sans particules GPU.

var _p: Node
var _depart: Vector2


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://capture_3d.json"
	etat.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	_p.forcer_3d = true
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(int(a[1]))
	for i in 4:
		await process_frame
	_p.hud.fermer_panneau()
	if a[0].contains("nu"):                    # sans interface
		for x in [_p.hud, _p.get("guide")]:
			if x is CanvasLayer or x is CanvasItem:
				x.visible = false
	_depart = _p.humain.position
	if "camp" in a:
		_camper()
	for k in range(2, a.size()):
		if a[k] == "camp":
			continue
		var v := a[k].split_floats(",")
		_p.humain.position = _depart + Vector2(v[0], v[1])
		if OS.get_environment("LIEU") != "":            # LIEU=pont : au pied d'un pont jeté sur l'eau voisine ; LIEU=champ : au bord d'un champ
			_amenager(OS.get_environment("LIEU"))
		_p.monde.suivre(_p.humain.position, true)
		_p._cadrer()
		_p._zoom_cible = v[2]
		etat.temps_jeu = v[3] * float(etat._tribu()["duree_jour_s"])
		if OS.get_environment("METEO") != "":           # le temps voulu, d'un bout à l'autre
			etat.creatif = true
			etat.monde_creatif["temps"] = OS.get_environment("METEO")
		_p.vue3d.lacet = deg_to_rad(v[4])
		_p.vue3d.plongee = deg_to_rad(v[5])
		var t0 := Time.get_ticks_msec()
		var n := 0
		while n < 1500 and (n < 90 or not _p.vue3d.complet()):
			await process_frame
			n += 1
		if v.size() > 6:
			for i in int(v[6] * 60):
				_p.humain._marcher(Vector2.RIGHT, 1.0 / 60.0)
				await process_frame
		if OS.get_environment("POSE") != "":            # POSE=batir_four_potier : le plan qu'on tient, son cercle et ses boutons
			etat.creatif = true
			_p._tenir_plan(_p.camp.recette(OS.get_environment("POSE")), _p.humain.position + Vector2(40, 30))
			_p.deplacer_placement(_p.humain.position + Vector2(40, 30))
			for i in 20:
				await process_frame
			print("plan ", _p.placement.get("ok"), " ", _p.placement.get("raison"), " bouton ", _p.hud._placement.position, " rect ", _p.monde.rect_ecran(_p.rect_placement()))
		if OS.get_environment("TRACES") != "":          # toutes les traces autour de lui, et ce qui vole (TRACES=pas_neige : ses empreintes)
			await _tracer(OS.get_environment("TRACES"))
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(a[0].replace(".png", "%d.png" % (k - 2)))
		print("vue ", k - 2, " : ", n, " images, ", Time.get_ticks_msec() - t0, " ms, triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), ", tracés ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		RenderingServer.render_loop_enabled = false
	quit()


func _amenager(quoi: String) -> void:
	var c: Node = _p.monde
	if quoi.begins_with("grotte"):                        # LIEU=grotte:sanctuaire : dans cette salle, une torche en main
		var etat := root.get_node("Etat")
		if c.gen.grottes.is_empty():
			c.gen.ouvrir_grotte("essai", _depart, "plaine", "")
		var gal = c.gen.galerie(0)
		var role := quoi.get_slice(":", 1)
		var ou: Vector2 = gal.arrivee
		for s in gal.salles:
			if s["role"] == role:
				ou = gal._monde(s["c"])
		print("salles ", gal.salles.map(func(s): return s["role"]))
		_p.humain.position = ou
		if not quoi.ends_with("noir"):
			etat.inventaire["torche"] = 1
			etat.equiper("torche")
		return
	if quoi.begins_with("piece"):                         # LIEU=piece:hutte_herbes : chez soi, meublé ; +feu : le foyer allumé
		var id := quoi.get_slice(":", 1).get_slice("+", 0)
		var o: Node = c.placer_objet(id, _depart + Vector2(60, -60))
		var r: int = c.interieurs.ouvrir(o)
		var g: Dictionary = c.gen.piece(r)
		var ids: Array = Donnees_().interieurs["fenetre"]["recettes"].duplicate()
		for x in ids:
			var re: Dictionary = _p.camp.recette(x)
			if re.is_empty() or (x == "poser_foyer" or x == "poser_lampe") and not quoi.contains("+feu"):
				continue
			var ou: Vector2 = c.interieurs.proposer(re, c.gen.porte(r) + Vector2(0, -float(g["hauteur"]) * 0.6))
			if ou != Vector2.INF and c.interieurs.place_valide(re, ou).get("ok", false):
				print("meuble ", x, " ", c.placer_objet(str(re["place_objet"]), ou.round()) != null)
		_p.humain.position = c.gen.porte(r) + Vector2(4, -float(g["hauteur"]) * 0.42)
		if quoi.contains("+brule"):
			o.embraser(Donnees_().flammes["incendie_batiment"], 36.0)
		return
	if quoi.begins_with("defile"):                        # LIEU=defile:femme:marche : une personne par tenue, à cet instant du geste (defile:homme:marche:0.4)
		var qui := quoi.get_slice(":", 1)
		var geste := quoi.get_slice(":", 2) if quoi.get_slice_count(":") > 2 else "repos"
		var t := float(quoi.get_slice(":", 3)) if quoi.get_slice_count(":") > 3 else 0.3
		var l := [["", "", "", ""], ["vetement_leger", "", "chapeau_tresse", "gourde_peau"], ["vetement_chaud", "", "bonnet_fourrure", ""], ["", "cape_fourrure", "", "collier"], ["vetement_leger", "cape_fourrure", "", "gourde_terre"]]
		var peaux := ["halee", "claire", "doree", "foncee", "ebene"]
		var tetes := ["", "blond", "roux", "noir", "gris"]
		for k in l.size():
			var s: Node3D = _p.vue3d.scene(qui, true)
			_p.vue3d.robes.vetir(s, {"qui": qui, "corps": l[k][0], "dessus": l[k][1], "tete": l[k][2], "cou": l[k][3], "peau": peaux[k], "cheveux": tetes[k], "vetement": ["cuir", "cuir", "cuir", "gris", "ocre_rouge"][k]}, quoi.ends_with("loin"))
			_p.vue3d.add_child(s)
			var ou: Vector2 = _p.humain.position + Vector2((k - 2) * 17.0, -22.0)
			s.position = _p.vue3d.vers3(ou)
			s.position.y = _p.vue3d.pied_a(ou)
			s.rotation.y = float(OS.get_environment("TOUR")) + (k - 2) * 0.12
			var j: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
			j.play(geste)
			j.seek(t * j.get_animation(geste).length, true)
			j.pause()
		var la := Node2D.new()
		la.position = _p.humain.position + Vector2(0, -22)
		c.add_child(la)
		_p.vue3d.regarde = la
		_p.humain.position += Vector2(200, 60)
		return
	if quoi.begins_with("dormir"):                        # LIEU=dormir:lit_feuilles : allongé dessus (dormir:sol : par terre)
		var lit := quoi.get_slice(":", 1)
		var ici: Vector2 = _p.humain.position + Vector2(-30, 20)
		if lit != "sol":
			c.placer_objet(lit, ici)
		_p.humain.position = ici
		_p.humain._coucher(ici, 600.0)
		return
	if quoi.begins_with("camp"):                          # LIEU=camp:remise=bois*20,silex*8 ratelier_outils=hache_polie*2 : posés côte à côte, garnis
		var x := -70.0
		for mot in quoi.substr(5).split(" "):
			var o: Node = c.placer_objet(mot.get_slice("=", 0), _p.humain.position + Vector2(x, -20))
			x += 60.0
			for r in mot.get_slice("=", 1).split(",") if mot.contains("=") else []:
				o.contenu[r.get_slice("*", 0)] = int(r.get_slice("*", 1))
			o.maj_ratelier()
		return
	if quoi.begins_with("barque"):                        # LIEU=barque:pirogue : sur la première eau profonde à l'est
		var et := root.get_node("Etat")
		et.inventaire[quoi.get_slice(":", 1).get_slice("+", 0)] = 1
		et.inventaire["pagaie"] = 1
		if quoi.contains("+voile"):
			et.inventaire["voile"] = 1
		for r in range(40, 4000, 20):
			for a in 24:
				var q: Vector2 = _depart + Vector2.from_angle(a * TAU / 24.0) * r
				if c.embarcation_a(q) != "" and c.eau_bloque(q + Vector2(70, 0)) and c.eau_bloque(q - Vector2(70, 0)) and c.eau_bloque(q + Vector2(0, 50)):
					_p.humain.position = q
					print("eau ", q - _depart, " ", c.embarcation_a(q))
					return
		return
	if quoi.begins_with("incendie"):                      # LIEU=incendie:abri_branches:0.4 : il brûle, à cette avancée ; « arbre » : l'arbre le plus proche
		var id := quoi.get_slice(":", 1)
		var o: Node = null
		if id == "arbre":
			for x in c.autour(_depart, 400.0):
				if "def" in x and str(x.def.get("categorie", "")) == "arbre" and (o == null or x.position.distance_to(_depart) < o.position.distance_to(_depart)):
					o = x
		else:
			o = c.placer_objet(id, _depart + Vector2(0, -10))
		var conf: Dictionary = Donnees_().flammes["incendie_arbre" if id == "arbre" else "incendie_batiment"]
		o.embraser(conf, float(conf["duree_s"]) * (1.0 - float(quoi.get_slice(":", 2))) + 1.5)
		_p.humain.position = o.position + Vector2(20, 60)
		print("feu ", o.def["id"])
		return
	if quoi.begins_with("village"):                       # LIEU=village : le plus proche voisin, avec tous ses savoirs de la préhistoire
		var vi: Node = c.vivant
		vi.eveille = true
		vi.eveil = -900000.0
		for e in Donnees_().technologies:
			if str(e.get("age", "")) == "prehistoire":
				vi.maitrises[e["id"]] = -800000.0
		vi.invalider()
		var mieux := {}
		for tx in range(-12, 13):
			for ty in range(-12, 13):
				var s: Dictionary = vi.site(Vector2i(tx, ty) + Vector2i((_depart / vi.taille_territoire()).floor()))
				if not s.is_empty() and float(s["importance"]) > 0.7 and float(s["u"]) < 0.4 and (mieux.is_empty() or s["centre"].distance_to(_depart) < mieux["centre"].distance_to(_depart)):
					mieux = s
		_p.humain.position = mieux["centre"] + Vector2(0, 60)
		vi.batir(mieux["cle"])
		print("village ", mieux["cle"], " ", mieux["centre"], " ", vi.batiments(mieux["cle"]).map(func(o): return o.def["id"]), " murs ", vi.murs.size())
		return
	var pont: GDScript = load("res://scripts/pont.gd")
	for r in range(2, 120):
		for a in 20:
			var q: Vector2 = (_depart + Vector2.from_angle(TAU * a / 20.0) * r * 24.0).round()
			if quoi == "pont" and c.eau_a(q) != 0:
				var t: Dictionary = pont.franchir(c, q)
				if t.has("a") and t["a"].distance_to(t["b"]) > 90.0:
					c.poser_pont(t["a"], t["b"])
					_p.humain.position = t["a"].lerp(t["b"], 0.35)
					print("pont ", t)
					return
			elif quoi == "champ" and range(-6, 7).all(func(i): return range(-4, 5).all(func(j): return c.eau_a(q + Vector2(i, j) * 16.0) == 0)):
				for x in c.autour(q, 170.0):
					if not c.places.has(x):
						c.retirer_objet(x)
				var ids: Array = load("res://scripts/champs.gd").conf()["cultures"].keys()
				for i in 12:
					for j in 6:
						var k: Vector2i = c.champs.case_de(q + Vector2(-88 + i * 16, -50 + j * 16))
						c.champs._ouvrir(k, {"c": ids[(i / 2) % ids.size()], "t": root.get_node("Etat").temps_jeu - 6.0 * float(Donnees_().population["tribu"]["duree_jour_s"]) * j, "av": ""})
				_p.humain.position = q + Vector2(0, 66)
				return


func _tracer(pas: String) -> void:
	var c: Node = _p.monde
	var ici: Vector2 = _p.humain.position
	var ids := ["souche", "souche_calcinee", "cendres", "tessons", "eclats_debitage", "eboulis", "foyer_pierres", "corps", "flaque", "flaque", "front_taille"]
	for x in c.autour(ici, 190.0):
		if not c.places.has(x) and x != _p.humain and "def" in x and str(x.def.get("categorie", "")) != "grotte":
			c.retirer_objet(x)
	for i in ids.size():
		var q := ici + Vector2(-90 + 36 * (i % 6), -46 + 40 * (i / 6))
		c.traces.ajouter(ids[i], q.x, 1.0, q.y)
	for i in 9:
		_p.humain.empreinte_en(ici + Vector2(-60 + 11 * i, 34 + (2 if i % 2 else -2)), -(PI / 2 + PI), 1 if i % 2 else -1)
		c.traces.ajouter(pas if pas.begins_with("pas_") else "pas_boue", ici.x - 60 + 11 * i, 1.0, ici.y + 34 + (2 if i % 2 else -2), 0.0)
		c.traces.actives[-1]["cap"] = -(PI / 2 + PI)
		c.traces.actives[-1]["pied"] = 1 if i % 2 == 0 else -1
	for i in 12:
		await process_frame
	var es: Array = Donnees_().effets["effets"].keys()
	for i in es.size():
		for k in 3:
			c.effets.emettre(es[i], ici + Vector2(-98 + 14 * i, 14), Vector2.UP, 4.0)
	for i in 9:
		await process_frame


## « camp » : autour du départ, un campement entier, clos, avec un champ, un pont, un chantier et un plan.
func _camper() -> void:
	var c: Node = _p.monde
	var o := _depart + Vector2(0, 120)
	for x in c.autour(o, 420.0):
		if not c.places.has(x) and x.position.distance_to(o) < 330.0 and not str(x.def.get("categorie", "")) in ["grotte"]:
			c.retirer_objet(x)
	for b in [["feu_tribu", 0, 0], ["remise", -80, -70], ["fumoir", 70, -80], ["grenier", 130, -20], ["four_potier", -120, 20], ["metier_tisser", -70, 60], ["puits", 60, 40], ["jarres_eau", 25, -60], ["fosse_reserve", 120, 60], ["four_fondeur", -130, 90]]:
		if Donnees_().objets.has(b[0]):
			c.placer_objet(b[0], o + Vector2(b[1], b[2]))
		else:
			print("inconnu : ", b[0])
	var k0: Vector2i = load("res://scripts/enceinte.gd").case_de(o)
	for i in range(-10, 11):
		for j in range(-7, 9):
			if absi(i) == 10 or j == -7 or j == 8:
				if [absi(i), j] in [[10, -7], [10, 8]]:       # un angle arrondi
					continue
				c.placer_objet("porte_pieux" if i == 0 and j == 8 else "pieux", load("res://scripts/enceinte.gd").centre_de(k0 + Vector2i(i, j)))
	for i in range(3, 9):
		c.placer_objet("barriere", load("res://scripts/enceinte.gd").centre_de(k0 + Vector2i(i, 5)))
	for i in range(-14, 15):
		if absi(i) > 1:
			c.placer_objet("pieux_croises" if i > 0 else "fosse_defense", load("res://scripts/enceinte.gd").centre_de(k0 + Vector2i(i, 11)))
	var ids: Array = load("res://scripts/champs.gd").conf()["cultures"].keys()
	for i in 12:
		for j in 5:
			var q: Vector2i = c.champs.case_de(o + Vector2(-100 + i * 16, 250 + j * 16))
			c.champs._ouvrir(q, {"c": ids[(i / 3) % ids.size()], "t": root.get_node("Etat").temps_jeu - 1e6 * float(j) / 4.0 if j < 4 else 0.0, "av": ""})
	var r: Dictionary = root.get_node("Donnees").recettes.filter(func(x): return str(x.get("place_objet", "")) == "hutte_herbes")[0]
	print("chantier ", r.get("id", "?"))
	if not r.is_empty():
		var s: Node = c.placer_objet("chantier", o + Vector2(-20, 100))
		var d := {}
		for x in r["cout"]:
			d[x] = int(r["cout"][x]) / 2
		s.chantier = {"recette": r["id"], "depose": d, "pris": {}}
		s.maj_plan()


func Donnees_() -> Node:
	return root.get_node("Donnees")
