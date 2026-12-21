extends RefCounted
## Une ligne ouverte vers le service de mise en relation (protocole PeerJS, data/ensemble.json) :
## y porter un nom, écrire à un autre nom, recevoir. Rien de la partie n'y passe.

signal ouvert
signal message(m: Dictionary)
signal coupe(nom_pris: bool)            # la ligne est tombée, ou le nom est déjà porté

var nom := ""
var pret := false
var _ws: WebSocketPeer = null
var _battement := 0.0
var _pris := false


func _conf() -> Dictionary:
	return Donnees.ensemble.get("mise_en_relation", {})


func appeler(n: String, jeton: String) -> void:
	nom = n
	pret = false
	_pris = false
	_ws = WebSocketPeer.new()
	var c := _conf()
	_ws.connect_to_url("%s?key=%s&id=%s&token=%s&version=%s" % [c.get("adresse", ""), c.get("cle", ""), nom, jeton, c.get("version", "")])


func raccrocher() -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	pret = false


func dire(type: String, dst: String, contenu: Dictionary) -> void:
	if _ws != null and pret:
		_ws.send_text(JSON.stringify({"type": type, "dst": dst, "payload": contenu}))


func suivre(d: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	while _ws != null and _ws.get_available_packet_count() > 0:
		var m = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if not (m is Dictionary):
			continue
		match str(m.get("type", "")):
			"OPEN":
				pret = true
				ouvert.emit()
			"ID-TAKEN":
				_pris = true
			_:
				message.emit(m)
	if _ws == null:
		return
	if _pris or _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		raccrocher()
		coupe.emit(_pris)
	elif pret:
		_battement += d
		if _battement >= float(_conf().get("battement_s", 5.0)):
			_battement = 0.0
			_ws.send_text(JSON.stringify({"type": "HEARTBEAT"}))
