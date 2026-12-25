extends SceneTree
## Campement (demande d'Axel du 18/12) : données des bâtiments cohérentes et dans l'ordre réel,
## rencontre d'un inconnu qui rejoint la tribu, pose d'un chantier qu'un villageois bâtit, tâches
## (bois, artisanat), logement, vivres qui se gâtent sauf en réserve, production de l'aube.
## Usage : godot --headless --path . -s tests/test_camp.gd

var _partie: Node
var _n := 0
var _ok := true
var _etape := 0
var _t := 0
var _v: Node2D = null
var _chantier: Node = null
var _bois0 := 0


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_camp_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _donnees() -> void:
	var D: Node = root.get_node("Donnees")
	var T: Dictionary = D.technologies_par_id
	var erreurs := []
	for r in D.recettes:
		if not r.get("camp", false):
			continue
		var tech: String = r.get("requiert", {}).get("technologie", "")
		if not T.has(tech):
			erreurs.append(r["id"] + " : savoir inconnu " + tech)
		if not D.objets.has(r["place_objet"]):
			erreurs.append(r["id"] + " : objet inconnu")
		elif not ResourceLoader.exists("res://assets/" + D.objets[r["place_objet"]]["sprite"]["feuille"]):
			erreurs.append(r["id"] + " : dessin manquant")
		for id in r.get("cout", {}):
			if not D.ressources.has(id):
				erreurs.append(r["id"] + " : ressource inconnue " + id)
	for o in D.objets.values():
		var bloc = o.get("camp")
		if not (bloc is Dictionary):
			continue
		for t in bloc.get("transformations", []):
			for id in t.get("entree", {}).keys() + t.get("sortie", {}).keys():
				if not D.ressources.has(id):
					erreurs.append(o["id"] + " : ressource inconnue " + id)
	# ordre chronologique réel : un savoir ne vient jamais avant ses prérequis
	for t in D.technologies:
		for p in t.get("prerequis", []):
			if not T.has(p):
				erreurs.append(t["id"] + " : prérequis inconnu " + p)
			elif int(T[p].get("il_y_a_ans", 0)) < int(t.get("il_y_a_ans", 0)):
				erreurs.append("%s (%d ans) avant son prérequis %s (%d ans)" % [t["id"], t["il_y_a_ans"], p, T[p]["il_y_a_ans"]])
		if not FileAccess.file_exists("res://data/" + str(t.get("fiche_savoir", ""))):
			erreurs.append(t["id"] + " : fiche de savoir manquante")
	for t in D.camp["taches"]:
		if not ResourceLoader.exists("res://assets/" + t["icone"]):
			erreurs.append("tâche " + t["id"] + " : icône manquante")
	for e in erreurs:
		print("   ", e)
	verifier(erreurs.is_empty(), "bâtiments, savoirs, icônes et ordre chronologique cohérents")


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 9000:
		print("ÉCHEC délai dépassé à l'étape %d" % _etape)
		print("ÉCHOUÉ")
		quit(1)
		return true
	var etat = root.get_node("Etat")
	var techs = root.get_node("Technologies")
	if _n == 3:
		_partie.nouvelle_partie(7)
		return false
	if _n < 8:
		return false
	var k: Node = _partie.monde
	var camp: Node = _partie.camp
	match _etape:
		0:
			_partie.hud.fermer_panneau()
			Engine.time_scale = 4.0
			_donnees()
			var inconnu: Node = null
			for o in k.places:
				if o.def["id"] == "etranger":
					inconnu = o
			verifier(inconnu != null and inconnu.position.distance_to(_partie.humain.position) < 300.0, "un inconnu attend près du départ")
			if inconnu:
				inconnu.agir(1)
			verifier(etat.membres.size() == 2 and _partie.humains.size() == 2, "l'inconnu rejoint la tribu")
			_v = _partie.humains.values()[1]
			verifier(_v != _partie.humain and not _v.selectionne, "le nouveau venu vit seul (non dirigé)")
			_t = _n
			_etape = 1
		1:
			# sans feu, il suit le meneur
			if _n - _t == 1:
				var h: Node2D = _partie.humain
				for a in 16:
					var q: Vector2 = h.position + Vector2(cos(a * 0.4), sin(a * 0.4)) * 160.0
					# chemin dégagé tout du long : personne ne cherche de chemin (docs/dette.md)
					var degage := true
					for i in range(1, 17):
						if not k.libre(h.position.lerp(q, i / 16.0), 8.0):
							degage = false
					if degage:
						h.aller_vers(q)
						break
			if _n - _t > 400:
				print("   écart au meneur : ", _v.position.distance_to(_partie.humain.position), " cible ", _v.cible)
				verifier(_v.position.distance_to(_partie.humain.position) < 60.0, "sans feu de tribu, le villageois suit le meneur")
				# le camp : feu de la tribu, savoirs, ressources
				for id in ["taille_silex", "maitrise_feu", "abri_branches", "travail_peaux", "fosse_stockage", "nasse"]:
					techs.etats[id]["etat"] = "maitrisee"
				etat.ajouter({"bois": 60, "pierre": 30, "feuilles": 10, "peau": 3, "os": 4, "fibres": 6, "biface": 1})
				var p: Vector2 = _partie.humain.position + Vector2(0, 20)
				k.placer_objet("feu_tribu", p)
				etat.signaler("feu_tribu_allume")
				verifier(etat.gestion_tribu, "le feu de la tribu fixe le camp")
				var arrivee := str(root.get_node("Donnees").population.get("tache_arrivee", "libre"))
				verifier(arrivee != "libre" and str(etat.membre(_v.membre_id).get("tache", "")) == arrivee,
					"autour du feu, le compagnon se rend utile tout seul (%s)" % arrivee)
				verifier(str(etat.membres[0].get("tache", "")) == "libre", "le fondateur reste à la main du joueur")
				var ids := []
				for r in camp.recettes():
					ids.append(r["id"])
				verifier("batir_tas_bois" in ids and "construire_abri_branches" in ids and not ("batir_menhir" in ids),
					"le menu du camp montre les bâtiments des savoirs atteints, pas les autres")
				var r: Dictionary = camp.recette("construire_abri_branches")
				var pos: Vector2 = camp.proposer_place(r)
				verifier(not is_nan(pos.x) and camp.place_valide(r, pos)["ok"], "une place libre est proposée près du feu")
				verifier(not camp.place_valide(r, p)["ok"], "on ne bâtit pas sur le feu")
				var bois := int(etat.quantite("bois"))
				_chantier = camp.poser_chantier(r, pos)
				verifier(_chantier != null and int(etat.quantite("bois")) == bois, "le plan fantôme est posé sans rien payer")
				verifier(camp.manque(_chantier) == {"bois": 6, "feuilles": 4}, "le plan dit ce qu'il lui manque")
				verifier(_chantier._plan != null and _chantier._plan.texture != null, "le plan fantôme se dessine")
				var vide: Image = _chantier._plan.texture.get_image()
				camp.avancer(_chantier)
				verifier(int(etat.quantite("bois")) < bois and camp.depose(_chantier).get("bois", 0) > 0, "un geste dépose des bâtons")
				verifier(_chantier._plan.texture.get_image().get_data() != vide.get_data(), "les bâtons déposés apparaissent sur le plan")
				# démonter un autre plan rend ce qui y a été déposé
				var r2: Dictionary = camp.recette("batir_tas_bois")
				var autre: Node = camp.poser_chantier(r2, camp.proposer_place(r2))
				var b0 := int(etat.quantite("bois"))
				camp.avancer(autre)
				verifier(int(etat.quantite("bois")) < b0, "le tas de bois reçoit ses bûches")
				camp.demonter(autre)
				verifier(int(etat.quantite("bois")) == b0 and not is_instance_valid(autre) or autre.is_queued_for_deletion(), "démonter le plan rend les bûches")
				verifier(camp.taches_possibles().any(func(t): return t["id"] == "batir"), "la tâche Bâtir est proposée")
				_v.confier("batir")
				_t = _n
				_etape = 2
		2:
			var abri: Node = k.objet_place_proche("abri_branches", _chantier.position if is_instance_valid(_chantier) else Vector2.ZERO, 4.0) if is_instance_valid(_chantier) else null
			var fini := false
			for o in k.places:
				if is_instance_valid(o) and o.def["id"] == "abri_branches":
					fini = true
			if fini:
				verifier(true, "le villageois a bâti l'abri (%d images)" % (_n - _t))
				camp._maj_effets()
				verifier(int(etat.camp_effets.get("places", 0)) == 2 and etat.sans_logement() == 0, "l'abri loge les deux membres")
				_v.confier("bois")
				var f0: Node = _partie.feu_tribu()
				var raisons := {}
				for o in k._tous():
					if o.has_method("verifier") and o.visible and o.position.distance_to(f0.position) < 360.0 and camp.convient(o, camp.tache_def("bois")):
						var cle: String = o.def["id"] + ":" + ("ok" if o.est_interactif() and o.verifier()["ok"] else (o.verifier()["raison"] if o.est_interactif() else "inactif"))
						raisons[cle] = int(raisons.get(cle, 0)) + 1
				print("   candidats bois : ", raisons)
				_bois0 = int(etat.quantite("bois"))
				_t = _n
				_etape = 3
			elif _n - _t > 3000:
				verifier(false, "le villageois bâtit l'abri")
				_etape = 3
		3:
			if (_n - _t) % 200 == 0:
				print("   [bois] ", _v.position, " -> ", _v.cible, " ", _v.cible_objet.def["id"] if is_instance_valid(_v.cible_objet) else "-", " occ ", _v.occupe(), " bois ", etat.quantite("bois"), " t ", etat.temps_jeu)
			if int(etat.quantite("bois")) > _bois0:
				verifier(true, "à la tâche Bois, le villageois rapporte du bois (%d images)" % (_n - _t))
				_etape = 4
			elif _n - _t > 3000:
				var c = camp.cible_pour(_v, "bois")
				print("   cible bois : ", c.def["id"] if c else null, " pos ", _v.position, " occupé ", _v.occupe(), " cible ", _v.cible, " objet ", _v.cible_objet)
				verifier(false, "à la tâche Bois, le villageois rapporte du bois")
				_etape = 4
		4:
			# un poste de travail : le cadre à tanner change les peaux en cuir
			var f: Node = _partie.feu_tribu()
			var rc: Dictionary = camp.recette("batir_cadre_tanner")
			var pos: Vector2 = camp.proposer_place(rc)
			k.placer_objet("cadre_tanner", pos)
			camp._maj_effets()
			verifier(camp.taches_possibles().any(func(t): return t["id"] == "artisan"), "le cadre à tanner ouvre la tâche Artisan")
			_bois0 = int(etat.quantite("cuir"))
			etat.ajouter({"racloir": 1})      # sans lui, on ne tanne pas (Axel, 24/12)
			_v.confier("artisan")
			_t = _n
			_etape = 5
		5:
			if int(etat.quantite("cuir")) > _bois0:
				verifier(true, "à son poste, l'artisan tanne une peau en cuir")
				_etape = 6
			elif _n - _t > 3000:
				verifier(false, "à son poste, l'artisan tanne une peau en cuir")
				_etape = 6
		6:
			Engine.time_scale = 1.0
			# vivres qui se gâtent, sauf dans la fosse
			etat.ajouter({"viande_crue": 8})
			etat.camp_effets["conserve"] = []
			var garde: float = load("res://scripts/conservation.gd").jours("viande_crue")
			etat.vieillir_vivres(garde * 0.5)
			verifier(int(etat.quantite("viande_crue")) == 8, "la viande crue tient quelques jours")
			k.placer_objet("fosse_reserve", camp.proposer_place(camp.recette("batir_fosse_reserve")))
			camp._maj_effets()
			if etat.capacite_reserve <= 0.0:
				camp.maj_reserve()
			etat.deposer("viande_crue", 4, true)
			etat.vieillir_vivres(garde * 0.6)
			verifier(int(etat.inventaire.get("viande_crue", 0)) == 0, "dans le sac, elle finit par se gâter")
			verifier(int(etat.reserve.get("viande_crue", 0)) >= 4, "dans la fosse de réserve, elle tient encore")
			# production de l'aube : la nasse
			var poisson := int(etat.quantite("poisson_cru"))
			k.placer_objet("nasse", camp.proposer_place(camp.recette("batir_tas_bois")))
			camp._sur_aube()
			verifier(int(etat.quantite("poisson_cru")) == poisson + 2, "chaque aube, la nasse donne du poisson")
			# logement : un troisième membre dort dehors
			etat.ajouter_membre(-1)
			camp._maj_effets()
			verifier(etat.sans_logement() == 1, "un membre de plus sans place : il dort dehors")
			var e0: float = etat.etat_tribu
			etat._bilan_journalier()
			verifier(etat.dernier_bilan.get("sans_toit", 0) == 1, "le bilan du jour compte ceux qui dorment dehors")
			# un chantier se sauvegarde
			var r: Dictionary = camp.recette("batir_tas_bois")
			var ch: Node = camp.poser_chantier(r, camp.proposer_place(r))
			var d: Dictionary = k.vers_dict()
			var vu := false
			for pl in d["places"]:
				if pl["id"] == "chantier" and pl["etat"].get("chantier", {}).get("recette", "") == "batir_tas_bois":
					vu = true
			verifier(vu, "le chantier en cours est sauvegardé")
			print("RÉUSSI" if _ok else "ÉCHOUÉ")
			quit(0 if _ok else 1)
			return true
	return false
