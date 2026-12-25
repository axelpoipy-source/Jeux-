extends Node2D
## Les soldats qu'on voit (scripts/diplomatie.gd) : les gardes devant les casernes, la troupe qui se bat devant
## la cité et ceux qui la défendent (les colonnes en marche : scripts/convois.gd). Rien n'est gardé ici :
## tout se déduit de l'état, chez l'hôte comme chez l'invité. Réglages : data/diplomatie.json « troupe ».

var diplo: Node = null
var _gens: Dictionary = {}            # clé -> Soldat
var _attente := 0.0
var _champ := Vector2.ZERO            # où se tient cette bataille
var _champ_de := -1
var _champ_proche := false
var _entendu := [-1, ""]              # attaque et phase déjà entendues
var _etendards: Array = []            # le nôtre, le leur
var _effaces: Array = []              # le décor rendu transparent, pour voir la bataille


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
	elif avant != "" and phase == "combat":          # rouvrir une partie en plein combat ne refait pas la charge
		Sons.moment("charge", _champ)
	elif avant != "" and phase == "fuite" and str(a["issue"]) != "paye":
		Sons.moment("fuite", _champ)


## La mêlée, de loin : 1 quand on y est, 0 au-delà de portee.
func rumeur(p: Vector2, portee: float) -> float:
	var a: Dictionary = diplo.cite.perils.actif()
	if not a.has("dx") or diplo.phase(a) != "combat":
		return 0.0
	return clampf(1.0 - p.distance_to(_champ) / portee, 0.0, 1.0)


## La troupe qui approche et se range, plus ou moins près ; pendant le combat, on entend la mêlée.
func pas_de_troupe(p: Vector2, portee: float) -> float:
	var a: Dictionary = diplo.cite.perils.actif()
	return troupe_en_marche(_gens, p, portee) if a.has("dx") and diplo.phase(a) == "arrive" else 0.0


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
	_gardes(res)
	var a: Dictionary = diplo.cite.perils.actif()
	if a.has("dx"):
		_combat(res, a)
	_planter(a)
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


## Deux lignes face à face au bord de la cité, de profil : elles se font front, le premier rang se bat, celui
## de derrière prend la place de qui tombe, et les vaincus s'enfuient ensemble.
func _combat(res: Dictionary, a: Dictionary) -> void:
	var c := Melee.conf()
	var d := Vector2(float(a["dx"]), float(a["dy"]))
	var axe := Vector2(1.0 if d.x >= 0.0 else -1.0, 0.0)          # de nous vers eux
	champ(a)
	var phase: String = diplo.phase(a)
	var p: Dictionary = diplo.cite.perils.decl("attaque")
	var loin := float(a["l"])
	var approche: bool = phase == "arrive" and float(p["annonce_s"]) - float(a["t"]) > loin / float(conf()["vitesse_u_s"]) + 5.0
	var issue := str(a["issue"])
	var perdu := issue == "perdu"
	var fin := float(a["t"]) - float(a.get("fin", 0.0)) if phase == "fuite" else 0.0
	# pendant le combat, chaque camp perd un peu de monde ; le plus faible davantage, et sa ligne recule
	var u := clampf((float(a["t"]) - float(p["annonce_s"])) / float(p["combat_s"]), 0.0, 1.0)
	var r: float = diplo.rapport_de_defense(a)
	var milieu := _champ + axe * clampf(r - 1.0, -1.0, 1.0) * float(c["pousse_u"]) * u
	var recul := float(c["lignes_u"] if phase == "arrive" else c["garde_u"])

	var nous := []
	var archers := []
	if issue != "paye":
		nous = _les_notres(a)
		archers = nous.filter(func(x): return Armee.piece(x["outil"]).get("deux_mains", false))
		if archers.size() < nous.size():           # les archers tirent de derrière la ligne
			nous = nous.filter(func(x): return not x in archers)
		else:
			archers = []
	var eux := _combien(int(a["n"]))
	var files := clampi(mini(eux, nous.size()) if not nous.is_empty() else eux, 1, int(c["files_max"]))
	var places_eux := Melee.rangs(hash([int(a["k"]), 1]), eux, files, roundi(eux * u * clampf(0.35 * r, 0.1, 0.6)) if issue != "paye" else 0)
	var places_nous := Melee.rangs(hash([int(a["k"]), 0]), nous.size(), files, roundi(nous.size() * u * clampf(0.3 / maxf(0.3, r), 0.08, 0.6)))
	var front := [{}, {}]                          # file -> celui du premier rang

	var blason := int(diplo.voisin(a["v"]).get("blason", 1))
	if not (approche and a.get("pts", []).size() > 2):      # encore sur la route : scripts/convois.gd les montre
		for i in places_eux:
			var place := milieu + axe * recul + _place(places_eux[i], files, axe)
			var x := {"p": place, "de": place + d * loin, "blason": blason, "outil": str(conf()["outil_voisin"]), "geste": "", "vers": -axe,
				"couleur": _couleur(blason), "vite": 1.0 if phase == "arrive" else float(c["pas"])}
			if approche:
				x["p"] = x["de"]
			elif phase == "fuite" and perdu and fin < float(c["joie_s"]) + 3.0:
				x["joie"] = fin > float(c["joie_s"])
			elif phase == "fuite":
				x["p"] = place + d * loin
				x["vite"] = 1.0 if perdu or issue == "paye" else float(c["course"])
			if diplo.cite.carte.eau_a(x["p"]) == 0:
				res["eux:%d:%d" % [int(a["k"]), i]] = x
				if places_eux[i][1] == 0:
					front[1][places_eux[i][0]] = x
	for i in places_nous:
		var x: Dictionary = nous[i]
		x["p"] = milieu - axe * recul + _place(places_nous[i], files, -axe)
		if places_nous[i][1] == 0:
			front[0][places_nous[i][0]] = x
	for i in archers.size():
		archers[i]["p"] = milieu - axe * float(conf()["archers_u"]) + Vector2(0, (i - (archers.size() - 1) / 2.0) * float(c["file_u"]))
		archers[i]["geste"] = "lancer" if phase == "combat" else ""
	for x in places_nous.keys().map(func(i): return nous[i]) + archers:
		x["de"] = x["p"] - d * 90.0
		x["vers"] = axe
		x["couleur"] = _couleur(0)
		x["vite"] = float(c["pas"])
		if perdu:
			x["p"] = x["de"]
			x["vite"] = float(c["course"])
		elif phase == "fuite":
			x["joie"] = fin > float(c["joie_s"])
		if diplo.cite.carte.eau_a(x["p"]) == 0:
			res["nous:%d:%s" % [int(a["k"]), x["cle"]]] = x
	if phase == "combat":
		for f in front[0]:
			if front[1].has(f):
				for camp in 2:
					front[camp][f]["geste"] = "lancer"
					front[camp][f]["duel"] = {"graine": absi(hash([int(a["k"]), "duel", f])), "cote": camp}


## Où l'on se bat : le terrain est cherché à l'alerte, puis une dernière fois avant que les lignes se forment,
## quand ce qui pousse là est sur la carte.
func champ(a: Dictionary) -> Vector2:
	var reste := float(diplo.cite.perils.decl("attaque")["annonce_s"]) - float(a["t"])
	var proche := reste < float(a["l"]) / float(conf()["vitesse_u_s"]) + 7.0
	if _champ_de != int(a["k"]) or proche != _champ_proche:
		_champ_de = int(a["k"])
		_champ_proche = proche
		_champ = Melee.champ(diplo.cite, Vector2(float(a["x"]), float(a["y"])), Vector2(float(a["dx"]), float(a["dy"])))
	return _champ


## Tous ceux qui défendent la cité : soldats, alliés, puis le peuple. Tous portent nos couleurs.
func _les_notres(a: Dictionary) -> Array:
	var res := []
	for h in diplo.armee.tenues(_combien(diplo.au_camp())):
		res.append({"blason": 0}.merged(habits(h)))
	if a["allies"]:
		for cle in diplo.allies():
			for i in 2:
				res.append({"blason": int(diplo.voisin(cle)["blason"]), "outil": str(conf()["outil_voisin"])})
	if a["milice"]:
		for i in 4:
			res.append({"blason": 0, "outil": str(conf()["peuple"][i % conf()["peuple"].size()]), "bouclier": false})
	res = res.slice(0, int(conf()["max"]) + 4)
	for i in res.size():
		res[i].merge({"cle": str(i), "geste": ""})
	return res


func _couleur(blason: int) -> String:
	var l: Array = Melee.conf()["couleurs"]
	return str(l[blason % l.size()])


## Place dans la ligne, [file, rang], comptée depuis le milieu du premier rang ; « derriere » s'éloigne de l'ennemi.
func _place(q: Array, files: int, derriere: Vector2) -> Vector2:
	var c := Melee.conf()
	return derriere * (float(c["rang_u"]) * int(q[1]) + 7.0 * (int(q[0]) % 2)) + Vector2(0, (int(q[0]) - (files - 1) / 2.0) * float(c["file_u"]) + 4.0 * (int(q[1]) % 2))


## Un étendard derrière chaque ligne, le temps de la bataille.
func _planter(a: Dictionary) -> void:
	var la: bool = a.has("dx") and _champ_de == int(a["k"]) and str(a["issue"]) != "paye" \
			and float(diplo.cite.perils.decl("attaque")["annonce_s"]) - float(a["t"]) < 4.0
	if not la:
		for e in _etendards:
			e.partir()
		for o in _effaces:
			if is_instance_valid(o):
				create_tween().tween_property(o, "modulate:a", 1.0, 1.0)
		_effaces.clear()
		_etendards.clear()
		return
	var c := Melee.conf()
	if _etendards.is_empty():
		var axe := Vector2(1.0 if float(a["dx"]) >= 0.0 else -1.0, 0.0)
		for camp in 2:
			var e := Melee.Etendard.new()
			e.position = _champ + axe * (1.0 if camp == 1 else -1.0) * (float(c["lignes_u"]) + float(c["etendard_u"])) - Vector2(0, float(c["file_u"]) * 1.2)
			e.scale.x = axe.x * (1.0 if camp == 1 else -1.0)      # il flotte vers l'arrière
			diplo.cite.carte.objets.add_child(e)
			e.configurer(int(diplo.voisin(a["v"]).get("blason", 1)) if camp == 1 else 0)
			_etendards.append(e)
		_effaces = Melee.caches(diplo.cite, _champ)
		for o in _effaces:
			create_tween().tween_property(o, "modulate:a", float(c["decor_efface"]), 1.0)
	if str(a["issue"]) != "":
		_etendards[0 if str(a["issue"]) == "perdu" else 1].tomber()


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
	var _passe := -1                 # la passe d'armes dont le coup a déjà porté
	var _pare := 0.0                 # son bouclier se lève
	var _souffle := -1               # la passe d'armes où il a déjà soufflé en frappant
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
		sprite = FabriqueSprites.creer(_decl)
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
			t.tween_interval(16.0)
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
			if not _crie:
				_crie = true
				Sons.moment("victoire", position)
			_tenir("idle", _voulu["vers"])
			sprite.position.y = -roundf(4.0 * maxf(0.0, sin(horloge * 6.0 + position.y * 0.05)))
			return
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

	## Au premier rang : il tient sa place face au sien (scripts/melee.gd), et frappe quand c'est à lui.
	func _se_battre(delta: float, x: Dictionary) -> void:
		var graine := int(x["graine"])
		var cote := int(x["cote"])
		var vers: Vector2 = _voulu["vers"]
		var course := _vitesse * float(_voulu.get("vite", 1.0))
		var ici: Vector2 = _voulu["p"] + vers * Melee.elan(graine, cote, horloge)
		if position.distance_to(_voulu["p"]) > 14.0:      # il monte à sa place, face à l'ennemi
			position = position.move_toward(_voulu["p"], course * delta)
			sprite.speed_scale = course / _cadence
			_tenir("marche", vers)
			return
		var avant := position
		position = position.move_toward(ici, _vitesse * 1.6 * delta)
		var p := Melee.passe(graine, horloge)
		var coup := float(Melee.conf()["coup_s"])
		_pare = 0.0
		if p["attaque"] == cote:
			var mvt := _mouvement()
			var m := Outillage.reglages(mvt)
			var s: float = p["s"] - coup + float(m.get("impact", 0.4))
			if _souffle != p["n"] and p["s"] >= coup - 0.35 and p["s"] < coup:
				_souffle = p["n"]
				Sons.moment("elan", position)
			if s >= 0.0 and s < float(m.get("duree", 0.8)) and _montrer_le_coup(mvt, vers, s / float(m["duree"])):
				return
		elif p["issue"] == "pare":
			_pare = clampf(1.0 - absf(p["s"] - coup) / 0.4, 0.0, 1.0)
		if p["attaque"] != cote and p["s"] >= coup and p["s"] < coup + 0.3 and _passe != p["n"]:
			_passe = p["n"]
			Sons.moment({"pare": "coup_pare", "touche": "coup_porte"}.get(p["issue"], "coup_vide"), position, _outil)
			if p["issue"] == "pare":
				_eclat(false, vers.normalized() * 7.0 + Vector2(0, -14))
			elif p["issue"] == "touche":
				_eclat(true, Vector2.ZERO)
				sprite.self_modulate = Color(1.7, 1.5, 1.5)
				create_tween().tween_property(sprite, "self_modulate", Color.WHITE, 0.25)
		var pas := position.distance_to(avant) / maxf(delta, 0.001)
		sprite.speed_scale = clampf(pas / _cadence, 0.5, 1.8)
		_tenir("marche" if pas > 9.0 else "idle", vers)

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
