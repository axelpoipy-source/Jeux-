extends SceneTree
## Saisons et météo qui comptent sur la carte vue de dessus, et cuisine (demandes d'Axel du 18/12) :
## l'hiver et la neige refroidissent, le feu réchauffe, le grand froid blesse, la neige ralentit,
## les plantes se dépouillent hors saison ; farine, galette, bouillie et soupe au pot, chacune
## liée à un savoir daté dans l'ordre réel.
## Usage : godot --headless --path . -s tests/test_hiver_cuisine.gd

var _partie: Node
var _n := 0
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


## Premier moment, à partir de t, où il fait ce temps-là en plaine (en pleine force).
func _moment(E: Node, t: float, id: String) -> float:
	E.temps_jeu = t
	for k in 4000:
		var m: Dictionary = E.meteo("plaine")
		if m["id"] == id and float(m["force"]) >= 1.0:
			return E.temps_jeu
		E.temps_jeu += E._duree_periode_meteo() * 0.25
	return -1.0


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n != 10:
		return false
	_partie.hud.fermer_panneau()
	var E: Node = root.get_node("Etat")
	var D: Node = root.get_node("Donnees")
	var T: Node = root.get_node("Technologies")
	var k: Node = _partie.monde
	var h: Node2D = _partie.humain
	var jour := float(E._tribu()["duree_jour_s"])
	var saison := jour * float(D.saisons["duree_jours"])

	# ---- climat
	E.temps_jeu = 1.0
	var t_clair := _moment(E, 1.0, "clair")
	verifier(E.saison()["id"] == "ete" and not E.climat_compose("plaine").has("froid"), "en été, par temps clair, pas de froid en plaine")
	var t_hiver := _moment(E, saison * 2 + 1.0, "clair")
	verifier(E.saison()["id"] == "hiver" and int(E.climat_compose("plaine").get("froid", 0)) == 1, "l'hiver refroidit la plaine (1)")
	verifier(E.climat_compose("savane").is_empty(), "en savane, l'hiver ne fait que tempérer la chaleur")
	var t_neige := _moment(E, saison * 2 + 1.0, "neige")
	verifier(t_neige > 0 and E.saison()["id"] == "hiver", "il neige en hiver")
	verifier(int(E.climat_compose("plaine").get("froid", 0)) == 2, "sous la neige, le froid double (2)")
	var feu: Dictionary = D.objets["feu_camp"]["abri"]
	# demande d'Axel (20/12) : près du feu, on doit pouvoir se réchauffer
	verifier(not E.climat_compose("plaine", feu).has("froid"), "près d'un feu, plus de froid en plaine sous la neige")
	verifier(not E.climat_compose("collines", feu).has("froid"), "aux collines, sous la neige, le feu suffit aussi")

	# ---- les icônes du haut disent leur effet réel (demande d'Axel, 22/12)
	var ciel: GDScript = load("res://scripts/effets_ciel.gd")
	E.biome_ici = "plaine"
	var dit: String = ciel.saison()
	verifier(dit.begins_with("Hiver\n") and "cueillir" in dit and "faim" in dit and "marches" in dit, "l'hiver dit ce qu'il fait (%s)" % dit.replace("\n", " / "))
	dit = ciel.temps(E.meteo("plaine"))
	verifier(dit.begins_with("Neige\n") and "feux" in dit and not "foudre" in dit, "la neige aussi (%s)" % dit.replace("\n", " / "))
	verifier(ciel.temps(D.meteo["temps"]["nuageux"]).ends_with(D.effets_du_ciel["rien"]), "les nuages : simple information")
	verifier(ciel.part_a_cueillir("ete") > ciel.part_a_cueillir("hiver"), "plus à cueillir l'été que l'hiver")
	var transi: Dictionary = E.membre(h.membre_id)
	E.climat_membres[int(transi["id"])] = {"froid": 3}
	verifier("santé" in ciel.ressenti(transi, "froid"), "grand froid : la santé qui baisse est dite")
	E.climat_membres[int(transi["id"])] = {"froid": 1}
	verifier(not "santé" in ciel.ressenti(transi, "froid"), "froid léger : seulement la faim")

	# ---- le feu posé sur la carte réchauffe, la neige ralentit
	var p: Vector2 = h.position
	var sans_feu: int = int(k.climat_a(p).get("froid", 0))
	var f: Node = k.placer_objet("feu_camp", p + Vector2(10, 0))
	verifier(int(k.climat_a(p).get("froid", 0)) == maxi(0, sans_feu - 3), "sur la carte, le feu de camp réchauffe (%d -> %d)" % [sans_feu, int(k.climat_a(p).get("froid", 0))])
	var vie0: float = f.vie
	f._process(1.0)
	verifier(vie0 - f.vie > 1.0, "la neige use le feu plus vite (%.2f s perdues en 1 s)" % (vie0 - f.vie))
	k.retirer_objet(f)
	verifier(k.allure_du_temps("plaine") < 0.8, "la neige ralentit la marche (×%.2f)" % k.allure_du_temps("plaine"))
	E.temps_jeu = t_clair
	verifier(is_equal_approx(k.allure_du_temps("plaine"), 1.0), "l'été, par beau temps, on marche à pleine vitesse")

	# ---- le grand froid blesse, un vêtement chaud protège
	E.temps_jeu = t_neige
	var m: Dictionary = E.membre(h.membre_id)
	E.climat_membres[int(m["id"])] = {"froid": 3}
	m["besoins"]["sante"] = 50.0
	E._degats_climat(m, 10.0)
	verifier(m["besoins"]["sante"] < 50.0, "grand froid sans protection : la santé baisse (%.0f)" % m["besoins"]["sante"])
	E.ajouter({"vetement_chaud": 1})
	m["besoins"]["sante"] = 50.0
	E._degats_climat(m, 10.0)
	E.climat_membres[int(m["id"])] = {"froid": 3}
	verifier(E.exposition(m, "froid") < 3, "vêtu chaud, le froid ressenti baisse")
	E.retirer({"vetement_chaud": 1})

	# ---- fruits seulement à leur saison, et la plante le montre
	var pommier: Node = k.placer_objet("pommier_1", p + Vector2(-40, 0))
	E.temps_jeu = t_clair
	pommier.maj_saison()
	verifier(pommier.est_interactif() and pommier.sprite.animation == "boucle", "l'été, le pommier porte ses pommes")
	E.temps_jeu = t_hiver
	pommier.maj_saison()
	verifier(not pommier.est_interactif() and pommier.sprite.animation == "cueilli", "l'hiver, le pommier est dépouillé")
	k.retirer_objet(pommier)

	# ---- demande d'Axel (19/12) : hors saison, les champignons ne sont pas là du tout
	var cepe: Node = k.placer_objet("cepe_1", p + Vector2(-40, 20))
	E.temps_jeu = t_clair
	cepe.maj_saison()
	verifier(not cepe.visible and k.objet_sous(cepe.position - Vector2(0, 4)) != cepe, "l'été, pas de cèpe : on ne le voit pas")
	E.temps_jeu = t_clair + float(E._tribu()["duree_jour_s"]) * float(D.saisons["duree_jours"])
	cepe.maj_saison()
	verifier(cepe.visible and cepe.est_interactif(), "à l'automne, le cèpe sort et se cueille")
	cepe._epuiser()
	verifier(not cepe.visible and not cepe.est_interactif(), "cueilli, le cèpe disparaît (pas de tas qu'on ne peut pas prendre)")
	# il reviendra ailleurs, mais pas en hiver (demande d'Axel, 23/12 : scripts/repousse.gd)
	var origine: String = k.repousse.fiches.keys()[-1]
	var fiche: Dictionary = k.repousse.fiches[origine]
	E.temps_jeu = t_hiver
	for i in 20:
		k.repousse._essayer(origine, fiche)
	verifier(fiche["id"] == "cepe_1" and float(fiche["du"]) >= 0.0, "sa repousse tombe en hiver : il attend sa saison pour reparaître")
	var engrain: Node = k.placer_objet("engrain_sauvage_1", p + Vector2(-60, 20))
	E.temps_jeu = t_clair
	engrain.maj_saison()
	verifier(engrain.visible and engrain.est_interactif(), "l'été, l'engrain sauvage porte ses épis")
	E.temps_jeu = t_hiver
	engrain.maj_saison()
	verifier(not engrain.visible, "l'hiver, l'engrain sauvage n'est plus là")
	k.retirer_objet(engrain)

	# ---- cuisine : savoirs datés dans l'ordre réel
	var ans := func(id: String) -> int: return int(D.technologies_par_id[id]["il_y_a_ans"])
	verifier(ans.call("mouture") > ans.call("poterie") and ans.call("poterie") > ans.call("cuisine_pot") \
		and ans.call("cuisine_pot") > ans.call("galette"), "moudre (32 000) avant le pot (20 000), la cuisine au pot (16 000) puis la galette (14 400)")
	for r in D.recettes:
		if r["id"] in ["tailler_meule", "moudre_farine", "cuire_galette", "cuire_bouillie", "cuire_soupe"]:
			verifier(r.get("requiert", {}).has("technologie"), "« %s » dépend d'un savoir" % r["nom"])
	var recette := func(id: String) -> Dictionary:
		for r in D.recettes:
			if r["id"] == id:
				return r
		return {}
	# sans le savoir, la peau ne répond pas
	E.temps_jeu = t_clair
	E.ajouter({"engrain_sauvage": 2, "pierre": 2})
	verifier(_partie.recette_exacte({"engrain_sauvage": 2}).is_empty(), "sans savoir moudre, deux grains ne font rien")
	for id in ["taille_silex", "maitrise_feu", "lit_feuilles", "mouture", "galette", "vannerie", "poterie", "cuisine_pot"]:
		T.etats[id]["etat"] = "maitrisee"
	verifier(_partie.recette_exacte({"engrain_sauvage": 2}).get("id", "") == "moudre_farine", "deux grains d'engrain posés sur la peau : farine (famille des céréales)")
	verifier(_partie.verifier_recette(recette.call("moudre_farine"))["ok"] == false, "sans meule, pas de farine")
	var res: Dictionary = _partie.combiner({"pierre": 2}, true)
	verifier(res.get("resultat", "") == "reussi" and E.quantite("meule") == 1, "deux pierres : une meule")
	res = _partie.combiner({"engrain_sauvage": 2}, true)
	verifier(res.get("resultat", "") == "reussi" and E.quantite("farine") == 1 and E.quantite("meule") == 1, "la meule écrase le grain et ne s'use pas")
	verifier(not _partie.verifier_recette(recette.call("cuire_galette"))["ok"], "loin du feu, pas de galette")
	var feu2: Node = k.placer_objet("feu_camp", h.position + Vector2(8, 0))
	res = _partie.combiner({"farine": 1}, true)
	verifier(res.get("resultat", "") == "reussi" and E.quantite("galette") == 1, "près du feu : une galette")
	E.ajouter({"carotte_sauvage": 2, "ortie": 1})
	verifier(not _partie.verifier_recette(recette.call("cuire_soupe"))["ok"], "sans pot, pas de soupe")
	E.ajouter({"pot": 1})
	res = _partie.combiner({"carotte_sauvage": 2, "ortie": 1}, true)
	verifier(res.get("resultat", "") == "reussi" and E.quantite("soupe") == 2 and E.quantite("pot") == 1, "au pot : deux soupes, le pot reste")
	var nourrit := func(id: String) -> int: return int(D.ressources[id]["aliment"]["nourriture"])
	verifier(nourrit.call("galette") > 2 * nourrit.call("engrain_sauvage"), "une galette nourrit plus que les deux grains crus")
	k.retirer_objet(feu2)

	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
	return true
