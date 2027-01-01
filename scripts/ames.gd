class_name Ames
extends Node
## Les gens vivent (Axel, 01/01/2027 : « fais en sorte qu'ils interagissent entre eux, qu'ils discutent ») : autour
## de ce qu'on regarde, chacun a une tête à lui (scripts/ame.gd) et l'envie d'aller vers les autres. Ici on les
## réunit : causeries à deux ou plus, saluts en passant, marchandage, veillée au feu, jeux d'enfants, joie et peine.
## Un corps appelle tenir(self, delta) avant de vivre sa vie : vrai, il est pris par une scène. Ce qu'ils font se lit
## dans la méta « vivant » (scripts/vue3d/expression_3d.gd), ce qu'ils disent dans « bulles » (scripts/bulles.gd).
## Réglages : data/ames.json ; répliques : data/paroles.json. Rien ne passe par un réseau.

const Passant := preload("res://scripts/passant.gd")

class Fiche:
	var n: Node2D
	var ame: Ame
	var scene: Scene = null
	var place := Vector2.ZERO
	var arrive := false
	var fixe := false                # il ne quitte pas sa place (marchand à son étal)
	var attente := 0.0
	var bloque := 0.0
	var visite := 0.0                # de la tribu, venu dans la pièce du joueur : secondes qui lui restent
	var but := Vector2.INF
	var repos := 0.0
	var bulle: Dictionary = {}       # {"texte", "icone", "de", "a"}

class Scene:
	var sorte := ""                  # « causerie », « veillee », « jeu », « salut », « seul », « joueur »
	var gens: Array = []
	var centre := Vector2.ZERO
	var t := 0.0
	var fin := INF
	var parle := false
	var file: Array = []             # répliques à venir : {"f", "texte", "icone", "mimique", "fait"}
	var reste := 0                   # sujets encore à aborder
	var tour := 0
	var deja: Array = []
	var jusqu := 0.0                 # fin de la réplique en cours
	var fache := false

var partie: Node = null
var carte: Node = null
var ames: Dictionary = {}            # {clé: Ame}
var _entendus: Dictionary = {}      # {sujet: quand on l'a lancé pour la dernière fois}
var corps: Dictionary = {}           # {instance: Fiche}
var scenes: Array = []
var occupants: Occupants = null
var arretees := false                # par un test : plus personne ne prend d'initiative
var _rng := RandomNumberGenerator.new()
var _gardees: Dictionary = {}        # têtes de la sauvegarde, rendues quand leur corps revient
var _redites: Array = []
var _ctx: Dictionary = {}
var _pas := 0.0
var _releve := 0.0
var _lent := 0.0
var _jour := -1.0


static func conf() -> Dictionary:
	return Donnees.ames


static func reglage(id: String) -> float:
	return float(conf()["reglages"][id])


func configurer(p: Node, c: Node) -> void:
	partie = p
	carte = c
	_rng.seed = hash([Etat.graine, "ames"])
	occupants = Occupants.new(self)
	Etat.evenement.connect(_sur_evenement)
	Etat.membre_arrive.connect(_sur_arrivee)
	Technologies.technologie_maitrisee.connect(_sur_savoir)


func _process(delta: float) -> void:
	if partie == null or partie.humain == null or partie.get("_passe") == true:
		return
	_releve -= delta
	if _releve <= 0.0:
		_releve = 1.0
		_relever()
		occupants.suivre()
	_lent -= delta
	if _lent <= 0.0:
		_lent = 5.0
		_vivre(5.0)
	for s in scenes.duplicate():
		_mener(s, delta)
	for f in corps.values():
		f.attente -= delta
		if not f.bulle.is_empty() and Etat.temps_jeu > float(f.bulle["a"]):
			f.bulle = {}
	if arretees:
		return
	_pas -= delta
	if _pas <= 0.0:
		_pas = reglage("pas_s")
		_proposer()


# ------------------------------------------------------------------ qui est là
func point_vu() -> Vector2:
	return carte.regard if partie.vue_haute else partie.humain.position


## Chaque seconde : les gens proches de ce qu'on regarde, et rien qu'eux.
func _relever() -> void:
	var p := point_vu()
	var r := reglage("autour_u")
	var la: Array = []           # [nœud, clé, genre, femme, enfant, nom, fixe]
	for id in partie.humains:
		var h: Node2D = partie.humains[id]
		if is_instance_valid(h) and h.position.distance_to(p) < r:
			var m := Etat.membre(int(id))
			if not m.is_empty():
				la.append([h, "m%d" % int(id), "membre", Apparence.est_femme(m), not Etat.est_adulte(m), str(m["nom"]), false])
	for o in occupants.gens:
		if is_instance_valid(o):
			la.append([o, o.cle, o.genre, o.femme, o.enfant, "", o.fixe or o.tient()])
	if carte.cite != null:
		var k := 0
		for q in carte.cite.passants():
			if is_instance_valid(q) and q.position.distance_to(p) < r:
				var fem := "femme" in str(q._decl.get("feuille", ""))
				la.append([q, "p%d%s" % [k, "e" if q.enfant else ("f" if fem else "h")], "passant", fem, q.enfant, "", false])
			k += 1
	if carte.au_grand_air(p):
		for o in carte.autour(p, r):
			var g := genre_d_objet(o)
			if g != "":
				var i := str(o.def["id"])
				la.append([o, "v" + (o.cle if o.cle != "" else str(o.get_instance_id())), g, "femme" in i, "enfant" in i, "", not o.def.has("comportement")])
	la.sort_custom(func(a, b): return a[0].position.distance_squared_to(p) < b[0].position.distance_squared_to(p))
	la = la.slice(0, int(reglage("corps_max")))
	var vus := {}
	for x in la:
		var id: int = x[0].get_instance_id()
		vus[id] = true
		var f: Fiche = corps.get(id)
		if f == null or f.ame.cle != x[1]:
			if f != null:
				_quitter(f)
			f = Fiche.new()
			f.n = x[0]
			f.ame = _ame(x[1], x[2], x[3], x[4], x[5])
			f.fixe = x[6]
			f.attente = _rng.randf_range(0.5, 9.0)
			corps[id] = f
		f.ame.enfant = x[4]
		f.fixe = x[6]
	for id in corps.keys():
		if not vus.has(id):
			_quitter(corps[id])
			corps.erase(id)
	_ctx = {}


## Ce qu'est cet objet de la carte pour les autres gens : « voisin », « marchand », ou « » (ce n'est personne).
static func genre_d_objet(o: Node) -> String:
	if not ("def" in o) or not o.visible or o.is_queued_for_deletion():
		return ""
	var c = o.def.get("comportement")
	if c is Dictionary:
		if c.has("route") or str(o.def["id"]) == "marchand_convoi":
			return "marchand" if c.has("curieux") and not ("rang" in o and o.rang > 0) else ""
		return "voisin" if c.has("curieux") else ""
	return "marchand" if o.def.get("action", "") == "echanger" and o.def.get("categorie", "") == "caravane" and not o.epuise else ""


func _ame(cle: String, genre: String, femme: bool, enfant: bool, nom: String) -> Ame:
	if not ames.has(cle):
		if _gardees.has(cle):
			ames[cle] = Ame.new().depuis_dict(cle, _gardees[cle])
			_gardees.erase(cle)
		else:
			ames[cle] = Ame.new().naitre(cle, genre, femme, enfant, nom)
			_rappeler(ames[cle])
	if nom != "":
		ames[cle].nom = nom
	return ames[cle]


## Celui-ci vient d'entrer chez le joueur : on le connaît tout de suite, pour duree secondes de visite.
func _relever_bientot(h: Node2D, duree: float) -> void:
	_relever()
	var f := fiche(h)
	if f != null:
		f.visite = duree * _rng.randf_range(0.7, 1.3)
		f.but = Vector2.INF
		f.attente = 3.0


## Ceux à qui l'on peut parler et que la carte ne connaît pas comme des objets (passants, gens chez eux).
func a_toucher() -> Array:
	return corps.values().filter(func(f): return is_instance_valid(f.n) and f.n is Passant).map(func(f): return f.n)


func fiche(n: Node) -> Fiche:
	return corps.get(n.get_instance_id()) if is_instance_valid(n) else null


## De temps en temps : l'humeur de chacun suit ce qu'il vit, les souvenirs s'effacent.
func _vivre(dt: float) -> void:
	var jour := Etat.temps_jeu / float(Donnees.population["tribu"]["duree_jour_s"])
	if _jour < 0.0:
		_jour = jour
	for a in ames.values():
		var b := -1.0
		if a.genre == "membre":
			var m := Etat.membre(int(a.cle.substr(1)))
			if m.is_empty():
				ames.erase(a.cle)
				continue
			b = 0.0
			for k in m["besoins"]:
				b += float(m["besoins"][k]) / m["besoins"].size()
		a.vivre(dt, b)
		if jour - _jour > 0.05:
			a.oublier(jour - _jour)
	if jour - _jour > 0.05:
		_jour = jour
	# ceux qu'on a croisés une fois s'oublient : on ne garde que les siens, et ceux à qui on a parlé
	if ames.size() > 160:
		for c in ames.keys():
			if ames[c].genre != "membre" and not ames[c].connait_le_joueur() and not corps.values().any(func(f): return f.ame == ames[c]):
				ames.erase(c)
	Etat.humeur_des_gens = bien_etre()


## Ce que l'humeur de la tribu ajoute chaque jour à son état (ou lui retire).
func bien_etre() -> float:
	var l: Array = ames.values().filter(func(a): return a.genre == "membre")
	if l.size() < 2 or Etat.creatif:
		return 0.0
	var t := 0.0
	for a in l:
		t += a.humeur
	return clampf((t / l.size() - 55.0) / 30.0, -1.0, 1.0) * reglage("bien_etre")


## Les circonstances, communes à toutes les conversations.
func contexte(p: Vector2) -> Dictionary:
	if _ctx.is_empty():
		var c: Node = carte.cite
		var besoins := {}
		for m in Etat.membres:
			besoins["m%d" % int(m["id"])] = m["besoins"]
		_ctx = {"saison": str(Etat.saison().get("id", "")), "temps": str(Etat.meteo(carte.biome_climat_a(carte.position_dehors(p))).get("id", "clair")), "nuit": Etat.est_nuit(),
			"age": TenuesEpoque.actuelle(), "habitants": c.population() if c != null and c.existe() else 0, "regne": partie.gouverne(),
			"souverain": str(c.regne.souverain().get("nom", "")) if partie.gouverne() else "", "chef": str(Etat.membre(Etat.meneur).get("nom", "")),
			"vivres": Etat.jours_de_vivres() if Etat.gestion_tribu else 0.0, "besoins": besoins, "voisins": carte.vivant != null and carte.vivant.eveille,
			"chantier": c != null and c.existe() and c.lots().any(func(l): return c.en_chantier(l)), "enfants": corps.values().any(func(f): return f.ame.enfant)}
	var r := _ctx.duplicate()
	r["dedans"] = carte.dedans(p)
	var feu: Node = partie.feu_tribu()
	r["feu"] = feu != null and feu.position.distance_to(p) < 60.0
	return r


# ------------------------------------------------------------------ ce qui arrive devient un souvenir
func _sur_evenement(id: String) -> void:
	var c: Dictionary = conf()["evenements"].get(id, {})
	if c.is_empty():
		return
	var mot := ""
	if c.get("mot", "") == "deces":
		mot = str(Etat.dernier_deces.get("nom", ""))
	elif c.get("mot", "") == "membre" and not Etat.membres.is_empty():
		mot = str(Etat.membres[-1]["nom"])
	for a in ames.values():
		if a.nom == mot:
			continue
		var pres := 1.0 if a.genre == "membre" else 0.6
		if c.has("sujet"):
			a.retenir(str(c["sujet"]), mot, float(c["force"]) * pres)
		a.emouvoir(float(c.get("humeur", 0)) * pres)
	if c.get("joie", false) or c.get("peine", false):
		_emouvoir_tous("joie" if c.get("joie", false) else "triste", "ui/coeur.png" if c.get("joie", false) else str(conf()["humeurs"][0]))


func _sur_arrivee(id: int) -> void:
	var m := Etat.membre(id)
	if m.is_empty() or not Etat.est_adulte(m):      # un enfant qui naît a son évènement à lui
		return
	for a in ames.values():
		if a.genre == "membre" and a.nom != str(m["nom"]):
			a.retenir("arrivee", str(m["nom"]), 0.9)


func _sur_savoir(id: String) -> void:
	var nom := ""
	for t in Donnees.technologies:
		if t["id"] == id:
			nom = str(t["nom"])
	for a in ames.values():
		if nom != "" and a.genre != "voisin":
			a.retenir("savoir", nom, 0.9 if a.genre == "membre" else 0.6)


## Quelqu'un qu'on croise pour la première fois sait déjà ce dont tout le monde parle.
func _rappeler(a: Ame) -> void:
	for b in ames.values():
		if b != a and b.genre == "membre" and a.genre in ["membre", "passant", "habitant"]:
			for s in b.souvenirs:
				if str(s["m"]) != a.nom:
					a.retenir(str(s["s"]), str(s["m"]), float(s["p"]) * 0.7, b.nom)
			return


## Ceux qu'on voit réagissent sur le moment, chacun avec un petit retard.
func _emouvoir_tous(mimique: String, icone: String) -> void:
	for f in corps.values():
		if not libre(f) or _rng.randf() > 0.75:
			continue
		var s := _ouvrir("seul", [f])
		s.centre = f.n.position
		s.fin = _rng.randf_range(2.4, 4.0)
		_mimer(f, mimique, partie.humain.position)
		_dire(f, "", icone, s.fin)


# ------------------------------------------------------------------ libre ou pris
func libre(f: Fiche) -> bool:
	if f.scene != null or not is_instance_valid(f.n) or not f.n.visible:
		return false
	var n := f.n
	if n is Occupant:
		return not n.dort
	match f.ame.genre:
		"membre":
			return not n.selectionne and not n.distant and not n.occupe() and n.cible_objet == null and not n._couche and not n._boire_ici \
				and not n._va_boire and n._renfort <= 0.0 and not Etat.diriges.has(n.membre_id) and n._coups.is_empty() and not n.en_bateau()
		"passant":
			return n._porteur == null and not n._fuit and n._geste == ""
		"voisin", "marchand":
			if f.fixe:
				return true
			return n._peur == "calme" and not ("_arbre" in n and n._arbre != null) and (n.troupeau.is_empty() or float(n.troupeau["fuite"]) < Etat.temps_jeu)
	return true


func _danger(p: Vector2) -> bool:
	if carte.cite != null and carte.cite.existe() and carte.cite.perils.en_cours("attaque"):
		return true
	if carte.dedans(p):
		return false
	for o in carte.autour(p, 130.0):
		if "def" in o and o.def.get("comportement") is Dictionary and o.def["comportement"].has("predateur") and o.visible and not o.abattue:
			return true
	return false


func _travaille(f: Fiche) -> bool:
	return is_instance_valid(f.n) and f.ame.genre == "membre" and f.n.tache() != "libre" and f.n.peut_travailler()


func _repos(f: Fiche) -> void:
	var a: Array = conf()["reglages"]["attente_s"]
	f.attente = _rng.randf_range(float(a[0]), float(a[1])) / f.ame.envie() * (reglage("travail") if _travaille(f) else 1.0)


# ------------------------------------------------------------------ qui a envie de quoi
func _proposer() -> void:
	var libres: Array = corps.values().filter(func(f): return f.attente <= 0.0 and libre(f))
	for k in mini(int(reglage("essais")), libres.size()):
		var f: Fiche = libres.pop_at(_rng.randi_range(0, libres.size() - 1))
		if f.scene == null and not _avoir_envie(f):
			f.attente = _rng.randf_range(1.5, 5.0)


func _avoir_envie(f: Fiche) -> bool:
	var ici := f.n.position
	if f.ame.genre == "membre" and partie.feu_tribu() == null and partie.humain.position.distance_to(ici) > 90.0:
		return false                 # sans feu, on suit le meneur : on ne bavarde qu'à l'arrêt
	if f.ame.genre == "membre" and partie.feu_tribu() == null and partie.humain.allure_vue > 12.0:
		return false
	if _danger(ici):
		return false
	if _saluer_le_joueur(f):
		return true
	if Etat.est_nuit() and f.ame.genre == "membre" and _veiller(f):
		return true
	var autres: Array = corps.values().filter(func(g): return g != f and libre(g) and g.n.position.distance_to(ici) < reglage("partenaire_u") \
		and not (f.fixe and g.fixe and not (_installe(f) and _installe(g) and g.n.position.distance_to(ici) < 48.0)) and g.attente < 12.0 and carte.lieu(g.n.position) == carte.lieu(ici))
	if f.ame.enfant:
		var petits := autres.filter(func(g): return g.ame.enfant)
		if not petits.is_empty() and not carte.dedans(ici) and _rng.randf() < 0.6:
			return _jouer([f] + petits.slice(0, 2))
	if _rng.randf() > reglage("chance") * f.ame.envie():
		return _rng.randf() < 0.3 and _songer(f)
	# se joindre à ceux qui parlent déjà
	for s in scenes:
		if s.sorte == "causerie" and s.parle and s.reste > 0 and s.gens.size() < int(reglage("gens_max")) and not f.fixe \
				and s.centre.distance_to(ici) < reglage("rejoindre_u") and carte.lieu(s.centre) == carte.lieu(ici) and _rng.randf() < 0.5:
			s.gens.append(f)
			f.scene = s
			f.arrive = false
			_ranger(s)
			return true
	var mieux := -INF
	var qui: Fiche = null
	for g in autres:
		var v: float = f.ame.lien(g.ame) * 0.012 - g.n.position.distance_to(ici) * 0.012 + _rng.randf() + (0.9 if g.ame.genre == "marchand" else 0.0) \
			- (0.8 if f.ame.saluts.get(g.ame.cle, -999.0) > Etat.temps_jeu - 120.0 else 0.0) - (0.5 if g.ame.enfant != f.ame.enfant else 0.0)
		if v > mieux:
			mieux = v
			qui = g
	if qui == null:
		return _rng.randf() < 0.4 and _songer(f)
	# d'un pas pressé, on se salue seulement
	if qui.n.position.distance_to(ici) < reglage("salut_u") and not f.fixe and not qui.fixe and _rng.randf() < reglage("salut_chance"):
		return _saluer(f, qui)
	if scenes.filter(func(s): return s.sorte == "causerie").size() >= int(reglage("causeries_max")):
		return false
	return causer([f, qui]) != null


# ------------------------------------------------------------------ ouvrir et fermer une scène
func _ouvrir(sorte: String, gens: Array) -> Scene:
	var s := Scene.new()
	s.sorte = sorte
	s.gens = gens
	for f in gens:
		f.scene = s
		f.place = f.n.position
		f.arrive = true
		f.bloque = 0.0
	scenes.append(s)
	return s


func _fermer(s: Scene) -> void:
	scenes.erase(s)
	for f in s.gens:
		if f.scene == s:
			_rendre(f)
	s.gens = []


## Il reprend sa journée où il l'avait laissée.
func _rendre(f: Fiche) -> void:
	var court: bool = f.scene != null and f.scene.sorte in ["seul", "salut"]
	f.scene = null
	_repos(f)
	if court:
		f.attente *= 0.35
	if not is_instance_valid(f.n):
		return
	f.n.remove_meta("vivant")
	if f.n is Passant:
		f.n._chemin = PackedVector2Array()
		f.n._pause = maxf(f.n._pause, 0.3)


func _quitter(f: Fiche) -> void:
	var s := f.scene
	if s == null:
		return
	s.gens.erase(f)
	_rendre(f)
	if s.gens.size() < 2 and s.sorte != "seul":
		_fermer(s)


## Tout le monde lâche tout : le danger est là.
func disperser(p: Vector2, r := 200.0) -> void:
	for s in scenes.duplicate():
		if s.centre.distance_to(p) < r:
			_fermer(s)


## Ces gens se rapprochent et se mettent à parler. null : pas de place pour eux.
func causer(gens: Array, tours := -1) -> Scene:
	var c := Vector2.ZERO
	for f in gens:
		c += f.n.position / gens.size()
	var fixes := gens.filter(func(f): return f.fixe)
	if not fixes.is_empty():
		var autre: Fiche = gens.filter(func(f): return not f.fixe)[0] if gens.size() > fixes.size() else gens[0]
		var v: Vector2 = autre.n.position - fixes[0].n.position
		c = fixes[0].n.position + Vector2(signf(v.x) * 4.0, 12.0) + carte_ecart(fixes[0].n)
	if not _praticable(c, gens[0].n):
		c = gens[0].n.position
	var s := _ouvrir("causerie", gens)
	s.centre = c
	var t: Array = conf()["reglages"]["tours"]
	s.reste = tours if tours > 0 else _rng.randi_range(int(t[0]), int(t[1]))
	if gens.any(_travaille):
		s.reste = 1
	_ranger(s)
	return s


## Assis ou au travail à sa place dans un bâtiment : il parle de là, à ceux qui sont près de lui.
func _installe(f: Fiche) -> bool:
	return f.n is Occupant and f.n.tient()


## Où se tient un client devant ce vendeur : devant l'étal, pas dedans.
func carte_ecart(n: Node2D) -> Vector2:
	return n.ecart_client if n is Occupant else Vector2(0, 10)


func _praticable(p: Vector2, n: Node2D) -> bool:
	if carte.dedans(p):
		return carte.gen.sol_piece(p, 5.0) and carte.libre(p, 4.0, n)
	if not carte.libre(p, 4.0, n) or carte.eau_a(p) != 0 or (carte.cite != null and carte.cite.bloque(p, 3.0)):
		return false
	# on traverse un buisson, on ne s'y tient pas pour parler
	return not carte.autour(p, 22.0).any(func(o): return str(o.def.get("categorie", "")) in ["buisson", "baies"] and not o.epuise)


## Le premier endroit dégagé autour de c, à un pas de ceux qui y sont déjà ; à défaut, il reste où il est.
func _pres_de(c: Vector2, n: Node2D, deja: Array) -> Vector2:
	for k in 90:
		var q := c + Vector2.from_angle(2.4 * k) * 9.0 * sqrt(k)
		if _praticable(q, n) and deja.all(func(f): return f.place.distance_to(q) > 11.0):
			return q
	return n.position


## Chacun trouve sa place autour du centre, du côté d'où il vient : personne ne se croise ni ne tourne le dos.
func _ranger(s: Scene) -> void:
	var bouge: Array = s.gens.filter(func(f): return not f.fixe)
	for f in s.gens:
		if f.fixe:
			f.place = f.n.position
			f.arrive = true
	if bouge.is_empty():
		return
	bouge.sort_custom(func(a, b): return (a.n.position - s.centre).angle() < (b.n.position - s.centre).angle())
	var r := _rng.randf_range(float(conf()["reglages"]["place_u"][0]), float(conf()["reglages"]["place_u"][1])) * (1.0 if s.gens.size() < 3 else 1.25) / (1.0 if s.gens.size() > 1 else 2.0)
	r *= 0.62 if s.gens.size() == 2 else 0.8
	var a0: float = (bouge[0].n.position - s.centre).angle() if bouge[0].n.position.distance_to(s.centre) > 2.0 else 0.0
	var n: int = maxi(2, s.gens.size())
	if s.gens.size() > bouge.size():         # devant un étal : côte à côte
		for k in bouge.size():
			bouge[k].place = s.centre + Vector2((k - (bouge.size() - 1) / 2.0) * 13.0, 3.0)
			bouge[k].arrive = false
		return
	# un arbre, un buisson ou l'eau là où l'un se tiendrait : le cercle tourne un peu, ou se décale
	var centre := s.centre
	for essai in 60:
		var c: Vector2 = s.centre + Vector2.from_angle(2.4 * essai) * (0.0 if essai < 4 else 7.0 * sqrt(essai))      # en spirale
		var a: float = a0 + [0.0, 0.6, -0.6, 1.3][essai % 4]
		if range(bouge.size()).all(func(k): return _praticable(c + Vector2.from_angle(a + TAU * k / n) * r, bouge[k].n)):
			centre = c
			a0 = a
			break
	s.centre = centre
	for k in bouge.size():
		var q: Vector2 = s.centre + Vector2.from_angle(a0 + TAU * k / n) * r
		if not _praticable(q, bouge[k].n):
			q = _pres_de(s.centre if k == 0 else bouge[0].place, bouge[k].n, bouge.slice(0, k))
		bouge[k].place = q
		bouge[k].arrive = bouge[k].n.position.distance_to(q) < 2.0
		bouge[k].bloque = 0.0
	var milieu := Vector2.ZERO
	for f in s.gens:
		milieu += f.place / s.gens.size()
	s.centre = milieu


# ------------------------------------------------------------------ mener une scène
func _mener(s: Scene, delta: float) -> void:
	s.t += delta
	for f in s.gens.duplicate():
		if not is_instance_valid(f.n) or not f.n.visible or (f.n is Passant and (f.n._fuit or f.n._porteur != null)) \
				or (f.ame.genre == "membre" and f.n.selectionne):
			_quitter(f)
	if s.gens.is_empty():
		scenes.erase(s)
		return
	if s.sorte != "joueur" and int(s.t) != int(s.t - delta) and _danger(s.centre):
		_fermer(s)
		return
	match s.sorte:
		"causerie", "veillee":
			if not s.parle:
				if s.gens.all(func(f): return f.arrive) or s.t > reglage("approche_s") * (2.0 if s.sorte == "veillee" else 1.0):
					s.parle = true
					for f in s.gens.duplicate():
						if s.centre.distance_to(f.n.position) > 60.0:      # il n'est jamais arrivé
							_quitter(f)
					if s.gens.size() >= 2:
						_commencer(s)
			elif Etat.temps_jeu >= s.jusqu:
				_suite(s)
		"jeu":
			_courir(s, delta)
			if s.t > s.fin:
				_fermer(s)
		"joueur":
			pass
		_:
			if s.t > s.fin:
				_fermer(s)
			elif not s.file.is_empty() and s.t > float(s.file[0]["a"]):
				_jouer_replique(s, s.file.pop_front())


func _commencer(s: Scene) -> void:
	if s.sorte == "veillee":
		_preparer_veillee(s)
		return
	var a: Fiche = s.gens[0]
	var b: Fiche = s.gens[1]
	var recent: bool = a.ame.saluts.get(b.ame.cle, -999.0) > Etat.temps_jeu - 180.0
	for f in s.gens:
		for g in s.gens:
			f.ame.saluts[g.ame.cle] = Etat.temps_jeu
	if not recent and a.ame.lien(b.ame) > -20.0:
		for f in s.gens.slice(0, 2):
			var autre: Fiche = b if f == a else a
			s.file.append({"f": f, "texte": _commune(f.ame, "salut_nuit" if Etat.est_nuit() and _rng.randf() < 0.6 else "salut"), "icone": str(conf()["humeurs"][f.ame.visage()]), "mimique": "salue", "vers": autre.n})
	_suite(s)


func _commune(a: Ame, id: String, mot := "") -> String:
	return a.dire(Donnees.paroles["communes"][id], mot, _redites, _rng)


func _suite(s: Scene) -> void:
	if s.file.is_empty():
		if s.reste <= 0:
			if s.sorte == "causerie" and not s.fache and s.tour > 0 and not s.deja.has("adieu"):
				s.deja.append("adieu")
				var f: Fiche = s.gens[_rng.randi_range(0, s.gens.size() - 1)]
				s.file.append({"f": f, "texte": _commune(f.ame, "adieu"), "icone": str(conf()["humeurs"][f.ame.visage()]), "mimique": "salue"})
			else:
				_fermer(s)
				return
		else:
			s.reste -= 1
			_aborder(s)
			if s.file.is_empty():
				_fermer(s)
				return
	_jouer_replique(s, s.file.pop_front())


## L'un d'eux lance un sujet, les autres répondent : voilà tout ce qui va se dire.
func _aborder(s: Scene) -> void:
	var f: Fiche = s.gens[s.tour % s.gens.size()]
	# le marchand parle le premier ; sinon le plus bavard prend la parole plus souvent qu'à son tour
	if s.tour == 0:
		for g in s.gens:
			if g.ame.genre == "marchand":
				f = g
	s.tour += 1
	var autres: Array = s.gens.filter(func(g): return g != f)
	var a := f.ame
	if autres.is_empty():
		return
	if a.humeur < 27.0 and _rng.randf() < 0.5 and not "triste" in s.deja:
		s.deja.append("triste")
		s.file.append({"f": f, "texte": _commune(a, "triste"), "icone": str(conf()["humeurs"][0]), "mimique": "triste"})
		s.file.append({"f": autres[0], "texte": _commune(autres[0].ame, "console"), "icone": "ui/coeur.png", "mimique": "ouvre", "fait": ["console", f, autres[0]]})
		return
	var c := a.choisir(autres.map(func(g): return g.ame), contexte(s.centre), s.deja + _entendus.keys().filter(func(x): return Etat.temps_jeu - float(_entendus[x]) < 45.0), _rng)
	if c.is_empty():
		return
	var id := str(c["id"])
	_entendus[id] = Etat.temps_jeu       # deux groupes voisins ne disent pas la même chose
	var suj: Dictionary = conf()["sujets"][id]
	var p: Dictionary = Donnees.paroles["sujets"][id]
	s.deja.append(id)
	a.dits[id] = Etat.temps_jeu
	var mot := str(c["mot"])
	var de := str(c["souvenir"].get("de", ""))
	if de != "" and autres.all(func(g): return g.ame.nom != de) and _rng.randf() < 0.5:
		s.file.append({"f": f, "texte": _commune(a, "rapporte", de), "icone": str(suj["icone"]), "mimique": "parle"})
	s.file.append({"f": f, "texte": a.dire(p["dire"], mot, _redites, _rng), "icone": str(suj["icone"]), "mimique": str(suj["mimique"]), "fait": ["dit", f, c]})
	var n := 0
	for g in autres:
		if n > 0 and _rng.randf() < 0.45:
			continue
		n += 1
		var r: String = g.ame.repondre(id, a, _rng)
		var l: Array = p.get(r, [])
		var t: String = g.ame.dire(l, mot, _redites, _rng) if not l.is_empty() and (n == 1 and _rng.randf() < 0.8) else _commune(g.ame, r)
		s.file.append({"f": g, "texte": t, "icone": _icone_de(r, str(suj["icone"])), "mimique": str(conf()["reponses"][r]["mimique"]), "fait": [r, f, g, id]})
		if r == "non" and id == "dispute":
			s.fache = true
	if p.has("suite") and _rng.randf() < 0.7:
		s.file.append({"f": f, "texte": a.dire(p["suite"], mot, _redites, _rng), "icone": str(suj["icone"]), "mimique": str(conf()["reponses"]["suite"]["mimique"]), "fait": ["suite", autres[0], f, id]})
	if s.fache:
		s.reste = 0
		s.file.append({"f": f, "texte": _commune(a, "adieu_fache"), "icone": str(conf()["humeurs"][0]), "mimique": "colere"})
		s.file.append({"f": autres[0], "texte": "", "icone": str(conf()["humeurs"][0]), "mimique": "colere"})


func _icone_de(r: String, sinon: String) -> String:
	return {"rit": str(conf()["humeurs"][4]), "console": "ui/coeur.png", "non": str(conf()["humeurs"][1])}.get(r, sinon)


func _jouer_replique(s: Scene, r: Dictionary) -> void:
	var f: Fiche = r["f"]
	if f.scene != s:
		return
	var t := str(r["texte"])
	var d: Array = conf()["reglages"]["replique_s"]
	var n := t.length() * (2.2 if Langue.code in ["zh", "ja"] else 1.0)
	var duree := clampf(float(d[0]) + float(d[1]) * n, float(d[0]), float(d[2]))
	if t == "":
		duree = 1.2
	s.jusqu = Etat.temps_jeu + duree + _rng.randf_range(0.05, 0.35)
	var vers = r.get("vers")
	if vers == null:
		var autres: Array = s.gens.filter(func(g): return g != f)
		vers = autres[s.tour % autres.size()].n if not autres.is_empty() else null
	_mimer(f, str(r["mimique"]), vers.position if vers != null and is_instance_valid(vers) else s.centre)
	_dire(f, t, str(r["icone"]), duree)
	for g in s.gens:
		if g != f and s.sorte != "seul":
			_mimer(g, "ecoute", f.n.position)
	if r.has("fait"):
		_effet(r["fait"])


## Ce qui se dit change ceux qui parlent : une nouvelle passe de l'un à l'autre, on s'apprécie un peu plus, ou moins.
func _effet(e: Array) -> void:
	if e[0] == "dit":
		var f: Fiche = e[1]
		var c: Dictionary = e[2]
		f.ame.emouvoir(float(conf()["sujets"][c["id"]].get("ton", 0)) * 0.5)
		for g in (f.scene.gens if f.scene != null else []):
			if g == f:
				continue
			if not c["souvenir"].is_empty():
				g.ame.retenir(str(c["id"]), str(c["souvenir"]["m"]), float(c["souvenir"]["p"]) * reglage("rumeur"), f.ame.nom)
			if c["id"] in ["potin_ami", "potin_rival"]:      # la réputation se fait ainsi
				for k in ames:
					if ames[k].nom == c["mot"] and ames[k] != g.ame:
						g.ame.changer_lien(ames[k], 4.0 if c["id"] == "potin_ami" else -4.0)
						break
		return
	var a: Fiche = e[1]
	var b: Fiche = e[2]
	var r: Dictionary = conf()["reponses"][e[0]]
	var n := float(r["lien"])
	if e.size() > 3 and e[3] == "dispute":
		n = 22.0 if e[0] == "oui" else -6.0            # une brouille se répare, ou s'aggrave
	a.ame.changer_lien(b.ame, n)
	b.ame.changer_lien(a.ame, n)
	a.ame.emouvoir(float(r["humeur"]))


# ------------------------------------------------------------------ petites scènes
## Il s'arrête, regarde autour de lui ou pense à quelque chose.
func _songer(f: Fiche) -> bool:
	var c := f.ame.choisir([], contexte(f.n.position), ["vend", "amitie", "dispute", "jeu"], _rng)
	if c.is_empty():
		return false
	var s := _ouvrir("seul", [f])
	s.centre = f.n.position
	s.fin = _rng.randf_range(3.0, 5.5)
	var suj: Dictionary = conf()["sujets"][c["id"]]
	_mimer(f, "montre_ciel" if suj["mimique"] == "montre_ciel" else "reflechit", f.n.position + Vector2.from_angle(_rng.randf() * TAU) * 40.0)
	_dire(f, "", str(suj["icone"]), s.fin, true)
	return true


func _saluer(a: Fiche, b: Fiche) -> bool:
	if a.ame.saluts.get(b.ame.cle, -999.0) > Etat.temps_jeu - 90.0 or a.ame.lien(b.ame) < -15.0:
		return false
	a.ame.saluts[b.ame.cle] = Etat.temps_jeu
	b.ame.saluts[a.ame.cle] = Etat.temps_jeu
	var s := _ouvrir("salut", [a, b])
	s.centre = (a.n.position + b.n.position) / 2.0
	s.fin = 2.9
	for x in [[a, b, 0.0], [b, a, 0.8]]:
		s.file.append({"f": x[0], "texte": _commune(x[0].ame, "salut_nuit" if Etat.est_nuit() else "salut"), "icone": str(conf()["humeurs"][x[0].ame.visage()]), "mimique": "salue", "vers": x[1].n, "a": x[2]})
	a.ame.changer_lien(b.ame, 1.0)
	b.ame.changer_lien(a.ame, 1.0)
	return true


## Celui qu'on joue passe tout près : on le salue, le marchand vante ses marchandises.
func _saluer_le_joueur(f: Fiche) -> bool:
	var h: Node2D = partie.humain
	if partie.vue_haute or h.position.distance_to(f.n.position) > 46.0 or carte.lieu(h.position) != carte.lieu(f.n.position) \
			or f.ame.saluts.get("joueur", -999.0) > Etat.temps_jeu - (150.0 if f.ame.genre != "membre" else 260.0):
		return false
	f.ame.saluts["joueur"] = Etat.temps_jeu
	var s := _ouvrir("salut", [f])
	s.centre = f.n.position
	s.fin = 3.2
	var marchand: bool = f.ame.genre == "marchand"
	var t: String = f.ame.dire(Donnees.paroles["sujets"]["vend"]["dire"], "", _redites, _rng) if marchand \
		else _commune(f.ame, "entre" if f.n is Occupant and carte.dedans(f.n.position) and f.visite <= 0.0 else "salut")
	s.file.append({"f": f, "texte": t, "icone": str(conf()["sujets"]["vend"]["icone"] if marchand else conf()["humeurs"][f.ame.visage()]), "mimique": "ouvre" if marchand else "salue", "vers": h, "a": 0.0})
	return true


## La veillée : la nuit, on s'assoit autour du feu et quelqu'un raconte.
func _veiller(f: Fiche) -> bool:
	var feu: Node = partie.feu_tribu()
	if feu == null or feu.position.distance_to(f.n.position) > 150.0 or scenes.any(func(s): return s.sorte == "veillee") or carte.dedans(f.n.position):
		return false
	var gens: Array = corps.values().filter(func(g): return g.ame.genre == "membre" and libre(g) and g.n.position.distance_to(feu.position) < 190.0 and not carte.dedans(g.n.position))
	if gens.size() < 2 or _rng.randf() < 0.4:
		return false
	gens = gens.slice(0, 7)
	var s := _ouvrir("veillee", gens)
	s.centre = feu.position
	gens.sort_custom(func(a, b): return (a.n.position - s.centre).angle() < (b.n.position - s.centre).angle())
	var a0: float = (gens[0].n.position - s.centre).angle()
	for k in gens.size():
		for essai in 6:
			var q: Vector2 = s.centre + Vector2.from_angle(a0 + TAU * (k + essai * 0.12) / maxf(gens.size(), 3.5)) * (26.0 + essai * 2.0)
			gens[k].place = q
			if _praticable(q, gens[k].n):
				break
		gens[k].arrive = false
	s.reste = _rng.randi_range(2, 3)
	return true


func _preparer_veillee(s: Scene) -> void:
	_raconter(s)
	s.reste -= 1
	s.tour = 1


## Une histoire vraie si quelqu'un en a une, sinon un vieux conte ; les autres réagissent.
func _raconter(s: Scene) -> void:
	var mieux := 0.25
	var qui: Fiche = null
	var quoi := {}
	for f in s.gens:
		for x in f.ame.souvenirs:
			var cle := "%s|%s" % [x["s"], x["m"]]
			if Donnees.paroles["sujets"][x["s"]].has("recit") and not cle in s.deja and x["m"] != f.ame.nom and float(x["p"]) * _rng.randf_range(0.6, 1.2) > mieux and not f.ame.enfant:
				mieux = float(x["p"])
				qui = f
				quoi = x
	var conteur: Fiche = qui if qui != null else s.gens[_rng.randi_range(0, s.gens.size() - 1)]
	var autres: Array = s.gens.filter(func(g): return g != conteur)
	if qui != null and _rng.randf() < 0.7:
		s.deja.append("%s|%s" % [quoi["s"], quoi["m"]])
		var ic := str(conf()["sujets"][quoi["s"]]["icone"])
		s.file.append({"f": conteur, "texte": _commune(conteur.ame, "conte_souvenir"), "icone": ic, "mimique": "ouvre"})
		s.file.append({"f": conteur, "texte": conteur.ame.dire(Donnees.paroles["sujets"][quoi["s"]]["recit"], str(quoi["m"]), _redites, _rng), "icone": ic, "mimique": "raconte",
			"fait": ["dit", conteur, {"id": quoi["s"], "souvenir": quoi, "mot": quoi["m"]}]})
	else:
		var n := _rng.randi_range(1, 3)
		for r in Donnees.paroles["communes"]["conte"]:
			if int(r["suite"]) == n:
				s.file.append({"f": conteur, "texte": str(r["t"]), "icone": "ui/branche_feu.png", "mimique": "raconte"})
		if _rng.randf() < 0.5:
			s.file.append({"f": conteur, "texte": _commune(conteur.ame, "conte_fin"), "icone": "ui/coeur.png", "mimique": "ouvre"})
	if not autres.is_empty():
		var g: Fiche = autres[_rng.randi_range(0, autres.size() - 1)]
		s.file.append({"f": g, "texte": _commune(g.ame, "ecoute"), "icone": str(conf()["humeurs"][4]), "mimique": "applaudit", "fait": ["oui", conteur, g]})
	for g in autres:
		g.ame.emouvoir(2.0)


## Les enfants se courent après ; celui qui est pris devient la bête.
func _jouer(petits: Array) -> bool:
	var s := _ouvrir("jeu", petits)
	s.centre = petits[0].n.position
	s.fin = _rng.randf_range(13.0, 20.0)
	for f in petits:
		f.ame.emouvoir(4.0)
		_mimer(f, "", s.centre)
	_dire(petits[1], petits[1].ame.dire(Donnees.paroles["sujets"]["jeu"]["dire"], "", _redites, _rng), "ui/taches/libre.png", 2.2)
	return true


func _courir(s: Scene, _delta: float) -> void:
	if Etat.temps_jeu < s.jusqu or s.gens.size() < 2:
		return
	s.jusqu = Etat.temps_jeu + 0.35
	var chat: Fiche = s.gens[s.tour % s.gens.size()]
	var proie: Fiche = null
	for f in s.gens:
		if f != chat and (proie == null or f.n.position.distance_to(chat.n.position) < proie.n.position.distance_to(chat.n.position)):
			proie = f
	if proie.n.position.distance_to(chat.n.position) < 8.0:
		s.tour = s.gens.find(proie)
		s.jusqu = Etat.temps_jeu + 1.3
		for f in s.gens:
			f.arrive = true
			_mimer(f, "rit", proie.n.position)
		_dire(proie, proie.ame.dire(Donnees.paroles["sujets"]["jeu"]["oui"], "", _redites, _rng), str(conf()["humeurs"][4]), 1.8)
		return
	for f in s.gens:
		_mimer(f, "", s.centre)
		f.arrive = false
		if f == chat:
			f.place = proie.n.position
		else:
			var fuit: Vector2 = (f.n.position - chat.n.position).normalized() * 24.0 + (s.centre - f.n.position) * 0.45
			f.place = f.n.position + fuit.rotated(_rng.randf_range(-0.7, 0.7)).limit_length(26.0)
			if not _praticable(f.place, f.n):
				f.place = s.centre + Vector2.from_angle(_rng.randf() * TAU) * 20.0


# ------------------------------------------------------------------ gestes et paroles
## geste : data/vue3d_allures.json « mimiques » ; vers : ce qu'il regarde.
func _mimer(f: Fiche, geste: String, vers: Vector2) -> void:
	if not is_instance_valid(f.n):
		return
	var v := {"geste": geste, "vers": vers, "depuis": Etat.temps_jeu, "pose": "" if f.scene == null else "assis" if f.scene.sorte == "veillee" and f.arrive else f.n.fait_ici() if _installe(f) and f.n.fait_ici() in Occupant.ASSIS else "", "court": f.scene != null and f.scene.sorte == "jeu"}
	f.n.set_meta("vivant", v)


func _dire(f: Fiche, texte: String, icone: String, duree: float, pense := false) -> void:
	f.bulle = {"texte": texte, "icone": icone, "de": Etat.temps_jeu, "a": Etat.temps_jeu + duree, "pense": pense}


# ------------------------------------------------------------------ le corps
## Appelé par chaque corps avant qu'il ne vive sa vie. Vrai : il est pris par une scène (il marche vers sa place, ou se
## tient face à ceux qui parlent).
func tenir(n: Node2D, delta: float) -> bool:
	var f: Fiche = corps.get(n.get_instance_id())
	if f == null:
		return false
	if f.scene == null:
		return f.visite > 0.0 and occupants.recevoir(f, delta)
	if not f.arrive:
		marcher(f, f.place, delta, 1.5 if f.scene.sorte == "jeu" else 1.0)
		return true
	if f.scene.sorte == "veillee" and not f.scene.parle and not n.has_meta("vivant"):
		_mimer(f, "ecoute", f.scene.centre)      # il s'assoit en attendant les autres
	_se_tenir(f)
	return true


## Un pas vers p ; f.arrive quand il y est, ou quand rien ne passe.
func marcher(f: Fiche, p: Vector2, delta: float, allure := 1.0) -> void:
	var n := f.n
	var d := p - n.position
	if d.length() < 1.2:
		f.arrive = true
		return
	var avant := n.position
	if f.ame.genre == "membre":
		n.court = false
		n._marcher(d.normalized(), delta, d.length(), 0.85 * allure)
	elif n is Passant or n is Occupant:
		var pas: float = minf(n._vitesse * 1.25 * allure * delta, d.length())
		for a in [0.0, 0.7, -0.7, 1.3, -1.3]:
			var q: Vector2 = n.position + d.normalized().rotated(a) * pas
			if _passe(q, n):
				n.position = q
				break
		n._jouer("marche", d)
		n.sprite.speed_scale = n._vitesse * 1.25 * allure / n._cadence
	else:
		var v := float(n.def["comportement"].get("vitesse_px_s", 9)) * 1.5 * allure
		n._animer("marche", d)
		n._contourner(d.normalized(), minf(v * delta, d.length()))
	if n.position.distance_to(avant) < 0.15 * delta * 10.0:
		f.bloque += delta
		if f.bloque > 0.7:
			f.arrive = true
	else:
		f.bloque = 0.0


func _passe(q: Vector2, n: Node2D) -> bool:
	if carte.dedans(q):
		return carte.gen.sol_piece(q, 4.0) and carte.libre(q, 3.0, n)
	return not carte.cite.bloque(q, 2.0) and carte.eau_a(q) == 0 and not carte.enceinte.bloque(q, 2.0)


## Debout face à ce qu'il regarde.
func _se_tenir(f: Fiche) -> void:
	var n := f.n
	var v: Dictionary = n.get_meta("vivant", {})
	var d: Vector2 = v.get("vers", f.scene.centre) - n.position
	if f.fixe and not (n is Occupant):
		return
	if f.ame.genre == "membre":
		n.vue = FabriqueSprites.vue(d, n.vue)
		if absf(d.x) > 1.0:
			n.sprite.flip_h = d.x < 0.0
		var a: String = n._nom_repos()
		if n.sprite.animation != a:
			n.sprite.play(a)
	elif n is Passant or n is Occupant:
		n._jouer("idle", d)
		n.sprite.speed_scale = 1.0
	else:
		n._animer("idle", d)


# ------------------------------------------------------------------ parler avec le joueur (scripts/fenetre_causerie.gd)
## Il s'arrête et fait face au joueur tant que la fenêtre est ouverte.
func aborder(n: Node) -> Fiche:
	var f := fiche(n)
	if f == null:
		_relever()
		f = fiche(n)
	if f == null:
		return null
	if f.scene != null:
		_quitter(f)
	_ouvrir("joueur", [f])
	f.scene.centre = f.n.position
	_mimer(f, "salue", partie.humain.position)
	return f


func quitter_joueur(f: Fiche) -> void:
	if f != null and f.scene != null and f.scene.sorte == "joueur":
		_fermer(f.scene)


## La première chose qu'il dit quand on l'aborde.
func accueil(f: Fiche) -> String:
	var a := f.ame
	var l := a.lien_joueur()
	var premiere := not a.connait_le_joueur()
	a.changer_joueur(1.0)
	a.saluts["joueur"] = Etat.temps_jeu
	if a.genre != "membre" and premiere:
		return _commune(a, "joueur_inconnu", a.nom)
	return _commune(a, "joueur_ami" if l > 25.0 else "joueur_connu")


## Sa réponse à une question (data/ames.json « parler ») : {"texte", "icone", "mimique"}.
func repondre(f: Fiche, question: String) -> Dictionary:
	var a := f.ame
	var c: Dictionary = conf()["parler"]
	a.questions += 1.0
	if a.questions > float(c["trop"]):
		a.changer_joueur(-1.0)
		return {"texte": _commune(a, "joueur_trop"), "icone": str(conf()["humeurs"][1]), "mimique": "hausse"}
	a.changer_joueur(float(c["lien_question"]))
	match question:
		"humeur":
			var t := _commune(a, "humeur%d" % a.visage())
			var deuil := ""
			for x in a.souvenirs:
				if x["s"] == "deces" and float(x["p"]) > 0.4:
					deuil = str(x["m"])
			if a.genre == "membre" and float(Etat.membre(int(a.cle.substr(1))).get("besoins", {}).get("nourriture", 100.0)) < 40.0:
				t += " " + _commune(a, "raison_faim")
			elif deuil != "" and a.visage() < 3:
				t += " " + _commune(a, "raison_deces", deuil)
			elif a.proche() != "" and a.visage() > 1:
				t += " " + _commune(a, "raison_ami", a.proche())
			return {"texte": t, "icone": str(conf()["humeurs"][a.visage()]), "mimique": ["triste", "triste", "hausse", "parle", "rit"][a.visage()]}
		"nouvelles":
			var s := a.choisir([], contexte(f.n.position), ["vend", "achat", "amitie", "dispute", "jeu", "potin_ami", "potin_rival"], _rng)
			if s.is_empty():
				return {"texte": _commune(a, "vu_rien"), "icone": "ui/icone_mises_a_jour.png", "mimique": "hausse"}
			a.dits[s["id"]] = Etat.temps_jeu
			var suj: Dictionary = conf()["sujets"][s["id"]]
			return {"texte": a.dire(Donnees.paroles["sujets"][s["id"]]["dire"], str(s["mot"]), _redites, _rng), "icone": str(suj["icone"]), "mimique": str(suj["mimique"])}
		"amis":
			var ami := a.proche()
			var rival := a.proche([], true)
			if ami == "" and rival == "":
				return {"texte": _commune(a, "avis_rien"), "icone": "ui/tribu.png", "mimique": "hausse"}
			var dit := ""
			for x in [["potin_ami", ami], ["potin_rival", rival]]:
				if x[1] != "":
					dit += (" " if dit != "" else "") + a.dire(Donnees.paroles["sujets"][x[0]]["dire"], x[1], _redites, _rng)
			return {"texte": dit, "icone": "ui/coeur.png" if ami != "" else str(conf()["humeurs"][1]), "mimique": "parle"}
		"vu":
			var v := vus(f)
			if v.is_empty():
				return {"texte": _commune(a, "vu_rien"), "icone": "ui/icone_carte.png", "mimique": "hausse"}
			var lignes: Array = v.map(func(x): return str(Donnees.paroles["communes"]["vu"][0]["t"]) % [x[0], x[1]])
			_mimer(f, "montre", v[0][2])
			return {"texte": "\n".join(lignes), "icone": "ui/icone_carte.png", "mimique": "montre", "vers": v[0][2]}
	return {}


## Ce qu'il a vraiment vu autour d'ici : [nom, direction, où].
func vus(f: Fiche) -> Array:
	var c: Dictionary = conf()["vus"]
	var ici: Vector2 = carte.position_dehors(f.n.position)
	var la := {}
	for o in carte.autour(ici, float(c["portee_u"])):
		if not ("def" in o) or not o.visible or o == f.n or o.epuise:
			continue
		var id := str(o.def["id"])
		if not c["ids"].any(func(x): return id.begins_with(x)):
			continue
		var nom: String = o.nom_affiche()
		if nom != "" and (not la.has(nom) or la[nom][2].distance_to(ici) > o.position.distance_to(ici)):
			la[nom] = [nom.left(1).to_upper() + nom.substr(1), _vers(o.position - ici, float(c["pres_u"])), o.position]
	var l: Array = la.values()
	l.sort_custom(func(a, b): return a[2].distance_to(ici) < b[2].distance_to(ici))
	return l.slice(0, int(c["n"]))


func _vers(d: Vector2, pres: float) -> String:
	if d.length() < pres:
		return Langue.t("tout près d'ici")
	if absf(d.x) > absf(d.y):
		return Langue.t("vers l'est") if d.x > 0.0 else Langue.t("vers l'ouest")
	return Langue.t("vers le sud") if d.y > 0.0 else Langue.t("vers le nord")


## Ce que le joueur a sur lui de bon à offrir, le plus nourrissant d'abord ; « » : rien.
func a_offrir() -> String:
	for id in Etat.inventaire:
		if int(Etat.inventaire[id]) > 0 and Donnees.ressources.get(id, {}).has("aliment") and not Etat.rend_malade(str(id)):
			return str(id)
	return ""


func offrir(f: Fiche) -> Dictionary:
	var id := a_offrir()
	if id == "":
		return {}
	Etat.retirer({id: 1})
	if f.ame.genre == "membre":
		Etat.appliquer_besoins({"nourriture": 12}, int(f.ame.cle.substr(1)))
	f.ame.changer_joueur(float(conf()["parler"]["lien_repas"]))
	f.ame.emouvoir(9.0)
	f.ame.questions = 0.0
	return {"texte": _commune(f.ame, "merci"), "icone": Donnees.icone_ressource(id), "mimique": "joie"}


# ------------------------------------------------------------------ sauvegarde
func vers_dict() -> Dictionary:
	var res := _gardees.duplicate()
	for c in ames:
		if ames[c].genre == "membre" or ames[c].connait_le_joueur():
			res[c] = ames[c].vers_dict()
	return res


func depuis_dict(d: Dictionary) -> void:
	_gardees = d.duplicate(true)
	ames.clear()
	corps.clear()
	scenes.clear()
