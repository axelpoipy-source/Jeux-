class_name Gloire
extends RefCounted
## Ce que rapporte une victoire en plus du butin (Axel, 25/12 : « plus de récompenses » ; 26/12, idée 3) : les armes
## ramassées sur le champ de bataille, une récompense au choix avant le retour de l'armée, son triomphe, et le
## bouclier des vaincus pendu à la caserne. Réglages : data/combat.json « gloire » ; fenêtre : fenetre_victoire.gd.
## Diplomatie : « trophees » [{"v", "b" (blason)}], « armuriers », « triomphe » (jour du dernier). L'armée victorieuse
## porte son butin dans x["pris"] (scripts/diplomatie.gd, butin), avec « armes » et « choix ».

var diplo: Node


func _init(d: Node) -> void:
	diplo = d


static func conf() -> Dictionary:
	return Donnees.combat["gloire"]


static func mot(id: String) -> String:
	return str(conf()["textes"][id])


# ------------------------------------------------------------------ les armes des vaincus
## Ce qu'on ramasse quand n des leurs sont tombés.
static func armes(v: Dictionary, n: float) -> Dictionary:
	var c: Dictionary = conf()["armes"]
	var sorte: Array = c["fer" if v.get("metal", "") == "fer" else "bronze" if float(v.get("arme", 1.0)) > 1.0 else "pierre"]
	var res := {}
	for i in mini(int(c["max"]), floori(n * float(c["part"]))):
		var id := str(sorte[i % sorte.size()])
		res[id] = int(res.get(id, 0)) + 1
	return res


static func dire(a: Dictionary) -> String:
	return ", ".join(a.keys().map(func(id): return "%s × %d" % [Donnees.nom_ressource(id), int(a[id])]))


## Devant la cité, elles vont tout de suite à l'entrepôt. Rend ce qu'on en dit, ou "".
func ramasser(v: Dictionary, n: float) -> String:
	var a := armes(v, n)
	if a.is_empty():
		return ""
	diplo.armee._a_l_entrepot(a)
	return " " + mot("armes") % dire(a) + "."


# ------------------------------------------------------------------ une récompense au choix
static func choix(id: String) -> Dictionary:
	for c in conf()["choix"]:
		if c["id"] == id:
			return c
	return {}


## L'armée victorieuse à qui l'on n'a pas encore dit quoi ramener, ou {}.
func en_attente() -> Dictionary:
	for x in diplo.etat().get("envois", []):
		if x.get("pris", {}).get("choix", "-") == "":
			return x
	return {}


func victoire_sur(cle: String) -> Dictionary:
	for x in diplo.etat().get("envois", []):
		if x["v"] == cle and x.get("pris", {}).has("choix"):
			return x
	return {}


func recrues(v: Dictionary) -> int:
	var c := choix("recrues")
	var place: int = diplo.places_de_soldats() - diplo.soldats()
	return mini(place, clampi(roundi(float(v["habitants"]) / float(c["par_habitants"])), int(c["entre"][0]), int(c["entre"][1])))


## Pourquoi pas celle-là, ou "".
func refus(v: Dictionary, id: String) -> String:
	match id:
		"recrues":
			return mot("plein") if recrues(v) <= 0 else ""
		"artisan":
			return mot("deja") if v.get("armurier", false) else mot("assez") if armuriers() >= int(choix(id)["max"]) else ""
	return "" if not choix(id).is_empty() else "?"


func choisir(cle: String, id: String) -> bool:
	var x := victoire_sur(cle)
	if x.is_empty() or x["pris"]["choix"] != "" or refus(diplo.voisin(cle), id) != "":
		return false
	if Etat.invite:
		Etat.pour_hote.emit("diplomatie", [cle, "butin:" + id, 0], false)
		return true
	x["pris"]["choix"] = id
	if id == "greniers":
		x["pris"]["vivres"] = roundi(float(x["pris"]["vivres"]) * float(choix(id)["vivres"]))
	diplo.change.emit()
	return true


## Les vainqueurs passent la porte : ce qu'on avait choisi entre avec eux.
func rapporter(x: Dictionary) -> void:
	var p: Dictionary = x["pris"]
	var v: Dictionary = diplo.voisin(x["v"])
	if p.get("choix", "-") == "":
		choisir(x["v"], str(conf()["choix"][0]["id"]))
	diplo.armee._a_l_entrepot(p.get("armes", {}))
	match str(p.get("choix", "")):
		"recrues":
			var n := recrues(v)
			if n > 0:
				var avant: int = diplo.soldats()
				Etat.cite["population"] = float(Etat.cite["population"]) + n
				diplo.cite._memo.clear()
				diplo.etat()["soldats"] = float(diplo.etat()["soldats"]) + n
				diplo.cite.fixer("soldat", maxi(0, diplo.soldats() - int(diplo.cite.metiers().get("soldat", 0))))
				diplo.armee.accueillir(avant, diplo.soldats())
				diplo.cite.prevenir(Donnees.phrase(mot("recrues"), [n, v["nom"]]))
		"artisan":
			if refus(v, "artisan") == "":
				v["armurier"] = true
				diplo.etat()["armuriers"] = armuriers() + 1
				diplo.cite.prevenir(Donnees.phrase(mot("artisan"), v["nom"]))
	_triompher(v)


func armuriers() -> int:
	return int(diplo.etat().get("armuriers", 0))


## De combien les armes se font plus vite.
func forge() -> float:
	return 1.0 + armuriers() * float(choix("artisan")["vitesse"])


# ------------------------------------------------------------------ triomphe et trophées
func _triompher(v: Dictionary) -> void:
	var t: Dictionary = conf()["triomphe"]
	var e: Dictionary = diplo.etat()
	if diplo.jour() < float(e.get("triomphe", -9.0)) + float(t["attente_jours"]):
		return
	e["triomphe"] = diplo.jour()
	diplo.armee._moral(float(t["moral"]))
	Etat.etat_tribu = minf(100.0, Etat.etat_tribu + float(t["tribu"]))
	if diplo.partie != null and diplo.partie.hud != null:
		diplo.partie.hud.celebrer(t["celebration"].merged({"texte": Donnees.phrase(mot("triomphe"), v["nom"])}, true))


## Le bouclier des vaincus : un par voisin. Rend vrai s'il est nouveau.
func pendre(cle: String) -> bool:
	var l: Array = diplo.etat().get_or_add("trophees", [])
	if l.any(func(q): return q["v"] == cle):
		return false
	l.append({"v": cle, "b": int(diplo.voisin(cle).get("blason", 1))})
	return true


func trophees() -> Array:
	return diplo.etat().get("trophees", [])


## Ce qu'ils ajoutent au moral d'une armée au repos.
func fierte() -> float:
	var c: Dictionary = conf()["trophee"]
	return minf(float(c["max"]), trophees().size() * float(c["moral"]))
