class_name Minage
extends RefCounted
## Minage générique : tout objet dont la définition porte un bloc « minage » (data/objets/) se casse
## à coups d'outil. Chaque roche tire de la graine du monde son gisement (minerai et teneur, ou
## stérile). Le rendement dépend du meilleur outil équipé (data/minage.json) : un outil de base
## détache peu de pierre et ne sépare que les veines riches ; une veine trop pauvre part avec les
## gravats, sauf si un procédé connu (broyage, lavage…) la récupère sous forme de gravats à traiter.
## Aucune roche, aucun outil ni aucun minerai n'est écrit ici : tout vient du JSON.


## Tire le gisement de la roche (reproductible). Un gisement « chance » + « teneur » est propre à
## l'objet ; sinon la roche prend le filon qui passe sous elle (géologie du monde, voir teneur_a).
static func preparer(o: Node) -> void:
	var m: Dictionary = o.def["minage"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, o.index, o.def["id"], "minage"])
	var g := {"minerai": "", "teneur": 0.0}
	var x: float = o.position.x
	var seuil := float(Donnees.minage.get("geologie", {}).get("teneur_min_presente", 0.04))
	for gis in m.get("gisements", []):
		if int(gis.get("jusqu_a_version", 1 << 30)) < Etat.version_monde:
			continue      # dans les mondes récents, ce minerai-là est sous la terre (data/gisements.json)
		var t := 0.0
		if gis.has("chance"):
			if rng.randf() >= float(gis["chance"]):
				continue
			var plage: Array = gis.get("teneur", [0.1, 0.5])
			t = lerpf(float(plage[0]), float(plage[1]), rng.randf())
		else:
			t = teneur_a(gis["minerai"], x) * float(gis.get("facteur", 1.0))
		# une trace trop maigre pour donner quoi que ce soit ne se montre pas (« teneur_min_presente »)
		var seuil_m := float(Donnees.minage.get("minerais", {}).get(gis["minerai"], {}).get("teneur_min_presente", seuil))
		if t >= seuil_m and t > float(g["teneur"]):
			g = {"minerai": gis["minerai"], "teneur": t, "apparait_si": gis.get("apparait_si", {})}
	o.gisement = g
	apparence(o)


## Teneur d'un minerai à l'abscisse x : filons tirés segment par segment depuis la graine, plus
## nombreux dans les provinces riches en ce minerai. Valable pour un monde de toute longueur.
static func teneur_a(mid: String, x: float) -> float:
	var geo: Dictionary = Donnees.minage.get("geologie", {})
	var conf: Dictionary = geo.get("minerais", {}).get(mid, {})
	if conf.is_empty():
		return 0.0
	var k := int(floor(x / 480.0))
	var meilleure := 0.0
	for s in range(k - 1, k + 2):
		for f in filons(mid, s):
			var d: float = abs(x - float(f["x"])) / float(f["demi_largeur"])
			if d < 1.0:
				meilleure = maxf(meilleure, float(f["teneur"]) * (1.0 - d * d))
	return meilleure


## Filons d'un minerai dont le centre tombe dans le segment s.
static func filons(mid: String, s: int) -> Array:
	var geo: Dictionary = Donnees.minage.get("geologie", {})
	var conf: Dictionary = geo.get("minerais", {}).get(mid, {})
	var taille := int(geo.get("province_segments", 6))
	var rp := RandomNumberGenerator.new()
	rp.seed = hash([Etat.graine, mid, "province", int(floor(float(s) / taille))])
	var pf: Array = conf.get("province_facteur", [1.0, 1.0])
	# la plupart des provinces sont moyennes ou pauvres, quelques-unes très riches
	var richesse := lerpf(float(pf[0]), float(pf[1]), pow(rp.randf(), 2.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, mid, "filons", s])
	var attendu := float(conf.get("filons_par_segment", 0.0)) * richesse
	var res := []
	# tirage de Poisson simplifié : un filon par fraction entière, plus un tirage pour le reste
	var n := int(floor(attendu)) + (1 if rng.randf() < attendu - floor(attendu) else 0)
	var dl: Array = conf.get("demi_largeur_px", [60, 120])
	var tm: Array = conf.get("teneur_max", [0.2, 0.8])
	for i in n:
		res.append({
			"x": s * 480.0 + rng.randf() * 480.0,
			"demi_largeur": rng.randf_range(float(dl[0]), float(dl[1])),
			"teneur": lerpf(float(tm[0]), float(tm[1]), pow(rng.randf(), float(conf.get("courbe", 1.0)))),
		})
	return res


## Veine visible (stérile, pauvre, riche) et étape d'épuisement (une image par étape).
static func apparence(o: Node) -> void:
	var nom := "sterile"
	if minerai(o) != "":
		var riche: bool = float(o.gisement["teneur"]) >= float(Donnees.minage.get("teneur_riche", 0.4))
		nom = "%s_%s" % [o.gisement["minerai"], "riche" if riche else "pauvre"]
	var sp: AnimatedSprite2D = o.sprite
	if not sp.sprite_frames.has_animation(nom):
		nom = "sterile" if sp.sprite_frames.has_animation("sterile") else sp.animation
	sp.animation = nom
	sp.stop()
	var n := sp.sprite_frames.get_frame_count(nom)
	var coups := int(o.def.get("epuisement", o.def.get("ouvert", {})).get("apres_usages", 1))
	if o.def.has("ouvert"):                # la galerie : sa dernière image est la mine percée
		sp.frame = n - 1 if o.usages >= coups else mini(n - 2, ceili(float(o.usages * (n - 2)) / coups))
		return
	sp.frame = clampi(maxi(o.usages * n / max(1, coups), int(o.usages > 0 and o.def.has("fosse"))), 0, n - 1)


## Minerai que l'on voit et que l'on extrait : un gisement « apparait_si » reste caché (la roche
## paraît stérile) tant que la technologie demandée n'a pas l'état voulu.
static func minerai(o: Node) -> String:
	var cond: Dictionary = o.gisement.get("apparait_si", {})
	if not cond.is_empty() and not (Technologies.etat(cond["technologie"]) in cond.get("etats", ["maitrisee"])):
		return ""
	return o.gisement.get("minerai", "")


## Nom de la veine que l'on voit sur cette roche (« nom_visible » du minerai), "" s'il n'y en a pas.
static func nom_visible(o: Node) -> String:
	return str(Donnees.minage.get("minerais", {}).get(minerai(o), {}).get("nom_visible", "")) if "gisement" in o else ""


## Outils qui servent sur cet objet : ceux de son bloc « minage.outils » (la batée pour laver les
## graviers d'un torrent), sinon les outils de mineur de data/minage.json.
static func outils_de(def: Dictionary = {}) -> Array:
	var l: Array = def.get("minage", {}).get("outils", Donnees.minage.get("outils", []))
	# creuser la terre demande un pic : un galet ne fait que casser la roche qui affleure
	return l.filter(func(o): return not o.get("en_surface", false)) if def.get("minage", {}).get("creuse", false) else l


## L'outil de minage tenu EN MAIN (règle d'Axel du 20/12), ou {} : un pic de la barre
## ou resté au fond du sac ne sert pas.
## meneur faux : un villageois qui travaille seul prend aussi un pic de la barre.
static func outil(meneur := true, def: Dictionary = {}) -> Dictionary:
	for ou in outils_de(def):
		if Etat.outil_pret("", str(ou["ressource"]), meneur):
			return ou
	return {}


static func verifier(o: Node, meneur := true) -> Dictionary:
	if outil(meneur, o.def).is_empty():
		var ou_est := ""
		for ou in outils_de(o.def):
			var ici := Etat.ou_est_outil("", str(ou["ressource"]))
			if ici == "barre" or (ici == "sac" and ou_est == ""):
				ou_est = ici
		if ou_est != "":
			return Etat.outil_pas_en_main(ou_est)
		return {"ok": false, "raison": o.def["minage"].get("message_sans_outil",
			Donnees.minage.get("message_sans_outil", Langue.t("Il faut un outil.")))}
	return {"ok": true, "raison": ""}


## L'outil qui porte le coup : celui en main ; pour un villageois qui mine seul, un pic de
## la barre.
static func _outil_du_coup(def: Dictionary = {}) -> Dictionary:
	var ou := outil(true, def)
	return ou if not ou.is_empty() else outil(false, def)


## Durée d'un coup : un outil médiocre frappe plus longtemps pour le même effet.
static func facteur_duree(def: Dictionary = {}) -> float:
	var ou := _outil_du_coup(def)
	return float(ou.get("duree", 1.0)) if not ou.is_empty() else 1.0


## Un coup porté : pierre, puis minerai selon la teneur et l'outil. Les fractions s'accumulent
## dans la roche (« reste ») pour qu'aucun calcul ne dépende du hasard.
static func coup(o: Node) -> Dictionary:
	var m: Dictionary = o.def["minage"]
	var ou := _outil_du_coup(o.def)
	var gain := {}
	_cumuler(o, gain, "pierre", float(m.get("pierre_par_coup", 1)) * float(ou.get("rendement_pierre", 0.5)))
	var mid := minerai(o)
	if mid != "":
		var teneur := float(o.gisement["teneur"])
		var mi: Dictionary = Donnees.minage.get("minerais", {}).get(mid, {})
		var brut := float(m.get("minerai_par_coup", 1)) * teneur
		# « tout_outil » : minerai en croûte à la surface, que n'importe quel outil détache
		if mi.get("tout_outil", false) or teneur >= float(ou.get("teneur_min", 1.0)):
			_cumuler(o, gain, mi.get("ressource", mid), brut * float(ou.get("rendement_minerai", 0.5)), m.get("premier_coup_sur", false))
		else:
			var pr := _procede(mi, teneur)
			if not pr.is_empty():
				_cumuler(o, gain, pr["produit"], brut * float(pr.get("rendement", 1.0)) * float(pr.get("gravats_par_minerai", 1)))
				Etat.signaler("gravats_obtenus")
			else:
				# veine perdue : on le dit une fois par roche, mais l'idée peut naître à chaque coup
				if not o.minage_reste.get("_perte_dite", false):
					o.minage_reste["_perte_dite"] = true
					Etat.refuser(mi.get("message_perdu", Langue.t("Le minerai est trop pauvre pour cet outil.")))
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


## d_abord : le tout premier coup en donne au moins un, avancé sur les suivants (« premier_coup_sur » : des graviers qui
## ne rendaient rien, sans un mot, passaient pour vides et l'âge du bronze n'arrivait jamais).
static func _cumuler(o: Node, gain: Dictionary, res: String, qte: float, d_abord := false) -> void:
	if d_abord and qte > 0.0 and qte < 1.0 and not o.minage_reste.has(res):
		o.minage_reste[res] = qte - 1.0
		gain[res] = int(gain.get(res, 0)) + 1
		return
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
