class_name Guide
extends Control
## « La Main des Anciens » : le guide du début de partie (demande d'Axel, 20/12 : « un tuto qui nous
## guide en expliquant le fonctionnement du jeu et le but petit à petit, qui guide le joueur dans
## les premières technologies avec des objectifs et un guide »).
##
## Tout le contenu est dans data/tutoriel.json (« guide ») : des étapes dans l'ordre (objectif,
## paroles, condition) et des rappels de survie (soif, faim…) montrés une fois par partie. À l'écran :
##  - une carte de cuir en haut au centre : la main du guide, l'icône de l'objectif, ses mots et
##    son avancement (n/q) ; à chaque nouvelle étape le guide parle quelques secondes dessous ;
##    la carte ne retient pas le doigt (la manette et la marche continuent dessous), mais un toucher
##    dessus ne vise jamais la carte du monde cachée derrière : il rouvre ses paroles ; un savoir qui mûrit montre son attente ;
##  - une flèche d'ocre au-dessus de la chose à faire (objet de la carte le plus proche, ou bouton
##    de l'interface), au bord de l'écran quand elle est hors de vue.
## La flèche se déduit des données (Pistes) : ressource manquante -> objet qui la donne ou recette ;
## savoir -> son coût, puis l'arbre, puis ses objectifs. Le guide n'oblige à rien et s'éteint dans
## les Réglages (Etat.option("guide")). Son avancement est gardé dans la sauvegarde (Etat.guide).

signal etape_franchie(id: String)

const ETATS := ["cachee", "eclairee", "en_apprentissage", "maitrisee"]
const PROFONDEUR_MAX := 3          # ressource -> recette -> ressource… : jamais plus loin
const PORTEE_RECHERCHE := 900.0    # unités du monde : au-delà, on ne montre pas d'objet

var hud: Node = null
var partie: Node = null

var _carte: PanelContainer
var _main: TextureRect
var _icone: TextureRect
var _objectif: Label
var _progres: Label
var _parole: Label
var _fleche: TextureRect
var _coche: TextureRect
var _arreter: TextureButton         # croix rouge au coin de la carte : arrête le guide
var _relancer: TextureButton        # petite main en haut au centre, guide arrêté : le reprend

var _montre := ""                  # id de l'étape ou du rappel affiché
var _rappel: Dictionary = {}       # rappel en cours ({} si aucun)
var _depuis_annonce := 0.0         # secondes depuis que l'étape (ou le rappel) affichée a commencé
var _parle := 0.0                  # secondes de parole restantes
var _parcouru := 0.0
var _derniere_pos := Vector2.INF
var _attente := 0.0
var _attente_cible := 0.0
var _cible: Dictionary = {}        # {"objet": Node} | {"pos": Vector2} | {"ui": nom}
var _t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var conf := _conf()

	_fleche = TextureRect.new()
	_fleche.texture = Donnees.texture(str(conf.get("fleche", "ui/guide/fleche.png")))
	_fleche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fleche.visible = false
	if _fleche.texture:
		# deux fois la taille de son dessin (échelle entière, pixels nets) : bien visible au doigt
		_fleche.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_fleche.stretch_mode = TextureRect.STRETCH_SCALE
		_fleche.size = _fleche.texture.get_size() * 2.0
		_fleche.pivot_offset = _fleche.size / 2.0
	add_child(_fleche)

	_carte = PanelContainer.new()
	# la carte laisse passer le doigt et la souris : toucher le haut de l'écran fait marcher vers le
	# haut, et un doigt relâché dessus arrête bien la marche (Axel, 20/12 : « le tuto me bloque »)
	_carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carte.visible = false
	add_child(_carte)
	var boite := VBoxContainer.new()
	boite.add_theme_constant_override("separation", 1)
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carte.add_child(boite)
	var rang := HBoxContainer.new()
	rang.add_theme_constant_override("separation", 4)
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boite.add_child(rang)
	_main = _image(str(conf.get("icone", "ui/guide/main.png")))
	rang.add_child(_main)
	_icone = _image("")
	rang.add_child(_icone)
	_objectif = Label.new()
	_objectif.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_objectif.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rang.add_child(_objectif)
	_progres = Label.new()
	_progres.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_progres.add_theme_font_size_override("font_size", 8)
	rang.add_child(_progres)
	_coche = _image(str(conf.get("coche", "ui/guide/coche.png")))
	_coche.visible = false
	rang.add_child(_coche)
	_parole = Label.new()
	_parole.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_parole.custom_minimum_size = Vector2(float(conf.get("largeur", 190)), 0)
	_parole.add_theme_font_size_override("font_size", 7)
	_parole.add_theme_constant_override("line_spacing", -1)
	_parole.visible = false
	boite.add_child(_parole)
	# demande d'Axel (20/12) : une option bien visible pour arrêter le guide ou le reprendre
	_arreter = TextureButton.new()
	_arreter.texture_normal = Donnees.texture("ui/fermer_croix.png")
	_arreter.texture_pressed = Donnees.texture("ui/fermer_croix_presse.png")
	_arreter.ignore_texture_size = true
	_arreter.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_arreter.size = Vector2(16, 16)
	_arreter.focus_mode = Control.FOCUS_NONE
	_arreter.tooltip_text = Langue.t("Arrêter le guide (la petite main le reprend)")
	_arreter.visible = false
	_arreter.pressed.connect(arreter)
	add_child(_arreter)
	_relancer = TextureButton.new()
	_relancer.texture_normal = Donnees.texture(str(conf.get("icone", "ui/guide/main.png")))
	_relancer.ignore_texture_size = true
	_relancer.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_relancer.size = Vector2(16, 16)
	_relancer.focus_mode = Control.FOCUS_NONE
	_relancer.tooltip_text = Langue.t("Reprendre le guide")
	_relancer.modulate.a = 0.7
	_relancer.visible = false
	_relancer.pressed.connect(relancer)
	add_child(_relancer)
	_carte.resized.connect(func():
		if hud and hud.has_method("_cuire_panneau"):
			hud._cuire_panneau(_carte))


## Cadre de la carte : celui des fenêtres de l'âge (orné, change à chaque âge), aux marges
## resserrées pour ne pas cacher le jeu ; recuit quand l'interface change d'habillage.
var _habille_pour := "?"


func _habiller() -> void:
	var age := str(hud._age_habille) if hud and "_age_habille" in hud else ""
	if age == _habille_pour:
		return
	_habille_pour = age
	# le cadre de l'âge se prend dans le thème, jamais sur la carte : retirer l'ancien change sa taille,
	# ce qui le recuisait aussitôt, et l'ancien cadre se répétait sur le texte (critique du 23/12)
	var sb = hud._theme.get_stylebox("panel", "PanelContainer") if hud and "_theme" in hud and hud._theme else null
	if sb == null:
		return
	sb = sb.duplicate()
	for cote in [SIDE_LEFT, SIDE_RIGHT]:
		sb.set_content_margin(cote, minf(sb.get_content_margin(cote), 13.0))
	for cote in [SIDE_TOP, SIDE_BOTTOM]:
		sb.set_content_margin(cote, minf(sb.get_content_margin(cote), 9.0))
	_carte.set_meta("style_source", sb)
	_carte.add_theme_stylebox_override("panel", sb)
	if hud and hud.has_method("_cuire_panneau"):
		hud._cuire_panneau(_carte)


func _image(chemin: String) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Donnees.texture(chemin) if chemin != "" else null
	r.custom_minimum_size = Vector2(14, 14)
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func _conf() -> Dictionary:
	return Donnees.tutoriel.get("guide", {})


static func etapes() -> Array:
	return _conf().get("etapes", [])


static func rappels() -> Array:
	return _conf().get("rappels", [])


func actif() -> bool:
	return not Etat.creatif and Etat.option("guide") and not etapes().is_empty() and not _gouverne()


## On gouverne la cité, sans personnage : le guide parle à quelqu'un qui marche, il se tait.
func _gouverne() -> bool:
	return partie != null and partie.has_method("gouverne") and partie.gouverne()


## Étape en cours (index dans etapes()), etapes().size() quand le guide a tout dit.
func etape() -> int:
	return int(Etat.guide.get("etape", 0))


## Nouvelle partie : le guide reprend à zéro et parle tout de suite.
func demarrer() -> void:
	Etat.guide = {"etape": 0, "rappels": []}
	_parcouru = 0.0
	_derniere_pos = Vector2.INF
	_rappel = {}
	_montre = ""
	_avancer(false)


## Croix de la carte : le guide se tait ; une petite main en haut au centre permet de le reprendre.
func arreter() -> void:
	Sons.interface("fermer")
	Etat.regler_option("guide", false)


## Petite main : le guide reprend là où il en était (et reparle de l'étape en cours).
func relancer() -> void:
	Sons.interface("ouvrir")
	Etat.regler_option("guide", true)
	if Etat.guide.get("fini", false):
		reprendre()
	_montre = ""
	_avancer(false)


## Guide rallumé dans les Réglages : il repart du début et saute aussitôt ce qui est déjà fait.
func reprendre() -> void:
	Etat.guide["etape"] = 0
	Etat.guide.erase("fini")
	_montre = ""
	_avancer(false)


# ------------------------------------------------------------------ conditions
## Une fois la tribu fixée à son feu, plus de soif ni de faim à soi : tout se compte en commun, par
## jour (conditions « vivres_sous », « eau_au_camp »).
func _besoin(id: String) -> float:
	if partie == null or partie.humain == null or Etat.gestion_tribu:
		return 100.0
	var m: Dictionary = Etat.membre(partie.humain.membre_id)
	return float(m.get("besoins", {}).get(id, 100.0))


## Une condition de data/tutoriel.json est-elle remplie ?
func remplie(c: Dictionary) -> bool:
	if c.has("deplacement"):
		return _parcouru >= float(c["deplacement"])
	if c.has("possede"):
		for r in c["possede"]:
			if Etat.disponible(str(r)) < int(c["possede"][r]):
				return false
		return true
	if c.has("evenement"):
		return Etat.evenements_vus.has(str(c["evenement"]))
	if c.has("savoir"):
		# un savoir d'un âge dépassé ne se réclame plus (critique du 23/12 : le guide demandait
		# encore la maîtrise du feu à l'Antiquité)
		if _age_depasse(str(c["savoir"])):
			return true
		return ETATS.find(Technologies.etat(str(c["savoir"]))) >= ETATS.find(str(c.get("etat", "maitrisee")))
	if c.has("membres"):
		return Etat.membres.size() >= int(c["membres"])
	if c.has("besoin"):
		var v := _besoin(str(c["besoin"]))
		if c.has("sous"):
			return v < float(c["sous"])
		return v > float(c.get("dessus", 0.0))
	if c.has("lu"):
		return _depuis_annonce >= float(c["lu"])
	if c.has("toutes"):
		return c["toutes"].all(func(x): return remplie(x))
	if c.has("une_de"):
		return c["une_de"].any(func(x): return remplie(x))
	if c.has("vivres_sous"):
		return Etat.gestion_tribu and Etat.jours_de_vivres() < float(c["vivres_sous"])
	if c.has("vivres_des"):
		return not Etat.gestion_tribu or Etat.jours_de_vivres() >= float(c["vivres_des"])
	if c.has("eau_au_camp"):
		return (not Etat.gestion_tribu or Etat.eau_au_camp()) == bool(c["eau_au_camp"])
	if c.has("etat_tribu_sous"):
		return Etat.gestion_tribu and Etat.etat_tribu < float(c["etat_tribu_sous"])
	if c.has("jamais"):
		return not Etat.evenements_vus.has(str(c["jamais"]))
	if c.has("nuit"):
		return Etat.est_nuit() == bool(c["nuit"])
	if c.has("feu_proche"):
		return _feu_a_moins_de(float(c["feu_proche"]))
	if c.has("sans_feu"):
		return not _feu_a_moins_de(float(c["sans_feu"]))
	return false


## Un feu posé par la tribu brûle-t-il à moins de r unités du personnage ?
func _feu_a_moins_de(r: float) -> bool:
	if partie == null or partie.humain == null or partie.monde == null or not ("places" in partie.monde):
		return false
	for o in partie.monde.places:
		if is_instance_valid(o) and o.def.has("flammes") and not o.eteint and o.position.distance_to(partie.humain.position) <= r:
			return true
	return false


## Le feu posé par le joueur où rentrer : le plus proche qui brûle, sinon un foyer éteint à rallumer.
func _feu_du_joueur() -> Node:
	var meilleur: Node = null
	var note := INF
	for o in partie.monde.places if "places" in partie.monde else []:
		if is_instance_valid(o) and o.def.has("flammes"):
			var d: float = o.position.distance_to(partie.humain.position) + (100000.0 if o.eteint else 0.0)
			if d < note:
				note = d
				meilleur = o
	return meilleur


## Le joueur touche le sol pour marcher (ce que le jeu ne fait plus) : tant qu'il n'a pas fait ses
## premiers pas, le guide répète comment on marche.
func rappeler_la_marche() -> void:
	if actif() and _rappel.is_empty() and courant().get("condition", {}).has("deplacement"):
		_parle = duree_parole(courant())


## Ce point de l'écran est-il sur la carte du guide ? Elle est opaque : ce qu'on y touche, c'est elle.
func sur_la_carte(p: Vector2) -> bool:
	return _carte.is_visible_in_tree() \
			and Rect2(Vector2.ZERO, _carte.size).has_point(_carte.get_global_transform_with_canvas().affine_inverse() * p)


## Toucher la carte rouvre les paroles repliées, ou les garde plus longtemps (critique du 23/12 : une
## fois repliée, un lecteur lent ne pouvait plus relire la consigne).
func relire() -> void:
	if _parle <= 0.0:
		Sons.interface("ouvrir")
	_parle = duree_parole(courant())


## Le temps de lire : « parole_s » au moins, et « parole_par_mot_s » par mot.
static func duree_parole(e: Dictionary) -> float:
	return maxf(float(_conf().get("parole_s", 12)), Langue.morceaux(paroles(e)).size() * (0.5 if Langue.code in ["zh", "ja"] else 1.0) * float(_conf().get("parole_par_mot_s", 0.0)))


## Une condition qui, une fois remplie, le reste (savoir, évènement, tribu) : une étape plus loin
## déjà remplie fait sauter le guide jusque-là (le joueur a pris de l'avance).
static func _durable(c: Dictionary) -> bool:
	if c.has("une_de"):
		return c["une_de"].all(func(x): return _durable(x))
	return c.has("evenement") or c.has("savoir") or c.has("membres")


## De l'étape k à l'étape j, en saute-t-on une « indispensable » pas encore faite ? L'allume-feu préparé
## avant le kit menait à « Allume un feu » avec un kit que le joueur n'avait pas (critique du 22/12).
func _saute_l_indispensable(liste: Array, k: int, j: int) -> bool:
	for i in range(k, j):
		if liste[i].get("indispensable", false) and not remplie(liste[i].get("condition", {})):
			return true
	return false


## Le savoir appartient-il à un âge que la tribu a déjà quitté ?
func _age_depasse(id: String) -> bool:
	var age := str(Donnees.technologies_par_id.get(id, {}).get("age", ""))
	var courant := Technologies.age_courant()
	var rang_savoir := -1
	var rang_courant := -1
	for i in Donnees.ages.size():
		if Donnees.ages[i]["id"] == age:
			rang_savoir = i
		if Donnees.ages[i]["id"] == courant:
			rang_courant = i
	return rang_savoir >= 0 and rang_courant > rang_savoir


## Avancement affiché d'une condition : [fait, total], ou [] s'il n'y a rien à compter.
func avancement(c: Dictionary) -> Array:
	if c.has("possede") and c["possede"].size() == 1:
		var r: String = c["possede"].keys()[0]
		var q := int(c["possede"][r])
		if q > 1:
			return [mini(Etat.disponible(r), q), q]
	# un savoir à acheter : les points de savoir réunis sur son prix
	if c.has("savoir") and Technologies.etat(str(c["savoir"])) == "eclairee" and Technologies.decouverte_faite(str(c["savoir"])):
		var prix := Technologies.prix(str(c["savoir"]))
		if prix > 1:
			return [mini(Technologies.points, prix), prix]
	if c.has("savoir") and str(c.get("etat", "")) == "maitrisee" and Technologies.etat(str(c["savoir"])) == "en_apprentissage":
		var t: Dictionary = Donnees.technologies_par_id.get(str(c["savoir"]), {})
		var e: Dictionary = Technologies.etats.get(str(c["savoir"]), {})
		var fait := 0
		var total := 0
		for o in t.get("apprentissage", {}).get("objectifs", []):
			total += int(o["quantite"])
			fait += mini(int(e.get("progression", {}).get(o["id"], 0)), int(o["quantite"]))
		if total > 1:
			return [fait, total]
	return []


## Objectifs du savoir faits, mais il lui faut encore du temps pour être maîtrisé (temps_chercheur) :
## secondes qui restent, 0 sinon. La carte le dit, pour que le joueur ne se croie pas bloqué.
func murit(c: Dictionary) -> float:
	if not c.has("savoir") or str(c.get("etat", "")) != "maitrisee":
		return 0.0
	var id := str(c["savoir"])
	if Technologies.etat(id) != "en_apprentissage" or not Technologies.objectifs_remplis(id):
		return 0.0
	return float(Technologies.etats.get(id, {}).get("temps_restant", 0.0))


# ------------------------------------------------------------------ déroulé
func _process(delta: float) -> void:
	_t += delta
	if hud and "partie" in hud:
		partie = hud.partie
	var jeu := not Etat.invite and partie != null and partie.humain != null and is_instance_valid(partie.humain) and Etat.en_cours and Etat.vivant
	if not jeu or not actif():
		_carte.visible = false
		_fleche.visible = false
		_arreter.visible = false
		# guide arrêté en cours de route : la petite main pour le reprendre
		_relancer.visible = jeu and not _gouverne() and not etapes().is_empty() and not Etat.option("guide") \
			and not Etat.guide.get("fini", false) and not (hud != null and hud._panneau != null)
		if _relancer.visible:
			_relancer.position = Vector2(round((_ecran().x - _relancer.size.x) / 2.0), 3.0)
		return
	_relancer.visible = false
	var pause := get_tree().paused
	if not pause:
		var h: Vector2 = partie.humain.position
		if _derniere_pos != Vector2.INF:
			var pas := h.distance_to(_derniere_pos)
			_parcouru += pas if pas < 60.0 else 0.0      # au-delà : un passage de grotte, pas une marche
		_derniere_pos = h
		_depuis_annonce += delta
		# les paroles attendent le réveil, et la fenêtre qui les cache (critique du 23/12)
		if _carte.visible and not _dort():
			_parle = maxf(0.0, _parle - delta)
		_attente -= delta
		if _attente <= 0.0:
			_attente = 0.25
			_avancer(true)
		_attente_cible -= delta
		if _attente_cible <= 0.0:
			_attente_cible = 0.5
			_cible = cible_actuelle()
			_suivre_detour()
			_devoiler()
	_afficher(pause)


func _dort() -> bool:
	return partie.humain.has_method("dort") and partie.humain.dort()


## Passe les étapes remplies, ouvre ou ferme un rappel. « en_jeu » : coche et son quand une étape
## est franchie sous les yeux du joueur (pas au chargement).
func _avancer(en_jeu: bool) -> void:
	var liste := etapes()
	var k := etape()
	var avant := k
	if Etat.guide.get("fini", false):
		k = liste.size()
	# une étape plus loin déjà faite (savoir, évènement) : on y saute
	for j in range(liste.size() - 1, k, -1):
		var cj: Dictionary = liste[j].get("condition", {})
		if _durable(cj) and remplie(cj) and not _saute_l_indispensable(liste, k, j):
			k = j
			break
	while k < liste.size() and remplie(liste[k].get("condition", {})):
		etape_franchie.emit(str(liste[k].get("id", "")))
		k += 1
	if k != avant or not Etat.guide.has("etape"):
		Etat.guide["etape"] = k
		if k >= liste.size():
			Etat.guide["fini"] = true
		if en_jeu and k > avant:
			_feliciter()
	_suivre_rappels()
	var id := str(_rappel.get("id", "")) if not _rappel.is_empty() else (str(liste[k].get("id", "")) if k < liste.size() else "")
	if id != _montre:
		_montre = id
		_depuis_annonce = 0.0
		_parle = duree_parole(courant()) if id != "" else 0.0
		_cible = cible_actuelle()
		_remplir()


## Les rappels sont rangés du plus vital au moins vital : un plus vital interrompt celui en cours
## (critique du 22/12 : la réserve d'eau vide, le guide disait encore « Dors »).
func _suivre_rappels() -> void:
	if not _rappel.is_empty():
		if remplie(_rappel.get("fin", {})) or (_depuis_annonce >= float(_rappel.get("duree_max_s", 60)) and not _urgent(_rappel)):
			_rappel = {}
			return
	var vus: Array = Etat.guide.get("rappels", [])
	for r in rappels():
		if not _rappel.is_empty() and str(r["id"]) == str(_rappel["id"]):
			return      # rien de plus vital que le rappel en cours
		if not _urgent(r) and (str(r["id"]) in vus or not remplie(r.get("quand", {}))):
			continue
		if not _rappel.is_empty():
			vus.erase(str(_rappel["id"]))      # interrompu : il pourra revenir
		if not str(r["id"]) in vus:
			vus.append(str(r["id"]))
		Etat.guide["rappels"] = vus
		_rappel = r
		return


## Un besoin presque vide (« urgent ») rouvre son rappel, même déjà montré, et l'y maintient.
func _urgent(r: Dictionary) -> bool:
	return r.has("urgent") and remplie(r["urgent"])


## Ce que la carte montre : le rappel en cours, sinon l'étape.
func courant() -> Dictionary:
	if not _rappel.is_empty():
		return _rappel
	var k := etape()
	return etapes()[k] if k < etapes().size() else {}


func _remplir() -> void:
	var e := courant()
	if e.is_empty():
		return
	_icone.texture = Donnees.texture(str(e.get("icone", "")))
	_objectif.text = str(e.get("objectif", ""))
	_parole.text = paroles(e)
	_coche.visible = false
	_carte.reset_size()


## Ce que dit le guide pour une étape : l'explication, puis la façon de faire sur cet appareil.
static func paroles(e: Dictionary) -> String:
	var txt := str(e.get("explication_3d" if Donnees.lisse and e.has("explication_3d") else "explication", ""))
	var geste := str(e.get("tactile" if Donnees.appareil_tactile() else "pc", ""))
	if Donnees.lisse:
		geste = str(e.get("tactile_3d" if Donnees.appareil_tactile() else "pc_3d", geste))
	return (txt + " " + geste).strip_edges()


func _feliciter() -> void:
	Sons.interface("reussi")
	if hud and hud.has_method("rebondir"):
		hud.rebondir(_carte)


# ------------------------------------------------------------------ flèche : où aller
## Où la flèche doit pointer pour l'étape (ou le rappel) en cours. Au fond d'une grotte, un silex perdu
## dans le noir n'est pas un but pour un débutant : au-delà de « portee_sous_terre » (data/tutoriel.json),
## la flèche montre la sortie (critique du 23/12).
func cible_actuelle() -> Dictionary:
	var c := _cible_ici()
	if partie == null or partie.monde == null or partie.humain == null or not partie.monde.has_method("au_grand_air") \
			or partie.monde.au_grand_air(partie.humain.position) or c.has("ui"):
		return c
	var ou = c["objet"].position if c.has("objet") else c.get("pos")
	if ou != null and partie.humain.position.distance_to(ou) <= float(_conf().get("portee_sous_terre", 120)):
		return c
	var e := courant()
	var quoi: Dictionary = e.get("condition", {})
	if ou == null and not e.has("cible") and not quoi.has("possede") and not quoi.has("evenement") \
			and not quoi.has("une_de") and not quoi.has("membres"):
		return {}          # rien à aller chercher (un savoir à acheter, quelques pas à faire)
	return {"pos": partie.monde.issue(partie.humain.position), "sortir": true}


func _cible_ici() -> Dictionary:
	var e := courant()
	if e.is_empty() or partie == null or partie.monde == null or partie.humain == null:
		return {}
	var c: Dictionary = e.get("cible", {})
	if c.has("ui"):
		return {"ui": str(c["ui"])}
	if c.has("eau"):
		var p = _eau_pres(partie.humain.position)
		return {} if p == null else {"pos": p}
	if c.has("feu"):
		var f := _feu_du_joueur()
		return {} if f == null else {"objet": f}
	if c.has("aliment"):
		if not Etat.gestion_tribu and hud and hud.has_method("_de_quoi_manger") and hud._de_quoi_manger():
			return {"ui": "manger"}
		var o := _objet_proche(func(o): return _donne_aliment(o))
		return {} if o == null else {"objet": o}
	if c.has("recette"):
		var r := _recette(str(c["recette"]))
		if r.is_empty():
			return {}
		# déjà fait et posé tout près (le lit) : la flèche y mène, au lieu d'en refaire un
		var pose := str(r.get("place_objet", ""))
		var deja := _objet_proche(func(o): return str(o.def.get("id", "")) == pose) if pose != "" else null
		return {"objet": deja} if deja != null else _cible_recette(r, 0)
	return _cible_condition(e.get("condition", {}))


func _cible_condition(c: Dictionary) -> Dictionary:
	if c.has("une_de"):
		return _cible_condition(c["une_de"][0])      # la première façon est la plus simple
	if c.has("possede"):
		for r in c["possede"]:
			if Etat.disponible(str(r)) < int(c["possede"][r]):
				return _cible_ressource(str(r), 0)
		return {}
	if c.has("evenement"):
		return _cible_evenement(str(c["evenement"]))
	if c.has("savoir"):
		return _cible_savoir(str(c["savoir"]))
	if c.has("membres"):
		var o := _objet_proche(func(o): return o.def.get("recrue", false))
		return {} if o == null else {"objet": o}
	return {}


func _cible_savoir(id: String) -> Dictionary:
	var t: Dictionary = Donnees.technologies_par_id.get(id, {})
	if Technologies.etat(id) != "eclairee":
		return {}
	# un passage d'âge : d'abord le matériau à trouver (pierre verte, étain des torrents…)
	var geste := Technologies.geste_manquant(id)
	if geste != "" and Technologies.decouvert_materiau(id):
		return _cible_evenement(geste)       # matériau trouvé, reste le geste (fondre du cuivre)
	if not Technologies.decouvert_materiau(id):
		var r := str(t.get("a_trouver_ressource", ""))
		if r != "":
			return _cible_ressource(r, 0)
		for entree in Pistes.pour_savoir(id):
			if entree.has("objectif"):
				return _cible_evenement(str(entree["objectif"].get("evenement", "")))
		return {}
	# assez de points de savoir : l'arbre
	return {"ui": "arbre"} if Technologies.points >= Technologies.prix(id) else {}


## Ce qui fait survenir un évènement : une recette déjà permise d'abord (l'éclat se taille à la main
## avant d'avoir une aire de taille au camp), sinon la source des pistes (objet, atelier du camp).
func _cible_evenement(ev: String) -> Dictionary:
	for r in Donnees.recettes:
		if str(r.get("evenement", "")) == ev and Etat.savoir_atteint(r):
			return _cible_recette(r, 0)
	# un minerai (« extrait_<minerai> ») : la roche où l'on voit sa veine
	var mi: Dictionary = Donnees.minage.get("minerais", {}).get(ev.trim_prefix("extrait_"), {}) if ev.begins_with("extrait_") else {}
	if not mi.is_empty():
		return _cible_ressource(str(mi["ressource"]), 0)
	return _cible_source(Pistes.source_evenement(ev), 0)


func _cible_source(s: Dictionary, prof: int) -> Dictionary:
	if s.has("recette"):
		return _cible_recette(s["recette"], prof)
	if s.has("entree") and not s.get("chaque_jour", false):
		return _cible_poste(s, prof)
	if s.has("objet"):
		var oid := str(s["objet"])
		var o := _objet_proche(func(o): return str(o.def.get("id", "")) == oid)
		return {} if o == null else {"objet": o}
	return {}


## Recette : d'abord l'outil qu'elle demande, puis l'ingrédient qui manque ; tout est là -> l'atelier.
func _cible_recette(r: Dictionary, prof: int) -> Dictionary:
	var req: Dictionary = r.get("requiert", {})
	if r.get("camp", false):
		return _cible_batiment(r, prof)
	if req.has("outil") and Etat.disponible(str(req["outil"])) < 1:
		return _cible_ressource(str(req["outil"]), prof + 1)
	var cout: Dictionary = r.get("cout", {})
	for res in cout:
		if Etat.disponible(str(res)) < int(cout[res]):
			return _cible_ressource(str(res), prof + 1)
	var lieu := Donnees.lieu_de_fabrication(r)
	return {"ui": "fabriquer"} if lieu == "" else _cible_lieu(lieu, prof)


## Le bâtiment ou le feu où cela se fait : allumé d'abord, éteint sinon (on le rallume) ; aucun -> le bâtir.
func _cible_lieu(lieu: String, prof: int) -> Dictionary:
	for eteint in [false, true]:
		var o := _objet_proche(func(o): return Donnees.tient_lieu(o.def, lieu) and o.eteint == eteint and o.chantier.is_empty())
		if o != null:
			return {"objet": o}
	if prof < PROFONDEUR_MAX:
		var bat := Repertoire.recette_de(lieu)
		if not bat.is_empty():
			return _cible_recette(bat, prof + 1)
	return {}


## Ce qu'un poste du camp transforme (le cuir, au cadre à tanner) : ce qui y entre, puis le poste.
func _cible_poste(s: Dictionary, prof: int) -> Dictionary:
	for res in s.get("entree", {}):
		if Etat.disponible(str(res)) < int(s["entree"][res]):
			return _cible_ressource(str(res), prof + 1)
	return _cible_lieu(str(s["objet"]), prof)


## Bâtiment : son savoir d'abord, puis la fenêtre Bâtiments pour poser son plan, puis ce qui manque au
## plan posé, puis le plan lui-même.
func _cible_batiment(r: Dictionary, prof: int) -> Dictionary:
	if not Etat.savoir_atteint(r):
		return _cible_savoir(str(r["requiert"]["technologie"]))
	# le plan déjà posé, même loin de lui : on cherche encore ce qui lui manque
	var plan: Node = null
	for o in partie.camp.chantiers():
		if str(o.chantier.get("recette", "")).get_slice("@", 0) == str(r["id"]):
			plan = o
	if plan == null:
		# il se pose autour du feu de la tribu : de loin, la flèche ramène d'abord au camp (critique du 23/12)
		var zone: Array = partie.camp.zone_de_pose(r)
		var feu: Node = partie.feu_tribu()
		if feu != null and not zone.is_empty() and partie.humain.position.distance_to(zone[0]) > float(zone[2]) + 100.0:
			return {"objet": feu}
		return {"ui": "camp"}
	# d'abord tout réunir : avec des feuilles au sac mais pas de bois, la flèche restait sur le chantier
	# (critique du 23/12) ; puis retour au plan pour tout y déposer
	var m: Dictionary = partie.camp.manque(plan)
	for res in m:
		if Etat.disponible(str(res)) < int(m[res]):
			var c := _cible_ressource(str(res), prof + 1)
			if not c.is_empty():
				return c
	return {"objet": plan}


## Ressource : l'objet le plus proche de la carte qui la donne, sinon la recette qui la fait.
func _cible_ressource(res: String, prof: int) -> Dictionary:
	var o := _objet_proche(func(o): return _donne(o, res))
	if o != null:
		return {"objet": o}
	# un filon repéré sur la carte du monde, si loin qu'il soit (scripts/reperes.gd)
	var loin = partie.monde.reperes.position_de(res, partie.humain.position) if partie.monde.get("reperes") != null else null
	if loin == null:
		loin = _au_loin(res)
	if loin != null:
		return {"pos": loin}
	if prof >= PROFONDEUR_MAX:
		return {}
	for s in Pistes.sources(res):
		if s.has("recette"):
			return _cible_recette(s["recette"], prof)
		if s.has("entree") and not s.get("chaque_jour", false):
			return _cible_poste(s, prof)
	return {}


## Rien aux alentours : la place la plus proche où la graine en a mis, au-delà des morceaux chargés
## (critique du 23/12 : cinq minutes à longer l'eau sans trouver d'argile). Cherchée un morceau à la fois,
## par anneaux ; null tant qu'on cherche, ou s'il n'y en a pas à portée.
var _loins: Dictionary = {}          # ressource -> {"pos", "cle"} ou {} (rien)
var _loins_vides: Dictionary = {}    # clés où l'on est allé pour rien
var _loins_gen: Object = null        # la carte de ces trouvailles
var _loins_cherche := ""             # ressource en cours de recherche


func _au_loin(res: String):
	var m: Node = partie.monde
	if not ("gen" in m) or m.gen == null or not m.au_grand_air(partie.humain.position):
		return null
	if _loins_gen != m.gen:
		_loins_gen = m.gen
		_loins.clear()
		_loins_vides.clear()
	var t: Dictionary = _loins.get(res, {})
	if t.has("pos"):
		if m.retires.has(t["cle"]) or partie.humain.position.distance_to(t["pos"]) < 60.0:
			_loins_vides[t["cle"]] = true      # sur place, _objet_proche l'aurait vu : il n'y est plus
			_loins.erase(res)
			return null
		return t["pos"]
	# rien trouvé : on ne recherche que si l'on a bien changé d'endroit
	if t.has("depuis") and partie.humain.position.distance_to(t["depuis"]) < 600.0:
		return null
	if _loins_cherche == "":
		_chercher_au_loin(res)
	return null


func _chercher_au_loin(res: String) -> void:
	_loins_cherche = res
	var carte: Node = partie.monde
	var gen = carte.gen
	var p: Vector2 = partie.humain.position
	var cote: float = gen.n_morceau * gen.case_u
	var c := Vector2i((p / cote).floor())
	var trouve := {}
	var note := INF
	for anneau in range(0, int(_conf().get("anneaux_au_loin", 6)) + 1):
		for y in range(-anneau, anneau + 1):
			for x in range(-anneau, anneau + 1):
				if maxi(absi(x), absi(y)) != anneau:
					continue
				# un morceau de temps en temps : le jeu ne doit pas saccader pendant qu'on cherche
				for i in 1 if anneau < 2 else 4:
					await get_tree().process_frame
				if not is_instance_valid(carte) or _loins_gen != gen or carte != partie.monde or carte.gen != gen:
					_loins_cherche = ""
					return
				for o in gen.morceau(c.x + x, c.y + y)["objets"]:
					var cle := str(o.get("cle", ""))
					if cle == "" or carte.retires.has(cle) or _loins_vides.has(cle) or carte.etats.get(cle, {}).get("epuise", false):
						continue
					if not Donnees.objets.get(str(o["id"]), {}).get("ressource", {}).has(res):
						continue
					# derrière un lac ou un fleuve : après ceux que l'on rejoint à pied
					var d: float = p.distance_to(o["pos"]) + 6.0 * gen._eau_sur_la_ligne(p, o["pos"])
					if d < note:
						note = d
						trouve = {"pos": o["pos"], "cle": cle}
		if not trouve.is_empty():
			break
	_loins[res] = trouve if not trouve.is_empty() else {"depuis": p}
	_loins_cherche = ""


static func _recette(id: String) -> Dictionary:
	for r in Donnees.recettes:
		if str(r.get("id", "")) == id:
			return r
	return {}


func _donne(o: Node, res: String) -> bool:
	var d: Dictionary = o.def
	if o.epuise or o.sans_fruits():
		return o.donne().has(res)
	# une roche : le minerai que l'on y voit (pierre verte, étain des graviers…)
	if d.has("minage"):
		var mid := Minage.minerai(o)
		if mid != "" and str(Donnees.minage.get("minerais", {}).get(mid, {}).get("ressource", mid)) == res:
			return true
	if d.get("ressource", {}).has(res):
		return true
	return res == "pierre" and int(d.get("minage", {}).get("pierre_par_coup", 0)) > 0


func _donne_aliment(o: Node) -> bool:
	if str(o.def.get("action", "")) in ["chasser", "pecher"]:
		return false
	for r in (o.donne() if o.sans_fruits() else o.def.get("ressource", {})):
		if Donnees.ressources.get(r, {}).get("aliment") != null:
			return true
	return false


## L'objet de la carte le plus proche du personnage qui satisfait « filtre », en préférant ceux sur
## lesquels on peut agir tout de suite (un arbre sans biface en main passe après les branches).
func _objet_proche(filtre: Callable) -> Node:
	var h: Vector2 = partie.humain.position
	var meilleur: Node = null
	var note := INF
	if not partie.monde.has_method("par_distance"):    # ancien moteur latéral (tests) : pas de carte
		return null
	for g in partie.monde.par_distance(h):
		if g[0] > minf(PORTEE_RECHERCHE, note):
			break                 # tout ce qui reste est plus loin que ce qu'on a trouvé
		for o in g[1]:
			if not is_instance_valid(o):
				continue
			var d: float = o.position.distance_to(h)
			if d > PORTEE_RECHERCHE or d >= note or not ("def" in o) or not o.visible \
					or not o.has_method("est_interactif") or not o.est_interactif() or not filtre.call(o):
				continue
			var n := d + (0.0 if o.verifier().get("ok", true) else 600.0)
			# on vient d'essayer d'y aller sans y arriver : un autre d'abord (critique du 23/12)
			if partie.humain.has_method("evite") and partie.humain.evite(o):
				n += 600.0
			if n < note:
				note = n
				meilleur = o
	return meilleur


## Un point d'eau douce (lac, rivière, fleuve) autour de p (cercles de plus en plus larges, quelques dizaines d'essais).
func _eau_pres(p: Vector2):
	var k: Node = partie.monde
	if not k.has_method("eau_a"):
		return null
	var r := 24.0
	while r <= 640.0:
		var n := maxi(8, int(r / 12.0))
		for i in n:
			var a := TAU * float(i) / float(n)
			var q := p + Vector2(cos(a), sin(a)) * r
			var e: int = k.eau_a(q)
			if e != 0 and e != 2:      # lac, rivière, fleuve : la mer est salée
				return q
		r += 24.0
	return null


# ------------------------------------------------------------------ contourner l'eau
## La flèche allait tout droit, et menait dans la mer (critique du 23/12). S'il y a un lac, un fleuve ou
## la mer sur la ligne, un chemin à pied se cherche sur une grille large (« detour_pas_px »), quelques
## cases par image, et la flèche montre le point le plus loin de ce chemin qu'on rejoint en ligne droite.
var _chemin: PackedVector2Array = []
var _chemin_vers := Vector2.INF
var _chemin_cherche := false
var _chemin_rang := 0
var _etape_detour := Vector2.INF


func _point_cible() -> Vector2:
	if _cible.has("objet") and is_instance_valid(_cible["objet"]):
		return _cible["objet"].position
	return _cible.get("pos", Vector2.INF)


func _suivre_detour() -> void:
	_etape_detour = Vector2.INF
	var but := _point_cible()
	var m: Node = partie.monde
	if but == Vector2.INF or not ("gen" in m) or m.gen == null:
		return
	var h: Vector2 = partie.humain.position
	if not m.au_grand_air(h) or not m.au_grand_air(but) or m.gen._eau_sur_la_ligne(h, but) <= 0.0:
		return
	if _chemin_vers.distance_to(but) > 64.0:
		if not _chemin_cherche:
			_chercher_detour(h, but)
		return
	if _chemin.is_empty():
		return      # pas de passage à pied : tout droit
	# avancer sur le chemin, puis viser le plus loin qu'on rejoint sans eau
	while _chemin_rang < _chemin.size() - 1 and h.distance_to(_chemin[_chemin_rang + 1]) <= h.distance_to(_chemin[_chemin_rang]):
		_chemin_rang += 1
	if h.distance_to(_chemin[_chemin_rang]) > 500.0:
		_chemin_vers = Vector2.INF      # parti ailleurs : à refaire
		return
	for k in range(mini(_chemin_rang + 8, _chemin.size() - 1), _chemin_rang, -1):
		if m.gen._eau_sur_la_ligne(h, _chemin[k]) <= 0.0:
			_etape_detour = _chemin[k]
			return
	_etape_detour = _chemin[mini(_chemin_rang + 1, _chemin.size() - 1)]


func _chercher_detour(de: Vector2, but: Vector2) -> void:
	_chemin_cherche = true
	var gen = partie.monde.gen
	var pas := float(_conf().get("detour_pas_px", 64))
	var reste := int(_conf().get("detour_cases_max", 9000))
	var a := Vector2i((de / pas).round())
	var b := Vector2i((but / pas).round())
	var eau := {}
	var mouille := func(p: Vector2) -> bool:
		var s := Vector2i((p / gen.case_u).round())
		if not eau.has(s):
			eau[s] = gen.sommet_brut(s.x, s.y)[2] in ["mer", "douce", "fleuve"]
		return eau[s]
	# A* : des casiers par coût, sans tri
	var cout := {a: 0.0}
	var vient := {}
	var vus := {}
	var casiers := {}
	var f0 := int(Vector2(b - a).length() * 4.0)
	casiers[f0] = [a]
	var f := f0
	var arrivee = null
	var vides := 0
	while reste > 0 and vides < 40:
		if not casiers.has(f) or casiers[f].is_empty():
			f += 1
			vides += 1
			continue
		vides = 0
		var c: Vector2i = casiers[f].pop_back()
		if vus.has(c):
			continue
		vus[c] = true
		reste -= 1
		if Vector2(b - c).length() < 1.5:
			arrivee = c
			break
		if reste % 20 == 0:
			await get_tree().process_frame
			if partie == null or partie.monde == null or partie.monde.gen != gen:
				_chemin_cherche = false
				return
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var v := c + Vector2i(dx, dy)
				if v == c or vus.has(v):
					continue
				if [1.0, 0.75, 0.5, 0.25].any(func(q): return mouille.call((Vector2(c) + Vector2(dx, dy) * q) * pas)):
					continue
				var n: float = cout[c] + Vector2(dx, dy).length()
				if n < cout.get(v, INF):
					cout[v] = n
					vient[v] = c
					var fv := maxi(f, int((n + Vector2(b - v).length()) * 4.0))
					casiers.get_or_add(fv, []).append(v)
	_chemin = PackedVector2Array()
	_chemin_rang = 0
	_chemin_vers = but
	if arrivee != null:
		var c: Vector2i = arrivee
		while true:
			_chemin.append(Vector2(c) * pas)
			if not vient.has(c):
				break
			c = vient[c]
		_chemin.reverse()
		_chemin.append(but)
	_chemin_cherche = false


## Ce que montre la flèche se voit à travers l'arbre qui le cache.
func _devoiler() -> void:
	var m: Node = partie.monde
	if not ("a_voir" in m):
		return
	m.a_voir = _cible["objet"] if _cible.has("objet") and is_instance_valid(_cible["objet"]) else null
	if m.a_voir != null and m.a_voir.position.distance_to(partie.humain.position) < 700.0:
		for o in m.autour(m.a_voir.position, 160.0):
			if o.has_method("surveiller_personnage"):
				o.surveiller_personnage()


# ------------------------------------------------------------------ affichage
func _afficher(pause: bool) -> void:
	var e := courant()
	var panneau: bool = hud != null and hud._panneau != null
	_carte.visible = not e.is_empty() and not panneau
	_arreter.visible = _carte.visible
	if _carte.visible:
		_habiller()
	if not _carte.visible:
		_fleche.visible = false
		return
	var av := avancement(e.get("condition", {}))
	_progres.text = "" if av.is_empty() else "%d/%d" % av
	var attente := murit(e.get("condition", {}))
	var mots := str(e.get("objectif", ""))
	if attente > 0.0:
		mots = str(_conf().get("attente", Langue.t("Le savoir mûrit…")))
		_progres.text = "%d s" % ceili(attente)
	elif _cible.has("sortir"):
		mots = str(_conf().get("sortir" if partie.monde.sous_terre(partie.humain.position) else "sortir_maison", mots))
	if _objectif.text != mots:
		_objectif.text = mots
		_carte.reset_size()
	_progres.visible = _progres.text != ""
	var parle := _parle > 0.0
	if _parole.visible != parle:
		_parole.visible = parle
		_carte.reset_size()
	var ecran := _ecran()
	_carte.position = _place_carte(ecran)
	_arreter.position = _carte.position + Vector2(_carte.size.x - _arreter.size.x + 3.0, -2.0)
	# la main du guide respire doucement pendant qu'il parle
	_main.modulate.a = 0.75 + 0.25 * sin(_t * 4.0) if parle else 1.0
	_placer_fleche(pause)


## En haut au centre ; sur un écran étroit, glissée entre les besoins et les icônes du haut, ou
## dessous s'il n'y a pas la place : elle ne recouvre jamais un bouton.
func _place_carte(ecran: Vector2) -> Vector2:
	var x: float = round((ecran.x - _carte.size.x) / 2.0)
	if hud == null or not hud.has_method("place_en_haut"):
		return Vector2(x, 3.0)
	var libre: Rect2 = hud.place_en_haut()
	if libre.size.x >= _carte.size.x:
		return Vector2(round(clampf(x, libre.position.x, libre.end.x - _carte.size.x)), 3.0)
	return Vector2(x, libre.end.y)


func _placer_fleche(pause: bool) -> void:
	_fleche.visible = false
	if pause or _cible.is_empty() or _fleche.texture == null:
		return
	# on choisit où poser un plan : plus de bouton à montrer (critique du 23/12)
	if "placement" in partie and not partie.placement.is_empty() or "hud" in partie and partie.hud != null and partie.hud.trace.actif:
		return
	var balance := sin(_t * 5.0) * 2.0
	var taille := _fleche.size
	if _cible.has("ui"):
		var b: Control = hud.bouton_guide(str(_cible["ui"])) if hud and hud.has_method("bouton_guide") else null
		if b == null or not b.is_visible_in_tree():
			return
		var r := b.get_global_rect()
		var o := get_global_rect().position
		# sous le bouton, pointée vers lui
		_fleche.rotation = PI
		_fleche.position = Vector2(r.get_center().x - o.x - taille.x / 2.0, r.end.y - o.y + 2.0 + balance)
		_fleche.visible = true
		return
	var monde_pos: Vector2
	var pied := Vector2.INF          # le bas de l'objet, s'il y en a un
	if _cible.has("objet"):
		if not is_instance_valid(_cible["objet"]) or not _cible["objet"].visible:
			_cible = {}
			return
		var ob: Node = _cible["objet"]
		var haut: float = ob.rect_clic().position.y if ob.has_method("rect_clic") else ob.position.y - 16.0
		monde_pos = Vector2(ob.position.x, haut - 2.0)
		pied = ob.position
	else:
		monde_pos = _cible["pos"]
	# au fond d'une grotte ou chez soi, ce qu'on cherche dehors est d'abord derrière la sortie
	if not partie.monde.au_grand_air(partie.humain.position) and partie.monde.au_grand_air(monde_pos):
		monde_pos = partie.monde.issue(partie.humain.position)
	if _etape_detour != Vector2.INF:
		# de l'eau entre les deux : d'abord le prochain point du chemin qui la contourne
		monde_pos = _etape_detour
		pied = Vector2.INF
	var ecran_px: Vector2 = partie.monde.vers_ecran(monde_pos)
	var p := ecran_px / float(Donnees.ECHELLE_ART)
	if hud and hud.has_method("haut_du_plan") and _cible.has("objet") and _etape_detour == Vector2.INF:
		p.y = minf(p.y, hud.haut_du_plan(_cible["objet"]) - 2.0)
	var ecran := _ecran()
	var marge := 12.0
	var dedans := Rect2(Vector2(marge, marge + 24.0), ecran - Vector2(marge * 2.0, marge * 2.0 + 24.0))
	if dedans.has_point(p):
		_fleche.rotation = 0.0
		_fleche.position = p - Vector2(taille.x / 2.0, taille.y) + Vector2(0, balance)
	else:
		# hors de vue : au bord de l'écran, pointée vers la chose
		var centre := ecran / 2.0
		var dir := (p - centre).normalized()
		var bord := _au_bord(centre, dir, dedans)
		_fleche.rotation = dir.angle() - PI / 2.0
		_fleche.position = bord - taille / 2.0 + dir * balance
	# la carte du guide la cacherait : la flèche se met dessous (ou sous l'objet) et vise vers le haut
	var carte := Rect2(_carte.position, _carte.size).grow(2.0)
	if carte.intersects(Rect2(_fleche.position, taille)):
		var bas := carte.end.y
		if pied != Vector2.INF:
			var y: float = partie.monde.vers_ecran(pied).y / float(Donnees.ECHELLE_ART)
			bas = clampf(y, bas, ecran.y - marge - taille.y)
		var c := Vector2(_fleche.position.x + taille.x / 2.0, bas + taille.y / 2.0 + 3.0)
		_fleche.rotation = (p - c).angle() - PI / 2.0
		_fleche.position = c - taille / 2.0 + Vector2(0, absf(balance))
	_fleche.visible = true


## Taille de l'écran en unités d'interface (celle de la racine du HUD).
func _ecran() -> Vector2:
	if hud and hud.has_method("_taille_ecran"):
		return hud._taille_ecran()
	return get_viewport_rect().size / float(Donnees.ECHELLE_ART)


static func _au_bord(c: Vector2, dir: Vector2, r: Rect2) -> Vector2:
	var t := INF
	if dir.x > 0.001:
		t = minf(t, (r.end.x - c.x) / dir.x)
	elif dir.x < -0.001:
		t = minf(t, (r.position.x - c.x) / dir.x)
	if dir.y > 0.001:
		t = minf(t, (r.end.y - c.y) / dir.y)
	elif dir.y < -0.001:
		t = minf(t, (r.position.y - c.y) / dir.y)
	return c + dir * (t if t < INF else 0.0)
