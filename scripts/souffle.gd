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
	await (Engine.get_main_loop() as SceneTree).process_frame
	_debut = Time.get_ticks_usec()


## Appelle f d'une traite, même au milieu d'un travail partagé (celui qui appelle ne sait pas attendre).
static func d_une_traite(f: Callable) -> Variant:
	var avant := actif
	actif = false
	var r = f.call()
	actif = avant
	return r
