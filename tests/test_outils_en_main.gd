extends SceneTree
## Outil EN MAIN (demande d'Axel du 20/12) : « je veux que le personnage utilise visuellement
## l'outil équipé dans sa main, et que l'outil nécessaire à l'action soit obligatoirement dans la
## main pour pouvoir l'effectuer ».
##  - données : chaque outil a sa bande tournée, chaque feuille d'adulte son suivi de la main ;
##  - l'outil qu'exige une action doit être en main : dans la barre, refus avec le bon message ;
##    un villageois qui travaille seul peut, lui, le prendre dans la barre ;
##  - seul l'outil en main (et le panier porté) apporte ses effets ;
##  - pendant le geste, on joue le mouvement propre à l'outil (scripts/outillage.gd), l'outil dessiné
##    dans la main ; la tribu aussi, avec le meilleur outil de la barre.
## Usage : godot --headless --path . -s tests/test_outils_en_main.gd

var _partie: Node
var _n := 0
var _ok := true


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_outils_main_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n != 8:
		return false
	var D: Node = root.get_node("Donnees")
	var E: Node = root.get_node("Etat")
	_partie.hud.fermer_panneau()

	# --- données
	var oem: Dictionary = D.outils_en_main
	var sans: Array = oem["reglages"].get("sans_main", [])
	for id in D.ressources:
		var r: Dictionary = D.ressources[id]
		if r.has("outil") and not (id in sans):
			var od: Dictionary = oem["outils"].get(id, {})
			verifier(not od.is_empty() and ResourceLoader.exists("res://assets/" + str(od.get("feuille", ""))),
				"l'outil %s a sa bande tournée" % id)
	for chemin in ["sprites/heros_pl.png", "sprites/heros_pl_face.png", "sprites/heros_pl_dos.png"]:
		var m: Dictionary = oem["mains"].get(chemin, {}).get("5", {})
		verifier(m.get("images", []).size() >= 4 and m["images"].size() == m.get("suivi", []).size(),
			"la main du héros est suivie dans %s" % chemin)

	# chaque outil a son geste (demande d'Axel du 23/12), et chaque adulte les attitudes pour le jouer
	var ou = load("res://scripts/outillage.gd")
	for id in D.ressources:
		for g in D.ressources[id].get("outil", {}).get("gestes", []):
			if id in sans or g == "explorer":
				continue
			var anims: Array = oem["animations"].keys().filter(func(a): return oem["animations"][a] is Dictionary and oem["animations"][a]["geste"] == g)
			verifier(not anims.is_empty() and anims.all(func(a): return not ou.reglages(ou.mouvement(a, id)).is_empty()),
				"%s a son mouvement pour %s" % [id, g])
	verifier(ou.mouvement("lancer", "lance") == "estoc" and ou.mouvement("lancer", "arc") == "tir_arc", "on pique avec la lance, on tire à l'arc")
	var poses_ok := true
	for m in oem["mouvements"]:
		if not (oem["mouvements"][m] is Dictionary):
			continue
		var mv: Dictionary = oem["mouvements"][m]
		poses_ok = poses_ok and float(mv["cles"][-1]["t"]) == float(mv["duree"]) and float(mv["impact"]) < float(mv["duree"])
		for cle in mv["cles"]:
			for f in oem["poses"]:
				for nom in (cle["pose"] if cle["pose"] is Array else [cle["pose"]]):
					poses_ok = poses_ok and oem["poses"][f].has(nom)
	verifier(poses_ok, "les clés des mouvements tiennent dans leur durée, leurs attitudes existent partout")
	for v in D.population["variantes"]:
		for t in v["tenues"].values():
			for f in [t["feuille"], t["directions"]["face"]["feuille"], t["directions"]["dos"]["feuille"]]:
				if not oem["poses"].has(f):
					verifier(false, "attitudes manquantes pour " + f)

	# --- règle : l'outil en main
	var h: Node2D = _partie.humain
	var k: Node = h.carte
	var T: Node = root.get_node("Technologies")
	for t in D.technologies:
		if "abattre" in t.get("effets", {}).get("debloque", []):
			T.etats[t["id"]]["etat"] = "maitrisee"
	var arbre: Node = k.placer_objet("chene_pl_adulte", h.position + Vector2(30, 0))
	E.ajouter({"biface": 1, "harpon": 1})
	E.equiper("harpon")
	verifier(E.en_main() == "harpon" and E.emplacement_de("biface") != "", "harpon en main, biface dans la barre")
	var v: Dictionary = arbre.verifier()
	verifier(not v["ok"] and v["raison"] == D.inventaire["message_outil_barre"],
		"biface dans la barre : l'arbre ne tombe pas, il faut le prendre en main (%s)" % v["raison"])
	verifier(arbre.verifier(false)["ok"], "un villageois qui travaille seul prend le biface dans la barre")
	E.desequiper(E.emplacement_de("biface"))
	v = arbre.verifier()
	verifier(not v["ok"] and v["raison"] == D.inventaire["message_outil_au_sac"], "biface au sac : message du sac")
	E.equiper("biface")
	verifier(arbre.verifier()["ok"], "biface en main : l'arbre peut tomber")
	verifier(arbre.outil_manquant() == "", "biface en main : plus d'icône d'outil manquant")
	E.equiper("harpon")
	verifier(arbre.outil_manquant() != "", "harpon en main : l'icône de l'outil manquant revient")

	# minage : le pic dans la barre ne sert pas
	var bloc: Node = k.placer_objet("bloc_granite", h.position + Vector2(-30, 0))
	E.ajouter({"pic_pierre": 1})
	E.equiper("pic_pierre")
	E.equiper("harpon")
	verifier(E.emplacement_de("pic_pierre") != "", "pic dans la barre")
	v = bloc.verifier()
	verifier(not v["ok"] and v["raison"] == D.inventaire["message_outil_barre"], "pic dans la barre : on ne mine pas")
	E.equiper("pic_pierre")
	verifier(bloc.verifier()["ok"], "pic en main : on mine")

	# effets : l'outil en main, plus le panier porté
	E.ajouter({"hache_polie": 1, "panier": 1})
	E.equiper("hache_polie")
	E.equiper("biface")
	verifier(E.en_main() == "biface" and E.emplacement_de("hache_polie") != "", "biface en main, hache dans la barre")
	verifier(is_equal_approx(E.effet_outils("abattre")["duree"], 0.6), "la hache restée dans la barre n'abat pas pour le biface")
	E.equiper("panier")
	E.equiper("biface")
	verifier(E.effet_outils("cueillir")["rendement"] >= 2.0, "le panier porté au dos sert à la cueillette")

	# --- l'outil dessiné dans la main
	E.equiper("hache_polie")
	h.geste(2.0, func(): pass, h.position + Vector2(20, 0), "abattre")
	var sp: AnimatedSprite2D = h.sprite
	verifier(sp.animation.begins_with("outil_"), "abattre hache en main : corps sans outil dessiné (vu %s)" % sp.animation)
	verifier(h._outil_main != null and h._outil_main.visible, "la hache est dessinée dans la main")
	var r1: Rect2 = (h._outil_main.texture as AtlasTexture).region
	sp.frame = 0
	h._maj_outil_main()
	var p0: Vector2 = h._outil_main.position
	sp.frame = mini(3, sp.sprite_frames.get_frame_count(sp.animation) - 1)
	h._maj_outil_main()
	verifier(h._outil_main.position != p0, "l'outil suit la main d'une image à l'autre")
	verifier(r1.size.x > 0.0, "une orientation de l'outil est choisie")
	h.geste(2.0, func(): pass, h.position + Vector2(0, -20), "abattre")
	verifier(sp.animation.ends_with("_dos") and h._outil_main.visible, "de dos aussi, l'outil en main (vu %s)" % sp.animation)
	h.geste(2.0, func(): pass, h.position + Vector2(-20, 0), "abattre")
	verifier(sp.flip_h and h._outil_main.flip_h and h._outil_main.position.x < 0.0, "tourné à gauche, l'outil passe à gauche")
	h._geste_restant = 0.01
	h._process(0.02)
	verifier(h._outil_main.visible and not sp.animation.begins_with("outil_"), "le geste fini, l'outil reste tenu, au repos")
	E.choisir_case("case8")
	h._maj_outil_main()
	verifier(not h._outil_main.visible, "case vide choisie : mains nues")
	E.ajouter({"mure": 1})
	E.equiper("mure")
	h._maj_outil_main()
	verifier(h._outil_main.visible and h._outil_id == "mure", "une mûre en main se voit")
	h.geste(1.0, func(): pass, h.position + Vector2(20, 0), "boire")
	verifier(not sp.animation.begins_with("outil_") and not h._outil_main.visible, "boire : pas d'outil en main dessiné")
	h._geste_restant = 0.0

	# --- le fer arrive sur la cible, même de dos ou de face (critique du 23/12 : il frappait le vide)
	for o in [["hache_polie", "abattre"], ["pic_pierre", "miner_pic_pierre"]]:
		E.equiper(o[0])
		var mv: Dictionary = ou.reglages(ou.mouvement(o[1], o[0]))
		var c := float(ou.dessin(o[0])["case"]) / 4.0 - 1.0          # de la main au fer
		for vers in [Vector2(-5, -16), Vector2(5, -16), Vector2(-5, 16), Vector2(5, 16)]:
			h.geste(float(mv["duree"]), func(): pass, h.position + vers, o[1])
			var im: Dictionary = h._outil_suivi[int(ceil(float(mv["impact"]) * 20.0 + 0.01))]
			sp.frame = h._outil_suivi.find(im)
			h._maj_outil_main()
			var a := deg_to_rad(float(im["angle"]))
			var fer: Vector2 = h._outil_main.position + Vector2(-cos(a) if sp.flip_h else cos(a), sin(a)) * c
			verifier(absf(fer.x - vers.x) <= 6.0, "%s vers %s : le fer tombe sur la cible (à %.1f)" % [o[0], vers, fer.x - vers.x])
			h._geste_restant = 0.0
	h._maj_outil_main()

	# --- la lance pique, la flèche part
	E.ajouter({"lance": 1, "arc": 1})
	E.equiper("lance")
	var pieds: Vector2 = sp.offset
	h.geste(1.7, func(): pass, h.position + Vector2(40, 0), "lancer")
	verifier(sp.animation == "outil_estoc", "lance en main : on pique (vu %s)" % sp.animation)
	verifier(is_equal_approx(sp.speed_scale, 1.0), "deux coups de lance tiennent juste dans le geste")
	var loin := -INF
	for i in sp.sprite_frames.get_frame_count(sp.animation):
		sp.frame = i
		h._maj_outil_main()
		loin = maxf(loin, sp.offset.x - pieds.x)
	verifier(loin > 3.0, "le corps se fend vers la bête")
	h._geste_restant = 0.01
	h._process(0.02)
	verifier(sp.offset == pieds, "le coup fini, le personnage est revenu à sa place")
	E.equiper("arc")
	h.geste(1.4, func(): pass, h.position + Vector2(40, 0), "lancer")
	var avant: int = h.get_parent().get_child_count()
	for i in sp.sprite_frames.get_frame_count(sp.animation):
		sp.frame = i
		h._maj_outil_main()
	verifier(h.get_parent().get_child_count() == avant + 1, "une flèche part, une seule par tir")
	h._geste_restant = 0.0

	# --- la tribu aussi : le meilleur outil de la barre, sinon le geste dessiné
	h.selectionne = false
	E.desequiper(E.emplacement_de("biface"))
	E.equiper("hache_polie")
	h.geste(1.0, func(): pass, h.position + Vector2(20, 0), "abattre")
	verifier(sp.animation == "outil_hache" and h._outil_id == "hache_polie", "un villageois abat avec la hache de la barre (vu %s)" % sp.animation)
	h._geste_restant = 0.0
	for e in E.equipement.keys():
		E.desequiper(e)
	h.geste(1.0, func(): pass, h.position + Vector2(20, 0), "abattre")
	verifier(sp.animation == "abattre", "sans outil dans la barre, il garde son geste dessiné (vu %s)" % sp.animation)
	h._geste_restant = 0.0
	h.selectionne = true

	E.effacer_sauvegarde()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true
