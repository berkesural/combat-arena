extends Node
## Oyunun kökü: harita (Spillway) + oyuncu + hedef manken + HUD + sesler.
## "-- --smoke": duman testi, "-- --shots": ekran görüntüleri,
## "-- --net-host-test" / "-- --net-join-test": iki süreçli LAN testi (CI).

## Atış sesi dengesi (dB): paket sesleri farklı yükseklikte (tabanca kısık, pompalı çok yüksek)
const FIRE_GAIN := {"luger": 2.0, "smg": 3.0, "shotgun": -6.0, "rifle": 1.0}

var world: Node3D
var _death_id := 0
var arena                           # MapKit (spawn, dummy_spot, bounds, bars)
var map_id := Maps.DEFAULT
var _scrape: AudioStreamPlayer        # duvar kayması sesi (döngü)
var player: Player
var dummy: Dummy
var bot: Bot                          # çevrimdışı yapay zekâ rakip (Settings.opponent == 1)
var score := [0, 0]
var started := false                   # "Fight"a basıldı (öncesinde bot donuk bekler)                   # [sen, rakip] (çevrimdışı düello)
var hud: Hud
var sfx: Sfx
var net: NetSession


func _ready() -> void:
	InputSetup.ensure()
	Settings.load_cfg()
	if OS.get_cmdline_user_args().has("--shots"):
		Settings.use_preset("High")     # CI yazılımsal çizer: Ultra süreyi aşıyor
	_build()
	if OS.get_cmdline_user_args().has("--smoke"):
		load("res://scripts/smoke_test.gd").run(self)
	elif OS.get_cmdline_user_args().has("--shots"):
		load("res://scripts/smoke_test.gd").screenshots(self)
	elif OS.get_cmdline_user_args().has("--net-host-test"):
		load("res://scripts/net_test.gd").host(self)
	elif OS.get_cmdline_user_args().has("--net-join-test"):
		load("res://scripts/net_test.gd").join(self)
	else:
		_warm_up_then_title()


## Açılışta bir kez: her silahı, efekti ve kancayı siyah bir yükleme ekranının arkasında birkaç kare çizdirir.
## Böylece gölgelendiriciler oyun sırasında ilk kullanımda derlenip takılmaya yol açmaz.
func _warm_up_then_title() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(Control.PRESET_CENTER)
	logo.custom_minimum_size = Vector2(360, 360)
	logo.position = -logo.custom_minimum_size / 2.0
	layer.add_child(logo)
	hud.visible = false
	var t0 := Time.get_ticks_msec()
	if player.viewmodel:
		player.viewmodel.warm_up(true)
	var cam := player.get_viewport().get_camera_3d()
	if cam:
		var front := cam.global_position - cam.global_basis.z * 3.0
		FX.tracer(world, front + cam.global_basis.x, front - cam.global_basis.x)
		FX.impact(world, front, cam.global_basis.z, false)
		FX.impact(world, front, cam.global_basis.z, true)
	if player.rope:
		player.rope.shoot()
	for i in 4:
		await get_tree().process_frame
	if player.viewmodel:
		player.viewmodel.warm_up(false)
	if player.rope:
		player.rope.hide_rope()
	print("[startup] isinma %d ms" % (Time.get_ticks_msec() - t0))
	layer.queue_free()
	_title()


## Açılış ekranı: arena arkada donuk, logo nabız gibi atar; "Fight" ile oyun başlar.
func _title() -> void:
	get_tree().paused = true
	hud.visible = false
	hud.blocked = true
	var t := TitleScreen.new()
	t.map_changed.connect(func(id: String) -> void:
		Settings.map = id
		Settings.save()
		set_map(id))
	add_child(t)
	t.start.connect(func(mode: String, target: String) -> void:
		get_tree().paused = false
		hud.visible = true
		hud.blocked = false
		_begin_match()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if mode == "host":
			go_online(true, "")
		elif mode == "join":
			go_online(false, target)
		elif mode == "steam_host":
			if go_online(true, "", SteamTransport.new()):
				steam_lobby().create(NetSession.MAX_PLAYERS)
		elif mode == "steam_join":
			go_online(false, target, SteamTransport.new()))


var _steam_lobby: SteamLobby


## Steam lobisi (gerekince oluşturulur, maç boyunca yaşar).
func steam_lobby() -> SteamLobby:
	if _steam_lobby == null:
		_steam_lobby = SteamLobby.new()
		_steam_lobby.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_steam_lobby)
	return _steam_lobby


## LAN maçı başlatır (ev sahibi ya da katılan). Kukla kalkar, HUD çok oyunculu katmanı açılır.
func go_online(host: bool, target: String, transport: NetTransport = null) -> bool:
	if net == null:
		net = NetSession.new()
		net.name = "Net"
		net.main = self
		add_child(net)
		player.weapons.net = net
		hud.online = true
		net.status.connect(func(t: String) -> void: hud.center_message(t, 3.0))
		net.kill_feed.connect(hud.add_feed)
		net.roster_changed.connect(_update_score)
		net.hit_confirmed.connect(func(head: bool) -> void:
			sfx.play("hitmark", -3.0, 0.04)
			if head:
				sfx.play("headshot", -8.0)
			hud.hit_marker(head)
			hud.hit_burst(false))
		net.kill_confirmed.connect(_on_kill)
		net.damaged.connect(func(amount: float) -> void:
			sfx.play("hit", -6.0, 0.1)
			hud.hurt_flash(amount))
		net.respawn_in.connect(func(s: float) -> void: hud.center_message("You died. Respawning...", s, Color(1.0, 0.35, 0.25)))
		net.match_over.connect(func(w: String) -> void: hud.center_message("%s wins the match!" % w, NetSession.RESET_AFTER - 1.0, UiTheme.GOLD))
		net.disconnected.connect(func(reason: String) -> void: hud.connection_lost(reason, not net.is_host and net.target != ""))
		hud.reconnect_pressed.connect(func() -> void:
			hud.hide_connection_lost()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			net.leave()
			net.start_join(net.transport if net.transport else EnetTransport.new(), net.target, Settings.player_name))
		hud.menu_pressed.connect(func() -> void:
			net.leave()
			get_tree().paused = false
			get_tree().reload_current_scene())
	if is_instance_valid(dummy):
		dummy.queue_free()
	var t: NetTransport = transport if transport else EnetTransport.new()
	var ok := net.start_host(t, Settings.player_name) if host else net.start_join(t, target, Settings.player_name)
	if not ok:
		hud.connection_lost(t.error, false)
	return ok


func _update_score() -> void:
	if net:
		hud.set_scoreboard(net.score_text(), net.ping_ms)


func _build() -> void:
	var t := Time.get_ticks_msec()
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	_build_map(Settings.map if not OS.get_cmdline_user_args().has("--smoke") and not OS.get_cmdline_user_args().has("--shots") else Maps.DEFAULT, true)
	var t_arena := Time.get_ticks_msec() - t
	player = Player.new()
	player.bars = arena.bars
	player.position = arena.spawn
	world.add_child(player)
	player.look(0.0, 0.0)
	player.add_to_group("human")
	player.hurt.connect(func(d: DamageInfo) -> void:
		sfx.play("hit", -4.0, 0.1)
		hud.hurt_flash(d.amount))
	player.died.connect(_on_player_died)
	print("[startup] harita+kukla %d ms, oyuncu+silahlar %d ms" % [t_arena, Time.get_ticks_msec() - t - t_arena])
	sfx = Sfx.new()
	add_child(sfx)
	_post()
	_map_look()
	Settings.apply_all(get_tree())
	hud = Hud.new()
	hud.player = player
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	_wire_sounds()
	_spawn_bot()


## Haritayı kurar (eskisi varsa yerine). with_dummy: antrenman mankeni (çevrimiçi değilken).
func _build_map(id: String, with_dummy: bool) -> void:
	if arena:
		world.remove_child(arena)
		arena.queue_free()
	if is_instance_valid(dummy):
		dummy.queue_free()
	map_id = id if Maps.IDS.has(id) else Maps.DEFAULT
	arena = Maps.make(map_id)
	world.add_child(arena)
	arena.build()
	if is_instance_valid(bot):
		bot.queue_free()
		bot = null
	if with_dummy and _wants_bot():
		return                                  # rakip bot: oyuncu kurulduktan sonra (_spawn_bot)
	if with_dummy:
		dummy = Dummy.new()
		dummy.position = arena.dummy_spot
		world.add_child(dummy)
		dummy.died.connect(_on_kill)


## Harita değiştir (açılış ekranından ya da ev sahibinin haritası gelince). Oyuncu yeni haritanın doğma yerine.
func set_map(id: String, with_dummy := true) -> void:
	if id == map_id and arena:
		return
	_build_map(id, with_dummy and (net == null or not net.active))
	player.bars = arena.bars
	respawn()
	player.look(0.0, 0.0)
	_map_look()
	if with_dummy:
		_spawn_bot()
	Settings.apply_all(get_tree())


## Haritanın sanat tarzı: beton haritada renkler soluk.
func _map_look() -> void:
	var post := get_tree().get_first_node_in_group("post_fx") as CanvasItem
	if post and post.material:
		(post.material as ShaderMaterial).set_shader_parameter("desat", float(Maps.DESAT.get(map_id, 0.0)))


# --- Yapay zekâ rakip (çevrimdışı düello) ---------------------------------------------------------
## "Fight": düello temiz başlar (açılıştaki ısınma sırasında olanlar sayılmaz).
func _begin_match() -> void:
	started = true
	if not is_instance_valid(bot):
		return
	respawn()
	var at := _far_spawn(player.global_position)
	bot.revive(at, BotBrain.yaw_pitch(player.global_position - at).x)
	score = [0, 0]
	_duel_score()


func _wants_bot() -> bool:
	var args := OS.get_cmdline_user_args()
	return Settings.opponent == 1 and (net == null or not net.active) and not args.has("--smoke") \
			and not args.has("--shots") and not args.has("--net-host-test") and not args.has("--net-join-test")


func _spawn_bot(force := false) -> void:
	if is_instance_valid(bot):
		bot.queue_free()
		bot = null
	if not force and not _wants_bot():
		return
	if is_instance_valid(dummy):
		dummy.queue_free()
	if arena.get_node_or_null("Nav") == null:
		NavBaker.bake(arena)
	bot = Bot.new()
	bot.bars = arena.bars
	world.add_child(bot)
	bot.brain.target = player
	var at := _far_spawn(player.global_position)
	bot.revive(at, BotBrain.yaw_pitch(player.global_position - at).x)
	bot.frozen = not started and not force               # açılış ısınması ve başlık ekranında bekler
	bot.died.connect(_on_bot_died)
	_wire_bot_sounds(bot)
	score = [0, 0]
	_duel_score()


## Oyuncudan en uzak doğma noktası.
func _far_spawn(from: Vector3) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var eye := from + Vector3.UP * 1.6
	var seen := func(sp: Vector3) -> bool:
		var q := PhysicsRayQueryParameters3D.create(eye, sp + Vector3.UP * 1.4, 1)
		return space.intersect_ray(q).is_empty()
	return pick_spawn(Maps.spawns(map_id), from, seen, arena.spawn)


## Doğma noktası: rakibin görmediği noktalar arasından en uzak; hepsi görünüyorsa en uzak.
## (Görüş hattında doğup anında vurulmak / vurmak yok.)
static func pick_spawn(spawns: Array, from: Vector3, seen: Callable, fallback: Vector3) -> Vector3:
	var best := fallback
	var bd := -1.0
	for sp: Vector3 in spawns:
		var d := sp.distance_to(from)
		if d > bd:
			bd = d
			best = sp
	# saklı nokta ancak yeterince uzaksa (en uzağın %60'ı): yakına saklı doğup pusu kurmak yok
	var best_hidden := best
	var bh := -1.0
	for sp: Vector3 in spawns:
		var d := sp.distance_to(from)
		if d > bh and d >= bd * 0.6 and d > 8.0 and not seen.call(sp):
			bh = d
			best_hidden = sp
	return best_hidden if bh > 0.0 else best


func _duel_score() -> void:
	if is_instance_valid(bot):
		hud.set_scoreboard("You  %d  —  %d  Rival" % [score[0], score[1]], 0.0)


func _on_bot_died(_d: DamageInfo) -> void:
	_on_kill()
	score[0] += 1
	_duel_score()
	hud.center_message("Rival down", 1.5, UiTheme.GOLD)
	var b := bot
	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		if is_instance_valid(b) and b == bot:
			var at := _far_spawn(player.global_position)
			b.revive(at, BotBrain.yaw_pitch(player.global_position - at).x))


func _on_player_died(_d: DamageInfo) -> void:
	if net and net.active:
		return
	score[1] += 1
	_duel_score()
	sfx.play("kill", -6.0, 0.03)
	hud.center_message("You died. Respawning...", 2.5, Color(1.0, 0.35, 0.25))
	var id := _death_id
	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		if id != _death_id or not player.frozen:
			return                            # bu arada maç yeniden başladı / harita değişti
		respawn()
		if is_instance_valid(bot):
			var far := _far_spawn(bot.global_position)
			player.global_position = far
			player.reset_physics_interpolation()
			player.look(BotBrain.yaw_pitch(bot.global_position - far).x, 0.0))


## Botun sesleri dünyada, konumundan duyulur; oyuncunun silah sesi botu uyarır.
func _wire_bot_sounds(b: Bot) -> void:
	var w := b.weapons
	w.fired.connect(func() -> void: _sfx3d("fire_" + w.current, b.aim_origin(), 2.0 + float(FIRE_GAIN.get(w.current, 0.0))))
	w.punched.connect(func(hit: bool) -> void: _sfx3d("kick" if not hit else "punch", b.aim_origin(), 0.0))
	w.swung.connect(func() -> void: _sfx3d("shovel_swing", b.aim_origin(), -2.0))
	w.shovel_hit.connect(func(hit: bool, _wall: bool) -> void:
		if hit:
			_sfx3d("shovel_hit", b.aim_origin(), 0.0))
	w.wall_bounced.connect(func() -> void: _sfx3d("kick_boost", b.global_position, 0.0))
	w.parried.connect(func(pos: Vector3) -> void: _sfx3d("parry", pos, 2.0))
	w.grenade_thrown.connect(func(g: Grenade) -> void:
		_sfx3d("grenade_throw", b.aim_origin(), -4.0)
		g.bounced.connect(func() -> void: _sfx3d("grenade_bounce", g.global_position, -6.0)))
	w.grenade_exploded.connect(func(pos: Vector3) -> void: _bot_blast(pos, b))
	b.hurt.connect(func(_d: DamageInfo) -> void:
		if randf() < 0.6:
			_sfx3d("bot_pain", b.aim_origin(), -4.0))
	b.dashed.connect(func() -> void: _sfx3d("dash", b.global_position, -2.0))
	b.step.connect(func() -> void: _sfx3d("step", b.global_position, -6.0))
	b.slid.connect(func() -> void: _sfx3d("slide", b.global_position, -4.0))
	b.grappled.connect(func(_h: bool) -> void: _sfx3d("grapple_fire", b.aim_origin(), -2.0))
	b.landed.connect(func(speed: float) -> void:
		if speed > 8.0:
			_sfx3d("land", b.global_position, clampf(-12.0 + speed * 0.4, -12.0, 4.0)))
	if not player.weapons.fired.is_connected(_on_player_fired):
		player.weapons.fired.connect(_on_player_fired)


func _on_player_fired() -> void:
	if is_instance_valid(bot):
		bot.brain.heard_shot(player.global_position)


func _sfx3d(sound: String, pos: Vector3, db: float) -> void:
	var st := Sfx.stream(sound)
	if st == null:
		return
	var p := _sfx3d_player()
	p.stream = st
	p.volume_db = db
	p.pitch_scale = randf_range(0.95, 1.05)
	p.global_position = pos
	p.play()


## Konumlu ses havuzu: her seste yeni düğüm yaratılıp silinmez; boşta olan (yoksa en eskisi) kullanılır.
const SFX3D_POOL := 16
var _sfx3d_pool: Array[AudioStreamPlayer3D] = []
var _sfx3d_next := 0


func _sfx3d_player() -> AudioStreamPlayer3D:
	_sfx3d_pool.assign(_sfx3d_pool.filter(func(x: Variant) -> bool: return is_instance_valid(x) and (x as Node).is_inside_tree()))
	for p in _sfx3d_pool:
		if not p.playing:
			return p
	if _sfx3d_pool.size() < SFX3D_POOL:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 8.0
		p.max_distance = 120.0
		world.add_child(p)
		_sfx3d_pool.append(p)
		return p
	_sfx3d_next = (_sfx3d_next + 1) % _sfx3d_pool.size()
	return _sfx3d_pool[_sfx3d_next]


## Botun bombası: oyuncuyu iter ve yaralar (görüş hattı varsa), botu sadece iter.
func _bot_blast(pos: Vector3, b: Bot) -> void:
	FX.explosion(world, pos)
	var me := player.global_position + Vector3.UP * 1.0
	var dist := me.distance_to(pos)
	sfx.play("explosion", clampf(-dist * 0.45, -20.0, 0.0), 0.06)
	player.shake(clampf(0.9 - dist * 0.03, 0.08, 0.7))
	var space := player.get_world_3d().direct_space_state
	for who: Player in [player, b]:
		if not is_instance_valid(who) or who.frozen:
			continue
		var c := who.global_position + Vector3.UP
		var f := Grenade.falloff(c.distance_to(pos))
		if f <= 0.0 or not space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.25, c, 1)).is_empty():
			continue
		who.state.velocity += (c - pos).normalized() * Grenade.PUSH * f + Vector3.UP * 6.0 * f
		who.state.slamming = false
		who.velocity = who.state.velocity
		if who == player:
			var d := DamageInfo.make(Grenade.DAMAGE * f, "body", "explosion", b)
			d.point = c
			d.dir = (c - pos).normalized()
			player.take_hit(d)


## Öldürme onayı (çevrimdışı manken ya da çevrimiçi rakip).
func _on_kill() -> void:
	sfx.play("kill", -2.0, 0.03)
	hud.kill_confirm()
	player.shake(0.3)
	player.fov_punch(-4.0)


func _wire_sounds() -> void:
	var w := player.weapons
	w.fired.connect(func() -> void:
		sfx.play("fire_" + w.current, -3.0 + float(FIRE_GAIN.get(w.current, 0.0)), 0.04)
		hud.fire_bloom())
	w.switched.connect(func(_id: String) -> void: sfx.play("draw", -8.0, 0.05))
	if player.viewmodel:
		player.viewmodel.sound.connect(func(n: String) -> void: sfx.play(n, -6.0, 0.06))
	w.punched.connect(func(hit: bool) -> void:
		sfx.play("kick", -2.0 if hit else -6.0, 0.06)
		if hit:
			sfx.play("punch", -4.0, 0.05)
		if hit:
			hud.hit_burst(true))
	w.hit_landed.connect(func(part: String) -> void:
		sfx.play("hitmark", -3.0, 0.04)
		if part == "head":
			sfx.play("headshot", -8.0)
		hud.hit_marker(part == "head")
		hud.hit_burst(false))
	w.wall_bounced.connect(func() -> void:
		sfx.play("land", -2.0, 0.1)
		sfx.play("kick_boost", -1.0, 0.06))
	player.climbed.connect(func() -> void: sfx.play("mantle", -4.0, 0.1))
	w.parried.connect(func(pos: Vector3) -> void:
		sfx.play("parry", 0.0, 0.03)
		FX.impact(world, pos, -player.cam.global_basis.z)
		hud.parry_flash())
	w.swung.connect(func() -> void: sfx.play("shovel_swing", -3.0, 0.08))
	w.shovel_hit.connect(func(hit: bool, wall: bool) -> void:
		if hit:
			sfx.play("shovel_hit", -1.0, 0.05)
			hud.hit_burst(true)
		elif wall:
			sfx.play("shovel_clang", -5.0, 0.08))
	player.dashed.connect(func() -> void: sfx.play("dash", -4.0))
	player.grappled.connect(func(hit: bool) -> void:
		sfx.play("grapple_fire", -4.0, 0.06)
		if hit:
			get_tree().create_timer(0.06).timeout.connect(func() -> void: sfx.play("grapple_hit", -3.0, 0.08)))
	player.hook_released.connect(func() -> void: sfx.play("grapple_release", -6.0, 0.08))
	player.hung.connect(func() -> void: sfx.play("land", -6.0, 0.1))
	player.mantled.connect(func() -> void: sfx.play("mantle", -5.0, 0.1))
	w.grenade_thrown.connect(func(g: Grenade) -> void:
		sfx.play("grenade_throw", -6.0, 0.08)
		g.bounced.connect(func() -> void: sfx.play("grenade_bounce", -10.0, 0.15)))
	w.grenade_exploded.connect(func(pos: Vector3) -> void: blast(pos, true, net.my_id() if net and net.active else 0))
	_scrape = AudioStreamPlayer.new()
	var ws := load("res://assets/audio/wall_slide.wav") as AudioStreamWAV
	if ws:
		ws = ws.duplicate() as AudioStreamWAV
		ws.loop_mode = AudioStreamWAV.LOOP_FORWARD
		ws.loop_begin = 0
		ws.loop_end = ws.data.size() / 2
		_scrape.stream = ws
	_scrape.volume_db = -14.0
	add_child(_scrape)
	player.wall_slide_changed.connect(func(on: bool) -> void:
		if on and _scrape.stream:
			_scrape.play()
		else:
			_scrape.stop())
	player.slid.connect(func() -> void: sfx.play("slide", -8.0))
	player.step.connect(func() -> void: sfx.play("step", -14.0, 0.15))
	player.landed.connect(func(speed: float) -> void:
		if speed > 8.0:
			sfx.play("land", clampf(-20.0 + speed * 0.4, -20.0, 0.0)))


## Patlama: görüntü + ses + sarsıntı; yakındaysan seni iter (el bombası zıplaması). mine: bomba bizimse
## hasarı biz bildiririz (çevrimdışı mankene doğrudan, çevrimiçi ev sahibine).
func blast(pos: Vector3, mine: bool, thrower := 0) -> void:
	FX.explosion(world, pos)
	for g in get_tree().get_nodes_in_group("remote_grenade_%d" % thrower):
		g.queue_free()
	var me := player.global_position + Vector3.UP * 1.0
	var dist := me.distance_to(pos)
	sfx.play("explosion", clampf(-dist * 0.45, -20.0, 0.0), 0.06)
	player.shake(clampf(0.9 - dist * 0.03, 0.08, 0.7))
	var f := Grenade.falloff(dist)
	var space := player.get_world_3d().direct_space_state
	if f > 0.0 and space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.25, me, 1)).is_empty():
		var push := (me - pos).normalized() * Grenade.PUSH * f + Vector3.UP * 6.0 * f
		player.state.velocity += push
		player.state.slamming = false
		player.velocity = player.state.velocity
	if not mine:
		return
	if net and net.active:
		net.local_blast(pos)
	elif is_instance_valid(bot) and not bot.frozen:
		var bc := bot.global_position + Vector3.UP
		var fb := Grenade.falloff(bc.distance_to(pos))
		if fb > 0.0 and space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.25, bc, 1)).is_empty():
			bot.state.velocity += (bc - pos).normalized() * Grenade.PUSH * fb + Vector3.UP * 6.0 * fb
			bot.velocity = bot.state.velocity
			var db := DamageInfo.make(Grenade.DAMAGE * fb, "body", "explosion", player)
			db.point = bc
			db.dir = (bc - pos).normalized()
			bot.take_hit(db)
			sfx.play("hitmark", -3.0, 0.04)
			hud.hit_marker(false)
			hud.hit_burst(true)
	elif is_instance_valid(dummy) and not dummy.dead:
		var c: Vector3 = dummy.aim_point() if dummy.has_method("aim_point") else dummy.global_position + Vector3.UP
		var fd := Grenade.falloff(c.distance_to(pos))
		if fd > 0.0 and space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.25, c, 1)).is_empty():
			var d := DamageInfo.make(Grenade.DAMAGE * fd, "body", "explosion", player)
			d.point = c
			d.dir = (c - pos).normalized()
			dummy.take_hit(d)
			sfx.play("hitmark", -3.0, 0.04)
			hud.hit_marker(false)
			hud.hit_burst(true)


## Çevrimiçi: rakibin attığı bomba (sadece görüntü; patlamayı ev sahibi duyurur).
func spawn_remote_grenade(thrower: int, origin: Vector3, vel: Vector3) -> void:
	var g := Grenade.new()
	g.visual_only = true
	g.owner_id = thrower
	g.add_to_group("remote_grenade_%d" % thrower)
	world.add_child(g)
	g.global_position = origin
	g.linear_velocity = vel


## Haritadan düşen: ayara göre son sağlam zemine geri ışınlanır ya da baştan doğar (bot da aynı kural).
func _physics_process(_dt: float) -> void:
	var floor_y: float = arena.bounds.position.y
	if player and not player.frozen and player.global_position.y < floor_y:
		if Settings.fall_mode == 0:
			player.teleport_back(arena.spawn)
			hud.center_message("Back on the map", 1.0, Color(0.9, 0.85, 0.7))
		else:
			respawn()
	if is_instance_valid(bot) and not bot.frozen and bot.global_position.y < floor_y:
		if Settings.fall_mode == 0:
			bot.teleport_back(_far_spawn(player.global_position))
			bot.brain._repath_t = 0.0
		else:
			var at := _far_spawn(player.global_position)
			bot.revive(at, BotBrain.yaw_pitch(player.global_position - at).x)
	if net and net.active and Engine.get_physics_frames() % 30 == 0:
		_update_score()


func respawn() -> void:
	_death_id += 1                        # bekleyen "ölünce yeniden doğ" zamanlayıcısı artık geçersiz
	player.frozen = false
	player.health.hp = player.health.max_hp
	player.feed(null)
	player.global_position = arena.spawn
	player.reset_motion()
	player.weapons.reset()
	player.reset_physics_interpolation()


## Oyuncunun içinde olması gereken alan (duman testi).
func arena_bounds() -> AABB:
	return arena.bounds


## Son işlem katmanı: 3D görüntünün üstünde, bütün arayüzün (HUD, menüler) altında
## (vinyet, gren, renk ayrımı, keskinlik). Katman -1: menüler ve başlık ekranı karartılmaz.
func _post() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -1
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/post.gdshader")
	rect.material = m
	rect.add_to_group("post_fx")
	layer.add_child(rect)
	add_child(layer)
	Settings.apply_post(get_tree())
