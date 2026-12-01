class_name Net
extends RefCounted
## Ağ yetkisi. KT1'de Godot'nun çevrimdışı eşi kullanılır: oyuncu kendi kendinin sunucusudur.
## KT2'de multiplayer_peer yerine LAN (ENet) ya da Steam eşi takılır; oyun kodu değişmez.
## (Autoload değil: testler autoload'suz derlenir.)

## Vuruşlara ve hasara karar verme yetkisi (sunucu) bu süreçte mi?
static func is_authority(n: Node) -> bool:
	var mp := n.multiplayer
	return mp == null or mp.multiplayer_peer == null or mp.is_server()
