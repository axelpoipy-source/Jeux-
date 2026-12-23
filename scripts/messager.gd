extends RefCounted
## Une ligne vers un service de messages public et gratuit (protocole MQTT 3.1.1 par WebSocket,
## data/ensemble.json « messagers ») : la même chose que relais.gd, par un autre chemin. PeerJS met
## parfois plusieurs minutes à répondre (constaté le 23/12) : on parle par toutes les lignes à la fois.
## Ces services sont publics : le nom d'un appareil n'y paraît que sous forme d'empreinte, et ce qu'on
## s'écrit est chiffré avec le code de la partie. Rien de la partie elle-même n'y passe.

signal ouvert
signal message(m: Dictionary)
signal coupe(nom_pris: bool)

const VEILLE := 45                      # secondes : au-delà de 1,5 fois sans nouvelles, le service raccroche

var nom := ""
var pret := false
var _adresse := ""
var _cle := PackedByteArray()
var _ws: WebSocketPeer = null
var _salue := false
var _battement := 0.0
var _recu := PackedByteArray()


func _init(adresse: String, secret: String) -> void:
	_adresse = adresse
	_cle = ("aube|" + secret).sha256_buffer()


func appeler(n: String, _jeton: String) -> void:
	nom = n
	pret = false
	_salue = false
	_battement = 0.0
	_recu = PackedByteArray()
	_ws = WebSocketPeer.new()
	_ws.supported_protocols = PackedStringArray(["mqtt"])
	if _ws.connect_to_url(_adresse) != OK:
		raccrocher()


func raccrocher() -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	pret = false


func dire(type: String, dst: String, contenu: Dictionary) -> void:
	if _ws == null or not pret:
		return
	var o := _chiffrer(JSON.stringify({"type": type, "src": nom, "payload": contenu}).to_utf8_buffer())
	_envoyer(0x30, _texte(_sujet(dst)) + o)


func suivre(d: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	var e := _ws.get_ready_state()
	if e == WebSocketPeer.STATE_CLOSED:
		raccrocher()
		coupe.emit(false)
		return
	if e != WebSocketPeer.STATE_OPEN:
		return
	if not _salue:
		_salue = true
		_envoyer(0x10, _texte("MQTT") + PackedByteArray([4, 2, 0, VEILLE]) + _texte("aube" + _alea(9).hex_encode()))
	while _ws != null and _ws.get_available_packet_count() > 0:
		_recu.append_array(_ws.get_packet())
	_decouper()
	if _ws != null and pret:
		_battement += d
		if _battement >= VEILLE / 2.0:
			_battement = 0.0
			_envoyer(0xC0, PackedByteArray())


# ------------------------------------------------------------------ MQTT
static func _texte(t: String) -> PackedByteArray:
	var o := t.to_utf8_buffer()
	return PackedByteArray([o.size() >> 8, o.size() & 255]) + o


func _envoyer(type: int, corps: PackedByteArray) -> void:
	var o := PackedByteArray([type])
	var n := corps.size()
	while true:
		o.append((n & 127) | (128 if n > 127 else 0))
		n >>= 7
		if n == 0:
			break
	_ws.send(o + corps)


## Un paquet du WebSocket peut porter un bout de message, ou plusieurs.
func _decouper() -> void:
	while _ws != null and _recu.size() >= 2:
		var n := 0
		var i := 1
		while true:
			if i >= _recu.size():
				return
			n |= (_recu[i] & 127) << (7 * (i - 1))
			i += 1
			if _recu[i - 1] < 128:
				break
			if i > 4:
				_ws.close()
				return
		if _recu.size() < i + n:
			return
		var type := _recu[0]
		var corps := _recu.slice(i, i + n)
		_recu = _recu.slice(i + n)
		_lire(type, corps)


func _lire(type: int, o: PackedByteArray) -> void:
	match type >> 4:
		2:      # bienvenue : on s'abonne à ce qui m'est adressé
			if o.size() < 2 or o[1] != 0:
				_ws.close()
				return
			_envoyer(0x82, PackedByteArray([0, 1]) + _texte(_sujet(nom)) + PackedByteArray([0]))
		9:
			pret = true
			ouvert.emit()
		3:
			if o.size() < 2:
				return
			var debut := 2 + (o[0] << 8 | o[1])
			if type & 6 != 0:
				debut += 2
			var clair := _dechiffrer(o.slice(debut))
			var m = JSON.parse_string(clair.get_string_from_utf8()) if not clair.is_empty() else null
			if m is Dictionary:
				message.emit(m)


# ------------------------------------------------------------------ secret
static func _sujet(n: String) -> String:
	return "aube-des-ages/" + n.sha256_text().left(40)


static func _alea(n: int) -> PackedByteArray:
	return Crypto.new().generate_random_bytes(n)


func _signer(o: PackedByteArray) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, _cle, o)


func _chiffrer(o: PackedByteArray) -> PackedByteArray:
	var manque := 16 - o.size() % 16
	for i in manque:
		o.append(manque)
	var iv := _alea(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _cle, iv)
	var c := iv + aes.update(o)
	aes.finish()
	return _signer(c) + c


## Vide si le message n'a pas été écrit avec le code de cette partie.
func _dechiffrer(o: PackedByteArray) -> PackedByteArray:
	if o.size() < 64 or o.size() % 16 != 0 or _signer(o.slice(32)) != o.slice(0, 32):
		return PackedByteArray()
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _cle, o.slice(32, 48))
	var c := aes.update(o.slice(48))
	aes.finish()
	var manque := c[c.size() - 1]
	return c.slice(0, c.size() - manque) if manque >= 1 and manque <= 16 else PackedByteArray()
