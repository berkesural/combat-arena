class_name EnetTransport
extends NetTransport
## LAN taşıyıcısı: Godot'nun ENet eşi (UDP). Ev sahibi PORT'u dinler, katılan IP ile bağlanır.

var port := NetTransport.PORT


func label() -> String:
	return "LAN"


func host(max_players: int) -> MultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	var e := p.create_server(port, max_players)
	if e != OK:
		error = "Could not host on port %d (%s). Is another game already hosting?" % [port, error_string(e)]
		return null
	return p


func join(target: String) -> MultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	var e := p.create_client(target, port)
	if e != OK:
		error = "Could not connect to %s (%s)." % [target, error_string(e)]
		return null
	return p


func uses_lan_discovery() -> bool:
	return true
