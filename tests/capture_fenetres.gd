extends SceneTree
## Capture de chaque fenêtre du jeu (vue de dessus), pour la validation visuelle.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_fenetres.gd -- dossier_sortie [largeur] [hauteur] [fenêtres…]
## « langue=en » (de, zh, ja) n'importe où : dans cette langue.
## Sans liste, capture : sac camp livre fabriquer arbre savoir fiche fiche_details menu aide commandes maj
## carte defaite. Écrit dossier_sortie/<fenêtre>.png. Avec « bronze » dans la liste : la partie
## est d'abord menée à l'âge du bronze (habillage métal et tissu) ; avec « classique », jusqu'à
## l'alphabet (Antiquité classique : marbre et terre cuite) ; avec « industriel », la machine à vapeur comprise ; avec « moderne » ou « futur », ces âges-là ; avec « medieval », jusqu'à
## l'imprimerie (âges intermédiaires : chêne, ferrures et enluminure).

const TOUTES := ["sac", "camp", "tribu", "livre", "fabriquer", "arbre", "savoir", "fiche", "fiche_details", "menu", "nouvelle", "aide",
	"commandes", "maj", "carte", "defaite", "deuil", "tri"]

var _partie: Node
var _n := 0
var _args: PackedStringArray
var _liste: Array = []
var _i := 0
var _bronze := false
var _classique := false
var _medieval := false
var _apres: Array = []                # âges appris en plus après l'imprimerie


func _initialize() -> void:
	_args = Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("langue=") and a != "vue3d")   # « langue=en » : dans cette langue
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	_liste = Array(_args.slice(3)) if _args.size() > 3 else TOUTES.duplicate()
	_bronze = "bronze" in _liste
	_liste.erase("bronze")
	_classique = "classique" in _liste
	_liste.erase("classique")
	var ages := ["industriel", "moderne", "futur"]
	for i in ages.size():
		if ages[i] in _liste:
			_apres = ["industriel", "moderne", "futurisme"].slice(0, i + 1)
			_liste.erase(ages[i])
	_medieval = not _apres.is_empty() or "medieval" in _liste
	_liste.erase("medieval")
	_classique = _classique or _medieval
	_bronze = _bronze or _classique
	if _liste.is_empty():
		_liste = TOUTES.duplicate()
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_fenetres.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _ouvrir(nom: String) -> void:
	var hud = _partie.hud
	hud.fermer_panneau()
	match nom:
		"savoir":
			hud._ouvrir("savoir", "vannerie")
		"fiche":
			hud.ouvrir_fiche("taille_silex")
		"fiche_details":
			hud.ouvrir_fiche("taille_silex")
			hud._fiche_depliee = true
			hud._remplir("taille_silex")
		"defaite":
			root.get_node("Etat").dernier_deces = {"id": 1, "nom": "Aka", "fin": "est mort de soif"}
			hud._ouvrir("defaite", "est mort de soif")
		"nouvelle":
			hud._ouvrir("nouvelle")
		"deuil":
			hud._ouvrir("deuil", {"id": 0, "nom": "Aka", "fin": "est mort de faim"})
		"carte":
			# une promenade (en boucle autour du départ) pour que la carte ait de quoi montrer
			var a = _partie.monde.atlas
			var h: Vector2 = _partie.humain.position
			for k in 160:
				var ang := k / 160.0 * TAU * 1.5
				var r := 40.0 + k * 3.2
				a.decouvrir(h + Vector2(cos(ang) * r * 2.2, sin(ang) * r) , true)
			hud.basculer("carte")
		_:
			hud.basculer(nom)


func _process(_delta: float) -> bool:
	_n += 1
	# rien n'est peint pendant qu'une fenêtre s'installe : seules les dernières images comptent (demande --fixed-fps 60)
	RenderingServer.render_loop_enabled = not ("vue3d" in OS.get_cmdline_user_args()) or _n < 3 or (_n >= 10 and (_n - 10) % 30 in [0, 27, 28, 29])
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 6:
		var t = root.get_node("Technologies")
		for id in ["taille_silex", "maitrise_feu", "travail_peaux", "cordes_fibres", "emmanchement", "abri_branches"]:
			t.etats[id]["etat"] = "maitrisee"
		for id in ["vannerie", "peche", "aiguille_os"]:
			t.etats[id]["etat"] = "eclairee"
		var e = root.get_node("Etat")
		e.ajouter({"bois": 3, "silex": 2, "fibres": 2, "baies": 4})
		if _bronze:
			var d = root.get_node("Donnees")
			for x in d.technologies:
				if x["id"] != "bronze" and t.epoque(x["id"]) < t.epoque("bronze"):
					t.etats[x["id"]]["etat"] = "maitrisee"
			t.etats["bronze"]["etat"] = "maitrisee"
			if _classique:
				for x in d.technologies:
					if int(x["il_y_a_ans"]) >= 2800 and t.epoque(x["id"]) >= t.epoque("bronze"):
						t.etats[x["id"]]["etat"] = "maitrisee"
			if _medieval:
				for x in d.technologies:
					if int(x["il_y_a_ans"]) >= 576 and t.epoque(x["id"]) >= t.epoque("bronze"):
						t.etats[x["id"]]["etat"] = "maitrisee"
			for x in d.technologies:
				if x["age"] in _apres:
					t.etats[x["id"]]["etat"] = "maitrisee"
			t.progression_changee.emit()
			e.ajouter({"bronze": 2, "hache_bronze": 1, "cassiterite": 1})
	if _n >= 10 and (_n - 10) % 30 == 0:
		if _i > 0:
			var img := root.get_texture().get_image()
			img.save_png("%s/%s.png" % [_args[0] if _args.size() > 0 else "user://", _liste[_i - 1]])
		if _i >= _liste.size():
			return true
		_ouvrir(_liste[_i])
		_i += 1
	return false
