class_name SteamTransport
extends NetTransport
## Steam taşıyıcısı (KT3): GodotSteam eklentisi + Steam istemcisi açıkken çalışır.
## Geliştirmede Steam'in herkese açık test uygulaması Spacewar (App ID 480) kullanılır.
## Eklenti yoksa oyun normal çalışır, menüde Steam seçeneği görünmez. (Tüm çağrılar dinamik:
## GodotSteam olmadan da derlenir.)

const APP_ID := 480
const GAME_TAG := "CombatArena"

static var _ready_state := -1               # -1 denenmedi, 0 yok, 1 hazır
static var init_message := ""


## GodotSteam yüklü ve Steam açık mı? İlk çağrıda Steam'i başlatır.
static func available() -> bool:
	if _ready_state >= 0:
		return _ready_state == 1
	_ready_state = 0
	if not Engine.has_singleton("Steam") or not ClassDB.class_exists("SteamMultiplayerPeer"):
		init_message = "GodotSteam is not installed."
		return false
	OS.set_environment("SteamAppId", str(APP_ID))
	OS.set_environment("SteamGameId", str(APP_ID))
	var steam := Engine.get_singleton("Steam")
	var res: Variant = steam.call("steamInitEx")
	var ok := false
	if res is Dictionary:
		ok = int((res as Dictionary).get("status", 1)) == 0
		init_message = str((res as Dictionary).get("verbal", ""))
	else:
		ok = bool(res)
	if ok:
		_ready_state = 1
		init_message = "Steam: " + str(steam.call("getPersonaName"))
	elif init_message == "":
		init_message = "Steam is not running."
	return _ready_state == 1


static func steam() -> Object:
	return Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null


static func persona() -> String:
	return str(steam().call("getPersonaName")) if available() else ""


func label() -> String:
	return "Steam"


func host(_max_players: int) -> MultiplayerPeer:
	if not available():
		error = init_message
		return null
	var p := ClassDB.instantiate("SteamMultiplayerPeer") as MultiplayerPeer
	var e: int = p.call("create_host", 0)
	if e != OK:
		error = "Steam host failed (%s)." % error_string(e)
		return null
	return p


## target: ev sahibinin Steam kimliği (lobi sahibinden alınır).
func join(target: String) -> MultiplayerPeer:
	if not available():
		error = init_message
		return null
	var p := ClassDB.instantiate("SteamMultiplayerPeer") as MultiplayerPeer
	var e: int = p.call("create_client", int(target), 0)
	if e != OK:
		error = "Could not connect through Steam (%s)." % error_string(e)
		return null
	return p
