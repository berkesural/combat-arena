extends Node
## Oyunun kökü: harita (Kolezyum ya da Silo Yard) + oyuncu + hedef manken + HUD + sesler.
## "-- --smoke": duman testi, "-- --shots": ekran görüntüleri,
## "-- --net-host-test" / "-- --net-join-test": iki süreçli LAN testi (CI).

var world: Node3D
var arena                           # ArenaBuilder ya da SiloBuilder (aynı arayüz: spawn, dummy_spot, bounds, bars)
var map_id := "colosseum"
var player: Player
var dummy: Dummy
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
	_build_map(Settings.map if not OS.get_cmdline_user_args().has("--smoke") and not OS.get_cmdline_user_args().has("--shots") else "colosseum", true)
	var t_arena := Time.get_ticks_msec() - t
	player = Player.new()
	player.bars = arena.bars
	player.position = arena.spawn
	world.add_child(player)
	player.look(0.0, 0.0)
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


## Haritayı kurar (eskisi varsa yerine). with_dummy: antrenman mankeni (çevrimiçi değilken).
func _build_map(id: String, with_dummy: bool) -> void:
	if arena:
		world.remove_child(arena)
		arena.queue_free()
	if is_instance_valid(dummy):
		dummy.queue_free()
	map_id = id if Maps.IDS.has(id) else "colosseum"
	arena = Maps.make(map_id)
	world.add_child(arena)
	arena.build()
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
	Settings.apply_all(get_tree())


## Haritanın sanat tarzı: beton haritada renkler soluk.
func _map_look() -> void:
	var post := get_tree().get_first_node_in_group("post_fx") as CanvasItem
	if post and post.material:
		(post.material as ShaderMaterial).set_shader_parameter("desat", float(Maps.DESAT.get(map_id, 0.0)))


## Öldürme onayı (çevrimdışı manken ya da çevrimiçi rakip).
func _on_kill() -> void:
	sfx.play("kill", -2.0, 0.03)
	hud.kill_confirm()
	player.shake(0.3)
	player.fov_punch(-4.0)


func _wire_sounds() -> void:
	var w := player.weapons
	w.fired.connect(func() -> void:
		sfx.play("fire_" + w.current, -3.0, 0.04)
		hud.fire_bloom())
	w.switched.connect(func(_id: String) -> void: sfx.play("draw", -8.0, 0.05))
	if player.viewmodel:
		player.viewmodel.sound.connect(func(n: String) -> void: sfx.play(n, -6.0, 0.06))
	w.punched.connect(func(hit: bool) -> void:
		sfx.play("punch", 0.0 if hit else -8.0)
		if hit:
			hud.hit_burst(true))
	w.hit_landed.connect(func(part: String) -> void:
		sfx.play("hitmark", -3.0, 0.04)
		if part == "head":
			sfx.play("headshot", -8.0)
		hud.hit_marker(part == "head")
		hud.hit_burst(false))
	w.wall_bounced.connect(func() -> void: sfx.play("land", -2.0, 0.1))
	player.dashed.connect(func() -> void: sfx.play("dash", -4.0))
	player.grappled.connect(func(hit: bool) -> void:
		sfx.play("grapple_fire", -4.0, 0.06)
		if hit:
			get_tree().create_timer(0.06).timeout.connect(func() -> void: sfx.play("grapple_hit", -3.0, 0.08)))
	player.hook_released.connect(func() -> void: sfx.play("grapple_release", -6.0, 0.08))
	player.hung.connect(func() -> void: sfx.play("land", -6.0, 0.1))
	player.mantled.connect(func() -> void: sfx.play("mantle", -5.0, 0.1))
	player.slid.connect(func() -> void: sfx.play("slide", -8.0))
	player.step.connect(func() -> void: sfx.play("step", -14.0, 0.15))
	player.landed.connect(func(speed: float) -> void:
		if speed > 8.0:
			sfx.play("land", clampf(-20.0 + speed * 0.4, -20.0, 0.0)))


## Haritadan düşen oyuncu doğma noktasına döner (güvenlik ağı).
func _physics_process(_dt: float) -> void:
	if player and player.global_position.y < arena.bounds.position.y:
		respawn()
	if net and net.active and Engine.get_physics_frames() % 30 == 0:
		_update_score()


func respawn() -> void:
	player.feed(null)
	player.global_position = arena.spawn
	player.velocity = Vector3.ZERO
	player.state = MoveState.new()
	player.reset_physics_interpolation()


## Oyuncunun içinde olması gereken alan (duman testi).
func arena_bounds() -> AABB:
	return arena.bounds


## Son işlem katmanı: 3D görüntünün üstünde, HUD'un altında (vinyet, gren, renk ayrımı, keskinlik).
func _post() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/post.gdshader")
	rect.material = m
	rect.add_to_group("post_fx")
	layer.add_child(rect)
	add_child(layer)
