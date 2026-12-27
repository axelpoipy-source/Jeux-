extends SceneTree
## Passage à l'âge du bronze sur la carte vue de dessus (CLAUDE.md §1, pont en trois étapes) :
## poterie -> filon de cuivre et fonte du cuivre -> étain trouvé loin du départ -> bronze allié au
## four de fondeur, hache coulée -> bronze maîtrisé : l'Antiquité est atteinte, célébrée, et toute
## l'interface prend l'habillage métal et tissu.
## Usage : godot --headless --path . -s tests/test_bronze.gd

var _partie: Node
var _n := 0
var _ok := true
var _vus := {}
var _M = null       # scripts/minage.gd, chargé après les autoloads


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_bronze_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 3000:
		print("ÉCHOUÉ (délai)")
		quit(1)
		return true
	var etat = root.get_node("Etat")
	var donnees = root.get_node("Donnees")
	var tech = root.get_node("Technologies")
	if _n == 3:
		etat.evenement.connect(func(id): _vus[id] = true)
		_partie.nouvelle_partie(7)
	if _n != 8:
		return false
	_partie.hud.fermer_panneau()
	_M = load("res://scripts/minage.gd")
	var k: Node = _partie.monde
	var h: Node2D = _partie.humain
	var depart: Vector2 = h.position
	var gen = load("res://scripts/generateur_carte.gd").new(7)

	# --- l'étain : des graviers de torrent au pied des montagnes, loin du départ (demande d'Axel
	# du 20/12 : on prospecte les rivières de montagne)
	var g_etain: Dictionary = {}
	for g in donnees.carte["rencontres"]["groupes"]:
		if g["id"] == "filon_etain":
			g_etain = g
	verifier(not g_etain.is_empty() and g_etain.has("sur_riviere"), "la carte prévoit de l'étain dans les torrents")
	var elus := []
	for my in range(-40, 41):
		for mx in range(-40, 41):
			if gen.morceau_elu(g_etain, mx, my):
				elus.append(Vector2i(mx, my))
	print("%d morceaux à torrent stannifère sur 81 x 81" % elus.size())
	verifier(elus.size() >= 4, "plusieurs torrents à étain dans le monde (%d)" % elus.size())
	elus.sort_custom(func(a, b): return Vector2(a).length() < Vector2(b).length())
	var bancs := []
	for m in elus:
		for o in gen.morceau(m.x, m.y)["objets"]:
			if o["id"] == "graviers_etain":
				bancs.append(o["pos"])
		if not bancs.is_empty():
			break
	var etain_pos: Vector2 = bancs[0] if not bancs.is_empty() else Vector2(INF, INF)
	print("graviers à étain à %.0f px du départ (%d bancs)" % [etain_pos.distance_to(depart), bancs.size()])
	verifier(bancs.size() >= 3, "plusieurs bancs de graviers le long du torrent")
	verifier(etain_pos.x != INF and etain_pos.distance_to(depart) > 6 * 384 * 0.9, "l'étain est loin du départ")
	if etain_pos.x == INF:
		quit(1)
		return true
	var au_bord := true
	for b in bancs:
		var i := roundi(b.x / 16.0 - 0.5)
		var j := roundi(b.y / 16.0 - 0.5)
		var pres := false
		for dj in range(-1, 2):
			for di in range(-1, 2):
				if gen.sommet_brut(i + di, j + dj)[2] == "riviere":
					pres = true
		au_bord = au_bord and pres and gen.sommet_brut(i, j)[2] == "" and gen.altitude(i, j) >= 0.27
	verifier(au_bord, "les bancs sont sur la berge d'un torrent, en haute colline")
	k.suivre(etain_pos, true)
	var fe: Node = k.objet_id_proche("graviers_etain", etain_pos, 4.0)
	verifier(fe != null and fe.gisement.get("minerai", "") == "cassiterite", "le gravier cache de la cassitérite")
	tech.etats["poterie"]["etat"] = "maitrisee"
	verifier(_M.minerai(fe) == "" and not fe.verifier()["ok"], "tant que le cuivre n'est pas fondu, ce n'est que du gravier")
	verifier(fe.outil_manquant() == "", "et rien n'invite à le laver")
	etat.ajouter({"pic_pierre": 1})
	etat.equiper("pic_pierre")
	etat.oublier_astuces()
	tech.maitriser("fonte_cuivre")
	verifier(etat.astuces_vues.has("etain_rivieres"), "le cuivre fondu, une astuce dit d'aller laver les graviers des torrents")
	verifier(_M.minerai(fe) == "cassiterite", "le cuivre fondu, on reconnaît l'étain dans le gravier")
	var refus: Dictionary = fe.verifier()
	verifier(not refus["ok"] and "batée" in refus["raison"], "un pic ne sert à rien : il faut une batée (%s)" % refus["raison"])
	verifier(fe.outil_manquant() == "batee", "l'icône de la batée s'affiche sur le gravier")
	etat.ajouter({"bois": 2, "eclat": 2})
	etat.verifier_intuitions()
	verifier(etat.recette_connue("creuser_batee"), "l'idée de la batée vient d'elle-même")
	var rb: Dictionary = _partie.combiner({"bois": 2, "eclat": 2}, true)
	verifier(rb.get("resultat", "") == "reussi" and etat.quantite("batee") == 1, "on creuse une batée")
	etat.equiper("batee")
	verifier(fe.verifier()["ok"], "batée en main, on peut laver le gravier")
	verifier(load("res://scripts/heros_carte.gd").anim_geste(fe.def) == "laver", "on lave accroupi au bord de l'eau")
	fe.gisement["teneur"] = 0.3         # le plus pauvre : le premier lavage ne donnait rien, sans un mot
	fe.agir(etat.membres[0]["id"])
	verifier(etat.quantite("cassiterite") == 1, "le premier lavage donne toujours de l'étain")
	var garde: Dictionary = JSON.parse_string(JSON.stringify(fe.vers_dict()))
	var reste := float(fe.minage_reste["cassiterite"])
	fe.minage_reste = {}
	fe.depuis_dict(garde)
	verifier(is_equal_approx(float(fe.minage_reste.get("cassiterite", 0.0)), reste) and reste < 0.0, "avancé sur les suivants, et gardé quand on s'éloigne (%.1f)" % reste)
	for i in 2:
		fe.agir(etat.membres[0]["id"])
	verifier(etat.quantite("cassiterite") > 0, "on lave de la cassitérite (%d)" % etat.quantite("cassiterite"))
	verifier(tech.idee("bronze"), "la cassitérite éclaire le bronze")
	for i in 5:
		if not fe.epuise:
			fe.agir(etat.membres[0]["id"])
	verifier(fe.epuise and fe.repousse_restante > 0.0, "le banc lavé se reformera après les crues")
	fe._process(fe.repousse_restante + 1.0)
	verifier(not fe.epuise and fe.sprite.animation.begins_with("cassiterite"), "les crues ont rapporté du gravier stannifère")

	# --- on ne brûle pas les étapes : le bronze attend son parent, la fonte du cuivre
	etat.ajouter({"cuivre": 4, "cassiterite": 2, "bois": 20, "charbon_bois": 6, "argile": 5, "malachite": 2, "cordelette": 2})
	verifier(tech.epoque("bronze") == tech.epoque("fonte_cuivre") + 1, "le bronze ouvre l'âge du bronze, après le Néolithique")
	tech.etats["fonte_cuivre"]["etat"] = "eclairee"
	var r: Dictionary = tech.peut_apprendre("bronze")
	verifier(not r["ok"] and r["raison"].begins_with("Il faut d'abord"), "bronze sans la fonte du cuivre : il faut d'abord la maîtriser (%s)" % r["raison"])
	tech.etats["fonte_cuivre"]["etat"] = "maitrisee"
	for t in donnees.technologies:
		if tech.epoque(t["id"]) < tech.epoque("bronze"):
			tech.etats[t["id"]]["etat"] = "maitrisee"
	tech.points = 99
	var rf: Dictionary = tech.peut_apprendre("bronze")
	verifier(not rf["ok"] and tech.geste_manquant("bronze") == "cuivre_fondu", "étain trouvé mais pas de cuivre fondu au four : le bronze attend (%s)" % rf["raison"])
	etat.signaler("cuivre_fondu")
	tech.points = 0
	verifier(not tech.peut_apprendre("bronze")["ok"], "sans points de savoir, le bronze attend (%s)" % tech.peut_apprendre("bronze")["raison"])
	tech.points = tech.prix("bronze")
	verifier(tech.commencer("bronze") and tech.points == 0, "le bronze s'apprend avec %d points de savoir" % tech.prix("bronze"))

	# --- le four de fondeur : l'alliage passe avant la fonte, et seulement quand on sait
	var four_def: Dictionary = donnees.objets["four_fondeur"]
	var four: Node = load("res://scripts/objet_carte.gd").new()
	four.configurer(four_def, "", depart + Vector2(40, 0), k)
	k.add_child(four)
	var avant: int = etat.quantite("cuivre")
	four.agir(etat.membres[0]["id"])
	verifier(etat.quantite("bronze") == 1 and etat.quantite("cuivre") == avant - 2, "le four allie cuivre et étain en bronze")
	verifier(_vus.has("bronze_allie"), "l'alliage compte pour l'apprentissage")

	# --- le métal demande du charbon de bois (rapport des vrais usages, 27/12), qui se cuit au même four
	var sac: Dictionary = etat.inventaire.duplicate()
	etat.inventaire.merge({"cuivre": 0, "cassiterite": 0, "malachite": 2, "charbon_bois": 0, "bois": 12, "sable": 0}, true)
	var c0: int = etat.quantite("cuivre")
	four.agir(etat.membres[0]["id"])
	verifier(etat.quantite("cuivre") == c0 and etat.quantite("charbon_bois") == 3 and etat.quantite("bois") == 8, "sans charbon, le four cuit d'abord le bois à l'étouffée")
	four.agir(etat.membres[0]["id"])
	verifier(etat.quantite("cuivre") > c0, "avec du charbon, la pierre verte coule en cuivre")
	etat.inventaire.merge({"charbon_bois": 8, "malachite": 0, "cuivre": 0}, true)
	verifier(not four.verifier(false)["ok"] and four.verifier(true)["ok"], "huit charbons d'avance : les villageois s'arrêtent, le joueur peut continuer")
	etat.inventaire = sac

	# --- on coule une hache dans un moule d'argile
	var res: Dictionary = _partie.combiner({"bronze": 1, "argile": 1, "bois": 1}, true)
	verifier(res.get("resultat", "") == "lieu" and etat.quantite("hache_bronze") == 0, "à l'atelier, pas de coulée : « %s »" % res.get("raison", ""))
	verifier(four.est_poste() and _couler(four, "couler_hache_bronze") and etat.quantite("hache_bronze") == 1, "couler une hache de bronze")

	# --- maîtrise : passage d'âge, célébration, habillage
	verifier(tech.etat("bronze") == "maitrisee", "le bronze est maîtrisé")
	verifier(tech.age_atteint("antiquite") and tech.age_courant() == "antiquite", "l'Antiquité est atteinte")
	verifier(_vus.has("age_atteint_antiquite"), "le passage d'âge est signalé")
	verifier(_partie.hud._bandeau_age != null and is_instance_valid(_partie.hud._bandeau_age), "un bandeau célèbre l'âge du bronze")
	verifier(_partie.hud._habillage().get("fenetre_panneau", "") == "ui/antiquite/fenetre_laine.png",
		"les fenêtres de cuir deviennent de la laine")
	verifier(donnees.habillage_textures.get("ui/sac_panneau.png", "") == "ui/antiquite/sac_laine.png",
		"le sac devient un sac de laine")
	verifier(donnees.texture("ui/atelier_peau_bete.png") == donnees.texture("ui/antiquite/atelier_table.png"),
		"l'atelier se pose sur une toile de lin froissée")
	verifier(_partie.hud._habillage().get("atelier_case", "") == "ui/antiquite/atelier_ecuelle.png",
		"le stock de l'atelier est dans des corbeilles, plus dans des cases carrées")
	verifier(_partie.hud._habillage().get("arbre_medaillon", "") == "ui/antiquite/medaillon_bronze.png",
		"l'arbre des savoirs prend ses médaillons de bronze")
	# --- outils de bronze
	verifier(_couler(four, "couler_pic_bronze") or etat.quantite("bronze") < 2, "le pic de bronze se coule une fois le bronze maîtrisé")
	etat.ajouter({"pic_bronze": 1})
	etat.equiper("pic_bronze")
	verifier(_M.outil().get("ressource", "") == "pic_bronze", "le pic de bronze est le meilleur outil de mineur")
	etat.equiper("hache_bronze")
	verifier(etat.effet_outils("abattre")["duree"] <= 0.25, "la hache de bronze abat plus vite que la hache polie")

	# --- une partie rechargée garde l'habillage ; une nouvelle partie revient au cuir
	_partie.nouvelle_partie(7)
	verifier(donnees.habillage_textures.is_empty(), "nouvelle partie : retour au cuir et à la peau")
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true


## Une recette choisie dans la fenêtre du bâtiment.
func _couler(poste: Node, id: String) -> bool:
	for t in poste.offres():
		if t.get("recette", "") == id:
			return poste.transformer(t)
	return false
