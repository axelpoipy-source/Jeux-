class_name Creatif
extends RefCounted
## Mode créatif (demande d'Axel, 23/12 : « comme dans Minecraft »). Tout est connu, rien ne s'use, rien
## ne menace ; toute chose de la carte se pose ou s'efface d'un geste. Les règles de survie se taisent
## dans Etat (« creatif ») ; ici : le début d'une partie, le catalogue, la pose et la gomme.
## Contenu et textes : data/creatif.json. Fenêtres : scripts/fenetre_creatif.gd.


static func conf() -> Dictionary:
	return Donnees.creatif


static func texte(cle: String) -> String:
	return str(conf()["textes"][cle])


## La partie neuve devient créative : tout est su, tout est à portée.
static func commencer() -> void:
	Etat.creatif = true
	Etat.monde_creatif = {"epoque": str(conf()["epoque"]), "allure": conf()["allures"][0]}
	for id in Donnees.ressources:
		Etat.ressources_connues[id] = true
	for r in Donnees.recettes:
		Etat.recettes_connues[r["id"]] = true
	Etat.guide = {"fini": true}
	Etat.combler_besoins()
	Technologies.tout_maitriser()


# ------------------------------------------------------------------ réglages du monde
## Les époques que l'on peut choisir : celles dont l'habillage existe.
static func epoques() -> Array:
	return Donnees.ages.filter(func(a): return a.has("interface"))


## Rang, parmi les âges, de l'époque choisie.
static func rang_epoque() -> int:
	for i in Donnees.ages.size():
		if Donnees.ages[i]["id"] == Etat.monde_creatif.get("epoque", ""):
			return i
	return 0


## Règle le monde : « heure », « saison », « temps » (valeur null : le temps passe de nouveau), « allure »,
## « epoque ».
static func regler(cle: String, valeur) -> void:
	if valeur == null:
		Etat.monde_creatif.erase(cle)
	else:
		Etat.monde_creatif[cle] = valeur
	if cle == "epoque":
		Technologies.progression_changee.emit()


# ------------------------------------------------------------------ l'outil vient dans la main
## L'outil qu'il faudrait prendre pour agir sur o, ou "" si rien ne manque.
static func outil_pour(o: Node) -> String:
	var def: Dictionary = o.def
	if o.epuise or o.abattue or Defrichage.vise(o) or Elevage.nourrissable(o):
		return ""
	if def.has("minage"):
		return str(Minage.outils_de(def)[0]["ressource"]) if Minage.outil(true, def).is_empty() else ""
	if def.has("chasse"):
		return _meilleure_arme(def) if Chasse.arme(def) == "" else ""
	var geste := str(def.get("action", ""))
	var exige := str(def.get("requiert", {}).get("outil", ""))
	if exige != "":
		return "" if Etat.outil_pret(geste, exige) else exige
	if Donnees.inventaire.get("gestes_outilles", {}).has(geste) and Etat.en_main_pour(geste) == "":
		return _meilleur_outil(geste)
	return ""


static func s_outiller(o: Node) -> void:
	if not Etat.creatif or not is_instance_valid(o) or not "abattue" in o:
		return
	var id := outil_pour(o)
	if id != "":
		Etat.mettre(id)


static func _meilleur_outil(geste: String) -> String:
	var res := ""
	for id in Donnees.ressources:
		if geste in Etat._gestes(id) and (res == "" or Etat._rang(id) > Etat._rang(res)):
			res = id
	return res


static func _meilleure_arme(def: Dictionary) -> String:
	var force := int(Chasse.taille(def).get("puissance", 0))
	var res := ""
	for id in Donnees.ressources:
		var a := Chasse._arme(id)
		if not a.is_empty() and int(a.get("puissance", 0)) >= force \
				and (res == "" or int(a.get("degats", 0)) > int(Chasse._arme(res).get("degats", 0))):
			res = id
	return res


# ------------------------------------------------------------------ catalogue
## Les chapitres d'un onglet : [{"id", "nom", "icone" (image) ou "objet", "contenu": [cases]}]. Une case
## est {"ressource": id}, ou {"objets": [variantes], "nom"} pour ce qui se pose.
static func chapitres(onglet: Dictionary) -> Array:
	match str(onglet["id"]):
		"objets":
			return _du_livre("ressources", Donnees.ressources.keys(), func(id): return {"ressource": id})
		"batiments":
			var par_id := {}
			var vus := []
			for r in Donnees.recettes:
				if r.has("place_objet") and not r.get("hors_menu", false) and (r.get("camp", false) or r["id"] in onglet["ids"]) and not r["place_objet"] in vus:
					vus.append(r["place_objet"])
					par_id[r["id"]] = {"objets": [r["place_objet"]], "nom": str(Donnees.objets[r["place_objet"]].get("nom", r["place_objet"]))}
			return _du_livre("batiments", par_id.keys(), func(id): return par_id[id]) + [_meubles(onglet, vus)]
	var res := []
	for c in onglet["chapitres"]:
		res.append(c.merged({"contenu": _ranger(c)}))
	return res


## De quoi aménager son intérieur (data/carte/interieurs.json « fenetre »), sans redire les bâtiments.
static func _meubles(onglet: Dictionary, vus: Array) -> Dictionary:
	var cases := []
	for id in Donnees.interieurs["fenetre"]["recettes"]:
		for r in Donnees.recettes:
			if r["id"] == id and not r["place_objet"] in vus:
				cases.append({"objets": [r["place_objet"]], "nom": str(Donnees.objets[r["place_objet"]].get("nom", id))})
	return onglet["meubles"].merged({"contenu": cases})


static func _du_livre(partie: String, ids: Array, case: Callable) -> Array:
	var res := Repertoire.chapitres(partie, ids)
	for c in res:
		c["contenu"] = c["contenu"].map(case)
	return res


## Les objets d'un chapitre ; les variantes de même nom ne font qu'une case.
static func _ranger(c: Dictionary) -> Array:
	var cases := {}
	for id in Donnees.objets:
		var d: Dictionary = Donnees.objets[id]
		if Donnees.sans_tas(id) or not d.has("sprite") or not (id in c.get("ids", []) or str(d.get("categorie", "")) in c.get("categories", [])):
			continue
		var nom := str(d.get("nom", id))
		if not cases.has(nom):
			cases[nom] = {"objets": [], "nom": nom}
		cases[nom]["objets"].append(id)
	return cases.values()


# ------------------------------------------------------------------ poser
## Ce qu'on tient avant de le poser : passe par le plan fantôme des bâtiments (partie_carte
## « placement »), d'où la forme d'une recette. objets : les variantes, posées tour à tour.
static func a_poser(objets: Array, rang := 0) -> Dictionary:
	return {"id": "", "creatif": true, "objets": objets, "rang": rang, "place_objet": objets[rang % objets.size()]}


static func a_soi(r: Dictionary) -> bool:
	return r.get("creatif", false)


static func suivant(r: Dictionary) -> Dictionary:
	return a_poser(r["objets"], int(r["rang"]) + 1)


## La recette qui pose cet objet en survie ({} pour un arbre, une bête…).
static func recette_de(id: String) -> Dictionary:
	for r in Donnees.recettes:
		if r.get("place_objet", "") == id:
			return r
	return {}


static func dessin(id: String) -> Dictionary:
	return Donnees.carte.get("apparence_carte", {}).get(id, Donnees.objets[id]["sprite"])


static func texture(r: Dictionary) -> Texture2D:
	return image(str(r["place_objet"]))


static var _images := {}


## La première image de l'objet tel que la carte le montre.
static func image(id: String) -> Texture2D:
	if not _images.has(id):
		var sp := FabriqueSprites.creer(dessin(id))
		_images[id] = sp.sprite_frames.get_frame_texture(sp.animation, 0)
		sp.free()
	return _images[id]


## Peut-on poser ici ? Un bâtiment ne chevauche jamais un autre bâtiment ni l'entrée d'une grotte ; les
## arbres et les pierres, eux, lui laissent la place. Le reste se pose partout : chacun dans son élément.
static func place_valide(partie: Node, r: Dictionary, p: Vector2, a := 0.0) -> Dictionary:
	var id := str(r["place_objet"])
	var def: Dictionary = Donnees.objets[id]
	var carte: Node = partie.monde
	var recette := recette_de(id)
	if carte.dedans(p):      # chez soi, les règles des meubles (scripts/interieurs.gd)
		return partie.interieurs.place_valide(recette, p)
	if def.has("aquatique"):
		return _verdict("" if carte.eau_a(p) != 0 else "dans_l_eau")
	if recette.is_empty():
		var rive := str(def.get("categorie", "")) in ["plante_eau", "coquillage"]
		return _verdict("" if rive or carte.eau_a(p) == 0 else "sur_terre")
	if Pont.est(r):
		return Pont.place_valide(partie, recette, p)
	var rect: Rect2 = partie.camp.rect_de(id, p, a)
	var roue := RoueAEau.suit(carte, recette)
	if roue and RoueAEau.tient(carte, RoueAEau.de(def), p, a) != "":
		return {"ok": false, "raison": Langue.t("Il faut une rivière pour faire tourner sa roue.")}
	if not roue and partie.camp.dans_l_eau(recette, p, a):
		if carte.touche_une_paroi(partie.camp.sol_de(id, p, a)):
			return {"ok": false, "raison": Langue.t("La pente est trop raide.")}
		return _verdict("sur_terre")
	if carte.sous_terre(p):
		return {"ok": false, "raison": str(Donnees.grottes.get("camp_interdit", ""))}
	var feu: Node = partie.feu_tribu()
	if feu != null and feu.def["id"] == id:
		return _verdict("un_seul_feu", feu)
	if recette.has("pres_d_eau") and not roue and carte.eau_proche(p, float(Donnees.camp["placement"]["pres_d_eau_px"])).is_empty():
		return {"ok": false, "raison": Langue.t("Il faut la poser au bord de l'eau.")}
	if carte.cite != null and carte.cite.occupe(rect):
		return _verdict("prise")
	for o in carte.autour(p, rect.size.length() + 200.0):
		if not o.visible or not (o.def.has("passage") or partie.camp.se_batit(o)):
			continue
		var place: Rect2 = partie.camp._rect_objet(o)
		if partie.camp._a_plat(o):
			place = partie.camp._retrait(place)
		if rect.intersects(place):
			return _verdict("prise", o)
	return _verdict("")


static func _verdict(raison: String, gene: Node = null) -> Dictionary:
	return {"ok": raison == "", "raison": "" if raison == "" else texte(raison), "gene": gene}


static func poser(partie: Node, r: Dictionary, p: Vector2, a := 0.0) -> void:
	var id := str(r["place_objet"])
	var v := place_valide(partie, r, p, a)
	if not v["ok"]:
		return
	if Etat.invite:
		Etat.pour_hote.emit("poser_creatif", [id, p, a], false)
		return
	var carte: Node = partie.monde
	var recette := recette_de(id)
	var chez_soi: bool = carte.dedans(p)
	if v.has("a"):
		carte.poser_pont(v["a"], v["b"])
	else:
		if not recette.is_empty() and not chez_soi:
			_faire_place(partie, partie.camp.rect_de(id, p, a))
		var neuf: Node = carte.placer_objet(id, p.round())
		if neuf != null and not recette.is_empty() and not chez_soi:
			neuf.tour = a
	if carte.effets:
		carte.effets.emettre(str(conf()["effet_pose"]), p)
	if recette.has("evenement"):
		Etat.signaler(str(recette["evenement"]))
	if chez_soi:
		partie.interieurs._degager()
	partie.camp._maj_effets()


## Où tenir d'abord ce qu'on va poser : devant soi ; chez soi, à la première place libre.
static func premiere_place(partie: Node, r: Dictionary) -> Vector2:
	var h: Vector2 = partie.humain.position
	if not partie.monde.dedans(h):
		return h + Vector2(0, 40)
	var p: Vector2 = partie.interieurs.proposer(recette_de(str(r["place_objet"])), h)
	return h if p == Vector2.INF else p


## La place libre la plus proche à côté de ce qu'on vient de poser en p, à l'écran ; INF s'il n'y en a pas.
static func place_a_cote(partie: Node, r: Dictionary, p: Vector2) -> Vector2:
	if partie.monde.dedans(p):
		return partie.interieurs.proposer(recette_de(str(r["place_objet"])), p)
	if Pont.est(r):
		return Vector2.INF      # un pont posé en appelle rarement un second tout à côté
	var pas: Vector2 = (partie.camp.rect_de(str(r["place_objet"]), p).size + Vector2(6, 6)).max(Vector2(20, 20))
	for tour in [1.0, 1.5, 2.0, 3.0]:
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var q: Vector2 = (p + d * pas * tour).round()
			if partie.hud.montre_point(q) and place_valide(partie, r, q)["ok"]:
				return q
	return Vector2.INF


## Cueillir ou ramasser n'épuise rien : le buisson garde ses baies, le silex reste au sol. Ce qu'on abat,
## casse ou chasse s'en va pour de bon, sans revenir ailleurs (scripts/repousse.gd).
static func inepuisable(def: Dictionary) -> bool:
	return Etat.creatif and Repousse.d_un_coup(def)


## Tout ce qui pousse ou affleure sous un nouveau bâtiment disparaît.
static func _faire_place(partie: Node, rect: Rect2) -> void:
	partie.camp._faucher(rect.grow(2.0))
	var pied := Rect2(rect.position.x, rect.get_center().y, rect.size.x, rect.size.y * 0.5 + 4.0)
	for o in partie.monde.autour(rect.get_center(), rect.size.length() + 40.0):
		if not partie.camp.se_batit(o) and not o.def.has("comportement") and not o.def.get("recrue", false) and gommable(partie, o) \
				and (rect.has_point(o.position) or o.rayon_solide > 0.0 and pied.grow(o.rayon_solide).has_point(o.position)):
			partie.monde.retirer_objet(o)


# ------------------------------------------------------------------ la gomme
## Peut-on effacer cette chose ? Ni l'eau, ni l'entrée d'une grotte, ni les villages voisins, ni le feu
## autour duquel vit une cité.
static func gommable(partie: Node, o: Node) -> bool:
	return refus_de_gommer(partie, o) == "" and not _protege(partie, o)


static func _protege(partie: Node, o: Node) -> bool:
	for s in conf()["gomme_sauf"]:
		if o.def.has(s) or o.def.get("categorie", "") == s or o.def["id"] == s:
			return true
	return o.cle.begins_with("_") or partie.monde.vivant != null and o in partie.monde.vivant.noeuds


static func refus_de_gommer(partie: Node, o: Node) -> String:
	return texte("cite") if o == partie.feu_tribu() and partie.monde.cite.existe() else ""


## La chose dessinée sous ce point, celle de devant d'abord ; null s'il n'y a rien à effacer.
static func sous_la_gomme(partie: Node, p: Vector2) -> Node:
	var res: Node = null
	for o in partie.monde.autour(p, 200.0):
		if o.visible and not o.is_queued_for_deletion() and o.sous(p) and not _protege(partie, o) \
				and (res == null or _devant(o, res)):
			res = o
	return res


static func _devant(a: Node, b: Node) -> bool:
	return a.position.y > b.position.y if a.z_index == b.z_index else a.z_index > b.z_index


static func gommer(partie: Node, o: Node) -> void:
	if not is_instance_valid(o) or not gommable(partie, o):
		return
	if Etat.invite:
		Etat.pour_hote.emit("gommer", [partie.monde.reference(o)], false)
		return
	var feu: bool = o == partie.feu_tribu()
	var p: Vector2 = o.position
	partie.camp.reservations.erase(o)
	partie.camp._actifs.erase(o)
	partie.monde.retirer_objet(o)
	if feu:
		Etat.gestion_tribu = false      # plus de feu : chacun suit de nouveau le meneur
	if partie.monde.effets:
		partie.monde.effets.emettre(str(conf()["effet_gomme"]), p)
	partie.camp.maj_reserve()
	partie.camp._maj_effets()
