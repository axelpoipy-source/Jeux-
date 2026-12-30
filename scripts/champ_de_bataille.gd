extends Node2D
## Ce qu'on voit de la bataille, devant la cité ou chez l'ennemi (scripts/combat.gd en tient les règles) : chaque homme sur la carte, les
## anneaux de ceux qu'on a choisis, leur vie quand on les blesse, l'ordre qu'on vient de donner, les feux. Il fait
## aussi avancer la bataille, image par image, entre deux battements de la cité. Réglages : data/combat.json.

const Troupe := preload("res://scripts/troupe.gd")
const ObjetCarte := preload("res://scripts/objet_carte.gd")
const Voile := preload("res://scripts/voile_de_guerre.gd")
const Belier := preload("res://scripts/belier.gd")
const Echelle := preload("res://scripts/echelle_de_siege.gd")
const Monte := preload("res://scripts/monte.gd")

signal change

var diplo: Node = null
var combat: Combat = null
var sol: SolCombat = null
var gens: Dictionary = {}                     # numéro d'homme -> Troupe.Soldat
var choisis: Dictionary = {}                  # numéros des hommes choisis
var _k := -1
var _reel := 0.0
var _dessus: Node2D = null
var _ordre: Dictionary = {}                   # {"p", "attaque", "t"} : la marque au sol du dernier ordre
var _voiles: Dictionary = {}                  # arbres et toits rendus transparents : quelqu'un est derrière
var _brasiers: Dictionary = {}
var _t := 0.0
var _camp: Campement = null
var ouvrages: Ouvrages = null
var _voile: Node2D = null                     # le brouillard de guerre
var _caches: Dictionary = {}                  # la colonne ennemie, tant que personne ne la voit
var _toits: Dictionary = {}                   # leurs bâtiments que personne n'a encore vus
var _buttes: Array = []                       # leurs dessins, au sol
var _portes: Array = []                   # le décor levé sur une butte : [son image, de combien]
var _au_sol: Array = []                       # les armes des morts
var _cris: Array = []                         # [camp, instant, rayon] : l'appel d'un chef, qui s'élargit
var _echelles: Dictionary = {}
var _torches: Dictionary = {}                 # numéro d'homme -> sa flamme


func configurer(d: Node) -> void:
	diplo = d
	_dessus = Node2D.new()
	_dessus.z_index = 46
	_dessus.z_as_relative = false
	_dessus.draw.connect(_dessiner)
	add_child(_dessus)
	_voile = Voile.new()
	_voile.objets = d.cite.carte.objets
	add_child(_voile)
	_camp = Campement.new(d)
	ouvrages = Ouvrages.new(self)


static func conf() -> Dictionary:
	return Donnees.combat


func attaque() -> Dictionary:
	if diplo == null or Etat.cite.is_empty():
		return {}
	var a: Dictionary = diplo.cite.perils.actif()
	return a if a.has("dx") else diplo.guerre.theatre.scene()      # la cité d'abord


## Une bataille se prépare ou se livre, et l'on peut donner des ordres.
func en_cours() -> bool:
	return combat != null and str(attaque().get("issue", "x")) == "" and combat.b["issue"] == ""


func au_contact() -> bool:
	return combat != null and combat.b["issue"] == "" and combat.au_contact()


func foyer() -> Vector2:
	return combat.foyer() if combat != null else Vector2.INF


func ecart(p: Vector2) -> float:
	if combat == null or not combat.b["venus"] or combat.b["issue"] != "":
		return INF
	var f := foyer()
	return INF if f == Vector2.INF else maxf(0.0, ((p - f) / Vector2(1.0, 0.8)).length() - float(diplo.conf()["troupe"]["civils_u"]))


# ------------------------------------------------------------------ la bataille avance
func _process(delta: float) -> void:
	_t += delta
	var a := attaque()
	_embrumer(delta)
	if a.is_empty() or str(a["issue"]) == "paye":
		_fermer()
		return
	preparer(a, false)
	if combat == null:
		return
	if not Etat.invite and Etat.vivant:
		if absf(_reel - float(combat.b["t"])) > 1.0:
			_reel = float(combat.b["t"])
		_reel = clampf(_reel + delta, float(combat.b["t"]), float(a["t"]) + 1.15)
		combat.jusqu_a(_reel)
		sol.relever(40)
	_montrer(clampf((_reel - float(combat.b["t"])) / Combat.DT, 0.0, 1.0), delta)
	if Engine.get_process_frames() % 6 == 0:
		_voiler()
	_suivre_les_feux()
	_suivre_les_echelles()
	_camp.suivre(combat.b.get("camp", {}))
	_dessus.queue_redraw()


## Relève le terrain, puis fait entrer les nôtres. tout : sans attendre.
func preparer(a: Dictionary, tout: bool) -> void:
	if _k != int(a["k"]):
		_fermer()
		_k = int(a["k"])
		var front := Vector2(float(a["x"]), float(a["y"]))
		var c: Vector2 = c_de(a) if a.get("loin", false) else diplo.cite.centre()
		sol = SolCombat.new(diplo.cite.carte, front.lerp(c, 0.35), maxf(maxf(float(conf()["region_u"]), front.distance_to(c) * 0.65 + 420.0), (front.distance_to(c) * 0.35 + float(a.get("l", 0.0)) + 80.0) / 0.85))
		sol.chez = 1 if a.get("loin", false) else 0
		sol.ferme = not a.get("ouvert", false)
	if combat != null:
		return
	if tout:
		sol.finir()
	elif not sol.releve:
		sol.relever(130)
		return
	if Etat.invite and not a.has("bat"):
		return
	if not a.has("bat"):
		a["bat"] = Combat.nouveau(int(a["k"]))
		if a.get("loin", false):
			diplo.guerre.theatre.ranger(a, sol)
		else:
			diplo.ranger_la_defense(a)
	sol.entourer(c_de(a) if a.get("loin", false) else diplo.cite.centre(), diplo.guerre.theatre.pieux(diplo.campagne()) if a.get("loin", false) else [])
	combat = Combat.new(a["bat"], sol)
	ouvrages.brancher(combat)
	_dresser_les_buttes(a)
	combat.brume = Brouillard.new(sol, str(a["bat"]["connu"]), [] if a.get("loin", false) else [diplo.cite.centre(), diplo.cite.rayon() + float(Brouillard.conf()["ville_u"])],
		a.get("loin", false) and diplo.guerre.connu(diplo.voisin(a["v"])), diplo.guerre.espions.places_connues(str(a["v"])) if a.get("loin", false) and not diplo.campagne().has("terre") else [])
	_reel = float(combat.b["t"])
	combat.cibles = diplo.guerre.theatre.a_bruler if a.get("loin", false) else _a_bruler
	combat.bruler = diplo.guerre.theatre.bruler if a.get("loin", false) else _brule
	combat.detruire = diplo.guerre.theatre.detruire if a.get("loin", false) else _brule
	combat.coup.connect(_sur_coup)
	combat.tir.connect(_sur_tir)
	combat.charge.connect(_sur_charge)
	combat.tir_de.connect(_sur_tir_de)
	combat.tombe.connect(_sur_tombe)
	combat.dit.connect(_sur_dit)
	combat.pouvoir.connect(_sur_pouvoir)
	combat.pierre.connect(_sur_pierre)
	if not a["bat"].get("entres", false):
		a["bat"]["entres"] = true
		if a.get("loin", false):
			diplo.guerre.theatre.faire_entrer(a, combat)
		else:
			diplo.faire_entrer_les_notres(a, combat)
	combat.brume.regarder(combat, true)
	change.emit()


static func c_de(a: Dictionary) -> Vector2:
	return Vector2(float(a["vx"]), float(a["vy"]))


func _fermer() -> void:
	if _k < 0:
		return
	_k = -1
	if combat != null:                        # le terrain n'était pas encore relevé : rien à remettre debout
		ouvrages.relever(combat)
	combat = null
	sol = null
	choisis.clear()
	ouvrages.fermer()
	for n in _echelles.values():
		if is_instance_valid(n):
			n.tomber()
	_echelles.clear()
	for n in _buttes + _au_sol:
		if is_instance_valid(n):
			var t: Tween = n.create_tween()
			t.tween_property(n, "modulate:a", 0.0, 1.2)
			t.tween_callback(n.queue_free)
	_buttes.clear()
	_porter_le_decor(-1.0)
	_au_sol.clear()
	_cris.clear()
	_torches.clear()
	_ordre = {}
	for i in gens:
		if is_instance_valid(gens[i]):
			gens[i].vouloir(gens[i]._voulu.merged({"p": gens[i].position, "vers": Vector2.DOWN, "geste": "", "allure": 0.0, "part": -1.0}, true))
			gens[i].partir()
	gens.clear()
	_camp.suivre({})
	for o in _voiles:
		if is_instance_valid(o):
			create_tween().tween_property(o, "modulate:a", 1.0, 0.8)
	_voiles.clear()
	for k in _brasiers:
		if is_instance_valid(_brasiers[k]):
			_brasiers[k].queue_free()
	_brasiers.clear()
	_dessus.queue_redraw()
	change.emit()


func _a_bruler() -> Array:
	var cite: Node2D = diplo.cite
	return cite.lots().filter(func(l): return l["t"] in ["champs", "maisons"] and cite.bati(l)) \
		.map(func(l): return {"k": int(l["k"]), "champ": l["t"] == "champs", "p": cite.zone_de(l).get_center() if l["t"] == "champs" else cite._pos(l)})


func _brule(k: int) -> void:
	for l in diplo.cite.lots():
		if int(l["k"]) == k and diplo.cite.bati(l):
			if l["t"] == "champs":
				diplo.cite.perdre(l)
				diplo._engranger(-float(diplo.conf()["attaque"]["perdu"]["champ"]))
			else:
				diplo.cite.perils._perdre(l, "brulee")
			return


# ------------------------------------------------------------------ ce qu'on voit
func _montrer(u: float, delta: float) -> void:
	var b: Dictionary = combat.b
	var geste_s := float(conf()["coup"]["geste_s"])
	var vus := {}
	for h in b["hommes"]:
		var i := int(h["i"])
		var w := combat.vif(i)
		vus[i] = true
		var p: Vector2 = (w["avant"] as Vector2).lerp(Combat.lieu(h), u)
		if not gens.has(i):
			gens[i] = _creer(h, p)
		var s: Node2D = gens[i]
		if Etat.invite:                       # l'état n'arrive que de temps en temps : on glisse vers lui
			var la := Combat.lieu(h)
			var pas := s.position.move_toward(la, 45.0 * delta) if s.position.distance_to(la) < 120.0 else la
			w["allure"] = s.position.distance_to(pas) / maxf(delta, 0.001)
			if float(w["allure"]) > 5.0:
				w["vers"] = s.position.direction_to(la)
			p = pas
		var haut := 0.0
		var grimpe := 0.0
		if not sol.tertres.is_empty():       # il monte sur la butte
			haut = 0.0 if diplo.cite.carte.en_3d() else sol.hauteur(p) * float(conf()["terrain"]["tertre"]["haut_u"])      # en 3D, le sol monte vraiment
			p.y -= haut
		s.z_index = 0
		if float(w["leve"]) > 0.0 or float(w["leve_avant"]) > 0.0:      # sur l'échelle : devant le mur ou derrière lui, selon le côté
			var e: Dictionary = combat.echelle("e:%d" % int(w["monte"].get("e", 0)))
			s.z_index = 1 if not e.is_empty() and p.y > float(e["y"]) else 0
			grimpe = lerpf(float(w["leve_avant"]), float(w["leve"]), u)
			p.y -= grimpe
		var part := -1.0
		if float(w["coup"]) >= 0.0:
			part = clampf((_reel - float(w["coup"])) / geste_s, 0.0, 0.999)
		s.vouloir(s._voulu.merged({"p": p, "eau": w["terrain"] == "gue", "vers": w["vers"], "allure": w["allure"], "part": part, "geste": "lancer", "haut": haut + grimpe, "grimpe": grimpe,
			"tendue": Combat.lance_pierre(h) and float(b["t"]) > float(w["pret"]) - 3.0, "joie": b["issue"] != "" and int(h["c"]) == (0 if b["issue"] == "gagne" else 1)}, true))
		s.choisi = choisis.has(i)
		_montrer_la_torche(i, s, bool(w["torche"]))
		var tapi: bool = int(h["c"]) == 0 and w["cache"] or combat.a_couvert() and int(h["c"]) == 0 and b["discret"] and not w["torche"]
		s.self_modulate = Color.WHITE
		if int(h["c"]) == 1:                     # il sort du brouillard, ou y rentre
			var voulu := 1.0 if not embrume() or combat.visible(h) else 0.0
			s.modulate.a = move_toward(s.modulate.a, voulu, delta * 3.5)
			s.visible = s.modulate.a > 0.01
		s.modulate = s.modulate.lerp(Color(0.62, 0.7, 0.78, s.modulate.a) if tapi else Color(1, 1, 1, s.modulate.a), minf(1.0, delta * 4.0))
	for i in gens.keys():
		if not vus.has(i):
			if is_instance_valid(gens[i]):
				gens[i].vouloir(gens[i]._voulu.merged({"geste": ""}, true))
				gens[i].partir()              # il a quitté le champ
			gens.erase(i)
			choisis.erase(i)


## La torche allumée au bout du bras, pendant qu'il met le feu.
func _montrer_la_torche(i: int, s: Node2D, allumee: bool) -> void:
	if allumee == _torches.has(i):
		return
	if not allumee:
		if is_instance_valid(_torches[i]):
			_torches[i].queue_free()
		_torches.erase(i)
		s.remove_meta("torche")
		return
	var n := Node2D.new()
	n.z_index = 1
	var manche := Line2D.new()
	manche.points = PackedVector2Array([Vector2(0, 0), Vector2(0, -9)])
	manche.width = 2.0
	manche.default_color = Donnees.couleur("terre_1")
	n.add_child(manche)
	var f := ObjetCarte.sprite_flamme("veilleuse")
	f.position = Vector2(0, -8)
	n.add_child(f)
	f.play("flammes")
	n.add_child(Lueur.creer(conf()["discretion"]["lueur"]))
	n.position = Vector2(-7 if (combat.vif(i)["vers"] as Vector2).x < 0.0 else 7, -9)
	n.rotation = 0.5 * signf(n.position.x)
	s.add_child(n)
	s.set_meta("torche", true)
	Sons.moment("feu_gagne", s.position)
	_torches[i] = n


func _creer(h: Dictionary, p: Vector2) -> Node2D:
	var blason := int(h["h"].get("blason", 0))
	var v: Dictionary = {"p": p, "de": p, "vers": Vector2.DOWN, "geste": "lancer", "allure": 0.0, "part": -1.0, "ennemi": int(h["c"]) == 1,
		"couleur": diplo.troupe.couleur(blason)}.merged(h["h"])
	if Combat.engin(h):
		var r := Belier.new()
		diplo.cite.carte.objets.add_child(r)
		r.configurer(0, {"p": p, "vers": Vector2.RIGHT, "allure": 0.0, "engin": h["ty"]}, 0.0)
		return r
	var s: Node2D = Monte.new() if v.get("monture", "") != "" else Troupe.Soldat.new()
	if int(h["c"]) == combat.chez():             # la porte s'ouvre aux siens, jamais aux autres
		s.add_to_group("passe_portes")
	diplo.cite.carte.objets.add_child(s)
	s.configurer(hash([Etat.graine, "combat", int(combat.b["k"]), int(h["i"])]), v, 30.0)
	return s


func _sur_coup(qui: int, sur: int, issue: String) -> void:
	if gens.has(sur) and is_instance_valid(gens[sur]):
		gens[sur].encaisser(issue, str(combat.homme(qui).get("h", {}).get("outil", "")))
	if absi(hash([qui, float(combat.b["t"])])) % 3 == 0 and gens.has(qui) and is_instance_valid(gens[qui]):
		Sons.moment("elan", gens[qui].position)


## Le choc d'une charge : la poussière vole.
func _sur_charge(qui: int, _brisee: bool) -> void:
	if gens.has(qui) and is_instance_valid(gens[qui]):
		var e := Troupe.Eclat.new()
		e.position = gens[qui].position + (combat.vif(qui)["vers"] as Vector2) * 16.0
		diplo.cite.carte.objets.add_child(e)
		e.jaillir(true, hash([qui, float(combat.b["t"])]))
		Sons.moment("charge", gens[qui].position)


func _sur_tir(qui: int, sur: int, porte: bool) -> void:
	if not gens.has(qui) or not is_instance_valid(gens[qui]):
		return
	var trait_ := str(Combat.type(combat.homme(qui)["ty"]).get("trait", "fleche"))
	_fleche(gens[qui].position + Vector2(0, -14 if trait_ == "fleche" else -26), qui, sur, porte, trait_)


## La pierre d'une catapulte monte haut et tourne ; celle d'une bombarde file presque droit, hors de son nuage.
func _sur_pierre(qui: int, vers: Vector2, vol_s: float) -> void:
	if not gens.has(qui) or not is_instance_valid(gens[qui]):
		return
	var n := Echelle.Pierre.new()
	var c: Dictionary = conf()[combat.homme(qui)["ty"]]
	n.de = gens[qui].position + Vector2(0, -24)
	n.vers = vers + Vector2(0, -14)
	n.vol_s = maxf(0.2, vol_s)
	n.arc = float(c.get("arc", n.arc))
	if c.has("fumee"):
		var d: Vector2 = gens[qui].position.direction_to(vers)
		n.de = gens[qui].position + d * Vector2(1, 0.8) * float(c["bouche_u"][0]) - Vector2(0, float(c["bouche_u"][1]))
		var f := Echelle.Fumee.new()
		f.configurer(c["fumee"], n.de + d * 10.0, d)
		diplo.cite.carte.objets.add_child(f)
	diplo.cite.carte.objets.add_child(n)
	Sons.moment(str(c.get("son", "tir")), n.de)


## Les échelles : portées, dressées, puis renversées.
func _suivre_les_echelles() -> void:
	var la := {}
	for e in combat.b["echelles"]:
		var i := int(e["i"])
		la[i] = true
		if not _echelles.has(i):
			_echelles[i] = Echelle.new()
			diplo.cite.carte.objets.add_child(_echelles[i])
		var porteurs: Array = e["par"].filter(func(k): return gens.has(int(k)) and is_instance_valid(gens[int(k)]) and combat.homme(int(k)).get("q", "") == "dresser").map(func(k): return gens[int(k)])
		_echelles[i].suivre(e, combat._pied(e), porteurs)
	for i in _echelles.keys():
		if not la.has(i):
			if is_instance_valid(_echelles[i]):
				_echelles[i].tomber()
			_echelles.erase(i)


## Du haut d'une tour de guet.
func _sur_tir_de(de: Vector2, sur: int, porte: bool) -> void:
	_fleche(de, int(de.x), sur, porte)


func _fleche(de: Vector2, qui: int, sur: int, porte: bool, quoi := "fleche") -> void:
	var la := Combat.lieu(combat.homme(sur))
	if not porte:
		la += Vector2(absi(hash([qui, float(combat.b["t"])])) % 44 - 22, absi(hash([sur, float(combat.b["t"])])) % 30 - 8)
	Sons.moment("tir", de)
	Outillage.envoyer(diplo.cite.carte.objets, quoi, de, la + Vector2(0, -10 if porte else 0))


## Les buttes devant leurs murs, posées à plat : on marche dessus (outils/assets_gloire.py).
func _dresser_les_buttes(a: Dictionary) -> void:
	var c: Dictionary = conf()["terrain"]["tertre"]
	for p in sol.tertres:
		var s := Sprite2D.new()
		s.texture = Donnees.texture(str(c["images"][c["pays"].get(diplo.voisin(a["v"]).get("pays", ""), "neige" if Etat.saison().get("id", "") == "hiver" else "herbe")]))
		s.position = p
		s.z_index = -1
		diplo.cite.carte.objets.add_child(s)
		_buttes.append(s)
	_porter_le_decor(1.0)


## Les arbres et l'herbe d'une butte poussent dessus, pas dessous ; sens = -1 : ils retrouvent leur place.
func _porter_le_decor(sens: float) -> void:
	var c: Dictionary = conf()["terrain"]["tertre"]
	if sens > 0.0:
		for p in sol.tertres:
			for o in diplo.cite.carte.autour(p, float(c["rayon"][0])):
				var h := roundf(sol.hauteur(o.position) * float(c["haut_u"]))
				if h > 0.0 and o.get("sprite") != null:
					_portes.append([o.sprite, h])
	for e in _portes:
		if is_instance_valid(e[0]):
			e[0].position.y -= float(e[1]) * sens
	if sens < 0.0:
		_portes.clear()


## Son arme reste là où il est tombé ; les vainqueurs la ramasseront.
func _laisser_son_arme(h: Dictionary) -> void:
	var feuille := str(Outillage.dessin(str(h["h"].get("outil", ""))).get("feuille", ""))
	if feuille == "" or sol.gue(Combat.lieu(h)) or absi(hash([int(h["i"]), "arme"])) % 3 == 0:
		return
	var s := Sprite2D.new()
	s.texture = Donnees.texture(feuille)
	s.position = Combat.lieu(h) + Vector2(absi(hash([int(h["i"]), "x"])) % 17 - 8, absi(hash([int(h["i"]), "y"])) % 9 - 2 - sol.hauteur(Combat.lieu(h)) * float(conf()["terrain"]["tertre"]["haut_u"]))
	s.rotation = absi(hash([int(h["i"]), "sens"])) % 628 / 100.0
	s.z_index = -1
	diplo.cite.carte.objets.add_child(s)
	_au_sol.append(s)


func _sur_pouvoir(qui: int, quoi: String) -> void:
	var h := combat.homme(qui)
	if h.is_empty() or not combat.visible(h):
		return
	var c := int(h["c"])
	_cris.append([c, _t, combat.aura(c) * float(Combat.pouvoir_de(quoi).get("rayon", 1.0)), qui])
	Sons.moment("charge", Combat.lieu(h))
	if c == 0:
		var texte := ChefDeGuerre.mot(quoi)
		diplo.partie.hud.commandement.annoncer(Donnees.phrase(texte, combat.b["chefs"][0].get("nom", "")) if "%s" in texte else texte, Combat.lieu(h))


func _sur_tombe(h: Dictionary) -> void:
	var i := int(h["i"])
	_laisser_son_arme(h)
	if gens.has(i) and is_instance_valid(gens[i]):
		gens[i].choisi = false
		gens[i].partir()
	gens.erase(i)
	choisis.erase(i)


func _sur_dit(quoi: String, p: Vector2) -> void:
	if quoi == "choc":
		Sons.moment("charge", p)
		return
	if quoi.begins_with("chantier_"):
		diplo.guerre.theatre.fournir(quoi.trim_prefix("chantier_"), combat.b)
	if quoi == "camp_brule":
		diplo.guerre.theatre.perdre_le_camp()
	if quoi in Theatre.ENGINS and conf()[quoi].has("evenement"):
		Etat.signaler(str(conf()[quoi]["evenement"]))
	var t: Dictionary = conf()["textes"]
	if quoi == "mur" and combat.chez() == 1:
		quoi = "mur_eux"
	if quoi == "guet":
		return
	if quoi in ["chef_tombe", "chef_tombe_eux"]:
		var mot := ChefDeGuerre.mot(quoi.trim_prefix("chef_"))
		diplo.partie.hud.commandement.annoncer(Donnees.phrase(mot, combat.b["chefs"][0].get("nom", "")) if "%s" in mot else mot, p)
	if t.has(quoi):
		diplo.partie.hud.commandement.annoncer(str(t[quoi]), p)


## Le joueur commande, et la bataille n'est pas finie : il ne voit que ce que voient ses hommes.
func embrume() -> bool:
	return combat != null and combat.brume != null and diplo.partie.hud.commandement.actif and combat.b["issue"] == ""


func connu(p: Vector2) -> bool:
	return not embrume() or combat.brume.connait(p)


func _embrumer(delta: float) -> void:
	if Etat.invite and combat != null and combat.brume != null:
		combat.brume.regarder(combat)
	_voile.suivre(combat.brume if combat != null else null, embrume(), delta)
	if Engine.get_process_frames() % 6 == 0:
		_cacher_les_toits()
	for n in diplo.caravanes.convois.ennemis():
		var cache := embrume() and not combat.brume.voit(n.position)
		if cache or _caches.has(n):
			n.visible = not cache
			if cache:
				_caches[n] = true
			else:
				_caches.erase(n)
	for n in _caches.keys():
		if not is_instance_valid(n):
			_caches.erase(n)


## Un toit qui dépasse ne se montre pas : derrière le rempart, un bâtiment ne paraît qu'une fois découvert.
func _cacher_les_toits() -> void:
	var brume_ := embrume() and combat.chez() == 1
	if not brume_ and _toits.is_empty():
		return
	for o in diplo.cite.carte.vivant.batiments(str(attaque().get("v", ""))) if brume_ else _toits.keys():
		if not is_instance_valid(o):
			_toits.erase(o)
			continue
		var p: Vector2 = o.position
		var cache: bool = brume_ and sol.dedans(p) and not [Vector2(0, -8), Vector2(-20, -8), Vector2(20, -8)].any(func(d): return combat.brume.connait(p + d))
		if cache != _toits.has(o):
			o.visible = not cache
			if cache:
				_toits[o] = true
			else:
				_toits.erase(o)


func annoncer_chute(quoi: String, p: Vector2) -> void:
	diplo.partie.hud.commandement.annoncer(str(conf()["textes"][quoi + "_tombe"]), p)


## Le mur, la porte ou le bâtiment sous le doigt, chez l'ennemi : "" s'il n'y en a pas.
func ouvrage_sous(p: Vector2, doigt: bool) -> String:
	if combat == null or combat.chez() == 0:
		return ""
	var en: Enceinte = diplo.cite.carte.enceinte
	var mieux := ""
	var note := 24.0 if doigt else 15.0
	for k in en.murs:
		var c := Enceinte.centre_de(k)
		if not connu(c) or absf(c.x - p.x) > 60.0 or absf(c.y - p.y) > 90.0:
			continue
		var demi := 20.0 if en.murs[k]["porte"] else 8.0            # du pied à la pointe
		var d := Geometry2D.get_closest_point_to_segment(p, c + Vector2(0, -44), c).distance_to(p) - demi * (0.8 if en.murs[k]["porte"] else 0.0)
		if d < note:
			note = d
			mieux = "m:" + str(k)
	if mieux != "":
		return mieux
	for q in combat.brulables():
		if not q["champ"] and connu(q["p"]) and not combat.abattu(int(q["k"])) and absf(p.x - q["p"].x) < 38.0 and p.y > q["p"].y - 60.0 and p.y < q["p"].y + 10.0:
			return "t:%d" % int(q["k"])
	return ""


## Ce qu'on peut brûler sous le doigt, chez l'ennemi.
func a_bruler_sous(p: Vector2) -> Dictionary:
	if combat == null or combat.chez() == 0:
		return {}
	for q in combat.cibles.call():
		if connu(q["p"]) and absf(p.x - q["p"].x) < 40.0 and p.y > q["p"].y - (30.0 if q["champ"] else 60.0) and p.y < q["p"].y + 26.0 and not combat.b["feux"].any(func(f): return int(f["k"]) == int(q["k"])):
			return q
	return {}


## L'ordre qu'on vient de donner se voit au sol, un instant.
func marquer(p: Vector2, attaque_: bool) -> void:
	_ordre = {"p": p, "attaque": attaque_, "t": _t}


func _dessiner() -> void:
	if combat == null:
		return
	_dessiner_les_regards()
	ouvrages.dessiner(_dessus, combat)
	_dessiner_les_cris()
	for j in jauges():
		if j[4] == "":
			Ouvrages._jauge(_dessus, j[0] + Vector2(0, -float(j[1])), j[2], j[3])
			continue
		var p: Vector2 = (j[0] + Vector2(-7, -float(j[1]))).round()
		_dessus.draw_rect(Rect2(p, Vector2(14, 3)), Donnees.couleur("nuit_1"))
		_dessus.draw_rect(Rect2(p + Vector2(0.5, 0.5), Vector2(maxf(1.0, 13.0 * float(j[2])), 2)), Donnees.couleur(j[4]))
	var o := ordre()
	if not o.is_empty():
		var c := Donnees.couleur(o["couleur"])
		c.a = 1.0 - float(o["age"])
		_dessus.draw_set_transform(o["p"], 0.0, Vector2(1.0, 0.5))
		for r in o["rayons"]:
			_dessus.draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, c, 2.0)
		_dessus.draw_set_transform(Vector2.ZERO)
		if o["icone"] != "":
			_dessus.draw_texture(Donnees.texture(o["icone"]), (o["p"] + Vector2(-8, -34 - 6.0 * float(o["age"]))).round(), Color(1, 1, 1, minf(1.0, 2.0 - 2.0 * float(o["age"]))))


## Les jauges à montrer : [au pied de qui, à quelle hauteur, ce qui reste, largeur, couleur ou "" pour celle d'un ouvrage].
func jauges() -> Array:
	var l: Array = []
	for e in combat.b["echelles"]:            # on la redresse ; ou bien ils la repoussent
		var u := 1.0 - float(e["pousse"]) if float(e["u"]) >= 1.0 else float(e["u"])
		if u > 0.0 and u < 0.97:
			l.append([combat._pied(e), 66.0, u, 26.0, ""])
	for i in gens:
		var h := combat.homme(i)
		if h.is_empty() or not is_instance_valid(gens[i]) or not gens[i].visible:
			continue
		var blesse := float(combat.b["t"]) - float(combat.vif(i)["touche"]) < 3.0
		if not blesse and not (choisis.has(i) and float(h["v"]) < 0.995):
			continue
		var v := clampf(float(h["v"]), 0.0, 1.0)
		if Combat.engin(h):
			l.append([gens[i].position, 46.0, v, 36.0, ""])
		else:
			l.append([gens[i].position, 34.0, v, 14.0, ("vegetation_5" if v > 0.45 else "sable_3") if int(h["c"]) == 0 else "fruit_2"])
	return l + ouvrages.jauges(combat)


## L'ordre qu'on vient de donner, tant qu'il se voit : {p, age (0 à 1), couleur, rayons, icone de ce que ce terrain leur vaudra}, ou {}.
func ordre() -> Dictionary:
	var age := (_t - float(_ordre["t"])) / 0.9 if not _ordre.is_empty() else 1.0
	if age >= 1.0 or combat == null:
		return {}
	var la := sol.lieu(_ordre["p"])
	return {"p": _ordre["p"], "age": age, "couleur": "fruit_2" if _ordre["attaque"] else "ciel_4", "rayons": [16.0 - 9.0 * age, 9.0 - 5.0 * age], "icone": str(conf()["terrain"][la]["icone"]) if la != "" else ""}


## L'appel d'un chef : un cercle qui s'élargit de son étendard ; et, quand on l'a choisi, jusqu'où il rassure.
func _dessiner_les_cris() -> void:
	for x in ronds():
		_dessus.draw_set_transform(x[0], 0.0, Vector2(1.0, 0.6))
		_dessus.draw_arc(Vector2.ZERO, x[1], 0.0, TAU, 64, x[2], x[3])
		_dessus.draw_set_transform(Vector2.ZERO)


## [centre, rayon, couleur, largeur du trait]
func ronds() -> Array:
	var l: Array = []
	for x in _cris.duplicate():
		var h := combat.homme(int(x[3]))
		var u := (_t - float(x[1])) / 1.1
		if u >= 1.0 or h.is_empty():
			_cris.erase(x)
			continue
		var c := Donnees.couleur("sable_3" if int(x[0]) == 0 else "fruit_2")
		for k in 2:
			c.a = (1.0 - u) * (0.8 - 0.4 * k)
			l.append([Combat.lieu(h), float(x[2]) * maxf(0.05, sqrt(u) - k * 0.12), c, 3.0 - k])
	var chef := combat.chef(0)
	if not chef.is_empty() and choisis.has(int(chef["i"])) and not chef["fuit"] and gens.has(int(chef["i"])):
		l.append([gens[int(chef["i"])].position, combat.aura(0), Color(Donnees.couleur("sable_3"), 0.4), 1.5])
	return l


## Ce que voient les guetteurs, au sol : une nappe claire qui rougit à mesure qu'ils se méfient.
func _dessiner_les_regards() -> void:
	for g in regards():
		var pts: PackedVector2Array = g["pts"]
		_dessus.draw_colored_polygon(pts, Color(g["teinte"], 0.16 + 0.14 * float(g["alarme"])))
		pts.append(pts[0])
		_dessus.draw_polyline(pts, Color(g["teinte"], 0.55), 1.0)
		_dessus.draw_arc(g["p"], g["dos"], 0.0, TAU, 28, Color(g["teinte"], 0.4), 1.0)
		if float(g["alarme"]) > 0.02:         # au-dessus de sa tête, sa méfiance
			Ouvrages._jauge(_dessus, g["p"] + Vector2(0, -44), g["alarme"], 20.0)


## Un guetteur : {p, pts (l'éventail qu'il voit, lui d'abord), dos (rayon où il entend), teinte, alarme}
func regards() -> Array:
	if combat == null or not combat.a_couvert():
		return []
	var c: Dictionary = conf()["discretion"]
	var alarme := float(combat.b["repere"])
	var teinte := Donnees.couleur("sable_3").lerp(Donnees.couleur("fruit_2"), minf(1.0, alarme * 1.6))
	var baisse := float(c["accroupi"]) if combat.b["discret"] else 1.0
	if combat.b.get("nuit", false):
		baisse *= float(c["nuit"])
	var l: Array = []
	for g in combat.guetteurs():
		if not gens.has(int(g["i"])) or not gens[int(g["i"])].visible:
			continue
		var p: Vector2 = gens[int(g["i"])].position
		var vers: Vector2 = combat.vif(int(g["i"]))["vers"]
		var demi := deg_to_rad(float(c["angle"]) / 2.0)
		var pts := PackedVector2Array([p])
		for i in 25:
			pts.append(p + Vector2.from_angle(vers.angle() + lerpf(-demi, demi, i / 24.0)) * float(c["vue_u"]) * baisse)
		l.append({"p": p, "pts": pts, "dos": float(c["vue_u"]) * baisse * float(c["dos"]), "teinte": teinte, "alarme": alarme})
	return l


## Un arbre ou un toit derrière lequel on se bat devient transparent.
func _voiler() -> void:
	var la: Array = gens.values().filter(func(s): return is_instance_valid(s)).map(func(s): return s.position)
	var vus := {}
	if not la.is_empty():
		var cadre := Rect2(la[0], Vector2.ZERO)
		for p in la:
			cadre = cadre.expand(p)
		for o in diplo.cite.carte.autour(cadre.get_center(), minf(cadre.size.length() / 2.0 + 60.0, 420.0)):
			var e: Array = Donnees.emprises.get(str(o.def["id"]), [])
			if e.size() < 4 or float(e[1]) > -16.0 or o.def.get("camp") != null:
				continue
			var r := Rect2(o.position.x + float(e[0]), o.position.y + float(e[1]), float(e[2]) - float(e[0]), -float(e[1]) - 4.0)
			if la.any(func(p): return r.has_point(p + Vector2(0, -12))):
				vus[o] = true
	for o in vus:
		if not _voiles.has(o):
			_voiles[o] = true
			create_tween().tween_property(o, "modulate:a", float(diplo.conf()["troupe"]["decor_efface"]), 0.3)
	for o in _voiles.keys():
		if not is_instance_valid(o):
			_voiles.erase(o)
		elif not vus.has(o):
			_voiles.erase(o)
			create_tween().tween_property(o, "modulate:a", 1.0, 0.5)


## Les champs et les maisons où l'on a mis le feu.
func _suivre_les_feux() -> void:
	for f in combat.b["feux"]:
		var k := int(f["k"])
		if _brasiers.has(k) or f["fait"] and float(combat.b["t"]) - float(f["t"]) > 25.0:
			continue
		var n := Node2D.new()
		n.position = Vector2(float(f["x"]), float(f["y"]))
		diplo.cite.carte.objets.add_child(n)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([Etat.graine, "torche", k])
		var foyers: Array = f.get("pts", []).map(func(q): return Vector2(float(q[0]), float(q[1])) - n.position)
		for i in 15 if f["champ"] and not foyers.is_empty() else 9 if f["champ"] else 5:
			var s := ObjetCarte.sprite_flamme("brasier" if i % 3 == 0 else "foyer")
			s.position = Vector2(rng.randf_range(-34, 34), rng.randf_range(-18, 20)) if f["champ"] else Vector2(rng.randf_range(-16, 16), rng.randf_range(-34, -4))
			s.frame = rng.randi_range(0, 5)
			s.modulate.a = 0.0
			n.add_child(s)
			s.play("flammes")
			var t := s.create_tween()
			t.tween_interval(i * 0.7 if foyers.is_empty() else _gagne(s, foyers))
			t.tween_property(s, "modulate:a", 1.0, 0.6)
			t.tween_interval(10.0 + rng.randf() * 4.0)
			t.tween_property(s, "modulate:a", 0.0, 1.6)
		var fin := n.create_tween()
		fin.tween_interval(26.0)
		fin.tween_callback(n.queue_free)
		_brasiers[k] = n


## Le feu part de chaque torche et gagne le reste : combien de temps avant d'arriver à cette flamme.
func _gagne(s: Node2D, foyers: Array) -> float:
	var d := INF
	for q in foyers:
		d = minf(d, (q as Vector2).distance_to(s.position))
	s.scale = Vector2.ONE * 0.4
	var attend := maxf(0.0, d - 18.0) / float(conf()["discretion"]["gagne_u_s"])
	var t := s.create_tween()
	t.tween_interval(attend)
	t.tween_property(s, "scale", Vector2.ONE, 2.5)
	return attend
