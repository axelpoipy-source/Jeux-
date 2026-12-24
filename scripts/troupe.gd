extends Node2D
## Les soldats qu'on voit (scripts/diplomatie.gd) : les gardes devant les casernes, la troupe qui se bat devant
## la cité et ceux qui la défendent (les colonnes en marche : scripts/convois.gd). Rien n'est gardé ici :
## tout se déduit de l'état, chez l'hôte comme chez l'invité. Réglages : data/diplomatie.json « troupe ».

var diplo: Node = null
var _gens: Dictionary = {}            # clé -> Soldat
var _attente := 0.0
var _terrain: Array = []              # places des duels de cette attaque
var _terrain_de := -1


func configurer(d: Node) -> void:
	diplo = d


func conf() -> Dictionary:
	return Donnees.diplomatie["troupe"]


func _process(delta: float) -> void:
	Soldat.horloge += delta
	_attente -= delta
	if _attente > 0.0 or diplo.cite.carte == null or not diplo.cite.existe() or diplo.partie.humain == null:
		return
	_attente = 0.25
	montrer(_voulus())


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
	_gardes(res)
	var a: Dictionary = diplo.cite.perils.actif()
	if a.has("dx"):
		_combat(res, a)
	var vu: Vector2 = diplo.cite.carte.regard if diplo.partie.vue_haute else diplo.partie.humain.position
	for cle in res.keys():
		if res[cle]["p"].distance_to(vu) > float(conf()["autour_u"]):
			res.erase(cle)
	return res


func casernes() -> Array:
	return diplo.partie.camp.batiments().filter(func(o): return o.def["camp"].get("cite_postes", {}).has("soldat"))


func _combien(n: int) -> int:
	return clampi(ceili(n / float(conf()["un_sur"])), mini(n, 2), int(conf()["max"]))


## Ce qu'un des nôtres montre de son équipement (scripts/armee.gd).
static func habits(h: Dictionary) -> Dictionary:
	return {"outil": h["arme"], "bouclier": h["bouclier"] != "", "casque": h["tete"], "cuirasse": h["corps"]}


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


## Deux lignes face à face au bord de la cité : elles s'avancent, se battent, et les vaincus s'enfuient.
func _combat(res: Dictionary, a: Dictionary) -> void:
	var ici := Vector2(float(a["x"]), float(a["y"]))
	var d := Vector2(float(a["dx"]), float(a["dy"]))
	var phase: String = diplo.phase(a)
	var p: Dictionary = diplo.cite.perils.decl("attaque")
	var loin := float(a["l"])
	var marche := loin / float(conf()["vitesse_u_s"]) + 2.0
	var approche: bool = phase == "arrive" and float(p["annonce_s"]) - float(a["t"]) > marche
	var v: Dictionary = diplo.voisin(a["v"])
	var eux := _combien(int(a["n"]))
	var issue := str(a["issue"])
	# pendant le combat, chaque camp perd un peu de monde ; les vaincus davantage
	var u := clampf((float(a["t"]) - float(p["annonce_s"])) / float(p["combat_s"]), 0.0, 1.0)
	var r: float = diplo.rapport_de_defense(a)
	var debout_eux := eux - roundi(eux * u * clampf(0.35 * r, 0.1, 0.6)) if issue != "paye" else eux
	var melee := Melee.conf()
	var recule := float(melee["lignes_u"]) - float(conf()["ecart_u"]) * 0.75      # la charge part de là
	var course := float(melee["course"])
	var eux_debout := []
	var nous_debout := []
	for i in eux:
		var place := _rang(ici, d, i, eux)
		if phase == "combat" and i >= debout_eux:
			continue
		place += d * recule
		var x := {"p": place, "de": place + d * loin, "blason": int(v.get("blason", 1)), "outil": str(conf()["outil_voisin"]), "geste": "", "vers": -d}
		if approche and a.get("pts", []).size() > 2:
			continue                         # encore sur la route : scripts/convois.gd les montre
		if approche or phase == "fuite":
			x["p"] = place + d * loin
			x["de"] = place + d * loin
			x["vers"] = d if phase == "fuite" else -d
			x["vite"] = course if phase == "fuite" else 1.0
		if phase == "fuite" and i >= debout_eux:
			continue
		if diplo.cite.carte.eau_a(x["p"]) == 0:
			res["eux:%d:%d" % [int(a["k"]), i]] = x
			eux_debout.append(x)
	if issue == "paye":
		return
	var rangs := []
	for h in diplo.armee.tenues(_combien(diplo.au_camp())):
		rangs.append([0, h["arme"], habits(h)])
	if a["allies"]:
		for cle in diplo.allies():
			for i in 2:
				rangs.append([int(diplo.voisin(cle)["blason"]), str(conf()["outil_voisin"])])
	if a["milice"]:
		for i in 4:
			rangs.append([-1, str(conf()["peuple"][i % conf()["peuple"].size()])])
	rangs = rangs.slice(0, int(conf()["max"]) + 4)
	var tombes := roundi(rangs.size() * u * clampf(0.3 / maxf(0.3, r), 0.08, 0.6))
	for i in rangs.size() - tombes:
		var place := _rang(ici, -d, i, rangs.size()) - d * recule
		var x := {"p": place, "de": ici - d * 90.0 + d.orthogonal() * (i * 7.0 - rangs.size() * 3.5), "blason": rangs[i][0], "outil": rangs[i][1],
			"geste": "", "vers": d}
		if rangs[i].size() > 2:
			x.merge(rangs[i][2])
		if issue == "perdu":
			x["p"] = x["de"]
			x["vite"] = course
		elif phase == "fuite":                # on les raccompagne en courant, puis on crie victoire
			x["p"] = ici + d * float(melee["poursuite_u"]) + d.orthogonal() * (i - rangs.size() / 2.0) * 17.0
			x["vite"] = course
			x["joie"] = float(a["t"]) - float(a["fin"]) > float(melee["poursuite_s"])
		if diplo.cite.carte.eau_a(x["p"]) == 0:
			res["nous:%d:%d" % [int(a["k"]), i]] = x
			nous_debout.append(x)
	if phase == "combat":
		var archers := nous_debout.filter(func(x): return Armee.piece(x["outil"]).get("deux_mains", false))
		if archers.size() < nous_debout.size():           # les archers tirent de derrière la mêlée
			nous_debout = nous_debout.filter(func(x): return not x in archers)
			for i in archers.size():
				var q: Vector2 = ici - d * float(conf()["archers_u"]) + d.orthogonal() * (i - (archers.size() - 1) / 2.0) * 20.0
				if diplo.cite.carte.eau_a(q) == 0:
					archers[i]["p"] = q
				archers[i]["geste"] = "lancer"
		_apparier(a, ici, d, eux_debout, nous_debout, mini(eux, rangs.size()))


## Chacun son adversaire ; celui qui n'en a plus court prêter main-forte à un voisin.
func _apparier(a: Dictionary, ici: Vector2, d: Vector2, eux: Array, nous: Array, duels: int) -> void:
	var paires := mini(eux.size(), nous.size())
	if paires == 0:
		return
	if _terrain_de != int(a["k"]):
		_terrain_de = int(a["k"])
		_terrain = Melee.terrain(diplo.cite, ici, duels)
	for camp in 2:
		var gens: Array = [nous, eux][camp]
		for i in gens.size():
			var k: int = i % paires
			var graine := absi(hash([int(a["k"]), "duel", k]))
			# de côté plutôt que de haut en bas : on voit mieux les coups
			var cote := signf(d.x) if absf(d.x) > 0.25 else (1.0 if graine % 2 == 0 else -1.0)
			var axe := Vector2(cote, clampf(d.y, -0.45, 0.45)).normalized()
			gens[i]["duel"] = {"o": _terrain[k % _terrain.size()] + Vector2(0, 16.0 * (k / _terrain.size())), "axe": axe, "graine": graine, "cote": camp, "aide": i / paires}
			gens[i]["vite"] = float(Melee.conf()["course"])
			gens[i]["geste"] = "lancer"


## Place d'un soldat dans sa ligne : des rangs de cinq, un peu en désordre.
func _rang(ici: Vector2, d: Vector2, i: int, n: int) -> Vector2:
	var e := float(conf()["ecart_u"])
	var par := mini(5, n)
	var rang := i / par
	var h := hash([i, n, "rang"])
	return ici + d * (e * (0.75 + rang) + h % 5 - 2) + d.orthogonal() * ((i % par) - (par - 1) / 2.0) * e * 1.4


# ------------------------------------------------------------------ un soldat
## Un corps de la tribu, sa lance en main et son bouclier au bras. Il marche vers sa place et s'y tient.
class Soldat extends Node2D:
	
	static var _corps: Dictionary = {}          # « silhouette:tenue » -> images partagées par tous
	static var horloge := 0.0                   # la même pour les deux combattants d'un duel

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
	var _passe := -1                 # la passe d'armes dont le coup a déjà porté
	var _pare := 0.0                 # son bouclier se lève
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
		sprite = FabriqueSprites.creer(_decl)
		if _corps.has(cle):
			sprite.sprite_frames = _corps[cle]
		else:
			_corps[cle] = sprite.sprite_frames
		_sources = FabriqueSprites.sources(_decl)
		_offset = sprite.offset
		sprite.material = Apparence.materiau(var_, p, epoque)
		var m: Dictionary = _decl["animations"].get("marche", {})
		_cadence = float(m.get("pas_px", 20)) * float(m.get("fps", 10)) / maxf(1.0, float(m.get("frames", 8)))
		add_child(sprite)
		add_child(_main)
		_equiper(v)
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.5)
		vouloir(v)

	func vouloir(v: Dictionary) -> void:
		var avant := _voulu
		_voulu = v
		if not avant.is_empty() and ["outil", "bouclier", "casque", "cuirasse"].any(func(k): return avant.get(k) != v.get(k)):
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
		for id in [v.get("cuirasse", ""), v.get("casque", "")]:
			Coiffe.poser(sprite, _decl, id)

	## Le mouvement de son arme ; à mains nues, un coup de poing.
	func _mouvement() -> String:
		return Outillage.mouvement(str(_voulu["geste"]), _outil) if _outil != "" else "coup_court"

	## Il s'efface ; tombé au combat, il se couche d'abord.
	func partir() -> void:
		var t := create_tween()
		if _voulu.get("geste", "") != "":
			set_process(false)
			_main.visible = false
			sprite.pause()
			t.tween_property(sprite, "rotation", (-1.0 if sprite.flip_h else 1.0) * -PI / 2.0, 0.35)
			if _bouclier:
				t.parallel().tween_property(_bouclier, "position", Vector2(6, -2), 0.35)
			var glisse := position + (Vector2(6.0 if sprite.flip_h else -6.0, 0.0))      # jeté en arrière
			t.parallel().tween_property(self, "position", glisse, 0.25)
			_eclat(true, Vector2.ZERO)
			t.tween_interval(6.0)
		t.tween_property(self, "modulate:a", 0.0, 0.8)
		t.tween_callback(queue_free)

	func _draw() -> void:
		var o := Donnees.couleur("nuit_1")
		o.a = 0.28
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 5.0, o)

	func _process(delta: float) -> void:
		if _voulu.has("allure"):          # il suit une colonne (scripts/convois.gd) : on lui dit où il est
			position = _voulu["p"]
			sprite.speed_scale = maxf(0.6, float(_voulu["allure"]) / _cadence)
			if _voulu["geste"] != "":
				_frapper()
			else:
				_tenir("marche" if float(_voulu["allure"]) > 0.0 else "idle", _voulu["vers"])
			return
		if _tarde > 0.0:
			_tarde -= delta
			_tenir("idle", _voulu["vers"])
			return
		if _voulu.has("duel"):
			_se_battre(delta, _voulu["duel"])
			return
		sprite.position.y = 0.0
		var d: Vector2 = _voulu["p"] - position
		var allure := _vitesse * float(_voulu.get("vite", 1.0))
		if _voulu.get("joie", false):          # victoire : ils sautent, l'arme levée
			_tenir("idle", _voulu["vers"])
			sprite.position.y = -roundf(5.0 * absf(sin(horloge * 7.0 + position.x)))
			return
		if d.length() > 1.5:
			position += d.limit_length(allure * delta)
			sprite.speed_scale = allure / _cadence
			_tenir("marche", d)
		elif _voulu["geste"] != "":
			sprite.speed_scale = 1.0
			_frapper()
		else:
			sprite.speed_scale = 1.0
			_tenir("idle", _voulu["vers"])

	## Un duel : il tient sa place dans la passe d'armes (scripts/melee.gd), et frappe quand c'est à lui.
	func _se_battre(delta: float, x: Dictionary) -> void:
		var graine := int(x["graine"])
		var cote := int(x["cote"])
		var ici: Vector2 = x["o"] + Melee.place(graine, cote, x["axe"], horloge)
		var lui: Vector2 = x["o"] + Melee.place(graine, 1 - cote, x["axe"], horloge)
		if int(x["aide"]) > 0:                 # venu en renfort : il harcèle l'adversaire sur le flanc
			graine = absi(hash([graine, x["aide"]]))
			var flanc: Vector2 = (ici - lui).normalized().rotated(1.1 if int(x["aide"]) % 2 else -1.1)
			ici = lui + flanc * (Melee.place(graine, cote, flanc, horloge).length() + float(Melee.conf()["garde_u"]) * 0.7) * Vector2(1.0, 0.8)
		var d := ici - position
		var course := _vitesse * float(_voulu.get("vite", 1.0))
		if d.length() > 26.0:                  # la charge
			position += d.limit_length(course * delta)
			sprite.speed_scale = course / _cadence
			_tenir("marche", d)
			return
		var avant := position
		position = position.move_toward(ici, course * 1.6 * delta)
		var p := Melee.passe(graine, horloge)
		var coup := float(Melee.conf()["coup_s"])
		var vers := lui - position
		_pare = 0.0
		if p["attaque"] == cote:
			var mvt := _mouvement()
			var m := Outillage.reglages(mvt)
			var s: float = p["s"] - coup + float(m.get("impact", 0.4))
			if s >= 0.0 and s < float(m.get("duree", 0.8)) and _montrer_le_coup(mvt, vers, s / float(m["duree"])):
				return
		elif p["issue"] == "pare":
			_pare = clampf(1.0 - absf(p["s"] - coup) / 0.4, 0.0, 1.0)
		if p["attaque"] != cote and int(x["aide"]) == 0 and p["s"] >= coup and p["s"] < coup + 0.3 and _passe != p["n"]:
			_passe = p["n"]
			if p["issue"] == "pare":
				_eclat(false, vers.normalized() * 7.0 + Vector2(0, -14))
			elif p["issue"] == "touche":
				_eclat(true, Vector2.ZERO)
				sprite.self_modulate = Color(1.7, 1.5, 1.5)
				create_tween().tween_property(sprite, "self_modulate", Color.WHITE, 0.25)
		var pas := position.distance_to(avant) / maxf(delta, 0.001)
		sprite.speed_scale = clampf(pas / _cadence, 0.5, 1.8)
		_tenir("marche" if pas > 5.0 else "idle", vers)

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

	func _eclat(poussiere: bool, p: Vector2) -> void:
		var e := Melee.Eclat.new()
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
