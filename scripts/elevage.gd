class_name Elevage
extends RefCounted
## Apprivoiser et élever des bêtes (demande d'Axel, 24/12). De quoi manger en main, une bête sauvage laisse
## approcher ; après quelques bouchées elle suit celui qui la nourrit. Menée dans un enclos (clôtures posées par
## le joueur, carte.enceinte), nourrie d'herbe ou par la réserve du camp, elle a des petits et donne du lait.
## Règles et textes : data/elevage.json ; bêtes : data/objets/elevage.json et scripts/bete_elevee.gd.


static func conf(bloc: String) -> Dictionary:
	return Donnees.elevage[bloc]


static func texte(cle: String) -> String:
	return str(conf("textes")[cle])


## Cette espèce sauvage peut-elle s'apprivoiser ? Sa règle, ou {}.
static func espece(def: Dictionary) -> Dictionary:
	return conf("especes").get(str(def.get("id", "")), {})


## La ressource id plaît-elle à cette espèce (elle-même ou sa famille) ?
static func aime(e: Dictionary, id: String) -> bool:
	return id != "" and e.get("aime", []).any(func(a): return Donnees.est_de(id, a))


# ------------------------------------------------------------------ apprivoiser
## Le meneur tient-il de quoi nourrir cette bête sauvage (et sait-il s'y prendre) ?
static func nourrissable(o: Node) -> bool:
	var savoir := str(espece(o.def).get("technologie", ""))
	return "confiance" in o and not o.abattue and not o.epuise and aime(espece(o.def), Etat.en_main()) \
		and (savoir == "" or Technologies.etat(savoir) == Technologies.MAITRISEE) \
		and Technologies.est_debloque(str(espece(o.def).get("debloque", conf("apprivoiser")["debloque"])))


## Part de sa distance de fuite que garde la bête devant ce joueur : presque rien s'il lui tend à manger sans courir.
static func mefiance(o: Node, h: Node2D) -> float:
	if o.blessures > 0 or h != o.carte.heros or not nourrissable(o):
		return 1.0
	var allure: float = float(h.get("allure_vue") if h.get("allure_vue") != null else 0.0)
	if allure > float(h.get("vitesse")) * float(Chasse.reglages("approche").get("course_des", 1.3)):
		return 1.0
	return float(conf("apprivoiser")["douceur"])


static func verifier(o: Node) -> Dictionary:
	return {"ok": o.mache <= 0.0, "raison": str(conf("apprivoiser")["message_mange"]) if o.mache > 0.0 else ""}


## Une bouchée : elle prend confiance ; à la dernière, elle suit celui qui la nourrit.
static func nourrir(o: Node, acteur_id: int) -> void:
	var c := conf("apprivoiser")
	Etat.retirer({Etat.en_main(): 1})
	o.confiance += 1
	o.mache = float(c["mache_s"])
	o.queue_redraw()
	if o.confiance < int(espece(o.def)["repas"]):
		return
	var b: Node = accueillir(o.carte, str(espece(o.def)["devient"]), o.position, {"suit": acteur_id, "ne": false, "regard": o.sprite.flip_h})
	if not o.troupeau.is_empty():
		o.troupeau["membres"].erase(o)
	o.carte.retirer_objet(o)
	b.montrer_joie()
	Etat.dire(str(espece(o.def).get("message", c["message"])))
	Etat.signaler(str(espece(o.def).get("evenement", c["evenement"])))


# ------------------------------------------------------------------ le troupeau de la tribu
static func betes(carte: Node) -> Array:
	return carte.places.filter(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion() and o.def.has("elevage") and not o.abattue)


## Une bête de plus. Son sexe complète le troupeau : la deuxième d'une espèce est toujours de l'autre sexe.
static func accueillir(carte: Node, id: String, p: Vector2, etat := {}) -> Node:
	var siennes := betes(carte).filter(func(b): return b.def["id"] == id)
	var femelles := siennes.filter(func(b): return b.etat["femelle"]).size()
	var n := 1
	for b in betes(carte):
		n = maxi(n, int(b.etat["n"]) + 1)
	var o: Node = carte.placer_objet(id, p)
	var e := {"n": n, "femelle": femelles * 2 <= siennes.size(), "jour": jour()}
	e.merge(etat, true)
	o.devenir(e)
	return o


static func jour() -> int:
	return int(Etat.temps_jeu / float(Donnees.population["tribu"]["duree_jour_s"]))


## Celle-ci vit libre auprès de nous (le chien) : ni enclos ni barrière ne lui manquent.
static func libre(o: Node) -> bool:
	return o.def.get("elevage", {}).get("libre", false)


## Un chien adulte à moins de r de p (« garde »), ou null : il flaire et aboie avant tout le monde.
static func chien(carte: Node, p: Vector2, r: float) -> Node:
	for b in betes(carte):
		if b.def["elevage"].has("garde") and not b.etat["petit"] and b.position.distance_to(p) <= r:
			return b
	return null


## Avons-nous une bête adulte assez forte pour tirer (« trait ») ?
static func trait_possible(carte: Node) -> bool:
	return betes(carte).any(func(b): return b.def["elevage"].get("trait", false) and not b.etat["petit"])


## L'enclos fermé où est p : {"ferme", "cases", …} (scripts des clôtures) ; {} s'il n'y en a pas.
static func enclos(carte: Node, p: Vector2) -> Dictionary:
	var e = carte.get("enceinte")
	if e == null:
		return {}
	var r: Dictionary = e.enclos_de(p)
	return r if r.get("ferme", false) else {}


## Le plus petit enclos fermé où n bêtes de plus auraient la place, {} s'il n'y en a pas. Le tour de la cité, où
## brûle le feu de la tribu, n'en est pas un.
static func enclos_libre(carte: Node, n: int) -> Dictionary:
	var l := betes(carte)
	var mur = carte.get("enceinte")
	if mur != null:
		mur.a_jour()
	if mur == null or l.size() + n > int(conf("jour")["betes_max"]):
		return {}
	var feu: Node = carte.camp.feu() if carte.get("camp") != null else null
	var vues := {}
	var res := {}
	for k in mur.murs:                 # on y entre par une porte : c'est d'elles qu'on part
		if not mur.murs[k]["porte"]:
			continue
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var c: Vector2i = k + d
			if vues.has(c) or mur.murs.has(c):
				continue
			var e := enclos(carte, Vector2(c) * float(Donnees.clotures["pas_u"]))
			vues[c] = true
			if e.is_empty():
				continue
			vues.merge(e["cases"])
			if feu != null and e["cases"].has(case_de(feu.position)):
				continue
			var dedans := l.filter(func(b): return e["cases"].has(case_de(b.position))).size()
			if assez_de_place(e, dedans + n) and (res.is_empty() or e["cases"].size() < res["cases"].size()):
				res = e
	return res


static func memes_barrieres(e: Dictionary, p: Vector2) -> bool:
	return not e.is_empty() and case_de(p) in e["cases"]


## Un enclos se compte en cases de clôture (data/clotures.json « pas_u »).
static func case_de(p: Vector2) -> Vector2i:
	return Vector2i((p / float(Donnees.clotures["pas_u"])).round())


## Combien de bêtes nourrit l'herbe d'un enclos de n cases, hors saison morte.
static func nourries(n: int) -> int:
	return int(n / float(conf("jour")["cases_par_bete"]))


## Y a-t-il la place pour n bêtes et leurs petits ?
static func assez_de_place(e: Dictionary, n: int) -> bool:
	return e["cases"].size() >= n * int(conf("jour")["place_min"])


## A-t-elle du lait à prendre ?
static func traite_possible(o: Node) -> bool:
	return int(o.etat.get("lait", 0)) > 0 and Technologies.est_debloque("traire")


## Sa laine est-elle bonne à prendre (« toison ») ?
static func tonte_possible(o: Node) -> bool:
	return o.def.get("elevage", {}).has("toison") and not o.etat["petit"] and int(o.etat["toison"]) >= int(conf("jour")["tonte_jours"])


## Appelé chaque seconde (scripts/camp.gd) : les jours passent, un à un, même après un long sommeil.
static func suivre(carte: Node) -> void:
	if Etat.invite:
		return
	var l := betes(carte)
	var j := jour()
	if l.any(func(b): return int(b.etat["jour"]) < j):
		_jour(carte, l)
	for b in l:
		b.voir_enclos()


static func _jour(carte: Node, l: Array) -> void:
	var c := conf("jour")
	# les bêtes d'un même enclos partagent son herbe et sa place
	var groupes := {}
	for b in l:
		b.etat["jour"] = jour()
		var z := enclos(carte, b.position)
		var cle: Variant = "dehors"
		if not z.is_empty():
			# un enclos se reconnaît à sa première case, d'où qu'on le regarde
			cle = z["cases"].min() if z["cases"] is Array else z["cases"].keys().min()
		if not groupes.has(cle):
			groupes[cle] = {"enclos": z, "betes": []}
		groupes[cle]["betes"].append(b)
	var herbe: bool = not Etat.saison().get("id", "") in c["sans_herbe"]
	for cle in groupes:
		var g: Dictionary = groupes[cle]
		var dehors: bool = cle is String
		var broutent := nourries(g["enclos"]["cases"].size()) if herbe and not dehors else 0
		for b in g["betes"]:
			var e: Dictionary = b.etat
			e["age"] = int(e["age"]) + 1
			if e["petit"] and int(e["age"]) >= int(c["grandit_jours"]):
				e["petit"] = false
				b.habiller()
			var mange: bool = Etat.creatif or dehors or (broutent > 0 and not libre(b)) or _de_la_reserve(b)
			broutent -= 0 if libre(b) else 1
			e["faim"] = 0 if mange else int(e["faim"]) + 1
			e["sauvage"] = int(e["sauvage"]) + 1 if dehors and int(e["suit"]) < 0 and not Etat.creatif and not libre(b) else 0
			e["lait"] = 0
			if mange and not e["petit"]:
				e["toison"] = mini(int(e["toison"]) + 1, int(c["tonte_jours"]))
			if mange and not dehors and e["femelle"] and not e["petit"]:
				for id in b.def["elevage"].get("lait", {}):
					e["lait"] = int(b.def["elevage"]["lait"][id])
			b.queue_redraw()
		if not dehors:
			_naissances(carte, g, l.size())
	for b in l:
		if int(b.etat["faim"]) >= int(c["faim_max"]):
			_repartir(carte, b, "echappee")
		elif int(b.etat["sauvage"]) >= int(c["sauvage_jours"]):
			_repartir(carte, b, "partie")


## L'herbe manque : la réserve du camp donne une bouchée de ce qu'elle aime.
static func _de_la_reserve(b: Node) -> bool:
	var e: Dictionary = conf("especes")[b.def["elevage"]["de"]]
	return Chasse._pour_la_tribu(func():
		for id in Etat.stock():
			if aime(e, str(id)) and Etat.quantite(str(id)) > 0:
				Etat.retirer({str(id): 1})
				return true
		return false)


static func _naissances(carte: Node, g: Dictionary, total: int) -> void:
	var c := conf("jour")
	var nes := 0
	for b in g["betes"]:
		var e: Dictionary = b.etat
		if not peut_porter(b, g["betes"]) or not assez_de_place(g["enclos"], g["betes"].size() + nes + 1) or total + nes >= int(c["betes_max"]):
			e["porte"] = 0
			continue
		e["porte"] = int(e["porte"]) + 1
		if int(e["porte"]) <= int(c["porte_jours"]):
			continue
		e["porte"] = 0
		nes += 1
		accueillir(carte, b.def["id"], b.position + Vector2(6, 2), {"petit": true, "ne": true}).montrer_joie()
		Etat.dire(texte("ne"))
		Etat.signaler("petit_ne")


static func peut_porter(b: Node, voisines: Array) -> bool:
	return b.etat["femelle"] and not b.etat["petit"] and int(b.etat["faim"]) == 0 and a_un_male(b, voisines)


static func a_un_male(b: Node, voisines: Array) -> bool:
	return voisines.any(func(m): return m.def["id"] == b.def["id"] and not m.etat["femelle"] and not m.etat["petit"])


## Elle reprend sa liberté : on la voit s'en aller avant de disparaître.
static func _repartir(carte: Node, b: Node, pourquoi: String) -> void:
	carte.places.erase(b)
	b.s_en_aller()
	Etat.dire(texte(pourquoi))


# ------------------------------------------------------------------ ce qu'on fait d'elle
## geste : « suivre », « rester », « traire », « tondre », « confier », « abattre » (Hud, ou un invité par son hôte). acteur : le membre.
static func faire(o: Node, geste: String, acteur: int) -> void:
	if not is_instance_valid(o) or not o.def.has("elevage") or o.abattue:
		return
	if Etat.invite:
		Etat.pour_hote.emit("elever", [o.carte.reference(o), geste], false)
		return
	match geste:
		"suivre":
			o.etat["suit"] = acteur
		"rester":
			o.rester()
		"traire":
			traire(o)
		"tondre":
			tondre(o)
		"confier":
			confier(o)
		"abattre":
			if o.def["elevage"].has("butin"):
				o.abattre()


static func traire(o: Node) -> void:
	if not traite_possible(o):
		return
	var gain := {}
	for id in o.def["elevage"].get("lait", {}):
		gain[id] = int(o.etat["lait"]) + (1 if Etat.tout_le_stock().get("seau", 0) > 0 else 0)      # dans un seau, on en perd moins
	if _prendre(o, gain, "traire", "bete_traite"):
		o.etat["lait"] = 0


## La toison des premiers moutons s'arrachait à la main, quand elle muait.
static func tondre(o: Node) -> void:
	if tonte_possible(o) and _prendre(o, o.def["elevage"]["toison"], "tondre", "bete_tondue"):
		o.etat["toison"] = 0


static func _prendre(o: Node, gain: Dictionary, geste: String, evenement: String) -> bool:
	if not Etat.peut_porter(gain):
		Etat.sac_plein.emit()
		return false
	Sons.moment(geste, o.position)
	o.queue_redraw()
	Etat.ajouter(gain)
	Etat.signaler(evenement)
	return true


## La bête peut-elle rejoindre un bâtiment à nous (« confier » : le cheval et son écurie) ?
static func confiable(o: Node) -> bool:
	var c: Dictionary = o.def.get("elevage", {}).get("confier", {})
	return not c.is_empty() and not o.etat["petit"] and o.carte.places.any(func(b): return b.def["id"] == c["batiment"])


static func confier(o: Node) -> void:
	if not confiable(o):
		return
	var gain: Dictionary = o.def["elevage"]["confier"]["donne"]
	var evenement := str(o.def["evenement"])
	o.carte.retirer_objet(o)
	Chasse._pour_la_tribu(func():      # à la réserve, pas dans un sac
		Etat.ajouter(gain)
		return true)
	Etat.dire(texte("confie"))
	Etat.signaler(evenement)
