class_name Batiment
extends Node2D
## Bâtiment générique : un objet du monde qui déclare un bloc « batiment » (data/objets/).
## Vu de dehors, on voit sa façade. Quand le membre sélectionné y entre, la façade s'efface et
## laisse voir l'intérieur et ses postes de travail (foyer, couche, établi, plus tard machines),
## qui sont des objets interactifs ordinaires, utilisables seulement de l'intérieur.
## Tout vient des données : largeur, images, postes et leur place, abri contre le froid.

var objet: Node = null             # l'objet du monde qui porte ce bâtiment
var decl: Dictionary = {}
var postes: Array = []
var ouvert := false                # le membre sélectionné est à l'intérieur
var _interieur: AnimatedSprite2D = null
var _alpha := 1.0


func configurer(o: Node) -> void:
	objet = o
	decl = o.def["batiment"]
	if decl.has("interieur"):
		_interieur = FabriqueSprites.creer(decl["interieur"])
		_interieur.z_index = -1          # derrière la façade et les postes
		add_child(_interieur)
	for p in decl.get("postes", []):
		var n: Node = o.monde.placer_poste(p["objet"], o.position.x + float(p["x"]), self)
		postes.append(n)
	_appliquer(1.0)


func largeur() -> float:
	return float(decl.get("largeur_px", 48))


func contient(x: float) -> bool:
	return abs(x - objet.position.x) <= largeur() / 2.0


func _process(delta: float) -> void:
	var h: Node = objet.monde.membre_selectionne()
	var dedans: bool = h != null and contient(h.position.x)
	if dedans != ouvert:
		ouvert = dedans
		if ouvert:
			Etat.signaler(decl.get("evenement_entree", "batiment_entre"))
	var cible := float(decl.get("facade_transparence", 0.12)) if ouvert else 1.0
	_alpha = move_toward(_alpha, cible, delta * 4.0)
	_appliquer(_alpha)


func _appliquer(a: float) -> void:
	if objet.sprite:
		objet.sprite.modulate.a = a
	# l'intérieur et ses postes ne se voient que quand la façade s'efface
	var vu := a < 0.99
	if _interieur:
		_interieur.visible = vu
	for p in postes:
		if is_instance_valid(p):
			p.visible = vu


func retirer() -> void:
	for p in postes:
		if is_instance_valid(p):
			objet.monde.retirer_objet(p)
	postes.clear()
