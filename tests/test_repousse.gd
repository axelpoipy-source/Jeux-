extends SceneTree
## Ce qu'on ramasse disparaît et revient ailleurs (demande d'Axel, 23/12) : tout d'un coup, buisson compris ;
## retour au bout de quelques jours, jamais au même endroit, hors de la vue, sur le même sol, à sa saison ;
## jamais sur un terrain dégagé ni près d'un bâtiment ; gardé par la sauvegarde ; dit aux invités.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_repousse.gd

var _ok := true
var _faits := 0
var p: Node
var E: Node
var D: Node
var m: Node
var R: GDScript


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	_ok = _ok and cond
	_faits += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	D = root.get_node("Donnees")
	R = load("res://scripts/repousse.gd")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_repousse.json"
	E.effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	for i in 3:
		await process_frame
	p.nouvelle_partie(3)
	for i in 12:
		await process_frame
	p.hud.fermer_panneau()
	m = p.monde
	root.get_node("Technologies").etats["taille_silex"]["etat"] = "maitrisee"
	_donnees()
	await _recolte()
	await _retour()
	await _libre()
	await _sauvegarde()
	await _invite()
	verifier(_faits >= 50, "toutes les étapes ont été jouées (%d)" % _faits)
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)


func _donnees() -> void:
	var oublies := []
	for id in D.objets:
		var d: Dictionary = m.def_carte(id)
		if d.get("action", "") in ["ramasser", "cueillir"] and d.has("epuisement") and not d["epuisement"].get("disparait", false) \
				and not R.d_un_coup(d) and not (d.get("categorie", "") in ["carcasse"]) and id != "ossements_ours":
			oublies.append(id)
	verifier(oublies.is_empty(), "tout ce qui se ramasse ou se cueille suit la règle %s" % [oublies])
	for id in ["flanc_or", "flanc_argent", "flanc_fer", "flanc_cuivre", "flanc_etain", "flanc_gris", "graviers_etain"]:
		verifier(R.regle(m.def_carte(id)).is_empty(), "%s ne revient jamais ailleurs" % id)
	verifier(not R.regle(m.def_carte("granit_1")).is_empty() and not R.regle(m.def_carte("chene_1")).is_empty(), "rochers et arbres reviennent")


## Un objet né de la graine, d'une de ces catégories ou ids, bon à prendre, à moins de r du personnage.
func _trouver(quoi: Array, r := 700.0) -> Node:
	var bon: Node = null
	for o in m.autour(p.humain.position, r):
		if o.cle != "" and (o.def.get("categorie", "") in quoi or o.def["id"] in quoi) and not o.epuise and o.usages == 0 and o.est_interactif():
			if bon == null or o.position.distance_to(p.humain.position) < bon.position.distance_to(p.humain.position):
				bon = o
	return bon


func _recolte() -> void:
	var id: int = p.humain.membre_id
	var b := _trouver(["baies"])
	var fruit: String = b.def["ressource"].keys()[0]
	var cle: String = b.cle
	E.inventaire.clear()
	b.agir(id)
	verifier(b.is_queued_for_deletion() and m.retires.has(cle), "un buisson à baies disparaît dès la première cueillette")
	verifier(E.quantite(fruit) == 3 and E.quantite("bois") == 1, "il donne tout d'un coup : 3 baies et sa branche")
	var v := _trouver(["buisson"])
	E.inventaire.clear()
	v.agir(id)
	verifier(v.is_queued_for_deletion() and E.quantite("feuilles") == 4, "un buisson sans baies disparaît aussi")
	# hors saison, un buisson à baies n'a que ses branches, et se prend quand même
	var nu := _trouver(["baies"])
	var avant_t: float = E.temps_jeu
	for i in 4:
		if nu.en_saison():
			E.temps_jeu += 12 * 360.0
	nu.maj_saison()
	E.inventaire.clear()
	verifier(nu.sans_fruits() and nu.est_interactif() and nu.verifier()["ok"], "hors saison, un buisson à baies se prend aussi")
	nu.agir(id)
	verifier(nu.is_queued_for_deletion() and E.inventaire == {"bois": 1}, "il donne sa branche et disparaît")
	E.temps_jeu = avant_t
	m.repousse.fiches[nu.cle]["du"] = avant_t + 500.0
	var s := _trouver(["silex_sol", "branches_sol"])
	s.agir(id)
	verifier(s.is_queued_for_deletion(), "un silex ou une branche disparaît")
	# sac presque plein : ce qui ne tient pas reste sur la plante
	var w := _trouver(["buisson"])
	E.inventaire.clear()
	E.au_camp = false
	E.inventaire["pierre"] = int((E.capacite_sac() - 2.5 * E.poids("feuilles")) / E.poids("pierre"))
	while E.place_au_sac("feuilles") >= 4:
		E.inventaire["feuilles"] = int(E.inventaire.get("feuilles", 0)) + 1
	var avant: int = E.quantite("feuilles")
	w.agir(id)
	verifier(not w.is_queued_for_deletion() and w.usages == 1 and E.quantite("feuilles") == avant + 2, "sac presque plein : il reste de quoi revenir")
	E.inventaire.clear()
	# un fruitier garde son tronc
	var f: Node = m.placer_objet("pommier_1", p.humain.position + Vector2(30, 0))
	if f.est_interactif():
		f.agir(id)
		verifier(not f.is_queued_for_deletion() and f.epuise and E.quantite("pomme") == 4, "un pommier reste debout, ses pommes parties d'un coup")
	else:
		print("ok (pommier hors saison)")
	m.retirer_objet(f)
	await process_frame


## Laisse le monde ramener ce qui est dû (le temps de jeu a sauté : seule l'heure compte).
func _attendre(h: String, images := 3000) -> bool:
	for i in images:
		if not m.repousse.fiches.has(h) or not R.attend(m.repousse.fiches[h]):
			return true
		m.repousse.avancer()
		if i % 60 == 0:
			for k in m.repousse._essais:
				m.repousse._essais[k][1] = 0.0
			await process_frame
	return false


func _noeud(cle: String) -> Node:
	for o in m._tous():
		if is_instance_valid(o) and not o.is_queued_for_deletion() and "cle" in o and o.cle == cle:
			return o
	return null


func _abattre(a: Node) -> void:
	for i in 6:
		if not a.epuise:
			a.agir(p.humain.membre_id)
	verifier(a.epuise, "l'arbre est abattu")


func _retour() -> void:
	var id: int = p.humain.membre_id
	var o := _trouver(["buisson"])
	var h: String = o.cle
	var ou: Vector2 = o.position
	var nom: String = o.def["id"]
	E.inventaire.clear()
	o.agir(id)
	for i in 200:
		m.repousse.avancer()
	verifier(R.attend(m.repousse.fiches[h]), "le jour même, rien n'est revenu")
	E.temps_jeu += 3 * 360.0
	verifier(await _attendre(h), "trois jours plus tard, un buisson est revenu")
	var n := _noeud(h + "~1")
	verifier(n != null and n.def["id"] == nom and n.visible, "c'est le même buisson, bien vivant")
	if n == null:
		return
	verifier(n.position.distance_to(ou) >= 56.0 and n.position.distance_to(ou) < 470.0, "ailleurs, mais dans le coin (%d)" % int(n.position.distance_to(ou)))
	verifier(m.biome_a(n.position) == m.biome_a(ou) and m.eau_a(n.position) == 0, "dans le même paysage, au sec")
	verifier(not m.montre(m.gen.boite(nom, n.position)), "hors de l'écran")
	var voisin: Vector2 = n.position
	n.agir(id)
	verifier(n.is_queued_for_deletion() and m.repousse.fiches[h]["n"] == 2, "cueilli encore, il repart")
	E.temps_jeu += 3 * 360.0
	verifier(await _attendre(h), "et revient encore")
	n = _noeud(h + "~2")
	verifier(n != null and n.position.distance_to(voisin) >= 56.0 and n.position.distance_to(ou) < 470.0, "encore ailleurs, sans s'éloigner de son origine")
	# un arbre laisse sa souche, qui pourrit quand le suivant est grand
	var a := _trouver(["arbre"])
	h = a.cle
	ou = a.position
	E.ajouter({"biface": 1})
	E.equiper("biface")
	_abattre(a)
	verifier(m.traces.dessin_a(["souche"], ou) != null and not a.is_queued_for_deletion(), "un arbre abattu laisse sa souche")
	E.temps_jeu += 5 * 360.0
	for i in 200:
		m.repousse.avancer()
	verifier(R.attend(m.repousse.fiches[h]), "cinq jours : trop tôt pour un arbre")
	E.temps_jeu += 10 * 360.0
	var debut: Vector2 = p.humain.position
	if m.repousse._vue(a.def["id"], ou):
		await _attendre(h, 300)
		verifier(R.attend(m.repousse.fiches[h]), "tant qu'on voit la souche, elle reste")
	# le joueur s'éloigne : l'arbre suivant paraît, la souche s'en va
	p.humain.position = ou + Vector2(620, 0)
	m.suivre(p.humain.position, true)
	m._process(0.0)
	verifier(await _attendre(h, 6000), "quinze jours et loin des yeux : un arbre a poussé ailleurs")
	verifier(m.traces.dessin_a(["souche"], ou) == null or m.traces.actives.filter(func(t): return t["id"] == "souche" and not t.has("efface") and absf(t["x"] - ou.x) < 1.0).is_empty(), "la vieille souche a pourri")
	p.humain.position = debut
	m.suivre(debut, true)
	await process_frame


func _libre() -> void:
	# toutes les places tirées, mille fois : jamais sur un terrain dégagé, un bâtiment, un autre objet
	var o: Node = null
	for q in m.autour(p.humain.position, 650.0):
		if q.def.get("categorie", "") == "buisson" and q.cle != "" and q.position.distance_to(p.humain.position) > 450.0:
			o = q
	var f := {"id": o.def["id"], "x": o.position.x, "y": o.position.y, "px": o.position.x, "py": o.position.y, "n": 1, "du": 0.0, "s": false}
	var places := []
	for i in 400:
		var q: Vector2 = m.repousse.place("essai", f, i)
		if q != Vector2.INF:
			places.append(q)
	verifier(places.size() > 40, "il y a de la place (%d sur 400)" % places.size())
	var mal := 0
	for q in places:
		for v in m.autour(q, 8.0):
			if not v.visible:      # hors saison : elle ne gêne pas (repousse.convient)
				continue
			if v.rayon_solide > 0.0 or v.def.has("action") and not v.def.has("comportement") and not v.def.get("a_defaut", false):
				mal += 1
	verifier(mal == 0, "jamais deux objets l'un sur l'autre (%d)" % mal)
	var ici: Vector2 = places[0]
	verifier(m.repousse.convient(f["id"], ici), "la place est bonne")
	var c: Node = m.placer_objet("feu_tribu", ici + Vector2(50, 0))
	verifier(not m.repousse.convient(f["id"], ici), "plus rien n'y revient près d'un feu")
	m.retirer_objet(c)
	await process_frame
	verifier(m.repousse.convient(f["id"], ici), "le feu parti, elle est libre")
	var pres: Node = m._creer("graminees_1", "essai:1", ici)
	m.retirer_objet(pres)
	await process_frame
	verifier(not m.repousse.convient(f["id"], ici), "un terrain dégagé au bâton à fouir reste libre")
	# le petit décor balayé et le cercle vidé marquent le sol sans enlever d'objet
	var nues := places.filter(func(q): return q.distance_to(ici) > 120.0 and m.repousse.convient(f["id"], q))
	verifier(not nues.is_empty(), "une autre place, encore libre")
	m.denuder(nues[0], 40.0)
	verifier(m.degage_a(nues[0]) and not m.repousse.convient(f["id"], nues[0]), "rien ne revient sur un sol mis à nu")
	# un buisson dégagé ne revient pas ; un arbre dont on arrache la souche, si, ailleurs
	var b := _trouver(["buisson"])
	var h: String = b.cle
	m.retirer_objet(b)
	verifier(not m.repousse.fiches.has(h) and m.retires.has(h), "un buisson dégagé est parti pour de bon")
	var a := _trouver(["arbre"])
	h = a.cle
	_abattre(a)
	m.retirer_objet(a)
	verifier(m.repousse.fiches.has(h) and not m.repousse.fiches[h]["s"], "souche arrachée : l'arbre reviendra quand même ailleurs")


func _sauvegarde() -> void:
	var revenus := []
	for h in m.repousse.fiches:
		if not R.attend(m.repousse.fiches[h]):
			revenus.append(h)
	var fiches: Dictionary = m.repousse.fiches.duplicate(true)
	# un buisson vidé avant cette règle : resté dépouillé sur place, dans une vieille partie
	var vieux := _trouver(["buisson"])
	var cle: String = vieux.cle
	m.etats[cle] = {"usages": 2, "epuise": true, "repousse": 100.0, "restes": 0, "vie": -1.0}
	vieux.epuise = true
	vieux.repousse_restante = 100.0
	var c = JSON.parse_string(JSON.stringify(p._instantane()))
	await p.charger(c)
	for i in 10:
		await process_frame
	m = p.monde
	var pareil := true
	for h in fiches:
		var g: Dictionary = m.repousse.fiches.get(h, {})
		pareil = pareil and not g.is_empty() and int(g["n"]) == int(fiches[h]["n"]) and int(g["px"]) == int(fiches[h]["px"]) and is_equal_approx(float(g["du"]), float(fiches[h]["du"]))
	verifier(pareil and not revenus.is_empty(), "la sauvegarde garde ce qui est parti et ce qui est revenu (%d)" % fiches.size())
	var la := 0
	var proches := 0
	for h in revenus:
		var f: Dictionary = fiches[h]
		if m.morceaux.has(m.morceau_de(Vector2(f["px"], f["py"]))):
			proches += 1
			var n := _noeud(h + "~%d" % int(f["n"]))
			la += 1 if n != null and n.position == Vector2(f["px"], f["py"]) else 0
			verifier(_noeud(h) == null, "l'original n'est pas revenu avec lui")
	verifier(la == proches and la > 0, "ce qui était revenu est à sa place (%d sur %d)" % [la, proches])
	verifier(_noeud(cle) == null and m.repousse.fiches.has(cle), "ancienne partie : le buisson dépouillé a disparu et reviendra ailleurs")


## Un second monde, celui d'un invité, qui ne reçoit que ce que l'hôte lui dit.
func _invite() -> void:
	m.changements()
	var k: Node2D = load("res://scripts/carte.gd").new()
	root.add_child(k)
	await k.construire(E.graine)
	k.set_process(false)
	k.gen.depart = m.gen.depart
	k.depuis_dict(m.vers_dict().duplicate(true))
	k.suivre(p.humain.position, true)
	var o := _trouver(["buisson"])
	var a := _trouver(["arbre"])
	E.inventaire.clear()
	E.ajouter({"biface": 1})
	E.equiper("biface")
	o.agir(p.humain.membre_id)
	_abattre(a)
	E.invite = true
	k.appliquer_changements(m.changements().duplicate(true))
	E.invite = false
	await process_frame
	var h: String = m.repousse.fiches.keys()[-2]
	var ha: String = m.repousse.fiches.keys()[-1]
	verifier(_chez(k, h) == null and _chez(k, ha) != null and _chez(k, ha).epuise, "chez l'invité, le buisson a disparu et l'arbre n'est qu'une souche")
	E.temps_jeu += 20 * 360.0
	verifier(await _attendre(h), "le buisson revient chez l'hôte")
	E.invite = true
	k.appliquer_changements(m.changements().duplicate(true))
	k.repousse.avancer()
	E.invite = false
	await process_frame
	var n := _noeud(h + "~1")
	var ni := _chez(k, h + "~1")
	verifier(n != null and ni != null and ni.position == n.position, "et chez l'invité, au même endroit")
	n.agir(p.humain.membre_id)
	E.invite = true
	k.appliquer_changements(m.changements().duplicate(true))
	E.invite = false
	await process_frame
	verifier(_chez(k, h + "~1") == null, "cueilli chez l'hôte, il part aussi chez l'invité")


func _chez(k: Node, cle: String) -> Node:
	for q in k._tous():
		if is_instance_valid(q) and not q.is_queued_for_deletion() and "cle" in q and q.cle == cle:
			return q
	return null
