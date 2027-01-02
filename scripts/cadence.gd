extends Node
## Rythme des images (Axel, 23/12 : « elle saccade encore, elle donne des petits à-coups »). Dans le navigateur :
## - si l'ordinateur ne tient pas la cadence de son écran (144 images par seconde…), une image sur deux ou sur
##   trois est jouée, toujours à intervalles égaux : 72 images régulières glissent mieux que 144 en désordre ;
## - le temps écoulé vient de l'horloge de l'écran, pas du moment où le calcul de l'image a commencé.
## Réglages : data/reglages.json « cadence ». Relevé à l'écran : Réglages, « Fluidité ».

const JS := """(function(){
if(window.__cadence)return;
var natif=window.requestAnimationFrame.bind(window),reg=%s;
var C=window.__cadence={t:0,n:1,T:16.7,images:0,retards:0,pire:0,travail:0,travail_max:0};
var dernier=0,avant=0,ecarts=[],lot=[],attente=reg.remonter_s*1000,change=0,debut=0,cache=true;
function rang(a,p){var b=a.slice().sort(function(x,y){return x-y});return b[Math.min(b.length-1,Math.floor(b.length*p))];}
function juger(t){
	// lot : [écart avec l'image d'avant, durée du calcul], sur une seconde et demie
	var g=lot.map(function(x){return x[0]}),w=lot.map(function(x){return x[1]}),lim=(C.n+0.5)*C.T;
	var tard=g.filter(function(x){return x>lim}).length;
	C.images=1000*lot.length/(t-debut);C.retards=tard/lot.length;C.pire=Math.max.apply(null,g);
	C.travail=rang(w,0.5);C.travail_max=Math.max.apply(null,w);
	if(reg.active&&C.retards>reg.retards_max&&1000/(C.T*(C.n+1))>=reg.images_min){
		if(t-change<10000)attente=Math.min(attente*2,300000);     // on venait de remonter : trop tôt
		C.n++;change=t;
	}else if(C.n>1&&t-change>attente&&C.retards<0.02&&rang(w,0.95)<0.6*C.T*(C.n-1)){C.n--;change=t;}
	lot=[];debut=t;
}
window.requestAnimationFrame=function(f){return natif(function tour(t){
	if(document.hidden){cache=true;}
	if(avant>0&&!cache){
		ecarts.push(t-avant);
		if(ecarts.length>=120){C.T=Math.max(3,rang(ecarts,0.2));ecarts=[];}
	}
	avant=t;
	if(!cache&&C.n>1&&Math.round((t-dernier)/C.T)<C.n){natif(tour);return;}
	if(cache){lot=[];debut=t;dernier=t;}
	var ecart=t-dernier,a=performance.now();
	dernier=t;C.t=t;
	f(t);
	if(!cache)lot.push([ecart,performance.now()-a]);
	cache=false;
	if(t-debut>1500&&lot.length>10)juger(t);
});};
// la 3D vient de s'alléger : on retente tout de suite toutes les images de l'écran
C.relancer=function(){C.n=1;change=performance.now();attente=reg.remonter_s*1000;lot=[];debut=change;};
C.poser=function(){reg.images_min=28;};
// à chaque image, le moteur demande un état que la carte graphique connaît seule et attend sa réponse ; le
// navigateur en garde une copie, lue sans attendre
var P=window.WebGL2RenderingContext&&WebGL2RenderingContext.prototype;
if(P){var lire=P.getParameter;P.getParameter=function(p){return p===3089?this.isEnabled(p):lire.call(this,p);};}
})();"""

## La souris tenue (première personne, caméra libre) se lit sans l'accélération du système : c'est elle qui, sous Windows,
## ajoute de faux grands mouvements en arrière. Un navigateur qui ne sait pas le faire la tient comme avant.
const SOURIS := """(function(){
var P=window.Element&&Element.prototype;if(!P||!P.requestPointerLock||window.__souris)return;
window.__souris=true;var tenir=P.requestPointerLock;
P.requestPointerLock=function(){var e=this,r;
	try{r=tenir.call(e,{unadjustedMovement:true});}catch(x){return tenir.call(e);}
	if(r&&r.catch)return r.catch(function(x){if(x&&x.name==='NotSupportedError')return tenir.call(e);});
	return r;};
})();"""

## Les touches vraiment tenues, comptées par la page entière. Le jeu n'écoute que son image : la fenêtre quittée, le menu
## du navigateur ouvert par Alt, un clic à côté, et il ne savait jamais que la touche était relâchée (Axel, 2/1/2027 :
## « parfois la touche pour avancer reste bloquée »).
const TOUCHES := """(function(){
if(window.__touches)return;
var T=window.__touches={n:0,partie:0},m={};
function compter(){T.n=Object.keys(m).length;}
function tout(){m={};T.n=0;T.partie++;}
window.addEventListener('keydown',function(e){m[e.code]=1;compter();if(e.key==='Alt')e.preventDefault();},true);
window.addEventListener('keyup',function(e){delete m[e.code];compter();if(e.key==='Alt')e.preventDefault();},true);
window.addEventListener('blur',tout);
document.addEventListener('visibilitychange',function(){if(document.hidden)tout();});
})();"""

var _touches: JavaScriptObject = null
var _parties := 0
var _seul := 0                         # images de suite où le jeu croit tenir une touche que personne ne tient


## Le jeu a perdu le clavier : toute touche encore tenue est relâchée.
func lacher_les_touches() -> void:
	for action in Donnees.controles:
		if not InputMap.has_action(action) or not Input.is_action_pressed(action):
			continue
		for e in InputMap.action_get_events(action):
			if e is InputEventKey:
				var r: InputEventKey = e.duplicate()
				r.pressed = false
				Input.parse_input_event(r)


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_APPLICATION_FOCUS_OUT or quoi == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		lacher_les_touches()


func _surveiller_les_touches() -> void:
	var p := int(_touches.partie)
	if p != _parties:
		_parties = p
		lacher_les_touches()
	_seul = _seul + 1 if int(_touches.n) == 0 and ["haut", "bas", "gauche", "droite", "courir"].any(func(a): return InputMap.has_action(a) and Input.is_action_pressed(a)) else 0
	if _seul > 3:
		_seul = 0
		lacher_les_touches()


var _js: JavaScriptObject = null
var _t := 0.0
var _delta := 0.0
var _image := -1
var _lot: Array[float] = []      # hors navigateur : durées des dernières images (pour le relevé)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000         # avant tout ce qui bouge
	if OS.has_feature("web"):
		JavaScriptBridge.eval(SOURIS, true)
		JavaScriptBridge.eval(JS % JSON.stringify(Donnees.reglages.get("cadence", {})), true)
		_js = JavaScriptBridge.get_interface("__cadence")
		JavaScriptBridge.eval(TOUCHES, true)
		_touches = JavaScriptBridge.get_interface("__touches")


func _process(delta: float) -> void:
	_image = Engine.get_process_frames()
	_delta = delta
	_ordinaire = lerpf(_ordinaire, clampf(delta / maxf(0.01, Engine.time_scale), 0.004, 0.25), 0.06)
	_plafond = maxf(0.05, _ordinaire * 1.7)
	if _touches != null:
		_surveiller_les_touches()
	if _js != null:
		var t := float(_js.t)
		var d := (t - _t) / 1000.0
		if _t > 0.0 and d > 0.0 and d < 0.25:
			_delta = d * Engine.time_scale
		_t = t
	else:
		_lot.append(delta / maxf(0.01, Engine.time_scale))
		if _lot.size() > 240:
			_lot = _lot.slice(120)


## Temps à faire avancer dans cette image pour ce que suit l'œil : le personnage dirigé et la caméra.
func pas(delta: float) -> float:
	var d: float = _delta if _js != null and delta > 0.0 and _image == Engine.get_process_frames() else delta
	return minf(d, _plafond * Engine.time_scale) if en_3d else d


## En 3D, une image qui s'est fait attendre (un gel) n'envoie pas le personnage un mètre plus loin : il reprend où il en
## était. Un appareil lent, lui, garde son pas : la limite suit la durée ordinaire de ses images.
var en_3d := false
var _plafond := 0.05
var _ordinaire := 0.017


## Calcul d'une image, en ms, dans le navigateur (0 ailleurs) : s'il est court et que l'image tarde, c'est la carte
## graphique qui peine.
func calcul() -> float:
	return float(_js.travail) if _js != null else 0.0


## La vue vient de s'alléger : retenter la pleine cadence.
func relancer() -> void:
	if _js != null:
		_js.relancer()


## Même au plus léger, l'appareil ne tient pas 60 images : 30 régulières glissent mieux que 45 en désordre.
func poser() -> void:
	if _js != null:
		_js.poser()


## Ce que montre le relevé : [images par seconde, images de l'écran par seconde, part d'images en retard,
## plus longue image en ms, calcul d'une image en ms, le plus long].
func releve() -> Array:
	if _js != null:
		return [float(_js.images), 1000.0 / float(_js.T), float(_js.retards), float(_js.pire), float(_js.travail), float(_js.travail_max)]
	var l := _lot.slice(-120)
	if l.is_empty():
		return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var s := 0.0
	for x in l:
		s += x
	var moy := s / l.size()
	var calcul := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	return [1.0 / moy, DisplayServer.screen_get_refresh_rate(), float(l.filter(func(x): return x > moy * 1.5).size()) / l.size(),
		l.max() * 1000.0, calcul, calcul]
