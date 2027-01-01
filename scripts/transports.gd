class_name Transports
extends Node
## Les transports réguliers de la cité (demande d'Axel du 01/01/2027 : « des trains pour acheminer des matières
## ou commercer », « des camions ou des bus ») : ce que porte chaque ligne, ce que coûtent ses machines et ce
## qu'elle rapporte. Une ligne va du dépôt (gare, gare routière) à un arrêt ; ce qu'on voit rouler est dans
## scripts/voies_ferrees.gd (« fer ») et scripts/transport_routier.gd (« route »), qui appellent partir, arriver
## et rentrer. Réglages : data/transports.json. Seul l'hôte compte ; un invité regarde et demande (« ordonner »).
## État : Etat.cite["transports"] = {"fer" et "route" : {clé d'arrêt : ligne}, "quais" : {clé : {"tas", "entree",
## "veut", "riche"}}, "depot" : {moyen : {id : n}}, "lasse" : {"voisin|matière" : part}}. Une ligne : {"id" : l'arrêt,
## "engin", "wagons" : [id], "vend", "achete", "actif", "bord" : {convoi : [{"id", "n"} par voiture]}, "avoir",
## "du", "vu", "dernier" : {"porte", "rapporte"}}.

var cite: Node2D = null
var _a_revoir := 0.0


func configurer(c: Node2D) -> void:
	cite = c


func conf() -> Dictionary:
	return Donnees.transports


func etat() -> Dictionary:
	if not Etat.cite.has("transports"):
		Etat.cite["transports"] = {"fer": {}, "route": {}, "quais": {}, "depot": {"fer": {}, "route": {}}, "lasse": {}}
	return Etat.cite["transports"]


## Le dessin et la route de ce moyen.
func roulant(moyen: String) -> Node2D:
	return cite.voies if moyen == "fer" else cite.routier


static func cle_de(o: Node2D) -> String:
	return "%s@%d,%d" % [o.def["id"], roundi(o.position.x), roundi(o.position.y)]


# ------------------------------------------------------------------ les machines et les voitures
## Une locomotive, un wagon, un camion ou un bus.
func modele(moyen: String, id: String) -> Dictionary:
	var m: Dictionary = conf()["moyens"][moyen]
	for d in m.get("engins", []) + m["wagons"]:
		if d["id"] == id:
			return d
	return {}


func _su(d: Dictionary) -> bool:
	return Technologies.etat(str(d["technologie"])) == Technologies.MAITRISEE


func engins(moyen: String) -> Array:
	return conf()["moyens"][moyen].get("engins", []).filter(_su)


## Les voitures qu'on sait faire et que cette ligne peut prendre.
func voitures(moyen: String, l: Dictionary) -> Array:
	return conf()["moyens"][moyen]["wagons"].filter(func(d): return _su(d) and _convient(d, l))


func _convient(d: Dictionary, l: Dictionary) -> bool:
	if d.has("vers"):
		return str(l["id"]) in d["vers"]
	if str(l["id"]) == "arret_bus":
		return false
	return true


## Combien cette ligne peut avoir de voitures.
func places_max(moyen: String, l: Dictionary) -> int:
	if moyen == "fer":
		return int(modele(moyen, str(l["engin"])).get("tire", 1))
	return int(conf()["moyens"][moyen]["places_max"])


## La ligne qui mène à cet arrêt ; la première fois, avec la rame donnée.
func ligne(moyen: String, cle: String, arret: String) -> Dictionary:
	var l: Dictionary = etat()[moyen].get(cle, {})
	if l.is_empty():
		var sortes: Array = conf()["moyens"][moyen].get("engins", [])
		l = {"id": arret, "engin": str(sortes[0]["id"]) if not sortes.is_empty() else "", "wagons": [], "vend": "", "achete": "", "actif": true, "bord": {}, "avoir": 0.0, "du": {}, "vu": -1e9, "dernier": {}}
		for w in conf()["moyens"][moyen]["rames"].get(arret, []):
			if _su(modele(moyen, w)):
				l["wagons"].append(w)
		if arret == "voisin":
			var v: Dictionary = cite.diplomatie.voisin(cle)
			var vendables := a_vendre(moyen, l)
			var cherche: String = cite.diplomatie.caravanes.cherche(v)
			l["vend"] = cherche if cherche in vendables else (str(vendables[0]) if not vendables.is_empty() else "")
			l["achete"] = str(v["specialite"])
		if Etat.invite:                   # l'hôte l'ouvrira
			return l
		etat()[moyen][cle] = l
	return l


func lignes(moyen: String) -> Dictionary:
	return etat()[moyen]


## Les images de la rame, de la machine à la dernière voiture, selon ce qu'elle porte ; « - » devant : retournée.
func rame(moyen: String, l: Dictionary) -> Array:
	var res := []
	var e := modele(moyen, str(l["engin"]))
	res.append_array(e.get("dessins", []))
	var bord: Array = l["bord"].get("t", [])
	for i in l["wagons"].size():
		res.append(dessin(modele(moyen, l["wagons"][i]), bord[i] if i < bord.size() else {}))
	if e.has("queue") and not l["wagons"].is_empty():
		res.append("-" + str(e["dessins"][0]))
	return res


static func dessin(d: Dictionary, porte: Dictionary) -> String:
	return str(d.get("charges", {}).get(porte.get("id", ""), d["dessin"]))


# ------------------------------------------------------------------ ce que le joueur décide
## Un ordre du joueur : « engin », « ajouter », « retirer » (le rang de la voiture), « vend », « achete », « actif »,
## « quai » (ce qu'on y charge). Renvoie ce qui l'empêche, ou "".
func ordonner(moyen: String, cle: String, quoi: String, arg: String) -> String:
	if Etat.invite:
		Etat.pour_hote.emit("transport", [moyen, cle, quoi, arg], false)
		return ""
	if quoi == "quai":
		if not arg in choix_du_quai(cle).map(func(c): return c["id"]):
			return ""
		quai(cle)["veut"] = arg
		return ""
	if not moyen in conf()["moyens"] or not etat()[moyen].has(cle):
		return ""
	var t: Dictionary = conf()["textes"]
	var l: Dictionary = etat()[moyen][cle]
	match quoi:
		"actif":
			l["actif"] = not l["actif"]
		"vend":
			if not arg in a_vendre(moyen, l, false):
				return ""
			l["vend"] = arg
		"achete":
			if arg != "" and not arg in a_acheter(moyen, cle, l):
				return ""
			l["achete"] = arg
		"engin":
			var d := modele(moyen, arg)
			if d.is_empty() or not d in engins(moyen) or arg == l["engin"]:
				return ""
			var non := _prendre(moyen, d)
			if non != "":
				return non
			_au_depot(moyen, str(l["engin"]))
			l["engin"] = arg
			for i in range(l["wagons"].size() - 1, -1, -1):        # ce qu'elle ne tire pas reste au dépôt
				if i >= int(d["tire"]) or _mal_assorti(d, modele(moyen, l["wagons"][i])):
					_oter(moyen, l, i)
			_vider(moyen, cle, l)
		"ajouter":
			var d := modele(moyen, arg)
			if d.is_empty() or not d in voitures(moyen, l):
				return str(t["pas_la"]) if not d.is_empty() else ""
			if l["wagons"].size() >= places_max(moyen, l):
				return str(t["pleine" if moyen == "fer" else "places"]) % places_max(moyen, l)
			if moyen == "fer" and _mal_assorti(modele(moyen, str(l["engin"])), d):
				return str(t["pas_ici"])
			var non := _prendre(moyen, d)
			if non != "":
				return non
			_vider(moyen, cle, l)
			l["wagons"].append(arg)
		"retirer":
			var i := int(arg)
			if not arg.is_valid_int() or i < 0 or i >= l["wagons"].size():
				return ""
			_vider(moyen, cle, l)
			_oter(moyen, l, i)
	cite._memo.clear()
	return ""


static func _mal_assorti(e: Dictionary, w: Dictionary) -> bool:
	return e.has("seulement") and not w["id"] in e["seulement"] or w.has("pour") and w["pour"] != e["id"]


func _oter(moyen: String, l: Dictionary, i: int) -> void:
	_au_depot(moyen, str(l["wagons"][i]))
	l["wagons"].remove_at(i)


func au_depot(moyen: String, id: String) -> int:
	return int(etat()["depot"][moyen].get(id, 0))


func _au_depot(moyen: String, id: String) -> void:
	etat()["depot"][moyen][id] = au_depot(moyen, id) + 1


## Ce qui manque pour construire cette machine, {} si l'on a tout (ou qu'elle attend au dépôt).
func manque(moyen: String, d: Dictionary) -> Dictionary:
	var res := {}
	if Etat.creatif or au_depot(moyen, d["id"]) > 0:
		return res
	for id in d["cout"]:
		if cite.courant._en_stock(id) < int(d["cout"][id]):
			res[id] = int(d["cout"][id]) - cite.courant._en_stock(id)
	return res


## Sort la machine du dépôt, sinon la paie.
func _prendre(moyen: String, d: Dictionary) -> String:
	if au_depot(moyen, d["id"]) > 0:
		etat()["depot"][moyen][d["id"]] = au_depot(moyen, d["id"]) - 1
		return ""
	var m := manque(moyen, d)
	if not m.is_empty():
		return str(conf()["textes"]["manque"]) % ", ".join(m.keys().map(func(id): return "%s × %d" % [Donnees.nom_ressource(id), m[id]]))
	if not Etat.creatif:
		for id in d["cout"]:
			cite.courant._prendre(id, int(d["cout"][id]))
	return ""


# ------------------------------------------------------------------ ce que portent les voitures
func porte(moyen: String, l: Dictionary, id: String) -> bool:
	return l["wagons"].any(func(w): return id in modele(moyen, w).get("porte", []))


## Ce que toutes les voitures de la ligne prennent de cette matière.
func place_pour(moyen: String, l: Dictionary, id: String) -> int:
	return l["wagons"].reduce(func(n, w): return n + (int(modele(moyen, w).get("charge", 0)) if id in modele(moyen, w).get("porte", []) else 0), 0)


## Ce qu'on peut vendre chez un voisin : ce que la cité compte. seulement : ce que la rame sait porter.
func a_vendre(moyen: String, l: Dictionary, seulement := true) -> Array:
	var tout := {}
	for w in conf()["moyens"][moyen]["wagons"]:
		if _su(w):
			for id in w.get("porte", []):
				tout[id] = true
	return tout.keys().filter(func(id): return (id == "vivres" or Etat.cite["stock"].has(id)) and (not seulement or porte(moyen, l, id)))


## Ce qu'on peut en rapporter : leur spécialité, les métaux, puis ce qui se transporte par wagons entiers.
func a_acheter(moyen: String, cle: String, l: Dictionary) -> Array:
	var v: Dictionary = cite.diplomatie.voisin(cle)
	var res := [str(v["specialite"])]
	for id in cite.diplomatie.caravanes.demandables(v) + conf()["commerce"]["achat_plus"]:
		if not id in res and id != l["vend"] and (id in cite.diplomatie.caravanes.demandables(v) or Etat.cite["stock"].has(id) or id == "vivres"):
			res.append(id)
	return res


## Les petits métaux et la spécialité voyagent dans n'importe quelle voiture fermée.
func _prend_au_retour(d: Dictionary, id: String) -> bool:
	return id in d.get("porte", []) or d.has("porte") and not id in _matieres_en_vrac()


func _matieres_en_vrac() -> Array:
	var res := {}
	for m in conf()["moyens"]:
		for w in conf()["moyens"][m]["wagons"]:
			for id in w.get("porte", []):
				res[id] = true
	return res.keys()


## Répartit ces matières dans les voitures vides, une seule sorte par voiture : [{"id", "n"} ou {}].
func _charger(moyen: String, wagons: Array, dispo: Dictionary, retour := false) -> Array:
	var reste := dispo.duplicate()
	var bord := []
	for w in wagons:
		var d := modele(moyen, w)
		var mieux := ""
		for id in reste:
			if float(reste[id]) >= 1.0 and (id in d.get("porte", []) or retour and _prend_au_retour(d, id)) and (mieux == "" or float(reste[id]) > float(reste[mieux])):
				mieux = id
		if mieux == "":
			bord.append({})
			continue
		var n := mini(int(d["charge"]), int(reste[mieux]))
		reste[mieux] = float(reste[mieux]) - n
		bord.append({"id": mieux, "n": n})
	return bord


static func _somme(bord: Array) -> Dictionary:
	var res := {}
	for b in bord:
		if not b.is_empty():
			res[b["id"]] = int(res.get(b["id"], 0)) + int(b["n"])
	return res


## Les voitures de ce convoi : toute la rame d'un train (« t »), ou un seul camion.
static func _voitures_de(l: Dictionary, convoi: String) -> Array:
	return l["wagons"] if convoi == "t" else l["wagons"].slice(int(convoi), int(convoi) + 1)


# ------------------------------------------------------------------ un voyage
func _brule(moyen: String, l: Dictionary, convoi: String) -> Dictionary:
	return modele(moyen, str(l["engin"]) if moyen == "fer" else str(l["wagons"][int(convoi)])).get("brule", {})


## Pourquoi ce convoi reste au dépôt, ou "".
func refus(moyen: String, cle: String, l: Dictionary, convoi: String, longueur: float) -> String:
	var t: Dictionary = conf()["textes"]
	if not l["actif"]:
		return str(t["arretee"])
	if str(l["id"]) == "voisin" and cite.diplomatie.voisin(cle).get("guerre", false):
		return str(t["guerre"])
	if Etat.creatif or Etat.invite:
		return ""
	var d := modele(moyen, str(l["engin"])) if moyen == "fer" else {}
	if d.get("courant", false) and not _sous_tension(moyen):
		return str(t["sans_courant"])
	var feu := _brule(moyen, l, convoi)
	for id in feu:
		if cite.courant._en_stock(id) < ceili(float(l["du"].get(id, 0.0)) + float(feu[id]) * longueur * 2.0 / 1000.0) and not id in _rend(l):
			return str(t["sans_carburant"]) % Donnees.nom_ressource(id)
	return ""


## Ce qui retient cette ligne au dépôt, ou "" : pour la fenêtre.
func empeche(moyen: String, cle: String, l: Dictionary) -> String:
	if moyen == "route" and l["wagons"].is_empty():
		return ""
	return refus(moyen, cle, l, "t" if moyen == "fer" else "0", roulant(moyen).longueur_de(cle))


## Ce que rend le métier de cet arrêt : une machine va toujours chercher son propre carburant.
func _rend(l: Dictionary) -> Array:
	var metier := str(conf()["quais"]["metiers"].get(l["id"], ""))
	return [] if metier == "" else cite._rapporte(cite.metier(metier)).keys()


func _sous_tension(moyen: String) -> bool:
	var c: Node = cite.courant
	var depot := str(conf()["moyens"][moyen]["depart"])
	if c.has_method("sous_tension"):
		return cite.carte.places.any(func(o): return is_instance_valid(o) and o.def["id"] == depot and o.chantier.is_empty() and c.sous_tension(o.position))
	return c.part() > 0.0


## Le convoi quitte le dépôt : il brûle de quoi faire l'aller et le retour, et charge ce qu'il va livrer.
func partir(moyen: String, cle: String, l: Dictionary, convoi: String, longueur: float) -> void:
	if Etat.invite:
		return
	_decharger(moyen, l, convoi)
	var feu := _brule(moyen, l, convoi)
	if not Etat.creatif:
		for id in feu:
			var du := float(l["du"].get(id, 0.0)) + float(feu[id]) * longueur * 2.0 / 1000.0
			var n := mini(int(du), cite.courant._en_stock(id))
			if n > 0:
				cite.courant._prendre(id, n)
			l["du"][id] = minf(du - n, 1.0)
	var wagons := _voitures_de(l, convoi)
	var dispo := {}
	if str(l["id"]) == "voisin":
		var id := str(l["vend"])
		if id != "":
			dispo[id] = INF if Etat.creatif else maxf(0.0, _en_cite(id) - float(conf()["commerce"]["garde"]) * _plein(id))
			if Etat.creatif:
				dispo[id] = 1e6
	else:
		var besoin := _besoin(cle, l)
		for id in besoin:
			dispo[id] = minf(float(besoin[id]), _en_cite(id))
	l["bord"][convoi] = _charger(moyen, wagons, dispo)
	var pris := _somme(l["bord"][convoi])
	for id in pris:
		_rendre(id, -int(pris[id]))
	l["dernier"] = {"porte": pris, "rapporte": l["dernier"].get("rapporte", {})}


## Arrivé : il livre, vend, et prend ce qui attend sur le quai.
func arriver(moyen: String, cle: String, l: Dictionary, convoi: String) -> void:
	if Etat.invite:
		return
	var wagons := _voitures_de(l, convoi)
	var livre := _somme(l["bord"].get(convoi, []))
	var prend := {}
	if str(l["id"]) == "voisin":
		prend = _marche(moyen, cle, l, wagons, livre)
		l["bord"][convoi] = _charger(moyen, wagons, prend, true)
	elif str(l["id"]) == "arret_bus" or str(l["id"]) == "gare":
		l["bord"][convoi] = []
	else:
		var q := quai(cle)
		for id in livre:
			q["entree"][id] = float(q["entree"].get(id, 0.0)) + int(livre[id])
		l["bord"][convoi] = _charger(moyen, wagons, q["tas"])
		var pris := _somme(l["bord"][convoi])
		for id in pris:
			q["tas"][id] = float(q["tas"][id]) - int(pris[id])
	l["vu"] = Etat.temps_jeu
	l["dernier"] = {"porte": livre, "rapporte": _somme(l["bord"][convoi])}


func rentrer(moyen: String, _cle: String, l: Dictionary, convoi: String) -> void:
	if Etat.invite:
		return
	_decharger(moyen, l, convoi)
	l["vu"] = Etat.temps_jeu
	Etat.signaler("transport_rentre")


## Le marché chez le voisin : ce qu'on livre contre ce qu'on veut, au prix des caravanes ; il se lasse.
func _marche(moyen: String, cle: String, l: Dictionary, wagons: Array, livre: Dictionary) -> Dictionary:
	var c: Dictionary = conf()["commerce"]
	var caravanes: Node = cite.diplomatie.caravanes
	var v: Dictionary = cite.diplomatie.voisin(cle)
	if v.is_empty():
		return {}
	for id in livre:
		l["avoir"] = float(l["avoir"]) + int(livre[id]) * prix(cle, v, id)
		var k := "%s|%s" % [cle, id]
		etat()["lasse"][k] = minf(1.0 - float(c["fond"]), float(etat()["lasse"].get(k, 0.0)) + float(c["lasse"]) * int(livre[id]) / 100.0)
	if not livre.is_empty():
		cite.diplomatie._rapprocher(v, float(c["relation"]))
	var veut := str(l["achete"])
	if veut == "" or float(l["avoir"]) <= 0.0:
		return {}
	var vaut: float = caravanes.valeur(veut)
	var place: int = wagons.reduce(func(s, w): return s + (int(modele(moyen, w).get("charge", 0)) if _prend_au_retour(modele(moyen, w), veut) else 0), 0)
	var n := mini(place, int(float(l["avoir"]) / vaut))
	l["avoir"] = minf(float(l["avoir"]) - n * vaut, maxf(vaut, place * vaut))      # on ne leur fait pas crédit sans fin
	return {veut: n}


## Ce qu'ils paient aujourd'hui une unité, moins ce qui les lasse.
func prix(cle: String, v: Dictionary, id: String) -> float:
	return cite.diplomatie.caravanes.prix(v, id) * (1.0 - float(etat()["lasse"].get("%s|%s" % [cle, id], 0.0)))


func _en_cite(id: String) -> float:
	return float(Etat.cite["vivres"]) if id == "vivres" else float(Etat.cite["stock"].get(id, 0.0))


func _plein(id: String) -> float:
	return cite.vivres_max() if id == "vivres" else float(cite.stock_max())


## Ce qui revient dans les matières de la cité (ou en sort) ; le trop-plein part à la réserve ou se perd.
func _rendre(id: String, n: int) -> void:
	if n == 0 or Etat.creatif and n < 0:
		return
	if id == "vivres":
		cite.diplomatie._engranger(float(n))
	elif Etat.cite["stock"].has(id) or id in _matieres_en_vrac():
		var a := float(Etat.cite["stock"].get(id, 0.0))
		Etat.cite["stock"][id] = maxf(minf(a, a + n), minf(a + n, _plein(id) * float(conf()["quais"]["plein_max"])))
	else:
		cite.diplomatie._a_la_reserve({id: n})


## Ce qui est à bord rentre à la cité (retour, rame défaite, voie retirée).
func _decharger(_moyen: String, l: Dictionary, convoi: String) -> void:
	var bord := _somme(l["bord"].get(convoi, []))
	l["bord"].erase(convoi)
	for id in bord:
		_rendre(id, int(bord[id]))


func _vider(moyen: String, cle: String, l: Dictionary) -> void:
	for convoi in l["bord"].keys():
		_decharger(moyen, l, convoi)
	roulant(moyen).oublier(cle)


# ------------------------------------------------------------------ les quais
func quai(cle: String) -> Dictionary:
	if not etat()["quais"].has(cle):
		etat()["quais"][cle] = {"tas": {}, "entree": {}, "veut": "", "riche": {}}
	return etat()["quais"][cle]


## Les matières qu'attend un arrêt qui transforme (le haut fourneau), moins ce qu'il a déjà.
func _besoin(cle: String, l: Dictionary) -> Dictionary:
	var metier := str(conf()["quais"]["metiers"].get(l["id"], ""))
	var res := {}
	if metier == "":
		return res
	var d: Dictionary = cite.metier(metier)
	var bras := _bras(metier, str(l["id"]))
	for id in d.get("consomme", {}):
		res[id] = maxf(0.0, ceilf(bras * float(d["consomme"][id]) * float(conf()["quais"]["livre_jours"])) - float(quai(cle)["entree"].get(id, 0.0)))
	return res


## Les journées de travail qu'un arrêt donne en plus chaque jour, pour un seul bâtiment.
func _bras(metier: String, arret: String) -> float:
	var places := int(Donnees.objets[arret]["camp"].get("cite_postes", {}).get(metier, 0))
	var tous: int = cite.postes(metier)
	var part := minf(1.0, float(cite.metiers().get(metier, 0)) / tous) if tous > 0 else 0.0
	return float(conf()["quais"]["part"]) * places * part * cite.regne.effet("matieres") * cite.apport("matieres") * cite.apport(metier)


## Une journée (dj) : les tas grossissent sur les quais desservis, les voisins retrouvent l'envie d'acheter.
func compter(dj: float) -> void:
	_a_revoir -= dj
	if _a_revoir <= 0.0:
		_a_revoir = 0.02
		_ranger_ce_qui_a_disparu()
	var c: Dictionary = conf()["commerce"]
	for k in etat()["lasse"].keys():
		etat()["lasse"][k] = float(etat()["lasse"][k]) - dj / float(c["repos_jours"]) * (1.0 - float(c["fond"]))
		if float(etat()["lasse"][k]) <= 0.0:
			etat()["lasse"].erase(k)
	var faits := {}
	for moyen in conf()["moyens"]:
		for cle in roulant(moyen).desservis():
			var arret := str(roulant(moyen).desservis()[cle])
			var l := ligne(moyen, cle, arret)
			if faits.has(cle) or not l["actif"]:
				continue
			faits[cle] = true
			_grossir(cle, arret, dj)


func _grossir(cle: String, arret: String, dj: float) -> void:
	var c: Dictionary = conf()["quais"]
	var metier := str(c["metiers"].get(arret, ""))
	if metier != "":
		var d: Dictionary = cite.metier(metier)
		var q := quai(cle)
		var part := _bras(metier, arret) * dj
		for id in d.get("consomme", {}):
			part = minf(part, float(q["entree"].get(id, 0.0)) / float(d["consomme"][id]))
		var produit: Dictionary = cite._rapporte(d)
		if produit.keys().all(func(id): return float(q["tas"].get(id, 0.0)) >= float(c["max"])):
			return
		for id in d.get("consomme", {}):
			q["entree"][id] = float(q["entree"].get(id, 0.0)) - part * float(d["consomme"][id])
		for id in produit:
			q["tas"][id] = minf(float(c["max"]), float(q["tas"].get(id, 0.0)) + part * float(produit[id]))
	elif arret == str(c["ramassage"]["objet"]):
		var q := quai(cle)
		for ch in choix_du_quai(cle):
			if ch["id"] == q["veut"] or q["veut"] == "":
				if q["veut"] == "":
					q["veut"] = ch["id"]
				q["tas"][ch["id"]] = minf(float(c["max"]), float(q["tas"].get(ch["id"], 0.0)) + float(ch["par_jour"]) * dj * cite.regne.effet("matieres"))
				break


## Ce qu'on peut charger à un quai de marchandises : [{"id", "par_jour"}], du plus riche au moins riche.
func choix_du_quai(cle: String) -> Array:
	var c: Dictionary = conf()["quais"]["ramassage"]
	var o: Node2D = null
	for a in cite.carte.places:
		if is_instance_valid(a) and a.def["id"] == c["objet"] and cle_de(a) == cle:
			o = a
	if o == null:
		return []
	var q := quai(cle)
	if q["riche"].is_empty() and not Etat.invite:
		q["riche"] = _richesses(o.position)
	var res := []
	for x in c["liste"]:
		var part := float(q["riche"].get(x["id"], 0.0))
		if part > 0.0 and (not x.has("technologie") or _su(x)):
			res.append({"id": x["id"], "par_jour": float(x["par_jour"]) * part})
	res.sort_custom(func(a, b): return a["par_jour"] > b["par_jour"])
	return res


## Ce qu'il y a autour d'un quai, de 0 (rien) à 1 (plein) : compté une fois, quand on le pose.
func _richesses(p: Vector2) -> Dictionary:
	var c: Dictionary = conf()["quais"]["ramassage"]
	var autour: Array = cite.carte.autour(p, float(c["autour_u"]))
	var res := {}
	for x in c["liste"]:
		var n := 0
		for o in autour:
			if x.has("action") and str(o.def.get("action", "")) == str(x["action"]) or o.def["id"] in x.get("ids", []):
				n += 1
		var part := clampf(float(n) / float(x["plein"]), float(x.get("toujours", 0.0)), 1.0)
		if x.get("eau", false) and not cite.carte.eau_proche(p, float(c["autour_u"])).is_empty():
			part = 1.0
		res[x["id"]] = part
	return res


## Un arrêt détruit : ses machines retournent au dépôt. Une ligne seulement coupée garde les siennes.
func _ranger_ce_qui_a_disparu() -> void:
	var la := {}
	for o in cite.carte.places:
		if is_instance_valid(o):
			la[cle_de(o)] = true
	for moyen in conf()["moyens"]:
		for cle in etat()[moyen].keys():
			var l: Dictionary = etat()[moyen][cle]
			if la.has(cle) or cle == "bus" or str(l["id"]) == "voisin" and not cite.diplomatie.voisin(cle).is_empty():
				continue
			_vider(moyen, cle, l)
			for w in l["wagons"]:
				_au_depot(moyen, w)
			if str(l["engin"]) != "":
				_au_depot(moyen, str(l["engin"]))
			etat()[moyen].erase(cle)
			etat()["quais"].erase(cle)


# ------------------------------------------------------------------ ce que les transports ajoutent à la cité
## Voyageurs, lettres et bus, tant que la ligne roule vraiment (mêmes mots que « cite_effets »).
func apport(quoi: String) -> float:
	if not quoi in ["arrivees", "prix", "matieres"] or not Etat.cite.has("transports"):
		return 1.0
	var c: Dictionary = conf()["voyageurs"]
	var f := 0.0
	var poste := false
	var arrets := 0
	for moyen in conf()["moyens"]:
		for cle in etat()[moyen]:
			var l: Dictionary = etat()[moyen][cle]
			if not l["actif"] or Etat.temps_jeu - float(l["vu"]) > float(c["frais_jours"]) * float(Donnees.population["tribu"]["duree_jour_s"]):
				continue
			for w in l["wagons"]:
				var d := modele(moyen, w)
				f += float(d.get("places", 0)) * float(c["par_place"].get(l["id"], c["par_place"]["autre"]))
				poste = poste or d.get("poste", false)
			if cle == "bus" and not l["wagons"].is_empty():
				arrets = int(l.get("arrets", 0))
	match quoi:
		"arrivees":
			return minf(float(c["max"]), 1.0 + f)
		"prix":
			return float(c["poste_prix"]) if poste else 1.0
	return minf(float(c["bus_matieres"]["max"]), 1.0 + float(c["bus_matieres"]["par_arret"]) * arrets)
