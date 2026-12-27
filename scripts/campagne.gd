class_name Campagne
extends RefCounted
## Mener une guerre chez l'ennemi (Axel, 25/12) : envoyer des éclaireurs, choisir sa marche et ses vivres, prendre
## une ville d'assaut ou l'affamer, puis dire à quelles conditions on fait la paix. Réglages : data/campagne.json.
## Tout tient dans l'envoi de scripts/diplomatie.gd : « allure », « sac » (rations), « allies » (hommes), « surpris »
## et « siege » : {"t" jours, "faim" et "mur" de 0 à 1, "ordre", "attente" s, "sortie" (faim qui la déclenche, ou -1),
## "somme" et "pense" (jours)}. Et chez le voisin : « vu », le jour où nos éclaireurs l'ont compté.

var diplo: Node
var espions: Espions                          # les nôtres chez eux, les leurs chez nous
var theatre: Theatre                          # la même guerre, quand le joueur rejoint son armée

const ENGINS := ["belier", "catapulte", "trebuchet", "bombarde"]      # ce qui ouvre une brèche (data/campagne.json « siege »)


func _init(d: Node) -> void:
	diplo = d
	theatre = Theatre.new(d)
	espions = Espions.new(d)


static func conf() -> Dictionary:
	return Donnees.campagne


static func _parmi(liste: Array, id: String) -> Dictionary:
	for x in liste:
		if x["id"] == id:
			return x
	return liste[0]


static func marche(id: String) -> Dictionary:
	return _parmi(conf()["marches"], id)


func _dire(cle: String, valeurs = null) -> void:
	var m := str(conf()["messages"][cle])
	diplo.cite.prevenir(m if valeurs == null else m % valeurs)


func _de(v: Dictionary, table: Dictionary) -> float:
	return float(table.get(v.get("temperament", ""), 0.0))


# ------------------------------------------------------------------ savoir à qui l'on a affaire
func connu(v: Dictionary) -> bool:
	return Etat.creatif or v["alliance"] or v["vassal"] or v.has("espion") or diplo.jour() - float(v.get("vu", -1.0e6)) < float(conf()["eclaireurs"]["duree_jours"])


## Combien de guerriers ils ont, à ce qu'on en sait : [au moins, au plus].
func estime(v: Dictionary) -> Array:
	var n: int = diplo.guerriers(v)
	if connu(v):
		return [n, n]
	var c: Dictionary = conf()["eclaireurs"]
	var rng: RandomNumberGenerator = diplo._hasard(["estime", str(v["nom"]), int(diplo.jour() / float(c["refait_jours"]))])
	var f: Array = c["flou"]
	return [maxi(1, floori(n * rng.randf_range(f[0], f[1]))), ceili(n * rng.randf_range(f[2], f[3])) + 1]


func dit_guerriers(v: Dictionary) -> String:
	var e := estime(v)
	return str(e[0]) if e[0] == e[1] else str(conf()["textes"]["guerriers_flou"]) % e


## Les éclaireurs sont devant chez eux.
func observer(x: Dictionary, v: Dictionary) -> void:
	var c: Dictionary = conf()["eclaireurs"]
	if diplo._hasard(["eclaireurs", int(x["k"])]).randf() < _de(v, c["pris"]):
		diplo._rapprocher(v, float(c["relation"]))
		_dire("pris", v["nom"])
		return
	v["vu"] = diplo.jour()
	_dire("vus", [v["nom"], diplo.guerriers(v), str(conf()["messages"]["vus_mur"]) if v["mur"] else ""])


## Nos chances avec n soldats, à ce qu'on sait d'eux : [au pire, au mieux].
func chances(v: Dictionary, id: String, n: int, renfort: float) -> Array:
	var vrai: float = diplo.rapport(v, id, n, renfort)
	return [1, 0].map(func(i):
		var r := pow(vrai * float(diplo.guerriers(v)) / float(estime(v)[i]), float(Bataille.conf()["campagne"]["nettete"]))
		return clampf(r / (1.0 + r), 0.03, 0.97))


# ------------------------------------------------------------------ partir
func rations(n: int, jours: int) -> int:
	return n * jours


## Ce que dure l'aller, selon la marche et ce qu'on porte.
func duree(d: float, allure: String, jours: int, par := "route") -> float:
	return d * (1.0 + float(conf()["vivres"]["lenteur"]) * (jours - 1)) * (float(marche(allure)["duree"]) if par == "route" else 1.0)


## Les choix du départ, dans l'envoi. o : {"allure", "jours", "allies"}.
func partir(x: Dictionary, o: Dictionary) -> void:
	var v: Dictionary = diplo.voisin(x["v"])
	var par := str(x.get("par", "route"))
	var jours := clampi(int(o.get("jours", conf()["vivres"]["defaut"])), 1, int(conf()["vivres"]["jours"][-1]))
	x["allure"] = str(marche(str(o.get("allure", "jour")))["id"]) if par == "route" else "jour"
	x["d"] = duree(float(x["d"]), x["allure"], jours, par)
	x["sac"] = float(rations(int(x["n"]), jours))
	if not Etat.creatif:
		x["sac"] = minf(x["sac"], float(Etat.cite["vivres"]))
		Etat.cite["vivres"] = float(Etat.cite["vivres"]) - float(x["sac"])
	if o.get("allies", false):
		x["allies"] = diplo.renforts()
		for cle in diplo.allies():
			diplo._rapprocher(diplo.voisin(cle), float(conf()["allies"]["relation"]))
	var rng: RandomNumberGenerator = diplo._hasard(["marche", int(x["k"])])
	var s: Dictionary = conf()["surprise"]
	var p := float(marche(x["allure"])["surprise"]) * _de(v, s["garde"]) * (1.0 if connu(v) else float(s["sans_eclaireurs"]))
	x["surpris"] = rng.randf() < p
	x["piege"] = not x["surpris"] and par == "route" and not connu(v) and rng.randf() < float(conf()["eclaireurs"]["piege"])


## Une journée de campagne : on mange ce qu'on a emporté ; le sac vide, le moral tombe.
func manger(x: Dictionary, dj: float) -> void:
	if Etat.creatif or not x.has("sac") or int(x["n"]) <= 0:
		return
	var avant := float(x["sac"])
	x["sac"] = maxf(0.0, avant - int(x["n"]) * dj)
	if x["sac"] > 0.0:
		return
	if avant > 0.0 and x.has("siege") and not x.has("fait"):
		_dire("sac_vide", diplo.voisin(x["v"])["nom"])
	diplo.armee._moral(-float(conf()["vivres"]["faim_jour"]) * dj)


## Ce qui reste dans les sacs rentre aux greniers.
func rentrer(x: Dictionary) -> void:
	if x.has("sac") and int(x["n"]) > 0 and not Etat.creatif:
		diplo._engranger(float(x["sac"]))
	x["sac"] = 0.0


# ------------------------------------------------------------------ l'escarmouche
## Ce qu'il reste de faim à un pays dont on a brûlé les champs : il se refait en quelques jours.
func affame(v: Dictionary) -> float:
	var c: Dictionary = conf()["escarmouche"]
	return clampf(float(v.get("affame", 0.0)) * (1.0 - (diplo.jour() - float(v.get("affame_j", 0.0))) / float(c["dure_jours"])), 0.0, float(c["faim_max"]))


## Personne ne la commande : ils brûlent ce qu'ils peuvent et rentrent.
func _brusquer(x: Dictionary, v: Dictionary) -> void:
	var c: Dictionary = conf()["escarmouche"]
	var rng: RandomNumberGenerator = diplo._hasard(["escarmouche", int(x["k"])])
	var bien := float(c["seule"]) * (1.25 if x.get("surpris", false) else 1.0) * (1.0 if connu(v) else 0.8)
	var champs := 0
	for i in int(c["champs_seule"]):
		champs += 1 if rng.randf() < bien else 0
	var tombes := 0
	for i in int(x["n"]):
		tombes += 1 if rng.randf() < _de(v, c["pertes"]) * (0.5 if x.get("surpris", false) else 1.0) else 0
	x["fait"] = true
	diplo.cite.prevenir(apres_l_escarmouche(x, champs, 0, tombes, float(tombes)))
	diplo.change.emit()


## Ce que l'escarmouche leur a coûté, et à nous. Rend ce qu'on en dit.
func apres_l_escarmouche(x: Dictionary, champs: int, toits: int, tombes: int, eux: float) -> String:
	var c: Dictionary = conf()["escarmouche"]
	var v: Dictionary = diplo.voisin(x["v"])
	v["affame"] = minf(float(c["faim_max"]), affame(v) + champs * float(c["faim_champ"]) + toits * float(c["faim_toit"]))
	v["affame_j"] = diplo.jour()
	v["perdus"] = minf(float(v["guerriers_max"]) - 1.0, float(v["perdus"]) + eux + float(v["guerriers_max"]) * champs * float(c["partis"]))
	var blesses: int = diplo._tomber(tombes, x.get("unites", []), false)
	diplo.armee._moral(float(c["moral"]) if champs + toits > 0 else -float(c["moral"]))
	x["n"] = int(x["n"]) - tombes
	var m: Dictionary = conf()["messages"]
	var texte := str(m["brule" if champs + toits > 0 else "brule_rien"]) % ([v["nom"], champs + toits] if champs + toits > 0 else v["nom"])
	return texte + (str(m["pertes"]) % [tombes - blesses, blesses] if tombes > 0 else "")


# ------------------------------------------------------------------ devant la ville
## L'armée est arrivée. Vrai quand la bataille peut commencer ; sinon on attend, on assiège, ou l'on rentre.
func devant(x: Dictionary, dt: float) -> bool:
	if x.has("bat"):
		return true
	var v: Dictionary = diplo.voisin(x["v"])
	if not x.has("siege"):
		if x.get("piege", false):
			x["piege"] = false
			diplo.armee._moral(-float(conf()["eclaireurs"]["piege_moral"]))
			_dire("piege", v["nom"])
		if int(x["n"]) <= 0:
			return true
		var c: Dictionary = conf()["siege"]
		var rng: RandomNumberGenerator = diplo._hasard(["sortie", int(x["k"])])
		var sort := rng.randf() < _de(v, c["sortie"])
		var petite := Theatre.petite(x)
		x["siege"] = {"t": 0.0, "faim": affame(v), "mur": 1.0 if v.get("mur", false) and not x.has("terre") else 0.0, "ordre": "", "attente": float(c["attente_petite_s"] if petite else c["attente_s"]),
			"sortie": diplo._entre(c["sortie_faim"], rng.randf()) if sort else -1.0, "somme": -1.0, "pense": 0.0, "trahi": espions.porte_livree(v)}
		theatre.eveiller(x)
		_dire("surpris" if x.get("surpris", false) else "petite" if petite else "devant_borne" if x.has("terre") else "devant" if v.get("mur", false) else "devant_ouvert", v["nom"])
		diplo.change.emit()
	if x.has("scene") and x["scene"]["joint"]:
		theatre.suivre(x, dt)
		return false
	theatre.eveiller(x)
	var s: Dictionary = x["siege"]
	if s["ordre"] == "":
		s["attente"] = float(s["attente"]) - dt
		if float(s["attente"]) <= 0.0:
			s["ordre"] = "assaut"
	if s["ordre"] == "assaut" and Theatre.petite(x):
		_brusquer(x, v)
		return false
	if s["ordre"] == "assaut":
		return true
	if s["ordre"] == "siege":
		_assieger(x, v, dt / diplo._jour_s())
		return x.get("sortie", false)
	return false


func _assieger(x: Dictionary, v: Dictionary, dj: float) -> void:
	var c: Dictionary = conf()["siege"]
	var s: Dictionary = x["siege"]
	s["t"] = float(s["t"]) + dj
	s["faim"] = minf(1.0, float(s["faim"]) + dj / float(c["tient_jours"].get(v["stade"], 1.0)))
	s["mur"] = maxf(0.0, float(s["mur"]) - dj / _breche_jours(x))
	if float(s["sortie"]) >= 0.0 and float(s["faim"]) >= float(s["sortie"]):
		s["sortie"] = -1.0
		x["sortie"] = true
		_dire("sortie", v["nom"])
		return
	if x.get("scene", {}).get("joint", false) and diplo.troupe.bataille.au_contact():
		return                                         # on ne se rend pas au milieu d'une mêlée
	if float(s["t"]) - float(s["pense"]) >= float(c["pas_jours"]):
		s["pense"] = float(s["t"])
		# la faim venue à bout, plus personne ne tient ; avant, ils y pensent un peu plus chaque fois
		if float(s["faim"]) >= 1.0 or diplo._hasard(["rendre", int(x["k"]), int(float(s["t"]) * 100.0)]).randf() < reddition(x) * float(s["faim"]) * 0.5:
			_se_rendre(x, v)


## Le temps d'ouvrir une brèche avec le meilleur engin qu'on sache faire. Sans le joueur, l'armée emporte sa poudre d'elle-même.
func _breche_jours(x: Dictionary) -> float:
	var c: Dictionary = conf()["siege"]
	var s: Dictionary = x["siege"]
	if not s.has("poudre") and not x.get("scene", {}).get("joint", false):
		s["poudre"] = sait("bombarde")
		if s["poudre"]:
			theatre.fournir("bombarde", {})
	var j := float(c["breche_jours"])
	for engin in ENGINS:
		if sait(engin) or engin == "bombarde" and s.get("poudre", false):
			j = minf(j, float(c[engin]["jours"]))
	return j


## Sait-on construire cet engin, et a-t-on de quoi (la poudre d'une bombarde) ?
func sait(engin: String) -> bool:
	if not diplo._maitrisee(str(conf()["siege"][engin]["technologie"])):
		return false
	var cout: Dictionary = Donnees.combat[engin].get("cout", {})
	return Etat.creatif or cout.keys().all(func(m): return diplo.cite.perils.a_de_quoi(m) >= int(cout[m]))


func belier() -> bool:
	return diplo._maitrisee(str(conf()["siege"]["belier"]["technologie"]))


## Ce que vaut encore un rempart devant les engins que notre armée sait charpenter, de 0 à 1.
func tient_encore() -> float:
	var c: Dictionary = conf()["siege"]
	var u := float(c["tient"])
	for engin in ENGINS:
		if sait(engin):
			u *= float(c[engin]["tient"])
	return u


## Chance qu'ils ouvrent leurs portes si on les somme de se rendre.
func reddition(x: Dictionary) -> float:
	var v: Dictionary = diplo.voisin(x["v"])
	var s: Dictionary = x["siege"]
	var r: Dictionary = conf()["siege"]["reddition"]
	var force := clampf(rapport(x) - 1.0, 0.0, 1.0)
	return clampf((float(r["faim"]) * float(s["faim"]) + float(r["force"]) * force + float(r["breche"]) * (1.0 - float(s["mur"]))) * _de(v, conf()["siege"]["orgueil"]), 0.0, 0.97)


func rapport(x: Dictionary) -> float:
	var v: Dictionary = diplo.voisin(x["v"])
	return (diplo.armee.force(x.get("unites", [])) + float(x.get("allies", 0))) / maxf(1.0, diplo.guerriers(v) * float(v["arme"]) * _faibles(x))


## Ce qu'il reste de leurs guerriers, la faim ôtée.
func _faibles(x: Dictionary) -> float:
	return 1.0 - float(x.get("siege", {}).get("faim", 0.0)) * float(conf()["siege"]["faim_guerriers"])


func _se_rendre(x: Dictionary, v: Dictionary) -> void:
	if x.has("scene") and x["scene"]["joint"]:
		theatre.trancher(x, "rendu")
		return
	x["fait"] = true
	_dire("rendu", v["nom"])
	diplo.armee.apres_bataille(true, false)
	if x.get("chef", false):
		diplo.chef.apres(true, false)
	v["treve"] = diplo.jour() + float(Donnees.diplomatie["campagne"]["treve_jours"])
	diplo.vainqueurs(x)
	diplo.change.emit()


## Le siège qu'on peut mener : {"x", "v"} ou {}.
func siege() -> Dictionary:
	var x: Dictionary = diplo.campagne()
	return x if x.has("siege") and not x.has("bat") and not x.has("fait") else {}


## Pourquoi cet ordre est vain, ou "".
func refus(id: String) -> String:
	var s: Dictionary = siege()["siege"]
	return str(conf()["textes"]["deja_somme"]) if id == "sommer" and float(s["somme"]) >= 0.0 and diplo.jour() - float(s["somme"]) < float(conf()["siege"]["sommer_jours"]) else ""


func ordonner(id: String) -> bool:
	var x := siege()
	if x.is_empty() or not conf()["ordres_siege"].any(func(o): return o["id"] == id) or refus(id) != "":
		return false
	var s: Dictionary = x["siege"]
	var v: Dictionary = diplo.voisin(x["v"])
	var la: bool = x.has("scene") and x["scene"]["joint"]
	match id:
		"sommer":
			s["somme"] = diplo.jour()
			if s["ordre"] == "":                     # le temps qu'ils répondent, on campe
				s["ordre"] = "siege"
			if diplo._hasard(["sommer", int(x["k"]), int(diplo.jour() * 100.0)]).randf() < reddition(x) * float(conf()["siege"]["sommer"]):
				_se_rendre(x, v)
			else:
				_dire("refuse", v["nom"])
		"lever" when la:
			return theatre.lever()
		"assaut" when la:
			var combat: Combat = diplo.troupe.bataille.combat
			return combat != null and combat.ordonner(combat.camp(0).map(func(h): return h["i"]), "charger")
		"lever":
			x["fait"] = true
			diplo.armee._moral(float(conf()["siege"]["lever"]))
			_dire("leve")
		_:
			s["ordre"] = id
	diplo.change.emit()
	return true


## Ce que la campagne change à la bataille qu'on range.
func preparer(b: Dictionary, x: Dictionary, v: Dictionary) -> void:
	b["vu"] = connu(v) or x.has("siege")
	var s: Dictionary = x.get("siege", {})
	if x.get("surpris", false) or x.get("sortie", false) or s.get("trahi", false):
		b["mur"] = -1
	elif not s.is_empty():
		b["rempart"] = float(s["mur"]) * tient_encore()
		if float(s["mur"]) <= 0.05:
			b["mur"] = -1


func hommes(x: Dictionary, n: int) -> int:
	return maxi(1, roundi(n * _faibles(x)))


func decourager(b: Dictionary, x: Dictionary) -> void:
	var moins := float(x.get("siege", {}).get("faim", 0.0)) * float(conf()["siege"]["faim_moral"]) + (float(conf()["surprise"]["moral"]) if x.get("surpris", false) else 0.0)
	for y in b["camps"][1]["corps"]:
		y["moral"] = maxf(float(Bataille.conf()["corps"]["moral_min"]), float(y["moral"]) - moins)


# ------------------------------------------------------------------ la paix
static func terme(id: String) -> Dictionary:
	return _parmi(conf()["paix"]["termes"], id if id != "" else "blanche")


## Qui a le dessus, de 0 à 1.
func avantage(v: Dictionary, cle: String) -> float:
	var a: Dictionary = conf()["paix"]["avantage"]
	var x: Dictionary = diplo.campagne()
	var ici: bool = x.get("v", "") == cle and not x.has("fait")
	var nous: float = diplo.force_au_camp() + (diplo.armee.force(x.get("unites", [])) if ici else 0.0)
	var force := clampf(nous / maxf(1.0, diplo.guerriers(v) * float(v["arme"])) - 0.7, 0.0, 1.0)
	return clampf(float(a["pertes"]) * float(v["perdus"]) / maxf(1.0, float(v["guerriers_max"])) + float(a["force"]) * force
		+ (float(a["faim"]) * float(x["siege"]["faim"]) if ici and x.has("siege") else 0.0), 0.0, 1.0)


func accord(v: Dictionary, cle: String, id: String) -> float:
	var t := terme(id)
	return clampf(float(t["base"]) + float(t["poids"]) * avantage(v, cle) - (_de(v, conf()["paix"]["orgueil"]) if t.get("exigence", false) else 0.0), 0.02, 0.98)


static func avis(p: float) -> Dictionary:
	var res: Dictionary = conf()["paix"]["avis"][0]
	for a in conf()["paix"]["avis"]:
		if p >= float(a["min"]):
			res = a
	return res


## Les rations en jeu dans ces conditions.
static func rations_de(v: Dictionary, t: Dictionary) -> int:
	return roundi(float(v["habitants"]) * float(t.get("offre_par_habitant", t.get("exige_par_habitant", 0.0))))


func refus_de_paix(v: Dictionary, id: String) -> String:
	var t := terme(id)
	if id == "terre" and diplo.terres.de(str(diplo.voisins().find_key(v))).is_empty():
		return str(conf()["textes"]["sans_terre"])
	return str(conf()["textes"]["sans_vivres"]) if t.has("offre_par_habitant") and not Etat.creatif and float(Etat.cite["vivres"]) < rations_de(v, t) else ""


## Le messager leur dit nos conditions.
func negocier(x: Dictionary, v: Dictionary) -> void:
	var t := terme(str(x.get("terme", "")))
	var n := rations_de(v, t)
	if diplo._hasard(["paix", int(x["k"])]).randf() >= accord(v, x["v"], t["id"]):
		diplo._rapprocher(v, float(conf()["paix"]["refus_relation"]))
		diplo._engranger(float(x.get("offre", 0)))        # il rapporte ce qu'ils n'ont pas voulu
		diplo._dire("paix_non", v["nom"])
		return
	match str(t["id"]):
		"treve":
			v["treve"] = diplo.jour() + float(t["treve_jours"])
			_dire("treve", v["nom"])
			_rappeler(x["v"])
			return
		"offrir":
			_dire("offre", v["nom"])
		"reparations":
			_dire("reparations", [v["nom"], diplo._engranger(float(n))])
		"terre":
			diplo.terres.ceder(str(x["v"]))
		"soumission":
			_dire("soumission", v["nom"])
		_:
			diplo._dire("paix_oui", v["nom"])
	diplo._faire_la_paix(v)
	diplo._rapprocher(v, float(t.get("relation", 0.0)))
	if t["id"] == "soumission":
		v["vassal"] = true
		v["relation"] = maxf(float(v["relation"]), -30.0)


## On ne se bat plus : l'armée en route ou en siège fait demi-tour.
func _rappeler(cle: String) -> void:
	var x: Dictionary = diplo.campagne()
	if x.get("v", "") != cle or x.has("fait") or x.has("bat"):
		return
	x["fait"] = true
	x["t"] = maxf(float(x["d"]), float(x["d"]) * 2.0 - float(x["t"]))      # il lui reste le chemin déjà fait
	_dire("rappel")
