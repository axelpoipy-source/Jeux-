extends SceneTree
## Joueur automatique d'équilibrage (demande d'Axel, 18/12 : « un agent qui teste le jeu en
## conditions réelles, le gameplay, l'équilibre, les ressources, et qui donne des informations
## pour équilibrer »).
##
## Il joue la vraie partie vue de dessus (scenes/carte.tscn), sans tricher :
##  - il boit, mange, dort, fuit vers le feu la nuit quand un prédateur rôde ;
##  - il ne connaît AUCUNE recette d'avance : il n'utilise que celles inscrites au livre
##    (pressenties ou trouvées) et cherche les autres en combinant sur la peau, comme un joueur.
##    Ce qu'il sait d'un objectif, c'est ce que l'interface montre (l'objectif à remplir, l'outil
##    montré au-dessus d'un objet) : quand un objectif demande une recette inconnue, il essaie en
##    priorité des combinaisons avec des ressources de ce que l'objectif évoque (comme un joueur
##    qui lit « Cuire un pot »), et corrige les quantités quand la peau répond « presque » ;
##  - il apprend les savoirs éclairés, remplit leurs objectifs, recrute, allume le feu de la tribu,
##    confie des tâches aux villageois, bâtit le camp, explore quand il ne trouve plus rien.
## Il mesure : moment de chaque savoir (éclairé, commencé, maîtrisé), recettes trouvées et nombre
## d'essais, temps passé à chercher chaque ressource, pénuries, besoins au plus bas, morts et
## causes, état de la tribu, stocks qui débordent, savoirs restés bloqués et pourquoi.
##
## Usage : godot --headless --fixed-fps 10 --path . -s tests/joueur_auto.gd -- \
##             graines=1,2,3 minutes=90 sortie=/chemin/dossier
##             jusqua=bronze : la partie s'arrête dès que ce savoir est maîtrisé
##             vise=alphabet : ce qui mène à ce savoir passe en premier, sans arrêter la partie
##             acquis=bronze : la partie commence avec ce savoir et tous ceux des époques d'avant
##             (mesurer un âge sans rejouer les précédents), au camp qu'aurait une tribu de quatre
## Les rapports (un JSON par graine, plus rapport.md) vont dans « sortie »
## (par défaut user://equilibrage). tests/equilibrage.sh lance tout et résume.

const ETATS := ["cachee", "eclairee", "en_apprentissage", "maitrisee"]
const PAS_DECISION := 0.4          # secondes de jeu entre deux décisions
const DUREE_ESSAI := 4.0           # un essai sur la peau prend quelques secondes au joueur
const ESSAIS_PAR_MINUTE := 3.0     # rythme d'essais à l'aveugle quand rien d'autre ne presse
const RELEVE_S := 30.0             # un relevé des stocks et besoins toutes les 30 s de jeu

var p: Node
var E: Node
var T: Node
var D: Node
var graines: Array = [1, 2, 3]
var minutes := 60.0
var jusqua := ""                    # jusqua=bronze : la partie s'arrête quand ce savoir est maîtrisé
var vise := ""                      # savoir recherché en priorité, sans arrêter la partie une fois maîtrisé
var acquis := ""                    # acquis=bronze : savoirs donnés au départ
var sortie := "user://equilibrage"
var vitesse := 2.0
var gi := 0
var n := 0
var t := 0.0
var rng := RandomNumberGenerator.new()

# --- indexes tirés des données (ce que l'interface laisse deviner, voir plus haut)
var recettes_par_produit := {}     # ressource -> [recettes]
var recettes_par_evenement := {}   # événement -> [recettes]
var objets_par_evenement := {}     # événement -> [id d'objet]
var postes_par_evenement := {}     # événement -> [id d'objet du camp]
var postes_par_sortie := {}        # ressource -> [id d'objet du camp]
var recettes_par_poste := {}       # objet du camp -> [recettes qui le bâtissent]

# --- état du joueur
var cible: Node = null
var noire := {}                    # objets abandonnés (inaccessibles) : instance -> jusqu'à t
var _pos := Vector2.ZERO
var _immobile := 0.0
var _detour := 0.0
var _pos_fenetre := Vector2.ZERO
var _essais_bloque := 0
var _attente := 0.0
var _visite := {}
var _activite := "debut"
var _explore_cap := 0.0
var _explore_reste := 0.0
var _explores := {}                # cases de 256 px déjà parcourues
var _indice: Dictionary = {}       # recette pressentie par l'objectif en cours (voir _essayer)
var _proche: Dictionary = {}       # dernière combinaison « presque » : {ids: [..], essais}
var _prochain_essai := 0.0
var _dernier_releve := -999.0
var _dernier_jour := -1
var _dernier_cite := 0.0
var _depart := Vector2.ZERO
var trace := false
var rapport_seul := false          # ne rien jouer : refaire rapport.md avec les graine_*.json de sortie

# --- mesures
var M: Dictionary = {}
var Mn = null                      # scripts/minage.gd, chargé après les autoloads


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := str(a).split("=")
		if kv.size() != 2:
			continue
		match kv[0]:
			"graines":
				graines = []
				for g in kv[1].split(","):
					graines.append(int(g))
			"vise":
				vise = kv[1]
			"jusqua":
				jusqua = kv[1]
			"acquis":
				acquis = kv[1]
			"minutes":
				minutes = float(kv[1])
			"sortie":
				sortie = kv[1]
			"vitesse":
				vitesse = float(kv[1])
			"trace":
				trace = kv[1] == "1"
			"rapport":
				rapport_seul = kv[1] == "1"
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_joueur_auto.json"
	E.effacer_sauvegarde()
	DirAccess.make_dir_recursive_absolute(sortie)
	if rapport_seul:
		return
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	T.technologie_eclairee.connect(func(id): _noter_savoir(id, "eclairee"))
	T.technologie_commencee.connect(func(id): _noter_savoir(id, "commencee"))
	T.technologie_maitrisee.connect(func(id): _noter_savoir(id, "maitrisee"))
	T.points_gagnes.connect(_sur_points)
	E.recette_decouverte.connect(_sur_recette)
	E.membre_mort.connect(_sur_mort_membre)
	E.membre_arrive.connect(_sur_arrivee)
	E.mort.connect(_sur_fin)
	E.evenement.connect(_sur_evenement)


## Le savoir « acquis » et tous ceux des époques d'avant, avec les gestes que son passage d'âge demandait.
func _donner_acquis() -> void:
	if acquis == "":
		return
	for ev in D.technologies_par_id[acquis].get("decouverte_aussi", []):
		E.evenements_vus[ev] = true
	for tt in D.technologies:
		if T.epoque(tt["id"]) < T.epoque(acquis):
			T.maitriser(tt["id"])
	T.maitriser(acquis)
	# les recettes de ces savoirs sont au livre, comme après les avoir trouvées
	for r in D.recettes:
		if E.savoir_atteint(r) and r.get("requiert", {}).has("technologie"):
			E.recettes_connues[r["id"]] = true
	for i in 3:
		E.ajouter_membre(-1)
	var feu: String = D.population["tribu"]["camp_objet"]
	p.monde.placer_objet(feu, p.humain.position + Vector2(40, 40))
	E.fixer_tribu()
	for id in ["batir_puits", "batir_four_potier", "batir_four_fondeur", "construire_maison_torchis", "construire_maison_torchis"]:
		for r in D.recettes:
			if r["id"] == id:
				var pos: Vector2 = p.camp.proposer_place(r)
				if not is_nan(pos.x):
					p.monde.placer_objet(r["place_objet"], pos)
					print("camp de départ : ", id)
	E.ajouter({"hache_bronze": 1, "pic_bronze": 1, "lance": 1, "batee": 1, "biface": 1, "kit_allumage": 1, "meule": 1,
		"panier": 1, "bois": 10, "viande_sechee": 40})


# ------------------------------------------------------------------ données
func _indexer() -> void:
	for r in D.recettes:
		for id in r.get("produit", {}):
			_ajouter(recettes_par_produit, id, r)
		if r.has("evenement"):
			_ajouter(recettes_par_evenement, str(r["evenement"]), r)
		if r.has("place_objet"):
			_ajouter(recettes_par_poste, str(r["place_objet"]), r)
	for id in D.objets:
		var o: Dictionary = D.objets[id]
		if o.has("evenement"):
			_ajouter(objets_par_evenement, str(o["evenement"]), id)
		var c = o.get("camp")
		if c is Dictionary:
			for tr in c.get("transformations", []):
				if tr.has("evenement"):
					_ajouter(postes_par_evenement, str(tr["evenement"]), id)
				for s in tr.get("sortie", {}):
					_ajouter(postes_par_sortie, s, id)


func _ajouter(d: Dictionary, k: String, v) -> void:
	if not d.has(k):
		d[k] = []
	if not (v in d[k]):
		d[k].append(v)


func _t() -> float:
	return snappedf(t, 0.1)


# ------------------------------------------------------------------ mesures
func _remettre_mesures() -> void:
	M = {
		"graine": E.graine, "savoirs": {}, "recettes": {}, "essais": 0, "essais_presque": 0,
		"morts": [], "arrivees": [], "naissances": 0, "activites": {}, "manques": {}, "suivi_repere": {},
		"recolte": {}, "consomme": {}, "stock_max": {}, "besoins_min": {}, "alertes": {},
		"releves": [], "bilans": [], "blocages": {}, "evenements": {}, "fin": {},
		"points": {}, "points_t": [], "premiers": {}, "feu_tribu_t": -1.0, "tribu_t": -1.0, "batiments": {}, "attaques": 0, "blessures": 0,
		"cite": {"naissance_t": -1.0, "paliers": {}, "freins": {}, "traces": {}, "regne_t": -1.0, "souverains": 0, "expeditions": {}},
	}
	_inv_avant = E.tout_le_stock().duplicate()


var _inv_avant := {}


## D'où viennent les points de savoir (par raison) et quand (pour régler le rythme de l'arbre).
func _sur_points(n: int, raison: String) -> void:
	if M.is_empty():
		return
	var r := raison.split(":")[0] if raison != "" else "?"
	M["points"][r] = int(M["points"].get(r, 0)) + n
	M["points_t"].append([_t(), n, raison])


func _noter_savoir(id: String, etat: String) -> void:
	if M.is_empty():
		return
	if not M["savoirs"].has(id):
		M["savoirs"][id] = {}
	M["savoirs"][id][etat] = _t()


func _sur_recette(id: String) -> void:
	if M.is_empty():
		return
	M["recettes"][id] = {"t": _t(), "essais": int(M["essais"]), "par": "essai" if _en_essai else "intuition"}


var _en_essai := false


func _sur_mort_membre(id: int, cause: String) -> void:
	if not M.is_empty():
		M["morts"].append({"t": _t(), "cause": cause, "id": id, "membres": E.membres.size()})


func _sur_arrivee(_id: int) -> void:
	if not M.is_empty():
		M["arrivees"].append({"t": _t(), "membres": E.membres.size()})


func _sur_fin(cause: String) -> void:
	if not M.is_empty():
		M["fin"] = {"t": _t(), "raison": "tribu éteinte : " + str(cause)}


func _sur_evenement(ev: String) -> void:
	if M.is_empty():
		return
	M["evenements"][ev] = int(M["evenements"].get(ev, 0)) + 1
	if not M["premiers"].has(ev):
		M["premiers"][ev] = _t()          # quand chaque chose arrive la première fois
	if ev == "eau_bue":
		_soif_t = 0.0
	match ev:
		"naissance":
			M["naissances"] += 1
		"attaque_predateur":
			M["attaques"] += 1
		"blessure":
			M["blessures"] += 1
		"feu_tribu_allume":
			if M["feu_tribu_t"] < 0.0:
				M["feu_tribu_t"] = _t()
		"tribu_constituee":
			M["tribu_t"] = _t()
	if ev.ends_with("_construit") or ev.ends_with("_construite"):
		M["batiments"][ev] = M["batiments"].get(ev, []) + [_t()]


func _mesurer(delta: float) -> void:
	M["activites"][_activite] = float(M["activites"].get(_activite, 0.0)) + delta
	# récolte et consommation : différence d'inventaire d'une image à l'autre
	var inv: Dictionary = E.tout_le_stock()
	for id in inv:
		var dq := int(inv[id]) - int(_inv_avant.get(id, 0))
		if dq > 0:
			M["recolte"][id] = int(M["recolte"].get(id, 0)) + dq
		if dq != 0:
			_repet.clear()
		if dq < 0:
			M["consomme"][id] = int(M["consomme"].get(id, 0)) - dq
		M["stock_max"][id] = maxi(int(M["stock_max"].get(id, 0)), int(inv[id]))
	for id in _inv_avant:
		if not inv.has(id):
			M["consomme"][id] = int(M["consomme"].get(id, 0)) + int(_inv_avant[id])
	_inv_avant = inv.duplicate()
	if not E.gestion_tribu and p.humain:
		var m: Dictionary = E.membre(p.humain.membre_id)
		if not m.is_empty():
			for b in m["besoins"]:
				var v := float(m["besoins"][b])
				M["besoins_min"][b] = minf(float(M["besoins_min"].get(b, 100.0)), v)
				if v < 30.0:
					M["alertes"][b] = float(M["alertes"].get(b, 0.0)) + delta
	if E.jour != _dernier_jour and E.gestion_tribu and not E.dernier_bilan.is_empty():
		_dernier_jour = E.jour
		var b: Dictionary = E.dernier_bilan.duplicate()
		b["t"] = _t()
		b["membres"] = E.membres.size()
		var expo := {}
		for type in D.climat:
			if D.climat[type] is Dictionary and E.exposition_camp(type) > 0:
				expo[type] = E.exposition_camp(type)
		b["climat"] = expo
		M["bilans"].append(b)
	if t - _dernier_cite >= 1.0:
		_mesurer_cite(t - _dernier_cite)
		_dernier_cite = t
	if t - _dernier_releve >= RELEVE_S:
		_dernier_releve = t
		M["releves"].append({"t": _t(), "membres": E.membres.size(), "etat_tribu": snappedf(E.etat_tribu, 0.1),
			"reserve": E.reserve_nourriture(), "besoin_jour": E.besoin_nourriture_jour() if E.gestion_tribu else 0,
			"maitrises": _compte("maitrisee"), "age": T.age_courant(), "saison": str(E.saison().get("id", "")),
			"stock": E.tout_le_stock().duplicate(), "habitants": p.monde.cite.population() if p.monde.cite.existe() else 0})


func _compte(etat: String) -> int:
	var k := 0
	for tt in D.technologies:
		if T.etat(tt["id"]) == etat:
			k += 1
	return k


func _bloque(cle: String, raison: String) -> void:
	if not M["blocages"].has(cle):
		M["blocages"][cle] = {}
	M["blocages"][cle][raison] = float(M["blocages"][cle].get(raison, 0.0)) + PAS_DECISION


# ------------------------------------------------------------------ boucle
func _process(delta: float) -> bool:
	if rapport_seul:
		_rapport_global()
		quit(0)
		return true
	n += 1
	if n == 3:
		if recettes_par_evenement.is_empty():
			Mn = load("res://scripts/minage.gd")
			_indexer()
		E.effacer_sauvegarde()
		rng.seed = int(graines[gi]) * 7919 + 17
		p.nouvelle_partie(graines[gi])
		return false
	if n < 10:
		return false
	if n == 10:
		p.hud.fermer_panneau()
		p.hud.fenetres_postes = false      # il travaille aux postes d'un geste, sans leur fenêtre
		_donner_acquis()
		_remettre_mesures()
		Engine.time_scale = vitesse
		_depart = p.humain.position
		print("== graine %d : partie lancée" % E.graine)
	if paused:
		p.hud.fermer_panneau()
		paused = false
		return false
	t += delta
	_mesurer(delta)
	if trace and int(t / 10.0) != int((t - delta) / 10.0) and p.humain:
		var mb: Dictionary = E.membre(p.humain.membre_id)
		print("%5.0f s %-18s %s %d ms membres=%d objets=%d besoins=%s" % [t, _activite, p.humain.position.round(), Time.get_ticks_msec(), E.membres.size(), p.monde._tous().size(), _arrondi(mb.get("besoins", {}))])
	var atteint: bool = jusqua != "" and T.etat(jusqua) == "maitrisee"
	if atteint:
		M["fin"] = {"t": _t(), "raison": "%s maîtrisé" % jusqua}
	if atteint or not E.vivant or E.membres.is_empty() or t >= minutes * 60.0:
		if M["fin"].is_empty():
			M["fin"] = {"t": _t(), "raison": "durée écoulée" if E.vivant else "tribu éteinte"}
		_fin_de_partie()
		return _suivante()
	var h: Node = p.humain
	if h == null or not is_instance_valid(h):
		return false
	if h.occupe():
		_immobile = 0.0
		_pos_fenetre = h.position
		return false
	_attente -= delta
	if _attente > 0.0:
		return false
	if _debloquer(h, delta):
		return false
	_attente = PAS_DECISION
	_visite.clear()
	if t < _ailleurs:
		_explorer(h)
		return false
	_decider(h)
	# un choix qui ne donne aucun ordre (ni marche, ni geste, ni attente) : il restait planté devant un
	# chantier jusqu'à 30 minutes. Un joueur irait voir ailleurs ; le rapport le compte (« sans ordre »)
	if is_nan(h.cible.x) and not h.occupe() and _attente <= PAS_DECISION and not p.gouverne():
		_sans_ordre += PAS_DECISION
		if _sans_ordre > 20.0:
			_sans_ordre = 0.0
			_ailleurs = t + 40.0
			_bloque("sans ordre", _activite)
	else:
		_sans_ordre = 0.0
	return false


## Pas de recherche de chemin : comme un joueur, on contourne ce qui barre la route par un détour,
## et on renonce un moment à un objet qu'on n'atteint toujours pas.
func _debloquer(h: Node, delta: float) -> bool:
	if _detour > 0.0:
		_detour -= delta
		if h.position.distance_to(_pos) > 1.0:
			_pos = h.position
			return true
	_immobile += delta
	if _immobile > 3.0:
		var bouge: bool = h.position.distance_to(_pos_fenetre) > 12.0
		_pos_fenetre = h.position
		_immobile = 0.0
		if not bouge and not is_nan(h.cible.x):
			_essais_bloque += 1
			if cible and is_instance_valid(cible) and _essais_bloque >= 3:
				noire[cible] = t + 120.0
				cible = null
				_essais_bloque = 0
			h.annuler()
			var a := float(_essais_bloque) * 2.4 + rng.randf() * TAU
			h.aller_vers(h.position + Vector2(cos(a), sin(a)) * 140.0)
			_detour = 3.0
			_pos = h.position
			_activite = "coince"
			return true
	_pos = h.position
	return false


var _sans_ordre := 0.0              # depuis combien de temps il ne fait rien
var _ailleurs := 0.0                # jusque-là, il explore au lieu de s'entêter


func _suivante() -> bool:
	Engine.time_scale = 1.0
	gi += 1
	if gi >= graines.size():
		_rapport_global()
		E.effacer_sauvegarde()
		quit(0)
		return true
	n = 2
	t = 0.0
	_sans_ordre = 0.0
	_ailleurs = 0.0
	cible = null
	noire.clear()
	_explores.clear()
	_route = []
	_route_vers = Vector2.INF
	_barrees.clear()
	_expedition_jusqua = -1.0
	_vus.clear()
	_faites.clear()
	_proche.clear()
	_abandons.clear()
	_deja_poses.clear()
	_eaux.clear()
	_balayage_eau = 0.0
	_revoir_eau = 0.0
	_temps_obj.clear()
	_pause_obj.clear()
	_dernier_releve = -999.0
	_dernier_jour = -1
	_dernier_cite = 0.0
	_regard_cite = 0.0
	M = {}
	return false


# ------------------------------------------------------------------ décisions
## Comme un joueur : au camp, on vide un sac qui s'alourdit ; au loin, quand il déborde, on pose à
## terre ce qu'on a en trop de plus lourd.
func _gerer_le_sac() -> void:
	if E.poids_libre() > 0.3 * E.capacite_sac():
		return
	if E.au_camp:
		E.tout_deposer()
		return
	if E.poids_libre() > 0.1 * E.capacite_sac():
		return
	var lourd := ""
	for id in E.inventaire:
		if not E.se_garde(id) and not D.ressources.get(id, {}).has("aliment") and E.quantite_sac(id) > 6 \
				and (lourd == "" or E.poids(id) * E.quantite_sac(id) > E.poids(lourd) * E.quantite_sac(lourd)):
			lourd = id
	if lourd != "":
		M["sac_deleste"] = int(M.get("sac_deleste", 0)) + 1
		p.camp.poser_a_terre(lourd, E.quantite_sac(lourd) / 3)


func _decider(h: Node) -> void:
	var m: Dictionary = E.membre(h.membre_id)
	if m.is_empty():
		return
	# entré dans une grotte pour voir : le joueur auto ne s'oriente pas dans les galeries, il ressort
	if p.monde.sous_terre(h.position):
		p.sortir_de_grotte()
		return
	if p.monde.cite.existe():
		_gerer_cite()
		if p.gouverne():        # plus personne à diriger : la cité, les savoirs, les expéditions
			_gouverner()
			return
	_noter_eau(h)
	if E.vetement_conseille() != "":       # comme un joueur qui voit la flèche dans son sac
		E.porter(E.vetement_conseille())
	_gerer_le_sac()
	# 1. survie (avant le feu de la tribu, chacun pour soi)
	if not E.gestion_tribu:
		var b: Dictionary = m["besoins"]
		# ne pas s'éloigner de l'eau quand la soif vient
		var ec := _eau_connue(h.position)
		if float(b.get("eau", 100)) < 60.0 and not is_nan(ec.x) and ec.distance_to(h.position) > 900.0 and _boire(h):
			_activite = "boire"
			return
		# un joueur voit aussi la soif de ceux qui le suivent : il les mène à l'eau
		var soif := float(b.get("eau", 100))
		for mm in E.membres:
			soif = minf(soif, float(mm["besoins"].get("eau", 100)))
		if soif < 40.0 and _boire(h):
			_activite = "boire"
			return
		if float(b.get("nourriture", 100)) < 55.0:
			if E.manger(h.membre_id) != "":
				_activite = "manger"
				return
			if _nourriture(h):
				return
		if float(b.get("sommeil", 100)) < 25.0 and _dormir(h):
			_activite = "dormir"
			return
		if (E.exposition(m, "froid") >= 2 or float(b.get("sante", 100)) < 50.0) and _rechauffer(h, m):
			return
	if _fuir(h):
		return
	# 2. la tribu fixée : vivres, eau, tâches
	if E.gestion_tribu:
		_confier_taches()
		if E.reserve_nourriture() < E.besoin_nourriture_jour() * 2 and _nourriture(h):
			return
	# 3. progresser : l'inconnu croisé, savoirs en cours, savoirs éclairés, camp
	if _recruter(h, 700.0):
		return
	# le feu de la tribu dès qu'on peut : c'est le but de tout début de partie
	if p.feu_tribu() == null and E.membres.size() >= 2:
		for r in recettes_par_evenement.get("feu_tribu_allume", []):
			if _connue(r) and _faire_recette(r, 0):
				_activite = "feu_tribu"
				return
	if t < _expedition_jusqua and (not E.gestion_tribu or E.reserve_nourriture() >= E.besoin_nourriture_jour()) and _trouver_materiaux():
		return
	if _habiller_tribu():
		return
	# des membres dorment dehors : le jeu le signale chaque aube, un joueur bâtit d'abord
	# (cinq minutes au plus, puis autre chose un moment : l'hiver, les herbes d'une hutte ne se trouvent pas)
	if E.gestion_tribu and E.sans_logement() > 0 and float(_pause_obj.get("logement", 0.0)) <= t:
		_temps_obj["logement"] = float(_temps_obj.get("logement", 0.0)) + PAS_DECISION
		if float(_temps_obj["logement"]) > 300.0:
			_temps_obj["logement"] = 0.0
			_pause_obj["logement"] = t + 300.0
		elif _camp():
			return
	if _savoirs_eclaires():
		return
	if E.gestion_tribu and _cultiver(false):
		return
	if _camp():
		return
	var vivres_ok: bool = not E.gestion_tribu or E.reserve_nourriture() >= E.besoin_nourriture_jour() * 2
	# le chemin vers l'âge suivant d'abord (le guide y mène) : le matériau d'un passage d'âge
	if vivres_ok and _trouver_materiaux():
		return
	if _recruter(h, 1500.0):
		return
	if _nouvelle_recette():
		return
	if _curiosite(h):
		return
	if vivres_ok and _savoirs_en_cours():
		return
	if _essai_libre():
		return
	# 4. réserve de vivres pour plus tard, sinon explorer
	if E.reserve_nourriture() < 300 and _nourriture(h):
		return
	_explorer(h)


func _boire(h: Node) -> bool:
	var k: Node = p.monde
	# une eau qu'on n'arrive pas à atteindre (au-delà d'un fleuve, dans un marais) : on l'oublie
	_soif_t += PAS_DECISION
	if _soif_t > 45.0:
		_soif_t = 0.0
		var ec := _eau_connue(h.position)
		if not is_nan(ec.x):
			_eaux.erase(ec)
		_balayage_eau = 0.0
	var e: Dictionary = k.eau_proche(h.position, 30.0)
	if not e.is_empty() and int(e["type"]) != 2:
		var o: Node = k._eau_douce
		o.position = e["pos"]
		p.agir_sur(o)
		return true
	# un joueur se souvient d'où il a vu de l'eau douce (eau_proche coûte cher : on ne balaie
	# alentour que de temps en temps)
	var loin := _eau_connue(h.position)
	if not is_nan(loin.x) and loin.distance_to(h.position) < 500.0:
		h.aller_vers(h.position.move_toward(loin, maxf(0.0, h.position.distance_to(loin) - 3.0)))
		return true
	if t >= _balayage_eau:
		_balayage_eau = t + 6.0
		e = k.eau_proche(h.position, 400.0)
		if not e.is_empty() and int(e["type"]) != 2:
			_eaux.append(e["pos"])
			h.aller_vers(h.position.move_toward(e["pos"], maxf(0.0, h.position.distance_to(e["pos"]) - 3.0)))
			return true
	if not is_nan(loin.x):
		h.aller_vers(loin)
		return true
	M["manques"]["eau"] = float(M["manques"].get("eau", 0.0)) + PAS_DECISION
	return false


var _eaux: Array = []                # points d'eau douce vus (mémoire du joueur)
var _revoir_eau := 0.0
var _balayage_eau := 0.0
var _soif_t := 0.0                  # temps passé à chercher à boire depuis la dernière gorgée


func _noter_eau(h: Node) -> void:
	if t < _revoir_eau:
		return
	_revoir_eau = t + 8.0
	var e: Dictionary = p.monde.eau_proche(h.position, 120.0)
	if e.is_empty() or int(e["type"]) == 2:
		return
	for q in _eaux:
		if q.distance_to(e["pos"]) < 300.0:
			return
	_eaux.append(e["pos"])


func _eau_connue(pos: Vector2) -> Vector2:
	var best := Vector2(NAN, NAN)
	var bd := INF
	for q in _eaux:
		if q.distance_to(pos) < bd:
			bd = q.distance_to(pos)
			best = q
	return best


func _dormir(h: Node) -> bool:
	# un lit, une couche, une hutte posés
	var meilleur: Node = null
	for o in p.monde.places:
		if is_instance_valid(o) and o.def.get("effet_besoins", {}).has("sommeil") and o.est_interactif():
			if meilleur == null or o.position.distance_to(h.position) < meilleur.position.distance_to(h.position):
				meilleur = o
	if meilleur and meilleur.position.distance_to(h.position) < 500.0 and _aller_agir(meilleur, 0):
		return true
	for r in D.recettes:
		var pl: String = str(r.get("place_objet", ""))
		if pl != "" and D.objets.get(pl, {}).get("effet_besoins", {}).has("sommeil") and not r.get("camp", false):
			if _connue(r) and E.savoir_atteint(r) and _faire_recette(r, 1):
				return true
	if meilleur and _aller_agir(meilleur, 0):
		return true
	_bloque("dormir", "aucun lit")
	return false


## Grand froid ou santé basse : rejoindre un feu ou un abri, sinon en allumer un.
func _rechauffer(h: Node, m: Dictionary) -> bool:
	if E.exposition(m, "froid") <= 0 and float(m["besoins"].get("sante", 100)) >= 50.0:
		return false
	var abri: bool = not p.monde.abri_ici(h.position).is_empty()
	if abri and E.exposition(m, "froid") < 2:
		_activite = "se_rechauffer"
		_attente = 3.0
		return true
	var feu: Node = _place_proche(["feu_tribu", "feu_camp"], h.position, 700.0)
	if feu == null:
		feu = _objet_proche(func(o): return o.def.has("abri") and o.position.distance_to(h.position) < 700.0)
	if feu:
		_activite = "se_rechauffer"
		if feu.position.distance_to(h.position) > 24.0:
			h.aller_vers(feu.position + Vector2(14, 8))
		else:
			_attente = 3.0
		return true
	for r in recettes_par_evenement.get("feu_allume", []):
		if _connue(r) and E.savoir_atteint(r) and _faire_recette(r, 1):
			_activite = "se_rechauffer"
			return true
	_bloque("froid", "ni feu ni abri à portée")
	return false


## La nuit, un prédateur rôde près : on rejoint le feu.
func _fuir(h: Node) -> bool:
	if not E.est_nuit():
		return false
	var menace := false
	for o in p.monde._tous():
		if is_instance_valid(o) and "def" in o and o.def.get("comportement", {}).has("predateur") and o.visible:
			if o.position.distance_to(h.position) < 160.0:
				menace = true
				break
	if not menace:
		return false
	var feu: Node = _place_proche(["feu_tribu", "feu_camp"], h.position, 2000.0)
	if feu and feu.position.distance_to(h.position) > 30.0:
		h.aller_vers(feu.position + Vector2(10, 8), true)
		_activite = "fuir"
		return true
	return false


func _nourriture(h: Node) -> bool:
	# viande crue : la cuire si on sait
	if E.quantite("viande_crue") > 0:
		for r in recettes_par_produit.get("viande_cuite", []):
			if _connue(r) and E.savoir_atteint(r) and _faire_recette(r, 2):
				_activite = "cuisiner"
				return true
	var o := _source_aliment(h)
	if o:
		_activite = "vivres"
		if trace:
			print("   vivres → %s %s (%.0f px) visible=%s" % [o.def.get("id", ""), o.def.get("ressource", {}), o.position.distance_to(h.position), o.visible])
		return _aller_agir(o, 1)
	M["manques"]["vivres"] = float(M["manques"].get("vivres", 0.0)) + PAS_DECISION
	return false


func _source_aliment(h: Node) -> Node:
	var best: Node = null
	var bd := INF
	for o in p.monde._tous():
		if not _utilisable(o):
			continue
		var res: Dictionary = o.def.get("ressource", {}) if not o.epuise else o.def.get("epuisement", {}).get("restes", {}).get("ressource", {})
		var nour := 0
		for id in res:
			nour += int(D.ressources.get(id, {}).get("aliment", {}).get("nourriture", 0)) * int(res[id])
		if nour <= 0 or not _faisable(o):
			continue
		var d: float = o.position.distance_to(h.position) / (1.0 + float(nour) / 20.0)
		if d < bd:
			bd = d
			best = o
	return best


## Un joueur ramasse ce qui traîne près de lui et qu'il n'a pas encore (ou peu) : c'est ainsi que
## viennent les premières idées (le silex ramassé éclaire la taille).
func _curiosite(h: Node) -> bool:
	var o := _objet_proche(func(o):
		if o.position.distance_to(h.position) > 260.0 or o.def.has("recrue"):
			return false
		# par simple curiosité, on ne s'acharne pas sur ce qui demande un outil qu'on n'a pas
		# (poisson sans harpon) : ce sont les objectifs qui iront chercher l'outil
		if not o.verifier()["ok"] and not (E.quantite(_outil_requis(o)) > 0 or (E.possede_outil_pour(str(o.def.get("action", ""))) and not o.def.has("chasse"))):
			return false
		if not (str(o.def.get("action", "")) in ["ramasser", "cueillir", "abattre", "chasser", "pecher", "miner", "fouiller", "explorer"]):
			return false
		var res: Dictionary = o.def.get("ressource", {})
		if res.is_empty() and not o.def.has("minage"):
			return str(o.def.get("action", "")) in ["fouiller", "explorer"] and not _vus.has(o)
		for id in res:
			# un aliment : on le goûte une fois par curiosité, ensuite il se cueille quand on a faim
			if D.ressources.get(id, {}).has("aliment"):
				if not M["recolte"].has(id):
					return true
			elif E.quantite(id) < 4:
				return true
		return false)
	if o == null:
		return false
	_vus[o] = true
	_activite = "curiosite"
	if trace:
		print("   curiosité → %s %s (%.0f px)" % [o.def.get("id", ""), o.def.get("ressource", {}), o.position.distance_to(h.position)])
	return _aller_agir(o, 1)


var _vus := {}
var _faites := {}                   # recettes déjà faites au moins une fois


## Une recette fraîchement inscrite au livre : on la fait une fois pour voir (un joueur le fait
## toujours), si on a de quoi ou presque.
func _nouvelle_recette() -> bool:
	for r in D.recettes:
		var id: String = r["id"]
		if _faites.has(id) or not _connue(r) or not E.savoir_atteint(r) or _hors(r):
			continue
		if E.membres.size() < int(r.get("membres_min", 0)):
			continue
		if r.get("unique", false) and r.has("place_objet") and _place_proche([r["place_objet"]], p.humain.position, 1e9):
			_faites[id] = true
			continue
		var proche := true
		var cout: Dictionary = r.get("cout", {})
		for res in cout:
			if E.disponible(res) < int(cout[res]) and _source(res) == null:
				proche = false
		if not proche:
			continue
		# pas plus de 2 minutes sur une recette qu'on n'arrive pas à faire (une résine qui met du
		# temps à couler, un ingrédient loin) : on y reviendra par le guide ou les savoirs
		var cle := "recette:" + id
		_temps_obj[cle] = float(_temps_obj.get(cle, 0.0)) + PAS_DECISION
		if float(_temps_obj[cle]) > 120.0:
			_faites[id] = true
			continue
		_activite = "essayer_recette"
		if _faire_recette(r, 1):
			return true
	return false


# ------------------------------------------------------------------ savoirs
## Points de savoir (21/12) : un savoir s'achète et se maîtrise d'un coup. Comme un joueur que
## l'arbre et le guide mettent sur la voie, il essaie ensuite ce que le savoir lui ouvre (les
## « objectifs » gardés dans les données : premier pot cuit, premier four…) ; chaque première fois
## rapporte des points.
# ------------------------------------------------------------------ la cité
const REGARD_CITE_S := 45.0        # un joueur jette un œil à sa cité à ce rythme
const AideCite := preload("res://tests/aide_cite.gd")
const TAILLES := {"maisons": Vector2(420, 290), "champs": Vector2(330, 240), "ateliers": Vector2(250, 140)}
var _regard_cite := 0.0


## Un coup d'œil d'en haut : il suit la phrase qui dit ce qui freine la cité, sans rien savoir d'autre.
func _gerer_cite() -> void:
	if t < _regard_cite:
		return
	_regard_cite = t + REGARD_CITE_S
	var cite: Node = p.monde.cite
	var b: Dictionary = cite.conf()["besoins"]
	var dit: String = cite.parole()
	var quoi := ""
	if dit == str(b["place"]):
		quoi = "maisons"
	elif dit in [str(b["vivres"]), str(b["famine"])]:
		quoi = "champs"
	elif cite.quartiers_connus().any(func(q): return q["id"] == "ateliers") \
			and cite.lots().filter(func(l): return l["t"] == "ateliers").size() * 100 < cite.population():
		quoi = "ateliers"
	if quoi != "":
		var place: Rect2 = AideCite.site(cite, quoi, TAILLES[quoi], [150, 1800])
		var lots: int = AideCite.tracer(cite, quoi, place) if place.has_area() else 0
		var cle := quoi if lots > 0 else quoi + " sans place"
		M["cite"]["traces"][cle] = int(M["cite"]["traces"].get(cle, 0)) + 1
		_attente = DUREE_ESSAI


## Il règne : un savoir dès qu'il peut, les décrets selon ce qui manque, toutes les expéditions permises.
func _gouverner() -> void:
	_activite = "gouverner"
	# la barre d'en haut nomme le savoir qui manque pour grandir : c'est lui qu'on cherche d'abord
	for palier in D.cite["population"]["plafond_selon_savoirs"]:
		if T.etat(palier["technologie"]) != "maitrisee":
			if vise != palier["technologie"]:
				vise = palier["technologie"]
				_but = {}
			break
	if _savoirs_eclaires():
		return
	var regne: Node = p.monde.cite.regne
	var veut := "travaux"
	if p.monde.cite.jours_de_vivres() < 1.5:
		veut = "moissons"
	elif p.monde.cite.frein() == "plafond":
		veut = "ecoles"
	for d in regne.conf()["decrets"]:
		if (d["id"] in regne.etat()["decrets"]) != (d["id"] == veut):
			regne.decreter(d["id"])
	# chacune à son tour, comme un joueur curieux de ce qu'elles rapportent
	var parties: Dictionary = M["cite"]["expeditions"]
	var choix: Array = regne.expeditions_connues().duplicate()
	choix.sort_custom(func(a, b): return int(parties.get(a["id"], 0)) < int(parties.get(b["id"], 0)))
	for e in choix:
		if regne.refus(e) == "":
			regne.envoyer(e["id"])
			parties[e["id"]] = int(parties.get(e["id"], 0)) + 1


## Le moment de chaque taille, ce qui a freiné, et le règne.
func _mesurer_cite(delta: float) -> void:
	var cite: Node = p.monde.cite
	if not cite.existe():
		return
	var c: Dictionary = M["cite"]
	if float(c["naissance_t"]) < 0.0:
		c["naissance_t"] = _t()
	for palier in [50, 100, 200, 350, 500, 1000, 2000, 3000, 5000]:
		if cite.population() >= palier and not c["paliers"].has(str(palier)):
			c["paliers"][str(palier)] = _t()
	var f: String = cite.frein()
	c["freins"][f] = float(c["freins"].get(f, 0.0)) + delta
	if p.gouverne():
		if float(c["regne_t"]) < 0.0:
			c["regne_t"] = _t()
		c["souverains"] = cite.regne.etat()["lignee"].size() + 1


func _savoirs_en_cours() -> bool:
	for tt in _savoirs_tries():
		var id: String = tt["id"]
		if T.etat(id) != "maitrisee":
			continue
		for o in tt.get("apprentissage", {}).get("objectifs", []):
			if E.evenements_vus.has(str(o["evenement"])):
				continue
			var cle := "%s:%s" % [id, o["id"]]
			if float(_pause_obj.get(cle, 0.0)) > t:
				continue
			_activite = "essai:" + id
			if trace and n % 50 == 0:
				print("   essai ", id, " ", o["evenement"])
			if _provoquer(str(o["evenement"]), id):
				# un joueur ne s'acharne pas : au bout de 4 minutes sans progrès, il passe à autre
				# chose et y revient plus tard
				_temps_obj[cle] = float(_temps_obj.get(cle, 0.0)) + PAS_DECISION
				if float(_temps_obj[cle]) > 240.0:
					# un premier essai n'est qu'une curiosité : au bout de 4 minutes, on laisse tomber
					_temps_obj[cle] = 0.0
					_pause_obj[cle] = t + 1e9
					_bloque(id, "essai « %s » : 4 min sans progrès" % o.get("libelle", o["id"]))
				return true
			_pause_obj[cle] = t + 120.0
			_bloque(id, "essai « %s » (%s) : pas de moyen" % [o.get("libelle", o["id"]), o["evenement"]])
	return false


var _temps_obj := {}
var _pause_obj := {}


func _savoirs_eclaires() -> bool:
	# comme un joueur qui suit la Main des Anciens : le prochain savoir du guide d'abord, et on garde
	# ses points pour lui s'il n'est pas encore à portée (sinon l'arbre se remplit de côtés et le
	# chemin vers le bronze ne se mesure pas)
	for etape in D.tutoriel.get("guide", {}).get("etapes", []):
		var c: Dictionary = etape.get("condition", {})
		var sid := str(c.get("savoir", ""))
		if sid == "":
			# une étape à faire dans le monde : le guide attend qu'elle soit faite avant la suivante
			if c.has("evenement") and not E.evenements_vus.has(str(c["evenement"])):
				break
			if c.has("membres") and E.membres.size() < int(c["membres"]):
				break
			continue
		if T.etat(sid) == "maitrisee":
			continue
		if T.etat(sid) == "eclairee" and T.decouverte_faite(sid):
			if T.peut_apprendre(sid)["ok"]:
				T.commencer(sid)
				_noter_savoir(sid, "en_apprentissage")
				_activite = "apprendre"
				return true
			return false
		break
	for tt in _savoirs_tries():
		var id: String = tt["id"]
		if T.etat(id) != "eclairee":
			continue
		var v: Dictionary = T.peut_apprendre(id)
		if v["ok"]:
			T.commencer(id)
			_noter_savoir(id, "en_apprentissage")
			_activite = "apprendre"
			return true
	return false


## Un passage d'âge dont le matériau n'est pas trouvé : le chercher (la fiche dit quoi et où). Passe
## après le camp et les vivres, comme un joueur qui part en expédition une fois installé.
func _trouver_materiaux() -> bool:
	for tt in _savoirs_tries():
		var id: String = tt["id"]
		if T.etat(id) != "eclairee" or (T.decouverte_faite(id) and T.geste_fait(id)):
			continue
		var cle := "trouver:" + id
		if float(_pause_obj.get(cle, 0.0)) > t:
			continue
		_activite = "trouver:" + id
		# une expédition dure au plus 6 minutes, puis on rentre s'occuper du camp un moment
		_temps_obj[cle] = float(_temps_obj.get(cle, 0.0)) + PAS_DECISION
		if float(_temps_obj[cle]) > 360.0:
			_temps_obj[cle] = 0.0
			_pause_obj[cle] = t + 240.0
			_bloque(id, "à trouver : %s (6 min d'expédition)" % tt.get("a_trouver", ""))
			continue
		var geste: String = T.geste_manquant(id)
		if geste != "":
			# un geste au poste (fondre du cuivre au four) : ses entrées d'abord, comme une expédition
			# (la pierre verte se mine au filon marqué, loin du camp), puis le poste lui-même
			for pid in postes_par_evenement.get(geste, []):
				for tr in D.objets.get(pid, {}).get("camp", {}).get("transformations", []):
					if str(tr.get("evenement", "")) != geste:
						continue
					for res in tr.get("entree", {}):
						if E.disponible(res) < int(tr["entree"][res]) and _obtenir(res, int(tr["entree"][res]), 0):
							return true
			if _provoquer(geste, id):
				return true
		var r := str(tt.get("a_trouver_ressource", ""))
		if r != "" and not T.decouvert_materiau(id) and _obtenir(r, 1, 0):
			return true
		var d = tt.get("eclairee_par", [])
		for ev in (d if d is Array else [d]):
			# déjà vu : le refaire n'avance à rien (il gravait 71 tablettes en attendant le fer, avec
			# l'argile des soufflets et du bas fourneau)
			if not E.evenements_vus.has(str(ev)) and _provoquer(str(ev), id):
				return true
		if _chemin_du_but().has(id):
			# il manque de quoi (deux cuirs pour le soufflet) : on bat la campagne pour le trouver ou le
			# chasser, au lieu de partir chercher autre chose
			return _explorer(p.humain)
		_pause_obj[cle] = t + 120.0
		_bloque(id, "à trouver : %s" % tt.get("a_trouver", r))
	return false


## Les savoirs les plus anciens d'abord (ordre chronologique réel).
func _savoirs_tries() -> Array:
	var l: Array = D.technologies.duplicate()
	var but := _chemin_du_but()
	l.sort_custom(func(a, b):
		if but.has(a["id"]) != but.has(b["id"]):
			return but.has(a["id"])
		return float(a.get("il_y_a_ans", 0)) > float(b.get("il_y_a_ans", 0)))
	return l


## Avec « jusqua », le joueur veut ce savoir : ce qui y mène passe avant les savoirs facultatifs (sinon
## il cherchait l'argent et l'or, très rares exprès, avant le fer que l'alphabet exige). Le chemin : les
## parents, et le savoir qui permet chaque geste exigé (« decouverte_aussi »).
var _but := {}


func _chemin_du_but() -> Dictionary:
	var but := jusqua if jusqua != "" else vise
	if but == "" or not _but.is_empty():
		return _but
	var a_voir := [but]
	while not a_voir.is_empty():
		var id: String = a_voir.pop_back()
		if _but.has(id):
			continue
		_but[id] = true
		var tt: Dictionary = D.technologies_par_id[id]
		a_voir.append_array(tt.get("prerequis", []))
		for ev in tt.get("decouverte_aussi", []):
			for autre in D.technologies:
				for o in autre.get("apprentissage", {}).get("objectifs", []):
					if str(o["evenement"]) == str(ev):
						a_voir.append(autre["id"])
	return _but


## Faire survenir un événement (objectif d'un savoir).
func _provoquer(ev: String, savoir: String) -> bool:
	if D.champs["cultures"].values().any(func(q): return ev in [q["premier_semis"], q["recolte_faite"]]):
		return _cultiver(ev.contains("legum")) or _explorer(p.humain)
	# recettes qui le signalent
	for r in recettes_par_evenement.get(ev, []):
		if r.get("camp", false) and _batir(r):
			return true
		if _hors(r):
			continue
		if not E.savoir_atteint(r):
			continue
		if _connue(r):
			if _faire_recette(r, 0):
				return true
		else:
			_indice = r
			if _essayer(true):
				return true
	# postes du camp
	for id in postes_par_evenement.get(ev, []):
		var o: Node = _place_proche([id], p.humain.position, 3000.0)
		if o and o.verifier()["ok"]:
			return _aller_agir(o, 0)
		if o:
			for tr in o.def["camp"].get("transformations", []):
				if str(tr.get("evenement", "")) == ev:
					for res in tr.get("entree", {}):
						if E.disponible(res) < int(tr["entree"][res]) and _obtenir(res, int(tr["entree"][res]), 1):
							return true
		else:
			# pas encore de poste (four de fondeur pour fondre le cuivre) : le bâtir
			for r in D.recettes:
				if r.get("camp", false) and str(r.get("place_objet", "")) == id and E.savoir_atteint(r) and _batir(r):
					return true
	# objets de la carte
	var ids: Array = objets_par_evenement.get(ev, [])
	if ev.begins_with("extrait_") or ev == "minerai_extrait" or ev == "gravats_obtenus":
		return _miner(ev.trim_prefix("extrait_") if ev.begins_with("extrait_") else "")
	if not ids.is_empty():
		var o := _objet_proche(func(o): return o.def.get("id", "") in ids)
		if o:
			return _aller_agir(o, 0)
		return _explorer(p.humain)
	return false


## Un champ près du feu, comme le ferait un joueur : moissonner ce qui est mûr, semer la terre bêchée,
## bêcher quelques cases à la houe. Faux quand il n'y a plus qu'à attendre que ça pousse.
func _cultiver(legumes: bool) -> bool:
	var c: Node = p.monde.champs
	var h: Node = p.humain
	if T.etat("legumineuses" if legumes else str(D.champs["savoir"])) not in ["en_apprentissage", "maitrisee"]:
		return false
	var o: Node = c.proche(h.position, 2500.0, "moissonner", _boude)
	if o != null:
		return _aller_agir(o, 0)
	if c.morte_saison() or p.feu_tribu() == null:
		return false
	var voulues: Array = D.champs["cultures"].values().filter(func(q): return (q.get("savoir", "") != "") == legumes)
	var semees: int = c.cases.values().filter(func(e): return str(e["c"]) != "" and (c.culture(str(e["c"])).get("savoir", "") != "") == legumes).size()
	if semees >= CASES_VOULUES:
		return false
	var graine := ""
	for q in voulues:
		for g in q["graines"]:
			if graine == "" and E.quantite(g) > 0:
				graine = g
	if graine == "":
		return _obtenir(str(voulues[0]["graines"][1]), 4, 1) or _obtenir(str(voulues[1]["graines"][1]), 4, 1)
	c.choix = graine
	o = c.proche(h.position, 2500.0, "semer", _boude)
	if o != null and o.verifier()["ok"]:
		return _aller_agir(o, 0)
	if E.quantite("houe") == 0:
		for r in recettes_par_produit.get("houe", []):
			if _connue(r):
				return _faire_recette(r, 1)
			_indice = r
			return _essayer(true)
		return false
	E.equiper("houe")
	var ou: Vector2 = p.feu_tribu().position + Vector2(90, 70)
	if h.position.distance_to(ou) > 60.0:
		h.aller_vers(ou)
		return true
	o = c.proche(h.position, 90.0, "becher", _boude)
	return o != null and _aller_agir(o, 0)


const CASES_VOULUES := 24


func _boude(o) -> bool:
	return float(noire.get(o, 0.0)) > t


func _miner(minerai: String) -> bool:
	var o := _objet_proche(func(o): return o.def.has("minage") and (minerai == "" or Mn.minerai(o) == minerai))
	if o:
		return _aller_agir(o, 0)
	return _explorer(p.humain)


# ------------------------------------------------------------------ ressources
## Avoir q de res : récolter, fabriquer (recette connue), transformer au camp, sinon essayer ou
## explorer. Renvoie vrai si une action est lancée.
func _obtenir(res: String, q: int, prof: int) -> bool:
	if E.disponible(res) >= q or prof > 5 or _visite.has(res):
		return false
	_visite[res] = true
	var h: Node = p.humain
	var o := _source(res)
	# un filon marqué, même aperçu au loin : par le chemin, pas tout droit dans les rochers
	if prof == 0 and (o == null or o.position.distance_to(h.position) > 120.0) and _suivre_repere(res):
		_expedition_jusqua = t + 120.0
		return true
	var pres: bool = o != null and o.position.distance_to(h.position) < 300.0
	if pres:
		M["activites"]["recolte:" + res] = float(M["activites"].get("recolte:" + res, 0.0))
		return _aller_agir(o, prof)
	for r in recettes_par_produit.get(res, []):
		if _hors(r) or not E.savoir_atteint(r) or not _connue(r):
			continue
		if _faire_recette(r, prof + 1):
			return true
	for id in postes_par_sortie.get(res, []):
		var po: Node = _place_proche([id], h.position, 3000.0)
		if po == null:
			# le poste n'existe pas encore (le cadre à tanner, pour le cuir du soufflet) : on le bâtit
			for r in recettes_par_poste.get(id, []):
				if _batir(r):
					return true
			continue
		# dans la fenêtre du poste, le joueur choisit ce qu'il veut faire (des briques, pas un pot)
		for tr in po.offres():
			if not tr.get("sortie", {}).has(res):
				continue
			var outil := str(tr.get("requiert", {}).get("outil", ""))      # le racloir du tanneur
			if outil != "" and not E.possede({outil: 1}):
				if _obtenir(outil, 1, prof + 1):
					return true
				continue
			if E.possede(tr.get("entree", {})):
				if po.position.distance_to(h.position) < 60.0:
					po.transformer(tr)
					_attente = 2.0
					return true
				return _aller_agir(po, prof)
			for e in tr.get("entree", {}):
				if _obtenir(e, int(tr["entree"][e]), prof + 1):
					return true
	if o:
		return _aller_agir(o, prof)
	# une recette inconnue le donnerait : on essaie sur la peau
	for r in recettes_par_produit.get(res, []):
		if not _hors(r) and E.savoir_atteint(r) and not _connue(r):
			_indice = r
			if _essayer(true):
				return true
	M["manques"][res] = float(M["manques"].get(res, 0.0)) + PAS_DECISION
	if trace and n % 40 == 0:
		print("   introuvable : ", res, " q=", q, " sources=", _objet_proche(func(o): return _donne(o, res)))
	if prof == 0:
		return _explorer(h)
	return false


## Le filon marqué sur la carte du monde (scripts/reperes.gd) : la flèche du guide y mène, un joueur la
## suit en contournant l'eau à vue. Le chemin est cherché sur le terrain du générateur, puis suivi par
## étapes ; il est refait si les vivres ou le camp en ont écarté le joueur.
func _suivre_repere(res: String) -> bool:
	var h: Node = p.humain
	var but = p.monde.reperes.position_de(res, h.position) if p.monde.get("reperes") != null else null
	if but == null:
		return false
	# d'abord l'outil qu'il faudra sur place (la batée pour l'étain), comme un joueur qui a lu la piste
	var outil := _outil_du_filon(res)
	if outil != "" and _obtenir(outil, 1, 1):
		return true
	M["suivi_repere"][res] = float(M["suivi_repere"].get(res, 0.0)) + PAS_DECISION
	if h.position.distance_to(but) < 60.0:
		return false                 # sur place et rien à prendre : on fouille autour
	if _explore_reste > 0.0 and not is_nan(h.cible.x):
		_explore_reste -= PAS_DECISION
		return true
	# arrêté par un rocher ou un fourré : les cases juste devant sont barrées, on cherche un autre chemin
	if not _route.is_empty() and _route_vers == but and h.position.distance_to(_route_pos) < 6.0:
		var devant: Vector2 = h.position + (_route[0] - h.position).limit_length(PAS_ROUTE)
		_barrees[Vector2i((devant / PAS_ROUTE).round())] = true
		_barrees[Vector2i((_route[0] / PAS_ROUTE).round())] = true
		_route = []
	_route_pos = h.position
	if _route_vers != but or _route.is_empty() or h.position.distance_to(_route[0]) > 260.0:
		_route = _chemin(h.position, but)
		_route_vers = but
		if _route.is_empty():
			return false
	while _route.size() > 1 and h.position.distance_to(_route[0]) < 40.0:
		_route.pop_front()
	h.aller_vers(_route[0])
	_explore_reste = 3.0
	return true


## Premier outil qui sert au filon marqué, s'il n'y en a encore aucun dans le sac ; "" sinon.
func _outil_du_filon(res: String) -> String:
	for g in p.monde.reperes.groupes():
		if str(g["repere"]["ressource"]) != res:
			continue
		var outils: Array = Mn.outils_de(D.objets.get(str(g["objets"][0]), {}))
		for ou in outils:
			if E.quantite(str(ou["ressource"])) > 0:
				return ""
		return str(outils[0]["ressource"]) if not outils.is_empty() else ""
	return ""


const PAS_ROUTE := 32.0
var _expedition_jusqua := -1.0      # en route vers un filon : on ne fait pas demi-tour pour bâtir
var _route: Array = []             # étapes vers le repère suivi
var _route_vers := Vector2.INF
var _route_pos := Vector2.INF
var _barrees := {}                 # cases où le personnage s'est cogné


## Chemin à pied sec de a à b (A* sur une grille de 32 u), une étape sur trois ; [] s'il n'y en a pas.
func _chemin(a: Vector2, b: Vector2) -> Array:
	var gen: Object = p.monde.gen
	var dep := Vector2i((a / PAS_ROUTE).round())
	var but := Vector2i((b / PAS_ROUTE).round())
	var cout := {dep: 0}
	var de := {}
	var paquets := {0: [dep]}         # file de priorité par paquets : estimation entière -> cases
	var cle := 0
	var reste := 80000
	while not paquets.is_empty() and reste > 0:
		while not paquets.has(cle):
			cle += 1
		var c: Vector2i = paquets[cle].pop_back()
		if paquets[cle].is_empty():
			paquets.erase(cle)
		reste -= 1
		if absi(c.x - but.x) + absi(c.y - but.y) <= 1:
			var res: Array = [b]
			var k := 0
			while de.has(c):
				if k % 3 == 2:
					res.push_front(Vector2(c) * PAS_ROUTE)
				c = de[c]
				k += 1
			return res
		for v in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q: Vector2i = c + v
			if cout.has(q) or _barrees.has(q):
				continue
			var s: Vector2 = Vector2(q) * PAS_ROUTE / float(gen.case_u)
			if gen.sommet_brut(roundi(s.x), roundi(s.y))[2] in ["mer", "douce", "fleuve"]:
				continue
			cout[q] = int(cout[c]) + 1
			de[q] = c
			var note: int = int(cout[q]) + absi(q.x - but.x) + absi(q.y - but.y) - absi(dep.x - but.x) - absi(dep.y - but.y)
			if not paquets.has(note):
				paquets[note] = []
			paquets[note].append(q)
			cle = mini(cle, note)
	return []


func _donne(o: Node, res: String) -> bool:
	var d: Dictionary = o.donne()
	for id in d:
		if id == res or D.famille(id) == res:
			return true
	if o.has_method("entaillable") and o.entaillable() and o.def["entaille"]["ressource"].has(res):
		return true
	if o.def.has("minage") and not o.epuise:
		return res == "pierre" or Mn.minerai(o) == res
	return false


func _source(res: String) -> Node:
	return _objet_proche(func(o): return _donne(o, res) and _faisable(o))


func _utilisable(o) -> bool:
	if not is_instance_valid(o) or not ("def" in o) or not o.visible or not o.est_interactif():
		return false
	if noire.has(o) and float(noire[o]) > t:
		return false
	if o.has_method("verifier") and o.def.get("action", "") in ["examiner", "contempler", "effrayer"]:
		return false
	return true


## L'objet peut-il servir, quitte à fabriquer d'abord l'outil montré ?
func _faisable(o: Node) -> bool:
	var v: Dictionary = o.verifier()
	if v["ok"]:
		return true
	return _outil_requis(o) != ""


## L'outil qui manque pour agir sur o (celui que l'interface montre au-dessus de l'objet), ou "".
func _outil_requis(o: Node) -> String:
	if o.def.has("minage"):
		# les outils de CET objet (la batée pour les graviers du torrent), sinon ceux du mineur :
		# avec le pic en main devant les graviers, l'étain n'était jamais lavé
		var l: Array = Mn.outils_de(o.def)
		return str(l[l.size() - 1]["ressource"]) if not l.is_empty() else ""
	var req: Dictionary = o.def.get("requiert", {})
	if req.has("outil"):
		return str(req["outil"])
	if o.def.has("chasse"):
		return str(D.chasse["tailles"][o.def["chasse"]["taille"]]["arme_montree"])
	var go: Dictionary = D.inventaire.get("gestes_outilles", {}).get(str(o.def.get("action", "")), {})
	return str(go.get("outil_montre", ""))


## Pour une bête, l'arme doit être à la mesure de sa taille (data/chasse.json).
func _arme_suffit(id: String, o: Node) -> bool:
	if not o.def.has("chasse"):
		return true
	return int(D.ressources[id]["outil"].get("chasse", {}).get("puissance", 0)) \
		>= int(D.chasse["tailles"][o.def["chasse"]["taille"]]["puissance"])


func _objet_proche(filtre: Callable) -> Node:
	var h: Node = p.humain
	var best: Node = null
	var bd := INF
	for o in p.monde._tous():
		if not is_instance_valid(o):
			continue
		# la distance d'abord (bon marché), les vérifications ensuite
		var d: float = o.position.distance_to(h.position)
		if d >= bd or not _utilisable(o) or not filtre.call(o):
			continue
		bd = d
		best = o
	return best


func _place_proche(ids: Array, pos: Vector2, r: float) -> Node:
	var best: Node = null
	var bd := r
	for o in p.monde.places:
		if is_instance_valid(o) and o.def.get("id", "") in ids and not o.eteint:
			var d: float = o.position.distance_to(pos)
			if d < bd:
				bd = d
				best = o
	return best


func _aller_agir(o: Node, prof: int) -> bool:
	var v: Dictionary = o.verifier()
	if not v["ok"]:
		var outil := _outil_requis(o)
		if outil != "":
			if E.quantite(outil) > 0 or E.possede_outil_pour(str(o.def.get("action", ""))):
				for id in E.inventaire:
					if E.est_outil(id) and (id == outil or str(o.def.get("action", "")) in E._gestes(id)) and _arme_suffit(id, o):
						E.equiper(id)
						break
				if o.verifier()["ok"]:
					cible = o
					p.humain.aller_agir(o)
					return true
			if _obtenir(outil, 1, prof + 1):
				return true
		var cout: Dictionary = o.def.get("cout", {})
		for res in cout:
			if E.disponible(res) < int(cout[res]) and _obtenir(res, int(cout[res]), prof + 1):
				return true
		return false
	# le même objet visé encore et encore sans que rien ne change : on l'oublie un moment
	# (seulement une fois arrivé : marcher vers un objet lointain n'est pas s'acharner)
	# (ou, plus loin, quand on ne s'en rapproche plus : bloqué derrière un obstacle)
	var dist: float = o.position.distance_to(p.humain.position)
	if dist < maxf(48.0, o.portee() + 24.0) or dist >= float(_dist_prec.get(o, INF)) - 1.0:
		_repet[o] = int(_repet.get(o, 0)) + 1
	_dist_prec[o] = dist
	if int(_repet.get(o, 0)) > 6:
		noire[o] = t + 120.0
		_repet.erase(o)
		return false
	cible = o
	# une bête lointaine : un joueur ne la voit pas encore, il marche d'abord vers elle (la chasse
	# lancée de plus loin que « abandon_px » s'arrête aussitôt)
	if o.def.has("chasse") and not o.epuise and dist > float(D.chasse["poursuite"]["abandon_px"]) * 0.7:
		p.humain.aller_vers(o.position)
		return true
	p.humain.aller_agir(o)
	return true


var _repet := {}
var _dist_prec := {}


# ------------------------------------------------------------------ fabriquer
func _faire_recette(r: Dictionary, prof: int) -> bool:
	if prof > 6:
		return false
	var h: Node = p.humain
	if E.membres.size() < int(r.get("membres_min", 0)):
		return false
	var req: Dictionary = r.get("requiert", {})
	if req.has("outil") and E.quantite(str(req["outil"])) <= 0:
		return _obtenir(str(req["outil"]), 1, prof + 1)
	if r.get("unique", false) and r.has("place_objet") and _place_proche([r["place_objet"]], h.position, 1e9):
		return false
	var cout: Dictionary = r.get("cout", {})
	for res in cout:
		if E.disponible(res) < int(cout[res]):
			return _obtenir(res, int(cout[res]), prof + 1)
	if r.has("pres_de"):
		var id: String = r["pres_de"]
		var lieu: Node = p.monde.objet_id_proche(id, h.position, float(r.get("portee_px", 40)))
		if lieu == null:
			# le grand feu de la tribu ou un foyer valent un feu de camp (Carte.objet_id_proche)
			var ids: Array = D.objets.keys().filter(func(x): return x == id or id in D.objets[x].get("tient_lieu_de", []) \
					or str(D.objets[x].get("categorie", "")) == id)
			var loin: Node = _place_proche(ids, h.position, 900.0)
			if loin == null:
				loin = _objet_proche(func(o): return o.def.get("id", "") == id)
			if loin and loin.eteint:
				# « Il faut d'abord rallumer le feu » : il attendait devant les cendres sans fin
				return _aller_agir(loin, prof)
			if loin and loin.position.distance_to(h.position) < 900.0:
				h.aller_vers(loin.position + Vector2(12, 6))
				return true
			for r2 in D.recettes:
				if str(r2.get("place_objet", "")) == id and E.savoir_atteint(r2) and not _hors(r2):
					if _connue(r2):
						return _faire_recette(r2, prof + 1)
					_indice = r2
					return _essayer(true)
			return false
	if r.has("pres_d_eau") and str(r["pres_d_eau"]) != "pont" and p.monde.eau_proche(h.position, 40.0).is_empty():
		var ec := _eau_connue(h.position)
		if is_nan(ec.x):
			return false
		h.aller_vers(h.position.move_toward(ec, maxf(0.0, h.position.distance_to(ec) - 20.0)))
		return true
	if not p.verifier_recette(r)["ok"]:
		if trace and n % 50 == 0:
			print("   recette refusée ", r["id"], " ", p.verifier_recette(r))
		return false
	_activite = "fabriquer"
	_faites[r["id"]] = true
	if p.au_lieu(r):
		E.decouvrir_recette(r["id"])      # la fenêtre du feu ou du four la montre
	p.fabriquer(r)
	return h.occupe()


## Recette que le robot ne fait pas à la main (bâtiment à poser).
func _hors(r: Dictionary) -> bool:
	return p.hors_atelier(r) and not p.au_lieu(r)


## Une recette qui se fait au feu ou au four se lit dans sa fenêtre : rien à deviner.
func _connue(r: Dictionary) -> bool:
	return E.recette_connue(r["id"]) or p.au_lieu(r)


# ------------------------------------------------------------------ essais sur la peau
## Une combinaison posée sur la peau. Guidé (un objectif évoque une recette) : on pose les
## ressources que l'objectif laisse deviner, en quantités tâtonnées, plus parfois une de trop ;
## libre : quelques ressources du sac au hasard. « Presque » : on garde les ressources et on
## change les quantités.
func _essayer(guide: bool) -> bool:
	var h: Node = p.humain
	if h.occupe() or (E.inventaire.is_empty() and not guide):
		return false
	var pose := {}
	if not _proche.is_empty():
		# « presque » : les bonnes ressources, pas les bonnes quantités. On essaie les quantités
		# une à une (jusqu'à 4 de chaque) ; si le sac n'en a pas assez, on en reprend d'abord.
		var combo := _combo_suivant()
		if combo.is_empty():
			var mx := int(_proche["max"])
			var ids_p: Array = _proche["ids"].duplicate()
			for id in ids_p:
				if E.quantite(id) < mx and _source(id) != null and _obtenir(id, mx, 0):
					_activite = "essai"
					return true
			if _proche.is_empty():
				return false
			if mx < 8:
				# toutes les quantités jusqu'à mx ont échoué : il en faut peut-être plus
				_proche["max"] = mx + 2
				return _essayer(guide)
			_abandons[str(_proche["ids"])] = t + 180.0
			_proche.clear()
			return false
		pose = combo
	elif guide and not _indice.is_empty():
		var cout: Dictionary = _indice.get("cout", {})
		for id in cout:
			var reel := _reel(id)
			if reel == "":
				return _obtenir(id, 1, 0)
			pose[reel] = rng.randi_range(1, mini(4, E.quantite(reel)))
		if rng.randf() < 0.3:
			var autre := _au_hasard()
			if autre != "" and not pose.has(autre):
				pose[autre] = 1
	else:
		var k := rng.randi_range(1, 3)
		for i in k:
			var id := _au_hasard()
			if id != "":
				pose[id] = rng.randi_range(1, mini(3, E.quantite(id)))
	if pose.is_empty():
		return false
	M["essais"] += 1
	_en_essai = true
	var r: Dictionary = p.combiner(pose)
	if trace:
		print("   essai %s -> %s (indice %s)" % [pose, r.get("resultat", ""), _indice.get("id", "")])
	_en_essai = false
	_attente = DUREE_ESSAI
	_activite = "essai"
	match str(r.get("resultat", "")):
		"proche":
			M["essais_presque"] += 1
			var ids: Array = pose.keys()
			ids.sort()
			if (_proche.is_empty() or _proche["ids"] != ids) and float(_abandons.get(str(ids), 0.0)) <= t:
				# le joueur se souvient des quantités déjà posées pour ce jeu de ressources
				if not _deja_poses.has(str(ids)):
					_deja_poses[str(ids)] = {}
				_proche = {"ids": ids, "vus": _deja_poses[str(ids)], "max": 4}
			if not _proche.is_empty():
				_proche["vus"][_cle(pose)] = true
		"reussi", "lieu":
			_proche.clear()
		_:
			if not _proche.is_empty():
				_proche["vus"][_cle(pose)] = true
	return true


var _deja_poses := {}               # jeu de ressources -> combinaisons déjà posées
var _abandons := {}                 # jeu de ressources « presque » abandonné -> jusqu'à t


func _cle(pose: Dictionary) -> String:
	var ids: Array = pose.keys()
	ids.sort()
	var l := []
	for id in ids:
		l.append("%s:%d" % [id, int(pose[id])])
	return ",".join(l)


## Prochaine combinaison de quantités (1 à 4 de chacune, dans la limite du sac) pas encore posée.
func _combo_suivant() -> Dictionary:
	var ids: Array = _proche["ids"]
	var combos: Array = [{}]
	for id in ids:
		var suite: Array = []
		for c in combos:
			for q in range(1, mini(int(_proche["max"]), E.quantite(id)) + 1):
				var c2: Dictionary = c.duplicate()
				c2[id] = q
				suite.append(c2)
		combos = suite
	for c in combos:
		if c.size() == ids.size() and not _proche["vus"].has(_cle(c)):
			return c
	return {}


## La ressource du sac qui paie id (id lui-même, ou un membre de sa famille).
func _reel(id: String) -> String:
	if E.quantite(id) > 0:
		return id
	for r in E.stock():
		if D.famille(r) == id and E.quantite(r) > 0:
			return r
	return ""


func _au_hasard() -> String:
	var ids: Array = []
	for id in E.stock():
		if E.quantite(id) > 0:
			ids.append(id)
	if ids.is_empty():
		return ""
	return ids[rng.randi() % ids.size()]


## Essais libres de temps en temps (un joueur curieux tâtonne quand il a un moment).
func _essai_libre() -> bool:
	if t < _prochain_essai:
		return false
	_prochain_essai = t + 60.0 / ESSAIS_PAR_MINUTE
	return _essayer(false)


# ------------------------------------------------------------------ tribu et camp
func _recruter(h: Node, rayon: float) -> bool:
	if E.gestion_tribu and E.membres.size() >= 8:
		return false
	var o := _objet_proche(func(o): return o.def.get("recrue", false))
	if o and o.position.distance_to(h.position) < rayon:
		_activite = "recruter"
		if E.moyenne_besoins() < float(D.population["rencontre"]["besoins_min"]) + 5.0:
			# l'inconnu ne suit qu'une tribu qui a l'air d'aller bien : on mange d'abord
			if E.manger(h.membre_id) != "":
				_activite = "manger"
				return true
			return false
		return _aller_agir(o, 0)
	return false


func _confier_taches() -> void:
	if p.camp == null:
		return
	var possibles := {}
	for tt in p.camp.taches_possibles():
		possibles[tt["id"]] = true
	var voulu: Array = []
	if not p.camp.chantiers().is_empty() and possibles.has("batir"):
		voulu.append("batir")
	var faim: bool = E.reserve_nourriture() < E.besoin_nourriture_jour() * 3
	for tache in ["cueillette", "chasse", "cultiver", "bois", "cuisine", "cueillette", "pierres", "artisan", "chasse"]:
		if possibles.has(tache):
			voulu.append(tache)
	if faim:
		voulu.push_front("cueillette")
		if possibles.has("chasse"):
			voulu.push_front("chasse")
	var i := 0
	for id in p.humains:
		var v: Node = p.humains[id]
		if v == p.humain or not is_instance_valid(v) or not v.peut_travailler():
			continue
		var tache: String = voulu[i % voulu.size()] if not voulu.is_empty() else "libre"
		i += 1
		if v.tache() != tache:
			v.confier(tache)


## Bâtir au camp ce qui sert : logements s'il en manque, sinon ce qui remplit un objectif ou ce
## qui n'est pas encore bâti.
## Un camp exposé au froid ou à la chaleur use la tribu chaque jour : comme un joueur qui lit
## l'avertissement, on fabrique un vêtement adapté pour chaque membre avec les recettes connues.
func _habiller_tribu() -> bool:
	if not E.gestion_tribu:
		return false
	for type in D.climat:
		if not (D.climat[type] is Dictionary) or E.exposition_camp(type) <= 0:
			continue
		var n := 0
		for id in E.inventaire:
			if int(D.ressources.get(id, {}).get("vetement", {}).get(type, 0)) > 0:
				n += E.quantite(id)
		if n >= E.membres.size():
			continue
		for id in recettes_par_produit:
			if int(D.ressources.get(id, {}).get("vetement", {}).get(type, 0)) <= 0:
				continue
			for r in recettes_par_produit[id]:
				if _connue(r) and E.savoir_atteint(r) and _faire_recette(r, 1):
					_activite = "habiller"
					return true
	return false


func _camp() -> bool:
	if p.camp == null or p.feu_tribu() == null:
		if E.membres.size() >= 2:
			for r in recettes_par_evenement.get("feu_tribu_allume", []):
				if _connue(r) and _faire_recette(r, 0):
					_activite = "feu_tribu"
					return true
		return false
	if not p.camp.chantiers().is_empty():
		var c: Node = p.camp.chantiers()[0]
		if not p.camp.deposable(c):
			return _apporter(c)
		if p.humains.size() <= 2:
			return _aller_agir(c, 0)
		return false
	var deja := {}
	for o in p.camp.batiments():
		deja[o.def["id"]] = true
	var liste: Array = p.camp.recettes()
	var logement: bool = E.sans_logement() > 0
	for r in liste:
		var pl: String = str(r.get("place_objet", ""))
		var places := int(D.objets.get(pl, {}).get("camp", {}).get("places", 0)) if D.objets.get(pl, {}).get("camp") is Dictionary else 0
		if deja.has(pl) and not (logement and places > 0):
			continue
		var cle := "camp:" + str(r["id"])
		if float(_pause_obj.get(cle, 0.0)) > t:
			continue
		var v: Dictionary = p.camp.verifier(r)
		# le plan fantôme se pose gratuitement ; le joueur automatique rassemble d'abord le coût
		if v["ok"] and _reunis(r.get("cout", {})):
			var pos: Vector2 = p.camp.proposer_place(r)
			if not is_nan(pos.x) and p.camp.poser_chantier(r, pos):
				_activite = "batir"
				return true
		elif v["ok"]:
			var cout: Dictionary = r.get("cout", {})
			for res in cout:
				if E.disponible(res) + _de_la_cite(res) < int(cout[res]):
					_activite = cle
					if _obtenir(res, int(cout[res]), 1):
						# un joueur ne cherche pas une ressource introuvable pendant une heure
						_temps_obj[cle] = float(_temps_obj.get(cle, 0.0)) + PAS_DECISION
						if float(_temps_obj[cle]) > 300.0:
							_temps_obj[cle] = 0.0
							_pause_obj[cle] = t + 1200.0
							_bloque(str(r["id"]), "bâtir : 5 min sans réunir %s" % res)
						return true
					break
	return false


## Ce que la cité a en stock : ses bâtisseurs s'en servent pour les plans que le joueur pose.
func _de_la_cite(res: String) -> int:
	return p.monde.cite.stock(res) if p.monde.cite.existe() else 0


func _reunis(cout: Dictionary) -> bool:
	return cout.keys().all(func(res): return E.disponible(res) + _de_la_cite(res) >= int(cout[res]))


## Aller chercher ce qui manque à un plan fantôme.
func _apporter(o: Node) -> bool:
	var m: Dictionary = p.camp.manque(o)
	for res in m:
		if _de_la_cite(res) >= int(m[res]):
			continue
		_activite = "camp:" + str(o.chantier.get("recette", ""))
		if _obtenir(res, int(m[res]), 1):
			return true
	return false


## Le poste du geste qui manque au prochain passage d'âge (four de fondeur pour le bronze), ou "".
func _poste_du_passage() -> String:
	for tt in D.technologies:
		if T.etat(tt["id"]) != "eclairee":
			continue
		var g: String = T.geste_manquant(tt["id"])
		if g != "":
			for pid in postes_par_evenement.get(g, []):
				return str(pid)
	return ""


## Batir un bâtiment du camp dont l'événement remplit un objectif.
func _batir(r: Dictionary) -> bool:
	if p.camp == null or (p.feu_tribu() == null and (r.get("camp_seulement", false) or r.has("remplace"))) or not E.savoir_atteint(r):
		return false
	for o in p.camp.chantiers():
		if str(o.chantier.get("recette", "")).get_slice("@", 0) == r["id"]:
			return _aller_agir(o, 0) if p.camp.deposable(o) else _apporter(o)
	var v: Dictionary = p.camp.verifier(r)
	# un bâtiment de passage d'âge (four de fondeur) se pose en plan fantôme tout de suite, comme le
	# ferait un joueur ; on y apporte ensuite ce qui manque (argile, pots…) au fil des allers-retours
	if v["ok"] and (_reunis(r.get("cout", {})) or str(r.get("place_objet", "")) == _poste_du_passage()):
		var pos: Vector2 = p.camp.proposer_place(r)
		if not is_nan(pos.x):
			return p.camp.poser_chantier(r, pos) != null
		_bloque(str(r["id"]), "bâtir : aucune place au camp")
		return false
	if not v["ok"]:
		_bloque(str(r["id"]), "bâtir : %s" % v)
	var cout: Dictionary = r.get("cout", {})
	for res in cout:
		if E.disponible(res) + _de_la_cite(res) < int(cout[res]):
			return _obtenir(res, int(cout[res]), 1)
	return false


# ------------------------------------------------------------------ explorer
func _explorer(h: Node) -> bool:
	_activite = "explorer" if _activite == "explorer" or _activite.begins_with("explorer") else "explorer:" + _activite
	if _explore_reste > 0.0 and not is_nan(h.cible.x):
		_explore_reste -= PAS_DECISION
		return true
	var case := Vector2i(floori(h.position.x / 256.0), floori(h.position.y / 256.0))
	_explores[case] = true
	# vers la case voisine la moins vue, sans trop s'éloigner du camp
	var centre: Vector2 = p.feu_tribu().position if p.feu_tribu() else _depart
	var best := Vector2.ZERO
	var note := INF
	for k in 12:
		var a := float(k) / 12.0 * TAU + rng.randf() * 0.4
		var q: Vector2 = h.position + Vector2(cos(a), sin(a)) * 320.0
		var c := Vector2i(floori(q.x / 256.0), floori(q.y / 256.0))
		var s := (50.0 if _explores.has(c) else 0.0) + q.distance_to(centre) / 400.0 + rng.randf() * 4.0
		if p.monde.eau_bloque(q):
			s += 30.0
		if s < note:
			note = s
			best = q
	h.aller_vers(best)
	_explore_reste = 6.0
	return true


# ------------------------------------------------------------------ rapports
func _fin_de_partie() -> void:
	var g: int = E.graine
	M["duree_s"] = _t()
	M["membres_fin"] = E.membres.size()
	M["age_fin"] = T.age_courant()
	M["maitrises_fin"] = _compte("maitrisee")
	M["stock_fin"] = E.tout_le_stock().duplicate()
	M["etats_savoirs"] = {}
	for tt in D.technologies:
		M["etats_savoirs"][tt["id"]] = T.etat(tt["id"])
	var f := FileAccess.open(sortie.path_join("graine_%d.json" % g), FileAccess.WRITE)
	f.store_string(JSON.stringify(M, "\t"))
	f.close()
	print("graine %d : %s à %.0f s, %d savoirs maîtrisés, âge %s, %d membres, %d morts, %d essais (%d presque), %d recettes" % [
		g, M["fin"]["raison"], t, M["maitrises_fin"], M["age_fin"], E.membres.size(), M["morts"].size(),
		M["essais"], M["essais_presque"], M["recettes"].size()])
	_resultats.append(M)


var _resultats: Array = []


func _min(s: float) -> String:
	return "%d min %02d" % [int(s) / 60, int(s) % 60] if s >= 0.0 else "—"


func _rapport_global() -> void:
	# toutes les parties du dossier (lancées en parallèle par tests/equilibrage.sh)
	_resultats.clear()
	var dir := DirAccess.open(sortie)
	if dir:
		for fichier in dir.get_files():
			if fichier.begins_with("graine_") and fichier.ends_with(".json"):
				var j = JSON.parse_string(FileAccess.get_file_as_string(sortie.path_join(fichier)))
				if j is Dictionary:
					_resultats.append(j)
	_resultats.sort_custom(func(a, b): return int(a["graine"]) < int(b["graine"]))
	var L: PackedStringArray = []
	var alertes := _alertes()
	L.append("# Rapport du joueur automatique (%s)" % Time.get_datetime_string_from_system().substr(0, 16))
	L.append("")
	var gs := []
	for m in _resultats:
		gs.append(int(m["graine"]))
	L.append("Graines : %s ; durée max %d min de jeu par partie." % [str(gs), int(minutes)])
	L.append("")
	L.append("## Problèmes d'équilibre repérés (%d)" % alertes.size())
	L.append("")
	if alertes.is_empty():
		L.append("Aucun : tout est dans les bornes fixées par tests/joueur_auto.gd (SEUILS).")
	for a in alertes:
		L.append("- " + a)
	L.append("")
	L.append("## Parties")
	L.append("")
	L.append("| Graine | Fin | Durée | Feu de la tribu | Savoirs maîtrisés | Âge | Membres | Morts | Essais (presque) | Recettes |")
	L.append("|---|---|---|---|---|---|---|---|---|---|")
	for m in _resultats:
		L.append("| %d | %s | %s | %s | %d | %s | %d | %d | %d (%d) | %d |" % [m["graine"], m["fin"]["raison"],
			_min(m["duree_s"]), _min(m["feu_tribu_t"]), m["maitrises_fin"], m["age_fin"], m["membres_fin"],
			m["morts"].size(), m["essais"], m["essais_presque"], m["recettes"].size()])
	# savoirs : moment moyen de maîtrise, et ceux jamais atteints
	L.append("")
	L.append("## Savoirs (moment de maîtrise, médiane sur les parties)")
	L.append("")
	L.append("| Savoir | Éclairé | Commencé | Maîtrisé | Parties |")
	L.append("|---|---|---|---|---|")
	for tt in _savoirs_tries():
		var id: String = tt["id"]
		var ec := []
		var co := []
		var ma := []
		for m in _resultats:
			var s: Dictionary = m["savoirs"].get(id, {})
			if s.has("eclairee"):
				ec.append(s["eclairee"])
			if s.has("commencee"):
				co.append(s["commencee"])
			if s.has("maitrisee"):
				ma.append(s["maitrisee"])
		if ec.is_empty():
			continue
		L.append("| %s | %s | %s | %s | %d/%d |" % [id, _min(_mediane(ec)), _min(_mediane(co)), _min(_mediane(ma)), ma.size(), _resultats.size()])
	# la cité (instants depuis le début de la partie)
	L.append("")
	L.append("## Cité")
	L.append("")
	for m in _resultats:
		var c: Dictionary = m.get("cite", {})
		if c.is_empty() or float(c["naissance_t"]) < 0.0:
			continue
		var tailles: Array = c["paliers"].keys().map(func(k): return "%s hab. à %s" % [k, _min(c["paliers"][k])])
		var freins: Array = _tri(c["freins"]).map(func(k): return "%s %s" % [k if k != "" else "aucun", _min(c["freins"][k])])
		L.append("- graine %d : née à %s ; %s ; règne à %s (%d souverains) ; freins : %s ; quartiers %s ; expéditions %s" % [m["graine"],
			_min(c["naissance_t"]), ", ".join(tailles), _min(c["regne_t"]), c["souverains"], ", ".join(freins), c["traces"], c["expeditions"]])
	# blocages
	L.append("")
	L.append("## Ce qui bloque (temps cumulé, toutes parties)")
	L.append("")
	var bl := {}
	for m in _resultats:
		for k in m["blocages"]:
			for r in m["blocages"][k]:
				var c: String = "%s : %s" % [k, r]
				bl[c] = float(bl.get(c, 0.0)) + float(m["blocages"][k][r])
	for c in _tri(bl).slice(0, 20):
		L.append("- %s — %s" % [c, _min(bl[c])])
	# ressources cherchées sans source
	L.append("")
	L.append("## Ressources introuvables (temps passé à les chercher sans en voir)")
	L.append("")
	var ma2 := {}
	for m in _resultats:
		for k in m["manques"]:
			ma2[k] = float(ma2.get(k, 0.0)) + float(m["manques"][k])
	for k in _tri(ma2).slice(0, 20):
		L.append("- %s — %s" % [k, _min(ma2[k])])
	# abondance
	L.append("")
	L.append("## Récolte et stocks (moyenne par partie)")
	L.append("")
	L.append("| Ressource | Récolté | Consommé | Stock max | Stock fin |")
	L.append("|---|---|---|---|---|")
	var tot := {}
	for m in _resultats:
		for k in m["recolte"]:
			tot[k] = float(tot.get(k, 0.0)) + float(m["recolte"][k])
	for k in _tri(tot):
		var c := 0.0
		var sm := 0.0
		var sf := 0.0
		for m in _resultats:
			c += float(m["consomme"].get(k, 0))
			sm += float(m["stock_max"].get(k, 0))
			sf += float(m["stock_fin"].get(k, 0))
		var nb := float(_resultats.size())
		L.append("| %s | %.0f | %.0f | %.0f | %.0f |" % [k, tot[k] / nb, c / nb, sm / nb, sf / nb])
	# temps par activité
	L.append("")
	L.append("## Où passe le temps (part du temps de jeu)")
	L.append("")
	var act := {}
	var total := 0.0
	for m in _resultats:
		for k in m["activites"]:
			var cle: String = str(k).split(":")[0]
			act[cle] = float(act.get(cle, 0.0)) + float(m["activites"][k])
			total += float(m["activites"][k])
	for k in _tri(act):
		L.append("- %s : %.0f %%" % [k, 100.0 * float(act[k]) / maxf(total, 1.0)])
	# survie
	L.append("")
	L.append("## Survie")
	L.append("")
	for m in _resultats:
		var morts := []
		for d in m["morts"]:
			morts.append("%s à %s" % [d["cause"], _min(d["t"])])
		var bil: Array = m["bilans"]
		var manques := 0
		for b in bil:
			if int(b.get("mange", 0)) < int(b.get("besoin", 0)) or not b.get("eau", true):
				manques += 1
		L.append("- graine %d : besoins au plus bas %s ; sous l'alerte %s ; jours de disette %d/%d ; naissances %d ; attaques %d ; morts : %s" % [
			m["graine"], _arrondi(m["besoins_min"]), _arrondi(m["alertes"]), manques, bil.size(), m["naissances"],
			m["attaques"], ", ".join(morts) if not morts.is_empty() else "aucune"])
	# recettes
	L.append("")
	L.append("## Recettes trouvées (comment, au bout de combien d'essais)")
	L.append("")
	var rec := {}
	for m in _resultats:
		for id in m["recettes"]:
			var r: Dictionary = m["recettes"][id]
			if not rec.has(id):
				rec[id] = []
			rec[id].append("%s %s" % [r["par"], _min(r["t"])])
	for id in rec:
		L.append("- %s : %s" % [id, " ; ".join(rec[id])])
	var fa := FileAccess.open(sortie.path_join("alertes.txt"), FileAccess.WRITE)
	fa.store_string("\n".join(alertes) + ("\n" if not alertes.is_empty() else ""))
	fa.close()
	var f := FileAccess.open(sortie.path_join("rapport.md"), FileAccess.WRITE)
	f.store_string("\n".join(L) + "\n")
	f.close()
	print("rapport : ", ProjectSettings.globalize_path(sortie.path_join("rapport.md")))


## Seuils des alertes : ce qui sort de ces bornes est signalé en tête du rapport (et en
## avertissement dans l'intégration continue).
const SEUILS := {
	"feu_tribu_max_s": 600.0,          # règle d'Axel : un campement avant 10 minutes
	"blocage_max_s": 300.0,            # un savoir qui reste bloqué faute de moyen plus de 5 min
	"introuvable_max_s": 180.0,        # une ressource cherchée sans en voir plus de 3 min
	"disette_max": 0.3,                # part des jours où la tribu ne mange pas à sa faim
	"stock_max": 80,                   # une ressource qui s'entasse : trop abondante
	"naissances_avant_camp_max": 2,    # avant le feu de la tribu, la tribu est nomade
	"essais_par_recette_max": 40,      # une recette qu'on ne trouve qu'après tant d'essais
}


func _alertes() -> Array:
	var A: Array = []
	var nb := _resultats.size()
	for m in _resultats:
		var g := int(m["graine"])
		if str(m["fin"].get("raison", "")).begins_with("tribu éteinte"):
			A.append("graine %d : la tribu s'éteint à %s (%s)" % [g, _min(m["fin"]["t"]), m["fin"]["raison"]])
		var ft := float(m["feu_tribu_t"])
		if ft < 0.0 or ft > SEUILS["feu_tribu_max_s"]:
			A.append("graine %d : feu de la tribu %s (but : avant 10 min)" % [g, "jamais allumé" if ft < 0.0 else "à " + _min(ft)])
		var causes := {}
		for d in m["morts"]:
			causes[d["cause"]] = int(causes.get(d["cause"], 0)) + 1
		for c in causes:
			A.append("graine %d : %d mort(s) de %s" % [g, causes[c], c])
		var avant := 0
		for a in m["arrivees"]:
			if (ft < 0.0 or float(a["t"]) < ft) and float(a["t"]) > 30.0:
				avant += 1
		var recrues := int(m["evenements"].get("membre_recrute", 0))
		if avant - recrues > SEUILS["naissances_avant_camp_max"]:
			A.append("graine %d : %d naissances avant même le feu de la tribu (tribu encore nomade)" % [g, avant - recrues])
		var bil: Array = m["bilans"]
		var dis := 0
		for b in bil:
			if int(b.get("mange", 0)) < int(b.get("besoin", 0)):
				dis += 1
		if bil.size() >= 3 and float(dis) / bil.size() > SEUILS["disette_max"]:
			A.append("graine %d : disette %d jours sur %d" % [g, dis, bil.size()])
		# la tribu s'use sans manquer de rien : froid ou chaleur du camp, toits
		# seulement si ça dure jusqu'à la fin (les 3 derniers jours) : les premiers jours, avant les
		# abris et les vêtements, ne comptent pas
		var usure := {}
		for b in bil.slice(maxi(0, bil.size() - 3)):
			for type in b.get("climat", {}):
				usure[type] = maxi(int(usure.get(type, 0)), int(b["climat"][type]))
			for type in usure.keys():
				if not b.get("climat", {}).has(type):
					usure.erase(type)
		for type in usure:
			A.append("graine %d : camp exposé %s (niveau %d) : la tribu s'use chaque jour sans vêtements adaptés pour tous" % [g, {"froid": "au froid", "chaleur": "à la chaleur"}.get(type, "au " + str(type)), usure[type]])
	# blocages faute de moyen (pas les prérequis normaux)
	var bl := {}
	for m in _resultats:
		for k in m["blocages"]:
			for r in m["blocages"][k]:
				if str(r).begins_with("Il faut d'abord") or str(r).begins_with("Trop tôt"):
					continue
				var c: String = "%s : %s" % [k, r]
				bl[c] = float(bl.get(c, 0.0)) + float(m["blocages"][k][r]) / nb
	for c in _tri(bl):
		if float(bl[c]) > SEUILS["blocage_max_s"]:
			A.append("bloqué en moyenne %s par partie — %s" % [_min(bl[c]), c])
	var ma := {}
	for m in _resultats:
		for k in m["manques"]:
			ma[k] = float(ma.get(k, 0.0)) + float(m["manques"][k]) / nb
	for k in _tri(ma):
		if float(ma[k]) > SEUILS["introuvable_max_s"]:
			A.append("« %s » cherché sans en voir %s par partie en moyenne" % [k, _min(ma[k])])
	var sm := {}
	for m in _resultats:
		for k in m["stock_max"]:
			sm[k] = maxi(int(sm.get(k, 0)), int(m["stock_max"][k]))
	for k in _tri(sm):
		if int(sm[k]) > SEUILS["stock_max"]:
			A.append("« %s » s'entasse (jusqu'à %d en stock) : trop abondant ou sans usage" % [k, sm[k]])
	for m in _resultats:
		var avant_essais := 0
		var ordre: Array = m["recettes"].keys()
		ordre.sort_custom(func(a, b): return float(m["recettes"][a]["t"]) < float(m["recettes"][b]["t"]))
		for id in ordre:
			var r: Dictionary = m["recettes"][id]
			var e := int(r["essais"]) - avant_essais
			avant_essais = int(r["essais"])
			if r["par"] == "essai" and e > SEUILS["essais_par_recette_max"]:
				A.append("graine %d : « %s » trouvée après %d essais à l'aveugle" % [int(m["graine"]), id, e])
	return A


func _mediane(l: Array) -> float:
	if l.is_empty():
		return -1.0
	var s := l.duplicate()
	s.sort()
	return float(s[s.size() / 2])


func _tri(d: Dictionary) -> Array:
	var k := d.keys()
	k.sort_custom(func(a, b): return float(d[a]) > float(d[b]))
	return k


func _arrondi(d: Dictionary) -> String:
	var l := []
	for k in d:
		l.append("%s %.0f" % [k, float(d[k])])
	return "{" + ", ".join(l) + "}"
