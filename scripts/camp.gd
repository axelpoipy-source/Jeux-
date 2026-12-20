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
	var r := float(conf().get("rayon_camp_px", 200))
	for o in partie.monde.places:
		if is_instance_valid(o) and o.def.get("camp") is Dictionary and o.position.distance_to(f.position) <= r:
			res.append(o)
	return res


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
	_maj_effets()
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
	var e := {"places": 0, "protection": {}, "conserve": [], "bonus_etat_jour": 0, "eau_potable": false,
		"centre": f.position, "vitesse_pres_du_camp": 1.0}
	for o in batiments():
		var c: Dictionary = o.def["camp"]
		e["places"] += int(c.get("places", 0))
		var prot: Dictionary = c.get("protection", {})
		var cy: Dictionary = c.get("cycle_jour", {})
		if cy.has("protection") and _actifs.get(o, true):
			prot = cy["protection"]
		for t in prot:
			e["protection"][t] = maxi(int(e["protection"].get(t, 0)), int(prot[t]))
		for id in c.get("conserve", []):
			if not (id in e["conserve"]):
				e["conserve"].append(id)
		e["bonus_etat_jour"] += int(c.get("bonus_etat_jour", 0))
		if c.get("eau_potable", false):
			e["eau_potable"] = true
		# voies pavées : on marche plus vite autour du camp
		e["vitesse_pres_du_camp"] = maxf(float(e["vitesse_pres_du_camp"]), float(c.get("vitesse_pres_du_camp", 1.0)))
	Etat.camp_effets = e
	if _eau_feu != f.position:
		_eau_feu = f.position
		_eau_proche = _chercher_eau(f.position, float(Donnees.population["tribu"].get("distance_eau_max_px", 1440)))
	Etat.eau_accessible = _eau_proche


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
	if not gain.is_empty():
		Etat.ajouter(gain)
		Etat.dire("Le camp a produit : " + Donnees.texte_cout(gain))
	_visites()
	_maj_effets()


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
		var ec: Array = v.get("ecart_px", [70, 110])
		for i in 24:
			var q: Vector2 = f.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(float(ec[0]), float(ec[1]))
			if partie.monde.libre(q, 24.0):
				partie.monde.placer_objet(id, q.round())
				Etat.dire(str(v.get("message", "")))
				if v.has("evenement"):
					Etat.signaler(v["evenement"])
				break


# ------------------------------------------------------------------ construction
## Recettes du camp que la tribu sait bâtir (savoir en apprentissage ou maîtrisé).
func recettes() -> Array:
	var res := []
	for r in Donnees.recettes:
		if r.get("camp", false) and Etat.savoir_atteint(r):
			if r.has("remplace") and a_remplacer(r) == null:
				continue
			res.append(r)
	return res


## Le bâtiment du camp qu'une recette « remplace » améliorerait (le plus proche du feu).
func a_remplacer(r: Dictionary) -> Node:
	var f := feu()
	if f == null:
		return null
	var meilleur: Node = null
	for o in batiments():
		if o.def["id"] == r["remplace"] and (meilleur == null or o.position.distance_to(f.position) < meilleur.position.distance_to(f.position)):
			meilleur = o
	return meilleur


## Peut-on bâtir cette recette (coût, nombre, unicité) ? Ne regarde pas l'emplacement.
func verifier(r: Dictionary) -> Dictionary:
	if feu() == null:
		return {"ok": false, "raison": "Il faut d'abord allumer le feu de la tribu."}
	if Etat.membres.size() < int(r.get("membres_min", 0)):
		return {"ok": false, "raison": "Il faut être au moins %d dans la tribu." % int(r["membres_min"])}
	if r.get("unique", false):
		for o in batiments():
			if o.def["id"] == r["place_objet"] or o.chantier.get("recette", "") == r["id"]:
				return {"ok": false, "raison": "Il y en a déjà un."}
		for o in chantiers():
			if o.chantier.get("recette", "") == r["id"]:
				return {"ok": false, "raison": "Il y en a déjà un."}
	if not Etat.possede(r.get("cout", {})):
		return {"ok": false, "raison": "Il manque : " + Etat.manquants(r["cout"])}
	return {"ok": true, "raison": ""}


## Rayon d'emprise au sol d'un objet (pour placer sans chevauchement).
func emprise(id: String) -> float:
	var sp: Dictionary = Donnees.objets.get(id, {}).get("sprite", {})
	return float(sp.get("cadre", [16, 16])[0]) * 0.42


## Rectangle qu'occupe le dessin d'un objet posé en p (pied en bas au centre).
func rect_de(id: String, p: Vector2) -> Rect2:
	var c: Array = Donnees.objets.get(id, {}).get("sprite", {}).get("cadre", [16, 16])
	return Rect2(p.x - float(c[0]) / 2.0, p.y - float(c[1]), float(c[0]), float(c[1]))


## Rectangle « au sol » du dessin d'un objet de la carte (ce qui compte pour ne pas chevaucher).
func _rect_objet(o: Node) -> Rect2:
	if not o.chantier.is_empty():
		# un chantier tient déjà la place du bâtiment qu'il deviendra
		var rc := recette(o.chantier.get("recette", ""))
		if not rc.is_empty():
			return rect_de(rc["place_objet"], o.position)
	if o.def.has("sprite"):
		var r := rect_de(o.def["id"], o.position)
		# un arbre ou un grand rocher : on peut bâtir sous le bord de son feuillage, pas sur son pied
		if o.rayon_solide > 0.0 and r.size.x > 40.0:
			return Rect2(o.position.x - r.size.x * 0.3, o.position.y - r.size.y * 0.55, r.size.x * 0.6, r.size.y * 0.55)
		return r
	return Rect2(o.position - Vector2(4, 4), Vector2(8, 8))


## L'emplacement p convient-il au bâtiment de la recette r ? Jamais de chevauchement avec un autre
## bâtiment, un arbre ou un rocher (demande d'Axel) ; les herbes et fleurs, elles, seront fauchées.
func place_valide(r: Dictionary, p: Vector2) -> Dictionary:
	var f := feu()
	if f == null:
		return {"ok": false, "raison": ""}
	var pl: Dictionary = conf().get("placement", {})
	var dmin := float(pl.get("distance_feu_px", [36, 170])[0])
	var dmax := float(pl.get("distance_feu_px", [36, 170])[1])
	var d := p.distance_to(f.position)
	if d > dmax:
		return {"ok": false, "raison": "Trop loin du feu de la tribu."}
	if d < dmin:
		return {"ok": false, "raison": "Trop près du feu."}
	var id: String = r["place_objet"]
	var rect := rect_de(id, p)
	var carte: Node = partie.monde
	var ecart := float(pl.get("ecart_px", 6))
	# le pied du bâtiment sur la terre ferme (la nasse, elle, se pose au bord de l'eau)
	var bande := Rect2(rect.position.x + 2, p.y - minf(10.0, rect.size.y * 0.3), rect.size.x - 4, minf(10.0, rect.size.y * 0.3))
	for k in 5:
		for j in 3:
			var q := bande.position + Vector2(bande.size.x * k / 4.0, bande.size.y * j / 2.0)
			if carte.eau_a(q) != 0 and not (r.get("pres_d_eau", false) and j == 2):
				return {"ok": false, "raison": "Pas dans l'eau."}
	var marge := rect.grow(ecart * 0.5)
	for o in carte.places:
		if is_instance_valid(o) and o.visible and o.def.has("sprite") and marge.intersects(_rect_objet(o).grow(ecart * 0.5)):
			return {"ok": false, "raison": "La place est prise."}
	for o in carte._tous():
		if not (o is ObjetCarte) or not is_instance_valid(o) or not o.visible or o.rayon_solide <= 0.0 or o in carte.places:
			continue
		if absf(o.position.x - p.x) > 120.0 or absf(o.position.y - p.y) > 120.0:
			continue
		if rect.intersects(_rect_objet(o)):
			return {"ok": false, "raison": "Un arbre ou un rocher gêne."}
	for h in partie.humains.values():
		if is_instance_valid(h) and rect.grow(-2).has_point(h.position):
			return {"ok": false, "raison": "Quelqu'un se tient là."}
	if r.get("pres_d_eau", false) and carte.eau_proche(p, float(pl.get("pres_d_eau_px", 40))).is_empty():
		return {"ok": false, "raison": "Il faut la poser au bord de l'eau."}
	return {"ok": true, "raison": ""}


## Herbes, fleurs, branches sous un nouveau bâtiment : fauchées pour lui faire place.
func _faucher(rect: Rect2) -> void:
	var carte: Node = partie.monde
	for o in carte._tous():
		if o is ObjetCarte and is_instance_valid(o) and o.rayon_solide <= 0.0 and not (o in carte.places) \
				and not o.def.has("comportement") and rect.has_point(o.position):
			carte.retirer_objet(o)


## Première place libre autour du feu pour ce bâtiment (anneaux, du plus près au plus loin), ou NAN.
func proposer_place(r: Dictionary, pres_de := Vector2(NAN, NAN)) -> Vector2:
	var f := feu()
	if f == null:
		return Vector2(NAN, NAN)
	var pl: Dictionary = conf().get("placement", {})
	var dmin := float(pl.get("distance_feu_px", [36, 170])[0])
	var dmax := float(pl.get("distance_feu_px", [36, 170])[1])
	var meilleur := Vector2(NAN, NAN)
	var note := INF
	var d := dmin + emprise(r["place_objet"]) * 0.5
	while d <= dmax:
		var n := maxi(8, int(TAU * d / 14.0))
		for k in n:
			var p: Vector2 = (f.position + Vector2(cos(TAU * k / n), sin(TAU * k / n) * 0.8) * d).round()
			if not place_valide(r, p)["ok"]:
				continue
			var s := d if is_nan(pres_de.x) else p.distance_to(pres_de)
			if s < note:
				note = s
				meilleur = p
		if not is_nan(meilleur.x) and is_nan(pres_de.x):
			return meilleur
		d += 10.0
	return meilleur


## Pose le chantier (le coût est payé maintenant) ; le bâtiment s'élève ensuite geste après geste.
func poser_chantier(r: Dictionary, p: Vector2) -> Node:
	var v := verifier(r)
	if not v["ok"]:
		Etat.dire(v["raison"])
		return null
	var carte: Node = partie.monde
	if r.has("remplace"):
		var ancien := a_remplacer(r)
		if ancien == null:
			return null
		p = ancien.position
		carte.retirer_objet(ancien)
	Etat.retirer(r.get("cout", {}))
	_faucher(rect_de(r["place_objet"], p).grow(2.0))
	var o: Node = carte.placer_objet("chantier", p)
	o.chantier = {"recette": r["id"], "fait": 0}
	o.queue_redraw()
	Etat.essayer("fait:chantier")
	Etat.signaler("chantier_pose")
	return o


## Gestes qu'il faut pour finir le chantier de la recette r ; un savoir peut les réduire
## (« modificateurs.gestes_chantier » : la géométrie fait bâtir plus vite).
func gestes_chantier(r: Dictionary) -> int:
	var g := int(r.get("chantier", {}).get("gestes", 1))
	return maxi(1, int(ceil(g * Technologies.modificateur("gestes_chantier") - 0.001)))


## Un geste « bâtir » sur un chantier ; renvoie vrai si le bâtiment est fini.
func avancer(o: Node) -> bool:
	var r := recette(o.chantier.get("recette", ""))
	if r.is_empty():
		return false
	o.chantier["fait"] = int(o.chantier.get("fait", 0)) + 1
	o.queue_redraw()
	partie.monde.noter_etat(o)
	if int(o.chantier["fait"]) < gestes_chantier(r):
		return false
	var p: Vector2 = o.position
	partie.monde.retirer_objet(o)
	partie.monde.placer_objet(r["place_objet"], p)
	Etat.dire("%s : terminé !" % str(Donnees.objets[r["place_objet"]].get("nom", r["place_objet"])).capitalize())
	if r.has("evenement"):
		Etat.signaler(r["evenement"])
	_maj_effets()
	return true


func recette(id: String) -> Dictionary:
	for r in Donnees.recettes:
		if r["id"] == id:
			return r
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
	var res := []
	for t in conf().get("taches", []):
		var c: Dictionary = t.get("cibles", {})
		if c.has("poste") and not postes.has(c["poste"]):
			continue
		if c.has("ids") and "chantier" in c["ids"] and chantiers().is_empty():
			continue
		res.append(t)
	return res


## L'objet convient-il à la tâche ?
func convient(o: Node, tache: Dictionary) -> bool:
	var c: Dictionary = tache.get("cibles", {})
	var d: Dictionary = o.def
	if c.has("ids"):
		return d.get("id", "") in c["ids"]
	if c.has("poste"):
		return d.get("camp") is Dictionary and d["camp"].get("tache", "") == c["poste"]
	if c.has("actions") and not (d.get("action", "") in c["actions"]):
		return false
	if bool(c.get("aliments", false)):
		# seulement ce qui se mange (baies, fruits, grains…), pas les herbes ni les fibres
		var donne: Dictionary = d.get("ressource", {})
		if o.epuise:
			donne = d.get("epuisement", {}).get("restes", {}).get("ressource", {})
		var mange := false
		for id in donne:
			if Donnees.ressources.get(id, {}).has("aliment"):
				mange = true
		if not mange:
			return false
	if c.has("ressources"):
		var res: Dictionary = d.get("ressource", {})
		if o.epuise:
			res = d.get("epuisement", {}).get("restes", {}).get("ressource", {})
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
	for o in partie.monde._tous():
		if not (o is ObjetCarte) or not is_instance_valid(o) or not o.visible or not o.est_interactif():
			continue
		if o.position.distance_to(centre) > r:
			continue
		var res = reservations.get(o)
		if res != null and int(res) != h.membre_id:
			continue
		if h.evite(o) or not convient(o, t) or not o.verifier(false)["ok"] or reserve_pleine(t, o):
			continue
		var d: float = o.position.distance_to(h.position)
		if d < note:
			note = d
			meilleur = o
	return meilleur


## Les réserves du camp suffisent pour ce que rapporterait o (data/camp.json, « assez » : quand
## le camp a déjà cette quantité de chacune des ressources de l'objet, le villageois le laisse et
## cherche autre chose, ou attend au camp, au lieu d'entasser).
func reserve_pleine(t: Dictionary, o: Node) -> bool:
	if not t.has("assez"):
		return false
	var donne: Dictionary = o.def.get("ressource", {})
	if o.epuise:
		donne = o.def.get("epuisement", {}).get("restes", {}).get("ressource", {})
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
