extends SceneTree
## Un enclos ou une palissade annoncés fermés le sont pour de vrai (critique du 24/12 : « enclos fermé »
## contre une grotte, et l'on en sortait à pied). On trace des boucles au bord de l'eau, des grottes et des
## rochers, comme au doigt, puis on cherche à sortir pas à pas de celles que le jeu dit fermées.
## Usage : godot --headless --path . -s tests/test_enclos_etanche.gd

const PAS := 3.0
var _p: Node
var _c: Node
var _en: Node
var E: GDScript
var _ok := true


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_etanche.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	_jouer.call_deferred()


func _v(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	_ok = _ok and cond


## Peut-on aller à pied de l'intérieur (cases) jusqu'à loin de là, portes fermées ? Rend où l'on est sorti.
func _sortie(cases: Dictionary, r: float) -> Vector2:
	var depart := Vector2.INF
	var cadre := Rect2()
	for k in cases:
		var q: Vector2 = E.centre_de(k)
		cadre = Rect2(q, Vector2.ZERO) if cadre.size == Vector2.ZERO and depart == Vector2.INF else cadre.expand(q)
		if _libre(q, r):
			depart = q
	if depart == Vector2.INF:
		return Vector2.INF
	cadre = cadre.grow(70.0)
	var vues := {Vector2i.ZERO: true}
	var pile := [Vector2i.ZERO]
	while not pile.is_empty():
		var k: Vector2i = pile.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var v: Vector2i = k + d
			if vues.has(v):
				continue
			vues[v] = true
			var q := depart + Vector2(v) * PAS
			if not cadre.has_point(q):
				return depart + Vector2(k) * PAS
			if _libre(q, r):
				pile.append(v)
	return Vector2.INF


## Les arbres et les rochers ne comptent pas : ils se coupent ou se dégagent.
func _libre(p: Vector2, r: float) -> bool:
	return not (_c.roche_bloque(p) or _c.eau_bloque(p) and not _c.sur_pont(p)) and not _en.bloque(p, r, null, true)


func _jouer() -> void:
	var etat := root.get_node("Etat")
	E = load("res://scripts/enceinte.gd")
	var fermes := {"barriere": 0, "pieux": 0}
	var trous := []
	for graine in [8, 10, 11, 14, 23]:
		_p.nouvelle_partie(graine)
		for i in 30:
			await process_frame
		etat.creatif = true
		_c = _p.monde
		_en = _c.enceinte
		_p.hud.fermer_panneau()
		paused = false
		var h: Node = _p.humain
		var rng := RandomNumberGenerator.new()
		rng.seed = graine
		# au bord de l'eau et des grottes chargées
		var lieux := []
		for o in _c.autour(h.position, 700.0):
			if o.def.has("passage") or str(o.def["id"]).begins_with("grotte"):
				lieux.append(o.position)
		for i in 60:                  # et contre une grotte
			var q: Vector2 = h.position + Vector2(rng.randf_range(-400, 400), rng.randf_range(-400, 400))
			if lieux.size() < 6 and _c.eau_a(q) == 0:
				_c.placer_objet("grotte", q)
				lieux.append(q + Vector2(rng.randf_range(-70, 70), rng.randf_range(-50, 50)))
		for i in 400:
			var q: Vector2 = h.position + Vector2(rng.randf_range(-600, 600), rng.randf_range(-600, 600))
			if _c.eau_a(q) in [1, 2, 4] and lieux.size() < 40:
				lieux.append(q)
		for lieu in lieux:
			for f in ["barriere", "pieux"]:
				await _boucle(f, lieu, rng, fermes, trous)
	print("   fermés : ", fermes, ", percés : ", trous.size(), " ", trous.slice(0, 6))
	_v(fermes["barriere"] >= 10 and fermes["pieux"] >= 5, "assez de boucles fermées au bord de l'eau")
	_v(trous.is_empty(), "on ne sort d'aucun enclos annoncé fermé")
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)


func _boucle(f: String, lieu: Vector2, rng: RandomNumberGenerator, fermes: Dictionary, trous: Array) -> void:
	var tr: Control = _p.hud.trace
	_p.humain.position = lieu
	tr.commencer(f)
	tr.neuf = {}
	tr._propose = false
	tr._passe = []
	tr._retenir()
	tr._trait = []
	var n := rng.randi_range(5, 8)
	var ecart := Vector2(rng.randf_range(-50, 50), rng.randf_range(-50, 50))
	for i in n + 1:
		tr._tracer_jusqu_a(lieu + ecart + Vector2.from_angle(TAU * (i % n) / n) * Vector2(110, 80))
	tr._donner_une_porte()
	tr._changer()
	var zone := {}
	if tr._etat == "fermee":
		if f == "barriere":
			zone = _en.enferme(tr.neuf.keys(), tr.existe, 5).get("cases", {})
			if tr._betes < 1:
				_v(false, "un enclos annoncé fermé nourrit au moins une bête")
		var traces: Dictionary = tr.neuf.duplicate()
		var centre: Vector2 = tr._centre()
		var poses := []
		tr.arreter()
		for k in traces:
			poses.append(_c.placer_objet(("porte_" if traces[k] == "porte" else "") + f, E.centre_de(k)))
		_en.a_refaire()
		_en.a_jour()
		if f == "pieux":
			zone = _en.enclos_de(centre)["cases"]
		if not zone.is_empty():
			fermes[f] += 1
			var s := _sortie(zone, 4.0)
			if s != Vector2.INF:
				trous.append([f, root.get_node("Etat").graine, s.round(), "eau %d" % _c.eau_a(s)])
		for o in poses:
			_c.retirer_objet(o)
		_en.a_refaire()
	else:
		tr.arreter()
	await process_frame
