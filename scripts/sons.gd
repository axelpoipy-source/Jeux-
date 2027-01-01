extends Node
## Sons et musique (autoload « Sons »). Tout est décrit dans data/sons.json : sons ponctuels,
## gestes, pas, événements, boucles d'ambiance, cris d'animaux et musique ; les fichiers sont
## enregistrements CC0 choisis par Axel (assets/audio/SOURCES.md), adoucis par outils/sons_cc0/traiter.py.
## Deux bus, « Musique » et « Bruits », réglés par les curseurs du panneau Réglages
## (data/reglages.json, Etat.volume()). La variation (choix du fichier, hauteur, moments des cris
## et de la musique) passe par un RNG à graine fixe : rien n'est tiré par randf() nu.

const RACINE_AUDIO := "res://assets/audio/"
const NB_VOIX := 10
const NB_VOIX_2D := 24

var partie: Node = null              # la partie en cours (partie_carte.gd s'y inscrit)
var donnees: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _flux: Dictionary = {}            # chemin -> AudioStream
var _voix: Array = []                 # AudioStreamPlayer (interface, musique ponctuelle)
var _voix_2d: Array = []              # AudioStreamPlayer2D (sons placés dans le monde)
var _ambiances: Dictionary = {}       # id -> {"joueur", "def", "niveau"}
var _musique: AudioStreamPlayer
var _prochaine_musique := 0.0
var _prochain_cri := 0.0
var _prochain_tonnerre := 0.0
var _moments: Dictionary = {}         # moment -> temps_jeu où il a sonné la dernière fois
var _gestes: Dictionary = {}          # id d'instance -> {"noeud", "son", "intervalle", "attente", "joueur", "flux"}
var _pas: Dictionary = {}             # id d'instance -> distance parcourue depuis le dernier pas
var _images: Dictionary = {}          # id d'instance -> [animation, dernière image vue] (pas calés)
var _sur: Dictionary = {}             # id d'instance -> ce que touche le geste qui va commencer (annoncer)
var _ouvrages: Dictionary = {}        # id d'instance -> [personnage, bâtiment où il travaille]
var au_travail: Array = []            # fenêtre au travail : le bâtiment, puis ce qui en sort (scripts/fenetre_poste.gd)
var _sondage := 0.0                   # prochaine mesure de l'eau et des feux autour du joueur
var _mesures: Dictionary = {}         # id d'ambiance -> niveau voulu (0..1)
var _exclus: Dictionary = {}          # ambiances qui n'ont pas cours ici (grotte, maison)
var _baisse := 0.0                    # temps restant où la musique se fait discrète (gros bruit)
var _baisse_db := 0.0                 # baisse actuelle de la musique, lissée
var _web := OS.has_feature("web")
var _cb_visibilite = null              # rappel JavaScript : onglet caché -> silence


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = hash("sons")
	donnees = _lire("res://data/sons.json")
	# Les bus sont déclarés dans default_bus_layout.tres (chargé au démarrage). Filet de secours :
	# on agrandit la liste par bus_count, pas par add_bus() : sur navigateur (Godot 4.4, lecture
	# par « samples »), add_bus() replace le bus au mauvais rang et les envois forment une boucle
	# sans sortie, donc aucun son n'est entendu.
	for nom in ["Musique", "Bruits"]:
		if AudioServer.get_bus_index(nom) < 0:
			AudioServer.bus_count += 1
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, nom)
			AudioServer.set_bus_send(i, "Master")
	_habiller_bus()
	if Etat.has_method("appliquer_volumes"):
		Etat.appliquer_volumes()
	for k in NB_VOIX:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voix.append(v)
	for k in NB_VOIX_2D:
		var v := AudioStreamPlayer2D.new()
		v.max_distance = float(donnees.get("portee_px", 360))
		v.attenuation = 1.2
		add_child(v)
		_voix_2d.append(v)
	_musique = AudioStreamPlayer.new()
	_musique.bus = "Musique"
	add_child(_musique)
	for a in donnees.get("ambiances", []):
		var j := AudioStreamPlayer.new()
		j.bus = "Bruits"
		var flux := _charger(str(a.get("fichier", "")))
		if flux is AudioStreamOggVorbis:
			flux.loop = true
		elif flux is AudioStreamWAV:
			flux.loop_mode = AudioStreamWAV.LOOP_FORWARD
		j.stream = flux
		j.volume_db = -80.0
		add_child(j)
		_ambiances[a["id"]] = {"joueur": j, "def": a, "niveau": 0.0}
	_prochaine_musique = float(donnees.get("musique", {}).get("premiere_apres_s", 25))
	_prochain_cri = _tirer(donnees.get("cris", {}).get("intervalle_s", [15, 40]))
	# Sur navigateur, un onglet caché fige la boucle du jeu mais pas les sons déjà lancés (les
	# boucles d'ambiance tourneraient sans fin) : on coupe tout tant que l'onglet est caché.
	if _web and Engine.has_singleton("JavaScriptBridge"):
		_cb_visibilite = JavaScriptBridge.create_callback(_sur_visibilite)
		JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _cb_visibilite)
		JavaScriptBridge.get_interface("window").addEventListener("pagehide", _cb_visibilite)
	# un toc de peau sur chaque bouton de l'interface, où qu'il soit créé
	get_tree().node_added.connect(_sur_noeud)
	Etat.evenement.connect(_sur_evenement)
	Etat.recette_decouverte.connect(func(_id): jingle("recette_decouverte"))
	Etat.membre_arrive.connect(func(_id): if Etat.temps_jeu > 2.0: jingle("membre_arrive"))
	Etat.membre_mort.connect(func(_id, _c): jingle("membre_mort"))
	Technologies.technologie_maitrisee.connect(func(_id): if Etat.temps_jeu > 2.0: jingle("savoir_maitrise"))


func _sur_visibilite(_args) -> void:
	Etat.onglet_cache = bool(JavaScriptBridge.eval("document.hidden", true))
	Etat.appliquer_volumes()


## Bruits fondus dans l'ambiance (data/sons.json « mixage ») : un peu d'écho de plein air et des
## aigus adoucis, appliqués au bus entier pour que tous les bruits partagent le même espace.
func _habiller_bus() -> void:
	var gain := float(donnees.get("mixage", {}).get("gain_general_db", 0.0))
	AudioServer.set_bus_volume_db(0, gain)
	if AudioServer.get_bus_effect_count(0) == 0:      # voix, musique et canons ensemble ne saturent jamais
		var l := AudioEffectHardLimiter.new()
		l.ceiling_db = float(donnees.get("mixage", {}).get("plafond_db", -1.0)) - gain      # l'effet passe avant le gain
		AudioServer.add_bus_effect(0, l)
	var b := AudioServer.get_bus_index("Bruits")
	var m: Dictionary = donnees.get("mixage", {}).get("bruits", {})
	if b < 0 or m.is_empty() or AudioServer.get_bus_effect_count(b) > 0:
		return
	var r := AudioEffectReverb.new()
	r.room_size = float(m.get("reverb_piece", 0.35))
	r.wet = float(m.get("reverb_humide", 0.1))
	r.dry = 1.0
	r.damping = float(m.get("reverb_amorti", 0.6))
	AudioServer.add_bus_effect(b, r)
	var f := AudioEffectLowPassFilter.new()
	f.cutoff_hz = float(m.get("coupe_aigus_hz", 9000))
	AudioServer.add_bus_effect(b, f)


func _lire(chemin: String) -> Dictionary:
	var f := FileAccess.open(chemin, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


func _charger(fichier: String) -> AudioStream:
	if fichier == "":
		return null
	if not _flux.has(fichier):
		var chemin := RACINE_AUDIO + fichier
		_flux[fichier] = load(chemin) if ResourceLoader.exists(chemin) else null
	return _flux[fichier]


## La boucle d'ambiance id, pour qui la joue à part (la cinématique d'ouverture).
func flux_ambiance(id: String) -> AudioStream:
	return _ambiances[id]["joueur"].stream if _ambiances.has(id) else null


func _tirer(plage) -> float:
	if plage is Array and plage.size() >= 2:
		return _rng.randf_range(float(plage[0]), float(plage[1]))
	return float(plage)


## Décode d'avance les fichiers du son id. Sur le web, un son se décode en entier la première fois qu'il est joué, et
## l'image se fige pendant ce temps : à appeler quand cela ne se voit pas.
func preparer(id: String) -> void:
	for f in donnees.get("sons", {}).get(id, {}).get("fichiers", []):
		preparer_flux(_charger(str(f)))


func preparer_flux(flux: AudioStream) -> void:
	if flux != null and OS.has_feature("web") and flux.can_be_sampled() and not AudioServer.is_stream_registered_as_sample(flux):
		AudioServer.register_stream_as_sample(flux)


## Joue le son id (data/sons.json « sons ») ; à la position pos dans le monde si elle est donnée,
## sinon partout (interface). Renvoie le lecteur utilisé, ou null.
func jouer(id: String, pos = null, volume_db := 0.0) -> Node:
	var s: Dictionary = donnees.get("sons", {}).get(id, {})
	var fichiers: Array = s.get("fichiers", [])
	if fichiers.is_empty():
		return null
	var flux := _charger(str(fichiers[_rng.randi() % fichiers.size()]))
	if flux == null:
		return null
	var j: Node = null
	if pos is Vector2:
		var portee := float(s.get("portee_px", donnees.get("portee_px", 360)))
		if _camera_centre().distance_to(pos) > portee:
			return null
		j = _libre_2d(pos)
		if j == null:
			return null
		j.max_distance = portee
		j.global_position = pos
	else:
		j = _libre(_voix)
	_reprendre(j)
	j.stream = flux
	j.bus = str(s.get("bus", "Bruits"))
	j.volume_db = float(s.get("volume_db", 0.0)) + volume_db
	var h: Array = s.get("hauteur", [1.0, 1.0])
	j.pitch_scale = _tirer(h) if h.size() >= 2 else 1.0
	j.play()
	if id in donnees.get("mixage", {}).get("sons_qui_baissent_la_musique", []):
		_baisse = float(donnees.get("mixage", {}).get("musique_baisse_s", 2.5))
	return j


## Un moment du jeu (data/sons.json « moments ») : la crue déborde, un coup est paré, un seau se vide… Un de ses
## sons part de la position pos (partout si le moment le dit), selon sa « chance », et jamais plus souvent que
## « ecart_s » : dix duels ou seize seaux à la fois restent clairs. outil : l'arme tenue, pour « par_outil ».
func moment(id: String, pos = null, outil := "") -> Node:
	var m: Dictionary = donnees.get("moments", {}).get(id, {})
	if m.is_empty() or not Etat.en_cours or (partie != null and is_instance_valid(partie) and partie.get("creation") != null):
		return null
	var depuis: float = Etat.temps_jeu - float(_moments.get(id, -INF))
	if (depuis >= 0.0 and depuis < float(m.get("ecart_s", 0.0))) or _rng.randf() > float(m.get("chance", 1.0)):
		return null
	var ids: Array = m.get("par_outil", {}).get(outil, m.get("sons", []))
	if ids.is_empty():
		return null
	var j := jouer(str(ids[_rng.randi() % ids.size()]), null if m.get("partout", false) else pos, float(m.get("volume_db", 0.0)))
	if j != null:
		_moments[id] = Etat.temps_jeu
	return j


## Temps avant qu'un moment qui revient (« intervalle_s ») se produise encore.
func prochain(id: String) -> float:
	return _tirer(donnees.get("moments", {}).get(id, {}).get("intervalle_s", [5, 10]))


func _libre(liste: Array) -> Node:
	for j in liste:
		if not j.playing:
			return j
	# toutes les voix sont prises : on reprend la plus ancienne
	var j: Node = liste.pop_front()
	liste.append(j)
	return j


## Une voix pour un son du monde. Quand toutes chantent, couper net un son proche s'entendrait : on reprend la plus
## lointaine, et le nouveau son se tait s'il est plus loin qu'elle.
func _libre_2d(pos: Vector2) -> Node:
	var ici := _camera_centre()
	var loin: Node = null
	for j in _voix_2d:
		if not j.playing:
			return j
		if loin == null or ici.distance_squared_to(j.global_position) > ici.distance_squared_to(loin.global_position):
			loin = j
	return loin if ici.distance_squared_to(pos) < ici.distance_squared_to(loin.global_position) else null


## Le lecteur j va servir à un autre son : son fondu de sortie, s'il en avait un, s'arrête là.
func _reprendre(j: Node) -> void:
	if j.has_meta("fondu"):
		j.get_meta("fondu").kill()
		j.remove_meta("fondu")


## Éteint en douceur ce que joue encore j (s'il joue toujours flux) : un geste fini ne laisse pas son bruit traîner et ne
## le coupe pas net. Un son bref (un coup) finit seul.
func _eteindre(j: Node, flux: AudioStream) -> void:
	if j == null or not j.playing or j.stream != flux or j.has_meta("fondu") \
			or flux.get_length() < float(donnees.get("mixage", {}).get("geste_bref_s", 0.7)):
		return
	var tw := create_tween()
	j.set_meta("fondu", tw)
	tw.tween_property(j, "volume_db", j.volume_db - 40.0, float(donnees.get("mixage", {}).get("fondu_geste_s", 0.4)))
	tw.tween_callback(func():
		j.stop()
		j.remove_meta("fondu"))


func interface(geste: String) -> void:
	var id: String = donnees.get("interface", {}).get(geste, "")
	if id != "":
		jouer(id)


func jingle(cle: String) -> void:
	var id: String = donnees.get("jingles", {}).get(cle, "")
	if id != "" and Etat.en_cours:
		jouer(id)


func _sur_noeud(n: Node) -> void:
	if n is BaseButton and not n.has_meta("sans_son"):
		n.pressed.connect(func(): interface("clic"))


func _sur_evenement(id: String) -> void:
	var e = donnees.get("evenements", {}).get(id, "")
	var h := _heros()
	if h == null:
		return
	if e is String:
		if e != "":
			jouer(e, h.global_position)
		return
	# un moment, sur le personnage ou sur le bâtiment d'où il vient (la cloche de l'horloge)
	var ou: Vector2 = h.global_position
	if e.has("pres_de"):
		var o := _objet_proche(ou, e["pres_de"], float(e.get("portee_px", 400)))
		if o == null:
			return
		ou = o.global_position
	moment(str(e["moment"]), ou, ("femme" if Apparence.est_femme(Etat.membre(h.membre_id)) else "homme") if e.get("par_genre", false) else "")


# ------------------------------------------------------------------ gestes et pas
## Ce que va toucher le prochain geste de n : semer, moissonner ou travailler au four ont leur son à eux, même quand
## l'animation est commune (data/sons.json « gestes_sur » ; bâtiments : ambiances de règle « travail »).
func annoncer(n: Node2D, def: Dictionary, abattue := false) -> void:
	_sur[n.get_instance_id()] = ["depouille"] if abattue else [str(def.get("id", "")), str(def.get("action", ""))]


func _ouvrage(ids: Array) -> String:
	for a in donnees.get("ambiances", []):
		if a.get("regle", "") == "travail" and not a.has("produits") and ids[0] in a["objets"]:
			return ids[0]
	return ""


## Un personnage commence un geste (animation anim) : son au début, puis à intervalles tant
## qu'il est occupé (data/sons.json « gestes »).
## premier, intervalle : instants des coups d'un geste d'outil (sinon le son part tout de suite et suit
## data/sons.json).
## outil : celui qu'il tient ; l'arc a son propre son (« par_outil »).
func geste(n: Node2D, anim: String, premier := -1.0, intervalle := 0.0, outil := "") -> void:
	var g: Dictionary = donnees.get("gestes", {}).get(anim, {})
	var sur: Array = _sur.get(n.get_instance_id(), [])
	_sur.erase(n.get_instance_id())
	if not sur.is_empty():
		var ouvrage := _ouvrage(sur)
		if ouvrage != "":                    # le bâtiment s'entend travailler, en boucle fondue
			_ouvrages[n.get_instance_id()] = [n, ouvrage]
			_clore_geste(n.get_instance_id())
			return
		for cle in sur:
			if donnees.get("gestes_sur", {}).has(cle):
				g = donnees["gestes_sur"][cle]
				break
	_clore_geste(n.get_instance_id())
	if g.is_empty():
		return
	var son := str(g.get("par_outil", {}).get(outil, g["son"]))
	if premier >= 0.0:
		_gestes[n.get_instance_id()] = {"noeud": n, "son": son, "intervalle": intervalle, "attente": premier}
		return
	var iv := float(g.get("intervalle_s", 0.0))
	var suivi := {"noeud": n, "son": son, "intervalle": iv, "attente": iv if iv > 0.0 else INF}
	_sonner_geste(suivi)
	_gestes[n.get_instance_id()] = suivi


## Un coup du geste g ; on garde le lecteur, pour l'éteindre en douceur si le geste s'arrête avant le son.
func _sonner_geste(g: Dictionary) -> void:
	g["joueur"] = jouer(g["son"], g["noeud"].global_position)
	g["flux"] = g["joueur"].stream if g["joueur"] != null else null


func _clore_geste(k: int) -> void:
	if _gestes.has(k):
		_eteindre(_gestes[k].get("joueur"), _gestes[k].get("flux"))
		_gestes.erase(k)


## Un personnage a avancé de distance px : un pas (ou un coup de pagaie) de temps en temps,
## selon le sol sous lui. Quand l'animation de marche déclare ses appuis (data/sons.json,
## pas.appuis, image où le pied se pose) et qu'on donne l'image affichée, le son tombe sur le
## pied posé ; sinon, un pas tous les distance_px.
func pas(n: Node2D, distance: float, mode := "marche", image := -1) -> void:
	var p: Dictionary = donnees.get("pas", {})
	if p.is_empty() or distance <= 0.0:
		return
	var k := n.get_instance_id()
	var base := mode.get_slice("_", 0)
	var appuis: Dictionary = p.get("appuis", {})
	var poses: Variant = appuis.get(mode, appuis.get(base, null))
	if mode != "ramer" and image >= 0 and poses is Array:
		var avant: Array = _images.get(k, ["", -1])
		_images[k] = [mode, image]
		if avant[0] != mode or int(avant[1]) == image or not _image_franchie(poses, int(avant[1]), image):
			return
	else:
		var fait: float = _pas.get(k, 0.0) + distance
		var cle: String = {"course": "course_distance_px", "ramer": "ramer_distance_px"}.get(base, "distance_px")
		var seuil := float(p.get(cle, 13))
		if fait < seuil:
			_pas[k] = fait
			return
		_pas[k] = fmod(fait, seuil)
	var id := str(p.get("ramer", "")) if mode == "ramer" else _son_du_sol(n.global_position)
	jouer(id, n.global_position, 2.0 if base == "course" else 0.0)


## Vrai si l'animation est passée sur une image d'appui entre avant (exclue) et maintenant
## (comprise), en comptant le retour au début de la boucle.
static func _image_franchie(poses: Array, avant: int, maintenant: int) -> bool:
	for a in poses:
		var i := int(a)
		if (maintenant > avant and i > avant and i <= maintenant) \
				or (maintenant < avant and (i > avant or i <= maintenant)):
			return true
	return false


func _son_du_sol(pos: Vector2) -> String:
	var p: Dictionary = donnees.get("pas", {})
	var carte := _carte()
	if carte == null:
		return str(p.get("defaut", ""))
	if carte.has_method("sur_pont") and carte.sur_pont(pos):
		return str(p.get("pont", p.get("defaut", "")))
	if carte.has_method("eau_a") and carte.eau_a(pos) != 0:
		return str(p.get("eau", p.get("defaut", "")))
	if carte.has_method("neige_d_hiver") and carte.au_grand_air(pos) and carte.neige_d_hiver(pos):
		return str(p.get("neige", p.get("defaut", "")))
	var b: String = carte.biome_a(pos) if carte.has_method("biome_a") else ""
	var climat: String = carte.biome_climat_a(pos) if carte.has_method("biome_climat_a") else b
	if p.get("biomes", {}).has(climat):      # les neiges éternelles d'un sommet
		b = climat
	return str(p.get("biomes", {}).get(b, p.get("defaut", "")))


func _suivre_gestes(delta: float) -> void:
	for k in _gestes.keys():
		var g: Dictionary = _gestes[k]
		var n = g["noeud"]
		if not is_instance_valid(n) or not n.occupe():
			_clore_geste(k)
			continue
		g["attente"] -= delta
		if g["attente"] <= 0.0:
			g["attente"] += g["intervalle"]
			_sonner_geste(g)


# ------------------------------------------------------------------ ambiance
func _process(delta: float) -> void:
	var en_jeu := partie != null and is_instance_valid(partie) and Etat.en_cours and _heros() != null
	# écran de création et cinématique : la partie d'avant se tait derrière
	if en_jeu and partie.get("creation") != null:
		en_jeu = false
	if en_jeu and not get_tree().paused:
		_suivre_gestes(delta)
	_sondage -= delta
	if _sondage <= 0.0:
		_sondage = 0.4
		_mesurer(en_jeu)
	var fondu := float(donnees.get("fondu_s", 1.5))
	for id in _ambiances:
		var a: Dictionary = _ambiances[id]
		var voulu: float = _mesures.get(id, 0.0)
		# le jour, la nuit, la pluie changent lentement (« fondu_s » de l'ambiance) ; entrer quelque part, plus vite
		var s := float(a["def"].get("fondu_s", fondu)) if en_jeu and not _exclus.has(id) else fondu
		a["niveau"] = move_toward(a["niveau"], voulu, delta / maxf(0.1, s))
		var j: AudioStreamPlayer = a["joueur"]
		if a["niveau"] > 0.005:
			j.volume_db = float(a["def"].get("volume_db", 0.0)) + linear_to_db(a["niveau"])
			if not j.playing and j.stream:
				# sur navigateur, une boucle reprend au point de départ donné à play() : partir
				# d'ailleurs que du début la réduirait à sa dernière seconde, rejouée sans fin
				j.play(0.0 if _web else _rng.randf() * j.stream.get_length())
		elif j.playing:
			j.stop()
	if en_jeu and not get_tree().paused:
		_cris(delta)
		_musique_de_fond(delta)
	# la musique s'efface un instant derrière un gros bruit, puis revient doucement
	_baisse = maxf(0.0, _baisse - delta)
	var voulu_db := float(donnees.get("mixage", {}).get("musique_baisse_db", -6.0)) if _baisse > 0.0 else 0.0
	_baisse_db = move_toward(_baisse_db, voulu_db, delta * (12.0 if voulu_db < _baisse_db else 3.0))
	if _musique.playing:
		_musique.volume_db = float(donnees.get("musique", {}).get("volume_db", -6)) + _baisse_db


## Niveau voulu de chaque boucle d'ambiance, selon le lieu, l'heure et le temps qu'il fait.
func _mesurer(en_jeu: bool) -> void:
	_mesures.clear()
	_exclus.clear()
	if not en_jeu:
		return
	var h := _heros()
	var pos: Vector2 = h.global_position
	var carte := _carte()
	var biome: String = carte.biome_a(pos) if carte and carte.has_method("biome_a") else ""
	var climat: String = carte.biome_climat_a(pos) if carte and carte.has_method("biome_climat_a") else biome
	var m: Dictionary = Etat.meteo(climat) if Etat.has_method("meteo") else {}
	var meteo_id: String = m.get("id", "")
	var force := float(m.get("force", 0.0))
	for k in _ouvrages.keys():
		if not is_instance_valid(_ouvrages[k][0]) or not _ouvrages[k][0].occupe():
			_ouvrages.erase(k)
	var saison := str(Etat.saison().get("id", ""))
	for a in donnees.get("ambiances", []):
		var v := 0.0
		if biome in a.get("sauf_biomes", []):
			_exclus[a["id"]] = true
		if biome in a.get("sauf_biomes", []) or meteo_id in a.get("sauf_meteo", []) \
				or (a.has("meteo") and not meteo_id in a["meteo"]):
			_mesures[a["id"]] = 0.0
			continue
		match str(a.get("regle", "")):
			"vent":
				var vent: Dictionary = m.get("vent", {})
				v = float(a.get("minimum", 0.2)) + float(a.get("gain", 1.0)) * force \
					* (float(vent.get("force", 0.0)) + 0.5 * float(vent.get("rafales", 0.0)))
			"precipitation":
				if m.get("precipitation", {}).get("type", "") == a.get("type", ""):
					v = force
			"objet":
				v = _proximite_objet(pos, a.get("objets", []), float(a.get("portee_px", 140)))
				if a["id"] == "feu" and _carte() != null and _carte().get("cite") != null:      # une maison de la cité brûle
					v = maxf(v, _carte().cite.perils.rumeur_du_feu(pos, float(a.get("portee_px", 140)) * 1.5))
				if a.has("nuit") and Etat.est_nuit() != bool(a["nuit"]):      # l'atelier ferme le soir
					v = 0.0
			"eau":
				v = _proximite_eau(pos, a.get("eaux", []), float(a.get("portee_px", 120)))
			"scene":
				v = _scene(str(a.get("scene", "")), float(a.get("portee_px", 200)))
			"travail":
				v = _travail(pos, a)
			"biome":
				v = 1.0 if biome in a["biomes"] and (not a.has("nuit") or Etat.est_nuit() == bool(a["nuit"])) else 0.0
			"jour":
				v = 0.0 if Etat.est_nuit() else 1.0
			"nuit":
				v = 1.0 if Etat.est_nuit() else 0.0
		_mesures[a["id"]] = clampf(v, 0.0, 1.0) * float(a.get("par_saison", {}).get(saison, 1.0))


## Un de ces bâtiments travaille : dans sa fenêtre ouverte, ou sous les mains d'un villageois plus ou moins loin.
## « produits » : seulement quand il en sort une de ces choses (la soupe ne grésille pas comme la viande).
func _travail(pos: Vector2, a: Dictionary) -> float:
	var ids: Array = a["objets"]
	var portee := float(a.get("portee_px", 160))
	if not au_travail.is_empty() and au_travail[0] in ids:
		return 1.0 if not a.has("produits") or au_travail.slice(1).any(func(p): return p in a["produits"]) else 0.0
	var v := 0.0
	if a.has("produits"):
		return v
	for k in _ouvrages:
		if _ouvrages[k][1] in ids:
			v = maxf(v, 1.0 - pos.distance_to(_ouvrages[k][0].global_position) / portee)
	return v


## Des gens ou des choses autour de p : chacun compte selon sa distance, « plein » d'entre eux font le son entier.
static func _foule(liste: Array, p: Vector2, portee: float, plein := 1.0) -> float:
	var v := 0.0
	for n in liste:
		if is_instance_valid(n) and n.visible:
			v += maxf(0.0, 1.0 - p.distance_to(n.global_position) / portee)
	return minf(1.0, v / plein)


static func _le_plus_proche(liste: Array, p: Vector2, portee: float) -> float:
	return liste.reduce(func(v, n): return maxf(v, _foule([n], p, portee)), 0.0)


## Ce qui se passe dans la cité, vu d'où l'on regarde : la crue, l'eau contre les murs, la mêlée, une troupe en marche.
func _scene(quoi: String, portee: float) -> float:
	var cite = _carte().get("cite") if _carte() != null else null
	if cite == null or not cite.existe() or not _carte().au_grand_air(_heros().global_position):
		return 0.0
	var ici := _camera_centre()
	match quoi:
		"crue":
			return cite.perils.crue.grondement(ici, portee)
		"remous":
			return cite.perils.crue.remous(ici, portee)
		"rue":
			return 0.0 if Etat.est_nuit() else _foule(cite.passants(), ici, portee, 6.0)
		"enfants":
			return 0.0 if Etat.est_nuit() else _foule(cite.passants().filter(func(p): return p.enfant), ici, portee, 2.0)
		"toux":
			return _foule(cite.passants(), ici, portee, 3.0) if cite.perils.actif().get("id", "") == "maladie" else 0.0
		"chantier":
			return 0.0 if Etat.est_nuit() else cite.chantier_proche(ici, portee)
		"navire":
			return _foule(cite.marine.flotte.en_route(), ici, portee)
		"vapeur":                                                # sa machine, tant que les roues tournent
			return _foule(cite.marine.flotte.en_route().filter(func(n): return n.a_vapeur()), ici, portee)
		"train":                                                 # le bruit monte avec l'allure
			return cite.voies.en_marche().reduce(func(v, t): return maxf(v, sqrt(t[0]) * _le_plus_proche(t[1], ici, portee)), 0.0)
		"moteur":                                                # camions, bus et locomotives diesel
			var diesels: Array = cite.voies.en_marche(false).filter(func(t): return t[2].has("brule"))
			return maxf(_foule(cite.routier.en_marche(), ici, portee), diesels.reduce(func(v, t): return maxf(v, sqrt(t[0]) * _le_plus_proche(t[1], ici, portee)), 0.0))
		"attelage":
			return _foule(cite.diplomatie.caravanes.convois.attelages(true), ici, portee)
		"sabots":
			return _foule(cite.diplomatie.caravanes.convois.attelages(false), ici, portee)
		"bataille":
			return cite.diplomatie.troupe.rumeur(ici, portee)
		"marche":
			return maxf(cite.diplomatie.troupe.pas_de_troupe(ici, portee), cite.diplomatie.caravanes.convois.pas_de_troupe(ici, portee))
	return 0.0


func _objet_proche(pos: Vector2, ids: Array, portee: float) -> Node2D:
	var res: Node2D = null
	var carte := _carte()
	if carte == null or not carte.has_method("objet_id_proche"):
		return null
	for id in ids:
		var o = carte.objet_id_proche(str(id), pos, portee)
		if o and is_instance_valid(o) and (res == null or pos.distance_to(o.global_position) < pos.distance_to(res.global_position)):
			res = o
	return res


func _proximite_objet(pos: Vector2, ids: Array, portee: float) -> float:
	var carte := _carte()
	if carte == null or not carte.has_method("objet_id_proche"):
		return 0.0
	var meilleure := portee
	for id in ids:
		var o = carte.objet_id_proche(str(id), pos, portee)
		if o and is_instance_valid(o) and not _a_l_arret(o):
			meilleure = minf(meilleure, pos.distance_to(o.global_position))
	return 1.0 - meilleure / portee


## Une machine arrêtée (sans charbon, sans courant) se tait : c'est le camp qui le sait.
func _a_l_arret(o: Node) -> bool:
	var camp = _carte().get("camp") if _carte() != null else null
	return camp != null and camp.has_method("arrete") and bool(camp.arrete(o))


## Distance à l'eau d'un des types voulus (codes de carte.eau_a), sondée sur quelques anneaux.
func _proximite_eau(pos: Vector2, codes: Array, portee: float) -> float:
	var carte := _carte()
	if carte == null or not carte.has_method("eau_a"):
		return 0.0
	if int(carte.eau_a(pos)) in codes:
		return 1.0
	for r in [0.2, 0.4, 0.6, 0.8, 1.0]:
		for k in 12:
			var q: Vector2 = pos + Vector2.from_angle(TAU * k / 12.0) * portee * r
			if int(carte.eau_a(q)) in codes:
				return 1.0 - r + 0.2
	return 0.0


# ------------------------------------------------------------------ cris et tonnerre
func _cris(delta: float) -> void:
	var c: Dictionary = donnees.get("cris", {})
	var h := _heros()
	var pos: Vector2 = h.global_position
	var carte := _carte()
	# tonnerre pendant l'orage
	var t: Dictionary = c.get("tonnerre", {})
	var m: Dictionary = Etat.meteo() if Etat.has_method("meteo") else {}
	if not t.is_empty() and m.get("id", "") in t.get("meteo", []) and float(m.get("force", 0.0)) > 0.5:
		_prochain_tonnerre -= delta
		if _prochain_tonnerre <= 0.0:
			_prochain_tonnerre = _tirer(t.get("intervalle_s", [10, 25]))
			jouer(str(t.get("son", "")))
	_prochain_cri -= delta
	if _prochain_cri > 0.0:
		return
	_prochain_cri = _tirer(c.get("intervalle_s", [15, 40]))
	# dans la cité, ce qu'on entend de temps en temps d'un passant (la toux d'une ville malade)
	for r in c.get("scenes", []):
		if _rng.randf() < float(r.get("chance", 0.5)) * _scene(str(r["scene"]), float(r.get("portee_px", 200))):
			jouer(str(r["son"]), pos + Vector2.from_angle(_rng.randf() * TAU) * _tirer(r.get("distance_px", [60, 160])))
			return
	# une bête proche qui sait crier
	var especes: Dictionary = c.get("especes", {})
	var candidats := []
	if carte and carte.has_method("_tous"):
		var portee := float(donnees.get("portee_px", 360))
		for o in carte._tous():
			if is_instance_valid(o) and "def" in o and especes.has(o.def.get("id", "")) \
					and pos.distance_to(o.global_position) < portee:
				candidats.append(o)
	if not candidats.is_empty() and _rng.randf() < 0.7:
		var o: Node2D = candidats[_rng.randi() % candidats.size()]
		jouer(str(especes[o.def["id"]]), o.global_position)
		return
	# sinon un cri lointain qui ne se montre pas : hibou ou loup la nuit, oiseau le jour
	var biome: String = carte.biome_a(pos) if carte and carte.has_method("biome_a") else ""
	var r: Dictionary = c.get("nuit" if Etat.est_nuit() else "jour", {})
	if r.is_empty() or biome in r.get("sauf_biomes", []) or _rng.randf() > float(r.get("chance", 0.5)):
		return
	var sons: Array = r.get("sons", [])
	if sons.is_empty():
		return
	var q := pos + Vector2.from_angle(_rng.randf() * TAU) * _tirer(r.get("distance_px", [100, 250]))
	jouer(str(sons[_rng.randi() % sons.size()]), q)


# ------------------------------------------------------------------ musique
func _musique_de_fond(delta: float) -> void:
	if _musique.playing:
		return
	_prochaine_musique -= delta
	if _prochaine_musique > 0.0:
		return
	var m: Dictionary = donnees.get("musique", {})
	var moment := "jour"
	if Etat.est_nuit():
		moment = "nuit"
	elif Etat.heure() < float(m.get("aube_jusqua", 0.12)):
		moment = "aube"
	var pieces: Array = m.get("pieces", {}).get(moment, [])
	if pieces.is_empty():
		pieces = m.get("pieces", {}).get("jour", [])
	if pieces.is_empty():
		return
	var flux := _charger(str(pieces[_rng.randi() % pieces.size()]))
	if flux == null:
		return
	_musique.stream = flux
	_musique.volume_db = float(m.get("volume_db", -8))
	_musique.play()
	_prochaine_musique = _tirer(m.get("silence_s", [80, 180]))


# ------------------------------------------------------------------ utilitaires
func _heros() -> Node2D:
	if partie == null or not is_instance_valid(partie):
		return null
	var h = partie.get("humain")
	return h if is_instance_valid(h) and h is Node2D else null


func _carte() -> Node:
	if partie == null or not is_instance_valid(partie):
		return null
	var c = partie.get("monde")
	return c if is_instance_valid(c) and c is Node else null


func _camera_centre() -> Vector2:
	var cam := get_viewport().get_camera_2d()
	if cam:
		return cam.get_screen_center_position()
	var h := _heros()
	return h.global_position if h else Vector2.ZERO
