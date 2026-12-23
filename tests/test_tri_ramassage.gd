extends SceneTree
## Choisir ce que l'on ramasse (demande d'Axel, 23/12) : tout, ou une ou plusieurs ressources. Le choix
## règle le bouton main et la touche tenue, se fait au doigt, et se garde avec la partie.
## Usage : godot --headless --path . -s tests/test_tri_ramassage.gd

var _p: Node
var _n := 0
var _ok := true
var _temps := 0.0
var _etape := 0
var E: Node
var T: GDScript      # chargé une fois les autoloads en place
var _silex: Node
var _feuilles: Node
var _baies: Node


func _initialize() -> void:
	E = root.get_node("Etat")
	T = load("res://scripts/tri_ramassage.gd")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_tri_test.json"
	E.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _case(id: String) -> Button:
	for c in _p.hud._panneau.find_child("Tri", true, false).get_children():
		if c.get_meta("ressource") == id and not c.is_queued_for_deletion():
			return c
	return null


func _ligne(chapitre: String) -> Node:
	for l in _p.hud._panneau.find_child("Sommaire", true, false).get_children():
		if l.get_meta("chapitre") == chapitre:
			return l
	return null


func _toucher(b: Button) -> void:
	b.pressed.emit()
	for i in 3:
		await process_frame


func _objet(donne: String) -> String:
	for id in root.get_node("Donnees").objets:
		var d: Dictionary = root.get_node("Donnees").objets[id]
		if d.get("action", "") in ["ramasser", "cueillir"] and d.get("ressource", {}).keys() == [donne] and not d.has("saisons_recolte") and not d.has("requiert"):
			return id
	return ""


func _preparer() -> void:
	var h: Node2D = _p.humain
	var hud = _p.hud
	root.size = Vector2i(960, 540)      # sans affichage, la fenêtre serait carrée et les textes démesurés
	for i in 3:
		await process_frame
	hud.fermer_panneau()
	verifier(not hud._bouton_tri.visible, "au tout début, rien à choisir : pas de bouton")
	E.ajouter({"silex": 1, "feuilles": 1, "mure": 1, "framboise": 1})
	verifier(hud._tri_utile, "deux ressources connues : le bouton du choix se montre")
	# place nette autour du personnage, puis trois choses à ramasser, le silex le plus loin
	for o in _p.monde.autour(h.position, 260.0):
		o.visible = false
	_feuilles = _p.monde.placer_objet(_objet("feuilles"), h.position + Vector2(10, 0))
	_silex = _p.monde.placer_objet(_objet("silex"), h.position + Vector2(-46, 0))
	var c: Dictionary = root.get_node("Donnees").objets
	for id in c:
		if c[id].get("ressource", {}).has("mure") and _baies == null:
			_baies = _p.monde.placer_objet(id, h.position + Vector2(0, 40))
	verifier(_p.objet_a_portee(h) == _feuilles, "sans choix, la main prend le plus proche")
	E.tri_ramassage = ["mure"]
	hud._tri_chapitre = ""
	hud.basculer("tri")
	verifier(hud._tri_chapitre == "baies" and _ligne("pierres") != null, "le sommaire du livre, ouvert là où quelque chose est coché")
	verifier(_ligne("metaux") == null, "un chapitre sans rien de connu n'est pas montré")
	verifier(_case("mure") != null and _case("framboise") != null and _case("myrtille") == null, "le chapitre montre les baies connues, pas les autres")
	await _toucher(_ligne("").get_node("Case"))
	verifier(E.tri_ramassage.is_empty(), "« Tout » : plus rien n'est coché")
	await _toucher(_ligne("pierres").get_node("Ouvrir"))
	verifier(E.tri_ramassage.is_empty() and _case("silex") != null and _case("mure") == null, "toucher un chapitre l'ouvre sans rien cocher")
	await _toucher(_case("silex"))
	verifier(E.tri_ramassage == ["silex"], "toucher le silex : on ne ramasse plus que lui")
	await _toucher(_ligne("baies").get_node("Case"))
	verifier(E.tri_ramassage == ["silex", "chapitre:baies"], "la case d'une ligne coche le chapitre entier")
	verifier(T.pris("myrtille") and not T.ecarte(_silex) and not T.ecarte(_baies) and T.ecarte(_feuilles), "silex et toutes les baies gardés, feuilles laissées")
	await _toucher(_case("mure"))
	verifier(E.tri_ramassage == ["silex", "framboise"], "retirer une baie garde les autres")
	await _toucher(_ligne("baies").get_node("Case"))
	await _toucher(_ligne("baies").get_node("Case"))
	verifier(E.tri_ramassage == ["silex"], "la case retouchée retire le chapitre")
	verifier(T.relire(["silex", "baies", "rien"]) == ["silex", "chapitre:baies"], "un choix sauvé avant les chapitres se relit")
	# le pire cas : tout est connu ; la fenêtre tient à l'écran sans défiler, donc sans piège au doigt
	var connues: Dictionary = E.ressources_connues.duplicate()
	for r in T.choix():
		E.ressources_connues[r] = true
	var entiers := true
	for chap in T.sommaire():
		hud._tri_chapitre = chap["id"]
		hud._remplir(null)
		for i in 4:
			await process_frame
		var taille: Vector2 = hud._panneau.size * hud._panneau.scale
		if taille.y > 270.0 or taille.x > 480.0 or not hud._panneau.find_children("*", "ScrollContainer", true, false).is_empty():
			entiers = false
			verifier(false, "le chapitre %s tient à l'écran (%s)" % [chap["id"], taille])
	verifier(entiers, "tous les chapitres remplis tiennent à l'écran sans défiler")
	E.ressources_connues.clear()
	E.ressources_connues.merge(connues)
	var d: Dictionary = JSON.parse_string(JSON.stringify(E.vers_dict()))
	verifier(d["tri_ramassage"] == ["silex"] and not E.vers_dict_pour(0).has("tri_ramassage"), "le choix est dans la sauvegarde, pas envoyé aux invités")
	E.tri_ramassage = []
	E.depuis_dict(d)
	verifier(E.tri_ramassage == ["silex"], "et revient avec elle")
	hud.fermer_panneau()
	verifier(_p.objet_a_portee(h) == _silex, "la main montre le silex, même plus loin que les feuilles")
	_arbres_et_roches(h)


## Hache ou pic en main, l'arbre et le rocher suivent le choix (critique du 23/12 : « os » seul coché,
## la main abattait quand même l'arbre).
func _arbres_et_roches(h: Node2D) -> void:
	var D := root.get_node("Donnees")
	_silex.visible = false
	_feuilles.visible = false
	_baies.visible = false
	var sac: Dictionary = E.inventaire.duplicate()
	var barre: Dictionary = E.equipement.duplicate()
	E.ajouter({"hache_polie": 1, "pic_andouiller": 1})
	var arbre: Node
	var roche: Node
	for id in D.objets:
		var d: Dictionary = D.objets[id]
		if arbre == null and d.get("action", "") == "abattre" and d.get("ressource", {}).has("feuilles") and not d.has("entaille"):
			arbre = _p.monde.placer_objet(id, h.position + Vector2(14, 0))
		if roche == null and d.get("action", "") == "miner" and d.has("minage") and not d["minage"].has("outils"):
			roche = _p.monde.placer_objet(id, h.position + Vector2(-14, 0))
	root.get_node("Technologies").etats["taille_silex"]["etat"] = "maitrisee"
	E.ranger_en_case("hache_polie", "case1")
	E.ranger_en_case("pic_andouiller", "case2")
	for essai in [["case1", arbre, roche, "bois", "l'arbre"], ["case2", roche, arbre, "pierre", "le rocher"]]:
		E.choisir_case(essai[0])
		essai[2].visible = false
		essai[1].visible = true
		E.tri_ramassage = []
		verifier(essai[1].verifier()["ok"] and _p.objet_a_portee(h) == essai[1], "tout : la main prend " + essai[4])
		E.tri_ramassage = ["os"]
		verifier(_p.objet_a_portee(h) != essai[1], "« os » seul : la main laisse " + essai[4])
		E.tri_ramassage = ["os", essai[3]]
		verifier(_p.objet_a_portee(h) == essai[1], "« %s » coché : elle le reprend" % essai[3])
	verifier("bois" in T.choix() and "resine" in T.choix() and "malachite" in T.choix(), "bois, résine et minerais se choisissent aussi")
	for o in [arbre, roche]:
		o.visible = false
	E.inventaire.clear()
	E.inventaire.merge(sac)
	E.equipement.clear()
	E.equipement.merge(barre)
	E.tri_ramassage = ["silex"]
	for o in [_silex, _feuilles, _baies]:
		o.visible = true


## À part : un « await » dans _process en ferait une coroutine, et la boucle s'arrêterait.
func _lancer() -> void:
	await _preparer()
	_temps = 0.0
	_etape = 1
	Input.action_press("agir")


func _process(delta: float) -> bool:
	_n += 1
	if _n == 3:
		_p.nouvelle_partie(7)
	if _n < 8:
		return false
	_temps += delta
	match _etape:
		0:
			_etape = -1
			_lancer()
		1:
			if E.quantite("silex") >= 2 and _temps > 6.0 or _temps > 25.0:
				verifier(E.quantite("silex") >= 2, "touche tenue : il va prendre le silex")
				verifier(E.quantite("feuilles") == 1 and E.quantite("mure") == 1, "et laisse feuilles et mûres")
				T.tout()
				_temps = 0.0
				_etape = 2
		2:
			if E.quantite("feuilles") > 1 or _temps > 25.0:
				verifier(E.quantite("feuilles") > 1, "« tout » : il ramasse de nouveau les feuilles")
				Input.action_release("agir")
				E.tri_ramassage = ["silex"]
				_p.nouvelle_partie(8)
				verifier(E.tri_ramassage.is_empty(), "nouvelle partie : on ramasse tout")
				print("RÉUSSI" if _ok else "ÉCHOUÉ")
				quit(0 if _ok else 1)
	return false
