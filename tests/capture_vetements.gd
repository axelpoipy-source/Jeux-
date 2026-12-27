extends SceneTree
## Images de ce qui se porte à chaque époque (demande d'Axel, 24/12) : la fenêtre du sac, puis le personnage
## et les siens dehors, vêtus de leur temps, la gourde au bout de la barre du bas.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --resolution 1920x1080 -s tests/capture_vetements.gd -- dossier prehistoire|bronze|fer|classique|moyen_age|industriel|moderne|futur [tactile]

const TENUES := {
	"prehistoire": ["", ["bonnet_fourrure", "chapeau_tresse"], ["gourde_peau", "gourde_terre", "collier"], ["vetement_chaud", "vetement_leger"], ["cape_fourrure"], ["panier"]],
	"bronze": ["bronze", ["bonnet_laine", "bonnet_fourrure"], ["gourde_terre", "collier"], ["tunique_laine", "vetement_leger"], ["manteau_laine", "cape_fourrure"], ["panier"]],
	"fer": ["fer", ["chapka", "bonnet_laine"], ["gourde_terre", "bijou_or"], ["tunique_carreaux", "tunique_laine"], ["manteau_laine"], ["panier"]],
	"classique": ["alphabet", ["petase", "chapka"], ["gourde_terre", "bijou_or"], ["chiton", "tunique_laine"], ["manteau_drape"], ["panier"]],
	"moyen_age": ["charrue_lourde", ["chaperon", "lunettes", "petase"], ["gourde_cuir", "bijou_or"], ["cotte", "chiton"], ["manteau_fourrure", "manteau_drape"], ["hotte", "panier"]],
	"industriel": ["machine_vapeur", ["haut_de_forme", "lunettes"], ["gourde_cuir", "bijou_or"], ["chemise_gilet", "cotte"], ["redingote", "manteau_fourrure"], ["hotte", "panier"]],
	"moderne": ["electricite", ["chapeau_feutre", "lunettes"], ["gourde_cuir", "bijou_or"], ["costume", "chemise_gilet"], ["pardessus", "redingote"], ["hotte", "panier"]],
	"futur": ["fusee_reutilisable", ["lunettes", "chapeau_feutre"], ["gourde_cuir", "bijou_or"], ["combinaison", "costume"], ["blouson_gonfle", "pardessus"], ["hotte", "panier"]],
}

var _args: PackedStringArray
var _p: Node


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_vetements_capture.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	_jouer()


func _images(n: int) -> void:
	for i in n:
		await process_frame


func _prendre(nom: String) -> void:
	await _images(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_args[0].path_join("%s_%s.png" % [_args[1], nom]))


func _jouer() -> void:
	var E: Node = root.get_node("Etat")
	var T: Node = root.get_node("Technologies")
	var D: Node = root.get_node("Donnees")
	await _images(3)
	await _p.nouvelle_partie(7)
	await _images(5)
	var hud: Node = _p.hud
	if hud.guide:
		hud.guide.visible = false
		hud.guide.process_mode = Node.PROCESS_MODE_DISABLED
	if _args.has("tactile"):
		hud._taille_barre(true)
		hud._taille_bouton_agir(true)
	var t: Array = TENUES[_args[1]]
	if t[0] != "":
		var limite := float(D.technologies_par_id[t[0]].get("il_y_a_ans", 0))
		for x in D.technologies:
			if float(x.get("il_y_a_ans", 0)) >= limite:
				T.etats[x["id"]]["etat"] = "maitrisee"
		T.progression_changee.emit()
		hud._maj_age()
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.free()
	E.ajouter({"biface": 1, "epieu": 1, "bois": 4, "pomme": 3, "cuir": 2, "fibres": 6})
	for liste in t.slice(1):
		for id in liste:
			E.ajouter({id: 1})
		E.porter(liste[0])
	E.gourde["gorgees"] = int(D.ressources[E.gourde_portee()]["gourde"]["gorgees"]) - 1
	E.equipement_change.emit()
	hud._sac_choix = t[2][0] if t[2].size() > 2 else t[1][-1]
	hud.basculer("sac")
	await _images(60)
	await _prendre("sac")
	hud.fermer_panneau()
	# dehors : le même vu de face, de profil et de dos, chaudement puis légèrement vêtu
	var k: Node = _p.monde
	var h: Vector2 = _p.humain.position
	for i in 60:
		var q: Vector2 = h + Vector2.from_angle(i * 2.4) * (60.0 + i * 40.0)
		k.suivre(q, true)
		var sec := true
		for dy in range(-90, 111, 25):
			for dx in range(-180, 181, 30):
				sec = sec and k.eau_a(q + Vector2(dx, dy)) == 0
		if sec:
			h = q.round()
			break
	_p.humain.position = h
	k.suivre(h, true)
	_p._cadrer()
	await _images(20)
	for o in k._tous():
		if is_instance_valid(o) and "def" in o and absf(o.position.x - h.x) < 220.0 and absf(o.position.y - h.y) < 130.0:
			o.visible = false
	_p.humain.visible = false
	var membre: Dictionary = E.membres[0]
	var qui := 0
	for habit in [t[3][0], t[4][0]]:
		for i in 6:
			E.tenue["tete"] = t[1][i % t[1].size()]
			var m := {"variante": [0, 1, 2, 0, 1, 2][i], "id": membre["id"], "apparence": {"vetement": "cuir"}}
			var sp: AnimatedSprite2D = load("res://scripts/apparence.gd").sprite_membre(m, habit, i != 5)
			k.objets.add_child(sp)
			sp.position = h + Vector2((i - 2.5) * 36.0, 34 - qui * 52)
			sp.play(load("res://scripts/fabrique_sprites.gd").nom(sp, "idle", ["face", "", "face", "dos", "face", "face"][i]))
		qui += 1
	await _images(8)
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.free()
	hud.visible = false                 # ni étiquette ni barre sur l'image
	await _prendre("dehors")
	E.effacer_sauvegarde()
	quit()
