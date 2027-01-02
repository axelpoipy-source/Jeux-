extends Node
## Système générique de l'arbre masqué, à POINTS DE SAVOIR (décision d'Axel, 21/12) : plus de coût
## en ressources, plus d'objectifs ni de temps d'étude. Le joueur gagne des points en découvrant
## (première fois qu'un évènement du monde survient, recette trouvée, nouveau venu dans la tribu)
## et les dépense dans l'arbre : le savoir est maîtrisé tout de suite.
## On suit le cours de l'arbre : seul un savoir dont le parent est maîtrisé sort de l'ombre (un « ? »
## dans l'arbre, état « eclairee ») et peut s'acheter ; un savoir « decouverte_requise » (passage
## d'âge : cuivre, bronze, fer…) attend en plus que son matériau soit trouvé (« eclairee_par »).
## Règles et prix : data/technologies/branches.json « points_savoir ». Savoirs : data/technologies/.

signal technologie_eclairee(id: String)
signal technologie_commencee(id: String)   # gardé pour les anciens branchements : plus émis
signal technologie_maitrisee(id: String)
signal progression_changee
signal points_gagnes(n: int, raison: String)

const CACHEE := "cachee"
const ECLAIREE := "eclairee"
const EN_APPRENTISSAGE := "en_apprentissage"   # ancien état (sauvegardes d'avant le 21/12)
const MAITRISEE := "maitrisee"

var etats: Dictionary = {}   # id -> {etat, progression: {}, temps_restant}
var points := 0              # points de savoir à dépenser
var points_gagnes_total := 0
var pratique := 0            # gestes comptés vers le prochain point de pratique (points_savoir.pratique)


func _ready() -> void:
	Etat.evenement.connect(_sur_evenement)
	Etat.recette_decouverte.connect(func(_id): gagner(int(conf().get("par_recette", 1)), "recette"))


static func conf() -> Dictionary:
	return Donnees.points_savoir


func reinitialiser() -> void:
	etats.clear()
	points = int(conf().get("depart", 0))
	points_gagnes_total = 0
	pratique = 0
	for t in Donnees.technologies:
		etats[t["id"]] = {"etat": CACHEE, "progression": {}, "temps_restant": 0.0}
	_ouvrir_suivants(false)
	progression_changee.emit()


## Mode créatif (scripts/creatif.gd) : tous les savoirs sont acquis d'emblée, sans rien célébrer.
func tout_maitriser() -> void:
	for id in etats:
		etats[id]["etat"] = MAITRISEE
		etats[id]["temps_restant"] = 0.0
	points = 0
	progression_changee.emit()


func etat(id: String) -> String:
	return etats.get(id, {}).get("etat", CACHEE)


func visibles() -> Array:
	var res := []
	for t in Donnees.technologies:
		if etat(t["id"]) != CACHEE:
			res.append(t)
	return res


func est_debloque(cle: String) -> bool:
	for t in Donnees.technologies:
		if etat(t["id"]) == MAITRISEE and cle in t.get("effets", {}).get("debloque", []):
			return true
	return false


## Ce qu'il faut apprendre pour satisfaire req (« debloque » ou « technologie ») : le savoir, s'il est
## déjà entrevu (« ? ») ; encore caché, seulement l'indice de l'objet (« message »).
func a_apprendre(req: Dictionary) -> String:
	for t in Donnees.technologies:
		if etat(t["id"]) == ECLAIREE and (t["id"] == req.get("technologie", "") \
				or (req.has("debloque") and req["debloque"] in t.get("effets", {}).get("debloque", []))):
			return str(Donnees.toucher.get("texte_savoir", "%s")) % t["nom"]
	return str(req.get("message", Langue.t("Impossible pour l'instant.")))


func modificateur(cle: String) -> float:
	if not _qui_modifie.has(cle):
		_qui_modifie[cle] = Donnees.technologies.filter(func(t): return t.get("effets", {}).get("modificateurs", {}).has(cle))
	var m := 1.0
	for t in _qui_modifie[cle]:
		if etat(t["id"]) == MAITRISEE:
			m *= float(t["effets"]["modificateurs"][cle])
	return m * Etat.modificateur_porte(cle)


var _qui_modifie: Dictionary = {}      # modificateur -> les savoirs qui y touchent (demandé à chaque image)


# ------------------------------------------------------------------ points de savoir
## Prix d'un savoir en points : « points » du savoir, sinon d'après son époque
## (points_savoir.prix_par_epoque, le dernier prix vaut pour les époques suivantes).
func prix(id: String) -> int:
	var t: Dictionary = Donnees.technologies_par_id.get(id, {})
	var base := 1
	if t.has("points"):
		base = int(t["points"])
	else:
		var liste: Array = conf().get("prix_par_epoque", [1])
		if not liste.is_empty():
			base = int(liste[mini(epoque(id), liste.size() - 1)])
	# chaque savoir de plus du même âge demande plus de recul (21/12, Axel : « les savoirs sont trop
	# faciles à avoir ») : +1 point tous les « croissance_par_savoirs » savoirs déjà maîtrisés de cet âge
	var tous := int(conf().get("croissance_par_savoirs", 0))
	if tous > 0:
		base += maitrises_de_l_age(str(t.get("age", ""))) / tous
	# l'écriture garde la mémoire des essais : les savoirs suivants coûtent moins (modificateurs.prix_savoir)
	return maxi(1, roundi(base * modificateur("prix_savoir")))


## Nombre de savoirs maîtrisés de cet âge.
func maitrises_de_l_age(age: String) -> int:
	var n := 0
	for tt in Donnees.technologies:
		if str(tt.get("age", "")) == age and etat(tt["id"]) == MAITRISEE:
			n += 1
	return n


## Points d'un « point de pratique » selon l'âge atteint (« pratique_points_par_age », rang de l'âge
## dans branches.json « ages ») : plus tard, les savoirs coûtent plus et les premières fois se font rares ;
## sans cela un savoir de l'Antiquité classique demandait 10 à 17 minutes de jeu (critique du 23/12).
func points_de_pratique() -> int:
	var l: Array = conf().get("pratique_points_par_age", [1])
	if l.is_empty():
		return 1
	var rang := 0
	var courant := age_courant()
	for i in Donnees.ages.size():
		if Donnees.ages[i]["id"] == courant:
			rang = i
	return maxi(1, int(l[mini(rang, l.size() - 1)]))


## Assez de points en attente : s'exercer n'en rapporte plus tant qu'on ne les dépense pas
## (« pratique_reserve » fois le « ? » le plus cher de l'arbre). Sans cela, la tribu en entassait une
## centaine en cherchant le fer, puis apprenait 19 savoirs en quelques minutes. Les découvertes
## comptent toujours, et on peut toujours s'offrir n'importe quel « ? ».
func reserve_pleine() -> bool:
	var fois := float(conf().get("pratique_reserve", 0))
	if fois <= 0.0:
		return false
	if not etats.is_empty() and etats.values().all(func(e): return e["etat"] == MAITRISEE):
		return true                       # plus rien à apprendre
	var cher := 0
	for t in Donnees.technologies:
		if etat(t["id"]) == ECLAIREE:
			cher = maxi(cher, prix(t["id"]))
	return cher > 0 and points >= cher * fois


## Les scribes de la cité ont-ils assez d'avance ? À partir du savoir « scribes_reserve_apres », ils suivent la
## même limite que l'exercice et travaillent ailleurs (scripts/cite.gd) : sans cela une grande ville entassait
## des milliers de points, et tous les savoirs du futur s'apprenaient d'un coup.
func scribes_en_avance() -> bool:
	return etat(str(conf().get("scribes_reserve_apres", ""))) == MAITRISEE and reserve_pleine()


## Ajoute des points (découverte) ; « raison » sert à l'affichage (recette, evenement, membre).
func gagner(n: int, raison := "") -> void:
	if n <= 0 or not Etat.en_cours or Etat.invite or Etat.creatif:
		return
	points += n
	points_gagnes_total += n
	points_gagnes.emit(n, raison)
	progression_changee.emit()


## Un évènement du monde vient de survenir (Etat.signaler) : points de la découverte, et un point de
## pratique tous les « pratique » gestes utiles (on apprend aussi en refaisant : la tribu ne reste
## jamais bloquée faute de nouveauté). Les évènements subis ne comptent pas.
func noter_evenement(ev: String, premiere_fois: bool) -> void:
	gagner(points_evenement(ev, premiere_fois), "evenement:" + ev)
	var tous := int(conf().get("pratique", 0))
	if tous <= 0 or not Etat.en_cours:
		return
	for motif in conf().get("ignores", []):
		if ev.match(str(motif)):
			return
	if reserve_pleine():
		return
	pratique += 1
	if pratique >= tous:
		pratique = 0
		gagner(points_de_pratique(), "pratique")


## Points d'un évènement du monde : seulement la première fois (Etat.signaler le dit), sauf ceux
## de « repetables » (un nouveau venu dans la tribu compte à chaque fois). Les évènements subis
## (« ignores » : nuit, blessure, deuil…) ne rapportent rien : c'est la curiosité qui paie.
func points_evenement(ev: String, premiere_fois: bool) -> int:
	var c := conf()
	for motif in c.get("repetables", {}):
		if ev.match(str(motif)):
			return int(c["repetables"][motif])
	if not premiere_fois:
		return 0
	for motif in c.get("ignores", []):
		if ev.match(str(motif)):
			return 0
	for motif in c.get("evenements", {}):
		if ev.match(str(motif)):
			return int(c["evenements"][motif])
	return int(c.get("par_evenement", 1))


## Le matériau du passage d'âge est-il trouvé (« decouverte_requise » + « eclairee_par ») ?
func decouverte_faite(id: String) -> bool:
	var t: Dictionary = Donnees.technologies_par_id[id]
	if not t.get("decouverte_requise", false):
		return true
	return geste_fait(id) and decouvert_materiau(id)


## Le matériau du passage d'âge est trouvé (un des évènements « eclairee_par » vu).
func decouvert_materiau(id: String) -> bool:
	var t: Dictionary = Donnees.technologies_par_id[id]
	if not t.get("decouverte_requise", false):
		return true
	var d = t.get("eclairee_par", [])
	for ev in (d if d is Array else [d]):
		if Etat.evenements_vus.has(str(ev)):
			return true
	return false


## Les gestes à avoir faits en plus du matériau trouvé (« decouverte_aussi », tous requis) : entrer
## dans l'âge du bronze demande d'avoir fondu du cuivre au four (critique du 23/12 : on y entrait sans
## avoir bâti de four ni fondu de métal).
func geste_fait(id: String) -> bool:
	return geste_manquant(id) == ""


## Le premier geste « decouverte_aussi » pas encore fait, ou "".
func geste_manquant(id: String) -> String:
	for ev in Donnees.technologies_par_id.get(id, {}).get("decouverte_aussi", []):
		if not Etat.evenements_vus.has(str(ev)):
			return str(ev)
	return ""


func peut_apprendre(id: String) -> Dictionary:
	var t: Dictionary = Donnees.technologies_par_id[id]
	if etat(id) != ECLAIREE:
		return {"ok": false, "raison": ""}
	for p in t.get("prerequis", []):
		if etat(p) != MAITRISEE:
			return {"ok": false, "raison": Langue.t("Il faut d'abord : ") + Donnees.technologies_par_id[p]["nom"]}
	var ep := epoque_ouverte(id)
	if not ep["ok"]:
		return ep
	if not geste_fait(id):
		return {"ok": false, "raison": str(t.get("a_faire_aussi", Langue.t("Pas encore fait")))}
	if not decouverte_faite(id):
		return {"ok": false, "raison": Langue.t("Pas encore trouvé")}
	var n := prix(id)
	if points < n:
		return {"ok": false, "raison": Langue.n(n - points, "Encore %d point de savoir", "Encore %d points de savoir")}
	return {"ok": true, "raison": ""}


## Époque d'un savoir : rang dans data/technologies/branches.json « epoques », d'après sa date.
func epoque(id: String) -> int:
	var ans := float(Donnees.technologies_par_id[id].get("il_y_a_ans", 0))
	var rang := 0
	var liste: Array = Donnees.epoques.get("liste", [])
	for i in liste.size():
		if ans <= float(liste[i]["depuis_ans"]):
			rang = i
	return rang


## On ne brûle pas les étapes : l'époque précédente doit être maîtrisée à la part voulue.
func epoque_ouverte(id: String) -> Dictionary:
	var rang := epoque(id)
	var liste: Array = Donnees.epoques.get("liste", [])
	if rang == 0 or liste.is_empty():
		return {"ok": true, "raison": ""}
	var total := 0
	var faits := 0
	for t in Donnees.technologies:
		if epoque(t["id"]) == rang - 1:
			total += 1
			if etat(t["id"]) == MAITRISEE:
				faits += 1
	# part propre à l'époque (« part_requise » dans sa ligne de « liste »), sinon la part commune
	var part := float(liste[rang - 1].get("part_requise", Donnees.epoques.get("part_requise", 0.5)))
	var requis := ceili(part * total)
	if faits >= requis:
		return {"ok": true, "raison": ""}
	return {"ok": false, "raison": Langue.t("Trop tôt : maîtrise d'abord %d savoir(s) de plus du %s.") % [requis - faits, liste[rang - 1]["nom"]]}


## Dépense les points du savoir : il est maîtrisé tout de suite (nom gardé : tout le jeu l'appelle).
func commencer(id: String) -> bool:
	if not peut_apprendre(id)["ok"]:
		return false
	if Etat.invite:
		Etat.pour_hote.emit("apprendre", [id], false)
		return true
	points -= prix(id)
	maitriser(id)
	return true


func apprendre(id: String) -> bool:
	return commencer(id)


## Maîtrise un savoir (achat, ou tests) : effets, messages, et ses enfants sortent de l'ombre.
func maitriser(id: String) -> void:
	var e: Dictionary = etats[id]
	if e["etat"] == MAITRISEE:
		return
	e["etat"] = MAITRISEE
	e["temps_restant"] = 0.0
	var t: Dictionary = Donnees.technologies_par_id[id]
	technologie_maitrisee.emit(id)
	Etat.dire(Langue.t("Savoir maîtrisé : ") + t["nom"])
	# ce que ce savoir laisse entrevoir (« message_maitrise ») : où chercher la suite
	if t.has("message_maitrise"):
		Etat.dire(str(t["message_maitrise"]))
	Etat.essayer("signal:maitrise_" + id)
	_ouvrir_suivants(true)
	progression_changee.emit()


## Chaque savoir dont tous les prérequis sont maîtrisés sort de l'ombre : un « ? » dans l'arbre.
func _ouvrir_suivants(annoncer: bool) -> void:
	for t in Donnees.technologies:
		var id: String = t["id"]
		if etat(id) != CACHEE:
			continue
		var pret := true
		for p in t.get("prerequis", []):
			if etat(p) != MAITRISEE:
				pret = false
		if not pret:
			continue
		etats[id]["etat"] = ECLAIREE
		if annoncer:
			technologie_eclairee.emit(id)
			Etat.essayer("signal:technologie_eclairee")


## Plus d'objectifs : gardé pour les appelants d'avant (un savoir s'apprend d'un coup).
func objectifs_remplis(_id: String) -> bool:
	return true


## Un savoir qui s'apprend en le faisant (« appris_par » : l'évènement du geste) est maîtrisé aussitôt,
## sans point : le lit de feuilles, faisable dès le départ (Axel, 18/12), restait sinon à acheter
## une fois étendu (critique du 22/12).
func _sur_evenement(ev: String) -> void:
	# l'idée d'un savoir (« eclairee_par ») : notée quand survient ce qui l'évoque, même s'il est
	# encore dans l'ombre ; son message n'est dit que s'il est déjà un « ? » de l'arbre
	for t in Donnees.technologies:
		var id: String = t["id"]
		if not etats.has(id) or etat(id) == MAITRISEE:
			continue
		if ev == str(t.get("appris_par", "")) and etat(id) == ECLAIREE and not Etat.invite:
			maitriser(id)
			continue
		if etats[id].get("idee", false):
			continue
		var d = t.get("eclairee_par", [])
		if ev in (d if d is Array else [d]):
			etats[id]["idee"] = true
			if etat(id) == ECLAIREE:
				if t.has("message_eclairement"):
					Etat.dire(str(t["message_eclairement"]))
				technologie_eclairee.emit(id)
			progression_changee.emit()


## L'idée d'un savoir est-elle venue (ce qui l'évoque est survenu) ?
func idee(id: String) -> bool:
	return etats.get(id, {}).get("idee", false)


func vers_dict() -> Dictionary:
	var d := etats.duplicate(true)
	d["_points"] = {"points": points, "total": points_gagnes_total, "pratique": pratique}
	return d


func depuis_dict(d: Dictionary) -> void:
	reinitialiser()
	var rendus := 0
	# un savoir qui a changé de nom (« ancien_id ») se retrouve sous le nouveau
	for t in Donnees.technologies:
		if d.has(t.get("ancien_id", "")) and not d.has(t["id"]):
			d = d.duplicate()
			d[t["id"]] = d[t["ancien_id"]]
	for id in d:
		if etats.has(id):
			etats[id] = d[id].duplicate(true)
			etats[id]["temps_restant"] = 0.0
			etats[id]["progression"] = {}
	if d.has("_points"):
		points = int(d["_points"].get("points", 0))
		points_gagnes_total = int(d["_points"].get("total", points))
		pratique = int(d["_points"].get("pratique", 0))
	else:
		# sauvegarde d'avant les points (21/12) : on offre de quoi racheter les savoirs entrevus
		points = 0
	# un savoir qu'on était en train d'apprendre est rendu : redevenu « ? », ses points offerts
	for id in etats:
		if etats[id]["etat"] == EN_APPRENTISSAGE:
			etats[id]["etat"] = ECLAIREE
			rendus += prix(id)
	points += rendus
	# un savoir entrevu dont le parent n'est pas maîtrisé retourne dans l'ombre (ancienne règle)
	for t in Donnees.technologies:
		if etat(t["id"]) == ECLAIREE:
			for p in t.get("prerequis", []):
				if etat(p) != MAITRISEE:
					etats[t["id"]]["etat"] = CACHEE
	_ouvrir_suivants(false)
	# geste déjà fait dans une sauvegarde d'avant « appris_par » : son savoir est acquis
	for t in Donnees.technologies:
		if etat(t["id"]) == ECLAIREE and Etat.evenements_vus.has(str(t.get("appris_par", ""))):
			etats[t["id"]]["etat"] = MAITRISEE
	_ouvrir_suivants(false)
	if Etat.creatif:
		tout_maitriser()
		return
	progression_changee.emit()


## Avancement d'un savoir, de 0 à 1 (plus d'étude : 0 ou 1).
func avancement(id: String) -> float:
	return 1.0 if etat(id) == MAITRISEE else 0.0


## Un âge est ouvert quand l'une de ses technologies est sortie de l'ombre (la préhistoire l'est
## toujours) : son onglet devient consultable dans l'arbre des savoirs.
func age_ouvert(age: String) -> bool:
	if not Donnees.ages.is_empty() and Donnees.ages[0]["id"] == age:
		return true
	for t in Donnees.technologies:
		if t.get("age", "") == age and etat(t["id"]) != CACHEE:
			return true
	return false


## Un âge est atteint quand son savoir d'entrée (« ages[].entree_id ») est maîtrisé : c'est le
## passage d'âge, célébré par le HUD ; l'interface prend alors l'habillage de l'âge. La préhistoire
## est atteinte d'emblée. En mode créatif, c'est le joueur qui choisit l'époque.
func age_atteint(age: String) -> bool:
	for i in Donnees.ages.size():
		var a: Dictionary = Donnees.ages[i]
		if a["id"] == age:
			if Etat.creatif:
				return i <= Creatif.rang_epoque()
			if i == 0:
				return true
			return a.has("entree_id") and etat(str(a["entree_id"])) == MAITRISEE
	return false


## Dernier âge atteint (id), dans l'ordre de l'histoire.
func age_courant() -> String:
	var res := ""
	for a in Donnees.ages:
		if age_atteint(a["id"]):
			res = a["id"]
	return res
