extends SceneTree
## Ölçüm simülasyonu (CI'da çalışmaz, elle): her haritada bir rakip (MAP_SKILL, varsayılan Brutal)
## basit koşan bir oyuncuya karşı SECONDS saniye oynar. Hareket ve dövüş ölçümleri yazdırılır.
## godot --headless --path . --script res://tests/sim_metrics.gd   (ortam: SKILL, SECONDS, MAPS)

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
	var skill := int(OS.get_environment("SKILL")) if OS.get_environment("SKILL") != "" else 3
	var secs := float(OS.get_environment("SECONDS")) if OS.get_environment("SECONDS") != "" else 45.0
	var maps: PackedStringArray = (OS.get_environment("MAPS") if OS.get_environment("MAPS") != "" else "silo,spillway").split(",")
	for map_id in maps:
		main.set_map(map_id)
		main._spawn_bot(true)
		var b: Bot = main.bot
		b.brain.set_skill(skill)
		var region = main.arena.get_node_or_null("Nav")
		for i in 900:
			if region and region.navigation_mesh:
				break
			await physics_frame
		var p: Player = main.player
		var m := {"frames": 0, "air": 0, "speed_sum": 0.0, "speed_max": 0.0, "dist": 0.0, "fired": 0, "hits_on_player": 0,
			"dash": 0, "slide": 0, "hook": 0, "kick": 0, "climb": 0, "hang": 0, "parried": 0, "player_deaths": 0, "bot_deaths": 0}
		b.weapons.fired.connect(func() -> void: m["fired"] += 1)
		b.dashed.connect(func() -> void: m["dash"] += 1)
		b.slid.connect(func() -> void: m["slide"] += 1)
		b.grappled.connect(func(_h: bool) -> void: m["hook"] += 1)
		b.weapons.punched.connect(func(_h: bool) -> void: m["kick"] += 1)
		b.climbed.connect(func() -> void: m["climb"] += 1)
		b.hung.connect(func() -> void: m["hang"] += 1)
		b.weapons.parried.connect(func(_pos: Vector3) -> void: m["parried"] += 1)
		p.hurt.connect(func(_d: DamageInfo) -> void: m["hits_on_player"] += 1)
		p.died.connect(func(_d: DamageInfo) -> void: m["player_deaths"] += 1)
		b.died.connect(func(_d: DamageInfo) -> void: m["bot_deaths"] += 1)
		var t := 0.0
		var last := b.global_position
		var stall := {}                    # 4 m hücre -> yavaş geçen kare (momentum kaybı / takılma yerleri)
		for i in int(60 * secs):
			t += 1.0 / 60.0
			var mv := Vector2(sin(t * 0.7), 1.0).normalized()
			var bt := PlayerInput.JUMP if int(t * 10) % 23 == 0 else 0
			p.feed(PlayerInput.make(mv, bt, t * 0.5, 0.0))
			await physics_frame
			if b.frozen:
				last = b.global_position
				continue
			var hs := Vector2(b.velocity.x, b.velocity.z).length()
			m["frames"] += 1
			m["speed_sum"] += hs
			m["speed_max"] = maxf(m["speed_max"], hs)
			if not b.is_on_floor():
				m["air"] += 1
				if OS.get_environment("AIRDBG") != "" and i % 30 == 0:
					print("AIR ", b.global_position.snapped(Vector3.ONE * 0.1), " v ", b.velocity.snapped(Vector3.ONE * 0.1), " mode ", Movement.mode(b.state, false), " wall ", b.is_on_wall(), " hook ", b.state.hook_on)
			m["dist"] += b.global_position.distance_to(last)
			if hs < 3.0 and b.is_on_floor():
				var c := Vector3i(int(floor(b.global_position.x / 4.0)) * 4, int(round(b.global_position.y)), int(floor(b.global_position.z / 4.0)) * 4)
				stall[c] = stall.get(c, 0) + 1
			last = b.global_position
		var f := maxf(1.0, float(m["frames"]))
		print("METRICS map=%s skill=%s avg_speed=%.1f max_speed=%.1f air=%.0f%% dist=%.0fm fired=%d hits=%d p_deaths=%d b_deaths=%d dash=%d slide=%d hook=%d kick=%d climb=%d hang=%d parried=%d" % [
			map_id, BotBrain.SKILLS[skill]["name"], m["speed_sum"] / f, m["speed_max"], 100.0 * m["air"] / f, m["dist"],
			m["fired"], m["hits_on_player"], m["player_deaths"], m["bot_deaths"], m["dash"], m["slide"], m["hook"], m["kick"], m["climb"], m["hang"], m["parried"]])
		var cells := stall.keys()
		cells.sort_custom(func(a, c) -> bool: return stall[a] > stall[c])
		var top := []
		for c in cells.slice(0, 5):
			top.append("%s:%.1fs" % [c, stall[c] / 60.0])
		print("STALL map=%s %s" % [map_id, ", ".join(top)])
		b.queue_free()
		main.bot = null
		await physics_frame
	quit(0)
