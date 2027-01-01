class_name Occupants
extends RefCounted
## Qui l'on trouve chez les gens quand on y entre, et derrière les étals de la place (Axel, 01/01/2027). Avant la
## cité, ce sont ceux de la tribu qui viennent voir le joueur chez lui. Réglages : data/ames.json « maisons », « marche ».
## Les mêmes gens reviennent au même endroit : tout sort de la graine.

var ames: Node
var gens: Array = []              # les Occupant qu'on voit en ce moment
var _rang := -1
var _depuis := 0                  # secondes passées dans cette pièce
var _etals: Dictionary = {}       # {"quartier:rang": Occupant}


func _init(a: Node) -> void:
	ames = a


static func conf(quoi: String) -> Dictionary:
	return Donnees.ames[quoi]


## Chaque seconde.
func suivre() -> void:
	gens = gens.filter(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion())
	var rang: int = ames.partie.interieurs.rang_ici() if ames.partie.interieurs != null else -1
	if rang != _rang:
		for o in gens:
			if o.rang >= 0:
				o.queue_free()
		gens = gens.filter(func(o): return o.rang < 0)
		_rang = rang
		_depuis = 0
		if rang >= 0 and ames.carte.gen.piece(rang).is_empty():
			_rang = -2                    # la pièce s'ouvre à peine : on regarde de nouveau dans une seconde
		elif rang >= 0:
			_peupler(rang)
	elif rang >= 0:
		_depuis += 1
		_inviter(rang)
	_tenir_marche()


func _ajouter(cle: String, graine: int, petit: bool) -> Occupant:
	var o := Occupant.new()
	ames.carte.objets.add_child(o)
	o.installer(ames.carte, cle, graine, petit)
	gens.append(o)
	return o


# ------------------------------------------------------------------ chez les gens
## En créatif, un grand bâtiment posé sans cité a aussi ses gens : sinon la tour serait vide.
func _habite(rang: int) -> bool:
	if rang < 0 or Etat.invite:
		return false
	return ames.carte.cite != null and ames.carte.cite.existe() or Etat.creatif and not _coins(rang).is_empty()


func _peupler(rang: int) -> void:
	if not _habite(rang):
		return
	var c: Dictionary = conf("maisons")
	var id := str(ames.carte.gen.interieurs[rang]["id"])
	var coins := _coins(rang)
	var n: Array = c.get(id, c["defaut"])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, "chez", rang])
	var combien := rng.randi_range(int(n[0]), int(n[1])) + (coins.size() / 3)
	for k in mini(combien, 8 if coins.is_empty() else mini(8, coins.size())):
		var o := _ajouter("h%d:%d" % [rang, k], hash([Etat.graine, "chez", rang, k]), k > 1 and rng.randf() < float(c["enfant"]))
		o.rang = rang
		o.places = coins
		if coins.is_empty():
			o.position = _un_coin(rang, coins, rng, o)
			o._jouer("idle", Vector2.DOWN)
		else:
			o.s_installer(place_libre(coins, rng, o))


## Les coins prévus par le plan d'un grand bâtiment (« places » : [x, y depuis la porte, geste, sens]).
func _coins(rang: int) -> Array:
	var p: Dictionary = ames.carte.gen.piece(rang)
	var ou: Vector2 = ames.carte.gen.porte(rang)
	var res := []
	for x in p.get("places", []):
		var s = x[3] if x.size() > 3 else 90.0
		var v := Vector2.DOWN
		if s is Array:
			v = Vector2(float(s[0]), float(s[1]))
		elif s is String:
			v = {"gauche": Vector2.LEFT, "droite": Vector2.RIGHT, "haut": Vector2.UP, "fond": Vector2.UP, "dos": Vector2.UP}.get(s, Vector2.DOWN)
		else:
			v = Vector2.from_angle(deg_to_rad(float(s)))
		res.append([ou + Vector2(float(x[0]), float(x[1])), str(x[2]), v])
	return res


## Une place que personne ne tient ; -1 s'il n'y en a plus.
func place_libre(coins: Array, rng: RandomNumberGenerator, pour: Node) -> int:
	var l := range(coins.size()).filter(func(k): return not gens.any(func(g): return g != pour and is_instance_valid(g) and g.ma_place == k and g.rang >= 0) \
		and not ames.corps.values().any(func(f): return f.n != pour and is_instance_valid(f.n) and f.visite > 0.0 and f.but != Vector2.INF and f.but.distance_to(coins[k][0]) < 6.0))
	return l[rng.randi_range(0, l.size() - 1)] if not l.is_empty() else -1


func _un_coin(rang: int, coins: Array, rng: RandomNumberGenerator, o: Node) -> Vector2:
	if not coins.is_empty():
		var k := place_libre(coins, rng, o)
		if k >= 0:
			return coins[k][0]
	var c: Dictionary = ames.carte.gen.piece(rang)
	if c.is_empty():
		return ames.carte.gen.porte(rang) - Vector2(0, 20)
	var porte: Vector2 = ames.carte.gen.porte(rang)
	var loin := porte - Vector2(0, float(c["hauteur"]) * 0.5)
	for essai in 30:
		var q := porte + Vector2(rng.randf_range(-0.4, 0.4) * float(c["largeur"]), -rng.randf_range(0.35, 0.85) * float(c["hauteur"]))
		if ames.carte.gen.sol_piece(q, 8.0) and ames.carte.libre(q, 5.0, o) and gens.all(func(g): return g == o or g.position.distance_to(q) > 14.0):
			return q
	return loin


## Ceux de la tribu qui n'ont rien à faire viennent voir le joueur chez lui.
func _inviter(rang: int) -> void:
	var c: Dictionary = conf("maisons")
	var ou: Vector2 = ames.partie.humain.position
	if _depuis < 4 or _depuis % 5 != 0 or Etat.invite or ames.partie.feu_tribu() == null:
		return
	if _habite(rang) and not gens.is_empty():
		return
	var dedans: Array = ames.partie.humains.values().filter(func(h): return is_instance_valid(h) and h != ames.partie.humain and ames.carte.gen.rang_interieur(h.position) == rang)
	if dedans.size() >= int(c["visiteurs"]):
		return
	var dehors: Vector2 = ames.carte.position_dehors(ou)
	for h in ames.partie.humains.values():
		if not is_instance_valid(h) or h == ames.partie.humain or h.position.distance_to(dehors) > float(c["visite_u"]) or (h.tache() != "libre" and not Etat.est_nuit()):
			continue
		var f = ames.fiche(h)
		if f == null:                    # hors de vue depuis qu'on est à l'intérieur
			h.annuler()
		elif not ames.libre(f):
			continue
		if h.occupe() or h._couche or h.selectionne or h.distant:
			continue
		h.annuler()
		h.position = ames.partie._place_libre_pres_de(ames.carte.gen.porte(rang) - Vector2(0, 12), 1)
		ames._relever_bientot(h, 70.0)
		return


## Il vit un moment dans la pièce, puis s'en va. Vrai tant qu'il y est.
func recevoir(f, delta: float) -> bool:
	var n: Node2D = f.n
	f.visite -= delta
	if not ames.carte.dedans(n.position):
		f.visite = 0.0
		return false
	var rang: int = ames.carte.gen.rang_interieur(n.position)
	if f.visite <= 0.0 or rang != _rang:
		f.visite = 0.0
		n.remove_meta("vivant")
		n.position = ames.partie._place_libre_pres_de(ames.carte.position_dehors(n.position), 1)
		return false
	var rng: RandomNumberGenerator = ames._rng
	if f.but == Vector2.INF or (f.arrive and Etat.temps_jeu > f.repos):
		f.but = _un_coin(rang, _coins(rang), rng, n)
		f.bloque = 0.0
		f.arrive = false
		n.remove_meta("vivant")
	if f.arrive:
		return true
	ames.marcher(f, f.but, delta)
	if f.arrive:
		f.repos = Etat.temps_jeu + rng.randf_range(7.0, 15.0)
		n.set_meta("vivant", {"geste": "", "vers": n.position + Vector2(rng.randf_range(-20, 20), 30), "depuis": Etat.temps_jeu, "pose": "assis" if rng.randf() < 0.6 else "", "court": false})
	return true


# ------------------------------------------------------------------ derrière les étals
## Un marchand par étal des places qu'on voit, le jour seulement.
func _tenir_marche() -> void:
	var voulus := {}
	var cite: Node = ames.carte.cite
	if cite != null and cite.existe() and _rang < 0 and not Etat.est_nuit():
		var p: Vector2 = ames.point_vu()
		for q in Etat.cite.get("quartiers", []):
			var z: Rect2 = cite.place_de(q)
			if not z.has_area() or z.get_center().distance_to(p) > Ames.reglage("autour_u") or not cite._places.has(int(q["k"])):
				continue
			var k := 0
			for m in cite.quartier(q["t"])["trace"]["place"]["meubles"]:
				k += 1
				if "etal" in str(m["dessin"]) and voulus.size() < int(conf("marche")["vendeurs_max"]):
					voulus["%d:%d" % [int(q["k"]), k]] = z.position + z.size * Vector2(float(m["x"]), float(m["y"]))
	for c in _etals.keys():
		if not voulus.has(c) or not is_instance_valid(_etals[c]):
			if is_instance_valid(_etals[c]):
				gens.erase(_etals[c])
				_etals[c].queue_free()
			_etals.erase(c)
	for c in voulus:
		if _etals.has(c):
			continue
		var o := _ajouter("e" + c, hash([Etat.graine, "etal", c]), false)
		o.genre = "marchand"
		o.fixe = true
		o.position = voulus[c] + conf_ecart()
		o.ecart_client = Vector2(0, 10)
		o._jouer("idle", Vector2.DOWN)
		_etals[c] = o
	# un passant qui flâne par là s'arrête devant
	for o in _etals.values():
		var f = ames.fiche(o)
		if f == null or f.scene != null or ames.arretees or ames._rng.randf() > 0.12:
			continue
		var pres: Array = ames.corps.values().filter(func(g): return g.ame.genre == "passant" and not g.ame.enfant and g.scene == null and ames.libre(g) \
			and g.n.position.distance_to(o.position) < float(conf("marche")["client_u"]))
		if not pres.is_empty():
			ames.causer([pres[ames._rng.randi_range(0, pres.size() - 1)], f])


## À côté de son étal, un pas devant : on le voit en entier.
func conf_ecart() -> Vector2:
	return Vector2(17, 2)
