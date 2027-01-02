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
	if OS.get_environment("PALIER") != "":      # PALIER=4 : la qualité d'un téléphone (data/vue3d.json « allege »)
		_p.vue3d.regler_la_qualite(int(OS.get_environment("PALIER")))
	if a[0].contains("nu"):                    # sans interface
		for x in [_p.hud, _p.get("guide")]:
			if x is CanvasLayer or x is CanvasItem:
				x.visible = false
	_depart = _p.humain.position
	_lieu = _depart
	if "haut" in a:                            # la cité vue d'en haut (dernier angle : la plongée d'en haut)
		_haut = true
	if "camp" in a:
		_camper()
	for k in range(2, a.size()):
		if a[k] in ["camp", "haut"]:
			continue
		var v := a[k].split_floats(",")
		_p.humain.position = _lieu + Vector2(v[0], v[1])
		if OS.get_environment("LIEU") != "" and k == 2:            # LIEU=pont : au pied d'un pont jeté sur l'eau voisine ; LIEU=champ : au bord d'un champ
			await _amenager(OS.get_environment("LIEU"))
			_lieu = _p.humain.position if OS.get_environment("LIEU").begins_with("cite") or OS.get_environment("LIEU").begins_with("parade") else _lieu
		if _haut:
			_p.ouvrir_vue_haute()
			_p.vue3d.plongee_haute = deg_to_rad(v[5])
			_p.deplacer_regard(_p.humain.position - _p.monde.regard, true)
			for l in 3:
				_p.monde.cite.lots()[l * 5]["r"] = ""
				_p.monde.cite.lots()[l * 5]["v"] = ""
		_p.monde.suivre(_p.monde.point_vu(), true)
		_p._cadrer()
		_p._zoom_cible = v[2]
		etat.temps_jeu = v[3] * float(etat._tribu()["duree_jour_s"])
		if OS.get_environment("METEO") != "":           # le temps voulu, d'un bout à l'autre
			etat.creatif = true
			etat.monde_creatif["temps"] = OS.get_environment("METEO")
		if OS.get_environment("LIEU").contains("+courant"):
			process_frame.connect(func(): etat.cite["courant"] = {"part": 1.0, "usines": true, "du": {}})
		_p.vue3d.lacet = deg_to_rad(v[4])
		_p.vue3d.plongee = deg_to_rad(v[5])
		var t0 := Time.get_ticks_msec()
		var n := 0
		RenderingServer.render_loop_enabled = false       # rien à dessiner en attendant (demande --fixed-fps 60)
		while n < 1500 and (n < 90 or not _p.vue3d.complet()):
			await process_frame
			n += 1
		# FIGE=900 : la photo se prend toujours à la même image du jeu, pour comparer deux versions point par point
		while Engine.get_process_frames() < int(OS.get_environment("FIGE")) * (k - 1):
			await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await process_frame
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
		print("mémoire : images %.1f Mo, modèles %.1f Mo, calcul %.1f Mo, %d objets, %d noeuds" % [Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6,
			Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1e6, Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6,
			Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		if OS.get_environment("PESE") != "":              # PESE=1 : ce qui coûte le plus de triangles
			await _peser()
		RenderingServer.render_loop_enabled = false
	quit()


var _lieu: Vector2
var _haut := false


## Une ville entière, d'un coup : deux rues de maisons autour d'une place, des ateliers, des champs, un chantier en cours.
func _peser() -> void:
	var l := []
	var sommes := {}
	for mi in _p.vue3d.find_children("*", "MeshInstance3D", true, false) + _p.vue3d.find_children("*", "MultiMeshInstance3D", true, false):
		var me: Mesh = mi.mesh if mi is MeshInstance3D else mi.multimesh.mesh
		if me == null or not mi.is_visible_in_tree():
			continue
		var n := 0
		for k in me.get_surface_count():
			if me is ArrayMesh:
				n += maxi(me.surface_get_array_index_len(k), 0) / 3
		if mi is MultiMeshInstance3D:
			n *= mi.multimesh.visible_instance_count if mi.multimesh.visible_instance_count >= 0 else mi.multimesh.instance_count
		var ombre: bool = mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var genre := "%s%s" % [mi.get_parent().get_script().resource_path.get_file() if mi.get_parent().get_script() else str(mi.get_parent().name).left(12), " ombre" if ombre else ""]
		if n > 20000 and mi.get_parent() != _p.vue3d.decor:
			l.append([n, "%s %s/%s %d m" % [genre, mi.get_parent().get_parent().name, mi.name, _p.vue3d.camera.global_position.distance_to(mi.global_position)]])
		sommes[genre] = sommes.get(genre, 0) + n
		if mi is MultiMeshInstance3D and mi.get_parent() == _p.vue3d.decor:
			for nom in _p.vue3d.decor._traits:
				var r: int = _p.vue3d.decor._traits[nom].find(mi)
				if r >= 0:
					l.append([n, "%s%s x%d" % [nom, ["", " moyen", " loin", " OMBRE", " ombre", " fond"][r], mi.multimesh.visible_instance_count]])
	l.sort_custom(func(x, y): return x[0] > y[0])
	print(sommes)
	print(l.slice(0, 40))
	var v: Node = _p.vue3d
	var quoi := {"tout": [], "sans décor": [v.decor], "sans herbe ni sol": v._terrains.values(), "sans gens": v._acteurs.values()}
	for q in quoi:
		for n in quoi[q]:
			n.visible = false
		for i in 3:
			await RenderingServer.frame_post_draw
		print(q, " : ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		for n in quoi[q]:
			n.visible = true
	v._soleil.shadow_enabled = false
	for i in 3:
		await RenderingServer.frame_post_draw
	print("sans ombres : ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))


func _fonder(quoi: String) -> void:
	var aide: GDScript = load("res://tests/aide_cite.gd")
	var etat := root.get_node("Etat")
	var tech := root.get_node("Technologies")
	var c: Node = _p.monde
	var temps := quoi.get_slice("+", 0)
	var age := {"briques": 1, "colombages": 2, "ouvriere": 3, "immeuble": 4, "tour_jardin": 5}[temps] as int
	var ages := ["prehistoire", "antiquite", "ages_intermediaires", "industriel", "moderne", "futurisme"]
	for e in Donnees_().technologies:
		if ages.find(str(e.get("age", ""))) <= age:
			tech.etats[e["id"]]["etat"] = "maitrisee"
	tech.progression_changee.emit()
	c.placer_objet("feu_tribu", (_depart + Vector2(40, 0)).round())
	_p.camp.zone_de_pose({})
	etat.gestion_tribu = true
	etat.etat_tribu = 100.0
	var cite: Node = c.cite
	if not cite.existe():
		cite.fonder()
	etat.cite["population"] = 400.0
	for q in [["maisons", Vector2(620, 330)], ["champs", Vector2(330, 180)], ["ateliers", Vector2(260, 130)]] + ([["usines", Vector2(420, 200)]] if age >= 3 else []):
		aide.tracer(cite, q[0], aide.site(cite, q[0], q[1], [150, 900]))
	var n := 0
	for l in cite.lots():
		if l["t"] == "maisons":
			l["r"] = "construire_maison_torchis" if temps == "torchis" else "batir_" + ("maison_" if temps in ["briques", "colombages", "ouvriere"] else "") + temps
			n += 1
			if n % 9 == 4:                     # celle-là sort de terre
				l["v"] = l["r"]
				l["r"] = ""
				l["n"] = cite._matieres("maisons", l["v"]).size() / 2
		else:
			var b: Array = cite.quartier(l["t"])["batiments"]
			l["r"] = str(b[int(l["k"]) % b.size()]["recette"])
		if l["t"] == "ateliers":
			print(l["r"])
	for l in cite.lots():
		cite._raser(cite.zone_de(l).grow(14.0))
	cite._tout_redessiner()
	cite._refaire_rues()
	for r in cite._rues.values():
		for i in r.trait_.size():
			cite._raser(Rect2(r.trait_[i], Vector2.ZERO).grow(24.0))
	if quoi.contains("+fer"):
		var bo: Vector2 = cite.centre()
		var brut := PackedVector2Array()
		for dy in range(100, 1400, 40):          # la première longue bande sèche et dégagée
			for sens in [1, -1]:
				if not brut.is_empty():
					continue
				var essai := PackedVector2Array()
				for i in 60:
					essai.append(bo + Vector2(-350 + i * 12, dy * sens + 40.0 * sin(i / 9.0)))
				if Array(essai).all(func(q): return not c.eau_bloque(q) and not cite.dans_un_quartier(q)):
					brut = essai
		c.placer_objet("gare", (brut[4] + Vector2(0, -20)).round())
		c.placer_objet("houillere", (brut[-8] + Vector2(0, -20)).round())
		c.placer_objet("bureau_telegraphe", (brut[25] + Vector2(0, -30)).round())
		for q in brut:
			cite._raser(Rect2(q, Vector2.ZERO).grow(40.0))
		print("rails ", cite.voies.tracer(brut))
		while cite.voies.avancer(func(_id): return true):
			pass
		cite.voies.montrer()
		_lieu = brut[12] + Vector2(0, 40)
		var voie := brut
		var cumul := PackedFloat32Array([0.0])
		for i in range(1, voie.size()):
			cumul.append(cumul[-1] + voie[i].distance_to(voie[i - 1]))
		var s := 330.0
		for q in ["locomotive", "tender", "houille", "houille", "couvert", "voiture"]:
			var w: Node2D = load("res://scripts/voies_ferrees.gd").Wagon.new()
			c.objets.add_child(w)
			var long := float(root.get_node("Donnees").trains["vehicules"][q]["long_u"])
			var la: float = s - long / 2.0
			s -= long + 3.0
			w.montrer(q, cite.voies.place(voie, cumul, la), cite.voies.cap(voie, cumul, la, long * 0.3), la)
	if quoi.contains("+courant"):                         # la ville éclairée
		etat.cite["courant"] = {"part": 1.0, "usines": true, "du": {}}
		cite.courant._planter()
		print("réverbères ", cite.courant._reverberes.size())
	print(cite.lots().size(), " terrains, rues ", cite._rues.size(), " places ", cite._places.size())
	var m: Array = cite.lots().filter(func(l): return l["t"] == "maisons")
	_p.humain.position = Vector2(float(m[m.size() / 2]["s"][0]), float(m[m.size() / 2]["s"][1]))
	if quoi.contains("+fer"):
		_p.humain.position = _lieu
	if quoi.contains("+usine"):
		var us: Array = cite.lots().filter(func(l): return l["t"] == "usines")
		if not us.is_empty():
			_p.humain.position = Vector2(us[0]["x"], float(us[0]["y"]) + 40.0)
	for i in 10:
		await process_frame
	if quoi.contains("+courant"):
		etat.cite["courant"] = {"part": 1.0, "usines": true, "du": {}}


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
			j.play(geste if j.has_animation(geste) else "va_140" if j.has_animation("va_140") else j.get_animation_list()[1])
			j.seek(t * j.current_animation_length, true)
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
		if quoi.contains("caravane"):                     # les marchands n'existent qu'une fois le bronze su
			for t in ["bronze", "commerce_etain"]:
				root.get_node("Technologies").etats[t]["etat"] = "maitrisee"
			root.get_node("Technologies").progression_changee.emit()
		for mot in quoi.substr(5).split(" "):
			var o: Node = c.placer_objet(mot.get_slice("=", 0), _p.humain.position + Vector2(x, float(OS.get_environment("EN_Y")) if OS.get_environment("EN_Y") != "" else -20.0))
			x += 60.0
			for r in mot.get_slice("=", 1).split(",") if mot.contains("=") else []:
				o.contenu[r.get_slice("*", 0)] = int(r.get_slice("*", 1))
			o.maj_ratelier()
			if mot == "charrette":                         # une vache entre les brancards
				o.suivi["tire"] = {"id": OS.get_environment("BETE") if OS.get_environment("BETE") != "" else "vache", "etat": {"n": 0}}
			if mot == "ecurie":
				o.suivi["petits"] = [1, 2]
				root.get_node("Etat").ajouter({"cheval": 5})
			if mot == "centre_spatial":                    # la fusée monte depuis T secondes
				for e in Donnees_().technologies:
					root.get_node("Technologies").etats[e["id"]]["etat"] = "maitrisee"
				c.cite.espace._passer("montee")
				c.cite.espace._depuis = float(OS.get_environment("T"))
				c.cite.espace.set_process(false)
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
	if quoi.begins_with("parade"):                        # LIEU=parade:route|troupe|mer|rail|siege|dressage+fer : tout ce qui marche, roule ou flotte, sans attendre la partie
		await _defiler(quoi.trim_prefix("parade:"))
		return
	if quoi.begins_with("cite"):                          # LIEU=cite:briques|colombages|ouvriere|immeuble|tour_jardin : une ville de ce temps ; +fer : sa voie ferrée
		await _fonder(quoi.trim_prefix("cite:"))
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


# ------------------------------------------------------------------ une parade
class Meneur extends Node:
	var l: Array = []                          # [ce qui avance, ce qu'on lui demande, sa vitesse]
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		for x in l:
			if not is_instance_valid(x[0]):
				continue
			var v: Dictionary = x[1]
			v["p"] = v["de"] + (v["vers"] as Vector2) * float(x[2]) * t
			if v.has("tour"):                  # un coup qui recommence
				v["part"] = fposmod(t / 1.1 + float(v["tour"]), 1.0)
			x[0].vouloir(v) if x[0].has_method("vouloir") else x[0].montrer(v, delta, true)


func _defiler(quoi: String) -> void:
	var c: Node = _p.monde
	var tech := root.get_node("Technologies")
	var jusque := ["prehistoire", "antiquite", "ages_intermediaires"].find(quoi.get_slice("+", 1)) if quoi.contains("+") else 1
	for e in Donnees_().technologies:
		if ["prehistoire", "antiquite", "ages_intermediaires", "industriel"].find(str(e.get("age", ""))) in range(0, jusque + 1):
			tech.etats[e["id"]]["etat"] = "maitrisee"
	tech.progression_changee.emit()
	var m := Meneur.new()
	root.add_child(m)
	var h: Vector2 = _p.humain.position
	if not quoi.begins_with("mer"):            # un pré sec et large
		for r in range(200, 4000, 40):
			var bon := false
			for a in 16:
				var q: Vector2 = _depart + Vector2.from_angle(a * TAU / 16.0) * r
				if range(12).all(func(k): return c.eau_a(q + Vector2.from_angle(k * TAU / 12.0) * 190.0) == 0 and c.eau_a(q + Vector2.from_angle(k * TAU / 12.0) * 90.0) == 0):
					h = q
					bon = true
					break
			if bon:
				break
		_p.humain.position = h
		_lieu = h
		c.suivre(h, true)
		for i in 5:
			await process_frame
	var Troupe: GDScript = load("res://scripts/troupe.gd")
	var ajoute := func(o: Node2D, v: Dictionary, vite: float) -> void:
		c.objets.add_child(o)
		v["de"] = v["p"]
		v["allure"] = vite
		if o.has_method("configurer") and o.get_script().resource_path != "":
			o.configurer(hash(v["p"]), v, 30.0)
		else:
			o.configurer(hash(v["p"]), v, 30.0) if v.has("outil") else o.configurer(v["qui"])
		m.l.append([o, v, vite])
	for q in c.autour(h, 260.0):
		if q.def.get("categorie", "") != "":
			q.visible = false
			c.retirer_objet(q)
	match quoi.get_slice("+", 0):
		"troupe":
			for i in 10:
				var v := {"p": h + Vector2(-60 + (i % 5) * 26, 20 + (i / 5) * 24), "vers": Vector2.RIGHT, "blason": i % 9, "outil": ["lance_bronze", "epee_fer", "arc", "hache_fer", "epieu"][i % 5], "bouclier": i % 5 != 2,
					"casque": ["casque_bronze", "casque_fer", ""][i % 3], "cuirasse": ["cuirasse_bronze", "cuirasse_cuir", ""][i % 3], "panache": "panache_2" if i == 1 else "", "geste": "lancer", "part": -1.0, "couleur": ["ocre_rouge", "gris"][i % 2], "ennemi": i % 2 == 1}
				if i >= 5:
					v["tour"] = i * 0.17
				if i == 1:
					v["etendard"] = 0
				ajoute.call(Troupe.Soldat.new(), v, 22.0 if i < 5 else 0.0)
			for i in 4:
				var v := {"p": h + Vector2(-70 + i * 46, 84), "vers": Vector2.RIGHT, "blason": 0, "outil": ["lance_bronze", "arc", "epee_fer", "lance_fer"][i], "bouclier": i != 1, "casque": "casque_bronze", "geste": "lancer", "part": -1.0,
					"couleur": "ocre_rouge", "monture": "char_guerre" if i == 3 else "cheval_selle"}
				if i > 0:
					v["tour"] = i * 0.21
				ajoute.call(load("res://scripts/monte.gd").new(), v, [34.0, 0.0, 0.0, 26.0][i])
		"route":
			var Marcheur: GDScript = load("res://scripts/convois.gd").Marcheur
			for x in [["marchand_convoi", -70, 30, true], ["cheval_bate", -40, 30, true], ["char_boeufs", -70, 60, false], ["chariot_rayons", 10, 60, false], ["chariot_bache", 10, 96, false], ["char_guerre", -90, 96, false]]:
				ajoute.call(Marcheur.new(), {"p": h + Vector2(x[1], x[2]), "vers": Vector2.RIGHT, "qui": {"bete" if x[3] else "char": x[0]}}, 18.0)
		"siege":
			for i in 3:
				ajoute.call(load("res://scripts/belier.gd").new(), {"p": h + Vector2(-70 + i * 66, 50), "vers": Vector2.RIGHT, "outil": "", "engin": ["belier", "catapulte", "bombarde"][i], "part": -1.0, "tour": i * 0.2}, 0.0)
			for i in 7:
				var s := Sprite2D.new()
				s.texture = root.get_node("Donnees").texture(["props/campement/tente_1.png", "props/campement/tente_2.png", "props/campement/vivres.png", "props/campement/ratelier.png", "props/campement/pieux.png", "sprites/guerre/trophee.png", "sprites/guerre/bouclier_1.png"][i])
				s.position = h + Vector2(-110 + i * 40, 100 + (i % 2) * 14)
				c.objets.add_child(s)
		"mer":
			var bon := Vector2.INF
			for r in range(100, 6000, 60):
				for a in 24:
					var q: Vector2 = _depart + Vector2.from_angle(a * TAU / 24.0) * r
					if bon == Vector2.INF and [Vector2.ZERO, Vector2(260, 0), Vector2(-260, 0), Vector2(0, 260), Vector2(0, -260), Vector2(130, 130), Vector2(-130, 130)].all(func(d): return c.eau_bloque(q + d)):
						bon = q
			print("mer ", bon - _depart)
			_p.humain.position = bon
			_p.humain.visible = false
			var l := ["barque", "marchand", "triere", "cogue", "nef", "caraque", "galion", "vapeur"]
			for i in l.size():
				var n: Node2D = load("res://scripts/navire.gd").new()
				c.objets.add_child(n)
				n.configurer(l[i], i * 31)
				var v := {"p": bon + Vector2(-255 + (i % 4) * 170, -90 + (i / 4) * 130), "vers": Vector2.RIGHT.rotated(-0.5), "cap": -0.5, "canons": l[i] in ["caraque", "galion"], "blason": [0, 0, 2, 0, 3, 0, -1, 0][i], "quai": l[i] == "marchand"}
				v["de"] = v["p"]
				m.l.append([n, v, 0.0 if v["quai"] else 12.0])
	for i in 6:
		await process_frame
