extends SceneTree
## Gênes trouvées en jouant la vraie partie au clavier, à la souris et au doigt (20/12) :
##  - au bord de l'eau, la soif basse, le bouton d'action boit au lieu de cueillir la berge ;
##  - le message « souffre de la chaleur » ne se répète pas d'une ombre à l'autre ;
##  - un lit de feuilles ne s'étend pas dans le gué ;
##  - les fiches de savoir n'affichent plus d'étoiles autour de l'italique (*Homo erectus*) ;
##  - une fiche de savoir s'ouvre sur son résumé, « Afficher plus » montre les détails (21/12).
## Usage : godot --headless --path . -s tests/test_conditions_reelles.gd

var _partie: Node
var _n := 0
var _ok := true
var E: Node
var D: Node


func _initialize() -> void:
	E = root.get_node("Etat")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	E.effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


## Un gué assez large : la berge y est hors de portée du lit de feuilles.
func _gue_pres(k: Node, depuis: Vector2) -> Vector2:
	for r in range(1, 160):
		for a in 24:
			var p: Vector2 = depuis + Vector2(cos(TAU * a / 24.0), sin(TAU * a / 24.0)) * r * 8.0
			var tout := true
			for d in [Vector2(28, 0), Vector2(-28, 0), Vector2(0, 28), Vector2(0, -28), Vector2(24, 2), Vector2(-24, 2), Vector2.ZERO]:
				if k.eau_a(p + d) != 3:
					tout = false
			if tout:
				return p
	return Vector2.INF


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 2000:
		print("ÉCHOUÉ (délai)")
		quit(1)
		return true
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 8:
		_partie.hud.fermer_panneau()
		var k: Node = _partie.monde
		var h: Node2D = _partie.humain
		var m: Dictionary = E.membre(h.membre_id)

		# 1. boire passe devant la cueillette quand la soif est basse
		var eau_def: Dictionary = D.objets["point_eau"]
		var baies := {"def": {"priorite_action": 0}}
		verifier(k.priorite_action(_faux(eau_def), {"eau": 90.0}) < 0.0, "désaltéré : boire reste après le reste")
		verifier(k.priorite_action(_faux(eau_def), {"eau": 25.0}) > 0.0, "assoiffé : boire passe devant tout")
		verifier(k.priorite_action(_faux(baies["def"]), {"eau": 25.0}) == 0.0, "la cueillette garde sa priorité")
		var gue := _gue_pres(k, h.position)
		verifier(gue != Vector2.INF, "un gué près du départ")
		if gue != Vector2.INF:
			k.suivre(gue, true)
			h.position = gue
			m["besoins"]["eau"] = 20.0
			var o: Node = _partie.objet_a_portee(h)
			verifier(o != null and str(o.def.get("action", "")) == "boire",
				"dans le gué, assoiffé : le bouton d'action boit (%s)" % (o.def.get("id", "") if o else "rien"))

			# 3. le lit de feuilles ne s'étend pas dans l'eau
			var lit: Dictionary = {}
			for r in D.recettes:
				if r["id"] == "etendre_lit_feuilles":
					lit = r
			verifier(not lit.is_empty(), "la recette du lit existe")
			E.inventaire["feuilles"] = 8
			var v: Dictionary = _partie.verifier_recette(lit)
			# là où la rivière est étroite, le jeu propose la rive la plus proche : au sec, ou pas de lit
			var ou: Vector2 = _partie._point_de_pose(lit)
			verifier(not v["ok"] if ou == Vector2.INF else k.eau_a(ou) == 0 and not _partie.camp.dans_l_eau(lit, ou),
				"au milieu du gué, jamais de lit dans l'eau (%s)" % (v["raison"] if ou == Vector2.INF else "sur la rive"))

		# 2. le ressenti de chaleur ne se redit pas avant rappel_s
		var c: Dictionary = D.climat["chaleur"]
		verifier(float(c.get("rappel_s", 0)) > 0.0, "la chaleur a un délai de rappel")
		E.temps_jeu = 1000.0
		verifier(E._rappel_permis("test:chaleur", c), "premier ressenti : dit")
		E.temps_jeu = 1010.0
		verifier(not E._rappel_permis("test:chaleur", c), "dix secondes plus tard : tu")
		E.temps_jeu = 1000.0 + float(c["rappel_s"]) + 1.0
		verifier(E._rappel_permis("test:chaleur", c), "après le délai : redit")

		# 4. italique des fiches
		var bb: String = _partie.hud._md_vers_bbcode("comme *Homo erectus* et **le feu**")
		verifier(bb.find("*") < 0, "plus d'étoiles dans la fiche : " + bb)
		verifier(bb.find("[i]Homo erectus[/i]") >= 0 and bb.find("[b]le feu[/b]") >= 0, "italique et gras rendus")

		# 5. une fiche s'ouvre sur son résumé ; le bouton déroule puis replie les détails
		var hud = _partie.hud
		hud.ouvrir_fiche("maitrise_feu")
		verifier(_bouton_fiche().text == "Afficher plus" and not _texte_fiche().contains("triangle"), "fiche ouverte : le résumé seul")
		_bouton_fiche().pressed.emit()
		verifier(_bouton_fiche().text == "Afficher moins" and _texte_fiche().contains("triangle"), "Afficher plus : tous les détails")
		_bouton_fiche().pressed.emit()
		verifier(_bouton_fiche().text == "Afficher plus" and not _texte_fiche().contains("triangle"), "Afficher moins : le résumé seul")
		_bouton_fiche().pressed.emit()
		hud.ouvrir_fiche("taille_silex")
		verifier(_bouton_fiche().text == "Afficher plus", "la fiche suivante s'ouvre de nouveau réduite")
		hud.fermer_panneau()

		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
		return true
	return false


## Bouton et texte de la fiche affichée (le contenu précédent attend encore d'être libéré).
func _bouton_fiche() -> Button:
	for b in _partie.hud._panneau.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion() and not b.get_parent().is_queued_for_deletion() and b.text.begins_with("Afficher"):
			return b
	return null


func _texte_fiche() -> String:
	return _bouton_fiche().get_parent().find_children("*", "RichTextLabel", true, false)[0].text


class Faux extends Node:
	var def: Dictionary


func _faux(def: Dictionary) -> Node:
	var f := Faux.new()
	f.def = def
	return f
