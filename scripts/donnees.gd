extends Node
## Charge tout le contenu de jeu depuis data/ (JSON). Aucun contenu n'est écrit dans le code :
## ajouter un fichier JSON dans un dossier de catégorie suffit à ajouter du contenu.

const RACINE := "res://data/"
## Résolution d'art : les PNG de assets/ sont dessinés ECHELLE_ART fois plus fins que les unités du
## monde. texture() les rend à leur taille logique (un segment = 480 unités) ; la caméra zoomée x2
## et l'interface agrandie x2 font tomber chaque texel sur un pixel de l'écran 960x540.
const ECHELLE_ART := 2
## Tables de nombres, sans un mot à traduire.
const SANS_TEXTE := ["emprises.json", "symboles.json", "pont_pieces.json", "marine_planches.json", "marine_naufrages.json", "trains_planches.json", "montures.json", "coiffes.json", "sons.json", "mises_a_jour.json"]
var _textures: Dictionary = {}

var palette: Dictionary = {}          # nom -> Color
var palette_brute: Dictionary = {}
var objets: Dictionary = {}           # id -> définition
var personnage: Dictionary = {}
var recettes: Array = []
var ressources: Dictionary = {}
var technologies: Array = []          # ordre de déclaration
var technologies_par_id: Dictionary = {}
var branches: Dictionary = {}
var ages: Array = []                   # âges du jeu, dans l'ordre (onglets de l'arbre)          # branches de l'arbre des savoirs (data/technologies/branches.json)
var vue_arbre: Dictionary = {}         # crans de zoom de l'arbre des savoirs (branches.json « vue »)
var mots_debloque: Dictionary = {}     # mots de « ce que ce savoir débloque » (branches.json « debloque »)
var points_savoir: Dictionary = {}     # règles des points de savoir (branches.json « points_savoir »)
var epoques: Dictionary = {}           # époques de l'arbre (branches.json « epoques ») : on ne brûle pas les étapes
var segments: Array = []
var segments_par_id: Dictionary = {}
var fonds: Dictionary = {}            # ciel, couches, brume
var biomes: Dictionary = {}
var generation: Dictionary = {}
var peuplement: Array = []
var cadrage: Array = []
var traces: Dictionary = {}
var besoins: Array = []
var affichage_tribu: Dictionary = {}   # réservoirs de la tribu installée (data/besoins.json)
var population: Dictionary = {}
var cinematique: Dictionary = {}       # cinématique d'ouverture (data/cinematique.json)
var cinematique_voix: Dictionary = {}  # durée de chaque phrase du conteur
var apparence: Dictionary = {}         # personnalisation du personnage (data/apparence.json)
var controles: Dictionary = {}
var controles_defaut: Dictionary = {}
var vue3d: Dictionary = {}             # la vue en 3D (data/vue3d.json)
var figurants: Dictionary = {}         # les gens de la cinématique filmés en 3D (outils/lisse/figurants.gd)
var vue3d_allures: Dictionary = {}     # mètres par boucle de marche ou de course (outils/modeles3d/faune.py)
var vue3d_empreintes: Dictionary = {}  # contour au sol de chaque modèle (outils/modeles3d/empreintes.py)
var camera: Dictionary = {}            # suivi de la caméra (data/controles.json)
var toucher: Dictionary = {}   # réglages du pointeur (double appui pour courir)
var joystick: Dictionary = {}  # manette virtuelle des écrans tactiles (carte vue de dessus)
var barre: Dictionary = {}        # icônes du haut à droite : zone de toucher (pc, tactile)
var doigt: Dictionary = {}        # taille minimale de ce qui se touche au doigt
var bouton_agir: Dictionary = {}  # taille du bouton d'action, agrandi sur écran tactile
var molette: Dictionary = {}       # molette : choix de la case de la barre d'inventaire
var ramassage_continu: Dictionary = {}  # action maintenue : enchaîner les gestes autour de soi
var noms_commandes: Dictionary = {}
const FICHIER_CONTROLES := "user://controles.json"
const FICHIER_CONTROLES_3D := "user://controles_3d.json"
var climat: Dictionary = {}
var effets_du_ciel: Dictionary = {}    # ce que disent saison, temps et ressenti au survol (data/besoins.json)
var ambiance: Dictionary = {}
var tutoriel: Dictionary = {}       # data/tutoriel.json : guide du début de partie (scripts/guide.gd)
var astuces: Dictionary = {}        # data/astuces.json : rubriques et astuces à découvrir
var mises_a_jour: Array = []        # data/mises_a_jour.json : notes de l'onglet « Mises à jour », la plus récente d'abord
var meteo: Dictionary = {}          # data/meteo.json
var saisons: Dictionary = {}        # data/saisons.json       # cycle du jour, lucioles (data/ambiance/)         # effets de la chaleur et du froid sur les besoins
var repousse: Dictionary = {}       # data/repousse.json : ce qui disparaît une fois ramassé et revient ailleurs
var chasse: Dictionary = {}         # data/chasse.json : tailles de gibier, armes et chasseurs qu'il faut
var minage: Dictionary = {}         # data/minage.json : outils, minerais, procédés du minage
var inventaire: Dictionary = {}     # data/inventaire.json : sac à dos, emplacements d'outils, ouverture
var outils_en_main: Dictionary = {} # data/outils_en_main.json : outil dessiné dans la main pendant les gestes
var champs: Dictionary = {}         # data/champs.json : terre bêchée, cultures, pousse, rendement
var chantiers: Dictionary = {}      # data/chantiers.json : pièces de chaque bâtiment, dans l'ordre du montage
var coiffes: Dictionary = {}        # data/coiffes.json : chapeaux portés et place de la tête dans chaque image
var tenues_epoque: Dictionary = {}  # data/tenues_epoque.json : une tenue par époque
var commerce: Dictionary = {}       # data/commerce.json : prix au poids et offres des marchands
var camp: Dictionary = {}           # data/camp.json : campement (tâches, logement, réserves)
var reglages: Dictionary = {}       # data/reglages.json : panneau Réglages et options (curseurs de volume)
var monde_vivant: Dictionary = {}   # data/monde_vivant.json : tribus, villages et routes qui grandissent avec le joueur
var regne: Dictionary = {}          # data/regne.json : gouverner la cité (titres, héritiers, décrets, expéditions)
var campagne: Dictionary = {}       # data/campagne.json : éclaireurs, marches, sièges, termes de paix
var espionnage: Dictionary = {}     # data/espionnage.json : espions chez les voisins, espions chez nous, guet
var bataille: Dictionary = {}       # data/bataille.json : corps, ordres, formations, moral de l'armée
var ames: Dictionary = {}           # data/ames.json : caractères, humeurs, sujets et souvenirs des gens
var paroles: Dictionary = {}        # data/paroles.json : ce qu'ils se disent
var territoires: Dictionary = {}    # data/territoires.json : les terres entre les cités, leurs bornes et leurs gardes
var combat: Dictionary = {}         # data/combat.json : la bataille en temps réel sur la carte
var armee: Dictionary = {}          # data/armee.json : les soldats et ce qu'ils portent
var diplomatie: Dictionary = {}     # data/diplomatie.json : voisins, traités, soldats et guerre
var marine: Dictionary = {}         # data/marine.json : port, navires, pêche et canons
var marine_naufrages: Dictionary = {} # data/marine_naufrages.json : leurs façons de couler (outils/assets_naufrages.py)
var trains: Dictionary = {}          # data/trains_planches.json : voitures, voie et vapeur, découpées (outils/assets_train.py)
var marine_planches: Dictionary = {} # data/marine_planches.json : les caps de chaque navire, découpés (outils/assets_marine.py)
var montures: Dictionary = {}       # data/montures.json : où s'assoit un cavalier, image par image
var caravanes: Dictionary = {}      # data/caravanes.json : caravanes de commerce et de guerre sur les routes
var transports: Dictionary = {}      # data/transports.json : locomotives, wagons, camions et bus, ce qu'ils portent
var vapeur: Dictionary = {}         # data/vapeur.json : machines à vapeur et arbres de transmission
var courant: Dictionary = {}        # data/courant.json : l'électricité de la cité
var suivi: Dictionary = {}          # data/suivi.json : statistiques des parties d'essai (scripts/suivi.gd)
var espace: Dictionary = {}         # data/espace.json : missions, colonies et victoire
var perils: Dictionary = {}         # data/perils.json : dangers de la cité (crues, incendies, maladies, hivers durs)
var elevage: Dictionary = {}        # data/elevage.json : apprivoiser et élever des bêtes
var clotures: Dictionary = {}       # data/clotures.json : palissade et clôtures (raccords, porte, tour, bêtes qui volent)
var livre: Dictionary = {}          # data/livre.json : chapitres du livre (recettes, ressources, bâtiments)
var creatif: Dictionary = {}        # data/creatif.json : mode créatif (catalogue, réglages du monde, textes)
var cite: Dictionary = {}           # data/cite.json : la cité (habitants, métiers, quartiers, vue d'en haut)
var carte: Dictionary = {}          # data/carte/generation.json : carte vue de dessus (terrains, biomes, peuplement)
var emprises: Dictionary = {}       # data/carte/emprises.json : boîte visible et base de chaque dessin du décor
var pont_pieces: Dictionary = {}    # data/carte/pont_pieces.json : pièces d'un mètre de pont, par sens (scripts/pont.gd)
var plans_interieurs: Dictionary = {}   # data/carte/plans_interieurs.json : les grands bâtiments, étage par étage (3D)
var interieurs: Dictionary = {}     # data/carte/interieurs.json : l'intérieur des habitations (pièces, lumière, meubles)
var gisements: Dictionary = {}      # data/gisements.json : minerais sous la terre, fosses et galeries de mine
var grottes: Dictionary = {}        # data/carte/grottes.json : intérieur des grottes (galeries, trouvailles, obscurité)
var atlas: Dictionary = {}          # data/carte/atlas.json : carte du monde qui se dévoile (couleurs, lieux, zoom)
var symboles_carte: Dictionary = {} # data/carte/symboles.json : petits dessins semés sur la carte (outils/carte_symboles.py)
var effets: Dictionary = {}        # data/effets.json : effets visuels des actions (particules)
var sommeil: Dictionary = {}       # data/sommeil.json : comment on dort (lits, couvertures, souffle)
var flammes: Dictionary = {}       # data/flammes.json : flammes animées de ce qui brûle, arbre en feu
var conservation: Dictionary = {}   # data/conservation.json : combien de temps se garde chaque aliment
var alimentation: Dictionary = {}   # data/alimentation.json : familles d'aliments, repas variés
var ensemble: Dictionary = {}       # data/ensemble.json : jouer à plusieurs (liaison, couleurs, messages)
var pistes: Dictionary = {}         # data/pistes.json : quoi chercher et où (lieux, verbes, compléments)
var erreurs: Array = []


func _ready() -> void:
	charger()
	for e in erreurs:
		push_error(e)


func charger() -> void:
	erreurs.clear()
	Langue.preparer()
	palette_brute = _lire(RACINE + "palettes/prehistoire.json")
	palette.clear()
	for nom in palette_brute.get("couleurs", {}):
		palette[nom] = Color.html("#" + palette_brute["couleurs"][nom])
	# palettes des âges suivants : chacune hérite de la précédente et ajoute sa famille propre
	# (bronze, tissus teints…) ; les noms ne se recouvrent pas
	for p in _lire_dossier("palettes"):
		if p.get("age", "") == "prehistoire":
			continue
		for nom in p.get("couleurs", {}):
			palette[nom] = Color.html("#" + p["couleurs"][nom])
			palette_brute["couleurs"][nom] = p["couleurs"][nom]

	objets.clear()
	for d in _lire_dossier("objets"):
		for o in d.get("objets", []):
			objets[o["id"]] = o
		if d.has("personnage"):
			personnage = d["personnage"]
	commerce = _lire(RACINE + "commerce.json")
	_garnir_etals()
	_resoudre_heritages()

	recettes.clear()
	for d in _lire_dossier("recettes"):
		recettes.append_array(d.get("recettes", []))

	ressources.clear()
	for d in _lire_dossier("ressources"):
		ressources.merge(d.get("ressources", {}))

	technologies.clear()
	technologies_par_id.clear()
	branches.clear()
	ages.clear()
	epoques.clear()
	points_savoir.clear()
	for d in _lire_dossier("technologies"):
		branches.merge(d.get("branches", {}))
		if d.has("vue"):
			vue_arbre = d["vue"]
		if d.has("debloque"):
			mots_debloque = d["debloque"]
		points_savoir.merge(d.get("points_savoir", {}))
		epoques.merge(d.get("epoques", {}))
		ages.append_array(d.get("ages", []))
		for t in d.get("technologies", []):
			technologies.append(t)
			technologies_par_id[t["id"]] = t

	segments.clear()
	segments_par_id.clear()
	for d in _lire_dossier("fonds"):
		for s in d.get("segments", []):
			segments.append(s)
			segments_par_id[s["id"]] = s
		for cle in ["ciel", "nuages", "couches", "brume_jointure_px", "lisiere"]:
			if d.has(cle):
				fonds[cle] = d[cle]

	biomes = _lire(RACINE + "biomes/prehistoire.json")
	generation = _lire(RACINE + "monde/generation.json")
	peuplement.clear()
	cadrage.clear()
	for d in _lire_dossier("peuplement"):
		peuplement.append_array(d.get("regles", []))
		cadrage.append_array(d.get("cadrage", []))
	_resoudre_categories()
	traces.clear()
	for d in _lire_dossier("traces"):
		traces.merge(d.get("traces", {}))
	var b := _lire(RACINE + "besoins.json")
	besoins = b.get("besoins", [])
	climat = b.get("climat", {})
	effets_du_ciel = b.get("effets_du_ciel", {})
	affichage_tribu = b.get("affichage_tribu", {})
	population = _lire(RACINE + "population.json")
	apparence = _lire(RACINE + "apparence.json")
	vue3d = _lire(RACINE + "vue3d.json")
	figurants = _lire(RACINE + "vue3d_figurants.json")
	vue3d_allures = _lire(RACINE + "vue3d_allures.json")
	vue3d_empreintes = _lire(RACINE + "vue3d_empreintes.json")
	tenues_epoque = _lire(RACINE + "tenues_epoque.json")
	coiffes = _lire(RACINE + "coiffes.json")
	cinematique = _lire(RACINE + "cinematique.json")
	cinematique_voix = _lire(RACINE + "cinematique_voix.json")
	ambiance = _lire(RACINE + "ambiance/prehistoire.json")
	saisons = _lire(RACINE + "saisons.json")
	meteo = _lire(RACINE + "meteo.json")
	astuces = _lire(RACINE + "astuces.json")
	tutoriel = _lire(RACINE + "tutoriel.json")
	mises_a_jour = _lire(RACINE + "mises_a_jour.json").get("mises_a_jour", []).filter(func(m): return Langue.connu(str(m["notes"][0]["texte"])))
	for m in mises_a_jour:            # « note » est une notice partout ailleurs : ici, c'est ce que lit le joueur
		m.date = Langue.t(m.date)
		for x in m["notes"]:
			x.texte = Langue.t(x.texte)
	minage = _lire(RACINE + "minage.json")
	chasse = _lire(RACINE + "chasse.json")
	repousse = _lire(RACINE + "repousse.json")
	inventaire = _lire(RACINE + "inventaire.json")
	outils_en_main = _lire(RACINE + "outils_en_main.json")
	carte = _lire(RACINE + "carte/generation.json")
	atlas = _lire(RACINE + "carte/atlas.json")
	symboles_carte = _lire(RACINE + "carte/symboles.json")
	emprises = _lire(RACINE + "carte/emprises.json").get("objets", {})
	grottes = _lire(RACINE + "carte/grottes.json")
	gisements = _lire(RACINE + "gisements.json")
	pont_pieces = _lire(RACINE + "carte/pont_pieces.json")
	interieurs = _lire(RACINE + "carte/interieurs.json")
	plans_interieurs = _lire(RACINE + "carte/plans_interieurs.json")
	monde_vivant = _lire(RACINE + "monde_vivant.json")
	camp = _lire(RACINE + "camp.json")
	cite = _lire(RACINE + "cite.json")
	regne = _lire(RACINE + "regne.json")
	perils = _lire(RACINE + "perils.json")
	champs = _lire(RACINE + "champs.json")
	courant = _lire(RACINE + "courant.json")
	transports = _lire(RACINE + "transports.json")
	vapeur = _lire(RACINE + "vapeur.json")
	espace = _lire(RACINE + "espace.json")
	suivi = _lire(RACINE + "suivi.json")
	diplomatie = _lire(RACINE + "diplomatie.json")
	marine = _lire(RACINE + "marine.json")
	marine_planches = _lire(RACINE + "marine_planches.json")
	trains = _lire(RACINE + "trains_planches.json")
	marine_naufrages = _lire(RACINE + "marine_naufrages.json")
	armee = _lire(RACINE + "armee.json")
	bataille = _lire(RACINE + "bataille.json")
	combat = _lire(RACINE + "combat.json")
	campagne = _lire(RACINE + "campagne.json")
	ames = _lire(RACINE + "ames.json")
	paroles = _lire(RACINE + "paroles.json")
	territoires = _lire(RACINE + "territoires.json")
	espionnage = _lire(RACINE + "espionnage.json")
	caravanes = _lire(RACINE + "caravanes.json")
	montures = _lire(RACINE + "montures.json")
	elevage = _lire(RACINE + "elevage.json")
	clotures = _lire(RACINE + "clotures.json")
	chantiers = _lire(RACINE + "chantiers.json").get("batiments", {})
	reglages = _lire(RACINE + "reglages.json")
	conservation = _lire(RACINE + "conservation.json")
	alimentation = _lire(RACINE + "alimentation.json")
	livre = _lire(RACINE + "livre.json")
	creatif = _lire(RACINE + "creatif.json")
	effets = _lire(RACINE + "effets.json")
	sommeil = _lire(RACINE + "sommeil.json")
	flammes = _lire(RACINE + "flammes.json")
	pistes = _lire(RACINE + "pistes.json")
	for l in pistes.get("lieux", {}):        # des mots seuls, en minuscules, qui se lisent
		pistes.lieux[l] = Langue.t(pistes.lieux[l])
	ensemble = _lire(RACINE + "ensemble.json")
	var c := _lire(RACINE + "controles.json")
	camera = c.get("camera", {})
	toucher = c.get("toucher", {})
	joystick = c.get("joystick", {})
	doigt = c.get("doigt", {})
	bouton_agir = c.get("bouton_agir", {})
	barre = c.get("barre", {})
	ramassage_continu = c.get("ramassage_continu", {})
	molette = c.get("molette", {})
	noms_commandes = c.get("noms", {})
	_lire_touches(c)


## Les touches de cette version : la 3D a les siennes (« touches_3d »), et garde à part celles que le joueur y choisit.
func _lire_touches(c: Dictionary = {}) -> void:
	if c.is_empty():
		c = _lire(RACINE + "controles.json")
	controles_defaut = c.get("touches", {})
	if lisse:
		for a in c["touches_3d"]:
			if a != "note":
				controles_defaut[a] = c["touches_3d"][a]
	else:
		for a in ["sauter", "yeux", "camera_libre"]:
			if InputMap.has_action(a):
				InputMap.erase_action(a)
	if Langue.code != "fr":      # Z, Q, S, D ici, W, A, S, D ailleurs : la touche à annoncer passe en tête
		var ailleurs: Dictionary = c["clavier_qwerty"]["touches"]
		for a in ailleurs:
			controles_defaut[a].erase(ailleurs[a])
			controles_defaut[a].push_front(ailleurs[a])
	controles = controles_defaut.duplicate(true)
	_lire_controles_joueur()
	_installer_controles()


## Définition d'un besoin (data/besoins.json) par son id, {} s'il n'existe pas.
func besoin(id: String) -> Dictionary:
	for b in besoins:
		if b["id"] == id:
			return b
	return {}


## Bibliothèque : une règle de peuplement peut demander une catégorie (« categorie »: "rocher")
## au lieu d'un objet. Elle est remplacée ici par toutes les variantes de cette catégorie qui
## conviennent à au moins un biome de la règle, le poids étant partagé entre elles.
## Objets déclarés « comme » un autre (data/objets/monde_vivant.json : la hutte d'une tribu voisine
## est une hutte du camp sans ses tâches) : la déclaration de base est copiée, puis complétée par la
## déclaration propre ; « sans » retire des clés, « prendre » copie une clé d'un autre objet (les
## échanges des marchands), « feuilles » remplace un morceau du chemin des feuilles du sprite (autre
## vêtement), « sans_animations » retire des animations que la nouvelle feuille n'a pas. Un objet ne peut hériter que d'un objet qui n'hérite pas lui-même.
func _resoudre_heritages() -> void:
	for id in objets.keys():
		var o: Dictionary = objets[id]
		if not o.has("comme"):
			continue
		if not objets.has(o["comme"]) or objets[o["comme"]].has("comme"):
			erreurs.append("objet %s : « comme » %s introuvable" % [id, o["comme"]])
			continue
		var d: Dictionary = objets[o["comme"]].duplicate(true)
		for k in o:
			if not (k in ["comme", "sans", "prendre", "feuilles", "sans_animations"]):
				d[k] = o[k].duplicate(true) if (o[k] is Dictionary or o[k] is Array) else o[k]
		for k in o.get("sans", []):
			d.erase(k)
		for k in o.get("prendre", {}):
			var src: String = o["prendre"][k]
			if objets.has(src) and objets[src].has(k):
				d[k] = objets[src][k].duplicate(true)
		if o.has("feuilles") and d.has("sprite"):
			var texte := JSON.stringify(d["sprite"])
			for r in o["feuilles"]:
				texte = texte.replace(str(r[0]), str(r[1]))
			d["sprite"] = JSON.parse_string(texte)
		for a in o.get("sans_animations", []):
			if d.has("sprite"):
				d["sprite"].get("animations", {}).erase(a)
		d["id"] = id
		d["herite_de"] = o["comme"]
		objets[id] = d


## Les marchands (« camp.etal ») reçoivent les offres de leur étal (data/commerce.json).
func _garnir_etals() -> void:
	for id in objets:
		var c = objets[id].get("camp")
		if not (c is Dictionary) or not c.has("etal"):
			continue
		if not commerce.get("etals", {}).has(c["etal"]):
			erreurs.append("objet %s : étal %s introuvable" % [id, c["etal"]])
			continue
		c["transformations"] = commerce["etals"][c["etal"]].duplicate(true)


## Poids d'un métal précieux ou d'un lingot, tel qu'un marchand l'annonce (« 10 g », « 1,5 kg ») ;
## "" pour ce qui se compte à la pièce.
func texte_pese(id: String, n: int) -> String:
	if not (id in commerce.get("peses", [])):
		return ""
	var kg: float = n * float(inventaire.get("portage", {}).get("poids", {}).get(id, 0.0))
	if kg < 1.0:
		return "%d g" % roundi(kg * 1000.0)
	return Langue.t("%s kg") % Langue.virgule(str(snappedf(kg, 0.1)).trim_suffix(".0"))


func _resoudre_categories() -> void:
	for r in peuplement + cadrage:
		var liste := []
		for e in r.get("objets", []):
			if not e.has("categorie"):
				liste.append(e)
				continue
			var variantes := []
			for id in objets:
				var o: Dictionary = objets[id]
				if o.get("categorie", "") != e["categorie"]:
					continue
				var ok: bool = not o.has("biomes")
				# « biomes_variantes » : biomes dont on prend les variantes (sinon ceux de la règle),
				# pour qu'une transition vers la savane ne pioche que des plantes de savane
				for b in r.get("biomes_variantes", r.get("biomes", [])):
					if b in o.get("biomes", []):
						ok = true
				if ok:
					variantes.append(id)
			if variantes.is_empty():
				erreurs.append("peuplement : aucune variante « %s » pour %s" % [e["categorie"], r.get("biomes", [])])
			variantes.sort()
			for id in variantes:
				liste.append({"id": id, "poids": float(e["poids"]) / variantes.size()})
		r["objets"] = liste


func couleur(nom: String) -> Color:
	return palette.get(nom, Color.MAGENTA)


## Famille d'une ressource (« baies », « cereales »…, data/ressources « famille »), ou "".
## Un coût ou une liste qui nomme une famille accepte chacun de ses membres.
func famille(id: String) -> String:
	return str(ressources.get(id, {}).get("famille", ""))


## Bâtiment ou feu dont la fenêtre fait cette recette (demande d'Axel, 23/12 : ce qui demande un bâtiment
## se fait dans son interface, pas à l'atelier), ou "" : elle se fait sur la peau de l'atelier.
func lieu_de_fabrication(r: Dictionary) -> String:
	var lieu := str(r.get("pres_de", ""))
	if lieu == "" or r.get("produit", {}).is_empty() or toucher.get("lieux", {}).get(lieu, {}).get("atelier", false):
		return ""
	return lieu


## « Touche un feu allumé » : où aller pour une recette qui se fait dans la fenêtre d'un bâtiment.
func ou_fabriquer(r: Dictionary) -> String:
	var lieu := lieu_de_fabrication(r)
	var l: Dictionary = toucher.get("lieux", {})
	var t := str(l.get(lieu, {}).get("fenetre", l.get("defaut", {}).get("fenetre", "%s")))
	return t % str(objets.get(lieu, {}).get("nom", lieu)) if "%s" in t else t


## Cet objet sert-il de ce lieu ? Lui-même, une équivalence déclarée (« tient_lieu_de ») ou sa catégorie :
## le grand feu de la tribu et le foyer d'une hutte cuisent comme un feu de camp.
func tient_lieu(def: Dictionary, lieu: String) -> bool:
	return lieu != "" and (str(def.get("id", "")) == lieu or lieu in def.get("tient_lieu_de", []) or str(def.get("categorie", "")) == lieu)


## Recettes qui se font dans la fenêtre de cet objet, savoir atteint ou non.
func recettes_du_lieu(def: Dictionary) -> Array:
	return recettes.filter(func(r): return tient_lieu(def, lieu_de_fabrication(r)))


## Une recette comme un savoir-faire de poste (« entree », « sortie »), pour la fenêtre du bâtiment et le livre.
func en_transformation(r: Dictionary) -> Dictionary:
	return {"recette": r["id"], "entree": r.get("cout", {}), "sortie": r["produit"], "requiert": r.get("requiert", {}),
		"duree": float(r.get("duree", 2.0))}


## Vrai si la ressource id est la ressource ou la famille nommée par cle.
func est_de(id: String, cle: String) -> bool:
	return id == cle or famille(id) == cle


func nom_ressource(id: String) -> String:
	return ressources.get(id, {}).get("nom", id)


## Icône d'une ressource (chemin d'asset), ou "" si elle n'en a pas.
func icone_ressource(id: String) -> String:
	return ressources.get(id, {}).get("icone", "")


## Dessin d'une ressource, le même que sur la peau de l'atelier (outils/dessins_objets.py), à la taille
## voulue : « dessin » (sa taille sur la peau), « dessin_sac » (une case du sac), « icone » (dans une
## ligne). Une ressource qui n'a pas de pièce sur la peau montre son icône.
func dessin_ressource(id: String, taille := "dessin_sac") -> Texture2D:
	var chemin: String = ressources.get(id, {}).get(taille, icone_ressource(id))
	return texture(chemin) if chemin != "" else null


func texte_cout(cout: Dictionary) -> String:
	var parties := []
	for id in cout:
		parties.append("%d %s" % [cout[id], nom_ressource(id)])
	return ", ".join(parties)


func lire_fiche(chemin: String) -> String:
	# la fiche dans la langue du joueur, sinon l'original
	var f := FileAccess.open(Langue.DOSSIER + Langue.code + "/" + chemin, FileAccess.READ) if Langue.code != "fr" else null
	if f == null:
		f = FileAccess.open(RACINE + chemin, FileAccess.READ)
	if f == null:
		return Langue.t("Fiche introuvable : ") + chemin
	return f.get_as_text()


## Sépare une fiche (sans son titre) en résumé (les lignes « > » du début) et détails (la suite).
func decouper_fiche(texte: String) -> Dictionary:
	var resume := PackedStringArray()
	var lignes := texte.strip_edges().split("\n")
	var i := 0
	while i < lignes.size() and lignes[i].begins_with(">"):
		resume.append(lignes[i].substr(1).strip_edges())
		i += 1
	return {"resume": " ".join(resume), "details": "\n".join(lignes.slice(i)).strip_edges()}


## Habillage de l'âge atteint : image d'interface de l'âge précédent -> image de cet âge
## (data/technologies/branches.json, « ages[].interface.textures »). Toute l'interface passe par
## texture(), si bien que panneaux, boutons, sac, atelier et livre changent ensemble d'âge en âge.
var habillage_textures: Dictionary = {}


## Prend l'habillage des âges atteints jusqu'à « age » (le plus récent l'emporte).
func appliquer_habillage(age: String) -> void:
	habillage_textures.clear()
	for a in ages:
		var tx: Dictionary = a.get("interface", {}).get("textures", {})
		for k in tx:
			habillage_textures[k] = tx[k]
		if a["id"] == age:
			for e in etapes_atteintes(a):
				var te: Dictionary = e.get("interface", {}).get("textures", {})
				for k in te:
					habillage_textures[k] = te[k]
			break


## Étapes d'un âge (« ages[].etapes » : un savoir, un habillage qui complète celui de l'âge) dont le
## savoir est maîtrisé, dans l'ordre : l'âge du fer habille l'Antiquité de fer et de garance.
## « interface_de » : l'étape prend l'habillage d'un autre âge (le Moyen Âge, avant l'imprimerie). En
## créatif tous les savoirs sont acquis et c'est l'époque choisie qui habille : on ne l'y suit pas.
func etapes_atteintes(age: Dictionary) -> Array:
	var res := []
	# Technologies est cherché à l'exécution : Donnees se charge aussi hors du jeu (tests de graines,
	# outils), où les autres chargements automatiques n'existent pas
	var arbre := Engine.get_main_loop() as SceneTree
	var tech: Node = arbre.root.get_node_or_null("Technologies") if arbre and arbre.root else null
	if tech == null:
		return res
	for e in age.get("etapes", []):
		if tech.etat(str(e.get("savoir", ""))) != tech.MAITRISEE:
			continue
		if e.has("interface_de"):
			if arbre.root.get_node("Etat").creatif:
				continue
			e = e.duplicate()
			for a in ages:
				if a["id"] == e["interface_de"]:
					e["interface"] = a.get("interface", {})
		res.append(e)
	return res


## Phrase à trous (%s, %d) remplie ; « de » et « que » s'élident devant une voyelle : « une caravane de %s »
## donne « une caravane d'Arune ».
func phrase(modele: String, valeurs = []) -> String:
	var liste: Array = valeurs if valeurs is Array else [valeurs]
	var trous := RegEx.create_from_string("%%|\\b([Dd]|[Qq]u)e %s|%[^a-zA-Z%]*[a-z]")
	var voyelle := RegEx.create_from_string("(?i)^[aeiouyàâäéèêëîïôöùûüœæ]")
	var res := ""
	var ici := 0
	var k := 0
	for t in trous.search_all(modele):
		res += modele.substr(ici, t.get_start() - ici)
		ici = t.get_end()
		var trou := t.get_string()
		if trou == "%%":
			res += "%"
			continue
		if k < liste.size() and t.get_string(1) != "" and voyelle.search(str(liste[k])) != null:
			trou = t.get_string(1) + "'%s"
		res += trou % [liste[k]] if k < liste.size() else trou
		k += 1
	return res + modele.substr(ici)


## Vrai sur téléphone ou tablette (ou PC à écran tactile) : manette et grand bouton d'action.
func appareil_tactile() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
		or OS.has_feature("web_android") or OS.has_feature("web_ios")


func texture(chemin: String) -> Texture2D:
	chemin = habillage_textures.get(chemin, chemin)
	if _textures.has(chemin):
		return _textures[chemin]
	var fine := _image_lisse(chemin) if lisse else null
	if fine:
		var tl := ImageTexture.create_from_image(_avec_mipmaps(fine))
		var par: int = int(figurants.get(chemin.get_file().get_basename(), {}).get("fin", FINESSE_LISSE)) if chemin.begins_with("figurants/") else FINESSE_LISSE
		tl.set_size_override(fine.get_size() / par)
		tl.resource_name = chemin
		_textures[chemin] = tl
		return tl
	var t = load("res://assets/" + chemin)
	if t == null:
		erreurs.append("Texture introuvable : " + chemin)
		return t
	var img: Image = t.get_image()
	if img.is_compressed():
		img.decompress()
	var it := ImageTexture.create_from_image(img)
	it.set_size_override(Vector2i(img.get_width() / ECHELLE_ART, img.get_height() / ECHELLE_ART))
	it.resource_name = chemin                    # la 3D y lit de quoi il s'agit (vehicules_3d.gd)
	_textures[chemin] = it
	return it


## Le dessin d'une chose de la carte à plat. En 3D la carte vit sans être dessinée : il n'en faut que les mesures,
## jamais les pixels (une feuille de personnage pèse 2,5 Mo sur la carte graphique). Ce qui doit quand même le montrer
## passe par a_montrer ; ce qui en lit les pixels, par image_de.
func texture_du_monde(chemin: String) -> Texture2D:
	if not lisse:
		return texture(chemin)
	chemin = habillage_textures.get(chemin, chemin)
	if _mesures.has(chemin):
		return _mesures[chemin]
	var t := _taille_importee(chemin)
	if t == Vector2i.ZERO or FileAccess.file_exists("res://assets/lisse/" + chemin.get_basename() + ".lisse"):
		_mesures[chemin] = texture(chemin)
		return _mesures[chemin]
	var p := PlaceholderTexture2D.new()
	p.size = Vector2(t / ECHELLE_ART)
	p.resource_name = chemin
	_mesures[chemin] = p
	return p


var _mesures: Dictionary = {}      # chemin -> le même dessin sans ses pixels


## Taille en pixels d'une image importée, lue dans l'en-tête de son fichier sans la décoder.
func _taille_importee(chemin: String) -> Vector2i:
	var c := ConfigFile.new()
	if c.load("res://assets/" + chemin + ".import") != OK:
		return Vector2i.ZERO
	var f := FileAccess.open(str(c.get_value("remap", "path", "")), FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "GST2":
		return Vector2i.ZERO
	f.get_32()
	var l := f.get_32()
	return Vector2i(l, f.get_32())


## Les pixels d'un dessin, même s'il n'est sur la carte à plat que par ses mesures.
func image_de(tex: Texture2D) -> Image:
	if not tex is PlaceholderTexture2D:
		return tex.get_image()
	var img: Image = load("res://assets/" + tex.resource_name).get_image()
	if img.is_compressed():
		img.decompress()
	return img


## Le même dessin, prêt à se voir.
func a_montrer(tex: Texture2D) -> Texture2D:
	if tex is PlaceholderTexture2D and tex.resource_name != "":
		return texture(tex.resource_name)
	if tex is AtlasTexture and tex.atlas is PlaceholderTexture2D:
		var at := AtlasTexture.new()
		at.atlas = texture(tex.atlas.resource_name)
		at.region = tex.region
		return at
	return tex


## Pour un cadre dont les bords se répètent (StyleBoxTexture en carreaux) : à la jointure de deux carreaux, la carte
## graphique prendrait la plus petite des images réduites, et un trait quadrillerait le cadre. Celle-ci n'en a pas.
func texture_pavee(chemin: String) -> Texture2D:
	var t := texture(chemin)
	if not lisse or t == null or not t is ImageTexture:
		return t
	var cle := "pave|" + t.resource_name
	if not _textures.has(cle):
		var img := t.get_image()
		if not img.has_mipmaps():
			return t
		img.clear_mipmaps()
		var p := ImageTexture.create_from_image(img)
		p.set_size_override(t.get_size())
		p.resource_name = t.resource_name
		_textures[cle] = p
	return _textures[cle]


## La version 3D ne montre aucun pixel : chaque dessin de l'interface y a sa version lisse
## (assets/lisse/, outils/lisse/), deux fois plus fine que l'art au pixel, qui le remplace partout.
var lisse := false
const FINESSE_LISSE := 4        # pixels d'une image lisse par unité


func passer_au_lisse(oui: bool) -> void:
	if lisse == oui:
		return
	lisse = oui
	_textures.clear()
	_mesures.clear()
	_feuilles_des_buissons(oui)
	_lire_touches()
	for a in astuces.get("astuces", []) if oui else []:
		a["texte"] = a.get("texte_3d", a["texte"])


## Plus de tas de feuilles dans la version 3D (Axel, 1/1 : « qu'on puisse ramasser les feuilles dans les
## buissons en même temps que les baies ») : data/vue3d.json « feuilles ». Le jeu à plat garde les siens.
var _tas := {}                  # tas retiré -> ce qui pousse à sa place près du départ

func _feuilles_des_buissons(oui: bool) -> void:
	var f: Dictionary = _lire(RACINE + "vue3d.json").get("feuilles", {})
	_tas.clear()
	for id in f.get("sans_tas", []) if oui else []:
		_tas[id] = true
	var gain: Dictionary = f.get("avec_la_recolte", {})
	for id in objets:
		var d: Dictionary = objets[id]
		if not gain.has(d.get("categorie", "")) or not d.has("ressource"):
			continue
		if oui:
			d["ressource"]["feuilles"] = int(gain[d["categorie"]])
		else:
			d["ressource"].erase("feuilles")
	Pistes.reinitialiser()


## Un tas de feuilles que cette version ne montre pas.
func sans_tas(id: String) -> bool:
	return _tas.has(id)


## Ce que la carte pose autour du départ à la place d'un tas retiré.
func a_la_place(id: String, rang: int) -> String:
	if not _tas.has(id):
		return id
	var l: Array = _lire(RACINE + "vue3d.json")["feuilles"]["au_depart"]
	return str(l[rang % l.size()])


func _image_lisse(chemin: String) -> Image:
	var f := "res://assets/lisse/" + chemin.get_basename() + ".lisse"
	if not FileAccess.file_exists(f):
		return null
	var img := Image.new()
	if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(f)) != OK:
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


func _avec_mipmaps(img: Image) -> Image:
	var m: Image = img.duplicate()
	m.generate_mipmaps()
	return m


## Les pixels d'une texture du jeu, prêts à être recopiés (RGBA, sans réductions).
func pixels(tex: Texture2D) -> Image:
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Combien de pixels d'une texture font une unité d'interface : 2 pour l'art au pixel, 4 pour une image lisse.
func finesse(tex: Texture2D) -> int:
	if not tex.has_meta("finesse"):              # relire l'image de la carte graphique coûte cher : une seule fois
		tex.set_meta("finesse", maxi(1, roundi(tex.get_image().get_width() / maxf(1.0, tex.get_size().x))))
	return tex.get_meta("finesse")


## Une texture faite d'une image composée à la main, à tant de pixels par unité.
func texture_composee(img: Image, fin: int) -> ImageTexture:
	var t := ImageTexture.create_from_image(_avec_mipmaps(img) if lisse else img)
	t.set_size_override(Vector2i(maxi(1, img.get_width() / fin), maxi(1, img.get_height() / fin)))
	return t


## Le modèle d'un objet photographié (assets/lisse/objets/), ou null hors de la version 3D.
func rendu(id: String) -> Image:
	if not lisse:
		return null
	if _photos.is_empty():
		_photos = JSON.parse_string(FileAccess.get_file_as_string("res://data/vue3d_photos.json"))
	return _image_lisse("objets/" + str(_photos.get(id, id)) + ".png")


var _photos: Dictionary = {}       # objet -> le modèle qui le montre (outils/lisse/rendus.gd)


## La même photo en texture, à la taille voulue (unités) ; null hors de la version 3D.
func photo(id: String, large: float, haut: float) -> ImageTexture:
	var img := rendu(id)
	if img == null:
		return null
	var k := minf(large * FINESSE_LISSE / img.get_width(), haut * FINESSE_LISSE / img.get_height())
	img.resize(maxi(4, roundi(img.get_width() * k)), maxi(4, roundi(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	return texture_composee(img, FINESSE_LISSE)


## Un dessin au pixel se montre net ; une image lisse se réduit et s'agrandit sans escalier.
func filtre() -> CanvasItem.TextureFilter:
	return CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if lisse else CanvasItem.TEXTURE_FILTER_NEAREST


## Rend la mémoire des images d'un dossier d'assets qui ne servent plus (les grands décors de la cinématique).
func oublier_textures(dossier: String) -> void:
	for chemin in _textures.keys():
		if chemin.begins_with(dossier):
			_textures.erase(chemin)


## Image d'un asset en résolution d'art (ECHELLE_ART pixels par unité du monde).
func image_art(chemin: String) -> Image:
	var img: Image = load("res://assets/" + chemin).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Niveaux de zoom de la caméra (data/controles.json, camera.zoom.niveaux), du plus éloigné au plus
## proche, en zoom de Camera2D (ECHELLE_ART = vue normale). Seuls ceux qui gardent des pixels d'art
## entiers à l'écran sont proposés (ou un demi-pixel pour le dézoom) : avec une zone de jeu en x1
## (portable 1536x864), le zoom 3 donnerait des pixels de 1,5 et il est sauté.
func zoom_niveaux() -> Array:
	var conf: Dictionary = camera.get("zoom", {})
	var niveaux: Array = conf.get("niveaux", [ECHELLE_ART])
	var f := 1.0
	var arbre := Engine.get_main_loop() as SceneTree
	if arbre and arbre.root.content_scale_size.y > 0:
		f = float(arbre.root.size.y) / float(arbre.root.content_scale_size.y)
	var res := []
	for z in niveaux:
		var px := float(z) * f / ECHELLE_ART     # pixels d'écran par pixel d'art
		if is_equal_approx(px, round(px)) or px < 1.0 or float(z) == float(ECHELLE_ART) \
				or absf(f - round(f)) > 0.01:
			res.append(float(z))
	res.sort()
	return res


func zoom_min() -> float:
	var n := zoom_niveaux()
	return n[0] if not n.is_empty() else float(ECHELLE_ART)


func _fichier_touches() -> String:
	return FICHIER_CONTROLES_3D if lisse else FICHIER_CONTROLES


## Les touches choisies par le joueur (écran Commandes) remplacent celles par défaut, action par action.
func _lire_controles_joueur() -> void:
	if not FileAccess.file_exists(_fichier_touches()):
		return
	var f := FileAccess.open(_fichier_touches(), FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	for action in d:
		if controles.has(action) and typeof(d[action]) == TYPE_ARRAY and not d[action].is_empty():
			controles[action] = d[action]


## Donne une touche principale à une action ; la touche est retirée des autres actions pour éviter les conflits.
func redefinir_touche(action: String, touche: String) -> void:
	for a in controles:
		var l: Array = controles[a].duplicate()
		l.erase(touche)
		controles[a] = l
	var liste: Array = controles[action].duplicate()
	liste.insert(0, touche)
	controles[action] = liste
	_installer_controles()
	_sauver_controles()


func reinitialiser_controles() -> void:
	controles = controles_defaut.duplicate(true)
	_installer_controles()
	if FileAccess.file_exists(_fichier_touches()):
		DirAccess.remove_absolute(_fichier_touches())


func _sauver_controles() -> void:
	var f := FileAccess.open(_fichier_touches(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(controles, "\t"))


## Nom lisible de la première touche d'une action (pour les infobulles).
func touche_de(action: String) -> String:
	var l: Array = controles.get(action, [])
	return _nom_touche(l[0]) if not l.is_empty() else "—"


func _nom_touche(t: String) -> String:
	# pas de flèches dessinées : la police du jeu n'a pas ces signes (carrés vides dans le navigateur)
	var fr := {"Space": Langue.t("Espace"), "Escape": Langue.t("Échap"), "Enter": Langue.t("Entrée"), "Left": Langue.t("Fl. gauche"), "Right": Langue.t("Fl. droite"),
		"Up": Langue.t("Fl. haut"), "Down": Langue.t("Fl. bas"), "Tab": "Tab", "Equal": "=", "Minus": "-", "Shift": Langue.t("Maj"),
		"Ctrl": "Ctrl", "Alt": "Alt", "Backspace": Langue.t("Retour arr."), "Delete": Langue.t("Suppr"), "Plus": "+",
		"KpAdd": Langue.t("+ (pavé)"), "KpSubtract": Langue.t("- (pavé)")}
	return fr.get(t, t)


func _installer_controles() -> void:
	for action in controles:
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action)
		for touche in controles[action]:
			var ev := InputEventKey.new()
			ev.keycode = OS.find_keycode_from_string(touche)
			InputMap.action_add_event(action, ev)


func _lire_dossier(categorie: String) -> Array:
	var res := []
	var dir := DirAccess.open(RACINE + categorie)
	if dir == null:
		erreurs.append("Dossier introuvable : " + categorie)
		return res
	var fichiers := Array(dir.get_files())
	fichiers.sort()
	for f in fichiers:
		if f.ends_with(".json"):
			res.append(_lire(RACINE + categorie + "/" + f))
	return res


func _lire(chemin: String) -> Dictionary:
	var f := FileAccess.open(chemin, FileAccess.READ)
	if f == null:
		erreurs.append("Fichier introuvable : " + chemin)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		erreurs.append("JSON invalide : " + chemin)
		return {}
	return d if Langue.code == "fr" or chemin.get_file() in SANS_TEXTE else Langue.traduire(d)
