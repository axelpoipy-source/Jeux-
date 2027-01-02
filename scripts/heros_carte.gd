extends Node2D
## Un membre de la tribu sur la carte vue de dessus. Celui que le joueur dirige marche dans les
## huit directions (clavier, manette) ou vers le point touché ; il contourne l'eau et les éléments
## solides en glissant le long, et exécute les gestes (ramasser, abattre, boire…).
## Les autres vivent seuls (demande d'Axel du 18/12) : ils suivent le meneur tant que la tribu n'a
## pas de feu, flânent autour du camp ensuite, boivent et mangent quand il le faut, et font la tâche
## qu'on leur a confiée (data/camp.json « taches ») : bois, cueillette, chasse, pierres, bâtir,
## cuisine, artisanat, culture.

const DansLEau := preload("res://scripts/dans_l_eau.gd")

var membre_id := 0
var carte: Node = null
var partie: Node = null
var sprite: AnimatedSprite2D = null
var vitesse := 56.0
var portee := 22.0
var selectionne := true
var court := false
var cible := Vector2(NAN, NAN)       # point où l'on marche (NAN : aucun)
var cible_objet: Node = null
var _geste_restant := 0.0
var geste_total := 0.0                 # durée du geste en cours, son nom et ce qu'il vise (lus par la vue en 3D)
var geste_voulu := ""
var geste_vers = null
var _geste_fin: Callable
var _enfant := false
var _epoque := ""                    # époque de son habit (scripts/tenues_epoque.gd)
var _feuille := ""                   # dessin porté en ce moment (data/sommeil.json « gens »)
var _tenue := ""
var _coiffe := ""                     # ce qu'il a sur la tête (scripts/coiffe.gd)
var _revoir_tenue := 0.0
var _cadences: Dictionary = {}       # animation -> [images par unité parcourue, fps]
var vue := ""                        # « face », « dos » ou « » (profil), voir FabriqueSprites.vue
var _bloque := 0.0
var _eau_dite := -100.0        # dernière fois qu'on a dit que l'eau est trop profonde
var _rng := RandomNumberGenerator.new()
var _reflexion := 0.0
var _charge := 0                     # gestes faits depuis le dernier retour au camp
var _boire_ici := false              # la marche en cours mène au bord de l'eau, pour boire
var _soif := -1.0                    # au camp : temps avant d'aller boire (data/camp.json « boire_au_camp »)
var _va_boire := false               # la marche en cours mène au point d'eau du camp
var _ancre := Vector2.INF            # d'où il n'a presque pas bougé…
var _sur_place := 0.0                # …et depuis combien de temps, en marchant
var _icone_tache: Texture2D = null
var _appele_par: Node2D = null       # le joueur qui l'a appelé pour cette chasse
var _renfort := 0.0              # temps restant à suivre le meneur pour une grosse chasse
var _tache_dessinee := ""
var _icone_manque: Texture2D = null  # ce qui lui manque (eau, nourriture…) quand sa vie baisse
var _manque_dessine := ""
var _suit := false                   # marche derrière le meneur (tribu sans feu)
var _couche := false                 # allongé pour dormir (voir _coucher)
var _sommeil: Sommeil = null         # la scène du dormeur : son ombre, son souffle et ses z
var _effet: Dictionary = {}          # effet visuel du geste en cours (data/effets.json)
var _effet_vers = null
var _effet_attente := 0.0
var _vers_pas := 0.0                 # distance parcourue depuis la dernière empreinte
var _pied := 1.0                     # pied gauche, pied droit
var inaccessibles: Dictionary = {}   # objet -> temps de jeu jusqu'auquel on ne le vise plus (coincé)
var _sources: Dictionary = {}        # animation -> [feuille, ligne] (pour retrouver le suivi de la main)
var _outil_main: Sprite2D = null     # l'outil tenu, dessiné dans la main pendant le geste
var _outil_anim := ""                # animation de corps jouée avec l'outil en main
var _outil_suivi: Array = []         # images du mouvement (scripts/outillage.gd)
var _outil_mvt: Dictionary = {}      # réglages du mouvement joué
var _outil_image := -1               # dernière image vue (pour faire partir la flèche une fois par coup)
var _fils: Outillage.Fils = null     # corde de l'arc, ligne à pêcher
var _decale := false                 # le corps avance avec le coup (sprite.offset)
var _offset_pose := Vector2.ZERO
var _outil_id := ""
var distant := false                 # dirigé depuis un autre appareil (scripts/ensemble.gd)
var couleur_joueur := ""             # couleur de palette de la plume du joueur qui le dirige
var nom_joueur := ""                   # écrit au-dessus de sa plume, chez les autres joueurs
var _reseau: Dictionary = {}         # dernière position reçue


func configurer(k: Node, p: Node, id: int, pos: Vector2) -> void:
	carte = k
	partie = p
	membre_id = id
	var perso: Dictionary = Donnees.personnage
	vitesse = float(perso.get("vitesse_px_s", 56))
	portee = float(perso.get("portee_action_px", 22))
	position = pos
	_rng.seed = hash([Etat.graine, "villageois", id])
	_reflexion = _rng.randf_range(0.2, 1.0)
	var soif: Array = Donnees.camp.get("travail", {}).get("boire_au_camp", {}).get("premiere_s", [0, 0])
	_soif = _rng.randf_range(float(soif[0]), float(soif[1]))
	mettre_a_jour_apparence()
	Etat.equipement_change.connect(func(): _revoir_tenue = 0.0)      # ce qu'on enfile se voit aussitôt


## Feuille du membre selon son âge et le vêtement porté (même règle que la vue de côté).
func mettre_a_jour_apparence() -> void:
	var m := Etat.membre(membre_id)
	if m.is_empty():
		return
	var enfant := not Etat.est_adulte(m)
	var tenue := Etat.vetement_porte(m)
	var epoque := TenuesEpoque.de_l_habit(tenue, TenuesEpoque.actuelle())
	var coiffe := Etat.coiffe_portee(m)
	if sprite != null and enfant == _enfant and tenue == _tenue and epoque == _epoque and coiffe == _coiffe:
		return
	_epoque = epoque
	_coiffe = coiffe
	_enfant = enfant
	_tenue = tenue
	var pop: Dictionary = Donnees.population
	var decl: Dictionary = Donnees.personnage["sprite"].duplicate(true)
	var v: Variant = pop["variante_enfant"] if enfant else pop["variantes"][int(m["variante"]) % pop["variantes"].size()]
	if v is Dictionary and v.has("tenues"):
		v = TenuesEpoque.choisir(v["tenues"], tenue, epoque)
	if v is Dictionary:
		decl = v.duplicate(true)
	else:
		decl["feuille"] = v
	_feuille = str(decl["feuille"])
	_cadences = FabriqueSprites.cadences(decl)
	_sources = FabriqueSprites.sources(decl)
	_outil_anim = ""
	_decale = false
	var ancien := sprite
	sprite = FabriqueSprites.creer(decl, true)
	sprite.material = Apparence.materiau_membre(m, not enfant, epoque, tenue)
	Coiffe.poser(sprite, decl, coiffe)
	if ancien:
		sprite.flip_h = ancien.flip_h
		ancien.queue_free()
	add_child(sprite)
	sprite.frame_changed.connect(_maj_outil_main)       # l'outil suit la main sans une image de retard
	sprite.play(_nom_repos())
	if _sommeil:
		_sommeil.rhabiller()


func feuille() -> String:
	return _feuille


func peut_travailler() -> bool:
	var m := Etat.membre(membre_id)
	return not m.is_empty() and Etat.est_adulte(m)


# ------------------------------------------------------------------ chasse et combat
var allure_vue := 0.0                # vitesse réelle, lissée : les bêtes entendent celui qui court
var _pos_vue := Vector2.INF
var _traque_s := 0.0                 # temps passé à poursuivre sans porter de coup
var _elan := false                   # il a bondi : plus la peine d'approcher doucement
var _allure := 1.0                   # part de la marche pendant l'approche
var _coups: Array = []               # [temps avant le départ du coup, temps de vol, action]
var _fente: Node2D = null            # la bête vers laquelle il se fend en frappant
var _fente_px := 0.0
var _visee: Node2D = null            # la bête suivie, l'arc bandé
var _recul_dir := Vector2.ZERO       # bousculé : il recule un instant
var _recul_s := 0.0


## action part à l'instant « depart » du geste commencé, et arrive « vol » secondes plus tard (flèche).
func au_moment(depart: float, vol: float, action: Callable) -> void:
	_coups.append([depart, vol, action])


## Pendant qu'il arme son coup, il avance encore vers la bête jusqu'à distance px.
func se_fendre(o: Node2D, distance: float) -> void:
	_fente = o
	_fente_px = distance


## Arc bandé, il suit la bête des yeux : le trait part vers l'endroit où elle est.
func viser(o: Node2D) -> void:
	_visee = o


func _suivre_les_coups(delta: float) -> void:
	if _visee != null and (not is_instance_valid(_visee) or _coups.is_empty() or _coups[0][0] <= 0.0):
		_visee = null
	if _visee != null:
		_effet_vers = _visee.position
	for c in _coups.duplicate():
		if c[0] > 0.0:
			c[0] -= delta
			if c[0] > 0.0:
				continue
		else:
			c[1] -= delta
		if c[1] <= 0.0:
			_coups.erase(c)
			_traque_s = 0.0
			c[2].call()
	if _fente != null:
		if _coups.is_empty() or not is_instance_valid(_fente):
			_fente = null
			return
		var vers: Vector2 = (partie.la_ou_on_la_voit(_fente) if partie != null and partie.has_method("la_ou_on_la_voit") and partie.humain == self else _fente.position) - position
		if vers.length() > _fente_px:
			var p := position + vers.normalized() * vitesse * 1.6 * delta
			if carte.libre(p, 4.0, self):
				position = p


## Le coup est parti : pousser la manette ou marcher au clavier rend la main sans attendre la fin du geste.
func _se_degager() -> bool:
	if not _fente_possible or not _coups.is_empty() and _coups[0][0] > 0.0:
		return false
	var veut: bool = InputMap.has_action("haut") and not (partie != null and partie.get("vue_haute") == true) \
		and Input.get_vector("gauche", "droite", "haut", "bas") != Vector2.ZERO
	var j: Control = partie.joystick if partie and "joystick" in partie else null
	if not veut and not (j and j.direction != Vector2.ZERO):
		return false
	_geste_restant = 0.0
	_geste_fin = Callable()
	_fente_possible = false
	sprite.speed_scale = 1.0
	sprite.play(_nom_repos())
	_maj_outil_main()
	return true


var _fente_possible := false         # le geste en cours est un coup d'arme


var _cueillette := false             # le dernier geste commencé ramasse ou cueille


static func _se_cueille(o: Node) -> bool:
	return is_instance_valid(o) and str(o.def.get("action", "")) in TriRamassage.gestes()


## Il ramasse ou cueille, ou va le faire.
func cueille() -> bool:
	return (occupe() and _cueillette) or _se_cueille(cible_objet)


## Laisse là son geste ou sa marche.
func interrompre() -> void:
	if occupe() and not _couche:
		_geste_restant = 0.0
		_geste_fin = Callable()
		_coups = _coups.filter(func(x): return x[0] <= 0.0)
		sprite.speed_scale = 1.0
		sprite.play(_nom_repos())
		_maj_outil_main()
	_lever()
	annuler()


## Mordu ou bousculé : un pas en arrière, il rougit, son geste est interrompu.
func encaisser(depuis: Vector2) -> void:
	var c := Chasse.reglages("blesse")
	if not distant:
		interrompre()
		_recul_dir = (position - depuis).normalized()
		_recul_s = float(c.get("recul_s", 0.14))
	modulate = Color(1.0, 0.45, 0.4)
	create_tween().tween_property(self, "modulate", Color.WHITE, float(c.get("rougit_s", 0.35)))


## Approche d'une bête (data/chasse.json « poursuite ») : à pas lents tant qu'elle ne se doute de rien,
## puis il bondit, et la suit si elle détale. Faux : elle l'a semé, il renonce.
func _traquer(o: Node2D, delta: float) -> bool:
	var c := Chasse.reglages("poursuite")
	var d := position.distance_to(o.position)
	# tant qu'elle ne fuit pas, il prend son temps : l'approche peut être longue
	_traque_s += delta if o.fuit() or not selectionne else delta * 0.25
	if not o.abattue and (d > float(c.get("abandon_px", 260)) or _traque_s > float(c.get("abandon_s", 14.0))):
		annuler()
		_derniere_proie = null         # la même bête, visée de nouveau, se chasse avec un souffle neuf
		sprite.play(_nom_repos())
		if selectionne:
			if partie and partie.hud:
				partie.hud.phrase_au_dessus(str(Donnees.chasse.get("message_semee", "")), self)
		else:
			inaccessibles[o] = Etat.temps_jeu + 40.0
			_liberer()
		return false
	_allure = 1.0
	if o.abattue:
		court = false
		return true
	var arme := Chasse.arme(o.def, selectionne)
	if o.fuit() or Chasse.est_predateur(o.def) or (selectionne and not Chasse.arme_de_jet(arme) \
			and d <= Chasse.portee_coup(o, selectionne) + float(c.get("elan_px", 26))):
		_elan = true
	court = _elan
	if not court and selectionne:
		var alerte := float(o.def.get("comportement", {}).get("craintif", {}).get("alerte_px", 80))
		if d < alerte * float(Chasse.reglages("approche").get("marche", 0.8)) + 12.0:
			_allure = float(c.get("allure_lente", 0.55))
	return true


func liberer_apres_chasse() -> void:
	_liberer()


## Où en est le geste, de 0 à 1.
func geste_part() -> float:
	return clampf(1.0 - _geste_restant / maxf(geste_total, 0.05), 0.0, 1.0)


func occupe() -> bool:
	return _geste_restant > 0.0


func annuler() -> void:
	cible = Vector2(NAN, NAN)
	cible_objet = null
	court = false


func aller_vers(p: Vector2, en_courant := false) -> void:
	if occupe():
		return
	_boire_ici = false
	cible_objet = null
	cible = p
	court = en_courant


func aller_agir(o: Node, en_courant := false) -> void:
	if occupe():
		return
	if selectionne:
		Creatif.s_outiller(o)
	_boire_ici = false
	_va_boire = false
	if o != _derniere_proie:
		_derniere_proie = o
		_traque_s = 0.0
	_elan = false
	_allure = 1.0
	cible_objet = o
	cible = o.position
	court = en_courant


var _derniere_proie: Node = null


static func anim_geste(def: Dictionary) -> String:
	if def.has("minage"):
		# le geste suit l'outil vraiment tenu (galet percuteur, pic de pierre, pic en bois de cerf)
		var a: String = Minage.outil(true, def).get("anim", "")
		if a != "":
			return a
	var g: Dictionary = Donnees.personnage.get("gestes", {})
	for c in [def.get("id", ""), def.get("categorie", ""), def.get("action", "")]:
		if g.has(c):
			return g[c]
	return "action"


## Geste de duree secondes (0 : aucun, l'effet est immédiat) ; fin est appelé à la fin. vers : point regardé.
func geste(duree: float, fin: Callable, vers = null, anim := "action") -> void:
	if anim == "dormir" and nage:
		Etat.refuser_pour("nage_dormir")
		return
	annuler()
	_lever()
	_avancer_corps(Vector2.ZERO)
	if duree <= 0.0:          # rien à faire que d'être là (entrer dans une grotte)
		if fin.is_valid():
			fin.call()
		return
	_geste_restant = maxf(0.05, duree)
	geste_total = _geste_restant
	geste_voulu = anim
	geste_vers = vers
	_geste_fin = fin
	_effet = Effets.du_geste(anim)
	_effet_vers = vers
	_effet_attente = float(_effet.get("decalage_s", 0.3))
	if anim == "dormir":
		Sons.geste(self, anim)
		_coucher(vers, _geste_restant)
		return
	sprite.speed_scale = 1.0
	var tenu := _geste_outille(anim, vers)
	if tenu != "":
		# un nombre entier de coups : le dernier s'achève avec le geste
		var un := float(_outil_mvt["duree"])
		var allure := maxf(1.0, round(duree / un)) * un / duree
		sprite.speed_scale = allure
		sprite.play(tenu)
		var impact := float(_outil_mvt.get("impact", 0.3)) / allure
		Sons.geste(self, anim, impact, un / allure, _outil_id)
		if not _effet.is_empty():
			_effet = _effet.duplicate()
			_effet["cadence_s"] = un / allure
			_effet_attente = impact
		_maj_outil_main()
		return
	Sons.geste(self, anim)
	if not sprite.sprite_frames.has_animation(anim):
		anim = Donnees.personnage.get("gestes", {}).get("_repli", {}).get(anim, "action")
	if not sprite.sprite_frames.has_animation(anim):
		anim = "action"
	# on se tourne vers ce qu'on touche : de face, de dos, ou de profil si la vue n'a pas ce geste
	vue = ""
	if vers is Vector2:
		var d: Vector2 = vers - position
		vue = FabriqueSprites.vue(d, "")
		if vue != "" and FabriqueSprites.nom(sprite, anim, vue) == anim:
			vue = ""
		if vue == "" and absf(d.x) > 1.0:
			sprite.flip_h = d.x < 0.0
	sprite.speed_scale = 1.0
	sprite.play(FabriqueSprites.nom(sprite, anim, vue))
	_maj_outil_main()


# ------------------------------------------------------------------ outil en main
## Demande d'Axel (20/12, puis 23/12 pour la lance et tous les outils) : on se sert VISIBLEMENT de
## l'outil qu'on tient, chacun à sa façon. Si l'outil sert à ce geste (data/outils_en_main.json
## « animations »), on joue son mouvement (scripts/outillage.gd) et l'outil est dessiné dans la main
## image par image. Un villageois prend le meilleur outil de la barre, comme pour travailler.
## Renvoie le nom de cette animation, ou "" (geste ordinaire : mains nues, enfant).
func _geste_outille(anim: String, vers) -> String:
	_outil_anim = ""
	var cfg = Donnees.outils_en_main.get("animations", {}).get(anim)
	if not (cfg is Dictionary):
		return ""
	var action := str(cfg.get("geste", ""))
	var id := Etat.en_main_pour(action) if selectionne else Etat.outil_pour(action)
	var mvt := Outillage.mouvement(anim, id)
	if mvt == "":
		return ""
	var v := ""
	var flip := sprite.flip_h
	if vers is Vector2:
		var d: Vector2 = vers - position
		v = FabriqueSprites.vue(d, "")
		if v == "" and absf(d.x) > 1.0:
			flip = d.x < 0.0
	if not _animation_outillee(Outillage.nom_anim(mvt, v), id):
		return ""
	vue = v
	sprite.flip_h = flip
	return _outil_anim


## Prépare le mouvement (nom d'animation de scripts/outillage.gd) et l'outil id à dessiner dans la
## main ; faux si la feuille n'a pas les attitudes. Sert aussi au personnage d'un autre joueur
## (_suivre_reseau).
func _animation_outillee(nom: String, id: String) -> bool:
	var mv := Outillage.lire_nom(nom)
	var src: Array = _sources.get(FabriqueSprites.nom(sprite, "idle", mv[1]), [])
	if Outillage.dessin(id).is_empty() or src.is_empty():
		return false
	var images := Outillage.preparer(sprite, src[0], mv[0], mv[1])
	if images.is_empty():
		return false
	_outil_anim = nom
	_outil_suivi = images
	_outil_mvt = Outillage.reglages(mv[0])
	_outil_image = -1
	_dessiner_tenu(id)
	return true


## Prépare l'image de ce qu'on tient : un outil tourné (data/outils_en_main.json « outils »), sinon
## l'icône de la ressource (baies, torche, bois…).
func _dessiner_tenu(id: String) -> void:
	if _outil_id == id and _outil_main != null:
		return
	_outil_id = id
	if _outil_main == null:
		_outil_main = Sprite2D.new()
		_outil_main.z_index = 1
		add_child(_outil_main)
	var od: Dictionary = Donnees.outils_en_main.get("outils", {}).get(id, {})
	if od.is_empty():
		var chemin := Donnees.icone_ressource(id)
		_outil_main.texture = Donnees.texture(chemin) if chemin != "" else null
		return
	var at := AtlasTexture.new()
	at.atlas = Donnees.texture(str(od["feuille"]))
	_outil_main.texture = at


## Hors des gestes : ce qu'on a en main (case choisie de la barre) se voit au repos, à la marche et
## à la course. Renvoie faux s'il n'y a rien à montrer (mains nues, couché, en bateau…).
func _montrer_tenu() -> bool:
	if sprite == null or _couche or (occupe() and not distant):
		return false
	var id: String = str(_reseau.get("outil", "")) if distant else (Etat.en_main() if selectionne else "")
	if id == "" or not Donnees.ressources.has(id):
		return false
	var src: Array = _sources.get(String(sprite.animation), [])
	if src.is_empty():
		return false
	var suivi: Array = Donnees.outils_en_main.get("repos", {}).get(TenuesEpoque.origine(src[0]), {}).get(str(src[1]), [])
	var eau := get_node_or_null("DansLEau")
	if sprite.frame >= suivi.size() or (eau != null and str(eau.bateau) != ""):
		return false
	_dessiner_tenu(id)
	var reg: Dictionary = Donnees.outils_en_main.get("reglages", {})
	var angle := float(reg.get("angles_repos", {}).get(id, reg.get("angle_repos", -60)))
	var im := {"x": suivi[sprite.frame][0], "y": suivi[sprite.frame][1], "angle": angle, "corde": 0.0, "ligne": 0.0, "trait": NAN}
	_poser_dans_la_main(im)
	return true


## Place l'outil dans la main d'après l'image en cours : pendant un geste outillé, ou au repos.
func _maj_outil_main() -> void:
	var actif := _outil_anim != "" and sprite != null and sprite.animation == _outil_anim and sprite.frame < _outil_suivi.size() \
			and (distant or occupe() and (not selectionne or Etat.en_main() == _outil_id))
	var elan: Vector2 = _outil_suivi[sprite.frame]["corps"] if actif else Vector2.ZERO
	var cote := _vers_le_cote(elan)
	_avancer_corps(elan + cote)
	if not actif and _montrer_tenu():
		_outil_main.visible = true
		_outil_main.show_behind_parent = false
		_fils.show_behind_parent = false
		return
	if _outil_main == null:
		return
	_outil_main.visible = actif
	if not actif:
		if _fils:
			_fils.visible = false
		return
	var im: Dictionary = _outil_suivi[sprite.frame]
	if cote != Vector2.ZERO:
		im = im.duplicate()
		im["x"] += cote.x
	_outil_main.visible = not im["cache"]
	# de dos, une arme pointée devant soi passe derrière le corps
	_poser_dans_la_main(im)
	_outil_main.show_behind_parent = vue == "dos" and _outil_mvt.get("devant", false)
	_fils.show_behind_parent = _outil_main.show_behind_parent
	_faire_partir()


## De face et de dos, la cible est rarement droit devant : en portant son coup, le corps se penche vers
## elle, pour que l'outil touche le tronc ou le rocher.
func _vers_le_cote(elan: Vector2) -> Vector2:
	var pas := Outillage.sens(vue)
	if vue == "" or elan.dot(pas) <= 0.0 or distant or not (_effet_vers is Vector2):
		return Vector2.ZERO
	var max_px := float(Donnees.outils_en_main["reglages"].get("penche_px", 6.0))
	var d := clampf(_effet_vers.x - position.x, -max_px, max_px) * minf(1.0, elan.length() / 1.4)
	return Vector2(-d if sprite.flip_h else d, 0.0)


## Le corps suit le coup : il se fend vers la cible puis revient.
func _avancer_corps(d: Vector2) -> void:
	if d == Vector2.ZERO:
		if _decale:
			_decale = false
			sprite.offset = _offset_pose
		return
	if not _decale:
		_decale = true
		_offset_pose = sprite.offset
	sprite.offset = _offset_pose + Vector2(-d.x if sprite.flip_h else d.x, d.y)


## Flèche, sagaie, filet : ils partent une fois par coup, à l'instant déclaré (« part »).
func _faire_partir() -> void:
	var part: Dictionary = _outil_mvt.get("part", {})
	var avant := _outil_image
	_outil_image = sprite.frame
	if part.is_empty():
		return
	if _outil_image < avant:
		avant = -1
	var i := int(float(part["t"]) / float(_outil_mvt["duree"]) * _outil_suivi.size())
	if avant < i and _outil_image >= i:
		Outillage.envoyer(get_parent(), str(part["quoi"]), position + _outil_main.position, _point_vise(float(part.get("hauteur", 0.0))))


## Le point travaillé par le geste, à hauteur unités du sol ; devant soi si on ne le connaît pas.
func _point_vise(hauteur := 0.0) -> Vector2:
	var devant := Outillage.sens(vue) * 40.0
	if sprite.flip_h:
		devant.x = -devant.x
	return (_effet_vers if _effet_vers is Vector2 and not distant else position + devant) - Vector2(0, hauteur)


## im : l'image du mouvement (x, y : la main, en unités du monde depuis l'origine du sprite).
func _poser_dans_la_main(im: Dictionary) -> void:
	Outillage.orienter(_outil_main, _outil_id, float(im["angle"]), sprite.flip_h)
	_outil_main.position = sprite.position + Vector2(-float(im["x"]) if sprite.flip_h else float(im["x"]), float(im["y"]))
	if _fils == null:
		_fils = Outillage.Fils.new()
		_fils.z_index = 1
		add_child(_fils)
	var quoi := str(_outil_mvt.get("part", {}).get("quoi", ""))
	_fils.montrer(_outil_id, im, _outil_main.position, _point_vise() - position, sprite.flip_h,
		Donnees.outils_en_main.get("projectiles", {}).get(quoi, {}))


## La recette en cours a son propre effet (allumer un feu : étincelles du kit d'allumage).
func effet_recette(id: String) -> void:
	var e := Effets.du_geste("", id)
	if not e.is_empty():
		_effet = e
		_effet_attente = float(e.get("decalage_s", 0.3))


## Particules du geste en cours, à chaque coup, au point travaillé (data/effets.json « gestes »).
func _effet_du_geste(delta: float) -> void:
	if _effet.is_empty() or carte == null or carte.effets == null:
		return
	_effet_attente -= delta
	if _effet_attente > 0.0:
		return
	_effet_attente += maxf(0.1, float(_effet.get("cadence_s", 0.5)))
	var p := position
	if _effet.has("devant_px") or not (_effet_vers is Vector2):
		p += Vector2(-1.0 if sprite.flip_h else 1.0, 0) * float(_effet.get("devant_px", 6))
	else:
		p = (_effet_vers as Vector2).lerp(position, float(_effet.get("vers_acteur", 0.3)))
	carte.effets.emettre(str(_effet.get("effet", "")), p, p - (_effet_vers if _effet_vers is Vector2 else position))


## Taille de l'image du personnage, en unités du monde.
func _taille() -> Vector2:
	var t: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame) if sprite.sprite_frames else null
	return t.get_size() if t else Vector2(16, 26)


## Dormir (demande d'Axel du 23/12) : il s'agenouille au lit (vers), se couche sur le côté et respire,
## ou se blottit par terre ; scripts/sommeil.gd joue la scène. duree : temps de sommeil, réveil compris.
func _coucher(vers, duree := INF) -> void:
	var lit: Node2D = _lit_sous(vers if vers is Vector2 else position)
	var reglage: Dictionary = Donnees.sommeil.get("lits", {}).get(lit.def.get("id", ""), {}) if lit else {}
	if vers is Vector2 and not reglage.get("dedans", false):
		position = vers + Vector2(0, 1)       # un rien devant le lit pour être dessiné par-dessus
	_couche = true
	vue = ""
	_maj_outil_main()
	_sommeil = Sommeil.new()
	add_child(_sommeil)
	_sommeil.commencer(self, lit, reglage, duree)
	queue_redraw()


## L'objet où l'on dort, posé en p (déduit de la place : un autre appareil n'envoie que la position).
func _lit_sous(p: Vector2) -> Node2D:
	if carte == null:
		return null
	for o in carte.places:
		if is_instance_valid(o) and o.def.get("effet_besoins", {}).has("sommeil") \
				and o.position.distance_to(p) <= float(Donnees.sommeil.get("rayon_lit_px", 3.0)):
			return o
	return null


func dort() -> bool:
	return _couche


func _lever() -> void:
	if not _couche:
		return
	_couche = false
	if _sommeil:
		_sommeil.finir()
		_sommeil = null
	sprite.speed_scale = 1.0
	queue_redraw()


## Liseré clair autour du personnage dirigé, quand un feuillage le couvre ou la nuit : il se dessine
## par-dessus le décor, on ne perd jamais son personnage (data/carte/generation.json « lisere »).
var cache_a := -100                  # dernière image où un grand élément le cachait
var _lisere: Sprite2D = null
var _force_lisere := 0.0
const ShaderLisere := preload("res://assets/shaders/lisere.gdshader")


func _maj_lisere(delta: float) -> void:
	var conf: Dictionary = Donnees.carte.get("lisere", {})
	var force := 0.0
	if carte and carte.heros == self and visible and sprite.visible:
		if Engine.get_process_frames() - cache_a <= 2:
			force = float(conf.get("cache", 0.0))
		elif Etat.est_nuit():
			force = float(conf.get("nuit", 0.0))
	if _lisere == null:
		if force <= 0.0:
			return
		_lisere = Sprite2D.new()
		_lisere.centered = false
		_lisere.z_index = 1
		_lisere.material = ShaderMaterial.new()
		_lisere.material.shader = ShaderLisere
		_lisere.material.set_shader_parameter("couleur", Donnees.couleur(str(conf.get("couleur", "sable_3"))))
		add_child(_lisere)
	_force_lisere = move_toward(_force_lisere, force, delta * 3.0)
	_lisere.visible = _force_lisere > 0.01
	_poser_lisere.call_deferred()


## Le liseré épouse l'image montrée, une fois tout bougé (d'où l'appel différé) : posé plus tôt, il
## gardait la pose d'avant, à côté du personnage (critique du 23/12, coups de hache et de pic).
func _poser_lisere() -> void:
	if _lisere == null or sprite == null or not _lisere.visible:
		return
	var at := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame) as AtlasTexture
	if at == null:
		return
	_lisere.texture = at
	_lisere.offset = sprite.offset
	_lisere.transform = sprite.transform
	_lisere.flip_h = sprite.flip_h
	_lisere.material.set_shader_parameter("force", _force_lisere)
	var t := at.atlas.get_size()
	_lisere.material.set_shader_parameter("cadre", Vector4(at.region.position.x / t.x, at.region.position.y / t.y,
		at.region.end.x / t.x, at.region.end.y / t.y))


func _process(delta: float) -> void:
	if sprite == null:
		return
	if carte and carte.heros == self:
		delta = Cadence.pas(delta)
	_sans_pas += delta
	_sans_cote += delta
	_maj_lisere(delta)
	if carte and carte.heros == self and Engine.get_process_frames() % 6 == 0:
		for o in carte.autour(position, 200.0):
			if o.has_method("surveiller_personnage"):
				o.surveiller_personnage()
	_revoir_tenue -= delta
	if _revoir_tenue <= 0.0:
		_revoir_tenue = 1.0
		mettre_a_jour_apparence()
		_maj_icone_tache()
	_maj_manque()
	if carte and carte.effets and not _couche:
		carte.effets.souffler(self, delta, _taille().x, _taille().y, sprite.flip_h)
	if delta > 0.0:
		var vu := position.distance_to(_pos_vue) / delta if _pos_vue.x != INF else 0.0
		allure_vue = lerpf(allure_vue, minf(vu, 300.0), 1.0 - exp(-10.0 * delta))
	_pos_vue = position
	if carte != null:
		_maj_nage()
	if distant:
		_suivre_reseau(delta)
		return
	if carte != null:
		_monter_et_tomber(delta)
		if nage:
			_porte_par_le_courant(delta)
	_soif -= delta
	if not _coups.is_empty() or _fente != null:
		_fente_possible = true
		_suivre_les_coups(delta)
	if _recul_s > 0.0:
		_recul_s -= delta
		var rc := Chasse.reglages("blesse")
		var q := position + _recul_dir * float(rc.get("recul_px", 10)) / maxf(0.01, float(rc.get("recul_s", 0.14))) * delta
		if carte.libre(q, 4.0, self):
			position = q
		return
	if not occupe():
		_maj_outil_main()
	if occupe() and selectionne and _se_degager():
		pass
	if occupe():
		_geste_restant -= delta
		_effet_du_geste(delta)
		_maj_outil_main()
		if _geste_restant <= 0.0:
			_geste_restant = 0.0
			_fente_possible = false
			_lever()
			sprite.play(_nom_repos())
			_maj_outil_main()
			var f := _geste_fin
			_geste_fin = Callable()
			if f.is_valid():
				f.call()
		return
	if not selectionne and carte.ames != null and carte.ames.tenir(self, delta):
		return
	if selectionne:
		if _commandes(delta):
			return
	elif _renfort > 0.0 and partie and partie.humain:
		# appelé pour une grosse chasse : il suit le meneur, même loin du camp
		_renfort -= delta
		_suivre_meneur(delta)
		return
	elif partie and partie.feu_tribu() == null and not _boire_ici and (is_nan(cible.x) or _suit) \
			and (tache() == "libre" or not peut_travailler()):
		# sans feu de tribu, on marche en file derrière le meneur ; les besoins passent avant
		_reflexion -= delta
		if _reflexion <= 0.0:
			_reflexion = 1.0
			_suit = false
			cible = Vector2(NAN, NAN)
			_decider()
			if not is_nan(cible.x) or occupe():
				return
		_suivre_meneur(delta)
		return
	elif is_nan(cible.x):
		_reflexion -= delta
		if _reflexion <= 0.0:
			var pause: Array = Donnees.camp.get("travail", {}).get("pause_s", [0.6, 1.6])
			_reflexion = _rng.randf_range(float(pause[0]), float(pause[1]))
			_decider()
	_vers_la_cible(delta)


## Clavier et manette du membre dirigé. Renvoie vrai si l'image est prise.
var pousse := Vector2.ZERO           # où le joueur pousse son personnage (clavier, manette) ; nul sinon


## Mode créatif : le clavier et la manette mènent la caméra, lui attend.
func camera_libre() -> bool:
	return carte != null and carte.en_3d() and carte.vue3d.regard.libre


func _commandes(delta: float) -> bool:
	pousse = Vector2.ZERO
	# clavier : huit directions
	var dir := Vector2.ZERO
	if InputMap.has_action("haut"):
		dir = Vector2.ZERO if partie != null and (partie.get("vue_haute") == true or camera_libre() or partie.hud != null and partie.hud.trace.actif and not partie.par_ses_yeux()) else Input.get_vector("gauche", "droite", "haut", "bas")
	if carte.en_3d():
		dir = carte.vue3d.tourner(dir)
	if dir != Vector2.ZERO:
		annuler()
		pousse = dir.normalized()
		court = InputMap.has_action("courir") and Input.is_action_pressed("courir")
		_marcher(dir.normalized(), delta)
		return true
	# manette virtuelle (téléphone) : la poussée règle l'allure, au bord on court
	var j: Control = partie.joystick if partie and "joystick" in partie else null
	if j and j.direction != Vector2.ZERO and not camera_libre():
		annuler()
		var jd: Vector2 = carte.vue3d.tourner(j.direction) if carte.en_3d() else j.direction
		pousse = jd.normalized()
		var f: float = j.direction.length()
		court = f >= float(Donnees.joystick.get("course_au_dela", 0.92))
		_marcher(jd.normalized(), delta, INF, 1.0 if court else clampf(f / 0.9, 0.35, 1.0))
		return true
	# en 3D, celui qui courait fait encore quelques pas en ralentissant : personne ne s'arrête net en pleine course
	if carte.en_3d() and is_nan(cible.x) and _allure_3d > float(Donnees.vue3d["demarche"]["au_pas"]) and _sans_pas < maxf(0.25, delta * 2.5) \
			or en_l_air and _allure_3d > 0.0:
		_marcher(_dernier_sens, delta, INF, 0.0)
		return true
	return false


## Marche vers la cible (point ou objet), et action à l'arrivée.
func _vers_la_cible(delta: float) -> void:
	if cible_objet != null and (not is_instance_valid(cible_objet) or not cible_objet.est_interactif()):
		annuler()
	if not is_nan(cible.x):
		if cible_objet != null:
			cible = cible_objet.position
			var arret: float = maxf(portee, cible_objet.portee()) * 0.8 + cible_objet.emprise() + 2.0
			_allure = 1.0
			if Chasse.a_traquer(cible_objet, selectionne):
				if not _traquer(cible_objet, delta):
					return
				arret = Chasse.portee_coup(cible_objet, selectionne) * 0.92
			if position.distance_to(cible) <= arret:
				var o := cible_objet
				annuler()
				sprite.play(_nom_repos())
				_agir(o)
				return
		# par le pont si l'eau barre la route, par la porte si c'est un mur
		var etape: Vector2 = carte.enceinte.vers(self, _etape(cible, delta))
		var vers := cible - position
		if etape != cible:
			vers = etape - position
		elif vers.length() < 1.5:
			annuler()
			sprite.play(_nom_repos())
			_arrive()
			return
		var avant := position
		if cible_objet == null or not Chasse.a_traquer(cible_objet, selectionne):
			_reste_m = position.distance_to(cible) / 16.0 - 0.8
		_marcher(vers.normalized(), delta, vers.length(), _allure if cible_objet != null else 1.0)
		# coincé contre un obstacle : on agit si l'objet est assez près, sinon on renonce
		var pietine := not selectionne and _pietine(delta)
		if position.distance_to(avant) < 0.05 or pietine:
			_bloque += delta
			if _bloque > 0.3 or pietine:
				_bloque = 0.0
				var o := cible_objet
				annuler()
				sprite.play(_nom_repos())
				if o and position.distance_to(o.position) <= maxf(portee, o.portee()) + o.emprise() + 14.0:
					_agir(o)
				elif o == null:
					_arrive()
				else:
					# hors d'atteinte (derrière l'eau, des troncs) : on l'oublie un moment (le meneur aussi,
					# pour que le ramassage continu passe à l'objet suivant au lieu de buter dessus)
					inaccessibles[o] = Etat.temps_jeu + 40.0
					if _va_boire:
						inaccessibles[o] = Etat.temps_jeu + 8.0      # il n'a pas bu : il retentera d'ailleurs
						_soif = 8.0
					if selectionne and partie and partie.humain == self and partie.hud:
						partie.hud.dire_bloque(o)
					if not selectionne:
						_liberer()
		else:
			_bloque = 0.0
		return
	if sprite.animation != _nom_repos():
		sprite.play(_nom_repos())


## Où poser le pied d'abord pour aller en but : tout droit, ou par le pont si l'eau barre la route
## (carte.par_un_pont, revu quelques fois par seconde).
var _par := Vector2.INF
var _par_but := Vector2.INF
var _par_s := 0.0


func _etape(but: Vector2, delta: float) -> Vector2:
	if carte.gen.dedans(position) and carte.interieurs != null:
		return carte.interieurs.etages.vers(self, but)
	if carte.ponts.is_empty():
		return but
	_par_s -= delta
	if _par_s <= 0.0 or _par_but.distance_to(but) > 12.0 or position.distance_to(_par) < 2.0:
		_par_s = 0.4
		_par_but = but
		_par = carte.par_un_pont(position, but)
		if _par == but:
			_par = Vector2.INF
	return but if _par == Vector2.INF else _par


## Un villageois va et vient contre un rocher sans avancer : ses petits pas de côté le trompaient, il y
## restait pour toujours (data/camp.json « travail », pietine_s et pietine_px).
func _pietine(delta: float) -> bool:
	var tr: Dictionary = Donnees.camp.get("travail", {})
	if position.distance_to(_ancre) > float(tr.get("pietine_px", 8)):
		_ancre = position
		_sur_place = 0.0
		return false
	_sur_place += delta
	if _sur_place < float(tr.get("pietine_s", 2.0)):
		return false
	_ancre = Vector2.INF
	return true


# ------------------------------------------------------------------ vie autonome
func _agir(o: Node) -> void:
	_cueillette = _se_cueille(o)
	if selectionne:
		partie.agir_sur(o)
		return
	# un villageois n'insiste pas en silence : s'il ne peut pas, il cherchera autre chose
	if not is_instance_valid(o) or not o.est_interactif() or not o.verifier(false)["ok"] \
			or not (peut_travailler() or o.def.has("effet_besoins")):
		_liberer()
		return
	var id := membre_id
	if Chasse.a_traquer(o, false):
		if o.abattue:
			_charge += 1
		Chasse.attaquer(o, self, false)
		return
	Sons.annoncer(self, o.def)
	geste(o.duree_usage(false), func():
		var avant: int = o.usages if is_instance_valid(o) else 0
		if is_instance_valid(o):
			o.agir(id)
		# une plante vidée d'un coup compte pour autant de cueillettes
		_charge += maxi(1, o.usages - avant) if is_instance_valid(o) else 1
		_liberer(), o.position, anim_geste(o.def))


## Arrivé au bout d'une marche sans objet : boire si l'on venait pour ça, poser sa charge au camp.
func _arrive() -> void:
	if selectionne:
		return
	if _boire_ici:
		_boire_ici = false
		if Etat.gestion_tribu and carte.eau_proche(position, portee).is_empty():
			_soif = 10.0          # arrêté en chemin, loin de la rive : il retentera
			return
		var e: Dictionary = Donnees.objets.get("point_eau", {})
		var id := membre_id
		geste(float(e.get("duree_usage", 1.5)), func(): Etat.appliquer_besoins(e.get("effet_besoins", {}), id),
			null, anim_geste(e))
	elif _charge >= _charge_max() and _camp_proche():
		_charge = 0
		geste(0.8, Callable())


func _liberer() -> void:
	if partie and partie.camp:
		partie.camp.reserver(null, membre_id)


func _charge_max() -> int:
	return int(Donnees.camp.get("travail", {}).get("charge", 4))


func _camp_proche() -> bool:
	var f: Node = partie.feu_tribu()
	return f != null and position.distance_to(f.position) < 48.0


func tache() -> String:
	var m := Etat.membre(membre_id)
	return str(m.get("tache", "libre")) if not m.is_empty() else "libre"


## Le villageois choisit quoi faire : ses besoins d'abord, puis sa tâche, sinon il suit ou flâne.
func _decider() -> void:
	_suit = false
	# resté seul dans une habitation : il en ressort de lui-même
	if carte.dedans(position) and partie != null and (partie.humain == null or carte.lieu(partie.humain.position) != carte.lieu(position)):
		position = partie._place_libre_pres_de(carte.position_dehors(position), 1)
		return
	var m := Etat.membre(membre_id)
	if m.is_empty() or partie == null:
		return
	var tr: Dictionary = Donnees.camp.get("travail", {})
	var auto: Dictionary = Donnees.population.get("autonomie", {})
	if not Etat.gestion_tribu:
		# avant le feu de la tribu, chacun boit et mange pour lui-même
		if float(m["besoins"].get("eau", 100.0)) < float(tr.get("boire_sous", 45)):
			var eau: Dictionary = carte.eau_proche(position, float(tr.get("chercher_eau_px", 400)))
			if not eau.is_empty() and int(eau["type"]) != 2:
				aller_vers(position.move_toward(eau["pos"], maxf(0.0, position.distance_to(eau["pos"]) - 3.0)))
				_boire_ici = true
				return
		if float(m["besoins"].get("nourriture", 100.0)) < float(auto.get("manger_sous", 45)):
			if Etat.manger(membre_id) != "":
				geste(1.0, Callable())
				return
		if float(m["besoins"].get("sommeil", 100.0)) < float(auto.get("dormir_sous", 25)):
			var lit := _lit_proche(float(auto.get("chercher_lit_px", 300)))
			if lit:
				aller_agir(lit)
				return
			var sol: Dictionary = auto.get("dormir_par_terre", {})
			if not sol.is_empty():
				var mid := membre_id
				geste(float(sol.get("duree_s", 6.0)), func(): Etat.appliquer_besoins(sol.get("effet_besoins", {}), mid), null, "dormir")
				return
	elif _aller_boire(tr):
		return
	var f: Node = partie.feu_tribu()
	var t := tache()
	if t != "libre" and peut_travailler() and partie.camp:
		# chargé : on rapporte au camp avant de repartir
		if _charge >= _charge_max() and f != null:
			var b := _rng.randf() * TAU
			aller_vers(f.position + Vector2(cos(b) * 30.0, sin(b) * 14.0 + 4.0))
			return
		var o: Node = partie.camp.cible_pour(self, t)
		if o:
			partie.camp.reserver(o, membre_id)
			aller_agir(o)
			return
	if f != null:
		var r := float(tr.get("rayon_errance_px", 56))
		if position.distance_to(f.position) > r * 1.5 or _rng.randf() < 0.35:
			var a := _rng.randf() * TAU
			aller_vers(f.position + Vector2(cos(a), sin(a) * 0.6) * _rng.randf_range(30.0, r))
		return
	_suivre()


## Tribu fixée à son feu : la soif se compte en commun, mais chacun va boire de temps en temps au point
## d'eau du camp (un à la fois), sinon à la rive proche. Vrai s'il s'est mis en route.
func _aller_boire(tr: Dictionary) -> bool:
	var c: Dictionary = tr.get("boire_au_camp", {})
	if c.is_empty() or _soif > 0.0 or partie.camp == null:
		return false
	var delai: Array = c["toutes_les_s"]
	_soif = _rng.randf_range(float(delai[0]), float(delai[1]))
	var points: Array = partie.camp.points_d_eau()
	if not points.is_empty():
		var libres: Array = points.filter(func(o): return not evite(o) and int(partie.camp.reservations.get(o, membre_id)) == membre_id)
		if libres.is_empty():
			_soif = float(c.get("attente_s", 5))      # quelqu'un y boit, ou le chemin est barré : plus tard
			return false
		libres.sort_custom(func(a, b): return position.distance_squared_to(a.position) < position.distance_squared_to(b.position))
		partie.camp.reserver(libres[0], membre_id)
		aller_agir(libres[0])
		_va_boire = true
		return true
	var eau: Dictionary = carte.eau_proche(position, float(tr.get("chercher_eau_px", 400)))
	if eau.is_empty() or int(eau["type"]) == 2:
		return false
	aller_vers(position.move_toward(eau["pos"], maxf(0.0, position.distance_to(eau["pos"]) - 3.0)))
	_boire_ici = true
	return true


## Sans feu de tribu : un membre recruté marche en file derrière celui que le joueur dirige
## (data/population.json « suite »).
func _suivre() -> void:
	_suit = true


func _suivre_meneur(delta: float) -> void:
	var m: Node2D = _appele_par if _renfort > 0.0 and is_instance_valid(_appele_par) else partie.humain
	if m == null or m == self:
		return
	# resté dehors (ou dans la grotte, la hutte) : il attend là
	if carte.lieu(m.position) != carte.lieu(position):
		if sprite.animation != _nom_repos():
			sprite.play(_nom_repos())
		return
	var su: Dictionary = Donnees.population.get("suite", {})
	var rang := 1
	for h in partie.humains.values():
		if h == self:
			break
		if h != m:
			rang += 1
	var ecart := float(su.get("ecart_px", 14)) + float(su.get("espacement_px", 13)) * (rang - 1)
	var vers := m.position - position
	if vers.length() <= ecart:
		if sprite.animation != _nom_repos():
			sprite.play(_nom_repos())
		return
	court = vers.length() > ecart * 3.0
	# il a passé l'eau : on le rejoint par le pont ; une clôture entre nous : par sa porte
	var etape: Vector2 = carte.enceinte.vers(self, _etape(m.position, delta))
	if etape != m.position:
		vers = etape - position
		ecart = 0.0
	_marcher(vers.normalized(), delta, vers.length() - ecart, float(su.get("vitesse_facteur", 1.2)))


## Lit le plus proche (objet posé qui rend du sommeil : lit de feuilles, litière, couche), ou null.
func _lit_proche(rayon: float) -> Node:
	var meilleur: Node = null
	for o in carte.places:
		if is_instance_valid(o) and o.def.get("effet_besoins", {}).has("sommeil") and o.est_interactif() and not evite(o):
			var d := position.distance_to(o.position)
			if d < rayon:
				rayon = d
				meilleur = o
	return meilleur


## L'objet est-il à éviter pour l'instant (on n'a pas pu l'atteindre) ?
func evite(o: Node) -> bool:
	return inaccessibles.has(o) and float(inaccessibles[o]) > Etat.temps_jeu


const PAS_MAX := 2.0       # plus court que la plus étroite bande d'eau profonde (la rive arrondie en laisse de très minces)


## Où mène un pas depuis p dans la direction dir : tout droit, sinon en glissant le long de l'obstacle ;
## p lui-même si tout est barré.
func _pas_vers(p: Vector2, dir: Vector2, pas: float) -> Vector2:
	var r := 4.0
	var voulu := p + dir * pas
	if carte.libre(voulu, r, self):
		return voulu
	if not carte.libre(p, r, self) and not carte.eau_bloque(voulu) and not carte.roche_bloque(voulu):
		# déjà pris dans l'emprise d'un rocher ou d'un flanc (morceau chargé sous ses pieds) :
		# on le laisse en sortir, sinon il resterait figé pour toujours
		return voulu
	if carte.en_3d():
		return _contourner(p, dir, pas, r)
	if absf(dir.x) > 0.01 and carte.libre(p + Vector2(signf(dir.x) * pas, 0), r, self):
		return p + Vector2(signf(dir.x) * pas, 0)
	if absf(dir.y) > 0.01 and carte.libre(p + Vector2(0, signf(dir.y) * pas), r, self):
		return p + Vector2(0, signf(dir.y) * pas)
	# bloqué de face (rocher dans l'axe) : on tente de contourner en biais, puis de côté
	for angle in [PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
		var q := p + dir.rotated(angle) * pas
		if carte.libre(q, r, self):
			return q
	return p


## Un tronc, un rocher sur le chemin : on passe à côté, au plus près de sa route, et toujours du même côté tant qu'on
## n'en est pas sorti (changer d'avis à chaque pas le ferait trembler sur place).
func _contourner(p: Vector2, dir: Vector2, pas: float, r: float) -> Vector2:
	if _sans_cote > 0.35:
		# le côté qui se dégage le plus tôt, vu un peu en avant
		_cote = 0.0
		for a in [0.3, 0.6, 0.9, 1.2, 1.5]:
			for c in [1.0, -1.0]:
				if _cote == 0.0 and carte.libre(p + dir.rotated(a * c) * maxf(pas, 7.0), r, self):
					_cote = c
		if _cote == 0.0:
			_cote = 1.0
	_sans_cote = 0.0
	for c in [_cote, -_cote]:
		for k in range(1, 8):
			var q := p + dir.rotated(0.22 * k * c) * pas
			if carte.libre(q, r, self):
				_cote = c
				return q
	return p


# ------------------------------------------------------------------ sauter, tomber, nager (en 3D, Axel, 1er janvier)
const GRAVITE := 12.5                # m/s² : un peu plus que la vraie, le saut reste vif
var altitude := NAN                  # où sont ses pieds (m), quand le joueur le dirige
var en_l_air := false
var saut_elan := false               # en courant : une grande foulée
var saut_total := 0.0                # secondes en l'air attendues
var saut_s := -1.0                   # secondes depuis l'appel (le corps se ramasse, pousse, retombe), négatif : il ne saute pas
var franchit := 0.0                  # hauteur de ce qu'il passe ou de ce sur quoi il monte (m)
var nage := false
var _chute_v := 0.0                  # vitesse vers le haut (m/s)
var _rive := Vector2.INF             # dernier endroit où il avait pied


func _saut() -> Dictionary:
	return Donnees.vue3d["saut"]


## Un saut : d'un appel sur place, ou d'une foulée en courant.
func sauter() -> void:
	if carte == null or not carte.en_3d() or saut_s >= 0.0 or en_l_air or occupe() or _couche or nage or en_bateau() \
			or carte.vue3d.profondeur(position) > 0.7:
		return
	if cible_objet == null:
		annuler()
	saut_elan = _allure_3d * vitesse / 16.0 > float(_saut()["elan_des"])
	saut_s = 0.0


## À quel instant du geste il quitte le sol (s), et où en est le saut, de 0 à 1.
func _appel_s() -> float:
	return float(_saut()["appel_elan_s" if saut_elan else "appel_s"])


func part_du_saut() -> float:
	var t := float(_saut()["duree_elan_s" if saut_elan else "duree_s"])
	var a := _appel_s()
	var r := float(_saut()["recoit_elan_s" if saut_elan else "recoit_s"])
	if saut_s < a and not en_l_air:
		return saut_s / t
	if en_l_air:          # la vitesse dit où il en est : il monte, il plane, il retombe
		var v0 := sqrt(2.0 * GRAVITE * float(_saut()["haut_elan_m" if saut_elan else "haut_m"]))
		return lerpf(a, r, clampf(0.5 - 0.5 * _chute_v / v0, 0.0, 1.0)) / t
	return minf(saut_s / t, 0.999)


func _monter_et_tomber(delta: float) -> void:
	if not carte.en_3d() or not selectionne or _couche or en_bateau() or not carte.vue3d.complet_en(position):
		altitude = NAN
		en_l_air = false
		saut_s = -1.0
		franchit = 0.0
		return
	var sol: float = carte.vue3d.appui(position, franchit)
	if is_nan(altitude) or absf(altitude - sol) > 30.0:
		altitude = sol
	if saut_s >= 0.0:
		saut_s += delta
		if not en_l_air and saut_s >= _appel_s() and saut_s - delta < _appel_s():
			en_l_air = true
			_chute_v = sqrt(2.0 * GRAVITE * float(_saut()["haut_elan_m" if saut_elan else "haut_m"]))
			Sons.moment("saut", position)
	elif not en_l_air and altitude - sol > float(_saut()["tombe_des_m"]) + 1.3 * position.distance_to(_avant_saut) / 16.0:
		en_l_air = true        # le sol se dérobe : il tombe
		saut_elan = false
		saut_s = _appel_s()
		_chute_v = 0.0
	if en_l_air:
		_chute_v -= GRAVITE * delta
		altitude += _chute_v * delta
		if _chute_v <= 0.0 and altitude <= sol:
			en_l_air = false
			altitude = sol
			saut_s = float(_saut()["recoit_elan_s" if saut_elan else "recoit_s"])
			if carte.vue3d.profondeur(position) > 0.05:
				carte.effets.emettre("plouf_3d", position)
				Sons.moment("plouf", position)
			else:
				Sons.moment("retombe", position)
	else:
		altitude = sol
		# sitôt reçu, on repart : la fin du geste ne retient pas celui qui marche
		if saut_s > _appel_s() and (pousse != Vector2.ZERO or saut_s >= float(_saut()["duree_elan_s" if saut_elan else "duree_s"])):
			saut_s = -1.0
	franchit = altitude - carte.vue3d.pied_a(position) + float(_saut()["jambes_m"])
	_avant_saut = position


var _avant_saut := Vector2.INF


## A-t-il de l'eau jusqu'au ventre ? Alors il nage, jusqu'à ce qu'il ait pied. La profondeur seule décide : une petite rivière
## qui se passe à gué a aussi ses trous d'eau (Axel, 02/01/2027 : « la nage ne se déclenche pas très bien dans les rivières »).
func _maj_nage() -> void:
	if not carte.en_3d() or carte.eau_a(position) == 0 or en_bateau() or carte.sur_pont(position):
		nage = false
		_rive = position
		return
	var prof: float = carte.vue3d.profondeur(position)
	if prof < carte.vue3d.NAGE_M - 0.15:
		nage = false
		_rive = position
	elif not nage and not en_l_air and prof >= carte.vue3d.NAGE_M:
		nage = true
		if carte.eau_bloque(position):
			carte.signaler_bord(position)  # l'idée du radeau, de la pirogue ou du pont vient à celui qui nage


## La rivière emporte le nageur, plus fort où elle court (data/vue3d.json « courant »).
func _porte_par_le_courant(delta: float) -> void:
	var q: Vector2 = position + carte.vue3d.courant(position) * float(Donnees.vue3d["courant"]["porte"]) * 16.0 * delta
	if q != position and carte.libre(q, 4.0, self):
		position = q


## Peut-il se mettre à l'eau en p ? Celui que l'on dirige et ceux qui le suivent, jamais trop loin de la rive.
func peut_nager(p: Vector2) -> bool:
	if not (selectionne or _suit or _renfort > 0.0 or nage):
		return false
	var d := p.distance_to(_rive)
	return Etat.creatif or _rive == Vector2.INF or d <= float(Donnees.vue3d["nage"]["loin_m"]) * 16.0 or d < position.distance_to(_rive)


## Dans l'eau profonde, l'allure d'un nageur ; avant d'avoir perdu pied, on avance de plus en plus lourdement.
func _allure_dans_l_eau(voulue: float, delta: float) -> float:
	var n: Dictionary = Donnees.vue3d["nage"]
	var pleine := vitesse / 16.0
	var v := float(n["crawl"] if court else n["brasse"]) * minf(1.0, voulue)
	if not nage:
		v = lerpf(float(n["au_gue"]), float(n["brasse"]), clampf(carte.vue3d.profondeur(position) / carte.vue3d.NAGE_M, 0.0, 1.0)) * minf(1.0, voulue)
	_sans_pas = 0.0
	_reste_m = INF
	_allure_3d = move_toward(_allure_3d, v / pleine, (float(n["elan"]) if _allure_3d * pleine < v else float(n["frein"]) + float(n["freine_par_s"]) * (_allure_3d * pleine - v)) / pleine * delta)      # entré en courant, l'eau le retient : il glissait quatre secondes touche relâchée
	return _allure_3d


var _cote := 0.0                     # de quel côté il contourne ce qui gêne
var _sans_cote := 9.0                # secondes depuis qu'il n'a plus rien à contourner
var _en_marche := 0.0                # secondes de marche sans s'arrêter
var _allure_3d := 0.0                # part de la vitesse du jeu à plat déjà prise
var _sans_pas := 0.0                 # secondes de jeu depuis le dernier pas (jamais l'horloge : une image lente casserait l'élan)
var _dernier_sens := Vector2.RIGHT
var _reste_m := INF                  # mètres avant le but : on ralentit en arrivant


## En 3D, on voit les jambes : on part au pas, à une vraie allure de marche, et si la route est longue on se met à
## trottiner (l'allure du jeu à plat). De la marche à la course, on accélère peu à peu, comme dans la vraie vie : f est
## l'allure voulue, on rend celle déjà prise. Réglé dans data/vue3d.json « demarche ».
func _montee_en_allure(f: float, delta: float) -> float:
	var c: Dictionary = Donnees.vue3d["demarche"]
	if _sans_pas > maxf(0.25, delta * 2.5):
		_en_marche = 0.0
		_allure_3d = 0.0
	_sans_pas = 0.0
	_en_marche += delta
	var pas := float(c["au_pas"])
	var pleine := vitesse / 16.0           # m/s du jeu à plat
	if en_l_air:                    # rien sous les pieds : on garde son élan
		_reste_m = INF
		_allure_3d = maxf(_allure_3d, minf(f, float(_saut()["air"])))
		return _allure_3d
	f = minf(f, maxf(pas, sqrt(2.0 * float(c["frein"]) * maxf(_reste_m, 0.0)) / pleine))
	_reste_m = INF
	if not court and _en_marche < float(c["trot_apres_s"]):
		f = minf(f, pas)
	var elan := float(c["elan_marche"]) if _allure_3d < pas else (float(c["elan_course"]) if f > _allure_3d or f >= pas else float(c["frein"]))
	_allure_3d = move_toward(_allure_3d, f, elan / pleine * delta)
	return _allure_3d


## Avance dans la direction dir (unitaire), en glissant le long des obstacles. allure : part de la
## vitesse de marche (manette à demi poussée).
var _charge_trop := false


func _marcher(dir: Vector2, delta: float, max_d := INF, allure := 1.0) -> void:
	if allure <= 0.0:
		court = false                # touche relâchée en pleine course : il ralentit, il ne court pas sans fin (Axel, 2/1/2027)
	var f := float(Donnees.personnage.get("course", {}).get("facteur_vitesse", 1.6)) if court else allure
	# un sac plus lourd que ce qu'on peut porter : on marche au ralenti
	if carte.en_3d() and selectionne:
		if Engine.get_process_frames() % 8 == 0:      # le poids du sac se recompte pièce par pièce : pas à chaque image
			_charge_trop = Etat.trop_charge()
	else:
		_charge_trop = selectionne and Etat.trop_charge()
	if _charge_trop:
		f *= float(Etat.portage().get("vitesse_trop_charge", 1.0))
	if selectionne:
		f *= Etat.allure_gourde()
	if selectionne and Etat.creatif:
		f *= float(Etat.monde_creatif.get("allure", 1))
	_dernier_sens = dir
	if carte.en_3d():
		if f <= 0.0:
			court = false
		if saut_s >= 0.0 and not en_l_air and not saut_elan and saut_s <= _appel_s():
			f = 0.0                  # il se ramasse avant de sauter
	var milieu := 1.0
	if carte.en_3d() and carte.eau_a(position) != 0 and (nage or carte.eau_bloque(position) or carte.vue3d.profondeur(position) > 0.5) and not en_bateau() and not carte.sur_pont(position) and not en_l_air:
		f = _allure_dans_l_eau(f, delta)
	else:
		if carte.en_3d():
			f = _montee_en_allure(f, delta)
		milieu = carte.vitesse_a(position)
		if carte.en_3d():
			milieu *= carte.vue3d.effort(position, dir)
	var pas := minf(vitesse * f * milieu * delta, max_d)
	var voulu := position + dir * pas
	# un long pas (appareil lent) se fait par petits bouts : d'un seul coup, on enjambait une bande de mer
	# et on restait enfermé de l'autre côté (23/12)
	var p := position
	var reste := pas
	while reste > 0.0:
		var bout := minf(reste, PAS_MAX)
		var q := _pas_vers(p, dir, bout)
		if q == p:
			break
		p = q
		reste -= bout
	if p != voulu and carte.eau_bloque(voulu):
		# au bord d'une eau qu'on ne passe pas : l'idée d'un pont ou d'une embarcation vient
		carte.signaler_bord(voulu)
		if selectionne and p.distance_to(position) < pas * 0.1 and Etat.temps_jeu - _eau_dite > 12.0:
			_eau_dite = Etat.temps_jeu      # une fois de temps en temps, pas à chaque pas contre la rive
			Etat.refuser_pour("nage_loin" if nage else "eau")
	if absf(dir.x) > 0.2:
		sprite.flip_h = dir.x < 0.0
	var anim := "course" if court and sprite.sprite_frames.has_animation("course") else "marche"
	if en_bateau() and sprite.sprite_frames.has_animation("ramer"):
		# sous voile, il tient la barre au lieu de ramer
		anim = "ramer_repos" if DansLEau.voile_hissee() and sprite.sprite_frames.has_animation("ramer_repos") else "ramer"
		vue = ""
	else:
		# de dos en montant, de face en descendant, de profil en travers (le pas réel compte,
		# pas la direction voulue : on glisse de côté le long d'un rocher)
		var reel := p - position
		vue = FabriqueSprites.vue(reel if reel.length() > 0.01 else dir, vue)
		anim = FabriqueSprites.nom(sprite, anim, vue)
	if sprite.animation != anim:
		sprite.play(anim)
	if anim != "ramer_repos":
		Sons.pas(self, p.distance_to(position), anim, sprite.frame)
	if anim == "course" and carte.effets:
		carte.effets.pas(self, "course")
	if anim.begins_with("ramer"):
		sprite.speed_scale = 1.0
		position = p
		return
	var cad: Array = _cadences.get(anim, [0.0, 1.0])
	if float(cad[0]) > 0.0 and delta > 0.0:
		sprite.speed_scale = clampf(p.distance_to(position) / delta * float(cad[0]) / float(cad[1]), 0.25, 2.5)
	_empreinte(p - position)
	position = p


## Empreintes dans la neige, le sable, la boue : une tous les « ecart_u », pied gauche puis pied
## droit de part et d'autre du chemin (traces persistantes, data/traces/, qui s'effacent).
func _empreinte(d: Vector2) -> void:
	if carte.traces == null or d.length() < 0.001 or carte.en_3d():
		return
	var tp: Dictionary = Donnees.carte.get("traces_pas", {})
	_vers_pas += d.length()
	var ecart := float(tp.get("ecart_u", 7.0)) * (1.4 if court else 1.0)
	if _vers_pas < ecart:
		return
	_vers_pas = 0.0
	var id: String = carte.trace_de_pas(position)
	if id == "":
		return
	_pied = -_pied
	var cote := Vector2(-d.y, d.x).normalized() * float(tp.get("ecart_pieds_u", 1.5)) * _pied
	var q := position + cote
	# tournée d'un quart de tour au plus près du sens de marche : les pixels restent sur la grille
	carte.traces.ajouter(id, q.x, 0.0, q.y, snappedf(d.angle() + PI / 2.0, PI / 2.0))


## En 3D, le corps dit lui-même où son pied vient de se poser (scripts/vue3d/acteur_3d.gd).
func empreinte_en(q: Vector2, cap: float, cote: int) -> void:
	var id: String = carte.trace_de_pas(q) if carte.traces != null else ""
	if id != "":
		carte.traces.ajouter(id, q.x, 0.0, q.y, cap)
		carte.traces.actives[-1]["cap"] = cap
		carte.traces.actives[-1]["pied"] = cote


## Vrai quand le personnage navigue (radeau ou pirogue sous lui, voir scripts/dans_l_eau.gd).
func en_bateau() -> bool:
	var d := get_node_or_null("DansLEau")
	return d != null and d.bateau != ""


## Pose au repos : debout sur la terre, à genoux la pagaie en main sur l'eau.
func _nom_repos() -> String:
	if en_bateau() and sprite.sprite_frames.has_animation("ramer_repos"):
		return "ramer_repos"
	return FabriqueSprites.nom(sprite, "idle", vue)


func rect_clic() -> Rect2:
	return Rect2(global_position.x - 9, global_position.y - 28, 18, 30)


func _draw() -> void:
	var ombre := Donnees.couleur("nuit_1")
	ombre.a = 0.3
	var pts := PackedVector2Array()
	for k in 12:
		var a := TAU * k / 12.0
		pts.append(Vector2(round(cos(a) * 6.0), round(sin(a) * 2.0) - 0.5))
	if not en_bateau() and not _couche:         # sur l'eau, c'est l'embarcation qui porte l'ombre
		draw_colored_polygon(pts, ombre)
	# la tâche confiée, en petit au-dessus de la tête ; un liseré sous celui que l'on dirige
	if selectionne and partie and partie.humains.size() > 1:
		var c := Donnees.couleur("sable_3")
		for k in 12:
			if k % 2 == 0:
				draw_line(pts[k] * 1.4, pts[(k + 1) % 12] * 1.4, c, 0.5)
	dessiner_signes(self)


## Au-dessus de la tête : ce qui lui manque, la plume d'un ami et son nom, ou la tâche confiée (aussi dans la vue en 3D).
func dessiner_signes(sur: CanvasItem) -> void:
	if _icone_manque:
		# palpite au-dessus de la tête, à la place de la tâche ou de la plume
		var c2 := Color.WHITE
		c2.a = 0.6 + 0.4 * absf(sin(Time.get_ticks_msec() / 220.0))
		sur.draw_texture(_icone_manque, Vector2(-5, -42), c2)
	elif couleur_joueur != "":
		# la plume du joueur, plantée au-dessus de la tête
		var haut := Vector2(0, -34)
		var plume := PackedVector2Array([haut, haut + Vector2(-2.5, -4), haut + Vector2(0, -9), haut + Vector2(2.5, -4)])
		sur.draw_colored_polygon(plume, Donnees.couleur(couleur_joueur))
		plume.append(haut)
		sur.draw_polyline(plume, Donnees.couleur("terre_1"), 0.5)
		sur.draw_line(haut + Vector2(0, 2), haut + Vector2(0, -7), Donnees.couleur("terre_1"), 0.5)
	elif not selectionne and _icone_tache:
		sur.draw_texture(_icone_tache, Vector2(-5, -42))
	# le nom de l'ami au-dessus de sa plume : on le reconnaît parmi les villageois
	if couleur_joueur != "" and not selectionne:
		_ecrire_nom(sur, nom_joueur, Vector2(0, -45))


## Sa vie baisse faute d'eau, de nourriture ou de sommeil : l'icône de ce qui manque, en petit
## au-dessus de la tête (demande d'Axel, 22/12). Au feu de la tribu le manque est commun : seul
## celui qu'un joueur dirige le montre.
func _maj_manque() -> void:
	if Engine.get_process_frames() % 6 != 0:
		return
	var ids: Array = []
	if not Etat.gestion_tribu or selectionne or couleur_joueur != "":
		ids = Etat.manques(Etat.membre(membre_id))
	var id: String = ids[0] if not ids.is_empty() else ""
	if id != _manque_dessine:
		_manque_dessine = id
		_icone_manque = Donnees.texture(str(Donnees.besoin(id).get("icone", ""))) if id != "" else null
		queue_redraw()
	elif _icone_manque:
		queue_redraw()


func _maj_icone_tache() -> void:
	var t := tache() if not selectionne else ""
	if t == _tache_dessinee:
		return
	_tache_dessinee = t
	var d: Dictionary = partie.camp.tache_def(t) if partie and partie.camp and t != "" and t != "libre" else {}
	_icone_tache = Donnees.texture(d["icone"]) if d.has("icone") else null
	queue_redraw()


## Appelé par le meneur autour d'une grosse bête (scripts/chasse.gd) : il lâche ce qu'il fait et
## l'accompagne pendant duree secondes.
func accourir(duree: float) -> void:
	if selectionne:
		return
	_renfort = duree
	_appele_par = partie.humain
	_boire_ici = false
	_suit = false
	_liberer()
	annuler()


## Le joueur confie une tâche à ce villageois (data/camp.json « taches »).
func confier(id_tache: String) -> void:
	var m := Etat.membre(membre_id)
	if m.is_empty():
		return
	m["tache"] = id_tache
	if Etat.invite:
		Etat.pour_hote.emit("tache", [membre_id, id_tache], false)
		return
	_charge = 0
	_liberer()
	annuler()
	_reflexion = 0.0
	_maj_icone_tache()
	Etat.essayer("fait:tache")


# ------------------------------------------------------------------ jouer à plusieurs
## Ce qu'un autre appareil doit savoir pour me dessiner : position, animation, côté, vue, cadence.
func pour_reseau() -> Array:
	var d := get_node_or_null("DansLEau")
	return [position, String(sprite.animation), sprite.flip_h, vue, snappedf(sprite.speed_scale, 0.01),
		_outil_id if _outil_main != null and _outil_main.visible else "", _couche, str(d.bateau) if d != null else ""]


## Le personnage suit désormais un joueur sur un autre appareil : il ne décide plus rien ici.
func confier_a_un_joueur() -> void:
	annuler()
	_liberer()
	_geste_restant = 0.0
	_geste_fin = Callable()
	_lever()
	_maj_outil_main()
	distant = true
	_reseau = {}


## Il redevient un villageois.
func rendre() -> void:
	distant = false
	_reseau = {}
	_lever()
	_maj_outil_main()
	marquer_joueur("")
	sprite.speed_scale = 1.0
	sprite.play(_nom_repos())


func _ecrire_nom(sur: CanvasItem, nom: String, bas: Vector2) -> void:
	const FIN := 4.0                       # écrit en grand puis réduit : net même de près
	var police := ThemeDB.fallback_font
	var corps := int(float(Donnees.ensemble.get("nom_corps", 6)) * FIN)
	var ou := Vector2(-police.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x / 2.0, 0)
	var depuis: Transform2D = sur.get_meta("place", Transform2D.IDENTITY)
	sur.draw_set_transform_matrix(depuis * Transform2D(0.0, Vector2.ONE / FIN, 0.0, bas))
	sur.draw_string_outline(police, ou, nom, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, 6, Donnees.couleur("nuit_1"))
	sur.draw_string(police, ou, nom, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Donnees.couleur("ciel_4"))
	sur.draw_set_transform_matrix(depuis)


func marquer_joueur(couleur: String, nom := "") -> void:
	if couleur != couleur_joueur or nom != nom_joueur:
		couleur_joueur = couleur
		nom_joueur = nom
		queue_redraw()


## Position reçue d'un autre appareil : sa forme est vérifiée avant de servir.
func suivre_joueur(p) -> void:
	if not (p is Array) or p.size() != 8 or not (p[0] is Vector2 and p[1] is String and p[2] is bool
			and p[3] is String and p[4] is float and p[5] is String and p[6] is bool and p[7] is String) or not p[0].is_finite():
		return
	_reseau = {"pos": p[0], "anim": p[1], "flip": p[2], "vue": p[3], "allure": clampf(p[4], 0.0, 4.0),
		"outil": p[5], "couche": p[6], "bateau": p[7]}


## L'embarcation que montre l'autre appareil (scripts/dans_l_eau.gd).
func bateau_du_reseau() -> String:
	return str(_reseau.get("bateau", ""))


## Glisse vers la dernière position reçue, avec l'animation que l'autre joueur voit chez lui.
func _suivre_reseau(delta: float) -> void:
	if _reseau.is_empty():
		return
	var but: Vector2 = _reseau["pos"]
	if position.distance_to(but) > float(Donnees.ensemble.get("saut_u", 120.0)):
		position = but
	else:
		position = position.lerp(but, 1.0 - exp(-float(Donnees.ensemble.get("souplesse", 12.0)) * delta))
	if _reseau["couche"] != _couche:
		if _couche:
			_lever()
		else:
			_coucher(null)
	if _couche:
		return
	vue = _reseau["vue"]
	sprite.flip_h = _reseau["flip"]
	var anim: String = _reseau["anim"]
	if sprite.animation != anim:
		if anim.begins_with("outil_") and _reseau["outil"] != "":
			_animation_outillee(anim, _reseau["outil"])
		if sprite.sprite_frames.has_animation(anim):
			sprite.play(anim)
	_maj_outil_main()
	sprite.speed_scale = _reseau["allure"]
