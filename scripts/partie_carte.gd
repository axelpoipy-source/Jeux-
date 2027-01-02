extends "res://scripts/partie.gd"
## Une tentative sur la carte vue de dessus. Reprend la partie de la vue de côté (interface,
## atelier, recettes, savoirs, vitesse, zoom, défaite) et remplace ce qui touchait à la bande de
## sol : monde, caméra, déplacements, toucher, lieux des recettes, sauvegarde.

const ScriptCarte := preload("res://scripts/carte.gd")
const ScriptHeros := preload("res://scripts/heros_carte.gd")
const FICHIER_CARTE := "user://sauvegarde_carte.json"
const ScriptCreation := preload("res://scripts/creation_personnage.gd")
const ScriptCamp := preload("res://scripts/camp.gd")

var meteo: Node2D = null               # le temps qu'il fait (scripts/meteo_carte.gd)
var _ambiance: CanvasModulate
var joystick: Control = null          # manette virtuelle des écrans tactiles
var _cam := Vector2(NAN, NAN)
var _cam_vit := Vector2.ZERO
var ensemble: Node = null             # jouer à plusieurs (scripts/ensemble.gd)
var camp: Node = null                 # le campement (scripts/camp.gd)
var interieurs: Node = null           # entrer dans les habitations et s'y installer (scripts/interieurs.gd)
var accueil := false                  # nouvelle partie : on compose d'abord son personnage
var creation: CanvasLayer = null      # l'écran de création ouvert (scripts/creation_personnage.gd)
var vue_haute := false                # on regarde la cité d'en haut, sans diriger son personnage
var chez_l_hote := false              # le monde montré est celui d'un hôte : jamais gardé ici comme sa propre partie
var placement: Dictionary = {}        # bâtiment en cours de placement : {"recette", "pos", "fantome", "ok"}


func _ready() -> void:
	# la carte a sa propre sauvegarde : elle ne se mêle pas à celle de la vue de côté
	Etat.FICHIER_SAUVEGARDE = "user://essai_3d.json" if OS.has_feature("essai3d") else FICHIER_CARTE      # l'essai de la 3D ne touche jamais aux parties du jeu en ligne
	# le jeu lancé pour de vrai ; les tests, qui posent la scène eux-mêmes, commencent aussitôt
	accueil = get_tree().current_scene == self
	if accueil and Etat.option("creatif") and FileAccess.file_exists(Etat.fichier_du_mode(true)):       # on rouvre la partie que l'on a quittée
		Etat.FICHIER_SAUVEGARDE = Etat.fichier_du_mode(true)
	Sons.partie = self
	Suivi.partie = self
	_ambiance = CanvasModulate.new()
	add_child(_ambiance)
	camp = ScriptCamp.new()
	camp.partie = self
	add_child(camp)
	interieurs = preload("res://scripts/interieurs.gd").new()
	interieurs.partie = self
	add_child(interieurs)
	ensemble = preload("res://scripts/ensemble.gd").new()
	ensemble.partie = self
	add_child(ensemble)
	if voulue_en_3d():
		Donnees.passer_au_lisse(true)
		get_viewport().canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		vue3d = preload("res://scripts/vue3d/vue_3d.gd").new()
		add_child(vue3d)
		vue3d.configurer(self)
	super._ready()
	Etat.evenement.connect(_inconnu_approche)
	var couche := CanvasLayer.new()
	couche.layer = 5
	add_child(couche)
	joystick = preload("res://scripts/joystick.gd").new()
	joystick.partie = self
	couche.add_child(joystick)


var vue3d: Node3D = null            # le monde montré en 3D (scripts/vue3d/), ou null


## La 3D attend l'accord d'Axel pour remplacer la carte plate : on l'ouvre par « -- vue3d » au lancement, ou par
## ?vue3d dans l'adresse de la page.
var forcer_3d := false


func voulue_en_3d() -> bool:
	if forcer_3d or OS.has_feature("essai3d"):
		return true
	if "vue3d" in OS.get_cmdline_user_args():
		return true
	return OS.has_feature("web") and str(JavaScriptBridge.eval("location.search")).contains("vue3d")


func _construire(graine: int) -> void:
	if ensemble.etat in ["ouverture", "hote"]:
		ensemble.arreter()        # l'hôte change de monde : ses invités rentrent chez eux
	if monde:
		monde.queue_free()
		await monde.tree_exited
	_jour_vu = -1
	_renfort_attendu = false
	_venant = null
	monde = ScriptCarte.new()
	monde.visible = not Souffle.actif        # rien ne se dessine derrière la cinématique
	add_child(monde)
	move_child(monde, 0)
	await monde.construire(graine)
	if Souffle.trop():
		await Souffle.pause()
	if vue3d != null:
		vue3d.montrer(monde)
	monde.camp = camp
	monde.interieurs = interieurs
	# jour et nuit, saisons (le sol blanchit l'hiver, sauf aux zones chaudes) et météo
	var amb: Dictionary = Donnees.ambiance.duplicate()
	amb.erase("lucioles")
	var cycle: Node = preload("res://scenes/cycle_jour.tscn").instantiate()
	monde.add_child(cycle)
	cycle.cle_couleurs = "couleurs_carte"
	cycle.configurer(monde, amb, _ambiance, null)
	monde.brancher_cycle(cycle)
	if Souffle.trop():
		await Souffle.pause()
	# le monde vivant : tribus voisines qui naissent et grandissent avec la nôtre (data/monde_vivant.json)
	monde.vivant = preload("res://scripts/monde_vivant.gd").new()
	monde.add_child(monde.vivant)
	monde.vivant.configurer(monde)
	# la cité de l'Antiquité (data/cite.json)
	vue_haute = false
	monde.cite = preload("res://scripts/cite.gd").new()
	monde.add_child(monde.cite)
	monde.cite.configurer(monde, self)
	# la bête affamée qui vient voler la nuit (data/clotures.json « maraude »)
	monde.maraude = preload("res://scripts/maraude.gd").new()
	monde.add_child(monde.maraude)
	monde.maraude.configurer(self)
	# les gens : leur caractère, leurs souvenirs, ce qu'ils se disent (data/ames.json)
	monde.ames = Ames.new()
	monde.add_child(monde.ames)
	monde.ames.configurer(self, monde)
	# filons des passages d'âge : marqués sur la carte du monde dès qu'on sait s'en servir
	monde.reperes = Reperes.new()
	monde.add_child(monde.reperes)
	monde.reperes.configurer(monde, self)
	if Souffle.trop():
		await Souffle.pause()
	meteo = preload("res://scripts/meteo_carte.gd").new()
	monde.add_child(meteo)
	meteo.configurer(monde, cycle)
	if Souffle.trop():
		await Souffle.pause()
	annuler_placement()
	camp.reservations.clear()
	humains.clear()
	humain = null
	camera = Camera2D.new()
	monde.add_child(camera)
	camera.zoom = Vector2(_zoom, _zoom)
	camera.make_current()
	_cam = Vector2(NAN, NAN)


var _grotte_depart: Node = null       # la grotte d'où l'on sort au début de cette partie


## Point de départ : la terre ferme d'un biome accueillant, près de l'eau douce, cherchée en
## anneaux autour de l'origine (reproductible : ne dépend que de la graine).
## pour_grotte : il faut aussi la place d'une grotte ; les parties d'avant le 23/12 ne la demandaient pas.
func point_de_depart(pour_grotte := true) -> Vector2:
	return Souffle.d_une_traite(_chercher_depart.bind(pour_grotte))


func _chercher_depart(pour_grotte := true) -> Vector2:
	var grotte: Dictionary = Donnees.carte.get("depart", {}).get("grotte", {}) if pour_grotte else {}
	var defaut := Vector2.ZERO        # la première place trouvée, si aucune n'a la place d'une grotte
	var d: Dictionary = Donnees.carte.get("depart", {})
	var biomes: Array = d.get("biomes", ["plaine"])
	var r_eau := int(d.get("eau_a_moins_de_cases", 10))
	var pres: Dictionary = d.get("pres_d_une_foret", {})       # aucun arbre en plaine : le bois doit être tout près
	if int(pres.get("depuis_version", 1)) > Etat.version_monde:
		pres = {}
	var second := Vector2.ZERO        # une bonne place, mais sous les arbres : on préfère la prairie, s'il y en a une guère plus loin
	var loin := 0
	var gen: GenerateurCarte = monde.gen
	var c := gen.case_u
	for rayon in range(0, int(d.get("recherche_cases", 600)), 6):
		if second != Vector2.ZERO and rayon > loin:
			return second
		var points := maxi(1, rayon)       # un essai toutes les ~6 cases sur l'anneau
		for k in points:
			if Souffle.trop():
				await Souffle.pause()
			var a := TAU * k / float(points)
			var i := roundi(cos(a) * rayon)
			var j := roundi(sin(a) * rayon)
			var s := gen.sommet_brut(i, j)
			if s[2] != "" or not (s[1] in biomes):
				continue
			if second != Vector2.ZERO and not (s[1] in pres["biomes"]):
				continue
			# eau douce à proximité (sommets voisins, échantillonnés)
			if not _eau_douce_autour(gen, i, j, r_eau):
				continue
			if not pres.is_empty() and not _milieu_autour(gen, i, j, pres):
				continue
			var p := Vector2(i * c + c * 0.5, j * c + c * 0.5)
			# un bout de terre entre les eaux, trop petit pour la grotte : on cherche plus loin
			if grotte.is_empty() or await _place_pour_grotte(p, grotte):
				if pres.is_empty() or s[1] in pres["biomes"]:
					return p
				if second == Vector2.ZERO:
					second = p
					loin = rayon + int(pres["detour_cases"])
				continue
			if defaut == Vector2.ZERO:
				defaut = p
	return second if second != Vector2.ZERO else defaut


func _eau_douce_autour(gen: GenerateurCarte, i: int, j: int, r_eau: int) -> bool:
	for e in range(2, r_eau + 1, 2):
		for q in 8:
			var b := TAU * q / 8.0
			var t := gen.sommet_brut(i + roundi(cos(b) * e), j + roundi(sin(b) * e))
			if t[2] in ["douce", "riviere", "fleuve"]:
				return true
	return false


## Assez de forêt autour du départ ? (generation.json « depart » « pres_d_une_foret » : sur « points » sommets
## de deux cercles à « cases » au plus, « au_moins » sont en forêt)
func _milieu_autour(gen: GenerateurCarte, i: int, j: int, c: Dictionary) -> bool:
	var vus := 0
	var n := int(c["points"])
	for k in n:
		var q := Vector2.from_angle(TAU * k / n) * float(c["cases"]) * (1.0 if k % 2 == 0 else 0.6)
		if gen.milieu_de(gen.sommet_brut(i + roundi(q.x), j + roundi(q.y))) in c["milieux"]:
			vus += 1
	return vus >= int(c["au_moins"])


## Le terrain seul (sans ce qui y pousse, pas encore posé) laisse-t-il une place à la grotte autour de p ?
func _place_pour_grotte(p: Vector2, g: Dictionary) -> bool:
	for k in ESSAIS_GROTTE_LOIN:
		if Souffle.trop():
			await Souffle.pause()
		if _terrain_de_grotte(p, _essai_grotte(p, k, g), g):
			return true
	return false


## La k-ième place essayée pour la grotte, en spirale autour du départ.
func _essai_grotte(depart: Vector2, k: int, g: Dictionary) -> Vector2:
	var r := float(g["distance_max_px"]) * sqrt(k / float(ESSAIS_GROTTE))
	return (depart + Vector2(cos(k * 2.4), sin(k * 2.4)) * r).round()


## Au sec, et sa porte se rejoint à pied depuis le départ.
func _terrain_de_grotte(depart: Vector2, q: Vector2, g: Dictionary) -> bool:
	return _sol_ferme(_emprise_grotte(q, g).grow(8.0)) and _rejoignable(depart, q + Vector2(0, float(g["sortie_px"])))


func demarrer() -> void:
	var lien: Array = ensemble.invitation()
	if accueil and not lien.is_empty():
		ouvrir_invitation(lien[0], lien[1])
	else:
		super.demarrer()


## Le lien d'un ami (demande d'Axel du 23/12 : « c'est complexe ») : un seul écran, « Rejoindre la
## partie de… », un seul bouton, puis l'état en direct. Ni cinématique ni monde à soi à construire.
func ouvrir_invitation(c: String, nom: String) -> void:
	ensemble._a_rejoindre = ""
	ensemble.hote_nom = nom
	creation = ScriptCreation.new()
	creation.hud = hud
	creation.ensemble = ensemble
	creation.annulable = true
	creation.annule.connect(_rentrer_chez_soi, CONNECT_ONE_SHOT)
	creation.choisi.connect(func(personne): ensemble.rejoindre(c, nom, personne))
	_montrer_jeu(false)
	add_child(creation)


## L'invité est entré : l'écran d'attente s'efface.
func fermer_invitation() -> void:
	if creation != null and creation.ensemble != null:
		_montrer_jeu(true)
		creation.effacer()
		creation = null


## La croix de l'invitation : sa propre partie.
func _rentrer_chez_soi() -> void:
	fermer_invitation()
	ensemble.oublier_invitation()
	if monde == null:
		demarrer()


func _premiere_partie() -> void:
	if accueil:
		ouvrir_creation(Etat.graine_neuve())
	else:
		super._premiere_partie()


func nouvelle_tentative(meme_graine: bool) -> void:
	if accueil:
		ouvrir_creation(Etat.graine if meme_graine else Etat.graine_neuve())
	else:
		await super.nouvelle_tentative(meme_graine)


## Nouvelle partie du joueur (ordre voulu par Axel, 22/12) : la cinématique tout de suite, pendant que
## le monde se construit, puis « Démarrer », le personnage à composer, et il sort de sa grotte.
## Une colonie encore en vie est gardée : la croix de l'écran de création y ramène.
## creatif : le mode proposé d'abord ; l'écran laisse en changer.
func ouvrir_creation(g: int, creatif := Etat.creatif) -> void:
	if creation:
		return
	ensemble._a_rouvrir = ""
	var avant := {}
	if not Etat.invite and not chez_l_hote and Etat.vivant and monde != null and humain != null:
		sauvegarder()
		avant = JSON.parse_string(JSON.stringify(_instantane()))
	Engine.time_scale = 1.0
	vitesse_index = 0
	creation = ScriptCreation.new()
	creation.hud = hud
	creation.annulable = not avant.is_empty()
	creation.creatif = creatif
	creation.annule.connect(func(): _renoncer(avant), CONNECT_ONE_SHOT)
	_montrer_jeu(false)
	add_child(creation)
	var ecran := creation
	await ecran.avancer(0.05)
	var p: Vector2 = await _construire_monde(g, {}, ecran)
	ecran.choisi.connect(func(personne): _commencer(p, personne, ecran.creatif), CONNECT_ONE_SHOT)
	if vue3d != null:
		await vue3d.preparer(p)
	if is_instance_valid(ecran) and creation == ecran:
		ecran.monde_pret()


## Le jeu se fige et son interface se tait tant que la cinématique ou l'écran de création est devant.
func _montrer_jeu(oui: bool) -> void:
	get_tree().paused = not oui
	get_viewport().disable_3d = not oui      # derrière un écran qui couvre tout, peindre le monde en relief ne servait qu'à ralentir
	hud.visible = oui
	hud.process_mode = Node.PROCESS_MODE_ALWAYS if oui else Node.PROCESS_MODE_DISABLED


## La croix : la partie d'avant est rebâtie derrière l'écran, puis reprend où elle en était.
func _renoncer(avant: Dictionary) -> void:
	await charger(avant)
	_montrer_jeu(true)
	creation.effacer()
	creation = null


func _commencer(p: Vector2, personne: Dictionary, creatif := false) -> void:
	Apparence.donner(Etat.membres[0], personne)
	_prendre_mode(creatif)
	if creatif:
		Creatif.commencer()
	monde.visible = true
	_lancer(p)
	_montrer_jeu(true)
	if vue3d != null:
		await vue3d.poser_tout()
	creation.effacer()
	creation = null
	Suivi.commencer()
	hud.visible = false      # rien devant la grotte pendant qu'il en sort ; le guide parle ensuite
	await _sortir_au_jour()
	hud.visible = true
	hud.demarrer_guide()
	if creatif:
		hud.phrase_au_dessus(Creatif.texte("debut"), humain)
	sauvegarder()      # un rechargement de la page ne fait pas recomposer son personnage


## Survie et créatif ont chacun leur sauvegarde ; le dernier mode joué se rouvre au lancement.
func _prendre_mode(creatif: bool) -> void:
	Etat.FICHIER_SAUVEGARDE = Etat.fichier_du_mode(creatif)
	if Etat.option("creatif") != creatif:
		Etat.regler_option("creatif", creatif)


## Passer de la partie en survie à la partie en créatif, ou l'inverse (Réglages) : celle que l'on quitte
## est gardée ; l'autre reprend où elle en était, ou commence.
func changer_mode() -> void:
	var vers := not Etat.creatif
	if not FileAccess.file_exists(Etat.fichier_du_mode(vers)):
		ouvrir_creation(Etat.graine_neuve(), vers)
		return
	sauvegarder()
	Engine.time_scale = 1.0
	vitesse_index = 0
	_prendre_mode(vers)
	await charger()


## La langue du joueur change tout ce qui est lu dans data/ : la partie est gardée et le jeu se rouvre.
func changer_langue(l: String) -> void:
	if l == Langue.code:
		return hud.fermer_panneau()
	sauvegarder()
	Langue.garder(l)
	get_tree().paused = false
	Engine.time_scale = 1.0
	Donnees.charger()
	get_tree().reload_current_scene()


func _construire_et_lancer(g: int, personne: Dictionary = {}) -> void:
	_lancer(await _construire_monde(g, personne))
	hud.demarrer_guide()


## Le monde neuf, encore sans personne dessus ; renvoie la place où le fondateur commencera.
## ecran : l'écran de chargement à tenir au courant (rien : tout est construit d'un coup).
func _construire_monde(g: int, personne: Dictionary = {}, ecran: Node = null) -> Vector2:
	Etat.nouvelle_partie(g, personne)
	Technologies.reinitialiser()
	if ecran:
		Souffle.commencer(float(Donnees.cinematique["construction_ms"][0]))      # la cinématique ne saccade pas
	await _construire(g)
	chez_l_hote = false
	if ecran:
		await ecran.avancer(0.2)
	var depart: Vector2 = await _chercher_depart()
	monde.gen.depart = depart
	if ecran:
		# les morceaux de carte un par un, une image entre chacun : le chargement avance pour de vrai
		await monde.precharger(depart, func(part): await ecran.avancer(0.25 + 0.6 * part))
		await ecran.avancer(0.9)
	monde.suivre(depart, true)
	# pas de départ dans un arbre ou un rocher
	var p: Vector2 = await _poser_grotte_du_depart(depart)
	for k in 40:
		if monde.libre(p, 16.0):
			break
		p = depart + Vector2(cos(k * 2.4), sin(k * 2.4)) * (4.0 + k * 1.5)
	if Souffle.trop():
		await Souffle.pause()
	_poser_premiere_rencontre(p)
	await _poser_autour_du_depart(p)
	Souffle.finir()
	return p


## Le fondateur entre en scène en p.
func _lancer(p: Vector2) -> void:
	for m in Etat.membres:
		_creer_humain(m["id"], p)
	selectionner(humains.values()[0])
	signaler_tribu()
	_cadrer()
	hud.initialiser()
	Etat.dire(Langue.t("Graine %d. Un humain seul, à l'aube.") % Etat.graine)


const ESSAIS_GROTTE := 160 ## places essayées en spirale jusqu'à « distance_max_px »
const ESSAIS_GROTTE_LOIN := 400 ## et au-delà, si aucune ne convient
const PORTE_ENCOMBREE := 100000 ## une place dont la porte est bouchée (rocher, arbre) : en tout dernier recours
const LOIN_DE_L_EAU := 1000 ## une place de grotte sans eau proche passe après toutes les autres

## La grotte d'où sort le personnage au début d'une partie (data/carte/generation.json, « depart » « grotte ») ;
## renvoie la place devant son entrée, ou le départ lui-même si la graine n'en trouve pas.
func _poser_grotte_du_depart(depart: Vector2) -> Vector2:
	_grotte_depart = null
	var g: Dictionary = Donnees.carte.get("depart", {}).get("grotte", {})
	if g.is_empty() or not Donnees.objets.has(str(g.get("objet", ""))):
		return depart
	var sortie := Vector2(0, float(g["sortie_px"]))
	var mieux := Vector2(NAN, NAN)
	var moins := 1 << 30
	var r_eau: float = float(Donnees.carte["depart"].get("eau_a_moins_de_cases", 10)) * monde.case_u
	# ce qui peut gêner la grotte, trié une fois : la carte entière n'est pas relue à chaque essai
	var loin := float(g["distance_max_px"]) * sqrt(ESSAIS_GROTTE_LOIN / float(ESSAIS_GROTTE))
	var zone := _emprise_grotte(depart, g).grow(loin)
	var proches: Array = monde._tous().filter(func(o): return is_instance_valid(o) and _gene_grotte(o, zone))
	for k in ESSAIS_GROTTE_LOIN:
		# rien autour d'un départ serré entre les eaux : on cherche un peu plus loin
		if k >= ESSAIS_GROTTE and moins < PORTE_ENCOMBREE:
			break
		if Souffle.trop():
			await Souffle.pause()
		# en spirale autour du départ : la première place nette, sinon la moins encombrée
		var q := _essai_grotte(depart, k, g)
		if not _terrain_de_grotte(depart, q, g):
			continue
		var gene := _sous_la_grotte(q, g, proches).size()
		if not monde.libre(q + sortie, 16.0):
			gene += PORTE_ENCOMBREE
		# la soif vient vite : l'eau reste aussi proche de la grotte que du point de départ, si
		# c'est possible
		if monde.eau_proche(q + sortie, r_eau).is_empty():
			gene += LOIN_DE_L_EAU
		if gene < moins:
			moins = gene
			mieux = q
		if gene == 0:
			break
	if is_nan(mieux.x):
		return depart
	for o in _sous_la_grotte(mieux, g, proches):
		monde.retirer_objet(o)
	_grotte_depart = monde.placer_objet(str(g["objet"]), mieux)
	return mieux + sortie


## Ce que couvrent la grotte posée en q et le pas de sa porte.
func _emprise_grotte(q: Vector2, g: Dictionary) -> Rect2:
	var t := Vector2(float(g["emprise_px"][0]), float(g["emprise_px"][1]))
	return Rect2(q - Vector2(t.x / 2.0, t.y), t + Vector2(0, float(g["sortie_px"]) + 12.0))


func _sol_ferme(z: Rect2) -> bool:
	for j in 5:
		for i in 5:
			if monde.eau_a(z.position + z.size * Vector2(i, j) / 4.0) != 0:
				return false
	return true


## Ce qui pousse sous la grotte ou sur le pas de sa porte, et ce qui la cacherait.
func _sous_la_grotte(q: Vector2, g: Dictionary, parmi: Array) -> Array:
	var z := _emprise_grotte(q, g)
	return parmi.filter(func(o):
		if not is_instance_valid(o) or o.is_queued_for_deletion():
			return false
		return z.has_point(o.position) or _devant(o, z))


## Peut se trouver sous une grotte posée dans la zone z, ou devant elle.
func _gene_grotte(o: Node, z: Rect2) -> bool:
	if z.has_point(o.position):
		return true
	if not "def" in o or not o.def.has("sprite"):
		return false
	var t := Vector2(float(o.def["sprite"]["cadre"][0]), float(o.def["sprite"]["cadre"][1]))
	return Rect2(o.position - Vector2(t.x / 2.0, t.y), t).intersects(z)


## Un arbre planté plus bas, dont le feuillage cacherait l'entrée.
func _devant(o: Node, z: Rect2) -> bool:
	if not "def" in o or o.def.has("comportement") or not o.def.has("sprite") or o.position.y < z.end.y:
		return false
	var t := Vector2(float(o.def["sprite"]["cadre"][0]), float(o.def["sprite"]["cadre"][1]))
	return t.y > 40.0 and Rect2(o.position - Vector2(t.x / 2.0, t.y), t).intersects(z)


## Le personnage sort de l'ombre de la grotte, au moment où la cinématique s'efface.
func _sortir_au_jour() -> void:
	if not is_instance_valid(_grotte_depart) or humain == null:
		return
	var h := humain
	var dehors: Vector2 = h.position
	var duree := float(Donnees.carte["depart"]["grotte"]["sortie_s"])
	h.set_physics_process(false)
	h.set_process(false)
	h.position = Vector2(_grotte_depart.position.x, _grotte_depart.position.y + 1.0)
	h.vue = "face"
	if vue3d != null and vue3d._acteurs.has(h.get_instance_id()):
		vue3d._acteurs[h.get_instance_id()].placer(Vector2.DOWN)
	h.sprite.play(FabriqueSprites.nom(h.sprite, "marche", "face"))
	h.sprite.speed_scale = 0.6
	h.modulate = Color(0.05, 0.05, 0.08, 0.0)
	_recadrer()
	var tw := create_tween().set_parallel()
	tw.tween_property(h, "position", dehors, duree).set_delay(0.6)
	var jour := create_tween()       # une ombre dans l'ouverture, puis ses couleurs au soleil
	jour.tween_property(h, "modulate:a", 1.0, 0.4).set_delay(0.3)
	jour.tween_property(h, "modulate", Color.WHITE, duree * 0.7)
	await tw.finished
	if vue3d != null and vue3d.regard.veut_yeux():
		vue3d.lacet = PI                 # par ses yeux, il sort face au paysage, la grotte dans le dos
	if is_instance_valid(h):
		h.set_process(true)
		h.set_physics_process(true)


## Un premier inconnu à quelques centaines de pas du départ, pour que la tribu puisse se former
## (data/camp.json « rencontres ») ; reproductible : l'angle vient de la graine.
func _poser_premiere_rencontre(depart: Vector2) -> void:
	var rc: Dictionary = Donnees.camp.get("rencontres", {})
	_aubes_seul = 0
	if rc.is_empty():
		return
	_poser_pres_du_depart(depart, str(rc.get("objet", "etranger")), rc.get("distance_depart_px", [180, 260]),
		"premiere_rencontre", 10.0)


var _aubes_seul := 0      # aubes passées seul depuis le début de ce monde (_poser_premiere_rencontre)


## Si personne n'est venu à la n-ième aube (« approche_apres_aubes »), l'inconnu vient de lui-même
## se poser près du meneur (critique du 23/12 : quatre jours seul, feu allumé, sans voir
## l'inconnu posé à quelques centaines de pas). Ce n'est pas une rencontre de plus : le même inconnu
## se rapproche, à chaque aube tant qu'on est seul (data/camp.json « rencontres »).
func _inconnu_approche(ev: String) -> void:
	if ev != "aube_levee" or Etat.creatif or Etat.membres.size() != 1 or humain == null or monde == null:
		return
	var rc: Dictionary = Donnees.camp.get("rencontres", {})
	_aubes_seul += 1
	var apres := int(rc.get("approche_apres_aubes", 0))
	if apres <= 0 or _aubes_seul < apres:
		return
	var id := str(rc.get("objet", "etranger"))
	var inconnu: Node = null
	for o in monde.places:
		if is_instance_valid(o) and o.def.get("id", "") == id and not o.epuise:
			inconnu = o
	if inconnu == null:
		return
	var d: Array = rc.get("approche_px", [70, 110])
	if inconnu.position.distance_to(humain.position) <= float(d[1]):
		return
	var pres := _poser_pres_du_depart(humain.position, id, d, "inconnu_approche:%d" % _aubes_seul, 10.0)
	if pres == null:
		return
	monde.retirer_objet(inconnu)
	var m := str(rc.get("message_approche", ""))
	if m != "":
		Etat.dire(m)


var _venant: Node2D = null       # le nouveau venu encore en marche vers la tribu (_faire_venir_renfort)
var _venant_s := 0.0
var _jour_vu := -1               # dernier jour pour lequel on s'est demandé si quelqu'un vient
var _renfort_attendu := false    # il vient aujourd'hui, dès que le meneur est au grand jour


## La troisième personne de la tribu, au matin du cinquième jour (Axel, 23/12 ; data/camp.json
## « rencontres » « renfort »). Les membres sont numérotés dans l'ordre de leur venue : ce compte
## suffit à ne la faire venir qu'une fois. Un joueur invité n'est pas un villageois : il ne compte pas.
func _guetter_renfort() -> void:
	if Etat.invite or not Etat.vivant or Etat.creatif:
		return
	var rf: Dictionary = Donnees.camp.get("rencontres", {}).get("renfort", {})
	if Etat.jour != _jour_vu:
		_renfort_attendu = _jour_vu >= 0 and not rf.is_empty() and Etat.jour + 1 >= int(rf["jour"])
		_jour_vu = Etat.jour
	if not _renfort_attendu:
		return
	if Etat.prochain_id - 1 - Etat.joueurs.size() != int(rf["rang"]) - 1:
		_renfort_attendu = false
	elif _faire_venir_renfort(rf):
		_renfort_attendu = false


## Il paraît hors de l'écran et vient à pied vers le feu de la tribu, ou vers le meneur.
func _faire_venir_renfort(rf: Dictionary) -> bool:
	var feu := feu_tribu()
	if feu == null and monde.gen.rang_grotte(humain.position) >= 0:
		return false        # le meneur est sous terre : on l'attend dehors
	var but: Vector2 = feu.position if feu else humain.position
	var p := Vector2.INF
	for d in rf["distances_px"]:
		p = _place_pres_de(but, 0.0, d, "renfort", 4.0)
		if p != Vector2.INF:
			break
	monde.suivre(humain.position, true)
	if p == Vector2.INF:
		p = but + Vector2(12, 8)
	var portees: Array = Etat.membres.map(func(m): return int(m["variante"]))
	var libres: Array = rf["variantes"].filter(func(v): return not int(v) in portees)
	monde.position_arrivee = p
	var id: int = Etat.ajouter_membre(-1, int((libres if not libres.is_empty() else rf["variantes"])[0]))
	_venant = humains.get(id)
	_venant_s = 0.0
	if _venant and feu:
		_venant.aller_vers(but + (p - but).normalized() * 26.0)      # sans feu, il rattrape le meneur de lui-même
	Etat.dire(str(rf["message_feu" if feu else "message_meneur"]))
	return true


## Il est arrivé : on apprend son nom, au-dessus de sa tête.
func _suivre_venant(delta: float) -> void:
	if _venant == null:
		return
	if not is_instance_valid(_venant):
		_venant = null
		return
	_venant_s += delta
	var rf: Dictionary = Donnees.camp["rencontres"]["renfort"]
	var feu := feu_tribu()
	var pres: bool = humain != null and _venant.position.distance_to(humain.position) <= float(rf["accueil_px"]) \
		or feu != null and _venant.position.distance_to(feu.position) <= float(rf["accueil_px"])
	if not pres and _venant_s < float(rf["accueil_max_s"]):
		return
	var r: Dictionary = Donnees.population["rencontre"]
	var id: int = _venant.membre_id
	_venant = null
	Etat.alerter(id, r["message_accueil"] % Etat.membre(id)["nom"])
	if r.has("evenement_accueil"):
		Etat.signaler(r["evenement_accueil"])


## De quoi faire ses premiers gestes à portée de main (data/carte/generation.json, « depart »
## « autour ») : quelques silex, galets, branches, une souche à amadou… Le monde reste celui de la
## graine ; ces objets s'y ajoutent, posés par la graine, sur la terre ferme et atteignables à pied.
func _poser_autour_du_depart(depart: Vector2) -> void:
	var liste: Array = Donnees.carte.get("depart", {}).get("autour", [])
	for k in liste.size():
		var e: Dictionary = liste[k]
		if not Donnees.objets.has(str(e.get("objet", ""))):
			continue
		for i in int(e.get("nombre", 1)):
			if Souffle.trop():
				await Souffle.pause()
			_poser_pres_du_depart(depart, Donnees.a_la_place(str(e["objet"]), i), e.get("distance_px", [40, 160]),
				"autour:%d:%d" % [k, i], float(e.get("ecart_px", 12)), str(e.get("plutot_en", "")))


## Pose un objet du monde à une distance [min, max] du départ, sur une place libre, hors de l'eau,
## sans autre objet à moins d'ecart px, et rejoignable à pied en ligne droite (aucune eau
## infranchissable entre les deux). Rien n'est posé si la graine ne trouve pas de place.
func _poser_pres_du_depart(depart: Vector2, id: String, d: Array, sel: String, ecart: float, plutot_en := "") -> Node:
	var q := _place_pres_de(depart, _rayon_solide(id), d, sel, ecart, plutot_en)
	var pose: Node = monde.placer_objet(id, q) if q != Vector2.INF else null
	monde.suivre(depart, true)
	return pose


## La place elle-même (Vector2.INF si la graine n'en trouve pas) ; à l'appelant de recentrer le monde.
## plutot_en : biome préféré (une souche en forêt) ; les derniers essais s'en passent.
func _place_pres_de(depart: Vector2, rayon: float, d: Array, sel: String, ecart: float, plutot_en := "") -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, sel])
	for essai in 60:
		var a := rng.randf() * TAU
		var q := (depart + Vector2(cos(a), sin(a)) * rng.randf_range(float(d[0]), float(d[1]))).round()
		# les morceaux autour du départ sont déjà là ; suivre chaque essai les rechargeait sans cesse, et
		# les objets oubliés ne sont libérés qu'à la fin de l'image : des centaines de milliers de
		# nœuds selon la graine, jusqu'à faire planter le jeu au lancement
		if not monde.morceaux.has(monde.morceau_de(q)):
			monde.suivre(q, true)
		if is_instance_valid(_grotte_depart) and _emprise_grotte(_grotte_depart.position, Donnees.carte["depart"]["grotte"]).has_point(q):
			continue        # caché derrière la grotte, ou sur le pas de sa porte
		if monde.eau_a(q) != 0 or not monde.libre(q, 10.0) or not _rejoignable(depart, q) or _encombre(q, ecart):
			continue
		if plutot_en != "" and essai < 40 and monde.biome_a(q) != plutot_en:
			continue
		# les derniers essais se contentent d'une place serrée, plutôt que de ne rien poser
		if essai < 45 and _bouche_le_passage(q, rayon):
			continue
		return q
	return Vector2.INF


func _rejoignable(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 6.0))
	for k in n + 1:
		var q := a.lerp(b, float(k) / float(n))
		if monde.eau_bloque(q) and not monde.sur_pont(q) or monde.sur_une_paroi(q):
			return false
	return true


## Rayon solide qu'aurait cet objet (« peuplement » « solides »), 0 si l'on marche dessus.
func _rayon_solide(id: String) -> float:
	var def: Dictionary = Donnees.objets.get(id, {})
	var solides: Dictionary = Donnees.carte.get("peuplement", {}).get("solides", {})
	var part := float(solides.get(id, solides.get(def.get("categorie", ""), 0.0)))
	return FabriqueSprites.taille(def["sprite"]).x * part if part > 0.0 else 0.0


## Un objet solide posé en q laisserait-il un passage trop étroit avec un autre (grotte, arbre, rocher) ?
## Un tas de pierres contre la grotte coinçait le personnage entre les deux (23/12).
func _bouche_le_passage(q: Vector2, rayon: float) -> bool:
	if rayon <= 0.0:
		return false
	var passage := float(Donnees.carte.get("depart", {}).get("passage_px", 24))
	for o in monde.autour(q, rayon + passage + 40.0):
		if not o.visible or o.rayon_solide <= 0.0:
			continue
		var d: Vector2 = q - o.position
		d.y *= 2.0      # emprise au sol aplatie, comme carte.libre
		if d.length() < rayon + o.rayon_solide + passage:
			return true
	return false


func _encombre(q: Vector2, ecart: float) -> bool:
	for o in monde._tous():
		if is_instance_valid(o) and o.visible and o.position.distance_to(q) < ecart:
			return true
	return false


func _creer_humain(id: int, pos) -> Node2D:
	var h := ScriptHeros.new()
	h.selectionne = false
	monde.objets.add_child(h)
	h.configurer(monde, self, id, pos if pos is Vector2 else Vector2(pos, 0))
	humains[id] = h
	if monde.heros == null:
		monde.heros = h
	return h


func selectionner(h: Node2D) -> void:
	if h == null or h.distant:
		return
	if humain and is_instance_valid(humain) and humain != h:
		humain.selectionne = false
		humain.annuler()
		humain.queue_redraw()
	humain = h
	Etat.meneur = h.membre_id
	h.selectionne = true
	h.annuler()
	h.queue_redraw()
	monde.heros = h
	# celui que l'on dirige maintenant est ailleurs (dans une grotte, resté dehors) : on y va d'un coup
	if not is_nan(_cam.x) and _cam.distance_to(h.position) > 20000.0:
		_recadrer()
	if camp:
		camp.reserver(null, h.membre_id)


func _sur_arrivee(id: int) -> void:
	if monde == null or humains.has(id) or humain == null:
		return
	# recrue : le nouveau venu paraît là où on l'a rencontré ; naissance : près du feu ou du meneur
	var p: Vector2 = humain.position + Vector2(10, 4)
	if monde.position_arrivee.x != INF:
		p = monde.position_arrivee
		monde.position_arrivee = Vector2(INF, INF)
	elif feu_tribu():
		p = feu_tribu().position + Vector2(12, 8)
	elif monde.dedans(p):
		p = monde.position_dehors(p)
	_creer_humain(id, p)
	signaler_tribu()


func _sur_deces(id: int, _cause: String) -> void:
	if not humains.has(id):
		return
	var h: Node2D = humains[id]
	humains.erase(id)
	h.queue_free()
	if monde and monde.traces:
		monde.traces.ajouter("corps", h.position.x, 0.0, h.position.y)
	# un joueur invité tombe : ce qu'il portait reste par terre
	var s: Dictionary = Etat.sacs.get(id, {}).get("inventaire", {})
	var ages: Dictionary = Etat.sacs.get(id, {}).get("garde", {})
	Etat.sacs.erase(id)
	if monde and not s.is_empty():
		var ballot: Node = monde.placer_objet(str(Donnees.camp.get("reserve", {}).get("ballot", "ballot")), h.position.round())
		ballot.contenu = s
		ballot.garde = ages
	if h == humain:
		humain = null
		monde.heros = null
		for autre in humains.values():
			if not autre.distant:
				selectionner(autre)
				break
		if humain:
			_recadrer()
		hud.annoncer_deces(true)
	else:
		hud.annoncer_deces(false)
	signaler_tribu()


func _sur_maitrise(id: String) -> void:
	# la technologie maîtrisée laisse sa trace près du feu de la tribu, ou aux pieds du meneur
	var trace = Donnees.technologies_par_id[id].get("effets", {}).get("trace")
	if trace and monde and monde.traces and humain:
		var p: Vector2 = feu_tribu().position + Vector2(22, 10) if feu_tribu() else monde.position_dehors(humain.position) + Vector2(12, 6)
		monde.traces.ajouter(trace, p.x, 0.0, p.y)
	_poser_trace_savoir(Donnees.technologies_par_id[id])
	if Etat.acteur != 0:
		# la fiche s'ouvre chez celui qui a payé le savoir ; ici, on l'apprend seulement
		Etat.pour_un_joueur.emit(Etat.acteur, "fiche", id)
		Etat.message.emit(ensemble.message("savoir") % [Etat.membre(Etat.acteur).get("nom", ""), Donnees.technologies_par_id[id]["nom"]])
		return
	hud.ouvrir_fiche(id)


## Le monde réactif (CLAUDE.md §6) : un savoir maîtrisé peut laisser sa trace sur la carte
## (effets.place_objet : objet, près de quel bâtiment, écart). Ex. : le bronze maîtrisé laisse les
## scories et les moules brisés du fondeur au pied du four, trace du passage à l'âge du bronze.
## L'objet est posé comme un bâtiment (gardé dans la sauvegarde).
func _poser_trace_savoir(t: Dictionary) -> void:
	var po = t.get("effets", {}).get("place_objet")
	if not (po is Dictionary) or monde == null or humain == null:
		return
	var centre: Vector2 = monde.position_dehors(humain.position)
	var pres: Node = null
	for o in monde.places:
		if is_instance_valid(o) and o.def.get("id", "") == str(po.get("pres_de", "")) \
				and (pres == null or o.position.distance_to(humain.position) < pres.position.distance_to(humain.position)):
			pres = o
	if pres:
		centre = pres.position
	elif feu_tribu():
		centre = feu_tribu().position
	var ecart := float(po.get("ecart_px", 20))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, "trace_savoir", t["id"]])
	var a0 := rng.randf() * TAU
	for i in 16:
		var p := centre + Vector2.from_angle(a0 + i * TAU / 8.0) * ecart * (1.0 + floorf(i / 8.0) * 0.6)
		if monde.libre(p, 10.0) and monde.eau_a(p) == 0:
			monde.placer_objet(str(po["objet"]), p.round())
			return
	var sec: Vector2 = monde.au_sec(centre + Vector2(ecart, 6), 160.0)
	monde.placer_objet(str(po["objet"]), (sec if sec != Vector2.INF else centre + Vector2(ecart, 6)).round())


func position_camp() -> float:
	return humain.position.x if humain else 0.0


func feu_tribu() -> Node:
	if monde == null:
		return null
	var id: String = Donnees.population["tribu"].get("camp_objet", "")
	for o in monde.places:
		if is_instance_valid(o) and o.def["id"] == id:
			return o
	return null


# ------------------------------------------------------------------ grottes
var _voile: ColorRect = null          # noir qui passe à l'écran quand on entre ou qu'on sort
var _passe := false                   # passage en cours


## Entrer dans une grotte ou en sortir (bloc « passage » de l'objet : "interieur" ou "dehors").
func passer(o: Node) -> void:
	if o.est_habitation():
		interieurs.entrer(o)
	elif humain != null and monde.dedans(humain.position):
		match str(o.def["passage"]):
			"monter":
				interieurs.etages.prendre(humain, 1)
			"descendre":
				interieurs.etages.prendre(humain, -1)
			"ascenseur":
				hud._ouvrir("ascenseur")
			"poste":
				_au_poste(o.position)
			_:
				interieurs.sortir()
	elif str(o.def["passage"]) == "lot":
		interieurs.portes.entrer(o)
	elif str(o.def["passage"]) == "dehors":
		sortir_de_grotte()
	else:
		entrer_dans_grotte(o)


## Dans un bâtiment de la cité, là où l'on s'en sert : ce qu'on faisait de dehors avant de pouvoir y entrer.
func _au_poste(ou: Vector2) -> void:
	var o: Node = interieurs.maison(interieurs.rang_ici())
	if o == null and not humain.occupe():      # chez les gens de la cité : on regarde ce qui s'y fait
		var d: Dictionary = Donnees.objets.get(str(interieurs.etages.entree(interieurs.rang_ici()).get("id", "")), {})
		Etat.refuser(str(d.get("description", d.get("role", ""))))
	if o == null or humain.occupe():
		return
	o.au_poste = true
	o.poste_en = ou
	_touche = o
	agir_sur(o)
	if humain.occupe():
		await get_tree().create_timer(o.duree_usage() + 0.4).timeout
		if is_instance_valid(o) and str(o.def.get("action", "")) == "examiner" and (not o.def.has("fenetre") or monde.cite == null or not monde.cite.existe()):
			Etat.refuser(str(o.def.get("description", "")))      # ce qu'on y entend, ce qu'on y voit
	if is_instance_valid(o):
		o.au_poste = false


## Le personnage dirigé change d'étage au milieu de l'escalier : tout ce qui le suit glisse avec lui, rien ne saute.
func glisser_d_etage(d: Vector2) -> void:
	_cam += d
	monde.arriver(humain.position)
	monde._maj_lieu()
	if vue3d != null:
		vue3d.glisser_d_etage(d)
	Etat.signaler("etage_change")


## Par l'entrée o, vers ses galeries (tirées de la graine et de la clé de l'entrée : toujours les
## mêmes). Sans feu de tribu, ceux qui suivent le meneur de près entrent avec lui.
func entrer_dans_grotte(o: Node) -> void:
	if _passe or humain == null:
		return
	var rang: int = monde.gen.ouvrir_grotte(cle_grotte(o), o.position, monde.biome_a(o.position), o.habitee, str(o.def.get("galerie", "")))
	var g: GenerateurGrotte = monde.gen.galerie(rang)
	monde.bientot = g.arrivee
	# il continue vers l'ouverture pendant que l'image s'assombrit
	humain.aller_vers(o.position + Vector2(0, o.devant() + 4.0))
	var f: Array = Donnees.grottes.get("fondu_entree_s", [0.18, 0.3])
	await _traverser(g.arrivee, "grotte_entree", "entree", float(f[0]), float(f[1]))
	var ob: Dictionary = Donnees.grottes.get("obscurite", {})
	var clair := false
	for s in ob.get("sources", []):
		clair = clair or Etat.est_en_main(str(s["ressource"]))
	if not clair:
		Etat.refuser(str(ob.get("message_sans_lumiere", "")))


func cle_grotte(o: Node) -> String:
	return o.cle if o.cle != "" else "p%d:%d" % [int(o.position.x), int(o.position.y)]


## Retour au grand jour, devant l'entrée de la grotte.
func sortir_de_grotte() -> void:
	if _passe or humain == null:
		return
	var rang: int = monde.gen.rang_grotte(humain.position)
	if rang < 0:
		return
	var e: Dictionary = monde.gen.grottes[rang]
	await _traverser(Vector2(float(e["x"]), float(e["y"]) + 24.0), "grotte_sortie", "sortie")


var _grotte_devant: Node = null       # l'entrée de grotte la plus proche, à portée d'approche
var _t_approche := 0.0


## À l'approche d'une entrée, ses galeries se creusent et se chargent peu à peu (data/carte/grottes.json
## « approche_px ») : au moment d'entrer, il ne reste que le fondu. Un invité attend que l'hôte ait
## donné son rang à la grotte.
func _approche_grotte(delta: float) -> void:
	if _passe or humain == null or monde == null or not monde.is_inside_tree():
		return
	_t_approche -= delta
	if _t_approche <= 0.0:
		_t_approche = 0.25
		_grotte_devant = null
		var pres := float(Donnees.grottes.get("approche_px", 320))
		if monde.au_grand_air(humain.position):
			for o in monde.autour(humain.position, pres):
				var d: float = o.position.distance_to(humain.position)
				if o.est_habitation():
					d += pres / 2.0         # rien à préparer : une grotte aussi proche passe d'abord
				if (str(o.def.get("passage", "")) == "interieur" or o.est_habitation()) and d < pres:
					pres = d
					_grotte_devant = o
		if _grotte_devant == null:
			monde.bientot = Vector2(NAN, NAN)
	if not is_instance_valid(_grotte_devant):
		return
	var g := _grotte_devant
	if g.est_habitation():
		_entree_a_pied(g)
		return
	var rang: int = monde.gen.rang_ouverte(cle_grotte(g))
	if rang < 0 and not Etat.invite:
		rang = monde.gen.ouvrir_grotte(cle_grotte(g), g.position, monde.biome_a(g.position), g.habitee, str(g.def.get("galerie", "")))
	if rang >= 0 and not monde.gen.preparer_galerie(rang):
		monde.bientot = monde.gen.galerie(rang).arrivee
	_entree_a_pied(g)


## En marchant droit dans l'ouverture, on entre sans rien toucher.
func _entree_a_pied(o: Node) -> void:
	var s: Dictionary = Donnees.grottes.get("seuil_dehors", {})
	var d: Vector2 = o.vu_de_face(humain.position)
	if o.est_habitation():
		if not interieurs.devant_la_porte(o, humain):
			return
	elif humain.pousse.y > -0.7 or absf(d.x) > float(s.get("demi_largeur_px", 12)) or d.y < 0.0 \
			or d.y > o.devant() + float(s.get("profondeur_px", 5)):
		return
	if humain.occupe() or not humain.peut_travailler() or humain.inaccessibles.get(o, -1.0) > Etat.temps_jeu:
		return
	agir_sur(o)


## Un fondu, et le personnage est en but avec ceux qui le suivent. aller, retour : durées du fondu ;
## sans elles, le fondu ordinaire, et tout le nouveau lieu est chargé d'un coup. combien : la place qu'il
## y a (une hutte ne prend que quelques compagnons ; les autres attendent dehors).
func _traverser(but: Vector2, evenement: String, message: String, aller := -1.0, retour := -1.0, combien := 99) -> void:
	_passe = true
	var fondu := float(Donnees.grottes.get("fondu_s", 0.35))
	var prepare := aller >= 0.0
	if _voile == null:
		var couche := CanvasLayer.new()
		couche.layer = 4              # sur le monde, sous l'interface
		add_child(couche)
		_voile = ColorRect.new()
		_voile.color = Donnees.couleur("nuit_1")
		_voile.color.a = 0.0
		_voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_voile.set_anchors_preset(Control.PRESET_FULL_RECT)
		couche.add_child(_voile)
	var qui: Array = [humain]
	if feu_tribu() == null:
		for h in humains.values():
			if qui.size() < combien and h != humain and is_instance_valid(h) and not h.distant and h.position.distance_to(humain.position) <= float(Donnees.grottes.get("suite_px", 260)):
				qui.append(h)
	var tw := create_tween()
	tw.tween_property(_voile, "color:a", 1.0, aller if prepare else fondu)
	await tw.finished
	if prepare:
		monde.arriver(but)
	else:
		monde.suivre(but, true)
	var rang := 0
	for h in qui:
		if not is_instance_valid(h):
			continue
		h.annuler()
		h.position = _place_libre_pres_de(but, rang)
		rang += 1
	_accorder_zoom()
	monde._maj_lieu()
	if prepare:
		_cadrer()
	else:
		_recadrer()
	Etat.biome_ici = monde.biome_climat_a(but)
	if message != "":
		Etat.dire(str(Donnees.grottes.get("messages", {}).get(message, "")))
	Etat.signaler(evenement)
	var tw2 := create_tween()
	tw2.tween_property(_voile, "color:a", 0.0, retour if prepare else fondu)
	_passe = false


## Une place libre au plus près de p ; rang : combien de compagnons s'y tiennent déjà.
func _place_libre_pres_de(p: Vector2, rang := 0) -> Vector2:
	var vues := 0
	for k in 80:
		var q := (p + Vector2(cos(k * 2.4), sin(k * 2.4) * 0.6) * 3.4 * sqrt(float(k))).round()
		if monde.libre(q, 5.0) and monde.eau_a(q) == 0:
			if vues >= rang * 6:
				return q
			vues += 1
	return p


## Le personnage dirigé a changé d'endroit d'un coup : la caméra et la carte y vont tout de suite.
func _recadrer() -> void:
	monde.suivre(humain.position, true)
	_cadrer()


## En marchant jusqu'à la lumière de l'ouverture, on sort sans rien toucher.
func _sortie_a_pied() -> void:
	if _passe or humain == null or monde == null or humain.occupe():
		return
	var rang: int = monde.gen.rang_grotte(humain.position)
	if rang < 0:
		return
	var g: GenerateurGrotte = monde.gen.galerie(rang)
	if humain.position.y > g.sortie.y - float(Donnees.grottes.get("entree", {}).get("seuil_px", 12)) \
			and humain.position.distance_to(g.sortie) < 60.0:
		sortir_de_grotte()


# ------------------------------------------------------------------ caméra
## La caméra suit le personnage dans les deux directions par un ressort amorti, au pixel d'écran.
func _cadrer(delta: float = -1.0) -> void:
	if humain == null:
		return
	var cible: Vector2 = _cible_haute() if vue_haute else _cible_a_pied()
	var reg: Dictionary = Donnees.camera
	if delta <= 0.0 or is_nan(_cam.x):
		_cam = cible
		_cam_vit = Vector2.ZERO
	else:
		var t := float(Donnees.cite["vue"]["lissage_s"] if vue_haute else reg.get("lissage_s", 0.35))
		var rx := amortir(_cam.x, cible.x, _cam_vit.x, t, delta)
		var ry := amortir(_cam.y, cible.y, _cam_vit.y, t, delta)
		_cam = Vector2(rx[0], ry[0])
		_cam_vit = Vector2(rx[1], ry[1])
	var reg_z: Dictionary = reg.get("zoom", {})
	if delta <= 0.0:
		_zoom = _zoom_cible
		_zoom_v = 0.0
	else:
		var rz := amortir(_zoom, _zoom_cible, _zoom_v, float(reg_z.get("lissage_s", 0.12)), delta)
		_zoom = rz[0]
		_zoom_v = rz[1]
		if absf(_zoom - _zoom_cible) < 0.002:
			_zoom = _zoom_cible
			_zoom_v = 0.0
	camera.zoom = Vector2(_zoom, _zoom)
	camera.position = _au_pixel(_cam, cible if vue_haute else humain.position)
	camera.force_update_scroll()


## Par ses yeux, reculer le fait voir de dehors ; la caméra libre, elle, avance ou recule elle-même.
func zoomer(pas: int) -> void:
	if vue3d != null and monde.en_3d() and (vue3d.regard.libre or vue3d.regard.part > 0.0):
		if pas < 0 and not vue3d.regard.libre and not vue3d.regard.obligatoire():
			vue3d.regard.choisir_yeux(false)
		return
	super(pas)


## Place de la caméra calée sur les vrais pixels de l'écran, et non sur ceux de la zone de jeu (deux fois
## plus gros en 1080p : le sol avançait par sauts de 4, 2, 4, 4 pixels). Le point suivi et l'écart qui l'en
## sépare sont arrondis à part : en marche régulière l'écart ne bouge plus, donc le personnage reste
## immobile à l'écran et seul le sol défile.
func _au_pixel(cam: Vector2, suivi: Vector2) -> Vector2:
	var fenetre := get_tree().root
	var f := fenetre.get_final_transform().get_scale()
	var e := f * _zoom                                   # pixels d'écran par unité du monde
	var milieu := fenetre.get_visible_rect().size / 2.0 * f     # tombe entre deux pixels si l'écran est impair
	return ((suivi * e).round() + ((cam - suivi) * e).round() + milieu - milieu.floor()) / e


## Pendant qu'on trace une palissade, la caméra montre tout le tour (scripts/trace_enceinte.gd).
var regard_trace := Vector2(NAN, NAN)


## À pied, la caméra suit le buste du personnage ; chez soi, elle reste au milieu de la pièce, et ne bouge
## que si le gros plan est trop serré pour la montrer entière.
func _cible_a_pied() -> Vector2:
	if not is_nan(regard_trace.x):
		return regard_trace
	var p: Vector2 = humain.position + Vector2(0, -12)
	var piece: Node2D = monde._piece
	if piece == null or not monde.dedans(humain.position):
		return p
	var ecran: Vector2 = get_viewport().get_visible_rect().size
	var bas: float = hud.barre.hauteur() if hud and hud.get("barre") else 0.0      # la barre d'inventaire ne cache pas la porte
	var milieu: Vector2 = piece.milieu() + Vector2(0, bas / 2.0 / _zoom_cible)
	var jeu: Vector2 = ((piece.taille() - (ecran - Vector2(0, bas)) / _zoom_cible) / 2.0).max(Vector2.ZERO)
	return p.clamp(milieu - jeu, milieu + jeu)


var _zoom_dehors := 0.0        # zoom à retrouver en sortant (0 : on ne l'a pas changé)


## Chez soi, on voit toute la pièce au plus près (« zoom » de chaque habitation) ; dehors, le zoom d'avant revient.
func _accorder_zoom() -> void:
	var rang: int = monde.gen.rang_interieur(humain.position) if humain else -1
	if rang >= 0 and _zoom_dehors == 0.0:
		var z := float(monde.gen.piece(rang).get("zoom", 0))
		if z > 0.0:
			_zoom_dehors = _zoom_cible
			_zoom_cible = z
	elif rang < 0 and _zoom_dehors > 0.0:
		_zoom_cible = _zoom_dehors
		_zoom_dehors = 0.0


func _process(delta: float) -> void:
	_suivre_cercle()
	if monde and humain and hud:
		monde.champs.suivre(humain, hud.main_tenue(), _se_dirige())
	_sortie_a_pied()
	interieurs.suivre()
	interieurs.portes.suivre(delta)
	_approche_grotte(delta)
	if humain and camera:
		_cadrer(Cadence.pas(delta))
	_depuis_sauvegarde += delta
	_suivre_venant(delta)
	if monde and humain and Engine.get_process_frames() % 30 == 0:
		_guetter_renfort()
		Etat.biome_ici = monde.biome_climat_a(humain.position)
		if feu_tribu() == null:
			Etat.eau_accessible = true      # (le camp, une fois posé, cherche lui-même l'eau : camp.gd)
		# froid et chaleur : biome, saison, pluie ou neige, abri ou feu proche
		var ft = feu_tribu()
		Etat.climat_camp = monde.climat_a(ft.position if ft else humain.position)
		var au_chaud := false
		for id in humains:
			if is_instance_valid(humains[id]):
				Etat.climat_membres[int(id)] = monde.climat_a(humains[id].position)
				var r: Dictionary = monde.rechauffe_a(humains[id].position)
				if r.is_empty():
					Etat.rechauffe_membres.erase(int(id))
				else:
					Etat.rechauffe_membres[int(id)] = r
					au_chaud = true
		if not au_chaud:
			Etat._ressenti.erase("rechauffe_dit")     # le message reviendra au prochain feu
		if hud:
			hud.maj_tribu()
	# en 3D, la sauvegarde attend qu'il s'arrête un instant : écrite en pleine course, elle se voyait
	if _depuis_sauvegarde >= SAUVEGARDE_AUTO_S and Etat.vivant and (not monde.en_3d() or _depuis_sauvegarde >= SAUVEGARDE_AUTO_S * 3.0 or humain == null or humain.allure_vue < 4.0):
		sauvegarder()


# ------------------------------------------------------------------ toucher et actions
## Le joueur voit par les yeux de son personnage : c'est le point du milieu qui dit ce qu'on touche
## (scripts/vue3d/visee_3d.gd).
func par_ses_yeux() -> bool:
	return vue3d != null and monde != null and monde.en_3d() and vue3d.regard.yeux()


## Où l'on voit cette bête : lancée, son image en 3D freine et tourne avec son poids, et peut être à quelques pas de sa
## place dans les règles. Par ses yeux, c'est l'image que l'on vise : c'est elle que le coup doit toucher.
func la_ou_on_la_voit(o: Node2D) -> Vector2:
	return vue3d.regard.visee.place_vue(o) if par_ses_yeux() else o.position


## Quand le joueur a choisi ce qu'il ramasse et que rien d'autre n'est sous la main, la main va le
## chercher aussi loin que le ramassage continu : sans cela elle s'effacerait à deux pas du silex voulu.
func objet_a_portee(h: Node2D) -> Node:
	if par_ses_yeux():
		return vue3d.regard.visee.cible() if h == humain else null      # ce qu'il vise, et rien d'autre (Axel, 2 janvier)
	var o: Node = monde.objet_proche(h.position, h.portee, _besoins_de(h))
	# un champ : ce que dit la houe ou la graine en main, sinon ce qui est mûr sous la main ; boire quand on a
	# soif, ou quelqu'un tout près, passent avant
	var c: Node = monde.champs.a_portee(h)
	if c != null and (o == null or monde.priorite_action(o, _besoins_de(h)) <= 1.0 and (c.action != "moissonner" or not o.verifier()["ok"]
			or h.position.distance_to(c.position) <= h.position.distance_to(o.position))):
		return c
	if o == null and TriRamassage.actif():
		o = monde.objet_a_ramasser(h.position, float(Donnees.ramassage_continu.get("rayon", 56)), TriRamassage.gestes(), h.evite)
	return o


func agir_le_plus_proche() -> void:
	if humain == null or humain.occupe():
		return
	_touche = null
	var o = objet_a_portee(humain)
	if o == null:
		if TriRamassage.actif():
			Etat.refuser_pour("tri")
		return
	# un poisson visé harpon en main, plus loin que le bras : on fait les quelques pas jusqu'à la berge
	if monde.repond_a(o, Etat.geste_vise()) and o.verifier()["ok"] \
			and humain.position.distance_to(o.position) > maxf(humain.portee, o.portee()) + o.emprise():
		humain.aller_agir(o)
	elif TriRamassage.actif() and str(o.def.get("action", "")) in TriRamassage.gestes():
		humain.aller_agir(o)
	else:
		agir_sur(o)


## Touche d'action (ou bouton main) maintenue : dès que le meneur a fini son geste, il va au prochain
## objet à ramasser autour de lui (data/controles.json, « ramassage_continu »), jusqu'au relâché.
func ramasser_autour() -> void:
	if humain == null or monde == null or par_ses_yeux():
		return
	if se_defendre() or humain.occupe() or humain.cible_objet != null:
		return
	if _se_dirige():
		return
	if Defrichage.en_main():
		_degager_autour()
		return
	if monde.champs.tenir(humain):
		return
	var conf: Dictionary = Donnees.ramassage_continu
	var o: Node = null
	var vise := Etat.geste_vise()
	if vise != "":
		o = monde.objet_a_ramasser(humain.position, Etat.portee_visee(vise), [vise], humain.evite)
	if o == null:
		o = monde.objet_a_ramasser(humain.position, float(conf.get("rayon", 56)),
				TriRamassage.gestes(), humain.evite)
	if o:
		humain.aller_agir(o)
	elif monde.ramassage_trop_lourd:
		Etat.sac_plein.emit()


## Le joueur dirige lui-même (ZQSD, manette à l'écran) : il garde la main.
func _se_dirige() -> bool:
	return InputMap.has_action("haut") and Input.get_vector("gauche", "droite", "haut", "bas") != Vector2.ZERO \
		or joystick != null and joystick.direction != Vector2.ZERO


var _defense: Node = null      # le prédateur auquel le meneur fait déjà face


## Bouton main, appuyé ou tenu : un prédateur qui menace passe avant la cueillette. Le meneur laisse son
## geste et le frappe, ou crie s'il n'a pas d'arme (data/chasse.json « predateur » « defense_px »). S'il
## est tout près sans attaquer (il recule, il passe), le meneur reste debout face à lui (« garde_px »).
## Vrai : rien ne se cueille.
func se_defendre() -> bool:
	if par_ses_yeux():
		return false                 # il se tourne lui-même vers ce qui le menace
	if joystick and joystick.direction != Vector2.ZERO:
		return false
	if InputMap.has_action("haut") and Input.get_vector("gauche", "droite", "haut", "bas") != Vector2.ZERO:
		return false
	var f: Node = monde.predateur_menacant(humain.position, float(Chasse.reglages("predateur").get("defense_px", 95)))
	if f == null:
		_defense = null
		return _rester_en_garde()
	if _defense == f and (humain.occupe() or humain.cible_objet == f):
		return true
	if humain.dort():
		return false
	if not f.verifier()["ok"]:
		return _rester_en_garde()
	_defense = f
	humain.interrompre()
	humain.aller_agir(f)
	return true


func _rester_en_garde() -> bool:
	if humain.dort():
		return false
	var f: Node = monde.fauve_tout_pres(humain.position, float(Chasse.reglages("predateur").get("garde_px", 60)))
	if f == null:
		return false
	# il laisse là ce qu'il allait ramasser ; un coup, un cri ou une chasse en cours s'achèvent
	if humain.cueille():
		humain.interrompre()
	return true


## Bâton à fouir en main, la touche tenue vide le cercle où l'on était en commençant (et seulement
## lui : sans cela, de touffe en touffe, on partirait raser la prairie).
var _cercle: ZonePose = null
var _centre_degage := Vector2.ZERO
var _cercle_vide := false


func _degager_autour() -> void:
	if _cercle == null:
		_centre_degage = humain.position
		_cercle_vide = false
		_cercle = ZonePose.new()
		_cercle.z_index = 49
		_cercle.cerne = true
		monde.objets.add_child(_cercle)
		_cercle.montrer([_centre_degage, 0.0, float(Defrichage.conf().get("rayon", 56))], _centre_degage)
	var o := Defrichage.prochain(monde, _centre_degage, humain.position, humain.evite)
	if o:
		humain.aller_agir(o)
	elif not _cercle_vide:
		_cercle_vide = true
		if Etat.invite:
			Etat.pour_hote.emit("finir_cercle", [_centre_degage], true)
		else:
			Defrichage.finir_cercle(monde, _centre_degage, humain)
	elif monde.ramassage_trop_lourd:
		Etat.sac_plein.emit()


func _suivre_cercle() -> void:
	if _cercle == null:
		return
	if not is_instance_valid(_cercle):
		_cercle = null
	elif not hud.main_tenue() or not Defrichage.en_main():
		_cercle.queue_free()
		_cercle = null


func _besoins_de(h: Node2D) -> Dictionary:
	return Etat.membre(h.membre_id).get("besoins", {}) if h else {}


func positions() -> Dictionary:
	var pos := {}
	for id in humains:
		pos[str(id)] = [humains[id].position.x, humains[id].position.y]
	return pos


## Hôte : fait une action d'un joueur invité à sa place (son personnage, son sac, ses outils).
func au_nom_de(h: Node2D, faire: Callable):
	var avant := [humain, monde.heros]
	humain = h
	monde.heros = h
	var r = Etat.au_nom_de(h.membre_id, camp.pres_de_la_reserve(h.position), faire)
	humain = avant[0]
	monde.heros = avant[1]
	return r


func agir_sur(o: Node, h: Node2D = null) -> void:
	if h == null:
		h = humain
	if h == null or not is_instance_valid(o) or not o.est_interactif():
		return
	# la main tenue ramasse : elle ne fait jamais entrer dans une grotte, ni en sortir (critique du 23/12)
	if h == humain and o.est_entree() and hud and hud.main_tenue() and not par_ses_yeux():
		return
	# un meuble qui ne sert qu'à embellir : le toucher, c'est le déplacer
	if h == humain and str(o.def.get("action", "")) == "amenager":
		commencer_meuble(interieurs.recette_de(o), o)
		return
	if not h.peut_travailler() and not o.def.has("effet_besoins") and not o.est_entree():   # boire, dormir, entrer : permis aux enfants
		if h == humain:
			Etat.refuser_pour("enfant")
		return
	# un bâtiment où l'on entre : ce qu'on y fait se fait dedans (scripts/etages.gd)
	if h == humain and o.has_method("est_habitation") and o.est_habitation() and str(o.def.get("action", "")) != "entrer":
		passer(o)
		return
	# bâtiment de production : sa fenêtre montre le travail (cases d'entrée, flèche, cases de sortie)
	var au_doigt := h == humain and _touche == o
	if h == humain:
		_touche = null
	if h == humain and h.peut_travailler() and ouvre_un_poste(o, au_doigt):
		hud.ouvrir_poste(o)
		return
	if h == humain and au_doigt and ouvre_l_armee(o):
		hud.ouvrir_armee()
		return
	# une bête d'élevage : ce qu'on fait d'elle se choisit dans sa fenêtre
	if h == humain and hud and o.def.has("elevage") and not o.abattue:
		hud.ouvrir_bete(o)
		return
	# zone de stockage : le sac d'un côté, la réserve du camp de l'autre
	if h == humain and hud and hud.fenetres_postes and o.has_method("est_depot") and o.est_depot():
		camp.maj_reserve()
		hud.ouvrir_reserve(o)
		return
	if h == humain and hud and hud.fenetres_postes and o.has_method("crochets") and o.crochets() > 0:
		hud.ouvrir_ratelier(o)
		return
	if h == humain:
		Creatif.s_outiller(o)
	var v: Dictionary = o.verifier()
	if not v["ok"]:
		if v.get("manque_chasseurs", false):
			if Etat.invite:
				ensemble.appeler(o)
			else:
				Etat.refuser(Chasse.appeler(o))
			Etat.essayer("echec:chasse_seul")
			return
		if v.get("trop_lourd", false):
			Etat.sac_plein.emit()      # sa propre phrase
		elif h == humain:              # un villageois au travail ne parle pas à la place du joueur
			Etat.refuser(v["raison"])
		Etat.essayer("echec:" + str(o.def.get("action", "")))
		return
	var id: int = h.membre_id
	if Chasse.a_traquer(o):
		# de trop loin pour frapper, il s'approche d'abord ; le coup porte au bon instant du geste
		if h.position.distance_to(o.position) > Chasse.portee_coup(o) + 4.0 and not (h == humain and par_ses_yeux()):
			h.aller_agir(o)
		else:
			Chasse.attaquer(o, h)
		return
	var anim: String = Defrichage.GESTE if Defrichage.vise(o) else h.anim_geste(o.def)
	Sons.annoncer(h, o.def)
	var ou: Vector2 = o.poste_en if o.get("au_poste") else o.position
	if Etat.invite:
		# marchands : la fenêtre s'ouvre ici ; tout autre geste se fait dans le monde de l'hôte
		if o.def.get("camp") is Dictionary and o.def["camp"].get("choix", false) and not o.offres().is_empty():
			h.geste(o.duree_usage(), func(): if is_instance_valid(o): hud.ouvrir_echange(o), ou, h.anim_geste(o.def))
			return
		h.geste(o.duree_usage(), func():
			if is_instance_valid(o):
				ensemble.agir(o)
				if "case" in o:
					monde.champs.fait(o.case), ou, anim)
		return
	h.geste(o.duree_usage(), func(): if is_instance_valid(o): o.agir(id), ou, anim)


## Assez près pour qu'un toucher fasse agir : le personnage fait les quelques pas qui manquent.
func a_portee_de_clic(o: Node2D) -> bool:
	var r: float = maxf(humain.portee * float(Donnees.toucher.get("portee_clic", 3.0)), o.portee())
	# une bête qu'on voit se chasse : il va vers elle, ou dit ce qui lui manque
	if o.def.has("chasse") and (Chasse.a_traquer(o) or not Chasse.est_predateur(o.def)):
		r = maxf(r, float(Chasse.reglages("poursuite").get("toucher_px", 0)))
	return humain.position.distance_to(o.position) <= r + o.emprise()


func toucher_monde(point: Vector2) -> bool:
	if monde.cite != null and monde.cite.perils.toucher(point):      # une maison de la cité en feu
		return false
	# toucher un autre membre de la tribu : le cercle de ses tâches
	for id in humains:
		var v: Node2D = humains[id]
		if v != humain and is_instance_valid(v) and not Etat.diriges.has(int(id)) and v.rect_clic().has_point(point):
			hud.ouvrir_taches(v)
			return false
	# quelqu'un qui passe, un voisin, un marchand, un habitant chez lui : on lui parle
	var n := quelqu_un_sous(point)
	if n != null:
		if humain.position.distance_to(n.position) > float(Donnees.ames["parler"]["portee_u"]) * (2.0 if n is Occupant else 1.0):
			hud.phrase_au_point(str(Donnees.toucher.get("texte_trop_loin", "")), point)
		else:
			hud.ouvrir_causerie(n)
		return false
	# un champ se trace au doigt, même pendant que le personnage travaille
	if humain != null and humain.peut_travailler() and monde.champs.commencer(point, humain):
		return true
	if humain == null or humain.occupe():
		return false
	# demande d'Axel : plus de déplacement au clic (clavier sur PC, manette à l'écran sur téléphone) ;
	# toucher un objet tout proche agit dessus, sans traverser la carte pour l'atteindre
	if not bool(Donnees.toucher.get("deplacement_au_clic", false)):
		var proche = monde.objet_sous(point)
		if proche and is_instance_valid(proche) and not a_portee_de_clic(proche):
			# hors d'atteinte : une petite phrase le dit, à l'endroit touché
			hud.phrase_au_point(str(Donnees.toucher.get("texte_trop_loin", "")), point)
			if hud.guide:
				hud.guide.rappeler_la_marche()
		elif proche and is_instance_valid(proche):
			hud.marquer_cible(proche)
			var vp: Dictionary = proche.verifier() if proche.has_method("verifier") else {}
			_touche = proche
			if proche.has_method("est_habitation") and proche.est_habitation() or humain.peut_travailler() and ouvre_un_poste(proche, true):
				humain.aller_agir(proche, false)      # sa fenêtre dit elle-même ce qui manque
			elif not vp.get("ok", true) and not vp.get("manque_chasseurs", false):
				if vp.get("trop_lourd", false):
					Etat.sac_plein.emit()
				else:
					Etat.refuser(str(vp.get("raison", "")))
			elif vp.get("manque_chasseurs", false):
				agir_sur(proche)      # il appelle les siens avant d'approcher
			else:
				humain.aller_agir(proche, false)
		else:
			# une plante déjà cueillie ou hors saison ne répond plus au doigt : on dit pourquoi
			var muet: Node = monde.objet_muet_sous(point)
			if monde.champs.pourquoi_rien(point) != "":
				hud.phrase_au_point(monde.champs.pourquoi_rien(point), point)
			elif muet:
				hud.phrase_au_point(muet.pourquoi_rien(), point)
			elif hud.guide:
				hud.guide.rappeler_la_marche()
		return false
	var courir := _double_appui(point)
	var o = monde.objet_sous(point)
	if o:
		hud.marquer_cible(o)
		_touche = o
		humain.aller_agir(o, courir)
		return false
	humain.aller_vers(point, courir)
	return true


## Celui qu'on touche, s'il sait parler ; ceux de la tribu ont leur cercle de tâches. null : personne.
func quelqu_un_sous(point: Vector2) -> Node2D:
	if monde.ames == null or Etat.invite or humain == null or humain.occupe():
		return null
	var mieux: Node2D = null
	for f in monde.ames.corps.values():
		if f.ame.genre == "membre" or not is_instance_valid(f.n) or not f.n.visible:
			continue
		if "def" in f.n and f.n.def.get("action", "") in ["echanger", "rencontrer"]:
			continue                 # on commerce, on accueille : leur fenêtre a son bouton « Parler »
		if f.n.rect_clic().has_point(point) and (mieux == null or f.n.position.distance_to(point) < mieux.position.distance_to(point)):
			mieux = f.n
	return mieux


## Ce qu'on peut faire de plus avec celui à qui l'on parle : {"icone", "texte", "faire"}, ou {}.
func action_de(n: Node2D) -> Dictionary:
	if n.has_meta("voisins") and monde.cite != null and monde.cite.existe():
		return {"icone": "ui/voisins/paix.png", "texte": Langue.t("Parler de commerce et de paix"), "faire": func(): monde.cite.diplomatie.rencontrer(n.get_meta("voisins"))}
	if "def" in n and n.def.get("action", "") == "echanger":
		return {"icone": "ui/voisins/commerce.png", "texte": Langue.t("Voir ses marchandises"), "faire": func(): hud.ouvrir_echange(n)}
	if n is Occupant and n.genre == "marchand":
		for o in camp.batiments():
			if o.def.get("camp") is Dictionary and o.def["camp"].get("choix", false) and str(o.def["id"]) == "comptoir" and not o.offres().is_empty():
				return {"icone": "ui/voisins/commerce.png", "texte": Langue.t("Voir ses marchandises"), "faire": func(): hud.ouvrir_echange(o)}
	return {}


func glisser(point: Vector2) -> void:
	if monde and monde.champs.trace_au_doigt():
		if humain:
			monde.champs.continuer(point, humain)
		return
	if humain and not humain.occupe() and humain.cible_objet == null:
		humain.aller_vers(point, humain.court)


func relacher() -> void:
	if monde and monde.champs.trace_au_doigt():
		monde.champs.lever()
		return
	if humain and humain.cible_objet == null:
		humain.annuler()


# ------------------------------------------------------------------ la cité vue d'en haut
var _zoom_a_pied := 0.0
var terre_vue := ""                 # la terre lointaine qu'on regarde d'en haut, ou "" : la cité


## Regarder la cité d'en haut, « comme un dieu » (demande d'Axel du 23/12) : la caméra quitte le
## personnage, qui reste où il est, et se promène au-dessus des quartiers (scripts/vue_cite.gd).
func ouvrir_vue_haute() -> void:
	if vue_haute or monde.cite == null or not monde.cite.existe() or humain == null:
		return
	if monde.sous_terre(humain.position):
		Etat.refuser(str(Donnees.cite["vue"]["textes"]["grotte"]))
		return
	monde.cite.regne.promenade = false
	annuler_placement()
	humain.annuler()
	if monde.dedans(humain.position):        # la cité se regarde du pas de sa porte
		humain.position = _place_libre_pres_de(monde.position_dehors(humain.position))
		_accorder_zoom()
	vue_haute = true
	_zoom_a_pied = _zoom_cible
	_zoom_cible = float(Donnees.cite["vue"]["zoom"])
	monde.regard = monde.cite.milieu()
	monde.cite.montrer_plans(true)
	joystick.visible = false
	if _cam.distance_to(monde.regard) > LOIN_DU_REGARD:
		monde.suivre(monde.regard, true)
		_cadrer()
	hud.montrer_vue_haute(true)
	Etat.essayer("signal:cite_vue")


## La troisième étape (scripts/regne.gd) : on gouverne la cité ; seul le souverain peut encore marcher, le temps d'une promenade.
func gouverne() -> bool:
	return not Etat.invite and monde != null and monde.cite != null and monde.cite.regne.en_place()


func selectionner_suivant() -> void:
	if not gouverne():
		super()


## Toucher la cité d'en haut quand on la gouverne : un des siens montre ses tâches, un bâtiment ou un
## marchand ouvre sa fenêtre. Vrai si quelque chose a répondu.
func toucher_d_en_haut(point: Vector2) -> bool:
	if ouvre_l_armee(monde.objet_sous(point)):
		hud.ouvrir_armee()
		return true
	if not gouverne():
		return false
	for id in humains:
		var v: Node2D = humains[id]
		if v != humain and is_instance_valid(v) and not Etat.diriges.has(int(id)) and v.rect_clic().has_point(point):
			hud.ouvrir_taches(v)
			return true
	var o: Node = monde.objet_sous(point)
	if o == null or not o.has_method("est_poste"):
		return false
	if o.est_poste():
		hud.ouvrir_poste(o)
	elif o.def.has("fenetre"):
		hud._ouvrir(str(o.def["fenetre"]))
	elif o.est_depot():
		camp.maj_reserve()
		hud.ouvrir_reserve(o)
	elif o.def.get("camp") is Dictionary and o.def["camp"].get("choix", false) and not o.offres().is_empty():
		hud.ouvrir_echange(o)
	else:
		return false
	return true


const LOIN_DU_REGARD := 900.0     # au-delà, la caméra y saute au lieu de traverser le pays


func fermer_vue_haute() -> void:
	if not vue_haute or gouverne() and not monde.cite.regne.promenade:
		return
	annuler_placement()
	vue_haute = false
	terre_vue = ""
	monde.regard = Vector2(NAN, NAN)
	monde.cite.montrer_plans(false)
	joystick.visible = true
	_zoom_cible = _zoom_a_pied
	hud.montrer_vue_haute(false)
	if humain and _cam.distance_to(humain.position) > LOIN_DU_REGARD:
		_recadrer()


## Où vise la caméra : le point regardé est au milieu de ce que le haut de l'écran et la barre laissent voir.
func _cible_haute() -> Vector2:
	return monde.regard + Vector2(0, hud.vue_cite.decalage() / _zoom)


## Regarder d'en haut une terre que l'on tient (scripts/territoires.gd), loin de la cité ; "" ramène au-dessus d'elle.
func regarder_terre(cle: String) -> void:
	ouvrir_vue_haute()
	if not vue_haute:
		return
	terre_vue = cle
	var p: Vector2 = Territoires.lieu(monde.cite.diplomatie.terres.terre(cle)) if cle != "" else monde.cite.milieu()
	hud.vue_cite.choisir("")
	hud.vue_cite.changer_de_lieu()
	deplacer_regard(p - monde.regard, true)
	monde.suivre(monde.regard, true)
	_cadrer()


## Déplace le regard, sans s'éloigner de la cité.
func deplacer_regard(d: Vector2, d_un_coup := false) -> void:
	var c: Vector2 = monde.cite.centre()
	var r: float = monde.cite.portee_du_regard() + float(Donnees.cite["vue"]["marge_u"])
	var ailleurs: Array = hud.commandement.portee() if hud.commandement != null else []
	if not ailleurs.is_empty():         # chez l'ennemi, avec notre armée
		c = ailleurs[0]
		r = ailleurs[1]
	elif terre_vue != "":
		c = Territoires.lieu(monde.cite.diplomatie.terres.terre(terre_vue))
		r = float(Territoires.conf()["place"]["regard_u"])
	monde.regard = c + (monde.regard + d - c).limit_length(r)
	if d_un_coup:                       # la terre reste sous le doigt qui la tire
		_cam = _cible_haute()
		_cam_vit = Vector2.ZERO


# ------------------------------------------------------------------ campement
## Choisir un bâtiment dans le menu du camp : une amélioration (« remplace ») devient tout de suite un
## chantier ; un bâtiment neuf passe par le placement (demande d'Axel du 22/12) : à la souris, le plan
## fantôme suit le pointeur et un clic le pose ; au doigt, on le glisse, puis on valide.
func commencer_placement(r: Dictionary) -> void:
	if r.has("se_tire") and monde.cite.existe():      # une route se tire d'un point à un autre
		hud.fermer_panneau()
		if not vue_haute:
			ouvrir_vue_haute()
		if vue_haute:
			hud.vue_cite.choisir(str(r["se_tire"]))
		return
	var cl := Enceinte.cloture_de(r)
	if not cl.is_empty() and not monde.dedans(humain.position):
		annuler_placement()
		var vc: Dictionary = {"ok": true} if Etat.creatif else camp.verifier(r)
		if vc["ok"]:
			hud.trace.commencer(str(cl["famille"]))      # elle ne se pose pas : elle se trace
		else:
			Etat.dire(vc["raison"])
		return
	if Creatif.a_soi(r):
		annuler_placement()
		_tenir_plan(r, monde.regard if vue_haute else vue3d.vers_monde(get_viewport().get_visible_rect().size / 2.0) if vue3d != null and vue3d.regard.libre else Creatif.premiere_place(self, r))
		return
	var v: Dictionary = camp.verifier(r)
	if not v["ok"]:
		Etat.dire(v["raison"])
		return
	if camp.sur_place(r):
		camp.poser_chantier(r, Vector2.ZERO)
		return
	annuler_placement()
	var p: Vector2 = camp.proposer_place(r, monde.regard if vue_haute else humain.position if humain else Vector2(NAN, NAN))
	if is_nan(p.x):
		var f0: Node = feu_tribu()
		p = (f0.position if f0 else humain.position) + Vector2(60, 0)
	# le camp est hors de l'écran : le plan paraît quand même sous les yeux, près du meneur
	if vue_haute and not hud.montre_point(p):
		deplacer_regard(p - monde.regard)      # la vue glisse jusqu'à la première place libre
	elif humain and not hud.montre_point(p):
		p = humain.position + Vector2(0, 40)
	if par_ses_yeux():
		tour_garde = vue3d.regard.visee.tour_de_face()
	_tenir_plan(r, p)


## Reprendre un chantier déjà posé (demande d'Axel du 23/12) : il suit le pointeur comme un plan neuf ;
## l'original, pâli, attend à sa place et y reste si l'on renonce.
func commencer_deplacement(o: Node) -> void:
	annuler_placement()
	var r: Dictionary = camp.recette(str(o.chantier.get("recette", "")))
	if r.is_empty():
		return
	o.modulate.a = 0.35
	var bouts := Pont.du(o)
	_tenir_plan(r, o.position if bouts.is_empty() else (bouts[0] + bouts[1]) / 2.0, o)


## Le plan fantôme du bâtiment, à déplacer du doigt avant de le poser. o : le chantier qu'on déplace.
func _tenir_plan(r: Dictionary, p: Vector2, o: Node = null) -> void:
	var f: Node2D = Pont.new() if Pont.est(r) else Sprite2D.new()
	if f is Sprite2D:
		# le bâtiment fini, translucide (le plan pâle se perdait dans l'herbe une fois au bout de la souris)
		f.texture = Creatif.texture(r) if Creatif.a_soi(r) else camp.texture_plan(r, r.get("cout", {}))
		f.centered = false
		f.offset = Vector2(-int(f.texture.get_size().x) / 2, -f.texture.get_size().y)
	f.z_index = 50
	monde.objets.add_child(f)
	var zone := ZonePose.new()
	zone.z_index = 49
	monde.objets.add_child(zone)
	placement = {"recette": r, "pos": p, "fantome": f, "zone": zone, "ok": false, "tour": 0.0}
	if o != null:
		placement["chantier"] = o
	if o != null:
		placement["tour"] = o.tour
	elif se_tourne():
		placement["tour"] = tour_garde
	else:
		_accrocher_placement()
	_maj_placement()
	hud.debut_placement()


## Poser un meuble chez soi (o null), ou déplacer celui qui y est déjà : le meuble suit le pointeur ou le
## doigt comme un bâtiment, et se pose d'un coup, payé à cet instant.
func commencer_meuble(r: Dictionary, o: Node = null) -> void:
	if r.is_empty() or humain == null or not monde.dedans(humain.position):
		return
	annuler_placement()
	var p: Vector2 = o.position if o else interieurs.proposer(r, humain.position)
	if p == Vector2.INF:
		p = humain.position
	var f: Node2D = FabriqueSprites.creer(o.def["sprite"] if o else Donnees.objets[r["place_objet"]]["sprite"])
	f.z_index = 50
	monde.objets.add_child(f)
	var zone := ZonePose.new()
	zone.z_index = 49
	monde.objets.add_child(zone)
	placement = {"recette": r, "pos": p, "fantome": f, "zone": zone, "ok": false, "meuble": true, "deplace": o, "tour": 0.0}
	if o:
		o.modulate.a = 0.25
	_maj_placement()
	hud.debut_placement()


func deplacer_placement(p: Vector2) -> void:
	if placement.is_empty():
		return
	p = p.round()
	# le plan ne bouge pas : revérifier la place de temps en temps suffit (quelqu'un passe, un arbre tombe)
	if (p == placement["pos"] or p == placement.get("voulu")) and Engine.get_process_frames() % 15 != 0:
		return
	if p != placement["pos"] and p != placement.get("voulu"):
		placement["voulu"] = p
		placement["pos"] = p
		_accrocher_placement()
	_maj_placement()


## Un moulin à eau va de lui-même à la rive la plus proche, sa roue dans le courant (scripts/roue_a_eau.gd).
func _accrocher_placement() -> void:
	var r: Dictionary = placement["recette"]
	if placement.get("meuble", false) or not RoueAEau.suit(monde, r):
		return
	var a := RoueAEau.accrocher(monde, RoueAEau.de(Donnees.objets[r["place_objet"]]), placement["pos"])
	if not a.is_empty():
		placement["pos"] = a["p"]
		placement["tour"] = a["tour"]


## Dessin du plan en cours de placement, dans le monde.
func rect_placement() -> Rect2:
	if placement["fantome"] is Pont:
		return placement["fantome"].cadre() if placement["ok"] else Rect2(placement["pos"], Vector2.ZERO).grow(10.0)
	return camp.rect_de(placement["recette"]["place_objet"], placement["pos"], placement["tour"])


## Ce qu'on tient peut-il tourner avant d'être posé ? Tout bâtiment, en 3D (Axel, 1er janvier : « possibilité de rotation
## pour placer les bâtiments ») ; un pont va d'une rive à l'autre, un port suit la sienne.
func se_tourne() -> bool:
	var r: Dictionary = placement.get("recette", {})
	return not placement.is_empty() and monde.en_3d() and not placement.get("meuble", false) and not placement["fantome"] is Pont \
		and not Marine.est(r) and not RoueAEau.suit(monde, r) and Enceinte.cloture_de(r).is_empty() and not monde.dedans(placement["pos"]) \
		and not Creatif.recette_de(str(r.get("place_objet", ""))).is_empty()


## Tourne le plan qu'on tient, de n crans (data/camp.json « placement » « cran_degres »). Le milieu du bâtiment reste où il est.
func tourner_placement(n: int) -> void:
	if not se_tourne():
		return
	var cran := deg_to_rad(float(Donnees.camp["placement"]["cran_degres"]))
	var avant := coeur_placement()
	placement["tour"] = wrapf((roundf(float(placement["tour"]) / cran) + n) * cran, -PI, PI)
	if absf(placement["tour"]) < 0.001:
		placement["tour"] = 0.0
	tour_garde = placement["tour"]
	placement["pos"] = (placement["pos"] + avant - coeur_placement()).round()
	_maj_placement()


var tour_garde := 0.0                # le suivant garde la même orientation : une rue de maisons se pose d'affilée


## Le milieu de la place qu'il prend, vu de son seuil.
func coeur_placement() -> Vector2:
	return camp.sol_de(placement["recette"]["place_objet"], Vector2.ZERO, placement["tour"]).get_center()


func _maj_placement() -> void:
	var tenu = placement.get("chantier")
	if placement.has("chantier") and (not is_instance_valid(tenu) or tenu.is_queued_for_deletion()):
		annuler_placement()      # la tribu l'a fini, ou retiré, pendant qu'on cherchait où le mettre
		return
	var f: Node2D = placement["fantome"]
	f.position = placement["pos"]
	var r: Dictionary = placement["recette"]
	var chez_soi: bool = placement.get("meuble", false)
	var v: Dictionary
	if Creatif.a_soi(r):
		v = Creatif.place_valide(self, r, placement["pos"], placement["tour"])
	elif chez_soi:
		v = interieurs.place_valide(r, placement["pos"], placement["deplace"] if is_instance_valid(placement["deplace"]) else null)
	else:
		v = camp.place_valide(r, placement["pos"], tenu, placement["tour"])
	placement["ok"] = v["ok"]
	placement["raison"] = v["raison"]
	if f is Pont:      # il va seul d'une rive à l'autre ; faute de traversée, le dernier reste, en rouge
		if v["ok"]:
			f.tendre(v["a"], v["b"], f.position)
		elif f.a != f.b:
			var d: Vector2 = (f.b - f.a) / 2.0
			f.tendre(f.position - d, f.position + d, f.position)
		placement["metres"] = Pont.metres(v["a"].distance_to(v["b"])) if v["ok"] else 0
	placement["zone"].montrer([] if chez_soi or f is Pont or Creatif.a_soi(r) else camp.zone_de_pose(r), placement["pos"])
	placement["zone"].designer(v.get("gene"))
	if Marine.est(r):          # le ponton qu'il aura
		if not placement.has("ponton"):
			placement["ponton"] = Pont.new()
			f.add_child(placement["ponton"])
		placement["ponton"].visible = v.has("a")
		if v.has("a"):
			placement["ponton"].tendre(v["a"], v["b"], f.position)
	f.modulate = Color(1, 1, 1, 0.65) if v["ok"] else Color(1.0, 0.4, 0.35, 0.75)


func valider_placement() -> void:
	if placement.is_empty():
		return
	_maj_placement()
	if placement.is_empty():
		return
	if not placement["ok"]:
		Etat.dire(placement.get("raison", ""))
		hud.icone_au_point(rect_placement().get_center(), Donnees.texture("ui/icone_annuler.png"))
		return
	var r: Dictionary = placement["recette"]
	var p: Vector2 = placement["pos"]
	var a: float = placement["tour"]
	var meuble: bool = placement.get("meuble", false)
	var deplace: Node = placement["deplace"] if is_instance_valid(placement.get("deplace")) else null
	var tenu = placement.get("chantier")
	if Creatif.a_soi(r):
		# on garde le plan en main : la même chose se pose autant de fois qu'on veut
		Creatif.poser(self, r, p, a)
		annuler_placement()
		# au doigt, le plan passe à côté : resté dessus, tout rouge, il faisait croire à un échec
		var suivant := Creatif.suivant(r)
		var q := p if hud.a_la_souris() else Creatif.place_a_cote(self, suivant, p)
		if q != Vector2.INF:
			_tenir_plan(suivant, q)
		return
	annuler_placement()
	if meuble:
		if deplace:
			interieurs.deplacer(deplace, p)
		elif interieurs.poser(r, p) and hud:
			hud.icone_au_point(p - Vector2(0, FabriqueSprites.taille(Donnees.objets[r["place_objet"]]["sprite"]).y), hud.icone_produit(r))
		return
	if tenu != null:
		camp.deplacer_chantier(tenu, p, a)
		return
	var o: Node = camp.poser_chantier(r, p, a)
	if o and humain and not vue_haute and not humain.occupe() and camp.deposable(o) and not par_ses_yeux():
		hud.marquer_cible(o)
		humain.aller_agir(o)


func annuler_placement() -> void:
	if is_instance_valid(placement.get("deplace")):
		placement["deplace"].modulate.a = 1.0
	for cle in ["fantome", "zone"]:
		if is_instance_valid(placement.get(cle)):
			placement[cle].queue_free()
	if is_instance_valid(placement.get("chantier")):
		placement["chantier"].modulate.a = 1.0
	placement = {}


# ------------------------------------------------------------------ recettes
## Vue de dessus : tous les bâtiments ont leur onglet à part (plans fantômes, demande d'Axel du
## 21/12) ; la peau de l'atelier ne les fait plus.
func hors_atelier(r: Dictionary) -> bool:
	return r.get("camp_seulement", false) or r.get("camp", false) or r.get("interieur", false) or au_lieu(r)


## Ce qui demande un bâtiment ou un feu se fait dans sa fenêtre (demande d'Axel, 23/12).
func au_lieu(r: Dictionary) -> bool:
	return Donnees.lieu_de_fabrication(r) != ""


## Une recette choisie dans la fenêtre du bâtiment ou du feu o : payée, faite, notée au livre.
func faire_au_lieu(o: Node, id: String) -> bool:
	var r: Dictionary = camp.recette(id)
	if r.is_empty() or not is_instance_valid(o) or not Donnees.tient_lieu(o.def, Donnees.lieu_de_fabrication(r)) \
			or o.eteint or o.epuise or not Etat.savoir_atteint(r) or Etat.outil_recette_manquant(r) != "" \
			or Etat.membres.size() < int(r.get("membres_min", 0)) or not Etat.possede(r.get("cout", {})):
		return false
	if Etat.invite:
		Etat.pour_hote.emit("au_lieu", [monde.reference(o), id], true)
	Etat.decouvrir_recette(id)
	Etat.retirer(r.get("cout", {}))
	_terminer_recette(r)
	Etat.essayer("fait:travailler")
	return true


## Le geste propre d'un feu, depuis sa fenêtre : le nourrir, s'y réchauffer. Fait aussitôt, la fenêtre reste ouverte.
func geste_au_lieu(o: Node) -> bool:
	if not is_instance_valid(o) or not o.est_interactif() or humain == null:
		return false
	var v: Dictionary = o.verifier()
	if not v["ok"]:
		Etat.refuser(v["raison"])
		return false
	if Etat.invite:
		ensemble.agir(o)
	else:
		o.agir(humain.membre_id)
	return true


## Le personnage ouvre-t-il la fenêtre de o ? Toujours pour un bâtiment et pour un feu qui ne se nourrit pas.
## Un feu qui se nourrit garde son geste rapide : le bouton main (ou Espace) y met du bois, le toucher
## ouvre sa fenêtre. Éteint, il se rallume d'abord.
func ouvre_un_poste(o: Node, au_doigt: bool) -> bool:
	if hud == null or not hud.fenetres_postes or not o.has_method("est_poste") or not o.est_poste():
		return false
	return au_doigt or not o.geste_propre() or o.cout_action().is_empty()


## La caserne : sa fenêtre montre les soldats de la cité et ce qu'ils portent (scripts/fenetre_armee.gd).
func ouvre_l_armee(o: Node) -> bool:
	return o != null and o.def.get("camp") is Dictionary and o.def["camp"].get("cite_postes", {}).has("soldat") \
		and hud != null and monde.cite != null and monde.cite.existe()


var _touche: Node = null      # l'objet que le doigt ou la souris vient de toucher (et non le bouton main)



## À quelle distance du feu, de la grotte… une recette se fait (data/controles.json « lieux »).
static func portee_lieu(r: Dictionary) -> float:
	var l: Dictionary = Donnees.toucher.get("lieux", {})
	var defaut = l.get("defaut", {}).get("portee_px", 40)
	return float(r.get("portee_px", l.get(str(r.get("pres_de", "")), {}).get("portee_px", defaut)))


static func _trop_loin_du_lieu(id: String) -> String:
	var l: Dictionary = Donnees.toucher.get("lieux", {})
	var t := str(l.get(id, {}).get("texte", l.get("defaut", {}).get("texte", "%s")))
	return t % str(Donnees.objets.get(id, {}).get("nom", id)) if "%s" in t else t


func verifier_recette(r: Dictionary) -> Dictionary:
	var p: Vector2 = humain.position
	if gouverne() and r.has("pres_de"):      # d'autres s'en chargent : il suffit que le lieu existe
		for o in monde.places:
			if is_instance_valid(o) and o.def["id"] == r["pres_de"] and not o.epuise:
				p = o.position
	if r.has("place_objet") and monde.dedans(p):
		var non: String = interieurs.refus(r, monde.gen.rang_interieur(p))
		if non != "":
			return {"ok": false, "raison": non}
	if r.has("pres_d_eau") and monde.eau_proche(p, 40.0).is_empty():
		return {"ok": false, "raison": Langue.t("Il faut être au bord de l'eau.")}
	if r.has("remplace") and monde.objet_place_proche(r["remplace"], p, float(r.get("portee_px", 60))) == null:
		return {"ok": false, "raison": _trop_loin_du_lieu(str(r["remplace"]))}
	if r.has("pres_de") and monde.objet_id_proche(r["pres_de"], p, portee_lieu(r)) == null:
		if monde.objet_id_proche(r["pres_de"], p, portee_lieu(r), true) != null:
			return {"ok": false, "raison": Langue.t("Il faut d'abord rallumer le feu.")}
		return {"ok": false, "raison": _trop_loin_du_lieu(str(r["pres_de"]))}
	if r.has("place_objet") and not r.has("remplace") and _point_de_pose(r) == Vector2.INF:
		return {"ok": false, "raison": Langue.t("Il n'y a plus la place ici.") if monde.dedans(p) else Langue.t("Il faut un coin de terre sèche pour le poser.")}
	if r.get("unique", false) and r.has("place_objet"):
		for o in monde.places:
			if is_instance_valid(o) and o.def["id"] == r["place_objet"]:
				return {"ok": false, "raison": Langue.t("Il y en a déjà un.")}
	var outil := Etat.outil_recette_manquant(r)
	if outil != "":
		return {"ok": false, "raison": outil}
	if Etat.membres.size() < int(r.get("membres_min", 0)):
		return {"ok": false, "raison": Langue.t("Il faut être au moins %d dans la tribu.") % int(r["membres_min"])}
	if not Etat.possede(r.get("cout", {})):
		return {"ok": false, "raison": Langue.t("Il manque : ") + Etat.manquants(r["cout"])}
	return {"ok": true, "raison": ""}


## Où poser l'objet d'une recette (lit de feuilles, foyer…) : à côté du personnage, du côté où il
## regarde, sinon de l'autre côté, devant ou derrière, sur la terre sèche ; Vector2.INF si tout est
## dans l'eau (test en conditions réelles, 20/12 : le lit de feuilles s'étendait au milieu du gué).
## Si un arbre ou un rocher le cachait là, on cherche un peu plus loin la place la plus dégagée
## (critique du 22/12 : le lit disparaissait sous un feuillage).
func _point_de_pose(r: Dictionary) -> Vector2:
	if monde.dedans(humain.position):
		return interieurs.proposer(r, humain.position)
	var ecart := float(r.get("ecart_px", 14))
	var face := -1.0 if humain.sprite.flip_h else 1.0
	var places: Array[Vector2] = []
	var sec := func(q: Vector2): return monde.eau_a(q) == 0 and not camp.dans_l_eau(r, q)
	for d in [Vector2(face * ecart, 2), Vector2(-face * ecart, 2), Vector2(0, ecart), Vector2(0, -ecart)]:
		var q: Vector2 = humain.position + d
		if sec.call(q):
			places.append(q)
	var pres_de_l_eau := places.is_empty()
	for k in [1.5, 2.0, 2.5, 3.0]:
		for i in 16:
			var q: Vector2 = humain.position + Vector2.from_angle(TAU * i / 16.0) * ecart * k
			if monde.sous_terre(q) == monde.sous_terre(humain.position) and sec.call(q):
				places.append(q)
		if pres_de_l_eau and not places.is_empty():      # les pieds dans l'eau : la rive la plus proche
			break
	if places.is_empty():
		return Vector2.INF
	var taille := FabriqueSprites.taille(Donnees.objets[r["place_objet"]]["sprite"])
	var voisins: Array = monde.autour(humain.position, 280.0)
	var mieux: Vector2 = places[0]
	var moins := INF
	for q in places:
		var gene: float = monde.gene_a_la_pose(q, taille, voisins)
		if gene < moins:
			moins = gene
			mieux = q
		if gene <= 0.0:
			break
	return mieux


func _terminer_recette(r: Dictionary) -> void:
	if r.has("produit"):
		var servait := Etat.cite_sert
		var portee: String = Etat.portee_stock
		Etat.cite_sert = gouverne()      # on gouverne : à la réserve, où la cité puise
		if r.get("a_la_reserve", false) and Etat.capacite_reserve > 0.0:      # un cheval ne va pas dans un sac
			Etat.portee_stock = "tribu"
		Etat.ajouter(r["produit"])
		Etat.portee_stock = portee
		Etat.cite_sert = servait
		Etat.prendre_en_main_neuf(r["produit"])
		Etat.dire("+ " + Donnees.texte_cout(r["produit"]))
	if r.has("place_objet"):
		var p: Vector2 = _point_de_pose(r)
		if p == Vector2.INF:
			p = monde.au_sec(humain.position, 200.0)
			p = p if p != Vector2.INF else humain.position
		if r.has("remplace"):
			var ancien: Node = monde.objet_place_proche(r["remplace"], humain.position, float(r.get("portee_px", 60)))
			if ancien:
				p = ancien.position
				monde.retirer_objet(ancien)
		var pose: Node2D = monde.placer_objet(r["place_objet"], p)
		if hud and not Etat.invite:
			hud.icone_au_point(p - Vector2(0, FabriqueSprites.taille(pose.def["sprite"]).y), hud.icone_produit(r))
	if r.has("trace") and monde.traces:
		var lieu: Node = monde.objet_id_proche(r.get("pres_de", ""), humain.position, portee_lieu(r)) if r.has("pres_de") else null
		if lieu != null and lieu.def.get("support", "") == r["trace"]:
			# la paroi lisse d'une galerie reçoit la peinture : elle la garde pour toujours
			lieu._epuiser()
			if r.has("evenement"):
				Etat.signaler(r["evenement"])
			return
		var pt: Vector2 = lieu.position if lieu else humain.position + Vector2(0, 3)
		monde.traces.ajouter(r["trace"], pt.x, 0.0, pt.y)
	if r.has("evenement"):
		Etat.signaler(r["evenement"])


# ------------------------------------------------------------------ sauvegarde
func sauvegarder(montrer := false) -> void:
	_depuis_sauvegarde = 0.0
	if Etat.invite or chez_l_hote or not Etat.vivant or monde == null or humain == null:
		return
	var ecrite: bool = Etat.ecrire_sauvegarde(_instantane())
	if ecrite:
		Etat.dire(Langue.t("Partie sauvegardée."))
	if montrer and hud:
		hud.confirmer_sauvegarde(ecrite)


## La partie telle qu'elle est, prête à être écrite ou reprise par charger().
func _instantane() -> Dictionary:
	return {"etat": Etat.vers_dict(), "technologies": Technologies.vers_dict(),
		"monde": monde.vers_dict(), "positions": positions(), "selection": humain.membre_id}


func charger(c: Dictionary = {}) -> void:
	if c.is_empty():
		c = Etat.lire_sauvegarde()
	if c.is_empty():
		Etat.refuser_pour("sauvegarde")
		return
	get_tree().paused = false
	Etat.depuis_dict(c["etat"])
	Technologies.depuis_dict(c["technologies"])
	await _construire(Etat.graine)
	monde.depuis_dict(c["monde"])
	# gardé avec la partie : la roche et les bêtes autour en dépendent
	var d: Array = c["monde"].get("depart", [])
	monde.gen.depart = Vector2(float(d[0]), float(d[1])) if d.size() == 2 else point_de_depart(false)
	var depart := Vector2.ZERO
	for m in Etat.membres:
		var p: Array = c["positions"].get(str(m["id"]), [0, 0])
		depart = interieurs.au_sol_connu(Vector2(float(p[0]), float(p[1])))
		monde.suivre(depart, true)
		_creer_humain(m["id"], depart)
	selectionner(humains.get(int(c.get("selection", 0)), humains.values()[0]))
	chez_l_hote = Etat.invite
	signaler_tribu()
	_accorder_zoom()
	monde._maj_lieu()
	_cadrer()
	hud.initialiser()
	Etat.dire(Langue.t("Partie reprise (graine %d).") % Etat.graine)
	Suivi.reprendre()
