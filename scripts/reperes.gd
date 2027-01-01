class_name Reperes
extends Node
## Où trouver le matériau du passage d'âge (critique du 22/12 : la pierre verte restait introuvable).
## Un groupe de « rencontres » (data/carte/generation.json) peut porter un bloc « repere » :
##   "repere": {"apres": savoir, "ressource": id, "message": "…"}
## Dès que ce savoir est maîtrisé, l'exemplaire le plus proche est marqué sur la carte du monde
## (icône de la ressource) et la flèche du guide y mène, si loin qu'il soit. Épuisé, le suivant prend
## sa place. La recherche se fait territoire par territoire, un par image, pour ne pas figer le jeu.

const PAS_S := 1.0

var carte: Node
var partie: Node
var cibles: Dictionary = {}        # id du groupe -> {"pos", "cle", "ressource"}
var _attente := 0.0
var _cherche := false


func configurer(c: Node, p: Node) -> void:
	carte = c
	partie = p


static func groupes() -> Array:
	return Donnees.carte.get("rencontres", {}).get("groupes", []).filter(func(g): return g.has("repere"))


func _process(delta: float) -> void:
	_attente -= delta
	if _attente > 0.0 or _cherche or carte == null or partie == null or Etat.invite:
		return
	_attente = PAS_S
	if partie.humain == null or not is_instance_valid(partie.humain) or not carte.au_grand_air(partie.humain.position):
		return
	for g in groupes():
		if not carte.gen.sert(g):
			continue
		if Technologies.etat(str(g["repere"]["apres"])) != Technologies.MAITRISEE:
			continue
		var id := str(g["id"])
		if cibles.has(id):
			if cibles[id].is_empty() or not _epuises().has(cibles[id]["cle"]):
				continue
		_chercher(g)
		return


## Position connue la plus proche de p pour cette ressource, ou null.
func position_de(ressource: String, p: Vector2):
	var res = null
	for id in cibles:
		var c: Dictionary = cibles[id]
		if c.get("ressource", "") == ressource and (res == null or p.distance_to(c["pos"]) < p.distance_to(res)):
			res = c["pos"]
	return res


func _chercher(g: Dictionary) -> void:
	_cherche = true
	var id := str(g["id"])
	var nouveau: bool = not carte.atlas.marques.has(_cle(id)) if carte.atlas else true
	var p: Vector2 = partie.humain.position
	var trouve := {}
	# les neuf territoires alentour, puis plus loin s'il n'y a rien
	for rayon in [1, 3]:
		for t in carte.gen.territoires(g, p, rayon):
			carte.gen.morceau_du_territoire(g, t)      # gardé en mémoire par le générateur
			await get_tree().process_frame
			if not is_instance_valid(carte):
				return
		trouve = carte.gen.plus_proche(g, p, _epuises(), rayon)
		if not trouve.is_empty():
			break
	_cherche = false
	if trouve.is_empty():
		cibles[id] = {}
		return
	var res := str(g["repere"]["ressource"])
	cibles[id] = {"pos": trouve["pos"], "cle": trouve["cle"], "ressource": res}
	if carte.atlas:
		carte.atlas.marquer(_cle(id), Donnees.icone_ressource(res), trouve["pos"], true)
	if nouveau and g["repere"].has("message"):
		Etat.dire(str(g["repere"]["message"]))
		if partie.hud:
			partie.hud.montrer_la_carte(Donnees.icone_ressource(res))


static func _cle(id: String) -> String:
	return "repere:" + id


## Clés des objets de la carte épuisés pour de bon (une repousse les rend : on y retourne).
func _epuises() -> Dictionary:
	var res: Dictionary = carte.retires.duplicate()
	for cle in carte.etats:
		var e = carte.etats[cle]
		if e is Dictionary and e.get("epuise", false) and float(e.get("repousse", 0.0)) <= 0.0:
			res[cle] = true
	return res
