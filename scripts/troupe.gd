extends Node2D
## Les soldats qu'on voit (scripts/diplomatie.gd) : les gardes devant les casernes, et le corps commun à tous les
## soldats du jeu (ceux d'une bataille : scripts/champ_de_bataille.gd ; en marche : scripts/convois.gd). Réglages : data/diplomatie.json « troupe ».

var diplo: Node = null
var _gens: Dictionary = {}            # clé -> Soldat
var _attente := 0.0
var _entendu := [-1, ""]              # attaque et phase déjà entendues
var _trophee: Sprite2D = null
var _sig_trophee := ""
var _bornes: Bornes = null             # les terres tenues et leur garde (scripts/bornes.gd)
var bataille: Node2D = null            # la bataille devant la cité (scripts/champ_de_bataille.gd)


func configurer(d: Node) -> void:
	diplo = d
	_bornes = Bornes.new(d)
	bataille = preload("res://scripts/champ_de_bataille.gd").new()
	add_child(bataille)
	bataille.configurer(d)


func conf() -> Dictionary:
	return Donnees.diplomatie["troupe"]


func _process(delta: float) -> void:
	Soldat.horloge += delta
	_attente -= delta
	if _attente > 0.0 or diplo.cite.carte == null or not diplo.cite.existe() or diplo.partie.humain == null:
		return
	_attente = 0.25
	montrer(_voulus())
	_dresser_le_trophee()
	_sonner()


## Les grands moments de l'attaque s'entendent quand ils commencent : le cor à l'annonce, la charge, la fuite.
func _sonner() -> void:
	var a: Dictionary = diplo.cite.perils.actif()
	if not a.has("dx"):
		return
	var phase: String = diplo.phase(a)
	var avant: String = _entendu[1] if _entendu[0] == int(a["k"]) else ""
	if avant == phase:
		return
	_entendu = [int(a["k"]), phase]
	if phase == "arrive" and float(a["t"]) < 3.0:
		Sons.moment("attaque_annoncee")
	elif avant != "" and phase == "fuite" and str(a["issue"]) != "paye":
		Sons.moment("fuite", champ(a))


## La mêlée, de loin : 1 quand on y est, 0 au-delà de portee.
func rumeur(p: Vector2, portee: float) -> float:
	return clampf(1.0 - p.distance_to(bataille.foyer()) / portee, 0.0, 1.0) if bataille.au_contact() else 0.0


## À quelle distance de la mêlée se trouve ce point : les habitants s'en écartent.
func ecart(p: Vector2) -> float:
	return bataille.ecart(p)


## Où l'on se bat, ou bien où l'on se battra.
func champ(a: Dictionary) -> Vector2:
	var f: Vector2 = bataille.foyer()
	return f if f != Vector2.INF and bataille.au_contact() else Vector2(float(a["x"]), float(a["y"]))


## La troupe qui approche et se range, plus ou moins près ; pendant le combat, on entend la mêlée.
func pas_de_troupe(p: Vector2, portee: float) -> float:
	var a: Dictionary = diplo.cite.perils.actif()
	return troupe_en_marche(bataille.gens, p, portee) if a.has("dx") and not bataille.au_contact() else 0.0


## Au moins trois soldats en marche : un garde seul ne fait pas une troupe.
static func troupe_en_marche(gens: Dictionary, p: Vector2, portee: float) -> float:
	var n := 0
	var pres := portee
	for s in gens.values():
		if is_instance_valid(s) and s is Soldat and s.en_marche():
			n += 1
			pres = minf(pres, p.distance_to(s.position))
	return 0.0 if n < 3 else 1.0 - pres / portee


## Fait paraître, marcher ou disparaître les soldats pour que l'on voie ceux-là.
func montrer(voulus: Dictionary) -> void:
	for cle in _gens.keys():
		if not is_instance_valid(_gens[cle]):
			_gens.erase(cle)
		elif not voulus.has(cle):
			_gens[cle].partir()
			_gens.erase(cle)
	for cle in voulus:
		var v: Dictionary = voulus[cle]
		if not _gens.has(cle):
			var s := Soldat.new()
			diplo.cite.carte.objets.add_child(s)
			s.configurer(hash([Etat.graine, "soldat", cle]), v, float(conf()["vitesse_u_s"]))
			_gens[cle] = s
		_gens[cle].vouloir(v)


func _voulus() -> Dictionary:
	var res := {}
	if not diplo.cite.perils.actif().has("dx"):      # en pleine attaque, ils sont dans la bataille
		_gardes(res)
		_chef(res)
	var vu: Vector2 = diplo.cite.carte.regard if diplo.partie.vue_haute else diplo.partie.humain.position
	for cle in res.keys():
		if res[cle]["p"].distance_to(vu) > float(conf()["autour_u"]):
			res.erase(cle)
	_bornes.suivre(vu, res)
	return res


func casernes() -> Array:
	return diplo.partie.camp.batiments().filter(func(o): return o.def["camp"].get("cite_postes", {}).has("soldat"))


## Ce qu'un des nôtres montre de son équipement (scripts/armee.gd).
static func habits(h: Dictionary) -> Dictionary:
	return {"outil": h["arme"], "bouclier": h["bouclier"] != "", "casque": h["tete"], "cuirasse": h["corps"], "monture": h.get("monture", ""),
		"panache": Armee.rangs()[int(h.get("rang", 0))].get("panache", "")}


func _gardes(res: Dictionary) -> void:
	var tenues: Array = diplo.armee.tenues(mini(diplo.au_camp(), casernes().size() * int(conf()["gardes"])))
	var place := Vector2(conf()["garde_u"][0], conf()["garde_u"][1])
	var pas := Vector2(conf()["garde_pas_u"][0], conf()["garde_pas_u"][1])
	for o in casernes():
		for i in int(conf()["gardes"]):
			if tenues.is_empty():
				return
			res["garde:%s:%d" % [str(o.position), i]] = {"p": o.position + place + pas * i, "de": o.position + place,
				"blason": 0, "geste": "", "vers": Vector2.DOWN}.merged(habits(tenues.pop_front()))


## Le chef de guerre se tient devant la première caserne, son étendard levé.
func _chef(res: Dictionary) -> void:
	var c := casernes()
	if diplo.chef.au_camp() and not c.is_empty():
		var p: Vector2 = c[0].position + Vector2(conf()["chef_u"][0], conf()["chef_u"][1])
		res["chef:%d" % int(diplo.chef.etat()["n"])] = {"p": p, "de": p, "geste": "", "vers": Vector2.DOWN}.merged(diplo.chef.habits())


## Les boucliers des vaincus, sur leur poteau, près de la caserne (scripts/gloire.gd).
func _dresser_le_trophee() -> void:
	var c := casernes()
	var liste: Array = diplo.gloire.trophees()
	var sig := str(liste) + (str(c[0].position) if not c.is_empty() else "")
	if sig == _sig_trophee and (_trophee == null or is_instance_valid(_trophee)):
		return
	_sig_trophee = sig
	if is_instance_valid(_trophee):
		_trophee.queue_free()
	_trophee = null
	if c.is_empty() or liste.is_empty():
		return
	var d: Dictionary = Gloire.conf()["trophee"]
	_trophee = Sprite2D.new()
	_trophee.texture = Donnees.texture(str(d["image"]))
	_trophee.offset = Vector2(0, -_trophee.texture.get_height() / 2.0)
	_trophee.position = c[0].position + Vector2(d["place_u"][0], d["place_u"][1])
	for i in mini(liste.size(), int(d["montres"])):
		var b := Sprite2D.new()
		b.texture = Donnees.texture("sprites/guerre/bouclier_%d.png" % int(liste[i]["b"]))
		b.position = Vector2(d["boucliers"][i][0], d["boucliers"][i][1])
		_trophee.add_child(b)
	diplo.cite.carte.objets.add_child(_trophee)


func couleur(blason: int) -> String:
	var l: Array = conf()["couleurs"]
	return str(l[blason % l.size()])


## Ce qui jaillit d'un coup : des éclats clairs sur un bouclier, de la poussière sous des pieds qui glissent.
class Eclat extends Node2D:
	var _grains: Array = []              # [départ, vitesse, taille]
	var _couleur := Color.WHITE
	var _vie := 0.3
	var _t := 0.0

	func jaillir(poussiere: bool, graine: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = graine
		_couleur = Donnees.couleur("sable_2" if poussiere else "ciel_4")
		_vie = 0.7 if poussiere else 0.22
		for i in (7 if poussiere else 6):
			var v := Vector2(rng.randf_range(-14, 14), rng.randf_range(-9, 1)) if poussiere else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(22, 46)
			_grains.append([Vector2(rng.randf_range(-3, 3), 0), v, rng.randf_range(1.5, 3.0) if poussiere else 1.0])

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t >= _vie:
			queue_free()

	func _draw() -> void:
		var u := _t / _vie
		var c := _couleur
		c.a = (0.5 if _vie > 0.5 else 1.0) * (1.0 - u)
		for g in _grains:
			var q: Vector2 = ((g[0] + g[1] * _t) * 2.0).round() / 2.0
			if _vie > 0.5:
				draw_circle(q, float(g[2]) * (1.0 + u), c)
			else:
				draw_line(q, q - g[1].normalized() * 2.5, c, 1.0)


## L'étendard d'un chef de guerre, planté dans son dos ; l'étoffe flotte (outils/assets_guerre.py).
class Etendard extends Sprite2D:
	func _init(blason: int) -> void:
		var d: Dictionary = Donnees.combat["chef"]["etendard"]
		texture = Donnees.texture("sprites/guerre/etendard_%d.png" % blason)
		hframes = int(d["images"])
		centered = false
		show_behind_parent = true
		offset = -Vector2(d["pied"][0], d["pied"][1]) / float(Donnees.ECHELLE_ART)
		position = Vector2(d["place"][0], d["place"][1])

	func _process(_delta: float) -> void:
		frame = int(Soldat.horloge * float(Donnees.combat["chef"]["etendard"]["par_s"])) % hframes


# ------------------------------------------------------------------ un soldat
## Un corps de la tribu, sa lance en main et son bouclier au bras. Il marche vers sa place et s'y tient.
class Soldat extends Node2D:
	
	static var _corps: Dictionary = {}          # « silhouette:tenue » -> images partagées par tous
	static var horloge := 0.0                   # la même pour les deux combattants d'une paire

	var sprite: AnimatedSprite2D = null
	var _main := Sprite2D.new()
	var _bouclier: Sprite2D = null
	var _decl: Dictionary = {}
	var _sources: Dictionary = {}
	var _outil := ""
	var _voulu: Dictionary = {}
	var _vitesse := 26.0
	var _cadence := 34.5
	var _vue := "face"
	var _suivi: Array = []
	var _suivi_nom := ""
	var _tarde := 0.0
	var _offset := Vector2.ZERO
	var _pare := 0.0                 # son bouclier se lève
	var choisi := false:             # le joueur l'a choisi : un anneau à ses pieds
		set(x):
			if x != choisi:
				choisi = x
				queue_redraw()
	var _fond := 0.0                 # de combien il s'enfonce dans l'eau d'un gué
	var _crie := false               # il a crié victoire
	var _image := -1                 # la dernière image de son tir
	var _fils: Outillage.Fils = null # la corde de son arc

	func configurer(graine: int, v: Dictionary, vitesse: float) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = graine
		position = v["de"]
		_vitesse = vitesse * rng.randf_range(0.92, 1.08)
		_tarde = float(v.get("court", 0.0)) + rng.randf_range(0.0, 0.3)
		var p := Apparence.au_hasard(rng)
		var var_ := int(Apparence.silhouette(p["silhouette"])["variante"])
		var tenues: Dictionary = Donnees.population["variantes"][var_]["tenues"]
		var tenue: String = "vetement_chaud" if Etat.saison().get("id", "") == "hiver" else "vetement_leger"
		var epoque := TenuesEpoque.actuelle() if int(v["blason"]) >= 0 else ""      # les brigands n'ont que des peaux
		_decl = TenuesEpoque.choisir(tenues, tenue, epoque)
		var cle := str(_decl["feuille"])
		sprite = FabriqueSprites.creer(_decl, true)
		if _corps.has(cle):
			sprite.sprite_frames = _corps[cle]
		else:
			_corps[cle] = sprite.sprite_frames
		_sources = FabriqueSprites.sources(_decl)
		_offset = sprite.offset
		if v.has("couleur"):                    # à la bataille, chaque camp porte sa couleur
			p["vetement"] = v["couleur"]
		sprite.material = Apparence.materiau(var_, p, epoque)
		var m: Dictionary = _decl["animations"].get("marche", {})
		_cadence = float(m.get("pas_px", 20)) * float(m.get("fps", 10)) / maxf(1.0, float(m.get("frames", 8)))
		add_child(sprite)
		add_child(_main)
		_equiper(v)
		if v.has("etendard"):
			add_child(Etendard.new(int(v["etendard"])))
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.5)
		vouloir(v)

	func vouloir(v: Dictionary) -> void:
		var avant := _voulu
		_voulu = v
		if not avant.is_empty() and ["outil", "bouclier", "casque", "cuirasse", "panache"].any(func(k): return avant.get(k) != v.get(k)):
			_equiper(v)

	## Son arme (« » : à mains nues), son bouclier, son casque et sa cuirasse.
	func _equiper(v: Dictionary) -> void:
		_outil = str(v["outil"])
		_suivi_nom = ""
		var feuille := str(Outillage.dessin(_outil).get("feuille", ""))
		var at := AtlasTexture.new()
		if feuille != "":
			at.atlas = Donnees.texture(feuille)
		_main.texture = at if feuille != "" else null
		# Une hampe brune se perd sur la terre battue : on l'éclaircit un peu ; une lame brille d'elle-même
		var teinte: Array = Donnees.diplomatie["troupe"]["hampe_teinte"]
		_main.self_modulate = Color.WHITE if Armee.piece(_outil).get("lame", false) else Color(teinte[0], teinte[1], teinte[2])
		if _fils:
			_fils.queue_free()
			_fils = null
		if Donnees.outils_en_main["reglages"].get("cordes", {}).has(_outil):
			_fils = Outillage.Fils.new()
			add_child(_fils)
		if _bouclier:
			_bouclier.queue_free()
			_bouclier = null
		if int(v["blason"]) >= 0 and v.get("bouclier", true):
			_bouclier = Sprite2D.new()
			_bouclier.texture = Donnees.texture("sprites/guerre/bouclier_%d.png" % int(v["blason"]))
			add_child(_bouclier)
		for c in sprite.get_children():
			if c is Coiffe:
				c.queue_free()
		for id in [v.get("cuirasse", ""), v.get("casque", ""), v.get("panache", "")]:
			Coiffe.poser(sprite, _decl, id)

	## Le mouvement de son arme ; à mains nues, un coup de poing.
	func _mouvement() -> String:
		return Outillage.mouvement(str(_voulu["geste"]), _outil) if _outil != "" else "coup_court"

	func en_marche() -> bool:
		if _voulu.has("allure"):
			return float(_voulu["allure"]) > 0.0
		return _tarde <= 0.0 and position.distance_to(_voulu["p"]) > 1.5

	## Il s'efface ; tombé au combat, il se couche d'abord.
	func partir() -> void:
		var t := create_tween()
		if _voulu.get("geste", "") != "":
			set_process(false)
			z_index = -1                     # on passe devant lui, jamais dessous
			_main.visible = false
			sprite.pause()
			t.tween_property(sprite, "rotation", (-1.0 if sprite.flip_h else 1.0) * -PI / 2.0, 0.35)
			if _bouclier:
				t.parallel().tween_property(_bouclier, "position", Vector2(6, -2), 0.35)
			var glisse := position + (Vector2(6.0 if sprite.flip_h else -6.0, 0.0))      # jeté en arrière
			t.parallel().tween_property(self, "position", glisse, 0.25)
			_eclat(true, Vector2.ZERO)
			Sons.moment("guerrier_tombe", position)
			t.tween_interval(16.0 if _fond == 0.0 else 1.5)      # le courant l'emporte
		t.tween_property(self, "modulate:a", 0.0, 0.8)
		t.tween_callback(queue_free)

	## Dans l'eau d'un gué, il s'enfonce jusqu'aux genoux, comme tout le monde (scripts/dans_l_eau.gd).
	func _patauger(delta: float) -> void:
		if _voulu.get("assis", false):               # en selle ou dans un char : ses jambes sont dessinées avec la monture
			if _fond >= 0.0:
				_fond = -0.01
				var ma := sprite.material as ShaderMaterial
				if ma != null and _voulu.get("monture", "") in Donnees.combat["montures"]["jambes_cachees"]:
					ma.set_shader_parameter("eau", Color(0, 0, 0, 0))
					ma.set_shader_parameter("coupe", -float(Donnees.combat["montures"]["hanche_u"]))
			return
		var but: float = float(Donnees.carte["patauger"]["genoux_px"]) if _voulu.get("eau", false) else 0.0
		if _fond == but:
			return
		_fond = move_toward(_fond, but, delta * float(Donnees.carte["patauger"].get("vitesse_px_s", 30)))
		var m := sprite.material as ShaderMaterial
		if m != null:
			m.set_shader_parameter("eau", Donnees.couleur("eau_1"))
			m.set_shader_parameter("coupe", -roundf(_fond) - 0.01 if _fond > 0.0 else 1000.0)
		queue_redraw()

	func _draw() -> void:
		if _voulu.get("assis", false):
			return
		var o := Donnees.couleur("nuit_1")
		o.a = 0.28
		if _fond > 0.5:                             # l'écume autour de ses jambes
			for c in [["eau_2", 7.0, 1.6], ["ciel_4", 5.4, 0.9]]:
				draw_set_transform(Vector2(0, -roundf(_fond)), 0.0, Vector2(1.0, 0.4))
				draw_arc(Vector2.ZERO, c[1], 0.0, TAU, 20, Donnees.couleur(c[0]), c[2])
			if choisi:
				draw_arc(Vector2.ZERO, 10.0, 0.0, TAU, 24, Donnees.couleur("ciel_4"), 1.4)
			return
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 5.0, o)
		if _voulu.get("ennemi", false):              # à la bataille, on doit savoir d'un coup d'œil qui est qui
			var r := Donnees.couleur("fruit_2")
			draw_arc(Vector2.ZERO, 8.0, 0.0, TAU, 24, r, 2.0)
			r.a = 0.35
			draw_circle(Vector2.ZERO, 8.0, r)
		if choisi:
			draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 24, Donnees.couleur("nuit_1"), 2.6)
			draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 24, Donnees.couleur("ciel_4"), 1.4)

	func _process(delta: float) -> void:
		if _voulu.has("allure"):          # il suit une colonne (scripts/convois.gd) : on lui dit où il est
			_patauger(delta)
			position = _voulu["p"] + Vector2(0, maxf(0.0, roundf(_fond)))
			sprite.speed_scale = clampf(float(_voulu["allure"]) / _cadence, 0.6, 2.0)
			_pare = maxf(0.0, _pare - delta * 2.5)
			if _voulu.has("part"):        # un coup, à l'image près (scripts/champ_de_bataille.gd)
				if float(_voulu["part"]) >= 0.0 and _montrer_le_coup(_mouvement(), _voulu["vers"], float(_voulu["part"])):
					return
				sprite.position.y = 0.0
				if _voulu.get("joie", false):
					_se_rejouir()
				_tenir("marche" if float(_voulu["allure"]) > 5.0 else "idle", _voulu["vers"])
				return
			if _voulu["geste"] != "":
				_frapper()
			else:
				_tenir("marche" if float(_voulu["allure"]) > 0.0 else "idle", _voulu["vers"])
			return
		if _tarde > 0.0:
			_tarde -= delta
			_tenir("idle", _voulu["vers"])
			return
		sprite.position.y = 0.0
		var d: Vector2 = _voulu["p"] - position
		var allure := _vitesse * float(_voulu.get("vite", 1.0))
		if d.length() > 1.5:
			position += d.limit_length(allure * delta)
			sprite.speed_scale = allure / _cadence
			_tenir("marche", d if d.length() > 30.0 else _voulu["vers"])      # il se range sans tourner le dos
		elif _voulu["geste"] != "":
			sprite.speed_scale = 1.0
			_frapper()
		else:
			sprite.speed_scale = 1.0
			_tenir("idle", _voulu["vers"])

	## L'image du geste de son arme à cette part du mouvement ; faux si sa feuille ne l'a pas.
	func _montrer_le_coup(mvt: String, vers: Vector2, part: float) -> bool:
		_tourner(vers)
		_preparer(mvt)
		if _suivi.is_empty():
			return false
		var nom := Outillage.nom_anim(mvt, _vue)
		if sprite.animation != nom:
			sprite.play(nom)
		sprite.pause()
		sprite.frame = mini(int(part * _suivi.size()), _suivi.size() - 1)
		_poser_le_coup()
		return true

	func _preparer(mvt: String) -> void:
		var nom := Outillage.nom_anim(mvt, _vue)
		if _suivi_nom != nom:
			var feuille := str(_decl["feuille"]) if _vue == "" else str(_decl["directions"][_vue]["feuille"])
			_suivi = Outillage.preparer(sprite, feuille, mvt, _vue)
			_suivi_nom = nom if not _suivi.is_empty() else ""

	func _poser_le_coup() -> void:
		var im: Dictionary = _suivi[mini(sprite.frame, _suivi.size() - 1)]
		var c: Vector2 = im["corps"]
		sprite.offset = _offset + Vector2(-c.x if sprite.flip_h else c.x, c.y)
		_main.visible = not im["cache"]
		_placer(float(im["x"]), float(im["y"]), float(im["angle"]), im)
		_poser_bouclier()

	## Victoire : ils sautent, l'arme levée.
	func _se_rejouir() -> void:
		if not _crie:
			_crie = true
			Sons.moment("victoire", global_position)
		sprite.position.y = -roundf(4.0 * maxf(0.0, sin(horloge * 6.0 + position.y * 0.05)))

	## Un coup arrive sur lui : il pare, ou il encaisse.
	func encaisser(issue: String, arme: String) -> void:
		Sons.moment({"pare": "coup_pare", "touche": "coup_porte"}.get(issue, "coup_vide"), global_position, arme)
		if issue == "pare":
			_pare = 1.0
			_eclat(false, (_voulu["vers"] as Vector2) * 7.0 + Vector2(0, -14))
		elif issue == "touche":
			sprite.self_modulate = Color(1.7, 1.5, 1.5)
			create_tween().tween_property(sprite, "self_modulate", Color.WHITE, 0.25)

	func _eclat(poussiere: bool, p: Vector2) -> void:
		var e := Eclat.new()
		e.position = position + Vector2(0, 1)
		get_parent().add_child(e)
		if not poussiere:
			e.position = position + p
			e.z_index = 1
		e.jaillir(poussiere, hash([position, horloge]))

	func _tourner(d: Vector2) -> void:
		_vue = FabriqueSprites.vue(d, _vue)
		if absf(d.x) > 0.1:
			sprite.flip_h = d.x < 0.0

	## Au repos ou en marche : la lance dressée dans la main.
	func _tenir(anim: String, d: Vector2) -> void:
		_tourner(d)
		var nom := FabriqueSprites.nom(sprite, anim, _vue)
		if sprite.animation != nom or not sprite.is_playing():
			sprite.play(nom)
		sprite.offset = _offset
		var src: Array = _sources.get(nom, [])
		var suivi: Array = Donnees.outils_en_main["repos"].get(TenuesEpoque.origine(str(src[0])), {}).get(str(src[1]), []) if not src.is_empty() else []
		_main.visible = sprite.frame < suivi.size()
		if _main.visible:
			var reg: Dictionary = Donnees.outils_en_main["reglages"]
			_placer(float(suivi[sprite.frame][0]), float(suivi[sprite.frame][1]), float(reg["angles_repos"].get(_outil, reg.get("angle_repos", -60))))
		_poser_bouclier()

	## Le geste de son arme (scripts/outillage.gd), comme le personnage du joueur.
	func _frapper() -> void:
		_tourner(_voulu["vers"])
		var mvt := _mouvement()
		var nom := Outillage.nom_anim(mvt, _vue)
		_preparer(mvt)
		if _suivi.is_empty():
			_tenir("idle", _voulu["vers"])
			return
		if sprite.animation != nom:
			sprite.play(nom)
			sprite.frame = randi_range_sur(_suivi.size())
		_tirer(mvt)
		_poser_le_coup()

	## La flèche part à l'instant du geste.
	func _tirer(mvt: String) -> void:
		var part: Dictionary = Outillage.reglages(mvt).get("part", {})
		var avant := _image
		_image = sprite.frame
		if part.is_empty() or _outil != "arc":
			return
		var i := int(float(part["t"]) / float(Outillage.reglages(mvt)["duree"]) * _suivi.size())
		if (avant < i or _image < avant) and _image >= i:
			var but: Vector2 = position + _voulu["vers"] * float(Donnees.diplomatie["troupe"]["tir_u"]) + Vector2(absi(hash([position, horloge])) % 40 - 20, -6)
			Sons.moment("tir", position)
			Outillage.envoyer(get_parent(), str(part["quoi"]), position + _main.position, but)

	## Chacun frappe à son moment, d'après sa place.
	func randi_range_sur(n: int) -> int:
		return absi(hash([_voulu["p"], _outil])) % maxi(1, n)

	func _placer(x: float, y: float, angle: float, im := {}) -> void:
		Outillage.orienter(_main, _outil, angle, sprite.flip_h)
		_main.position = sprite.position + Vector2(-x if sprite.flip_h else x, y)
		_main.show_behind_parent = _vue == "dos"
		if _fils:
			_fils.show_behind_parent = _main.show_behind_parent
			_fils.montrer(_outil, im if not im.is_empty() else {"angle": angle, "corde": 0.0, "ligne": 0.0, "trait": NAN}, _main.position, _voulu["vers"] * 60.0, sprite.flip_h,
				Donnees.outils_en_main["projectiles"]["fleche"])

	## À son bras libre : devant lui de face et de profil, caché derrière son corps de dos.
	func _poser_bouclier() -> void:
		if _bouclier == null:
			return
		var b: Array = Donnees.diplomatie["troupe"]["bouclier_u"]
		var x := float(b[0])
		if _vue == "face":
			x = -7.0
		elif _vue == "dos":
			x = -8.0
		x += 4.0 * _pare * (1.0 if _vue == "" else 0.0)          # il le met devant lui pour parer
		_bouclier.position = Vector2(-x if sprite.flip_h else x, float(b[1]) - 4.0 * _pare) + Vector2(0, sprite.position.y)
