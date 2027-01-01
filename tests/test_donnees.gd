extends SceneTree
## Valide la cohérence du contenu de data/ : chaque référence pointe vers quelque chose qui existe.
## Usage : godot --headless --path . -s tests/test_donnees.gd

var erreurs := []


func _initialize() -> void:
	var d = root.get_node("Donnees")
	d.charger()
	erreurs.append_array(d.erreurs)
	var evenements := {"repas_mange": true, "deces": true}   # émis par Etat (repas, mort d'un membre)
	for id in d.meteo.get("temps", {}):
		var fo: Dictionary = d.meteo["temps"][id].get("foudre", {})
		if fo.has("evenement"):
			evenements[fo["evenement"]] = true
	for cle in d.climat:
		if d.climat[cle] is Dictionary and d.climat[cle].has("evenement"):
			evenements[d.climat[cle]["evenement"]] = true
	# besoins (data/besoins.json) : alerte émise par Etat quand un besoin passe sous son seuil
	for b in d.besoins:
		if b.has("evenement_alerte"):
			evenements[b["evenement_alerte"]] = true
	for o in d.objets.values():
		if o.has("evenement"):
			evenements[o["evenement"]] = true
	for r in d.recettes:
		if r.has("evenement"):
			evenements[r["evenement"]] = true
	for ev in d.generation.get("evenements_eau", []):
		evenements[ev] = true
	# minage (data/minage.json) : événements émis par scripts/minage.gd
	for ev in d.minage.get("evenements", []):
		evenements[ev] = true
	# campement (data/camp.json) : événements émis par scripts/camp.gd et le bilan du jour
	for q in d.champs["cultures"].values():
		for ev in [q["premier_semis"], q["recolte_faite"]]:
			evenements[ev] = true
	for ev in d.camp.get("evenements", []) + d.elevage["evenements"]:
		evenements[ev] = true
	# expéditions du règne (data/regne.json) : ce qu'elles rapportent est une découverte
	for x in d.regne["expeditions"]:
		for b in x["butin"]:
			if b.has("evenement"):
				evenements[b["evenement"]] = true
	# missions spatiales (data/espace.json) : une fusée arrivée est une découverte
	for m in d.espace["missions"]:
		evenements[m["evenement"]] = true
	# routes et voies ferrées tirées du doigt (data/cite.json)
	for id in ["route", "voie_ferree"]:
		evenements[d.cite[id]["evenement"]] = true
	# port (data/marine.json) : événements émis par scripts/marine.gd, un par type de navire lancé
	for n in d.marine["navires"]:
		evenements["navire_lance_" + str(n["id"])] = true
		if n.has("canons"):
			evenements["navire_arme"] = true
	for o in d.objets.values():
		if o.get("camp") is Dictionary:
			for t in o["camp"].get("transformations", []):
				if t.has("evenement"):
					evenements[t["evenement"]] = true
				if t.has("decouvre"):
					evenements[t["decouvre"]] = true
			if o["camp"].get("sans_savoir", {}).has("evenement"):
				evenements[o["camp"]["sans_savoir"]["evenement"]] = true
	for mid in d.minage.get("minerais", {}):
		evenements["extrait_" + mid] = true
		evenements["perdu_" + mid] = true

	for t in d.technologies:
		for champ in ["id", "nom", "age", "branche", "prerequis", "eclairee_par", "apprentissage", "effets", "fiche_savoir"]:
			if not t.has(champ):
				erreurs.append("technologie %s : champ %s manquant" % [t.get("id", "?"), champ])
		for pr in t.get("prerequis", []):
			if not d.technologies_par_id.has(pr):
				erreurs.append("technologie %s : prérequis inconnu %s" % [t["id"], pr])
		var decl = t.get("eclairee_par", "")
		for ev in (decl if decl is Array else [decl]):
			if not evenements.has(ev):
				erreurs.append("technologie %s : aucun objet ni recette n'émet %s" % [t["id"], ev])
		for o in t.get("apprentissage", {}).get("objectifs", []):
			if not evenements.has(o["evenement"]):
				erreurs.append("technologie %s : objectif %s jamais émis" % [t["id"], o["evenement"]])
		_ressources(d, t.get("apprentissage", {}).get("cout", {}), "technologie " + t["id"])
		if not FileAccess.file_exists("res://data/" + t.get("fiche_savoir", "")):
			erreurs.append("technologie %s : fiche %s introuvable" % [t["id"], t.get("fiche_savoir")])
		else:
			# titre, puis résumé court (« > ») montré d'abord, puis détails sous « Afficher plus »
			var fiche: String = d.lire_fiche(t["fiche_savoir"])
			var parties: Dictionary = d.decouper_fiche(fiche.substr(fiche.find("\n") + 1))
			if not fiche.begins_with("# ") or parties["resume"] == "" or parties["details"] == "":
				erreurs.append("technologie %s : la fiche doit avoir un titre, un résumé (« > ») et des détails" % t["id"])
			elif parties["resume"].length() > 240:
				erreurs.append("technologie %s : résumé de fiche trop long (%d signes, 240 au plus)" % [t["id"], parties["resume"].length()])
		var tr = t.get("effets", {}).get("trace")
		if tr and not d.traces.has(tr):
			erreurs.append("technologie %s : trace inconnue %s" % [t["id"], tr])

	for o in d.objets.values():
		_sprite(o["sprite"], "objet " + o["id"])
		_ressources(d, o.get("ressource", {}), "objet " + o["id"])
		_ressources(d, o.get("cout", {}), "objet " + o["id"])
		var tr = o.get("epuisement", {}).get("trace")
		if tr and not d.traces.has(tr):
			erreurs.append("objet %s : trace inconnue %s" % [o["id"], tr])
		var bat: Dictionary = o.get("batiment", {})
		if bat.has("interieur"):
			_sprite(bat["interieur"], "intérieur de " + o["id"])
		for p in bat.get("postes", []):
			if not d.objets.has(p["objet"]):
				erreurs.append("bâtiment %s : poste inconnu %s" % [o["id"], p["objet"]])
			elif abs(float(p["x"])) > float(bat.get("largeur_px", 48)) / 2.0:
				erreurs.append("bâtiment %s : poste %s hors des murs" % [o["id"], p["objet"]])
		if o.get("plan") == "jeu" and not o.has("action") and not o.has("cloture"):      # une clôture barre la route, elle ne s'utilise pas
			erreurs.append("objet %s : sur le plan de jeu sans action" % o["id"])
	# minage : outils, minerais et procédés pointent vers des ressources et technologies connues
	for ou in d.minage.get("outils", []):
		_ressources(d, {ou["ressource"]: 1}, "outil de minage")
	for mid in d.minage.get("minerais", {}):
		var mi: Dictionary = d.minage["minerais"][mid]
		_ressources(d, {mi.get("ressource", mid): 1}, "minerai " + mid)
		for pr in mi.get("procedes", []):
			_ressources(d, {pr["produit"]: 1}, "procédé de " + mid)
			if not d.technologies_par_id.has(pr["technologie"]):
				erreurs.append("minerai %s : technologie inconnue %s" % [mid, pr["technologie"]])
	for o in d.objets.values():
		if not o.has("minage"):
			continue
		if not o["sprite"]["animations"].has("sterile"):
			erreurs.append("objet %s : roche sans animation « sterile »" % o["id"])
		for g in o["minage"].get("gisements", []):
			if not d.minage.get("minerais", {}).has(g["minerai"]):
				erreurs.append("objet %s : minerai inconnu %s" % [o["id"], g["minerai"]])
			var cond: Dictionary = g.get("apparait_si", {})
			if not cond.is_empty() and not d.technologies_par_id.has(cond.get("technologie", "")):
				erreurs.append("objet %s : apparait_si vers une technologie inconnue" % o["id"])
			for v in [] if o["minage"].get("creuse", false) else ["_pauvre", "_riche"]:      # une mine montre son minerai d'elle-même
				if not o["sprite"]["animations"].has(g["minerai"] + v):
					erreurs.append("objet %s : veine %s%s non dessinée" % [o["id"], g["minerai"], v])
	_sprite(d.personnage["sprite"], "personnage")
	for anim in ["idle", "marche", "action"]:
		if not d.personnage["sprite"]["animations"].has(anim):
			erreurs.append("personnage : animation %s manquante" % anim)

	for r in d.recettes:
		_ressources(d, r.get("cout", {}), "recette " + r["id"])
		_ressources(d, r.get("produit", {}), "recette " + r["id"])
		var req: Dictionary = r.get("requiert", {})
		if req.has("technologie") and not d.technologies_par_id.has(req["technologie"]):
			erreurs.append("recette %s : technologie inconnue" % r["id"])
		for cle in ["place_objet", "pres_de", "remplace"]:
			if r.has(cle) and not d.objets.has(r[cle]):
				erreurs.append("recette %s : objet inconnu %s" % [r["id"], r[cle]])

	for s in d.segments:
		if int(s["largeur_px"]) != 480:
			erreurs.append("segment %s : largeur %s au lieu de 480" % [s["id"], s["largeur_px"]])
		if not ResourceLoader.exists("res://assets/" + s["image"]):
			erreurs.append("segment %s : image introuvable" % s["id"])
		for v in s["voisins_autorises"] + s["bords"]["droit"]:
			if not d.segments_par_id.has(v):
				erreurs.append("segment %s : voisin inconnu %s" % [s["id"], v])
		for a in s["points_ancrage"]:
			if int(a["x"]) < 0 or int(a["x"]) > 480:
				erreurs.append("segment %s : ancrage hors segment" % s["id"])
		if s["couche"] == d.generation["couche_principale"] and not d.biomes["biomes"].has(s["biome"]):
			erreurs.append("segment %s : biome sans profil de relief %s" % [s["id"], s["biome"]])
	for r in d.peuplement:
		for o in r["objets"]:
			if not d.objets.has(o["id"]):
				erreurs.append("peuplement : objet inconnu %s" % o["id"])
	for tr in d.traces:
		if not ResourceLoader.exists("res://assets/" + d.traces[tr]["sprite"]):
			erreurs.append("trace %s : sprite introuvable" % tr)
	# chronologie réelle : chaque technologie est datée, et ses prérequis sont plus anciens qu'elle ;
	# les âges se suivent dans l'ordre de l'histoire (data/technologies/branches.json)
	var rang_age := {}
	for i in d.ages.size():
		rang_age[d.ages[i]["id"]] = i
	for t in d.technologies:
		if not t.has("il_y_a_ans"):
			erreurs.append("technologie %s : date réelle (il_y_a_ans) manquante" % t["id"])
			continue
		for pr in t.get("prerequis", []):
			var tp: Dictionary = d.technologies_par_id.get(pr, {})
			if float(tp.get("il_y_a_ans", 0)) < float(t["il_y_a_ans"]):
				erreurs.append("chronologie : %s (il y a %d ans) exige %s, plus récent" % [t["id"], int(t["il_y_a_ans"]), pr])
			if int(rang_age.get(tp.get("age", ""), 0)) > int(rang_age.get(t.get("age", ""), 0)):
				erreurs.append("chronologie : %s exige %s, d'un âge plus tardif" % [t["id"], pr])

	for e in erreurs:
		print("ÉCHEC " + str(e))
	print("Données : %d technologies, %d objets, %d recettes, %d segments. %d erreur(s)." % [d.technologies.size(), d.objets.size(), d.recettes.size(), d.segments.size(), erreurs.size()])
	quit(1 if erreurs.size() > 0 else 0)


func _ressources(d, dico: Dictionary, ou: String) -> void:
	for id in dico:
		if not d.ressources.has(id):
			erreurs.append("%s : ressource inconnue %s" % [ou, id])


func _sprite(decl: Dictionary, ou: String) -> void:
	# chaque variante (ex. entrées de grotte) doit exister et avoir la même taille que la feuille
	for v in decl.get("variantes", []):
		var d2 := decl.duplicate()
		d2.erase("variantes")
		d2["feuille"] = v
		_sprite(d2, ou + " (variante)")
	var chemin: String = "res://assets/" + decl["feuille"]
	if not ResourceLoader.exists(chemin):
		erreurs.append("%s : feuille introuvable %s" % [ou, decl["feuille"]])
		return
	var tex: Texture2D = load(chemin)
	for nom in decl["animations"]:
		var a: Dictionary = decl["animations"][nom]
		var w := int(decl["cadre"][0]) * (int(a.get("debut", 0)) + int(a["frames"]))
		var h := int(decl["cadre"][1]) * (int(a["ligne"]) + 1)
		if w * 2 > tex.get_width() or h * 2 > tex.get_height():   # feuilles en résolution d'art (x2)
			erreurs.append("%s : animation %s dépasse la feuille" % [ou, nom])
