class_name LanDiscovery
extends Node
## Yerel ağda oda bulma: ev sahibi saniyede bir UDP yayını (broadcast) yapar, menü dinler ve listeler.
## IP yazmaya gerek kalmaz. Paket: {"g": "CombatArena", "v": sürüm, "n": ad, "c": oyuncu, "m": en fazla}.

signal servers_changed

const PORT := 47800
const MAGIC := "CombatArena"
const EXPIRE_MS := 3500

var servers := {}                  # ip -> bilgi sözlüğü (+ "seen" ms)
var _send := PacketPeerUDP.new()
var _recv := PacketPeerUDP.new()
var _advert := {}
var _t := 0.0
var _listening := false


## Ev sahibi: info yerel ağa yayınlanır (sözlük sonradan güncellenebilir: oyuncu sayısı).
func advertise(info: Dictionary) -> void:
	_advert = info
	_send.set_broadcast_enabled(true)
	_send.set_dest_address("255.255.255.255", PORT)
	_t = 0.0


func stop_advertise() -> void:
	_advert = {}


## Menü: yayınları dinlemeye başlar. false: port kullanımda (aynı bilgisayarda başka bir liste açık).
func listen() -> bool:
	if _listening:
		return true
	_listening = _recv.bind(PORT) == OK
	return _listening


func stop_listen() -> void:
	_recv.close()
	_listening = false
	servers.clear()


static func encode(info: Dictionary) -> PackedByteArray:
	var d := info.duplicate()
	d["g"] = MAGIC
	return JSON.stringify(d).to_utf8_buffer()


## Gelen paketi çözer; bizim oyunun yayını değilse boş sözlük.
static func decode(pkt: PackedByteArray) -> Dictionary:
	var json := JSON.new()
	if json.parse(pkt.get_string_from_utf8()) != OK:
		return {}
	var v: Variant = json.data
	if v is Dictionary and (v as Dictionary).get("g", "") == MAGIC:
		return v
	return {}


func _process(dt: float) -> void:
	if not _advert.is_empty():
		_t -= dt
		if _t <= 0.0:
			_t = 1.0
			_send.put_packet(encode(_advert))
	if not _listening:
		return
	var changed := false
	while _recv.get_available_packet_count() > 0:
		var pkt := _recv.get_packet()
		var ip := _recv.get_packet_ip()
		var d := decode(pkt)
		if d.is_empty():
			continue
		d["seen"] = Time.get_ticks_msec()
		changed = changed or not servers.has(ip)
		servers[ip] = d
	var now := Time.get_ticks_msec()
	for ip: String in servers.keys():
		if now - int(servers[ip]["seen"]) > EXPIRE_MS:
			servers.erase(ip)
			changed = true
	if changed:
		servers_changed.emit()


func _exit_tree() -> void:
	_send.close()
	_recv.close()
