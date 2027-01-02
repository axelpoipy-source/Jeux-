class_name Chasse
extends RefCounted
## Chasse proportionnelle à la taille de la bête (demande d'Axel, 21/12 : on ne tue pas un mammouth
## avec un caillou). Plus la bête est grosse, plus il faut une arme puissante, de coups portés et de
## chasseurs, et plus elle rapporte. Tout est décrit en données : tailles et règles dans
## data/chasse.json, bloc « chasse » des bêtes (data/objets) et « outil.chasse » des armes
## (data/ressources).


static func taille(def: Dictionary) -> Dictionary:
	return Donnees.chasse.get("tailles", {}).get(str(def.get("chasse", {}).get("taille", "")), {})


static func _arme(id: String) -> Dictionary:
	return Donnees.ressources.get(id, {}).get("outil", {}).get("chasse", {})


static func arme_suffit(id: String, def: Dictionary) -> bool:
	return id != "" and Etat.quantite_sac(id) > 0 \
		and int(_arme(id).get("puissance", 0)) >= int(taille(def).get("puissance", 0))


## Ce qu'use chaque tir de cette arme (« outil.chasse.munition » : la flèche de l'arc), {} si rien.
static func munition(id: String) -> Dictionary:
	return _arme(id).get("munition", {})


## Reste-t-il de quoi tirer ? Le meneur compte ce qu'il porte, un villageois la réserve du camp.
static func approvisionnee(id: String, meneur := true) -> bool:
	var res := str(munition(id).get("ressource", ""))
	if res == "" or Etat.creatif:
		return true
	return Etat.quantite_sac(res) > 0 if meneur else _pour_la_tribu(func(): return Etat.quantite(res)) > 0


static func _pour_la_tribu(faire: Callable) -> Variant:
	var avant := Etat.portee_stock
	Etat.portee_stock = "tribu"
	var r = faire.call()
	Etat.portee_stock = avant
	return r


## L'arme en main suffirait, mais elle n'a plus de quoi tirer : la ressource qui manque, sinon "".
static func munition_manquante(def: Dictionary) -> String:
	var id := Etat.en_main()
	return str(munition(id)["ressource"]) if arme_suffit(id, def) and not approvisionnee(id) else ""


## L'arme prête qui peut entamer cette bête : celle que le meneur tient en main ; pour un
## villageois, la plus forte des armes de la barre. "" si aucune.
static func arme(def: Dictionary, meneur := true) -> String:
	if meneur:
		return Etat.en_main() if arme_suffit(Etat.en_main(), def) and approvisionnee(Etat.en_main()) else ""
	var res := ""
	for e in Etat.emplacements():
		var id := str(Etat.equipement.get(e, ""))
		if arme_suffit(id, def) and approvisionnee(id, false) and (res == "" or int(_arme(id)["degats"]) > int(_arme(res)["degats"])):
			res = id
	return res


static func reglages(bloc: String) -> Dictionary:
	return Donnees.chasse.get(bloc, {})


static func est_predateur(def: Dictionary) -> bool:
	return def.get("comportement", {}).has("predateur")


## Celui qui agit peut-il frapper cette bête (arme assez forte), ou dépecer sa dépouille ? Sinon, un
## prédateur s'effraie à grands cris.
static func a_traquer(o: Node, meneur := true) -> bool:
	return o.def.has("chasse") and "abattue" in o and not (meneur and Elevage.nourrissable(o)) and (o.abattue or arme(o.def, meneur) != "")


## Demi-largeur du corps de la bête : l'allonge d'une arme se compte à partir de là.
static func corps(o: Node) -> float:
	return o._largeur * float(reglages("coup").get("corps", 0.32))


static func arme_de_jet(id: String) -> bool:
	return _arme(id).has("portee_px")


## Distance d'où le coup porte : le biface et la lance touchent de près, l'arc et le propulseur de loin.
static func portee_coup(o: Node, meneur := true) -> float:
	if o.abattue:
		return corps(o) + 8.0
	var id := arme(o.def, meneur)
	if arme_de_jet(id):
		return float(o.def.get("portee_action_px", 0)) + float(_arme(id)["portee_px"])
	return corps(o) + float(_arme(id).get("allonge_px", 8))


## Distance d'où l'on peut lancer la chasse (toucher, bouton main) : le personnage s'approche lui-même.
static func portee_visee(o: Node) -> float:
	return maxf(portee_coup(o), float(reglages("poursuite").get("viser_px", 110)))


## La plus grande distance d'où une bête peut être visée (Carte._portee_max).
static func portee_max() -> float:
	var jet := 0.0
	for id in Donnees.ressources:
		jet = maxf(jet, float(_arme(id).get("portee_px", 0)))
	return jet


## Ce qu'une bête entend du chasseur, selon son allure (data/chasse.json « approche »).
static func bruit(h: Node2D) -> float:
	var c := reglages("approche")
	var part: float = float(h.get("allure_vue") if h.get("allure_vue") != null else 0.0) / maxf(1.0, float(h.get("vitesse")))
	if part < 0.08:
		return float(c.get("immobile", 1.0))
	if part < float(c.get("lent_sous", 0.66)):
		return float(c.get("lent", 1.0))
	return float(c.get("course" if part >= float(c.get("course_des", 1.3)) else "marche", 1.0))


## Le geste de l'arme id : {"duree", "depart", "vol"} (secondes, secondes, unités par seconde), d'après son
## mouvement (data/outils_en_main.json « mouvements » et « projectiles »). depart : l'instant où le fer
## touche, ou celui où le trait part.
static func coup(id: String) -> Dictionary:
	var c := reglages("coup")
	var m := Outillage.reglages(Outillage.mouvement(geste_d_arme(), id))
	var part: Dictionary = m.get("part", {})
	var trait_: Dictionary = Donnees.outils_en_main.get("projectiles", {}).get(str(part.get("quoi", "")), {})
	return {"duree": float(m.get("duree", c.get("duree_s", 0.8))),
		"depart": float(part.get("t", m.get("impact", c.get("impact_s", 0.4)))),
		"vol": float(trait_.get("vitesse", c.get("vol_px_s", 300)))}


static func geste_d_arme() -> String:
	return str(Donnees.personnage.get("gestes", {}).get("chasser", "lancer"))


## h frappe la bête o, ou dépèce sa dépouille. Le coup porte à l'instant où l'arme touche, pas à la fin
## du geste ; le chasseur se fend vers la bête, puis la chasse continue d'elle-même (_suite).
static func attaquer(o: Node, h: Node2D, meneur := true) -> void:
	if o.abattue:
		Sons.annoncer(h, o.def, true)
		h.geste(o.duree_usage(meneur), func():
			if is_instance_valid(o):
				_faire(o, h)
			_suite(o, h, meneur), o.position, str(reglages("reaction").get("anim_depecer", "cueillir")))
		return
	var id := arme(o.def, meneur)
	var c := coup(id)
	if meneur and not Etat.invite:
		accompagner(o, h, c["duree"])
	h.geste(c["duree"], func(): _suite(o, h, meneur), o.position, geste_d_arme())
	var depart: float = float(c["depart"]) / maxf(0.1, h.sprite.speed_scale)
	var jet := arme_de_jet(id)
	# même durée de vol que le trait dessiné (scripts/humain.gd, Lance)
	var vol: float = clampf(h.position.distance_to(o.position) / maxf(1.0, float(c["vol"])), 0.12, 0.7) if jet else 0.0
	h.au_moment(depart, vol, func(): if is_instance_valid(o): porter(o, h, meneur))
	if jet:
		h.viser(o)
	else:
		h.se_fendre(o, portee_coup(o, meneur) * 0.7)


## L'arme arrive : la bête est-elle encore là ?
static func porter(o: Node, h: Node2D, meneur := true) -> void:
	if not is_instance_valid(h) or arme(o.def, meneur) == "":
		return
	if o.epuise or o.abattue or not o.est_interactif():
		perdre_trait(o, h, meneur)      # envolée, terrée ou déjà tombée : le trait passe
		return
	var c := reglages("coup")
	var d: float = h.position.distance_to(h.partie.la_ou_on_la_voit(o) if meneur and h.partie != null and h.partie.has_method("la_ou_on_la_voit") else o.position)
	var lim := portee_coup(o, meneur)
	var touche: bool = d <= lim + float(c.get("tolerance_px", 12))
	if arme_de_jet(arme(o.def, meneur)):
		touche = d <= lim * 1.3 and (not o.fuit() or o._rng.randf() < float(c.get("precision_fuite", 1.0)))
	if touche:
		_faire(o, h)
		return
	o.alarmer(h.position)
	perdre_trait(o, h, meneur)
	if o.carte.effets:
		o.carte.effets.emettre("terre", o.position, o.position - h.position)
	if meneur and h.partie and h.partie.hud:
		h.partie.hud.phrase_au_dessus(str(Donnees.chasse.get("message_manque", "")), h)


## Le tir use une flèche. Vrai si elle ne s'est pas brisée (part : « sur_la_bete » ou « au_sol »).
static func _user_trait(o: Node, m: Dictionary, part: String, meneur: bool) -> bool:
	var cout := {str(m["ressource"]): 1}
	if meneur:
		Etat.retirer(cout)
	else:
		_pour_la_tribu(func(): return Etat.retirer(cout))
	return o._rng.randf() < float(m.get(part, 0.0))


## Le trait a touché : il reste dans la bête, on le reprend en la dépeçant s'il n'a pas cassé.
static func planter_trait(o: Node, meneur: bool) -> void:
	var m := munition(arme(o.def, meneur))
	if not m.is_empty() and _user_trait(o, m, "sur_la_bete", meneur):
		var res := str(m["ressource"])
		o.traits[res] = int(o.traits.get(res, 0)) + 1


## Le trait a manqué : il se plante au-delà de la bête, à reprendre s'il n'est ni cassé ni à l'eau. Un
## villageois va reprendre le sien tout seul.
static func perdre_trait(o: Node, h: Node2D, meneur := true) -> void:
	var m := munition(arme(o.def, meneur))
	if m.is_empty():
		return
	if Etat.invite:
		h.partie.ensemble.manquer(o)
		return
	if not _user_trait(o, m, "au_sol", meneur):
		return
	if not meneur:
		_pour_la_tribu(func(): Etat.ajouter({str(m["ressource"]): 1}))
		return
	var p: Vector2 = o.position + h.position.direction_to(o.position).rotated(o._rng.randf_range(-0.6, 0.6)) * o._rng.randf_range(6.0, 18.0)
	if o.carte.eau_a(p) == 0:
		o.carte.placer_objet(str(m["trace"]), p.round())


## L'effet du geste : chez l'hôte s'il est ailleurs (jeu à plusieurs).
static func _faire(o: Node, h: Node2D) -> void:
	if Etat.invite:
		h.partie.ensemble.agir(o)
	else:
		o.agir(h.membre_id)


## Après un coup, la chasse continue sans rien toucher : on suit la bête, on refrappe, on dépèce. Un
## prédateur qui bat en retraite n'est pas poursuivi.
static func _suite(o: Node, h: Node2D, meneur: bool) -> void:
	if not is_instance_valid(h) or h.distant:
		return
	# par ses yeux, le joueur vise chaque coup : personne ne court la bête à sa place
	if meneur and h.partie != null and h.partie.has_method("par_ses_yeux") and h.partie.par_ses_yeux() and is_instance_valid(o) \
			and (o.abattue or munition_manquante(o.def) == ""):
		return
	if is_instance_valid(o) and o.est_interactif() and not (est_predateur(o.def) and not o.abattue and o.fuit()) \
			and a_traquer(o, meneur) and o.verifier(meneur)["ok"]:
		h.aller_agir(o)
	elif not meneur:
		h.liberer_apres_chasse()
	elif is_instance_valid(o) and o.est_interactif() and not o.abattue and munition_manquante(o.def) != "":
		Etat.refuser(str(verifier(o)["raison"]))      # la dernière flèche est partie, la bête court encore


## Quelqu'un est mordu ou bousculé : il recule d'un pas, rougit un instant, son geste est interrompu.
static func bousculer(h: Node2D, depuis: Vector2) -> void:
	if h != null and is_instance_valid(h) and h.has_method("encaisser"):
		h.encaisser(depuis)


static func riposte(def: Dictionary) -> Dictionary:
	return def.get("chasse", {}).get("riposte", taille(def).get("riposte", {}))


static func chasseurs_requis(def: Dictionary) -> int:
	if Etat.creatif:
		return 1
	return int(def.get("chasse", {}).get("chasseurs", taille(def).get("chasseurs", 1)))


## Les adultes de la tribu assez près de la bête pour frapper avec le meneur.
static func chasseurs(o: Node) -> Array:
	return _adultes(o, float(Donnees.chasse.get("rayon_chasseurs_px", 150)))


static func _adultes(o: Node, rayon: float) -> Array:
	var res := []
	if o.carte == null:
		return res
	for h in o.carte.humains():
		if is_instance_valid(h) and h.peut_travailler() and h.position.distance_to(o.position) <= rayon:
			res.append(h)
	return res


## La bête peut-elle être frappée ? Arme assez puissante d'abord, puis chasseurs assez nombreux
## (« manque_chasseurs » : le meneur peut appeler les siens). Un villageois seul laisse les bêtes
## qui demandent un groupe : c'est le meneur qui conduit ces chasses.
static func verifier(o: Node, meneur := true) -> Dictionary:
	var t := taille(o.def)
	if arme(o.def, meneur) == "":
		if meneur and munition_manquante(o.def) != "":
			return _sans_munition(Etat.en_main())
		for id in Etat.equipement.values():
			if arme_suffit(str(id), o.def) and approvisionnee(str(id), meneur):
				return Etat.outil_pas_en_main("barre")
		for id in Etat.inventaire:
			if arme_suffit(str(id), o.def) and approvisionnee(str(id), meneur):
				return Etat.outil_pas_en_main("sac")
		return {"ok": false, "raison": str(t.get("message_arme", Langue.t("Il manque une arme.")))}
	var n := chasseurs_requis(o.def)
	if n > 1:
		if not meneur:
			return {"ok": false, "raison": ""}
		if chasseurs(o).size() < n:
			return {"ok": false, "manque_chasseurs": true,
				"raison": str(Donnees.chasse.get("message_seul", Langue.t("Il faut être %d."))) % n}
	return {"ok": true, "raison": ""}


static func _sans_munition(id: String) -> Dictionary:
	var m := munition(id)
	var rangees := Etat.au_camp and Etat.quantite(str(m["ressource"])) > 0
	return {"ok": false, "raison": str(m.get("message_reserve" if rangees else "message", ""))}


## Le meneur appelle les siens autour d'une grosse bête : ils accourent s'ils sont assez nombreux.
## Renvoie le message à dire.
static func appeler(o: Node) -> String:
	var n := chasseurs_requis(o.def)
	var ap: Dictionary = Donnees.chasse.get("appel", {})
	# un joueur invité (« distant ») vient de lui-même : il ne compte que s'il est déjà sur place
	var pres := chasseurs(o)
	var venus := _adultes(o, float(ap.get("rayon_px", 1400))).filter(func(h): return not h.distant or h in pres)
	if venus.size() < n:
		return str(Donnees.chasse.get("message_seul", Langue.t("Il faut être %d."))) % n
	for h in venus.filter(func(h): return not h.distant):
		h.accourir(float(ap.get("duree_s", 90)))
	return str(Donnees.chasse.get("message_appel", Langue.t("Il faut être %d."))) % n


## Les compagnons présents frappent en même temps que le meneur (le geste se voit).
static func accompagner(o: Node, meneur: Node, duree: float) -> void:
	if chasseurs_requis(o.def) < 2:
		return
	for h in chasseurs(o):
		if h != meneur and not h.distant and not h.occupe():
			h.geste(duree, Callable(), o.position, h.anim_geste(o.def))


## Blessures infligées par un coup : l'arme, multipliée par les chasseurs présents quand la bête se
## chasse en groupe.
static func degats(o: Node, meneur := true) -> int:
	var d := int(_arme(arme(o.def, meneur)).get("degats", 1))
	if chasseurs_requis(o.def) > 1:
		d *= clampi(chasseurs(o).size(), 1, int(Donnees.chasse.get("chasseurs_max", 5)))
	return d


static func robustesse(def: Dictionary) -> int:
	return maxi(1, int(def.get("chasse", {}).get("robustesse", 1)))
