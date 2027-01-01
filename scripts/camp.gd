extends Node
## Le campement de la tribu sur la carte (demande d'Axel du 18/12) : les bâtiments posés autour du
## feu de la tribu, ce qu'ils apportent chaque jour (logement, protection, réserves, productions),
## les chantiers, et le choix du travail des villageois. Tout le contenu vient de data/camp.json,
## du bloc « camp » des objets (data/objets/) et des recettes « camp » (data/recettes/).

const ObjetCarte := preload("res://scripts/objet_carte.gd")

var partie: Node = null
var reservations: Dictionary = {}    # objet visé -> id du villageois qui y va (pas deux sur le même)
var _actifs: Dictionary = {}         # bâtiment à cycle_jour -> vrai s'il a pu fonctionner ce jour
var _revoir := 0.0
var _nombreuse_signalee := false
var _eau_feu := Vector2(NAN, NAN)    # position du feu pour laquelle l'eau a été cherchée
var _eau_proche := true


func _ready() -> void:
	Etat.aube.connect(_sur_aube)
	Etat.vivres_vieillis.connect(_vieillir_ballots)


func conf() -> Dictionary:
	return Donnees.camp


func feu() -> Node:
	return partie.feu_tribu() if partie else null


## Bâtiments du camp : objets posés qui déclarent un bloc « camp », à portée du feu.
func batiments() -> Array:
	var f := feu()
	var res := []
	if f == null or partie.monde == null:
		return res
	var r := maxf(float(conf().get("rayon_camp_px", 200)), rayon_cite())
	for o in partie.monde.places:
		if is_instance_valid(o) and o.def.get("camp") is Dictionary and not o.def.has("cloture") and o.position.distance_to(f.position) <= r:
			res.append(o)
	return res


## La cité née, le camp va aussi loin qu'elle (scripts/cite.gd) ; 0 avant.
var _rayon_cite := 0.0


func rayon_cite() -> float:
	return _rayon_cite


func _maj_rayon_cite() -> void:
	var c: Node = partie.monde.cite if partie != null and partie.monde != null else null
	_rayon_cite = c.rayon() if c != null and c.existe() else 0.0


## Où l'on boit au camp : trou d'eau, puits, fontaine (bloc « camp.eau_potable »).
func points_d_eau() -> Array:
	return batiments().filter(func(o): return o.def["camp"].get("eau_potable", false) and o.est_interactif() and not arrete(o))


## Un bâtiment à l'arrêt : il lui manque l'eau (scripts/canaux.gd) ou le courant (scripts/courant.gd).
func arrete(o: Node) -> bool:
	return partie.monde.canaux.assoiffe(o) or partie.monde.cite.courant.coupe(o)


func chantiers() -> Array:
	var res := []
	if partie == null or partie.monde == null:
		return res
	for o in partie.monde.places:
		if is_instance_valid(o) and o.def.get("id", "") == "chantier":
			res.append(o)
	return res


func _process(delta: float) -> void:
	_revoir -= delta
	if _revoir > 0.0:
		return
	_revoir = 1.0
	_maj_rayon_cite()
	_maj_effets()
	maj_reserve()
	Elevage.suivre(partie.monde)
	var n := int(conf().get("tribu_nombreuse", 6))
	if not _nombreuse_signalee and Etat.membres.size() >= n:
		_nombreuse_signalee = true
		Etat.signaler(str(conf().get("evenement_tribu_nombreuse", "tribu_nombreuse")))


## Ce que le camp apporte, pour le bilan du jour (Etat.camp_effets).
func _maj_effets() -> void:
	var f := feu()
	if f == null:
		Etat.camp_effets = {}
		return
	if _eau_feu != f.position:
		_eau_feu = f.position
		_eau_proche = _chercher_eau(f.position, float(Donnees.population["tribu"].get("distance_eau_max_px", 1440)))
	var e := {"places": 0, "protection": {}, "conserve": [], "bonus_etat_jour": 0, "confort": 0, "eau_potable": false,
		"centre": f.position, "vitesse_pres_du_camp": 1.0}
	var fierte := {}      # deux menhirs ne valent pas mieux qu'un : chaque sorte compte une fois
	for o in batiments():
		var c: Dictionary = o.def["camp"]
		if arrete(o):      # pas d'eau, pas de bain ni de fontaine ; pas de courant, pas de radio
			continue
		e["places"] += int(c.get("places", 0))
		var prot: Dictionary = c.get("protection", {})
		var cy: Dictionary = c.get("cycle_jour", {})
		if cy.has("protection") and _actifs.get(o, true):
			prot = cy["protection"]
		for t in prot:
			e["protection"][t] = maxi(int(e["protection"].get(t, 0)), int(prot[t]))
		fierte[o.def["id"]] = int(c.get("bonus_etat_jour", 0))
		if c.get("eau_potable", false):
			e["eau_potable"] = true
		# voies pavées : on marche plus vite autour du camp
		e["vitesse_pres_du_camp"] = maxf(float(e["vitesse_pres_du_camp"]), float(c.get("vitesse_pres_du_camp", 1.0)))
	for id in fierte:
		e["bonus_etat_jour"] += fierte[id]
	e["confort"] = partie.interieurs.confort()
	# le trou d'eau qu'on creuse en puits donne encore à boire pendant les travaux
	for o in chantiers():
		if Donnees.objets.get(str(o.chantier.get("ancien", "")), {}).get("camp", {}).get("eau_potable", false):
			e["eau_potable"] = true
	# la réserve est commune : le meilleur endroit où l'on range vaut pour elle, jarre de la maison comprise
	for o in depots():
		var garde: Dictionary = o.def["camp"].get("conserve", {})
		if not garde.is_empty() and not (garde in e["conserve"]):
			e["conserve"].append(garde)
	# derrière une palissade fermée, la tribu dort tranquille (data/clotures.json « defense »)
	if partie.monde.enceinte.fermee:
		e["bonus_etat_jour"] += int(Donnees.clotures["defense"]["bonus_etat_jour"])
	# une cité loge ceux de la tribu qui n'ont pas de place au camp
	if partie.monde.get("cite") != null and partie.monde.cite.existe():
		e["places"] += clampi(Etat.membres.size() - int(e["places"]), 0, partie.monde.cite.toits_de_la_tribu())
		var abri: Dictionary = partie.monde.cite.abri_de_la_tribu(_eau_proche or e["eau_potable"])
		for t in abri:
			e["protection"][t] = maxi(int(e["protection"].get(t, 0)), int(abri[t]))
	Etat.camp_effets = e
	Etat.eau_accessible = _eau_proche


# ------------------------------------------------------------------ réserves
## Les zones de stockage posées sur la carte : bâtiments au bloc « camp.stockage » (poids tenu).
func depots() -> Array:
	var res := []
	if partie == null or partie.monde == null:
		return res
	for o in partie.monde.places:
		if is_instance_valid(o) and not o.is_queued_for_deletion() and o.has_method("est_depot") and o.est_depot():
			res.append(o)
	return res


## Tient à jour ce que tient la réserve, si le meneur est à portée, et le dessin des zones de
## stockage (vide, entamée, pleine). Dès que la tribu a son feu, elle étale une première peau à
## provisions à côté (data/camp.json « reserve ») ; un sac trop lourd s'y vide aussitôt.
func maj_reserve() -> void:
	var c: Dictionary = conf().get("reserve", {})
	if c.is_empty() or partie == null or partie.monde == null \
			or partie.humain == null and Etat.invite:
		return
	var f := feu()
	var zones := depots()
	if not zones.any(func(o): return not partie.monde.dedans(o.position)) and f != null and Etat.gestion_tribu and not Etat.invite and not Etat.creatif:
		var id: String = c["premier_depot"]
		var p := proposer_place({"place_objet": id})
		if is_nan(p.x):
			p = f.position + Vector2(44, 10)
			var sec: Vector2 = partie.monde.au_sec(p, 200.0)
			p = sec if sec != Vector2.INF else p
		_faucher(rect_de(id, p).grow(2.0))
		zones.append(partie.monde.placer_objet(id, p.round()))
		Etat.dire(str(c.get("message_premier", "")))
	var total := 0.0
	for o in zones:
		total += float(o.def["camp"]["stockage"])
	Etat.capacite_reserve = total
	var ici: bool = partie.humain != null and pres_de_la_reserve(partie.humain.position)
	if ici != Etat.au_camp:
		Etat.au_camp = ici
		Etat.inventaire_change.emit()
	if ici and Etat.trop_charge():
		Etat.tout_deposer(true)
	var plein := Etat.poids_de(Etat.reserve) / maxf(1.0, total)
	var anim := "vide" if Etat.reserve.is_empty() else ("moyen" if plein < float(c.get("plein_des", 0.5)) else "plein")
	for o in zones:
		if o.sprite and o.sprite.sprite_frames.has_animation(anim) and o.sprite.animation != anim:
			o.sprite.play(anim)


## Celui qui se tient en p est-il à portée de la réserve ?
func pres_de_la_reserve(p: Vector2) -> bool:
	if Etat.capacite_reserve <= 0.0:
		return false
	p = partie.monde.position_dehors(p)      # chez soi, on est au camp
	var r := float(conf().get("reserve", {}).get("acces_px", 200))
	var f := feu()
	if f != null and p.distance_to(f.position) <= r:
		return true
	return depots().any(func(o): return p.distance_to(partie.monde.position_dehors(o.position)) <= r)


## Pose à terre n unités de id : dans le ballot tout proche, sinon dans un nouveau. Vrai si c'est fait.
func poser_a_terre(id: String, n: int) -> bool:
	if Etat.invite:
		Etat.pour_hote.emit("poser_a_terre", [id, n], false)
		return Etat.quantite_sac(id) > 0
	var c: Dictionary = conf().get("reserve", {})
	var carte: Node = partie.monde
	var h: Node2D = partie.humain
	if h == null:
		return false
	var ballot := _ballot_pres_de(h.position)
	var p := Vector2(NAN, NAN)
	if ballot == null:
		for d in [Vector2(12, 3), Vector2(-12, 3), Vector2(0, 10), Vector2(0, -8)]:
			if carte.eau_a(h.position + d) == 0:
				p = h.position + d
				break
		if is_nan(p.x):
			Etat.refuser(str(c.get("message_eau", "")))
			return false
	var ages := Etat.ages_du_sac(id, n)
	var k := Etat.lacher(id, n)
	if k <= 0:
		return false
	if ballot == null:
		ballot = carte.placer_objet(str(c.get("ballot", "ballot")), p.round())
	Conservation.accorder(ballot.garde, ballot.contenu, id)
	Conservation.poser(ballot.garde, id, ages)
	ballot.contenu[id] = int(ballot.contenu.get(id, 0)) + k
	return true


## Ce qu'on laisse à terre se gâte plus vite qu'au sac ; un ballot dont il ne reste rien disparaît.
func _vieillir_ballots(dj: float) -> void:
	if partie == null or partie.monde == null:
		return
	for o in partie.monde.places.duplicate():
		if not is_instance_valid(o) or o.is_queued_for_deletion() or o.contenu.is_empty():
			continue
		var perdu := Conservation.vieillir(o.garde, o.contenu, "terre", dj)
		for id in perdu:
			o.contenu[id] = int(o.contenu[id]) - int(perdu[id])
			if int(o.contenu[id]) <= 0:
				o.contenu.erase(id)
			Conservation.accorder(o.garde, o.contenu, id)
		if o.contenu.is_empty() and o.def["id"] == str(conf().get("reserve", {}).get("ballot", "ballot")):
			partie.monde.retirer_objet(o)


func _ballot_pres_de(p: Vector2) -> Node:
	var c: Dictionary = conf().get("reserve", {})
	for o in partie.monde.places:
		if is_instance_valid(o) and o.def["id"] == str(c.get("ballot", "ballot")) and not o.is_queued_for_deletion() \
				and o.position.distance_to(p) <= float(c.get("ballot_proche_px", 30)):
			return o
	return null


## Grosse prise : le sac prend ce qu'il peut, le reste attend en ballot là où la bête est tombée.
## Renvoie ce qui a été emporté.
func emporter_ou_laisser(butin: Dictionary, p: Vector2) -> Dictionary:
	var c: Dictionary = conf().get("reserve", {})
	var pris := {}
	var ballot := _ballot_pres_de(p)
	for id in butin:
		var k := mini(int(butin[id]), Etat.place_au_sac(id))
		if k > 0:
			Etat.ajouter({id: k})
			pris[id] = k
		if k < int(butin[id]):
			if ballot == null:
				ballot = partie.monde.placer_objet(str(c.get("ballot", "ballot")), p.round())
			ballot.contenu[id] = int(ballot.contenu.get(id, 0)) + int(butin[id]) - k
	Etat.dire(str(c.get("message_butin", "")))
	return pris


## Eau douce à moins de r du feu : recherche en anneaux grossiers (une fois par position du feu).
func _chercher_eau(p: Vector2, r: float) -> bool:
	var carte: Node = partie.monde
	var pas := 16.0
	var d := pas
	while d <= r:
		var n := maxi(8, int(TAU * d / pas))
		for k in n:
			var q := p + Vector2(cos(TAU * k / n), sin(TAU * k / n)) * d
			var e: int = carte.eau_a(q)
			if e == 1 or e == 3 or e == 4:
				return true
		d += pas
	return false


## Chaque aube : les bâtiments qui consomment et produisent (nasse, enclos, tas de bois) font leur
## cycle, avant que la tribu ne mange.
func _sur_aube() -> void:
	var avant := Etat.portee_stock
	Etat.portee_stock = "tribu"
	_produire()
	Ecuries.jour(partie.monde)
	Etat.portee_stock = avant
	_visites()
	_annoncer_la_saison()
	_maj_effets()


func _produire() -> void:
	var gain := {}
	for o in batiments():
		var cy: Dictionary = o.def["camp"].get("cycle_jour", {})
		if cy.is_empty():
			continue
		var cons: Dictionary = cy.get("consomme", {})
		var ok := Etat.possede(cons)
		_actifs[o] = ok
		if not ok:
			continue
		Etat.retirer(cons)
		for id in cy.get("produit", {}):
			gain[id] = int(gain.get(id, 0)) + int(cy["produit"][id])
		if cy.has("attelage") and Ecuries.attelee(o):
			for id in cy["attelage"]:
				gain[id] = int(gain.get(id, 0)) + int(cy["attelage"][id])
	if not gain.is_empty():
		Etat.ajouter(gain)
		Etat.dire(Langue.t("Le camp a produit : ") + Donnees.texte_cout(gain))


## Le disque du ciel posé chez soi (« annonce_saison ») prévient la veille : on a un jour pour rentrer ses vivres.
func _annoncer_la_saison() -> void:
	if partie.monde == null:
		return
	for o in partie.monde.places:
		var id := str(o.def.get("annonce_saison", ""))
		if id != "" and Etat.saison().get("id", "") != id and Etat.saison(1.0).get("id", "") == id:
			Etat.dire(str(conf()["annonce_saison"]) % Langue.bas(str(Etat.saison(1.0)["nom"])))
			return


## Visiteurs du camp (data/camp.json « visites ») : une caravane de marchands passe de temps en
## temps au feu de la tribu une fois le commerce connu, reste un jour puis repart. Le jour de passage
## est tiré de la graine (un jour sur « tous_les_jours », décalé par visite).
func _visites() -> void:
	var f := feu()
	if f == null or partie.monde == null:
		return
	for v in conf().get("visites", []):
		var req: Dictionary = v.get("requiert", {})
		if req.has("technologie") and not (Technologies.etat(req["technologie"]) in req.get("etats", ["maitrisee"])):
			continue
		var n := maxi(1, int(v.get("tous_les_jours", 5)))
		var decal := absi(hash([Etat.graine, "visite", v.get("id", "")])) % n
		if Etat.jour % n != decal:
			continue
		var deja := false
		for o in partie.monde.places:
			if is_instance_valid(o) and str(o.def.get("id", "")) in v["objets"]:
				deja = true
		if deja:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([Etat.graine, "visite", v.get("id", ""), Etat.jour])
		var id: String = v["objets"][rng.randi_range(0, v["objets"].size() - 1)]
		var place := _devant_la_porte(f.position)
		if not is_nan(place.x):
			partie.monde.placer_objet(id, place.round())
			Etat.dire(str(v.get("message_porte", v.get("message", ""))))
			if v.has("evenement"):
				Etat.signaler(v["evenement"])
			continue
		var ec: Array = v.get("ecart_px", [70, 110])
		for i in 24:
			var q: Vector2 = f.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(float(ec[0]), float(ec[1]))
			if partie.monde.libre(q, 24.0):
				partie.monde.placer_objet(id, q.round())
				Etat.dire(str(v.get("message", "")))
				if v.has("evenement"):
					Etat.signaler(v["evenement"])
				break


## Où des marchands attendent quand une palissade ferme le camp : devant une porte, à côté du passage
## (Axel, 24/12). NAN s'il n'y a pas de porte.
func _devant_la_porte(centre: Vector2) -> Vector2:
	var cote := float(Donnees.clotures["marchands"]["cote_u"])
	for e in partie.monde.enceinte.devant_les_portes(centre):
		var travers: Vector2 = e["dehors"].orthogonal()
		# de l'autre côté que les convois de la route, s'il en vient
		var pris: float = partie.monde.vivant.cote_des_convois(e["devant"], travers) if partie.monde.vivant != null else 0.0
		for c in ([1.0, -1.0] if pris <= 0.0 else [-1.0, 1.0]):
			for plus in [0.0, 14.0, 28.0, 44.0]:
				var q: Vector2 = e["devant"] + e["dehors"] * plus * 0.5 + travers * c * (cote + 8.0 + plus)
				if partie.monde.libre(q, 14.0) and not partie.monde.enceinte.traverse(q, e["devant"], 2.0):
					return q
	return Vector2(NAN, NAN)


# ------------------------------------------------------------------ construction
## Recettes du camp que la tribu sait bâtir (savoir en apprentissage ou maîtrisé).
func recettes() -> Array:
	var res := []
	for r in Donnees.recettes:
		if r.get("camp", false) and Etat.savoir_atteint(r):
			if Etat.recette_cachee(r) or r.has("remplace") and a_remplacer(r) == null:
				continue
			res.append(r)
	return res


## Cette recette se monte-t-elle à la place d'un autre bâtiment ? Toujours si elle le « remplace » ; si elle
## l'« ameliore » (le trou d'eau devient puits, le séchoir fumoir ; Axel, 24/12), seulement quand il y en a un.
func sur_place(r: Dictionary) -> bool:
	return r.has("remplace") or r.has("ameliore") and a_remplacer(r) != null


## Le bâtiment du camp qu'une recette « remplace » ou « ameliore » (le plus proche du feu).
func a_remplacer(r: Dictionary) -> Node:
	var f := feu()
	if f == null:
		return null
	var meilleur: Node = null
	var id := str(r.get("remplace", r.get("ameliore", "")))
	for o in batiments():
		if o.def["id"] == id and not o.en_feu() and (meilleur == null or o.position.distance_to(f.position) < meilleur.position.distance_to(f.position)):
			meilleur = o
	return meilleur


## Peut-on poser le plan de cette recette (feu, nombre, unicité) ? Ne regarde ni l'emplacement ni
## le coût : le plan fantôme se pose gratuitement, les ressources s'y déposent ensuite.
func verifier(r: Dictionary) -> Dictionary:
	if feu() == null and (r.get("camp_seulement", false) or r.has("remplace")):
		return {"ok": false, "raison": Langue.t("Il faut d'abord allumer le feu de la tribu.")}
	if Etat.membres.size() < int(r.get("membres_min", 0)):
		return {"ok": false, "raison": Langue.t("Il faut être au moins %d dans la tribu.") % int(r["membres_min"])}
	if r.get("unique", false):
		for o in batiments():
			if o.def["id"] == r["place_objet"] or o.chantier.get("recette", "") == r["id"]:
				return {"ok": false, "raison": Langue.t("Il y en a déjà un.")}
		for o in chantiers():
			if o.chantier.get("recette", "") == r["id"]:
				return {"ok": false, "raison": Langue.t("Il y en a déjà un.")}
		if Marine.est(r) and partie.monde.places.any(func(o): return is_instance_valid(o) and o.def.get("id", "") == r["place_objet"]):
			return {"ok": false, "raison": Langue.t("Il y en a déjà un.")}
	return {"ok": true, "raison": ""}


## Autour de quoi se pose le bâtiment : le feu de la tribu, sinon (abri d'un nomade, bâtiment qui
## n'est pas réservé au camp) le meneur. [centre, distance min, distance max], ou [] si rien.
func zone_de_pose(r: Dictionary) -> Array:
	var pl: Dictionary = conf().get("placement", {})
	var f := feu()
	if f != null and Marine.est(r):      # au bord d'une grande eau, même loin de la ville
		return [f.position, 100.0, float(Marine.conf()["port"]["loin_max_u"])]
	if f != null and r.get("au_loin", false):      # un quai de marchandises : là où est la matière
		return [f.position, 100.0, float(Donnees.transports["quais"]["ramassage"]["loin_max_u"])]
	if f != null:
		return [f.position, float(pl.get("distance_feu_px", [36, 170])[0]), maxf(float(pl.get("distance_feu_px", [36, 170])[1]), rayon_cite())]
	if r.get("camp_seulement", false) or partie == null or partie.humain == null:
		return []
	return [partie.humain.position, 0.0, float(conf().get("plan", {}).get("distance_meneur_px", 170))]


## Rayon d'emprise au sol d'un objet (pour placer sans chevauchement).
func emprise(id: String) -> float:
	var sp: Dictionary = Donnees.objets.get(id, {}).get("sprite", {})
	return float(sp.get("cadre", [16, 16])[0]) * 0.42


## Rectangle qu'occupe le dessin d'un objet posé en p (pied en bas au centre). a : de combien on l'a tourné (3D,
## radians, autour de son seuil) ; alors seule compte sa place au sol.
func rect_de(id: String, p: Vector2, a := 0.0) -> Rect2:
	var c: Array = Donnees.objets.get(id, {}).get("sprite", {}).get("cadre", [16, 16])
	var r := Rect2(p.x - float(c[0]) / 2.0, p.y - float(c[1]), float(c[0]), float(c[1]))
	if a == 0.0:
		return r
	var s := _assise(r)
	var res := Rect2(p + (s.position - p).rotated(a), Vector2.ZERO)
	for q in [Vector2(s.end.x, s.position.y), s.end, Vector2(s.position.x, s.end.y)]:
		res = res.expand(p + (q - p).rotated(a))
	return res


## Ce que le bâtiment id, posé en p et tourné de a, prend vraiment au sol.
func sol_de(id: String, p: Vector2, a := 0.0) -> Rect2:
	var r := rect_de(id, p, a)
	return _assise(r) if a == 0.0 else r


## Rectangle « au sol » du dessin d'un objet de la carte (ce qui compte pour ne pas chevaucher).
func _rect_objet(o: Node) -> Rect2:
	var bouts := Pont.du(o)
	if not bouts.is_empty():      # d'un pont, seules ses deux entrées gênent : le reste est sur l'eau
		return Rect2(bouts[0] - Vector2(13, 11), Vector2(26, 22))
	var cl: Dictionary = partie.monde.enceinte._de(o)
	if not cl.is_empty():      # une clôture ne prend que son pied : on bâtit tout contre elle
		var t := Enceinte.pas() * (2.0 if cl["role"] == "porte" else 0.9)
		return Rect2(o.position - Vector2(t, t) / 2.0, Vector2(t, t))
	if not o.chantier.is_empty():
		# un chantier tient déjà la place du bâtiment qu'il deviendra
		var rc := recette(o.chantier.get("recette", ""))
		if not rc.is_empty():
			return rect_de(rc["place_objet"], o.position, o.tour)
	if not o.def.has("sprite"):
		return Rect2(o.position - Vector2(4, 4), Vector2(8, 8))
	if o.def.has("passage"):
		# l'entrée d'une grotte reste dégagée : on ne bâtit ni sur elle ni devant sa bouche
		var g := _dessine(o)
		g.size.y += float(conf().get("placement", {}).get("seuil_passage_px", 30))
		return Rect2(o.position + g.position, g.size)
	if o.tour != 0.0:
		return rect_de(o.def["id"], o.position, o.tour)
	if o.rayon_solide <= 0.0 or se_batit(o):
		var rd := _dessine(o)
		return Rect2(o.position + rd.position, rd.size)
	# la nature : seulement ce qui est dessiné (le cadre de la grotte est bien plus grand qu'elle), et
	# d'un arbre ou d'un grand rocher seulement le pied : on peut bâtir sous le bord du feuillage
	var r := _dessine(o)
	if r.size.x > 40.0:
		var pl: Dictionary = conf().get("placement", {})
		var part: Array = pl.get("pied_arbre" if o.rayon_solide < r.size.x * 0.25 else "pied_rocher", [0.6, 0.55])
		var t := r.size * Vector2(float(part[0]), float(part[1]))
		r = Rect2(r.get_center().x - t.x / 2.0, r.end.y - t.y, t.x, t.y)
	return Rect2(o.position + r.position, r.size)


## Partie dessinée d'un objet, depuis son pied ; gardée en mémoire, car le plan la demande à chaque
## image et relire un dessin est long.
var _dessines: Dictionary = {}


func _dessine(o: Node) -> Rect2:
	if o.sprite == null:
		return rect_de(o.def["id"], Vector2.ZERO)
	# un feu ou un moulin change de dessin sans cesse : sa place, elle, ne bouge pas
	var cle := "%s:%s" % [o.def["id"], o.sprite.flip_h]
	if not se_batit(o):
		cle += ":%s:%d" % [o.sprite.animation, o.sprite.frame]
	if not _dessines.has(cle):
		var r: Rect2 = o._rect_dessine()
		_dessines[cle] = Rect2(-r.end.x, r.position.y, r.size.x, r.size.y) if o.sprite.flip_h else r
	return _dessines[cle]


## L'objet est-il de ceux qu'une recette pose (bâtiment, feu, champ, chantier) ?
var _batis: Dictionary = {}


func se_batit(o: Node) -> bool:
	if _batis.is_empty():
		for r in Donnees.recettes:
			if r.has("place_objet"):
				_batis[r["place_objet"]] = true
	return not o.chantier.is_empty() or o.def.has("camp") or _batis.has(o.def["id"])


## Ce qui ne retient pas un bâtiment et se pousse à côté : une petite chose à ramasser posée près du
## départ (silex, bois mort, feuilles), ou des débris à ras du sol (scories du fondeur). Un ballot, lui,
## tient sa place : il garde les affaires du joueur.
func _se_pousse(o: Node) -> bool:
	if o.rayon_solide > 0.0 or o.def.has("comportement") or o.def.has("passage") or o.def.get("recrue", false) or se_batit(o):
		return false
	if o.def.has("ressource") and o.def.get("action", "") in ["ramasser", "cueillir"]:
		return true
	return o.contenu.is_empty() and o.def.get("categorie", "") != "ballot" and rect_de(o.def["id"], Vector2.ZERO).size.y <= float(conf().get("placement", {}).get("ras_du_sol_px", 20))


## Une chose étalée par terre (peau à provisions, lit de feuilles, dalles) : ses coins peuvent passer
## sous le bord d'un bâtiment (critique du 22/12 : « La place est prise » sur de l'herbe libre).
func _a_plat(o: Node) -> bool:
	var plats: Array = conf().get("placement", {}).get("a_plat", [])
	return o.chantier.is_empty() and (o.def["id"] in plats or o.def.get("categorie", "") in plats)


func _retrait(r: Rect2) -> Rect2:
	var part := float(conf().get("placement", {}).get("retrait_a_plat", 0.15))
	return r.grow_individual(-r.size.x * part, -r.size.y * part, -r.size.x * part, -r.size.y * part)


## Ce qu'un bâtiment occupe vraiment au sol : le bas de son dessin, sans le toit.
func _assise(rect: Rect2) -> Rect2:
	# une tour ne prend pas plus de terrain parce qu'elle est haute : pas plus profonde que sa largeur vue de biais
	var part := float(conf().get("placement", {}).get("assise", 0.6))
	var h := minf(rect.size.y * part, maxf(rect.size.x * part, 40.0))
	return Rect2(rect.position.x, rect.end.y - h, rect.size.x, h)


## Posé en p, ce bâtiment aurait-il un bout dans l'eau ? Toute son assise compte, pas seulement sa
## façade. Seuls la nasse et le moulin (« pres_d_eau ») touchent l'eau, par leur bord de devant.
func dans_l_eau(r: Dictionary, p: Vector2, a := 0.0) -> bool:
	var sol := sol_de(r["place_objet"], p, a).grow_individual(-2, 0, -2, 0)
	if r.get("pres_d_eau", false):
		sol.size.y -= minf(5.0, sol.size.y * 0.25)
	return partie.monde.touche_l_eau(sol)


const PORTEE_GENE := 170.0   # au-delà, un arbre ou un rocher ne touche pas le plus grand des bâtiments


## Dans une cité, les bâtisseurs abattent et cassent ce qui gêne, comme pour leurs maisons.
func _se_rase(o: Node) -> bool:
	var c: Node = partie.monde.cite
	return c != null and c.existe() and c.naturel(o)


## Fait place au bâtiment de la recette r posé en p : herbes fauchées, et dans une cité arbres et rochers rasés.
func _faire_place(r: Dictionary, p: Vector2, a := 0.0) -> void:
	var rect := rect_de(r["place_objet"], p, a)
	_faucher(rect.grow(2.0))
	var sol := sol_de(r["place_objet"], p, a)
	for o in partie.monde.autour(p, PORTEE_GENE):
		if o is ObjetCarte and o.rayon_solide > 0.0 and not o in partie.monde.places and _se_rase(o) and sol.intersects(_rect_objet(o)):
			partie.monde.retirer_objet(o)


## L'emplacement p convient-il au bâtiment de la recette r ? Jamais de chevauchement avec un autre
## bâtiment, un arbre ou un rocher (demande d'Axel) ; les herbes et fleurs, elles, seront fauchées.
## « gene » : la chose ou la personne qui occupe la place, à montrer au joueur. sauf : le chantier qu'on
## déplace, qui ne se gêne pas lui-même. a : de combien il est tourné.
func place_valide(r: Dictionary, p: Vector2, sauf: Node = null, a := 0.0) -> Dictionary:
	if Pont.est(r):
		return Pont.place_valide(partie, r, p, sauf)
	var z := zone_de_pose(r)
	if z.is_empty():
		return {"ok": false, "raison": ""}
	if partie.monde.sous_terre(p):
		return {"ok": false, "raison": str(Donnees.grottes.get("camp_interdit", ""))}
	var pl: Dictionary = conf().get("placement", {})
	var dmin: float = z[1]
	var dmax: float = z[2]
	var d := p.distance_to(z[0])
	if d > dmax:
		return {"ok": false, "raison": Langue.t("Trop loin du feu de la tribu.") if feu() else Langue.t("Trop loin.")}
	if d < dmin:
		return {"ok": false, "raison": Langue.t("Trop près du feu."), "gene": feu()}
	var id: String = r["place_objet"]
	var rect := rect_de(id, p, a)
	var carte: Node = partie.monde
	var ecart := float(pl.get("ecart_px", 6))
	var roue := RoueAEau.suit(carte, r)
	if roue and RoueAEau.tient(carte, RoueAEau.de(Donnees.objets[id]), p, a) != "":
		return {"ok": false, "raison": Langue.t("Il faut une rivière pour faire tourner sa roue.")}
	if not roue and dans_l_eau(r, p, a):
		return {"ok": false, "raison": Langue.t("Pas dans l'eau.") if not carte.touche_une_paroi(sol_de(id, p, a)) else Langue.t("La pente est trop raide.")}
	var marge := rect.grow(ecart * 0.5)
	# un arbre ou un rocher juste derrière le bâtiment dépasse de son toit : seule son assise compte
	var sol := sol_de(id, p, a)
	if carte.cite != null and carte.cite.occupe(rect):
		return {"ok": false, "raison": Langue.t("La place est prise.")}
	if carte.champs.seme_dans(rect):
		return {"ok": false, "raison": Champs.texte("batir")}
	var mine := Gisements.sous(carte, _assise(rect))
	if mine != null:
		return {"ok": false, "raison": Gisements.texte("batir"), "gene": mine}
	for o in carte.places:
		if not is_instance_valid(o) or o == sauf or not o.visible or not o.def.has("sprite") or _se_pousse(o):
			continue
		if o.def.get("recrue", false):
			if rect.grow(-2).has_point(o.position):
				return {"ok": false, "raison": Langue.t("Quelqu'un se tient là."), "gene": o}
		elif o.rayon_solide > 0.0 and not se_batit(o) and not o.def.has("passage"):
			if sol.intersects(_rect_objet(o)):
				return {"ok": false, "raison": Defrichage.gene(o), "gene": o}
		elif (rect.intersects(_retrait(_rect_objet(o))) if _a_plat(o) else marge.intersects(_rect_objet(o).grow(ecart * 0.5))):
			return {"ok": false, "raison": Langue.t("Il faut laisser l'entrée libre.") if o.def.has("passage") else Langue.t("La place est prise."), "gene": o}
	for o in carte.autour(p, PORTEE_GENE):
		if not (o is ObjetCarte) or not o.visible or o.rayon_solide <= 0.0 or o in carte.places or _se_rase(o):
			continue
		if (rect if o.def.has("passage") else sol).intersects(_rect_objet(o)):
			return {"ok": false, "raison": Langue.t("Il faut laisser l'entrée libre.") if o.def.has("passage") else Defrichage.gene(o), "gene": o}
	for h in partie.humains.values():
		if is_instance_valid(h) and rect.grow(-2).has_point(h.position):
			return {"ok": false, "raison": Langue.t("Quelqu'un se tient là."), "gene": h}
	if Marine.est(r):
		return Marine.place_valide(carte, p)
	if r.get("pres_d_eau", false) and not roue and carte.eau_proche(p, float(pl.get("pres_d_eau_px", 40))).is_empty():
		return {"ok": false, "raison": Langue.t("Il faut la poser au bord de l'eau.")}
	return {"ok": true, "raison": ""}


## Herbes, fleurs, branches sous un nouveau bâtiment : fauchées pour lui faire place. Ce que la graine
## a posé près du départ (silex, amadou…) est poussé juste à côté : rien d'utile ne se perd.
func _faucher(rect: Rect2) -> void:
	var carte: Node = partie.monde
	carte.champs.effacer_dans(rect)
	carte.traces.effacer_dans(rect, conf().get("degager", {}).get("traces", []))
	for o in carte.places:
		if is_instance_valid(o) and _se_pousse(o) and rect.has_point(o.position):
			_pousser(o, rect)
	for o in carte._tous():
		if is_instance_valid(o) and o is ObjetCarte and o.rayon_solide <= 0.0 and not (o in carte.places) \
				and not o.def.has("comportement") and rect.has_point(o.position):
			carte.retirer_objet(o)


## Le point le plus proche hors du bâtiment : à gauche, à droite ou devant, sur la terre ferme et hors
## d'un autre bâtiment.
func _pousser(o: Node, rect: Rect2) -> void:
	var ou := [Vector2(rect.position.x - 8, o.position.y), Vector2(rect.end.x + 8, o.position.y), Vector2(o.position.x, rect.end.y + 12)]
	ou.sort_custom(func(a, b): return o.position.distance_squared_to(a) < o.position.distance_squared_to(b))
	for q in ou:
		if partie.monde.eau_a(q) == 0 and not partie.monde.places.any(func(b): return is_instance_valid(b) and b != o and se_batit(b) and _rect_objet(b).has_point(q)):
			o.position = q.round()
			return
	o.position = ou[0].round()


## Première place libre pour ce bâtiment, du plus près au plus loin : autour de pres_de (là où le joueur
## regarde), sinon autour du feu ; ou NAN. On cherche par anneaux et on s'arrête au premier qui convient :
## fouiller toute une grande cité figeait le jeu plusieurs secondes.
func proposer_place(r: Dictionary, pres_de := Vector2(NAN, NAN)) -> Vector2:
	if Pont.est(r):
		return Pont.proposer(partie, r, partie.humain.position if is_nan(pres_de.x) and partie.humain else pres_de)
	var z := zone_de_pose(r)
	if z.is_empty():
		return Vector2(NAN, NAN)
	if Marine.est(r) and feu() != null:
		return Marine.proposer(self, r, z[0] if is_nan(pres_de.x) else pres_de)
	if RoueAEau.suit(partie.monde, r):
		return _place_du_moulin(r, z, z[0] if is_nan(pres_de.x) else pres_de)
	var libre := is_nan(pres_de.x)
	var centre: Vector2 = z[0] if libre else pres_de
	var d := maxf(z[1], 12.0) + emprise(r["place_objet"]) * 0.5 if libre else 0.0
	# une grande ville serrée n'a plus de place en son milieu : on cherche jusqu'à ses faubourgs
	var dmax: float = minf(z[2] if libre else z[2] + centre.distance_to(z[0]), maxf(float(conf()["placement"]["cherche_px"]), rayon_cite()))
	var pris := _pris_par_la_cite(centre, dmax + 120.0)
	while d <= dmax:
		# loin du centre, on regarde de moins en moins serré : une ville de dix mille habitants se parcourt aussi vite
		var n := maxi(8, int(TAU * d / clampf(d * 0.05, 14.0, 40.0))) if d > 0.0 else 1
		for k in n:
			var p: Vector2 = (centre + Vector2(cos(TAU * k / n), sin(TAU * k / n) * 0.8) * d).round()
			if not _touche_une_case(pris, rect_de(r["place_objet"], p)) and place_valide(r, p)["ok"]:
				return p
		d += clampf(d * 0.03, 10.0, 24.0)
	return Vector2(NAN, NAN)


## La rive la plus proche où un moulin tient (scripts/roue_a_eau.gd), ou NAN.
func _place_du_moulin(r: Dictionary, z: Array, centre: Vector2) -> Vector2:
	var c := RoueAEau.de(Donnees.objets[r["place_objet"]])
	var d := 0.0
	while d <= minf(z[2] + centre.distance_to(z[0]), maxf(float(conf()["placement"]["cherche_px"]), rayon_cite())):
		var n := maxi(1, int(TAU * d / 90.0))
		for k in n:
			var a := RoueAEau.accrocher(partie.monde, c, centre + Vector2.from_angle(TAU * k / n) * d, 64.0)
			if not a.is_empty() and place_valide(r, a["p"], null, a["tour"])["ok"]:
				return a["p"]
		d += 60.0
	return Vector2(NAN, NAN)


const CASE_PRISE := 48.0


## Ce que la cité occupe autour de là, rangé par cases {case: [rectangles]} : dans une ville serrée, la recherche
## essaie des milliers d'endroits, et relire chaque lot à chaque essai figeait le jeu plusieurs secondes.
func _pris_par_la_cite(centre: Vector2, rayon: float) -> Dictionary:
	var c: Node = partie.monde.cite if partie != null and partie.monde != null else null
	if c == null or not c.existe():
		return {}
	var res := {}
	for q in c.occupes(Rect2(centre, Vector2.ZERO).grow(rayon)):
		var a: Vector2 = (q.position / CASE_PRISE).floor()
		var b: Vector2 = (q.end / CASE_PRISE).floor()
		for x in range(int(a.x), int(b.x) + 1):
			for y in range(int(a.y), int(b.y) + 1):
				res.get_or_add(Vector2i(x, y), []).append(q)
	return res


func _touche_une_case(pris: Dictionary, r: Rect2) -> bool:
	if pris.is_empty():
		return false
	var a := (r.position / CASE_PRISE).floor()
	var b := (r.end / CASE_PRISE).floor()
	for x in range(int(a.x), int(b.x) + 1):
		for y in range(int(a.y), int(b.y) + 1):
			for q in pris.get(Vector2i(x, y), []):
				if q.intersects(r):
					return true
	return false


## Ce bâtiment se pose loin de la ville (le port, un quai de marchandises) : les bâtisseurs y vont quand même.
static func au_loin(r: Dictionary) -> bool:
	return Marine.est(r) or r.get("au_loin", false)


## Pose le plan fantôme du bâtiment (rien n'est payé) ; chaque geste « bâtir » y dépose ensuite
## des ressources, et le bâtiment se monte morceau par morceau (demande d'Axel du 21/12).
func poser_chantier(r: Dictionary, p: Vector2, a := 0.0) -> Node:
	if Etat.invite:
		Etat.pour_hote.emit("poser_chantier", [r["id"], p, a], false)
		return null
	var v := verifier(r)
	if not v["ok"]:
		Etat.dire(v["raison"])
		return null
	var carte: Node = partie.monde
	var ancien_id := ""
	var piece := -1
	if sur_place(r):
		var ancien := a_remplacer(r)
		if ancien == null:
			return null
		p = ancien.position
		a = ancien.tour
		ancien_id = ancien.def["id"]
		piece = ancien.piece
		if piece >= 0:
			# ce qu'on a posé dedans y reste : on le retrouve dans le bâtiment amélioré
			partie.interieurs.faire_sortir(piece)
			ancien.piece = -1
		carte.retirer_objet(ancien)
	if Pont.est(r):
		return _chantier_de_pont(r, p, {"depose": {}, "pris": {}})
	_faire_place(r, p, a)
	var o: Node = carte.placer_objet("chantier", p)
	o.tour = a
	o.chantier = {"recette": r["id"], "depose": {}, "pris": {}}
	if ancien_id != "":
		o.chantier["ancien"] = ancien_id
	if piece >= 0:
		o.chantier["piece"] = piece
	o.maj_plan()
	carte.noter_etat(o)
	Etat.essayer("fait:chantier")
	Etat.signaler("chantier_pose")
	return o


## Le chantier d'un pont qui passe par p, à la rive la plus proche de nous ; ce : ce qui y est déjà déposé.
func _chantier_de_pont(r: Dictionary, p: Vector2, ce: Dictionary) -> Node:
	var t := Pont.place_valide(partie, r, p)
	if not t["ok"]:
		Etat.dire(t["raison"])
		return null
	var a: Vector2 = t["a"]
	var b: Vector2 = t["b"]
	Pont.degager(partie.monde, a, b)
	var o: Node = partie.monde.placer_objet("chantier", a)
	ce["recette"] = Pont.recette(r, Pont.metres(a.distance_to(b)))["id"]
	ce["pont"] = [a.x, a.y, b.x, b.y]
	o.chantier = ce
	o.maj_plan()
	partie.monde.noter_etat(o)
	Etat.essayer("fait:chantier")
	Etat.signaler("chantier_pose")
	return o


## Gestes qu'il faut pour finir le chantier de la recette r ; un savoir peut les réduire
## (« modificateurs.gestes_chantier » : la géométrie fait bâtir plus vite).
func gestes_chantier(r: Dictionary) -> int:
	var total := 0
	for id in r.get("cout", {}):
		total += int(r["cout"][id])
	# sans nombre de gestes déclaré : deux ressources déposées par geste
	var g := int(r.get("chantier", {}).get("gestes", maxi(1, int(ceil(total / 2.0)))))
	return maxi(1, int(ceil(g * Technologies.modificateur("gestes_chantier") - 0.001)))


## Ce qui a déjà été déposé sur le chantier o, par ressource du coût. Un chantier d'une ancienne
## sauvegarde (coût payé d'avance) compte comme tout déposé.
func depose(o: Node) -> Dictionary:
	if not o.chantier.has("depose"):
		o.chantier["depose"] = recette(o.chantier.get("recette", "")).get("cout", {}).duplicate()
		o.chantier["pris"] = {}
	return o.chantier["depose"]


## Ce qu'il manque encore au chantier o : {ressource: nombre}.
func manque(o: Node) -> Dictionary:
	var r := recette(o.chantier.get("recette", ""))
	var d := depose(o)
	var m := {}
	# dans l'ordre du montage : d'abord ce que la prochaine pièce demande
	var reste := d.duplicate()
	for q in pieces(r):
		var id := str(q["ressource"])
		if int(reste.get(id, 0)) > 0:
			reste[id] = int(reste[id]) - 1
		else:
			m[id] = 0
	for id in r.get("cout", {}):
		var n := int(r["cout"][id]) - int(d.get(id, 0))
		if n > 0:
			m[id] = n
		else:
			m.erase(id)
	return m


## Le stock permet-il de déposer au moins une ressource qui manque au chantier o ?
func deposable(o: Node) -> bool:
	var m := manque(o)
	if m.is_empty():
		return true
	for id in m:
		if Etat.disponible(str(id)) > 0:
			return true
	return false


## Un geste « bâtir » : dépose une poignée de ressources (le coût réparti sur les gestes du
## chantier, dans l'ordre du montage : les perches, puis les feuilles…) ; renvoie vrai si le
## bâtiment est fini.
func avancer(o: Node) -> bool:
	var r := recette(o.chantier.get("recette", ""))
	if r.is_empty():
		return false
	var cout: Dictionary = r.get("cout", {})
	var total := 0
	for id in cout:
		total += int(cout[id])
	var poignee := maxi(1, int(ceil(float(total) / gestes_chantier(r))))
	var poignee_pleine := poignee
	var d := depose(o)
	# pièce après pièce, dans l'ordre du montage ; ce qui manque au stock est sauté
	while poignee > 0:
		var suivante := _suivante(r, d)
		if suivante == "":
			break
		var pris: Dictionary = Etat.detail_cout({suivante: 1})
		if not Etat.retirer({suivante: 1}):
			break
		for x in pris:
			o.chantier["pris"][x] = int(o.chantier["pris"].get(x, 0)) + int(pris[x])
		d[suivante] = int(d.get(suivante, 0)) + 1
		poignee -= 1
	o.maj_plan()
	partie.monde.noter_etat(o)
	if not manque(o).is_empty():
		if poignee == poignee_pleine:
			Etat.refuser(Langue.t("Il manque : ") + Donnees.texte_cout(manque(o)))
		return false
	_achever(o, r)
	return true


## Les bâtisseurs de la cité posent une pièce sur ce chantier ; puiser(id) prend une unité de matière et
## dit si elle y était. Renvoie faux s'il ne manque que ce que personne n'a.
func avancer_cite(o: Node, puiser: Callable) -> bool:
	var r := recette(o.chantier.get("recette", ""))
	if r.is_empty():
		return false
	var d := depose(o)
	for id in manque(o):
		if not puiser.call(id):
			continue
		d[id] = int(d.get(id, 0)) + 1
		o.chantier["pris"][id] = int(o.chantier["pris"].get(id, 0)) + 1
		o.maj_plan()
		partie.monde.noter_etat(o)
		if manque(o).is_empty():
			_achever(o, r)
		return true
	return false


func _achever(o: Node, r: Dictionary) -> void:
	var p: Vector2 = o.position
	partie.monde.retirer_objet(o)
	if o.chantier.has("pont"):
		partie.monde.poser_pont.callv(Pont.du(o))
	else:
		var neuf: Node = partie.monde.placer_objet(r["place_objet"], p)
		neuf.tour = o.tour
		partie.interieurs.rendre_piece(neuf, int(o.chantier.get("piece", -1)))
	if Enceinte.cloture_de(r).get("role", "") == "section":
		partie.monde.clotures(str(Enceinte.cloture_de(r)["famille"])).plantee(p)      # une parmi cinquante : elle se plante sans discours
	else:
		Etat.dire(Langue.t("%s : terminé !") % str(Donnees.objets[r["place_objet"]].get("nom", r["place_objet"])).capitalize())
	if r.has("evenement"):
		Etat.signaler(r["evenement"])
	_maj_effets()


## Ressource que demande la prochaine pièce à poser parmi celles que le stock possède, ou "".
func _suivante(r: Dictionary, d: Dictionary) -> String:
	var reste := d.duplicate()
	for q in pieces(r):
		var id := str(q["ressource"])
		if int(reste.get(id, 0)) > 0:
			reste[id] = int(reste[id]) - 1
		elif Etat.disponible(id) > 0:
			return id
	return ""


## Démonter un plan : tout ce qui y a été déposé revient au stock ; une amélioration rend le
## bâtiment d'avant.
func demonter(o: Node) -> void:
	if not is_instance_valid(o) or o.chantier.is_empty():
		return
	if Etat.invite:
		Etat.pour_hote.emit("demonter", [partie.monde.reference(o)], false)
		return
	depose(o)
	var p: Vector2 = o.position
	_rendre(o.chantier.get("pris", {}), p)
	var ancien := str(o.chantier.get("ancien", ""))
	reservations.erase(o)
	partie.monde.retirer_objet(o)
	if ancien != "":
		var avant: Node = partie.monde.placer_objet(ancien, p)
		avant.tour = o.tour
		partie.interieurs.rendre_piece(avant, int(o.chantier.get("piece", -1)))
	Etat.signaler("chantier_demonte")
	_maj_effets()


## Ce qui revient d'une construction défaite en p : au sac et à la réserve si le meneur est au camp, à la
## réserve si elle est tout près, sinon au sac, et ce qui n'y tient pas attend sur place en ballot.
func _rendre(q: Dictionary, p: Vector2) -> void:
	if q.is_empty():
		return
	if Etat.au_camp:
		Etat.ajouter(q)
	elif pres_de_la_reserve(p):
		var avant := Etat.portee_stock
		Etat.portee_stock = "tribu"
		Etat.ajouter(q)
		Etat.portee_stock = avant
	else:
		emporter_ou_laisser(q, p)
	Etat.dire("+ " + Donnees.texte_cout(q))


## Déplace un chantier en p : ce qui y est déposé le suit (demande d'Axel du 23/12). Renvoie le chantier
## à sa nouvelle place, ou null si ce n'est pas possible.
func deplacer_chantier(o: Node, p: Vector2, a := 0.0) -> Node:
	if not is_instance_valid(o) or o.chantier.is_empty() or o.chantier.has("ancien"):
		return null
	if Etat.invite:
		Etat.pour_hote.emit("deplacer_chantier", [partie.monde.reference(o), p, a], false)
		return null
	var r := recette(str(o.chantier.get("recette", "")))
	if r.is_empty() or not place_valide(r, p, o, a)["ok"]:
		return null
	if o.chantier.has("pont"):
		return _deplacer_pont(o, r, p)
	var ce: Dictionary = o.chantier
	reservations.erase(o)
	partie.monde.retirer_objet(o)
	_faire_place(r, p, a)
	var neuf: Node = partie.monde.placer_objet("chantier", p)
	neuf.tour = a
	neuf.chantier = ce
	neuf.maj_plan()
	partie.monde.noter_etat(neuf)
	return neuf


## Un pont déplacé change de longueur : ce que le nouveau ne demande pas revient.
func _deplacer_pont(o: Node, r: Dictionary, p: Vector2) -> Node:
	var ce: Dictionary = o.chantier.duplicate(true)
	reservations.erase(o)
	var ou: Vector2 = o.position
	partie.monde.retirer_objet(o)
	var neuf := _chantier_de_pont(recette(str(r["id"]).get_slice("@", 0)), p, ce)
	if neuf == null:
		_rendre(ce.get("pris", {}), ou)
		return null
	var cout: Dictionary = recette(ce["recette"])["cout"]
	var trop := {}
	for id in ce["depose"]:
		var n := int(ce["depose"][id]) - int(cout.get(id, 0))
		if n > 0:
			trop[id] = n
			ce["depose"][id] = int(cout.get(id, 0))
			ce["pris"][id] = maxi(0, int(ce["pris"].get(id, 0)) - n)
	_rendre(trop, ou)
	neuf.maj_plan()
	partie.monde.noter_etat(neuf)
	return neuf


## Le tracé d'une palissade (scripts/trace_enceinte.gd) : liste = [[case x, case y, porte ?]…]. Chaque case
## devient un plan ; une section déjà plantée qui change de rôle est défaite et rend son bois. En mode
## créatif, tout est planté aussitôt.
func poser_enceinte(famille: String, liste: Array) -> void:
	if Etat.invite:
		Etat.pour_hote.emit("poser_enceinte", [famille, liste], false)
		return
	var f := Enceinte.famille(famille)
	if f.is_empty() or liste.size() > 2000:
		return
	var en: Enceinte = partie.monde.clotures(famille)
	if not Etat.creatif and (not Etat.savoir_atteint(recette(str(f["recette"]))) or not verifier(recette(str(f["recette"])))["ok"]):
		return
	var premier := Vector2(INF, INF)
	for x in liste:
		if not (x is Array) or x.size() != 3:
			continue
		var k := Vector2i(int(x[0]), int(x[1]))
		var p := Enceinte.centre_de(k)
		en.a_jour()
		var deja := en.a(k)
		if not deja.is_empty():
			if deja["porte"] == bool(x[2]) or not (deja["o"] in partie.monde.places):
				continue
			if deja["o"].chantier.is_empty():
				if Etat.creatif:
					partie.monde.retirer_objet(deja["o"])
				else:
					deconstruire(deja["o"])
			else:
				demonter(deja["o"])
		elif not en.posable(k, Etat.creatif, famille)["ok"]:
			continue
		if Etat.creatif:
			partie.monde.placer_objet(str(f["porte" if x[2] else "section"]), p)
			en.plantee(p)
			continue
		var o: Node = partie.monde.placer_objet("chantier", p)
		o.chantier = {"recette": str(f["recette_porte" if x[2] else "recette"]), "depose": {}, "pris": {}}
		partie.monde.noter_etat(o)
		if partie.humain and p.distance_to(partie.humain.position) < premier.distance_to(partie.humain.position):
			premier = p
	en.a_refaire()
	Etat.signaler("chantier_pose")
	if not Etat.creatif and premier.x != INF:
		Etat.essayer("fait:chantier")
		en.suite.call_deferred(premier)
	_maj_effets()


# ------------------------------------------------------------------ déconstruire (Axel, 23/12)
## La recette qui a bâti cet objet fini, ou {} s'il n'est pas un bâtiment du camp.
func recette_du_bati(o: Node) -> Dictionary:
	for r in Donnees.recettes:
		if r.get("camp", false) and r.get("place_objet", "") == o.def["id"]:
			var l := Pont.du(o)
			return r if l.is_empty() else Pont.recette(r, Pont.metres(l[0].distance_to(l[1])))
	return {}


## Le chantier ou le bâtiment dessiné sous ce point (le plus proche de nous ; ce qui est étalé par
## terre passe après), ou null. Le feu de la tribu en est : on dit pourquoi il reste.
func bati_sous(p: Vector2) -> Node:
	var res: Node = null
	var note := -INF
	for o in partie.monde.places:
		if not is_instance_valid(o) or o.is_queued_for_deletion() or not o.visible or not o.sous(p):
			continue
		if o.def.has("meuble") or o.chantier.is_empty() and o != feu() and recette_du_bati(o).is_empty():
			continue
		var n: float = o.position.y - (100000.0 if _a_plat(o) else 0.0)
		if n > note:
			note = n
			res = o
	return res


## Peut-on retirer cette construction ? {"ok", "raison"}.
func retirable(o: Node) -> Dictionary:
	var t: Dictionary = conf()["deconstruire"]["textes"]
	if not o.chantier.is_empty():
		return {"ok": true, "raison": ""}
	if o == feu():
		return {"ok": false, "raison": str(t["feu"])}
	if o.en_feu():
		return {"ok": false, "raison": str(t["brule"])}
	if not o.pont.is_empty() and partie.humains.values().any(func(h): return is_instance_valid(h) and o.sous(h.position)):
		return {"ok": false, "raison": str(Pont.conf()["textes"]["dessus"])}
	if recette_du_bati(o).is_empty():
		return {"ok": false, "raison": ""}
	if o.def["id"] == str(Marine.conf()["port"]["objet"]) and not partie.monde.cite.marine.navires().is_empty():
		return {"ok": false, "raison": str(Marine.conf()["refus"]["navires"])}
	if o.est_depot():
		# la dernière réserve reviendrait toute seule (maj_reserve), et ses vivres n'auraient plus de place
		var reste := 0.0
		for d in depots():
			if d != o:
				reste += float(d.def["camp"]["stockage"])
		if reste <= 0.0:
			return {"ok": false, "raison": str(t["derniere_reserve"])}
		if Etat.poids_de(Etat.reserve) > reste:
			return {"ok": false, "raison": str(t["reserve_pleine"])}
	return {"ok": true, "raison": ""}


## Ce que rend cette construction : tout pour un chantier, une part des matières solides pour un
## bâtiment fini (data/camp.json « deconstruire »).
func rendu(o: Node) -> Dictionary:
	if not o.chantier.is_empty():
		depose(o)
		return o.chantier.get("pris", {})
	var c: Dictionary = conf()["deconstruire"]
	var cout: Dictionary = recette_du_bati(o).get("cout", {})
	var res := {}
	for id in cout:
		if not id in c["perdues"]:
			res[id] = int(ceil(int(cout[id]) * float(c["part_rendue"])))
	return res


func deconstruire(o: Node) -> void:
	if not is_instance_valid(o) or o.is_queued_for_deletion() or not o.chantier.is_empty() or not retirable(o)["ok"]:
		return
	if Etat.invite:
		Etat.pour_hote.emit("deconstruire", [partie.monde.reference(o)], false)
		return
	var p: Vector2 = o.position
	var q := rendu(o)
	reservations.erase(o)
	_actifs.erase(o)
	partie.monde.retirer_objet(o)
	if partie.monde.effets:
		partie.monde.effets.emettre(str(conf()["deconstruire"]["effet"]), p)
	_rendre(q, p)
	maj_reserve()
	_maj_effets()


# ------------------------------------------------------------------ plans fantômes
var _plans: Dictionary = {}     # place_objet -> silhouette pâle et planche des pièces


## Pièces du bâtiment de la recette r, dans l'ordre de construction, une par unité de ressource
## (data/chantiers.json, fabriqué par outils/assets_chantiers.py).
func pieces(r: Dictionary) -> Array:
	if Pont.est(r):
		return Pont.pieces(r)
	if not Enceinte.cloture_de(r).is_empty():
		var res := []
		for id in r["cout"]:
			for i in int(r["cout"][id]):
				res.append({"ressource": id})
		return res
	return Donnees.chantiers.get(str(r.get("place_objet", "")), {}).get("pieces", [])


## Ressources du dépôt « deja » dans l'ordre où elles se voient : {"posees": [indices de pièces],
## "attente": [ressources]}. Une pièce ne tient que si toutes celles d'avant sont en place (pas de
## feuilles sur un toit sans perches) : ce qui arrive trop tôt attend en tas au pied du chantier.
func montage(r: Dictionary, deja: Dictionary) -> Dictionary:
	var reste := deja.duplicate()
	var posees := []
	var attente := []
	var tient := true
	var liste := pieces(r)
	for i in liste.size():
		var id := str(liste[i]["ressource"])
		if int(reste.get(id, 0)) <= 0:
			tient = false
			continue
		reste[id] = int(reste[id]) - 1
		if tient:
			posees.append(i)
		else:
			attente.append(id)
	return {"posees": posees, "attente": attente}


## Image du bâtiment de la recette r en plan fantôme, avec ce qui est déjà déposé : chaque
## ressource y ajoute sa propre pièce, à sa place (une bûche, une perche ; des feuilles, un pan de
## toit). Tout déposé, c'est le dessin du bâtiment fini, au pixel près.
func texture_plan(r: Dictionary, deja: Dictionary) -> Texture2D:
	var a := _analyser(r)
	if a.is_empty():
		return null
	var img: Image = a["fantome"].duplicate()
	var m := montage(r, deja)
	var liste := pieces(r)
	# la charpente d'abord, puis ce qui la recouvre
	for couche in ["cache", "vu"]:
		for i in m["posees"]:
			var q: Array = liste[i].get(couche, [])
			if not q.is_empty():
				img.blit_rect_mask(a["planche"], a["planche"], Rect2i(q[0], q[1], q[2], q[3]), Vector2i(q[4], q[5]))
	_dessiner_attente(img, m["attente"])
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(Vector2i(img.get_width() / Donnees.ECHELLE_ART, img.get_height() / Donnees.ECHELLE_ART))
	return t


## Petit tas, au pied du plan, des ressources déposées qui ne peuvent pas encore être montées.
func _dessiner_attente(img: Image, attente: Array) -> void:
	var n := mini(attente.size(), int(conf().get("plan", {}).get("attente_max", 6)))
	for i in n:
		var chemin := Donnees.icone_ressource(str(attente[i]))
		if chemin == "":
			continue
		var ic := Donnees.image_art(chemin)
		var pas := maxi(1, mini(ic.get_width() / 2, (img.get_width() - ic.get_width()) / maxi(1, n - 1)))
		var x := (img.get_width() - ic.get_width() - pas * (n - 1)) / 2 + pas * i
		var y := img.get_height() - ic.get_height() - (i % 2) * 3
		img.blend_rect(ic, Rect2i(Vector2i.ZERO, ic.get_size()), Vector2i(x, y))


## Silhouette pâle du bâtiment et planche de ses pièces, lues une fois par bâtiment.
func _analyser(r: Dictionary) -> Dictionary:
	var cle := str(r.get("place_objet", ""))
	if _plans.has(cle):
		return _plans[cle]
	var sp: Dictionary = Donnees.objets.get(cle, {}).get("sprite", {})
	if not sp.has("feuille"):
		return {}
	var e := Donnees.ECHELLE_ART
	var w := int(sp["cadre"][0]) * e
	var h := int(sp["cadre"][1]) * e
	var ligne := 0
	var anims: Dictionary = sp.get("animations", {})
	if not anims.is_empty():
		ligne = int(anims.values()[0].get("ligne", 0))
	var ch: Dictionary = Donnees.chantiers.get(cle, {})
	var src := Donnees.image_art(ch.get("dessin", sp["feuille"])).get_region(Rect2i(0, ligne * h, w, h))
	var pc: Dictionary = conf().get("plan", {})
	var base := Donnees.couleur(str(pc.get("fantome_couleur", "ciel_4")))
	var fantome := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var a_f := float(pc.get("fantome_opacite", 0.22))
	var a_c := float(pc.get("contour_opacite", 0.6))
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a < 0.1:
				continue
			var bord := x == 0 or y == 0 or x == w - 1 or y == h - 1 \
				or src.get_pixel(x - 1, y).a < 0.1 or src.get_pixel(x + 1, y).a < 0.1 \
				or src.get_pixel(x, y - 1).a < 0.1 or src.get_pixel(x, y + 1).a < 0.1
			var g := base
			g.a = a_c if bord else a_f * (0.6 + 0.4 * c.get_luminance())
			fantome.set_pixel(x, y, g)
	var a := {"image": src, "fantome": fantome, "planche": Donnees.image_art(ch["planche"]) if ch.has("planche") else null}
	_plans[cle] = a
	return a


func recette(id: String) -> Dictionary:
	var longueur := int(id.get_slice("@", 1)) if "@" in id else 0      # un pont de tant de mètres (scripts/pont.gd)
	id = id.get_slice("@", 0)
	for r in Donnees.recettes:
		if r["id"] == id:
			return r if longueur <= 0 else Pont.recette(r, longueur)
	return {}


# ------------------------------------------------------------------ tâches des villageois
func tache_def(id: String) -> Dictionary:
	for t in conf().get("taches", []):
		if t["id"] == id:
			return t
	return {}


## Les tâches qu'on peut confier maintenant : les métiers de récolte toujours, bâtir s'il y a un
## chantier, les postes (cuisine, artisan, cultiver) si un bâtiment du camp en offre un.
func taches_possibles() -> Array:
	var postes := {}
	for o in batiments():
		var t: String = o.def["camp"].get("tache", "")
		if t != "":
			postes[t] = true
	if not partie.monde.champs.cases.is_empty():
		postes["cultiver"] = true
	var res := []
	for t in conf().get("taches", []):
		var c: Dictionary = t.get("cibles", {})
		if c.has("poste") and not postes.has(c["poste"]):
			continue
		if c.has("ids") and "chantier" in c["ids"] and chantiers().is_empty():
			continue
		if c.get("betail", false) and not Elevage.betes(partie.monde).any(func(b): return b.def["elevage"].has("toison") or Technologies.est_debloque("traire")):
			continue
		res.append(t)
	return res


## L'objet convient-il à la tâche ?
func convient(o: Node, tache: Dictionary) -> bool:
	var c: Dictionary = tache.get("cibles", {})
	var d: Dictionary = o.def
	if c.get("betail", false):
		return d.has("elevage") and not o.abattue
	if c.has("ids"):
		return d.get("id", "") in c["ids"]
	if c.has("poste"):
		return d.get("camp") is Dictionary and d["camp"].get("tache", "") == c["poste"]
	if c.has("actions") and not (d.get("action", "") in c["actions"]):
		return false
	if bool(c.get("aliments", false)):
		# seulement ce qui se mange (baies, fruits, grains…), pas les herbes ni les fibres
		var donne: Dictionary = o.donne()
		var mange := false
		for id in donne:
			if Donnees.ressources.get(id, {}).has("aliment"):
				mange = true
		if not mange:
			return false
	if c.has("ressources"):
		var res: Dictionary = o.donne()
		for id in c["ressources"]:
			if res.has(id):
				return true
		return false
	return true


## Le travail le plus proche du villageois h pour sa tâche, autour du camp (ou du meneur si la
## tribu n'a pas encore de feu), ou null.
func cible_pour(h: Node2D, id_tache: String) -> Node:
	var t := tache_def(id_tache)
	if t.is_empty() or not t.has("cibles"):
		return null
	var f := feu()
	var centre: Vector2 = f.position if f else (partie.humain.position if partie.humain else h.position)
	var r := float(conf().get("travail", {}).get("rayon_px", 360))
	var meilleur: Node = null
	var note := INF
	var avant := Etat.portee_stock
	Etat.portee_stock = "tribu"
	if t["cibles"].get("poste", "") == "cultiver":
		meilleur = partie.monde.champs.pour_villageois(h, centre, r)
		Etat.portee_stock = avant
		return meilleur
	for o in partie.monde.autour(centre, r):
		# rien de plus loin que le meilleur déjà trouvé : presque tout est écarté avant les
		# vérifications, bien plus lourdes
		var d: float = o.position.distance_to(h.position)
		if d >= note or o.position.distance_to(centre) > r or not o.visible or not o.est_interactif():
			continue
		var res = reservations.get(o)
		if res != null and int(res) != h.membre_id:
			continue
		if h.evite(o) or not convient(o, t) or not o.verifier(false)["ok"] or reserve_pleine(t, o):
			continue
		note = d
		meilleur = o
	Etat.portee_stock = avant
	return meilleur


## Les réserves du camp suffisent pour ce que rapporterait o (data/camp.json, « assez » : quand
## le camp a déjà cette quantité de chacune des ressources de l'objet, le villageois le laisse et
## cherche autre chose, ou attend au camp, au lieu d'entasser).
func reserve_pleine(t: Dictionary, o: Node) -> bool:
	if not t.has("assez"):
		return false
	var donne: Dictionary = o.donne()
	if donne.is_empty():
		return false
	for id in donne:
		if Etat.disponible(str(id)) < int(t["assez"]):
			return false
	return true


func reserver(o: Node, id: int) -> void:
	for k in reservations.keys():
		if int(reservations[k]) == id or not is_instance_valid(k):
			reservations.erase(k)
	if o:
		reservations[o] = id
