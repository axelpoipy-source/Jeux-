extends Node2D
## La cité (demande d'Axel du 23/12) : à partir de l'Antiquité, le campement devient une ville qui vit
## seule. Ses habitants sont comptés, pas nommés : ils cultivent, abattent, taillent, bâtissent et
## s'installent dans les quartiers que le joueur trace depuis la vue d'en haut (scripts/vue_cite.gd).
## Tout le contenu et tous les nombres viennent de data/cite.json ; l'état est gardé dans Etat.cite
## (sauvegardé avec la partie), ce nœud n'en fait que le compte et le dessin.

const ObjetCarte := preload("res://scripts/objet_carte.gd")
const Rues := preload("res://scripts/rues.gd")
const Passant := preload("res://scripts/passant.gd")

signal fondee
signal changee                     # un lot tracé, commencé, fini ou retiré

var carte: Node2D = null
var partie: Node = null
var manque: Dictionary = {}        # matières que les bâtisseurs attendent : {ressource: vrai}
var _noeuds: Dictionary = {}       # numéro de lot -> son dessin
var _index: Dictionary = {}        # morceau de carte -> [{"k", "zone", "murs"}] des lots commencés et des places
var _rues: Dictionary = {}         # numéro de quartier -> son calque de rues
var _places: Dictionary = {}       # numéro de quartier -> ce qui meuble sa place
var _passants: Array = []
var regne: Node = null             # gouverner la cité (scripts/regne.gd), la troisième étape
var diplomatie: Node = null        # voisins, soldats et guerre (scripts/diplomatie.gd)
var marine: Node2D = null          # port, navires et pêche (scripts/marine.gd)
var perils: Node = null            # crues, incendies, maladies, hivers durs (scripts/perils.gd)
var vapeur: Node2D = null        # scripts/vapeur.gd
var courant: Node2D = null       # scripts/courant.gd
var espace: Node2D = null        # fusées, colonies et victoire (scripts/espace.gd)
var _attente := 0.0
var _tour := 0
var _credit := 0.0                 # travail des bâtisseurs pas encore posé
var _refonte := 1.0                # maisons d'un autre âge que l'on peut refaire maintenant
var _image := ""                   # ce que montrent les nœuds, pour ne redessiner que s'il le faut
var _textures: Dictionary = {}     # "recette:pièces posées" -> dessin partagé par toutes les maisons
var _recettes: Dictionary = {}
var _memo: Dictionary = {}         # comptes déjà faits depuis la dernière seconde (places, postes, matières)


var routes: Node2D = null              # les routes pavées (scripts/routes_cite.gd)
var voies: Node2D = null               # les voies ferrées et leurs trains (scripts/voies_ferrees.gd)
var routier: Node2D = null             # les camions et les bus (scripts/transport_routier.gd)
var transports: Node = null            # ce que portent trains, camions et bus (scripts/transports.gd)
var _boites: Dictionary = {}           # quartier -> [largeur, hauteur, devant] d'un de ses bâtiments


func conf() -> Dictionary:
	return Donnees.cite


func configurer(c: Node2D, p: Node) -> void:
	carte = c
	partie = p
	regne = preload("res://scripts/regne.gd").new()
	add_child(regne)
	regne.configurer(self, partie)
	perils = preload("res://scripts/perils.gd").new()
	add_child(perils)
	perils.configurer(self, partie)
	diplomatie = preload("res://scripts/diplomatie.gd").new()
	add_child(diplomatie)
	diplomatie.configurer(self, partie)
	routes = preload("res://scripts/routes_cite.gd").new()
	add_child(routes)
	routes.configurer(self)
	voies = preload("res://scripts/voies_ferrees.gd").new()
	add_child(voies)
	voies.configurer(self)
	routier = preload("res://scripts/transport_routier.gd").new()
	add_child(routier)
	routier.configurer(self)
	transports = preload("res://scripts/transports.gd").new()
	add_child(transports)
	transports.configurer(self)
	marine = Marine.new()
	add_child(marine)
	marine.configurer(self, partie)
	vapeur = preload("res://scripts/vapeur.gd").new()
	add_child(vapeur)
	vapeur.configurer(self, partie)
	courant = preload("res://scripts/courant.gd").new()
	add_child(courant)
	courant.configurer(self, partie)
	espace = preload("res://scripts/espace.gd").new()
	add_child(espace)
	espace.configurer(self, partie)
	for q in conf()["quartiers"]:
		for b in q["batiments"]:
			_recettes[b["recette"]] = partie.camp.recette(b["recette"])
	if existe():
		_tout_redessiner()


## Ce qui se tire d'un point à un autre, dans l'ordre où on l'apprend : {sorte : nœud}.
func lignes() -> Dictionary:
	return {"route": routes, "arbre_transmission": vapeur.lignes, "voie_ferree": voies, "ligne_electrique": courant.lignes}


func ligne(sorte: String) -> Node2D:
	return lignes().get(sorte)


func existe() -> bool:
	return not Etat.cite.is_empty()


func quartier(type: String) -> Dictionary:
	for q in conf()["quartiers"]:
		if q["id"] == type:
			return q
	return {}


func lots() -> Array:
	return Etat.cite.get("lots", [])


func population() -> int:
	return int(Etat.cite.get("population", 0.0))


static func _pos(l: Dictionary) -> Vector2:
	return Vector2(float(l["x"]), float(l["y"]))


static func bati(l: Dictionary) -> bool:
	return str(l["r"]) != ""


static func en_chantier(l: Dictionary) -> bool:
	return str(l["v"]) != ""


func _maitrisee(id: String) -> bool:
	return Technologies.etat(id) == Technologies.MAITRISEE


# ------------------------------------------------------------------ le temps qui passe
func _process(delta: float) -> void:
	if carte == null or not Etat.vivant:
		return
	_attente += delta
	if _attente < 1.0:
		return
	if Etat.invite:                     # l'hôte la compte ; ici, elle se montre (scripts/cite_partagee.gd)
		_attente = 0.0
		_memo.clear()
		if existe():
			_suivre_passants()
		return
	var dj := _attente / float(Donnees.population["tribu"]["duree_jour_s"])
	_attente = 0.0
	if not existe():
		if peut_naitre() and not partie.hud._bandeau_lu():      # le nouvel âge d'abord
			fonder()
		return
	regne.suivre()
	compter(dj)
	_suivre_passants()


## La cité naît quand le savoir est maîtrisé et que la tribu a son feu ; en mode créatif, pas
## avant que le joueur ait quitté la préhistoire.
func peut_naitre() -> bool:
	return not (Etat.creatif and Creatif.rang_epoque() == 0) and Etat.gestion_tribu and not Etat.invite and _maitrisee(str(conf()["savoir"])) and partie.feu_tribu() != null


## Avance la cité de dj journées : vivres, matières, chantiers, savoir, naissances.
func compter(dj: float) -> void:
	_memo.clear()
	vapeur.compter(dj)
	courant.compter(dj)
	perils.compter(dj)
	var c: Dictionary = Etat.cite
	var m := metiers()
	var pop := float(c["population"])
	var recolte := rations_par_jour(m)
	c["vivres"] = clampf(float(c["vivres"]) + (recolte - pop * regne.effet("rations") * perils.effet("rations") - diplomatie.armee.rations()) * dj, 0.0, vivres_max())
	_produire(m, dj)
	if Etat.creatif:                      # rien ne manque jamais : les chantiers n'attendent que les bras
		c["vivres"] = vivres_max()
		for id in c["stock"]:
			c["stock"][id] = maxf(float(c["stock"][id]), float(stock_max()))
	_refonte = minf(1.0, _refonte + dj * maxf(1.0, lots().filter(func(l): return l["t"] == "maisons").size() / float(conf()["chantiers"]["refonte"]["jours"])))
	_batir(float(m.get("batisseur", 0)) * float(metier("batisseur")["gestes"]) * regne.effet("chantier") * perils.effet("chantier") * apport("chantier") * dj)
	_annoncer_les_batis()
	_etudier(m, dj)
	_grandir(recolte, dj)
	regne.compter(dj)
	diplomatie.compter(dj)
	marine.compter(dj)
	espace.compter(dj)
	transports.compter(dj)


## Ce que les bâtiments du joueur, les objets de la tribu et les biens des ateliers apportent à la cité
## (Axel, 24/12 : l'agora attire, l'horloge fait travailler, le moulin nourrit…) : le produit des
## « cite_effets » de chaque sorte de bâtiment et d'objet, comptée une fois, et des « biens » en stock.
func apport(cle: String) -> float:
	if not _memo.has("apport:" + cle):
		var f := 1.0
		var vus := {}
		for o in partie.camp.batiments():
			if not vus.has(o.def["id"]) and not partie.camp.arrete(o):
				vus[o.def["id"]] = true
				f *= float(o.def["camp"].get("cite_effets", {}).get(cle, 1.0))
		var a_nous: Dictionary = Etat.tout_le_stock()
		for id in a_nous:
			f *= float(Donnees.ressources.get(id, {}).get("cite_effets", {}).get(cle, 1.0))
		for o in partie.monde.places:      # le disque et le plan servent autant posés chez soi
			if o.def.has("cite_effets") and not vus.has(o.def["id"]):
				vus[o.def["id"]] = true
				f *= float(o.def["cite_effets"].get(cle, 1.0))
		for id in conf()["biens"]["liste"]:
			if stock(id) >= 1:
				f *= float(conf()["biens"]["liste"][id]["effets"].get(cle, 1.0))
		f *= courant.effet(cle) * espace.effet(cle) * voies.apport(cle) * transports.apport(cle)
		_memo["apport:" + cle] = f
	return _memo["apport:" + cle]


## Les vivres que la cité peut garder, en rations : davantage avec un grenier.
func vivres_max() -> float:
	return maxf(float(population()), 1.0) * float(conf()["rations"]["jours_max"]) * apport("greniers")


func rations_par_jour(m: Dictionary) -> float:
	var n := int(m.get("paysan", 0))
	var aux_champs := mini(n, postes("paysan"))
	return aux_champs * rations_par_paysan() * perils.effet("recolte") + (n - aux_champs) * float(conf()["rations"]["sans_champ"]) + marine.rations_par_jour()


func rations_par_paysan() -> float:
	var d := metier("paysan")
	return float(d["rations"]) * _bonus(d.get("rations_selon_savoirs", {})) * regne.effet("recolte") * apport("recolte") \
		* (1.0 + part_arrosee() * float(d.get("arrose", 0.0)))


## La part des champs de la cité qu'un canal arrose (scripts/canaux.gd).
func part_arrosee() -> float:
	if not _memo.has("arrosee"):
		var champs := lots().filter(func(l): return l["t"] == "champs" and bati(l))
		var bus := champs.filter(func(l): return carte.canaux.sert(zone_de(l), float(Canaux.reglages()["arrose_u"]) * 0.5))
		_memo["arrosee"] = float(bus.size()) / champs.size() if not champs.is_empty() else 0.0
	return _memo["arrosee"]


func _bonus(selon: Dictionary) -> float:
	var f := 1.0
	for t in selon:
		if _maitrisee(t):
			f *= float(selon[t])
	return f


## Ce que la cité garde au plus de chaque matière.
func stock_max() -> int:
	return int(float(conf()["stock"]["base"]) + float(conf()["stock"]["par_habitant"]) * population())


func stock(id: String) -> int:
	return int(Etat.cite.get("stock", {}).get(id, 0.0))


func _produire(m: Dictionary, dj: float) -> void:
	var s: Dictionary = Etat.cite["stock"]
	var plafond := float(stock_max())
	for d in conf()["metiers"]:
		var produit := _rapporte(d)
		if produit.is_empty():
			continue
		var n := int(m.get(d["id"], 0))
		if d.get("par_atelier", false):
			n = mini(n, postes(d["id"]))
		var part: float = n * dj * regne.effet("matieres") * apport("matieres") * apport(str(d["id"]))
		var utile := false            # une matière au moins a encore de la place
		for id in produit:
			utile = utile or float(s.get(id, 0.0)) < plafond
		if part <= 0.0 or not utile:
			continue
		for id in d.get("consomme", {}):
			part = minf(part, float(s.get(id, 0.0)) / float(d["consomme"][id]))
		for id in d.get("consomme", {}):
			s[id] = float(s.get(id, 0.0)) - part * float(d["consomme"][id])
		for id in produit:
			s[id] = maxf(float(s.get(id, 0.0)), minf(plafond, float(s.get(id, 0.0)) + part * float(produit[id])))
	_fabriquer(int(m.get("artisan", 0)), dj, plafond)
	# les habitants usent les biens des ateliers
	for id in conf()["biens"]["liste"]:
		if s.has(id):
			s[id] = maxf(0.0, float(s[id]) - population() * float(conf()["biens"]["liste"][id]["par_habitant_jour"]) * dj)


## Tout ce qu'un métier rapporte par personne et par journée : ce qu'il produit, et ce qui vient « en_plus »
## (les peaux des bêtes des paysans, le minerai de fer des carriers une fois le fer connu).
func _rapporte(d: Dictionary) -> Dictionary:
	var res: Dictionary = d.get("produit", {}).duplicate()
	for e in d.get("en_plus", []):
		if not e.has("technologie") or _maitrisee(e["technologie"]):
			for id in e["produit"]:
				res[id] = float(res.get(id, 0.0)) + float(e["produit"][id])
	return res


## Les postes d'artisan de chaque sorte d'atelier fini : [{"fabrique", "postes"}].
func fabriques() -> Array:
	if not _memo.has("fabriques"):
		var par := {}
		var elans := {}                   # la courroie de la machine à vapeur : leurs artisans en font plus
		for l in lots():
			if bati(l):
				par[l["t"] + "|" + l["r"]] = int(par.get(l["t"] + "|" + l["r"], 0)) + 1
				elans[l["t"] + "|" + l["r"]] = float(elans.get(l["t"] + "|" + l["r"], 0.0)) + vapeur.elan(l)
		var res := []
		for cle in par:
			var b := _batiment(cle.get_slice("|", 0), cle.get_slice("|", 1))
			if b.has("fabrique"):
				res.append({"fabrique": b["fabrique"], "postes": int(b["postes"]["artisan"]) * par[cle], "elan": elans[cle] / par[cle]})
		_memo["fabriques"] = res
	return _memo["fabriques"]


## Chaque atelier fait ce qu'il montre (Axel, 24/12) : le potier briques et pots, le tisserand l'étoffe, le
## tailleur les outils, le tanneur le cuir. Les artisans se partagent entre eux selon leurs postes. Ce qui sert
## à la tribu (« a_la_reserve ») va dans sa réserve, jusqu'à « assez » ; le reste aux matières de la cité.
func _fabriquer(n: int, dj: float, plafond: float) -> void:
	var c: Dictionary = Etat.cite
	var s: Dictionary = c["stock"]
	var en_tout := postes("artisan")
	if n <= 0 or en_tout <= 0:
		return
	for f in fabriques():
		var d: Dictionary = f["fabrique"]
		var part: float = minf(1.0, float(n) / en_tout) * int(f["postes"]) * float(f["elan"]) * dj * regne.effet("matieres") * apport("matieres")
		var pour_nous: bool = d.get("a_la_reserve", false)
		if not d["produit"].keys().any(func(id): return Etat.tout_le_stock().get(id, 0) < int(d["assez"]) if pour_nous else float(s.get(id, 0.0)) < plafond):
			continue
		for id in d.get("consomme", {}):
			part = minf(part, float(c["vivres"] if id == "vivres" else s.get(id, 0.0)) / float(d["consomme"][id]))
		for id in d.get("consomme", {}):
			if id == "vivres":
				c["vivres"] = float(c["vivres"]) - part * float(d["consomme"][id])
			else:
				s[id] = float(s.get(id, 0.0)) - part * float(d["consomme"][id])
		for id in d["produit"]:
			var fait: float = part * float(d["produit"][id])
			if not pour_nous:
				s[id] = maxf(float(s.get(id, 0.0)), minf(plafond, float(s.get(id, 0.0)) + fait))
				continue
			var du: Dictionary = c.get_or_add("a_porter", {})
			du[id] = float(du.get(id, 0.0)) + fait
			if float(du[id]) >= 1.0:
				diplomatie._a_la_reserve({id: int(du[id])})
				du[id] = fposmod(float(du[id]), 1.0)


## Les matières que montre la barre de la cité : ce que ses métiers rapportent et ce que ses ateliers font.
func matieres_suivies() -> Array:
	var res := []
	for d in metiers_connus():
		res.append_array(d.get("produit", {}).keys())
	for f in fabriques():
		if not f["fabrique"].get("a_la_reserve", false):
			res.append_array(f["fabrique"]["produit"].keys())
	var uniques := []
	for id in res:
		if not id in uniques:
			uniques.append(id)
	return uniques


## Ce que trouvent « n » scribes ensemble. Les livres imprimés à la vapeur viennent aussi d'ailleurs : une petite
## cité y comble une partie de son retard (branches.json « livres_d_ailleurs »), une grande n'y gagne rien.
func _trouvent(n: float) -> float:
	var seuls := sqrt(n)
	var l: Dictionary = Technologies.conf().get("livres_d_ailleurs", {})
	if l.is_empty() or not _maitrisee(str(l["savoir"])):
		return seuls
	# il faut des lecteurs : garder un seul scribe ne donne pas tout ce savoir
	var lecteurs := minf(1.0, n / maxf(1.0, actifs() * float(l["lecteurs"])))
	return seuls + float(l["part"]) * lecteurs * maxf(0.0, sqrt(float(l["scribes"])) - seuls)


func _etudier(m: Dictionary, dj: float) -> void:
	var n := int(m.get("scribe", 0))
	if n <= 0 or Technologies.scribes_en_avance():
		return
	var c: Dictionary = Etat.cite
	c["savoir"] = float(c.get("savoir", 0.0)) + float(metier("scribe")["savoir"]) * _trouvent(float(n)) * regne.effet("savoir") * apport("savoir") * dj
	if float(c["savoir"]) >= 1.0:
		c["savoir"] = float(c["savoir"]) - 1.0
		Technologies.gagner(1, "cite:scribes")


func _grandir(recolte: float, dj: float) -> void:
	var c: Dictionary = Etat.cite
	var g: Dictionary = conf()["population"]
	var pop := float(c["population"])
	if float(c["vivres"]) <= 0.0 and recolte < pop * perils.effet("rations"):
		c["population"] = maxf(float(g["minimum"]), pop - pop * (1.0 - recolte / pop) * float(g["famine_jour"]) * dj)
		if not c.get("famine_dite", false):
			c["famine_dite"] = true
			prevenir(str(conf()["besoins"]["famine"]))
		return
	if jours_de_vivres() > 1.0:
		c["famine_dite"] = false
	if frein() != "":
		return
	var gain: float = (pop * float(g["croissance_jour"]) + float(g["arrivees_jour"])) * dj * regne.effet("arrivees") * perils.effet("arrivees") * apport("arrivees") \
		* (float(Donnees.clotures["defense"]["arrivees_cite"]) if carte.enceinte.fermee else 1.0) * clampf(Etat.etat_tribu / 100.0, 0.4, 1.0)
	c["population"] = minf(float(plafond()), pop + gain)


## Un malheur de la cité : l'hôte et ses invités l'apprennent.
func prevenir(texte: String) -> void:
	Etat.alerter(0, texte)
	if partie.get("ensemble") != null:
		partie.ensemble.alerter_les_invites(texte)


func jours_de_vivres() -> float:
	return float(Etat.cite["vivres"]) / maxf(1.0, float(Etat.cite["population"]))


## Taille que la cité peut tenir avec les savoirs d'aujourd'hui.
func plafond() -> int:
	var g: Dictionary = conf()["population"]
	var p := int(g["plafond"])
	for e in g["plafond_selon_savoirs"]:
		if _maitrisee(e["technologie"]):
			p = maxi(p, int(e["habitants"]))
	return p


## Ce qui empêche la cité de grandir : clé de data/cite.json « besoins », ou "".
func frein() -> String:
	var g: Dictionary = conf()["population"]
	if float(Etat.cite["vivres"]) <= 0.0:
		return "famine"
	if not Etat.eau_au_camp():
		return "eau"
	if jours_de_vivres() < float(g["jours_vivres_min"]):
		return "vivres"
	if population() >= plafond():
		return "plafond"
	if population() - places() >= int(g["sans_toit_max"]):
		if not _lots_a_batir("maisons"):
			return "place"
		return "materiaux" if not manque.is_empty() else "chantier"
	return ""


## La phrase de l'état de la cité, pour la barre d'en haut.
func parole() -> String:
	var b: Dictionary = conf()["besoins"]
	var f := frein()
	if f in ["vivres", "famine"] and not champs_a_tracer():
		f = "recolte"
	elif f == "" and champs_a_tracer():
		f = "vivres"
	if f == "" and population() + maxi(4, population() / 10) >= places() and not _lots_a_batir("maisons"):
		f = "place"
	# une petite cité pleine manque toujours de maisons : le conseil sur le chef passe devant
	if f == "place" and population() >= int(regne.conf()["habitants_min"]) and regne.attente() != "":
		return regne.attente()
	if f in ["place", "vivres", "famine"] and lots().size() >= int(conf()["lots_max"]):
		f = "pleine"
	if f == "" and not manque.is_empty():
		f = "materiaux"
	if f == "materiaux":
		return str(b[f]) % ", ".join(manque.keys().map(func(id): return Donnees.nom_ressource(id)))
	if f == "plafond":
		for e in conf()["population"]["plafond_selon_savoirs"]:
			if not _maitrisee(e["technologie"]) and int(e["habitants"]) > plafond():
				var t: Dictionary = Donnees.technologies_par_id[e["technologie"]]
				# le geste à faire d'abord (fondre du fer avant l'alphabet), s'il en manque un
				if t.has("a_faire_aussi") and Technologies.geste_manquant(e["technologie"]) != "":
					var geste := str(t["a_faire_aussi"])
					return str(b["plafond_geste"]) % (geste.left(1).to_lower() + geste.substr(1))
				return str(b[f]) % str(t["nom"])
		return str(b["plafond_atteint"])
	if f == "" and regne.attente() != "":
		return regne.attente()
	return str(b[f if f != "" else "bien"])


# ------------------------------------------------------------------ métiers
func metier(id: String) -> Dictionary:
	for d in conf()["metiers"]:
		if d["id"] == id:
			return d
	return {}


func metiers_connus() -> Array:
	return conf()["metiers"].filter(func(d): return not d.has("technologie") or _maitrisee(d["technologie"]))


func actifs() -> int:
	return int(float(Etat.cite["population"]) * float(conf()["population"]["part_active"]) * perils.effet("bras"))


## Places de travail offertes par les bâtiments finis des quartiers.
func postes(id: String) -> int:
	if _memo.has("postes:" + id):
		return _memo["postes:" + id]
	var n := 0
	for l in lots():
		if bati(l):
			n += int(_batiment(l["t"], l["r"]).get("postes", {}).get(id, 0))
	for o in partie.camp.batiments():        # les grands bâtiments qui emploient des habitants (la caserne)
		n += int(o.def["camp"].get("cite_postes", {}).get(id, 0))
	if id == "marin":                        # les équipages des navires lancés
		n += marine.postes()
	_memo["postes:" + id] = n
	return n


## Places pour dormir dans les maisons finies.
func places() -> int:
	if _memo.has("places"):
		return _memo["places"]
	var n := 0
	for l in lots():
		if bati(l) and l["t"] == "maisons":
			n += places_de(_batiment("maisons", l["r"]))
	_memo["places"] = n
	return n


## Combien des membres de la tribu ses maisons peuvent loger.
func toits_de_la_tribu() -> int:
	return int(places() * float(conf()["tribu"]["toits_part"]))


## Ce que la cité prête à la tribu contre le froid et la chaleur ({type: niveaux}) quand elle a des lits
## pour tous : les murs de ses meilleures maisons, et ce qu'apportent l'eau et le bois s'il y en a.
func abri_de_la_tribu(eau: bool) -> Dictionary:
	var r := {}
	if toits_de_la_tribu() < Etat.membres.size():
		return r
	if not _memo.has("murs"):
		var murs := {}
		for l in lots():
			if bati(l) and l["t"] == "maisons":
				var prot: Dictionary = Donnees.objets[_recettes[_batiment("maisons", l["r"])["recette"]]["place_objet"]].get("camp", {}).get("protection", {})
				for t in prot:
					murs[t] = maxi(int(murs.get(t, 0)), int(prot[t]))
		_memo["murs"] = murs
	r = _memo["murs"].duplicate()
	var secours: Dictionary = conf()["tribu"]["secours"]
	for t in secours:
		var id := str(secours[t]["faut"])
		if eau if id == "eau" else float(Etat.cite["stock"].get(id, 0.0)) >= 1.0:
			r[t] = int(r.get(t, 0)) + int(secours[t]["niveaux"])
	return r


func places_de(b: Dictionary) -> int:
	var n := int(b.get("places", Donnees.objets[_recettes[b["recette"]]["place_objet"]].get("camp", {}).get("places", 0)))
	var selon: Dictionary = b.get("places_selon_savoirs", {})
	for t in selon:
		if _maitrisee(t):
			n = maxi(n, int(selon[t]))
	return n


## Répartition des habitants actifs : {métier: nombre}. Ce que le joueur a fixé d'abord ; le reste se
## répartit seul, les paysans qu'il faut pour nourrir tout le monde, puis les autres métiers.
func metiers() -> Dictionary:
	if not _memo.has("metiers"):
		_memo["metiers"] = _repartir()
	return _memo["metiers"]


func _repartir() -> Dictionary:
	var fixes: Dictionary = Etat.cite.get("fixes", {})
	var reste := actifs()
	var res := {}
	var libres := []
	for d in metiers_connus():
		if fixes.has(d["id"]):
			res[d["id"]] = mini(reste, int(fixes[d["id"]]))
			reste -= int(res[d["id"]])
		else:
			libres.append(d)
			res[d["id"]] = 0
	if not fixes.has("paysan"):
		res["paysan"] = mini(reste, _paysans_qu_il_faut())
		reste -= int(res["paysan"])
	var parts := 0.0
	var ouverts := []
	for d in libres:
		if d["id"] == "paysan" or d.get("par_atelier", false) and postes(d["id"]) == 0:
			continue
		if d.has("savoir") and Technologies.scribes_en_avance():      # ils prêtent leurs bras aux autres métiers
			continue
		ouverts.append(d)
		parts += float(d.get("part", 0.0))
	var a_repartir := reste
	for d in ouverts:
		var n := mini(reste, roundi(a_repartir * float(d["part"]) / parts))
		if d.get("par_atelier", false):
			n = mini(n, postes(d["id"]))
		res[d["id"]] = n
		reste -= n
	if reste > 0 and not fixes.has("batisseur"):
		res["batisseur"] = int(res["batisseur"]) + reste
	return res


## Les champs tracés, même pas encore défrichés, suffisent-ils à nourrir tout le monde en gardant une réserve ?
func champs_a_tracer() -> bool:
	var prevus := postes("paysan")
	var neuf := int(quartier("champs")["batiments"][0]["postes"]["paysan"])
	for l in lots():
		if l["t"] == "champs" and not bati(l):
			prevus += neuf
	return prevus * rations_par_paysan() < population() * float(conf()["rations"]["surplus"])


## Assez de paysans pour nourrir la cité et refaire ses réserves, sans dépasser une grande part des bras.
func _paysans_qu_il_faut() -> int:
	var pop := float(Etat.cite["population"])
	var but := pop * (1.0 if jours_de_vivres() > float(conf()["rations"]["jours_max"]) * 0.8 else float(conf()["rations"]["surplus"])) + float(Etat.membres.size())
	var champs := postes("paysan")
	var n := ceili(but / rations_par_paysan())
	if n > champs:
		# ceux qui n'ont pas de champ cueillent, mais seulement quand les vivres baissent
		if jours_de_vivres() > float(conf()["rations"]["cueillette_sous_jours"]):
			return mini(champs, ceili(actifs() * 0.75))
		n = champs + ceili((but - champs * rations_par_paysan()) / float(conf()["rations"]["sans_champ"]))
	return mini(n, ceili(actifs() * 0.75))


## Le joueur fixe le nombre d'un métier (pas : +1, -1, +5…).
func fixer(id: String, pas: int) -> void:
	if Etat.invite:
		Etat.pour_hote.emit("fixer", [id, pas], false)
	var m := metiers()
	var pris := 0
	for k in Etat.cite["fixes"]:
		if k != id:
			pris += int(m.get(k, 0))
	Etat.cite["fixes"][id] = clampi(int(m.get(id, 0)) + pas, 0, maxi(0, actifs() - pris))
	_memo.clear()


func rendre_auto(id := "") -> void:
	if Etat.invite:
		Etat.pour_hote.emit("rendre_auto", [id], false)
	if id == "":
		Etat.cite["fixes"].clear()
	else:
		Etat.cite["fixes"].erase(id)
	_memo.clear()


# ------------------------------------------------------------------ chantiers
## Déclaration (data/cite.json) du bâtiment d'un quartier par sa recette.
func _batiment(type: String, recette: String) -> Dictionary:
	for b in quartier(type)["batiments"]:
		if b["recette"] == recette:
			return b
	return {}


## Le bâtiment que la cité sait faire de mieux pour ce lot.
func _mieux(l: Dictionary) -> String:
	var q := quartier(l["t"])
	var connus: Array = q["batiments"].filter(func(b): return not b.has("technologie") or _maitrisee(b["technologie"]))
	if connus.is_empty():
		return ""
	if q.get("melange", false):
		return _releve(q, str(l["r"])) if bati(l) else str(l["v"]) if en_chantier(l) else _atelier_qui_manque(q, l, connus.map(func(b): return str(b["recette"])))
	# une maison de briques attend des artisans : sans eux, on bâtit encore en torchis
	for b in connus:
		if b["recette"] == l["r"] or _matieres(l["t"], b["recette"]).all(_fournie):
			return str(b["recette"])
	return ""


## L'atelier qui a pris la place de celui-ci depuis qu'on sait mieux faire (« releve » : la forge après la
## pierre taillée), ou lui-même.
func _releve(q: Dictionary, recette: String) -> String:
	for b in q["batiments"]:
		if b["recette"] == recette and b.has("releve") and _maitrisee(str(_batiment(q["id"], b["releve"])["technologie"])):
			return str(b["releve"])
	return recette


## L'atelier que deviendra cette parcelle : le premier du « tour » de ce quartier qu'on n'a pas encore, les
## parcelles libres se servant dans l'ordre. Ainsi une vieille cité sans tanneur en bâtit un d'abord.
func _atelier_qui_manque(q: Dictionary, parcelle: Dictionary, connus: Array) -> String:
	var tour: Array = q["tour"].filter(func(r): return r in connus).map(func(r): return _releve(q, r))
	if tour.is_empty():
		return str(connus[0])
	var la := {}
	var avant := 0
	for l in lots():
		if l["t"] != q["id"]:
			continue
		if bati(l) or en_chantier(l):
			var r := _releve(q, str(l["r"] if bati(l) else l["v"]))
			la[r] = int(la.get(r, 0)) + 1
		elif int(l["k"]) < int(parcelle["k"]):
			avant += 1
	var i := 0
	while true:
		var r := str(tour[i % tour.size()])
		if int(la.get(r, 0)) > 0:
			la[r] -= 1
		elif avant > 0:
			avant -= 1
		else:
			return r
		i += 1
	return ""


## La cité peut-elle se procurer cette matière (en réserve, ou rapportée par un métier au travail) ?
func _fournie(id: String) -> bool:
	if not _memo.has("matiere:" + id):
		_memo["matiere:" + id] = _se_procure(id)
	return _memo["matiere:" + id]


func _se_procure(id: String) -> bool:
	return stock(id) >= 12 or metiers_connus().any(func(d): return d.get("produit", {}).has(id) \
		and (not d.get("par_atelier", false) or postes(d["id"]) > 0)) \
		or fabriques().any(func(f): return f["fabrique"]["produit"].has(id))


## Matières du bâtiment, une par une, dans l'ordre où on les pose.
func _matieres(type: String, recette: String) -> Array:
	var cout: Dictionary = _batiment(type, recette).get("cout", _recettes[recette].get("cout", {}))
	var res := []
	for id in cout:
		for i in int(cout[id]):
			res.append(id)
	return res


## La cité peut-elle se procurer tout ce que demande ce bâtiment ? Ce qui manque est dit dans la barre d'en haut.
func _tout_fourni(type: String, recette: String) -> bool:
	var absents: Array = _matieres(type, recette).filter(func(id): return not _fournie(id))
	for id in absents:
		manque[id] = true
	return absents.is_empty()


func _lots_a_batir(type: String) -> bool:
	return lots().any(func(l): return l["t"] == type and not bati(l))


func _batir(travail: float) -> void:
	_credit = minf(_credit + travail, maxf(2.0, travail * 2.0))
	if _credit >= 1.0:
		manque = {}
	while _credit >= 1.0:
		_credit -= 1.0
		_tour += 1
		var grands: bool = _tour % 10 < int(10.0 * float(conf()["chantiers"]["part_grands"]))
		if _tour % int(conf()["route"]["un_tour_sur"]) == 0 and _poser_un_chemin():
			continue
		if not ((_poser_sur_un_grand() or _poser_sur_un_lot()) if grands else (_poser_sur_un_lot() or _poser_sur_un_grand())):
			if _poser_un_chemin():               # rien d'autre à bâtir : tout le monde à la route
				continue
			_credit = 0.0
			return


## Quelques pas de route, de voie ferrée, d'arbre de transmission ou de ligne électrique.
func _poser_un_chemin() -> bool:
	for r in lignes().values():
		if r.avancer(_puiser):
			r.montrer()
			return true
	return false


## Une pièce d'un grand bâtiment dont le joueur a posé le plan : matières de la cité, sinon de la tribu.
func _poser_sur_un_grand() -> bool:
	for o in partie.camp.chantiers():
		if (o.position.distance_to(centre()) <= rayon() or au_loin(o)) and partie.camp.avancer_cite(o, _puiser):
			return true
	return false


## Le port et les quais de marchandises se bâtissent loin de la ville : les bâtisseurs y vont quand même.
func au_loin(o: Node) -> bool:
	return partie.camp.au_loin(partie.camp.recette(str(o.chantier.get("recette", ""))))


## Ce que la cité a bâti compte comme bâti par le joueur : l'aciérie de son quartier d'usines ouvre le béton armé
## (27/12 : l'arbre disait encore « Bâtis d'abord une aciérie » dans une ville qui en avait quatre).
func _annoncer_les_batis() -> void:
	for l in lots():
		var ev := str(_recettes.get(l["r"], {}).get("evenement", "")) if bati(l) else ""
		if ev != "" and not Etat.evenements_vus.has(ev):
			Etat.signaler(ev)


## Une matière pour les bâtisseurs : celle de la cité, sinon celle que le joueur a déposée au camp (Axel, 26/12).
func _puiser(id: String) -> bool:
	var s: Dictionary = Etat.cite["stock"]
	if float(s.get(id, 0.0)) >= 1.0:
		s[id] = float(s[id]) - 1.0
		return true
	if int(Etat.reserve.get(id, 0)) > 0:
		Etat.reserve[id] = int(Etat.reserve[id]) - 1
		if int(Etat.reserve[id]) <= 0:
			Etat.reserve.erase(id)
		Etat.inventaire_change.emit()
		return true
	return false


func _poser_sur_un_lot() -> bool:
	var actifs_ := lots().filter(en_chantier)
	var c: Dictionary = conf()["chantiers"]
	var batisseurs := int(metiers().get("batisseur", 0))
	if actifs_.size() < mini(int(c["max"]), 1 + batisseurs / int(c["par_batisseurs"])):
		var neuf := _commencer_un_lot()
		if not neuf.is_empty():
			actifs_.append(neuf)
	for i in actifs_.size():
		var l: Dictionary = actifs_[(_tour + i) % actifs_.size()]
		var liste := _matieres(l["t"], l["v"])
		var id: String = liste[int(l["n"])] if int(l["n"]) < liste.size() else ""
		if id != "":
			if not _puiser(id):
				manque[id] = true
				continue
			l["n"] = int(l["n"]) + 1
		if int(l["n"]) >= liste.size():
			l["r"] = l["v"]
			l["v"] = ""
			l["n"] = 0
			_apres_changement(-1)
		_dessiner(l)
		return true
	return false


## Le prochain lot à bâtir : ce qui manque le plus d'abord (toits, champs, ateliers) ; quand tout est
## bâti, les maisons d'un âge passé se refont une à une avec ce qu'on a appris.
func _commencer_un_lot() -> Dictionary:
	var pop := float(Etat.cite["population"])
	var urgences := {
		"maisons": places() / maxf(1.0, pop + 6.0),
		"champs": postes("paysan") * rations_par_paysan() / maxf(1.0, pop * 1.25),
		"ateliers": postes("artisan") / maxf(1.0, pop * float(metier("artisan")["part_ateliers"])) \
			if _maitrisee(str(metier("artisan")["technologie"])) else 0.95 + postes("artisan") / maxf(1.0, pop)}
	var choix: Dictionary = {}
	var note := INF
	var sans_hate: Array = conf()["chantiers"]["refonte"]["de"]
	for l in lots():
		if en_chantier(l) or bati(l) and note < 100.0:
			continue
		var mieux := _mieux(l)
		if mieux == "" or bati(l) and (l["r"] == mieux or _refonte < 1.0 and l["r"] in sans_hate):
			continue
		if quartier(l["t"]).get("attend_matieres", false) and not _tout_fourni(l["t"], mieux):
			continue
		var n: float = float(urgences.get(l["t"], 1.0)) + (100.0 if bati(l) else 0.0) + _pos(l).distance_to(centre()) * 0.00005
		if n < note and _sans_personne(l):
			note = n
			choix = l
	if choix.is_empty():
		return {}
	var neuf := not bati(choix)
	if choix["r"] in sans_hate:
		_refonte -= 1.0
	choix["v"] = _mieux(choix)
	choix["n"] = 0
	if neuf:
		_raser(zone_de(choix))
		_indexer(choix)
	_apres_changement(int(choix["q"]) if neuf else -1)
	return choix


## Personne de la tribu là où montera le mur : il y resterait enfermé.
func _sans_personne(l: Dictionary) -> bool:
	var s := _solide(l).grow(8.0)
	return not partie.humains.values().any(func(h): return is_instance_valid(h) and s.has_point(h.position))


## Arbres, buissons et pierres laissent la place ; ce qui traînait par terre est poussé à côté.
func _raser(zone: Rect2) -> void:
	var z := zone.grow(float(conf()["chantiers"]["abattis_u"]))
	var devant := Rect2(z.position.x, z.end.y, z.size.x, float(conf()["chantiers"]["abattis_devant_u"]))
	partie.camp._faucher(zone)
	for o in carte.autour(z.get_center(), z.size.length() + devant.size.y):
		if (z.has_point(o.position) or o.rayon_solide > 0.0 and devant.has_point(o.position)) and naturel(o):
			carte.retirer_objet(o)


## Ce que les habitants peuvent raser.
func naturel(o: Node) -> bool:
	var d: Dictionary = o.def
	return o.cle != "" and not d.has("comportement") and not d.has("aquatique") and not d.has("passage") \
		and not d.get("recrue", false) and not str(d.get("categorie", "")) in conf()["obstacles"]["categories"]


# ------------------------------------------------------------------ quartiers
func centre() -> Vector2:
	var f: Node = partie.feu_tribu()
	if f != null:
		return f.position
	return Vector2(float(Etat.cite.get("x", 0.0)), float(Etat.cite.get("y", 0.0)))


## Le milieu de ce qui est tracé : ce que montre la vue d'en haut en s'ouvrant.
func milieu() -> Vector2:
	var r := Rect2(centre(), Vector2.ZERO)
	for l in lots():
		r = r.merge(zone_de(l))
	# le feu reste près du milieu de l'écran, même quand un quartier s'étire au loin
	return centre() + (r.get_center() - centre()).limit_length(float(conf()["vue"]["feu_ecart_max_u"]))


## Jusqu'où va la cité autour de son feu.
func rayon() -> float:
	var r := float(Donnees.camp.get("rayon_camp_px", 200))
	var c := centre()
	for l in lots():
		r = maxf(r, _pos(l).distance_to(c))
	return r + float(conf()["rayon_marge_u"])


## Jusqu'où la vue d'en haut peut aller autour du feu : la cité, son port, et toute la côte tant qu'on cherche où le mettre.
func portee_du_regard() -> float:
	var r := rayon()
	var o: Node = marine.port()
	if o == null:
		o = marine.chantier_du_port()
	if o != null:
		r = maxf(r, o.position.distance_to(centre()))
	if Marine.est(partie.placement.get("recette", {})):
		r = maxf(r, float(Marine.conf()["port"]["loin_max_u"]))
	var quais: Dictionary = Donnees.transports["quais"]["ramassage"]
	if partie.placement.get("recette", {}).get("au_loin", false):
		r = maxf(r, float(quais["loin_max_u"]))
	for a in carte.places:
		if is_instance_valid(a) and (a.def["id"] == quais["objet"] or a.chantier.get("recette", "") == quais["recette"]):
			r = maxf(r, a.position.distance_to(centre()))
	return r


## Parcelle d'un lot : le bâtiment, sa cour s'il en a une et sa part de rue, devant.
func zone_de(l: Dictionary) -> Rect2:
	var q := quartier(l["t"])
	if not l.has("s"):
		return _parcelle(q, _pos(l))
	var z := boite(q, _pos(l))
	return _tournee(q, _pos(l), z.merge(_cour(q, _pos(l))) if int(l.get("c", 0)) > 0 else z, tour(l))


## De combien cette maison est tournée (radians), en 3D (Axel, 1er janvier : « possibilité de rotation »).
func tour(l: Dictionary) -> float:
	return float(l.get("a", 0.0)) if carte != null and carte.en_3d() else 0.0


## Le milieu de ses murs, autour duquel elle tourne.
func pivot(l: Dictionary) -> Vector2:
	return boite(quartier(l["t"]), _pos(l), false).get_center()


## Où se trouve, une fois la maison tournée, ce qui serait en p si elle était droite.
func tourne(l: Dictionary, p: Vector2) -> Vector2:
	var a := tour(l)
	return p if a == 0.0 else pivot(l) + (p - pivot(l)).rotated(a)


## La place que prend le terrain z d'une maison posée en p et tournée de a.
func _tournee(q: Dictionary, p: Vector2, z: Rect2, a: float) -> Rect2:
	if a == 0.0:
		return z
	var c := boite(q, p, false).get_center()
	var r := Rect2(c + (z.position - c).rotated(a), Vector2.ZERO)
	for m in [Vector2(z.end.x, z.position.y), z.end, Vector2(z.position.x, z.end.y)]:
		r = r.expand(c + (m - c).rotated(a))
	return r


## Tourne une maison de n crans ; si le cran d'après la ferait toucher quelque chose, celui d'encore après. Vrai si elle a tourné.
func tourner(l: Dictionary, n := 1) -> bool:
	if l["t"] == "champs" or not l.has("s") or not carte.en_3d():
		return false
	var cran := deg_to_rad(float(Donnees.camp["placement"]["cran_degres"])) * signf(n)
	for k in range(absi(n), 24):
		var a := wrapf(tour(l) + cran * k, -PI, PI)
		if absf(a) < 0.001:
			a = 0.0
		if _ce_qui_gene(l, _pos(l), a) != "":
			continue
		if Etat.invite:
			Etat.pour_hote.emit("tourner_lot", [int(l["k"]), n], false)
			return true
		l["a"] = a
		if bati(l) or en_chantier(l):
			_raser(zone_de(l))
			_indexer(l)
		_apres_changement()
		return true
	return false


## Largeur, hauteur et devant de porte d'un bâtiment de ce quartier, d'après son plus grand dessin.
func taille_boite(q: Dictionary) -> Array:
	if not _boites.has(q["id"]):
		var t := Vector2.ZERO
		for b in q["batiments"]:
			if b.get("monte", false):
				continue
			for d in b.get("dessins", [Donnees.objets[_recettes[b["recette"]]["place_objet"]]["sprite"]["feuille"]]):
				t = t.max(Vector2(Donnees.image_art(Donnees.habillage_textures.get(d, d)).get_used_rect().size) / Donnees.ECHELLE_ART)
		var part: Dictionary = q["boite"]
		_boites[q["id"]] = [ceilf(t.x * float(part["large"])), ceilf(t.y * float(part["haut"])), float(part["devant_u"])]
	return _boites[q["id"]]


## Le terrain d'un bâtiment, où qu'il soit posé ; seuil : avec le devant de sa porte.
func boite(q: Dictionary, p: Vector2, seuil := true) -> Rect2:
	var b := taille_boite(q)
	return Rect2(p.x - float(b[0]) / 2.0, p.y - float(b[1]) + 2.0, float(b[0]), float(b[1]) + (float(b[2]) if seuil else 0.0))


## Parcelle d'un quartier d'avant le 24/12, tracé en rangées.
static func _parcelle(q: Dictionary, p: Vector2) -> Rect2:
	var t := Vector2(float(q["pas_u"][0]), float(q["pas_u"][1]))
	return Rect2(p.x - t.x / 2.0, p.y - t.y + float(q["allee_u"]), t.x, t.y)


## Mur d'une maison ou d'un atelier, qu'on contourne ; rien pour un champ.
func _solide(l: Dictionary) -> Rect2:
	if not quartier(l["t"])["rue"]:
		return Rect2()
	var id: String = _recettes[_mieux(l)]["place_objet"] if _mieux(l) != "" else ""
	var t := FabriqueSprites.taille(Donnees.objets[id]["sprite"]) if id != "" else Vector2(60, 60)
	return _tournee(quartier(l["t"]), _pos(l), Rect2(l["x"] - t.x * 0.42, l["y"] - t.y * 0.34, t.x * 0.84, t.y * 0.34 - 2.0), tour(l))


## Ce rectangle touche-t-il un lot, une place ou une route (pour les bâtiments posés à la main) ?
func occupe(r: Rect2) -> bool:
	return lots().any(func(l): return zone_de(l).intersects(r)) or _voies(r).any(func(v): return v.intersects(r))


## Les rectangles qu'« occupe » regarde, dans toute une région.
func occupes(region: Rect2) -> Array:
	return lots().map(zone_de).filter(func(z): return z.intersects(region)) + _voies(region)


## Tout ce qui interdit de bâtir dans une région : bâtiments, grottes, filons, places, rues et routes.
func obstacles(region: Rect2, sauf := 0) -> Array:
	return batiments(region, sauf) + _voies(region)


## Les rues dessinées et les routes qui passent dans cette région, point par point.
## sauf : le numéro d'une rue à ne pas compter.
func _voies(region: Rect2, sauf := -1) -> Array:
	var g := region.grow(80.0)
	var res := []
	for q in Etat.cite.get("quartiers", []):
		if int(q["k"]) == sauf:
			continue
		var demi := _demi_rue(q["t"])
		for p in trait_de(q):
			if g.has_point(p):
				res.append(Rect2(p, Vector2.ZERO).grow(demi))
	for t in [routes, voies]:
		for r in t.toutes():
			for p in trait_de(r):
				if g.has_point(p):
					res.append(Rect2(p, Vector2.ZERO).grow(float(t.conf()["demi_u"])))
	return res


## Ce qui est bâti ou qu'on ne rase pas dans cette région ; sauf : le numéro d'un lot à ne pas compter ;
## seuil : avec le devant des portes, où l'on ne bâtit pas mais où une route peut passer.
func batiments(region: Rect2, sauf := 0, seuil := true) -> Array:
	var res := []
	var g := region.grow(80.0)
	for o in carte._tous():
		if not is_instance_valid(o) or not ("def" in o) or not o.visible or not g.has_point(o.position) or o.def.has("comportement"):
			continue
		if o.def.has("aquatique") or naturel(o) or partie.camp._se_pousse(o):
			continue
		res.append(partie.camp._rect_objet(o).grow(4.0))
	for l in lots():
		if int(l["k"]) != sauf and g.has_point(_pos(l)):
			res.append(zone_de(l).grow(-1.0) if seuil or not l.has("s") else _tournee(quartier(l["t"]), _pos(l), boite(quartier(l["t"]), _pos(l), false), tour(l)))
	for q in Etat.cite.get("quartiers", []):
		if place_de(q).has_area():
			res.append(place_de(q))
	res.append_array(carte.champs.zones(g))      # ce que le joueur a semé lui-même
	return res


## La place d'un quartier, vide s'il n'en a pas.
static func place_de(q: Dictionary) -> Rect2:
	var p: Array = q.get("place", [])
	return Rect2(float(p[0]), float(p[1]), float(p[2]), float(p[3])) if p.size() == 4 else Rect2()


## La rue dessinée d'un quartier, de point en point ; vide s'il date d'avant.
static func trait_de(q: Dictionary) -> PackedVector2Array:
	var res := PackedVector2Array()
	var pts: Array = q.get("pts", [])
	for i in range(0, pts.size() - 1, 2):
		res.append(Vector2(float(pts[i]), float(pts[i + 1])))
	return res


func _demi_rue(type: String) -> float:
	return float(conf()["rues"]["demi_u" if quartier(type)["rue"] else "sentier_u"])


## Le trait du doigt, adouci, en points réguliers ; coupé s'il est trop long.
func adoucir(brut: PackedVector2Array, long := float(Donnees.cite["rues"]["trait_max_u"])) -> PackedVector2Array:
	var pas := float(conf()["rues"]["trait_pas_u"])
	var pts := _points_reguliers(brut, pas, long)
	for tour in 2:
		var doux := pts.duplicate()
		for i in range(1, pts.size() - 1):
			doux[i] = (pts[i - 1] + pts[i] * 2.0 + pts[i + 1]) / 4.0
		pts = doux
	for i in pts.size():
		pts[i] = pts[i].round()
	return pts


static func _points_reguliers(brut: PackedVector2Array, pas: float, long: float) -> PackedVector2Array:
	var res := PackedVector2Array()
	if brut.is_empty():
		return res
	res.append(brut[0])
	var reste := pas
	for i in range(1, brut.size()):
		var a := brut[i - 1]
		var d := a.distance_to(brut[i])
		while d >= reste and res.size() * pas < long:
			a = a.move_toward(brut[i], reste)
			d -= reste
			reste = pas
			res.append(a)
		reste -= d
	return res


## Ce que donnerait cette rue (points de « adoucir ») : {"parcelles": [{"p": pied du bâtiment, "s": point de
## la rue devant lui, "c": sa cour (numéro du dessin, 0 : aucune), "ok": libre}], "place": Rect2 ou vide}.
## Les bâtiments cherchent leur place de proche en proche, d'un côté puis de l'autre : le trait du joueur
## et le terrain décident, la graine ne fait que varier. Un simple toucher : un seul bâtiment, à cet endroit.
func decouper(type: String, rue: PackedVector2Array, gene: Array) -> Dictionary:
	var q := quartier(type)
	if rue.is_empty():
		return {"parcelles": [], "place": Rect2()}
	if rue.size() < 3:
		var p := (rue[0] + Vector2(0, float(taille_boite(q)[1]) * 0.5)).round()
		return {"parcelles": [{"p": p, "s": p + Vector2(0, float(taille_boite(q)[2])), "c": 0, "ok": _parcelle_libre(boite(q, p), gene)}], "place": Rect2()}
	var vue := Rect2(rue[0], Vector2.ZERO)
	for p in rue:
		vue = vue.expand(p)
	vue = vue.grow(160.0)
	var pris := gene.filter(func(g): return g.intersects(vue))
	var place := _place_au_milieu(q, rue, pris)
	if place.has_area():
		pris.append(place)
	var res := []
	for cote in ([-1.0, 1.0] if rue.size() * float(conf()["rues"]["trait_pas_u"]) > float(taille_boite(q)[0]) * 1.4 else [-1.0]):
		_border(q, rue, cote, pris, res)
	if res.is_empty():
		var p := _a_cote(q, rue, rue.size() / 2, -1.0, 0.0)
		res.append({"p": p, "s": rue[rue.size() / 2], "c": 0, "ok": false})
	return {"parcelles": res, "place": place}


## Le pied d'un bâtiment posé contre la rue, au point i, de ce côté.
func _a_cote(q: Dictionary, rue: PackedVector2Array, i: int, cote: float, recul: float) -> Vector2:
	var n := _sens(rue, i).orthogonal() * cote
	if absf(n.x) < 0.02:
		n.x = 0.0
	var b := taille_boite(q)
	var demi := Vector2(float(b[0]), float(b[1])) / 2.0
	var c := rue[i] + n * (_demi_rue(q["id"]) + recul + absf(n.x) * demi.x + absf(n.y) * demi.y)
	return (c + Vector2(0, demi.y - 2.0)).round()


static func _sens(rue: PackedVector2Array, i: int) -> Vector2:
	var d := rue[mini(i + 2, rue.size() - 1)] - rue[maxi(i - 2, 0)]
	d = d.normalized() if d != Vector2.ZERO else Vector2.RIGHT
	return d if d.x > 0.0 or d.x == 0.0 and d.y > 0.0 else -d       # le même côté, quel que soit le sens du doigt


## Les bâtiments d'un côté de la rue, dans l'ordre ; pris s'allonge à mesure.
func _border(q: Dictionary, rue: PackedVector2Array, cote: float, pris: Array, res: Array) -> void:
	var regle: Dictionary = q["trace"]
	var cours: Dictionary = regle.get("cours", {})
	var pas := float(conf()["rues"]["trait_pas_u"])
	var demi := _demi_rue(q["id"])
	var b := taille_boite(q)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, "rue", q["id"], rue[0], cote])
	var commun := float(regle.get("retrait_ilot", 0.0))
	var ilot := rng.randf()
	var reste := rng.randi_range(1, int(regle["ilot"][1]))
	var recul := 0.0
	var tirage := rng.randf()
	var dessin := rng.randi()
	var i := 0
	while i < rue.size():
		recul = roundf((ilot * commun + tirage * (1.0 - commun)) * float(regle["retrait_u"]))
		var p := _a_cote(q, rue, i, cote, recul)
		if not _tient(boite(q, p), boite(q, p, false), rue, demi, pris):
			i += 1
			continue
		var l := {"p": p, "s": rue[i], "c": 0, "ok": true}
		res.append(l)
		pris.append(boite(q, p))
		reste -= 1
		var ecart := 0.0
		if reste <= 0:
			ecart = float(conf()["rues"]["passage_u"])
			if not cours.is_empty() and tirage < float(cours["part"]):
				var z := _cour(q, p)
				if _tient(z, Rect2(z.position, z.size - Vector2(0, float(b[2]))), rue, demi, pris):
					l["c"] = 1 + posmod(dessin, cours["dessins"].size())
					pris.append(z)
					ecart = 0.0
			ilot = rng.randf()
			reste = rng.randi_range(int(regle["ilot"][0]), int(regle["ilot"][1]))
		tirage = rng.randf()
		dessin = rng.randi()
		var t := _sens(rue, i).abs()
		i += maxi(1, int((minf(float(b[0]) / maxf(t.x, 0.01), (float(b[1]) + float(b[2])) / maxf(t.y, 0.01)) * 0.8 + ecart) / pas))


## Ce terrain est-il libre, et hors de la rue ?
func _tient(z: Rect2, murs: Rect2, rue: PackedVector2Array, demi: float, pris: Array) -> bool:
	var large := murs.grow(demi - 1.0)
	for p in rue:
		if large.has_point(p):
			return false
	return _parcelle_libre(z, pris)


## Une rue qui revient à son départ garde une place en son milieu, si elle y tient.
func _place_au_milieu(q: Dictionary, rue: PackedVector2Array, pris: Array) -> Rect2:
	var pl: Dictionary = q["trace"].get("place", {})
	var pas := float(conf()["rues"]["trait_pas_u"])
	if pl.is_empty() or rue.size() * pas < float(pl["boucle_min_u"]) or rue[0].distance_to(rue[-1]) > pas * 4.0:
		return Rect2()
	var c := Vector2.ZERO
	for p in rue:
		c += p / rue.size()
	var t := Vector2(float(pl["taille_u"][0]), float(pl["taille_u"][1]))
	var z := Rect2((c - t / 2.0).round(), t)
	return z if _tient(z, z, rue, _demi_rue(q["id"]), pris) else Rect2()


## La cour murée à droite d'une maison.
func _cour(q: Dictionary, p: Vector2) -> Rect2:
	var z := boite(q, p)
	return Rect2(z.end.x, z.position.y, float(q["trace"]["cours"]["large_u"]), z.size.y)


func _parcelle_libre(z: Rect2, gene: Array) -> bool:
	for g in gene:
		if z.intersects(g):
			return false
	if carte.touche_l_eau(z):
		return false
	return carte.au_grand_air(z.get_center()) and (carte.vivant == null or not carte.vivant.reserve(z.get_center()))


## Dessine une rue : chaque terrain libre qui la borde devient un lot, que les habitants bâtiront seuls.
## Renvoie le nombre de lots ajoutés.
func tracer(type: String, rue: PackedVector2Array) -> int:
	if lignes().has(type):
		return ligne(type).tracer(rue)
	if not existe() or quartier(type).is_empty() or rue.is_empty():
		return 0
	var plan := decouper(type, rue, obstacles(_cadre_de(rue).grow(120.0)))
	var libres: Array = plan["parcelles"].filter(func(c): return c["ok"])
	var reste := int(conf()["lots_max"]) - lots().size()
	libres = libres.slice(0, maxi(0, reste))
	if libres.is_empty():
		return 0
	if Etat.invite:
		Etat.pour_hote.emit("tracer", [type, rue], false)
		return libres.size()
	var c: Dictionary = Etat.cite
	if rue.size() < 3:                   # un seul bâtiment : un bout de rue devant sa porte
		rue = _bout_de_rue(libres[0]["s"])
	var numero := _ouvrir_quartier(type, rue)
	var place: Rect2 = plan["place"]
	if place.has_area():
		c["quartiers"][-1]["place"] = [place.position.x, place.position.y, place.size.x, place.size.y]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, "quartier", numero])
	for l in libres:
		c["lots"].append({"k": int(c["prochain"]), "q": numero, "t": type, "x": l["p"].x, "y": l["p"].y,
			"r": "", "v": "", "n": 0, "f": rng.randf() < 0.5, "s": [l["s"].x, l["s"].y], "c": l["c"]})
		c["prochain"] = int(c["prochain"]) + 1
		_dessiner(c["lots"][-1])
	Etat.essayer("signal:quartier_" + type)
	_apres_changement(-1)
	return libres.size()


func _ouvrir_quartier(type: String, rue: PackedVector2Array) -> int:
	var numero := int(Etat.cite["prochain"])
	Etat.cite["prochain"] = numero + 1
	var pts := []
	for p in rue:
		pts.append_array([p.x, p.y])
	var r := _cadre_de(rue)
	Etat.cite["quartiers"].append({"k": numero, "t": type, "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y, "pts": pts})
	return numero


static func _cadre_de(rue: PackedVector2Array) -> Rect2:
	var r := Rect2(rue[0], Vector2.ZERO)
	for p in rue:
		r = r.expand(p)
	return r


## Pourquoi cette parcelle est refusée, en une phrase (data/cite.json « vue.refus »).
func refus_parcelle(type: String, p: Vector2, sauf := 0) -> String:
	var z := boite(quartier(type), p)
	var dit := "gene"
	if lots().any(func(l): return int(l["k"]) != sauf and zone_de(l).grow(-1.0).intersects(z)):
		dit = "pris"
	elif _voies(z).any(func(v): return v.intersects(z)):
		dit = "rue"
	elif carte.touche_l_eau(z):
		dit = "pente" if carte.touche_une_paroi(z) else "eau"
	elif carte.vivant != null and carte.vivant.reserve(z.get_center()):
		dit = "voisins"
	return str(conf()["vue"]["refus"][dit])


## Les quartiers qu'on sait tracer (« technologie » : le savoir sans lequel ils ne servent à rien).
func quartiers_connus() -> Array:
	return conf()["quartiers"].filter(func(q): return not q.has("technologie") or _maitrisee(q["technologie"]))


func lot_sous(p: Vector2) -> Dictionary:
	for l in lots():
		if zone_de(l).has_point(p):
			return l
	return {}


## Retire un lot ; ce qui y était bâti retourne au stock.
func retirer(l: Dictionary) -> void:
	if Etat.invite:
		Etat.pour_hote.emit("retirer_lot", [int(l["k"])], false)
		return
	for id in _rendu(l):
		Etat.cite["stock"][id] = float(Etat.cite["stock"].get(id, 0.0)) + 1.0
	lots().erase(l)
	_effacer(int(l["k"]))
	if not lots().any(func(a): return int(a["q"]) == int(l["q"])):
		Etat.cite["quartiers"] = Etat.cite["quartiers"].filter(func(q): return int(q["k"]) != int(l["q"]))
	_apres_changement(int(l["q"]))


func _effacer(k: int) -> void:
	if _noeuds.has(k):
		_noeuds[k].queue_free()
		_noeuds.erase(k)
	_oublier(k)


func _oublier(k: int) -> void:
	for m in _index:
		_index[m] = _index[m].filter(func(e): return e["k"] != k)


## Invité : ces lots ont changé chez l'hôte, et ceux-là (leurs numéros) ne sont plus.
func montrer_lots(changes: Array, partis: Array) -> void:
	var places_ := {}
	for i in lots().size():
		places_[int(lots()[i]["k"])] = i
	var rues := {}
	for l in changes:
		var k := int(l["k"])
		var avant: Dictionary = lots()[places_[k]] if places_.has(k) else {}
		if avant.is_empty():
			lots().append(l)
		else:
			lots()[places_[k]] = l
		if (bati(l) or en_chantier(l)) and (avant.is_empty() or not (bati(avant) or en_chantier(avant))):
			_indexer(l)
			rues[int(l["q"])] = true
		_dessiner(l)
	for k in partis:
		if places_.has(int(k)):
			rues[int(lots()[places_[int(k)]]["q"])] = true
			_effacer(int(k))
	if not partis.is_empty():
		Etat.cite["lots"] = lots().filter(func(l): return not int(l["k"]) in partis)
	for q in rues:
		_refaire_rues(q)
	for r in lignes().values():
		r.montrer()
	_apres_changement(-1)


## Un feu ou une crue a détruit ce bâtiment : la parcelle attend de nouveau ses bâtisseurs.
func perdre(l: Dictionary) -> void:
	l["r"] = ""
	l["v"] = ""
	l["n"] = 0
	_oublier(int(l["k"]))
	_dessiner(l)
	_apres_changement(int(l["q"]))


func _rendu(l: Dictionary) -> Array:
	var res := []
	if bati(l):
		res.append_array(_matieres(l["t"], l["r"]))
	if en_chantier(l):
		res.append_array(_matieres(l["t"], l["v"]).slice(0, int(l["n"])))
	return res


# ------------------------------------------------------------------ naissance
func fonder() -> void:
	var f: Dictionary = conf()["fondation"]
	var feu: Vector2 = partie.feu_tribu().position
	Etat.cite = {"population": float(f["habitants"]), "vivres": float(f["habitants"]) * float(f["jours_vivres"]),
		"stock": f["stock"].duplicate(), "fixes": {}, "quartiers": [], "lots": [], "prochain": 1, "x": feu.x, "y": feu.y}
	if partie.hud:
		partie.hud.celebrer(f["celebration"])
	Etat.essayer("signal:cite_fondee")
	fondee.emit()


# ------------------------------------------------------------------ dessin
func _tout_redessiner() -> void:
	routes.reprendre_les_dalles()
	for r in lignes().values():
		r.montrer()
	for l in lots():
		if bati(l) or en_chantier(l):
			_indexer(l)
		_dessiner(l)
	_apres_changement()


## Déplace un bâtiment, fini ou non, où le joueur veut (demande d'Axel du 24/12), jamais sur un autre.
## Près d'une rue, il en devient riverain ; ailleurs, il a son bout de rue à lui.
func deplacer(l: Dictionary, p: Vector2) -> bool:
	p = p.round()
	if refus_deplacer(l, p) != "":
		return false
	if Etat.invite:
		Etat.pour_hote.emit("deplacer_lot", [int(l["k"]), p], false)
		return true
	var q := quartier(l["t"])
	var ancien := int(l["q"])
	if not l.has("o"):
		_retenir_sa_place(l)
	var cour := int(l["o"][2])
	l["x"] = p.x
	l["y"] = p.y
	l["c"] = 0
	if cour > 0:
		var z := _tournee(q, p, _cour(q, p), tour(l))
		var murs := Rect2(z.position, z.size - Vector2(0, float(taille_boite(q)[2]))).grow(-1.0)
		if _parcelle_libre(z, batiments(z, int(l["k"]))) and not _voies(murs, _sa_rue(l)).any(func(v): return v.intersects(murs)):
			l["c"] = cour
	var seuil := p + Vector2(0, float(taille_boite(q)[2]))
	var mieux := Vector2.INF
	for a in Etat.cite["quartiers"]:
		if a["t"] != l["t"]:
			continue
		for s in trait_de(a):
			if s.distance_to(p) < minf(float(conf()["rues"]["riverain_u"]), mieux.distance_to(p)):
				mieux = s
				l["q"] = int(a["k"])
	if mieux == Vector2.INF:
		mieux = seuil
		l["q"] = _ouvrir_quartier(l["t"], _bout_de_rue(seuil))
	l["s"] = [mieux.x, mieux.y]
	Etat.cite["quartiers"] = Etat.cite["quartiers"].filter(func(a): return int(a["k"]) != ancien or lots().any(func(b): return int(b["q"]) == ancien))
	_effacer(int(l["k"]))
	if bati(l) or en_chantier(l):
		_raser(zone_de(l))
		_indexer(l)
	_dessiner(l)
	_apres_changement()
	return true


## Pourquoi ce bâtiment ne peut pas aller là, en une phrase ; "" s'il peut.
func refus_deplacer(l: Dictionary, p: Vector2) -> String:
	var cle := _ce_qui_gene(l, p)
	return "" if cle == "" else str(conf()["vue"]["refus"][cle])


## Mêmes règles que lorsqu'une rue installe ses maisons : seuls les murs gardent leurs distances avec la
## rue, le devant de la porte y donne. Sa propre rue, qui part avec lui, ne le gêne pas.
func _ce_qui_gene(l: Dictionary, p: Vector2, a := INF) -> String:
	var q := quartier(l["t"])
	a = tour(l) if a == INF else a
	var z := _tournee(q, p, boite(q, p), a)
	var k := int(l["k"])
	# de retour à sa place d'origine, ce qui l'entourait déjà ne le gêne pas davantage
	var deja: Array = l["og"] if l.has("o") and p == Vector2(float(l["o"][0]), float(l["o"][1])) else []
	var gene := func(g: Rect2) -> bool:
		return g.intersects(z) and not deja.any(func(d): return absf(float(d[0]) - g.get_center().x) < 3.0 and absf(float(d[1]) - g.end.y) < 3.0)
	if carte.touche_l_eau(z):
		return "pente" if carte.touche_une_paroi(z) else "eau"
	if lots().any(func(a): return int(a["k"]) != k and gene.call(zone_de(a).grow(-1.0))):
		return "pris"
	if batiments(z, k).any(gene) or not carte.au_grand_air(z.get_center()):
		return "gene"
	var murs := _tournee(q, p, boite(q, p, false), a).grow(-1.0)
	if _voies(murs, _sa_rue(l)).any(func(v): return v.intersects(murs) and gene.call(v)):
		return "rue"
	if carte.vivant != null and carte.vivant.reserve(z.get_center()):
		return "voisins"
	return "" if _sans_personne({"t": l["t"], "k": k, "r": l["r"], "v": l["v"], "x": p.x, "y": p.y}) else "personne"


## La rue qui ne dessert que ce bâtiment, ou -1.
func _sa_rue(l: Dictionary) -> int:
	return -1 if lots().any(func(a): return a["k"] != l["k"] and int(a["q"]) == int(l["q"])) else int(l["q"])


## Avant son premier déplacement, un bâtiment retient sa place (« o » : x, y, cour) et ce qui le touchait
## déjà (« og » : le milieu du bas de chacun) : il peut ainsi toujours y revenir, même si les dessins ont grandi.
func _retenir_sa_place(l: Dictionary) -> void:
	l["o"] = [l["x"], l["y"], int(l.get("c", 0))]
	l["og"] = []
	var z := boite(quartier(l["t"]), _pos(l))
	for g in obstacles(z, int(l["k"])):
		if g.intersects(z):
			l["og"].append([g.get_center().x, g.end.y])


## Le doigt n'est pas au pixel près : tout près de sa place d'origine, un bâtiment s'y recale.
func place_visee(l: Dictionary, p: Vector2) -> Vector2:
	p = p.round()
	if l.has("o"):
		var chez_lui := Vector2(float(l["o"][0]), float(l["o"][1]))
		if chez_lui != _pos(l) and p.distance_to(chez_lui) <= float(conf()["vue"]["retour_u"]):
			return chez_lui
	return p


static func _bout_de_rue(s: Vector2) -> PackedVector2Array:
	return PackedVector2Array([s - Vector2(24, 0), s - Vector2(12, 0), s, s + Vector2(12, 0), s + Vector2(24, 0)])


## Un lot a changé. rues : le quartier dont les rues sont à refaire (toutes par défaut, -1 : aucune).
func _apres_changement(rues := TOUTES) -> void:
	_memo.clear()
	if rues != -1:
		_refaire_rues(rues)
	changee.emit()


## Dessin du bâtiment à ce point du montage ; le même pour toutes les maisons au même stade.
func _texture(recette: String, posees: int) -> Texture2D:
	var cle := "%s:%d" % [recette, posees]
	if not _textures.has(cle):
		var r: Dictionary = _recettes[recette]
		var deja := {}
		for piece in partie.camp.pieces(r).slice(0, posees):
			deja[piece["ressource"]] = int(deja.get(piece["ressource"], 0)) + 1
		_textures[cle] = partie.camp.texture_plan(r, deja)
	return _textures[cle]


## Comment se présentera un bâtiment pas encore bâti : son dessin fini, posé par son pied.
func apercu(l: Dictionary) -> Texture2D:
	var a := {"t": l["t"], "k": int(l["k"]), "r": str(l.get("r", "")), "v": str(l.get("v", ""))}
	if a["r"] == "":
		a["r"] = _mieux(a)
	if a["r"] == "":                     # rien n'est encore fournissable : le plus simple
		a["r"] = str(quartier(l["t"])["batiments"][-1]["recette"])
	return _texture_finie(a)


## Une maison finie : une allure parmi « dessins », toujours la même pour ce lot.
func _texture_finie(l: Dictionary) -> Texture2D:
	var dessins: Array = _batiment(l["t"], l["r"]).get("dessins", [])
	if dessins.is_empty():
		return _texture(l["r"], partie.camp.pieces(_recettes[l["r"]]).size())
	return Donnees.texture_du_monde(dessins[_allure(l, dessins.size())])


## Le dessin de ses fenêtres allumées, "" si cette maison-là n'en a pas.
func _nuit_de(l: Dictionary) -> String:
	var dessins: Array = _batiment(l["t"], l["r"]).get("dessins", [])
	if not Donnees.objets[_recettes[l["r"]]["place_objet"]]["sprite"].has("nuit"):
		return ""
	return str(dessins[_allure(l, dessins.size())]).trim_suffix(".png") + "_nuit.png"


## Le courant arrive dans une rue, ou la quitte.
func eclairer_les_rues() -> void:
	for l in lots():
		if bati(l) and _noeuds.has(int(l["k"])):
			courant.eclairer(_noeuds[int(l["k"])], _nuit_de(l) if courant.rue_eclairee(int(l["q"])) else "")


func _allure(l: Dictionary, n: int) -> int:
	# deux voisines (numéros qui se suivent) n'ont jamais la même
	var k := int(l["k"])
	return posmod(hash([Etat.graine, "maison"]) + k * 2 + (hash([Etat.graine, "maison", k]) & 1), n)


func _dessiner(l: Dictionary) -> void:
	var recette := str(l["v"]) if en_chantier(l) and not bati(l) else str(l["r"])
	var pieces := 0
	if recette == "":
		recette = _mieux(l)
		if recette == "":
			return
	else:
		pieces = partie.camp.pieces(_recettes[recette]).size()
		if not bati(l):
			pieces = pieces * int(l["n"]) / maxi(1, _matieres(l["t"], recette).size())
	var k := int(l["k"])
	var s: Sprite2D = _noeuds.get(k)
	if s == null:
		s = Sprite2D.new()
		s.centered = false
		s.position = _pos(l)
		if not l.has("s") and quartier(l["t"])["rue"]:      # quartier d'avant le 24/12 : un léger retrait, à l'œil
			s.position.y -= hash([Etat.graine, "retrait", k]) % 6
		s.flip_h = l["f"]
		if carte.cycle:
			s.material = carte.cycle.materiau_toit() if quartier(l["t"])["rue"] else carte.cycle.materiau_saison
		carte.objets.add_child(s)
		_noeuds[k] = s
		if quartier(l["t"])["rue"]:
			_asseoir(s, l)
			_meubler(s, l)
	if s.has_node("vie"):
		s.get_node("vie").visible = bati(l)
	_fumer(s, l)
	var t := _texture_finie(l) if bati(l) else _texture(recette, pieces)
	if s.texture != t:
		s.texture = t
		s.offset = Vector2(-int(t.get_size().x) / 2, -t.get_size().y)
	courant.eclairer(s, _nuit_de(l) if bati(l) and courant.rue_eclairee(int(l["q"])) else "")
	# un lot qui attend ses bâtisseurs ne se voit que de haut, comme un trait de plan
	s.visible = bati(l) or en_chantier(l) or partie.vue_haute


## Les cheminées d'usine fument (data/cite.json « fumees »).
func _fumer(s: Sprite2D, l: Dictionary) -> void:
	var fumees: Array = _batiment(l["t"], l["r"]).get("fumees", []) if bati(l) else []
	if fumees.is_empty() or s.has_node("fumees"):
		if s.has_node("fumees"):
			s.get_node("fumees").visible = not fumees.is_empty()
		return
	var tout := Node2D.new()
	tout.name = "fumees"
	s.add_child(tout)
	for p in fumees:
		var f := ObjetCarte.sprite_flamme("fumee_usine")
		f.position = Vector2(float(p[0]) * (-1.0 if l["f"] else 1.0), float(p[1]))
		f.frame = hash([Etat.graine, "fumee", int(l["k"])]) % f.sprite_frames.get_frame_count("flammes")
		tout.add_child(f)


## Le sol tassé au pied des murs (mêmes dessins que les bâtiments du camp).
func _asseoir(s: Sprite2D, l: Dictionary) -> void:
	_tasser(s, 128 if l["t"] == "maisons" else 80, Vector2(0, -6))


func _tasser(s: Sprite2D, large: int, p: Vector2) -> void:
	var a: Dictionary = Donnees.carte.get("assises", {})
	var h := hash([Etat.graine, "assise", s.position]) if p.x == 0.0 else hash([Etat.graine, "assise", s.position, p])
	var plaque := Sprite2D.new()
	plaque.texture = Donnees.texture_du_monde("%s/%s_%d_%d.png" % [a["dossier"], carte.terrain_assise(s.position, a), large, 1 + h % int(a["variantes"])])
	plaque.flip_h = h & 16 == 16
	plaque.position = p
	plaque.z_as_relative = false
	plaque.z_index = int(a.get("z", -7))
	plaque.use_parent_material = true
	s.add_child(plaque)


## Ce qui rend une maison habitée, une fois finie : sa cour, et ce que ses gens posent dehors.
func _meubler(s: Sprite2D, l: Dictionary) -> void:
	var q := quartier(l["t"])
	var vie := Node2D.new()
	vie.name = "vie"
	vie.use_parent_material = true
	s.add_child(vie)
	if int(l.get("c", 0)) > 0:
		var c: Dictionary = q["trace"]["cours"]
		var z := _cour(q, _pos(l))
		_pied(vie, str(c["dessins"][(int(l["c"]) - 1) % c["dessins"].size()]), Vector2(z.get_center().x - s.position.x, 0))
	var d: Dictionary = q.get("devants", {})
	var h := hash([Etat.graine, "devant", int(l["k"])])
	if not d.is_empty() and h % 100 < int(100.0 * float(d["part"])):
		_pied(vie, str(d["dessins"][(h / 100) % d["dessins"].size()]), Vector2(float(d["x_u"]) * (-1.0 if l["f"] else 1.0), 1))


## Un dessin posé par son pied, à l'échelle du décor.
func _pied(parent: Node, dessin: String, p: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Donnees.texture_du_monde(dessin)
	s.centered = false
	s.position = p.round()
	s.offset = Vector2(-int(s.texture.get_size().x) / 2, -s.texture.get_size().y)
	s.use_parent_material = parent != carte.objets
	parent.add_child(s)
	return s


## La place d'un quartier où l'on s'est installé : un arbre, des étals (data/cite.json « place »).
func _dresser_place(q: Dictionary) -> void:
	var k := int(q["k"])
	var z := place_de(q)
	if _places.has(k) or not z.has_area() or partie.humains.values().any(func(h): return is_instance_valid(h) and z.has_point(h.position)):
		return
	if not Etat.invite:
		_raser(z)
	_places[k] = []
	var murs := []
	for m in quartier(q["t"])["trace"]["place"]["meubles"]:
		var p := z.position + z.size * Vector2(float(m["x"]), float(m["y"]))
		var s := _pied(carte.objets, str(m["dessin"]), p)
		if carte.cycle:
			s.material = carte.cycle.materiau_saison
		_places[k].append(s)
		var t := Vector2(float(m["solide_u"][0]), float(m["solide_u"][1]))
		murs.append(Rect2(s.position - Vector2(t.x / 2.0, t.y + 1.0), t))
	for p in [Vector2(0.27, 0.42), Vector2(0.72, 0.45), Vector2(0.5, 0.62), Vector2(0.24, 0.86), Vector2(0.76, 0.88)]:
		_tasser(_places[k][0], 104, (z.position + z.size * p - _places[k][0].position).round())
	_reserver(-k, z, murs)          # les numéros des quartiers et des lots se suivent : jamais les mêmes


func _lever_place(k: int) -> void:
	for s in _places.get(k, []):
		s.queue_free()
	_places.erase(k)
	_oublier(-k)


func montrer_plans(oui: bool) -> void:
	for l in lots():
		if not bati(l) and not en_chantier(l) and _noeuds.has(int(l["k"])):
			_noeuds[int(l["k"])].visible = oui


const TOUTES := -2


func _refaire_rues(seul := TOUTES) -> void:
	var vus := {}
	for q in Etat.cite["quartiers"]:
		var k := int(q["k"])
		var siens := lots().filter(func(l): return int(l["q"]) == k and (bati(l) or en_chantier(l)))
		if siens.is_empty() or not quartier(q["t"])["rue"]:
			continue
		vus[k] = true
		_dresser_place(q)
		if seul != TOUTES and seul != k and _rues.has(k):
			continue
		if not _rues.has(k):
			_rues[k] = Rues.new()
			add_child(_rues[k])
			_rues[k].configurer(self)
		_rues[k].tracer(q, siens)
	for k in _rues.keys():
		if not vus.has(k):
			_rues[k].queue_free()
			_rues.erase(k)
			_lever_place(k)


func rue_de(k: int) -> Node2D:
	return _rues.get(k)


# ------------------------------------------------------------------ ce que la carte demande
func _indexer(l: Dictionary) -> void:
	var murs := [_solide(l)]
	if int(l.get("c", 0)) > 0:
		var c := _cour(quartier(l["t"]), _pos(l))
		murs.append(_tournee(quartier(l["t"]), _pos(l), Rect2(c.position.x + 3.0, float(l["y"]) - 20.0, c.size.x - 6.0, 18.0), tour(l)))
	_reserver(int(l["k"]), zone_de(l), murs)


## Un terrain de la cité, et ce qu'on y contourne.
func _reserver(k: int, z: Rect2, murs: Array) -> void:
	var e := {"k": k, "zone": z, "murs": murs.filter(func(m): return m.has_area())}
	var a: Vector2i = carte.morceau_de(z.position - Vector2(16, 16))
	var b: Vector2i = carte.morceau_de(z.end + Vector2(16, 16))
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var m := Vector2i(x, y)
			if not _index.has(m):
				_index[m] = []
			_index[m].append(e)


## Rien ne repousse sur une parcelle bâtie (carte._poser).
func reserve(p: Vector2) -> bool:
	for e in _index.get(carte.morceau_de(p), []):
		if e["zone"].has_point(p):
			return true
	return false


## Ce point est-il dans un quartier tracé, bâti ou non ?
func dans_un_quartier(p: Vector2) -> bool:
	if lignes().values().any(func(t): return not t.sous(p).is_empty()):
		return true
	for q in Etat.cite.get("quartiers", []):
		if q.has("pts"):                 # une rue dessinée : ses terrains, et elle-même
			if lots().any(func(l): return int(l["q"]) == int(q["k"]) and zone_de(l).has_point(p)) or place_de(q).has_point(p) \
					or Array(trait_de(q)).any(func(a): return a.distance_to(p) < 14.0):
				return true
		elif Rect2(float(q["x"]), float(q["y"]), float(q["w"]), float(q["h"])).has_point(p):
			return true
	return false


## Un mur de la cité barre-t-il le passage en p (carte.libre) ?
func bloque(p: Vector2, r: float) -> bool:
	for e in _index.get(carte.morceau_de(p), []):
		for m in e["murs"]:
			if m.grow(r * 0.6).has_point(p):
				return true
	return false


# ------------------------------------------------------------------ passants
func passants() -> Array:
	return _passants


## Un chantier plus ou moins près de p, de 0 à 1 (scripts/sons.gd).
func chantier_proche(p: Vector2, portee: float) -> float:
	var v := 0.0
	for l in lots():
		if en_chantier(l):
			v = maxf(v, 1.0 - p.distance_to(_pos(l)) / portee)
	return v


func _suivre_passants() -> void:
	var c: Dictionary = conf()["passants"]
	_passants = _passants.filter(func(p): return is_instance_valid(p))
	var but := mini(int(c["max"]), int(population() / float(c["un_sur"])))
	if lots().is_empty():
		but = 0
	while _passants.size() > but:
		_passants.pop_back().queue_free()
	if _passants.size() < but:
		var p := Passant.new()
		carte.objets.add_child(p)
		p.configurer(self, _passants.size())
		_passants.append(p)
	_ramener_pres(c)


## Ceux qui sont loin de ce qu'on regarde rentrent chez eux ; d'autres sortent des maisons d'ici.
func _ramener_pres(c: Dictionary) -> void:
	if partie.humain == null:
		return
	var vu: Vector2 = carte.regard if partie.vue_haute else partie.humain.position
	var r := float(c["autour_u"][1 if partie.vue_haute else 0])
	var loin := _passants.filter(func(p): return p.position.distance_to(vu) > r * 1.3)
	if loin.is_empty():
		return
	var portes := lots().filter(func(l): return bati(l) and quartier(l["t"])["rue"] and _pos(l).distance_to(vu) < r)
	if portes.is_empty():
		return
	for p in loin.slice(0, int(c["retours_max"])):
		p.sortir_de(portes)
