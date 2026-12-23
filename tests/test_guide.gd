extends SceneTree
## Guide du début de partie, « la Main des Anciens » (data/tutoriel.json, scripts/guide.gd ; demande
## d'Axel du 20/12 : un tuto qui guide pas à pas dans les premières technologies, avec des objectifs
## et un guide). Vérifie :
##  - les données : chaque étape a ses mots, une icône qui existe, une condition connue, des
##    évènements qui existent (émis par une recette, un objet ou un savoir) ;
##  - le déroulé d'une partie : chaque étape s'ouvre, montre une flèche (objet de la carte qui
##    convient, ou bouton de l'interface) et cède la place à la suivante quand elle est faite ;
##  - un joueur en avance saute les étapes déjà faites ; l'avancement est gardé dans la sauvegarde ;
##  - un rappel (soif) s'ouvre une seule fois et se ferme quand le besoin est comblé ;
##  - éteint dans les Réglages, le guide ne montre rien.
## Usage : godot --headless --path . -s tests/test_guide.gd

var echecs := 0
var D: Node
var E: Node
var T: Node
var p: Node
var g
var G: GDScript
var n := 0
const CONDITIONS := ["deplacement", "possede", "evenement", "savoir", "membres", "besoin", "lu", "nuit", "toutes",
	"vivres_sous", "vivres_des", "eau_au_camp", "etat_tribu_sous", "jamais", "une_de", "feu_proche", "sans_feu"]


func verifier(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "ÉCHEC ") + msg)
	if not cond:
		echecs += 1


func _initialize() -> void:
	D = root.get_node("Donnees")
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	G = load("res://scripts/guide.gd")
	await process_frame
	_donnees()
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_guide.json"
	E.effacer_sauvegarde()
	E.regler_option("guide", true)
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)


func _evenements_connus() -> Dictionary:
	var ev := {}
	for r in D.recettes:
		if r.has("evenement"):
			ev[str(r["evenement"])] = true
	for id in D.objets:
		var d: Dictionary = D.objets[id]
		for k in ["evenement", "evenement_accueil"]:
			if d.has(k):
				ev[str(d[k])] = true
		var cp = d.get("camp", {})
		if cp is Dictionary:
			for tr in cp.get("transformations", []):
				if tr.has("evenement"):
					ev[str(tr["evenement"])] = true
	for t in D.technologies:
		var e = t.get("eclairee_par", "")
		for x in (e if e is Array else [e]):
			ev[str(x)] = true
	for x in ["nuit_tombee", "aube_levee", "rencontre", "feu_tribu_allume"]:
		ev[x] = true   # émis par le code (cycle du jour, recrue, feu de la tribu)
	return ev


func _donnees() -> void:
	var conf: Dictionary = D.tutoriel.get("guide", {})
	verifier(not conf.is_empty(), "data/tutoriel.json a un guide")
	for k in ["icone", "fleche", "coche"]:
		verifier(D.texture(str(conf.get(k, ""))) != null, "dessin du guide : %s" % conf.get(k, ""))
	var evs := _evenements_connus()
	var ids := {}
	for e in G.etapes() + G.rappels():
		var id := str(e.get("id", ""))
		verifier(id != "" and not ids.has(id), "étape %s : identifiant unique" % id)
		ids[id] = true
		verifier(str(e.get("objectif", "")).length() > 0 and str(e.get("objectif", "")).length() <= 32,
			"étape %s : objectif court (« %s »)" % [id, e.get("objectif", "")])
		verifier(G.paroles(e).length() > 0 and str(e.get("explication", "")).length() <= 180,
			"étape %s : le guide parle, en peu de mots (%d signes)" % [id, str(e.get("explication", "")).length()])
		verifier(D.texture(str(e.get("icone", ""))) != null, "étape %s : icône %s" % [id, e.get("icone", "")])
		for cle in ["condition", "quand", "fin", "urgent"]:
			if not e.has(cle):
				continue
			var c: Dictionary = e[cle]
			var connue := false
			for k in CONDITIONS:
				connue = connue or c.has(k)
			verifier(connue, "étape %s : condition « %s » connue" % [id, cle])
			if c.has("evenement"):
				verifier(evs.has(str(c["evenement"])), "étape %s : l'évènement %s existe" % [id, c["evenement"]])
			if c.has("savoir"):
				verifier(D.technologies_par_id.has(str(c["savoir"])), "étape %s : le savoir %s existe" % [id, c["savoir"]])
			if c.has("possede"):
				for r in c["possede"]:
					verifier(D.ressources.has(str(r)), "étape %s : la ressource %s existe" % [id, r])
	verifier(G.etapes().size() >= 8, "le guide mène pas à pas jusqu'au campement (%d étapes)" % G.etapes().size())


func _id() -> String:
	return str(g.courant().get("id", ""))


func _cible_texte() -> String:
	var c: Dictionary = g.cible_actuelle()
	if c.has("objet"):
		return "objet " + str(c["objet"].def.get("id", ""))
	if c.has("ui"):
		return "bouton " + str(c["ui"])
	if c.has("pos"):
		return "lieu %s" % c["pos"]
	return "rien"


func _avancer() -> void:
	g._avancer(true)


## L'étape en cours est « id » et sa flèche montre ce qu'il faut (préfixe : « objet », « bouton »…).
func _etape(id: String, cible_attendue: String) -> void:
	_avancer()
	verifier(_id() == id, "étape « %s » (en cours : %s)" % [id, _id()])
	var c := _cible_texte()
	verifier(c.begins_with(cible_attendue), "  « %s » : la flèche montre %s (attendu %s)" % [id, c, cible_attendue])


func _process(_delta: float) -> bool:
	n += 1
	if n == 3:
		p.nouvelle_partie(2)
		return false
	if n < 12:
		return false
	p.hud.fermer_panneau()
	g = p.hud.guide
	verifier(g != null, "le HUD porte le guide")
	for m in E.membres:
		for b in D.besoins:
			m["besoins"][b["id"]] = 100.0
	_deroule()
	# critique du 23/12 : à l'âge du bronze, le guide ne réclame plus un savoir de la préhistoire
	var T = root.get_node("Technologies")
	var avant_feu: String = T.etat("maitrise_feu")
	var avant_bronze: String = T.etat("bronze")
	T.etats["maitrise_feu"]["etat"] = "eclairee"
	T.etats["bronze"]["etat"] = "maitrisee"
	verifier(g.remplie({"savoir": "maitrise_feu", "etat": "maitrisee"}), "à l'âge du bronze, le guide ne réclame plus la maîtrise du feu")
	T.etats["bronze"]["etat"] = "cachee"
	verifier(not g.remplie({"savoir": "maitrise_feu", "etat": "maitrisee"}), "à la préhistoire, il la réclame tant qu'elle n'est pas apprise")
	T.etats["maitrise_feu"]["etat"] = avant_feu
	T.etats["bronze"]["etat"] = avant_bronze
	E.effacer_sauvegarde()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(0 if echecs == 0 else 1)
	return true


func _deroule() -> void:
	verifier(g.partie == p, "le guide suit la partie")
	_etape("bienvenue", "rien")
	verifier(g._parle > 0.0, "à la première étape, le guide parle")
	g._parcouru = 200.0
	_etape("silex", "objet")
	var c: Dictionary = g.cible_actuelle()
	verifier(c.has("objet") and c["objet"].def.get("ressource", {}).has("silex"), "  la flèche montre un objet qui donne du silex")
	E.ajouter({"silex": 3})
	T.points = 0
	E.signaler("silex_ramasse")
	verifier(T.points >= 1, "le premier silex rapporte un point de savoir")
	_etape("idee", "bouton arbre")
	verifier(g.avancement({"possede": {"silex": 3}}) == [3, 3], "avancement d'une collecte : 3/3")
	verifier(T.commencer("taille_silex"), "le point dépensé : la taille du silex est maîtrisée")
	_etape("eclats", "bouton fabriquer")
	verifier(g._carte.mouse_filter == Control.MOUSE_FILTER_IGNORE, "la carte du guide laisse passer le doigt (on marche à travers)")
	E.retirer({"silex": E.quantite("silex")})
	_etape("eclats", "objet")
	E.signaler("eclat_taille")
	_etape("biface", "objet")
	E.ajouter({"silex": 2, "pierre": 1})
	_etape("biface", "bouton fabriquer")
	E.signaler("biface_taille")
	_etape("kit", "objet")      # l'amadou de la souche
	# l'allume-feu préparé avant le kit : le guide demande toujours le kit (critique du 22/12)
	E.signaler("allume_feu_prepare")
	_etape("kit", "objet")
	E.evenements_vus.erase("allume_feu_prepare")
	E.signaler("kit_allumage_monte")
	E.ajouter({"kit_allumage": 1})
	_etape("allume_feu", "objet")
	E.signaler("allume_feu_prepare")
	_etape("feu", "objet")      # du bois
	E.ajouter({"bois": 3, "allume_feu": 1})
	_etape("feu", "bouton fabriquer")
	E.signaler("feu_allume")
	_etape("maitrise_feu", "bouton arbre")
	verifier(T.commencer("maitrise_feu"), "la maîtrise du feu s'apprend avec les points du premier feu")
	_etape("rencontre", "objet etranger")
	E.ajouter_membre(20.0)
	_etape("feu_tribu", "")
	E.signaler("feu_tribu_allume")
	_etape("tribu_faim", "")   # fixée à son feu sans vivres : le guide appelle d'abord à la nourrir
	E.gestion_tribu = false    # le reste se vérifie seul, avec la soif et la faim à soi
	_etape("abri", "bouton arbre")
	E.signaler("abri_branches_construit")
	_etape("repas", "")

	# sauvegarde : l'avancement du guide la suit
	var d: Dictionary = E.vers_dict()
	verifier(int(d.get("guide", {}).get("etape", -1)) == g.etape(), "l'étape du guide est gardée dans la sauvegarde")
	E.guide = {}
	E.depuis_dict(d)
	verifier(_id() == "repas", "après chargement, le guide reprend à la même étape")

	# rappel de soif : une seule fois, fermé quand on a bu
	var m: Dictionary = E.membre(p.humain.membre_id)
	m["besoins"]["eau"] = 20.0
	_avancer()
	verifier(_id() == "soif", "la soif ouvre un rappel (en cours : %s)" % _id())
	verifier(_cible_texte().begins_with("lieu") or _cible_texte() == "rien", "  la flèche montre l'eau : %s" % _cible_texte())
	m["besoins"]["eau"] = 95.0
	_avancer()
	verifier(_id() == "repas", "après avoir bu, le guide revient à l'objectif")
	m["besoins"]["eau"] = 35.0
	_avancer()
	verifier(_id() == "repas", "le rappel de soif ne revient pas une deuxième fois")
	m["besoins"]["eau"] = 20.0
	_avancer()
	verifier(_id() == "soif", "sauf quand la réserve est presque vide")
	m["besoins"]["eau"] = 95.0
	_avancer()
	m["besoins"]["eau"] = 100.0

	# après le feu : la suite jusqu'au bronze (cordes, vannerie, argile, poterie, cuivre, étain)
	E.signaler("repas_cuisine")
	T.points = 0
	_etape("cordes", "rien")    # pas encore de point : on découvre d'abord
	T.points = 20
	_etape("cordes", "bouton arbre")
	T.commencer("cordes_fibres")
	_etape("vannerie", "bouton arbre")
	T.commencer("vannerie")
	_etape("argile", "")
	E.signaler("argile_ramassee")
	_etape("poterie", "bouton arbre")
	T.commencer("poterie")
	_etape("pot", "")
	E.signaler("pot_cuit")
	_etape("malachite", "")
	E.ajouter({"malachite": 1})
	E.signaler("extrait_malachite")
	_etape("fonte_cuivre", "bouton arbre")
	T.commencer("fonte_cuivre")
	_etape("four", "")
	E.signaler("cuivre_fondu")
	_etape("batee", "bouton fabriquer")
	E.ajouter({"batee": 1})
	_etape("etain", "")
	E.signaler("extrait_cassiterite")
	T.points = 1
	_etape("bronze", "rien")
	verifier(g.avancement(g.courant()["condition"]) == [1, T.prix("bronze")], "avancement : les points réunis sur le prix du bronze (%s)" % [g.avancement(g.courant()["condition"])])
	T.points = 20
	_etape("bronze", "bouton arbre")
	T.commencer("bronze")
	_etape("alliage", "")
	E.signaler("bronze_allie")
	_etape("suite", "rien")
	g._depuis_annonce = 100.0
	_avancer()
	verifier(E.guide.get("fini", false), "après la dernière parole, le guide se tait")

	# joueur en avance : une partie neuve où le savoir est déjà commencé saute les premières étapes
	g.demarrer()
	verifier(_id() != "bienvenue" and _id() != "silex" and _id() != "idee", "un joueur en avance saute ce qu'il a déjà fait (en cours : %s)" % _id())

	# croix de la carte : le guide s'arrête, la petite main le reprend à la même étape
	p.hud.fermer_panneau()
	g._process(0.1)
	verifier(g._arreter.visible, "la carte porte une croix pour arrêter le guide")
	var avant_arret: String = _id()
	g.arreter()
	g._process(0.1)
	verifier(not g._carte.visible and g._relancer.visible, "guide arrêté : la carte disparaît, la petite main reste pour le reprendre")
	g.relancer()
	g._process(0.1)
	verifier(g._carte.visible and not g._relancer.visible and _id() == avant_arret, "repris : même étape (%s)" % _id())

	# éteint dans les Réglages : rien à l'écran
	E.regler_option("guide", false)
	g._process(0.1)
	verifier(not g._carte.visible and not g._fleche.visible, "guide éteint : ni carte ni flèche")
	E.regler_option("guide", true)
	p.hud.fermer_panneau()
	g._process(0.1)
	verifier(g._carte.visible, "guide rallumé : la carte revient")
