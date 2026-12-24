extends RefCounted
## La cité à plusieurs : l'hôte seul la compte (scripts/cite.gd) ; chaque invité en reçoit l'état et la
## dessine chez lui, avec ses propres passants. Les parcelles sont nombreuses : après l'arrivée, qui les
## donne toutes, seules celles qui ont changé repartent. Tout ce qui est rangé dans Etat.cite voyage donc
## sans rien ajouter ici.

const A_PART := ["lots", "quartiers"]


## Hôte : ce qui a changé depuis le dernier envoi ; rien tant que la cité n'est pas née. vus garde l'empreinte de
## ce qui est déjà parti.
static func paquet(cite: Node2D, vus: Dictionary) -> Dictionary:
	if cite == null or not cite.existe():
		return {}
	var etat := {}
	for cle in Etat.cite:
		if not cle in A_PART:
			etat[cle] = Etat.cite[cle]
	var m := {"etat": etat, "manque": cite.manque, "lots": [], "partis": []}
	var ici := {}
	for l in cite.lots():
		var k := int(l["k"])
		ici[k] = true
		if vus.get(k) != l.hash():
			vus[k] = l.hash()
			m["lots"].append(l)
	for k in vus.keys():
		if k is int and not ici.has(k):
			vus.erase(k)
			m["partis"].append(k)
	var q: Array = Etat.cite["quartiers"]
	if vus.get("quartiers") != q.hash():
		vus["quartiers"] = q.hash()
		m["quartiers"] = q
	return m


## Invité : la cité telle que l'hôte la voit ; seul ce qui a changé est redessiné.
static func recevoir(cite: Node2D, m: Dictionary) -> void:
	if cite == null or not (m.get("etat") is Dictionary and m.get("lots") is Array and m.get("partis") is Array):
		return
	var nait: bool = not cite.existe()
	var c: Dictionary = m["etat"].duplicate(true)
	c["lots"] = Etat.cite.get("lots", [])
	c["quartiers"] = m["quartiers"].duplicate(true) if m.get("quartiers") is Array else Etat.cite.get("quartiers", [])
	Etat.cite = c
	cite.manque = m.get("manque", {})
	if cite.get("perils") != null:
		cite.perils._effets.clear()
	cite.montrer_lots(m["lots"], m["partis"])
	if cite.get("diplomatie") != null:
		cite.diplomatie.change.emit()
	if nait and cite.partie.hud:
		cite.partie.hud.celebrer(cite.conf()["fondation"]["celebration"])
