extends SceneTree
## Résine des pins (demande d'Axel, 22/12) : outil tranchant en main, on entaille un conifère sans
## l'abattre ; la marque reste sur le tronc, la sève revient avec le temps, le geste suivant abat ;
## deux résines cuites près du feu donnent la même colle que le bouleau ; il y a toujours un
## conifère à portée de marche du départ.
## Usage : godot --headless --path . -s tests/test_resine.gd

const RESINEUX := ["pin", "sapin", "meleze", "cedre", "epicea_nain", "meleze_dahurie"]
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
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_resine.json"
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
	_donnees()
	_entaille()
	_invite()
	_colle()
	_pres_du_depart()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true


func _savoir(id: String, etat: String) -> void:
	T.etats[id]["etat"] = etat


func _donnees() -> void:
	var sans := []
	for id in D.objets:
		var o: Dictionary = D.objets[id]
		if o.get("espece", "") in RESINEUX and o.get("action", "") == "abattre" and not o.has("entaille"):
			sans.append(id)
	verifier(sans.is_empty(), "tous les conifères résineux s'entaillent %s" % [sans])
	var s: Array = load("res://scripts/pistes.gd").sources("resine")
	verifier(s.size() >= 4 and s[0]["action"] == "entailler" and not s[0]["lieux"].is_empty(),
		"la résine dit d'où elle vient : %s" % [load("res://scripts/pistes.gd").phrase(s[0]) if s.size() > 0 else "rien"])


func _entaille() -> void:
	var m: Node = p.monde
	var pin: Node = m.placer_objet("pin_1", p.humain.position + Vector2(30, 0))
	pin.cle = "essai:resine"
	_savoir("taille_silex", "maitrisee")
	E.ajouter({"biface": 1})
	verifier(not pin.entaillable(), "savoir encore caché : le pin s'abat comme un autre arbre")
	_savoir("emmanchement", "eclairee")
	E.desequiper(E.emplacement_de("biface")) if E.emplacement_de("biface") != "" else null
	verifier(not pin.verifier()["ok"], "sans outil tranchant en main, rien")
	E.equiper("biface")
	verifier(E.en_main() == "biface" and pin.verifier()["ok"] and pin.entaillable(), "biface en main : on peut entailler")
	verifier(not pin.entaillable(false), "un villageois au bois n'entaille pas")
	var bois: int = E.quantite("bois")
	var avant: int = E.quantite("resine")
	pin.agir(p.humain.membre_id)
	verifier(E.quantite("resine") == avant + 2 and E.quantite("bois") == bois and not pin.epuise, "2 résines, l'arbre reste debout")
	verifier(pin._marque != null and pin._marque.animation == "fraiche", "l'entaille fraîche se voit sur le tronc")
	verifier(not pin.entaillable(), "la sève doit revenir avant de recommencer")
	var d: Dictionary = m.etats.get("essai:resine", {})
	verifier(d.has("entaille_a"), "l'entaille est gardée dans la sauvegarde")
	var copie: Node = m.placer_objet("pin_1", p.humain.position + Vector2(-60, 0))
	copie.depuis_dict(JSON.parse_string(JSON.stringify(d)))
	verifier(copie._marque != null and not copie.entaillable(), "partie rechargée : la marque et l'attente sont là")
	E.temps_jeu += float(pin.def["entaille"]["recharge_s"]) + 1.0
	pin._process(0.1)
	verifier(pin.entaillable() and pin._marque.animation == "prete", "plus tard, la résine a perlé : on peut reprendre")
	pin.agir(p.humain.membre_id)
	verifier(E.quantite("resine") == avant + 4, "l'arbre en redonne")
	pin.agir(p.humain.membre_id)
	verifier(pin.epuise and E.quantite("bois") > bois, "le geste d'après abat l'arbre")


## L'hôte dit l'entaille à ses invités, une seule fois.
func _invite() -> void:
	var m: Node = p.monde
	m.changements()
	m.etats["essai:autre"] = {"entaille_a": E.temps_jeu + 50.0, "epuise": false}
	verifier(m.changements().get("entailles", {}).has("essai:autre"), "à plusieurs : l'entaille est annoncée")
	verifier(not m.changements().has("entailles"), "et pas répétée")
	m.etats.erase("essai:autre")


func _colle() -> void:
	_savoir("emmanchement", "maitrisee")
	E.verifier_intuitions()
	verifier(E.recette_connue("cuire_resine"), "résine en main : la recette de la colle vient au livre")
	var par := {}
	for r in D.recettes:
		if r.get("produit", {}).has("colle"):
			par[r["id"]] = r
	verifier(par.has("cuire_colle") and par.has("cuire_resine"), "bouleau et pin donnent la même colle")
	verifier(par["cuire_resine"].get("pres_de", "") == "feu_camp", "la résine se cuit près du feu")


func _pres_du_depart() -> void:
	var loin := []
	var pire := 0.0
	for g in range(1, 13):
		var gen = load("res://scripts/generateur_carte.gd").new(g)
		p.monde.gen = gen
		gen.depart = p.point_de_depart()      # le vrai départ, au bord d'une forêt
		var u: float = gen.case_u * gen.n_morceau
		var m0 := Vector2i((gen.depart / u).floor())
		var d := INF
		for i in range(-3, 4):
			for j in range(-3, 4):
				for o in gen.morceau(m0.x + i, m0.y + j)["objets"]:
					if D.objets.get(o["id"], {}).has("entaille"):
						d = minf(d, o["pos"].distance_to(gen.depart))
		pire = maxf(pire, d)
		if d > 1000.0:
			loin.append(g)
	verifier(loin.is_empty(), "12 mondes : un conifère à moins de 1000 unités du départ (au pire %d) %s" % [int(pire), loin])
