class_name Fosses
extends Enceinte
## Ce qu'on creuse et ce qu'on hérisse devant la palissade (idée 5 de la guerre, 26/12) : fossés et pieux croisés.
## Des clôtures couchées au sol, tracées du doigt comme un canal, qui n'arrêtent personne en temps de paix : les gens
## du lieu y ont leurs planches. À la bataille, l'assaillant y ralentit ou s'y blesse (scripts/sol_combat.gd « piege »,
## data/combat.json « terrain »). Réglages : data/clotures.json, familles à « piege ». Dessins : outils/assets_defenses.py.


func configurer(k: Node) -> void:
	super.configurer(k)
	name = "Fosses"


func tient(f: String) -> bool:
	return famille(f).has("piege")


## « fosse », « pointes » ou « » : ce qui attend l'assaillant à cet endroit.
func piege(p: Vector2) -> String:
	var e: Dictionary = murs.get(case_de(p), {})
	return str(famille(e["famille"])["piege"]) if not e.is_empty() else ""


## Pas dans un mur ni dans un canal.
func posable(k: Vector2i, partout := false, f := "") -> Dictionary:
	if carte.enceinte._existe(k) or carte.canaux._existe(k):
		return {"ok": false, "raison": ""}
	return super.posable(k, partout, f)


## Le tour qu'on propose suit la palissade, au large, et laisse le passage devant ses portes. Sans palissade, rien.
func tour(_rects: Array, centre: Vector2, partout := false, _marges := {}) -> Array:
	var en: Enceinte = carte.enceinte
	en.a_jour()
	var bord := []
	var portes := []
	for liste in [en.murs, en.plans]:
		for k in liste:
			if famille(liste[k]["famille"]).get("defense", false) and not (liste[k]["o"] in (carte.vivant.murs if carte.vivant != null else [])):
				bord.append(Rect2(centre_de(k), Vector2.ZERO))
				if liste[k]["porte"]:
					portes.append([centre_de(k), liste[k]["axe"]])
	if bord.is_empty():
		return []
	var devant := float(conf()["devant_porte_u"])
	return super.tour(bord, centre, partout, famille("fosse_defense")["tour"]).filter(func(k):
		var p := centre_de(k)
		return not portes.any(func(q):
			var d: Vector2 = p - q[0]
			return (absf(d.x) < devant and absf(d.y) < 90.0) if q[1] == "face" else (absf(d.y) < devant and absf(d.x) < 90.0)))


func portes_pour(_cases: Array, _existe_: Callable) -> Array:
	return []


func plantee(p: Vector2) -> void:
	degager(p)


## Les images d'une case, comme pour un canal : [dessin, coin].
static func vues(f: String, k: Vector2i, bras: Array) -> Array:
	return [[Canaux.region(str(famille(f)["dessins"]), Canaux.colonne(bras), absi(hash([k, f])) % 2, Canaux.COLONNE), Vector2.ONE * -Canaux.COLONNE / 2.0]]


## Chacun ne se raccorde qu'aux siens.
func liens(k: Vector2i, existe: Callable) -> Array:
	return Canaux.voisines_de(k, existe)


func _habiller(k: Vector2i, e: Dictionary) -> void:
	var o: Node = e["o"]
	var plan: bool = not o.def.has("cloture")
	var siens := func(q): return a(q).get("famille", "") == e["famille"]
	var habit := [liens(k, siens), plan]
	if o.has_meta("habit") and o.get_meta("habit") == habit:
		return
	o.set_meta("habit", habit)
	var v: Array = vues(e["famille"], k, habit[0])[0]
	o.vetir_cloture([[{"texture": v[0], "pied": -v[1]}, Vector2.ZERO]], plan)
	o.z_index = int(Donnees.carte["a_plat"]["z"])
	for s in o._pieces:
		s.modulate.a = float(famille("canal")["plan_opacite"]) if plan else 1.0


func _process(_delta: float) -> void:
	if carte != null:
		a_jour()


func protege(_p: Vector2) -> bool:
	return false


func bloque(_p: Vector2, _r: float, _qui: Node = null, _portes_closes := false) -> bool:
	return false
