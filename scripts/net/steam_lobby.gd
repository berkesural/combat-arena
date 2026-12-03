class_name SteamLobby
extends Node
## Steam lobileri: oda kur (herkese açık, Combat Arena etiketli), listele, katıl; arkadaş daveti Steam
## arayüzünden (Shift+Tab) çalışır. Lobi sahibi oyunun ev sahibidir; katılan, sahibin Steam kimliğine bağlanır.

signal created(lobby_id: int)
signal list_ready(lobbies: Array)            # [{id, name, players, max, version}]
signal joined(owner_steam_id: int)
signal failed(reason: String)

var lobby_id := 0


func _ready() -> void:
	var s := SteamTransport.steam()
	if s == null:
		return
	s.connect("lobby_created", _on_created)
	s.connect("lobby_match_list", _on_list)
	s.connect("lobby_joined", _on_joined)
	if s.has_signal("join_requested"):
		s.connect("join_requested", func(lid: int, _friend: int) -> void: join(lid))


func _process(_dt: float) -> void:
	var s := SteamTransport.steam()
	if s and SteamTransport.available():
		s.call("run_callbacks")


func create(max_players: int) -> void:
	SteamTransport.steam().call("createLobby", 2, max_players)     # 2 = herkese açık


func refresh() -> void:
	var s := SteamTransport.steam()
	s.call("addRequestLobbyListStringFilter", "game", SteamTransport.GAME_TAG, 0)   # 0 = eşit
	s.call("addRequestLobbyListDistanceFilter", 3)                                   # 3 = dünya çapı
	s.call("requestLobbyList")


func join(lid: int) -> void:
	SteamTransport.steam().call("joinLobby", lid)


func leave() -> void:
	if lobby_id != 0:
		SteamTransport.steam().call("leaveLobby", lobby_id)
		lobby_id = 0


func _on_created(result: int, lid: int) -> void:
	if result != 1:
		failed.emit("Could not create a Steam lobby (code %d)." % result)
		return
	lobby_id = lid
	var s := SteamTransport.steam()
	s.call("setLobbyData", lid, "game", SteamTransport.GAME_TAG)
	s.call("setLobbyData", lid, "name", "%s's arena" % SteamTransport.persona())
	s.call("setLobbyData", lid, "version", Version.number())
	s.call("setLobbyJoinable", lid, true)
	created.emit(lid)


func _on_list(lobbies: Array) -> void:
	var s := SteamTransport.steam()
	var out := []
	for lid: int in lobbies:
		out.append({"id": lid, "name": str(s.call("getLobbyData", lid, "name")),
				"version": str(s.call("getLobbyData", lid, "version")),
				"players": int(s.call("getNumLobbyMembers", lid)), "max": int(s.call("getLobbyMemberLimit", lid))})
	list_ready.emit(out)


func _on_joined(lid: int, _perm: int, _locked: bool, response: int) -> void:
	if response != 1:
		failed.emit("Could not join the lobby (code %d)." % response)
		return
	lobby_id = lid
	var s := SteamTransport.steam()
	var owner_id: int = s.call("getLobbyOwner", lid)
	if owner_id == int(s.call("getSteamID")):
		return                                   # kendi lobimiz: zaten ev sahibiyiz
	joined.emit(owner_id)
