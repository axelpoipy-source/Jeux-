class_name Minage
extends RefCounted
## Minage générique : tout objet dont la définition porte un bloc « minage » (data/objets/) se casse
## à coups d'outil. Chaque roche tire de la graine du monde son gisement (minerai et teneur, ou
## stérile). Le rendement dépend du meilleur outil possédé (data/minage.json) : un outil de base
## détache peu de pierre et ne sépare que les veines riches ; une veine trop pauvre part avec les
## gravats, sauf si un procédé connu (broyage, lavage…) la récupère sous forme de gravats à traiter.
## Aucune roche, aucun outil ni aucun minerai n'est écrit ici : tout vient du JSON.


## Tire le gisement de la roche (reproductible : graine du monde, rang et type de l'objet)
## et affiche la bonne veine.
static func preparer(o: Node) -> void:
	var m: Dictionary = o.def["minage"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, o.index, o.def["id"], "minage"])
	var g := {"minerai": "", "teneur": 0.0}
	for gis in m.get("gisements", []):
		if rng.randf() < float(gis.get("chance", 0.0)):
			var t: Array = gis.get("teneur", [0.1, 0.5])
			# la plupart des veines sont pauvres, quelques-unes riches
			var r := pow(rng.randf(), float(Donnees.minage.get("courbe_teneur", 1.0)))
			g = {"minerai": gis["minerai"], "teneur": lerpf(float(t[0]), float(t[1]), r)}
			break
	o.gisement = g
	apparence(o)


## Veine visible (stérile, pauvre, riche) et étape d'épuisement (une image par étape).
static func apparence(o: Node) -> void:
	var nom := "sterile"
	if o.gisement.get("minerai", "") != "":
		var riche: bool = float(o.gisement["teneur"]) >= float(Donnees.minage.get("teneur_riche", 0.4))
		nom = "%s_%s" % [o.gisement["minerai"], "riche" if riche else "pauvre"]
	var sp: AnimatedSprite2D = o.sprite
	if not sp.sprite_frames.has_animation(nom):
		nom = "sterile" if sp.sprite_frames.has_animation("sterile") else sp.animation
	sp.animation = nom
	sp.stop()
	var n := sp.sprite_frames.get_frame_count(nom)
	var coups := int(o.def.get("epuisement", {}).get("apres_usages", 1))
	sp.frame = clampi(o.usages * n / max(1, coups), 0, n - 1)


## Meilleur outil de minage en stock (le premier de la liste), ou {} à mains nues.
static func outil() -> Dictionary:
	for ou in Donnees.minage.get("outils", []):
		if Etat.quantite(ou["ressource"]) > 0:
			return ou
	return {}


static func verifier(_o: Node) -> Dictionary:
	if outil().is_empty():
		return {"ok": false, "raison": Donnees.minage.get("message_sans_outil", "Il faut un outil.")}
	return {"ok": true, "raison": ""}


## Durée d'un coup : un outil médiocre frappe plus longtemps pour le même effet.
static func facteur_duree() -> float:
	var ou := outil()
	return float(ou.get("duree", 1.0)) if not ou.is_empty() else 1.0


## Un coup porté : pierre, puis minerai selon la teneur et l'outil. Les fractions s'accumulent
## dans la roche (« reste ») pour qu'aucun calcul ne dépende du hasard.
static func coup(o: Node) -> Dictionary:
	var m: Dictionary = o.def["minage"]
	var ou := outil()
	var gain := {}
	_cumuler(o, gain, "pierre", float(m.get("pierre_par_coup", 1)) * float(ou.get("rendement_pierre", 0.5)))
	var mid: String = o.gisement.get("minerai", "")
	if mid != "":
		var teneur := float(o.gisement["teneur"])
		var mi: Dictionary = Donnees.minage.get("minerais", {}).get(mid, {})
		var brut := float(m.get("minerai_par_coup", 1)) * teneur
		if teneur >= float(ou.get("teneur_min", 1.0)):
			_cumuler(o, gain, mi.get("ressource", mid), brut * float(ou.get("rendement_minerai", 0.5)))
		else:
			var pr := _procede(mi, teneur)
			if not pr.is_empty():
				_cumuler(o, gain, pr["produit"], brut * float(pr.get("rendement", 1.0)) * float(pr.get("gravats_par_minerai", 1)))
				Etat.signaler("gravats_obtenus")
			else:
				# veine perdue : on le dit une fois par roche, mais l'idée peut naître à chaque coup
				if not o.minage_reste.get("_perte_dite", false):
					o.minage_reste["_perte_dite"] = true
					Etat.dire(mi.get("message_perdu", "Le minerai est trop pauvre pour cet outil."))
				Etat.signaler("minerai_perdu")
				Etat.signaler("perdu_" + mid)
	if not gain.is_empty():
		Etat.ajouter(gain)
		Etat.dire("+ " + Donnees.texte_cout(gain))
		var res_minerai: String = Donnees.minage.get("minerais", {}).get(mid, {}).get("ressource", "")
		for k in int(gain.get(res_minerai, 0)):
			Etat.signaler("minerai_extrait")
			Etat.signaler("extrait_" + mid)
	return gain


static func _cumuler(o: Node, gain: Dictionary, res: String, qte: float) -> void:
	var total := float(o.minage_reste.get(res, 0.0)) + qte
	var entier := int(floor(total + 0.0001))
	o.minage_reste[res] = total - entier
	if entier > 0:
		gain[res] = int(gain.get(res, 0)) + entier


## Premier procédé connu capable de récupérer ce minerai à cette teneur.
static func _procede(mi: Dictionary, teneur: float) -> Dictionary:
	for pr in mi.get("procedes", []):
		if teneur >= float(pr.get("teneur_min", 0.0)) and Technologies.etat(pr["technologie"]) in pr.get("etats", ["maitrisee"]):
			return pr
	return {}
