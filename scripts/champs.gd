class_name Champs
extends Node2D
## Les champs que l'on fait soi-même (demande d'Axel, 24/12) : houe en main, on bêche la terre case par
## case, dans la forme qu'on veut (toucher, glisser le doigt, ou main tenue autour de soi) ; on y sème les
## grains du sac, ça pousse au fil des jours, on moissonne. Il n'y a plus de bâtiment « champ » à poser.
## Réglages, cultures et textes : data/champs.json. Dessins : outils/assets_champs.py. La case qu'on vise
## est un objet de la carte comme un autre (scripts/parcelle.gd).

const Parcelle := preload("res://scripts/parcelle.gd")
const COTES := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const BLOC := 8                       # un rang dessiné tient au plus sur ce nombre de cases

var carte: Node
## Case (Vector2i, 16 unités) -> {"c": culture semée ou "", "t": instant du semis (ou du bêchage), "av": la culture d'avant}
var cases: Dictionary = {}
var choix := ""                       # la graine que le joueur a choisi de semer
var poignees: Dictionary = {}         # graine -> cases que la poignée entamée peut encore semer
## Ce que le joueur a demandé de faire, case par case : l'action et les cases qui restent.
var trace := {"action": "", "cases": {}, "tenu": false}
var _doigt := Vector2.INF             # où est le doigt qui trace
var _parcelles: Dictionary = {}       # case -> parcelle visée
var _rangs: Dictionary = {}           # [bloc, rangée, rang] -> dessin
var _ages: Dictionary = {}            # case -> âge dessiné
var _dites: Dictionary = {}           # hôte : cases que les invités n'ont pas encore apprises
var _attente: Dictionary = {}         # invité : cases dont le geste est fait, l'hôte n'a pas encore répondu
var _anciens: Array = []              # ce que rendent les anciens champs qui n'étaient pas finis
var _humides: Dictionary = {}         # cases qu'un canal arrose (scripts/canaux.gd)
var _sol: TileMapLayer
var _mouille: TileMapLayer            # la même terre, foncée par l'eau
var _plan: TileMapLayer               # la terre qu'on va bêcher, en transparence
var _t := 0.0


static func conf() -> Dictionary:
	return Donnees.champs


static func texte(cle: String) -> String:
	return str(conf()["textes"][cle])


func preparer(k: Node) -> void:
	carte = k
	name = "Champs"
	_sol = _calque(-10)
	_mouille = _calque(-10)
	_mouille.modulate = Color(str(conf()["arrosage"]["teinte"]))
	_plan = _calque(-9)
	_plan.modulate.a = float(conf()["apercu_opacite"])


## La terre se dessine entre les centres des cases : le bord d'un champ s'arrondit tout seul.
func _calque(z: int) -> TileMapLayer:
	var c := TileMapLayer.new()
	c.tile_set = carte._jeu_de_tuiles(conf()["tuiles"])
	c.scale = Vector2.ONE / Donnees.ECHELLE_ART
	c.position = Vector2.ONE * carte.case_u / 2.0
	c.z_index = z
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(c)
	return c


func brancher_cycle(c: Node) -> void:
	_sol.material = c.materiau_saison
	_mouille.material = c.materiau_saison
	for r in _rangs.values():
		r.material = c.materiau_saison


# ------------------------------------------------------------------ cases et temps
func case_de(p: Vector2) -> Vector2i:
	return Vector2i((p / carte.case_u).floor())


func centre(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * carte.case_u


func rect(c: Vector2i) -> Rect2:
	return Rect2(Vector2(c) * carte.case_u, Vector2.ONE * carte.case_u)


## Temps de pousse écoulé à l'instant t : rien ne pousse aux saisons mortes. Tout se calcule de l'heure du
## jeu : rien d'autre à sauvegarder ni à dire aux invités.
static func pousse_a(t: float) -> float:
	var s: Dictionary = Donnees.saisons
	var liste: Array = s["saisons"]
	var d := float(Donnees.population["tribu"]["duree_jour_s"]) * float(s["duree_jours"])
	var x := t + float(s["saison_depart"]) * d
	var vives := liste.filter(func(q): return not (q["id"] in conf()["saisons_mortes"])).size()
	var res := floorf(x / (d * liste.size())) * vives * d
	x = fposmod(x, d * liste.size())
	for q in liste:
		if not (q["id"] in conf()["saisons_mortes"]):
			res += clampf(x, 0.0, d)
		x -= d
	return res


static func morte_saison() -> bool:
	return Etat.saison().get("id", "") in conf()["saisons_mortes"]


## Part de la pousse de cette case : 1 ou plus, c'est mûr. Toutes ne mûrissent pas le même jour.
func part(c: Vector2i) -> float:
	var e: Dictionary = cases[c]
	var h := float(hash([Etat.graine, "pousse", c]) % 1000) / 999.0 * 2.0 - 1.0
	var duree := float(conf()["pousse_jours"]) * float(Donnees.population["tribu"]["duree_jour_s"]) * (1.0 + h * float(conf()["ecart_pousse"]))
	if arrosee(c):
		duree *= float(conf()["arrosage"]["pousse"])
	if Etat.creatif:
		return (Etat.temps_jeu - float(e["t"])) / (float(conf()["pousse_creatif"]) * (1.0 + h * float(conf()["ecart_pousse"])))
	return (pousse_a(Etat.temps_jeu) - pousse_a(float(e["t"]))) / duree


## Un canal passe-t-il tout près de cette case ?
func arrosee(c: Vector2i) -> bool:
	return _humides.has(c)


## Un canal s'est rempli, vidé ou allongé : on refait le compte de ce qu'il arrose.
func eau_a_change() -> void:
	for c in cases:
		_mouiller(c)


func _mouiller(c: Vector2i) -> void:
	var oui: bool = cases.has(c) and carte.canaux != null and carte.canaux.arrose(centre(c))
	if oui == _humides.has(c):
		return
	if oui:
		_humides[c] = true
	else:
		_humides.erase(c)
	_peindre(_mouille, _humides, c)


## L'âge qui se voit : rang dans « ages », leur nombre pour du chaume, -1 pour une terre nue.
func age(c: Vector2i) -> int:
	var e: Dictionary = cases[c]
	var ages: Array = conf()["ages"]
	if str(e["c"]) == "":
		return ages.size() if str(e["av"]) != "" else -1
	var p := part(c)
	var k := 0
	while k + 1 < ages.size() and p >= float(ages[k + 1]):
		k += 1
	return k


func mure(c: Vector2i) -> bool:
	return cases.has(c) and str(cases[c]["c"]) != "" and part(c) >= 1.0


func vide(c: Vector2i) -> bool:
	return cases.has(c) and str(cases[c]["c"]) == ""


## Ce qu'on peut y faire : « becher », « semer », « moissonner », ou "" (ça pousse).
func action_de(c: Vector2i) -> String:
	if _attente.has(c):
		return ""
	if not cases.has(c):
		return "becher"
	return "semer" if vide(c) else ("moissonner" if mure(c) else "")


# ------------------------------------------------------------------ bêcher
static func houe_en_main() -> bool:
	return Etat.en_main_pour("becher") != ""


## Peut-on ouvrir la terre ici ? {"ok", "raison"}.
func bechable(c: Vector2i) -> Dictionary:
	var p := centre(c)
	if not carte.au_grand_air(p):
		return _non("dedans")
	for q in [p] + [Vector2(1, 1), Vector2(15, 1), Vector2(1, 15), Vector2(15, 15)].map(func(d): return Vector2(c) * carte.case_u + d):
		if carte.eau_a(q) != 0:
			return _non("eau")
	for k in 4:
		var s: Array = carte.sommet(c.x + (k & 1), c.y + (k >> 1))
		if carte.gen.terrains[s[0]]["id"] in conf()["terrains_interdits"]:
			return _non("terrain")
	var r := rect(c)
	if carte.cite != null and carte.cite.occupe(r) or carte.vivant != null and carte.vivant.reserve(p):
		return _non("prise")
	if Gisements.sous(carte, r) != null:
		return {"ok": false, "raison": Gisements.texte("batir")}
	for o in carte.autour(p, 90.0):
		if not o.visible or o.def.has("comportement") or o.def.get("recrue", false) or o.def.get("nomade", false):
			continue
		var bati: bool = carte.places.has(o) and carte.camp != null and not carte.camp._se_pousse(o)
		if o.rayon_solide <= 0.0 and not bati and not o.def.has("passage"):
			continue
		var pied: Rect2 = carte.camp._rect_objet(o) if carte.camp != null else Rect2(o.position - Vector2(8, 8), Vector2(16, 16))
		if bati and not carte.camp._a_plat(o):      # derrière un bâtiment, la terre est libre
			pied = Rect2(pied.position.x, pied.end.y - pied.size.y * 0.6, pied.size.x, pied.size.y * 0.6)
		if pied.intersects(r.grow(-2.0)):
			return _non("prise") if bati or o.def.has("passage") else {"ok": false, "raison": Defrichage.gene(o)}
	return {"ok": true, "raison": ""}


static func _non(cle: String) -> Dictionary:
	return {"ok": false, "raison": texte(cle)}


func becher(c: Vector2i) -> void:
	if cases.has(c) or not bechable(c)["ok"]:
		return
	_ouvrir(c, {"c": "", "t": Etat.temps_jeu, "av": ""})
	Etat.essayer("fait:becher")
	Etat.signaler("terre_bechee")


## L'herbe, les fleurs et les cailloux de la case s'en vont : la terre est nue, et rien n'y repousse.
func _ouvrir(c: Vector2i, e: Dictionary) -> void:
	for o in carte.autour(centre(c), 14.0):
		if o.rayon_solide <= 0.0 and not carte.places.has(o) and not o.def.has("comportement") and not o.def.has("aquatique") \
				and rect(c).has_point(o.position):
			carte.retirer_objet(o)
	if carte.traces != null:
		carte.traces.effacer_dans(rect(c), Donnees.camp.get("degager", {}).get("traces", []))
	if not carte.nus.has(c):
		carte._mettre_a_nu(c)
	_poser(c, e)


func _poser(c: Vector2i, e: Dictionary) -> void:
	cases[c] = e
	_change(c)


## La case redevient de l'herbe.
func oter(c: Vector2i) -> void:
	if cases.erase(c):
		_change(c)


func _change(c: Vector2i) -> void:
	_dites[c] = true
	_attente.erase(c)
	_peindre(_sol, cases, c)
	_mouiller(c)
	_age_change(c)
	# le bord d'un rang dépend de ses voisines
	for d in COTES:
		if cases.has(c + d):
			_rang_sale(c + d)


## Un bâtiment prend la place : le champ s'arrête là où il commence.
func effacer_dans(r: Rect2) -> void:
	for c in cases.keys():
		if rect(c).intersects(r):
			oter(c)


## Une culture debout dans ce rectangle ? On ne bâtit pas dessus.
func seme_dans(r: Rect2) -> bool:
	return zones(r).size() > 0


## Les cases semées qui touchent cette région (la cité n'y bâtit pas).
func zones(r: Rect2) -> Array:
	var res := []
	for c in cases:
		if str(cases[c]["c"]) != "" and rect(c).intersects(r):
			res.append(rect(c))
	return res


# ------------------------------------------------------------------ semer
static func culture(id: String) -> Dictionary:
	return conf()["cultures"].get(id, {})


## La culture que donne cette graine, "" si elle ne se sème pas.
static func culture_de(graine: String) -> String:
	for id in conf()["cultures"]:
		if graine in conf()["cultures"][id]["graines"]:
			return id
	return ""


static func connue(id: String) -> bool:
	var tech := str(culture(id).get("savoir", conf()["savoir"]))
	return Etat.creatif or Technologies.etat(tech) in [Technologies.MAITRISEE, "en_apprentissage"]


## Les graines qu'on a et qu'on sait semer, une par culture, la plus abondante d'abord.
static func graines() -> Array:
	var res := []
	for id in conf()["cultures"]:
		if not connue(id):
			continue
		for g in culture(id)["graines"]:
			if Etat.quantite(g) > 0:
				res.append(g)
				break
	res.sort_custom(func(a, b): return Etat.quantite(a) > Etat.quantite(b))
	return res


## La graine à semer : celle qu'on tient, sinon celle qu'on a choisie, sinon la plus abondante. Un
## villageois ressème ce qui poussait là. ici : la case, pour laisser le riz au bord de l'eau.
func graine(meneur := true, avant := "", ici = null) -> String:
	if meneur:
		var tenue := Etat.en_main()
		if culture_de(tenue) != "" and connue(culture_de(tenue)):
			return tenue
	var liste := graines().filter(func(g): return ici == null or au_bord(culture_de(g), ici))
	if meneur and (choix in liste or culture_de(choix) != "" and Etat.quantite(choix) > 0):
		return choix
	for g in liste:
		if avant != "" and culture_de(g) == avant:
			return g
	return str(liste[0]) if not liste.is_empty() else ""


## Cette culture a-t-elle l'eau qu'il lui faut sur cette case (« pres_d_eau_u ») : une eau douce proche, ou un canal ?
func au_bord(id: String, c: Vector2i) -> bool:
	var r := float(culture(id).get("pres_d_eau_u", 0.0))
	if r <= 0.0 or Etat.creatif or arrosee(c):
		return true
	return range(12).any(func(k): return carte.eau_a(centre(c) + Vector2.from_angle(TAU * k / 12.0) * r) in [1, 3, 4] \
		or carte.eau_a(centre(c) + Vector2.from_angle(TAU * k / 12.0) * r * 0.5) in [1, 3, 4])


func peut_semer(meneur := true, avant := "", ici = null) -> Dictionary:
	if morte_saison() and not Etat.creatif:
		return _non("hiver")
	var g := graine(meneur, avant, ici)
	if g != "":
		return {"ok": true, "raison": ""} if ici == null or au_bord(culture_de(g), ici) else _non("riz")
	return _non("riz" if ici != null and graine(meneur, avant) != "" else "graine")


func semer(c: Vector2i, meneur := true) -> void:
	if not vide(c):
		return
	var avant := str(cases[c]["av"])
	if not peut_semer(meneur, avant, c)["ok"]:
		return
	var g := graine(meneur, avant, c)
	# une poignée de grains couvre plusieurs cases
	if int(poignees.get(g, 0)) <= 0:
		if not Etat.retirer({g: 1}):
			return
		poignees[g] = int(conf()["cases_par_graine"])
	poignees[g] = int(poignees[g]) - 1
	var id := culture_de(g)
	_poser(c, {"c": id, "t": Etat.temps_jeu, "av": avant})
	Etat.essayer("fait:semer")
	Etat.signaler(str(culture(id)["premier_semis"]))


# ------------------------------------------------------------------ moissonner
static func rendement(arrose := false) -> int:
	var n := int(conf()["rendement"])
	for s in conf()["rendement_selon_savoirs"]:
		if Technologies.etat(s) == Technologies.MAITRISEE:
			n = maxi(n, int(conf()["rendement_selon_savoirs"][s]))
	return n + (int(conf()["arrosage"]["grains"]) if arrose else 0)


func gain(c: Vector2i) -> Dictionary:
	return {str(culture(str(cases[c]["c"]))["recolte"]): rendement(arrosee(c))} if mure(c) else {}


func moissonner(c: Vector2i) -> void:
	if not mure(c):
		return
	var g := gain(c)
	var id := str(cases[c]["c"])
	_poser(c, {"c": "", "t": Etat.temps_jeu, "av": id})
	Etat.ajouter(g)
	Etat.dire("+ " + Donnees.texte_cout(g))
	Etat.essayer("fait:moissonner")
	Etat.signaler(str(culture(id)["recolte_faite"]))


static func duree(action: String, meneur := true, carte: Node = null) -> float:
	var d: float = conf()["durees"][action]
	if action == "becher":
		var f := 1.0
		for s in conf()["becher_selon_savoirs"]:
			if Technologies.etat(s) == Technologies.MAITRISEE:
				f = minf(f, float(conf()["becher_selon_savoirs"][s]))
		if f < 1.0 and carte != null and Elevage.trait_possible(carte):      # l'araire est tiré par une bête
			f *= float(conf()["becher_attele"])
		d *= f * float(Etat.effet_outils("becher")["duree"])
	elif action == "moissonner" and meneur:
		d *= float(Etat.effet_outils("cueillir")["duree"])
	return d if meneur else d * float(conf()["durees"]["villageois"])


# ------------------------------------------------------------------ la case qu'on vise
## La case c comme un objet de la carte, qu'on vise, où l'on va et où l'on agit ; null si rien à y faire.
func parcelle(c: Vector2i) -> Node:
	var action := action_de(c)
	if action == "":
		return null
	var o := _visee(c)
	if o == null:
		if _parcelles.size() > 60:
			_oublier_parcelles()
		o = Parcelle.new()
		o.case = c
		_parcelles[c] = o
		carte.objets.add_child(o)
		o.preparer(carte, action)
	elif o.action != action:
		o.preparer(carte, action)
	return o


## La parcelle de cette case si on la vise déjà, sinon null (un geste fini la libère).
func _visee(c: Vector2i) -> Node:
	var o = _parcelles.get(c)
	return o if is_instance_valid(o) and not o.is_queued_for_deletion() else null


## Celles que plus personne ne vise.
func _oublier_parcelles() -> void:
	var pris := []
	for h in carte.humains():
		if is_instance_valid(h):
			pris.append(h.cible_objet)
	for c in _parcelles.keys():
		var o = _parcelles[c]
		if not is_instance_valid(o) or o.is_queued_for_deletion():
			_parcelles.erase(c)
		elif not o.selectionne and not o in pris and not (carte.camp != null and carte.camp.reservations.has(o)):
			o.queue_free()
			_parcelles.erase(c)


## Celle que désigne un invité.
func trouver(r: Dictionary) -> Node:
	var c := case_de(r["pos"])
	var o := parcelle(c)
	return o if o != null and o.def["id"] == r["id"] else null


## La case la plus proche de p (au plus r) où l'on peut faire cette action et réussir.
func proche(p: Vector2, r: float, action: String, exclus := Callable()) -> Node:
	var meilleure = null
	var note := r
	if action == "becher":
		var c0 := case_de(p)
		var k := ceili(r / carte.case_u)
		for y in range(-k, k + 1):
			for x in range(-k, k + 1):
				var c := c0 + Vector2i(x, y)
				var d := p.distance_to(centre(c))
				if d < note and action_de(c) == "becher" and bechable(c)["ok"]:
					note = d
					meilleure = c
	else:
		for c in cases:
			var d := p.distance_to(centre(c))
			if d < note and action_de(c) == action and not (exclus.is_valid() and _visee(c) != null and exclus.call(_visee(c))):
				note = d
				meilleure = c
	return parcelle(meilleure) if meilleure != null else null


## Ce que le bouton d'action ferait ici : moissonner ce qui est mûr, ou ce que dit ce qu'on tient (la houe
## bêche puis sème, une poignée de grains sème).
func a_portee(h: Node2D) -> Node:
	var r := float(h.portee) + 4.0
	var o := proche(h.position, r, "moissonner")
	if o != null:
		return o
	if (houe_en_main() or culture_de(Etat.en_main()) != "") and peut_semer()["ok"]:
		o = proche(h.position, r, "semer")
		if o != null:
			return o
	return proche(h.position, r, "becher") if houe_en_main() else null


## Le villageois à la tâche Cultiver : il moissonne ce qui est mûr, puis ressème. Il ne bêche pas : la
## forme du champ appartient au joueur.
func pour_villageois(h: Node2D, milieu: Vector2, r: float) -> Node:
	for action in ["moissonner", "semer"]:
		var meilleure = null
		var note := INF
		for c in cases:
			var q := centre(c)
			var d: float = h.position.distance_to(q)
			if d >= note or q.distance_to(milieu) > r or action_de(c) != action or trace["cases"].has(c):
				continue
			var o := _visee(c)
			if o != null:
				var res = carte.camp.reservations.get(o)
				if h.evite(o) or res != null and int(res) != h.membre_id:
					continue
			if action == "semer" and not peut_semer(false, str(cases[c]["av"]), c)["ok"]:
				continue
			note = d
			meilleure = c
		if meilleure != null:
			return parcelle(meilleure)
	return null


## La case de champ sous le doigt, si l'on peut y faire quelque chose avec ce qu'on tient.
func sous(p: Vector2) -> Node:
	var c := case_de(p)
	if not cases.has(c):
		return null
	return parcelle(c)


## Pourquoi cette case ne donne rien pour l'instant ("" si elle n'est pas d'un champ).
func pourquoi_rien(p: Vector2) -> String:
	var c := case_de(p)
	if not cases.has(c) or action_de(c) != "":
		return ""
	return texte("pousse_hiver" if morte_saison() else "pousse") % str(culture(str(cases[c]["c"]))["nom"])


# ------------------------------------------------------------------ tracer au doigt
## Le doigt se pose : début d'un tracé si l'endroit s'y prête. Vrai : c'est pour un champ.
func commencer(p: Vector2, h: Node2D) -> bool:
	var c := case_de(p)
	var action := action_de(c)
	var phrase := ""
	if action == "":
		return false
	if action == "becher":
		if not houe_en_main():
			return false
		var v := bechable(c)
		if not v["ok"]:
			# sur un arbre, un bâtiment ou l'eau, le toucher garde son sens
			if carte.objet_sous(p) != null:
				return false
			phrase = v["raison"]
	elif action == "semer":
		var v := peut_semer()
		if not v["ok"]:
			phrase = v["raison"]
	if phrase == "" and h.position.distance_to(p) > float(conf()["portee_trace"]):
		phrase = texte("loin")
	if phrase != "":
		carte.heros.partie.hud.phrase_au_point(phrase, p)
		return false
	if trace["action"] != action or trace["tenu"]:
		oublier_trace()
	trace["action"] = action
	_doigt = p
	_ajouter(c, h)
	return true


## Le doigt glisse : les cases qu'il survole s'ajoutent, sans trou.
func continuer(p: Vector2, h: Node2D) -> void:
	if _doigt == Vector2.INF:
		return
	var pinceau := float(conf()["pinceau"])
	var n := maxi(1, ceili(_doigt.distance_to(p) / 4.0))
	for i in range(1, n + 1):
		var q := _doigt.lerp(p, float(i) / n)
		var c := case_de(q)
		for y in range(-1, 2):
			for x in range(-1, 2):
				if centre(c + Vector2i(x, y)).distance_to(q) <= pinceau:
					_ajouter(c + Vector2i(x, y), h)
	_doigt = p


func lever() -> void:
	_doigt = Vector2.INF


func trace_au_doigt() -> bool:
	return _doigt != Vector2.INF


func _ajouter(c: Vector2i, h: Node2D) -> void:
	var l: Dictionary = trace["cases"]
	if l.has(c) or l.size() >= int(conf()["cases_max"]) or action_de(c) != trace["action"] \
			or h.position.distance_to(centre(c)) > float(conf()["portee_trace"]) + 16.0:
		return
	if trace["action"] == "becher" and not bechable(c)["ok"]:
		return
	l[c] = true
	_montrer(c)


func _montrer(c: Vector2i) -> void:
	if trace["action"] == "becher":
		_peindre(_plan, trace["cases"], c)
	queue_redraw()


func oublier_trace() -> void:
	trace = {"action": "", "cases": {}, "tenu": false}
	_doigt = Vector2.INF
	_plan.clear()
	queue_redraw()


func _retirer_du_trace(c: Vector2i) -> void:
	if trace["cases"].erase(c):
		_montrer(c)


## La main tenue : tout ce qui se bêche, se sème ou se moissonne autour de soi. Vrai si le champ occupe la main.
func tenir(h: Node2D) -> bool:
	if not trace["cases"].is_empty():
		return true
	for action in ["moissonner", "becher", "semer"]:
		var tient: bool = houe_en_main() or action == "semer" and culture_de(Etat.en_main()) != "" or action == "moissonner"
		if not tient or action == "semer" and not peut_semer()["ok"]:
			continue
		var r := float(conf()["rayon_moisson" if action == "moissonner" else "rayon_tenu"])
		if action == "becher":
			# le rond se fait autour de là où l'on a commencé : sans cela, on labourerait toute la prairie
			if _rond != Vector2.INF:
				continue
			_rond = h.position
		if proche(h.position, r, action, h.evite) == null:
			continue
		oublier_trace()
		trace["action"] = action
		trace["tenu"] = true
		var k := ceili(r / carte.case_u)
		var c0 := case_de(h.position)
		for y in range(-k, k + 1):
			for x in range(-k, k + 1):
				if centre(c0 + Vector2i(x, y)).distance_to(h.position) <= r:
					_ajouter(c0 + Vector2i(x, y), h)
		if not trace["cases"].is_empty():
			return true
	return houe_en_main()


var _rond := Vector2.INF


## À chaque image : le personnage passe d'une case du tracé à la suivante. S'il part ailleurs ou change
## d'outil, le reste s'oublie.
func suivre(h: Node2D, tenu: bool, dirige: bool) -> void:
	if not tenu:
		_rond = Vector2.INF
	if trace["cases"].is_empty():
		return
	var action: String = trace["action"]
	if dirige or trace["tenu"] and not tenu or action == "becher" and not houe_en_main() or h.dort() or not h.peut_travailler():
		oublier_trace()
		return
	if h.occupe() or h.cible_objet != null:
		return
	if action == "semer" and not peut_semer()["ok"]:
		carte.heros.partie.hud.phrase_au_point(peut_semer()["raison"], h.position - Vector2(0, 24))
		oublier_trace()
		return
	# la plus proche, en finissant de préférence sa rangée
	var meilleure = null
	var note := INF
	for c in trace["cases"].keys():
		var o := _visee(c)
		if action_de(c) != action or o != null and h.evite(o):
			_retirer_du_trace(c)
			continue
		var d: Vector2 = (centre(c) - h.position).abs()
		var n_ := d.x + d.y * 1.6
		if n_ < note:
			note = n_
			meilleure = c
	if meilleure == null:
		return
	var p := parcelle(meilleure)
	if not p.verifier()["ok"]:
		if p.verifier().get("trop_lourd", false):
			Etat.sac_plein.emit()
			oublier_trace()
		else:
			_retirer_du_trace(meilleure)
		return
	h.aller_agir(p)


## Un geste vient de finir sur cette case. Chez un invité, on attend la réponse de l'hôte pour la revoir.
func fait(c: Vector2i) -> void:
	_retirer_du_trace(c)
	if Etat.invite:
		_attente[c] = Etat.temps_jeu + 3.0


# ------------------------------------------------------------------ vivre
func _process(delta: float) -> void:
	_t += delta
	if _t < 0.7:
		return
	_t = 0.0
	if not _anciens.is_empty() and carte.camp != null and carte.heros != null:
		for a in _anciens:
			carte.camp._rendre(a[0], a[1])
		_anciens.clear()
	for c in _attente.keys():
		if Etat.temps_jeu > _attente[c]:
			_attente.erase(c)
	var friche := float(conf()["friche_jours"]) * float(Donnees.population["tribu"]["duree_jour_s"])
	for c in cases.keys():
		if age(c) != _ages.get(c, -2):
			_age_change(c)
		# une terre laissée à elle-même redevient de l'herbe
		if not Etat.invite and not Etat.creatif and vide(c) and pousse_a(Etat.temps_jeu) - pousse_a(float(cases[c]["t"])) > friche:
			oter(c)


# ------------------------------------------------------------------ dessin
## Les quatre tuiles qui touchent le centre de la case c, d'après l'ensemble de cases l.
func _peindre(calque: TileMapLayer, l: Dictionary, c: Vector2i) -> void:
	for y in range(c.y - 1, c.y + 1):
		for x in range(c.x - 1, c.x + 1):
			var masque := 0
			for b in 4:
				if l.has(Vector2i(x + (b & 1), y + (b >> 1))):
					masque |= 1 << b
			if masque == 0:
				calque.erase_cell(Vector2i(x, y))
			else:
				calque.set_cell(Vector2i(x, y), 0, Vector2i(masque, posmod(x, 4) + 4 * posmod(y, 4)))


func _age_change(c: Vector2i) -> void:
	if cases.has(c):
		_ages[c] = age(c)
	else:
		_ages.erase(c)
	_rang_sale(c)


func _rang_sale(c: Vector2i) -> void:
	var bloc := floori(float(c.x) / BLOC)
	var rangs: Array = conf()["rang"]["rangs"]
	var occupe := range(BLOC).any(func(i): return int(_ages.get(Vector2i(bloc * BLOC + i, c.y), -1)) >= 0)
	for k in rangs.size():
		var cle := [bloc, c.y, k]
		if not occupe:
			if _rangs.has(cle):
				_rangs[cle].queue_free()
				_rangs.erase(cle)
			continue
		if not _rangs.has(cle):
			var r := Rang.new()
			r.champs = self
			r.debut = Vector2i(bloc * BLOC, c.y)
			r.haut = k == 0
			r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			r.position = Vector2(bloc * BLOC, c.y) * carte.case_u + Vector2(0, float(rangs[k]))
			if carte.cycle != null:
				r.material = carte.cycle.materiau_saison
			carte.objets.add_child(r)
			_rangs[cle] = r
		_rangs[cle].queue_redraw()


## Les cases qu'on va semer ou moissonner : une petite marque claire.
func _draw() -> void:
	if trace["action"] == "becher":
		return
	var clair := Donnees.couleur("sable_3")
	var sombre := Donnees.couleur("nuit_1")
	sombre.a = 0.5
	for c in trace["cases"]:
		var p := centre(c)
		draw_rect(Rect2(p - Vector2(2, 1), Vector2(5, 3)), sombre)
		draw_rect(Rect2(p - Vector2(1.5, 1), Vector2(3, 2)), clair)


## Un rang de culture, trié en profondeur : on marche entre les épis, ceux de devant cachent les jambes.
class Rang extends Node2D:
	var champs: Node
	var debut := Vector2i.ZERO
	var haut := true

	func _draw() -> void:
		var r: Dictionary = Champs.conf()["rang"]
		var t := Vector2(float(r["cadre"][0]), float(r["cadre"][1]))
		var cote: float = champs.carte.case_u
		for i in Champs.BLOC:
			var c := debut + Vector2i(i, 0)
			var a := int(champs._ages.get(c, -1))
			if a < 0 or not champs.cases.has(c):
				continue
			var id := str(champs.cases[c]["c"])
			if id == "":
				id = str(champs.cases[c]["av"])
			var h := hash([c, haut, id])
			var g: bool = champs._ages.get(c + Vector2i.LEFT, -1) >= 0
			var d: bool = champs._ages.get(c + Vector2i.RIGHT, -1) >= 0
			var v: bool = champs._ages.get(c + (Vector2i.UP if haut else Vector2i.DOWN), -1) >= 0
			# au bout d'un rang, il s'arrête avant le bord ; à un coin du champ, plus tôt encore
			var bout := 3.0 if v else 6.0
			var x0 := 0.0 if g else bout
			var x1 := 0.0 if d else bout
			var glisse := float((h >> 4) % 4 - 2) if g and d else 0.0
			var p := Vector2(i * cote - (t.x - cote) / 2.0 + x0 + glisse, -float(r["pied"]) + float((h >> 7) % 3 - 1) * 0.5)
			draw_texture_rect_region(Donnees.texture(str(Champs.conf()["dessins"]) % id), Rect2(p, Vector2(t.x - x0 - x1, t.y)),
				Rect2(Vector2(((h >> 10) % int(r["allures"])) * t.x + x0, a * t.y), Vector2(t.x - x0 - x1, t.y)))


# ------------------------------------------------------------------ sauvegarde, invités
static func _ligne(c: Vector2i, e: Dictionary) -> Array:
	return [c.x, c.y, e["c"], snappedf(float(e["t"]), 0.1), e["av"]]


func vers_dict() -> Dictionary:
	return {"cases": cases.keys().map(func(c): return _ligne(c, cases[c])), "choix": choix, "poignees": poignees}


func depuis_dict(d: Dictionary) -> void:
	for l in d.get("cases", []):
		_lire(l)
	choix = str(d.get("choix", ""))
	poignees = d.get("poignees", {}).duplicate()


func _lire(l: Array) -> void:
	var c := Vector2i(int(l[0]), int(l[1]))
	if l.size() < 5:
		oter(c)
	elif (str(l[2]) == "" or not culture(str(l[2])).is_empty()) and (str(l[4]) == "" or not culture(str(l[4])).is_empty()):
		_poser(c, {"c": str(l[2]), "t": float(l[3]), "av": str(l[4])})


## Ce que les invités n'ont pas encore appris : les cases qui ont changé (sans contenu : redevenue de l'herbe).
func changements() -> Array:
	var res := []
	for c in _dites:
		res.append(_ligne(c, cases[c]) if cases.has(c) else [c.x, c.y])
	_dites.clear()
	return res


func appliquer(l: Array) -> void:
	for x in l:
		_lire(x)


# ------------------------------------------------------------------ les champs d'avant le 24/12
## Une partie d'avant : le bâtiment « champ » devient une parcelle ronde des mêmes cultures, presque mûre ;
## pas encore fini, il devient de la terre bêchée et rend ce qu'on y avait déposé. Vrai s'il en était un.
func reprendre_ancien(o: Dictionary) -> bool:
	var chantier: Dictionary = o.get("etat", {}).get("chantier", {})
	for id in conf()["anciens"]:
		var a: Dictionary = conf()["anciens"][id]
		if o["id"] != id and not (str(chantier.get("recette", "")) in a["recettes"]):
			continue
		var p := Vector2(float(o["x"]), float(o["y"]))
		if not chantier.is_empty():
			var q: Dictionary = chantier.get("depose", {}).duplicate()
			for r in chantier.get("pris", {}):
				q[r] = maxi(int(q.get(r, 0)), int(chantier["pris"][r]))
			if not q.is_empty():
				_anciens.append([q, p])
		var m := case_de(p - Vector2(0, 20))
		var rx := float(a["rayons"][0])
		var ry := float(a["rayons"][1])
		for y in range(-3, 4):
			for x in range(-3, 4):
				var c := m + Vector2i(x, y)
				var bord := float(hash([Etat.graine, "ancien", c]) % 100) / 100.0 * 0.5
				if (x / rx) * (x / rx) + (y / ry) * (y / ry) > 1.0 + bord or cases.has(c) or carte.eau_a(centre(c)) != 0:
					continue
				var culture_ici := str(a["cultures"][0 if x < 0 else 1]) if chantier.is_empty() else ""
				if not carte.nus.has(c):
					carte._mettre_a_nu(c)
				_poser(c, {"c": culture_ici, "t": Etat.temps_jeu - 0.8 * float(conf()["pousse_jours"]) * float(Donnees.population["tribu"]["duree_jour_s"]), "av": ""})
		return true
	return false


# ------------------------------------------------------------------ pour le livre et l'arbre
## D'où viennent les récoltes (scripts/pistes.gd) : ressource -> source.
static func sources() -> Dictionary:
	var res := {}
	for id in conf()["cultures"]:
		var c := culture(id)
		var entree := {"houe": 1}
		if c["graines"][0] != c["recolte"] or c["graines"].size() > 1:
			entree[c["graines"][mini(1, c["graines"].size() - 1)]] = 1
		res[c["recolte"]] = {"objet": "culture_mure", "nom": Donnees.phrase(Langue.t("champ de %s"), Langue.bas(str(c["nom"]))), "action": "transformer",
			"lieux": ["camp"], "entree": entree, "savoir": str(c.get("savoir", conf()["savoir"]))}
	return res


## Ce qu'un savoir change aux champs : les cultures qu'il ouvre, de meilleures récoltes.
static func ouvre(savoir: String) -> Array:
	return conf()["cultures"].keys().filter(func(id): return str(culture(id).get("savoir", "")) == savoir)


static func ameliore(savoir: String) -> bool:
	return conf()["rendement_selon_savoirs"].has(savoir)
