extends CanvasLayer
## Interface : besoins, stock, boutons tactiles, messages, panneaux (savoirs, fabrication,
## fiche de savoir, menu, défaite). Pensée d'abord pour le toucher, le clavier en raccourci.
## Les textes de contenu viennent des données ; seule la mise en page est ici.

var partie: Node = null

var _racine: Control
var _besoins: Control
var _calendrier: Calendrier     # la date, à côté du cadran des saisons
var _bouton_sac: Button          # sac à dos : ouvre l'inventaire
var barre: BarreInventaire       # barre du bas : la case choisie est ce qu'on a en main
var _molette_ms := 0
var _total_sac := 0
var _butin: DerouleButin        # ce qu'on vient de ramasser, sous le sac, qui s'efface tout seul
var _sac_defile := 0             # où en est la liste du sac, quand il déborde
var _vitesse: Label
var _etiquette: PanelContainer   # petit nom discret de ce qui est sous la souris ou le doigt
var _etiquette_de = null         # ce qu'elle nomme (contrôle ou objet du monde)
var _etiquette_jusqu := 0.0      # au toucher : l'heure où elle s'efface
var _survol_monde: Node = null
var _bulle: Button              # bulle « Aide et astuces » : les messages y sont rangés
var _bulle_compte: Label
var _non_lus := 0               # astuces découvertes et pas encore lues
var _nouvelles: Dictionary = {}  # id d'astuce -> vrai tant qu'elle n'a pas été lue
var _rubrique := ""
var _boutons: HBoxContainer
var _panneau: PanelContainer = null
var _panneau_nom := ""
var _panneau_arg = null
## Croix rouge de fermeture, posée en haut à droite de la fenêtre ouverte (demande d'Axel, 20/12).
var _croix: TextureButton = null
const ScArbre := preload("res://scripts/arbre_savoirs.gd")
var _cible: Node = null
var _selection: Node = null
var _theme: Theme
var _maintien := false
var _doigts := {}          # doigts posés sur l'écran (index -> position), pour le pincement
var _pincement := false
var _pince_ecart := 0.0
var _pince_zoom := 0.0
var _geste := 1.0          # pincement du pavé tactile cumulé depuis le dernier cran de zoom
var _bouton_agir: Button
var _bouton_agir_tactile := false
var _bouton_saut: Button          # au doigt, en 3D : sauter
var _bouton_tri: Button           # au-dessus de la main : ce qu'elle ramasse (scripts/tri_ramassage.gd)
var _agir_tenu_s := 0.0   # depuis combien de temps la touche d'action (ou le bouton main) est tenue
var _bouton_carte: Button         # carte du monde qui se dévoile (vue de dessus, scripts/atlas.gd)
var _bouton_camp: Button          # bâtiments (vue de dessus), à côté de l'arbre des savoirs
var _anneau: Control = null       # cercle des tâches autour du villageois touché
var _anneau_de: Node2D = null
var _placement: HBoxContainer     # valider / annuler la pose d'un bâtiment, et pourquoi c'est refusé
var _placement_boutons: Dictionary = {}   # "confirmer", "annuler" -> bouton
var _placement_raison: Label
var _placement_prix: HBoxContainer    # pont : sa longueur et ce qu'il coûte, à mesure qu'on le déplace
var _placement_cle := ""
var _pointeur := Vector2.ZERO     # dernier endroit pointé, en pixels de l'écran
var _souris := false              # ce dernier geste venait d'une vraie souris (pas d'un doigt)
var _glisse_plan := false         # un doigt tient le plan fantôme
var _prise_plan := Vector2.ZERO   # écart entre ce doigt et le pied du plan
var _avis_camp: Button            # fenêtre Bâtiments : ce qui empêche de bâtir
var _question: TextureButton       # « ? » au-dessus du plan fantôme le plus proche du meneur
var _bulle_plan: PanelContainer    # ce qu'il manque au plan, en symboles (et démonter)
var _plan_vise: Node = null        # plan fantôme sous le « ? »
var _bulle_cle := ""
var creatif: FenetreCreatif        # catalogue et réglages du monde du mode créatif
var trace: Control                 # tracer une palissade (scripts/trace_enceinte.gd)
var outils: Control                # déplacer, annuler, déconstruire (scripts/outils_chantier.gd)
var _onglet_maj: Button           # icône « Réglages et options » (le rouleau des mises à jour est dedans)
var _bouton_arbre: Button
var _points_compte: Label         # points de savoir à dépenser, dans le coin du bouton de l'arbre
var _livre_point: Control       # pastille tant qu'une ressource débloquée n'a pas été vue au livre
var _onglet_maj_point: Control  # pastille tant que la dernière mise à jour n'a pas été lue
var _boutons_par_nom: Dictionary = {}   # icône -> bouton de la barre du haut (flèche du guide)
var guide: Guide                  # la Main des Anciens : objectifs du début de partie (scripts/guide.gd)
const FICHIER_MAJ_VUE := "user://mise_a_jour_lue"


const LIGNE_BESOIN := 12.0      # hauteur d'une ligne de jauge (unités d'interface)
const JAUGE := Vector2(46, 4)  # jauge de cuir : longueur, épaisseur


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_theme = _creer_theme()
	# L'interface garde sa taille d'avant (unités de 2 pixels d'écran) : la couche est agrandie
	# x2 et la racine couvre l'écran divisé par 2. Les icônes, dessinées 2x plus fines, y gagnent
	# leurs détails (Donnees.ECHELLE_ART).
	scale = Vector2(Donnees.ECHELLE_ART, Donnees.ECHELLE_ART)
	_racine = Control.new()
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.theme = _theme
	add_child(_racine)
	get_viewport().size_changed.connect(_ajuster_racine)
	_ajuster_racine()

	# les repères que le joueur a posés sur la carte du monde, sous tout le reste de l'interface
	var epingles := EpinglesEcran.new()
	epingles.hud = self
	_racine.add_child(epingles)

	_besoins = Control.new()
	_besoins.position = Vector2(6, 6)
	_besoins.custom_minimum_size = Vector2(70, 20)
	_besoins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_besoins.draw.connect(_dessiner_besoins)
	_racine.add_child(_besoins)
	_calendrier = Calendrier.new()
	_calendrier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_calendrier.visible = false
	_besoins.add_child(_calendrier)

	# le stock n'encombre plus l'écran : il est rangé dans le sac à dos (bouton en haut à droite)

	# Plus de nom ni d'âge écrits sur l'écran de jeu (demande d'Axel, 21/12) : ils sont rangés dans
	# la fenêtre « Tribu » (icône de la barre du haut), et le nom d'un personnage apparaît au survol.

	# Barre du haut, rangée (demande d'Axel, 21/12) : petites icônes sur un disque de cuir, sans
	# tuile. Tout s'ouvre d'un seul toucher, la tribu aussi (demande d'Axel, 28/12 : « il faut pas le
	# mettre dans les trois petits points ») : plus de tiroir. Le reste va dans les réglages.
	_boutons = HBoxContainer.new()
	_boutons.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_boutons.position = Vector2(-4, 3)
	_boutons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_boutons.add_theme_constant_override("separation", 1)
	_racine.add_child(_boutons)
	_butin = DerouleButin.new()
	_racine.add_child(_butin)
	_bouton_arbre = _ajouter_bouton("arbre", "arbre", func(): basculer("arbre"))
	# points de savoir à dépenser : petite étincelle et leur nombre dans le coin de l'arbre
	_points_compte = Label.new()
	_points_compte.position = Vector2(13, 9)
	_points_compte.add_theme_font_size_override("font_size", 10)
	_points_compte.add_theme_color_override("font_color", Donnees.couleur("sable_3"))
	_points_compte.add_theme_color_override("font_outline_color", Donnees.couleur("nuit_1"))
	_points_compte.add_theme_constant_override("outline_size", 3)
	_points_compte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bouton_arbre.add_child(_points_compte)
	_bouton_camp = _ajouter_bouton("camp", "camp", func(): basculer("camp"))
	_bouton_camp.visible = false
	_ajouter_bouton("fabriquer", "fabriquer", func(): basculer("fabriquer"))
	# le livre de recettes s'ouvre aussi directement, sans passer par l'atelier (demande d'Axel, 21/12)
	var b_livre := _ajouter_bouton("livre", "livre", func(): basculer("livre"))
	_livre_point = _pastille(Vector2.ZERO)
	_livre_point.visible = false
	b_livre.add_child(_livre_point)
	_bouton_sac = _ajouter_bouton("sac", "inventaire", func(): basculer("sac"))
	Etat.sac_plein.connect(_sur_sac_plein)
	Etat.refus.connect(_sur_refus)
	# la carte du monde qui se dévoile (vue de dessus seulement, scripts/atlas.gd ; touche K)
	_bouton_carte = _ajouter_bouton("carte", "carte", func(): basculer("carte"))
	_bouton_carte.visible = false
	_ajouter_bouton("tribu", "tribu", func(): basculer("tribu"))
	# la vitesse, la sauvegarde, les commandes, les mises à jour et le volume sont rangés derrière
	# l'icône « Réglages et options » (demande d'Axel : peu de boutons en haut à droite)
	_onglet_maj = _ajouter_bouton("reglages", "menu", func(): basculer("menu"))
	# la vitesse choisie (×2, ×3…) s'affiche en petit sur la roue des réglages, toujours visible
	_vitesse = Label.new()
	_vitesse.add_theme_font_size_override("font_size", 8)
	_vitesse.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	_vitesse.add_theme_color_override("font_outline_color", Donnees.couleur("nuit_1"))
	_vitesse.add_theme_constant_override("outline_size", 3)
	_vitesse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_onglet_maj.add_child(_vitesse)
	barre = BarreInventaire.new(self)
	barre.utiliser.connect(utiliser_main)
	barre.boire.connect(boire)
	_racine.add_child(barre)
	_taille_barre(Donnees.appareil_tactile())

	# petit nom discret au survol (souris) ou au premier toucher : boutons, ressources, objets
	_etiquette = PanelContainer.new()
	_etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_etiquette.visible = false
	_etiquette.z_index = 50
	var cartouche := StyleBoxTexture.new()
	cartouche.texture = Donnees.texture("ui/barre/etiquette.png")
	for cote in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		cartouche.set_texture_margin(cote, 4)
		cartouche.set_content_margin(cote, 3 if cote in [SIDE_LEFT, SIDE_RIGHT] else 0.5)
	_etiquette.add_theme_stylebox_override("panel", cartouche)
	var mot := Label.new()
	mot.add_theme_font_size_override("font_size", 7)
	mot.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	mot.add_theme_constant_override("line_spacing", -2)      # plusieurs lignes serrées (saison, temps)
	mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_etiquette.add_child(mot)

	# petite phrase posée sur la carte : « Rapproche-toi », « Ton sac est plein »…
	_phrase = Label.new()
	_phrase.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	_phrase.add_theme_color_override("font_outline_color", Donnees.couleur("nuit_1"))
	_phrase.add_theme_constant_override("outline_size", 3)
	_phrase.add_theme_constant_override("line_spacing", -2)
	_phrase.z_index = 60      # par-dessus les fenêtres
	_phrase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phrase.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phrase.visible = false

	# pose d'un bâtiment : valider et annuler, posés près du plan au doigt (voir _suivre_placement)
	_placement = HBoxContainer.new()
	_placement.add_theme_constant_override("separation", 6)
	_placement.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_placement.visible = false
	_racine.add_child(_placement)
	for nom in ["confirmer", "tourner", "annuler"]:
		var b := Button.new()
		b.icon = Donnees.texture("ui/creation/tourner.png" if nom == "tourner" else "ui/icone_%s.png" % nom)
		b.custom_minimum_size = Vector2(24, 24)
		b.focus_mode = Control.FOCUS_NONE
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if nom == "tourner":           # un cran au toucher, puis sans fin tant qu'on le garde appuyé (_suivre_placement)
			b.button_down.connect(func():
				partie.tourner_placement(1)
				_tourne_depuis = -0.3)
		else:
			b.pressed.connect(func(): partie.valider_placement() if nom == "confirmer" else partie.annuler_placement())
		_placement.add_child(b)
		_placement_boutons[nom] = b
	_placement_raison = Label.new()
	_placement_raison.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_placement_raison.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_placement_raison.add_theme_stylebox_override("normal", cartouche)
	_placement_raison.add_theme_font_size_override("font_size", 8)
	_placement_raison.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	_placement.add_child(_placement_raison)
	_placement_prix = HBoxContainer.new()
	_placement_prix.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_placement_prix.add_theme_constant_override("separation", 5)
	_placement.add_child(_placement_prix)

	# plans fantômes : un « ? » au-dessus du plan quand on s'en approche (demande d'Axel du 21/12)
	_question = TextureButton.new()
	_question.texture_normal = Donnees.texture(str(Donnees.camp.get("plan", {}).get("icone_question", "ui/plan_question.png")))
	_question.focus_mode = Control.FOCUS_NONE
	_question.visible = false
	_question.pressed.connect(_basculer_bulle_plan)
	_racine.add_child(_question)
	creatif = FenetreCreatif.new(self)
	outils = preload("res://scripts/outils_chantier.gd").new()
	_racine.add_child(outils)
	outils.configurer(self)
	trace = preload("res://scripts/trace_enceinte.gd").new()
	_racine.add_child(trace)
	trace.configurer(self)

	# grand bouton d'action, sous le pouce droit (encore plus grand sur écran tactile)
	_bouton_agir = Button.new()
	_bouton_agir.icon = Donnees.texture("ui/icone_agir.png")
	_bouton_agir.focus_mode = Control.FOCUS_NONE
	_bouton_agir.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bouton_agir.expand_icon = true
	_bouton_agir.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_taille_bouton_agir(Donnees.appareil_tactile())
	_infobulles["agir"] = _bouton_agir
	# agit dès l'appui (et non au relâché) : garder le doigt dessus enchaîne les gestes (_agir_maintenu)
	_bouton_agir.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_bouton_agir.pressed.connect(_agir)
	_racine.add_child(_bouton_agir)
	# en 3D, au doigt : sauter, à gauche de la main (Axel, 1er janvier)
	_bouton_saut = Button.new()
	_bouton_saut.icon = Donnees.texture("ui/icone_sauter.png")
	_bouton_saut.focus_mode = Control.FOCUS_NONE
	_bouton_saut.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bouton_saut.expand_icon = true
	_bouton_saut.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_bouton_saut.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_bouton_saut.tooltip_text = Langue.t("Sauter")
	_bouton_saut.visible = false
	_bouton_saut.pressed.connect(func(): _sauter(); rebondir(_bouton_saut))
	_racine.add_child(_bouton_saut)
	# par ses yeux, au doigt : l'outil qu'on tient, au-dessus de la main ; c'est le clic gauche du téléphone (2 janvier)
	_bouton_outil = Button.new()
	_bouton_outil.focus_mode = Control.FOCUS_NONE
	_bouton_outil.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bouton_outil.expand_icon = true
	_bouton_outil.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_bouton_outil.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_bouton_outil.visible = false
	_bouton_outil.button_down.connect(_presser_outil)
	_bouton_outil.button_up.connect(func(): trace.lever_la_main())
	_racine.add_child(_bouton_outil)
	# juste au-dessus : tout ramasser, ou seulement ce qu'on choisit (demande d'Axel, 23/12)
	_bouton_tri = _ajouter_bouton("tri", "tri", func(): basculer("tri"), _racine)
	_bouton_tri.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_bouton_tri.visible = false

	# Les messages ne s'affichent pas sur l'écran de jeu (immersion) : ils vont dans la bulle
	# « Aide et astuces », en bas à gauche, qui s'anime et compte les nouveaux.
	# même petit disque de cuir que la barre du haut (demande d'Axel, 21/12 : icônes discrètes)
	_bulle = Button.new()
	_bulle.flat = true
	for etat in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		_bulle.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	_bulle.set_meta("icone", "aide")
	_bulle.draw.connect(_dessiner_bouton_barre.bind(_bulle))
	_bulle.mouse_entered.connect(_bulle.queue_redraw)
	_bulle.mouse_exited.connect(_bulle.queue_redraw)
	_bulle.custom_minimum_size = Vector2(18, 18)
	_bulle.focus_mode = Control.FOCUS_NONE
	_infobulles["aide"] = _bulle
	_bulle.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_bulle.pressed.connect(func(): basculer("aide"))
	_racine.add_child(_bulle)
	_bulle_compte = Label.new()
	_bulle_compte.position = Vector2(14, -5)
	_bulle_compte.add_theme_font_size_override("font_size", 8)
	_bulle_compte.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	_bulle_compte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bulle.add_child(_bulle_compte)
	_taille_barre(_barre_tactile)     # la bulle prend la même taille que les icônes du haut

	# pastille sur l'icône des réglages tant qu'une nouvelle mise à jour n'a pas été lue
	_onglet_maj_point = _pastille(Vector2(_cote_barre() - 4, 1))
	_onglet_maj.add_child(_onglet_maj_point)
	var lueur := _onglet_maj_point.create_tween().set_loops()
	lueur.tween_property(_onglet_maj_point, "modulate:a", 0.3, 0.8)
	lueur.tween_property(_onglet_maj_point, "modulate:a", 1.0, 0.8)
	_maj_onglet_maj()


	Etat.astuce_debloquee.connect(_sur_astuce)
	Etat.alerte.connect(_sur_alerte)
	Etat.recette_decouverte.connect(_sur_recette)
	# le livre des ressources gagne ses pages au fil des savoirs, des recettes et des trouvailles
	Technologies.progression_changee.connect(_sur_deblocage)
	Etat.recette_decouverte.connect(func(_id): _sur_deblocage())
	Etat.inventaire_change.connect(_maj_livre_neuf)
	Etat.inventaire_change.connect(_maj_stock)
	Etat.inventaire_change.connect(_maj_tri)
	Etat.equipement_change.connect(_maj_stock)
	Etat.inventaire_change.connect(barre.maj)
	Etat.equipement_change.connect(barre.maj)
	Etat.besoins_change.connect(_besoins.queue_redraw)
	Technologies.progression_changee.connect(_rafraichir_panneau)
	Technologies.progression_changee.connect(_maj_age)
	Technologies.technologie_maitrisee.connect(_sur_maitrise)
	Technologies.technologie_eclairee.connect(func(_id): _clignoter_bouton(0))
	Technologies.points_gagnes.connect(_sur_points)
	Technologies.progression_changee.connect(_maj_points)
	_maj_points()
	# chaque savoir entrevu, commencé ou maîtrisé dit quoi chercher et où (bulle d'aide)
	Technologies.technologie_eclairee.connect(_sur_piste)
	Technologies.technologie_commencee.connect(_sur_piste)
	Technologies.technologie_maitrisee.connect(_sur_piste)

	# le guide du début de partie : carte d'objectif en haut au centre et flèche d'ocre
	guide = Guide.new()
	guide.hud = self
	_racine.add_child(guide)
	vue_cite = preload("res://scripts/vue_cite.gd").new()
	_racine.add_child(vue_cite)
	vue_cite.configurer(self)
	commandement = preload("res://scripts/commandement.gd").new()
	_racine.add_child(commandement)
	commandement.configurer(self)
	var alerte_peril := preload("res://scripts/alerte_peril.gd").new()
	_racine.add_child(alerte_peril)
	alerte_peril.configurer(self)
	_racine.add_child(Bulles.new(self))
	_racine.add_child(_phrase)
	_racine.add_child(_etiquette)     # par-dessus tout


## Taille du bouton d'action (data/controles.json, « bouton_agir ») ; « tactile » : la version
## agrandie pour le pouce, sur téléphone ou dès qu'un doigt touche l'écran.
func _taille_bouton_agir(tactile: bool) -> void:
	var conf: Dictionary = Donnees.bouton_agir
	if tactile:
		conf = conf.get("tactile", conf)
	var cote := float(conf.get("taille", 34))
	var marge := float(conf.get("marge", 8))
	_bouton_agir_tactile = tactile
	_bouton_agir.add_theme_constant_override("icon_max_width", int(conf.get("icone", 16)))
	_bouton_agir.custom_minimum_size = Vector2(cote, cote)
	# décalages depuis le coin bas droit (ancres), quelle que soit la taille de l'écran
	_bouton_agir.offset_left = -cote - marge
	_bouton_agir.offset_top = -cote - marge
	_bouton_agir.offset_right = -marge
	_bouton_agir.offset_bottom = -marge
	_placer_barre()


## Le bouton d'action montre la main, ou le vivre qu'il ferait manger ; agrandi d'un nombre entier.
func _icone_bouton_agir(id: String) -> void:
	var t := Donnees.texture(Donnees.icone_ressource(id) if id != "" else "ui/icone_agir.png")
	if t == null or _bouton_agir.icon == t:
		return
	var conf: Dictionary = Donnees.bouton_agir
	if _bouton_agir_tactile:
		conf = conf.get("tactile", conf)
	_bouton_agir.icon = t
	_bouton_agir.add_theme_constant_override("icon_max_width", int(t.get_width() * conf.get("icone", 16) / 16.0))


func _ajuster_racine() -> void:
	_racine.position = Vector2.ZERO
	_racine.size = _taille_ecran()
	_placer_barre()
	# une fenêtre ouverte se remet en page à la nouvelle taille de l'écran
	if _panneau and is_instance_valid(_panneau):
		_remplir(_panneau_arg)


var _bouton_outil: Button = null
var _clic_tenu := false              # bouton gauche enfoncé, la souris menant le regard


func _presser_outil() -> void:
	rebondir(_bouton_outil)
	if trace.actif:
		trace.poser_la_main()
	elif Etat.est_outil(Etat.en_main()):
		_visee().appuyer("outil")
	else:
		utiliser_main()


## Il montre ce qu'on tient, et ne paraît que si on peut s'en servir ainsi.
func _suivre_bouton_outil(yeux: bool) -> void:
	var id := Etat.en_main()
	var sert: bool = trace.actif or not Etat._gestes(id).is_empty() or Etat.est_aliment(id)
	_bouton_outil.visible = yeux and _bouton_agir_tactile and _panneau == null and partie.placement.is_empty() and (sert or _bouton_outil.is_pressed())
	if not _bouton_outil.visible:
		return
	var t := Donnees.texture("ui/icone_agir.png" if trace.actif else Donnees.icone_ressource(id))
	if _bouton_outil.icon != t:
		_bouton_outil.icon = t


## La barre d'inventaire tient entre la bulle d'aide et le bouton d'action.
func _placer_barre() -> void:
	if barre == null or _bulle == null or _bouton_agir == null:
		return
	var ecran := _taille_ecran()
	_bouton_saut.visible = _bouton_agir_tactile and Donnees.lisse and not _vue_haute()
	var s := roundf((_bouton_agir.offset_right - _bouton_agir.offset_left) * 0.8)
	_bouton_saut.add_theme_constant_override("icon_max_width", _bouton_agir.get_theme_constant("icon_max_width"))
	_bouton_saut.offset_right = _bouton_agir.offset_left - 4
	_bouton_saut.offset_left = _bouton_saut.offset_right - s
	_bouton_saut.offset_bottom = _bouton_agir.offset_bottom
	_bouton_saut.offset_top = _bouton_saut.offset_bottom - s
	_bouton_outil.add_theme_constant_override("icon_max_width", _bouton_agir.get_theme_constant("icon_max_width"))
	_bouton_outil.offset_right = _bouton_agir.offset_right
	_bouton_outil.offset_left = _bouton_outil.offset_right - s
	_bouton_outil.offset_bottom = _bouton_agir.offset_top - 5
	_bouton_outil.offset_top = _bouton_outil.offset_bottom - s
	barre.placer(ecran, _bulle.offset_right + 3, ecran.x + (_bouton_saut if _bouton_saut.visible else _bouton_agir).offset_left - 3)
	var c := _cote_barre()
	_bouton_tri.offset_right = roundf((_bouton_agir.offset_left + _bouton_agir.offset_right + c) / 2)
	_bouton_tri.offset_left = _bouton_tri.offset_right - c
	_bouton_tri.offset_bottom = _bouton_agir.offset_top - 5
	_bouton_tri.offset_top = _bouton_tri.offset_bottom - c


## Taille de l'écran en unités d'interface.
func _taille_ecran() -> Vector2:
	return get_viewport().get_visible_rect().size / float(Donnees.ECHELLE_ART)


func initialiser() -> void:
	fermer_panneau()
	pieces_atelier.clear()        # la peau de l'atelier d'une partie à l'autre : vide
	_a_preparer = {}
	_alertes.clear()
	_chutes.clear()
	_butin.vider()
	_maj_stock()
	_maj_tri()
	_maj_vitesse()
	_maj_infobulles()
	_maj_bulle()


# ------------------------------------------------------------------ thème
func _creer_theme() -> Theme:
	var t := Theme.new()
	# police pixel sans ligatures (la ligature « fi » de la police n'a pas de glyphe net)
	var police := FontVariation.new()
	police.base_font = ThemeDB.fallback_font
	var ts := TextServerManager.get_primary_interface()
	police.opentype_features = {ts.name_to_tag("liga"): 0, ts.name_to_tag("clig"): 0}
	ThemeDB.fallback_font = police
	t.default_font = police
	t.default_font_size = 10
	t.set_color("font_color", "Button", Donnees.couleur("ciel_4"))
	t.set_color("font_disabled_color", "Button", Donnees.couleur("pierre_1"))
	t.set_color("font_hover_color", "Button", Donnees.couleur("ciel_4"))
	t.set_color("font_color", "Label", Donnees.couleur("ciel_4"))
	t.set_color("font_shadow_color", "Label", Donnees.couleur("nuit_1"))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	# sans ce zéro, l'ombre a aussi un contour, et chaque lettre coûte deux tracés à la carte graphique (la phrase du
	# guide en demandait 330 à chaque image, elle seule autant que tout le décor)
	t.set_constant("shadow_outline_size", "Label", 0)
	t.set_color("default_color", "RichTextLabel", Donnees.couleur("ciel_4"))
	_habiller_theme(t)
	return t


var _habillage_applique: Dictionary = {}


## Habille fenêtres, boutons et infobulles au style de l'âge (data/technologies/branches.json,
## « ages[].interface » : fenetre_*). Rappelé à chaque ouverture de fenêtre : quand un nouvel âge
## s'ouvre, toute l'interface change d'habit d'un coup.
func _habiller_theme(t: Theme, h := _habillage()) -> void:
	if h == _habillage_applique or not h.has("fenetre_panneau"):
		return
	_habillage_applique = h
	# marge en pixels fins de la texture (deux par unité d'interface). Les marges d'un StyleBoxTexture se
	# comptent en unités : données en pixels, les deux coins mangeaient toute l'image, il ne restait rien
	# à répéter entre eux et la carte graphique y tirait des rayures (photo d'Axel du 23/12).
	var m: float = float(h.get("fenetre_marge", 24))
	var fen := _cuir(h["fenetre_panneau"], m / 2.0 + 2.0)
	_regler_coins(fen, h, m)
	t.set_stylebox("panel", "PanelContainer", fen)
	for etat in ["normal", "hover", "pressed", "disabled", "focus"]:
		var b := _cuir(h["fenetre_bouton_presse"] if etat == "pressed" else h["fenetre_bouton"], 3)
		b.set_texture_margin_all(4)       # 8 pixels fins ; la couture est à 4 du bord
		b.set_content_margin(SIDE_LEFT, 5)
		b.set_content_margin(SIDE_RIGHT, 5)
		b.modulate_color = {"hover": Color(1.12, 1.1, 1.04), "disabled": Color(0.75, 0.72, 0.7)}.get(etat, Color.WHITE)
		t.set_stylebox(etat, "Button", b)
	if h.has("fenetre_bulle"):
		var bu := _cuir(h["fenetre_bulle"], 4)
		t.set_stylebox("panel", "TooltipPanel", bu)
		t.set_color("font_color", "TooltipLabel", Donnees.couleur("ciel_4"))
	t.set_color("font_shadow_color", "Label", Donnees.couleur(h.get("ombre_texte", "brun_1")))
	# barres de défilement : une rainure discrète, une lanière de cuir
	var rainure := StyleBoxFlat.new()
	rainure.bg_color = Donnees.couleur(h.get("trait_ombre", "terre_2"))
	rainure.bg_color.a = 0.35
	rainure.set_corner_radius_all(2)
	rainure.set_content_margin_all(1)
	var lan := StyleBoxFlat.new()
	lan.bg_color = Donnees.couleur(h.get("trait", "roux_4"))
	lan.set_corner_radius_all(2)
	lan.set_content_margin_all(2)
	var lan_vive := lan.duplicate()
	lan_vive.bg_color = Donnees.couleur(h.get("ligature", "sable_1"))
	for barre in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", barre, rainure)
		t.set_stylebox("grabber", barre, lan)
		t.set_stylebox("grabber_highlight", barre, lan_vive)
		t.set_stylebox("grabber_pressed", barre, lan_vive)


## Coins du cadre d'une fenêtre (« fenetre_coin », sinon la marge) et fronton posé au milieu du haut.
func _regler_coins(s: StyleBoxTexture, h: Dictionary, marge: float) -> void:
	var coin := float(h.get("fenetre_coin", marge))
	s.set_texture_margin_all(coin / Donnees.ECHELLE_ART)
	s.set_meta("marge_px", int(coin))
	if h.has("fenetre_couronne"):
		s.set_meta("couronne", h["fenetre_couronne"])


## Couleur d'encre d'une fenêtre : l'habillage de l'âge peut remplacer une teinte peu lisible
## sur son cuir (« encres » : ancien nom -> nouveau).
func _encre(nom: String) -> Color:
	return Donnees.couleur(_habillage().get("encres", {}).get(nom, nom))


# ------------------------------------------------------------------ passage d'âge
var _age_habille := ""


## L'âge atteint a changé (maîtrise du savoir d'entrée, ou partie chargée) : toute l'interface
## prend son habillage. Sans célébration : c'est _sur_maitrise qui fête le passage en jeu.
func _maj_age() -> void:
	var age := Technologies.age_courant()
	var cle := age
	for a in Donnees.ages:
		if a["id"] == age:
			for e in Donnees.etapes_atteintes(a):
				cle += ":" + str(e.get("savoir", ""))
	if cle == _age_habille:
		return
	_age_habille = cle
	Donnees.appliquer_habillage(age)
	_habillage_applique = {}
	_habiller_theme(_theme)
	if _panneau and _panneau_nom != "":
		var nom := _panneau_nom
		var arg = _panneau_arg
		_ouvrir(nom, arg)


## Points de savoir gagnés : l'étincelle s'élève au-dessus du personnage, l'arbre clignote.
func _sur_points(_n: int, _raison: String) -> void:
	_maj_points()
	if partie and partie.humain and is_instance_valid(partie.humain):
		icone_au_dessus(partie.humain, str(Technologies.conf().get("icone", "ui/point_savoir.png")))
	_clignoter_bouton(0)


func _maj_points() -> void:
	if _points_compte == null:
		return
	_points_compte.text = str(Technologies.points) if Technologies.points > 0 else ""
	_points_compte.visible = not Etat.creatif


## Un savoir d'entrée d'âge vient d'être maîtrisé : bandeau de célébration (ages[].celebration).
func _sur_maitrise(id: String) -> void:
	for a in Donnees.ages:
		if str(a.get("entree_id", "")) == id and a.has("celebration"):
			_maj_age()
			celebrer(a["celebration"])
			Etat.signaler("age_atteint")
			Etat.signaler("age_atteint_" + str(a["id"]))
			return
	# un grand tournant à l'intérieur d'un âge (l'âge du fer dans l'Antiquité) : « celebration » du savoir
	var t: Dictionary = Donnees.technologies_par_id.get(id, {})
	if t.has("celebration"):
		_maj_age()
		celebrer(t["celebration"])


var _bandeau_age: PanelContainer


func celebrer(c: Dictionary) -> void:
	if _bandeau_age and is_instance_valid(_bandeau_age):
		_bandeau_age.queue_free()
	Etat.dire(str(c.get("texte", "")))
	Sons.moment("celebration")
	_habiller_theme(_theme)
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var boite := VBoxContainer.new()
	boite.add_theme_constant_override("separation", 5)
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(boite)
	_image_annonce(boite, c)
	_titre_annonce(boite, str(c.get("titre", "")))
	var texte := Label.new()
	texte.text = str(c.get("texte", ""))
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texte.custom_minimum_size = Vector2(LARGEUR_ANNONCE, 0)
	boite.add_child(texte)
	_croix_annonce(p)
	_racine.add_child(p)
	p.reset_size()
	_cuire_panneau(p)
	_bandeau_age = p
	if not _alerte.is_empty():      # l'alerte qui se lisait se redira après le bandeau
		_couper_alerte()
		_phrase.visible = false
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.6)
	tw.tween_interval(7.0)
	tw.tween_property(p, "modulate:a", 0.0, 1.2)
	tw.tween_callback(p.queue_free)
	_tween_bandeau = tw
	_suivre_bandeau()


## Largeur du tableau et du texte d'une annonce, en unités d'interface.
const LARGEUR_ANNONCE := 260


## Le haut d'une annonce : un morceau de décor de la cinématique (« tableau » : image et zone
## [x, y, largeur, hauteur] en pixels de l'image, 520 de large) dans un cadre aux couleurs de l'âge ;
## sans tableau, l'icône posée sur le fond clair des bâtiments.
func _image_annonce(boite: Control, c: Dictionary) -> void:
	if not c.has("tableau"):
		if c.has("icone"):
			var ic := TextureRect.new()
			ic.texture = Donnees.texture(str(c["icone"]))
			ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			ic.set_anchors_preset(Control.PRESET_FULL_RECT)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_vignette(boite).add_child(ic)
		return
	var h := _habillage()
	var z: Array = c["tableau"]["zone"]
	var e := float(Donnees.ECHELLE_ART)
	var vue := AtlasTexture.new()
	vue.atlas = Donnees.texture(str(c["tableau"]["image"]))
	# la texture compte en unités : deux pixels d'art par unité
	vue.region = Rect2(z[0] / e, z[1] / e, z[2] / e, z[3] / e)
	var parent := boite
	for teinte in [h.get("trait_ombre", "brun_1"), h.get("trait", "terre_4"), h.get("trait_ombre", "brun_1")]:
		var filet := StyleBoxFlat.new()
		filet.bg_color = Donnees.couleur(str(teinte))
		filet.set_content_margin_all(1)
		var cadre := PanelContainer.new()
		cadre.add_theme_stylebox_override("panel", filet)
		cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(cadre)
		parent = cadre
	var image := TextureRect.new()
	image.name = "Tableau"
	image.texture = vue
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)


## Le titre d'une annonce, centré entre deux bouts de la frise de l'âge.
func _titre_annonce(boite: Control, texte: String) -> void:
	var h := _habillage()
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 8)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boite.add_child(ligne)
	var titre := Label.new()
	titre.text = texte
	titre.add_theme_font_size_override("font_size", 18)
	titre.add_theme_color_override("font_color", Donnees.couleur(str(h.get("titre", "ciel_4"))))
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ligne.add_child(titre)
	if not h.has("fenetre_frise"):
		return
	titre.size_flags_horizontal = Control.SIZE_FILL
	for place in [0, 2]:
		var frise := _motif(h["fenetre_frise"], Vector2(8, 6))
		frise.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frise.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(frise)
		ligne.move_child(frise, place)


## La petite croix rouge de toutes les fenêtres : l'annonce part d'elle-même, ou tout de suite.
func _croix_annonce(p: PanelContainer) -> void:
	var coin := Control.new()
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(coin)
	var croix := TextureButton.new()
	croix.name = "CroixFermer"
	croix.texture_normal = Donnees.texture("ui/fermer_croix.png")
	croix.texture_pressed = Donnees.texture("ui/fermer_croix_presse.png")
	croix.ignore_texture_size = true
	croix.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
	croix.focus_mode = Control.FOCUS_NONE
	croix.tooltip_text = Langue.t("Fermer")
	croix.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	croix.offset_left = -3
	croix.offset_right = 23
	croix.offset_top = -23
	croix.offset_bottom = 3
	croix.pressed.connect(p.queue_free)
	coin.add_child(croix)


var _tween_bandeau: Tween


## Le bandeau attend que la fiche du savoir soit lue et fermée : il en cachait le titre (critique du
## 23/12). Son temps ne passe que lorsqu'on le voit, et il laisse lisible la carte du guide.
func _suivre_bandeau() -> void:
	if _bandeau_age == null or not is_instance_valid(_bandeau_age) or _bandeau_age.is_queued_for_deletion():
		return
	var libre := _panneau == null
	_bandeau_age.visible = libre
	if not libre:
		_tween_bandeau.pause()
		return
	_tween_bandeau.play()
	var y := 40.0
	if guide and guide._carte.is_visible_in_tree():
		y = maxf(y, guide._carte.get_global_rect().end.y + 4.0)
	_bandeau_age.position = Vector2((_taille_ecran().x - _bandeau_age.size.x) / 2.0, y).round()


func _cuir(chemin: String, marge: float) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = Donnees.texture_pavee(chemin)
	s.set_texture_margin_all(4)
	# bords et centre répétés (pas étirés) : la couture et le grain du cuir gardent leur pas
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.set_content_margin_all(marge)
	return s


# ------------------------------------------------------------------ cadres cuits
## Les textures à 9 tranches répétées (TILE_FIT) sont calculées par la carte graphique ; sur les
## téléphones (navigateur, précision réduite des calculs), les grands panneaux se zébraient de
## stries et laissaient voir le décor au travers. On « cuit » donc le cadre d'une fenêtre : ses
## tranches sont recopiées une fois, sur le processeur, dans une image à la taille exacte de la
## fenêtre, que la carte graphique n'a plus qu'à poser telle quelle.
var _cadres_cuits: Dictionary = {}


## Image d'un cadre à 9 tranches à la taille donnée (unités d'interface). marge : en pixels de la
## texture. Les bords et le centre se répètent à leur pas (dernier motif coupé), comme TILE.
func cuire_9_tranches(tex: Texture2D, marge: int, taille: Vector2, centre := true) -> ImageTexture:
	var e := Donnees.finesse(tex)
	marge = marge * e / Donnees.ECHELLE_ART
	var w := maxi(int(ceil(taille.x)) * e, marge * 2 + 1)
	var h := maxi(int(ceil(taille.y)) * e, marge * 2 + 1)
	var cle := "%s|%d|%d|%d|%s" % [tex.get_rid(), marge, w, h, centre]
	if _cadres_cuits.has(cle):
		return _cadres_cuits[cle]
	var src := Donnees.pixels(tex)
	var sw := src.get_width()
	var sh := src.get_height()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	# [départ source, largeur source, départ cible, largeur cible] pour chaque tiers
	var cols := [[0, marge, 0, marge], [marge, sw - 2 * marge, marge, w - 2 * marge], [sw - marge, marge, w - marge, marge]]
	var rangs := [[0, marge, 0, marge], [marge, sh - 2 * marge, marge, h - 2 * marge], [sh - marge, marge, h - marge, marge]]
	for i in 3:
		for j in 3:
			if i == 1 and j == 1 and not centre:
				continue
			var c: Array = cols[i]
			var r: Array = rangs[j]
			if c[1] <= 0 or r[1] <= 0:
				continue
			var y: int = r[2]
			while y < r[2] + r[3]:
				var x: int = c[2]
				var hh: int = mini(r[1], r[2] + r[3] - y)
				while x < c[2] + c[3]:
					var ww: int = mini(c[1], c[2] + c[3] - x)
					img.blit_rect(src, Rect2i(c[0], r[0], ww, hh), Vector2i(x, y))
					x += c[1]
				y += r[1]
	var t := Donnees.texture_composee(img, e)
	if _cadres_cuits.size() > 40:
		_cadres_cuits.clear()
	_cadres_cuits[cle] = t
	return t


## Un cadre cuit prêt à poser : TextureRect à la taille donnée (remplace un NinePatchRect répété).
func cadre_cuit(chemin: String, marge: int, taille: Vector2, centre := true) -> TextureRect:
	var r := TextureRect.new()
	r.texture = cuire_9_tranches(Donnees.texture(chemin), marge, taille, centre)
	r.size = r.texture.get_size()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Grande image sans répétition (paroi de grotte), coupée au centre à la taille donnée, au bord
## déchiqueté : « masque » (9 tranches) découpe la roche, « bord » pose l'ombre par-dessus.
func _paroi_cuite(paroi: Dictionary, taille: Vector2) -> TextureRect:
	var marge := int(paroi["marge"])
	var bord := cadre_cuit(paroi["bord"], marge, taille)
	var cle := "paroi|%s|%s" % [paroi["image"], bord.texture.get_size()]
	if not _cadres_cuits.has(cle):
		var ombre := Donnees.pixels(bord.texture)
		var masque := Donnees.pixels(cuire_9_tranches(Donnees.texture(paroi["masque"]), marge, taille))
		var roche := Donnees.pixels(Donnees.texture(paroi["image"]))
		var t := ombre.get_size()
		var r := roche.get_size()
		var fond := Image.create(t.x, t.y, false, Image.FORMAT_RGBA8)
		# centrée ; un écran plus grand que l'image la voit seulement reprendre sur ses côtés
		var d := (t - r) / 2
		for x in range(d.x - r.x * ceili(maxf(d.x, 0) / r.x), t.x, r.x):
			for y in range(d.y - r.y * ceili(maxf(d.y, 0) / r.y), t.y, r.y):
				fond.blit_rect(roche, Rect2i(Vector2i.ZERO, r), Vector2i(x, y))
		var img := Image.create(t.x, t.y, false, Image.FORMAT_RGBA8)
		img.blit_rect_mask(fond, masque, Rect2i(Vector2i.ZERO, t), Vector2i.ZERO)
		img.blend_rect(ombre, Rect2i(Vector2i.ZERO, t), Vector2i.ZERO)
		_cadres_cuits[cle] = Donnees.texture_composee(img, Donnees.finesse(bord.texture))
	bord.texture = _cadres_cuits[cle]
	return bord


## Remplace le style d'un panneau par son cadre cuit à sa taille (rappelé quand il change de taille).
func _cuire_panneau(p: PanelContainer) -> void:
	if not is_instance_valid(p) or p.size.x < 1 or p.size.y < 1:
		return
	var sb = p.get_meta("style_source") if p.has_meta("style_source") else p.get_theme_stylebox("panel")
	if not (sb is StyleBoxTexture) or sb.texture == null:
		return
	if not p.has_meta("style_source"):
		p.set_meta("style_source", sb)
	var cuit := StyleBoxTexture.new()
	var marge: int = int(sb.get_meta("marge_px", sb.texture_margin_left))
	cuit.texture = cuire_9_tranches(sb.texture, marge, p.size)
	if sb.has_meta("couronne"):
		cuit.texture = _couronner(cuit.texture, str(sb.get_meta("couronne")), marge)
	for cote in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		cuit.set_content_margin(cote, sb.get_content_margin(cote))
	cuit.modulate_color = sb.modulate_color
	p.add_theme_stylebox_override("panel", cuit)


## Un cadre cuit, son fronton posé au milieu du haut ; un petit panneau, trop étroit, s'en passe.
func _couronner(cadre: ImageTexture, chemin: String, marge: int) -> ImageTexture:
	var fin := Donnees.finesse(cadre)
	var motif := Donnees.pixels(Donnees.texture(chemin))
	var taille: Vector2i = cadre.get_image().get_size()
	if taille.x < marge * 2 + motif.get_width() * 2 or taille.y < motif.get_height() * 5:
		return cadre
	var cle := "couronne|%s|%s" % [chemin, cadre.get_rid()]
	if not _cadres_cuits.has(cle):
		var img := Donnees.pixels(cadre)
		img.blend_rect(motif, Rect2i(Vector2i.ZERO, motif.get_size()), Vector2i((taille.x - motif.get_width()) / 2, 0))
		_cadres_cuits[cle] = Donnees.texture_composee(img, fin)
	return _cadres_cuits[cle]


## Boutons dont l'infobulle rappelle la touche de l'action (mise à jour si le joueur change ses touches).
var _infobulles: Dictionary = {}


func _maj_infobulles() -> void:
	for action in _infobulles:
		var b: Control = _infobulles[action]
		if is_instance_valid(b):
			var touche := Donnees.touche_de(action)
			var nom: String = Donnees.noms_commandes.get(action, action)
			b.tooltip_text = nom if touche == "—" or _barre_tactile else "%s (%s)" % [nom, touche]


func _ajouter_bouton(icone: String, action_clavier: String, action: Callable, parent: Control = null) -> Button:
	var b := Button.new()
	b.flat = true
	for etat in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	b.set_meta("icone", icone)
	b.draw.connect(_dessiner_bouton_barre.bind(b))
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	_infobulles[action_clavier] = b
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	(parent if parent else _boutons).add_child(b)
	_boutons_par_nom[icone] = b
	return b


## Une icône de la barre : petit disque de cuir (plus clair sous le doigt ou la souris), l'icône au
## centre. Dessinée à la main pour garder la même taille de dessin quelle que soit la zone de toucher.
func _dessiner_bouton_barre(b: Button) -> void:
	var enfonce := b.is_pressed() or b.get_draw_mode() == BaseButton.DRAW_PRESSED
	var fond := _dessin_barre("pastille_presse" if enfonce or b.is_hovered() else "pastille")
	var m := Color(1, 1, 1, 0.92 if not b.is_hovered() else 1.0)
	if fond:
		b.draw_texture(fond, ((b.size - fond.get_size()) / 2).round(), m)
	var ic := _dessin_barre(str(b.get_meta("icone", "")))
	if b == _bouton_tri and TriRamassage.actif():
		_dessiner_tri(b)
	elif ic:
		b.draw_texture(ic, ((b.size - ic.get_size()) / 2 + Vector2(0, 1 if enfonce else 0)).round(), m)
	# le sac montre d'un trait ce qu'il pèse : il se remplit, et rougit quand il est plein
	if b == _bouton_sac:
		var part := Etat.poids_sac() / maxf(1.0, Etat.capacite_sac())
		var l := 20.0 if _barre_tactile else 12.0
		var q := Vector2(roundf(b.size.x / 2) - l / 2, roundf(b.size.y / 2) + (10 if _barre_tactile else 6))
		b.draw_rect(Rect2(q, Vector2(l, 3)), Donnees.couleur("nuit_1"))
		b.draw_rect(Rect2(q + Vector2(1, 1), Vector2((l - 2) * clampf(part, 0.0, 1.0), 1)), Donnees.couleur(JaugePoids.couleur(part)))


## Un choix de ramassage est en cours : le disque se cercle de clair et montre la ressource voulue, avec
## leur nombre s'il y en a plusieurs ; on voit d'un coup d'œil que la main ne prend pas tout.
func _dessiner_tri(b: Button) -> void:
	var k := 2.0 if _barre_tactile else 1.0
	var centre := (b.size / 2).round()
	b.draw_arc(centre, 6.5 * k, 0, TAU, 40, Donnees.couleur("vegetation_4"), k)
	var t := Donnees.texture(TriRamassage.icone(str(Etat.tri_ramassage[0])))
	if t:
		var cote := t.get_size() * k
		b.draw_texture_rect(t, Rect2((centre - cote / 2).round(), cote), false)
	if Etat.tri_ramassage.size() > 1:
		var police := b.get_theme_font("font")
		var corps := 12 if _barre_tactile else 8
		var q := centre + Vector2(4, 8) * k
		b.draw_string_outline(police, q, str(Etat.tri_ramassage.size()), HORIZONTAL_ALIGNMENT_LEFT, -1, corps, 3, Donnees.couleur("nuit_1"))
		b.draw_string(police, q, str(Etat.tri_ramassage.size()), HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Donnees.couleur("ciel_4"))


## Dessin d'une icône de la barre : petit sur PC, presque deux fois plus grand sur écran tactile
## (outils/assets_hud_discret.py, dossier « grand ») pour se lire et se viser au doigt.
func _dessin_barre(nom: String) -> Texture2D:
	return Donnees.texture("ui/barre/%s%s.png" % ["grand/" if _barre_tactile else "", nom])


## Côté de la zone de toucher d'une icône de la barre (data/controles.json « barre »), plus grande
## sur écran tactile pour le doigt.
func _cote_barre() -> float:
	var conf: Dictionary = Donnees.barre
	return float(conf.get("tactile" if _barre_tactile else "pc", 20 if _barre_tactile else 16))


var _barre_tactile := false


func _taille_barre(tactile: bool) -> void:
	_barre_tactile = tactile
	barre.construire(tactile)
	var c := _cote_barre()
	for b in _boutons.get_children() + [_bulle, _bouton_tri]:
		if b:
			b.custom_minimum_size = Vector2(c, c)
			b.queue_redraw()
	_points_compte.position = Vector2(c - 5, c - 9)
	if _bulle:
		_bulle.offset_left = 4
		_bulle.offset_top = -c - 4
		_bulle.offset_right = 4 + c
		_bulle.offset_bottom = -4
	_placer_barre()
	_livre_point.position = Vector2(c - 4, 1)
	_vitesse.position = Vector2(0, c - 6)
	if _onglet_maj_point:
		_onglet_maj_point.position = Vector2(c - 4, 1)


## Place libre en haut de l'écran, entre les besoins et les icônes, en unités d'interface ; son bas
## est la ligne sous laquelle plus rien n'est recouvert.
func place_en_haut() -> Rect2:
	var gauche := _besoins.position.x + _pas_jauge() * Donnees.besoins.size() + CadranSaisons.TAILLE + _calendrier.size.x + 2.0 + 28.0 * _facteur_jauges()   # réservoirs, cadran, calendrier, ressenti, temps
	var droite := _boutons.position.x - 6.0
	return Rect2(gauche, 0, maxf(0.0, droite - gauche), _boutons.position.y + _cote_barre() + 3.0)


## Bouton de l'interface que le guide montre de sa flèche (data/tutoriel.json « cible.ui ») :
## arbre, fabriquer, sac, camp, reglages, agir, aide, ou manger : la case d'un vivre dans la barre.
func bouton_guide(nom: String) -> Control:
	match nom:
		"agir":
			return _bouton_agir
		"aide":
			return _bulle
		"manger":
			for e in Etat.emplacements():
				if Etat.est_aliment(str(Etat.equipement.get(e, ""))):
					return barre.case_de(e)
			return _bouton_sac
	return _boutons_par_nom.get(nom)


func _clignoter_bouton(i: int) -> void:
	var b: Control = _boutons.get_child(i)
	var tw := create_tween().set_loops(4)
	tw.tween_property(b, "modulate", Donnees.couleur("ciel_3"), 0.2)
	tw.tween_property(b, "modulate", Color.WHITE, 0.2)


# ------------------------------------------------------------------ affichage permanent
## Jauge de cuir : rail sombre aux bouts arrondis, remplissage avec reflet en haut et ombre en bas,
## crans tous les quarts. Tracée au pixel d'écran (demi-unité d'interface).
func _jauge(pos: Vector2, v: float, nom_couleur: String, alerte := false) -> void:
	var w := JAUGE.x
	var h := JAUGE.y
	var sombre := Donnees.couleur("nuit_1")
	_besoins.draw_rect(Rect2(pos + Vector2(0.5, 0), Vector2(w - 1, h)), sombre)
	_besoins.draw_rect(Rect2(pos + Vector2(0, 0.5), Vector2(w, h - 1)), sombre)
	_besoins.draw_rect(Rect2(pos + Vector2(0.5, 0.5), Vector2(w - 1, h - 1)), Donnees.couleur("nuit_2"))
	var l: float = round((w - 1) * clampf(v, 0.0, 1.0) * 2.0) / 2.0
	if l > 0.0:
		var c := Donnees.couleur(nom_couleur)
		if alerte and int(Time.get_ticks_msec() / 300) % 2 == 0:
			c = c.lightened(0.35)
		_besoins.draw_rect(Rect2(pos + Vector2(0.5, 0.5), Vector2(l, h - 1)), c)
		_besoins.draw_rect(Rect2(pos + Vector2(0.5, 0.5), Vector2(l, 0.5)), c.lightened(0.3))
		_besoins.draw_rect(Rect2(pos + Vector2(0.5, h - 1), Vector2(l, 0.5)), c.darkened(0.3))
	for k in range(1, 4):
		_besoins.draw_rect(Rect2(pos + Vector2(round(w * k / 4.0), 0.5), Vector2(0.5, h - 1)), Color(sombre, 0.6))


func _icone(chemin: String, pos: Vector2, alerte := false) -> void:
	var t := Donnees.texture(_en_grand(chemin))
	if t == null:
		return
	var m := Color.WHITE
	if alerte:
		m.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() / 220.0))
	_besoins.draw_texture(t, pos, m)


## Au doigt, les jauges du haut doublent, comme les icônes d'en face (critique du 22/12 : minuscules sur
## téléphone) ; leurs grands dessins sont dans un dossier « grand » (outils/assets_hud_discret.py).
func _facteur_jauges() -> float:
	return 2.0 if _barre_tactile else 1.0


func _en_grand(chemin: String) -> String:
	return chemin.get_base_dir().path_join("grand").path_join(chemin.get_file()) if _barre_tactile else chemin


## Besoins en petits réservoirs côte à côte (demande d'Axel, 21/12 : « des réservoirs qui se
## vident », plus de barres d'arcade) : gourde, bol, cœur, lune (data/besoins.json « reservoir »).
## Puis le cadran des saisons, le ressenti du climat et le temps, sur la même ligne.
func _dessiner_besoins() -> void:
	_zones_jauges.clear()
	_calendrier.visible = false
	if partie == null or partie.humain == null:
		return
	if Etat.gestion_tribu and not Etat.creatif:
		_dessiner_tribu()
		return
	var m := Etat.membre(partie.humain.membre_id)
	var besoins: Dictionary = m.get("besoins", {})
	var ronges := Etat.besoins_ronges(m)
	var x := 0.0
	var k := _facteur_jauges()
	for b in Donnees.besoins if not Etat.creatif else []:      # en mode créatif, personne n'a besoin de rien
		var id: String = b["id"]
		var v: float = besoins.get(id, 0.0) / float(b["max"])
		var alerte: bool = besoins.get(id, 0.0) <= float(b.get("seuil_alerte", 0)) or en_chute([m.get("id"), id])
		_chiffre_jauge(Vector2(x, 0), v, alerte)
		x += _nommer_jauge(x, str(b.get("nom", "")), v,
			_reservoir(str(b.get("reservoir", "")), Vector2(x, _battement(ronges.has(id))), v, alerte, b.get("icone", "")))
	x += _dessiner_cadran(x + 1)
	# ressenti du climat : un soleil ou un flocon à côté des réservoirs
	if not m.is_empty():
		var ressenti := ""
		var effet := ""
		if Etat.exposition(m, "chaleur") > 0:
			ressenti = "ui/ressenti_chaleur.png"
			effet = EffetsCiel.ressenti(m, "chaleur")
		elif Etat.exposition(m, "froid") > 0:
			ressenti = "ui/ressenti_froid.png"
			effet = EffetsCiel.ressenti(m, "froid")
		elif Etat.rechauffe_membres.has(int(m["id"])):
			ressenti = "ui/ressenti_rechauffe.png"     # au chaud près d'un feu, par temps froid
			effet = EffetsCiel.rechauffe()
		if ressenti != "":
			_icone(ressenti, Vector2(x + 2, 1), not ressenti.ends_with("rechauffe.png"))
			_zones_jauges.append([Rect2(x + 1, 0, 12 * k, 16 * k), effet])
			x += 12 * k
		if Etat.est_malade(m):
			var cru: Dictionary = Donnees.alimentation["cru"]
			_icone(str(cru["icone"]), Vector2(x + 2, 1), true)
			_zones_jauges.append([Rect2(x + 1, 0, 12 * k, 16 * k), str(cru["ressenti"])])
			x += 12 * k
	_dessiner_ciel(Vector2(x + 2, 1))


## Ce que nomme le survol des jauges : [rectangle dans _besoins, texte], refait à chaque dessin. Les
## jauges laissent passer les touchers vers la carte, d'où ces zones au lieu de contrôles.
var _zones_jauges: Array = []


func _nommer_jauge(x: float, nom: String, v: float, large: float) -> float:
	_zones_jauges.append([Rect2(x, 0, large, _haut_jauge()), "%s %d %%" % [nom, niveau_jauge(v)]])
	return large


## Hauteur d'un réservoir du haut de l'écran avec son chiffre dessous.
func _haut_jauge() -> float:
	return 12.0 * _facteur_jauges() + (11.0 if _barre_tactile else 8.0)


## Le niveau d'une jauge, de 0 à 100. Un fond de gourde se lit 1 : 0 veut dire vraiment vide.
static func niveau_jauge(v: float) -> int:
	var n := roundi(clampf(v, 0.0, 1.0) * 100.0)
	return 1 if n == 0 and v > 0.0 else n


## Une vie qui chute alerte tout de suite, même encore haute (critique du 23/12 : de 95 à 60 en
## blanc). Réglage : data/besoins.json « alerte_chute », sur un besoin ou sur « affichage_tribu ».
var _chutes: Dictionary = {}      # clé -> [dernière valeur, points perdus d'affilée, instant de jeu de la dernière perte, points qui alertent]


func _suivre_chutes() -> void:
	for b in Donnees.besoins:
		if b.has("alerte_chute"):
			for m in Etat.membres:
				_noter_chute([m["id"], b["id"]], float(m.get("besoins", {}).get(b["id"], 0.0)), b["alerte_chute"])
	if Etat.gestion_tribu and Donnees.affichage_tribu.has("alerte_chute"):
		_noter_chute(["tribu"], Etat.etat_tribu, Donnees.affichage_tribu["alerte_chute"])


func _noter_chute(cle: Array, valeur: float, conf: Dictionary) -> void:
	var c: Array = _chutes.get(cle, [valeur, 0.0, Etat.temps_jeu, 0.0])
	if valeur < c[0]:
		c[1] += c[0] - valeur
		c[2] = Etat.temps_jeu
	elif Etat.temps_jeu - c[2] > float(conf["repit_s"]):
		c[1] = 0.0
	c[0] = valeur
	c[3] = float(conf["points"])
	_chutes[cle] = c


func en_chute(cle: Array) -> bool:
	return _chutes.has(cle) and _chutes[cle][1] >= _chutes[cle][3]


## Le niveau en chiffre, centré sous un réservoir (demande d'Axel, 23/12) ; rouge en alerte. Écrit au
## pixel d'écran (demi-unité d'interface) et cerné de sombre, pour se lire sur la neige comme la nuit.
func _chiffre_jauge(pos: Vector2, v: float, alerte: bool, ci: CanvasItem = null) -> void:
	var grand := ci == null and _barre_tactile
	var k := 2.0 if grand else 1.0
	if ci == null:
		ci = _besoins
	var police := _racine.get_theme_default_font()
	var corps := 20 if grand else 13
	var mot := str(niveau_jauge(v))
	var fin := float(Donnees.ECHELLE_ART)
	var l := police.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	var p := Vector2(roundf((pos.x + 6.0 * k) * fin - l / 2.0), roundf((pos.y + 12.0 * k) * fin + corps * 0.85))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / fin)
	ci.draw_string_outline(police, p, mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, 6 if grand else 4, Donnees.couleur("nuit_1"))
	ci.draw_string(police, p, mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Donnees.couleur("fruit_2" if alerte else "ciel_4"))
	ci.draw_set_transform(Vector2.ZERO)


## Le nom de la jauge sous p (repère de l'interface), "" sinon.
func nom_de_jauge(p: Vector2) -> String:
	if not _besoins.is_visible_in_tree():
		return ""
	for z in _zones_jauges:
		if (z[0] as Rect2).has_point(p - _besoins.position):
			return z[1]
	return ""


## La vie qui baisse faute d'eau ou de nourriture bat comme un cœur affolé : le réservoir tressaute.
func _battement(actif: bool) -> float:
	return -1.0 if actif and Time.get_ticks_msec() % 600 < 200 else 0.0


const PAS_RESERVOIR := 15.0     # un réservoir (12 unités) et de l'air : deux « 100 » voisins ne se touchent pas


func _pas_jauge() -> float:
	return 26.0 if _barre_tactile else PAS_RESERVOIR      # au doigt, tout est deux fois plus grand sauf l'air


## Un réservoir : le récipient vide, puis le plein coupé à la hauteur du niveau (le contenu baisse
## par le haut). En alerte, il palpite. Sans dessin de réservoir, l'ancienne icône et sa jauge.
## Renvoie la place prise en largeur.
func _reservoir(base: String, pos: Vector2, v: float, alerte: bool, icone_secours := "", ci: CanvasItem = null) -> float:
	var k := 1.0
	if ci == null:
		ci = _besoins
		k = _facteur_jauges()
		if k > 1.0 and base != "":
			base = _en_grand(base)
	var vide := Donnees.texture(base + "_vide.png") if base != "" else null
	var plein := Donnees.texture(base + "_plein.png") if base != "" else null
	if vide == null or plein == null:
		_icone(icone_secours, pos, alerte)
		_jauge(pos + Vector2(13, 3), v, "vegetation_4", alerte)
		return 13.0 + JAUGE.x + 3.0
	var m := Color.WHITE
	if alerte:
		m.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() / 220.0))
	ci.draw_texture(vide, pos, m)
	var zone := _zone_contenu(base, plein)          # lignes (en unités) où vide et plein diffèrent
	var haut := zone.x + (zone.y - zone.x) * (1.0 - clampf(v, 0.0, 1.0))
	haut = round(haut * 2.0) / 2.0                  # au pixel fin près
	var t := plein.get_size()
	if haut < t.y:
		ci.draw_texture_rect_region(plein, Rect2(pos + Vector2(0, haut), Vector2(t.x, t.y - haut)),
			Rect2(0, haut, t.x, t.y - haut), m)
	return _pas_jauge() if k > 1.0 else PAS_RESERVOIR


var _zones_contenu: Dictionary = {}


## Hauteur où commence et finit le contenu d'un réservoir (là où les dessins vide et plein
## diffèrent), lue une fois dans les images : rien à déclarer à la main pour un nouveau récipient.
func _zone_contenu(base: String, plein: Texture2D) -> Vector2:
	if _zones_contenu.has(base):
		return _zones_contenu[base]
	var z := Vector2(0, plein.get_size().y)
	var iv := Donnees.texture(base + "_vide.png").get_image()
	var ip := plein.get_image()
	if iv and ip and iv.get_size() == ip.get_size():
		var y0 := -1
		var y1 := -1
		for y in ip.get_height():
			for x in ip.get_width():
				if iv.get_pixel(x, y) != ip.get_pixel(x, y) and _differents(iv.get_pixel(x, y), ip.get_pixel(x, y)):
					if y0 < 0:
						y0 = y
					y1 = y
					break
		if y0 >= 0:
			var k := plein.get_size().y / float(ip.get_height())
			z = Vector2(y0 * k, (y1 + 1) * k)
	_zones_contenu[base] = z
	return z


## Deux teintes vraiment différentes : une image lisse porte des écarts infimes que l'œil ne voit pas.
func _differents(a: Color, b: Color) -> bool:
	return not Donnees.lisse or absf(a.a - b.a) + (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)) * maxf(a.a, b.a) > 0.25


## Le cadran des saisons (scripts/cadran_saisons.gd), centré sur la ligne des réservoirs. Survolé ou
## touché, il dit ce que fait la saison et quand vient la suivante. Le calendrier (scripts/calendrier.gd)
## se tient à sa droite. Renvoie la place prise.
func _dessiner_cadran(x: float) -> float:
	var r := Rect2(x, (6.0 if _barre_tactile else 8.0) * _facteur_jauges() - CadranSaisons.TAILLE / 2.0, CadranSaisons.TAILLE, CadranSaisons.TAILLE)
	CadranSaisons.dessiner(_besoins, r.position)
	_zones_jauges.append([r, EffetsCiel.saison()])
	_calendrier.grand = _barre_tactile
	_calendrier.position = Vector2(r.end.x + 1.0, r.position.y)
	_calendrier.visible = true
	_zones_jauges.append([Rect2(_calendrier.position, _calendrier.size), Calendrier.bulle()])
	return CadranSaisons.TAILLE + _calendrier.size.x + 3.0


## Temps qu'il fait, en pictogramme (data/meteo.json, champ « icone » ; rien par temps clair).
## Survolé ou touché, il dit son effet réel (scripts/effets_ciel.gd).
func _dessiner_ciel(pos: Vector2) -> void:
	var m := Etat.meteo()
	if m.get("icone", "") != "" and float(m.get("force", 0.0)) >= 0.5:
		_icone(m["icone"], pos)
		_zones_jauges.append([Rect2(pos.x, 0, 11 * _facteur_jauges(), 16 * _facteur_jauges()), EffetsCiel.temps(m)])


func _basculer_camera_libre() -> void:
	if partie.vue3d.regard.libre:
		partie.vue3d.regard.fermer_libre()
	else:
		partie.vue3d.regard.ouvrir_libre()


func _sauter() -> void:
	if _en_3d() and partie.vue3d.regard.libre:      # la caméra monte tant qu'on tient le bouton
		return
	if partie != null and partie.humain != null and _panneau == null and not _vue_haute() and partie.humain.has_method("sauter"):
		partie.humain.sauter()


## Une fois la tribu installée au feu : le cœur (vie de la tribu), le panier (réserves de
## vivres, plein à « jours_pleins » jours) et la gourde (eau proche ou loin), sans texte.
func _dessiner_tribu() -> void:
	var conf: Dictionary = Donnees.affichage_tribu
	var e := Etat.etat_tribu / 100.0
	var noms: Dictionary = conf.get("noms", {})
	# même ordre qu'avant le feu : l'eau, la nourriture, le cœur
	var eau := Etat.eau_au_camp()
	var x := _reservoir(str(conf.get("eau", "")), Vector2.ZERO, 1.0 if eau else 0.1, not eau, "ui/besoin_eau.png")
	_chiffre_jauge(Vector2.ZERO, 1.0 if eau else 0.0, not eau)      # à portée ou non : pas d'entre-deux
	_zones_jauges.append([Rect2(0, 0, x, _haut_jauge()), str(noms.get("eau_proche" if eau else "eau_loin", ""))])
	var jours := Etat.jours_de_vivres()
	var debut := x
	_chiffre_jauge(Vector2(x, 0), jours / float(conf.get("jours_pleins", 3)), jours < 1.0)
	x += _reservoir(str(conf.get("vivres", "")), Vector2(x, 0), jours / float(conf.get("jours_pleins", 3)), jours < 1.0, "ui/vivres.png")
	_zones_jauges.append([Rect2(debut, 0, x - debut, _haut_jauge()), str(noms.get("vivres", "%s")) % JaugePoids.nombre(floorf(jours * 10.0) / 10.0)])
	var alerte := e <= 0.2 or en_chute(["tribu"])
	_chiffre_jauge(Vector2(x, 0), e, alerte)
	x += _nommer_jauge(x, str(noms.get("etat", "")), e,
		_reservoir(str(conf.get("etat", "")), Vector2(x, _battement(not Etat.manques_tribu().is_empty())), e, alerte, "ui/tribu.png"))
	_zones_jauges[-1][1] += "\n" + Etat.raison_vie()
	x += _dessiner_cadran(x + 1)
	_dessiner_ciel(Vector2(x + 2, 1))


## Le sac suit le stock : il sautille quand il se remplit.
func _maj_stock() -> void:
	if Etat.acteur != 0:
		return                   # c'est le sac d'un autre joueur
	var total := 0
	for id in Etat.inventaire:
		total += maxi(0, int(Etat.inventaire[id]))
	if total > _total_sac and _panneau_nom != "sac" and is_inside_tree():
		_bouton_sac.pivot_offset = _bouton_sac.size / 2
		var tw := create_tween()
		tw.tween_property(_bouton_sac, "scale", Vector2(1.18, 1.18), 0.08)
		tw.tween_property(_bouton_sac, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_total_sac = total
	_bouton_sac.queue_redraw()
	if _panneau_nom == "sac":
		_rafraichir_panneau()


## Rangée visuelle de ressources : icône + nombre pour chacune (le nom en infobulle).
## Sert au stock, aux coûts de recherche et aux recettes : le moins de texte possible à lire.
## « explique » : toucher une ressource ouvre sa page du livre (comment l'obtenir).
func _rangee_ressources(parent: Control, quantites: Dictionary, couleur := "ciel_4", explique := false) -> HBoxContainer:
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 5)
	rangee.mouse_filter = Control.MOUSE_FILTER_PASS
	for id in quantites:
		var paire := HBoxContainer.new()
		paire.add_theme_constant_override("separation", 1)
		paire.tooltip_text = Donnees.nom_ressource(id)
		paire.mouse_filter = Control.MOUSE_FILTER_PASS
		if explique:
			au_toucher(paire, ouvrir_ressource.bind(id))
		var chemin := Donnees.icone_ressource(id)
		if chemin != "":
			var ic := TextureRect.new()
			ic.texture = Donnees.texture(chemin)
			ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			ic.custom_minimum_size = Vector2(10, 10)
			ic.mouse_filter = Control.MOUSE_FILTER_PASS
			paire.add_child(ic)
		var l := Label.new()
		l.text = str(int(quantites[id])) if chemin != "" else "%d %s" % [int(quantites[id]), Donnees.nom_ressource(id)]
		l.add_theme_font_size_override("font_size", 10)
		l.add_theme_color_override("font_color", _encre(couleur))
		paire.add_child(l)
		rangee.add_child(paire)
	parent.add_child(rangee)
	return rangee


## Durée (sablier + secondes), à côté d'une rangée de ressources.
func _duree(parent: Control, secondes: int, couleur := "ciel_4") -> void:
	var ic := TextureRect.new()
	ic.texture = Donnees.texture("ui/temps.png")
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.custom_minimum_size = Vector2(10, 10)
	ic.tooltip_text = Langue.t("Durée d'étude")
	parent.add_child(ic)
	var l := Label.new()
	l.text = "%d s" % secondes
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", _encre(couleur))
	parent.add_child(l)


## Le nom et l'âge ne s'écrivent plus sur l'écran de jeu : la fenêtre « Tribu », si elle est
## ouverte, suit les changements (naissance, rencontre, personnage dirigé).
func maj_tribu() -> void:
	if _panneau_nom == "tribu":
		_remplir(null)


func _maj_vitesse() -> void:
	if _vitesse and partie:
		_vitesse.text = "" if partie.vitesse_actuelle() == 1 else "×%d" % partie.vitesse_actuelle()


func _sur_astuce(id: String) -> void:
	_nouvelles[id] = true
	_non_lus = _nouvelles.size()
	if _panneau_nom == "aide":
		_rafraichir_aide()
		return
	_maj_bulle()
	var tw := _bulle.create_tween()
	tw.tween_property(_bulle, "position:y", _bulle.position.y - 3, 0.12)
	tw.tween_property(_bulle, "position:y", _bulle.position.y, 0.12)


func _maj_bulle() -> void:
	if _bulle == null:
		return
	_bulle_compte.text = "" if _non_lus == 0 else str(min(_non_lus, 9))
	_bulle.modulate.a = 1.0 if _non_lus > 0 else 0.7


func _rafraichir_aide() -> void:
	if _panneau and _panneau_nom == "aide":
		_remplir(null)


## Ramassage continu, façon Don't Starve : Espace (ou le bouton main) gardé enfoncé, le meneur
## enchaîne seul les gestes sur ce qui l'entoure, jusqu'au relâché (data/controles.json).
func _agir_maintenu(delta: float) -> void:
	var tenu := main_tenue()
	if par_ses_yeux():
		_agir_tenu_s = 0.0
		_entree_visee = null
		if _panneau != null or _anneau != null or not Etat.vivant or trace.actif or outils.actif \
				or _visee().tient() == "main" and not tenu or _visee().tient() == "outil" and not _clic_tenu and not _bouton_outil.is_pressed():
			_visee().relacher()
		_visee().suivre(delta)
		return
	_suivre_entree(tenu)
	if not tenu or _panneau != null or _capture != "" or not Etat.vivant:
		_agir_tenu_s = 0.0
		return
	_agir_tenu_s += delta
	if _agir_tenu_s >= float(Donnees.ramassage_continu.get("delai_s", 0.3)):
		partie.ramasser_autour()


## La touche d'action ou le bouton main est enfoncé. Tant qu'il l'est, aucune grotte ne s'ouvre
## (partie_carte.agir_sur).
func main_tenue() -> bool:
	return _bouton_agir.is_pressed() or (InputMap.has_action("agir") and Input.is_action_pressed("agir"))


## L'entrée d'une grotte visée à l'appui : on n'entre qu'en relâchant, et seulement après un appui bref
## (« entree_max_s ») qui n'a rien ramassé (critique du 23/12 : le ramassage continu y menait sans le
## vouloir). Chez soi, on ne se perd pas : un appui long qui n'a rien ramassé fait entrer aussi (24/12, un
## doigt lent croyait que la porte ne marchait pas). Toucher l'entrée ou y marcher fait entrer tout de suite.
var _entree_visee: Node = null
var _entree_ms := 0


func _retenir_entree() -> bool:
	_entree_visee = null
	if _selection == null or not is_instance_valid(_selection) or not _selection.est_entree():
		return false
	_entree_visee = _selection
	_entree_ms = Time.get_ticks_msec()
	return true


func _suivre_entree(tenu: bool) -> void:
	if _entree_visee == null:
		return
	var h: Node = partie.humain
	if not is_instance_valid(_entree_visee) or _panneau != null or not Etat.vivant or h.occupe() or h.cible_objet != null \
			or partie.objet_a_portee(h) != _entree_visee \
			or not _entree_visee.est_habitation() and Time.get_ticks_msec() - _entree_ms > 1000.0 * float(Donnees.ramassage_continu.get("entree_max_s", 0.6)):
		_entree_visee = null
	elif not tenu:
		var o := _entree_visee
		_entree_visee = null
		h.aller_agir(o)


func _agir() -> void:
	if partie == null or partie.humain == null:
		return
	if par_ses_yeux():
		rebondir(_bouton_agir)
		if trace.actif:
			trace.valider()
		else:
			_visee().appuyer("main")
		return
	partie.set("_touche", null)       # le bouton main : le geste rapide, pas la fenêtre
	if _vivre_a_manger():
		utiliser_main()
		return
	# un fauve tout près : on lui fait face au lieu de se baisser
	var cueillir: bool = not is_instance_valid(_selection) or str(_selection.def.get("action", "")) in TriRamassage.gestes()
	if cueillir and partie.has_method("se_defendre") and partie.se_defendre():
		rebondir(_bouton_agir)
		return
	if _selection == null or not is_instance_valid(_selection):
		secouer(_bouton_agir)
		var muet: Node = partie.monde.objet_muet_proche(partie.humain.position, 28.0) if partie.monde.has_method("objet_muet_proche") else null
		if muet:
			Etat.refuser(muet.pourquoi_rien())
		else:
			Etat.refuser_pour("tri" if TriRamassage.actif() else "rien")
		return
	var v: Dictionary = _selection.verifier() if _selection.has_method("verifier") else {}
	# trop peu de chasseurs : on y va quand même, le meneur appellera les siens sur place
	if partie.has_method("ouvre_un_poste") and partie.humain.peut_travailler() and partie.ouvre_un_poste(_selection, false):
		rebondir(_bouton_agir)
		partie.humain.aller_agir(_selection)      # la fenêtre du bâtiment dit elle-même ce qui manque
		return
	if not v.get("ok", true) and not v.get("manque_chasseurs", false):
		secouer(_bouton_agir)
		if v.get("trop_lourd", false):
			_sur_sac_plein()       # le sac tremble et une petite phrase le dit
		else:
			Etat.refuser(str(v.get("raison", "")))
		_montrer_outil(v)
		return
	rebondir(_bouton_agir)
	if _retenir_entree():
		return
	if v.get("manque_chasseurs", false) and partie.has_method("agir_sur"):
		partie.agir_sur(_selection)      # il appelle les siens avant d'approcher
		return
	partie.humain.aller_agir(_selection)


## Se servir de ce qu'on a en main (toucher encore la case choisie, clic droit, touche F) : un vivre
## se mange, un outil travaille ce qui est à portée, un matériau se pose sur la peau de l'atelier.
func utiliser_main() -> void:
	if partie == null or partie.humain == null or not Etat.vivant:
		return
	var id := Etat.en_main()
	var c := barre.case_de(Etat.case_main)
	if Etat.est_aliment(id):
		_manger(id, c)
	elif id == "" or _panneau != null:
		secouer(c)
	elif Etat.est_outil(id) and par_ses_yeux():
		rebondir(c)
		_visee().appuyer("outil")
	elif Etat.est_outil(id):
		if _selection != null and is_instance_valid(_selection):
			_agir()
		else:
			secouer(c)
			phrase_au_dessus(str(Donnees.inventaire["barre"].get("message_rien_a_faire", "")), partie.humain)
	else:
		_ouvrir("fabriquer")
		var a := _panneau.find_child("Atelier", true, false)
		if a:
			a.poser(id)


## Une gorgée à la gourde : la case au bout de la barre, ou la touche « boire ».
func boire() -> void:
	if partie == null or partie.humain == null or not Etat.vivant or Etat.gourde_portee() == "":
		return
	if not Etat.boire_gourde():
		secouer(barre.gourde())
		return
	rebondir(barre.gourde())
	icone_au_dessus(partie.humain, "ui/besoin_eau.png")
	if not partie.humain.occupe():
		partie.humain.geste(0.9, Callable(), null, "boire")


## Le vivre mangé s'élève au-dessus du personnage ; rassasié, la case tremble et rien n'est perdu.
func _manger(id: String, c: Control) -> void:
	if not Etat.repas_utile(partie.humain.membre_id, id):
		secouer(c)
		phrase_au_dessus(str(Donnees.inventaire["barre"].get("message_pas_faim", "")), partie.humain)
		return
	partie.manger(id)
	rebondir(c)
	icone_au_dessus(partie.humain, Donnees.icone_ressource(id))


## Rien sous la main, ou seulement de l'herbe et des fleurs (« a_defaut ») : elles ne privent pas d'un repas.
func _rien_d_utile() -> bool:
	return not is_instance_valid(_selection) or "def" in _selection and _selection.def.get("a_defaut", false)


## Un vivre en main et rien à faire autour : le bouton d'action (et Espace) le mange.
func _vivre_a_manger() -> bool:
	return not par_ses_yeux() and barre.visible and _rien_d_utile() and Etat.est_aliment(Etat.en_main()) and partie != null and partie.humain != null \
			and not partie.humain.occupe() and partie.humain.cible_objet == null


## L'outil qui manque en main est ailleurs : sa case de la barre clignote, ou le sac tremble.
func _montrer_outil(v: Dictionary) -> void:
	if v.get("outil", "") == "sac":
		secouer(_bouton_sac)
	elif v.get("outil", "") == "barre":
		for e in Etat.emplacements():
			if _sert_a(str(Etat.equipement.get(e, "")), _selection):
				barre.signaler(e)
				return


func _sert_a(id: String, o: Node) -> bool:
	if not Etat.est_outil(id):
		return false
	var def: Dictionary = o.def
	if def.has("minage"):
		return Minage.outils_de(def).any(func(ou): return str(ou["ressource"]) == id)
	if def.has("chasse"):
		return Chasse.arme_suffit(id, def) and Chasse.approvisionnee(id)
	return id == str(def.get("requiert", {}).get("outil", "")) or str(def.get("action", "")) in Etat._gestes(id)


## Y a-t-il de quoi manger (sac, ou réserve au camp) ?
func _de_quoi_manger() -> bool:
	for id in Etat.stock():
		if Etat.quantite(id) > 0 and Donnees.ressources.get(id, {}).get("aliment") != null:
			return true
	return false


## Petit rebond d'un bouton qui a fait quelque chose.
func rebondir(b: Control) -> void:
	if not is_instance_valid(b):
		return
	b.pivot_offset = b.size / 2
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2(1.18, 1.18), 0.07)
	tw.tween_property(b, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Un bouton qui ne peut rien faire tremble et rougit un instant.
func secouer(b: Control) -> void:
	if not is_instance_valid(b):
		return
	var x0 := b.position.x
	var tw := create_tween()
	b.modulate = Color(1.0, 0.55, 0.5)
	for d in [3.0, -3.0, 2.0, -2.0, 0.0]:
		tw.tween_property(b, "position:x", x0 + d, 0.035)
	tw.tween_property(b, "modulate", Color.WHITE, 0.15)


## Une icône (sans texte) s'élève au-dessus d'un personnage et s'efface : ce qu'il vient de manger…
func icone_au_dessus(n: Node2D, chemin: String) -> void:
	if is_instance_valid(n):
		_elever_icone(n, Vector2(0, -34), Donnees.texture(chemin))


## La carte du monde a un nouveau lieu à chercher : son bouton rebondit, l'icône s'élève.
func montrer_la_carte(chemin: String) -> void:
	rebondir(_bouton_carte)
	if partie and partie.humain:
		icone_au_dessus(partie.humain, chemin)


## La même, à un endroit de la carte (objet qu'on vient de poser) : une seule à la fois, la nouvelle
## remplace l'ancienne.
var _icone_du_point: Sprite2D = null


func icone_au_point(p: Vector2, t: Texture2D) -> void:
	if is_instance_valid(_icone_du_point):
		_icone_du_point.queue_free()
	_icone_du_point = _elever_icone(partie.monde, p - Vector2(0, 10), t)


## Quelques mots doux posés sur la carte, sans cadre, qui s'effacent vite (demande d'Axel, 22/12 : une
## petite phrase plutôt qu'un signe obscur) : objet touché hors d'atteinte, sac plein… Une seule
## phrase à la fois : la redire la prolonge, sans la faire clignoter.
var _phrase: Label
var _phrase_ou := Vector2.ZERO       # point de la carte où elle reste accrochée…
var _phrase_sur: Node2D = null       # … ou personnage qu'elle suit
var _phrase_fondu: Tween
var _phrase_panneau: Control = null  # fenêtre où elle est dite ; null sur la carte


func phrase_au_point(texte: String, point: Vector2) -> void:
	if _panneau != null:
		return
	_phrase_sur = null
	_phrase_ou = point - Vector2(0, 10)
	_dire_phrase(texte)


## Le meneur n'a pas pu rejoindre ce qu'on lui montrait. Pas pendant le ramassage continu, qui passe
## de lui-même à l'objet suivant.
func dire_bloque(o: Node2D) -> void:
	if _agir_tenu_s <= 0.0:
		phrase_au_point(str(Donnees.toucher.get("texte_bloque", "")), o.position)


func phrase_au_dessus(texte: String, n: Node2D) -> void:
	if is_instance_valid(n) and _panneau == null:
		_phrase_sur = n
		_dire_phrase(texte)


## Une action refusée (Etat.refuser) : au-dessus du personnage ; dans une fenêtre, dans un petit
## cartouche près du doigt ou de la souris.
func _sur_refus(texte: String) -> void:
	if _panneau == null and _vue_haute():
		phrase_au_point(texte, partie.monde.regard)
		return
	if _panneau == null:
		phrase_au_dessus(texte, partie.humain if partie else null)
		return
	_phrase_sur = null
	_phrase_ou = _racine.get_local_mouse_position() - Vector2(0, 8)
	# on regarde ailleurs : le temps de la voir
	_dire_phrase(texte, float(Donnees.toucher.get("phrase", {}).get("facteur_fenetre", 1.6)))


## Un bouton grisé qu'on touche quand même dit pourquoi ; pourquoi() rend la phrase (« » : rien).
func expliquer(b: BaseButton, pourquoi: Callable) -> void:
	# au relâché, et sans glisser : un doigt qui fait défiler la liste ne demande rien
	b.gui_input.connect(func(e: InputEvent):
		if not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT:
			return
		if e.pressed:
			b.set_meta("refus_depart", e.global_position)
		elif b.disabled and b.has_meta("refus_depart") \
				and (e.global_position as Vector2).distance_to(b.get_meta("refus_depart")) < Defile.SEUIL:
			Etat.refuser(str(pourquoi.call())))


static func mot_refus(cle: String) -> String:
	return str(Donnees.toucher.get("refus", {}).get(cle, ""))


## Danger de mort (Etat.alerter) : au-dessus du membre concerné, ou de celui qu'on joue, et plus
## longtemps qu'une phrase ordinaire.
func _sur_alerte(membre_id: int, texte: String) -> void:
	if partie == null or texte == "":
		return
	# une fenêtre la cacherait, le bandeau d'un nouvel âge se lit encore, ou une autre alerte se lit encore : elle attend son tour
	if _panneau != null or _bandeau_lu() or not _alerte.is_empty():
		if not [membre_id, texte] in _alertes and _alerte != [membre_id, texte]:
			_alertes.append([membre_id, texte])
		return
	_dire_alerte(membre_id, texte)


var _alerte: Array = []            # l'alerte qui se lit : [membre_id, texte]
var _alertes: Array = []           # celles qui attendent


## À chaque image : l'alerte coupée par une fenêtre ou une autre phrase se redit ; puis la suivante.
func _suivre_alertes() -> void:
	if partie == null or partie.humain == null or not Etat.vivant:
		_alerte = []
		_alertes.clear()
	elif _panneau == null and not _bandeau_lu() and _alerte.is_empty() and not _alertes.is_empty() and not _phrase.visible:
		var a: Array = _alertes.pop_front()
		_dire_alerte(a[0], a[1])


## Le bandeau d'un nouvel âge est à l'écran : la phrase d'alerte s'écrivait par-dessus (critique du 23/12).
func _bandeau_lu() -> bool:
	return _bandeau_age != null and is_instance_valid(_bandeau_age) and not _bandeau_age.is_queued_for_deletion()


func _couper_alerte() -> void:
	if not _alerte.is_empty():
		_alertes.push_front(_alerte)
		_alerte = []


func _dire_alerte(membre_id: int, texte: String) -> void:
	var h = partie.humains.get(membre_id)
	if h == null or not is_instance_valid(h) or not montre_point(h.position):
		h = partie.humain
	if h == null or not is_instance_valid(h):
		return
	_phrase_sur = h
	if _vue_haute() and not montre_point(h.position):      # on regarde la cité, loin de lui
		_phrase_sur = null
		_phrase_ou = partie.monde.regard
	_dire_phrase(texte, float(Donnees.toucher.get("phrase", {}).get("facteur_alerte", 2.0)))
	_alerte = [membre_id, texte]


func _dire_phrase(texte: String, facteur := 1.0) -> void:
	if texte == "":
		return
	_couper_alerte()
	_phrase_panneau = _panneau
	if _panneau != null:
		_phrase.add_theme_stylebox_override("normal", _etiquette.get_theme_stylebox("panel"))
	else:
		_phrase.remove_theme_stylebox_override("normal")
	var c: Dictionary = Donnees.toucher.get("phrase", {})
	_phrase.text = _en_deux_lignes(texte, int(c.get("lettres_par_ligne", 34)))
	_phrase.add_theme_font_size_override("font_size", int(c.get("taille_tactile" if _barre_tactile else "taille_pc", 8)))
	_phrase.reset_size()
	if not _phrase.visible:
		_phrase.modulate.a = 0.0
		_phrase.visible = true
	_placer_phrase()
	if _phrase_fondu:
		_phrase_fondu.kill()
	_phrase_fondu = _phrase.create_tween().set_ignore_time_scale(true)      # le temps de lire, même en ×4
	_phrase_fondu.tween_property(_phrase, "modulate:a", 0.9, 0.12)
	_phrase_fondu.tween_interval(facteur * (float(c.get("duree_s", 0.7)) + float(c.get("duree_par_lettre_s", 0.04)) * texte.length()))
	_phrase_fondu.tween_property(_phrase, "modulate:a", 0.0, float(c.get("fondu_s", 0.35)))
	_phrase_fondu.tween_callback(func():
		_phrase.hide()
		_alerte = [])


## Une phrase trop longue se coupe en deux, après ses deux-points, sinon à l'espace le plus proche du
## milieu.
static func _en_deux_lignes(texte: String, large: int) -> String:
	if texte.length() <= large:
		return texte
	var coupe := texte.find(" : ")
	if coupe > 0 and coupe + 2 <= large and texte.length() - coupe - 3 <= large:
		return texte.substr(0, coupe + 2) + "\n" + texte.substr(coupe + 3)
	coupe = -1
	for i in texte.length():
		if texte[i] == " " and (coupe < 0 or absi(i - texte.length() / 2) < absi(coupe - texte.length() / 2)):
			coupe = i
	return texte if coupe < 0 else texte.substr(0, coupe) + "\n" + texte.substr(coupe + 1)


func _placer_phrase() -> void:
	if _panneau != _phrase_panneau:      # une fenêtre s'ouvre ou se ferme : la phrase n'a plus lieu d'être
		_phrase.hide()
		if _phrase_fondu:
			_phrase_fondu.kill()
		_couper_alerte()
		return
	if is_instance_valid(_phrase_sur):
		_phrase_ou = _phrase_sur.position - Vector2(0, 34)
	var p := _phrase_ou
	if _panneau == null:
		p = partie.monde.vers_ecran(_phrase_ou) / float(Donnees.ECHELLE_ART)
	var t := _phrase.size
	var pos := p - Vector2(t.x / 2, t.y)
	var bas := _taille_ecran().y
	if _panneau == null:
		bas = minf(bas, vue_cite.haut_de_la_barre())      # jamais par-dessus les boutons de la cité
	var haut: float = vue_cite.bas_de_la_tete() + 2.0 if _panneau == null else 2.0      # ni sur ce qu'elle a en réserve
	_phrase.position = pos.clamp(Vector2(2, haut), Vector2(_taille_ecran().x, bas) - t - Vector2(2, 2)).round()


func _elever_icone(parent: Node2D, p: Vector2, t: Texture2D) -> Sprite2D:
	if t == null:
		return null
	var s := Sprite2D.new()
	s.texture = t
	s.position = p
	s.z_index = 50
	parent.add_child(s)
	var tw := s.create_tween().set_parallel()
	tw.tween_property(s, "position:y", p.y - 16.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tw.chain().tween_callback(s.queue_free)
	return s


func marquer_cible(o: Node) -> void:
	_cible = o


var _proche: Node = null
var vue_cite: Control = null          # la cité vue d'en haut (scripts/vue_cite.gd)
var commandement: Control = null      # les troupes qu'on dirige sur la carte (scripts/commandement.gd)


## La caméra s'élève au-dessus de la cité ou revient au personnage : ce qui sert à le diriger se range.
func montrer_vue_haute(oui: bool) -> void:
	_maintien = false
	if is_instance_valid(_selection):
		_selection.selectionne = false
	_selection = null
	_cible = null
	_proche = null
	_fermer_bulle_plan()
	_question.visible = false
	_plan_vise = null
	outils.arreter()
	trace.arreter()
	outils.suivre_plan(null, Rect2())
	vue_cite.montrer(oui)


func _en_3d() -> bool:
	return partie != null and partie.get("vue3d") != null and partie.monde != null and partie.monde.en_3d()


## Par les yeux du personnage : tout se vise du point au milieu de l'écran (scripts/vue3d/visee_3d.gd).
func par_ses_yeux() -> bool:
	return _en_3d() and partie.par_ses_yeux()


func _visee() -> RefCounted:
	return partie.vue3d.regard.visee


func _vue_haute() -> bool:
	return partie != null and partie.get("vue_haute") == true


func _process(_delta: float) -> void:
	_placer_croix()
	_suivre_releve(_delta)
	_suivre_etiquette()
	if _phrase.visible:
		_placer_phrase()
	_suivre_alertes()
	_suivre_bandeau()
	var roue := _onglet_maj.get_global_rect()
	_butin.suivre(_delta, Vector2(roue.position.x - 2, roue.end.y + 3), _panneau != null)
	# les jauges bougent lentement : les redessiner 10 fois par seconde suffit
	if Engine.get_process_frames() % 6 == 0:
		_suivre_chutes()
		_besoins.queue_redraw()
	if partie == null or partie.humain == null or partie.monde == null:
		return
	var avec_camp: bool = "camp" in partie and partie.camp != null
	if Engine.get_process_frames() % 15 == 0:
		_bouton_camp.visible = avec_camp
		_bouton_carte.visible = _atlas() != null
	_suivre_placement(avec_camp)
	_faire_signe()
	# la barre laisse la place aux fenêtres et à la pose d'un bâtiment, sauf au sac, qu'elle prolonge
	barre.visible = not _placement.visible and not outils.actif and not trace.actif and (_panneau == null or _panneau_nom in ["sac", "creatif"])
	_bouton_tri.visible = _tri_utile and not par_ses_yeux() and _panneau == null and not _placement.visible and not _vue_haute()
	_suivre_anneau()
	if _vue_haute():
		barre.visible = false
		_bouton_agir.visible = false
		_bouton_saut.visible = false
		_suivre_plan()
		return
	if avec_camp:
		_suivre_plan()
	var h: Node = partie.humain
	# chercher l'objet à portée parcourt les objets voisins : 7 à 8 fois par seconde suffit
	if Engine.get_process_frames() % (3 if par_ses_yeux() else 8) == 1 or (_proche != null and not is_instance_valid(_proche)):
		_proche = partie.objet_a_portee(h)
	var proche: Node = _proche
	if _cible and (not is_instance_valid(_cible) or not _cible.est_interactif() or h.cible_objet != _cible):
		_cible = null
	var montre: Node = _cible if _cible else proche
	if montre != _selection:
		if is_instance_valid(_selection):
			_selection.selectionne = false
		_selection = montre
		if _selection:
			_selection.selectionne = true
	# le bouton reste sous le doigt qui le tient, même entre deux objets
	var a_manger := _vivre_a_manger()
	var yeux := par_ses_yeux()
	_bouton_agir.visible = (_selection != null or a_manger or _bouton_agir.is_pressed()) and _panneau == null and not trace.actif \
		and not (yeux and not _bouton_agir_tactile)      # à la souris, le point du milieu le dit déjà
	_suivre_bouton_outil(yeux)
	_bouton_saut.visible = _bouton_agir_tactile and Donnees.lisse and _panneau == null and not trace.actif
	_icone_bouton_agir(Etat.en_main() if a_manger else "")
	_agir_maintenu(_delta)
	# Pas de texte sur l'écran de jeu : l'objet visé brille et le bouton d'action apparaît.
	# Ce qu'il faut savoir s'apprend en essayant (carnet d'astuces).


# ------------------------------------------------------------------ entrées
func _input(event: InputEvent) -> void:
	if _clic_tenu and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_clic_tenu = false
	if _en_3d() and partie.vue3d.regard.entree(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse:
		_pointeur = event.position
		_souris = event.device != InputEvent.DEVICE_ID_EMULATION
	if _glisse_plan and event is InputEventMouseButton and not event.pressed:
		_glisse_plan = false
	# doigt ou bouton relâché au-dessus d'un élément de l'interface (carte du guide, barre…) : la
	# marche vers le doigt s'arrête quand même (sinon le personnage suivait le pointeur sans fin)
	if _maintien and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and not event.pressed and partie and partie.humain:
		_maintien = false
		partie.relacher()
	if event is InputEventScreenTouch and event.pressed:
		_etiquette_au_toucher()
	# un doigt sur l'écran d'un PC tactile : le bouton d'action prend sa taille de pouce
	if event is InputEventScreenTouch and not _bouton_agir_tactile and _bouton_agir:
		_taille_bouton_agir(true)
		_taille_barre(true)
		_maj_infobulles()


## En 3D, le bouton droit ou la molette tenus font tourner la caméra ; un clic droit sans bouger se sert de la main.
var _vue_tournee := 0.0


## D'en haut, le bouton droit tenu fait tourner la cité ; un clic droit sans bouger pose l'outil.
func _tourner_d_en_haut(event: InputEvent) -> bool:
	if _panneau != null or commandement.actif:
		return false
	if event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		_vue_tournee += event.relative.length()
		if _vue_tournee > 6.0:
			partie.vue3d.tourner_camera(event.relative)
		return true
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		if event.pressed:
			_vue_tournee = 0.0
		elif _vue_tournee <= 6.0 and event.button_index == MOUSE_BUTTON_RIGHT:
			vue_cite.choisir("")
		return true
	return false


func _tourner_la_vue(event: InputEvent) -> bool:
	if _panneau != null or _anneau != null:
		return false
	if event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		_vue_tournee += event.relative.length()
		if _vue_tournee > 6.0:
			partie.vue3d.tourner_camera(event.relative)
		return true
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		if event.pressed:
			_vue_tournee = 0.0
		elif _vue_tournee <= 6.0 and event.button_index == MOUSE_BUTTON_RIGHT:
			utiliser_main()
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if partie == null or partie.humain == null:
		return
	# écran Commandes : la prochaine touche pressée devient celle de l'action choisie
	if _capture != "" and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode != KEY_ESCAPE:
			Donnees.redefinir_touche(_capture, OS.get_keycode_string(event.keycode))
			_maj_infobulles()
		_capture = ""
		get_viewport().set_input_as_handled()
		_remplir(null)
		return
	if _entree_zoom(event):
		get_viewport().set_input_as_handled()
		return
	if _entree_placement(event):
		get_viewport().set_input_as_handled()
		return
	if trace.entree(event):
		get_viewport().set_input_as_handled()
		return
	if outils.entree(event):
		get_viewport().set_input_as_handled()
		return
	if _vue_haute() and partie.monde.en_3d() and _tourner_d_en_haut(event):
		return
	if _vue_haute() and (commandement.entree(event) or vue_cite.entree(event)):
		get_viewport().set_input_as_handled()
		return
	if partie.monde.en_3d() and _tourner_la_vue(event):
		get_viewport().set_input_as_handled()
		return
	# clic droit : se servir de ce qu'on a en main
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed \
			and _panneau == null and _anneau == null:
		utiliser_main()
		get_viewport().set_input_as_handled()
		return
	# Toucher le sol et garder le doigt posé : l'humain marche vers le doigt, et s'arrête au relâché.
	# Toucher un objet : l'humain y va et agit.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _anneau != null:
			fermer_taches()
			get_viewport().set_input_as_handled()
			return
		if event.pressed and _panneau == null and nom_de_jauge(event.position / float(Donnees.ECHELLE_ART)) != "":
			get_viewport().set_input_as_handled()      # on lit une icône du haut, on ne vise pas la carte derrière
			return
		if event.pressed and _panneau == null and guide and guide.sur_la_carte(event.position):
			guide.relire()
			get_viewport().set_input_as_handled()
			return
		if _panneau == null and Etat.vivant and _en_3d() and partie.vue3d.regard.au_doigt(event):
			get_viewport().set_input_as_handled()
			return
		if par_ses_yeux() and partie.vue3d.regard.tenue():
			_clic_tenu = event.pressed and _panneau == null and Etat.vivant
			if _clic_tenu:
				_visee().appuyer("outil")
			get_viewport().set_input_as_handled()
			return
		if event.pressed and _panneau == null and Etat.vivant:
			_maintien = partie.toucher_monde(_point_du_monde(event.position))
			get_viewport().set_input_as_handled()
		elif not event.pressed and _maintien:
			_maintien = false
			partie.relacher()
		return
	if event is InputEventMouseMotion and _panneau == null and _en_3d() and partie.vue3d.regard.au_doigt(event):
		return
	if event is InputEventMouseMotion and _maintien:
		partie.glisser(_point_du_monde(event.position))
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.is_action("menu"):
		if _panneau != null and _panneau_nom != "defaite":
			fermer_panneau()
		elif _panneau == null:
			basculer("menu")
	elif _panneau_nom == "defaite":
		return
	elif event.is_action("arbre"):
		basculer("arbre")
	elif event.is_action("fabriquer"):
		basculer("fabriquer")
	elif event.is_action("aide"):
		basculer("aide")
	elif event.is_action("inventaire"):
		basculer("sac")
	elif event.is_action("carte"):
		if _atlas() != null:
			basculer("carte")
	elif event.is_action("tribu"):
		basculer("tribu")
	elif event.is_action("livre"):
		basculer("livre")
	elif event.is_action("tri"):
		if _tri_utile:
			basculer("tri")
	elif event.is_action("camp"):
		if _bouton_camp.visible:
			basculer("camp")
	elif _panneau != null:
		return
	elif Etat.invite and ["suivant", "vitesse", "pause_jeu", "sauver_vite", "charger_vite"].any(func(a): return event.is_action(a)):
		Etat.refuser(_ensemble().message("a_l_hote"))
	elif _en_3d() and InputMap.has_action("yeux") and event.is_action("yeux") and not partie.vue3d.regard.obligatoire():
		partie.vue3d.regard.choisir_yeux(not partie.vue3d.regard.veut_yeux())
	elif _en_3d() and Etat.creatif and InputMap.has_action("camera_libre") and event.is_action("camera_libre"):
		_basculer_camera_libre()
	elif InputMap.has_action("sauter") and event.is_action("sauter"):
		_sauter()
		get_viewport().set_input_as_handled()
	elif event.is_action("agir") and _vivre_a_manger():
		utiliser_main()
	elif event.physical_keycode >= KEY_1 and event.physical_keycode < KEY_1 + Etat.emplacements().size():
		# rangée des chiffres, par la place de la touche (sur un clavier français, elle écrit & é " …)
		Etat.choisir_case(Etat.emplacements()[event.physical_keycode - KEY_1])
	elif event.is_action("agir") and par_ses_yeux():
		_visee().appuyer("main")
	elif event.is_action("agir"):
		if _selection != null and is_instance_valid(_selection) and _selection.has_method("verifier"):
			_montrer_outil(_selection.verifier())
		if not _retenir_entree():
			partie.agir_le_plus_proche()
	elif event.is_action("zoom_plus"):
		partie.zoomer(1)
	elif event.is_action("zoom_moins"):
		partie.zoomer(-1)
	elif event.is_action("suivant"):
		partie.selectionner_suivant()
		maj_tribu()
	elif event.is_action("boire"):
		boire()
		get_viewport().set_input_as_handled()
	elif event.is_action("utiliser"):
		utiliser_main()
	elif event.is_action("vitesse"):
		partie.changer_vitesse()
		_maj_vitesse()
	elif event.is_action("pause_jeu"):
		get_tree().paused = not get_tree().paused
		if _ensemble() != null:
			_ensemble().en_pause = get_tree().paused
		Etat.dire(Langue.t("Pause") if get_tree().paused else Langue.t("Reprise"))
	elif event.is_action("sauver_vite"):
		partie.sauvegarder(true)
	elif event.is_action("charger_vite"):
		partie.charger()


# ------------------------------------------------------------------ placer un bâtiment
## Ce point du monde est-il à l'écran ?
func montre_point(p: Vector2) -> bool:
	return get_viewport().get_visible_rect().has_point(partie.monde.vers_ecran(p))


var _tourne_depuis := 0.0         # le bouton « tourner » est tenu depuis ce temps, en crans
var _pose_ici := Vector2.INF      # mode créatif : le clic qui vient de poser, dans le monde


const ECART_REPOSE := 12.0        # en unités du monde


func a_la_souris() -> bool:
	return _souris


## Le plan fantôme paraît tout de suite sous la souris.
func debut_placement() -> void:
	_glisse_plan = false
	_pose_ici = Vector2.INF
	_suivre_placement(true)


## Entrées pendant le placement d'un bâtiment (demande d'Axel du 22/12). Souris : clic gauche pour
## poser, clic droit pour annuler. Doigt : il glisse le plan ; les boutons valident ou annulent.
## Échap annule dans les deux cas. Renvoie vrai si l'évènement est pris.
func _entree_placement(event: InputEvent) -> bool:
	if _panneau != null or not ("placement" in partie) or partie.placement.is_empty():
		return false
	if event is InputEventKey and event.pressed and not event.echo and event.is_action("menu"):
		partie.annuler_placement()
		return true
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_R and partie.se_tourne():
		partie.tourner_placement(-1 if event.shift_pressed else 1)
		return true
	if event is InputEventMouseButton and event.pressed and not event.is_command_or_control_pressed() and partie.se_tourne() \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		partie.tourner_placement(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		return true
	if par_ses_yeux():
		return _poser_des_yeux(event)
	if event is InputEventMouseMotion:
		if _glisse_plan:
			partie.deplacer_placement(_point_du_monde(event.position) + _prise_plan)
		return true
	if not (event is InputEventMouseButton) or not event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return false
	if not event.pressed:
		return true
	if event.button_index == MOUSE_BUTTON_RIGHT:
		partie.annuler_placement()
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		partie.deplacer_placement(_pied_sous(event.position))
		var plan: Node2D = partie.placement["fantome"]
		partie.valider_placement()
		if not partie.placement.is_empty() and partie.placement["fantome"] != plan:
			_pose_ici = _point_du_monde(event.position)
			_suivre_placement(true)
	else:
		# le doigt posé sur le plan l'attrape là où il est ; ailleurs, le plan le rejoint
		var p := _point_du_monde(event.position)
		var sur_le_plan: bool = not partie.placement["fantome"] is Pont and partie.rect_placement().grow(12.0).has_point(p)
		_prise_plan = (partie.placement["pos"] if sur_le_plan else _pied_sous(event.position)) - p
		_glisse_plan = true
		partie.deplacer_placement(p + _prise_plan)
	return true


## Par ses yeux, le plan est au bout du regard : clic gauche ou la touche d'action le posent, clic droit l'annule. Au doigt,
## glisser tourne la tête et les boutons valident.
func _poser_des_yeux(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo and event.is_action("agir"):
		_valider_des_yeux()
		return true
	if not (event is InputEventMouseButton) or not event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] or not partie.vue3d.regard.tenue():
		return false
	if event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		partie.annuler_placement()
	elif event.pressed:
		_valider_des_yeux()
	return true


func _valider_des_yeux() -> void:
	partie.deplacer_placement(_pied_sous(_visee().milieu()))
	var plan: Node2D = partie.placement["fantome"]
	partie.valider_placement()
	if not partie.placement.is_empty() and partie.placement["fantome"] != plan:      # en créatif, le suivant attend qu'on regarde ailleurs
		_pose_ici = _visee().place_du_plan(_visee().milieu())
		_suivre_placement(true)


## Où est le pied du plan pour que son dessin soit centré sur ce point de l'écran.
func _pied_sous(ecran: Vector2) -> Vector2:
	if par_ses_yeux():
		var v: Vector2 = _visee().place_du_plan(ecran)
		return v if partie.placement["fantome"] is Pont or RoueAEau.suit(partie.monde, partie.placement["recette"]) \
			else v - partie.coeur_placement() if partie.se_tourne() else v + Vector2(0, partie.rect_placement().size.y / 2.0)
	if partie.placement["fantome"] is Pont or RoueAEau.suit(partie.monde, partie.placement["recette"]):
		return _point_du_monde(ecran)
	if partie.placement["tour"] != 0.0:
		return _point_du_monde(ecran) - partie.coeur_placement()
	return _point_du_monde(ecran) + Vector2(0, partie.rect_placement().size.y / 2.0)


## À chaque image : le plan suit la souris (même immobile, quand c'est la caméra qui bouge), et les
## boutons suivent le plan au doigt. À la souris, seule reste la croix, en bas au centre.
func _suivre_placement(avec_camp: bool) -> void:
	_placement.visible = avec_camp and not partie.placement.is_empty() and _panneau == null
	if not _placement.visible:
		_glisse_plan = false
		return
	var yeux := par_ses_yeux()
	if yeux:
		partie.deplacer_placement(_pied_sous(_visee().milieu()))
	elif _souris:
		partie.deplacer_placement(_pied_sous(_pointeur))
	else:
		partie.deplacer_placement(partie.placement["pos"])
	# ce qu'on vient de poser se voit : le plan suivant ne reparaît que si la souris s'en écarte
	if _pose_ici != Vector2.INF and (_visee().place_du_plan(_visee().milieu()) if yeux else _point_du_monde(_pointeur)).distance_to(_pose_ici) > ECART_REPOSE:
		_pose_ici = Vector2.INF
	var cache := (_souris or yeux) and _pose_ici != Vector2.INF
	partie.placement["fantome"].visible = not cache
	partie.placement["zone"].visible = not cache
	var ok: bool = partie.placement["ok"] or cache
	var cote := float(Donnees.camp.get("placement", {}).get("bouton_souris" if _souris else "bouton_doigt", 24))
	for nom in _placement_boutons:
		_placement_boutons[nom].custom_minimum_size = Vector2(cote, cote)
	_placement_boutons["confirmer"].visible = not _souris
	_placement_boutons["confirmer"].modulate.a = 1.0 if ok else 0.45
	var tourne: bool = partie.se_tourne() and not cache
	_placement_boutons["tourner"].visible = tourne
	if tourne and _placement_boutons["tourner"].button_pressed:
		_tourne_depuis += get_process_delta_time()
		var cran := 1.0 / float(Donnees.camp["placement"]["crans_par_s"])
		if _tourne_depuis >= cran:
			_tourne_depuis -= cran
			partie.tourner_placement(1)
	_placement_raison.text = str(partie.placement.get("raison", "")) if not ok else Langue.t("Molette ou R : tourner") if tourne and _souris else ""
	_placement_raison.visible = _placement_raison.text != ""
	_montrer_longueur()
	_placement.size = _placement.get_combined_minimum_size()
	var ecran := _taille_ecran()
	var p := Vector2(ecran.x / 2.0, ecran.y - 62.0)
	if not _souris and not yeux:
		var r: Rect2 = partie.monde.rect_ecran(partie.rect_placement())
		p = Vector2(r.get_center().x, r.end.y) / float(Donnees.ECHELLE_ART) + Vector2(0, 6)
		if p.y + _placement.size.y > ecran.y - 4.0:      # plus la place dessous : au-dessus du plan
			p.y = r.position.y / float(Donnees.ECHELLE_ART) - _placement.size.y - 6.0
	# la croix ne bouge pas quand la raison du refus change à sa droite (la souris la ratait)
	p.x -= cote / 2.0 if _souris and not yeux else _placement.size.x / 2.0
	_placement.position = p.clamp(Vector2(4, 4), (ecran - _placement.size - Vector2(4, 4)).max(Vector2(4, 4))).round()


## Le point p de l'écran est-il sur un bouton du plan (valider, annuler) ?
func sur_bouton_du_plan(p: Vector2) -> bool:
	return _placement.visible and _placement_boutons.values().any(func(b):
		return b.visible and (b.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, b.size)).has_point(p))


## Un pont dit sa longueur et son prix pendant qu'on cherche où le jeter : vert si on a déjà tout.
func _montrer_longueur() -> void:
	var m := int(partie.placement.get("metres", 0))
	_placement_prix.visible = m > 0
	if m <= 0:
		return
	var r: Dictionary = partie.placement["recette"]
	var cout: Dictionary = {} if Etat.creatif else Pont.recette(r, m)["cout"]
	var cle := "%d %s" % [m, Etat.inventaire.hash()]
	if cle == _placement_cle and _placement_prix.get_child_count() > 0:
		return
	_placement_cle = cle
	for e in _placement_prix.get_children():
		_placement_prix.remove_child(e)
		e.queue_free()
	var fond := PanelContainer.new()
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fond.add_theme_stylebox_override("panel", _placement_raison.get_theme_stylebox("normal"))
	_placement_prix.add_child(fond)
	var rang := HBoxContainer.new()
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_theme_constant_override("separation", 6)
	fond.add_child(rang)
	var l := Label.new()
	l.text = str(Pont.conf()["textes"]["longueur"]) % m
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	rang.add_child(l)
	for id in cout:
		_rangee_ressources(rang, {id: cout[id]}, "vegetation_5" if Etat.disponible(str(id)) >= int(cout[id]) else "ocre_rouge_4")


## Point du monde sous un évènement : sa propre position, pas celle du pointeur (un deuxième doigt
## touche ailleurs que le premier, resté sur la manette).
func _point_du_monde(p: Vector2) -> Vector2:
	if trace.actif and par_ses_yeux():
		return _visee().sol_vise(p)
	# qui trace une rue ou une enceinte vise le sol, même devant une maison
	var viser: bool = partie.placement.is_empty() and not trace.actif and not (partie.vue_haute and vue_cite.outil not in ["", "effacer", "deplacer"])
	return partie.monde.vers_monde(p, viser)


## La molette seule choisit la case de la barre d'inventaire.
## Zoom de la caméra : Ctrl + molette (un cran = un niveau), pincement à deux doigts (zoom libre, calé sur
## le niveau le plus proche au relâché), pincement du pavé tactile. Renvoie vrai si l'évènement est pris.
func _entree_zoom(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.index == 0:      # premier doigt : aucun autre n'est posé (oubli d'un relâché)
				_doigts.clear()
			_doigts[event.index] = event.position
		else:
			_doigts.erase(event.index)
		if event.pressed and _doigts.size() == 2 and _panneau == null:
			# deuxième doigt : on zoome, et le personnage cesse de suivre le premier doigt
			var p: Array = _doigts.values()
			_pincement = true
			_glisse_plan = false
			vue_cite.lacher()
			commandement._lacher()
			trace.lacher()
			_pince_ecart = maxf(1.0, (p[0] as Vector2).distance_to(p[1]))
			_pince_zoom = partie.zoom_actuel()
			if _maintien:
				_maintien = false
				partie.relacher()
			return true
		if _pincement and _doigts.size() < 2:
			_pincement = false
			partie.zoom_aimanter()
			return true
		return false
	if event is InputEventScreenDrag and _pincement:
		_doigts[event.index] = event.position
		if partie.monde.en_3d():
			partie.vue3d.tourner_camera(event.relative * 0.5)      # deux doigts glissés ensemble : la caméra tourne
		if _doigts.size() >= 2:
			var p: Array = _doigts.values()
			partie.zoom_libre(_pince_zoom * (p[0] as Vector2).distance_to(p[1]) / _pince_ecart)
		return true
	if _panneau != null:
		return false
	if event is InputEventMouseButton and event.pressed and (event.is_command_or_control_pressed() or not partie.se_tourne()) \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var haut: bool = event.button_index == MOUSE_BUTTON_WHEEL_UP
		if event.is_command_or_control_pressed() or _vue_haute():
			partie.zoomer(1 if haut else -1)
		elif Time.get_ticks_msec() - _molette_ms >= int(Donnees.molette.get("delai_ms", 45)):
			_molette_ms = Time.get_ticks_msec()
			Etat.case_suivante(-1 if haut else 1)
		return true
	if event is InputEventMagnifyGesture:
		_geste *= event.factor
		if _geste > 1.25 or _geste < 0.8:
			partie.zoomer(1 if _geste > 1.0 else -1)
			_geste = 1.0
		return true
	# pendant un pincement, le premier doigt ne commande plus la marche
	if _pincement and (event is InputEventMouseButton or event is InputEventMouseMotion):
		return true
	return false


# ------------------------------------------------------------------ panneaux
func basculer(nom: String) -> void:
	# mode créatif : le sac s'ouvre sur tout ce qui existe, les bâtiments en sont une partie
	if Etat.creatif and nom == "sac":
		nom = "creatif"
	if not (nom in ["arbre", "fabriquer", "livre", "menu", "aide", "commandes", "langue", "sac", "camp", "maj", "carte", "tribu", "ensemble", "metiers", "regne", "expeditions", "succession", "perils", "bataille", "voisins", "port", "transports", "courant", "vapeur", "espace", "tri", "creatif"]):
		return
	# la cité née, le bouton Bâtiments montre la ville d'en haut ; de là, il ouvre les grands bâtiments
	if nom == "camp" and _panneau_nom != "camp" and not _vue_haute() and not _chez_soi() and partie.monde.get("cite") != null and partie.monde.cite.existe():
		if _panneau != null:
			fermer_panneau()
		partie.ouvrir_vue_haute()
		return
	if Etat.creatif and nom == "camp" and not _chez_soi():      # chez soi, la fenêtre de la maison
		if _panneau_nom != "creatif" or creatif.onglet != "batiments":
			creatif.onglet = "batiments"
			_ouvrir("creatif")
			return
		nom = "creatif"
	if _panneau_nom == nom:
		fermer_panneau()
	else:
		if nom == "livre":
			_livre_retour = []
			# ouvert sur ce qui est nouveau : une recette trouvée, sinon une ressource débloquée
			# sinon au sommaire de la partie lue la dernière
			_page_livre = {"ressources": "", "batiments": ""}
			if _recettes_neuves.is_empty():
				_chapitre_recettes = ""
			if not _recettes_neuves.is_empty():
				_partie_livre = "recettes"
			elif not Repertoire.neuves().is_empty():
				_partie_livre = "ressources"
				_page_livre["ressources"] = str(Repertoire.neuves()[-1])
		_ouvrir(nom)


## Touche « retour » d'Android (project.godot : quit_on_go_back=false) : elle ferme la fenêtre ouverte,
## sinon ouvre les Réglages (tuile Quitter) au lieu de couper la partie d'un coup, comme Échap sur PC.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or partie == null or not visible:
		return
	if _anneau != null:
		fermer_taches()
	elif _panneau != null and _panneau_nom != "defaite":
		fermer_panneau()
	elif _panneau == null:
		basculer("menu")


func fermer_panneau() -> void:
	if _parle_a != null:
		if partie != null and partie.monde != null and partie.monde.get("ames") != null:
			partie.monde.ames.quitter_joueur(_parle_a)
		_parle_a = null
	if _panneau:
		Sons.interface("fermer")
	if _panneau and _panneau_nom == "sac":
		_animer_fermeture_sac(_panneau)
	elif _panneau:
		_panneau.queue_free()
	_panneau = null
	_panneau_nom = ""
	Etat.cite_sert = false
	_survoler_savoir("")
	_retirer_croix()
	_pauser(false)


func _ensemble() -> Node:
	return partie.ensemble if partie != null and "ensemble" in partie else null


## Une fenêtre arrête le temps, sauf à plusieurs : seule compte alors la pause de l'hôte.
func _pauser(ouverte: bool) -> void:
	var e := _ensemble()
	get_tree().paused = e.en_pause if e != null and e.actif() else ouverte


## La fenêtre « Jouer ensemble », ouverte d'elle-même quand on arrive par un lien.
func montrer_ensemble() -> void:
	_ouvrir("ensemble")


func _ouvrir(nom: String, arg = null) -> void:
	_habiller_theme(_theme)
	if _panneau:
		_panneau.queue_free()
	if _panneau_nom == "":
		Sons.interface("ouvrir")
	# l'arbre se rouvre où on l'a laissé quand on revient d'un savoir ; sinon, là où en est le joueur
	if _panneau_nom == "arbre" and is_instance_valid(_arbre):
		_vue_arbre = _arbre.vue()
	elif not (_panneau_nom in ["savoir", "fiche"]):
		_vue_arbre = {}
	_survoler_savoir("")
	_arbre = null
	_panneau_nom = nom
	_panneau_arg = arg
	_reserve_defile = {}
	_panneau = PanelContainer.new()
	_panneau.set_anchors_preset(Control.PRESET_CENTER)
	# l'atelier et l'arbre (plein écran, cadre de branches) et le livre (couverture ornée) n'ont pas de cadre de cuir
	if nom in ["fabriquer", "livre"] or (nom == "arbre" and not _habillage().is_empty()):
		_panneau.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	elif nom == "sac":
		_panneau.add_theme_stylebox_override("panel", _style_sac())
		_sac_defile = 0
		_sac_rebut = 0
		_panneau.modulate.a = 0.0      # invisible le temps d'être mis en place, puis jaillit du sac
	_racine.add_child(_panneau)
	if not (nom in ["fabriquer", "livre"]) and not (nom == "arbre" and not _habillage().is_empty()):
		var p := _panneau
		p.resized.connect(func(): _cuire_panneau(p))
	_pauser(true)
	_remplir(arg)
	_poser_croix()
	if nom == "sac":
		_animer_ouverture_sac()


## Fenêtres sans croix : la défaite se quitte seulement en choisissant comment repartir.
const SANS_CROIX := ["defaite"]


## Pose la croix rouge en haut à droite de la fenêtre qui vient de s'ouvrir : toujours la même,
## toujours au même coin, assez grande pour le doigt (26 unités de zone de toucher pour 18 de dessin).
func _poser_croix() -> void:
	_retirer_croix()
	if _panneau_nom in SANS_CROIX:
		return
	var c := TextureButton.new()
	c.name = "CroixFermer"
	c.texture_normal = Donnees.texture("ui/fermer_croix.png")
	c.texture_pressed = Donnees.texture("ui/fermer_croix_presse.png")
	c.texture_hover = c.texture_normal
	c.ignore_texture_size = true
	c.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
	c.custom_minimum_size = Vector2.ONE * au_doigt(26)
	c.size = c.custom_minimum_size
	c.focus_mode = Control.FOCUS_NONE
	c.tooltip_text = Langue.t("Fermer")
	c.pressed.connect(_clic_croix)
	_racine.add_child(c)    # au-dessus de la fenêtre (ajoutée juste avant)
	_croix = c
	_placer_croix()


func _clic_croix() -> void:
	fermer_panneau()


func _retirer_croix() -> void:
	if is_instance_valid(_croix):
		_croix.queue_free()
	_croix = null


## La croix suit le coin haut droit de la fenêtre (qui se met en place, s'agrandit ou s'anime),
## posée sur l'ornement du coin, et ne sort jamais de l'écran.
func _placer_croix() -> void:
	if not is_instance_valid(_croix):
		return
	if not is_instance_valid(_panneau):
		_retirer_croix()
		return
	var ecran := _taille_ecran()
	var coin := Vector2(_panneau.position.x + _panneau.size.x * _panneau.scale.x, _panneau.position.y)
	var retrait := Vector2(-16, 16) if _plein_ecran() else Vector2(-8, 8)
	var centre := coin + retrait
	var demi := _croix.size / 2
	centre.x = clampf(centre.x, demi.x + 2, ecran.x - demi.x - 2)
	centre.y = clampf(centre.y, demi.y + 2, ecran.y - demi.y - 2)
	_croix.position = (centre - demi).round()
	_croix.modulate.a = _panneau.modulate.a


func _rafraichir_panneau() -> void:
	if _panneau and _panneau_nom in ["arbre", "sac"]:
		_remplir(null)
	elif _panneau and _panneau_nom == "savoir":
		_remplir(_panneau_arg)


func _remplir(arg) -> void:
	if _panneau == null:       # fermée avant que son contenu, demandé en différé, ne soit refait
		return
	Etat.cite_sert = partie.gouverne() and _panneau_nom in ["poste", "fabriquer", "livre"]
	_survoler_savoir("")
	# la fenêtre des métiers se refait à chaque « + » : sa liste reste où elle en était
	var garde := 0
	for c in _panneau.get_children():
		if _panneau_nom == "metiers" and c is Defile:
			garde = c.scroll_vertical
		c.queue_free()
	var boite := VBoxContainer.new()
	boite.add_theme_constant_override("separation", 3)
	_panneau.add_child(boite)
	if _panneau_nom == "arbre" and is_instance_valid(_arbre):
		_vue_arbre = _arbre.vue()      # la fenêtre se redessine : la vue ne bouge pas
	match _panneau_nom:
		"arbre":
			_remplir_arbre(boite)
		"fabriquer":
			_remplir_fabriquer(boite)
		"livre":
			_remplir_livre(boite)
		"points":
			_remplir_points(boite)
		"fiche":
			_remplir_fiche(boite, arg)
		"savoir":
			_remplir_savoir(boite, arg)
		"menu":
			_remplir_menu(boite)
		"aide":
			_remplir_aide(boite)
		"commandes":
			_remplir_commandes(boite)
		"langue":
			_remplir_langue(boite)
		"maj":
			_remplir_mises_a_jour(boite)
		"deuil":
			_remplir_deuil(boite, arg)
		"nouvelle":
			_remplir_nouvelle(boite)
		"defaite":
			_remplir_defaite(boite, arg)
		"sac":
			_remplir_sac(boite)
		"camp":
			_remplir_camp(boite)
		"metiers":
			vue_cite.remplir_metiers(boite)
		"regne", "expeditions", "succession":
			FenetreRegne.new(self).remplir(boite, _panneau_nom)
		"perils":
			FenetrePerils.new(self).remplir(boite)
		"bataille":
			FenetreBataille.new(self).remplir(boite, _panneau_arg)
		"voisins":
			FenetreVoisins.new(self).remplir(boite, _panneau_arg)
		"port":
			FenetrePort.new(self).remplir(boite, _panneau_arg)
		"transports":
			FenetreTransports.new(self).remplir(boite, _panneau_arg)
		"espace":
			FenetreEspace.new(self).remplir(boite, _panneau_arg)
		"courant", "vapeur":
			FenetreEnergie.new(self, _panneau_nom).remplir(boite, _panneau_arg)
		"carte":
			_remplir_carte(boite)
		"tribu":
			_remplir_tribu(boite)
		"ensemble":
			_remplir_ensemble(boite)
		"tri":
			_remplir_tri(boite)
		"creatif", "monde_creatif":
			creatif.remplir(boite, _panneau_nom)
		"echange":
			_remplir_echange(boite, arg)
		"poste":
			_remplir_poste(boite, arg)
		"bete":
			if is_instance_valid(arg):
				FenetreBete.new(self, arg).remplir(boite)
			else:
				fermer_panneau()
		"causerie":
			if arg != null and is_instance_valid(arg.n):
				FenetreCauserie.new(self, arg).remplir(boite)
			else:
				fermer_panneau()
		"reserve":
			_remplir_reserve(boite, arg)
		"ratelier":
			_remplir_ratelier(boite, arg)
		"ascenseur":
			var asc := preload("res://scripts/fenetre_ascenseur.gd").new()
			boite.add_child(asc)
			asc.construire(self)
	_panneau.reset_size()
	await get_tree().process_frame
	if not is_instance_valid(_panneau) or not is_instance_valid(boite):
		return
	_panneau.reset_size()
	var vp := _taille_ecran()
	if _panneau_nom in ["sac", "creatif"]:
		vp.y -= barre.hauteur()      # le sac s'ouvre au-dessus de la barre d'inventaire
	var place := vp
	# une fenêtre plus grande que l'écran défile au lieu de déborder (petit écran, fenêtre réduite)
	var marge := Vector2(8, 8)   # (l'atelier, lui, occupe exactement tout l'écran)
	# trop large : la fenêtre entière est réduite pour tenir en largeur (rien de coupé à droite),
	# la hauteur qui dépasse encore défile
	_panneau.scale = Vector2.ONE
	if _panneau_nom == "livre" or _panneau_nom in AGRANDIES or _panneau_nom in ELARGIES:
		if _panneau_nom in ELARGIES:
			_panneau.scale *= minf(grossissement(_panneau.size), agrandi_au_doigt())
		else:
			_panneau.scale *= grossissement(_panneau.size) if _panneau_nom == "livre" else _agrandi_sans_couper(_panneau.size)
		if _panneau.scale.x > 1.0:
			_panneau.theme = _theme_net(_panneau.scale.x)
		vp /= _panneau.scale
		marge = Vector2.ZERO if _barre_tactile else marge
	if not _plein_ecran() and _panneau_nom != "sac" and _panneau.size.x > vp.x - marge.x:
		var k := (vp.x - marge.x) / _panneau.size.x
		_panneau.scale *= k
		vp = vp / k
		marge = marge / k
	if not _plein_ecran() and (_panneau.size.x > vp.x - marge.x or _panneau.size.y > vp.y - marge.y):
		# mesuré sur les besoins : la taille du contenu date encore d'avant la remise en place
		var contenu := boite.get_combined_minimum_size()
		var cadre := _panneau.get_combined_minimum_size() - contenu
		contenu = contenu.max(_panneau.size - cadre)
		var defile := Defile.new()
		defile.custom_minimum_size = Vector2(minf(contenu.x, vp.x - marge.x - cadre.x), minf(contenu.y, vp.y - marge.y - cadre.y))
		_panneau.remove_child(boite)
		defile.add_child(boite)
		_panneau.add_child(defile)
		_panneau.reset_size()
		await get_tree().process_frame
		if not is_instance_valid(_panneau):
			return
		_panneau.reset_size()
		if garde > 0 and is_instance_valid(defile):
			defile.scroll_vertical = garde
	if _plein_ecran():
		_panneau.position = Vector2.ZERO     # plein écran, collé au coin : rien ne dépasse ni ne manque
	else:
		_panneau.position = ((place - _panneau.size * _panneau.scale) / 2).round()


## Titre de fenêtre : centré, couleur d'os, souligné de la frise de l'âge.
func _titre(boite: Control, texte: String) -> void:
	var l := Label.new()
	l.text = texte
	l.add_theme_font_size_override("font_size", 16)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var h := _habillage()
	l.add_theme_color_override("font_color", Donnees.couleur(h.get("titre", "ciel_4")))
	boite.add_child(l)
	if h.has("fenetre_frise"):
		boite.add_child(_motif(h["fenetre_frise"], Vector2(0, 6)))


func _ligne(boite: Control, texte: String, couleur := "ciel_4", largeur := 300) -> Label:
	var l := Label.new()
	l.text = texte
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(largeur, 0)
	l.add_theme_color_override("font_color", _encre(couleur))
	l.add_theme_constant_override("line_spacing", -3)      # une phrase sur deux lignes reste une phrase
	boite.add_child(l)
	return l


func _bouton(boite: Control, texte: String, action: Callable, actif := true) -> Button:
	var b := Button.new()
	b.text = texte
	b.disabled = not actif
	b.custom_minimum_size = Vector2(0, 18)
	b.pressed.connect(action)
	boite.add_child(b)
	return b


var _arbre: Control = null         # la vue de l'arbre des savoirs, quand sa fenêtre est ouverte
var _survol: PanelContainer = null  # petite fenêtre « débloque » sous la souris, dans l'arbre
var _onglets: Dictionary = {}        # âge -> son onglet au-dessus de l'arbre
var _vue_arbre: Dictionary = {}     # où le joueur l'a laissée, le temps de lire un savoir


## Les panneaux qui occupent tout l'écran (collés au coin, jamais enveloppés d'un défilement).
func _plein_ecran() -> bool:
	return _panneau_nom == "fabriquer" or (_panneau_nom == "arbre" and not _habillage().is_empty())


## Habillage de l'arbre des savoirs : celui du dernier âge atteint qui en déclare un
## (data/technologies/branches.json, « ages[].interface »). L'interface change ainsi d'âge en âge.
func _habillage() -> Dictionary:
	var h: Dictionary = {}
	var age: Dictionary = {}
	for a in Donnees.ages:
		if a.has("interface") and (h.is_empty() or Technologies.age_atteint(a["id"])):
			h = a["interface"]
			age = a
	# étapes à l'intérieur de l'âge (l'âge du fer dans l'Antiquité) : « ages[].etapes »
	for e in Donnees.etapes_atteintes(age):
		h = h.duplicate()
		h.merge(e.get("interface", {}), true)
	return h


func _remplir_arbre(boite: Control) -> void:
	var h := _habillage()
	if h.is_empty():
		_remplir_arbre_sobre(boite)
		return
	# plein écran : terre, peau tendue au milieu, cadre de branches ligaturées
	var taille := _taille_ecran().ceil()
	var page := Control.new()
	page.custom_minimum_size = taille
	page.size = taille
	boite.add_child(page)
	var fond := TextureRect.new()
	fond.texture = Donnees.texture(h["arbre_fond"])
	fond.stretch_mode = TextureRect.STRETCH_TILE
	fond.size = taille
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(fond)
	var onglet := au_doigt(16)                 # hauteur de la rangée du haut
	var peau_r := Rect2(Vector2(14, onglet + 14), taille - Vector2(28, onglet + 26))
	var m: int = int(h.get("arbre_peau_marge", 20))
	var peau: TextureRect
	if h.has("arbre_paroi"):
		peau = _paroi_cuite(h["arbre_paroi"], peau_r.size)
	else:
		peau = cadre_cuit(h["arbre_peau"], m * Donnees.ECHELLE_ART, peau_r.size)
	peau.position = peau_r.position
	page.add_child(peau)
	# un fond uni au milieu de l'étoffe, pour lire les savoirs ; l'ornement reste autour
	var zone := Rect2(peau_r.position + Vector2(m, m) * 0.9, peau_r.size - Vector2(m, m) * 1.8)
	if h.has("arbre_champ"):
		var ch: Dictionary = h["arbre_champ"]
		var bande := Vector2(minf(ch["bandes"][0], peau_r.size.x * 0.11), ch["bandes"][1])
		var champ := cadre_cuit(ch["image"], int(ch["marge"]), (peau_r.size - bande * 2).floor())
		champ.name = "Champ"
		champ.position = (peau_r.position + bande).floor()
		page.add_child(champ)
		zone = Rect2(champ.position, champ.size).grow(-5)
	# motifs peints sur la peau, discrets, derrière l'arbre (main négative, animal…)
	for mo in h.get("arbre_motifs", []):
		var img := TextureRect.new()
		img.texture = Donnees.texture(mo["image"])
		var coin: Vector2 = Vector2(mo.get("coin", [0, 1])[0], mo.get("coin", [0, 1])[1])
		var marge := Vector2.ONE * float(h.get("arbre_motifs_marge", m * 1.3))
		img.position = (peau_r.position + marge + (peau_r.size - marge * 2 - img.texture.get_size()) * coin).round()
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(img)
	var cadre := cadre_cuit(h["arbre_cadre"], 12 * Donnees.ECHELLE_ART, taille, false)
	page.add_child(cadre)

	# en haut, sur la terre : l'icône des savoirs puis un onglet par âge (fermés tant qu'inatteints)
	var haut := HBoxContainer.new()
	haut.add_theme_constant_override("separation", 3)
	haut.position = Vector2(14, 9)
	page.add_child(haut)
	var icone := TextureRect.new()
	icone.texture = Donnees.texture("ui/icone_arbre.png")
	icone.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icone.tooltip_text = Langue.t("Savoirs")
	haut.add_child(icone)
	_onglets_ages(haut)
	# les points de savoir à dépenser, en étincelle et en nombre
	var pts := HBoxContainer.new()
	pts.add_theme_constant_override("separation", 1)
	pts.tooltip_text = Langue.t("Points de savoir : on les gagne en découvrant, on les dépense en touchant un « ? ».")
	var ic_pts := TextureRect.new()
	ic_pts.texture = Donnees.texture(str(Technologies.conf().get("icone", "ui/point_savoir.png")))
	ic_pts.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic_pts.mouse_filter = Control.MOUSE_FILTER_PASS
	pts.add_child(ic_pts)
	var n_pts := Label.new()
	n_pts.text = str(Technologies.points)
	n_pts.add_theme_font_size_override("font_size", 12)
	n_pts.add_theme_color_override("font_color", Donnees.couleur(h.get("titre", "sable_3")))
	pts.add_child(n_pts)
	haut.add_child(pts)
	# toucher les points dit comment en gagner ; le « ? » invite à le faire
	var aide_pts := TextureRect.new()
	aide_pts.texture = Donnees.texture("ui/plan_question.png")
	aide_pts.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	aide_pts.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	aide_pts.custom_minimum_size = Vector2(16, 14)
	aide_pts.mouse_filter = Control.MOUSE_FILTER_PASS
	pts.add_child(aide_pts)
	pts.name = "Points"
	au_toucher(pts, func(): _ouvrir("points"))

	# sur la peau : l'arbre, tout en longueur
	_poser_arbre(page, h, zone.size).position = zone.position
	# zoom et recentrage : en haut à droite, avant la croix, ou sur la peau quand l'écran est étroit
	var boutons := HBoxContainer.new()
	boutons.add_theme_constant_override("separation", 3)
	_boutons_vue(boutons, _arbre, Langue.t("Revenir où j'en suis"), Vector2.ONE * au_doigt(18))
	page.add_child(boutons)
	var place := boutons.get_combined_minimum_size()
	boutons.position = Vector2(taille.x - maxf(36, au_doigt(26) + 6) - place.x, 8)
	if boutons.position.x < haut.position.x + haut.get_combined_minimum_size().x + 6:
		boutons.position = zone.end - place


## L'arbre des savoirs dans la taille donnée, là où en est le joueur, ou là où il l'a laissé s'il
## revient d'un savoir.
func _poser_arbre(parent: Control, h: Dictionary, taille: Vector2) -> Control:
	_arbre = ScArbre.new()
	_arbre.habillage = h
	if h.has("arbre_champ"):
		var img := Donnees.texture(h["arbre_champ"]["image"]).get_image()
		if img.is_compressed():
			img.decompress()
		_arbre.champ = img.get_pixelv(img.get_size() / 2)
	_arbre.dessins = _dessins_debloque
	_arbre.custom_minimum_size = taille
	_arbre.agrandi = au_doigt(28) / 28.0
	_arbre.size = taille
	_arbre.construire()
	parent.add_child(_arbre)
	_arbre.bulle_touchee.connect(func(id): _ouvrir("savoir", id))
	_arbre.age_montre.connect(_montrer_onglet)
	_arbre.survol.connect(_survoler_savoir)
	_arbre.replacer(_vue_arbre)
	return _arbre


## Images de ce qu'un savoir débloque, pour la rangée sous son nom dans l'arbre.
var _cache_dessins: Dictionary = {}


func _dessins_debloque(id: String) -> Array:
	if not _cache_dessins.has(id):
		_cache_dessins[id] = Debloque.pour(id).map(_dessin_debloque).filter(func(t): return t != null)
	return _cache_dessins[id]


func _dessin_debloque(e: Dictionary) -> Texture2D:
	if e.has("recette"):
		return _icone_objet(e["recette"]["place_objet"], 13) if e["recette"].has("place_objet") else _icone_produit(e["recette"])
	if e.has("objet"):
		return _icone_objet(e["objet"], 13)
	return Donnees.texture(e["icone"]) if e["icone"] != "" else null


## Petite fenêtre au survol d'un savoir, appris ou à découvrir : ce qu'il débloque. Elle s'en va avec la souris.
func _survoler_savoir(id: String) -> void:
	if is_instance_valid(_survol):
		_survol.queue_free()
	_survol = null
	if id == "" or not is_instance_valid(_arbre):
		return
	var h := _habillage()
	_survol = PanelContainer.new()
	_survol.name = "SurvolSavoir"
	if h.has("fenetre_bulle"):
		_survol.add_theme_stylebox_override("panel", _cuir(h["fenetre_bulle"], 7))
	var boite := VBoxContainer.new()
	boite.add_theme_constant_override("separation", 1)
	_survol.add_child(boite)
	var l := Label.new()
	l.text = Donnees.technologies_par_id[id]["nom"]
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Donnees.couleur(h.get("titre", "ciel_4")))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boite.add_child(l)
	if h.has("fenetre_frise"):
		boite.add_child(_motif(h["fenetre_frise"], Vector2(0, 6)))
	_remplir_debloque(boite, id, false, false)
	_laisser_passer(_survol)
	_racine.add_child(_survol)
	# à côté de la bulle, du côté où il y a la place, sans la cacher ni sortir de l'écran
	var taille := _survol.get_combined_minimum_size()
	_survol.size = taille
	var ecran := _taille_ecran()
	var p: Vector2 = _arbre.global_position + _arbre.a_l_ecran(_arbre._pos[id])
	var ecart: float = _arbre.LARGEUR_NOM / 2 * _arbre._zoom + 4
	if maxf(p.x, ecran.x - p.x) < ecart + taille.x + 4:
		ecart = _arbre.R * _arbre._zoom + 3      # large fenêtre : au ras de la bulle, par-dessus son nom
	var x := p.x + ecart
	if x + taille.x > ecran.x - 4:
		x = p.x - ecart - taille.x
	_survol.position = Vector2(clampf(x, 4, maxf(4, ecran.x - taille.x - 4)),
		clampf(p.y - taille.y / 2, 4, maxf(4, ecran.y - taille.y - 4))).round()


## La souris traverse : la petite fenêtre ne vole pas le survol à l'arbre.
func _laisser_passer(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for e in c.get_children():
		if e is Control:
			_laisser_passer(e)


## Ce qu'un savoir débloque (ou débloquera : demande d'Axel, 23/12, on choisit en sachant), en icônes
## et en deux mots ; toucher un bâtiment ou une ressource ouvre sa page du livre ; « avec_suite » : puis les savoirs qui suivent
## (dans l'arbre, ils se voient déjà juste dessous).
func _remplir_debloque(boite: Control, id: String, avec_suite := false, touchable := true) -> void:
	var liste := Debloque.pour(id)
	var mots: Dictionary = Donnees.mots_debloque
	if not liste.is_empty():
		var t := Label.new()
		t.text = str(mots.get("titre" if Technologies.etat(id) == Technologies.MAITRISEE else "titre_avant", Langue.t("Débloque")))
		t.add_theme_font_size_override("font_size", 9)
		t.add_theme_color_override("font_color", _encre("sable_2"))
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		boite.add_child(t)
		var grille := GridContainer.new()
		grille.columns = 1 if liste.size() <= 3 else 2
		grille.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var corps := 9 if liste.size() <= 8 else 8       # longue liste : elle reste une petite fenêtre
		grille.add_theme_constant_override("h_separation", corps * 2 - 9)
		grille.add_theme_constant_override("v_separation", 1)
		boite.add_child(grille)
		for e in liste:
			var rangee := HBoxContainer.new()
			rangee.add_theme_constant_override("separation", 4)
			grille.add_child(rangee)
			var ic := TextureRect.new()
			ic.texture = _dessin_debloque(e)
			ic.mouse_filter = Control.MOUSE_FILTER_PASS
			ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			ic.custom_minimum_size = Vector2(16, 13)
			rangee.add_child(ic)
			var l := Label.new()
			l.text = e["texte"]
			l.add_theme_font_size_override("font_size", corps)
			l.add_theme_color_override("font_color", _encre("ciel_4"))
			rangee.add_child(l)
			var page := _page_debloque(e)
			if touchable and page.is_valid():
				l.text += "  ›"
				au_toucher(rangee, page)
	var suite := Debloque.suite(id) if avec_suite else []
	if not suite.is_empty():
		var s := Label.new()
		s.text = str(mots.get("suite", "%s")) % ", ".join(suite)
		s.add_theme_font_size_override("font_size", 9)
		s.add_theme_color_override("font_color", _encre("ciel_3"))
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.custom_minimum_size = Vector2(150, 0)
		boite.add_child(s)


## La page du livre d'une chose débloquée (bâtiment ou ressource), ou un Callable vide.
func _page_debloque(e: Dictionary) -> Callable:
	if e.has("ressource"):
		return ouvrir_ressource.bind(str(e["ressource"]))
	if e.has("recette"):
		var r: Dictionary = e["recette"]
		if r.get("camp", false) and r.has("place_objet"):
			return ouvrir_batiment.bind(str(r["id"]))
		if not r.get("produit", {}).is_empty():
			return ouvrir_ressource.bind(str(r["produit"].keys()[0]))
	return Callable()


## Dézoomer, recentrer, zoomer : les mêmes boutons pour la carte et pour l'arbre.
func _boutons_vue(rangee: Control, vue: Control, recentrer: String, taille: Vector2) -> void:
	for e in [["zoom_moins", Langue.t("Dézoomer"), func(): vue.zoomer(-1)],
			["recentrer", recentrer, func(): vue.recentrer()],
			["zoom_plus", Langue.t("Zoomer"), func(): vue.zoomer(1)]]:
		var b := Button.new()
		b.icon = Donnees.texture("ui/icone_%s.png" % e[0])
		b.custom_minimum_size = taille
		b.focus_mode = Control.FOCUS_NONE
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = e[1]
		b.pressed.connect(e[2])
		rangee.add_child(b)


## Onglets des âges, dans le conteneur donné ; toucher un onglet mène à cet âge dans l'arbre.
func _onglets_ages(parent: Control) -> void:
	_onglets.clear()
	for a in Donnees.ages:
		var b := Button.new()
		var ouvert := Technologies.age_ouvert(a["id"])
		b.text = a.get("court", a["nom"])
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(au_doigt(0), au_doigt(16))
		b.add_theme_font_size_override("font_size", 9)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = a["nom"]
		if not ouvert:
			b.modulate = Donnees.couleur("pierre_1")
			if a.has("entree"):
				b.tooltip_text = Langue.t("%s : s'ouvrira avec %s") % [a["nom"], a["entree"]]
		var id: String = a["id"]
		b.pressed.connect(func():
			_arbre.aller_a_l_age(id)
			_montrer_onglet(_arbre._age_vu))
		_onglets[id] = b
		parent.add_child(b)


## L'onglet enfoncé est celui de l'âge que montre la vue.
func _montrer_onglet(age: String) -> void:
	for id in _onglets:
		_onglets[id].set_pressed_no_signal(id == age)


## Arbre sans habillage d'âge : panneau de cuir et bulles sobres.
func _remplir_arbre_sobre(boite: Control) -> void:
	_titre(boite, Langue.t("Savoirs"))
	var onglets := HBoxContainer.new()
	onglets.add_theme_constant_override("separation", 2)
	boite.add_child(onglets)
	_onglets_ages(onglets)
	_poser_arbre(boite, {}, Vector2(400, 170))
	_ligne(boite, Langue.t("Touche une bulle « ? » : dépense tes points de savoir pour l'apprendre."), "ciel_2", 300)


## Détail d'un savoir, ouvert en touchant sa bulle : son prix en points de savoir (décision d'Axel,
## 21/12 : plus de ressources, d'objectifs ni d'attente), ce qu'il faut trouver d'abord pour un
## passage d'âge, et la fiche une fois maîtrisé.
func _remplir_savoir(boite: Control, id: String) -> void:
	var t: Dictionary = Donnees.technologies_par_id[id]
	var etat: String = Technologies.etat(id)
	var noms := {"eclairee": Langue.t("À découvrir"), "en_apprentissage": Langue.t("À découvrir"), "maitrisee": Langue.t("Maîtrisé")}
	_titre(boite, t["nom"])
	var tete := HBoxContainer.new()
	boite.add_child(tete)
	_ligne(tete, "%s · %s" % [Donnees.branches.get(t.get("branche", ""), {}).get("nom", ""), noms.get(etat, etat)], "ciel_2", 150).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# un passage d'âge dit déjà quoi chercher : l'idée laisse la place, « Apprendre » reste à l'écran
	if t.has("message_eclairement") and not (etat == "eclairee" and not Pistes.pour_savoir(id).is_empty()):
		_ligne(boite, t["message_eclairement"], "ciel_3").add_theme_constant_override("line_spacing", 0)
	if etat == "eclairee":
		_remplir_debloque(boite, id)
		au_toucher(_rangee_points(tete, Technologies.prix(id)), func(): _ouvrir("points"))
		# un passage d'âge : où trouver le matériau (demande d'Axel : le joueur ne connaît pas l'histoire)
		_entrees_pistes(boite, Pistes.pour_savoir(id))
		var v := Technologies.peut_apprendre(id)
		# bouton grisé : il dit lui-même ce qui manque, pour qu'on ne croie pas à un bouton cassé
		var b := _bouton(boite, Langue.t("Apprendre") if v["ok"] else (v["raison"] if v["raison"] != "" else Langue.t("Pas encore")),
			func(): Technologies.commencer(id), v["ok"])   # la fiche s'ouvre d'elle-même (Partie._sur_maitrise)
		expliquer(b, func(): return v["raison"])
		if Technologies.points < Technologies.prix(id):
			# côte à côte : la fenêtre tient sur un petit écran avec ce que le savoir débloque
			var bas := HBoxContainer.new()
			boite.add_child(bas)
			_bouton(bas, Langue.t("Gagner des points ?"), func(): _ouvrir("points")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_bouton(bas, Langue.t("Retour à l'arbre"), func(): _ouvrir("arbre")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			return
	elif etat == "maitrisee":
		_remplir_debloque(boite, id)
		_bouton(boite, Langue.t("Lire la fiche de savoir"), func(): ouvrir_fiche(id))
	_bouton(boite, Langue.t("Retour à l'arbre"), func(): _ouvrir("arbre"))


const ETINCELLES_MAX := 12          # au-delà, le prix d'un savoir s'écrit en chiffres


## Prix d'un savoir : une étincelle par point, claires pour ceux qu'on a, pâles pour ceux qui manquent.
func _rangee_points(parent: Control, n: int) -> HBoxContainer:
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 1)
	rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	rangee.mouse_filter = Control.MOUSE_FILTER_PASS
	rangee.tooltip_text = Langue.t("Points de savoir : %d / %d") % [mini(Technologies.points, n), n]
	for i in (n if n <= ETINCELLES_MAX else 1):
		var ic := TextureRect.new()
		ic.texture = Donnees.texture(str(Technologies.conf().get("icone", "ui/point_savoir.png")))
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.custom_minimum_size = Vector2(11, 11)
		ic.mouse_filter = Control.MOUSE_FILTER_PASS
		if i >= Technologies.points:
			ic.modulate = Color(1, 1, 1, 0.3)
		rangee.add_child(ic)
	if n > ETINCELLES_MAX:
		var l := _ligne(rangee, "%d / %d" % [mini(Technologies.points, n), n], "ciel_4" if Technologies.points >= n else "ocre_rouge_4", 44)
		l.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(rangee)
	return rangee


## Fabriquer : l'atelier (sol + stock, on combine) et le livre des recettes trouvées.
const ScAtelier := preload("res://scripts/atelier.gd")
const ScLivre := preload("res://scripts/livre_recettes.gd")
const ScLivreRessources := preload("res://scripts/livre_ressources.gd")
var pieces_atelier: Array = []   # pièces posées sur la peau de l'atelier (réservées, pas retirées)
var _a_preparer: Dictionary = {}  # recette du livre dont il faut poser les ingrédients
var _double_livre := 0
var _chapitre_recettes := ""       # chapitre où le livre de recettes a été laissé ("" : son sommaire)


func _remplir_fabriquer(boite: Control) -> void:
	var a := ScAtelier.new()
	a.name = "Atelier"
	boite.add_child(a)
	a.construire(self, partie, pieces_atelier, _taille_ecran())
	if not _a_preparer.is_empty():
		a.preparer(_a_preparer)
		_a_preparer = {}


## Le livre a trois parties, chacune son signet sous la couverture : les recettes trouvées, les
## ressources débloquées (comment obtenir chacune) et les bâtiments (à quoi sert chacun).
var _partie_livre := "recettes"
var _page_livre := {"ressources": "", "batiments": ""}   # dernière page ouverte de chaque partie


func _remplir_livre(boite: Control) -> void:
	Repertoire.actualiser()
	var l: Control
	if _partie_livre == "recettes":
		l = ScLivre.new()
		boite.add_child(l)
		l.ouvrir_recettes(self, partie.recettes_visibles(), _chapitre_recettes, _double_livre)
		_recettes_neuves.clear()
	else:
		l = ScLivreRessources.new()
		boite.add_child(l)
		var ids := []
		var neuves := []
		if _partie_livre == "ressources":
			ids = Repertoire.ressources()
			ids.sort_custom(_ordre_sac)
			neuves = Repertoire.neuves()
			Repertoire.marquer_lues()
		else:
			ids = Repertoire.batiments().map(func(r): return r["id"])
			for r in Repertoire.batiments_a_venir():
				ids.append(r["id"])
				l.a_venir[r["id"]] = true
		l.ouvrir(self, _partie_livre, ids, _page_livre[_partie_livre], neuves)
	l.name = "Livre"
	_maj_livre_neuf()
	# au doigt, le livre remplit la hauteur de l'écran : ses signets passent sur le côté
	var bas := BoxContainer.new()
	bas.vertical = _barre_tactile
	bas.name = "Signets"
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	if _barre_tactile:
		boite.remove_child(l)
		var cote := HBoxContainer.new()
		cote.add_theme_constant_override("separation", 2)
		boite.add_child(cote)
		cote.add_child(bas)
		cote.add_child(l)
	else:
		boite.add_child(bas)
	_signet(bas, "ui/livre_sommaire.png", Langue.t("Sommaire"), func(): l.aller_au_chapitre("")).name = "Sommaire"
	for s in [["recettes", "ui/icone_livre.png", Langue.t("Recettes")], ["ressources", "ui/icone_sac.png", Langue.t("Ressources : comment les obtenir")],
			["batiments", "ui/icone_camp.png", Langue.t("Bâtiments : à quoi ils servent")]]:
		var b := _signet(bas, s[1], s[2], func(): _tourner_vers(l, s[0]))
		b.name = s[0].capitalize()
		b.toggle_mode = true
		b.button_pressed = s[0] == _partie_livre
		if s[0] == "ressources" and not Repertoire.neuves().is_empty():
			b.add_child(_pastille(Vector2(24, 2)))
	# d'où l'on vient : le savoir ou la fenêtre qui a mené à cette page, sinon l'atelier
	var retour: Array = _livre_retour if not _livre_retour.is_empty() else ["fabriquer", null, "ui/icone_fabriquer.png", Langue.t("Retour à l'atelier")]
	_signet(bas, retour[2], retour[3], func():
		_garder_page(l)
		_ouvrir(retour[0], retour[1])).name = "Retour"


func _signet(parent: Control, icone: String, infobulle: String, action: Callable) -> Button:
	var b := Button.new()
	b.icon = Donnees.texture(icone)
	b.tooltip_text = infobulle
	b.custom_minimum_size = Vector2(30, 20)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _garder_page(l: Control) -> void:
	if _partie_livre == "recettes":
		_double_livre = l.double
		_chapitre_recettes = l.chapitre
	else:
		_page_livre[_partie_livre] = l.choix


func _tourner_vers(l: Control, quoi: String) -> void:
	_garder_page(l)
	_partie_livre = quoi
	_ouvrir("livre")


func ouvrir_livre() -> void:
	_livre_retour = []
	_partie_livre = "recettes"
	_ouvrir("livre")


## Une page ouverte depuis un savoir ou la fenêtre Bâtiments y ramène ; tourner les pages ne l'oublie pas.
var _livre_retour: Array = []      # [fenêtre, argument, icône, infobulle]


func _noter_retour() -> void:
	match _panneau_nom:
		"livre":
			pass
		"savoir":
			_livre_retour = ["savoir", _panneau_arg, "ui/icone_arbre.png", Langue.t("Retour au savoir")]
		"fiche":
			_livre_retour = ["savoir", _panneau_arg, "ui/icone_arbre.png", Langue.t("Retour au savoir")]
		"camp":
			_livre_retour = ["camp", null, "ui/icone_camp.png", Langue.t("Retour aux bâtiments")]
		"echange":
			_livre_retour = ["echange", _panneau_arg, "ui/ressources/balance.png", Langue.t("Retour au marchand")]
		_:
			_livre_retour = []


## La page « comment obtenir » d'une ressource, d'où qu'on la touche (recette, plan, savoir…).
func ouvrir_ressource(id: String) -> void:
	_fermer_bulle_plan()
	_noter_retour()
	Repertoire._noter(id)
	_partie_livre = "ressources"
	_page_livre["ressources"] = id
	_ouvrir("livre")


## La page « à quoi il sert » d'un bâtiment (id de sa recette).
func ouvrir_batiment(id := "") -> void:
	_noter_retour()
	_partie_livre = "batiments"
	_page_livre["batiments"] = id        # sans bâtiment précis : le sommaire
	_ouvrir("livre")


## Appelle action quand on touche c sans glisser (glisser tourne la page ou fait défiler).
func au_toucher(c: Control, action: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.gui_input.connect(func(ev):
		if not (ev is InputEventMouseButton) or ev.button_index != MOUSE_BUTTON_LEFT:
			return
		if ev.pressed:
			c.set_meta("appui", ev.global_position)
		elif c.has_meta("appui") and (ev.global_position as Vector2).distance_to(c.get_meta("appui")) < 6.0:
			action.call_deferred())


func _pastille(pos: Vector2, cote := 2.0) -> Control:
	var p := Control.new()
	p.size = Vector2(cote, cote)
	p.position = pos
	p.draw.connect(func():
		if Donnees.lisse:
			p.draw_circle(p.size / 2, cote * 0.85, Donnees.couleur("nuit_1"), true, -1.0, true)
			p.draw_circle(p.size / 2, cote * 0.62, Donnees.couleur("vegetation_4"), true, -1.0, true)
		else:
			p.draw_rect(Rect2(Vector2.ZERO, p.size), Donnees.couleur("vegetation_4")))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Pastille verte sur l'icône du livre tant qu'une ressource débloquée n'y a pas été regardée.
func _maj_livre_neuf() -> void:
	if _livre_point != null:
		_livre_point.visible = not Repertoire.neuves().is_empty()


func _sur_deblocage() -> void:
	Repertoire.actualiser()
	_maj_livre_neuf()


# ------------------------------------------------------------------ gagner des points de savoir
## Comment gagner des points (Axel, 22/12 : le jeu ne le disait pas) : une ligne en image par façon,
## avec ce qu'elle rapporte ; l'exercice montre son avancement. data/technologies/branches.json.
func _remplir_points(boite: Control) -> void:
	var g: Dictionary = Technologies.conf().get("gagner", {})
	_titre(boite, str(g.get("titre", Langue.t("Points de savoir"))))
	for li in g.get("lignes", []):
		if li.has("savoir") and Technologies.etat(str(li["savoir"])) != Technologies.MAITRISEE:
			continue
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		boite.add_child(r)
		var ic := TextureRect.new()
		ic.texture = Donnees.texture(str(li["icone"]))
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.custom_minimum_size = Vector2(18, 18)
		r.add_child(ic)
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 1)
		r.add_child(col)
		var plein: bool = li.get("pratique", false) and Technologies.reserve_pleine()
		_ligne(col, str(li["plein"] if plein and li.has("plein") else li["texte"]), "ciel_4", 190)
		var n := 1
		if li.get("pratique", false):
			var tous := maxi(1, int(Technologies.conf().get("pratique", 0)))
			var j := ProgressBar.new()
			j.max_value = tous
			j.value = tous if plein else Technologies.pratique
			j.show_percentage = false
			j.custom_minimum_size = Vector2(190, 5)
			for e in [["background", "nuit_1"], ["fill", "vegetation_4"]]:
				var st := StyleBoxFlat.new()
				st.bg_color = Donnees.couleur(e[1])
				j.add_theme_stylebox_override(e[0], st)
			j.tooltip_text = "%d / %d" % [Technologies.pratique, tous]
			col.add_child(j)
		elif li.has("evenement"):
			n = Technologies.points_evenement(str(li["evenement"]), true)
		var gain := HBoxContainer.new()
		gain.add_theme_constant_override("separation", 1)
		gain.alignment = BoxContainer.ALIGNMENT_END
		gain.custom_minimum_size = Vector2(28, 0)
		r.add_child(gain)
		for i in n:
			var et := TextureRect.new()
			et.texture = Donnees.texture(str(Technologies.conf().get("icone", "ui/point_savoir.png")))
			et.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			gain.add_child(et)
	if g.has("prix"):
		_centrer(_ligne(boite, str(g["prix"]), "ciel_4", 240))
	_bouton(boite, Langue.t("Retour à l'arbre"), func(): _ouvrir("arbre"))


## Depuis le livre : pose les ingrédients d'une recette au sol de l'atelier.
func preparer_recette(r: Dictionary) -> void:
	var l := _panneau.find_child("Livre", true, false) if _panneau else null
	if l and _partie_livre == "recettes":
		_garder_page(l)
	_a_preparer = r
	_ouvrir("fabriquer")


func recettes_neuves() -> Dictionary:
	return _recettes_neuves


func rangee_ressources(parent: Control, quantites: Dictionary, couleur := "ciel_4") -> HBoxContainer:
	return _rangee_ressources(parent, quantites, couleur)


func icone_produit(r: Dictionary) -> Texture2D:
	return _icone_produit(r)


## Ce que donne une recette, à la taille d'une case : le dessin de la peau, ou l'objet du monde posé.
func dessin_produit(r: Dictionary) -> Texture2D:
	var produit: Dictionary = r.get("produit", {})
	var tex: Texture2D = Donnees.dessin_ressource(produit.keys()[0]) if not produit.is_empty() else null
	return tex if tex or not r.has("place_objet") else _icone_objet(r["place_objet"], 18)


## Dessin d'un objet du monde, tenant dans « taille » unités d'interface.
func dessin_objet(id: String, taille: int) -> Texture2D:
	return _icone_objet(id, taille)


var _recettes_neuves: Dictionary = {}


# ------------------------------------------------------------------ sac à dos
## Panneau du sac : peau épaisse à cordelette tressée et disques d'os aux coins (9 tranches).
func _style_sac() -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = Donnees.texture_pavee("ui/sac_panneau.png")
	_regler_coins(s, _habillage(), 28)        # coins de 28 pixels fins (disques d'os) pour le cadre cuit
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.set_content_margin_all(15)
	return s


## Case cousue d'inventaire ; « choisie » = liseré clair (ce qu'on a en main).
func _style_case(choisie: bool) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = Donnees.texture_pavee("ui/sac_case_choisie.png" if choisie else "ui/sac_case.png")
	s.set_texture_margin_all(4)
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.set_content_margin_all(2)
	return s


## Une case : bouton plat à fond cousu, icône centrée, nombre en bas à droite.
func _case_sac(icone: Texture2D, nombre: int, choisie: bool, taille: float, action: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(taille, taille)
	b.focus_mode = Control.FOCUS_NONE
	var normal := _style_case(choisie)
	for etat in ["normal", "hover", "pressed", "disabled", "focus"]:
		var st: StyleBoxTexture = normal.duplicate()
		if etat == "hover":
			st.modulate_color = Color(1.2, 1.15, 1.05)
		elif etat == "pressed":
			st.modulate_color = Color(0.85, 0.85, 0.9)
		b.add_theme_stylebox_override(etat, st)
	if icone:
		var ic := TextureRect.new()
		ic.texture = icone
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
	if nombre > 1:
		var l := Label.new()
		l.text = str(nombre)
		# case agrandie pour le doigt : le nombre aussi
		var corps := 12 if taille >= 38.0 else 10 if taille >= 28.0 else 8
		l.add_theme_font_size_override("font_size", corps)
		l.position = Vector2(taille - 2 - (corps / 2 + 1) * str(nombre).length(), taille - (corps * 1.5 - 2))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	if action.is_valid():
		b.pressed.connect(action)
	else:
		b.disabled = true
	return b


## Pose une case sur la plaque claire de l'âge (branches.json, « fenetre_socle ») : la houille ou le fer,
## sombres, s'y détachent. Son chiffre passe à l'encre. Un âge sans plaque garde sa case cousue.
func poser_sur_socle(b: Button, choisie := false) -> void:
	var h := _habillage()
	if not h.has("fenetre_socle"):
		return
	for etat in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := StyleBoxTexture.new()
		s.texture = Donnees.texture(h["fenetre_socle_choisi" if choisie else "fenetre_socle"])
		s.set_texture_margin_all(6)
		s.set_content_margin_all(2)
		s.modulate_color = b.get_theme_stylebox(etat).modulate_color
		b.add_theme_stylebox_override(etat, s)
	for l in b.get_children():
		if l is Label:
			l.add_theme_color_override("font_color", Donnees.couleur("brun_1"))
			l.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)


## Ordre du sac : outils, puis vivres, vêtements, matériaux ; par nom dans chaque groupe.
func _ordre_sac(a: String, b: String) -> bool:
	var ga := _groupe_sac(a)
	var gb := _groupe_sac(b)
	if ga != gb:
		return ga < gb
	return Donnees.nom_ressource(a) < Donnees.nom_ressource(b)


func _groupe_sac(id: String) -> int:
	var r: Dictionary = Donnees.ressources.get(id, {})
	if r.has("outil"):
		return 0
	if r.has("aliment"):
		return 1
	if r.has("vetement"):
		return 2
	return 3


## Le bouton du choix n'apparaît qu'avec un vrai choix : deux ressources connues qui se ramassent.
var _tri_utile := false


func _maj_tri() -> void:
	_tri_utile = TriRamassage.actif() or TriRamassage.connus().size() > 1
	_bouton_tri.queue_redraw()


## Ce que la main ramasse (demande d'Axel, 23/12) : « tout », ou ce qu'on coche. À gauche, le sommaire :
## les mêmes chapitres que le livre ; à droite, les ressources du chapitre touché. La case au bout d'une
## ligne coche le chapitre entier. La dernière coche retirée, on ramasse tout.
const LIGNE_TRI := Vector2(116, 17)
const HAUTEUR_TRI := 187      # onze lignes pleines ; au-delà, elles se resserrent pour tenir sans défiler
var _tri_chapitre := ""


func _remplir_tri(boite: Control) -> void:
	_titre(boite, Langue.t("Que ramasser ?"))
	var sommaire := TriRamassage.sommaire()
	if not sommaire.any(func(c): return c["id"] == _tri_chapitre):
		# à l'ouverture : le premier chapitre où quelque chose est coché
		var coches := sommaire.filter(func(c): return c["contenu"].any(TriRamassage.pris))
		_tri_chapitre = str((coches + sommaire)[0]["id"]) if not sommaire.is_empty() else ""
	var corps := HBoxContainer.new()
	corps.add_theme_constant_override("separation", 6)
	boite.add_child(corps)
	var gauche := VBoxContainer.new()
	gauche.name = "Sommaire"
	gauche.add_theme_constant_override("separation", 0)
	corps.add_child(gauche)
	var haut := mini(int(LIGNE_TRI.y), HAUTEUR_TRI / (sommaire.size() + 1))
	var tout := func(): _cocher_tri(TriRamassage.tout)
	_ligne_tri(gauche, "", Langue.t("Tout"), "ui/icone_agir.png", "" if TriRamassage.actif() else "tout", haut, tout, tout)
	var droite := VBoxContainer.new()
	droite.custom_minimum_size.x = 5 * 53 - 2
	corps.add_child(droite)
	for c in sommaire:
		var id := str(c["id"])
		var n: int = c["contenu"].filter(TriRamassage.pris).size()
		_ligne_tri(gauche, id, str(c["nom"]), str(c["icone"]), "tout" if TriRamassage.entier(id) else str(n) if n > 0 else "", haut,
			func(): _tri_chapitre = id; Sons.interface("page"); _remplir.call_deferred(null),
			func(): _tri_chapitre = id; _cocher_tri(TriRamassage.basculer_chapitre.bind(id)))
		if id == _tri_chapitre:
			var l := _centrer(_ligne(droite, str(c["nom"]), "sable_3", 5 * 53 - 2))
			l.add_theme_font_size_override("font_size", 10)
			_grille_tri(droite, c["contenu"])


func _cocher_tri(action: Callable) -> void:
	action.call()
	_maj_tri()
	_remplir.call_deferred(null)


## Une ligne du sommaire : image et nom ouvrent le chapitre ; au bout, sa case. etat : "" (rien de
## coché), "tout" (chapitre entier), ou combien de ressources y sont cochées.
func _ligne_tri(parent: Control, id: String, nom: String, icone: String, etat: String, haut: int, ouvrir: Callable, cocher: Callable) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 0)
	r.set_meta("chapitre", id)
	parent.add_child(r)
	var ouvert := id != "" and id == _tri_chapitre
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(Donnees.couleur("sable_3"), 0.16 if ouvert else 0.0)
	fond.border_color = Color(Donnees.couleur("sable_3"), 0.7 if ouvert else 0.25)
	fond.border_width_bottom = 1
	fond.content_margin_left = 2
	var b := Button.new()
	b.name = "Ouvrir"
	b.text = nom
	b.icon = Donnees.texture(icone)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 13)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 8)
	b.custom_minimum_size = Vector2(LIGNE_TRI.x - 20, haut)
	b.clip_text = true
	var case := Button.new()
	case.name = "Case"
	case.custom_minimum_size = Vector2(20, haut)
	case.tooltip_text = Langue.t("Tout ramasser") if id == "" else Langue.t("Tout le chapitre")
	for bouton in [b, case]:
		bouton.focus_mode = Control.FOCUS_NONE
		for e in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			bouton.add_theme_stylebox_override(e, fond)
		for e in ["font_color", "font_hover_color", "font_pressed_color"]:
			bouton.add_theme_color_override(e, _encre("sable_3" if ouvert or etat != "" else "ciel_4"))
		r.add_child(bouton)
	b.pressed.connect(ouvrir)
	case.pressed.connect(cocher)
	case.draw.connect(func():
		var carre := Rect2(((case.size - Vector2(11, 11)) / 2).round(), Vector2(11, 11))
		case.draw_rect(carre, Donnees.couleur("nuit_2"))
		case.draw_rect(carre.grow(-0.5), Donnees.couleur("sable_3" if etat != "" else "sable_1"), false, 1.0)
		if etat == "tout":
			var t := Donnees.texture("ui/icone_confirmer.png")
			case.draw_texture(t, (carre.get_center() - t.get_size() / 2).round())
		elif etat != "":
			case.draw_string(case.get_theme_font("font"), carre.position + Vector2(-4, 9), etat, HORIZONTAL_ALIGNMENT_CENTER, 19, 8, Donnees.couleur("sable_3")))


## Les ressources d'un chapitre, à cocher une à une : image, nom, et la coche.
func _grille_tri(parent: Control, contenu: Array) -> void:
	var grille := GridContainer.new()
	grille.name = "Tri"
	grille.columns = 5 if contenu.size() <= 20 else 6      # toutes les baies tiennent sans défiler
	grille.add_theme_constant_override("h_separation", 2)
	grille.add_theme_constant_override("v_separation", 2)
	parent.add_child(grille)
	for id in contenu:
		var pris := TriRamassage.pris(id)
		var c := _case_sac(Donnees.dessin_ressource(id), 0, pris, 44, func(): _cocher_tri(TriRamassage.basculer.bind(id)))
		c.custom_minimum_size = Vector2(51, 41)
		c.set_meta("ressource", id)
		var nom := Donnees.nom_ressource(id)
		# le nom sous l'image, sans avoir à toucher : au doigt, des icônes voisines se confondaient
		c.get_child(0).offset_bottom = -14
		var mot := Label.new()
		mot.text = nom.left(1).to_upper() + nom.substr(1)
		mot.add_theme_font_size_override("font_size", 7)
		mot.add_theme_color_override("font_color", Donnees.couleur("sable_3" if pris else "ciel_4"))
		mot.add_theme_constant_override("line_spacing", -3)
		mot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mot.position = Vector2(1, 23)
		mot.size = Vector2(49, 15)
		mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(mot)
		if pris:
			var coche := TextureRect.new()
			coche.texture = Donnees.texture("ui/icone_confirmer.png")
			coche.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			coche.size = coche.texture.get_size()
			coche.position = Vector2(52, -1) - Vector2(coche.size.x, 0)
			coche.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.add_child(coche)
		elif TriRamassage.actif():
			c.get_child(0).modulate.a = 0.5
		grille.add_child(c)


## Grille d'inventaire réutilisable (sac, atelier de fabrication) : une case cousue par ressource
## possédée, complétée de cases vides. au_toucher(id) est appelé au toucher d'une case ;
## quantite(id) donne le nombre affiché (le stock par défaut). Chaque case porte l'id en meta
## « ressource ».
## Sans « contenu », la grille montre le sac ; avec une quantite (l'atelier), tout ce dont on dispose
## ici, réserve du camp comprise. Ce que le personnage porte sur lui n'est pas dans le sac.
func grille_inventaire(parent: Control, au_toucher: Callable, quantite: Callable = Callable(), colonnes := -1, contenu = null, cote := 20.0) -> GridContainer:
	var reglage: Dictionary = Donnees.inventaire
	if colonnes <= 0:
		colonnes = int(reglage.get("colonnes", 6))
	var grille := GridContainer.new()
	grille.columns = colonnes
	grille.add_theme_constant_override("h_separation", 2)
	grille.add_theme_constant_override("v_separation", 2)
	parent.add_child(grille)
	var ids: Array = []
	var source: Dictionary = contenu if contenu is Dictionary else (Etat.stock() if quantite.is_valid() else Etat.inventaire)
	for id in source:
		var n: int = quantite.call(id) if quantite.is_valid() else Etat.quantite_libre(id)
		if n > 0:
			ids.append(id)
	ids.sort_custom(_ordre_sac)
	for id in ids:
		var n: int = quantite.call(id) if quantite.is_valid() else Etat.quantite_libre(id)
		var c := _case_sac(Donnees.dessin_ressource(id), n, Etat.est_en_main(id) and not is_same(source, Etat.reserve), cote, au_toucher.bind(id))
		c.tooltip_text = "%s · %s" % [Donnees.nom_ressource(id), JaugePoids.en_clair(Etat.poids(id))]
		# de quoi voir d'un coup d'œil ce qui va se gâter (sac et réserve ; ailleurs, les deux sont mêlés)
		var lieu := "sac" if is_same(source, Etat.inventaire) else ("reserve" if is_same(source, Etat.reserve) else "")
		if lieu != "" and Conservation.jours(id) > 0.0 and not Etat.creatif:
			_temps_restant(c, lieu, id)
		c.set_meta("ressource", id)
		grille.add_child(c)
	var total := maxi(int(reglage.get("cases_min", 18)), ids.size())
	total = int(ceil(total / float(colonnes))) * colonnes
	for i in total - ids.size():
		grille.add_child(_case_sac(null, 0, false, cote, Callable()))
	return grille


func _temps_restant(c: Button, lieu: String, id: String) -> void:
	c.tooltip_text += "\n" + Conservation.phrase(lieu, id)
	var t := Control.new()
	t.name = "Fraicheur"
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.draw.connect(func(): Conservation.dessiner(t, Rect2(Vector2.ZERO, t.size), lieu, id))
	c.add_child(t)
	# la fenêtre reste ouverte pendant que le temps passe
	var suivre := func(_dj): t.queue_redraw()
	t.tree_entered.connect(func(): Etat.vivres_vieillis.connect(suivre))
	t.tree_exited.connect(func(): Etat.vivres_vieillis.disconnect(suivre))


## Réglage d'un bloc de data/inventaire.json, dans sa version agrandie sur écran tactile.
func pour_le_doigt(conf: Dictionary, cle: String, defaut: float) -> float:
	var v := float(conf.get(cle, defaut))
	return float(conf.get("tactile", {}).get(cle, v)) if _barre_tactile else v


## Côté d'une chose à toucher, en unités d'interface : la taille donnée à la souris, au moins 7 mm au doigt
## (data/controles.json « doigt »).
func au_doigt(taille: float) -> float:
	if not _barre_tactile:
		return taille
	var c: Dictionary = Donnees.doigt
	return maxf(taille, clampf(ceilf(_taille_ecran().y * float(c.get("part", 0.11))), float(c.get("min", 28)), float(c.get("max", 40))))


## Grossissement d'une fenêtre pour remplir l'écran du téléphone, par pas qui gardent des pixels nets
## (sauf si l'écran est trop petit pour le premier pas) ; 1 à la souris.
func grossissement(taille: Vector2) -> float:
	if not _barre_tactile:
		return 1.0
	var place := _taille_ecran() - Vector2(4, 4)
	var k := clampf(minf(place.x / taille.x, place.y / taille.y), 1.0, float(Donnees.doigt.get("livre_max", 2.0)))
	var racine := get_tree().root
	var f := roundf(float(racine.size.y) / maxf(1.0, racine.content_scale_size.y))
	var net := floorf(k * maxf(1.0, f)) / maxf(1.0, f)
	return net if net >= 1.25 else floorf(k * 20.0) / 20.0


## Fenêtres faites pour la souris (boutons de BOUTON unités, petites lignes) : au doigt, elles s'agrandissent
## tout entières, si bien que leurs boutons font 7 mm et que leurs mots suivent (Axel, 25/12).
const AGRANDIES := ["regne", "expeditions", "succession", "voisins", "perils", "port", "espace", "poste", "bete", "causerie", "echange", "metiers", "ascenseur", "transports", "courant", "vapeur"]
## Fenêtres déjà mesurées pour le doigt, mais écrites petit : au doigt, elles grossissent tant que tout tient à l'écran.
const ELARGIES := ["menu", "tribu", "points", "nouvelle", "deuil", "defaite", "maj", "commandes", "langue", "aide", "savoir", "fiche", "ensemble"]
const BOUTON := 26.0


## Combien de fois ces fenêtres grossissent au doigt ; 1 à la souris.
func agrandi_au_doigt() -> float:
	return ceilf(au_doigt(BOUTON) / BOUTON * 20.0) / 20.0


## Un atelier un rien trop haut (deux rangées de vignettes au métier à tisser) : sa fenêtre grossit un peu moins,
## plutôt que de couper ses boutons du bas ; au-delà, elle défile.
func _agrandi_sans_couper(taille: Vector2) -> float:
	var k := agrandi_au_doigt()
	var tient := (_taille_ecran().y - 2.0) / maxf(1.0, taille.y)
	return tient if _panneau_nom == "poste" and tient < k and tient >= k * 0.96 else k


## Côté d'un bouton d'une fenêtre agrandie : la taille donnée à la souris, au moins BOUTON au doigt.
func pour_agrandir(cote: float) -> float:
	return maxf(cote, BOUTON) if _barre_tactile else cote


## L'écran tel que le voit une fenêtre agrandie, pour qu'elle mesure ses listes.
func place_fenetre() -> Vector2:
	return _taille_ecran() / (agrandi_au_doigt() if _panneau_nom in AGRANDIES else 1.0)


## Le thème, lettres dessinées k fois plus fines : une fenêtre grossie k fois garde un texte net.
var _polices_nettes: Dictionary = {}


func _theme_net(k: float) -> Theme:
	var racine := get_tree().root
	var finesse := k * float(racine.size.y) / maxf(1.0, racine.content_scale_size.y)
	if not _polices_nettes.has(finesse):
		var police: FontVariation = _theme.default_font.duplicate()
		var base: Font = police.base_font
		while base is FontVariation:
			base = base.base_font
		if base is FontFile:
			base = base.duplicate()
			base.oversampling = finesse
			police.base_font = base
		var t := Theme.new()
		t.default_font = police
		t.default_font_size = _theme.default_font_size
		_polices_nettes[finesse] = t
	return _polices_nettes[finesse]


## Le sac et la tenue du personnage : scripts/fenetre_sac.gd.
func _remplir_sac(boite: Control) -> void:
	var f := preload("res://scripts/fenetre_sac.gd").new()
	boite.add_child(f)
	f.construire(self)


## Tout le sac dans la réserve ; si rien ne bouge, dit pourquoi et renvoie faux.
func vider_le_sac() -> bool:
	if not Etat.tout_deposer().is_empty():
		return true
	var reste: bool = Etat.inventaire.keys().any(func(id): return Etat.quantite_sac(id) > 0 and not Etat.se_garde(id))
	Etat.refuser_pour("reserve_pleine" if reste else "rien_a_ranger")
	return false


## Bouton d'icône du bas du sac ; action(n) reçoit 1, ou un très grand nombre pour toute la pile, et
## renvoie faux si rien ne s'est passé (le bouton tremble).
func _bouton_pied(parent: Control, nom: String, icone: String, infobulle: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = nom
	b.icon = Donnees.texture(icone)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(32, 28) if _barre_tactile else Vector2(26, 22)
	b.tooltip_text = infobulle
	var agir := func(n: int):
		if not action.call(n) and is_instance_valid(b):
			secouer(b)
	b.pressed.connect(func(): agir.call(1 << 30 if pile_demandee() else 1))
	appui_long(b, func(): agir.call(1 << 30))
	parent.add_child(b)
	return b


## Ctrl tenu (action « pile », modifiable dans Commandes) : toute la pile d'un coup.
func pile_demandee() -> bool:
	return InputMap.has_action("pile") and Input.is_action_pressed("pile")


## Appui long, au doigt seulement (relâcher ou glisser avant l'annule) : à la souris, Ctrl + clic fait la
## même chose, et un clic un peu lent agissait sur toute la pile sans le vouloir (critique du 23/12). Le
## temps se compte en vrai, pas à la vitesse du jeu : en ×2, il était deux fois trop court. Le relâcher
## qui suit ne compte pas en plus comme un toucher.
func appui_long(b: Button, action: Callable) -> void:
	# le doigt arrive aux boutons en clic imité, juste avant button_down
	b.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			b.set_meta("doigt", ev.device == InputEvent.DEVICE_ID_EMULATION))
	b.button_down.connect(func():
		if b.get_meta("doigt", false):
			_tenir_appui(b, action))
	b.button_up.connect(func(): b.set_meta("appui", int(b.get_meta("appui", 0)) + 1))


## Compte le temps que le doigt reste posé, une image après l'autre et au plus APPUI_PAR_IMAGE_S par image :
## quand le jeu rame, le relâcher attend la fin d'une longue image pour être vu, et un toucher bref
## passait pour un appui long (critique du 23/12, sur téléphone).
const APPUI_PAR_IMAGE_S := 0.1

func _tenir_appui(b: Button, action: Callable) -> void:
	var tour := int(b.get_meta("appui", 0))
	var tenu := 0.0
	var avant := Time.get_ticks_msec()
	while tenu < float(Donnees.toucher.get("appui_long_s", 0.6)):
		await get_tree().process_frame
		if not is_instance_valid(b) or b.is_queued_for_deletion() or not b.is_inside_tree() \
				or int(b.get_meta("appui", 0)) != tour or b.get_viewport().gui_is_dragging() \
				or not b.is_pressed():      # le doigt fait défiler la liste
			return
		var ici := Time.get_ticks_msec()
		tenu += minf((ici - avant) / 1000.0, APPUI_PAR_IMAGE_S)
		avant = ici
	if not b.disabled:
		b.disabled = true      # oublie l'appui en cours
		b.disabled = false
	action.call()


var _sac_choix := ""
var _sac_rebut := 0               # combien de la chose touchée on s'apprête à jeter (0 : rien à confirmer)
var _reserve_defile := {}         # où en sont les deux listes de la réserve


func ouvrir_reserve(zone: Node) -> void:
	_ouvrir("reserve", zone)


func _remplir_reserve(boite: Control, zone) -> void:
	if not is_instance_valid(zone):
		fermer_panneau()
		return
	var f := preload("res://scripts/fenetre_reserve.gd").new()
	f.name = "Reserve"
	boite.add_child(f)
	f.construire(self, zone)


func ouvrir_ratelier(o: Node) -> void:
	_ouvrir("ratelier", o)


func _remplir_ratelier(boite: Control, o) -> void:
	if not is_instance_valid(o):
		fermer_panneau()
		return
	var f := preload("res://scripts/fenetre_ratelier.gd").new()
	f.name = "Ratelier"
	boite.add_child(f)
	f.construire(self, o)


## Trop lourd : le sac tremble dans la barre et une petite phrase dit quoi faire au-dessus du meneur.
var _refus_ms := -10000


## La partie vient d'être sauvée à la demande du joueur : un petit cartouche le confirme sous les
## icônes du haut, puis s'efface (l'icône et une coche ; un mot, car l'enjeu est grand).
var _confirmation: PanelContainer


func confirmer_sauvegarde(reussie: bool) -> void:
	if _confirmation and is_instance_valid(_confirmation):
		_confirmation.queue_free()
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _etiquette.get_theme_stylebox("panel").duplicate())
	for cote in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		p.get_theme_stylebox("panel").set_content_margin(cote, 6 if cote in [SIDE_LEFT, SIDE_RIGHT] else 4)
	var rang := HBoxContainer.new()
	rang.add_theme_constant_override("separation", 5)
	p.add_child(rang)
	for chemin in ["ui/reglages/sauver.png", "ui/icone_confirmer.png" if reussie else "ui/fermer_croix.png"]:
		var ic := TextureRect.new()
		ic.texture = Donnees.texture(chemin)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		rang.add_child(ic)
	var mot := Label.new()
	mot.text = Langue.t("Partie sauvée") if reussie else Langue.t("Sauvegarde impossible")
	mot.add_theme_font_size_override("font_size", 9)
	mot.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	rang.add_child(mot)
	_confirmation = p
	_racine.add_child(p)
	p.reset_size()
	var fin := Vector2(_taille_ecran().x - p.size.x - 6, _onglet_maj.get_global_rect().end.y + 6).round()
	p.position = fin - Vector2(0, 6)
	p.modulate.a = 0.0
	if reussie:
		Sons.interface("reussi")
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(p, "position", fin, 0.15)
	tw.tween_interval(2.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


func _sur_sac_plein() -> void:
	if Time.get_ticks_msec() - _refus_ms < 1500:
		return
	_refus_ms = Time.get_ticks_msec()
	secouer(_bouton_sac)
	if partie and partie.humain and is_instance_valid(partie.humain):
		var quoi := "phrase_plein"
		if Etat.capacite_reserve > 0.0:
			quoi = "phrase_tout_plein" if Etat.au_camp else "phrase_plein_camp"
		phrase_au_dessus(str(Etat.portage().get(quoi, "")), partie.humain)


## Motif d'ornement répété (frise, cordon) sur toute la longueur disponible.
func _motif(chemin: String, taille_min: Vector2) -> TextureRect:
	var m := TextureRect.new()
	m.texture = Donnees.texture(chemin)
	m.stretch_mode = TextureRect.STRETCH_TILE
	m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	m.custom_minimum_size = taille_min
	m.size_flags_vertical = Control.SIZE_FILL
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m


## Toucher dans le sac : un vêtement s'enfile, un outil ou un vivre se prend en main, autre chose montre
## seulement sa fiche.
## Avec Ctrl (action « pile »), la chose part dans la barre du bas.
func _toucher_sac(id: String) -> void:
	_sac_choix = id
	_sac_rebut = 0
	if pile_demandee():
		_vers_la_barre(id)
		return
	if Etat.se_porte(id) != "" and Etat.porter(id):
		Sons.interface("ouvrir")
	elif (Etat.est_outil(id) or Etat.est_aliment(id)) and not Etat.est_en_main(id):
		Etat.equiper(id)
	else:
		_rafraichir_panneau()


func sac_ouvert() -> bool:
	return _panneau != null and _panneau_nom == "sac"


## Du sac à la barre du bas (demande d'Axel, 22/12 : Ctrl + clic, ou appui long) : la case où la chose
## arrive, ou est déjà, clignote ; barre pleine, une petite phrase le dit.
func _vers_la_barre(id: String) -> void:
	var e := Etat.envoyer_dans_la_barre(id)
	if e == "":
		Etat.refuser_pour("barre_pleine")
	else:
		barre.signaler(e)


## Le sac jaillit de son icône : il grandit depuis elle avec un léger rebond, puis ses cases
## apparaissent une à une.
func _animer_ouverture_sac() -> void:
	var p := _panneau
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(p) or p != _panneau:
		return
	var o: Dictionary = Donnees.inventaire.get("ouverture", {})
	var duree := float(o.get("duree_s", 0.24))
	var depart := float(o.get("echelle_depart", 0.35))
	var sac_centre := _bouton_sac.get_global_rect().get_center()
	p.pivot_offset = (sac_centre - p.position).clamp(Vector2.ZERO, p.size)
	p.scale = Vector2(depart, depart)
	var tw := create_tween().set_parallel()
	tw.tween_property(p, "modulate:a", 1.0, duree * 0.6)
	tw.tween_property(p, "scale", Vector2.ONE, duree).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var pas := float(o.get("cascade_s", 0.018))
	var i := 0
	for c in p.find_children("*", "Button", true, false):
		if c.get_parent() is GridContainer or c.get_parent() is VBoxContainer:
			c.modulate.a = 0.0
			tw.tween_property(c, "modulate:a", 1.0, 0.12).set_delay(duree * 0.4 + pas * i)
			i += 1


func _animer_fermeture_sac(p: Control) -> void:
	var sac_centre := _bouton_sac.get_global_rect().get_center()
	p.pivot_offset = (sac_centre - p.position).clamp(Vector2.ZERO, p.size)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween().set_parallel()
	tw.tween_property(p, "scale", Vector2(0.3, 0.3), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(p, "modulate:a", 0.0, 0.13)
	tw.chain().tween_callback(p.queue_free)
var _icones_objets: Dictionary = {}


## Une recette vient d'être trouvée : elle est notée dans le livre, qui clignote à l'atelier.
func _sur_recette(id: String) -> void:
	if Etat.acteur != 0:
		return
	_recettes_neuves[id] = true
	# la dernière recette trouvée est en tête de son chapitre (partie.recettes_visibles) : le livre
	# s'y ouvrira, sur la première double page
	_chapitre_recettes = Repertoire.chapitre_de("recettes", id)
	_double_livre = 0


## Icône de ce qu'une recette donne : la ressource produite, ou l'objet qu'elle pose.
func _icone_produit(r: Dictionary) -> Texture2D:
	var produit: Dictionary = r.get("produit", {})
	if not produit.is_empty() and Donnees.icone_ressource(produit.keys()[0]) != "":
		return Donnees.texture(Donnees.icone_ressource(produit.keys()[0]))
	if r.has("place_objet"):
		return _icone_objet(r["place_objet"])
	return null


## Icône du lieu requis par une recette (feu, grotte, bâtiment, bord de l'eau), ou null.
func icone_lieu_texture(r: Dictionary) -> Texture2D:
	# un outil demandé et absent du sac (kit d'allumage) passe avant le lieu
	var outil: String = str(r.get("requiert", {}).get("outil", ""))
	if outil != "" and not Etat.possede({outil: 1}):
		return Donnees.texture(str(Donnees.ressources.get(outil, {}).get("icone", "")))
	if r.has("pres_d_eau"):
		return Donnees.texture("ui/besoin_eau.png")
	var lieu: String = r.get("remplace", r.get("pres_de", ""))
	return _icone_objet(lieu) if lieu != "" else null


## Petite icône du lieu requis (près du feu, de la grotte, d'un bâtiment, au bord de l'eau).
func ajouter_icone_lieu(parent: Control, r: Dictionary) -> void:
	var lieu: String = r.get("remplace", r.get("pres_de", ""))
	var tex := icone_lieu_texture(r)
	var nom: String = Langue.t("au bord de l'eau") if r.has("pres_d_eau") else str(Donnees.objets.get(lieu, {}).get("nom", lieu))
	if tex == null:
		return
	var ic := TextureRect.new()
	ic.texture = tex
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.custom_minimum_size = Vector2(12, 12)
	ic.tooltip_text = Langue.t("Près : ") + nom if Donnees.lieu_de_fabrication(r) == "" else Donnees.ou_fabriquer(r)
	ic.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(ic)


## Première image d'un objet du monde, réduite à une icône (taille en unités d'interface).
## taille : hauteur au plus, en unités ; large : largeur au plus, si elle diffère.
func _icone_objet(id: String, taille := 12, large := 0) -> Texture2D:
	var cle := id if taille == 12 else "%s@%d,%d" % [id, taille, large]
	if _icones_objets.has(cle):
		return _icones_objets[cle]
	var sp: Dictionary = Donnees.objets.get(id, {}).get("sprite", {})
	if not sp.has("feuille"):
		return null
	var photo := Donnees.photo(id, large if large > 0 else taille, taille)
	if photo:
		_icones_objets[cle] = photo
		return photo
	var img := Donnees.image_art(sp["feuille"])
	var e := Donnees.ECHELLE_ART
	if sp.has("cadre"):
		img = img.get_region(Rect2i(0, 0, int(sp["cadre"][0]) * e, int(sp["cadre"][1]) * e))
	var util := img.get_used_rect()
	if util.size.x > 0 and util.size.y > 0:
		img = img.get_region(util)
	var f := ceili(maxf(img.get_width() / float((large if large > 0 else taille) * e), img.get_height() / float(taille * e)))
	if f > 1:
		img.resize(max(1, img.get_width() / f), max(1, img.get_height() / f), Image.INTERPOLATE_NEAREST)
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(Vector2i(max(1, img.get_width() / e), max(1, img.get_height() / e)))
	_icones_objets[cle] = t
	return t


# ------------------------------------------------------------------ carte du monde
## La carte du monde de la partie (vue de dessus), ou null.
func _atlas() -> Atlas:
	if partie == null or partie.monde == null:
		return null
	return partie.monde.get("atlas")


## Fenêtre de la carte : la peau dessinée de tout ce que la tribu a vu (scripts/vue_atlas.gd), et en
## dessous des galets : poser un repère ici, dézoomer, revenir sur le personnage, zoomer, montrer ou
## cacher ses repères à l'écran de jeu. Pas d'autre texte que le titre.
func _remplir_carte(boite: Control) -> void:
	var a := _atlas()
	if a == null:
		return
	var dessous: bool = partie.humain != null and partie.monde.sous_terre(partie.humain.position)
	var mine: bool = dessous and partie.monde.gen.est_mine(partie.monde.gen.rang_grotte(partie.humain.position))
	_titre(boite, str(Gisements.conf()["galerie"]["titre_carte"]) if mine else str(Donnees.grottes.get("carte", {}).get("titre", Langue.t("Carte"))) if dessous else Langue.t("Carte"))
	var ecran := _taille_ecran()
	var vue: Control = preload("res://scripts/vue_atlas.gd").new()
	vue.custom_minimum_size = Vector2(clampf(ecran.x - 80, 220, 440), clampf(ecran.y - 130, 110, 230)).floor()
	vue.preparer(a, self, partie)
	boite.add_child(vue)
	var rangee := HBoxContainer.new()
	rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	rangee.add_theme_constant_override("separation", 8)
	boite.add_child(rangee)
	var conf: Dictionary = Donnees.atlas.get("epingles", {})
	var taille := Vector2(28 if _barre_tactile else 22, 22)
	var bouton := func(nom: String, action: Callable) -> Button:
		var b := Button.new()
		b.name = nom
		b.custom_minimum_size = taille
		b.focus_mode = Control.FOCUS_NONE
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.pressed.connect(action)
		rangee.add_child(b)
		return b
	var poser: Button = bouton.call("PoserRepere", vue.epingler_ici)
	poser.icon = Donnees.texture(str(conf["icone_poser"]))
	poser.tooltip_text = str(conf["nom_poser"])
	_boutons_vue(rangee, vue, Langue.t("Revenir sur moi"), taille)
	var oeil: Button = bouton.call("OeilReperes", vue.basculer_epingles)
	var accorder := func():
		oeil.icon = Donnees.texture(vue.icone_oeil(a.epingles_a_l_ecran))
		oeil.tooltip_text = str(conf["nom_tous_montrer" if a.epingles_a_l_ecran else "nom_tous_cacher"])
		oeil.disabled = a.epingles.is_empty()
	accorder.call()
	vue.epingles_changees.connect(accorder)
	if vue._terres() != null:                  # les terres entre les cités (scripts/fenetre_terres.gd)
		var terres: Button = bouton.call("Terres", func(): _ouvrir("voisins", {"page": "terres"}))
		terres.icon = Donnees.texture("ui/territoires/terres_petit.png")
		terres.tooltip_text = str(Donnees.territoires["textes"]["titre"])


# ------------------------------------------------------------------ campement
## Menu du campement : les places au camp (logement), puis une carte par bâtiment que la tribu sait
## bâtir, avec son dessin et son coût en icônes. Toucher une carte : on choisit où le poser.
func _remplir_camp(boite: Control) -> void:
	if _chez_soi():
		_remplir_maison(boite)
		return
	var camp: Node = partie.camp
	_titre(boite, Langue.t("Bâtiments"))
	var tete := HBoxContainer.new()
	tete.add_theme_constant_override("separation", 4)
	boite.add_child(tete)
	if partie.feu_tribu() != null:
		_tete_logement(tete)
	# le livre, à la page des bâtiments : ce que fait chacun et avec quoi (demande d'Axel, 23/12)
	var livre := _bouton(tete, Langue.t("À quoi ça sert ?"), func(): ouvrir_batiment())
	livre.name = "AQuoiCaSert"
	livre.icon = Donnees.texture("ui/icone_livre.png")
	livre.focus_mode = Control.FOCUS_NONE
	livre.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	_avis_camp = _bouton(boite, "", func(): basculer("fabriquer"))
	_avis_camp.focus_mode = Control.FOCUS_NONE
	_avis_camp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_avis_camp.visible = false
	var grille := GridContainer.new()
	# quatre par ligne ; cinq quand la tête s'allonge des comptes de la cité, sans colonne vide à droite
	var pas := 80.0        # une carte de 76 et l'écart
	grille.columns = clampi(ceili((tete.get_combined_minimum_size().x + 4.0) / pas - 0.15), 4, maxi(4, int((_taille_ecran().x - 60.0) / pas)))
	grille.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grille.add_theme_constant_override("h_separation", 4)
	grille.add_theme_constant_override("v_separation", 4)
	boite.add_child(grille)
	var liste: Array = camp.recettes()
	if liste.is_empty():
		_ligne(boite, Langue.t("Aucun bâtiment connu pour l'instant : de nouveaux savoirs en ouvriront."), "ciel_3", 220)
	# retirer un bâtiment dont on ne veut plus (demande d'Axel, 23/12)
	if partie.monde.places.any(func(o): return is_instance_valid(o) and (not o.chantier.is_empty() or not camp.recette_du_bati(o).is_empty())):
		var d: Dictionary = Donnees.camp["deconstruire"]
		var retirer := _tuile(grille, d["icone"], d["textes"]["deconstruire"], func():
			fermer_panneau()
			if _vue_haute():
				vue_cite.choisir("effacer")
			else:
				outils.commencer())
		retirer.name = "Deconstruire"
		retirer.custom_minimum_size = Vector2(76, 66)
	for r in liste:
		grille.add_child(_carte_batiment(r))
		# sans feu de la tribu, presque rien ne se bâtit : on le dit avant même qu'on essaie
		var v: Dictionary = camp.verifier(r)
		if not v["ok"] and partie.feu_tribu() == null and not _avis_camp.visible:
			_aviser_camp(v["raison"])


# ------------------------------------------------------------------ chez soi
## Le personnage est-il dans une habitation ? (scripts/interieurs.gd)
func _chez_soi() -> bool:
	return partie != null and "interieurs" in partie and partie.interieurs != null and partie.interieurs.rang_ici() >= 0


## Dans une habitation, la fenêtre Bâtiments devient celle de la maison (demande d'Axel du 23/12 :
## « construire comme si c'était ma maison ») : ce qu'on peut y poser, puis ce qui y est déjà ; toucher
## un meuble le déplace, la main le reprend et rend ce qu'il a coûté.
func _remplir_maison(boite: Control) -> void:
	var it: Node = partie.interieurs
	var mots: Dictionary = Donnees.interieurs["fenetre"]
	var rang: int = it.rang_ici()
	_titre(boite, str(mots["titre"]))
	_avis_camp = _bouton(boite, "", func(): pass)
	_avis_camp.focus_mode = Control.FOCUS_NONE
	_avis_camp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avis_camp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_avis_camp.visible = false
	if Etat.gestion_tribu:
		_centrer(_ligne(boite, str(mots["confort"]) % [roundi(it.confort()), int(Donnees.interieurs["confort_max"])], "ciel_3", 300))
	var grille := GridContainer.new()
	grille.name = "APoser"
	grille.columns = int(mots["colonnes"])
	grille.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grille.add_theme_constant_override("h_separation", 4)
	grille.add_theme_constant_override("v_separation", 4)
	boite.add_child(grille)
	for r in it.recettes():
		grille.add_child(_carte_meuble(r, it.refus(r, rang), it.risque(r, rang)))
	_centrer(_ligne(boite, str(mots["deja"]), "ciel_4", 120))
	var la: Array = it.meubles(rang)
	if la.is_empty():
		_centrer(_ligne(boite, str(mots["vide"]), "ciel_3", 240))
	var poses := GridContainer.new()
	poses.name = "DejaLa"
	poses.columns = int(mots["colonnes_la"])
	poses.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	poses.add_theme_constant_override("h_separation", 8)
	poses.add_theme_constant_override("v_separation", 4)
	boite.add_child(poses)
	for o in la:
		poses.add_child(_pose_meuble(o))


## Dessin d'un meuble agrandi d'un nombre entier de fois (pixels nets), sans dépasser cote unités.
func _image_meuble(parent: Control, id: String, cote: int) -> TextureRect:
	var img := TextureRect.new()
	img.name = "Image"
	img.texture = _icone_objet(id, cote)
	img.texture_filter = Donnees.filtre()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_SCALE
	var t := img.texture.get_size()
	img.custom_minimum_size = t * maxf(1.0, floorf(cote / maxf(t.x, t.y) * 2.0) / 2.0)
	img.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	img.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(img)
	return img


## Son nom, en un mot ou deux (data/carte/interieurs.json « noms »).
func _nom_meuble(parent: Control, id: String) -> void:
	var l := Label.new()
	l.name = "Nom"
	l.text = str(Donnees.interieurs["fenetre"]["noms"].get(id, Donnees.objets[id].get("nom", id)))
	l.add_theme_color_override("font_color", _encre("ciel_4"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)


func _colonne_meuble(b: Button) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	col.add_theme_constant_override("separation", 0)
	b.add_child(col)
	return col


## Un meuble à poser : son dessin, son nom et son coût. On ne peut pas le payer, ou il ne va pas ici : la fenêtre
## reste ouverte et dit pourquoi. risque : il mettrait le feu à la maison ; on prévient une première fois.
func _carte_meuble(r: Dictionary, refus: String, risque := false) -> Button:
	var carte := Button.new()
	carte.name = str(r["id"])
	carte.focus_mode = Control.FOCUS_NONE
	var mots: Dictionary = Donnees.interieurs["fenetre"]
	carte.custom_minimum_size = Vector2(mots["case"][0], mots["case"][1])
	carte.tooltip_text = str(r["nom"])
	var prix: Dictionary = {} if Etat.creatif else r.get("cout", {})
	carte.pressed.connect(func():
		var raison := refus
		if raison == "" and not Etat.possede(prix):
			raison = Langue.t("Il manque : ") + Etat.manquants(prix)
		if raison == "" and risque:
			raison = partie.interieurs.avertir()
		if raison != "":
			_aviser_maison(raison)
			return
		fermer_panneau()
		partie.commencer_meuble(r))
	var col := _colonne_meuble(carte)
	var fond := _vignette(col)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(centre)
	_image_meuble(centre, str(r["place_objet"]), int(mots["image_px"]))
	if refus != "":
		_signe_empeche(fond)
	if risque:
		var feu := TextureRect.new()
		feu.name = "Risque"
		feu.texture = Donnees.texture(str(Donnees.interieurs["feu"]["icone"]))
		feu.position = Vector2(4, 4)
		feu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(feu)
	var coeur := HBoxContainer.new()
	coeur.alignment = BoxContainer.ALIGNMENT_CENTER
	coeur.add_theme_constant_override("separation", 1)
	coeur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(coeur)
	_nom_meuble(coeur, str(r["place_objet"]))
	var confort := int(Donnees.objets[r["place_objet"]].get("confort", 0))
	if confort > 0:      # après son nom, ce qu'il rend chaque jour à la tribu
		var ic := TextureRect.new()
		ic.texture = Donnees.texture(str(mots["confort_icone"]))
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(9, 9)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coeur.add_child(ic)
		var plus := Label.new()
		plus.name = "Confort"
		plus.text = "+%d" % confort
		plus.add_theme_font_size_override("font_size", 9)
		plus.add_theme_color_override("font_color", _encre("ciel_4"))
		plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coeur.add_child(plus)
	var cout := _rangee_ressources(col, prix, "ciel_4" if Etat.possede(prix) else "sable_2")
	cout.alignment = BoxContainer.ALIGNMENT_CENTER
	cout.add_theme_constant_override("separation", 2)
	cout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return carte


func _aviser_maison(raison: String) -> void:
	_avis_camp.text = raison
	# une phrase longue passe à la ligne au lieu d'élargir la fenêtre
	_avis_camp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_avis_camp.custom_minimum_size.x = 300
	_avis_camp.visible = true
	var tw := _avis_camp.create_tween().set_loops(2)
	tw.tween_property(_avis_camp, "modulate", Color(1.0, 0.55, 0.5), 0.12)
	tw.tween_property(_avis_camp, "modulate", Color.WHITE, 0.2)


## Un meuble déjà là : le toucher le déplace, le bouton d'à côté le reprend.
func _pose_meuble(o: Node) -> Control:
	var mots: Dictionary = Donnees.interieurs["fenetre"]
	var paire := HBoxContainer.new()
	paire.add_theme_constant_override("separation", 0)
	var b := Button.new()
	b.name = "Deplacer"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(mots["case_la"][0], mots["case_la"][1])
	var col := _colonne_meuble(b)
	_image_meuble(col, str(o.def["id"]), int(mots["image_la_px"]))
	_nom_meuble(col, str(o.def["id"]))
	b.tooltip_text = Langue.t("%s : %s") % [mots["deplacer"], o.def.get("nom", "")]
	b.pressed.connect(func():
		fermer_panneau()
		if is_instance_valid(o):
			partie.commencer_meuble(partie.interieurs.recette_de(o), o))
	paire.add_child(b)
	var k := Button.new()
	k.name = "Reprendre"
	k.icon = Donnees.texture(str(Donnees.camp.get("plan", {}).get("icone_demonter", "ui/plan_demonter.png")))
	k.focus_mode = Control.FOCUS_NONE
	k.custom_minimum_size = Vector2(30, mots["case_la"][1])
	k.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.tooltip_text = Langue.t("%s (rend %s)") % [mots["reprendre"], Donnees.texte_cout(partie.interieurs.recette_de(o).get("cout", {}))]
	k.pressed.connect(func():
		if is_instance_valid(o):
			partie.interieurs.reprendre(o)
			paire.queue_free())
	paire.add_child(k)
	return paire


## Fenêtre Bâtiments : pourquoi ce bâtiment ne peut pas se poser. S'il manque le feu de la tribu, son
## dessin accompagne la phrase, et la toucher mène à l'atelier, où il se fabrique.
func _aviser_camp(raison: String) -> void:
	var sans_feu: bool = partie.feu_tribu() == null
	_avis_camp.text = raison
	_avis_camp.icon = _icone_objet(str(Donnees.population["tribu"].get("camp_objet", "")), 14) if sans_feu else null
	_avis_camp.mouse_filter = Control.MOUSE_FILTER_STOP if sans_feu else Control.MOUSE_FILTER_IGNORE
	_avis_camp.visible = raison != ""


## Un bâtiment refusé vient d'être touché : l'avis clignote.
func _refuser_batiment(raison: String) -> void:
	_aviser_camp(raison)
	var tw := _avis_camp.create_tween().set_loops(2)
	tw.tween_property(_avis_camp, "modulate", Color(1.0, 0.55, 0.5), 0.12)
	tw.tween_property(_avis_camp, "modulate", Color.WHITE, 0.2)


func _cite_vivante() -> bool:
	return partie != null and partie.monde != null and partie.monde.get("cite") != null and partie.monde.cite.existe()


## Places pour dormir au camp / membres de la tribu.
func _tete_logement(tete: Control) -> void:
	var ic := TextureRect.new()
	ic.texture = Donnees.texture("ui/icone_logement.png")
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.tooltip_text = Langue.t("Places pour dormir au camp / membres de la tribu")
	ic.mouse_filter = Control.MOUSE_FILTER_PASS
	tete.add_child(ic)
	var places := int(Etat.camp_effets.get("places", 0))
	var l := Label.new()
	l.text = "%d / %d" % [places, Etat.membres.size()]
	if _cite_vivante():        # deux comptes : les tiens au camp, et les habitants de la cité
		l.text += "  " + str(Donnees.cite["vue"]["textes"]["les_tiens"])
	if places < Etat.membres.size():
		l.text += "  " + str(Donnees.camp.get("logement", {}).get("mot_manque", ""))
	l.add_theme_color_override("font_color", _encre("ciel_4" if places >= Etat.membres.size() else "fruit_2"))
	tete.add_child(l)
	if _cite_vivante():
		var cite: Node2D = partie.monde.cite
		var c := Label.new()
		c.text = str(Donnees.cite["vue"]["textes"]["compte_cite"]) % [cite.places(), cite.population()]
		c.tooltip_text = Langue.t("Places dans les maisons / habitants de la cité")
		c.mouse_filter = Control.MOUSE_FILTER_PASS
		c.add_theme_color_override("font_color", _encre("ciel_4" if cite.places() >= cite.population() else "fruit_2"))
		tete.add_child(c)
	if Etat.capacite_reserve > 0.0:
		tete.add_child(JaugePoids.creer("ui/reserve_ouvrir.png", Etat.poids_de(Etat.reserve), Etat.capacite_reserve,
			Langue.t("La réserve du camp"), _encre("ciel_4"), 52.0))


## Fond clair d'un bâtiment ou d'un meuble dans sa fenêtre (Axel, 24/12) : peau, lin, marbre ou parchemin
## selon l'habillage de l'âge (« fenetre_vignette », outils/assets_vignettes.py).
func _vignette(parent: Control) -> TextureRect:
	var fond := TextureRect.new()
	fond.name = "Vignette"
	fond.texture = Donnees.texture(str(_habillage().get("fenetre_vignette", "ui/vignette_peau.png")))
	fond.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	fond.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fond)
	return fond


## Ce qui n'est pas encore possible garde son dessin entier et porte ce signe ; le toucher dit pourquoi.
func _signe_empeche(fond: Control, cote := 0.0) -> void:
	var s := TextureRect.new()
	s.name = "Empeche"
	s.texture = Donnees.texture("ui/empeche.png")
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var taille := s.texture.get_size()
	if cote > 0.0:      # petite vignette : un signe plus petit, le dessin reste devant
		taille = Vector2(cote, cote)
		s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		s.size = taille
	s.position = Vector2(3, fond.get_combined_minimum_size().y - taille.y - 3)
	fond.add_child(s)


## Une carte du menu Bâtiments : le dessin du bâtiment et son coût en icônes (vert si le sac a
## déjà tout, sinon pâle : le plan se pose quand même, on y apportera les ressources ensuite).
## Toucher la carte : on choisit où poser le plan fantôme.
func _carte_batiment(r: Dictionary) -> Button:
	var camp: Node = partie.camp
	if true:
		var v: Dictionary = camp.verifier(r)
		var carte := Button.new()
		carte.focus_mode = Control.FOCUS_NONE
		carte.custom_minimum_size = Vector2(76, 66)
		carte.tooltip_text = "%s\n%s" % [r.get("nom", ""), v["raison"]] if not v["ok"] else str(r.get("nom", ""))
		carte.pressed.connect(func():
			# refusé : la fenêtre reste ouverte et dit pourquoi (elle se fermait sans rien poser)
			var refus: Dictionary = camp.verifier(r)
			if not refus["ok"]:
				_refuser_batiment(refus["raison"])
				return
			fermer_panneau()
			partie.commencer_placement(r))
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.offset_top = 2
		col.add_theme_constant_override("separation", 1)
		carte.add_child(col)
		var fond := _vignette(col)
		var img := TextureRect.new()
		img.texture = _icone_objet(r["place_objet"], 44, 60)
		img.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		img.set_anchors_preset(Control.PRESET_FULL_RECT)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond.add_child(img)
		# trois ressources par ligne au plus : à quatre, le dernier nombre déborderait du cadre
		var prix: Dictionary = r.get("cout", {})
		var teinte := "ciel_4" if Etat.possede(prix) else "sable_2"
		var ids: Array = prix.keys()
		for k in range(0, ids.size(), 3):
			var part := {}
			for id in ids.slice(k, k + 3):
				part[id] = prix[id]
			var cout := _rangee_ressources(col, part, teinte)
			cout.alignment = BoxContainer.ALIGNMENT_CENTER
			cout.add_theme_constant_override("separation", 2)
			cout.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if Pont.est(r):      # le prix d'un mètre
			var par := Label.new()
			par.text = str(Pont.conf()["textes"]["par_metre"])
			par.add_theme_font_size_override("font_size", 10)
			par.add_theme_color_override("font_color", _encre(teinte))
			col.get_child(-1).add_child(par)
		carte.custom_minimum_size.y += 13.0 * maxf(0.0, ceilf(ids.size() / 3.0) - 1.0)
		if partie.camp.sur_place(r):
			var fl := TextureRect.new()
			fl.texture = _icone_objet(str(r.get("remplace", r.get("ameliore", ""))), 10)
			fl.position = Vector2(6, 6)
			fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			carte.add_child(fl)
		if not v["ok"]:
			_signe_empeche(fond)
		# à quoi il sert, en image, dans le coin ; le toucher ouvre sa page du livre
		var usage := Repertoire.icone_usage(str(r["place_objet"]))
		if usage != "":
			var u := Button.new()
			u.name = "Usage"
			u.icon = Donnees.texture(usage)
			u.expand_icon = true                                     # sinon le bouton grandit avec elle, et elle sort de sa pastille
			u.add_theme_constant_override("icon_max_width", 12)      # une grande icône débordait de sa pastille
			u.flat = true
			for etat in ["normal", "hover", "pressed", "focus"]:
				u.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
			u.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			u.focus_mode = Control.FOCUS_NONE
			u.size = Vector2(18, 18)
			u.position = Vector2(55, 3)
			var cuir := TextureRect.new()       # une pastille de cuir : le signe se lit aussi sur le fond clair
			cuir.texture = Donnees.texture("ui/barre/pastille.png")
			cuir.position = Vector2(2, 2)
			cuir.show_behind_parent = true
			cuir.mouse_filter = Control.MOUSE_FILTER_IGNORE
			u.add_child(cuir)
			u.tooltip_text = Langue.t("À quoi ça sert")
			u.pressed.connect(func(): ouvrir_batiment(str(r["id"])))
			carte.add_child(u)
		return carte
	return null


# ------------------------------------------------------------------ plans fantômes
## Le « ? » flotte au-dessus du plan fantôme le plus proche du meneur ; toucher le « ? » ouvre la
## bulle de ce qu'il manque, en symboles (icône et nombre). À côté, déplacer ou annuler le chantier
## (outils_chantier.gd). Vu d'en haut, c'est le chantier touché (viser_plan) qui les montre.
func _suivre_plan() -> void:
	var pc: Dictionary = Donnees.camp.get("plan", {})
	if Engine.get_process_frames() % 8 == 0 or (_plan_vise != null and not is_instance_valid(_plan_vise)):
		var vise: Node = null
		var d := float(pc.get("question_px", 72))
		if _panneau != null or not partie.placement.is_empty() or outils.actif or trace.actif:
			pass
		elif _vue_haute():
			if is_instance_valid(_plan_vise) and not _plan_vise.is_queued_for_deletion() and vue_cite.outil == "":
				vise = _plan_vise
		else:
			for o in partie.camp.chantiers():
				var dd: float = o.position.distance_to(partie.humain.position)
				if dd <= d:
					d = dd
					vise = o
		if vise != _plan_vise:
			_plan_vise = vise
			_fermer_bulle_plan()
	_question.visible = _plan_vise != null and not is_instance_valid(outils.bulle)
	if _plan_vise == null:
		outils.suivre_plan(null, Rect2())
		return
	var haut: float = _plan_vise.rect_clic().size.y - 2.0
	var ecran: Vector2 = partie.monde.vers_ecran(_plan_vise.position, haut)
	var p := (ecran / scale - Vector2(_question.size.x / 2, _question.size.y + 2 + sin(Time.get_ticks_msec() / 300.0))).round()
	_question.position = p
	outils.suivre_plan(_plan_vise, Rect2(p, _question.size))
	if is_instance_valid(_bulle_plan):
		if Engine.get_process_frames() % 10 == 0:
			_remplir_bulle_plan()
		var b := _bulle_plan.size
		var ec := _taille_ecran()
		_bulle_plan.position = Vector2(clampf(p.x + _question.size.x / 2 - b.x / 2, 2, ec.x - b.x - 2),
			clampf(p.y - b.y - 2, 2, ec.y - b.y - 2)).round()


## Où finit, vers le haut, ce qui flotte au-dessus du plan o (« ? », bulle ouverte) : la flèche du guide
## se pose plus haut, elle cachait le « ? » (critique du 23/12). INF : rien au-dessus.
func haut_du_plan(o: Node) -> float:
	if o != _plan_vise or not _question.visible:
		return INF
	return minf(_question.position.y, _bulle_plan.position.y if is_instance_valid(_bulle_plan) else INF)


## Vu d'en haut : le chantier touché montre son « ? » et ses boutons ; null les retire.
func viser_plan(o: Node) -> void:
	if o == _plan_vise:
		return
	_plan_vise = o
	_fermer_bulle_plan()


func _basculer_bulle_plan() -> void:
	if is_instance_valid(_bulle_plan):
		_fermer_bulle_plan()
		return
	if not is_instance_valid(_plan_vise):
		return
	Sons.interface("ouvrir")
	_bulle_plan = PanelContainer.new()
	var st: StyleBox = _theme.get_stylebox("panel", "TooltipPanel") if _theme.has_stylebox("panel", "TooltipPanel") else null
	if st:
		_bulle_plan.add_theme_stylebox_override("panel", st)
	_bulle_plan.theme = _theme
	_racine.add_child(_bulle_plan)
	_bulle_cle = ""
	_remplir_bulle_plan()


## Contenu de la bulle : le bâtiment à venir, ce qu'il manque (vert si le sac l'a, sinon pâle),
## et la croix rouge pour refermer.
func _remplir_bulle_plan() -> void:
	if not is_instance_valid(_bulle_plan) or not is_instance_valid(_plan_vise):
		return
	var camp: Node = partie.camp
	var m: Dictionary = camp.manque(_plan_vise)
	var cle := str(m) + str(Etat.inventaire.hash())
	if cle == _bulle_cle:
		return
	_bulle_cle = cle
	for c in _bulle_plan.get_children():
		c.queue_free()
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 4)
	_bulle_plan.add_child(rangee)
	var r: Dictionary = camp.recette(str(_plan_vise.chantier.get("recette", "")))
	var img := TextureRect.new()
	img.texture = _icone_objet(str(r.get("place_objet", "")), 16)
	img.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	img.tooltip_text = str(r.get("nom", ""))
	rangee.add_child(img)
	for id in m:
		var a := {id: m[id]}
		_rangee_ressources(rangee, a, "ciel_4" if Etat.disponible(str(id)) >= int(m[id]) else "fruit_2", true)
	var croix := TextureButton.new()
	croix.texture_normal = Donnees.texture("ui/fermer_croix.png")
	croix.texture_pressed = Donnees.texture("ui/fermer_croix_presse.png")
	croix.focus_mode = Control.FOCUS_NONE
	croix.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	croix.pressed.connect(_fermer_bulle_plan)
	rangee.add_child(croix)
	_bulle_plan.reset_size()


func _fermer_bulle_plan() -> void:
	if is_instance_valid(_bulle_plan):
		_bulle_plan.queue_free()
	_bulle_plan = null


## Cercle de tâches autour d'un villageois : une icône par tâche possible, plus « diriger ».
# ------------------------------------------------------------------ fenêtre « Tribu »
## Le nom de ce qu'on est devenu (data/population.json « appellations ») : la première ligne dont
## les conditions sont remplies (savoir maîtrisé, nombre de membres).
func appellation_tribu() -> String:
	for a in Donnees.population.get("appellations", []):
		if not a.has("nom"):
			continue
		if a.has("savoir") and Technologies.etat(str(a["savoir"])) != Technologies.MAITRISEE:
			continue
		if Etat.membres.size() < int(a.get("membres_min", 0)):
			continue
		return str(a.get("nom", Langue.t("Tribu")))
	return Langue.t("Tribu")


## Qui on est (demande d'Axel, 21/12) : noms et âges rangés ici au lieu d'être écrits sur
## l'écran de jeu. Une ligne par membre : nom, âge, ses réservoirs ; la toucher le fait diriger.
func _remplir_tribu(boite: Control) -> void:
	_titre(boite, appellation_tribu())
	var tete := HBoxContainer.new()
	tete.alignment = BoxContainer.ALIGNMENT_CENTER
	tete.add_theme_constant_override("separation", 3)
	boite.add_child(tete)
	var cadran := CadranSaisons.new()
	cadran.tooltip_text = EffetsCiel.saison()
	tete.add_child(cadran)
	var calendrier := Calendrier.new()
	calendrier.tooltip_text = Calendrier.bulle()
	tete.add_child(calendrier)
	var jour := Label.new()
	jour.text = Langue.t("Jour %d") % (Etat.jour + 1)
	jour.add_theme_color_override("font_color", _encre("ciel_3"))
	tete.add_child(jour)
	if _cite_vivante():
		var tous := _ligne(boite, str(Donnees.cite["vue"]["textes"]["tiens_et_habitants"]) % [Etat.membres.size(), partie.monde.cite.population()], "ciel_3", 210)
		tous.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Etat.gestion_tribu:
		_ligne_commune(boite)
	var liste := VBoxContainer.new()
	liste.add_theme_constant_override("separation", 2)
	boite.add_child(liste)
	var dirige: int = partie.humain.membre_id if partie and partie.humain else -1
	var k := au_doigt(28) / 28.0      # sur un petit écran, les mots grandissent avec leur ligne
	for m in Etat.membres:
		var id := int(m["id"])
		var rangee := Button.new()
		rangee.focus_mode = Control.FOCUS_NONE
		rangee.custom_minimum_size = Vector2(roundf(190 * k), au_doigt(18 if Etat.gestion_tribu else 25))      # avant le feu, ses jauges et leurs chiffres
		rangee.tooltip_text = Langue.t("Tu le diriges") if id == dirige else Langue.t("Diriger")
		var h: Node2D = partie.humains.get(id) if partie and "humains" in partie else null
		rangee.disabled = partie.gouverne() or id == dirige or h == null or not is_instance_valid(h) or h.get("distant") == true
		var pourquoi := "gouverne" if partie.gouverne() else "deja_dirige" if id == dirige else ("ami_dirige" if is_instance_valid(h) else "absent")
		expliquer(rangee, func(): return mot_refus(pourquoi))
		if not rangee.disabled:
			rangee.pressed.connect(func():
				fermer_panneau()
				partie.selectionner(h))
		liste.add_child(rangee)
		var r := HBoxContainer.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.offset_left = 5
		r.offset_right = -4
		r.add_theme_constant_override("separation", 4)
		rangee.add_child(r)
		var nom := Label.new()
		nom.text = str(m.get("nom", "?"))
		nom.custom_minimum_size.x = roundf(62 * k)
		nom.add_theme_font_size_override("font_size", roundi(10 * k))
		nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nom.add_theme_color_override("font_color", _encre("sable_3" if id == dirige else "ciel_4"))
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(nom)
		var age := Label.new()
		age.text = Etat.age_en_clair(m)
		age.custom_minimum_size.x = roundf(38 * k)
		age.add_theme_font_size_override("font_size", roundi(10 * k))
		age.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		age.add_theme_color_override("font_color", _encre("ciel_3"))
		age.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(age)
		# ses besoins en petits réservoirs, comme en haut de l'écran ; au feu de la tribu ils sont
		# communs (ligne du haut)
		if Etat.gestion_tribu:
			continue
		var res := Control.new()
		res.custom_minimum_size = Vector2(PAS_RESERVOIR * Donnees.besoins.size(), 21)
		res.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		res.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var besoins: Dictionary = m.get("besoins", {})
		res.draw.connect(func():
			var x := 0.0
			for b in Donnees.besoins:
				var v: float = besoins.get(b["id"], 0.0) / float(b["max"])
				var alerte: bool = besoins.get(b["id"], 0.0) <= float(b.get("seuil_alerte", 0)) or en_chute([id, b["id"]])
				_chiffre_jauge(Vector2(x, 1), v, alerte, res)
				x += _reservoir(str(b.get("reservoir", "")), Vector2(x, 1), v, alerte, b.get("icone", ""), res))
		r.add_child(res)


## Au feu de la tribu, tout le monde partage les mêmes besoins : état, vivres et eau, une fois.
func _ligne_commune(boite: Control) -> void:
	var conf: Dictionary = Donnees.affichage_tribu
	var noms: Dictionary = conf.get("noms", {})
	var jours := Etat.jours_de_vivres()
	var rangee := HBoxContainer.new()
	rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	rangee.add_theme_constant_override("separation", 8)
	boite.add_child(rangee)
	for l in [
		["eau", 1.0 if Etat.eau_au_camp() else 0.1, not Etat.eau_au_camp(), "",
			str(noms.get("eau_proche" if Etat.eau_au_camp() else "eau_loin", ""))],
		["vivres", jours / float(conf.get("jours_pleins", 3)), jours < 1.0, Langue.t("%s j") % JaugePoids.nombre(floorf(jours * 10.0) / 10.0),
			str(noms.get("vivres", "%s")) % JaugePoids.nombre(floorf(jours * 10.0) / 10.0)],
		["etat", Etat.etat_tribu / 100.0, Etat.etat_tribu <= 20.0, "%d %%" % roundi(Etat.etat_tribu), "%s\n%s" % [noms.get("etat", ""), Etat.raison_vie()]]]:
		var paire := HBoxContainer.new()
		paire.add_theme_constant_override("separation", 1)
		paire.tooltip_text = l[4]
		paire.mouse_filter = Control.MOUSE_FILTER_PASS
		rangee.add_child(paire)
		var res := Control.new()
		res.custom_minimum_size = Vector2(PAS_RESERVOIR, 15)
		res.mouse_filter = Control.MOUSE_FILTER_IGNORE
		res.draw.connect(func(): _reservoir(str(conf.get(l[0], "")), Vector2(0, 1), l[1], l[2], "", res))
		paire.add_child(res)
		if l[3] != "":
			var t := Label.new()
			t.text = l[3]
			t.add_theme_color_override("font_color", _encre("fruit_2" if l[2] else "ciel_3"))
			paire.add_child(t)


# ------------------------------------------------------------------ petit nom au survol
## Ce qui est sous la souris (ou sous le doigt qui vient de toucher) se nomme en petit, près du
## pointeur (demande d'Axel, 21/12) : un bouton, une ressource du sac, un objet ou un membre de la
## tribu sur la carte. Les textes viennent des « tooltip_text » des contrôles et des données.
func _suivre_etiquette() -> void:
	var texte := ""
	var vp := get_viewport()
	var tactile := _barre_tactile
	# au doigt, le nom reste un instant après le toucher puis s'efface
	var yeux: bool = par_ses_yeux() and _panneau == null and (tactile or partie.vue3d.regard.tenue()) and _anneau == null and not trace.actif and not outils.actif
	if tactile and not yeux and Time.get_ticks_msec() / 1000.0 > _etiquette_jusqu:
		_etiquette.visible = false
		return
	var sur := vp.gui_get_hovered_control() if not yeux else null
	var c: Control = sur
	while c != null and c.tooltip_text == "":
		c = c.get_parent() as Control
	# un bâtiment à poser : c'est lui qu'on regarde, et le nom de ce qui est dessous cachait la raison du
	# refus ; seuls les boutons de la pose se nomment
	var pose := _placement != null and _placement.visible
	if pose and (c == null or not _placement.is_ancestor_of(c)) or commandement != null and commandement.visible and c == null:
		_etiquette.visible = false
		return
	# une fenêtre ouverte : seuls ses propres éléments (et sa croix) se nomment
	if c != null and _panneau != null and is_instance_valid(_panneau) and not _panneau.is_ancestor_of(c) and c != _croix and c.get_parent() != barre:
		c = null
		sur = _panneau
	if c != null and c.is_visible_in_tree():
		texte = c.tooltip_text
		_etiquette_de = c
	elif yeux:
		texte = _nom_vise()
		_etiquette_de = null
	elif sur == null and _panneau == null and nom_de_jauge(_racine.get_local_mouse_position()) != "":
		texte = nom_de_jauge(_racine.get_local_mouse_position())      # une jauge, pas le décor derrière
		_etiquette_de = _besoins
	elif sur == null and _panneau == null and partie and partie.monde and not par_ses_yeux() and not (_vue_haute() and vue_cite.outil != ""):
		# la souris sur la carte : l'objet sous le pointeur, quelques fois par seconde
		# (jamais dans la même image que les autres recherches : 0 et 1, dans _process et heros_carte)
		if Engine.get_process_frames() % 6 == 4:
			_survol_monde = _objet_survole(partie.monde.vers_monde(get_viewport().get_mouse_position()))
		if is_instance_valid(_survol_monde):
			texte = _nom_dans_le_monde(_survol_monde)
			_etiquette_de = _survol_monde
	var mot: Label = _etiquette.get_child(0)
	if texte == "":
		_etiquette.visible = false
		return
	if mot.text != texte:
		mot.text = texte
		_etiquette.reset_size()
		if tactile and "\n" in texte:      # plusieurs lignes : le temps de les lire
			_etiquette_jusqu = Time.get_ticks_msec() / 1000.0 + 1.5 + 0.03 * texte.length()
	_etiquette.visible = true
	var p := _racine.get_local_mouse_position()
	var ecran := _taille_ecran()
	if yeux:      # sous le point du milieu, sans jamais le toucher
		p = ecran / 2.0
		_etiquette.reset_size()
		_etiquette.position = (p + Vector2(-_etiquette.size.x / 2.0, 11)).round()
		return
	var pos := p + Vector2(6, 9)
	# une icône de la barre : le nom se pose dessous, jamais par-dessus les icônes voisines
	if _etiquette_de is Control and _etiquette_de.get_parent() == _boutons:
		var r: Rect2 = (_etiquette_de as Control).get_global_rect()
		pos = Vector2(r.get_center().x - _etiquette.size.x / 2, r.end.y + 1)
		pos.x = clampf(pos.x, 2, ecran.x - _etiquette.size.x - 2)
	if pos.x + _etiquette.size.x > ecran.x - 2:
		pos.x = p.x - _etiquette.size.x - 4
	if pos.y + _etiquette.size.y > ecran.y - 2:
		pos.y = p.y - _etiquette.size.y - 4
	_etiquette.position = _hors_du_guide(pos, p).round()
	# le nom d'une chose du monde ne s'écrit pas par-dessus une phrase
	if not (_etiquette_de is Control) and _phrase != null and _phrase.visible \
			and _phrase.get_global_rect().grow(2).intersects(_etiquette.get_global_rect()):
		_etiquette.visible = false


## La bulle ne couvre jamais ce que dit le guide (critique du 23/12 : celle de la saison le cachait) :
## elle se range du côté du pointeur s'il y a la place, sinon sous la carte.
func _hors_du_guide(pos: Vector2, p: Vector2) -> Vector2:
	var t := _etiquette.size
	if guide == null or not guide._carte.is_visible_in_tree():
		return pos
	var r: Rect2 = guide._carte.get_global_rect()
	if not r.intersects(Rect2(pos, t)):
		return pos
	var a_gauche := r.position.x - t.x - 2.0
	var a_droite := r.end.x + 2.0
	if p.x <= r.get_center().x and a_gauche >= 2.0:
		return Vector2(a_gauche, pos.y)
	if p.x > r.get_center().x and a_droite + t.x <= _taille_ecran().x - 2.0:
		return Vector2(a_droite, pos.y)
	return Vector2(pos.x, r.end.y + 2.0)


## Au toucher (téléphone) : le nom se montre 1,5 seconde.
func _etiquette_au_toucher() -> void:
	_etiquette_jusqu = Time.get_ticks_msec() / 1000.0 + 1.5


func _objet_survole(p: Vector2) -> Node:
	if partie == null:
		return null
	if "humains" in partie:
		for id in partie.humains:
			var v: Node2D = partie.humains[id]
			if v == partie.humain and _en_3d() and partie.vue3d.regard.part > 0.0:
				continue                  # par ses yeux, on ne se montre pas soi-même
			if is_instance_valid(v) and v.has_method("rect_clic") and v.rect_clic().has_point(p):
				return v
	if partie.monde.has_method("objet_sous"):
		return partie.monde.objet_sous(p)
	return null


## Ce que montre le point du milieu : son nom, et la touche quand il est à portée de main.
func _nom_vise() -> String:
	if Engine.get_process_frames() % 3 != 1 and is_instance_valid(_survol_monde):
		return _mot_vise
	var v: Dictionary = _visee().vu()
	_survol_monde = v["o"]
	_mot_vise = ""
	if v["o"] == null or not v["pres"] and v["m"] > float(_visee().conf()["nomme_m"]):
		return ""
	_mot_vise = _nom_dans_le_monde(v["o"]) if v["quoi"] != "gens" else Langue.t("Parler")
	if v["pres"] and _mot_vise != "" and not _barre_tactile:
		_mot_vise = "%s · %s" % [Donnees.touche_de("agir"), _mot_vise]
	return _mot_vise


var _mot_vise := ""


func _nom_dans_le_monde(o: Node) -> String:
	if "membre_id" in o:
		var m := Etat.membre(o.membre_id)
		return "%s, %s" % [m.get("nom", ""), Etat.age_en_clair(m)] if not m.is_empty() else ""
	if "def" in o and o.def is Dictionary:
		var veine := Minage.nom_visible(o) if o.def.has("minage") else ""
		return veine if veine != "" else (o.nom_affiche() if o.has_method("nom_affiche") else str(o.def.get("nom", "")))
	return ""


func ouvrir_taches(h: Node2D) -> void:
	fermer_taches()
	if partie.camp == null:
		return
	_anneau_de = h
	_anneau = Control.new()
	_anneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.add_child(_anneau)
	var choix: Array = []
	if h.peut_travailler():
		choix = partie.camp.taches_possibles()
	else:
		phrase_au_dessus(mot_refus("enfant_tache"), h)
	var actuelle: String = h.tache()
	if not Etat.invite and partie.monde.ames != null:
		choix = choix + [{"id": "parler", "icone": "ui/icone_aide.png", "nom": Langue.t("Parler")}]
	var n := choix.size() + 1
	var rayon := 24.0 + maxf(0.0, n - 6) * 2.5
	for k in n:
		if k == 0 and (Etat.invite or partie.gouverne()):
			continue             # un invité garde son personnage
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(18, 18)
		b.size = Vector2(18, 18)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var a := -PI / 2 + TAU * k / n
		b.position = Vector2(cos(a), sin(a)) * rayon - Vector2(9, 9)
		if k == 0:
			b.icon = Donnees.texture("ui/taches/diriger.png")
			b.tooltip_text = Langue.t("Diriger %s") % str(Etat.membre(h.membre_id).get("nom", ""))
			b.pressed.connect(func():
				fermer_taches()
				partie.selectionner(h)
				maj_tribu())
		else:
			var t: Dictionary = choix[k - 1]
			b.icon = Donnees.texture(t["icone"])
			b.tooltip_text = str(t.get("nom", t["id"]))
			if t["id"] == actuelle:
				b.modulate = Donnees.couleur("sable_3").lightened(0.3)
				b.add_theme_stylebox_override("normal", _theme.get_stylebox("pressed", "Button"))
			b.pressed.connect(func():
				fermer_taches()
				if t["id"] == "parler":
					ouvrir_causerie(h)
				else:
					h.confier(t["id"]))
		_anneau.add_child(b)
	_suivre_anneau()


func fermer_taches() -> void:
	if _anneau:
		_anneau.queue_free()
	_anneau = null
	_anneau_de = null


func _suivre_anneau() -> void:
	if _anneau == null:
		return
	if not is_instance_valid(_anneau_de) or _panneau != null:
		fermer_taches()
		return
	var ecran: Vector2 = partie.monde.vers_ecran(_anneau_de.position)
	_anneau.position = (ecran / scale - Vector2(0, 14)).round()


## Fenêtre d'un bâtiment de production ou de transformation (scripts/fenetre_poste.gd).
const ScPoste := preload("res://scripts/fenetre_poste.gd")
var fenetres_postes := true      # le joueur automatique d'équilibrage les éteint


## Parler avec quelqu'un : il s'arrête et fait face tant que la fenêtre est ouverte (scripts/fenetre_causerie.gd).
var _parle_a = null


func ouvrir_causerie(n: Node) -> void:
	var f = partie.monde.ames.aborder(n)
	if f == null:
		return
	_parle_a = f
	_ouvrir("causerie", f)


func ouvrir_bete(bete: Node) -> void:
	_ouvrir("bete", bete)


## Les soldats et leur équipement : la fenêtre de la caserne.
func ouvrir_armee() -> void:
	_ouvrir("voisins", {"page": "armee"})


func ouvrir_poste(poste: Node) -> void:
	_ouvrir("poste", poste)


func _remplir_poste(boite: Control, poste) -> void:
	if not is_instance_valid(poste):
		fermer_panneau()
		return
	var f := ScPoste.new()
	f.name = "Poste"
	boite.add_child(f)
	f.construire(self, poste)


## Marchands (caravane, comptoir) : on choisit la marchandise, puis son prix (scripts/fenetre_echange.gd).
func ouvrir_echange(poste: Node) -> void:
	_ouvrir("echange", poste)


func _remplir_echange(boite: Control, poste) -> void:
	if not is_instance_valid(poste):
		fermer_panneau()
		return
	var f := preload("res://scripts/fenetre_echange.gd").new()
	f.name = "Echange"
	boite.add_child(f)
	f.construire(self, poste)


## Fiche dépliée (tous les détails) ou réduite à son résumé ; toute fiche s'ouvre réduite.
var _fiche_depliee := false


func ouvrir_fiche(id: String) -> void:
	_fiche_depliee = false
	_ouvrir("fiche", id)


func _remplir_fiche(boite: Control, id) -> void:
	var t: Dictionary = Donnees.technologies_par_id[id]
	var texte := Donnees.lire_fiche(t["fiche_savoir"])
	# le titre de la fiche devient le titre orné de la fenêtre
	if texte.begins_with("# "):
		var fin := texte.find("\n")
		_titre(boite, texte.substr(2, fin - 2 if fin > 0 else -1).strip_edges())
		texte = texte.substr(fin + 1) if fin > 0 else ""
	# ce que le savoir vient de débloquer, avant son histoire (qui prend toute la place une fois dépliée)
	if not _fiche_depliee:
		_remplir_debloque(boite, id, true)
	# d'abord le résumé seul ; « Afficher plus » le remplace par l'histoire complète (qui le redit en détail)
	var parties := Donnees.decouper_fiche(texte)
	var pliable: bool = parties["resume"] != "" and parties["details"] != ""
	if pliable:
		texte = parties["details"] if _fiche_depliee else parties["resume"]
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.text = _md_vers_bbcode(texte)
	if pliable and not _fiche_depliee:
		r.custom_minimum_size = Vector2(340, 0)
		r.fit_content = true
		r.scroll_active = false
	else:
		r.custom_minimum_size = Vector2(340, 150)    # titre orné au-dessus : la fenêtre tient sur un écran de téléphone
		r.scroll_active = true
	r.add_theme_font_size_override("normal_font_size", 10)
	r.add_theme_font_size_override("bold_font_size", 10)
	r.add_theme_font_size_override("italics_font_size", 10)
	boite.add_child(r)
	# italique : la police du jeu penchée (elle n'a pas de version italique)
	var penchee := FontVariation.new()
	penchee.base_font = r.get_theme_font("normal_font")
	penchee.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	r.add_theme_font_override("italics_font", penchee)
	if pliable:
		var b := _bouton(boite, Langue.t("Afficher moins") if _fiche_depliee else Langue.t("Afficher plus"), func():
			_fiche_depliee = not _fiche_depliee
			_remplir(id))
		b.name = "BoutonDetails"


func _md_vers_bbcode(md: String) -> String:
	var res := []
	var gras := RegEx.create_from_string("\\*\\*(.+?)\\*\\*")
	# italique (*Homo erectus*, noms latins, titres d'œuvres) : sans lui les étoiles s'affichaient
	var italique := RegEx.create_from_string("\\*([^*\\s][^*]*?)\\*")
	for ligne in md.split("\n"):
		ligne = gras.sub(ligne, "[b]$1[/b]", true)
		ligne = italique.sub(ligne, "[i]$1[/i]", true)
		if ligne.begins_with("# "):
			res.append("[font_size=16]%s[/font_size]" % ligne.substr(2))
		elif ligne.begins_with("## "):
			res.append("[color=#%s][b]%s[/b][/color]" % [Donnees.palette_brute["couleurs"][_habillage().get("titre", "ciel_3")], ligne.substr(3)])
		else:
			res.append(ligne)
	return "\n".join(res)


## Réglages et options : des tuiles d'icônes (un mot dessous), puis les curseurs de volume
## déclarés dans data/reglages.json.
func _remplir_menu(boite: Control) -> void:
	var tete := HBoxContainer.new()
	tete.add_theme_constant_override("separation", 4)
	boite.add_child(tete)
	var ic := TextureRect.new()
	ic.texture = Donnees.texture("ui/icone_reglages.png")
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	tete.add_child(ic)
	var titre := Label.new()
	titre.text = Langue.t("Réglages")
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titre.add_theme_color_override("font_color", Donnees.couleur("sable_3"))
	tete.add_child(titre)
	boite.add_child(_motif("ui/sac_frise.png", Vector2(0, 6)))

	var grille := GridContainer.new()
	grille.columns = 4
	grille.add_theme_constant_override("h_separation", 4)
	grille.add_theme_constant_override("v_separation", 4)
	boite.add_child(grille)
	var v: int = partie.vitesse_actuelle() if partie else 1
	# chez l'hôte, le temps et la sauvegarde sont les siens
	if not Etat.invite:
		_tuile(grille, "ui/icone_vitesse.png", Langue.t("Vitesse ×%d") % v, func(): partie.changer_vitesse(); _maj_vitesse(); _remplir(null))
		_tuile(grille, "ui/reglages/sauver.png", Langue.t("Sauver"), func(): fermer_panneau(); partie.sauvegarder(true))
		_tuile(grille, "ui/reglages/charger.png", Langue.t("Charger"), func(): fermer_panneau(); partie.charger())
		_tuile(grille, "ui/reglages/nouvelle.png", Langue.t("Nouvelle"), func(): _ouvrir("nouvelle"))
		# l'autre partie, en survie ou en créatif : celle-ci attend, gardée
		var autre: Dictionary = Donnees.creatif["modes"].filter(func(m): return (m["id"] == "creatif") != Etat.creatif)[0]
		_tuile(grille, str(autre["icone"]), str(autre["nom"]), func(): fermer_panneau(); partie.changer_mode())
	if Etat.creatif:
		_tuile(grille, str(Donnees.creatif["icone_monde"]), Creatif.texte("monde"), func(): _ouvrir("monde_creatif"))
	if _ensemble() != null and _ensemble().possible():
		_tuile(grille, "ui/reglages/ensemble.png", Langue.t("Jouer ensemble"), func(): _ouvrir("ensemble"))
	_tuile(grille, "ui/reglages/commandes.png", Langue.t("Commandes"), func(): _ouvrir("commandes"))
	# à plusieurs, changer de langue rouvrirait la partie et couperait la liaison
	if not Etat.invite and (_ensemble() == null or _ensemble().etat != "hote"):
		_tuile(grille, "ui/reglages/langue.png", Langue.CHOIX[Langue.code], func(): _ouvrir("langue")).name = "Langue"
	if Etat.son_coupe:
		_tuile(grille, "ui/reglages/son_coupe.png", Langue.t("Son coupé"), func(): Etat.couper_son(false); _remplir(null))
	else:
		_tuile(grille, "ui/reglages/son.png", Langue.t("Couper le son"), func(): Etat.couper_son(true); _remplir(null))
	var maj := _tuile(grille, "ui/icone_mises_a_jour.png", Langue.t("Nouveautés"), func(): _ouvrir("maj"))
	if maj_non_lue():
		maj.add_child(_pastille(Vector2(32, 3), 3.0))
	# le guide du début de partie : l'éteindre, ou le rallumer (il reprend où il en était)
	var guide_on := Etat.option("guide")
	var tg: Button = null if Etat.creatif else _tuile(grille, "ui/guide/main.png", Langue.t("Guide") if guide_on else Langue.t("Sans guide"), func():
		Etat.regler_option("guide", not guide_on)
		# rallumé : il reprend là où il en était ; s'il avait tout dit, il repart du début
		if not guide_on and guide and Etat.guide.get("fini", false):
			guide.reprendre()
		_remplir(null))
	if tg:
		tg.modulate = Color.WHITE if guide_on else Color(1, 1, 1, 0.45)
	# envoyer où l'on en est, pour les essais du jeu (Suivi) : d'accord ou non, à tout moment
	if Suivi.possible() and not Etat.invite:
		var ts := _tuile(grille, "ui/reglages/stats.png", Suivi.texte("tuile_oui" if Suivi.d_accord() else "tuile_non"), func():
			Suivi.repondre(not Suivi.d_accord())
			_remplir(null))
		ts.tooltip_text = Suivi.texte("question") + "\n" + Suivi.texte("promesse")
		ts.modulate = Color.WHITE if Suivi.d_accord() else Color(1, 1, 1, 0.45)
	if _en_3d() and not _vue_haute():
		var yeux: bool = partie.vue3d.regard.veut_yeux()
		if not partie.vue3d.regard.obligatoire(): _tuile(grille, "ui/reglages/yeux.png", Langue.t("Vue de dehors") if yeux else Langue.t("Première personne"), func():
			fermer_panneau()
			partie.vue3d.regard.choisir_yeux(not yeux)).name = "Yeux"
		if Etat.creatif:
			_tuile(grille, "ui/reglages/camera.png", Langue.t("Retour au personnage") if partie.vue3d.regard.libre else Langue.t("Caméra libre"), func():
				fermer_panneau()
				_basculer_camera_libre()).name = "CameraLibre"
	_tuile(grille, "ui/reglages/fluidite.png", Langue.t("Fluidité"), func(): fermer_panneau(); _basculer_releve())
	if not OS.has_feature("web"):
		_tuile(grille, "ui/reglages/plein_ecran.png", Langue.t("Plein écran"), func(): _basculer_plein_ecran())
		_tuile(grille, "ui/reglages/quitter.png", Langue.t("Quitter"), func(): partie.sauvegarder(); get_tree().quit())

	var volumes: Array = Donnees.reglages.get("volumes", [])
	if not volumes.is_empty():
		boite.add_child(_motif("ui/sac_frise.png", Vector2(0, 4)))
	for vol in volumes:
		var rang := HBoxContainer.new()
		rang.add_theme_constant_override("separation", 6)
		boite.add_child(rang)
		var pic := TextureRect.new()
		pic.texture = Donnees.texture(str(vol.get("icone", "ui/icone_reglages.png")))
		pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		pic.tooltip_text = str(vol.get("nom", vol["id"]))
		rang.add_child(pic)
		var curseur := HSlider.new()
		curseur.min_value = 0.0
		curseur.max_value = 1.0
		curseur.step = 0.05
		curseur.value = Etat.volume(vol["id"])
		curseur.focus_mode = Control.FOCUS_NONE
		curseur.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		curseur.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		curseur.tooltip_text = pic.tooltip_text
		# lanière de cuir, remplie de sable jusqu'au galet qu'on fait glisser
		var rail := StyleBoxFlat.new()
		rail.bg_color = Donnees.couleur("terre_1")
		rail.border_color = Donnees.couleur("terre_3")
		rail.set_border_width_all(1)
		rail.set_corner_radius_all(2)
		rail.content_margin_top = 2
		rail.content_margin_bottom = 2
		var plein := rail.duplicate()
		plein.bg_color = Donnees.couleur("sable_2")
		curseur.add_theme_stylebox_override("slider", rail)
		curseur.add_theme_stylebox_override("grabber_area", plein)
		curseur.add_theme_stylebox_override("grabber_area_highlight", plein)
		var galet := Donnees.texture("ui/ressources/pierre.png")
		curseur.add_theme_icon_override("grabber", galet)
		curseur.add_theme_icon_override("grabber_highlight", galet)
		var id: String = vol["id"]
		curseur.value_changed.connect(func(x): Etat.regler_volume(id, x))
		rang.add_child(curseur)
	var g := _ligne(boite, Langue.t("Graine du monde : %d") % Etat.graine, "ciel_2", 180)
	g.add_theme_font_size_override("font_size", 8)
	g.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## Relevé de fluidité, posé sur l'écran pendant qu'on joue (Axel, 23/12 : la caméra saccade sur son PC) : de quoi
## photographier ce qui se passe vraiment sur sa machine. La même tuile des Réglages le retire.
var _releve: Label = null
var _releve_attente := 0.0


func _basculer_releve() -> void:
	if _releve != null:
		_releve.queue_free()
		_releve = null
		return
	_releve = Label.new()
	_releve.add_theme_stylebox_override("normal", _etiquette.get_theme_stylebox("panel"))
	_releve.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	_releve.add_theme_font_size_override("font_size", 8)
	_releve.add_theme_constant_override("line_spacing", -1)
	_releve.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_releve.z_index = 40
	_racine.add_child(_releve)
	_releve_attente = 0.0


func _suivre_releve(delta: float) -> void:
	if _releve == null:
		return
	_releve_attente -= delta / maxf(0.01, Engine.time_scale)
	if _releve_attente > 0.0:
		return
	_releve_attente = 1.0
	var r := Cadence.releve()
	var e: Vector2i = get_tree().root.size
	_releve.text = Langue.t("Images : %d par seconde (écran : %s)\nEn retard : %d %%, la plus longue %d ms\nCalcul : %.1f ms, au pire %.1f ms\nÉcran %d × %d, agrandi × %.2f\n%s") % [
		roundi(r[0]), str(roundi(r[1])) if r[1] > 0.0 and r[1] < 1000.0 else "?", roundi(r[2] * 100.0), roundi(r[3]), r[4], r[5], e.x, e.y,
		get_tree().root.get_final_transform().get_scale().x, RenderingServer.get_video_adapter_name().left(46)]
	_releve.reset_size()
	_releve.position = Vector2(6, (_taille_ecran().y - _releve.size.y) / 2.0).round()


## Jouer à plusieurs (data/ensemble.json, scripts/ensemble.gd) : inviter par un lien, voir qui est là.
func _remplir_ensemble(boite: Control) -> void:
	var e := _ensemble()
	if not e.change.is_connected(_sur_ensemble):
		e.change.connect(_sur_ensemble)
	_titre(boite, Langue.t("Jouer ensemble"))
	var grille := HBoxContainer.new()
	grille.alignment = BoxContainer.ALIGNMENT_CENTER
	grille.add_theme_constant_override("separation", 6)
	match e.etat:
		"seul", "echec":
			if e.etat == "echec":
				_centrer(_ligne(boite, e.message(e.raison), "ocre_rouge_3", 240))
				if e.a_recharger:
					_tuile(grille, "ui/creation/tourner.png", Langue.t("Recharger"), func(): e.recharger())
			_centrer(_ligne(boite, Langue.t("Invite tes amis dans ta tribu : ils ouvrent ton lien et te rejoignent."), "ciel_4", 240))
			_tuile(grille, "ui/reglages/inviter.png", Langue.t("Inviter"), func(): e.inviter())
			_tuile(grille, "ui/reglages/chercher.png", Langue.t("Chercher autour"), func(): e.chercher())
		"recherche", "voisins":
			if not e.voisins().is_empty():
				_centrer(_ligne(boite, Langue.t("Touche une tribu pour demander à la rejoindre."), "ciel_4", 240))
			else:
				_centrer(_ligne(boite, Langue.t("On cherche sur ton wifi…") if e.etat == "recherche" else e.message("personne"), "ciel_4", 240))
			for v in e.voisins():
				var src: String = v["src"]
				_tuile(grille, "ui/reglages/ensemble.png", str(v["nom"]), func(): e.demander(src))
			if e.etat == "voisins":
				_tuile(grille, "ui/reglages/chercher.png", Langue.t("Chercher"), func(): e.chercher())
			_tuile(grille, "ui/reglages/quitter.png", Langue.t("Annuler"), func(): e.annuler_recherche())
		"demande":
			_centrer(_ligne(boite, Langue.t("L'hôte doit t'accepter…"), "ciel_4", 240))
			_tuile(grille, "ui/reglages/quitter.png", Langue.t("Annuler"), func(): e.annuler_recherche())
		"ouverture":
			_centrer(_ligne(boite, e.message(e.raison if e.raison != "" else "reouverture" if e.rouverte else "ouverture"), "ciel_4", 240))
			_tuile(grille, "ui/reglages/quitter.png", Langue.t("Annuler"), func(): e.arreter())
		"connexion":
			_centrer(_ligne(boite, e.ou_en_est_on(), "ciel_4" if e.raison == "" else "sable_3", 240))
			_tuile(grille, "ui/reglages/quitter.png", Langue.t("Revenir chez moi"), func(): e.arreter())
		"hote":
			for d in e.demandes:
				var dem: Dictionary = d
				_centrer(_ligne(boite, e.message("demande") % str(d["nom"]), "vegetation_4", 240))
				var choix := HBoxContainer.new()
				choix.alignment = BoxContainer.ALIGNMENT_CENTER
				choix.add_theme_constant_override("separation", 6)
				boite.add_child(choix)
				_bouton(choix, Langue.t("Accepter"), func(): e.repondre(dem, true))
				_bouton(choix, Langue.t("Refuser"), func(): e.repondre(dem, false))
			if e.a_recharger:
				_centrer(_ligne(boite, e.message("a_recharger"), "ocre_rouge_3", 240))
				_tuile(grille, "ui/creation/tourner.png", Langue.t("Recharger"), func(): e.recharger())
			_centrer(_ligne(boite, e.message("inviter"), "ciel_4", 240))
			var l := _centrer(_ligne(boite, e.lien(), "vegetation_4", 240))
			l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
			_tuile(grille, "ui/reglages/copier.png", Langue.t("Copier"), func(): e.copier())
			if e.peut_partager():
				_tuile(grille, "ui/reglages/inviter.png", Langue.t("Envoyer"), func(): e.partager())
			_tuile(grille, "ui/reglages/quitter.png", Langue.t("Fermer"), func(): e.arreter())
		"invite":
			_tuile(grille, "ui/reglages/quitter.png", Langue.t("Quitter"), func(): fermer_panneau(); e.arreter())
	_rang_joueurs(boite, e)
	boite.add_child(grille)


func _centrer(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Les joueurs présents : la plume de leur couleur et le nom de leur personnage.
func _rang_joueurs(boite: Control, e: Node) -> void:
	if e.joueurs.is_empty():
		return
	var rang := HBoxContainer.new()
	rang.alignment = BoxContainer.ALIGNMENT_CENTER
	rang.add_theme_constant_override("separation", 5)
	boite.add_child(rang)
	var couleurs: Array = Donnees.ensemble.get("couleurs", ["sable_3"])
	for j in e.joueurs:
		var pic := TextureRect.new()
		pic.texture = Donnees.texture("ui/reglages/plume.png")
		pic.modulate = Donnees.couleur(str(couleurs[int(j["rang"]) % couleurs.size()]))
		pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		rang.add_child(pic)
		_ligne(rang, str(Etat.membre(int(j["id"])).get("nom", "")), "ciel_4", 0).autowrap_mode = TextServer.AUTOWRAP_OFF


func _sur_ensemble() -> void:
	if _panneau != null and _panneau_nom == "ensemble":
		_remplir(null)


## Tuile du panneau des réglages : grosse icône dans une case cousue, un mot dessous.
func _tuile(parent: Control, icone: String, mot: String, action: Callable) -> Button:
	var b := Button.new()
	b.icon = Donnees.texture(icone)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = true                       # à sa taille d'origine (12 unités), l'image se perdait dans la case
	b.add_theme_constant_override("icon_max_width", 24)
	b.text = mot
	b.tooltip_text = mot
	b.add_theme_font_size_override("font_size", 8)
	b.custom_minimum_size = Vector2(44, 42)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## Nouvelle partie : le guide (la Main des Anciens) reprend au premier pas, s'il n'est pas éteint
## dans les Réglages. Il remplace les pages du premier lancement (17/12) : il explique petit à petit,
## au moment où le joueur en a besoin (demande d'Axel, 20/12).
## Mode créatif : le sac et la tente battent doucement tant que le catalogue n'a jamais été ouvert.
var _signe := false
func _faire_signe() -> void:
	var oui: bool = Etat.creatif and not Etat.monde_creatif.get("vu", false) and _panneau == null
	if not oui and not _signe:
		return
	_signe = oui
	var k := 0.5 - 0.5 * cos(Time.get_ticks_msec() / 1000.0 * 4.0) if oui else 0.0
	for b in [_bouton_sac, _bouton_camp]:
		b.pivot_offset = b.size / 2
		b.scale = Vector2.ONE * (1.0 + 0.2 * k)
		b.self_modulate = Color.WHITE.lerp(Color(1.6, 1.45, 1.05), k)


func demarrer_guide() -> void:
	if guide and not Etat.creatif:
		guide.partie = partie
		guide.demarrer()


## Carnet d'astuces : une rubrique par onglet ; une astuce n'apparaît qu'une fois découverte
## en essayant (data/astuces.json). Les nouvelles sont marquées jusqu'à leur lecture.
func _remplir_aide(boite: Control) -> void:
	_titre(boite, Langue.t("Aide et astuces"))
	var rubriques: Array = Donnees.astuces.get("rubriques", [])
	var toutes: Array = Donnees.astuces.get("astuces", [])
	if _rubrique == "" and not rubriques.is_empty():
		_rubrique = rubriques[0]["id"]
		# ouvre la rubrique de la dernière nouveauté
		for a in toutes:
			if _nouvelles.has(a["id"]):
				_rubrique = a["rubrique"]
		if _pistes_neuves() > 0:
			_rubrique = "pistes"
	var onglets := HFlowContainer.new()     # les onglets passent à la ligne sur un écran étroit
	onglets.add_theme_constant_override("h_separation", 2)
	onglets.add_theme_constant_override("v_separation", 2)
	onglets.custom_minimum_size = Vector2(320, 0)
	boite.add_child(onglets)
	for r in rubriques:
		var b := Button.new()
		var n_nouv := 0
		for a in toutes:
			if a["rubrique"] == r["id"] and _nouvelles.has(a["id"]):
				n_nouv += 1
		if r.get("pistes", false):
			n_nouv += _pistes_neuves()
		b.text = r["nom"] + (" •" if n_nouv > 0 else "")
		b.toggle_mode = true
		b.button_pressed = r["id"] == _rubrique
		b.custom_minimum_size = Vector2(0, 16)
		b.add_theme_font_size_override("font_size", 9)
		b.focus_mode = Control.FOCUS_NONE
		var id: String = r["id"]
		b.pressed.connect(func(): _rubrique = id; _remplir(null))
		onglets.add_child(b)
	var liste := VBoxContainer.new()
	liste.add_theme_constant_override("separation", 2)
	var defile := Defile.new()
	# la liste s'adapte à la hauteur de l'écran : le bouton Fermer reste toujours visible
	defile.custom_minimum_size = Vector2(320, clampf(_taille_ecran().y - 150.0, 70.0, 150.0))
	defile.add_child(liste)
	boite.add_child(defile)
	var cachees := 0
	for r in rubriques:
		if r["id"] == _rubrique and r.get("pistes", false):
			_remplir_pistes(liste)
	for a in toutes:
		if a["rubrique"] != _rubrique:
			continue
		if not Etat.astuces_vues.has(a["id"]):
			cachees += 1
			continue
		var t := _ligne(liste, a["titre"] + (Langue.t("  (nouveau)") if _nouvelles.has(a["id"]) else ""), "vegetation_4" if _nouvelles.has(a["id"]) else "sable_3", 310)
		t.add_theme_font_size_override("font_size", 10)
		_ligne(liste, a["texte"], "ciel_4", 310)
		_nouvelles.erase(a["id"])
	if cachees > 0:
		_ligne(liste, Langue.n(cachees, "Encore %d astuce à découvrir en essayant.", "Encore %d astuces à découvrir en essayant."), "ciel_2", 310)
	_non_lus = _nouvelles.size()
	_maj_bulle()


## ------------------------------------------------------------------ pistes
## Quoi chercher et où (demande d'Axel, 20/12 : « tout est trop compliqué à trouver ») : chaque
## savoir entrevu, commencé ou maîtrisé range une piste dans la bulle d'aide (rubrique « À chercher »)
## et montre au-dessus du personnage ce qu'il faut aller chercher.
var _ordre_pistes: Array = []      # savoirs dont la piste a changé, le plus récent d'abord


func _sur_piste(id: String) -> void:
	_ordre_pistes.erase(id)
	_ordre_pistes.push_front(id)
	_nouvelles["piste:" + id] = true
	_non_lus = _nouvelles.size()
	_rubrique = "pistes"
	if _panneau_nom == "aide":
		_rafraichir_aide()
	else:
		_maj_bulle()
		var tw := _bulle.create_tween()
		tw.tween_property(_bulle, "position:y", _bulle.position.y - 3, 0.12)
		tw.tween_property(_bulle, "position:y", _bulle.position.y, 0.12)
	# l'objet de la première chose à chercher s'élève au-dessus du personnage
	var p := Pistes.pour_savoir(id)
	if partie and partie.humain and not p.is_empty():
		var chemin := _icone_piste(p[0])
		if chemin != "":
			icone_au_dessus(partie.humain, chemin)


## Nombre de pistes pas encore lues.
func _pistes_neuves() -> int:
	var n := 0
	for k in _nouvelles:
		if str(k).begins_with("piste:"):
			n += 1
	return n


## Icône (chemin) de ce qu'une entrée de piste fait chercher : la ressource, sinon le produit.
func _icone_piste(e: Dictionary) -> String:
	if str(e.get("ressource_a_trouver", "")) != "":
		return Donnees.icone_ressource(e["ressource_a_trouver"])
	if e.has("ressource"):
		return Donnees.icone_ressource(e["ressource"])
	if e.has("recette"):
		var pr: Dictionary = e["recette"].get("produit", {})
		return Donnees.icone_ressource(pr.keys()[0]) if not pr.is_empty() else ""
	return ""


## Savoirs à montrer dans « À chercher » : ceux qui viennent de bouger, puis tous les entrevus et
## en apprentissage (les maîtrisés seulement s'ils viennent de l'être, pour leurs recettes).
func _savoirs_a_chercher() -> Array:
	var res := []
	for id in _ordre_pistes:
		if Technologies.etats.has(id) and Technologies.etat(id) != Technologies.CACHEE:
			res.append(id)
	for t in Donnees.technologies:
		var id: String = t["id"]
		var e := Technologies.etat(id)
		if not (id in res) and (e == Technologies.ECLAIREE or e == Technologies.EN_APPRENTISSAGE):
			res.append(id)
	return res


## Rubrique « À chercher » de la bulle d'aide.
func _remplir_pistes(liste: Control) -> void:
	var montres := 0
	for id in _savoirs_a_chercher():
		var entrees := Pistes.pour_savoir(id)
		if entrees.is_empty() or montres >= 6:
			continue
		montres += 1
		var t: Dictionary = Donnees.technologies_par_id[id]
		var neuf := _nouvelles.has("piste:" + id)
		var etats := {"eclairee": Langue.t("à trouver"), "en_apprentissage": Langue.t("à trouver"), "maitrisee": Langue.t("maîtrisé, tu peux faire")}
		var tete := _ligne(liste, "%s · %s%s" % [t["nom"], etats.get(Technologies.etat(id), ""), Langue.t("  (nouveau)") if neuf else ""],
			"vegetation_4" if neuf else "sable_3", 310)
		tete.add_theme_font_size_override("font_size", 10)
		# un savoir entrevu ouvre sa fiche au toucher (bouton Rechercher)
		# (au clic seulement : la molette et le doigt qui glisse font défiler la liste)
		tete.mouse_filter = Control.MOUSE_FILTER_PASS
		tete.gui_input.connect(func(ev):
			if not (ev is InputEventMouseButton) or ev.button_index != MOUSE_BUTTON_LEFT:
				return
			if ev.pressed:
				tete.set_meta("appui", ev.global_position)
			elif tete.has_meta("appui") and (ev.global_position as Vector2).distance_to(tete.get_meta("appui")) < 6.0:
				_ouvrir("savoir", id))
		_entrees_pistes(liste, entrees)
		if Technologies.etat(id) == Technologies.ECLAIREE and Technologies.peut_apprendre(id)["ok"]:
			_ligne(liste, Langue.t("Trouvé : touche le nom pour l'apprendre."), "vegetation_4", 310)
		_nouvelles.erase("piste:" + id)
	if montres == 0:
		_ligne(liste, Langue.t("Rien à chercher pour l'instant : explore, ramasse, essaie. Les idées viennent en faisant."), "ciel_2", 310)


## Lignes de pistes : une par ressource, objectif ou recette.
func _entrees_pistes(parent: Control, entrees: Array) -> void:
	for e in entrees:
		if e.has("ressource"):
			_rangee_piste(parent, e["ressource"], int(e["quantite"]))
		elif e.has("objectif"):
			_rangee_objectif(parent, e["objectif"], e.get("source", {}), int(e.get("fait", 0)))
		elif e.has("recette"):
			_rangee_recette(parent, e["recette"])


## Une ressource à trouver : son icône, ce qu'on en a sur ce qu'il faut, puis ce qui la donne
## (image de l'objet de la carte et lieux, ou l'atelier).
func _rangee_piste(parent: Control, res: String, quantite: int, profondeur := 0) -> void:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 3)
	r.custom_minimum_size = Vector2(310, 0)
	parent.add_child(r)
	if profondeur > 0:
		var retrait := Control.new()
		retrait.custom_minimum_size = Vector2(10 * profondeur, 0)
		r.add_child(retrait)
	var a := Etat.disponible(res)
	var ic := _icone_mini(Donnees.icone_ressource(res), Donnees.nom_ressource(res))
	if ic:
		au_toucher(ic, ouvrir_ressource.bind(res))
		r.add_child(ic)
	var n := Label.new()
	n.text = "%d/%d" % [mini(a, quantite), quantite] if quantite > 0 else Donnees.nom_ressource(res)
	n.add_theme_font_size_override("font_size", 9)
	n.add_theme_color_override("font_color", _encre("vegetation_4" if a >= quantite and quantite > 0 else "ciel_4"))
	n.tooltip_text = Donnees.nom_ressource(res)
	r.add_child(n)
	if a >= quantite and quantite > 0:
		return
	var ss := Pistes.sources(res)
	if ss.is_empty():
		# une famille (« baies ») : les sources de ses membres
		for id in Donnees.ressources:
			if Donnees.famille(id) == res:
				ss = ss + Pistes.sources(id)
	var montrees := 0
	for s in ss:
		if montrees >= int(Donnees.pistes.get("max_sources", 2)):
			break
		montrees += 1
		_source_piste(r, s)
	# rien dans la nature (cuir, cuivre…) : on remonte d'un cran, vers ce qui manque pour le faire
	if profondeur == 0 and not ss.is_empty() and (ss[0].has("recette") or ss[0].get("action", "") == "transformer"):
		var cout: Dictionary = ss[0]["recette"].get("cout", {}) if ss[0].has("recette") else ss[0].get("entree", {})
		for id in cout:
			if id != res and Etat.disponible(id) < int(cout[id]):
				_rangee_piste(parent, id, int(cout[id]), profondeur + 1)


## Une source : image de l'objet (ou de l'atelier) et une phrase courte, d'un seul tenant (la
## ligne passe à la suivante entre deux sources, jamais au milieu d'une).
func _source_piste(parent: Control, s: Dictionary) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 3)
	parent.add_child(r)
	var fleche := Label.new()
	fleche.text = "‹"
	fleche.add_theme_color_override("font_color", _encre("ciel_2"))
	r.add_child(fleche)
	var lieu := Donnees.lieu_de_fabrication(s["recette"]) if s.has("recette") else ""
	var t: Texture2D = _icone_objet(lieu if lieu != "" else str(s["objet"]), 14) if lieu != "" or not s.has("recette") else Donnees.texture("ui/icone_fabriquer.png")
	if t:
		var tr := TextureRect.new()
		tr.texture = t
		tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		tr.custom_minimum_size = Vector2(14, 14)
		tr.tooltip_text = str(s.get("nom", ""))
		r.add_child(tr)
	if s.has("recette"):
		_mini_cout(r, s["recette"].get("cout", {}))
		return
	var l := Label.new()
	l.text = Pistes.phrase(s)
	l.add_theme_font_size_override("font_size", 9)
	l.add_theme_color_override("font_color", _encre("ciel_3"))
	r.add_child(l)
	if s.has("entree"):
		_mini_cout(r, s["entree"])


## Ingrédients en petites icônes (sans nombre), pour une recette ou un atelier du camp.
func _mini_cout(r: Control, cout: Dictionary) -> void:
	for id in cout:
		var ic := _icone_mini(Donnees.icone_ressource(id), Donnees.nom_ressource(id))
		if ic:
			au_toucher(ic, ouvrir_ressource.bind(id))
			r.add_child(ic)


func _icone_mini(chemin: String, infobulle: String) -> TextureRect:
	if chemin == "":
		return null
	var ic := TextureRect.new()
	ic.texture = Donnees.texture(chemin)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.custom_minimum_size = Vector2(10, 12)
	ic.tooltip_text = infobulle
	ic.mouse_filter = Control.MOUSE_FILTER_PASS
	return ic


## Un objectif d'apprentissage : ce qu'il faut faire (avancement) et où / avec quoi.
func _rangee_objectif(parent: Control, o: Dictionary, s: Dictionary, fait := 0) -> void:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 3)
	r.custom_minimum_size = Vector2(310, 0)
	parent.add_child(r)
	var l := Label.new()
	l.text = "· %s (%d/%d)" % [o.get("libelle", ""), fait, int(o.get("quantite", 1))]
	l.add_theme_font_size_override("font_size", 9)
	l.add_theme_color_override("font_color", _encre("ciel_4"))
	r.add_child(l)
	if s.is_empty():
		return
	_source_piste(r, s)
	# une recette : les ingrédients qui manquent, chacun avec sa piste
	if s.has("recette"):
		for id in s["recette"].get("cout", {}):
			var q := int(s["recette"]["cout"][id])
			if Etat.disponible(id) < q:
				_rangee_piste(parent, id, q)


## Une recette qu'un savoir maîtrisé ouvre : son produit, puis la piste des ingrédients qui manquent.
func _rangee_recette(parent: Control, rec: Dictionary) -> void:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 3)
	r.custom_minimum_size = Vector2(310, 0)
	parent.add_child(r)
	var t := _icone_produit(rec)
	if t:
		var tr := TextureRect.new()
		tr.texture = t
		tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		tr.custom_minimum_size = Vector2(12, 12)
		r.add_child(tr)
	var l := Label.new()
	l.text = str(rec.get("nom", ""))
	l.add_theme_font_size_override("font_size", 9)
	l.add_theme_color_override("font_color", _encre("ciel_4"))
	r.add_child(l)
	_mini_cout(r, rec.get("cout", {}))
	for id in rec.get("cout", {}):
		var q := int(rec["cout"][id])
		if Etat.disponible(id) < q:
			_rangee_piste(parent, id, q)


## ------------------------------------------------------------------ mises à jour
## Dernière mise à jour publiée (la première de data/mises_a_jour.json).
func _derniere_maj() -> String:
	return str(Donnees.mises_a_jour[0].get("id", "")) if not Donnees.mises_a_jour.is_empty() else ""


func _maj_lue() -> String:
	var f := FileAccess.open(FICHIER_MAJ_VUE, FileAccess.READ)
	return f.get_as_text().strip_edges() if f else ""


func maj_non_lue() -> bool:
	return _derniere_maj() != "" and _derniere_maj() != _maj_lue()


func _maj_onglet_maj() -> void:
	if _onglet_maj == null:
		return
	_onglet_maj_point.visible = maj_non_lue()


## Notes des mises à jour, la plus récente en haut : une icône et une phrase courte par note.
func _remplir_mises_a_jour(boite: Control) -> void:
	var lue := _maj_lue()
	var tete := HBoxContainer.new()
	tete.add_theme_constant_override("separation", 4)
	boite.add_child(tete)
	var ic := TextureRect.new()
	ic.texture = Donnees.texture("ui/icone_mises_a_jour.png")
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	tete.add_child(ic)
	var titre := Label.new()
	titre.text = Langue.t("Mises à jour")
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titre.add_theme_color_override("font_color", Donnees.couleur("sable_3"))
	tete.add_child(titre)
	boite.add_child(_motif("ui/sac_frise.png", Vector2(0, 6)))
	var liste := VBoxContainer.new()
	liste.add_theme_constant_override("separation", 3)
	var defile := Defile.new()
	defile.custom_minimum_size = Vector2(300, 160)
	defile.add_child(liste)
	boite.add_child(defile)
	var neuve := lue != ""      # tout ce qui précède la dernière note lue est nouveau
	for m in Donnees.mises_a_jour:
		if str(m.get("id", "")) == lue:
			neuve = false
		var date := _ligne(liste, str(m.get("date", "")), "vegetation_4" if neuve else "sable_2", 290)
		date.add_theme_font_size_override("font_size", 9)
		for n in m.get("notes", []):
			var rang := HBoxContainer.new()
			rang.add_theme_constant_override("separation", 4)
			liste.add_child(rang)
			var pic := TextureRect.new()
			pic.texture = Donnees.texture(str(n.get("icone", "ui/icone_mises_a_jour.png")))
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.custom_minimum_size = Vector2(12, 12)
			pic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			rang.add_child(pic)
			var t := _ligne(rang, str(n.get("texte", "")), "ciel_4", 270)
			t.add_theme_font_size_override("font_size", 9)
		liste.add_child(_motif("ui/sac_frise.png", Vector2(0, 4)))
	# ouvert une fois : la dernière mise à jour est lue, la pastille s'éteint
	var f := FileAccess.open(FICHIER_MAJ_VUE, FileAccess.WRITE)
	if f:
		f.store_string(_derniere_maj())
		f.close()
	_maj_onglet_maj()


## Choisir sa langue (Axel, 28/12) : chacune écrite dans sa langue. La partie est gardée, puis se rouvre.
func _remplir_langue(boite: Control) -> void:
	_titre(boite, Langue.t("Langue"))
	var liste := VBoxContainer.new()
	liste.add_theme_constant_override("separation", 4)
	liste.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	boite.add_child(liste)
	for l in Langue.CHOIX:
		var b := _bouton(liste, Langue.CHOIX[l], func(): partie.changer_langue(l))
		b.name = l
		b.custom_minimum_size = Vector2(130, au_doigt(18))
		if l == Langue.code:
			b.icon = Donnees.texture("ui/icone_confirmer.png")
	_bouton(boite, Langue.t("Retour"), func(): _ouvrir("menu"))


var _capture := ""


## Écran Commandes : chaque action avec sa touche ; toucher la touche puis presser la nouvelle.
func _remplir_commandes(boite: Control) -> void:
	_titre(boite, Langue.t("Commandes"))
	# Retour en haut : visible même quand la liste défile sur un petit écran
	var haut := HBoxContainer.new()
	haut.alignment = BoxContainer.ALIGNMENT_END
	boite.add_child(haut)
	_bouton(haut, Langue.t("Retour"), func(): _capture = ""; _ouvrir("menu"))
	var yeux: bool = _en_3d() and partie.vue3d.regard.obligatoire()
	if yeux:
		_ligne(boite, Langue.t("Marcher : Z, Q, S, D (ou les flèches) ; la souris tourne la tête. E : se servir de ce que montre le point du milieu. Clic gauche : y porter l'outil qu'on tient. Sur téléphone : la manette, un doigt qui glisse, la main et le bouton de l'outil."), "ciel_2", 300)
	else:
		_ligne(boite, Langue.t("Marcher : Z, Q, S, D (ou les flèches) ; sur téléphone, la manette en bas à gauche. Toucher un objet tout proche, ou la main : agir."), "ciel_2", 300)
	var grille := GridContainer.new()
	grille.columns = 4
	grille.add_theme_constant_override("h_separation", 4)
	grille.add_theme_constant_override("v_separation", 1)
	boite.add_child(grille)
	for action in Donnees.controles:
		if yeux and action in ["yeux", "camera_libre"]:
			continue                     # en survie, on ne voit que par ses yeux
		var l := Label.new()
		l.text = Donnees.noms_commandes.get(action + "_3d" if Donnees.lisse else action, Donnees.noms_commandes.get(action, action))
		l.custom_minimum_size = Vector2(96, 0)
		l.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
		grille.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(56, 15)
		b.focus_mode = Control.FOCUS_NONE
		b.text = "…" if _capture == action else Donnees.touche_de(action)
		var a: String = action
		b.pressed.connect(func(): _capture = a; _remplir(null))
		grille.add_child(b)
	if _capture != "":
		_ligne(boite, Langue.t("Appuie sur la nouvelle touche (Échap pour annuler)."), "vegetation_4", 300)
	_bouton(boite, Langue.t("Touches par défaut"), func(): Donnees.reinitialiser_controles(); _maj_infobulles(); _remplir(null))
	_bouton(boite, Langue.t("Retour"), func(): _capture = ""; _ouvrir("menu"))


func _basculer_plein_ecran() -> void:
	var plein := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if plein else DisplayServer.WINDOW_MODE_FULLSCREEN)


## Un membre vient de mourir (critique du 22/12 : le joueur s'était retrouvé dans la peau d'un autre
## sans comprendre). Celui qu'on jouait : une fenêtre dit qui, de quoi, et qui on joue maintenant. Un
## autre : une phrase au-dessus du personnage. Le dernier : c'est la fenêtre de défaite.
func annoncer_deces(joue: bool) -> void:
	var d := Etat.dernier_deces
	if d.is_empty() or Etat.membres.is_empty() or partie.humain == null:
		return
	if joue and (_panneau == null or _panneau_nom == "deuil"):
		_ouvrir("deuil", d)
	else:
		# la mort passe devant : « meurt de faim » n'a plus lieu d'être pour lui, le reste attend
		var id := int(d.get("id", 0))
		_alertes = _alertes.filter(func(x): return x[0] != id)
		if not _alerte.is_empty() and _alerte[0] == id:
			_alerte = []
		_couper_alerte()
		_alertes.push_front([0, Langue.t("%s %s.") % [d["nom"], d["fin"]]])
		_phrase.hide()
		_suivre_alertes()


func _remplir_deuil(boite: Control, d) -> void:
	var m := Etat.membre(partie.humain.membre_id)
	_titre(boite, Langue.t("%s %s") % [d["nom"], d["fin"]])
	var h: Node2D = partie.humain
	if h.sprite and h.sprite.sprite_frames:
		var visage := TextureRect.new()
		visage.texture = Donnees.a_montrer(h.sprite.sprite_frames.get_frame_texture("idle" if h.sprite.sprite_frames.has_animation("idle") else h.sprite.animation, 0))
		visage.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boite.add_child(visage)
	_centrer(_ligne(boite, Langue.t("Tu joues maintenant %s, %s.") % [m.get("nom", ""), Etat.age_en_clair(m)], "ciel_4", 240))
	var n := Etat.membres.size()
	_centrer(_ligne(boite, (Langue.t("C'est la dernière des tiens.") if Apparence.est_femme(m) else Langue.t("C'est le dernier des tiens.")) if n == 1 else Langue.t("Il reste %d des tiens.") % n, "ciel_3", 240))
	_bouton(boite, Langue.t("Continuer avec %s") % m.get("nom", ""), fermer_panneau)


## « Nouvelle », dans les Réglages, est juste à côté de « Charger » : un doigt qui dérape ne doit pas
## coûter la partie en cours (critique du 23/12). Renoncer ramène aux Réglages.
func _remplir_nouvelle(boite: Control) -> void:
	_titre(boite, Langue.t("Nouvelle partie ?"))
	_centrer(_ligne(boite, Creatif.texte("nouvelle" if Etat.creatif else "nouvelle_survie"), "ciel_4", 200))
	var choix := HBoxContainer.new()
	choix.alignment = BoxContainer.ALIGNMENT_CENTER
	choix.add_theme_constant_override("separation", 12)
	boite.add_child(choix)
	_tuile(choix, "ui/icone_camp.png", Langue.t("Garder ma partie"), func(): _ouvrir("menu")).name = "Garder"
	_tuile(choix, "ui/reglages/nouvelle.png", Langue.t("Recommencer"), func(): fermer_panneau(); partie.nouvelle_tentative(false)).name = "Recommencer"
	for b in choix.get_children():
		b.custom_minimum_size.x = 84


## fin : « est mort de soif », « a été tué par un ours »… (Etat._mourir)
func afficher_defaite(fin: String) -> void:
	_ouvrir("defaite", fin)


func _remplir_defaite(boite: Control, fin) -> void:
	# seul depuis le début : il n'y a jamais eu de tribu à éteindre (critique du 23/12)
	var mots: Dictionary = Donnees.population["defaite"]
	var suffixe := "_seul" if Etat.toujours_seul() else ""
	_titre(boite, mots["titre" + suffixe])
	var maitrisees := 0
	for t in Donnees.technologies:
		if Technologies.etat(t["id"]) == "maitrisee":
			maitrisees += 1
	_ligne(boite, str(mots["texte" + suffixe]).format({"nom": Etat.dernier_deces.get("nom", ""), "fin": fin}), "ciel_3", 220)
	_ligne(boite, Langue.t("Survie : %d min %02d s · Savoirs maîtrisés : %d") % [int(Etat.temps_jeu) / 60, int(Etat.temps_jeu) % 60, maitrisees], "ciel_4", 220)
	_bouton(boite, Langue.t("Nouvelle tentative"), func(): fermer_panneau(); partie.nouvelle_tentative(false))
	_bouton(boite, Langue.t("Rejouer le même monde"), func(): fermer_panneau(); partie.nouvelle_tentative(true))
