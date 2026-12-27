extends "res://tests/test_theatre.gd"
## Les territoires (idée 8, Axel, 26/12) : terres entre les cités, bornes, gardes, litiges, terres prises sur la carte.
## La mise en place est celle de tests/test_theatre.gd.
## Usage : godot --headless --path . -s tests/test_territoires.gd

var _etat: Node


func _essais(d: Node, cle: String) -> void:
	_etat = root.get_node("Etat")
	var t: RefCounted = d.terres
	_trouver(d, t)
	_planter(d, t)
	await _fenetres(d, t)
	_litige(d, t, cle)
	_voisins(d, t, cle)
	await _prendre(d, t, cle)
	_sauver(d, t)


func _trouver(d: Node, t: RefCounted) -> void:
	for i in 100:
		t.compter(0.0)
	var l: Dictionary = t.terres()
	print("terres : ", l.values().map(func(x): return [x["s"], x["nom"], roundi(t.lieu(x).distance_to(d.cite.centre()))]))
	verifier(l.size() >= 4, "des terres à prendre autour de la cité (%d)" % l.size())
	verifier(l.values().all(func(x): return d.cite.carte.eau_a(t.lieu(x)) == 0), "toutes au sec")
	verifier(l.values().map(func(x): return x["s"]).reduce(func(s, x): return s if x in s else s + [x], []).size() >= 2, "de plusieurs sortes")
	var avant := str(l)
	d.etat().erase("terres")
	d.etat().erase("terres_essai")
	for i in 100:
		t.compter(0.0)
	verifier(str(t.terres()) == avant, "la même graine donne les mêmes terres")


## La plus proche où l'on va à pied sec, sans pont.
func _une(d: Node, t: RefCounted, deja := []) -> String:
	var l: Array = t.de("").filter(func(k): return not k in deja)
	l.sort_custom(func(a, b): return t.lieu(t.terre(a)).distance_to(d.cite.centre()) < t.lieu(t.terre(b)).distance_to(d.cite.centre()))
	for k in l:
		d.caravanes.finir(k)
		if d.caravanes.refus(k) == "" :
			return k
	d.caravanes.finir(l[0])                       # sinon, on y jette les ponts qui manquent
	load("res://tests/aide_caravanes.gd").ouvrir_la_route(_partie, l[0])
	return l[0]


func _aller(d: Node, x: Dictionary) -> void:
	for i in 4000:
		if x.has("fait") or x["id"] == "garde" or not x in d.etat()["envois"]:
			return
		d._avancer_les_envois(1.0)


func _planter(d: Node, t: RefCounted) -> void:
	var tech := root.get_node("Technologies")
	var k: String = t.de("")[0]
	verifier(t.refus(k) != "" and not d.agir(k, "envoyer", 4), "sans le savoir des bornes, rien à planter")
	tech.etats["bornes"]["etat"] = "maitrisee"
	d.etat()["terres_eux"] = 1.0e6
	d.etat()["terres_litige"] = 1.0e6
	d.armee.accorder()
	d.armee.equiper(0, "tout", "mieux")
	k = _une(d, t)
	var s: Dictionary = _etat.cite["stock"]
	s.merge({"pierre": 30.0, "bois": 40.0}, true)
	var la: int = d.au_camp()
	verifier(t.refus(k) == "" and d.agir(k, "envoyer", 5), "on y envoie cinq hommes")
	verifier(int(s["pierre"]) == 20 and d.au_camp() == la - 5 and d.soldats() == la, "la borne coûte de la pierre, et ils ne sont plus au camp")
	verifier(d.campagne().is_empty() and not d.agir(k, "envoyer", 3), "ce n'est pas une campagne, et un seul départ à la fois")
	var x: Dictionary = t.en_route(k)
	_aller(d, x)
	verifier(t.terre(k)["a"] == "nous" and t.gardes(k) == 5 and x["id"] == "garde", "arrivés, la terre est à nous et ils la gardent")
	d.armee.accorder()
	verifier(d.armee.hommes(x["unites"]) == 5 and d.armee.hommes(d.armee.unites()) == la - 5, "leurs armes les suivent")
	d._avancer_les_envois(5000.0)
	verifier(t.gardes(k) == 5, "ils y restent")
	var id: String = t.sorte(t.terre(k))["donne"]
	var avant: float = _etat.cite["vivres"] if id == "vivres" else float(s.get(id, 0.0))
	t.compter(1.0)
	var apres: float = _etat.cite["vivres"] if id == "vivres" else float(s.get(id, 0.0))
	verifier(apres > avant + 2.0, "elle rapporte chaque jour (%s : %.1f)" % [id, apres - avant])
	d.etat()["jour"] = d.jour() + 10.0
	verifier(t.rend(k) >= float(t.sorte(t.terre(k))["par_jour"]) - 0.01, "le hameau grandi, elle rapporte tout")
	verifier(t.routes_sures() < 1.0, "les routes y gagnent en sûreté")
	verifier(t.refus(k) == "" and d.agir(k, "envoyer", 2), "on renforce la garde")
	_aller(d, t.en_route(k))
	d._avancer_les_envois(1.0)
	verifier(t.gardes(k) == 7 and d.etat()["envois"].size() == 1, "le renfort rejoint la garde")
	verifier(d.agir(k, "rappeler") and t.gardes(k) == 0 and t.terre(k)["a"] == "nous", "rappelée, la garde laisse la borne")
	for i in 4000:
		d._avancer_les_envois(1.0)
	d.armee.accorder()
	verifier(d.etat()["envois"].is_empty() and d.au_camp() == la and d.armee.hommes(d.armee.unites()) == la, "elle rentre au complet")
	s["pierre"] = 0.0
	_etat.reserve["pierre"] = 0
	verifier("ierre" in t.refus(_une(d, t)), "sans pierre, pas de borne")
	s["pierre"] = 60.0


func _fenetres(d: Node, t: RefCounted) -> void:
	var hud: Node = _partie.hud
	hud._ouvrir("voisins", null)
	await images(4)
	verifier(hud._panneau.find_child("Terres", true, false) != null, "les voisins mènent aux terres")
	hud._ouvrir("voisins", {"page": "terres"})
	await images(4)
	var liste: Node = hud._panneau.find_child("ListeTerres", true, false)
	verifier(liste is Defile and hud._panneau.size.y * hud._panneau.scale.y <= hud._taille_ecran().y, "la liste défile et tient à l'écran")
	for k in [t.de("")[0], t.de("nous")[0]]:
		hud._ouvrir("voisins", {"page": "terres", "terre": k})
		await images(4)
		verifier(hud._panneau.find_child("Envoyer", true, false) != null and hud._panneau.size.y * hud._panneau.scale.y <= hud._taille_ecran().y, "la page de %s tient à l'écran" % t.terre(k)["nom"])
	hud._ouvrir("carte", null)
	await images(4)
	var vue: Control = hud._panneau.find_children("*", "Control", true, false).filter(func(c): return c.get_script() == load("res://scripts/vue_atlas.gd"))[0]
	verifier(vue._pays != null and t.sources().size() >= 3, "la carte du monde teint les terres de chacun")
	var a_nous: String = t.de("nous")[0]
	vue._centre = t.lieu(t.terre(a_nous)) / vue.atlas.case_u
	verifier(vue.terre_a(vue.size / 2) == a_nous, "on touche la terre sur la carte")
	vue._toucher(vue.size / 2)
	await images(4)
	verifier(hud._panneau_nom == "voisins" and hud._panneau_arg.get("terre", "") == a_nous, "et sa page s'ouvre")
	(hud._panneau.find_child("Voir", true, false) as Button).pressed.emit()
	await images(6)
	verifier(hud._panneau == null and _partie.monde.regard.distance_to(t.lieu(t.terre(a_nous))) < 210.0, "on va la voir d'en haut")
	verifier(hud.vue_cite._boutons["cite"].visible and not hud.vue_cite._boutons["voisins"].visible, "la barre n'offre que ce qui se fait là")
	(hud.vue_cite._boutons["cite"] as Button).pressed.emit()
	await images(6)
	print("retour ", _partie.terre_vue, " ", _partie.monde.regard, " ", d.cite.milieu(), " ", d.cite.centre())
	verifier(_partie.terre_vue == "" and _partie.monde.regard.distance_to(d.cite.milieu()) < 60.0 and hud.vue_cite._boutons["voisins"].visible, "puis on revient à la cité")


func _litige(d: Node, t: RefCounted, cle: String) -> void:
	var v: Dictionary = d.voisin(cle)
	v.merge({"alliance": false, "vassal": false, "guerre": false, "relation": -30.0, "treve": 0.0, "guerriers_max": 20, "perdus": 0.0, "arme": 1.0}, true)
	var k: String = t.de("nous")[0]
	t.contester(k, cle)
	verifier(t.chance(t.litige()) == 0.0, "sans garde, aucune chance")
	t._disputer(1.0e4)
	verifier(t.terre(k)["a"] == cle and t.litige().is_empty(), "sans garde, la terre est perdue")
	t._planter(k, "nous")
	verifier(d.agir(k, "envoyer", 8), "huit hommes repartent")
	_aller(d, t.en_route(k))
	t.contester(k, cle)
	var p: float = t.chance(t.litige())
	verifier(p > 0.5, "huit hommes armés tiennent sans doute (%.2f)" % p)
	v["guerriers_max"] = 7                        # deux hommes seulement : l'affaire est presque sûre
	t.contester(k, cle)
	print("chance ", t.chance(t.litige()), " ", t.litige())
	var gagnes := 0
	var avant: int = d.soldats()
	for i in 12:
		if t.gardes(k) < 4:
			break
		if t.litige().is_empty():
			t.contester(k, cle)
		t._disputer(1.0e4)
		print("litige : ", t.terre(k)["a"], " ", t.gardes(k))
		if t.terre(k)["a"] == "nous":
			gagnes += 1
		else:
			break
	verifier(gagnes >= 1 and d.soldats() <= avant, "la borne tient (%d fois), non sans pertes" % gagnes)
	verifier(float(_etat.cite["population"]) > 200.0, "la cité n'en souffre guère")
	_etat.creatif = true
	d.etat()["terres_litige"] = 0.0
	d.etat()["litige"] = {}
	t.compter(0.1)
	verifier(t.litige().is_empty(), "en créatif, personne ne conteste")
	_etat.creatif = false
	d.etat()["terres_litige"] = 1.0e6


func _voisins(d: Node, t: RefCounted, cle: String) -> void:
	for k in t.de("nous"):
		if not t.garde(k).is_empty():
			d.agir(k, "rappeler")
	for i in 4000:
		d._avancer_les_envois(1.0)
	var libres: int = t.de("").size()
	for i in 12:
		t._les_voisins_prennent()
	var n: int = d.voisins().keys().reduce(func(s, v): return s + t.de(v).size(), 0)
	verifier(d.voisins().keys().all(func(v): return t.de(v).size() <= 2) and n >= 1, "les voisins en prennent aussi, deux chacun au plus (%d, sur %d libres)" % [n, libres])
	for k in t.de(cle):
		t.terre(k)["a"] = ""
	var non: float = d.guerre.accord(d.voisin(cle), cle, "terre")
	verifier(d.guerre.refus_de_paix(d.voisin(cle), "terre") != "" and non >= 0.0, "sans terre à eux, rien à céder")
	verifier(not d.actions(d.voisin(cle)).any(func(a): return a["id"] == "terre"), "ni à leur prendre")
	t._planter(t.de("")[0], cle)
	verifier(d.guerre.refus_de_paix(d.voisin(cle), "terre") == "" and t.ceder(cle) and t.de(cle).is_empty(), "à la paix, ils peuvent en céder une")


## Une terre se prend par les armes, sur la carte.
func _prendre(d: Node, t: RefCounted, cle: String) -> void:
	for k in t.de("nous"):
		t.terre(k)["a"] = ""
	var k := _une(d, t)
	t._planter(k, cle)
	var v: Dictionary = d.voisin(cle)
	v.merge({"treve": 0.0, "perdus": 0.0, "guerriers_max": 16, "stade": "village", "vassal": false, "alliance": false, "guerre": false, "mur": true}, true)
	_etat.cite["population"] = 240.0
	d.etat()["soldats"] = 24.0
	d.etat()["moral"] = 80.0
	d.armee.accorder()
	d.armee.equiper(0, "tout", "mieux")
	verifier(d.actions(v).any(func(a): return a["id"] == "terre") and d.refus(cle, "terre") == "", "on peut leur prendre une terre")
	_partie.hud._ouvrir("voisins", {"v": cle, "campagne": "terre", "terre": k})
	await images(4)
	verifier(_partie.hud._panneau.find_child("Partir", true, false) != null, "la campagne se prépare")
	_partie.hud.fermer_panneau()
	verifier(d.agir(cle, "terre", 18, {"jours": 2, "terre": k}), "l'armée part")
	var x: Dictionary = d.campagne()
	x["piege"] = false
	verifier(x["terre"] == k and v["guerre"], "vers la borne, et c'est la guerre")
	for i in 4000:
		if x.has("siege"):
			break
		d._avancer_les_envois(1.0)
	verifier(float(x["siege"]["mur"]) == 0.0, "pas de rempart autour d'une borne")
	x["siege"]["sortie"] = -1.0
	_partie.hud.commandement.ouvrir()
	await images(4)
	verifier(_partie.monde.regard.distance_to(t.lieu(t.terre(k))) < 420.0, "la vue est devant la borne")
	for i in 30:
		if d.troupe.bataille.combat == null:
			await vivre(d, 1.0)
	var c: RefCounted = d.troupe.bataille.combat
	verifier(c != null and c.camp(1).size() >= 3 and c.camp(1).size() <= 10, "sa garde l'attend (%d)" % (c.camp(1).size() if c != null else -1))
	c.ordonner(c.camp(0).map(func(h): return h["i"]), "charger")
	for i in 260:
		if x["scene"]["issue"] != "":
			break
		await vivre(d, 1.0)
	verifier(x["scene"]["issue"] == "gagne", "la bataille est gagnée (%s)" % x["scene"]["issue"])
	verifier(t.terre(k)["a"] == "nous" and t.gardes(k) >= 1, "notre borne remplace la leur, %d hommes restent" % t.gardes(k))
	verifier(d.gloire.victoire_sur(cle).is_empty(), "pas de butin à choisir pour une borne")
	var n: int = d.soldats()
	for i in 4000:
		if d.campagne().is_empty():
			break
		d._avancer_les_envois(1.0)
	d.armee.accorder()
	verifier(d.campagne().is_empty() and d.au_camp() == n - t.gardes(k) and d.armee.hommes(d.armee.unites()) == d.au_camp(), "les autres rentrent")


func _sauver(d: Node, t: RefCounted) -> void:
	var avant: Dictionary = JSON.parse_string(JSON.stringify(d.etat()["terres"]))
	d.etat()["terres"] = avant
	d.etat()["envois"] = JSON.parse_string(JSON.stringify(d.etat()["envois"]))
	d.compter(PAS)
	t.sources()
	verifier(not t.de("nous").is_empty() and t.gardes(t.de("nous")[0]) >= 1, "la partie sauvegardée garde ses terres")
