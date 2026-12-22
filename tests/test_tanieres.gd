extends SceneTree
## Tanières d'ours (Axel, 22/12) : une par ours, bien posée (biome, eau, entrée dégagée), aussi rare que
## lui, la même pour une même graine ; l'ours y dort le jour et tout l'hiver, grogne avant de charger qui
## s'approche, laisse partir qui recule, y revient, et la torche ou un cri le tiennent.
## Usage : godot --headless --path . -s tests/test_tanieres.gd

var _partie: Node
var _n := 0
var _ok := true
var _etape := 0
var _t := 0
var _ours: Node = null
var _seuil := Vector2.ZERO
var _sante0 := 0.0
var _alertes: Array = []


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_tanieres.json"
	root.get_node("Etat").effacer_sauvegarde()
	root.get_node("Etat").alerte.connect(func(_id, texte): _alertes.append(texte))
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _sante() -> float:
	return float(root.get_node("Etat").membre(_partie.humain.membre_id)["besoins"]["sante"])


func _regler(heure: float, saison: int) -> void:
	var etat = root.get_node("Etat")
	var donnees = root.get_node("Donnees")
	var jour := float(donnees.population["tribu"]["duree_jour_s"])
	var liste: Array = donnees.saisons["saisons"]
	var rang := posmod(saison - int(donnees.saisons.get("saison_depart", 0)), liste.size())
	etat.temps_jeu = (rang * float(donnees.saisons["duree_jours"]) + 2.0 + heure) * jour


func _saison(id: String) -> int:
	var liste: Array = root.get_node("Donnees").saisons["saisons"]
	for i in liste.size():
		if liste[i]["id"] == id:
			return i
	return 0


## Pose un ours et son seuil à d unités sous le joueur, dans un terrain dégagé.
func _nouvel_ours(d: float, heure: float, saison: String) -> void:
	if _ours and is_instance_valid(_ours):
		_partie.monde.retirer_objet(_ours)
	_regler(heure, _saison(saison))
	_seuil = _partie.humain.position + Vector2(d, 0)
	_ours = _partie.monde.placer_objet("ours", _seuil)
	_ours.loger(_seuil)
	_alertes.clear()
	_sante0 = _sante()
	_t = _n


func _generation() -> void:
	var gen = _partie.monde.gen
	var donnees = root.get_node("Donnees")
	var conf: Dictionary = donnees.carte["tanieres"]
	var ours := 0
	var tanieres := 0
	var mal := []
	var vus := {}
	for my in range(-16, 17):
		for mx in range(-16, 17):
			if not gen.morceau_elu(donnees.carte["predateurs"], mx, my) and not gen.morceau_elu(conf, mx, my):
				continue
			var objets: Array = gen.morceau(mx, my)["objets"]
			for o in objets:
				if o["id"] == "ours":
					ours += 1
				if not str(o["id"]).begins_with("taniere_"):
					continue
				tanieres += 1
				vus[o["id"]] = int(vus.get(o["id"], 0)) + 1
				var p: Vector2 = o["pos"]
				if not objets.any(func(b): return b["id"] == "ours" and b.get("taniere", Vector2.ZERO).distance_to(p) < 40.0):
					mal.append("%s sans ours" % p)
				for q in [p, p + Vector2(-30, 0), p + Vector2(30, 0), p + Vector2(0, 40)]:
					if _partie.monde.gen.sommet_brut(roundi(q.x / 16.0), roundi(q.y / 16.0))[2] != "":
						mal.append("%s dans l'eau" % q)
				for b in objets:
					if b != o and b["pos"].y > p.y and not b.has("emprise") and not donnees.objets.get(b["id"], {}).has("comportement") \
							and b["id"] != "_reflet" and gen.boite(b["id"], b["pos"]).has_point(p - Vector2(0, 10)):
						mal.append("%s cache l'entrée en %s" % [b["id"], p])
				var encore: Array = gen.morceau(mx, my)["objets"]
				if not encore.any(func(b): return b["id"] == o["id"] and b["pos"] == p and b["cle"] == o["cle"]):
					mal.append("%s change d'une fois à l'autre" % p)
	print("%d ours, %d tanières %s" % [ours, tanieres, vus])
	verifier(tanieres >= 3 and tanieres <= 33 * 33 / 16, "rares, mais on en croise")
	verifier(tanieres <= ours, "des tanières, jamais plus que d'ours")
	verifier(tanieres >= ours * 0.8, "presque tous les ours ont la leur")
	verifier(mal.is_empty(), "tanières bien posées %s" % str(mal.slice(0, 5)))
	verifier(conf["par_espece"].keys() == ["ours"], "seuls les ours en ont une")


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 6000:
		print("ÉCHEC délai dépassé à l'étape %d" % _etape)
		print("ÉCHOUÉ")
		quit(1)
		return true
	var etat = root.get_node("Etat")
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 8:
		_partie.hud.fermer_panneau()
		_generation()
		var abords: Node = _partie.monde.placer_objet("abords_taniere", _partie.humain.position + Vector2(0, 20))
		verifier(abords.a_plat() and abords.z_index < 0 and not abords._peut_cacher(), "on marche sur les abords, ils ne s'effacent pas")
		_partie.monde.retirer_objet(abords)
		_nouvel_ours(100.0, 0.3, "ete")
		_etape = 1
	if _etape == 1 and _n - _t == 60:
		verifier(_ours._dort and not _ours.visible and not _ours.est_interactif(), "le jour, l'ours dort au fond")
		verifier(_alertes.size() == 1, "une phrase prévient avant les abords %s" % str(_alertes))
		# le joueur entre dans les abords
		_partie.humain.position = _seuil + Vector2(-45, 0)
		_etape = 2
		_t = _n
	if _etape == 2 and _n - _t == 40:
		verifier(_ours.visible and _ours._defend and _ours._guet > 0.0, "l'ours sort et grogne d'abord")
		verifier(_sante() >= _sante0, "pas de morsure pendant le grognement")
		_partie.humain.position = _seuil + Vector2(-130, 0)
		_etape = 3
		_t = _n
	if _etape == 3 and _n - _t == 300:
		verifier(_sante() >= _sante0, "qui recule n'est pas mordu")
		verifier(_ours._dort, "l'ours se recouche")
		_partie.humain.position = _seuil + Vector2(-40, 0)
		_etape = 4
		_t = _n
	if _etape == 4 and (_sante() < _sante0 or _n - _t == 600):
		var une := float(_ours.def["comportement"]["predateur"]["degats"]) * float(root.get_node("Donnees").carte["predateurs"]["facteur_degats"])
		var perte := _sante0 - _sante()
		verifier(perte > 0.0 and perte <= une + 1.0, "qui reste est mordu, une fois (-%.0f)" % perte)
		_partie.humain.position = _seuil + Vector2(-150, 0)
		_etape = 5
		_t = _n
	if _etape == 5 and (_ours._dort or _n - _t == 2500):
		verifier(_ours._dort, "après la charge, il rentre dans sa tanière")
		# torche en main : il reste couché
		etat.ajouter({"torche": 1})
		etat.equiper("torche")
		_nouvel_ours(40.0, 0.3, "ete")
		_etape = 6
	if _etape == 6 and _n - _t == 120:
		verifier(_ours._dort and _sante() >= _sante0 - 1.0, "torche en main, il ne sort pas")
		etat.retirer({"torche": 1})
		_nouvel_ours(45.0, 0.65, "hiver")
		_etape = 7
	if _etape == 7 and _n - _t == 120:
		verifier(_ours._dort, "l'hiver, il hiberne même le soir et à deux pas de lui")
		_partie.humain.position = _seuil + Vector2(-20, 0)
		_etape = 8
		_t = _n
	if _etape == 8 and _n - _t == 20:
		verifier(_ours._defend, "collé à la tanière, on le réveille")
		_ours.agir(_partie.humain.membre_id)
		_etape = 9
		_t = _n
	if _etape == 9 and _n - _t == 60:
		verifier(_ours._recul > 0.0 and not _ours._defend, "crier le fait fuir")
		_nouvel_ours(100.0, 0.62, "ete")
		_etape = 10
	if _etape == 10 and _n - _t == 60:
		verifier(_ours.visible and not _ours._dort, "le soir venu, il est dehors")
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
		return true
	return false
