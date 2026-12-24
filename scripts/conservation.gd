class_name Conservation
extends RefCounted
## La nourriture se dégrade selon ce que c'est et selon l'endroit où elle est rangée (demande d'Axel du
## 24/12). Réglages : data/conservation.json, et « camp.conserve » des bâtiments (data/objets).
##
## Les quantités restent où elles étaient (sac, réserve, ballot). À côté, une « garde » retient l'âge de
## chaque aliment : {id: [[nombre, part de fraîcheur restante], ...]}, le plus vieux d'abord. accorder()
## la remet d'accord avec les quantités : ce qui est entré est frais, ce qui est sorti était le plus vieux.

const PROCHE := 0.03       # deux lots d'une fraîcheur si voisine n'en font qu'un


static func conf() -> Dictionary:
	return Donnees.conservation


## Journées qu'un aliment frais passe dans le sac avant de se gâter ; 0 : ne se gâte pas.
static func jours(id: String) -> float:
	var r: Dictionary = Donnees.ressources.get(id, {})
	if not r.has("aliment"):
		return 0.0
	var t: Dictionary = conf().get("jours", {})
	if t.has(id):
		return float(t[id])
	if not bool(r.get("perissable", true)):
		return float(conf().get("secs", 0.0))
	return float(t.get(Donnees.famille(id), 0.0))


## Vitesse d'usure de id dans un bâtiment qui conserve (son bloc « camp.conserve »).
static func facteur_de(conserve: Dictionary, id: String) -> float:
	return float(conserve.get(id, conserve.get(Donnees.famille(id), conserve.get("tout", 1.0))))


## Vitesse d'usure de id dans un endroit : "sac", "terre" ou "reserve" (le meilleur bâtiment du camp).
static func facteur(lieu: String, id: String) -> float:
	var f := float(conf().get("rangement", {}).get(lieu, 1.0))
	if lieu == "reserve":
		for c in Etat.camp_effets.get("conserve", []):
			f = minf(f, facteur_de(c, id))
	return f


static func accorder(garde: Dictionary, contenu: Dictionary, id: String) -> void:
	var n := int(contenu.get(id, 0))
	if n <= 0 or jours(id) <= 0.0:
		garde.erase(id)
		return
	var ecart := n
	for lot in garde.get(id, []):
		ecart -= int(lot[0])
	if ecart > 0:
		poser(garde, id, [[ecart, 1.0]])
	elif ecart < 0:
		_oter(garde[id], -ecart)


static func _oter(lots: Array, n: int) -> void:
	while n > 0 and not lots.is_empty():
		var k := mini(n, int(lots[0][0]))
		n -= k
		lots[0][0] = int(lots[0][0]) - k
		if int(lots[0][0]) <= 0:
			lots.pop_front()


## Les n plus vieux de id, sans y toucher : de quoi les suivre d'un endroit à l'autre.
static func plus_vieux(garde: Dictionary, id: String, n: int) -> Array:
	var res := []
	for lot in garde.get(id, []):
		if n <= 0:
			break
		var k := mini(n, int(lot[0]))
		res.append([k, float(lot[1])])
		n -= k
	return res


## Range des lots déjà entamés à leur place, du plus vieux au plus frais.
static func poser(garde: Dictionary, id: String, lots: Array) -> void:
	if lots.is_empty() or jours(id) <= 0.0:
		return
	var tous: Array = garde.get(id, []) + lots
	tous.sort_custom(func(a, b): return float(a[1]) < float(b[1]))
	var res := []
	for lot in tous:
		var n := int(lot[0])
		var part := float(lot[1])
		if not res.is_empty() and part - float(res[-1][1]) < PROCHE:
			var d: Array = res[-1]
			d[1] = (float(d[1]) * int(d[0]) + part * n) / (int(d[0]) + n)
			d[0] = int(d[0]) + n
		else:
			res.append([n, part])
	garde[id] = res


## Fait passer dj journées sur tout un contenu. Renvoie ce qui s'est gâté ({id: nombre}), que l'appelant
## retire du contenu : étant le plus vieux, c'est ce que la garde oublie d'abord.
static func vieillir(garde: Dictionary, contenu: Dictionary, lieu: String, dj: float) -> Dictionary:
	var perdu := {}
	for id in garde.keys():
		if not contenu.has(id):
			garde.erase(id)
	for id in contenu:
		var duree := jours(id)
		if duree <= 0.0:
			continue
		accorder(garde, contenu, id)
		if not garde.has(id):
			continue
		var use := dj * facteur(lieu, id) / duree
		for lot in garde[id]:
			lot[1] = maxf(0.0, float(lot[1]) - use)
			if float(lot[1]) <= 0.0:
				perdu[id] = int(perdu.get(id, 0)) + int(lot[0])
	return perdu


## Fraîcheur du plus vieux (celui qu'on mangera d'abord), de 1 à 0 ; -1 : ne se gâte pas.
static func fraicheur(garde: Dictionary, contenu: Dictionary, id: String) -> float:
	accorder(garde, contenu, id)
	var lots: Array = garde.get(id, [])
	return -1.0 if lots.is_empty() else float(lots[0][1])


## Une garde relue d'une sauvegarde ou du réseau.
static func relire(d: Dictionary) -> Dictionary:
	var g := {}
	for id in d:
		g[str(id)] = d[id].map(func(l): return [int(l[0]), float(l[1])])
	return g


# ------------------------------------------------------------------ à l'écran
static func _minutes(j: float) -> int:
	return maxi(1, floori(j * float(Donnees.population["tribu"]["duree_jour_s"]) / 60.0))


## Une durée en toutes lettres : « 2,5 jours », et sous un jour les minutes de jeu, « 4 minutes ».
static func en_clair(j: float) -> String:
	var m: Dictionary = conf()["messages"]
	if j < 1.0:
		var n := _minutes(j)
		return str(m["une_minute"]) if n < 2 else str(m["minutes"]) % n
	# au dixième pour les courtes durées, qui comptent le plus
	var t := str(floori(j)) if j >= 5.0 else ("%.1f" % (floorf(j * 10.0 + 0.01) / 10.0)).trim_suffix(".0").replace(".", ",")
	return str(m["un_jour"] if j < 2.0 else m["jours"]) % t


## Journées qui restent au plus vieux de id dans le "sac" ou la "reserve" ; -1 : ne se gâte pas.
static func reste(lieu: String, id: String) -> float:
	var part := Etat.fraicheur(lieu, id)
	return -1.0 if part < 0.0 or Etat.creatif else part * jours(id) / facteur(lieu, id)


## « Se garde encore 2 jours (12 min). », ou "" pour ce qui ne se gâte pas.
static func phrase(lieu: String, id: String) -> String:
	var j := reste(lieu, id)
	if j < 0.0:
		return ""
	var m: Dictionary = conf()["messages"]
	var mot := en_clair(j)
	# court : on dit aussi combien de temps cela fait vraiment
	if j >= 1.0 and j < 5.0:
		mot = str(m["avec_minutes"]) % [mot, _minutes(j)]
	return str(m["reste"]) % mot


static func teinte(part: float) -> Color:
	for t in conf()["teintes"]:
		if part >= float(t[0]):
			return Donnees.couleur(t[1])
	return Donnees.couleur(conf()["teintes"][-1][1])


## Le temps qui reste, écrit en haut à gauche d'une case (demande d'Axel, 24/12 : un trait ne disait pas
## combien) : « 3 j », puis « 4 min » le dernier jour ; du vert au rouge à mesure.
static func dessiner(c: Control, r: Rect2, lieu: String, id: String) -> void:
	var j := reste(lieu, id)
	if j < 0.0:
		return
	var m: Dictionary = conf()["messages"]
	var mot := str(m["case_jours"]) % floori(j) if j >= 1.0 else str(m["case_minutes"]) % _minutes(j)
	var police := c.get_theme_default_font()
	var corps := 9 if r.size.x >= 28.0 else 7
	var p := r.position + Vector2(2, corps)
	c.draw_string_outline(police, p, mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, 3, Donnees.couleur("nuit_1"))
	c.draw_string(police, p, mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, teinte(Etat.fraicheur(lieu, id)))


## Comment mieux garder un aliment que dans le sac, du meilleur au moins bon : le ranger dans un bâtiment
## ({"objet"}) ou en faire autre chose ({"ressource"} : la sécher, la fumer, la cuire). « savoir » : celui
## qui manque encore, "" si on sait faire ; rien sur un savoir encore caché.
static func conseils(id: String) -> Array:
	var duree := jours(id)
	if duree <= 0.0:
		return []
	var res := []
	for r in Donnees.recettes:
		var o := str(r.get("place_objet", ""))
		var c: Dictionary = Repertoire._camp(o).get("conserve", {})
		var f := facteur_de(c, id)
		if f >= 1.0 or res.any(func(x): return x["objet"] == o):
			continue
		var savoir := "" if Repertoire.recette_ouverte(r) else Repertoire.savoir_manquant(r)
		if savoir == "" or Repertoire._entrevu(savoir):
			res.append({"objet": o, "nom": str(Donnees.objets[o]["nom"]), "jours": duree / f, "savoir": savoir})
	for autre in Donnees.ressources:
		if jours(autre) <= duree or Donnees.famille(autre) == id or Donnees.famille(id) == autre:
			continue
		for f in Repertoire.facons(autre):
			var prend: Dictionary = f["entree"] if f.has("entree") else f.get("recette", {}).get("cout", {})
			if (prend.has(id) or prend.has(Donnees.famille(id))) and (f["savoir"] == "" or Repertoire._entrevu(f["savoir"])):
				res.append({"ressource": autre, "objet": "", "nom": Donnees.nom_ressource(autre), "jours": jours(autre), "savoir": f["savoir"]})
				break
	# ce qu'on sait déjà faire d'abord
	res.sort_custom(func(a, b): return a["jours"] > b["jours"] if (a["savoir"] == "") == (b["savoir"] == "") else a["savoir"] == "")
	return res.slice(0, int(conf()["messages"]["livre"]["mieux_max"]))
