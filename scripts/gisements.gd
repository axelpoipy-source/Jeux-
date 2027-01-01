class_name Gisements
extends RefCounted
## Les gisements sous la terre (Axel, 1/1/2027), réglés dans data/gisements.json : ce que deviennent les filons de la
## carte dans les mondes récents. Des morceaux remontés se ramassent à la main ; au cœur, on creuse au pic une fosse à
## ciel ouvert (bloc « fosse » de l'objet), ou en montagne une galerie où l'on entre (bloc « galerie »).

const M := 16.0                   # unités du monde par mètre


static func conf() -> Dictionary:
	return Donnees.gisements


static func texte(cle: String) -> String:
	return str(conf()["messages"].get(cle, ""))


static func est(def: Dictionary) -> bool:
	return def.has("fosse") or def.has("galerie")


## Rayon de terrain que prend un gisement : rien ne se bâtit ni ne se sème au-dessus.
static func emprise(def: Dictionary) -> float:
	return float(conf()["fosse"]["rayon_m"][1]) * M + 8.0 if def.has("fosse") else 30.0


## Le gisement connu qui tient la terre de ce rectangle, ou null.
static func sous(carte: Node, r: Rect2) -> Node:
	var c := r.get_center()
	for o in carte.autour(c, r.size.length() / 2.0 + 130.0):
		if est(o.def) and o.visible and o.position.distance_to(o.position.clamp(r.position, r.end)) < emprise(o.def):
			return o
	return null


## Un gisement encore inconnu sur lequel on a bâti le reste : la maison est dessus.
static func couvert(carte: Node, o: Node) -> bool:
	return carte.places.any(func(b): return is_instance_valid(b) and b != o and (b.def.has("camp") or b.rayon_solide > 0.0) \
		and b.position.distance_to(o.position) < emprise(o.def) * 0.8)


## Chaque coup de pic dans une mine : la fosse s'élargit, et ce qui poussait là s'en va avec la terre.
static func creuse(o: Node) -> void:
	var carte: Node = o.carte
	if o.def.has("fosse"):
		if etape(o.def, o.usages) != etape(o.def, o.usages - 1) or o.usages == 1:
			var r := rayon_m(avance(o.def, o.usages)) * M
			for q in carte.autour(o.position, r + 6.0):
				if q != o and q.visible and q.cle != "" and not q.def.has("comportement") and not q.def.has("aquatique") and not q.def.has("passage") \
						and not est(q.def) and str(q.def.get("action", "")) != "ramasser" and q.position.distance_to(o.position) < r:
					carte.retirer_objet(q)
		if o.epuise:
			Etat.dire(texte("fosse_finie"))
	carte.noter_etat(o)


## Où en est une fosse, de 0 (rien) à 1 (finie).
static func avance(def: Dictionary, usages: int) -> float:
	return clampf(float(usages) / float(def["epuisement"]["apres_usages"]), 0.0, 1.0)


## Le sol ne se refait pas à chaque coup : « etapes » fois en tout. 0 : pas encore creusé.
static func etape(def: Dictionary, usages: int) -> int:
	return ceili(avance(def, usages) * float(conf()["fosse"]["etapes"]))


## Ce que montre la 3D d'une galerie : fermée, entamée, ouverte.
static func modele(def: Dictionary, usages: int) -> String:
	var n := int(Donnees.objets[def["id"]]["ouvert"]["apres_usages"])
	return str(def["id"]) + ("_e2" if usages >= n else "_e1" if usages * 3 >= n else "")


static func rayon_m(part: float) -> float:
	var r: Array = conf()["fosse"]["rayon_m"]
	return lerpf(float(r[0]), float(r[1]), pow(part, 0.62))


static func fond_m(part: float) -> float:
	var p: Array = conf()["fosse"]["profondeur_m"]
	return lerpf(float(p[0]), float(p[1]), part)


## De combien de mètres le sol descend à d (en mètres) du cœur d'une fosse creusée à « part », et s'il est nu :
## [profondeur, nudité de 0 à 1, part de marche taillée à la verticale]. bord : le bruit qui déforme son contour, de -1 à 1 ; graine : le côté de la pente.
static func creux(part: float, d: Vector2, bord: float, graine: int) -> Vector3:
	var c: Dictionary = conf()["fosse"]
	var r := rayon_m(part)
	if part <= 0.0:                          # pas encore creusé : une terre tachée
		return Vector3(0.0, 0.8 * (1.0 - smoothstep(0.5, 1.7, d.length() + bord * 0.5)), 0.0)
	var q := d.length() + bord * 0.55 * sqrt(part)
	if q > r + 1.9:
		return Vector3.ZERO
	var nu := 1.0 - smoothstep(r + 0.3, r + 1.7, q)
	if q >= r:
		# la terre rejetée : un bourrelet autour du trou
		return Vector3(-float(c["rebord_m"]) * part * sin(PI * clampf((q - r) / 1.6, 0.0, 1.0)), nu, 0.0)
	var fond := fond_m(part)
	var n := maxi(1, roundi(float(c["gradins"]) * clampf(part * 1.4, 0.34, 1.0)))
	# des gradins : un replat, puis une marche raide
	var u := (1.0 - q / r) * (n + 0.55)
	var marche := floorf(u)
	var h := fond * clampf((marche + smoothstep(0.0, 0.36, u - marche)) / n, 0.0, 1.0)
	var paroi := (1.0 - smoothstep(0.34, 0.5, u - marche)) if marche < n else 0.0
	# la pente par où l'on descend
	var vers := Vector2.from_angle(float(absi(graine) % 628) / 100.0)
	var le_long := d.dot(vers)
	if le_long > 0.0:
		var large := float(c["rampe_m"])
		var part_pente := 1.0 - smoothstep(large * 0.7, large * 1.5, absf(d.cross(vers)))
		h = lerpf(h, fond * clampf((1.0 - q / r) * 1.25, 0.0, 1.0), part_pente)
		paroi *= 1.0 - part_pente
	return Vector3(h, nu, paroi)


# ------------------------------------------------------------------ en montagne
## Le filon du bout de la galerie est vidé (o, sous terre) : le tronçon suivant s'ouvre derrière lui.
static func front_vide(o: Node) -> void:
	if Etat.invite or not o.cle.ends_with(":front"):
		return
	var carte: Node = o.carte
	var rang: int = carte.gen.rang_grotte(o.position)
	if rang < 0 or not carte.gen.grottes[rang].has("mine"):
		return
	var g: Dictionary = carte.gen.grottes[rang]
	if int(o.cle.split(":")[-2]) != int(g["creuse"]) - 1:
		return
	if int(g["creuse"]) >= GenerateurMine.troncons(str(g["mine"])):
		Etat.dire(texte("fini"))
		var e: Dictionary = carte.etats.get(g["cle"], {"usages": 9999, "repousse": 0.0, "restes": 0, "vie": -1.0}).duplicate()
		e["epuise"] = true                       # la mine reste ouverte, mais on ne la conseille plus (scripts/reperes.gd)
		carte.etats[g["cle"]] = e
		return
	g["creuse"] = int(g["creuse"]) + 1
	Etat.dire(texte("avance"))
	# quand le geste est fini : on ne refait pas le sol sous les pieds de celui qui frappe
	carte.refaire_la_galerie.call_deferred(rang)
