extends Node
## Une tentative : génère le monde depuis la graine, place l'humain, relie l'interface,
## exécute actions et recettes (définies en JSON), gère sauvegarde, vitesse, pause et défaite.

const ScMonde := preload("res://scenes/monde.tscn")
const ScHumain := preload("res://scenes/humain.tscn")
const ScHud := preload("res://scenes/hud.tscn")
const VITESSES := [1.0, 2.0, 4.0]
const SAUVEGARDE_AUTO_S := 60.0
## Hauteur de zone de jeu au-delà de laquelle le multiple entier montrerait tout trop petit :
## 2560x1440 garde x2 (720 px), 1536x864 et 1366x768 passent en échelle fractionnaire.
const HAUTEUR_JEU_MAX := 730

var monde: Node2D
var humain: Node2D                  # membre sélectionné
var humains: Dictionary = {}        # id de membre -> noeud
var camera: Camera2D
var hud: CanvasLayer
var vitesse_index := 0
var _depuis_sauvegarde := 0.0
var _taille_vue := Vector2i.ZERO    # taille d'écran à laquelle la zone de jeu est ajustée


## Zone de jeu ajustée à l'écran. L'interface est pensée pour au moins 960x540 pixels de jeu
## (480x270 unités d'interface) : on prend le plus grand multiple entier qui garde au moins cette
## taille, puis tout l'écran à ce multiple (pixels nets, pas de bandes noires).
## Exemples : 1920x1080 → x2, 960x540 ; 1536x864 (1080p à 125 %) → x1,6, 960x540 ;
## 2560x1440 → x2, 1280x720 ; téléphone 2400x1080 → x2, 1200x540.
## Fenêtre plus petite que 960x540 : la zone de jeu reste à 540 de haut et l'image est réduite
## (mise à l'échelle fractionnaire) pour que rien ne sorte de l'écran.
func adapter_ecran() -> void:
	var racine := get_tree().root
	var taille: Vector2i = racine.size
	_taille_vue = taille
	if taille.x <= 0 or taille.y <= 0:
		return
	var f: int = maxi(1, mini(taille.x / 960, taille.y / 540))
	if taille.x >= 960 and taille.y >= 540 and taille.y / f <= HAUTEUR_JEU_MAX:
		racine.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
		racine.content_scale_size = Vector2i(taille.x / f, taille.y / f)
	elif taille.y > 540:
		# Aucun multiple entier ne tombe près de 540 (portable 1536x864, 1080p à 125 % : x1 donnait
		# 864 px de jeu, monde et interface deux fois trop petits) : zone de jeu de 540 px de haut,
		# agrandie d'un facteur non entier (x1,6 sur 1536x864).
		racine.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		racine.content_scale_size = Vector2i(ceili(taille.x * 540.0 / taille.y), 540)
	else:
		racine.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		var k := maxf(960.0 / taille.x, 540.0 / taille.y)
		racine.content_scale_size = Vector2i(ceili(taille.x * k), ceili(taille.y * k))
	_ecrire_net()


## En 3D, les lettres se dessinent au point près de l'écran : l'interface est agrandie deux fois par sa couche, ce que le
## moteur ne compte pas, et les mots sortaient flous.
func _ecrire_net() -> void:
	if not Donnees.lisse:
		return
	var racine := get_tree().root
	var fin := clampf(ceilf(4.0 * Donnees.ECHELLE_ART * float(racine.size.y) / maxf(1.0, racine.content_scale_size.y)) / 4.0, 1.0, 8.0)
	var police := load("res://assets/ui/police/nunito_gras.woff2") as FontFile
	for p in [police] + police.fallbacks:
		if p is FontFile and not is_equal_approx(p.oversampling, fin):
			p.oversampling = fin


func _surveiller_ecran() -> void:
	if is_inside_tree() and get_tree().root.size != _taille_vue:
		adapter_ecran()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# la caméra est cadrée APRÈS le déplacement des personnages de cette image (sinon elle suit
	# la position de l'image précédente, et le personnage tremble d'un pixel à l'écran)
	process_priority = 100
	# taille surveillée à chaque image, même en pause : le signal size_changed ne part pas quand
	# l'écran s'agrandit sans que la zone de jeu change (téléphone qui passe en plein écran), et
	# l'image restait petite, entourée de noir
	get_tree().process_frame.connect(_surveiller_ecran)
	adapter_ecran()
	hud = ScHud.instantiate()
	add_child(hud)
	hud.partie = self
	Etat.mort.connect(_sur_mort)
	Etat.membre_arrive.connect(_sur_arrivee)
	Etat.membre_mort.connect(_sur_deces)
	Technologies.technologie_maitrisee.connect(_sur_maitrise)
	demarrer()


## La partie en cours si elle existe, sinon une nouvelle.
func demarrer() -> void:
	var sauvegarde := Etat.lire_sauvegarde()
	if sauvegarde.is_empty():
		_premiere_partie()
	else:
		charger(sauvegarde)


func _premiere_partie() -> void:
	nouvelle_partie(Etat.graine_neuve())


## Lance tout de suite une partie, sans écran de création (personne : voir scripts/apparence.gd).
func nouvelle_partie(graine: int, personne: Dictionary = {}) -> void:
	await _construire_et_lancer(graine, personne)


func _construire(graine: int) -> void:
	if monde:
		monde.queue_free()
		await monde.tree_exited
	var desc := GenerateurMonde.generer(graine, Donnees)
	monde = ScMonde.instantiate()
	add_child(monde)
	move_child(monde, 0)
	monde.construire(desc)
	humains.clear()
	humain = null
	camera = Camera2D.new()
	monde.add_child(camera)
	# monde sans fin : pas de borne en largeur ; la hauteur est cadrée par _cadrer() (zoom)
	camera.limit_left = -10000000
	camera.limit_right = 10000000
	camera.limit_top = -10000000
	camera.limit_bottom = 10000000
	camera.offset = Vector2(0, 0)
	camera.zoom = Vector2(_zoom, _zoom)
	camera.make_current()


var _cam_x := NAN          # position exacte de la caméra (avant arrondi au pixel)
var _cam_v := 0.0          # vitesse de la caméra (ressort amorti)
var _cam_avance := 0.0     # regard porté devant le personnage quand il marche
var _cam_avance_v := 0.0
var _cam_hx_prec := NAN
var _cam_y := NAN          # point du personnage gardé fixe à l'écran quand on zoome
var _cam_vy := 0.0
var _zoom := float(Donnees.ECHELLE_ART)        # zoom affiché (glisse vers _zoom_cible)
var _zoom_cible := float(Donnees.ECHELLE_ART)
var _zoom_v := 0.0


## Ressort amorti critique (« smooth damp ») : la caméra accélère et freine en douceur vers sa
## cible, sans à-coup au départ ni rebond à l'arrivée, quelle que soit la cadence d'images.
## Renvoie [position, vitesse].
static func amortir(actuel: float, cible: float, vitesse: float, temps: float, delta: float) -> Array:
	var omega := 2.0 / maxf(0.01, temps)
	var x := omega * delta
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var ecart := actuel - cible
	var t := (vitesse + omega * ecart) * delta
	return [cible + (ecart + t) * e, (vitesse - omega * t) * e]


## La caméra suit le membre sélectionné en x et garde l'horizon fixe. Avec delta, elle le
## rejoint par un ressort amorti et regarde un peu devant lui quand il marche ;
## sans delta, elle se place d'un coup (nouvelle partie, chargement).
func _cadrer(delta: float = -1.0) -> void:
	if humain == null:
		return
	var hx: float = humain.position.x
	var reg: Dictionary = Donnees.camera
	if delta <= 0.0 or is_nan(_cam_x):
		_cam_x = hx
		_cam_v = 0.0
		_cam_avance = 0.0
		_cam_avance_v = 0.0
	else:
		var v := 0.0 if is_nan(_cam_hx_prec) else (hx - _cam_hx_prec) / delta
		var voulue: float = signf(v) * float(reg.get("avance_px", 28)) if absf(v) > 5.0 else 0.0
		var ra := amortir(_cam_avance, voulue, _cam_avance_v, float(reg.get("lissage_avance_s", 0.8)), delta)
		_cam_avance = ra[0]
		_cam_avance_v = ra[1]
		# saut de plus d'un écran (téléportation, chargement) : on ne glisse pas
		if absf(hx - _cam_x) > 600.0:
			_cam_x = hx
			_cam_v = 0.0
		var r := amortir(_cam_x, hx + _cam_avance, _cam_v, float(reg.get("lissage_s", 0.35)), delta)
		_cam_x = r[0]
		_cam_v = r[1]
	_cam_hx_prec = hx
	# Zoom : il glisse vers le niveau choisi.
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
	# Hauteur : au zoom normal la vue montre le monde de y = 0 (haut du ciel) vers le bas, comme
	# toujours. En zoomant, le buste du personnage reste au même endroit de l'écran : il ne sort
	# pas du cadre en gros plan, et le dézoom découvre plus de ciel et de sous-sol autour de lui.
	var ecran: Vector2 = get_viewport().get_visible_rect().size
	var h_normale := ecran.y / Donnees.ECHELLE_ART
	var h := ecran.y / _zoom
	var cible_y := clampf(humain.position.y - 14.0, 20.0, h_normale - 20.0)
	if delta <= 0.0 or is_nan(_cam_y):
		_cam_y = cible_y
		_cam_vy = 0.0
	else:
		var ry := amortir(_cam_y, cible_y, _cam_vy, float(reg.get("lissage_s", 0.35)), delta)
		_cam_y = ry[0]
		_cam_vy = ry[1]
	var part := _cam_y / h_normale      # place du buste à l'écran (0 = en haut)
	# au dézoom, sur un écran haut (portable 1536x864), le personnage remonte vers les deux tiers :
	# plus de paysage, moins de sous-sol uni
	var zmin := Donnees.zoom_min()
	if _zoom < Donnees.ECHELLE_ART and zmin < Donnees.ECHELLE_ART:
		var t := clampf((Donnees.ECHELLE_ART - _zoom) / (Donnees.ECHELLE_ART - zmin), 0.0, 1.0)
		part = lerpf(part, maxf(part, 0.68), t)
	var haut := _cam_y - part * h
	# arrondi au pixel d'écran (1/zoom d'unité) : décor et personnages restent nets
	camera.position = Vector2(round(_cam_x * _zoom) / _zoom, round((haut + h / 2.0) * _zoom) / _zoom)
	# la vue et les couches lointaines sont recalées dans la même image que la caméra :
	# sinon le fond suit avec une image de retard et tremble par rapport au sol
	camera.force_update_scroll()
	if monde:
		monde._suivre_parallaxes()


func _creer_humain(id: int, x: float) -> Node2D:
	var h := ScHumain.instantiate()
	monde.add_child(h)
	h.configurer(monde, self, id, x)
	humains[id] = h
	return h


func selectionner(h: Node2D) -> void:
	if h == null:
		return
	if humain and is_instance_valid(humain):
		humain.selectionne = false
	humain = h
	Etat.meneur = h.membre_id
	humain.selectionne = true


## Gouverne-t-on une cité, sans personnage à diriger (partie_carte) ?
func gouverne() -> bool:
	return false


func selectionner_suivant() -> void:
	var ids := humains.keys()
	if ids.is_empty():
		return
	ids.sort()
	var i := ids.find(humain.membre_id) if humain else -1
	selectionner(humains[ids[(i + 1) % ids.size()]])


func position_camp() -> float:
	var feu := feu_tribu()
	if feu:
		return feu.position.x
	for o in monde.places:
		if is_instance_valid(o) and o.def["id"] == "feu_camp":
			return o.position.x
	return float(monde.desc["camp_x"])


## Le feu de la tribu (objet « camp_objet » de data/population.json), ou null s'il n'est pas allumé.
func feu_tribu() -> Node:
	if monde == null:
		return null
	var id: String = Donnees.population["tribu"].get("camp_objet", "")
	for o in monde.places:
		if is_instance_valid(o) and o.def["id"] == id:
			return o
	return null


## Avant le feu de la tribu, les membres que le joueur ne dirige pas le suivent en file.
## Renvoie le rang de h dans la file (0 = juste derrière), ou -1 s'il ne suit personne.
func rang_dans_la_file(h: Node2D) -> int:
	if humain == null or h == humain or not is_instance_valid(humain) or Etat.gestion_tribu or feu_tribu() != null:
		return -1
	var ids := humains.keys()
	ids.sort()
	var rang := 0
	for id in ids:
		if humains[id] == h:
			return rang
		if humains[id] != humain:
			rang += 1
	return -1


func _sur_arrivee(id: int) -> void:
	if monde == null or humains.has(id):
		return
	var x: float = monde.position_arrivee if not is_nan(monde.position_arrivee) else position_camp()
	monde.position_arrivee = NAN
	_creer_humain(id, x)
	signaler_tribu()


func _sur_deces(id: int, _cause: String) -> void:
	if not humains.has(id):
		return
	var h: Node2D = humains[id]
	humains.erase(id)
	var x := h.position.x
	h.queue_free()
	if monde:
		monde.traces.ajouter("corps", x)
	if h == humain:
		humain = null
		selectionner_suivant()
	signaler_tribu()


# ------------------------------------------------------------------ zoom
## Passe au niveau de zoom suivant (+1, plus près) ou précédent (-1, plus loin).
func zoomer(pas: int) -> void:
	var niveaux := Donnees.zoom_niveaux()
	if niveaux.is_empty():
		return
	var i := _niveau_proche(niveaux, _zoom_cible)
	_zoom_cible = niveaux[clampi(i + pas, 0, niveaux.size() - 1)]


## Zoom libre pendant un pincement (borné aux niveaux extrêmes), sans glissement.
func zoom_libre(z: float) -> void:
	var niveaux := Donnees.zoom_niveaux()
	if niveaux.is_empty():
		return
	_zoom_cible = clampf(z, niveaux[0], niveaux[-1])
	_zoom = _zoom_cible
	_zoom_v = 0.0


## Fin du pincement : la caméra se cale sur le niveau le plus proche (pixels nets).
func zoom_aimanter() -> void:
	var niveaux := Donnees.zoom_niveaux()
	if not niveaux.is_empty():
		_zoom_cible = niveaux[_niveau_proche(niveaux, _zoom_cible)]


func zoom_actuel() -> float:
	return _zoom_cible


static func _niveau_proche(niveaux: Array, z: float) -> int:
	var meilleur := 0
	for i in niveaux.size():
		# écart en rapport (log) : entre 1 et 2, le milieu est 1,41 et non 1,5
		if absf(log(niveaux[i] / z)) < absf(log(niveaux[meilleur] / z)):
			meilleur = i
	return meilleur


func signaler_tribu() -> void:
	if hud:
		hud.maj_tribu()


func _process(delta: float) -> void:
	if humain and camera:
		_cadrer(delta)
	_depuis_sauvegarde += delta
	if monde and Engine.get_process_frames() % 30 == 0:
		var eau: Node = monde.objet_type_proche("point_eau", position_camp())
		Etat.eau_accessible = eau != null and abs(eau.position.x - position_camp()) <= float(Donnees.population["tribu"]["distance_eau_max_px"])
		Etat.climat_camp = monde.climat_a(position_camp())
		for id in humains:
			if is_instance_valid(humains[id]):
				Etat.climat_membres[int(id)] = monde.climat_a(humains[id].position.x)
		if hud:
			hud.maj_tribu()
	if _depuis_sauvegarde >= SAUVEGARDE_AUTO_S and Etat.vivant:
		sauvegarder()


# ------------------------------------------------------------------ actions
func agir_sur(o: Node, h: Node2D = null) -> void:
	if h == null:
		h = humain
	if h == null or not is_instance_valid(o) or not o.est_interactif():
		return
	if not h.peut_travailler() and o.def.get("action") != "boire":
		Etat.dire(Langue.t("Un enfant ne peut pas encore faire cela."))
		return
	var v: Dictionary = o.verifier()
	if not v["ok"]:
		if h == humain:
			Etat.dire(v["raison"])
			Etat.essayer("echec:" + str(o.def.get("action", "")))
		return
	var id: int = h.membre_id
	h.geste(o.duree_usage(), func(): o.agir(id), o.position.x, h.anim_geste(o.def), o)


## L'objet sur lequel h peut agir là où il se tient (bouton d'action).
func objet_a_portee(h: Node2D) -> Node:
	return monde.objet_proche(h.position.x, h.portee)


func agir_le_plus_proche() -> void:
	if humain == null or humain.occupe():
		return
	var o = monde.objet_proche(humain.position.x, humain.portee)
	if o:
		agir_sur(o)


var _dernier_toucher := {"t": -10.0, "x": 0.0}


## Double appui au même endroit (data/controles.json : toucher.double_appui_s / double_appui_px) :
## le personnage y court au lieu d'y marcher.
func _double_appui(point: Vector2) -> bool:
	var reg: Dictionary = Donnees.toucher
	var t := Time.get_ticks_msec() / 1000.0
	var double := t - float(_dernier_toucher["t"]) <= float(reg.get("double_appui_s", 0.35)) \
		and absf(point.x - float(_dernier_toucher["x"])) <= float(reg.get("double_appui_px", 24))
	_dernier_toucher = {"t": -10.0 if double else t, "x": point.x}
	return double


## Renvoie vrai si le toucher commence une marche « doigt posé ».
func toucher_monde(point: Vector2) -> bool:
	if humain == null:
		return false
	for h in humains.values():
		if h != humain and h.rect_clic().has_point(point):
			selectionner(h)
			hud.maj_tribu()
			return false
	if humain.occupe():
		return false
	var courir := _double_appui(point)
	var o = monde.objet_sous(point)
	if o:
		hud.marquer_cible(o)
		humain.aller_agir(o, courir)
		return false
	humain.aller_vers(point.x, courir)
	return true


func glisser(point: Vector2) -> void:
	if humain and not humain.occupe() and humain.cible_objet == null:
		humain.aller_vers(point.x, humain.court)


func relacher() -> void:
	if humain and humain.cible_objet == null:
		humain.annuler()


## Recettes trouvées (carnet de l'atelier), dans l'ordre des données.
## Recettes du livre, la dernière trouvée en premier : elle s'ouvre sur la première page
## (test en conditions réelles, 20/12 : rangées dans l'ordre des données, la recette qu'on venait
## de trouver se perdait au milieu du livre). L'ordre des découvertes est celui de
## Etat.recettes_connues, gardé par la sauvegarde.
func recettes_visibles() -> Array:
	var par_id := {}
	for r in Donnees.recettes:
		par_id[r["id"]] = r
	var res := []
	var ids: Array = Etat.recettes_connues.keys()
	ids.reverse()
	for id in ids:
		var r: Dictionary = par_id.get(id, {})
		if not r.is_empty() and Etat.savoir_atteint(r) and (au_lieu(r) or not hors_atelier(r)):
			res.append(r)
	return res


## Recette qui ne se fait pas sur la peau de l'atelier : celles réservées au camp (la carte vue de
## dessus y ajoute tous les bâtiments, qui ont leur onglet à part).
func hors_atelier(r: Dictionary) -> bool:
	return r.get("camp_seulement", false)


## Recette qui se fait dans la fenêtre d'un bâtiment ou d'un feu : seulement sur la carte vue de dessus.
func au_lieu(_r: Dictionary) -> bool:
	return false


## La recette que ces pièces feraient dans la fenêtre d'un bâtiment (une ou plusieurs fois), ou {}.
func recette_ailleurs(sol: Dictionary) -> Dictionary:
	var pose := _pose(sol)
	for r in Donnees.recettes:
		if au_lieu(r) and Etat.savoir_atteint(r) and _memes_choses(r, pose):
			return r
	return {}


## Les pièces posées sont-elles celles de cette recette, quel que soit leur nombre ?
func _memes_choses(r: Dictionary, pose: Dictionary) -> bool:
	var groupe := _par_famille(r["cout"], pose)
	return groupe.size() == r["cout"].size() and groupe.has_all(r["cout"].keys())


## Atelier : le joueur a posé ces ressources au sol et combine. Rien n'est retiré du stock en
## cas d'échec : les ressources lui reviennent. Résultats :
##   "reussi" : bonne combinaison, la recette est notée (si besoin) et la fabrication lancée ;
##   "lieu"   : bonne combinaison, notée, mais il faut être ailleurs (près du feu, de l'eau…) ;
##   "proche" : les bonnes ressources, pas les bonnes quantités ;
##   "rate"   : rien ne se passe (y compris une recette d'un savoir pas encore atteint) ;
##   "vide", "manque", "occupe" : rien à combiner, stock insuffisant, personnage occupé.
## sur_place : fabrication faite à l'atelier, sur la peau, sans quitter la fenêtre (le jeu est
## en pause pendant ce temps : pas de geste du personnage, le résultat est immédiat).
## choix : un des choix de choix_possibles() (la recette et le nombre de fois) ; vide, la peau
## doit être exactement une recette, ou un multiple exact (4 silex = 4 fois « tailler un éclat »).
func combiner(sol: Dictionary, sur_place := false, choix := {}) -> Dictionary:
	var pose := _pose(sol)
	if pose.is_empty():
		return {"resultat": "vide"}
	if humain == null or humain.occupe() or not humain.peut_travailler():
		return {"resultat": "occupe"}
	if not Etat.possede(pose):
		return {"resultat": "manque"}
	var r: Dictionary = choix.get("recette", {})
	var fois := int(choix.get("fois", 1))
	var proche := false
	if r.is_empty():
		for rr in Donnees.recettes:
			var acc := _accord(rr, pose)
			if acc == 1:
				proche = true
			var k := _multiple(rr, pose)
			if k > 0:
				r = rr
				fois = k
				break
	elif _couvre(r, pose) < fois or fois < 1:
		return {"resultat": "manque"}
	if r.is_empty():
		# les bonnes choses, mais cela se fait dans la fenêtre d'un bâtiment ou d'un feu
		var ailleurs := recette_ailleurs(pose)
		if not ailleurs.is_empty():
			Etat.decouvrir_recette(ailleurs["id"])
			Etat.essayer("echec:fabriquer_lieu")
			return {"resultat": "lieu", "recette": ailleurs, "raison": Donnees.ou_fabriquer(ailleurs)}
		Etat.essayer("echec:combiner")
		return {"resultat": "proche" if proche else "rate"}
	Etat.decouvrir_recette(r["id"])
	var v := verifier_recette(r)
	if not v["ok"]:
		Etat.essayer("echec:fabriquer_lieu")
		return {"resultat": "lieu", "recette": r, "raison": v["raison"]}
	if sur_place and Etat.invite:
		# l'hôte refait cette combinaison ; ce qui va au sac s'y voit tout de suite, ce qui se pose dans
		# le monde vient de lui
		var au_sac := r.has("produit") and not (r.has("place_objet") or r.has("pres_d_eau") or r.has("trace") or r.has("remplace"))
		Etat.pour_hote.emit("combiner", [pose, r["id"], fois], au_sac)
		Etat.retirer(_cout_fois(r, fois))
		if au_sac:
			_terminer_recette_fois(r, fois)
	elif sur_place:
		Etat.retirer(_cout_fois(r, fois))
		_terminer_recette_fois(r, fois)
	else:
		fabriquer(r)
		fois = 1
	Etat.essayer("fait:combiner")
	return {"resultat": "reussi", "recette": r, "fois": fois}


func _pose(sol: Dictionary) -> Dictionary:
	var pose := {}
	for id in sol:
		if int(sol[id]) > 0:
			pose[id] = int(sol[id])
	return pose


## Coût d'une recette faite fois fois de suite.
func _cout_fois(r: Dictionary, fois: int) -> Dictionary:
	var c := {}
	var cout: Dictionary = r.get("cout", {})
	for id in cout:
		c[id] = int(cout[id]) * fois
	return c


## Une recette qui pose un objet dans le monde (feu, abri, pont…) ne se fait qu'une fois à la
## fois ; un objet qu'on range dans le sac se fait en lot.
func en_lot(r: Dictionary) -> bool:
	return r.has("produit") and not (r.has("place_objet") or r.has("pres_d_eau") or r.has("remplace"))


## Fabrication d'un lot : le produit est multiplié, l'événement compte chaque pièce
## (les apprentissages « produire un lot » avancent d'autant).
func _terminer_recette_fois(r: Dictionary, fois: int) -> void:
	if fois <= 1:
		_terminer_recette(r)
		return
	var lot := r.duplicate()
	lot["produit"] = {}
	for id in r["produit"]:
		lot["produit"][id] = int(r["produit"][id]) * fois
	lot.erase("evenement")
	_terminer_recette(lot)
	if r.has("evenement"):
		for i in fois:
			Etat.signaler(r["evenement"])


## Ce que la peau peut fabriquer, à proposer au joueur dans les cases à droite de la peau :
## [{recette, fois, exacte}]. « exacte » : les pièces posées sont exactement fois fois le coût
## (toute recette permise par le savoir, découverte ou non : on la découvre en la faisant).
## Les autres choix ne prennent qu'une partie des pièces : seulement les recettes déjà dans le
## livre (le reste se découvre en essayant). Les exactes d'abord.
func choix_possibles(sol: Dictionary) -> Array:
	var pose := _pose(sol)
	var exactes: Array = []
	var autres: Array = []
	if pose.is_empty():
		return exactes
	for r in Donnees.recettes:
		var k := _multiple(r, pose)
		if k > 0:
			exactes.append({"recette": r, "fois": k, "exacte": true})
			continue
		if not Etat.recette_connue(r["id"]):
			continue
		var c := _couvre(r, pose)
		if c > 0:
			autres.append({"recette": r, "fois": c if en_lot(r) else 1, "exacte": false})
	return exactes + autres


## Combien de fois la recette se fait avec ces pièces (0 si une ressource manque). Une famille
## du coût (« cereales ») se paie avec n'importe lequel de ses membres posés.
func _couvre(r: Dictionary, pose: Dictionary) -> int:
	if not Etat.savoir_atteint(r) or hors_atelier(r):
		return 0
	var cout: Dictionary = r.get("cout", {})
	if cout.is_empty():
		return 0
	var groupe := _grouper(cout, pose)
	var n := 1 << 30
	for id in cout:
		n = mini(n, int(groupe.get(id, 0)) / maxi(1, int(cout[id])))
	return n


## Si les pièces posées font exactement k fois la recette (et rien d'autre), k ; sinon 0.
## Une recette qui pose un objet dans le monde ne compte qu'une fois (k = 1).
func _multiple(r: Dictionary, pose: Dictionary) -> int:
	if _accord(r, pose) == 2:
		return 1
	if not en_lot(r) or not Etat.savoir_atteint(r) or hors_atelier(r):
		return 0
	var cout: Dictionary = r.get("cout", {})
	var groupe := _grouper(cout, pose)
	if cout.is_empty() or groupe.keys().size() != cout.keys().size():
		return 0
	var k := -1
	for id in cout:
		var q := int(groupe.get(id, 0))
		var c := maxi(1, int(cout[id]))
		if q == 0 or q % c != 0 or (k >= 0 and q / c != k):
			return 0
		k = q / c
	return k


## Les pièces posées regroupées comme le coût les nomme (famille ou ressource).
func _grouper(cout: Dictionary, pose: Dictionary) -> Dictionary:
	var groupe := {}
	for id in pose:
		var cle: String = id
		if not cout.has(id) and cout.has(Donnees.famille(id)):
			cle = Donnees.famille(id)
		groupe[cle] = int(groupe.get(cle, 0)) + int(pose[id])
	return groupe


## Ce que donnent ces ressources posées sur la peau : 2 = exactement le coût d'une recette,
## 1 = les bonnes ressources en d'autres quantités, 0 = rien. Une recette d'un savoir pas encore
## atteint (ou réservée au camp) ne répond jamais : on ne brûle pas les étapes.
func _accord(r: Dictionary, pose: Dictionary) -> int:
	return _accord_choses(r, pose) if Etat.savoir_atteint(r) else 0


## Le même accord, savoir maîtrisé ou non.
func _accord_choses(r: Dictionary, pose: Dictionary) -> int:
	if hors_atelier(r):
		return 0
	var cout: Dictionary = r.get("cout", {})
	pose = _par_famille(cout, pose)
	if cout.is_empty() or cout.keys().size() != pose.keys().size():
		return 0
	var exact := 2
	for id in cout:
		if not pose.has(id):
			return 0
		if int(pose[id]) != int(cout[id]):
			exact = 1
	return exact


## Un coût qui nomme une famille (« cereales », « legumes ») accepte chacun de ses membres : deux grains
## d'engrain posés valent « 2 céréales ».
func _par_famille(cout: Dictionary, pose: Dictionary) -> Dictionary:
	var groupe := {}
	for id in pose:
		var cle: String = id
		if not cout.has(id) and cout.has(Donnees.famille(id)):
			cle = Donnees.famille(id)
		groupe[cle] = int(groupe.get(cle, 0)) + int(pose[id])
	return groupe


## Recettes du livre dont toutes les ressources sont sur la peau, mais une au moins en trop petit
## nombre : [{recette, manque, faut, pose}] (critique du 22/12 : une résine posée seule ne disait rien).
func presque_possibles(sol: Dictionary) -> Array:
	var pose := _pose(sol)
	var res := []
	for r in Donnees.recettes:
		if not Etat.recette_connue(r["id"]) or _accord(r, pose) != 1:
			continue
		var groupe := _par_famille(r["cout"], pose)
		for id in r["cout"]:
			if int(groupe[id]) < int(r["cout"][id]):
				res.append({"recette": r, "manque": id, "faut": int(r["cout"][id]), "pose": int(groupe[id])})
				break
	return res


## Ce que la peau donnerait avec un savoir encore à apprendre : la recette, ou {}.
func recette_a_apprendre(sol: Dictionary) -> Dictionary:
	var pose := _pose(sol)
	for r in Donnees.recettes:
		if not Etat.savoir_atteint(r) and (_accord_choses(r, pose) > 0 or (au_lieu(r) and _memes_choses(r, pose))):
			return r
	return {}


## La recette que ces ressources posées sur la peau fabriqueraient, ou {} : sert à l'aperçu de
## l'atelier (un « ? » tant qu'elle n'est pas découverte, l'icône du produit ensuite).
func recette_exacte(sol: Dictionary) -> Dictionary:
	var pose := {}
	for id in sol:
		if int(sol[id]) > 0:
			pose[id] = int(sol[id])
	if pose.is_empty():
		return {}
	for r in Donnees.recettes:
		if _accord(r, pose) == 2:
			return r
	return {}


func verifier_recette(r: Dictionary) -> Dictionary:
	if r.has("pres_d_eau") and monde.eau_a_ponter(humain.position.x, 40.0).is_empty():
		return {"ok": false, "raison": Donnees.generation["pont"]["raison_loin"]}
	if r.has("remplace") and monde.objet_place_proche(r["remplace"], humain.position.x, float(r.get("portee_px", 60))) == null:
		return {"ok": false, "raison": Langue.t("Il faut être près d'un ") + Donnees.objets[r["remplace"]].get("nom", r["remplace"])}
	if r.has("pres_de") and monde.objet_id_proche(r["pres_de"], humain.position.x, float(r.get("portee_px", 40))) == null:
		return {"ok": false, "raison": Langue.t("Il faut être près d'un ") + Donnees.objets[r["pres_de"]].get("nom", r["pres_de"])}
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


func fabriquer(r: Dictionary) -> void:
	if humain == null or humain.occupe():
		return
	if not humain.peut_travailler():
		Etat.dire(Langue.t("Un enfant ne peut pas encore faire cela."))
		return
	if not Etat.recette_connue(r["id"]):
		return
	var v := verifier_recette(r)
	if not v["ok"]:
		Etat.dire(v["raison"])
		return
	Etat.retirer(r.get("cout", {}))
	humain.geste(float(r.get("duree", 1.0)), func(): _terminer_recette(r), NAN,
		r.get("geste", Donnees.personnage.get("gestes", {}).get("recette", "action")))
	if humain.has_method("effet_recette"):
		humain.effet_recette(r["id"])


func _terminer_recette(r: Dictionary) -> void:
	if r.has("produit"):
		var portee: String = Etat.portee_stock
		if r.get("a_la_reserve", false) and Etat.capacite_reserve > 0.0:      # un cheval ne va pas dans un sac
			Etat.portee_stock = "tribu"
		Etat.ajouter(r["produit"])
		Etat.portee_stock = portee
		Etat.prendre_en_main_neuf(r["produit"])
		Etat.dire("+ " + Donnees.texte_cout(r["produit"]))
	if r.has("pres_d_eau"):
		var e: Dictionary = monde.eau_a_ponter(humain.position.x, 40.0)
		if not e.is_empty():
			monde.poser_pont(e)
	if r.has("place_objet") and not r.has("pres_d_eau"):
		var ecart := float(r.get("ecart_px", 14))
		var x := humain.position.x + (ecart if not humain.sprite.flip_h else -ecart)
		# évolution d'un bâtiment : le nouveau prend la place de l'ancien (abri → tente → maison)
		if r.has("remplace"):
			var ancien: Node = monde.objet_place_proche(r["remplace"], humain.position.x, float(r.get("portee_px", 60)))
			if ancien:
				x = ancien.position.x
				monde.retirer_objet(ancien)
		monde.placer_objet(r["place_objet"], x)
	if r.has("trace"):
		var lieu: Node = monde.objet_id_proche(r.get("pres_de", ""), humain.position.x, 40.0) if r.has("pres_de") else null
		monde.traces.ajouter(r["trace"], lieu.position.x if lieu else humain.position.x)
	if r.has("evenement"):
		Etat.signaler(r["evenement"])


func manger(choisi := "") -> void:
	if humain == null:
		return
	var nom := Etat.manger(humain.membre_id, choisi)
	if nom == "":
		Etat.refuser_pour("manger")
	else:
		Etat.dire(Langue.t("Mangé : ") + nom)


func _sur_maitrise(id: String) -> void:
	var t: Dictionary = Donnees.technologies_par_id[id]
	var trace = t.get("effets", {}).get("trace")
	if trace and monde:
		monde.traces.ajouter(trace, position_camp() + 20)
	hud.ouvrir_fiche(id)


# ------------------------------------------------------------------ vitesse, pause
func changer_vitesse() -> void:
	vitesse_index = (vitesse_index + 1) % VITESSES.size()
	Engine.time_scale = VITESSES[vitesse_index]
	Etat.dire(Langue.t("Vitesse ×%d") % int(VITESSES[vitesse_index]))


func vitesse_actuelle() -> int:
	return int(VITESSES[vitesse_index])


# ------------------------------------------------------------------ sauvegarde
## montrer : le joueur l'a demandé (Réglages, F5), l'écran le lui confirme.
func sauvegarder(montrer := false) -> void:
	_depuis_sauvegarde = 0.0
	if not Etat.vivant or monde == null:
		return
	var c := {"etat": Etat.vers_dict(), "technologies": Technologies.vers_dict(),
		"monde": monde.vers_dict(), "positions": _positions(), "selection": humain.membre_id if humain else 0}
	var ecrite: bool = Etat.ecrire_sauvegarde(c)
	if ecrite:
		Etat.dire(Langue.t("Partie sauvegardée."))
	if montrer and hud:
		hud.confirmer_sauvegarde(ecrite)


func _positions() -> Dictionary:
	var p := {}
	for id in humains:
		p[str(id)] = humains[id].position.x
	return p


func charger(c: Dictionary = {}) -> void:
	if c.is_empty():
		c = Etat.lire_sauvegarde()
	if c.is_empty():
		Etat.dire(Langue.t("Aucune sauvegarde."))
		return
	get_tree().paused = false
	Etat.depuis_dict(c["etat"])
	Technologies.depuis_dict(c["technologies"])
	await _construire(Etat.graine)
	monde.depuis_dict(c["monde"])
	for m in Etat.membres:
		_creer_humain(m["id"], float(c["positions"].get(str(m["id"]), monde.desc["camp_x"])))
	selectionner(humains.get(int(c.get("selection", 0)), humains.values()[0]))
	signaler_tribu()
	_cadrer()
	hud.initialiser()
	Etat.dire(Langue.t("Partie reprise (graine %d).") % Etat.graine)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		sauvegarder()


func _sur_mort(fin: String) -> void:
	Etat.effacer_sauvegarde()
	hud.afficher_defaite(fin)


## _retour : ce qu'il faut rouvrir si le joueur renonce (écran de création, vue de dessus).
func nouvelle_tentative(meme_graine: bool) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	vitesse_index = 0
	var g := Etat.graine if meme_graine else Etat.graine_neuve()
	await _construire_et_lancer(g)


func _construire_et_lancer(g: int, personne: Dictionary = {}) -> void:
	Etat.nouvelle_partie(g, personne)
	Technologies.reinitialiser()
	await _construire(g)
	for m in Etat.membres:
		_creer_humain(m["id"], monde.desc["camp_x"])
	selectionner(humains.values()[0])
	signaler_tribu()
	_cadrer()
	hud.initialiser()
	Etat.dire(Langue.t("Graine %d. Un humain seul, à l'aube.") % g)
	hud.demarrer_guide()


## Ce qu'on tient avant de le poser peut-il tourner ? (partie_carte.gd, en 3D)
func se_tourne() -> bool:
	return false
