class_name NetTransport
extends RefCounted
## Ağ taşıyıcısı: oyun kodu (NetSession) hangi ağdan bağlanıldığını bilmez.
## LAN: EnetTransport. Steam: SteamTransport (KT3) aynı arayüze takılır.

const PORT := 47801

var error := ""


func label() -> String:
	return "?"


## Ev sahibi eş; olmazsa null ve error dolu.
func host(_max_players: int) -> MultiplayerPeer:
	error = "not implemented"
	return null


## Katılan eş (target: IP ya da Steam kimliği); olmazsa null.
func join(_target: String) -> MultiplayerPeer:
	error = "not implemented"
	return null


## LAN'da odayı yerel ağa duyurmak anlamlı mı (Steam kendi lobisini kullanır).
func uses_lan_discovery() -> bool:
	return false
