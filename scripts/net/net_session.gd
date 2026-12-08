class_name NetSession
extends Node
## Çok oyunculu maç (LAN ya da Steam, taşıyıcıdan bağımsız):
## - El sıkışma: sürüm aynı değilse katılım reddedilir.
## - Hareket: her oyuncu kendi hareketini yerelde simüle eder (gecikmesiz his), durumunu saniyede 30 kez
##   yayınlar; sunucu hız sınırını denetler. Rakipler 100 ms geriden yumuşak çizilir (RemotePlayer).
## - Savaş: hasar, can, ölüm ve skor sunucuda. Atış/yumruk sunucuya gider; sunucu hedefleri atan kişinin
##   gördüğü âna geri sarar (gecikme telafisi), duvar arkasını eler, hasarı dağıtır.
## - Maç: ilk 5 öldüren kazanır; 6 sn sonra skorlar sıfırlanır. Kopan oyuncunun skoru 2 dk saklanır.

signal status(text: String)
signal roster_changed
signal hit_confirmed(head: bool)
signal damaged(amount: float)
signal kill_feed(text: String)
signal kill_confirmed                     # bu oyuncu birini öldürdü
signal match_over(winner: String)
signal respawn_in(seconds: float)
signal disconnected(reason: String)

const MAX_PLAYERS := 4
const KILLS_TO_WIN := 5
const SEND_HZ := 30.0
const INTERP := RemotePlayer.INTERP
const RESPAWN := 2.0
const RESET_AFTER := 6.0
const MAX_SPEED := 70.0                     # bundan hızlı konum değişimi reddedilir (ışınlanma)
const LEFT_KEEP_MS := 120000

var main: Node                              # main.gd (player, world, arena, hud)
var transport: NetTransport
var target := ""                            # yeniden bağlanmak için son adres
var my_name := "Gladiator"
var players := {}                           # peer -> {"name", "kills", "deaths", "hp", "alive"}
var remotes := {}                           # peer -> RemotePlayer
var history := {}                           # sunucu: peer -> [[zaman, konum], ...] (son 1 sn)
var ping_ms := 0.0
var active := false
var is_host := false
var over := false
var discovery: LanDiscovery

var _offset := 0.0                          # sunucu saati - yerel saat (sn)
var _send_t := 0.0
var _ping_t := 0.0
var _left := {}                             # ad -> {"kills", "deaths", "t"}


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func server_time() -> float:
	return now() + _offset


func my_id() -> int:
	return multiplayer.get_unique_id() if active else 1


# --- Başlatma / bitirme ---------------------------------------------------------------------
func start_host(t: NetTransport, nick: String) -> bool:
	transport = t
	my_name = nick
	var peer := t.host(MAX_PLAYERS)
	if peer == null:
		status.emit(t.error)
		return false
	multiplayer.multiplayer_peer = peer
	active = true
	is_host = true
	_connect_signals()
	players[1] = _new_entry(nick)
	_spawn_me(spawn_point(0, _map_id()))
	if t.uses_lan_discovery():
		discovery = LanDiscovery.new()
		add_child(discovery)
		_update_advert()
	status.emit("Hosting %s game. Waiting for players..." % t.label())
	roster_changed.emit()
	return true


func start_join(t: NetTransport, addr: String, nick: String) -> bool:
	transport = t
	target = addr
	my_name = nick
	var peer := t.join(addr)
	if peer == null:
		status.emit(t.error)
		return false
	multiplayer.multiplayer_peer = peer
	active = true
	is_host = false
	_connect_signals()
	status.emit("Connecting to %s..." % addr)
	return true


func leave() -> void:
	if not active:
		return
	active = false
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	for id in remotes.keys():
		(remotes[id] as Node).queue_free()
	remotes.clear()
	players.clear()
	if discovery:
		discovery.stop_advertise()


func _connected() -> bool:
	var mp := multiplayer.multiplayer_peer
	return mp != null and mp.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _connect_signals() -> void:
	if multiplayer.peer_connected.is_connected(_on_peer_connected):
		return
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void:
		active = false
		disconnected.emit("Could not reach the host."))
	multiplayer.server_disconnected.connect(func() -> void:
		active = false
		disconnected.emit("Connection to the host was lost."))


func _new_entry(nick: String) -> Dictionary:
	return {"name": nick, "kills": 0, "deaths": 0, "hp": 100.0, "alive": true}


func _on_connected() -> void:
	status.emit("Connected. Joining...")
	_hello.rpc_id(1, Version.number(), my_name)


func _on_peer_connected(_id: int) -> void:
	pass                                    # oyuncu kaydı _hello ile (sürüm kontrolünden sonra)


func _on_peer_disconnected(id: int) -> void:
	if remotes.has(id):
		(remotes[id] as Node).queue_free()
		remotes.erase(id)
	if is_host and players.has(id):
		var p: Dictionary = players[id]
		_left[p["name"]] = {"kills": p["kills"], "deaths": p["deaths"], "t": Time.get_ticks_msec()}
		kill_feed.emit("%s left" % p["name"])
		players.erase(id)
		history.erase(id)
		_sync_roster()
		_update_advert()


# --- El sıkışma ve oyuncu listesi -----------------------------------------------------------------
@rpc("any_peer", "reliable")
func _hello(version: String, nick: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if version != Version.number():
		_rejected.rpc_id(id, "Version mismatch: host has v%s, you have v%s." % [Version.number(), version])
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			if active and multiplayer.multiplayer_peer:
				multiplayer.multiplayer_peer.disconnect_peer(id))
		return
	if players.size() >= MAX_PLAYERS:
		_rejected.rpc_id(id, "The game is full.")
		return
	var entry := _new_entry(_unique_name(nick))
	var back: Dictionary = _left.get(entry["name"], {})
	if not back.is_empty() and Time.get_ticks_msec() - int(back["t"]) < LEFT_KEEP_MS:
		entry["kills"] = back["kills"]               # yeniden bağlanan oyuncunun skoru geri gelir
		entry["deaths"] = back["deaths"]
	_left.erase(entry["name"])
	players[id] = entry
	_map.rpc_id(id, _map_id())                      # önce harita: katılan aynı haritayı kursun
	kill_feed.emit("%s joined" % entry["name"])
	_sync_roster()
	_respawned.rpc(id, _far_spawn(id))
	_update_advert()


func _unique_name(nick: String) -> String:
	var n := nick.strip_edges().left(16)
	if n == "":
		n = "Gladiator"
	var base := n
	var k := 2
	while players.values().any(func(p: Dictionary) -> bool: return p["name"] == n):
		n = "%s %d" % [base, k]
		k += 1
	return n


@rpc("authority", "reliable")
func _map(id: String) -> void:
	if main and main.has_method("set_map"):
		main.set_map(id, false)


@rpc("authority", "reliable")
func _rejected(reason: String) -> void:
	disconnected.emit(reason)
	leave()


func _sync_roster() -> void:
	_roster.rpc(players)
	_apply_roster(players)


@rpc("authority", "reliable")
func _roster(data: Dictionary) -> void:
	_apply_roster(data)


func _apply_roster(data: Dictionary) -> void:
	players = data.duplicate(true)
	var me := my_id()
	for id: int in players:
		if id == me:
			continue
		if not remotes.has(id):
			var r := RemotePlayer.new()
			r.peer_id = id
			r.name = "Remote_%d" % id
			main.world.add_child(r)
			remotes[id] = r
		(remotes[id] as RemotePlayer).set_nick(players[id]["name"])
	for id: int in remotes.keys():
		if not players.has(id):
			(remotes[id] as Node).queue_free()
			remotes.erase(id)
	if players.has(me):
		main.player.health.hp = float(players[me]["hp"])
	roster_changed.emit()


func _update_advert() -> void:
	if discovery and is_host:
		discovery.advertise({"n": my_name, "v": Version.number(), "c": players.size(), "m": MAX_PLAYERS})


# --- Durum yayını ve saat ------------------------------------------------------------------------
static func flags_of(p: Player) -> int:
	var f := 0
	if p.is_on_floor():
		f |= RemotePlayer.F_FLOOR
	if p.state.sliding:
		f |= RemotePlayer.F_SLIDE
	if p.state.hook_on:
		f |= RemotePlayer.F_HOOK
	if p.state.hanging:
		f |= RemotePlayer.F_HANG
	if p.frozen:
		f |= RemotePlayer.F_DEAD
	if p.weapons and p.weapons.punch_age < 0.4:
		f |= RemotePlayer.F_KICK
	if p.weapons and p.weapons.melee_cd > float(p.weapons.shovel["cooldown"]) - 0.45:
		f |= RemotePlayer.F_SWING
	if p.state.climbing:
		f |= RemotePlayer.F_CLIMB
	if p.state.mantling:
		f |= RemotePlayer.F_MANTLE
	if p.state.wall_sliding:
		f |= RemotePlayer.F_WALL
	return f


func _physics_process(dt: float) -> void:
	if not active or main == null or main.player == null or not _connected():
		return
	var p: Player = main.player
	_send_t -= dt
	if _send_t <= 0.0 and players.has(my_id()):
		_send_t = 1.0 / SEND_HZ
		var hook: Vector3 = p.state.hook_point if p.state.hook_on else Vector3.ZERO
		_state.rpc(p.global_position, p.velocity, p.rotation.y, flags_of(p), hook)
		if is_host:
			_record(1, p.global_position)
	if not is_host:
		_ping_t -= dt
		if _ping_t <= 0.0:
			_ping_t = 1.0
			_ping.rpc_id(1, now())


@rpc("any_peer", "unreliable_ordered")
func _state(pos: Vector3, vel: Vector3, yaw: float, flags: int, hook: Vector3) -> void:
	var id := multiplayer.get_remote_sender_id()
	if is_host:
		if not players.has(id):
			return
		var hist: Array = history.get(id, [])
		if not hist.is_empty() and not _plausible(hist[hist.size() - 1], now(), pos):
			return                                   # ışınlanma: yok sayılır (yeniden doğma _respawned ile)
		_record(id, pos)
	if remotes.has(id):
		(remotes[id] as RemotePlayer).push(pos, vel, yaw, flags, hook)


## Sunucu denetimi: iki durum arasındaki hız makul mü?
static func plausible_move(last_pos: Vector3, dt: float, pos: Vector3) -> bool:
	return last_pos.distance_to(pos) <= MAX_SPEED * maxf(dt, 1.0 / SEND_HZ) + 1.0


func _plausible(last: Array, t: float, pos: Vector3) -> bool:
	return plausible_move(last[1], t - float(last[0]), pos)


func _record(id: int, pos: Vector3) -> void:
	var hist: Array = history.get(id, [])
	hist.append([now(), pos])
	while hist.size() > 2 and now() - float(hist[0][0]) > 1.0:
		hist.pop_front()
	history[id] = hist


## Geçmişte bir andaki konum (gecikme telafisi). Geçmiş yoksa null.
static func position_at(hist: Array, t: float) -> Variant:
	if hist.is_empty():
		return null
	if t <= float(hist[0][0]):
		return hist[0][1]
	for i in range(hist.size() - 1):
		var a: Array = hist[i]
		var b: Array = hist[i + 1]
		if t <= float(b[0]):
			var f := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-4)
			return (a[1] as Vector3).lerp(b[1], f)
	return hist[hist.size() - 1][1]


@rpc("any_peer", "unreliable")
func _ping(client_t: float) -> void:
	_pong.rpc_id(multiplayer.get_remote_sender_id(), client_t, now())


@rpc("authority", "unreliable")
func _pong(client_t: float, server_t: float) -> void:
	var rtt := now() - client_t
	ping_ms = lerpf(ping_ms, rtt * 1000.0, 0.3) if ping_ms > 0.0 else rtt * 1000.0
	_offset = server_t + rtt / 2.0 - now()


# --- Savaş: atış ve yumruk ------------------------------------------------------------------------
## Yerel oyuncu ateş etti (Weapons çağırır). Ateş eden ekranında rakipleri INTERP geriden görüyor.
func local_shot(origin: Vector3, dir: Vector3, weapon := 0) -> void:
	if not players.has(my_id()) or main.player.frozen:
		return
	var view_t := server_time() - INTERP
	if is_host:
		_server_shot(1, origin, dir, view_t, weapon)
	else:
		_shot.rpc_id(1, origin, dir, view_t, weapon)


func local_melee(origin: Vector3, fwd: Vector3, kind := 0) -> void:
	if not players.has(my_id()) or main.player.frozen:
		return
	var view_t := server_time() - INTERP
	if is_host:
		_server_melee(1, origin, fwd, view_t, kind)
	else:
		_melee.rpc_id(1, origin, fwd, view_t, kind)


@rpc("any_peer", "reliable")
func _shot(origin: Vector3, dir: Vector3, view_t: float, weapon: int) -> void:
	if is_host:
		_server_shot(multiplayer.get_remote_sender_id(), origin, dir, view_t, weapon)


@rpc("any_peer", "reliable")
func _melee(origin: Vector3, fwd: Vector3, view_t: float, kind: int) -> void:
	if is_host:
		_server_melee(multiplayer.get_remote_sender_id(), origin, fwd, view_t, kind)


# --- El bombası: atan kendi oyununda simüle eder; patlayınca ev sahibine bildirir, hasara ev sahibi karar verir.
func local_grenade(origin: Vector3, vel: Vector3) -> void:
	if not players.has(my_id()):
		return
	if is_host:
		_server_grenade(1, origin, vel)
	else:
		_grenade.rpc_id(1, origin, vel)


func local_blast(pos: Vector3) -> void:
	if not players.has(my_id()):
		return
	if is_host:
		_server_blast(1, pos)
	else:
		_blast_req.rpc_id(1, pos)


@rpc("any_peer", "reliable")
func _grenade(origin: Vector3, vel: Vector3) -> void:
	if is_host:
		_server_grenade(multiplayer.get_remote_sender_id(), origin, vel)


@rpc("any_peer", "reliable")
func _blast_req(pos: Vector3) -> void:
	if is_host:
		_server_blast(multiplayer.get_remote_sender_id(), pos)


## Görüntü: herkes uçan bombayı görsün (atan hariç; onda gerçeği var).
func _server_grenade(thrower: int, origin: Vector3, vel: Vector3) -> void:
	if not players.has(thrower) or vel.length() > 60.0:
		return
	_grenade_fx.rpc(thrower, origin, vel)
	_grenade_fx(thrower, origin, vel)


@rpc("authority", "reliable")
func _grenade_fx(thrower: int, origin: Vector3, vel: Vector3) -> void:
	if thrower != my_id() and main and main.has_method("spawn_remote_grenade"):
		main.spawn_remote_grenade(thrower, origin, vel)


## Patlama: atanın son bilinen yerine makul uzaklıktaysa yarıçaptaki rakiplere (duvar arkası değilse) hasar.
func _server_blast(thrower: int, pos: Vector3) -> void:
	if over or not players.has(thrower):
		return
	var hist: Array = history.get(thrower, [])
	if not hist.is_empty() and (hist[-1][1] as Vector3).distance_to(pos) > 45.0:
		return
	for id: int in players:
		if id == thrower or not players[id]["alive"]:
			continue
		var p: Variant = position_at(history.get(id, []), now())
		if p == null:
			continue
		var chest: Vector3 = (p as Vector3) + Vector3.UP * 1.0
		var f := Grenade.falloff(chest.distance_to(pos))
		if f <= 0.0 or _blocked(pos + Vector3.UP * 0.25, chest):
			continue
		_apply_damage(id, thrower, Grenade.DAMAGE * f, "body", Vector3.ZERO)
	_blast_fx.rpc(thrower, pos)
	_blast_fx(thrower, pos)


@rpc("authority", "reliable")
func _blast_fx(thrower: int, pos: Vector3) -> void:
	if thrower != my_id() and main and main.has_method("blast"):
		main.blast(pos, false, thrower)


## Işının küre ile ilk kesişim uzaklığı (yoksa -1).
static func ray_sphere(o: Vector3, d: Vector3, c: Vector3, r: float) -> float:
	var oc := o - c
	var b := oc.dot(d)
	var disc := b * b - (oc.dot(oc) - r * r)
	if disc < 0.0:
		return -1.0
	var t := -b - sqrt(disc)
	return t if t >= 0.0 else -1.0


## Işının dik kapsülle (iki uç noktası arası, yarıçap r) ilk kesişimi; örnekleyerek (yeterince hassas).
static func ray_capsule(o: Vector3, d: Vector3, a: Vector3, b: Vector3, r: float, max_t: float) -> float:
	var best := -1.0
	for i in 7:
		var c := a.lerp(b, i / 6.0)
		var t := ray_sphere(o, d, c, r)
		if t >= 0.0 and t <= max_t and (best < 0.0 or t < best):
			best = t
	return best


func _server_shot(shooter: int, origin: Vector3, dir: Vector3, view_t: float, weapon := 0) -> void:
	if over or not players.has(shooter) or not players[shooter]["alive"]:
		return
	if weapon < 0 or weapon >= WeaponDefs.ORDER.size():
		return
	var def: Dictionary = WeaponDefs.WEAPONS[WeaponDefs.ORDER[weapon]]
	var rng := float(def["range"])
	view_t = clampf(view_t, now() - 0.4, now())     # en fazla 400 ms geri sarılır
	dir = dir.normalized()
	var best_t := rng
	var best_id := -1
	var best_part := "body"
	for id: int in players:
		if id == shooter or not players[id]["alive"]:
			continue
		var pos: Variant = position_at(history.get(id, []), view_t)
		if pos == null:
			continue
		var p: Vector3 = pos
		var th := ray_sphere(origin, dir, p + Vector3.UP * RemotePlayer.HEAD_Y, RemotePlayer.HEAD_R)
		if th >= 0.0 and th < best_t:
			best_t = th
			best_id = id
			best_part = "head"
		var tb := ray_capsule(origin, dir, p + Vector3.UP * RemotePlayer.BODY_LO, p + Vector3.UP * RemotePlayer.BODY_HI, RemotePlayer.BODY_R, best_t)
		if tb >= 0.0 and tb < best_t:
			best_t = tb
			best_id = id
			best_part = "body"
	if best_id < 0 or _blocked(origin, origin + dir * best_t):
		return
	var dmg := float(def["damage"]) * (float(def["head_mult"]) if best_part == "head" else 1.0)
	_apply_damage(best_id, shooter, dmg, best_part, Vector3.ZERO)


## kind: 0 tekme (F), 1 kürek (V)
func _server_melee(attacker: int, origin: Vector3, fwd: Vector3, view_t: float, kind := 0) -> void:
	if over or not players.has(attacker) or not players[attacker]["alive"]:
		return
	var wid := "shovel" if kind == 1 else "knuckles"
	var def: Dictionary = WeaponDefs.WEAPONS[wid]
	view_t = clampf(view_t, now() - 0.4, now())
	for id: int in players:
		if id == attacker or not players[id]["alive"]:
			continue
		var pos: Variant = position_at(history.get(id, []), view_t)
		if pos == null:
			continue
		var chest: Vector3 = (pos as Vector3) + Vector3.UP * 1.2
		var near_pt := chest - (chest - origin).normalized() * 0.45
		if not Weapons.punch_hits(origin, fwd, near_pt, wid) or _blocked(origin, near_pt):
			continue
		var push := Vector3(fwd.x, 0, fwd.z).normalized() * float(def["knockback"]) + Vector3.UP * 3.0
		_apply_damage(id, attacker, float(def["damage"]), "body", push)


## Duvar arkası mı? (sadece arena geometrisi, katman 1)
func _blocked(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return not main.player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _apply_damage(victim: int, attacker: int, dmg: float, part: String, push: Vector3) -> void:
	var v: Dictionary = players[victim]
	v["hp"] = maxf(0.0, float(v["hp"]) - dmg)
	_hurt.rpc(victim, attacker, dmg, part, float(v["hp"]), push)
	_hurt(victim, attacker, dmg, part, float(v["hp"]), push)
	if float(v["hp"]) > 0.0:
		return
	v["alive"] = false
	v["deaths"] = int(v["deaths"]) + 1
	players[attacker]["kills"] = int(players[attacker]["kills"]) + 1
	_died.rpc(victim, attacker)
	_died(victim, attacker)
	_sync_roster()
	if int(players[attacker]["kills"]) >= KILLS_TO_WIN:
		over = true
		_over.rpc(players[attacker]["name"])
		_over(players[attacker]["name"])
		get_tree().create_timer(RESET_AFTER).timeout.connect(_server_reset)
	else:
		get_tree().create_timer(RESPAWN).timeout.connect(func() -> void:
			if active and players.has(victim):
				players[victim]["hp"] = 100.0
				players[victim]["alive"] = true
				_respawned.rpc(victim, _far_spawn(victim))
				_respawned(victim, _far_spawn(victim))
				_sync_roster())


@rpc("authority", "reliable")
func _hurt(victim: int, attacker: int, dmg: float, part: String, hp: float, push: Vector3) -> void:
	if players.has(victim):
		players[victim]["hp"] = hp
	var me := my_id()
	if victim == me:
		main.player.health.hp = hp
		damaged.emit(dmg)
		if push != Vector3.ZERO:
			main.player.state.velocity += push
			main.player.velocity = main.player.state.velocity
		main.player.shake(0.25 if part == "head" else 0.15)
	if attacker == me:
		hit_confirmed.emit(part == "head")


@rpc("authority", "reliable")
func _died(victim: int, killer: int) -> void:
	var vn: String = players[victim]["name"] if players.has(victim) else "?"
	var kn: String = players[killer]["name"] if players.has(killer) else "?"
	kill_feed.emit("%s  ✕  %s" % [kn, vn])
	if killer == my_id() and victim != killer:
		kill_confirmed.emit()
	if victim == my_id():
		main.player.frozen = true
		respawn_in.emit(RESPAWN)
	elif remotes.has(victim):
		(remotes[victim] as RemotePlayer).die()


@rpc("authority", "reliable")
func _respawned(victim: int, pos: Vector3) -> void:
	if victim == my_id():
		_spawn_me(pos)
	elif remotes.has(victim):
		(remotes[victim] as RemotePlayer).revive()


func _spawn_me(pos: Vector3) -> void:
	var p: Player = main.player
	p.frozen = false
	p.feed(null)
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.state = MoveState.new()
	p.health.hp = 100.0
	p.weapons.grenades = Weapons.GRENADES
	p.look(atan2(pos.x, pos.z), 0.0)               # arenanın ortasına bak
	p.reset_physics_interpolation()
	if is_host:
		history.erase(1)


@rpc("authority", "reliable")
func _over(winner: String) -> void:
	over = true
	match_over.emit(winner)


func _server_reset() -> void:
	if not active:
		return
	for id: int in players:
		players[id]["kills"] = 0
		players[id]["deaths"] = 0
		players[id]["hp"] = 100.0
		players[id]["alive"] = true
	_reset.rpc()
	_reset()
	var i := 0
	for id: int in players:
		_respawned.rpc(id, spawn_point(i, _map_id()))
		_respawned(id, spawn_point(i, _map_id()))
		i += 1
	_sync_roster()


@rpc("authority", "reliable")
func _reset() -> void:
	over = false
	status.emit("New round. First to %d kills wins." % KILLS_TO_WIN)


# --- Doğma noktaları ------------------------------------------------------------------------------
## Haritanın dört doğma noktası (ilk ikisi birbirinden en uzak).
static func spawn_point(i: int, map := Maps.DEFAULT) -> Vector3:
	var pts := Maps.spawns(map)
	return pts[i % pts.size()]


func _map_id() -> String:
	return String(main.map_id) if main and "map_id" in main else Maps.DEFAULT


## Diğer oyunculardan en uzak doğma noktası.
func _far_spawn(who: int) -> Vector3:
	var best := spawn_point(0, _map_id())
	var best_d := -1.0
	for i in 4:
		var s := spawn_point(i, _map_id())
		var d := INF
		for id: int in players:
			if id == who:
				continue
			var pos: Variant = position_at(history.get(id, []), now())
			if pos != null:
				d = minf(d, s.distance_to(pos))
		if d > best_d:
			best_d = d
			best = s
	return best


func score_text() -> String:
	var rows: Array = players.values()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["kills"]) > int(b["kills"]))
	var parts := []
	for p: Dictionary in rows:
		parts.append("%s  %d" % [p["name"], int(p["kills"])])
	return "   ·   ".join(parts)
