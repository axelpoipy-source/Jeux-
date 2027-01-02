class_name Souffle
## Partage un long travail (la construction du monde) entre les images, pour que l'écran ne se fige jamais : le
## travail demande souvent « if Souffle.trop(): await Souffle.pause() ». Hors d'un tel moment (actif faux), rien
## n'attend jamais et le travail se fait d'une traite, comme un appel ordinaire.

static var actif := false
static var budget_ms := 4.0      # part de chaque image laissée au travail
static var _debut := 0


static func commencer(ms: float) -> void:
	actif = true
	budget_ms = ms
	_debut = Time.get_ticks_usec()


static func finir() -> void:
	actif = false


## Vrai quand la part de cette image est dépensée.
static func trop() -> bool:
	return actif and Time.get_ticks_usec() - _debut > budget_ms * 1000.0


static func pause() -> void:
	if _travail:
		await _travail.suite
		return
	await (Engine.get_main_loop() as SceneTree).process_frame
	_debut = Time.get_ticks_usec()


## Un long travail mené en pleine partie (un morceau de carte à calculer) : avancer() lui donne quelques
## millisecondes, puis tout redevient ordinaire jusqu'au prochain appel.
class Travail extends RefCounted:
	signal suite
	var fini := false
	var resultat: Variant = null
	var _f: Callable
	var _lance := false

	func _init(f: Callable) -> void:
		_f = f

	## Travaille ms millisecondes au plus ; vrai quand le résultat est là.
	func avancer(ms: float) -> bool:
		if fini:
			return true
		if _lance and suite.get_connections().is_empty():
			fini = true                          # ce qu'il bâtissait a disparu en route : sans cela il attendrait toujours, et tout le reste avec lui
			return true
		var avant := [Souffle.actif, Souffle.budget_ms, Souffle._debut, Souffle._travail]
		Souffle._travail = self
		Souffle.commencer(ms)
		if _lance:
			suite.emit()
		else:
			_lance = true
			_mener()
		Souffle.actif = avant[0]
		Souffle.budget_ms = avant[1]
		Souffle._debut = avant[2]
		Souffle._travail = avant[3]
		return fini

	func _mener() -> void:
		resultat = await _f.call()
		fini = true

	## Le résultat ne servira plus : le travail en suspens est oublié.
	func abandonner() -> void:
		for c in suite.get_connections():
			suite.disconnect(c["callable"])


static var _travail: Travail = null      # celui qui avance en ce moment


## Appelle f d'une traite, même au milieu d'un travail partagé (celui qui appelle ne sait pas attendre).
static func d_une_traite(f: Callable) -> Variant:
	var avant := actif
	actif = false
	var r = f.call()
	actif = avant
	return r
