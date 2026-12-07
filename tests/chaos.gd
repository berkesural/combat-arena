extends SceneTree
## Kaos oyunu (elle, CI dışı): her haritada oyuncu rastgele girdilerle (bütün tuşlar, silah değişimi,
## bakış) bir Brutal rakibe karşı oynar. Takılma, dünyadan düşme, NaN hız, uzun süre havada kalma ve
## aşırı hız yazdırılır; motor hataları günlükte görünür.
## godot --headless --path . --script res://tests/chaos.gd   (ortam: SECONDS, MAPS, SEED)

func _initialize() -> void:
	var main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(main)
	for i in 40:
		await process_frame
	for n in root.find_children("*", "TitleScreen", true, false):
		n.queue_free()
	paused = false
	main.hud.blocked = false
	Settings.opponent = 1
	var secs := float(OS.get_environment("SECONDS")) if OS.get_environment("SECONDS") != "" else 60.0
	var maps: PackedStringArray = (OS.get_environment("MAPS") if OS.get_environment("MAPS") != "" else "colosseum,silo,spillway").split(",")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 11
	var buttons := [PlayerInput.JUMP, PlayerInput.DASH, PlayerInput.CROUCH, PlayerInput.FIRE, PlayerInput.PUNCH,
		PlayerInput.RELOAD, PlayerInput.GRAPPLE, PlayerInput.GRENADE, PlayerInput.MELEE, PlayerInput.PARRY, PlayerInput.AIM]
	for map_id in maps:
		main.set_map(map_id)
		main._spawn_bot(true)
		var region = main.arena.get_node_or_null("Nav")
		for i in 900:
			if region and region.navigation_mesh:
				break
			await physics_frame
		if main.bot:
			main.bot.brain.set_skill(3)
		var p: Player = main.player
		var issues := {}
		var still := 0
		var air := 0
		var last := p.global_position
		var held := 0
		var move := Vector2.ZERO
		var yaw := 0.0
		var pitch := 0.0
		var maxs := 0.0
		for i in int(60 * secs):
			# her 0.2–0.6 sn yeni bir niyet: hareket, bakış, basılı tuşlar
			if i % 20 == 0 or rng.randf() < 0.02:
				move = Vector2(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1)).limit_length(1.0)
				held = 0
				for b in buttons:
					if rng.randf() < (0.35 if b in [PlayerInput.FIRE, PlayerInput.GRAPPLE, PlayerInput.AIM, PlayerInput.CROUCH] else 0.12):
						held |= b
				if rng.randf() < 0.05:
					p.weapons.select(WeaponDefs.ORDER[rng.randi() % WeaponDefs.ORDER.size()])
			yaw += rng.randf_range(-0.06, 0.06)
			pitch = clampf(pitch + rng.randf_range(-0.03, 0.03), -1.2, 1.2)
			var bt := held
			if rng.randf() < 0.5:
				bt &= ~(PlayerInput.JUMP | PlayerInput.DASH | PlayerInput.PUNCH | PlayerInput.PARRY | PlayerInput.MELEE | PlayerInput.GRENADE | PlayerInput.RELOAD)
			p.feed(PlayerInput.make(move, bt, yaw, pitch))
			await physics_frame
			if p.frozen:
				still = 0
				air = 0
				last = p.global_position
				continue
			var v := p.velocity
			if not (is_finite(v.x) and is_finite(v.y) and is_finite(v.z)):
				issues["nan_velocity"] = issues.get("nan_velocity", 0) + 1
			var hs := Vector2(v.x, v.z).length()
			maxs = maxf(maxs, v.length())
			if v.length() > 80.0:
				issues["speed>80"] = issues.get("speed>80", 0) + 1
			if p.global_position.y < -30.0:
				issues["fell_out"] = issues.get("fell_out", 0) + 1
			# takılma: hareket isteniyor, yerde değil ya da yerde ama 2 sn boyunca yer değiştirmiyor
			if move.length() > 0.5 and p.global_position.distance_to(last) < 0.002 and not p.state.hanging:
				still += 1
				if still == 120:
					var k := "stuck@%s" % str(p.global_position.snapped(Vector3.ONE))
					issues[k] = issues.get(k, 0) + 1
					print("CHAOS stuck map=%s pos=%s mode=%s floor=%s wall=%s cap=%.1f" % [map_id, p.global_position.snapped(Vector3.ONE * 0.1), Movement.mode(p.state, p.is_on_floor()), p.is_on_floor(), p.is_on_wall(), p._capsule.height])
			else:
				still = 0
			if not p.is_on_floor() and not p.state.hanging and not p.state.hook_on:
				air += 1
				if air == 60 * 8:
					print("CHAOS long_air map=%s pos=%s v=%s mode=%s" % [map_id, p.global_position.snapped(Vector3.ONE * 0.1), v.snapped(Vector3.ONE * 0.1), Movement.mode(p.state, false)])
					issues["air>8s"] = issues.get("air>8s", 0) + 1
			else:
				air = 0
			last = p.global_position
		print("CHAOS map=%s max_speed=%.1f issues=%s" % [map_id, maxs, str(issues)])
		if main.bot:
			main.bot.queue_free()
			main.bot = null
		await physics_frame
	quit(0)
