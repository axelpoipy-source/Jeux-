extends SceneTree
## Vrais usages (Axel, 27/12 : « règle tous les problèmes ») : le sel se tire de la mer, l'olive et le
## raisin passent au pressoir, le riz veut les pieds dans l'eau, les plantes du décor donnent ce qu'elles
## donnaient, et chaque nouvelle matière sert à quelque chose.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_vrais_usages.gd

var _ok := true
var _n := 0
var p: Node
var E: Node
var D: Node
var T: Node


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	_ok = _ok and cond


func _initialize() -> void:
	E = root.get_node("Etat")
	D = root.get_node("Donnees")
	T = root.get_node("Technologies")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_vrais_usages.json"
	E.effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)


func _process(_d: float) -> bool:
	_n += 1
	if _n == 3:
		p.nouvelle_partie(7)
	if _n < 14:
		return false
	p.hud.fermer_panneau()
	_matieres()
	_plantes()
	_sel()
	_pressoir()
	_riz()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true


func _savoir(id: String) -> void:
	T.etats[id]["etat"] = "maitrisee"


func _recette(id: String) -> Dictionary:
	for r in D.recettes:
		if r["id"] == id:
			return r
	return {}


## Tout ce qui est nouveau s'obtient et sert : à fabriquer, à manger, à vendre ou à la cité.
func _matieres() -> void:
	for id in ["sel", "huile", "vin", "fromage", "papyrus", "rouleau_papyrus", "pain_de_singe", "perche"]:
		var r: Dictionary = D.ressources[id]
		var sert: bool = r.has("aliment") or r.has("cite_effets") or r.has("tenue") \
			or D.recettes.any(func(x): return x.get("cout", {}).has(id))
		verifier(sert, "%s sert à quelque chose" % id)
		var vient: bool = D.recettes.any(func(x): return x.get("produit", {}).has(id)) \
			or D.objets.values().any(func(o): return o.get("ressource", {}).has(id) \
				or o.get("camp", {}).get("transformations", []).any(func(t): return t.get("sortie", {}).has(id)))
		verifier(vient, "%s s'obtient" % id)


func _plantes() -> void:
	for paire in [["papyrus_1", "papyrus"], ["roseau_plumet_1", "fibres"], ["vesse_loup_1", "amadou"], ["bois_flotte_1", "bois"],
			["baobab_1", "pain_de_singe"], ["if_1", "perche"], ["frene_1", "perche"]]:
		var d: Dictionary = p.monde.def_carte(paire[0])
		verifier(d.get("ressource", {}).has(paire[1]) and d.get("action", "") != "", "%s donne %s" % paire)
	verifier(p.monde.def_carte("baobab_1")["action"] == "cueillir", "un baobab ne s'abat pas : on cueille ses fruits")
	verifier(p.monde.def_carte("dragonnier_1").has("entaille"), "le dragonnier s'entaille pour sa résine")
	var o: Node = p.monde.placer_objet("baobab_1", p.humain.position + Vector2(60, 0))
	o.agir(p.humain.membre_id)
	verifier(is_instance_valid(o) and not o.is_queued_for_deletion() and E.quantite("pain_de_singe") >= 2, "le baobab reste debout, ses fruits au sac")
	p.monde.retirer_objet(o)


## La rive la plus proche d'une eau voulue, sur la terre.
func _rive(sale: bool) -> Vector2:
	for d in range(200, 9000, 60):
		for k in 24:
			var q := Vector2.from_angle(TAU * k / 24.0) * d
			if p.monde.eau_a(q) == 0:
				var e: Dictionary = p.monde.eau_proche(q, 30.0)
				if not e.is_empty() and (e["type"] == 2) == sale:
					return q
	return Vector2.INF


func _sel() -> void:
	_savoir("sel")
	var r := _recette("bouillir_sel")
	E.ajouter(r["cout"])
	var ici: Vector2 = p.humain.position
	verifier(not p.verifier_recette(r)["ok"], "loin de la mer, pas de sel (%s)" % p.verifier_recette(r)["raison"])
	p.humain.position = _rive(false)
	verifier(not p.verifier_recette(r)["ok"], "au bord d'une rivière non plus")
	E.ajouter({"gravats_ocre": 3})
	verifier(p.verifier_recette(_recette("laver_gravats_ocre"))["ok"], "les gravats d'ocre s'y lavent")
	p.humain.position = _rive(true)
	verifier(p.verifier_recette(r)["ok"], "au bord de la mer, l'eau se fait bouillir (%s)" % p.verifier_recette(r)["raison"])
	p.humain.position = ici


func _pressoir() -> void:
	var trans: Array = D.objets["pressoir"]["camp"]["transformations"]
	verifier(trans.any(func(t): return t["entree"].has("olive") and t["sortie"].has("huile")), "l'olive donne l'huile")
	verifier(trans.any(func(t): return t["entree"].has("raisin_sauvage") and t["sortie"].has("vin")), "le raisin donne le vin")
	verifier(T.etats.has("pressoir"), "le savoir du pressoir existe")
	verifier(D.objets.values().any(func(o): return o.get("ressource", {}).has("olive")), "des oliviers donnent des olives")


func _riz() -> void:
	_savoir("agriculture")
	var c: Node = p.monde.champs
	verifier(c.culture_de("riz_sauvage") == "riz", "le riz sauvage se sème")
	var sec: Vector2i = c.case_de(p.humain.position)
	for k in 200:
		if p.monde.eau_proche(c.centre(sec), 160.0).is_empty():
			break
		sec += Vector2i(8, 3)
	var bord: Vector2i = c.case_de(_rive(false))
	verifier(not c.au_bord("riz", sec), "loin de l'eau, le riz ne prend pas")
	verifier(c.au_bord("riz", bord), "au bord de la rivière, il prend")
	verifier(D.champs["cultures"].keys().all(func(k): return k == "riz" or c.au_bord(k, sec)), "les autres cultures poussent partout")
