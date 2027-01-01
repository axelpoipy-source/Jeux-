extends Node
## État de la partie : graine, stock du camp, membres de la tribu et leurs besoins, temps de jeu,
## bus d'événements. Les règles (besoins, aliments, population) viennent toutes de Donnees.

signal evenement(id: String)
signal inventaire_change
signal sac_plein                   # on a voulu prendre quelque chose de trop lourd pour le sac
signal ressources_gagnees(gain: Dictionary)   # ce qui vient d'entrer dans le sac (déroulé du HUD)
signal besoins_change
signal message(texte: String)
signal refus(texte: String)        # une action du joueur est refusée : pourquoi, en quelques mots (Hud)
signal membre_arrive(id: int)
signal membre_mort(id: int, cause: String)
signal alerte(membre_id: int, texte: String)   # danger de mort : la phrase s'écrit au-dessus du membre (0 : celui qu'on joue)
signal astuce_debloquee(id: String)
signal recette_decouverte(id: String)
signal mort(fin: String)        # la tribu entière s'est éteinte
signal vivres_vieillis(dj: float)   # dj journées viennent de passer sur la nourriture (ballots : scripts/camp.gd)
signal aube                        # nouveau jour de la tribu fixée, juste avant le bilan (productions du camp)

## Fichier de sauvegarde : la carte vue de dessus a le sien (partie_carte.gd le change).
var FICHIER_SAUVEGARDE := "user://sauvegarde.json"
const VERSION_SAUVEGARDE := 2

## Règles de génération de la carte : à augmenter quand une règle déplace les biomes. Une partie
## sauvegardée garde la sienne (generation.json « depuis_version »), son monde ne bouge pas sous elle.
const VERSION_MONDE := 7
var version_neuve := VERSION_MONDE  # celle des parties qu'on commence ; un test lié au terrain d'un monde précis garde la sienne
var graine: int = 0
var version_monde := VERSION_MONDE  # règles de génération avec lesquelles ce monde est né
var temps_jeu: float = 0.0
var inventaire: Dictionary = {}    # le sac du meneur (limité en poids, data/inventaire.json « portage »)
var reserve: Dictionary = {}       # ce qui est rangé au camp, commun à toutes les zones de stockage
var garde_sac: Dictionary = {}     # l'âge des aliments du sac (scripts/conservation.gd)
var garde_reserve: Dictionary = {} # et de ceux de la réserve
var _vieilli_a := 0.0              # temps_jeu où l'usure des vivres a été comptée pour la dernière fois
var _pertes: Dictionary = {}       # ce qui s'est gâté et n'a pas encore été dit
var _annonce_perte := 0.0
var membres: Array = []           # {id, nom, naissance, variante, besoins{}}
var prochain_id := 1
var vivant := true
var en_cours := false
var _attente_naissance := 0.0
# gestion collective de la tribu, par jour
var gestion_tribu := false
var etat_tribu := 0.0
var dernier_deces: Dictionary = {}    # {id, nom, fin} du dernier mort, lu par l'annonce (hud.annoncer_deces)
var _alerte_attente := 0.0
var _alerte_grave := 0
var aubes_au_camp := 0               # nuits passées autour du feu de la tribu (« logement » « aubes_de_grace »)
var perte_du_jour := 0.0             # ce que le manque a déjà coûté à la tribu depuis l'aube
var eau_accessible := true          # tenu à jour par la partie (distance camp - eau)
var jour := 0
var biome_ici := ""                # biome sous la caméra, tenu à jour par la météo : le temps qu'il fait en dépend
var dernier_bilan: Dictionary = {}
var climat_membres: Dictionary = {}   # id de membre -> {chaleur: n, froid: n}, tenu à jour par la partie
var rechauffe_membres: Dictionary = {}   # id de membre -> {besoin, par_s, message} : un feu proche le réchauffe
var climat_camp: Dictionary = {}
## Ce que les bâtiments du camp apportent (tenu à jour par scripts/camp.gd) : places, protection,
## conserve (blocs des bâtiments qui gardent mieux), bonus_etat_jour, eau_potable. Vide tant qu'aucun camp n'est posé.
var camp_effets: Dictionary = {}
## La cité (data/cite.json, scripts/cite.gd) ; vide tant qu'elle n'est pas née.
var cite: Dictionary = {}
var _ressenti: Dictionary = {}        # "id:type" -> vrai tant que l'exposition dure
var _rng := RandomNumberGenerator.new()
# recettes de fabrication trouvées dans cette tentative (en combinant des ressources au sol)
var recettes_connues: Dictionary = {}
var ressources_connues: Dictionary = {}   # pages du livre des ressources : id -> déjà vue (scripts/repertoire.gd)
# événements déjà survenus dans cette tentative (pour les recettes pressenties, « decouverte »)
var evenements_vus: Dictionary = {}
var _intuition_attente := 0.0
# barre d'inventaire du bas : case (« case1 »…) -> id de ressource. Ce qu'elle montre reste compté
# dans le sac ; la case choisie est ce qu'on a en main.
var humeur_des_gens := 0.0         # ce que l'humeur de la tribu ajoute chaque jour à son état (scripts/ames.gd)
var equipement: Dictionary = {}
var case_main := "case1"
var tri_ramassage: Array = []           # ce que la main ramasse : ressources et chapitres ; vide, tout (scripts/tri_ramassage.gd)
# ce que le meneur porte sur lui : emplacement (data/inventaire.json « tenue ») -> id de ressource. Reste
# compté dans le sac, comme la barre.
var tenue: Dictionary = {}
# l'eau de sa gourde : {"gorgees": n, "vif": instant (temps_jeu) jusqu'où l'on marche d'un pas plus vif}
var gourde: Dictionary = {}
var meneur := 0                       # id du membre que le joueur dirige ici (partie.selectionner)
signal equipement_change
# guide du début de partie (scripts/guide.gd) : {"etape": n, "rappels": [id vus], "fini": bool}
var guide: Dictionary = {}
# jouer à plusieurs (scripts/ensemble.gd)
var invite := false                   # le monde affiché est celui de l'hôte : rien ne se décide ni ne se sauve ici
var joueurs: Dictionary = {}          # identité d'un joueur invité -> id du membre qu'il dirige
var diriges: Dictionary = {}          # membres dirigés par un joueur, sur un autre appareil ou ici
var sacs: Dictionary = {}             # membre dirigé par un invité -> {"inventaire", "equipement", "tenue", "case_main"} : chacun a le sien
var acteur := 0                       # hôte : le membre de l'invité dont on fait l'action en ce moment (0 : l'hôte)
# mode créatif (demande d'Axel, 23/12 ; data/creatif.json, scripts/creatif.gd)
var creatif := false                  # ressources sans fin, aucun danger, tout se pose
var monde_creatif: Dictionary = {}    # réglages du joueur : "epoque", "allure", et "heure", "saison", "temps" quand il les fige
signal pour_un_joueur(id: int, quoi: String, valeur)          # hôte : ce que l'action d'un invité doit lui montrer
signal pour_hote(nom: String, args: Array, muet: bool)        # invité : une action à faire dans le monde de l'hôte


## personne : le personnage composé par le joueur (scripts/apparence.gd), vide pour celui d'origine.
func nouvelle_partie(g: int, personne: Dictionary = {}) -> void:
	graine = g
	version_monde = version_neuve
	temps_jeu = 0.0
	inventaire.clear()
	reserve.clear()
	garde_sac = {}
	garde_reserve = {}
	_vieilli_a = 0.0
	_pertes = {}
	_annonce_perte = 0.0
	au_camp = false
	capacite_reserve = 0.0
	portee_stock = ""
	cite_sert = false
	membres.clear()
	prochain_id = 1
	_attente_naissance = 0.0
	gestion_tribu = false
	aubes_au_camp = 0
	etat_tribu = 0.0
	perte_du_jour = 0.0
	dernier_deces = {}
	_alerte_attente = 0.0
	_alerte_grave = 0
	jour = 0
	dernier_bilan = {}
	climat_membres.clear()
	rechauffe_membres.clear()
	climat_camp = {}
	camp_effets = {}
	humeur_des_gens = 0.0
	cite = {}
	_ressenti.clear()
	recettes_connues.clear()
	ressources_connues.clear()
	evenements_vus.clear()
	equipement.clear()
	tenue.clear()
	gourde = {}
	meneur = 0
	case_main = "case1"
	tri_ramassage.clear()
	guide = {}
	joueurs.clear()
	diriges.clear()
	sacs.clear()
	creatif = false
	monde_creatif = {}
	vivant = true
	en_cours = true
	ajouter_membre(-1)
	# le fondateur est le héros : la seule feuille qui a tous les gestes (data/population.json)
	if _pop().has("variante_fondateur"):
		membres[0]["variante"] = int(_pop()["variante_fondateur"])
	if not personne.is_empty():
		Apparence.donner(membres[0], personne)
	inventaire_change.emit()
	besoins_change.emit()


static func graine_neuve() -> int:
	# La graine est tirée de l'horloge puis enregistrée dans la sauvegarde : tout le reste en dérive.
	return abs(hash([Time.get_unix_time_from_system(), Time.get_ticks_usec()])) % 1000000000


func _pop() -> Dictionary:
	return Donnees.population


## age : -1 = adulte d'âge de départ (tiré par la graine), 0 = nouveau-né.
func ajouter_membre(age: float, variante := -1) -> int:
	var p := _pop()
	_rng.seed = hash([graine, "membre", prochain_id])
	if age < 0.0:
		age = _rng.randi_range(int(p["age_depart"][0]), int(p["age_depart"][1]))
	# jamais deux fois le même nom dans la tribu, tant qu'il en reste
	var pris: Array = membres.map(func(x): return str(x["nom"]))
	var noms: Array = p["noms"].filter(func(x): return not x in pris)
	if noms.is_empty():
		noms = p["noms"]
	var m := {
		"id": prochain_id,
		"nom": noms[_rng.randi_range(0, noms.size() - 1)],
		"naissance": temps_jeu - age * float(p["duree_annee_s"]),
		"variante": variante if variante >= 0 and variante < p["variantes"].size() else _rng.randi_range(0, p["variantes"].size() - 1),
		"besoins": {},
		"tache": "libre",          # tâche confiée au villageois (data/camp.json « taches »)
	}
	if gestion_tribu and not membres.is_empty():
		m["tache"] = str(p.get("tache_arrivee", "libre"))     # nouveau venu au camp : il se rend utile
	for b in Donnees.besoins:
		m["besoins"][b["id"]] = float(b["depart"])
	prochain_id += 1
	membres.append(m)
	membre_arrive.emit(m["id"])
	return m["id"]


func membre(id: int) -> Dictionary:
	for m in membres:
		if m["id"] == id:
			return m
	return {}


## « 1 an », « 25 ans ».
func age_en_clair(m: Dictionary) -> String:
	var a := int(age(m))
	return Langue.n(a, "%d an", "%d ans")


func age(m: Dictionary) -> float:
	return (temps_jeu - float(m["naissance"])) / float(_pop()["duree_annee_s"])


func est_adulte(m: Dictionary) -> bool:
	return age(m) >= float(_pop()["age_adulte"])


func moyenne_besoins() -> float:
	if gestion_tribu:
		return etat_tribu
	if membres.is_empty():
		return 0.0
	var s := 0.0
	var n := 0
	for m in membres:
		for b in Donnees.besoins:
			s += m["besoins"][b["id"]] / float(b["max"]) * 100.0
			n += 1
	return s / n


func _process(delta: float) -> void:
	if not en_cours or not vivant:
		return
	temps_jeu += delta
	if invite:
		return
	if creatif:
		_vivre_en_creatif()
		return
	_intuition_attente -= delta
	if _intuition_attente <= 0.0:
		_intuition_attente = 1.0
		verifier_intuitions()
	_journee()
	_garder_vivres()
	if gestion_tribu:
		_user_tribu(delta)
		# les besoins individuels suivent l'état de la tribu ; la mort vient du bilan quotidien
		for m in membres:
			for b in Donnees.besoins:
				m["besoins"][b["id"]] = etat_tribu / 100.0 * float(b["max"])
		_naissances(delta)
		besoins_change.emit()
		return
	for m in membres.duplicate():
		if _usure(m, delta) or _degats_climat(m, delta):
			continue
		_rechauffer(m, delta)
		var malade := _maladie(m, delta)
		var ronges := besoins_ronges(m)
		for b in Donnees.besoins:
			var id: String = b["id"]
			if float(b["baisse_par_s"]) < 0.0 and (ronges.has(id) or malade and id == "sante"):
				continue                     # affamé ou malade, on ne guérit pas
			var vitesse: float = float(b["baisse_par_s"]) * _acceleration_climat(m, id)
			if m.get("court", false):
				vitesse *= float(Donnees.personnage.get("course", {}).get("fatigue", {}).get(id, 1.0))
			m["besoins"][id] = clampf(m["besoins"][id] - vitesse * delta, 0.0, float(b["max"]))
	_naissances(delta)
	besoins_change.emit()


## Mode créatif : personne n'a faim ni ne meurt ; les jours passent sans rien coûter.
func _vivre_en_creatif() -> void:
	combler_besoins()
	var j := int(temps_jeu / float(_tribu()["duree_jour_s"]))
	if j != jour:
		jour = j
		if gestion_tribu:
			aube.emit()


func combler_besoins() -> void:
	etat_tribu = 100.0
	for m in membres:
		for b in Donnees.besoins:
			m["besoins"][b["id"]] = float(b["max"])


## Effets d'un besoin bas déclarés dans data/besoins.json : « evenement_alerte » (une fois sous le
## seuil d'alerte, réarmé au-dessus) et « a_zero » (à zéro, d'autres besoins s'usent chaque seconde,
## ex. la soif, la faim ou le manque de sommeil rongent la santé ; « message_a_zero » le dit en
## arrivant à zéro, « mort_a_zero » ou « mort » si la santé tombe à zéro à son tour).
## Renvoie vrai si le membre en est mort.
func _usure(m: Dictionary, delta: float) -> bool:
	var alertes: Dictionary = m.get("alertes", {})
	m["alertes"] = alertes
	for b in Donnees.besoins:
		var id: String = b["id"]
		if not m["besoins"].has(id):          # sauvegarde d'avant ce besoin
			m["besoins"][id] = float(b["depart"])
		var v: float = m["besoins"][id]
		if b.has("evenement_alerte"):
			var bas: bool = v <= float(b.get("seuil_alerte", 0))
			if bas and not alertes.get(id, false):
				if b.has("message_alerte"):
					dire(phrase_membre(b, "message_alerte", m))
				signaler(str(b["evenement_alerte"]))
			alertes[id] = bas
		var cle := "%d:zero:%s" % [int(m["id"]), id]
		if v > 0.0 or not b.has("a_zero"):
			_ressenti.erase(cle)
			continue
		if not _ressenti.get(cle, false):
			_ressenti[cle] = true
			if b.has("message_a_zero") and _rappel_permis(cle, b):
				alerter(int(m["id"]), phrase_membre(b, "message_a_zero", m))
		for cible in b["a_zero"]:
			var bc: Dictionary = Donnees.besoin(cible)
			if bc.is_empty():
				continue
			m["besoins"][cible] = clampf(float(m["besoins"].get(cible, 0.0)) + float(b["a_zero"][cible]) * delta, 0.0, float(bc["max"]))
			if m["besoins"][cible] <= 0.0:
				_mourir(m, str(b.get("cause_a_zero", id)), str(b.get("mort_a_zero", b.get("mort", Langue.t("est mort{e}")))))
				return true
	return false


## Besoins à zéro qui rongent la vie du membre en ce moment (ids de data/besoins.json) : l'écran
## les montre au-dessus de sa tête. Au feu de la tribu, ce sont les manques communs.
func manques(m: Dictionary) -> Array:
	if creatif:
		return []
	if gestion_tribu:
		return manques_tribu()
	return Donnees.besoins.filter(func(b): return b.has("a_zero") and float(m.get("besoins", {}).get(b["id"], 1.0)) <= 0.0) \
		.map(func(b): return b["id"])


# ------------------------------------------------------------------ viande crue (Axel, 27/12)
static func rend_malade(id: String) -> bool:
	return id in Donnees.alimentation.get("cru", {}).get("aliments", [])


static func est_malade(m: Dictionary) -> bool:
	return float(m.get("malade_s", 0.0)) > 0.0


## Le membre m vient d'avaler id : la viande crue le rend malade, une tisane le guérit.
func _apres_repas(m: Dictionary, id: String) -> void:
	var c: Dictionary = Donnees.alimentation.get("cru", {})
	if creatif or m.is_empty() or c.is_empty():
		return
	if id in c.get("remedes", []) and est_malade(m):
		m.erase("malade_s")
		dire(phrase_membre(c, "message_gueri", m))
	if not rend_malade(id):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, "cru", int(m["id"]), int(temps_jeu * 10.0)])
	if rng.randf() >= float(c.get("chance", 1.0)):
		return
	if gestion_tribu:
		var t: Dictionary = c.get("tribu", {})
		etat_tribu = maxf(minf(etat_tribu, float(t.get("plancher", 0))), etat_tribu - float(t.get("par_morceau", 0)))
	else:
		m["malade_s"] = float(c["duree_s"])
	alerter(int(m["id"]), phrase_membre(c, "message", m))
	signaler(str(c.get("evenement", "")))


## La maladie suit son cours : la santé baisse jusqu'au plancher. Vrai tant qu'elle dure.
func _maladie(m: Dictionary, delta: float) -> bool:
	if not est_malade(m):
		return false
	var c: Dictionary = Donnees.alimentation.get("cru", {})
	m["malade_s"] = float(m["malade_s"]) - delta
	if float(m["malade_s"]) <= 0.0:
		m.erase("malade_s")
	var s := float(m["besoins"].get("sante", 0.0))
	m["besoins"]["sante"] = maxf(minf(s, float(c.get("plancher", 0))), s - float(c.get("perte_par_s", 0)) * delta)
	return true


## Besoins qu'un manque ronge en ce moment (la santé) : ils ne remontent pas tant qu'il dure.
func besoins_ronges(m: Dictionary) -> Dictionary:
	var r := {}
	for id in manques(m):
		r.merge(Donnees.besoin(id)["a_zero"])
	return r


## De l'eau à boire au camp : une rive assez proche, un puits ou une fontaine.
func eau_au_camp() -> bool:
	return eau_accessible or bool(camp_effets.get("eau_potable", false))


func manques_tribu() -> Array:
	if creatif:
		return []
	var r := []
	if not eau_au_camp():
		r.append("eau")
	if reserve_nourriture() <= 0:
		r.append("nourriture")
	return r


## Réserves vides ou eau trop loin : l'état de la tribu baisse à vue d'œil, sans attendre l'aube
## (demande d'Axel, 22/12). Le manque le plus grave compte (data/population.json, « perte_manque_jour »).
func _user_tribu(delta: float) -> void:
	var t := _tribu()
	var perte := 0.0
	for id in manques_tribu():
		perte = maxf(perte, float(t.get("perte_manque_jour", {}).get(id, 0.0)))
	perte = minf(perte * delta / float(t["duree_jour_s"]), etat_tribu)
	etat_tribu -= perte
	perte_du_jour += perte
	_alerter_tribu(delta)


## Prévenir à temps (critique du 22/12 : une lignée morte de faim sans l'avoir vu venir) : pas assez
## pour demain, puis plus rien, puis « l'un de vous mourra à l'aube ». Un danger qui s'aggrave se dit
## aussitôt ; le même se redit toutes les « rappel_s » secondes (data/population.json, « alertes »).
func _alerter_tribu(delta: float) -> void:
	_alerte_attente -= delta
	if int(temps_jeu) == int(temps_jeu - delta):
		return                    # une fois par seconde suffit
	var conf: Dictionary = _tribu().get("alertes", {})
	var manque := manques_tribu()
	var a_court := jours_de_vivres() < 1.0
	var quoi := ""
	var niveau := ""
	if etat_tribu <= 0.0 and (not manque.is_empty() or a_court):
		niveau = "mort_proche"
		quoi = manque[0] if not manque.is_empty() else "nourriture"
	elif not manque.is_empty():
		niveau = "vide"
		quoi = manque[0]
	elif a_court:
		niveau = "bientot"
		quoi = "nourriture"
	var grave: int = ["", "bientot", "vide", "mort_proche"].find(niveau)
	if grave > 0 and (grave > _alerte_grave or _alerte_attente <= 0.0):
		_alerte_attente = float(conf.get("rappel_s", {}).get(niveau, 60))
		# plus qu'un survivant : on lui parle à lui, pas de « l'un de vous » (critique du 23/12)
		var seul: Dictionary = conf.get(niveau + "_seul", {}) if membres.size() == 1 else {}
		alerter(0, str(seul.get(quoi, conf.get(niveau, {}).get(quoi, ""))))
		_alerte_grave = grave
	elif _alerte_attente <= 0.0:
		_alerte_grave = grave


# ------------------------------------------------------------------ climat et vêtements
## Le membre qui porte la tenue du joueur d'ici : celui qu'il dirige.
func id_meneur() -> int:
	if not membre(meneur).is_empty():
		return meneur
	for m in membres:
		if not sacs.has(int(m["id"])):
			return int(m["id"])
	return 0


## Tout ce qu'un membre a sur lui : emplacement -> id. Un joueur porte ce qu'il a choisi (demande
## d'Axel, 23/12) ; les autres s'habillent seuls dans le stock, à leur tour, au mieux du climat.
func tenue_de(m: Dictionary) -> Dictionary:
	var id := int(m["id"])
	if invite and id != id_meneur():
		return {}
	if not invite and sacs.has(id) and acteur != id:
		return sacs[id].get("tenue", {})
	if id == (acteur if acteur != 0 else id_meneur()):
		return tenue
	if acteur != 0 and id == id_meneur():
		return _tenue_hote
	var rang := membres.filter(func(x): return not sacs.has(int(x["id"])) and int(x["id"]) != id_meneur()).find(m)
	var clim: Dictionary = climat_membres.get(id, {})
	var tout := tout_le_stock()
	var prises: Dictionary = _tenue_hote if acteur != 0 else tenue
	var r := {}
	var ids := tout.keys()
	ids.sort()
	for v in ids:
		if vetement(v).is_empty() or rang < 0 or rang >= int(tout[v]) - (1 if v in prises.values() else 0):
			continue
		var e := se_porte(v)
		if not r.has(e) or _convient(v, clim) > _convient(r[e], clim):
			r[e] = v
	return r


func vetement(id: String) -> Dictionary:
	return Donnees.ressources.get(id, {}).get("vetement", {})


## Ce que vaut un vêtement par ce climat : ce qu'il en couvre, puis (à égalité) sa protection.
func _convient(id: String, clim: Dictionary) -> int:
	var v := vetement(id)
	var n := 0
	for type in v:
		n += mini(int(v[type]), int(clim.get(type, 0))) * 100 + int(v[type])
	return n


## Le vêtement que l'on voit sur un membre (id de ressource), "" s'il n'en a pas : parmi ce qu'il
## porte, celui qui le protège le mieux du climat du moment.
func vetement_porte(m: Dictionary) -> String:
	if invite and int(m["id"]) != id_meneur():
		return str(m.get("tenue", ""))       # l'hôte dit ce que chacun porte
	var clim: Dictionary = climat_membres.get(int(m["id"]), {})
	var choix := ""
	var t := tenue_de(m)
	for e in t:
		if Donnees.tenues_epoque["coupes"].has(t[e]) and (choix == "" or _convient(t[e], clim) > _convient(choix, clim)):
			choix = t[e]
	return choix


## Ce qu'un membre a sur la tête et qui se voit (data/coiffes.json), "" sinon.
func coiffe_portee(m: Dictionary) -> String:
	var id := str(m.get("coiffe", "")) if invite and int(m["id"]) != id_meneur() else str(tenue_de(m).get("tete", ""))
	if not invite:
		id = _coiffe_du_temps(m, id)
	return id if Donnees.coiffes.get("coiffes", {}).has(id) else ""


## Le souverain montre la couronne de son titre, sauf s'il a choisi une autre coiffe que celle de son sacre ;
## les villageois tête nue suivent la mode de l'époque. Un joueur, lui, reste comme il s'est habillé.
func _coiffe_du_temps(m: Dictionary, id: String) -> String:
	var r: Dictionary = cite.get("regne", {})
	if int(r.get("membre", 0)) == int(m["id"]) and not r.is_empty():
		for t in Donnees.regne["titres"]:
			if t["id"] == r["titre"] and t.has("coiffe") and (id == "" or id in Donnees.regne["atours"]):
				return str(t["coiffe"])
	if id != "" or sacs.has(int(m["id"])) or int(m["id"]) == id_meneur() or not est_adulte(m):
		return id
	return TenuesEpoque.coiffe(TenuesEpoque.actuelle(), int(m["id"]), Apparence.est_femme(m))


## Protection contre un climat : la somme de ce que le membre porte (la cape sur la fourrure).
func protection_portee(m: Dictionary, type: String) -> int:
	if invite and int(m["id"]) != id_meneur():
		return int(vetement(str(m.get("tenue", ""))).get(type, 0))
	var n := 0
	for id in tenue_de(m).values():
		n += int(vetement(id).get(type, 0))
	return n


## Niveau de chaleur ou de froid que subit un membre, vêtement porté déduit.
func exposition(m: Dictionary, type: String) -> int:
	var niveau := int(climat_membres.get(int(m["id"]), {}).get(type, 0))
	if niveau <= 0 or creatif:
		return 0
	return max(0, niveau - protection_portee(m, type))


func _acceleration_climat(m: Dictionary, besoin: String) -> float:
	var f := 1.0
	for type in Donnees.climat:
		var c = Donnees.climat[type]
		if not (c is Dictionary) or c.get("besoin", "") != besoin:
			continue
		var e := exposition(m, type)
		var cle := "%d:%s" % [int(m["id"]), type]
		if e > 0 and not _ressenti.get(cle, false):
			_ressenti[cle] = true
			var mieux := vetement_conseille() if int(m["id"]) == id_meneur() else ""
			if _rappel_permis(cle, c):
				if mieux != "" and c.has("conseil_tenue"):
					alerter(int(m["id"]), str(c["conseil_tenue"]) % Donnees.nom_ressource(mieux))
				else:
					dire(phrase_membre(c, "message", m))
			signaler(c["evenement"])
		elif e == 0:
			_ressenti.erase(cle)
		f += float(c["acceleration_par_niveau"]) * e
	return f


## Climat d'un endroit : celui du biome, plus la saison (froid de l'hiver, chaleur de l'été), plus
## le temps qu'il fait (la pluie et la neige refroidissent, sauf sous un abri qui protège de la
## météo), moins ce que retire l'abri le plus proche (feu, grotte, hutte, source chaude).
## Chaleur et froid s'annulent. Partagé par la vue de côté et la carte.
func climat_compose(biome: String, abri: Dictionary = {}) -> Dictionary:
	var bd: Dictionary = Donnees.biomes.get("biomes", {}).get(biome, {})
	var c: Dictionary = bd.get("climat", {}).duplicate()
	# sous terre (« climat_constant »), ni saison ni pluie : la même fraîcheur toute l'année
	var s: Dictionary = saison().get("climat", {}) if not bd.get("climat_constant", false) else {}
	for type in s:
		c[type] = int(c.get(type, 0)) + int(s[type])
	var m := meteo(biome)
	if m["force"] >= 0.5 and not abri.get("meteo", false):
		var mc: Dictionary = m.get("climat", {})
		for type in mc:
			c[type] = int(c.get(type, 0)) + int(mc[type])
	if abri.has("froid_retire") and c.has("froid"):
		c["froid"] = int(c["froid"]) - int(abri["froid_retire"])
		if int(c["froid"]) <= 0:
			c.erase("froid")
	if abri.has("chaleur_retire") and c.has("chaleur"):
		c["chaleur"] = int(c["chaleur"]) - int(abri["chaleur_retire"])
		if int(c["chaleur"]) <= 0:
			c.erase("chaleur")
	if c.has("chaleur") and c.has("froid"):
		var net := int(c["chaleur"]) - int(c["froid"])
		c.erase("chaleur")
		c.erase("froid")
		if net > 0:
			c["chaleur"] = net
		elif net < 0:
			c["froid"] = -net
	return c


## Près d'un feu, qui aurait froid sans lui se réchauffe : le feu retire le froid (abri) et rend peu
## à peu le besoin qu'il nomme (la santé que le froid a mordue). Données : bloc « abri.rechauffe » des
## feux (data/objets), carte.rechauffe_a.
func _rechauffer(m: Dictionary, delta: float) -> void:
	var r: Dictionary = rechauffe_membres.get(int(m["id"]), {})
	var cle := "%d:rechauffe" % int(m["id"])
	if r.is_empty():
		_ressenti.erase(cle)
		return
	if not _ressenti.get(cle, false):
		_ressenti[cle] = true
		# un seul message pour toute la tribu autour du même feu
		if not _ressenti.get("rechauffe_dit", false) and str(r.get("message", "")) != "":
			dire(str(r["message"]))
		_ressenti["rechauffe_dit"] = true
		signaler("rechauffe")
	var cible := str(r.get("besoin", "sante"))
	var bc: Dictionary = Donnees.besoin(cible)
	if bc.is_empty() or besoins_ronges(m).has(cible):
		return
	m["besoins"][cible] = clampf(float(m["besoins"].get(cible, 0.0)) + float(r.get("par_s", 0.0)) * delta, 0.0, float(bc["max"]))


## Un même ressenti (chaleur, froid) ne se redit pas avant « rappel_s » secondes de jeu
## (data/besoins.json, climat) : passer d'une ombre à l'autre ne doit pas répéter le message
## (test en conditions réelles, 20/12 : « souffre de la chaleur » quatre fois en trente secondes).
var _dernier_rappel: Dictionary = {}

func _rappel_permis(cle: String, c: Dictionary) -> bool:
	var dernier = _dernier_rappel.get(cle)
	if dernier != null and temps_jeu - float(dernier) < float(c.get("rappel_s", 0.0)):
		return false
	_dernier_rappel[cle] = temps_jeu
	return true


## Grand froid (ou grande chaleur) : au-delà de « degats.des_niveau » niveaux d'exposition, le
## besoin visé (la santé) s'use à chaque seconde (data/besoins.json, climat). Vrai si le membre en
## est mort.
func _degats_climat(m: Dictionary, delta: float) -> bool:
	for type in Donnees.climat:
		var c = Donnees.climat[type]
		if not (c is Dictionary) or not c.has("degats"):
			continue
		var d: Dictionary = c["degats"]
		var e := exposition(m, type)
		var cle := "%d:degats:%s" % [int(m["id"]), type]
		if e < int(d.get("des_niveau", 2)):
			_ressenti.erase(cle)
			continue
		if not _ressenti.get(cle, false):
			_ressenti[cle] = true
			if d.has("message") and _rappel_permis(cle, d):
				alerter(int(m["id"]), phrase_membre(d, "message", m))
			signaler(str(d.get("evenement", "grand_froid")))
		var cible := str(d.get("besoin", "sante"))
		var bc: Dictionary = Donnees.besoin(cible)
		if bc.is_empty():
			continue
		var perte := float(d.get("par_s_par_niveau", 0.3)) * float(e - int(d.get("des_niveau", 2)) + 1)
		m["besoins"][cible] = clampf(float(m["besoins"].get(cible, 0.0)) - perte * delta, 0.0, float(bc["max"]))
		if m["besoins"][cible] <= 0.0:
			var cause := str(d.get("cause", type))
			_mourir(m, cause, str(d.get("mort", Langue.t("est mort{e}"))))
			return true
	return false


## Ce que la tribu subit au camp : niveau du climat moins la protection, si chacun est vêtu.
func exposition_camp(type: String) -> int:
	var niveau := int(climat_camp.get(type, 0))
	if niveau > 0 and not membres.is_empty():
		# la tribu est protégée comme son membre le moins bien vêtu
		var moins := 1 << 20
		for m in membres:
			moins = mini(moins, protection_portee(m, type))
		niveau -= moins
	# les bâtiments du camp (hutte chaude, tas de bois qui garde le feu la nuit) protègent aussi
	niveau -= int(camp_effets.get("protection", {}).get(type, 0))
	return max(0, niveau)


# ------------------------------------------------------------------ heure du jour
## Le temps que montre le ciel : le temps de jeu, sauf en mode créatif quand le joueur a figé l'heure ou
## la saison (monde_creatif). L'heure, la saison et la date en viennent ; rien d'autre ne s'arrête.
func temps_ciel() -> float:
	if not creatif or not (monde_creatif.has("heure") or monde_creatif.has("saison")):
		return temps_jeu
	var jour_s := float(_tribu()["duree_jour_s"])
	var debut := floorf(temps_jeu / jour_s) * jour_s
	var liste: Array = Donnees.saisons.get("saisons", [])
	for i in liste.size():
		if liste[i]["id"] == monde_creatif.get("saison", ""):
			# le milieu de la saison : la neige est tenue, les feuilles ont tourné
			var duree := int(Donnees.saisons.get("duree_jours", 2))
			debut = (posmod(i - int(Donnees.saisons.get("saison_depart", 0)), liste.size()) * duree + duree / 2) * jour_s
	return debut + (float(monde_creatif["heure"]) * jour_s if monde_creatif.has("heure") else fposmod(temps_jeu, jour_s))


## Heure de la journée, de 0 (aube) à 1 ; la durée d'un jour est celle du bilan de la tribu.
func heure() -> float:
	var d := float(_tribu()["duree_jour_s"])
	return fposmod(temps_ciel(), d) / d


## Saison en cours (dictionnaire de data/saisons.json) et avancement de sa transition (0..1).
## dans_jours : celle qu'il fera alors.
func saison(dans_jours := 0.0) -> Dictionary:
	var liste: Array = Donnees.saisons.get("saisons", [])
	if liste.is_empty():
		return {}
	var d := float(_tribu()["duree_jour_s"]) * float(Donnees.saisons.get("duree_jours", 2))
	return liste[(int((temps_ciel() + dans_jours * float(_tribu()["duree_jour_s"])) / d) + int(Donnees.saisons.get("saison_depart", 0))) % liste.size()]


func saison_precedente() -> Dictionary:
	var liste: Array = Donnees.saisons.get("saisons", [])
	if liste.is_empty():
		return {}
	var d := float(_tribu()["duree_jour_s"]) * float(Donnees.saisons.get("duree_jours", 2))
	return liste[(int(temps_ciel() / d) + int(Donnees.saisons.get("saison_depart", 0)) + liste.size() - 1) % liste.size()]


## Où en est l'année, de 0 (premier jour de la première saison de data/saisons.json) à 1 : c'est
## l'aiguille du cadran des saisons.
func avancement_annee() -> float:
	var n: int = Donnees.saisons.get("saisons", []).size()
	if n == 0:
		return 0.0
	var d := float(_tribu()["duree_jour_s"]) * float(Donnees.saisons.get("duree_jours", 2))
	return fposmod(temps_ciel() / d + float(Donnees.saisons.get("saison_depart", 0)), n) / n


## La date du calendrier (data/saisons.json « calendrier ») au temps de jeu t : jour du mois (dès 1),
## rang du mois (0 = janvier) et année (dès 1). Douze mois de même durée, trois par saison ; l'année
## change en janvier.
func date(t := temps_ciel()) -> Dictionary:
	var conf: Dictionary = Donnees.saisons.get("calendrier", {})
	var n_mois: int = conf.get("mois", []).size()
	var par_saison := int(Donnees.saisons.get("duree_jours", 2))
	var par_an: int = Donnees.saisons.get("saisons", []).size() * par_saison
	if n_mois == 0 or par_an == 0:
		return {}
	var jours := floori(t / float(_tribu()["duree_jour_s"])) + int(Donnees.saisons.get("saison_depart", 0)) * par_saison
	var j := posmod(jours, par_an)
	var rang := j * n_mois / par_an                      # mois écoulés depuis le début de la première saison
	var debut := ceili(float(rang * par_an) / n_mois)
	var premier := int(conf.get("premier_mois", 0))
	return {"jour": j - debut + 1, "mois": (rang + premier) % n_mois,
		"annee": floori(float(jours) / par_an) + 1 + (rang + premier) / n_mois}


## La saison qui vient, et le nombre de journées qui l'en séparent (au moins 1).
func saison_suivante() -> Dictionary:
	var liste: Array = Donnees.saisons.get("saisons", [])
	if liste.is_empty():
		return {}
	var rang := avancement_annee() * liste.size()
	var suivante: Dictionary = liste[(int(rang) + 1) % liste.size()].duplicate()
	suivante["dans_jours"] = maxi(1, ceili((1.0 - fposmod(rang, 1.0)) * float(Donnees.saisons.get("duree_jours", 2)) - 0.001))
	return suivante


func avancement_saison() -> float:
	var jd := float(_tribu()["duree_jour_s"])
	var d := jd * float(Donnees.saisons.get("duree_jours", 2))
	var t := fposmod(temps_ciel(), d)
	return clampf(t / (jd * float(Donnees.saisons.get("transition_jours", 0.5))), 0.0, 1.0)


# ------------------------------------------------------------------ météo
## Temps d'une période (rang n) : tiré de la graine et de n, pondéré par la saison du moment.
func temps_periode(n: int, biome: String = "") -> String:
	var id := _temps_tire(n)
	var bd: Dictionary = Donnees.biomes.get("biomes", {}).get(biome, {})
	var r: Dictionary = bd.get("meteo_remplace", {})
	var par_saison: Dictionary = bd.get("meteo_remplace_saisons", {})
	if not par_saison.is_empty():
		r = par_saison.get(_saison_a((float(n) + 0.5) * _duree_periode_meteo()), r)
	return String(r.get(id, id))


func _temps_tire(n: int) -> String:
	var m: Dictionary = Donnees.meteo
	if m.is_empty():
		return "clair"
	if n <= 0:
		return m.get("premiere_periode", "clair")
	var d := _duree_periode_meteo()
	var t_milieu := (float(n) + 0.5) * d
	var sid := _saison_a(t_milieu)
	var poids: Dictionary = m["poids_3d" if Donnees.lisse and m.has("poids_3d") else "poids"].get(sid, {"clair": 1})
	var total := 0.0
	for k in poids:
		total += float(poids[k])
	var r := float(hash([graine, "meteo", n]) % 100000) / 100000.0 * total
	for k in poids:
		r -= float(poids[k])
		if r < 0.0:
			return k
	return poids.keys()[0]


## Météo en cours : la définition du temps (data/meteo.json) plus « id », « periode » et
## « force » (0..1, fondu à l'entrée et à la sortie quand le temps change).
## Le temps qu'il fait dans un biome (par défaut celui où se trouve le joueur) : le temps tiré pour
## la période, remplacé selon le « meteo_remplace » du biome (pas de neige au désert…) et, s'il en
## déclare, selon la saison (« meteo_remplace_saisons » : l'été, il pleut dans la toundra).
func meteo(biome: String = "") -> Dictionary:
	var m: Dictionary = Donnees.meteo
	if m.is_empty():
		return {"id": "clair", "force": 0.0, "periode": 0}
	if biome == "":
		biome = biome_ici
	var d := _duree_periode_meteo()
	var n := int(temps_jeu / d)
	if creatif and m["temps"].has(monde_creatif.get("temps", "")):
		return m["temps"][monde_creatif["temps"]].merged({"id": monde_creatif["temps"], "periode": n, "force": 1.0})
	var ciel := _ciel_de_crue()
	if not ciel.is_empty():
		return m["temps"][ciel["id"]].merged(ciel.merged({"periode": n}))
	var id := temps_periode(n, biome)
	var res: Dictionary = m["temps"].get(id, {}).duplicate()
	res["id"] = id
	res["periode"] = n
	var u := fposmod(temps_jeu, d) / d
	var f := float(m.get("fondu", 0.15))
	var force := 1.0
	if u < f and temps_periode(n - 1, biome) != id:
		force = u / f
	elif u > 1.0 - f and temps_periode(n + 1, biome) != id:
		force = (1.0 - u) / f
	res["force"] = clampf(force, 0.0, 1.0)
	return res


## Une crue ne vient pas d'un ciel bleu (Axel, 24/12) : l'orage éclate avec l'annonce, puis il pleut tant que
## l'eau est là (data/perils.json « crue » « temps »).
func _ciel_de_crue() -> Dictionary:
	var a: Dictionary = cite.get("perils", {}).get("actif", {})
	if a.get("id", "") != "crue":
		return {}
	var p: Dictionary = Donnees.perils["perils"].filter(func(x): return x["id"] == "crue")[0]
	var t := float(a["t"])
	var plein := float(p["annonce_s"]) + float(p["montee_s"]) + float(p["plein_s"])
	return {"id": p["temps"]["monte" if t < plein else "baisse"], "force": clampf(t / float(p["temps"]["fondu_s"]), 0.05, 1.0)}


func _duree_periode_meteo() -> float:
	return float(_tribu()["duree_jour_s"]) * float(Donnees.meteo.get("periode_jours", 0.34))


func _saison_a(t: float) -> String:
	var liste: Array = Donnees.saisons.get("saisons", [])
	if liste.is_empty():
		return ""
	if creatif and monde_creatif.has("saison"):
		return str(monde_creatif["saison"])
	var d := float(_tribu()["duree_jour_s"]) * float(Donnees.saisons.get("duree_jours", 2))
	return liste[(int(t / d) + int(Donnees.saisons.get("saison_depart", 0))) % liste.size()]["id"]


func est_nuit() -> bool:
	var a: Dictionary = Donnees.ambiance
	var h := heure()
	return h >= float(a.get("nuit_a_partir_de", 2.0)) and h < float(a.get("nuit_jusqua", 2.0))


func _tribu() -> Dictionary:
	return _pop()["tribu"]


func besoin_nourriture_jour() -> int:
	var t := _tribu()
	var n := 0
	for m in membres:
		n += int(t["nourriture_par_adulte"] if est_adulte(m) else t["nourriture_par_enfant"])
	return n


func reserve_nourriture() -> int:
	var total := 0
	var tout := tout_le_stock()
	for id in tout:
		var al = Donnees.ressources.get(id, {}).get("aliment")
		if al != null:
			total += int(al.get("nourriture", 0)) * int(tout[id])
	return total + int(vivres_de_la_cite())


## Ce que valent les vivres de la cité, en points de nourriture : ses paysans nourrissent aussi la tribu.
func vivres_de_la_cite() -> float:
	return float(cite.get("vivres", 0.0)) * float(Donnees.cite["rations"]["valeur"]) if not cite.is_empty() else 0.0


## Jours que tiennent les vivres de la tribu.
func jours_de_vivres() -> float:
	if creatif:
		return float(Donnees.affichage_tribu.get("jours_pleins", 3))
	var besoin := maxf(1.0, float(besoin_nourriture_jour()))
	if cite.is_empty():
		return float(reserve_nourriture()) / besoin
	# ce que la tribu garde pour elle, puis sa part des vivres de la cité, partagés avec les habitants
	var commun := vivres_de_la_cite()
	return (reserve_nourriture() - commun) / besoin \
		+ commun / (besoin + float(cite["population"]) * float(Donnees.cite["rations"]["valeur"]))


func _journee() -> void:
	var t := _tribu()
	var j := int(temps_jeu / float(t["duree_jour_s"]))
	if j == jour:
		return
	jour = j
	if gestion_tribu:
		aube.emit()
		_bilan_journalier()


## La tribu allume son feu et se fixe autour : à partir de là, ses besoins se comptent par jour
## sur le stock commun (bilan à chaque aube).
func fixer_tribu() -> void:
	if gestion_tribu:
		return
	var t := _tribu()
	gestion_tribu = true
	etat_tribu = float(t["etat_depart"])
	# autour du feu, chacun se rend utile tout seul (critique du 23/12 : le compagnon restait
	# « libre », ne rapportait rien, et la tribu mourait de faim) ; le joueur change la tâche
	# dans la fenêtre Tribu. Le premier membre (le fondateur) reste à la main du joueur.
	for i in range(1, membres.size()):
		if str(membres[i].get("tache", "libre")) == "libre":
			membres[i]["tache"] = str(_pop().get("tache_arrivee", "libre"))
	if not creatif:
		alerter(0, str(t["message_activation"]))      # la jauge de nourriture change de sens : le dire (critique du 23/12)
	signaler("tribu_constituee")


## Chaque aube : la tribu consomme sa ration sur le stock. Le manque dégrade son état ;
## à zéro, un membre meurt chaque nuit.
func _bilan_journalier() -> void:
	var t := _tribu()
	var besoin := besoin_nourriture_jour()
	var mange := 0
	# repas variés (data/alimentation.json) : on prend un peu de chaque aliment à tour de rôle,
	# les moins nourrissants d'abord
	var portee_avant := portee_stock
	portee_stock = "tout"          # la réserve du camp d'abord, puis ce que porte le meneur
	var aliments := []
	for id in stock():
		var al = Donnees.ressources.get(id, {}).get("aliment")
		if al != null and int(al.get("nourriture", 0)) > 0:
			aliments.append([int(al.get("nourriture", 0)), id])
	aliments.sort()
	var sortes := {}
	var cru := 0
	# la viande crue rend malade : on n'y vient que lorsqu'il n'y a plus rien d'autre
	for crus in [false, true]:
		var encore := true
		while mange < besoin and encore:
			encore = false
			for a in aliments:
				if mange >= besoin:
					break
				if rend_malade(a[1]) == crus and quantite(a[1]) > 0:
					retirer({a[1]: 1})
					mange += a[0]
					cru += a[0] if crus else 0
					sortes[a[1]] = true
					encore = true
	portee_stock = portee_avant
	# le reste vient des champs de la cité
	if mange < besoin and not cite.is_empty():
		var part := minf(float(besoin - mange), vivres_de_la_cite())
		cite["vivres"] = float(cite["vivres"]) - part / float(Donnees.cite["rations"]["valeur"])
		mange += int(ceilf(part))
	var bonus_varie := bonus_variete(sortes.size())
	var sat_n: float = 1.0 if besoin == 0 else min(1.0, float(mange) / besoin)
	var eau_ok := eau_au_camp()
	if not eau_ok:
		signaler(str(Donnees.camp.get("eau_lointaine_evenement", "eau_lointaine")))
	var sat_e := 1.0 if eau_ok else 0.0
	var sat: float = min(sat_n, sat_e)
	var cause := "eau" if not eau_ok else ("ration" if sat_n < 1.0 else "")
	# un camp exposé à la chaleur ou au froid, sans vêtements pour tous, use la tribu
	var temps_rude := ""
	for type in Donnees.climat:
		var c = Donnees.climat[type]
		if c is Dictionary and exposition_camp(type) > 0:
			temps_rude = type
			sat -= float(c["penalite_tribu_par_niveau"]) * exposition_camp(type)
			signaler(c["evenement"])
			if cause == "":
				cause = "climat"
	# un toit pour chacun : ceux qui dorment dehors usent la tribu (data/camp.json « logement »)
	var sans_toit := sans_logement()
	if sans_toit > 0 and not camp_effets.is_empty():
		var lg: Dictionary = Donnees.camp.get("logement", {})
		# les premières nuits au camp ne coûtent rien : le temps d'apprendre et de bâtir l'abri
		var grace := aubes_au_camp < int(lg.get("aubes_de_grace", 0))
		if not grace:
			sat -= float(lg.get("penalite_sans_toit", 0.3)) * float(sans_toit) / float(maxi(1, membres.size()))
		signaler(str(lg.get("evenement", "manque_logement")))
		if lg.has("message"):
			dire(lg["message"] % sans_toit)
		if cause == "":
			cause = "toit_bientot" if grace else "toit"
	aubes_au_camp += 1
	sat = max(0.0, sat)
	var bien_etre := bien_etre_du_camp() + bonus_varie
	var usure := usure_du_jour() if sat >= 1.0 else 0.0      # un manque coûte déjà bien plus
	if sat >= 1.0:
		etat_tribu += float(t["gain_jour_comble"]) - usure
	else:
		# moins ce que les réserves vides ont déjà coûté dans la journée
		etat_tribu = max(0.0, etat_tribu - maxf(0.0, float(t["perte_manque_total"]) * (1.0 - sat) - perte_du_jour))
	perte_du_jour = 0.0
	# à bout de forces et toujours rien : le confort du camp ni un repas varié ne rachètent la famine
	# (critique du 22/12 : jauges vides depuis des jours, et personne ne mourait)
	var famine := sat < 1.0 and etat_tribu <= 0.0
	if not famine:
		etat_tribu = clampf(etat_tribu + bien_etre, 0.0, 100.0)
	var mal: Dictionary = Donnees.alimentation.get("cru", {}).get("tribu", {})
	if cru > 0 and not famine:
		etat_tribu = maxf(minf(etat_tribu, float(mal.get("plancher", 0))), etat_tribu - float(mal.get("perte_max", 0)) * minf(1.0, float(cru) / maxi(1, besoin)))
		signaler(str(Donnees.alimentation["cru"].get("evenement", "")))
		if cause == "":
			cause = "cru"
	if cause == "" and usure > float(t["gain_jour_comble"]) + bien_etre:
		cause = "usure"
	if bonus_varie > 0.0:
		signaler(str(Donnees.alimentation.get("variete", {}).get("evenement", "repas_varie")))
	dernier_bilan = {"jour": jour, "besoin": besoin, "mange": mange, "eau": eau_ok, "etat": etat_tribu,
		"sans_toit": sans_toit, "sortes": sortes.size(), "bonus_varie": bonus_varie, "cause": cause}
	# l'eau et les vivres ont déjà leurs alertes (_alerter_tribu) ; les autres causes se disent à l'aube
	if not famine:
		alerter(0, str(mal.get("message", "")) if cause == "cru" else str(t.get("alertes", {}).get("aube", {}).get(cause, "")))
	if famine and not membres.is_empty():
		var faible: Dictionary = membres[0]
		for m in membres:
			if abs(age(m) - 30.0) > abs(age(faible) - 30.0):
				faible = m
		dire(t["message_deces"] % faible["nom"])
		# on dit ce qui l'a vraiment emporté : la soif et la faim d'abord, sinon le temps qu'il fait ou la nuit dehors
		var manque := "nourriture" if sat_n < sat_e else "eau"
		if sat_n >= 1.0 and sat_e >= 1.0:
			manque = temps_rude if temps_rude != "" else "toit"
		_mourir(faible, manque, str(Donnees.besoin(manque).get("mort", t["deces"].get(manque, Langue.t("est mort{e}")))))
	besoins_change.emit()


## Ce que la vie du camp use en un jour, à proportion de l'état : davantage quand la tribu est nombreuse
## (data/population.json « usure »). Rien en créatif.
func usure_du_jour() -> float:
	var u: Dictionary = _tribu().get("usure", {})
	if creatif or u.is_empty():
		return 0.0
	return (float(u["base"]) + float(u["par_membre"]) * mini(membres.size(), int(u["membres_max"]))) * etat_tribu / 100.0


## Ce qui la compense chaque jour : monuments, maison meublée, palissade fermée, parures du meneur.
func bien_etre_du_camp() -> float:
	return float(camp_effets.get("bonus_etat_jour", 0)) + float(camp_effets.get("confort", 0)) + parure_portee() + humeur_des_gens


## Ce qui fait baisser ou remonter la vie de la tribu (data/besoins.json « vie »).
func raison_vie() -> String:
	var cause := str(dernier_bilan.get("cause", ""))
	if not eau_au_camp():
		cause = "eau"
	elif jours_de_vivres() <= 0.0:
		cause = "nourriture"
	elif cause == "eau":
		cause = ""
	return str(Donnees.affichage_tribu.get("vie", {}).get(cause if cause != "" else "comblee", ""))


## Membres sans place dans un logement du camp.
func sans_logement() -> int:
	return maxi(0, membres.size() - int(camp_effets.get("places", 0)))


## La nourriture se dégrade peu à peu, chaque aliment à sa vitesse et selon l'endroit où il est rangé
## (scripts/conservation.gd, data/conservation.json). Les ballots à terre suivent par « vivres_vieillis ».
func _garder_vivres() -> void:
	var dj := (temps_jeu - _vieilli_a) / float(_tribu()["duree_jour_s"])
	if dj < float(Donnees.conservation.get("pas_jours", 0.02)):
		return
	_vieilli_a = temps_jeu
	vieillir_vivres(dj)


## Fait passer dj journées sur les vivres du sac, de la réserve et des sacs des autres joueurs.
func vieillir_vivres(dj: float) -> void:
	_noter_perte(_vieillir_lieu(garde_reserve, reserve, "reserve", dj))
	_noter_perte(_vieillir_lieu(garde_sac, inventaire, "sac", dj))
	for s in sacs.values():
		if not s.has("garde"):
			s["garde"] = {}
		var p := Conservation.vieillir(s["garde"], s["inventaire"], "sac", dj)
		for id in p:
			_oter(s["inventaire"], id, p[id])
	vivres_vieillis.emit(dj)
	_annonce_perte -= dj
	if not _pertes.is_empty() and _annonce_perte <= 0.0:
		_annonce_perte = float(Donnees.conservation.get("annonce_jours", 0.25))
		dire(str(Donnees.conservation["messages"]["perte"]) % Donnees.texte_cout(_pertes))
		_pertes = {}


func _vieillir_lieu(garde: Dictionary, contenu: Dictionary, lieu: String, dj: float) -> Dictionary:
	var perdu := Conservation.vieillir(garde, contenu, lieu, dj)
	for id in perdu:
		_oter(contenu, id, perdu[id])
	if not perdu.is_empty():
		inventaire_change.emit()
	return perdu


func _noter_perte(perdu: Dictionary) -> void:
	for id in perdu:
		_pertes[id] = int(_pertes.get(id, 0)) + int(perdu[id])
	if not perdu.is_empty() or (not evenements_vus.has(str(Donnees.conservation["evenement"])) and _vivres_tournent()):
		signaler(str(Donnees.conservation["evenement"]))


## Des vivres commencent à tourner : c'est assez pour que l'idée de mieux les garder vienne.
func _vivres_tournent() -> bool:
	for g in [garde_sac, garde_reserve]:
		for id in g:
			if not g[id].is_empty() and float(g[id][0][1]) < float(Donnees.conservation.get("tourne", 0.25)):
				return true
	return false


## Fraîcheur du plus vieux de id dans le "sac" ou la "reserve", de 1 à 0 ; -1 : ne se gâte pas.
func fraicheur(lieu: String, id: String) -> float:
	return Conservation.fraicheur(garde_reserve, reserve, id) if lieu == "reserve" else Conservation.fraicheur(garde_sac, inventaire, id)


## Règles de naissance en vigueur : celles de base (chasseurs-cueilleurs), puis, pour chaque savoir
## maîtrisé de « selon_savoirs » (l'agriculture…), ses valeurs à la place (data/population.json).
func regles_naissance() -> Dictionary:
	var n: Dictionary = _pop()["naissance"].duplicate()
	for r in n.get("selon_savoirs", []):
		if Technologies.etat(str(r["technologie"])) == Technologies.MAITRISEE:
			for k in r:
				if k != "technologie":
					n[k] = r[k]
	return n


func _naissances(delta: float) -> void:
	var n: Dictionary = regles_naissance()
	var parents := 0
	for m in membres:
		if est_adulte(m) and age(m) <= float(n["age_max_parent"]):
			parents += 1
	# un enfant naît quand la tribu va bien et, au camp, quand elle a de quoi le nourrir ; plus il y a de
	# couples, plus il en naît
	var nourrie := not gestion_tribu or jours_de_vivres() >= float(n.get("jours_vivres_min", 0))
	if parents >= int(n["adultes_min"]) and moyenne_besoins() >= float(n["besoins_min"]):
		if nourrie:
			_attente_naissance += delta * float(parents) / float(n["adultes_min"])
		if _attente_naissance >= float(n["duree_s"]):
			_attente_naissance = 0.0
			if cite.has("population") and membres.size() >= int(Donnees.cite["tribu"]["membres_max"]):
				cite["population"] = float(cite["population"]) + 1.0      # l'enfant grandit parmi les habitants
				return
			var id := ajouter_membre(0.0)
			dire(Langue.t("Une naissance ! %s agrandit la tribu.") % membre(id)["nom"])
			signaler("naissance")
	else:
		_attente_naissance = 0.0


## Blessure (morsure d'un prédateur) : la santé baisse ; à zéro, le membre meurt. Quand la tribu
## est gérée en commun, la blessure entame l'état de la tribu.
func blesser(membre_id: int, degats: float, cause: String) -> void:
	var m := membre(membre_id)
	if m.is_empty() or invite or creatif:
		return
	signaler("blessure")
	if gestion_tribu:
		etat_tribu = max(0.0, etat_tribu - degats / 4.0)
		return
	m["besoins"]["sante"] = max(0.0, float(m["besoins"].get("sante", 100.0)) - degats)
	besoins_change.emit()
	if m["besoins"]["sante"] <= 0.0:
		_mourir(m, cause, Langue.t("a été tué{e} par %s") % cause)


## fin : comment (« est mort de soif », « a été tué par un ours »), data/besoins.json « mort » ;
## l'écran de fin reprend la même phrase. « {e} » y prend l'accord du féminin.
func _mourir(m: Dictionary, cause: String, fin: String) -> void:
	membres.erase(m)
	fin = fin.format({"e": "e" if Apparence.est_femme(m) else ""})
	dernier_deces = {"id": int(m["id"]), "nom": str(m["nom"]), "fin": fin}
	membre_mort.emit(m["id"], cause)
	dire(Langue.t("%s %s.") % [m["nom"], fin])
	signaler("deces")
	if membres.is_empty():
		vivant = false
		mort.emit(fin)


## Personne n'a jamais rejoint le premier humain (ni rencontre, ni naissance).
func toujours_seul() -> bool:
	return prochain_id <= 2


func signaler(id: String) -> void:
	if invite:
		# une première fois compte pour toute la tribu : l'hôte la note
		if not evenements_vus.has(id):
			evenements_vus[id] = true
			pour_hote.emit("evenement", [id], true)
		return
	if id == str(_tribu().get("evenement_camp", "")):
		fixer_tribu()
	var neuf := not evenements_vus.has(id)
	evenements_vus[id] = true
	evenement.emit(id)
	essayer("signal:" + id)
	# points de savoir : la première fois que survient ce qui fait découvrir (Technologies)
	Technologies.noter_evenement(id, neuf)


# ------------------------------------------------------------------ recettes trouvées
## Une recette se trouve en essayant : le joueur pose des ressources au sol dans l'atelier et
## combine. La bonne combinaison (exactement le « cout » d'une recette dont le savoir est atteint)
## inscrit la recette dans le carnet, en icônes. Voir Partie.combiner().
func savoir_atteint(r: Dictionary) -> bool:
	var req: Dictionary = r.get("requiert", {})
	return not req.has("technologie") or Technologies.etat(req["technologie"]) in req["etats"]


## Recette qu'on ne propose plus : retirée du jeu (« hors_menu »), ou dépassée depuis un savoir
## (« cachee_des » : la nasse, une fois la cité née ; Axel, 24/12). Ce qui est déjà bâti reste.
func recette_cachee(r: Dictionary) -> bool:
	return r.get("hors_menu", false) or r.has("cachee_des") and Technologies.etat(str(r["cachee_des"])) == Technologies.MAITRISEE


## Outil qu'une recette demande sans le consommer (« requiert.outil », ex. le kit d'allumage pour
## allumer un feu) : renvoie la raison du refus, ou "" s'il est au sac.
func outil_recette_manquant(r: Dictionary) -> String:
	var req: Dictionary = r.get("requiert", {})
	if req.has("outil") and not possede({req["outil"]: 1}):
		return str(req.get("message_outil", Langue.t("Il manque : ") + str(Donnees.ressources.get(req["outil"], {}).get("nom", req["outil"]))))
	return ""


func recette_connue(id: String) -> bool:
	return recettes_connues.has(id)


## Recettes pressenties (bloc « decouverte » d'une recette) : les premiers gestes vitaux ne se
## devinent pas à l'aveugle. Dès que le savoir de la recette est atteint, que ses événements sont
## survenus (« evenements », tous) et que le joueur a en main au moins un exemplaire de chacune de
## ses « ressources », l'idée vient d'elle-même : la recette s'inscrit dans le livre, avec un
## message (« message », sinon le nom de la recette). Les autres recettes se trouvent toujours en
## combinant librement sur la peau.
func verifier_intuitions() -> void:
	for r in Donnees.recettes:
		var dec = r.get("decouverte")
		if not (dec is Dictionary) or recettes_connues.has(r["id"]) or not savoir_atteint(r):
			continue
		var pret := true
		for ev in dec.get("evenements", []):
			if not evenements_vus.has(str(ev)):
				pret = false
		for res in dec.get("ressources", []):
			# une famille (« cereales ») compte tous ses membres
			if disponible(str(res)) <= 0:
				pret = false
		if not pret:
			continue
		decouvrir_recette(r["id"])
		dire(str(dec.get("message", Langue.t("Une idée te vient : %s.") % r.get("nom", r["id"]))))


func decouvrir_recette(id: String) -> void:
	if recettes_connues.has(id):
		return
	recettes_connues[id] = true
	recette_decouverte.emit(id)
	essayer("signal:recette_decouverte")


# ------------------------------------------------------------------ astuces
## Astuces découvertes par le joueur : elles se débloquent quand il essaie la chose concernée
## (« echec:abattre », « fait:ramasser », « signal:feu_allume »…) et restent d'une partie à l'autre.
# ------------------------------------------------------------------ réglages du joueur
## Volumes (0 à 1) des curseurs de data/reglages.json, gardés d'une partie à l'autre.
const FICHIER_REGLAGES := "user://reglages.json"
var volumes: Dictionary = {}
var options: Dictionary = {}        # interrupteurs du joueur (« guide »…), gardés avec les volumes
var personnage: Dictionary = {}     # dernier personnage composé, reproposé à la partie suivante
var son_coupe := false        # bouton « Couper le son » du panneau Réglages (gardé d'une partie à l'autre)
var onglet_cache := false     # navigateur : l'onglet du jeu est caché (Sons s'en charge)
var _reglages_lus := false


func _lire_reglages() -> void:
	if _reglages_lus:
		return
	_reglages_lus = true
	if FileAccess.file_exists(FICHIER_REGLAGES):
		var d = JSON.parse_string(FileAccess.get_file_as_string(FICHIER_REGLAGES))
		if d is Dictionary:
			volumes = d.get("volumes", {})
			options = d.get("options", {})
			personnage = d.get("personnage", {})
			son_coupe = bool(d.get("son_coupe", false))


func volume(id: String) -> float:
	_lire_reglages()
	if volumes.has(id):
		return float(volumes[id])
	for v in Donnees.reglages.get("volumes", []):
		if v["id"] == id:
			return float(v.get("defaut", 1.0))
	return 1.0


func regler_volume(id: String, valeur: float) -> void:
	_lire_reglages()
	volumes[id] = clampf(valeur, 0.0, 1.0)
	_sauver_reglages()
	appliquer_volumes()


func _sauver_reglages() -> void:
	var f := FileAccess.open(FICHIER_REGLAGES, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"volumes": volumes, "options": options, "personnage": personnage, "son_coupe": son_coupe}))


## Interrupteur du joueur (data/reglages.json « options » : id, défaut), gardé d'une partie à l'autre.
func option(id: String) -> bool:
	_lire_reglages()
	if options.has(id):
		return bool(options[id])
	for o in Donnees.reglages.get("options", []):
		if o["id"] == id:
			return bool(o.get("defaut", true))
	return true


## Le joueur a-t-il déjà choisi lui-même cette option ?
func a_repondu(id: String) -> bool:
	_lire_reglages()
	return options.has(id)


func regler_option(id: String, valeur: bool) -> void:
	_lire_reglages()
	options[id] = valeur
	_sauver_reglages()


## Le dernier personnage composé par le joueur (vide : jamais fait).
func dernier_personnage() -> Dictionary:
	_lire_reglages()
	return personnage


func garder_personnage(p: Dictionary) -> void:
	_lire_reglages()
	personnage = p.duplicate()
	_sauver_reglages()


## Coupe (ou rend) tout le son du jeu, d'un coup, sans toucher aux curseurs.
func couper_son(coupe: bool) -> void:
	_lire_reglages()
	son_coupe = coupe
	_sauver_reglages()
	appliquer_volumes()


## Règle chaque bus audio déclaré qui existe ; à rappeler quand de nouveaux bus sont créés.
func appliquer_volumes() -> void:
	_lire_reglages()
	AudioServer.set_bus_mute(0, son_coupe or onglet_cache)
	for v in Donnees.reglages.get("volumes", []):
		var bus := AudioServer.get_bus_index(str(v.get("bus", "")))
		if bus >= 0:
			var x := volume(v["id"])
			AudioServer.set_bus_mute(bus, x <= 0.001)
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(x, 0.001)))


const FICHIER_ASTUCES := "user://astuces.json"
var astuces_vues: Dictionary = {}
var _astuces_lues := false


func essayer(cle: String) -> void:
	if creatif:
		return                       # les astuces se découvrent en survie
	if acteur != 0:
		pour_un_joueur.emit(acteur, "essai", cle)
		return
	_lire_astuces()
	for a in Donnees.astuces.get("astuces", []):
		if astuces_vues.has(a["id"]) or not (cle in a.get("declencheurs", [])):
			continue
		astuces_vues[a["id"]] = true
		_sauver_astuces()
		astuce_debloquee.emit(a["id"])


func _lire_astuces() -> void:
	if _astuces_lues:
		return
	_astuces_lues = true
	if FileAccess.file_exists(FICHIER_ASTUCES):
		var d = JSON.parse_string(FileAccess.open(FICHIER_ASTUCES, FileAccess.READ).get_as_text())
		if typeof(d) == TYPE_ARRAY:
			for id in d:
				astuces_vues[str(id)] = true


func _sauver_astuces() -> void:
	var f := FileAccess.open(FICHIER_ASTUCES, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(astuces_vues.keys()))


func oublier_astuces() -> void:
	astuces_vues.clear()
	_astuces_lues = true
	if FileAccess.file_exists(FICHIER_ASTUCES):
		DirAccess.remove_absolute(FICHIER_ASTUCES)


func dire(texte: String) -> void:
	if acteur != 0:
		pour_un_joueur.emit(acteur, "dire", texte)
		return
	message.emit(texte)


## Phrase sur l'état d'un membre : son nom dans la tribu ; seul au monde, le jeu lui parle à lui
## (critique du 23/12 : « Zia meurt de soif » quand on joue Zia, seule). Variante « <clé>_seul ».
func phrase_membre(source: Dictionary, cle: String, m: Dictionary) -> String:
	if membres.size() == 1 and source.has(cle + "_seul"):
		return str(source[cle + "_seul"])
	return str(source[cle]) % m["nom"]


## Danger de mort : contrairement à dire(), la phrase s'affiche au-dessus du personnage concerné.
func alerter(membre_id: int, texte: String) -> void:
	if texte == "":
		return
	dire(texte)
	alerte.emit(membre_id, texte)


## Une action du joueur est refusée : la raison s'écrit au-dessus de son personnage (demande d'Axel,
## 22/12 : aucun refus muet).
func refuser(texte: String) -> void:
	if texte == "":
		return
	if acteur != 0:
		pour_un_joueur.emit(acteur, "refus", texte)
		return
	message.emit(texte)
	refus.emit(texte)


## Le même refus, par sa clé (data/controles.json « toucher.refus »).
func refuser_pour(cle: String) -> void:
	refuser(str(Donnees.toucher.get("refus", {}).get(cle, "")))


# ------------------------------------------------------------------ à plusieurs
var _tenue_hote: Dictionary = {}      # la tenue de l'hôte, le temps d'agir au nom d'un invité


## Hôte : fait une action d'un joueur invité avec son sac et ses outils à lui (« inventaire » et
## « equipement » deviennent les siens le temps de l'appel) ; faire ne doit rien attendre (await).
func au_nom_de(id: int, pres_du_camp: bool, faire: Callable):
	if not sacs.has(id):
		sacs[id] = {"inventaire": {}, "equipement": {}, "tenue": {}}
	if not sacs[id].has("tenue"):
		sacs[id]["tenue"] = {}
	if not sacs[id].has("garde"):
		sacs[id]["garde"] = {}
	if not sacs[id].has("gourde"):
		sacs[id]["gourde"] = {}
	var avant := [inventaire, equipement, acteur, au_camp, portee_stock, case_main, tenue, gourde, garde_sac]
	garde_sac = sacs[id]["garde"]
	_tenue_hote = tenue
	gourde = sacs[id]["gourde"]
	tenue = sacs[id]["tenue"]
	inventaire = sacs[id]["inventaire"]
	equipement = sacs[id]["equipement"]
	case_main = sacs[id].get("case_main", "case1")
	acteur = id
	au_camp = pres_du_camp
	portee_stock = ""
	var r = faire.call()
	sacs[id]["case_main"] = case_main
	inventaire = avant[0]
	equipement = avant[1]
	acteur = avant[2]
	au_camp = avant[3]
	portee_stock = avant[4]
	case_main = avant[5]
	tenue = avant[6]
	gourde = avant[7]
	garde_sac = avant[8]
	return r


## Hôte : la partie telle que la voit l'invité qui dirige ce membre.
## entier : à son arrivée, avec toute la cité ; ensuite elle voyage à part (scripts/cite_partagee.gd).
func vers_dict_pour(id: int, entier := false) -> Dictionary:
	var d := vers_dict()
	d.erase("sacs")
	d.erase("joueurs")
	d.erase("tri_ramassage")
	if not entier:
		d.erase("cite")
	d.merge(sac_de(id), true)
	for m in d["membres"]:
		m["tenue"] = vetement_porte(membre(int(m["id"])))
		m["coiffe"] = coiffe_portee(membre(int(m["id"])))
	return d


func sac_de(id: int) -> Dictionary:
	var s: Dictionary = sacs.get(id, {"inventaire": {}, "equipement": {}})
	return {"inventaire": s["inventaire"].duplicate(), "equipement": s["equipement"].duplicate(), "tenue": s.get("tenue", {}).duplicate(), "gourde": s.get("gourde", {}).duplicate(), "case_main": s.get("case_main", "case1"), "reserve": reserve.duplicate(),
		"garde_sac": s.get("garde", {}).duplicate(true), "garde_reserve": garde_reserve.duplicate(true)}


## Invité : l'état envoyé par l'hôte. garder_sac : des actions d'ici ne lui sont pas encore parvenues,
## le sac d'ici est plus frais que le sien. L'interface n'est prévenue que de ce qui a changé.
func recevoir(d: Dictionary, garder_sac: bool) -> void:
	if garder_sac:
		d.merge({"inventaire": inventaire.duplicate(), "equipement": equipement.duplicate(), "tenue": tenue.duplicate(), "gourde": gourde.duplicate(), "case_main": case_main, "reserve": reserve.duplicate(),
			"garde_sac": garde_sac.duplicate(true), "garde_reserve": garde_reserve.duplicate(true)}, true)
	var avant := [inventaire.duplicate(), equipement.duplicate(), reserve.duplicate(), case_main, tenue.duplicate(), gourde.duplicate()]
	d["cite"] = cite
	set_block_signals(true)
	depuis_dict(d)
	set_block_signals(false)
	if avant != [inventaire, equipement, reserve, case_main, tenue, gourde]:
		inventaire_change.emit()
		equipement_change.emit()
	besoins_change.emit()


func recevoir_sac(d: Dictionary) -> void:
	for cle in ["inventaire", "equipement", "tenue", "gourde", "reserve"]:
		if d.get(cle) is Dictionary:
			var ici: Dictionary = get(cle)
			ici.clear()
			ici.merge(d[cle])
	garde_sac = Conservation.relire(d.get("garde_sac", garde_sac))
	garde_reserve = Conservation.relire(d.get("garde_reserve", garde_reserve))
	case_main = str(d.get("case_main", case_main))
	inventaire_change.emit()
	equipement_change.emit()


func _prevenir_hote(nom: String, args: Array) -> void:
	if invite:
		pour_hote.emit(nom, args, true)


# ------------------------------------------------------------------ stock
## Deux endroits (demande d'Axel du 21/12) : le sac du meneur (« inventaire »), limité en poids, et la
## réserve du camp (« reserve »), rangée dans les zones de stockage. Au camp, le joueur se sert des
## deux sans y penser (fabriquer, bâtir, cuisiner) ; au loin, il n'a que son sac.
var au_camp := false               # le meneur est à portée des réserves (tenu à jour par scripts/camp.gd)
var capacite_reserve := 0.0        # poids que tiennent les zones de stockage ; 0 : aucune (idem)
## Pour qui l'on compte : "" le joueur ; "tribu" un villageois ou un bâtiment, qui ne touche qu'à la
## réserve (au sac tant qu'il n'y a pas de réserve) ; "tout" les deux, où que soit le meneur.
var portee_stock := ""
## Quand on gouverne, ses ateliers prennent aussi les matières de la cité, après le sac et la réserve : vrai le
## temps qu'une fenêtre où l'on fabrique est ouverte (hud._remplir). Une ville pleine de bois refusait
## d'étayer sa houillère, faute de bois chez les dix membres de la tribu (longue partie du 27/12).
var cite_sert := false


func _dans_la_cite(id: String) -> int:
	return int(cite.get("stock", {}).get(id, 0.0)) if cite_sert and portee_stock == "" else 0


func quantite(id: String) -> int:
	if creatif and portee_stock != "tribu" and Donnees.ressources.has(id):
		return maxi(quantite_sac(id), int(Donnees.creatif["quantite"]))
	if portee_stock == "tribu" and capacite_reserve > 0.0:
		return int(reserve.get(id, 0))
	if portee_stock == "tout" or (portee_stock == "" and (au_camp or cite_sert)):
		return int(inventaire.get(id, 0)) + int(reserve.get(id, 0)) + _dans_la_cite(id)
	return int(inventaire.get(id, 0))


## Dans le sac seulement : l'outil qu'on tient, le radeau qu'on met à l'eau.
func quantite_sac(id: String) -> int:
	return int(inventaire.get(id, 0))


## Tout ce dont on dispose ici (mêmes règles que quantite) : {id: nombre}. À lire, pas à modifier.
func stock() -> Dictionary:
	if portee_stock == "tribu" and capacite_reserve > 0.0:
		return reserve
	if portee_stock == "" and cite_sert:
		var t := tout_le_stock().duplicate()
		for id in cite.get("stock", {}):
			t[id] = int(t.get(id, 0)) + _dans_la_cite(id)
		return t
	if portee_stock == "tout" or (portee_stock == "" and au_camp):
		return tout_le_stock()
	return inventaire


## Le sac et la réserve réunis, où que soit le meneur.
func tout_le_stock() -> Dictionary:
	if reserve.is_empty():
		return inventaire
	var t := inventaire.duplicate()
	for id in reserve:
		t[id] = int(t.get(id, 0)) + int(reserve[id])
	return t


## Quantité disponible pour un coût : la ressource elle-même et, si id nomme une famille
## (« baies »), tous ses membres (mûres, framboises…).
func disponible(id: String) -> int:
	var n := quantite(id)
	for r in stock():
		if r != id and Donnees.famille(r) == id:
			n += quantite(r)
	return n


func possede(cout: Dictionary) -> bool:
	if creatif:
		return true
	for id in cout:
		if disponible(id) < int(cout[id]):
			return false
	return true


func manquants(cout: Dictionary) -> String:
	var m := {}
	for id in cout:
		if disponible(id) < int(cout[id]):
			m[id] = int(cout[id]) - disponible(id)
	return Donnees.texte_cout(m)


## Ce qu'on prend vraiment au stock pour payer cout : une famille se paie d'abord avec la
## ressource générique, puis avec ses membres les moins nourrissants.
func detail_cout(cout: Dictionary) -> Dictionary:
	var pris := {}
	for id in cout:
		var reste := int(cout[id])
		var membres_f := [[0, id]]
		for r in stock():
			if r != id and Donnees.famille(r) == id:
				membres_f.append([1 + int(Donnees.ressources[r].get("aliment", {}).get("nourriture", 0)), r])
		membres_f.sort()
		for mf in membres_f:
			var k := mini(reste, quantite(mf[1]) - int(pris.get(mf[1], 0)))
			if k > 0:
				pris[mf[1]] = int(pris.get(mf[1], 0)) + k
				reste -= k
	return pris


func retirer(cout: Dictionary) -> bool:
	if creatif:
		return true                  # tout est sans fin
	if not possede(cout):
		return false
	var pris := detail_cout(cout)
	# le joueur vide d'abord son sac ; la tribu puise d'abord dans la réserve
	var lieux: Array = [inventaire, reserve] if portee_stock == "" else [reserve, inventaire]
	if portee_stock == "tribu" and capacite_reserve > 0.0:
		lieux = [reserve]
	elif portee_stock != "tout" and not au_camp and not cite_sert:
		lieux = [inventaire]
	for id in pris:
		var reste := int(pris[id])
		for lieu in lieux:
			reste -= _oter(lieu, id, reste)
		if reste > 0 and _dans_la_cite(id) >= reste:
			cite["stock"][id] = float(cite["stock"][id]) - reste
	inventaire_change.emit()
	return true


## L'âge des aliments d'un endroit, ou null si on ne le suit pas là.
func _garde_de(lieu: Dictionary):
	if is_same(lieu, inventaire):
		return garde_sac
	return garde_reserve if is_same(lieu, reserve) else null


## Ôte au plus n unités de id du sac ou de la réserve ; renvoie ce qui a été ôté.
func _oter(lieu: Dictionary, id: String, n: int) -> int:
	var k := mini(n, int(lieu.get(id, 0)))
	if k <= 0:
		return 0
	var garde = _garde_de(lieu)
	if garde != null:
		Conservation.accorder(garde, lieu, id)
	lieu[id] = int(lieu[id]) - k
	if garde != null:
		Conservation.accorder(garde, lieu, id)      # le plus vieux part d'abord
	if int(lieu[id]) <= 0:
		lieu.erase(id)
		if is_same(lieu, inventaire):
			_retirer_de_l_equipement(id)
			_oter_disparu(id)
	return k


## Range un gain : la récolte d'un villageois et ce que produit le camp vont à la réserve ; ce que
## prend le joueur va au sac et, au camp, ce qui n'y tient plus passe à la réserve. Rien ne se perd :
## loin du camp, ce qu'on vient de fabriquer alourdit le sac au-delà de sa limite. « ages » : la garde de
## ce gain (scripts/conservation.gd) quand il a déjà passé du temps ailleurs ; sinon il est frais.
func ajouter(gain: Dictionary, ages: Dictionary = {}) -> void:
	for id in gain:
		var n := int(gain[id])
		if n < 0:
			retirer({id: mini(-n, quantite(id))})
		if n <= 0:
			continue
		if not ressources_connues.has(id):
			ressources_connues[id] = false      # une page de plus au livre des ressources
		var vieux: Array = Conservation.plus_vieux(ages, id, n)
		# un atelier de la cité livre à la réserve : dans le sac du souverain, chantiers et fusées ne le trouvaient pas
		if portee_stock == "tribu" and capacite_reserve > 0.0 or portee_stock == "" and cite_sert:
			_entrer(reserve, id, n, vieux)
			continue
		var au_sac := mini(n, place_au_sac(id)) if au_camp else n
		if au_sac > 0:
			_entrer(inventaire, id, au_sac, Conservation.plus_vieux({id: vieux}, id, au_sac))
			_equiper_si_utile(id)
			_porter_si_utile(id)
		if n > au_sac:
			_entrer(reserve, id, n - au_sac, vieux if au_sac == 0 else [])
	inventaire_change.emit()
	if acteur != 0:
		pour_un_joueur.emit(acteur, "gain", gain.duplicate())
		return
	ressources_gagnees.emit(gain)


## Pose n unités de id quelque part, avec l'âge qu'elles ont déjà (le reste est frais).
func _entrer(lieu: Dictionary, id: String, n: int, lots: Array = []) -> void:
	var garde = _garde_de(lieu)
	if garde != null and not lots.is_empty():
		Conservation.accorder(garde, lieu, id)
		Conservation.poser(garde, id, lots)
	lieu[id] = int(lieu.get(id, 0)) + n


# ------------------------------------------------------------------ poids du sac
func portage() -> Dictionary:
	return Donnees.inventaire.get("portage", {})


## Poids d'une unité : celui de la ressource, sinon de sa famille, sinon le poids par défaut.
func poids(id: String) -> float:
	if creatif:
		return 0.0                   # le sac ne pèse rien : on y met ce qu'on veut
	var t: Dictionary = portage().get("poids", {})
	return float(t.get(id, t.get(Donnees.famille(id), portage().get("poids_defaut", 0.5))))


func poids_de(q: Dictionary) -> float:
	var p := 0.0
	for id in q:
		p += poids(id) * int(q[id])
	return p


func poids_sac() -> float:
	return poids_de(inventaire)


## Ce que le meneur peut porter : sa force, le contenant qu'il a au dos (le panier), l'aide des
## adultes qui le suivent tant que la tribu n'a pas de camp, et les savoirs (« capacite_sac »).
func capacite_sac() -> float:
	var p := portage()
	var c := float(p.get("base", 30))
	var contenant := 0.0
	for id in p.get("contenants", {}):
		if _sur_soi(id):
			contenant = maxf(contenant, float(p["contenants"][id]))
	c += contenant
	if not gestion_tribu:
		var adultes := 0 if not diriges.is_empty() else -1      # sans compter les joueurs : ils portent leur sac
		for m in membres:
			if est_adulte(m) and not diriges.has(int(m["id"])):
				adultes += 1
		c += float(p.get("par_adulte_nomade", 0)) * maxi(0, adultes)
	return c * Technologies.modificateur("capacite_sac")


func poids_libre() -> float:
	return capacite_sac() - poids_sac()


## Combien d'unités de id tiennent encore dans le sac.
func place_au_sac(id: String) -> int:
	return maxi(0, int(floor(poids_libre() / maxf(0.01, poids(id)) + 0.001)))


func trop_charge() -> bool:
	return poids_sac() > capacite_sac() + 0.01


func place_reserve() -> float:
	return maxf(0.0, capacite_reserve - poids_de(reserve))


## Peut-on prendre ce gain ? Le joueur, s'il tient au sac (ou à la réserve quand il est au camp) ; un
## villageois, s'il tient à la réserve ; il rapporte toujours de quoi manger.
func peut_porter(gain: Dictionary) -> bool:
	if portage().is_empty() or gain.is_empty():
		return true
	if portee_stock == "tribu" and capacite_reserve > 0.0:
		for id in gain:
			if Donnees.ressources.get(id, {}).has("aliment"):
				return true
		return poids_de(gain) <= place_reserve() + 0.01
	var p := poids_de(gain)
	return p <= poids_libre() + 0.01 or (au_camp and p <= maxf(0.0, poids_libre()) + place_reserve() + 0.01)


## Du sac à la réserve : au plus n unités de id, dans la limite de la place. Renvoie le nombre rangé.
func deposer(id: String, n: int, sans_limite := false) -> int:
	if capacite_reserve <= 0.0:
		return 0
	var k := mini(n, quantite_sac(id))
	if not sans_limite:
		k = mini(k, int(floor(place_reserve() / maxf(0.01, poids(id)) + 0.001)))
	if k <= 0:
		return 0
	Conservation.accorder(garde_sac, inventaire, id)
	var ages := Conservation.plus_vieux(garde_sac, id, k)
	_oter(inventaire, id, k)
	_entrer(reserve, id, k, ages)
	_prevenir_hote("deposer", [id, k, sans_limite])
	inventaire_change.emit()
	return k


## De la réserve au sac : au plus n unités de id, dans la limite du poids. Renvoie le nombre pris.
func reprendre(id: String, n: int) -> int:
	Conservation.accorder(garde_reserve, reserve, id)
	var ages := Conservation.plus_vieux(garde_reserve, id, mini(n, place_au_sac(id)))
	var k := _oter(reserve, id, mini(n, place_au_sac(id)))
	if k > 0:
		_entrer(inventaire, id, k, ages)
		_equiper_si_utile(id)
		_porter_si_utile(id)
		_prevenir_hote("reprendre", [id, k])
		inventaire_change.emit()
	return k


## Ce qu'on garde sur soi en vidant son sac : outils, vêtements et ce que nomme « garde_au_sac ».
func se_garde(id: String) -> bool:
	return est_outil(id) or se_porte(id) != "" or id in portage().get("garde_au_sac", [])


## Vide le sac dans la réserve d'un seul geste. Renvoie ce qui a été rangé.
func tout_deposer(sans_limite := false) -> Dictionary:
	var fait := {}
	for id in inventaire.keys():
		if not se_garde(id):
			var k := deposer(id, quantite_sac(id), sans_limite)
			if k > 0:
				fait[id] = k
	return fait


## L'âge des n plus vieux de id dans le sac, pour ce qui le reçoit.
func ages_du_sac(id: String, n: int) -> Array:
	Conservation.accorder(garde_sac, inventaire, id)
	return Conservation.plus_vieux(garde_sac, id, n)


## Pose à terre au plus n unités de id (hors du camp, pour s'alléger). Renvoie le nombre posé.
func lacher(id: String, n: int) -> int:
	var k := _oter(inventaire, id, n)
	if k > 0:
		inventaire_change.emit()
	return k


## Jette pour de bon n unités de id prises au sac (jamais ce qu'on porte sur soi). Renvoie le nombre jeté.
func jeter(id: String, n: int) -> int:
	var k := _oter(inventaire, id, mini(n, quantite_libre(id)))
	if k > 0:
		_prevenir_hote("jeter", [id, k])
		inventaire_change.emit()
	return k


# ------------------------------------------------------------------ tenue
## Les emplacements du corps (data/inventaire.json « tenue ») que le joueur connaît déjà.
func emplacements_tenue() -> Array:
	return Donnees.inventaire.get("tenue", {}).get("emplacements", []).filter(func(e):
		return not e.get("des_connu", false) or ressources_connues.keys().any(func(id): return se_porte(id) == e["id"]))


## Emplacement du corps où se porte une ressource, "" si elle ne se porte pas.
func se_porte(id: String) -> String:
	return str(Donnees.ressources.get(id, {}).get("se_porte", ""))


func est_porte(id: String) -> bool:
	return se_porte(id) != "" and tenue.get(se_porte(id), "") == id and quantite_sac(id) > 0


## Au dos ou dans la barre : le panier sert dans les deux cas, pas roulé au fond du sac.
func _sur_soi(id: String) -> bool:
	return est_porte(id) or est_equipe(id)


## Ce qu'il y a au sac sans compter ce qu'on porte sur soi.
func quantite_libre(id: String) -> int:
	return quantite_sac(id) - (1 if est_porte(id) else 0)


## Enfiler une chose du sac ; ce qui était à cet emplacement retourne au sac. Vrai si c'est fait.
func porter(id: String) -> bool:
	if se_porte(id) == "" or est_porte(id) or quantite_sac(id) <= 0:
		return false
	tenue[se_porte(id)] = id
	if quantite_libre(id) <= 0 and emplacement_de(id) != "":
		equipement.erase(emplacement_de(id))
	_prevenir_hote("porter", [id])
	equipement_change.emit()
	return true


## Enlever ce qu'on porte à cet emplacement : cela retourne au sac.
func enlever(e: String) -> bool:
	if not tenue.erase(e):
		return false
	_prevenir_hote("enlever", [e])
	equipement_change.emit()
	return true


func _oter_disparu(id: String) -> void:
	if tenue.get(se_porte(id), "") == id:
		tenue.erase(se_porte(id))
		equipement_change.emit()


## Ce qu'on vient d'obtenir s'enfile seul si la place est libre, ou s'il va mieux au climat du moment.
func _porter_si_utile(id: String) -> void:
	var e := se_porte(id)
	if e != "" and not est_porte(id) and (not tenue.has(e) or vetement_conseille() == id):
		tenue[e] = id
		equipement_change.emit()


## Le vêtement du sac qui protégerait mieux le meneur du climat du moment, "" s'il est au mieux.
func vetement_conseille() -> String:
	var clim: Dictionary = climat_membres.get(acteur if acteur != 0 else id_meneur(), {})
	var choix := ""
	var gain := 0
	for id in inventaire:
		var v := vetement(id)
		if v.is_empty() or est_porte(id):
			continue
		var actuel := vetement(str(tenue.get(se_porte(id), "")))
		var g := 0
		for type in clim:
			var autres := 0
			for x in tenue.values():
				autres += int(vetement(x).get(type, 0))
			autres -= int(actuel.get(type, 0))
			g += mini(int(clim[type]), autres + int(v.get(type, 0))) - mini(int(clim[type]), autres + int(actuel.get(type, 0)))
		if g > gain:
			gain = g
			choix = id
	return choix


## Ce qu'apportent les choses portées par celui qui agit (bloc « porte ») : lunettes, colliers.
func modificateur_porte(cle: String) -> float:
	var f := 1.0
	for id in tenue.values():
		if est_porte(id):
			f *= float(Donnees.ressources[id].get("porte", {}).get("modificateurs", {}).get(cle, 1.0))
	return f


## Parures du meneur : la tribu, fière de lui, va un peu mieux chaque jour.
func parure_portee() -> float:
	var n := 0.0
	for id in tenue.values():
		if est_porte(id):
			n += float(Donnees.ressources[id].get("porte", {}).get("bonus_etat_jour", 0))
	return n


# ------------------------------------------------------------------ gourde
## La gourde pendue au cou (demande d'Axel, 24/12 : « et on peut boire dans la gourde »), "" sans gourde.
func gourde_portee() -> String:
	for id in tenue.values():
		if est_porte(id) and Donnees.ressources[id].has("gourde"):
			return id
	return ""


func _conf_gourde() -> Dictionary:
	return Donnees.ressources.get(gourde_portee(), {}).get("gourde", {})


## Gorgées qui restent : jamais plus que n'en tient la gourde portée.
func gorgees() -> int:
	return mini(int(gourde.get("gorgees", 0)), int(_conf_gourde().get("gorgees", 0)))


## Boire à une rivière, un puits ou un trou d'eau remplit la gourde de celui qui boit.
func remplir_gourde(membre_id: int) -> void:
	var plein := int(_conf_gourde().get("gorgees", 0))
	if plein <= 0 or membre_id != (acteur if acteur != 0 else id_meneur()) or gorgees() >= plein:
		return
	gourde["gorgees"] = plein
	dire(str(Donnees.inventaire["tenue"]["message_gourde_pleine"]))
	equipement_change.emit()


## Une gorgée. Au feu de la tribu la soif est commune : la gorgée donne alors seulement un pas plus vif.
## Renvoie faux si elle est vide ou si l'on n'a pas soif.
func boire_gourde() -> bool:
	var c := _conf_gourde()
	var m := membre(acteur if acteur != 0 else id_meneur())
	if c.is_empty() or m.is_empty():
		return false
	if gorgees() <= 0:
		refuser_pour("gourde_vide")
		return false
	var plein := gestion_tribu or creatif or float(m["besoins"].get("eau", 0.0)) >= float(Donnees.besoin("eau")["max"]) * 0.98
	if plein and allure_gourde() > 1.0:
		refuser_pour("pas_soif")
		return false
	_prevenir_hote("boire_gourde", [])
	if not creatif:
		gourde["gorgees"] = gorgees() - 1
	gourde["vif"] = temps_jeu + float(c.get("allure_s", 0))
	appliquer_besoins(c.get("effet_besoins", {}), int(m["id"]))
	equipement_change.emit()
	return true


## Désaltéré, on marche d'un pas plus vif.
func allure_gourde() -> float:
	return float(_conf_gourde().get("allure", 1.0)) if temps_jeu < float(gourde.get("vif", 0.0)) else 1.0


# ------------------------------------------------------------------ barre d'inventaire
## Ids des cases de la barre du bas (data/inventaire.json « barre »), de gauche à droite.
func emplacements() -> Array:
	var ids: Array = []
	for i in int(Donnees.inventaire.get("barre", {}).get("cases", 8)):
		ids.append("case%d" % (i + 1))
	return ids


func est_outil(id: String) -> bool:
	return Donnees.ressources.get(id, {}).has("outil")


func est_aliment(id: String) -> bool:
	return Donnees.ressources.get(id, {}).get("aliment") != null


func _rang(id: String) -> int:
	return int(Donnees.ressources.get(id, {}).get("outil", {}).get("rang", 0))


func _gestes(id: String) -> Array:
	return Donnees.ressources.get(id, {}).get("outil", {}).get("gestes", [])


## Cette ressource est-elle dans la barre (en main ou à portée de main) ?
func est_equipe(id: String) -> bool:
	return id in equipement.values() and quantite_sac(id) > 0


## Un outil pour ce geste est-il dans le stock (dans la barre ou au fond du sac) ?
func possede_outil_pour(geste: String) -> bool:
	for id in inventaire:
		if geste in _gestes(id) and quantite_sac(id) > 0:
			return true
	return false


## Un outil de la barre qui sert à ce geste, celui en main d'abord.
func outil_equipe_pour(action: String) -> String:
	if en_main_pour(action) != "":
		return en_main()
	for e in emplacements():
		var id: String = equipement.get(e, "")
		if id != "" and quantite_sac(id) > 0 and action in _gestes(id):
			return id
	return ""


## Ce qu'on tient : la ressource de la case choisie, "" à mains nues. Demande d'Axel (20/12) :
## l'outil qu'exige une action doit être EN MAIN, pas seulement dans la barre.
func en_main() -> String:
	var id: String = equipement.get(case_main, "")
	return id if id != "" and quantite_sac(id) > 0 else ""


func est_en_main(id: String) -> bool:
	return id != "" and en_main() == id


## L'outil en main s'il sert à ce geste, sinon "".
func en_main_pour(action: String) -> String:
	var id := en_main()
	return id if id != "" and action in _gestes(id) else ""


## Le geste que dit l'outil tenu (« vise_px » de data/inventaire.json : le harpon en main, on veut
## pêcher), ou "" ; et jusqu'où la touche d'action lui cherche une cible.
func geste_vise() -> String:
	var g: Dictionary = Donnees.inventaire.get("gestes_outilles", {})
	for action in g:
		if g[action] is Dictionary and g[action].has("vise_px") and en_main_pour(action) != "":
			return action
	return ""


func portee_visee(action: String) -> float:
	return float(Donnees.inventaire["gestes_outilles"][action]["vise_px"]) if action != "" else 0.0


## Refus d'une action faute d'outil en main : où est l'outil (« barre », « sac », « reserve ») dit
## quoi faire (data/inventaire.json « message_outil_* »).
func outil_pas_en_main(ou: String) -> Dictionary:
	essayer("echec:outil_au_sac")
	var cle: String = {"barre": "message_outil_barre", "reserve": "message_outil_reserve"}.get(ou, "message_outil_au_sac")
	return {"ok": false, "outil": ou, "raison": Donnees.inventaire.get(cle, Langue.t("Il faut prendre l'outil en main."))}


## L'outil qu'il faut pour ce geste (ou cet outil précis) est-il prêt ? Le meneur doit le tenir en
## main ; un villageois qui travaille seul peut le prendre dans la barre.
func outil_pret(action: String, id := "", meneur := true) -> bool:
	if meneur:
		return (id != "" and est_en_main(id)) or en_main_pour(action) != ""
	return (id != "" and est_equipe(id)) or outil_equipe_pour(action) != ""


## Un outil qui sert sans être tenu, porté au dos (bloc « outil.porte » = "dos") : le panier.
func _sert_porte(id: String) -> bool:
	return str(Donnees.ressources.get(id, {}).get("outil", {}).get("porte", "")) == "dos"


## Où est l'outil qu'il faudrait pour ce geste (ou cet outil précis) : "main", "barre" (sous la
## main mais pas choisi), "sac", "reserve", ou "" si on n'en a pas.
func ou_est_outil(action: String, id := "") -> String:
	if (id != "" and est_en_main(id)) or en_main_pour(action) != "":
		return "main"
	if (id != "" and est_equipe(id)) or outil_equipe_pour(action) != "":
		return "barre"
	if (id != "" and quantite_sac(id) > 0) or possede_outil_pour(action):
		return "sac"
	if au_camp:
		for r in reserve:
			if r == id or action in _gestes(r):
				return "reserve"
	return ""


## Ce que les outils apportent à un geste, d'après leur bloc « outil.effets.<action> » :
## durée (facteur, le meilleur outil l'emporte), rendement (facteur sur la récolte, idem) et bonus
## (ressources en plus, cumulées). Compte l'outil EN MAIN, plus ceux qui servent portés au dos (le
## panier) ; jamais un outil de travail resté dans la barre ou au sac (règle d'Axel du 20/12).
## gros : une grosse prise (« gros » de l'objet), l'affaire de l'hameçon, trop lourde pour le filet.
## categorie : ce qu'on récolte ; un outil peut n'aider que certaines choses (« sur » : le bâton à fouir et les racines).
func effet_outils(action: String, gros := false, categorie := "") -> Dictionary:
	var r := {"duree": 1.0, "rendement": 1.0, "bonus": {}}
	var main := en_main()
	for id in inventaire:
		if quantite_sac(id) <= 0 or (id != main and not (_sert_porte(id) and _sur_soi(id))):
			continue
		var ef: Dictionary = Donnees.ressources.get(id, {}).get("outil", {}).get("effets", {}).get(action, {})
		if ef.is_empty() or ef.has("sur") and not (categorie in ef["sur"]):
			continue
		r["duree"] = minf(r["duree"], float(ef.get("duree", 1.0)))
		r["rendement"] = maxf(r["rendement"], float(ef.get("rendement_gros" if gros and ef.has("rendement_gros") else "rendement", 1.0)))
		for b in ef.get("bonus", {}):
			r["bonus"][b] = int(r["bonus"].get(b, 0)) + int(ef["bonus"][b])
	return r


## Case de la barre où est une ressource, "" si elle est au fond du sac.
func emplacement_de(id: String) -> String:
	for e in equipement:
		if equipement[e] == id:
			return e
	return ""


## Choisir une case de la barre : ce qu'elle contient passe en main (rien, si elle est vide).
func choisir_case(e: String) -> void:
	if e == case_main or not (e in emplacements()):
		return
	case_main = e
	_prevenir_hote("choisir_case", [e])
	equipement_change.emit()


## Case suivante (sens 1) ou précédente (-1), en boucle : la molette de la souris.
func case_suivante(sens: int) -> void:
	var cases := emplacements()
	choisir_case(cases[posmod(cases.find(case_main) + sens, cases.size())])


## Prendre en main une ressource du sac (outil, vivre, matériau). Déjà dans la barre, on choisit sa
## case ; sinon elle va dans une case libre (celle en main d'abord), ou à la place de ce qu'on tient,
## qui retourne au fond du sac.
func equiper(id: String) -> void:
	if quantite_sac(id) <= 0 and au_camp:
		reprendre(id, 1)
	if quantite_sac(id) <= 0:
		return
	var e := emplacement_de(id)
	if e == "":
		e = _case_libre()
		if e == "":
			e = case_main
		equipement[e] = id
	if est_porte(id) and quantite_libre(id) <= 0:
		tenue.erase(se_porte(id))       # le seul qu'on a : on l'enlève pour le tenir
	case_main = e
	_prevenir_hote("equiper", [id])
	if est_outil(id):
		essayer("fait:equiper")
	equipement_change.emit()


## Mode créatif : la chose apparaît au sac, en main ou sur soi (scripts/fenetre_creatif.gd).
func mettre(id: String) -> void:
	if not creatif or not Donnees.ressources.has(id):
		return
	_prevenir_hote("mettre", [id])
	inventaire[id] = maxi(quantite_sac(id), 1 if est_outil(id) or se_porte(id) != "" else int(Donnees.creatif["quantite"]))
	if se_porte(id) != "":
		tenue[se_porte(id)] = id
	else:
		var e := emplacement_de(id)
		if e == "":
			e = _case_libre()
			if e == "":
				e = case_main
			equipement[e] = id
		case_main = e
	inventaire_change.emit()
	equipement_change.emit()


## Mettre une ressource dans une case précise ; si elle était déjà dans la barre, les deux cases
## échangent leur contenu.
func ranger_en_case(id: String, e: String) -> void:
	if quantite_sac(id) <= 0 or not (e in emplacements()):
		return
	var avant := emplacement_de(id)
	if avant == e:
		return
	if avant != "":
		if equipement.has(e):
			equipement[avant] = equipement[e]
		else:
			equipement.erase(avant)
	equipement[e] = id
	if est_porte(id) and quantite_libre(id) <= 0:
		tenue.erase(se_porte(id))
	_prevenir_hote("ranger_en_case", [id, e])
	equipement_change.emit()


## Envoyer une chose du sac dans une case libre de la barre, sans rien en chasser. Renvoie la case où
## elle est (la sienne si elle y était déjà), "" si la barre est pleine.
func envoyer_dans_la_barre(id: String) -> String:
	var e := emplacement_de(id)
	if e == "" and quantite_sac(id) > 0:
		e = _case_libre(est_aliment(id))
		if e != "":
			ranger_en_case(id, e)
	return e


## Première case libre : celle en main si elle est vide, sinon de gauche à droite (les vivres se
## rangent depuis la droite, pour laisser la gauche aux outils).
func _case_libre(depuis_la_droite := false) -> String:
	var cases := emplacements()
	if depuis_la_droite:
		cases.reverse()
	elif not equipement.has(case_main):
		return case_main
	for e in cases:
		if not equipement.has(e):
			return e
	return ""


## Un outil qu'on vient de fabriquer se prend en main : on l'a déjà entre les doigts, et c'est pour
## s'en servir. Sauf s'il sert porté (le panier), ou si l'outil tenu fait déjà mieux le même geste.
func prendre_en_main_neuf(produit: Dictionary) -> void:
	for id in produit:
		if int(produit[id]) <= 0 or not est_outil(id) or _sert_porte(id) or est_en_main(id):
			continue
		var tenu := en_main()
		var mieux := false
		for g in _gestes(id):
			mieux = mieux or (g in _gestes(tenu) and _rang(tenu) >= _rang(id))
		if not mieux:
			equiper(id)


## Vider une case de la barre : ce qu'elle contenait reste au fond du sac.
func desequiper(emplacement: String) -> void:
	if equipement.erase(emplacement):
		_prevenir_hote("desequiper", [emplacement])
		equipement_change.emit()


## Une ressource épuisée quitte la barre ; après la dernière baie, un autre vivre du sac la remplace.
func _retirer_de_l_equipement(id: String) -> void:
	var e := emplacement_de(id)
	if e == "":
		return
	equipement.erase(e)
	if est_aliment(id):
		for autre in inventaire:
			if est_aliment(autre) and quantite_sac(autre) > 0 and emplacement_de(autre) == "":
				equipement[e] = autre
				break
	equipement_change.emit()


## Ce qu'on vient d'obtenir se range seul dans la barre s'il se tient et s'utilise : un outil dans
## une case libre (à défaut, à la place d'un moins bon du même geste, ou d'un vivre qu'on ne tient
## pas) ; un vivre dans une case libre, sans dépasser « barre.vivres_max » ; jamais un matériau.
func _equiper_si_utile(id: String) -> void:
	if emplacement_de(id) != "" or _sert_porte(id):
		return
	var e := ""
	if est_outil(id):
		e = _case_libre()
		if e == "":
			e = _case_a_ceder(id)
	elif est_aliment(id):
		var vivres := equipement.values().filter(est_aliment).size()
		if vivres < int(Donnees.inventaire.get("barre", {}).get("vivres_max", 3)):
			e = _case_libre(true)
	if e != "":
		equipement[e] = id
		equipement_change.emit()


## Barre pleine : la case qu'un nouvel outil peut prendre, "" s'il reste au fond du sac.
func _case_a_ceder(id: String) -> String:
	for e in emplacements():
		var o: String = equipement[e]
		if _rang(id) > _rang(o) and _gestes(id).any(func(g): return g in _gestes(o)):
			return e
	for e in emplacements():
		if e != case_main and not est_outil(equipement[e]):
			return e
	return ""


## Le meilleur outil de la barre pour un geste (id de ressource), "" s'il n'y en a pas.
func outil_pour(geste: String) -> String:
	var meilleur := ""
	for e in equipement:
		var id: String = equipement[e]
		if quantite_sac(id) > 0 and geste in _gestes(id) and (meilleur == "" or _rang(id) > _rang(meilleur)):
			meilleur = id
	return meilleur


func appliquer_besoins(effet: Dictionary, membre_id: int) -> void:
	var m := membre(membre_id)
	if m.is_empty():
		return
	for b in Donnees.besoins:
		var id: String = b["id"]
		if effet.has(id):
			m["besoins"][id] = clamp(float(m["besoins"].get(id, b["depart"])) + float(effet[id]), 0.0, float(b["max"]))
	besoins_change.emit()


## Ce vivre apporterait-il quelque chose à ce membre (un besoin qu'il comble n'est pas plein) ?
func repas_utile(membre_id: int, id: String) -> bool:
	var m := membre(membre_id)
	var al: Dictionary = Donnees.ressources.get(id, {}).get("aliment", {})
	for b in Donnees.besoins:
		if float(al.get(b["id"], 0)) > 0.0 and float(m.get("besoins", {}).get(b["id"], b["depart"])) < float(b["max"]) * 0.98:
			return true
	return false


## Le membre mange l'aliment le plus nourrissant du stock, en changeant de sorte d'un repas à
## l'autre quand il le peut (ou celui qu'on lui donne, « choisi ») : un repas différent du précédent donne en plus le bonus de
## data/alimentation.json (« variete.bonus_sante »). Renvoie le nom mangé ou "".
func manger(membre_id: int, choisi := "") -> String:
	_prevenir_hote("manger", [choisi])
	var m := membre(membre_id)
	var avant: String = str(m.get("dernier_repas", "")) if not m.is_empty() else ""
	var meilleur := ""
	var valeur := 0.0
	var autre := ""
	var valeur_autre := 0.0
	var vivres := stock().keys().filter(func(id): return est_aliment(id) and quantite(id) > 0)
	# de soi-même, on ne touche à la viande crue que s'il n'y a rien d'autre à se mettre sous la dent
	if not creatif:
		var surs := vivres.filter(func(id): return not rend_malade(id) and float(Donnees.ressources[id]["aliment"].get("nourriture", 0)) > 0.0)
		vivres = surs if not surs.is_empty() else vivres
	for id in vivres:
		var al: Dictionary = Donnees.ressources[id]["aliment"]
		var v := float(al.get("nourriture", 0))
		if v > valeur:
			valeur = v
			meilleur = id
		if id != avant and v > valeur_autre:
			valeur_autre = v
			autre = id
	if meilleur == "":
		return ""
	var va: Dictionary = Donnees.alimentation.get("variete", {})
	# une autre sorte, si elle nourrit au moins la part voulue du meilleur aliment
	if autre != "" and avant != "" and valeur_autre >= valeur * float(va.get("part_min", 0.5)):
		meilleur = autre
	if est_aliment(choisi) and quantite(choisi) > 0:
		meilleur = choisi
	retirer({meilleur: 1})
	appliquer_besoins(Donnees.ressources[meilleur]["aliment"], membre_id)
	if not m.is_empty():
		if avant != "" and meilleur != avant and va.has("bonus_sante"):
			appliquer_besoins({"sante": float(va["bonus_sante"])}, membre_id)
		m["dernier_repas"] = meilleur
		_apres_repas(m, meilleur)
	signaler("repas_mange")
	return Donnees.nom_ressource(meilleur)


## Bonus d'état de la tribu pour une journée où elle a mangé n sortes d'aliments.
func bonus_variete(n: int) -> float:
	var va: Dictionary = Donnees.alimentation.get("variete", {})
	if va.is_empty() or n < int(va.get("sortes_min", 3)):
		return 0.0
	return minf(float(va.get("bonus_max", 4.0)), float(n - int(va.get("sortes_min", 3)) + 1) * float(va.get("bonus_par_sorte", 1.0)))


# ------------------------------------------------------------------ sauvegarde
## Les naissances sont gardées en secondes de jeu : si la durée d'une année a changé depuis la
## sauvegarde, on recale chaque naissance pour garder l'âge en années (sinon le héros d'une partie
## commencée à 96 s par an se réveille enfant à 360 s par an et ne peut plus rien faire).
func _reprendre_ages(d: Dictionary) -> void:
	var p := _pop()
	var annee := float(p["duree_annee_s"])
	var ancienne := float(d.get("duree_annee_s", 0.0))
	if ancienne <= 0.0:
		# sauvegarde d'avant ce réglage : le fondateur, arrivé adulte, ne peut pas paraître plus jeune
		# que l'âge de départ ; s'il le paraît, c'est une partie comptée à l'ancienne durée
		ancienne = annee
		if not membres.is_empty() and age(membres[0]) < float(p["age_depart"][0]):
			ancienne = float(p.get("duree_annee_s_ancienne", annee))
	if is_equal_approx(ancienne, annee):
		return
	for m in membres:
		var ans := (temps_jeu - float(m["naissance"])) / ancienne
		m["naissance"] = temps_jeu - ans * annee


func vers_dict() -> Dictionary:
	return {"graine": graine, "version_monde": version_monde, "temps_jeu": temps_jeu, "inventaire": inventaire.duplicate(),
		"reserve": reserve.duplicate(), "garde_sac": garde_sac.duplicate(true), "garde_reserve": garde_reserve.duplicate(true), "cite": cite.duplicate(true),
		"membres": membres.duplicate(true), "prochain_id": prochain_id, "attente_naissance": _attente_naissance,
		"gestion_tribu": gestion_tribu, "etat_tribu": etat_tribu, "perte_du_jour": perte_du_jour, "aubes_au_camp": aubes_au_camp, "jour": jour,
		"recettes_connues": recettes_connues.keys(), "ressources_connues": ressources_connues.duplicate(), "evenements_vus": evenements_vus.keys(), "equipement": equipement.duplicate(), "tenue": tenue.duplicate(), "gourde": gourde.duplicate(),
		"case_main": case_main, "tri_ramassage": tri_ramassage.duplicate(), "munitions": true, "guide": guide.duplicate(true), "joueurs": joueurs.duplicate(), "sacs": sacs.duplicate(true), "duree_annee_s": float(_pop()["duree_annee_s"]),
		"creatif": creatif, "monde_creatif": monde_creatif.duplicate()}


## Une partie d'avant les flèches (23/12) : l'arc en avait toujours, chacun en reçoit une provision, et
## la réserve aussi pour les chasseurs de la tribu.
func _offrir_munitions() -> void:
	for id in Donnees.ressources:
		var m: Dictionary = Chasse.munition(id)
		if m.is_empty():
			continue
		var don := {str(m["ressource"]): int(m.get("offertes", 0))}
		var lieux: Array = sacs.values().map(func(s): return s["inventaire"]) + [inventaire]
		if gestion_tribu and inventaire.has(id) and not reserve.has(id):
			reserve.merge(don)
		for lieu in lieux + [reserve]:
			if int(lieu.get(id, 0)) > 0:
				lieu.merge(don)


## La barre d'une sauvegarde ; avant elle (22/12), un outil était en main et un autre à la ceinture.
func _reprendre_barre(d: Dictionary) -> Dictionary:
	var r := {}
	for e in d:
		r[{"main": "case1", "ceinture": "case2"}.get(str(e), str(e))] = str(d[e])
	return r


func depuis_dict(d: Dictionary) -> void:
	graine = int(d["graine"])
	version_monde = int(d.get("version_monde", 1))
	creatif = bool(d.get("creatif", false))
	monde_creatif = d.get("monde_creatif", {}).duplicate()
	temps_jeu = float(d["temps_jeu"])
	inventaire.clear()
	for id in d["inventaire"]:
		inventaire[id] = int(d["inventaire"][id])
	# une partie d'avant la réserve n'en a pas : son sac se videra au camp (scripts/camp.gd)
	reserve.clear()
	for id in d.get("reserve", {}):
		reserve[str(id)] = int(d["reserve"][id])
	# une partie d'avant l'usure des vivres : tout y est frais
	garde_sac = Conservation.relire(d.get("garde_sac", {}))
	garde_reserve = Conservation.relire(d.get("garde_reserve", {}))
	_vieilli_a = temps_jeu
	_pertes = {}
	_annonce_perte = 0.0
	cite = d.get("cite", {}).duplicate(true)
	if not invite:                 # chez un invité, camp.maj_reserve les tient à jour
		au_camp = false
		capacite_reserve = 0.0
	portee_stock = ""
	membres = d["membres"].duplicate(true)
	for m in membres:
		m["id"] = int(m["id"])
		m["variante"] = int(m["variante"])
	_reprendre_ages(d)
	prochain_id = int(d["prochain_id"])
	_attente_naissance = float(d.get("attente_naissance", 0.0))
	gestion_tribu = bool(d.get("gestion_tribu", false))
	etat_tribu = float(d.get("etat_tribu", 0.0))
	perte_du_jour = float(d.get("perte_du_jour", 0.0))
	aubes_au_camp = int(d.get("aubes_au_camp", 99 if gestion_tribu else 0))      # ancienne partie : plus de grâce
	jour = int(d.get("jour", 0))
	recettes_connues.clear()
	for id in d.get("recettes_connues", []):
		recettes_connues[str(id)] = true
	# à plusieurs, les pages déjà vues ici le restent quand l'hôte envoie l'état de la partie
	var lues: Dictionary = ressources_connues.duplicate() if invite else {}
	ressources_connues.clear()
	for id in d.get("ressources_connues", {}):
		ressources_connues[str(id)] = bool(lues.get(str(id), false) if invite else d["ressources_connues"][id])
	evenements_vus.clear()
	for id in d.get("evenements_vus", []):
		evenements_vus[str(id)] = true
	if not invite:                 # à plusieurs, chacun choisit ce qu'il ramasse
		tri_ramassage = TriRamassage.relire(d.get("tri_ramassage", []))
	guide = d.get("guide", {}).duplicate(true)
	joueurs.clear()
	for j in d.get("joueurs", {}):
		joueurs[str(j)] = int(d["joueurs"][j])
	sacs.clear()
	for id in d.get("sacs", {}):
		var s := {"inventaire": {}, "equipement": _reprendre_barre(d["sacs"][id].get("equipement", {})),
			"case_main": str(d["sacs"][id].get("case_main", "case1"))}
		s["tenue"] = d["sacs"][id].get("tenue", {}).duplicate()
		s["garde"] = Conservation.relire(d["sacs"][id].get("garde", {}))
		s["gourde"] = d["sacs"][id].get("gourde", {}).duplicate()
		for x in d["sacs"][id].get("inventaire", {}):
			s["inventaire"][str(x)] = int(d["sacs"][id]["inventaire"][x])
		sacs[int(id)] = s
	if not d.has("munitions"):
		_offrir_munitions()
	equipement.clear()
	var barre := _reprendre_barre(d.get("equipement", {}))
	for e in barre:
		if quantite_sac(barre[e]) > 0:
			equipement[e] = barre[e]
	case_main = str(d.get("case_main", "case1"))
	gourde = d.get("gourde", {}).duplicate()
	tenue.clear()
	for e in d.get("tenue", {}):
		if quantite_sac(str(d["tenue"][e])) > 0:
			tenue[str(e)] = str(d["tenue"][e])
	# une partie d'avant les emplacements : on garde sur soi ce qu'on portait
	if not d.has("tenue"):
		for id in inventaire:
			_porter_si_utile(id)
	# une sauvegarde d'avant la barre : outils et vivres du sac s'y rangent seuls
	if not d.has("case_main"):
		for id in inventaire:
			_equiper_si_utile(id)
	equipement_change.emit()
	vivant = true
	en_cours = true
	inventaire_change.emit()
	besoins_change.emit()


## Une partie en créatif a son fichier à elle : jamais elle n'écrase la partie en survie.
func fichier_du_mode(en_creatif: bool) -> String:
	var base := FICHIER_SAUVEGARDE.trim_suffix(".json").trim_suffix("_creatif")
	return base + ("_creatif.json" if en_creatif else ".json")


func ecrire_sauvegarde(contenu: Dictionary) -> bool:
	if invite:
		return false
	contenu["version"] = VERSION_SAUVEGARDE
	var f := FileAccess.open(FICHIER_SAUVEGARDE, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(contenu))
	return true


func lire_sauvegarde() -> Dictionary:
	if not FileAccess.file_exists(FICHIER_SAUVEGARDE):
		return {}
	var f := FileAccess.open(FICHIER_SAUVEGARDE, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or int(d.get("version", 0)) != VERSION_SAUVEGARDE:
		return {}
	return d


func effacer_sauvegarde() -> void:
	if invite:
		return
	if FileAccess.file_exists(FICHIER_SAUVEGARDE):
		DirAccess.remove_absolute(FICHIER_SAUVEGARDE)
