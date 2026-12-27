extends Node
## Gouverner (troisième étape de la cité, demandes d'Axel du 23/12) : dès le savoir « savoir » de
## data/regne.json, on ne dirige plus un personnage. Un souverain règne depuis la vue d'en haut, avec un
## titre qui grandit avec la cité ; il vieillit, meurt, et un héritier lui succède. Des décrets orientent
## la cité, des expéditions rapportent ce que le personnage allait chercher lui-même.
## L'état est dans Etat.cite["regne"] ; les fenêtres, dans scripts/fenetre_regne.gd.

var cite: Node2D = null
var partie: Node = null
var _memo: Dictionary = {}           # effets additionnés depuis la dernière seconde
var promenade := false               # le souverain marche dans sa ville, on ne remonte pas tout seul
var _a_annoncer := false             # une succession que le joueur n'a pas encore vue


func configurer(c: Node2D, p: Node) -> void:
	cite = c
	partie = p


static func conf() -> Dictionary:
	return Donnees.regne


func etat() -> Dictionary:
	return Etat.cite.get("regne", {})


func en_place() -> bool:
	return not etat().is_empty()


func savoir_acquis() -> bool:
	return Technologies.etat(str(conf()["savoir"])) == Technologies.MAITRISEE


## Ce qui manque encore pour régner, une fois l'un des deux acquis : assez d'habitants, ou le savoir. Il est à côté du
## chemin de l'imprimerie : sans ce mot, une ville de 4 000 habitants passait devant (partie de zéro, 27/12).
func attente() -> String:
	if en_place() or Etat.creatif:
		return ""
	var t: Dictionary = conf()["textes"]
	if savoir_acquis():
		return str(t["presque"]) % int(conf()["habitants_min"])
	if cite.population() >= int(conf()["habitants_min"]) and Technologies.etat(str(conf()["savoir"])) == Technologies.ECLAIREE:
		return str(t["sans_savoir"]) % str(Donnees.technologies_par_id[conf()["savoir"]]["nom"])
	return ""


## Le règne commence une fois le savoir acquis et la ville assez grande, le personnage au grand air
## (ni sous terre ni dans une habitation) et l'écran libre ; jamais en mode créatif, où l'on garde son
## personnage.
func peut_commencer() -> bool:
	return not Etat.creatif and savoir_acquis() and cite.population() >= int(conf()["habitants_min"]) and partie.humain != null \
		and partie.monde.au_grand_air(partie.humain.position) and partie.feu_tribu() != null and _ecran_libre()


func _ecran_libre() -> bool:
	return partie.hud._panneau == null and not partie.hud._bandeau_lu() and partie.placement.is_empty()


## Appelé chaque seconde par la cité, avant son compte.
func suivre() -> void:
	_memo.clear()
	if not en_place():
		if peut_commencer():
			commencer()
		return
	_garder_le_souverain()
	_parer()
	if not partie.vue_haute and not promenade and _ecran_libre():
		partie.ouvrir_vue_haute()
	if _a_annoncer and _ecran_libre():
		_a_annoncer = false
		partie.hud.basculer("succession")


func commencer() -> void:
	Etat.cite["regne"] = {"decrets": [], "expeditions": [], "lignee": [], "titre": "", "numero": 0, "jour": 0.0}
	_couronner(partie.humain.membre_id)
	_titre_du_jour()
	_ramener_au_feu()
	_parer()
	partie.hud.celebrer(conf()["celebration"])
	Etat.essayer("signal:regne_commence")
	if partie.vue_haute:                  # déjà en haut : la barre propose aussitôt de gouverner
		partie.hud.vue_cite._montrer_boutons()
	partie.ouvrir_vue_haute()


## La cité habille celui qui la gouverne, une seule fois ; ce qu'il portait va à la réserve.
func _parer() -> void:
	if etat().get("pare", false) or Etat.acteur != 0:
		return
	etat()["pare"] = true
	for id in conf()["atours"]:
		if Etat.quantite_sac(id) <= 0:
			Etat._entrer(Etat.inventaire, id, 1)
			Etat.ressources_connues[id] = Etat.ressources_connues.get(id, false)
		var ancien := str(Etat.tenue.get(Etat.se_porte(id), ""))
		if Etat.porter(id) and ancien != "":
			Etat.deposer(ancien, 1)
	Etat.inventaire_change.emit()


## Descendre de la vue d'en haut et marcher dans sa ville avec le souverain : la cité continue d'être
## gouvernée, et « Bâtiments » ramène en haut (partie_carte.ouvrir_vue_haute).
func se_promener() -> void:
	if not en_place():
		return
	promenade = true
	partie.fermer_vue_haute()
	partie.hud.phrase_au_point(str(conf()["textes"]["promenade"]), partie.humain.position - Vector2(0, 34))


## Celui qu'on dirigeait vit désormais près du feu : la réserve de la tribu reste à portée de main.
func _ramener_au_feu() -> void:
	var h: Node2D = partie.humain
	h.annuler()
	if not partie.camp.pres_de_la_reserve(h.position):
		h.position = partie._place_libre_pres_de(partie.feu_tribu().position + Vector2(14, 12))
	partie.camp.maj_reserve()


# ------------------------------------------------------------------ souverain et lignée
func souverain() -> Dictionary:
	return Etat.membre(int(etat().get("membre", 0)))


func _hasard(sel: Array) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, "regne"] + sel)
	return rng


## Le caractère d'un membre ne change jamais : il est tiré de la graine et de son numéro. Deux enfants qui
## se suivent n'ont pas le même, pour que des héritiers se distinguent.
func trait_de(m: Dictionary) -> Dictionary:
	var t: Array = conf()["traits"]
	return t[(int(m.get("id", 0)) + _hasard(["trait"]).randi() % t.size()) % t.size()]


## Le mot au masculin ou au féminin.
static func au_genre(d: Dictionary, m: Dictionary) -> String:
	return str(d["femme" if Apparence.est_femme(m) else "homme"])


func _couronner(id: int) -> void:
	var r := etat()
	var m := Etat.membre(id)
	var bornes: Array = conf()["age_fin"]
	var fin := _hasard(["fin", id]).randf_range(float(bornes[0]), float(bornes[1]))
	r["membre"] = id
	r["debut"] = r["jour"]
	r["fin_age"] = maxf(fin, Etat.age(m) + float(conf()["regne_min"]))
	_memo.clear()
	promenade = false
	partie.selectionner(partie.humains.get(id))
	_ramener_au_feu()


## Le souverain reste celui qu'on a choisi ; s'il est mort autrement que de vieillesse, un autre règne.
func _garder_le_souverain() -> void:
	if souverain().is_empty():
		var defunt := Etat.dernier_deces.duplicate()
		var suivants := heritiers()
		if suivants.is_empty():
			return
		_succeder(str(defunt.get("nom", "")), str(defunt.get("fin", "")), int(suivants[0]["id"]))
	elif partie.humain == null or partie.humain.membre_id != int(etat()["membre"]):
		var h: Node2D = partie.humains.get(int(etat()["membre"]))
		if h != null:
			partie.selectionner(h)


## Ceux qui peuvent régner ensuite, le premier est celui qui prend la place si le joueur ne dit rien.
func heritiers(sauf := 0) -> Array:
	var c: Dictionary = conf()["heritiers"]
	var res: Array = Etat.membres.filter(func(m): return int(m["id"]) != sauf and Etat.est_adulte(m) \
		and Etat.age(m) <= float(c["age_max"]) and not Etat.diriges.has(int(m["id"])))
	res.sort_custom(func(a, b): return Etat.age(a) < Etat.age(b))
	return res.slice(0, int(c["nombre"]))


func _mourir_de_vieillesse() -> void:
	var m := souverain()
	var id := int(m["id"])
	var suivants := heritiers(id)
	if suivants.is_empty():
		var a: Array = conf()["heritiers"]["age_nouveau"]
		suivants = [Etat.membre(Etat.ajouter_membre(_hasard(["nouveau", id]).randf_range(float(a[0]), float(a[1]))))]
	var fin := str(conf()["textes"]["mort"])
	_succeder(str(m["nom"]), fin.format({"e": "e" if Apparence.est_femme(m) else ""}), int(suivants[0]["id"]), au_genre(titre(), m))
	Etat._mourir(m, "vieillesse", fin)


func _succeder(nom: String, fin: String, suivant: int, titre_porte := "") -> void:
	var r := etat()
	r["lignee"].append({"nom": nom, "fin": fin, "titre": titre_porte, "ans": int(annees_de_regne())})
	r["choix"] = heritiers().map(func(m): return int(m["id"]))
	if not suivant in r["choix"]:
		r["choix"].push_front(suivant)
	_couronner(suivant)
	_a_annoncer = true
	Etat.essayer("signal:regne_succession")


## Le joueur préfère un autre héritier, tant que la succession est ouverte.
func choisir(id: int) -> void:
	if id in etat().get("choix", []) and not Etat.membre(id).is_empty():
		_couronner(id)


func annees_de_regne() -> float:
	return float(etat()["jour"]) - float(etat()["debut"])


# ------------------------------------------------------------------ titre
## Ses dernières années (« declin_ans » avant sa mort) : on le voit faiblir, et la fenêtre le dit.
func decline() -> bool:
	return Etat.age(souverain()) > float(etat()["fin_age"]) - float(conf()["declin_ans"])


func titre() -> Dictionary:
	for t in conf()["titres"]:
		if t["id"] == etat().get("titre", ""):
			return t
	return conf()["titres"][-1]


func _rang(id: String) -> int:
	for i in conf()["titres"].size():
		if conf()["titres"][i]["id"] == id:
			return i
	return conf()["titres"].size()


func _titre_du_jour() -> void:
	for t in conf()["titres"]:
		if t.has("habitants") and cite.population() < int(t["habitants"]):
			continue
		if t.has("age") and not Technologies.age_atteint(str(t["age"])):
			continue
		if _rang(t["id"]) >= _rang(etat()["titre"]):
			return
		var premier: bool = etat()["titre"] == ""
		etat()["titre"] = t["id"]
		if not premier:
			var texte := str(conf()["textes"]["nouveau_titre"]) % au_genre(t, souverain()).to_lower()
			partie.hud.celebrer({"titre": texte, "texte": permet(t), "icone": conf()["celebration"]["icone"]})
		return


## Ce que permet un titre, en une phrase.
static func permet(t: Dictionary) -> String:
	return "%d décret%s, %d expédition%s à la fois" % [int(t["decrets"]), "s" if int(t["decrets"]) > 1 else "",
		int(t["expeditions"]), "s" if int(t["expeditions"]) > 1 else ""]


# ------------------------------------------------------------------ décrets
## Ce que multiplient ensemble les décrets et le caractère du souverain (1 : rien).
func effet(cle: String) -> float:
	if not en_place():
		return 1.0
	if not _memo.has(cle):
		var f := float(conf()["effets_regne"].get(cle, 1.0)) * float(trait_de(souverain())["effets"].get(cle, 1.0))
		for d in conf()["decrets"]:
			if d["id"] in etat()["decrets"]:
				f *= float(d["effets"].get(cle, 1.0))
		_memo[cle] = f
	return _memo[cle]


func decreter(id: String) -> bool:
	var actifs: Array = etat()["decrets"]
	if id in actifs:
		actifs.erase(id)
	elif actifs.size() >= int(titre()["decrets"]):
		return false
	else:
		actifs.append(id)
	_memo.clear()
	return true


# ------------------------------------------------------------------ expéditions
func expedition(id: String) -> Dictionary:
	for e in conf()["expeditions"]:
		if e["id"] == id:
			return e
	return {}


func expeditions_connues() -> Array:
	return conf()["expeditions"].filter(func(e): return not e.has("technologie") \
		or Technologies.etat(str(e["technologie"])) == Technologies.MAITRISEE)


func jours_de(e: Dictionary) -> float:
	return float(e["jours"]) * effet("duree") / cite.apport("expeditions")


## Vivres emportés, en rations : l'aller et le retour.
func vivres_de(e: Dictionary) -> float:
	return float(e["gens"]) * jours_de(e)


## Pourquoi l'expédition ne peut pas partir, ou "".
func refus(e: Dictionary) -> String:
	var t: Dictionary = conf()["textes"]
	if etat()["expeditions"].size() >= int(titre()["expeditions"]):
		return str(t["trop_expeditions"])
	var dehors := 0
	for x in etat()["expeditions"]:
		dehors += int(x["gens"])
	if dehors + int(e["gens"]) > (cite.population() + dehors) * float(conf()["part_partie_max"]):
		return str(t["manque_gens"])
	if float(Etat.cite["vivres"]) < vivres_de(e):
		return str(t["manque_vivres"])
	for id in e.get("emporte", {}):
		if cite.stock(id) < int(e["emporte"][id]):
			return str(t["manque_matiere"]) % Donnees.nom_ressource(id)
	return ""


func envoyer(id: String) -> bool:
	var e := expedition(id)
	if e.is_empty() or refus(e) != "":
		return false
	var c: Dictionary = Etat.cite
	c["population"] = float(c["population"]) - float(e["gens"])
	c["vivres"] = float(c["vivres"]) - vivres_de(e)
	for m in e.get("emporte", {}):
		c["stock"][m] = float(c["stock"][m]) - float(e["emporte"][m])
	etat()["numero"] = int(etat()["numero"]) + 1
	etat()["expeditions"].append({"id": id, "k": etat()["numero"], "gens": int(e["gens"]), "reste": jours_de(e)})
	cite._memo.clear()
	return true


func _avancer_les_expeditions(dj: float) -> void:
	var rentrent := []
	for x in etat()["expeditions"]:
		x["reste"] = float(x["reste"]) - dj
		if float(x["reste"]) <= 0.0:
			rentrent.append(x)
	for x in rentrent:
		etat()["expeditions"].erase(x)
		_rentrer(x)


## Le retour : les habitants, ce qu'ils rapportent à la réserve de la tribu, et ce qu'ils ont vu.
func _rentrer(x: Dictionary) -> void:
	var e := expedition(str(x["id"]))
	var gens := int(x["gens"])
	var c: Dictionary = conf()["hasard"]
	var t: Dictionary = conf()["textes"]
	var rng := _hasard(["expedition", int(x["k"])])
	var perdus := 0
	if rng.randf() < float(c["perte_chance"]):
		perdus = rng.randi_range(int(c["perte_gens"][0]), int(c["perte_gens"][1]))
	Etat.cite["population"] = float(Etat.cite["population"]) + float(gens - perdus)
	if e.is_empty():                  # expédition retirée des données depuis la sauvegarde
		return
	var gain := {}
	var vus := []
	for b in e["butin"]:
		var chance := rng.randf()
		var part := rng.randf_range(float(c["butin"][0]), float(c["butin"][1]))
		if chance >= float(b.get("chance", 1.0)) or b.has("technologie") and Technologies.etat(b["technologie"]) != Technologies.MAITRISEE:
			continue
		gain[b["id"]] = maxi(1, roundi(float(b["n"]) * part * effet("butin")))
		if b.has("evenement"):
			vus.append(b["evenement"])
	if not gain.is_empty():
		var avant := Etat.portee_stock
		Etat.portee_stock = "tribu"       # à la réserve, pas dans un sac
		Etat.ajouter(gain)
		Etat.portee_stock = avant
	for ev in vus + e.get("evenements", []):
		Etat.signaler(str(ev))
	var noms := gain.keys().map(func(id): return Donnees.nom_ressource(id))
	if e.has("carte"):
		_devoiler(e["carte"], rng)
	if e.has("savoir"):
		Technologies.gagner(int(e["savoir"]), "expedition:" + str(e["id"]))
		noms.append(str(t["retour_savoir"]))
	var phrase := str(t["retour"]) % [e["nom"], ", ".join(noms.slice(0, 3))] if not noms.is_empty() else str(t["retour_vide"]) % e["nom"]
	if perdus > 0:
		phrase = "%s. %s" % [e["nom"], str(t["perdus"]) % perdus]
	Etat.alerter(0, phrase)


## Les explorateurs partent du feu dans une direction et s'en écartent peu : la carte se dévoile derrière eux.
func _devoiler(c: Dictionary, rng: RandomNumberGenerator) -> void:
	var p: Vector2 = cite.centre()
	var a := rng.randf() * TAU
	for i in int(c["etapes"]):
		a += deg_to_rad(rng.randf_range(-float(c["ecart_deg"]), float(c["ecart_deg"])))
		p += Vector2.from_angle(a) * float(c["pas_px"])
		partie.monde.atlas.decouvrir(p, true)


# ------------------------------------------------------------------ le temps
func compter(dj: float) -> void:
	if not en_place():
		return
	etat()["jour"] = float(etat()["jour"]) + dj
	_avancer_les_expeditions(dj)
	_titre_du_jour()
	var m := souverain()
	if not m.is_empty() and Etat.age(m) >= float(etat()["fin_age"]) and not _a_annoncer:
		_mourir_de_vieillesse()
