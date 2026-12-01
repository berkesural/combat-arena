extends Node
## Ağ oturumu (autoload "Net"). KT1'de Godot'nun çevrimdışı eşi kullanılır: oyuncu kendi
## kendinin sunucusudur. KT2'de buraya LAN (ENet) ya da Steam eşi takılır; oyun kodu değişmez.

## Vuruşlara ve hasara karar verme yetkisi (sunucu) bu süreçte mi?
func is_authority() -> bool:
	return multiplayer.multiplayer_peer == null or multiplayer.is_server()
