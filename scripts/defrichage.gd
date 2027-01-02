class_name Defrichage
extends RefCounted
## Dégager le sol pour construire tranquillement (demande d'Axel, 23/12) : bâton à fouir en main, on
## enlève pour de bon herbes, fleurs, buissons, bois mort, souches et rochers. Un toucher enlève une
## chose ; la touche d'action ou le bouton main tenu vide tout le cercle autour de soi, jusqu'au petit
## décor du sol (cailloux, touffes et fleurs des tuiles), balayé en quelques gestes. Ce qui se
## ramasse va au sac. Un arbre debout s'abat d'abord à la hache ; sa souche s'arrache ensuite.
## Réglages : data/camp.json « degager ». Rien ne repousse : l'objet rejoint carte.retires, et la case du
## sol carte.nus, tous deux sauvegardés.

const GESTE := "degager"


static func conf() -> Dictionary:
	return Donnees.camp.get("degager", {})


## Par ses yeux, la touche d'action cueille à la main même bâton en main : lui n'arrache que d'un clic (visee_3d.gd).
static var a_la_main := false


## Le joueur a-t-il en main de quoi dégager ?
static func en_main() -> bool:
	return not a_la_main and Etat.en_main_pour(GESTE) != ""


## L'outil est en main et cet objet peut s'enlever.
static func vise(o: Node) -> bool:
	return en_main() and s_enleve(o) and not (str(o.def.get("categorie", "")) in conf().get("deterre", []))


## Ce qui pousse, ce qui traîne ou ce qui affleure ; jamais une bête, un humain, un bâtiment, un filon.
static func s_enleve(o: Node) -> bool:
	return souche(o) or _petit_decor(o) or (o.visible and _de_la_nature(o))


## Le petit décor des tuiles, représenté par un objet invisible posé là où l'on balaie (carte.sol_a_nu).
static func _petit_decor(o: Node) -> bool:
	return o.carte != null and o == o.carte.sol_a_nu


static func _de_la_nature(o: Node) -> bool:
	if o.sprite == null or o.en_feu():
		return false
	var def: Dictionary = o.def
	if not (def.get("plan", "") in ["jeu", "decor"]):
		return false
	var action := str(def.get("action", ""))
	var roche: bool = def.has("minage")      # un rocher isolé se déchausse ; un filon, un flanc, non
	if roche and not (def.get("categorie", "") in conf().get("roches", [])) or action != "" and not roche and not (action in conf().get("actions", [])):
		return false
	for s in conf().get("sauf", []):
		if def.has(s) or def.get("categorie", "") == s or def.get("id", "") == s:
			return false
	return o.carte != null and (o.carte.camp == null or not o.carte.camp.se_batit(o))


## Un arbre abattu dont il ne reste que la souche, un rocher cassé que son éboulis : une trace au sol
## (l'objet, lui, est invisible).
static func souche(o: Node) -> bool:
	return o.epuise and not o.visible and o.repousse_restante <= 0.0 and _trace(o) in conf().get("traces", [])


static func _trace(o: Node) -> String:
	return str(o.def.get("epuisement", {}).get("trace", ""))


static func _reglage(o: Node) -> Dictionary:
	var cat := _trace(o) if souche(o) else str(o.def.get("categorie", ""))
	return conf().get("categories", {}).get(cat, conf().get("defaut", {}))


static func duree(o: Node) -> float:
	return float(_reglage(o).get("duree", 0.8)) * float(Etat.effet_outils(GESTE)["duree"])


static func verifier(o: Node) -> Dictionary:
	var exige := str(_reglage(o).get("exige", ""))
	if exige != "" and Etat.ou_est_outil(exige) == "":
		return {"ok": false, "raison": str(conf().get("message_exige", ""))}
	# une chose posée là (silex, os, bois) ne se perd pas : sac plein, elle reste
	if str(o.def.get("action", "")) == "ramasser" and not Etat.peut_porter(_donne(o)):
		return {"ok": false, "trop_lourd": true, "raison": str(Etat.portage().get("message_plein", ""))}
	return {"ok": true, "raison": ""}


## Y a-t-il quelque chose à cueillir dessus en ce moment (ni déjà cueilli, ni hors saison, ni inconnu) ?
static func _mur(o: Node) -> bool:
	var def: Dictionary = o.def
	if o.epuise or not def.has("ressource") or not (str(def.get("action", "")) in conf().get("actions", [])):
		return false
	if def.has("saisons_recolte") and not (Etat.saison().get("id", "") in def["saisons_recolte"]):
		return false
	var req: Dictionary = def.get("requiert", {})
	return not req.has("technologie") or Technologies.etat(req["technologie"]) in req.get("etats", ["maitrisee"])


## Ce que rapporte cet objet enlevé : ce qu'il porte, sinon ce que déclare sa catégorie.
static func _donne(o: Node) -> Dictionary:
	if not _mur(o):
		return _reglage(o).get("donne", {})
	# comme à la main : tout ce qu'il porte encore, d'un coup (scripts/repousse.gd)
	return o._multiplier(o.def["ressource"], o._cueillettes() if Repousse.d_un_coup(o.def) else 1)


## Le geste est fini : la chose part, avec les brins et les fleurs qui la touchent.
static func agir(o: Node) -> void:
	var carte: Node = o.carte
	if _petit_decor(o):
		mettre_a_nu(carte, o.position, float(conf().get("balayage_px", 28)))
		return
	var gain: Dictionary = _donne(o).duplicate()
	var evenement := str(o.def.get("evenement", "")) if _mur(o) else ""
	for q in carte.autour(o.position, float(conf().get("fauche_px", 16))):
		if q != o and q.rayon_solide <= 0.0 and s_enleve(q) and (not q.def.has("action") or q.def.get("a_defaut", false)) and _reglage(q).get("fauche", false):
			carte.retirer_objet(q)
	carte.retirer_objet(o)
	mettre_a_nu(carte, o.position, maxf(float(conf().get("fauche_px", 16)), o.rayon_solide + 8.0))
	# ce qui ne tient pas au sac reste sur place, en miettes
	for id in gain.keys():
		if not Etat.peut_porter({id: gain[id]}):
			gain[id] = mini(int(gain[id]), Etat.place_au_sac(id))
		if int(gain[id]) <= 0:
			gain.erase(id)
	if not gain.is_empty():
		Etat.ajouter(gain)
		Etat.dire("+ " + Donnees.texte_cout(gain))
	Etat.essayer("fait:" + GESTE)
	if evenement != "":
		Etat.signaler(evenement)


## Le sol est net pour de bon autour de p : ni petit décor, ni plante cachée (hors saison, déjà
## cueillie) qui reviendrait plus tard.
static func mettre_a_nu(carte: Node, p: Vector2, r: float) -> void:
	carte.denuder(p, r)
	for q in carte.autour(p, r):
		if not q.visible and not souche(q) and q.position.distance_to(p) <= r and _de_la_nature(q):
			carte.retirer_objet(q)


## Le cercle entier vient d'être vidé (hôte : aussi celui d'un invité, s'il est bien là, bâton en main).
static func finir_cercle(carte: Node, centre: Vector2, h: Node2D) -> void:
	var r := float(conf().get("rayon", 56))
	if centre.is_finite() and en_main() and h.position.distance_to(centre) <= r * 2.0:
		mettre_a_nu(carte, centre, r)


## Dans le cercle : son pied, ou le corps d'une touffe plantée juste devant et qui se dresse dedans.
static func _dans_le_cercle(o: Node, centre: Vector2, r: float) -> bool:
	if centre.distance_to(o.position) <= r:
		return true
	if souche(o) or o.sprite == null:
		return false
	var t := FabriqueSprites.taille(o.def["sprite"])
	var corps := Rect2(o.position - Vector2(t.x * 0.3, t.y * 0.7), Vector2(t.x * 0.6, t.y * 0.7))
	return centre.distance_to(centre.clamp(corps.position, corps.end)) <= r


## La prochaine chose à enlever dans le cercle, la plus proche du personnage ; quand il ne reste que le
## petit décor du sol, l'endroit à balayer. Les arbres fruitiers
## (« a_viser ») n'y sont pas : on ne les arrache qu'en les touchant.
static func prochain(carte: Node, centre: Vector2, depuis: Vector2, exclus: Callable) -> Node:
	var r := float(conf().get("rayon", 56))
	var meilleur: Node = null
	var note := INF
	carte.ramassage_trop_lourd = false
	for o in carte.autour(centre, r + float(conf().get("debord_px", 40))):
		var d: float = depuis.distance_to(o.position) - o.emprise()
		if d >= note or not _dans_le_cercle(o, centre, r) or not vise(o) or _reglage(o).get("a_viser", false) or exclus.call(o):
			continue
		var v := verifier(o)
		if not v["ok"]:
			carte.ramassage_trop_lourd = carte.ramassage_trop_lourd or v.get("trop_lourd", false)
			continue
		note = d
		meilleur = o
	if meilleur == null and not exclus.call(carte.sol_a_nu):
		var p: Vector2 = carte.detail_au_sol(centre, r, depuis)
		if p != Vector2.INF:
			carte.sol_a_nu.position = p
			meilleur = carte.sol_a_nu
	return meilleur


## Pourquoi on ne peut pas bâtir ici, et avec quoi libérer la place.
static func gene(o: Node) -> String:
	var c := conf()
	if str(o.def.get("action", "")) == "abattre" and not o.epuise:
		return str(c.get("gene_arbre", ""))
	return str(c.get("gene_sol" if s_enleve(o) else "gene_roche", ""))


## La souche visée s'éclaire comme tout objet visé (l'arbre, lui, n'est plus dessiné).
static func eclairer(o: Node, oui: bool) -> void:
	if o.carte == null or o.carte.traces == null:
		return
	var n: Sprite2D = o.carte.traces.dessin_a(conf().get("traces", []), o.position)
	if n != null:
		n.self_modulate = Color(1.3, 1.25, 1.1) if oui else Color.WHITE
