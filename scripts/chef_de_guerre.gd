class_name ChefDeGuerre
extends RefCounted
## Le chef de guerre de la cité et son étendard (Axel, 26/12, idée 2). Il se révèle avec les premiers soldats, suit
## l'armée en campagne, et ne meurt jamais : tombé, il se soigne quelques jours. Ce qu'il fait dans la bataille est
## dans scripts/combat.gd ; réglages : data/combat.json « chef ».
## Diplomatie « chef » : {"n" (qui, parmi les noms), "victoires", "soin" (le jour où il guérit, ou -1)}.

var diplo: Node


func _init(d: Node) -> void:
	diplo = d


static func conf() -> Dictionary:
	return Donnees.combat["chef"]


static func mot(id: String) -> String:
	return str(conf()["textes"][id])


func etat() -> Dictionary:
	return diplo.etat().get("chef", {})


## Au fil des jours : il se révèle, il guérit.
func compter() -> void:
	var e := etat()
	if e.is_empty():
		if diplo.soldats() >= int(conf()["soldats_min"]) and not Etat.creatif:
			diplo.etat()["chef"] = {"n": 0, "victoires": 0, "soin": -1.0}
			diplo.cite.prevenir(Donnees.phrase(mot("nomme"), nom()))
			diplo.change.emit()
	elif float(e["soin"]) >= 0.0 and diplo.jour() >= float(e["soin"]):
		e["soin"] = -1.0
		diplo.cite.prevenir(Donnees.phrase(mot("gueri"), nom()))
		diplo.change.emit()


func _tire(quoi: String) -> int:
	return absi(hash([Etat.graine, "chef", quoi, int(etat().get("n", 0))]))


func nom() -> String:
	var noms: Array = Donnees.population["noms"]
	return str(noms[_tire("nom") % noms.size()])


## Son caractère : une ligne de « traits ».
func caractere() -> Dictionary:
	return conf()["traits"][_tire("trait") % conf()["traits"].size()]


func rang() -> Dictionary:
	var res := {}
	for r in conf()["rangs"]:
		if int(etat().get("victoires", 0)) >= int(r["min"]):
			res = r
	return res


## Debout et prêt à se battre, où qu'il soit.
func valide() -> bool:
	return not etat().is_empty() and float(etat()["soin"]) < 0.0


func parti() -> bool:
	return diplo.campagne().get("chef", false)


func au_camp() -> bool:
	return valide() and not parti()


## L'étendard passe à quelqu'un d'autre, qui n'a encore rien gagné. Un invité le demande à l'hôte.
func remplacer() -> bool:
	if etat().is_empty() or parti():
		return false
	if Etat.invite:
		Etat.pour_hote.emit("armee", [0, "gerer", "chef"], false)
		return true
	diplo.etat()["chef"] = {"n": int(etat()["n"]) + 1, "victoires": 0, "soin": -1.0}
	diplo.change.emit()
	return true


## Il part avec cette armée ; une escarmouche se fait sans lui.
func partir(x: Dictionary) -> void:
	if au_camp() and not Theatre.petite(x):
		x["chef"] = true


## Ce que sa présence ajoute quand on ne livre pas la bataille soi-même (diplomatie.gd, rapport).
func renfort(x: Dictionary) -> float:
	return 1.0 + (float(conf()["renfort"]) if x.get("chef", false) or x.is_empty() and au_camp() else 0.0)


# ------------------------------------------------------------------ dans la bataille
## La meilleure de ces pièces que la cité sache faire.
static func _mieux(place: String, sauf := "") -> String:
	var res := ""
	for id in Armee.pieces_de(place):
		if id != sauf and Armee.recette_connue(id) and (res == "" or Armee.force_piece(id) > Armee.force_piece(res)):
			res = id
	return res


func habits() -> Dictionary:
	var arme := _mieux("arme", "arc")
	return {"blason": 0, "etendard": 0, "outil": arme if arme != "" else "lance", "bouclier": true, "casque": _mieux("tete"), "cuirasse": _mieux("corps")}


func entrer(combat: Combat, p: Vector2, moral: float) -> void:
	var c := caractere()
	combat.entrer_le_chef(0, {"f": maxf(1.0, diplo.arme()), "b": true, "h": habits()}, combat.sol.pres(p, 0), moral + 10.0,
		{"nom": nom(), "aura": float(c.get("aura", 1.0)) * float(rang().get("aura", 1.0)), "cri": float(c.get("cri", 1.0)), "embuscade": float(c.get("embuscade", 1.0)), "vie": float(c.get("vie", 1.0))})


## Le leur, s'ils sont assez pour en suivre un.
static func entrer_eux(combat: Combat, v: Dictionary, n: int, p: Vector2, moral: float, groupe: String) -> void:
	if n < int(conf()["eux_min"]):
		return
	var f := float(v.get("arme", 1.0)) * float(conf()["eux_force"])
	var metal: bool = f > 1.0
	combat.entrer_le_chef(1, {"f": f, "b": true, "h": {"blason": int(v.get("blason", 1)), "etendard": int(v.get("blason", 1)), "outil": "epee_bronze" if metal else "lance",
		"bouclier": true, "casque": "casque_bronze" if metal else ""}}, combat.sol.pres(p, 1), minf(100.0, moral + 10.0), {}, groupe)


## La bataille est finie : ses victoires comptent, ses blessures aussi.
func apres(gagne: bool, tombe: bool) -> void:
	var e := etat()
	if e.is_empty():
		return
	if gagne:
		e["victoires"] = int(e["victoires"]) + 1
	if tombe:
		e["soin"] = diplo.jour() + float(conf()["soin_jours"]) * float(caractere().get("soin", 1.0))
