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


## L'arme prête qui peut entamer cette bête : celle que le meneur tient en main ; pour un
## villageois, la plus forte des armes de la barre. "" si aucune.
static func arme(def: Dictionary, meneur := true) -> String:
	if meneur:
		return Etat.en_main() if arme_suffit(Etat.en_main(), def) else ""
	var res := ""
	for e in Etat.emplacements():
		var id := str(Etat.equipement.get(e, ""))
		if arme_suffit(id, def) and (res == "" or int(_arme(id)["degats"]) > int(_arme(res)["degats"])):
			res = id
	return res


## Ce que l'arme en main ajoute à la distance d'où l'on frappe (arc, propulseur, lance jetée).
static func portee_arme(def: Dictionary) -> float:
	var id := arme(def)
	return float(_arme(id).get("portee_px", 0)) if id != "" else 0.0


static func chasseurs_requis(def: Dictionary) -> int:
	return int(taille(def).get("chasseurs", 1))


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
		for id in Etat.equipement.values():
			if arme_suffit(str(id), o.def):
				return Etat.outil_pas_en_main("barre")
		for id in Etat.inventaire:
			if arme_suffit(str(id), o.def):
				return Etat.outil_pas_en_main("sac")
		return {"ok": false, "raison": str(t.get("message_arme", "Il manque une arme."))}
	var n := chasseurs_requis(o.def)
	if n > 1:
		if not meneur:
			return {"ok": false, "raison": ""}
		if chasseurs(o).size() < n:
			return {"ok": false, "manque_chasseurs": true,
				"raison": str(Donnees.chasse.get("message_seul", "Il faut être %d.")) % n}
	return {"ok": true, "raison": ""}


## Le meneur appelle les siens autour d'une grosse bête : ils accourent s'ils sont assez nombreux.
## Renvoie le message à dire.
static func appeler(o: Node) -> String:
	var n := chasseurs_requis(o.def)
	var ap: Dictionary = Donnees.chasse.get("appel", {})
	# un joueur invité (« distant ») vient de lui-même : il ne compte que s'il est déjà sur place
	var pres := chasseurs(o)
	var venus := _adultes(o, float(ap.get("rayon_px", 1400))).filter(func(h): return not h.distant or h in pres)
	if venus.size() < n:
		return str(Donnees.chasse.get("message_seul", "Il faut être %d.")) % n
	for h in venus.filter(func(h): return not h.distant):
		h.accourir(float(ap.get("duree_s", 90)))
	return str(Donnees.chasse.get("message_appel", "Il faut être %d.")) % n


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
