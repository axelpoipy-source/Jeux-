extends Node2D
## Les soldats qu'on voit (scripts/diplomatie.gd) : les gardes devant les casernes, la colonne qui part en
## campagne ou en revient, la troupe qui marche sur la cité et ceux qui la défendent. Rien n'est gardé ici :
## tout se déduit de l'état, chez l'hôte comme chez l'invité. Réglages : data/diplomatie.json « troupe ».

var diplo: Node = null
var _gens: Dictionary = {}            # clé -> Soldat
var _attente := 0.0


func configurer(d: Node) -> void:
	diplo = d


func conf() -> Dictionary:
	return Donnees.diplomatie["troupe"]


func _process(delta: float) -> void:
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
	_colonne(res)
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


func _gardes(res: Dictionary) -> void:
	var reste: int = diplo.au_camp()
	var place := Vector2(conf()["garde_u"][0], conf()["garde_u"][1])
	var pas := Vector2(conf()["garde_pas_u"][0], conf()["garde_pas_u"][1])
	for o in casernes():
		for i in int(conf()["gardes"]):
			if reste <= 0:
				return
			reste -= 1
			res["garde:%s:%d" % [str(o.position), i]] = {"p": o.position + place + pas * i, "de": o.position + place,
				"blason": 0, "outil": diplo.outil(), "geste": "", "vers": Vector2.DOWN}


## Une campagne qui part ou rentre : la colonne, du côté du voisin.
func _colonne(res: Dictionary) -> void:
	var x: Dictionary = diplo.campagne()
	if x.is_empty():
		return
	var v: Dictionary = diplo.voisin(x["v"])
	var reste := float(x["d"]) * 2.0 - float(x["t"])
	var t := float(x["t"]) if float(x["t"]) < float(x["d"]) else reste
	if v.is_empty() or t > float(conf()["colonne_s"]):
		return
	var d: Vector2 = diplo.cite.centre().direction_to(Vector2(float(v["x"]), float(v["y"])))
	var rentre := float(x["t"]) > float(x["d"])
	var ici: Vector2 = casernes()[0].position + Vector2(conf()["porte_u"][0], conf()["porte_u"][1]) if not casernes().is_empty() else diplo.cite.centre()
	var loin := ici + d * float(conf()["vitesse_u_s"]) * float(conf()["colonne_s"])
	for i in _combien(int(x["n"])):
		var cote := d.orthogonal() * (5.0 if i % 2 == 0 else -5.0) - d * float(conf()["ecart_u"]) * (i / 2)
		var p := (ici if rentre else loin) + cote
		if diplo.cite.carte.eau_a(p) != 0:
			continue
		res["campagne:%d:%s:%d" % [int(x["k"]), rentre, i]] = {"p": p, "de": (loin if rentre else ici) + cote, "blason": 0,
			"outil": diplo.outil(), "geste": "", "vers": d, "court": 0.6 * (i / 2)}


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
	for i in eux:
		var place := _rang(ici, d, i, eux)
		if phase == "combat" and i >= debout_eux:
			continue
		var x := {"p": place, "de": place + d * loin, "blason": int(v.get("blason", 1)), "outil": str(conf()["outil_voisin"]), "geste": "", "vers": -d}
		if approche or phase == "fuite":
			x["p"] = place + d * loin
			x["de"] = place + d * loin
			x["vers"] = d if phase == "fuite" else -d
		elif phase == "combat":
			x["geste"] = "lancer"
		if phase == "fuite" and i >= debout_eux:
			continue
		if diplo.cite.carte.eau_a(x["p"]) == 0:
			res["eux:%d:%d" % [int(a["k"]), i]] = x
	if issue == "paye":
		return
	var rangs := []
	for i in _combien(diplo.au_camp()):
		rangs.append([0, diplo.outil()])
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
		var place := _rang(ici, -d, i, rangs.size())
		var x := {"p": place, "de": ici - d * 90.0 + d.orthogonal() * (i * 7.0 - rangs.size() * 3.5), "blason": rangs[i][0], "outil": rangs[i][1],
			"geste": "lancer" if phase == "combat" else "", "vers": d}
		if issue == "perdu":
			x["p"] = x["de"]
		if diplo.cite.carte.eau_a(x["p"]) == 0:
			res["nous:%d:%d" % [int(a["k"]), i]] = x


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

	func configurer(graine: int, v: Dictionary, vitesse: float) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = graine
		position = v["de"]
		_vitesse = vitesse * rng.randf_range(0.92, 1.08)
		_tarde = float(v.get("court", 0.0)) + rng.randf_range(0.0, 0.3)
		_outil = v["outil"]
		var p := Apparence.au_hasard(rng)
		var var_ := int(Apparence.silhouette(p["silhouette"])["variante"])
		var tenues: Dictionary = Donnees.population["variantes"][var_]["tenues"]
		var tenue: String = "vetement_chaud" if Etat.saison().get("id", "") == "hiver" else "vetement_leger"
		_decl = tenues.get(tenue, tenues[""])
		var cle := "%d:%s" % [var_, tenue]
		sprite = FabriqueSprites.creer(_decl)
		if _corps.has(cle):
			sprite.sprite_frames = _corps[cle]
		else:
			_corps[cle] = sprite.sprite_frames
		_sources = FabriqueSprites.sources(_decl)
		_offset = sprite.offset
		sprite.material = Apparence.materiau(var_, p)
		var m: Dictionary = _decl["animations"].get("marche", {})
		_cadence = float(m.get("pas_px", 20)) * float(m.get("fps", 10)) / maxf(1.0, float(m.get("frames", 8)))
		add_child(sprite)
		var at := AtlasTexture.new()
		at.atlas = Donnees.texture(str(Outillage.dessin(_outil)["feuille"]))
		_main.texture = at
		# Une hampe brune se perd sur la terre battue : on l'éclaircit un peu
		var teinte: Array = Donnees.diplomatie["troupe"]["hampe_teinte"]
		_main.self_modulate = Color(teinte[0], teinte[1], teinte[2])
		add_child(_main)
		if int(v["blason"]) >= 0:
			_bouclier = Sprite2D.new()
			_bouclier.texture = Donnees.texture("sprites/guerre/bouclier_%d.png" % int(v["blason"]))
			add_child(_bouclier)
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.5)
		vouloir(v)

	func vouloir(v: Dictionary) -> void:
		_voulu = v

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
			t.tween_interval(4.0)
		t.tween_property(self, "modulate:a", 0.0, 0.8)
		t.tween_callback(queue_free)

	func _draw() -> void:
		var o := Donnees.couleur("nuit_1")
		o.a = 0.28
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 5.0, o)

	func _process(delta: float) -> void:
		if _tarde > 0.0:
			_tarde -= delta
			_tenir("idle", _voulu["vers"])
			return
		var d: Vector2 = _voulu["p"] - position
		if d.length() > 1.5:
			position += d.limit_length(_vitesse * delta)
			sprite.speed_scale = _vitesse / _cadence
			_tenir("marche", d)
		elif _voulu["geste"] != "":
			sprite.speed_scale = 1.0
			_frapper()
		else:
			sprite.speed_scale = 1.0
			_tenir("idle", _voulu["vers"])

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
		var suivi: Array = Donnees.outils_en_main["repos"].get(src[0], {}).get(str(src[1]), []) if not src.is_empty() else []
		_main.visible = sprite.frame < suivi.size()
		if _main.visible:
			var reg: Dictionary = Donnees.outils_en_main["reglages"]
			_placer(float(suivi[sprite.frame][0]), float(suivi[sprite.frame][1]), float(reg["angles_repos"].get(_outil, reg.get("angle_repos", -60))))
		_poser_bouclier()

	## Le geste de son arme (scripts/outillage.gd), comme le personnage du joueur.
	func _frapper() -> void:
		_tourner(_voulu["vers"])
		var mvt := Outillage.mouvement(str(_voulu["geste"]), _outil)
		var nom := Outillage.nom_anim(mvt, _vue)
		if _suivi_nom != nom:
			var feuille := str(_decl["feuille"]) if _vue == "" else str(_decl["directions"][_vue]["feuille"])
			_suivi = Outillage.preparer(sprite, feuille, mvt, _vue)
			_suivi_nom = nom if not _suivi.is_empty() else ""
		if _suivi.is_empty():
			_tenir("idle", _voulu["vers"])
			return
		if sprite.animation != nom:
			sprite.play(nom)
			sprite.frame = randi_range_sur(_suivi.size())
		var im: Dictionary = _suivi[mini(sprite.frame, _suivi.size() - 1)]
		var c: Vector2 = im["corps"]
		sprite.offset = _offset + Vector2(-c.x if sprite.flip_h else c.x, c.y)
		_main.visible = not im["cache"]
		_placer(float(im["x"]), float(im["y"]), float(im["angle"]))
		_poser_bouclier()

	## Chacun frappe à son moment, d'après sa place.
	func randi_range_sur(n: int) -> int:
		return absi(hash([_voulu["p"], _outil])) % maxi(1, n)

	func _placer(x: float, y: float, angle: float) -> void:
		Outillage.orienter(_main, _outil, angle, sprite.flip_h)
		_main.position = sprite.position + Vector2(-x if sprite.flip_h else x, y)
		_main.show_behind_parent = _vue == "dos"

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
		_bouclier.position = Vector2(-x if sprite.flip_h else x, float(b[1]))
