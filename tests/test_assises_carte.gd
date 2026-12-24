extends SceneTree
## Bâtiments intégrés au paysage (demande d'Axel du 18/12) : sous chaque bâtiment du camp, une
## plaque de sol tassé dessinée dans la famille du terrain de la case ; des touffes au pied des
## murs ; rien sous un arbre ; un sentier foulé jusqu'au feu de la tribu, jamais dans l'eau ;
## l'assise revient à l'identique après la sauvegarde ; tous les dessins déclarés existent.
## Usage : godot --headless --path . -s tests/test_assises_carte.gd

var _partie: Node
var _n := 0
var _ok := true
var _hutte: Node = null
var _texture_hutte: Texture2D = null
var _flip := false


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 3000:
		print("ÉCHOUÉ (délai)")
		quit(1)
		return true
	var donnees = root.get_node("Donnees")
	if _n == 3:
		_partie.nouvelle_partie(7)
	var k: Node = _partie.monde if _n > 3 else null
	if _n == 8:
		_partie.hud.fermer_panneau()
		var a: Dictionary = donnees.carte.get("assises", {})
		verifier(not a.is_empty(), "réglages « assises » présents")
		# tous les dessins déclarés existent
		var manque := 0
		for f in a["familles"]:
			for w in a["tailles"]:
				for v in int(a["variantes"]):
					if not ResourceLoader.exists("res://assets/%s/%s_%d_%d.png" % [a["dossier"], f, w, v + 1]):
						manque += 1
			for v in int(a["touffes"]["variantes"]):
				if not ResourceLoader.exists("res://assets/%s/touffe_%s_%d.png" % [a["dossier"], f, v + 1]):
					manque += 1
			for v in int(a["sentiers"]["variantes"]):
				if not ResourceLoader.exists("res://assets/%s/sentier_%s_%d.png" % [a["dossier"], f, v + 1]):
					manque += 1
		verifier(manque == 0, "dessins d'assises, touffes et sentiers pour chaque terrain (%d manquants)" % manque)
		for t in k.gen.terrains:
			if t.get("franchissable", true):
				var fam := str(a.get("terrains", {}).get(t["id"], t["id"] if t["id"] in a["familles"] else a["famille_defaut"]))
				verifier(fam in a["familles"], "le terrain %s a une famille d'assise (%s)" % [t["id"], fam])
		var h: Node2D = _partie.humain
		var c: Vector2 = h.position
		var feu: Node = k.placer_objet("feu_tribu", c + Vector2(0, -40))
		_hutte = k.placer_objet("hutte_herbes", c + Vector2(-90, -70))
		var plaque: Sprite2D = _hutte.get_node_or_null("Assise")
		verifier(plaque != null and plaque.texture != null, "la hutte a son sol tassé")
		if plaque:
			_texture_hutte = plaque.texture
			_flip = plaque.flip_h
			var fam: String = k.terrain_assise(_hutte.position, a)
			verifier(plaque.z_index < 0 and not plaque.z_as_relative, "le sol tassé est dessiné sous les objets (z %d)" % plaque.z_index)
			verifier(plaque.texture.get_width() >= _hutte._largeur, "le sol tassé déborde du bâtiment (%d u pour %d u)" % [plaque.texture.get_width(), _hutte._largeur])
			print("terrain sous la hutte : famille %s" % fam)
		var touffes := 0
		for e in _hutte.get_children():
			if e is Sprite2D and e.name != "Assise":
				touffes += 1
		verifier(touffes == 2, "deux touffes au pied des murs (%d)" % touffes)
		verifier(feu.has_meta("assise"), "le feu de la tribu a son aire de terre battue")
		# un arbre n'a pas d'assise
		var arbre: Node = null
		for o in k._tous():
			if "def" in o and is_instance_valid(o) and o.def.get("categorie", "") == "arbre":
				arbre = o
				break
		verifier(_hutte.est_bati() and feu.est_bati() and not arbre.est_bati(), "ni la hutte ni le feu n'ont d'ombre, l'arbre garde la sienne")
		verifier(arbre != null and not arbre.has_meta("assise") and arbre.get_node_or_null("Assise") == null, "un arbre pousse sans sol tassé")
		return false
	if _n == 12:
		# sentiers (refaits en différé) : du bâtiment au feu, jamais dans l'eau
		var s = k._sentiers
		verifier(s != null and s.marques.size() > 4, "un sentier foulé relie la hutte au feu (%d bouts)" % (s.marques.size() if s else 0))
		var mouilles := 0
		if s:
			for m in s.marques:
				if k.eau_a(m[1]) != 0:
					mouilles += 1
		verifier(mouilles == 0, "aucun bout de sentier dans l'eau")
		# sauvegarde : l'assise revient à l'identique avec le bâtiment
		var d: Dictionary = k.vers_dict()
		var p: Vector2 = _hutte.position
		for o in k.places.duplicate():
			k.retirer_objet(o)
		k.depuis_dict(d)
		var revenu: Node = k.objet_place_proche("hutte_herbes", p, 2.0)
		var plaque2: Sprite2D = revenu.get_node_or_null("Assise") if revenu else null
		verifier(plaque2 != null and plaque2.texture == _texture_hutte and plaque2.flip_h == _flip, "après chargement, la même assise revient sous la hutte")
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
		return true
	return false
