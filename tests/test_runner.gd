extends SceneTree
## Birim testleri: godot --headless --path . --script res://tests/test_runner.gd
## Her test sonunda true döner; çalışma hatasıyla yarıda kalan test başarısız sayılır.

const DT := 1.0 / 60.0

var passed := 0
var failed := 0


func _initialize() -> void:
	var tests := [
		"test_sanity",
		"test_run_speed", "test_jump_coyote_buffer", "test_dash", "test_slide_keeps_momentum",
		"test_wall_jump_limit", "test_slam", "test_fixed_tick_consistency",
		"test_pitch_clamp", "test_health_regen", "test_damage_parts", "test_fire_rate", "test_ammo_reload", "test_weapon_defs", "test_weapon_switch",
		"test_punch_cone", "test_parry_window", "test_settings_roundtrip",
		"test_dash_is_flat", "test_slide_boost_no_stack", "test_aim_dir",
		"test_shake_decays", "test_punch_bounce",
		"test_bar_hang_and_boost", "test_rope_swing", "test_graphics_presets", "test_net_math", "test_lan_packets",
		"test_mantle", "test_maps", "test_weapon_clips", "test_viewmodel_motion",
		"test_wall_slide", "test_wall_climb", "test_kick_boost", "test_grenade", "test_hud_art", "test_shovel", "test_mx_clips", "test_bot_brain", "test_projectiles", "test_variable_jump", "test_slope_slide", "test_dash_keeps_speed", "test_swing", "test_move_mode", "test_no_runaway_speed", "test_weapon_balance", "test_move_spread", "test_anim_driver", "test_air_strafe_no_gain", "test_air_redirect", "test_hook_jump_chain", "test_anim_tree", "test_state_fuzz", "test_cancel_rules", "test_combat_rules", "test_rival_fairness", "test_respawn_reset", "test_shotgun_pattern", "test_bot_tactics", "test_aim_assist",
	]
	for t: String in tests:
		if call(t) != true:
			failed += 1
			push_error("FAIL %s: did not finish (runtime error?)" % t)
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + label)


func near(a: float, b: float, tol: float) -> bool:
	return absf(a - b) <= tol


## Girdileri sırayla 60 Hz adımlarla uygular; konumu da kendisi toplar.
## Dönen: {"s": MoveState, "pos": Vector3}
func run(s: MoveState, inputs: Array, on_floor: bool, wall := Vector3.ZERO) -> Dictionary:
	var prev: PlayerInput = null
	var pos := Vector3.ZERO
	for inp: PlayerInput in inputs:
		s = Movement.step(s, inp, prev, on_floor, wall, DT)
		pos += s.velocity * DT
		prev = inp
	return {"s": s, "pos": pos}


func repeat(inp: PlayerInput, n: int) -> Array:
	var a := []
	for i in n:
		a.append(inp)
	return a


func idle(n: int) -> Array:
	return repeat(PlayerInput.make(), n)


func test_sanity() -> bool:
	check(1 + 1 == 2, "sanity")
	return true


func test_run_speed() -> bool:
	var r := run(MoveState.new(), repeat(PlayerInput.make(Vector2(0, 1)), 60), true)
	var h: Vector3 = r["s"].velocity * Vector3(1, 0, 1)
	check(near(h.length(), 12.0, 0.5), "koşu hızı 12 m/s (%.2f)" % h.length())
	check(r["pos"].z < -5.0, "ileri -Z yönü")
	return true


func test_jump_coyote_buffer() -> bool:
	var jump := PlayerInput.make(Vector2.ZERO, PlayerInput.JUMP)
	# yerden ayrıldıktan 0.08 sn sonra zıpla: coyote
	var s: MoveState = run(MoveState.new(), idle(5), true)["s"]
	s = run(s, idle(5), false)["s"]
	s = run(s, [jump], false)["s"]
	check(near(s.velocity.y, Movement.JUMP, 0.6), "coyote süresinde zıplanır (%.2f)" % s.velocity.y)
	# 0.12 sn sonra: zıplanmaz
	s = run(MoveState.new(), idle(5), true)["s"]
	s = run(s, idle(7), false)["s"]
	var vy_before: float = s.velocity.y
	s = run(s, [jump], false)["s"]
	check(s.velocity.y < vy_before, "coyote geçince zıplanmaz")
	# inmeden 0.08 sn önce basıp, inince zıplar (tampon)
	s = run(MoveState.new(), [jump] + idle(4), false)["s"]
	s = Movement.step(s, PlayerInput.make(), PlayerInput.make(), true, Vector3.ZERO, DT)
	check(near(s.velocity.y, Movement.JUMP, 0.01), "zıplama tamponu iner inmez zıplatır")
	return true


func test_dash() -> bool:
	var dash := PlayerInput.make(Vector2(0, 1), PlayerInput.DASH)
	var hold := PlayerInput.make(Vector2(0, 1))
	var s0 := MoveState.new()
	var r := run(s0, [dash] + repeat(hold, 8), false)
	check(near(r["pos"].length(), 3.9, 0.3), "dash ~3.9 m (%.2f)" % r["pos"].length())
	check(near(r["s"].velocity.y, 0.0, 0.01), "dash sırasında yerçekimi yok")
	check(near(r["s"].stamina, 2.0 + 8.0 * DT + DT, 0.05), "dash 1 çubuk harcar")
	var refill: MoveState = run(r["s"], idle(60), true)["s"]
	check(near(refill.stamina, 3.0, 0.01), "1 sn'de çubuk dolar")
	# art arda dört dash: dördüncüsü olmaz
	var seq := []
	for i in 4:
		seq.append(dash)
		seq.append(hold)
	var s := MoveState.new()
	var prev: PlayerInput = null
	var dashes := 0
	for inp: PlayerInput in seq:
		var before := s.stamina
		s = Movement.step(s, inp, prev, false, Vector3.ZERO, DT)
		if s.stamina < before - 0.5:
			dashes += 1
		prev = inp
	check(dashes == 3, "en fazla 3 dash (%d)" % dashes)
	return true


func test_slide_keeps_momentum() -> bool:
	var s: MoveState = run(MoveState.new(), repeat(PlayerInput.make(Vector2(0, 1)), 60), true)["s"]
	var crouch := PlayerInput.make(Vector2(0, 1), PlayerInput.CROUCH)
	s = Movement.step(s, crouch, PlayerInput.make(Vector2(0, 1)), true, Vector3.ZERO, DT)
	var hs := Vector3(s.velocity.x, 0, s.velocity.z).length()
	check(s.sliding and near(hs, 16.0, 0.3), "kayma +4 m/s itki (%.2f)" % hs)
	var later: MoveState = run(s, repeat(crouch, 30), true)["s"]
	check(Vector3(later.velocity.x, 0, later.velocity.z).length() > 11.0, "0.5 sn sonra hâlâ hızlı")
	var end: MoveState = run(s, repeat(crouch, 150), true)["s"]
	check(not end.sliding and end.slide_spent, "kayma sonsuz değil: 2.5 sn içinde biter")
	var walk: MoveState = run(end, repeat(crouch, 60), true)["s"]
	check(not walk.sliding and Vector3(walk.velocity.x, 0, walk.velocity.z).length() <= Movement.CROUCH_SPEED + 0.1, "Ctrl basılıysa çömelerek yürür")
	var up := Movement.step(walk, PlayerInput.make(Vector2(0, 1)), crouch, true, Vector3.ZERO, DT)
	var again := Movement.step(up, crouch, PlayerInput.make(Vector2(0, 1)), true, Vector3.ZERO, DT)
	check(again.sliding, "Ctrl bırakıp basınca yeniden kayar")
	var j := Movement.step(s, PlayerInput.make(Vector2(0, 1), PlayerInput.CROUCH | PlayerInput.JUMP), crouch, true, Vector3.ZERO, DT)
	check(Vector3(j.velocity.x, 0, j.velocity.z).length() >= 15.0 and j.velocity.y > 8.0, "kayarken zıplamak hızı korur")
	return true


func test_wall_jump_limit() -> bool:
	var jump := PlayerInput.make(Vector2.ZERO, PlayerInput.JUMP)
	var s := MoveState.new()
	var prev: PlayerInput = null
	var jumps := 0
	for i in 4:
		for inp: PlayerInput in [jump, PlayerInput.make()]:
			var before := s.wall_jumps
			s = Movement.step(s, inp, prev, false, Vector3.RIGHT, DT)
			if s.wall_jumps > before:
				jumps += 1
				check(s.velocity.x > 5.0 and near(s.velocity.y, Movement.JUMP, 0.01), "duvardan sekme iter ve kaldırır")
			prev = inp
	check(jumps == 3, "en fazla 3 duvar sekmesi (%d)" % jumps)
	s = Movement.step(s, PlayerInput.make(), prev, true, Vector3.ZERO, DT)
	check(s.wall_jumps == 0, "yere inince sayaç sıfırlanır")
	return true


func test_slam() -> bool:
	var crouch := PlayerInput.make(Vector2.ZERO, PlayerInput.CROUCH)
	var s := Movement.step(MoveState.new(), crouch, null, false, Vector3.ZERO, DT)
	check(s.slamming and near(s.velocity.y, -45.0, 0.01) and not s.sliding, "havada çömelmek çakılır")
	s = Movement.step(s, PlayerInput.make(), crouch, true, Vector3.ZERO, DT)
	s = Movement.step(s, PlayerInput.make(Vector2.ZERO, PlayerInput.JUMP), PlayerInput.make(), true, Vector3.ZERO, DT)
	check(s.velocity.y >= 15.0, "çakılma sonrası yüksek sıçrayış (%.1f)" % s.velocity.y)
	var g := Movement.step(MoveState.new(), crouch, null, true, Vector3.ZERO, DT)
	check(g.sliding and not g.slamming, "yerde çömelmek kaydırır, çakmaz")
	return true


func test_fixed_tick_consistency() -> bool:
	var inputs := []
	for i in 120:
		var b := PlayerInput.DASH if i % 40 == 0 else (PlayerInput.JUMP if i % 25 == 0 else 0)
		inputs.append(PlayerInput.make(Vector2(sin(i * 0.1), 1), b, i * 0.01))
	var a: MoveState = run(MoveState.new(), inputs, i_false())["s"]
	var b2: MoveState = run(MoveState.new(), inputs, i_false())["s"]
	check(a.velocity.is_equal_approx(b2.velocity), "aynı girdiler aynı sonucu verir")
	return true


func i_false() -> bool:
	return false


func test_pitch_clamp() -> bool:
	check(is_equal_approx(Player.clamp_pitch(deg_to_rad(120)), deg_to_rad(89)), "yukarı ±89'da kilitlenir")
	check(is_equal_approx(Player.clamp_pitch(deg_to_rad(-120)), deg_to_rad(-89)), "aşağı ±89'da kilitlenir")
	return true


func test_health_regen() -> bool:
	var h := Health.new().setup(1000.0, 3.0)
	h.take(DamageInfo.make(300.0))
	check(h.hp == 700.0, "300 hasar")
	h.tick(2.9)
	check(h.hp == 700.0, "3 sn dolmadan yenilenmez")
	h.tick(0.2)
	check(h.hp == 1000.0, "3 sn sonra tamamen dolar")
	h.free()
	return true


func test_damage_parts() -> bool:
	var d := Dummy.new()
	d._ready()    # kök ağaç ilk kareden önce hazır değil: kurulumu elle çağır
	var parts := []
	for i in d.get_shape_owners().size():
		parts.append(d.part_for_shape(i))
	check(parts.has("head") and parts.has("body"), "kafa ve gövde ayrı bölgeler (%s)" % str(parts))
	d.free()
	return true


func test_fire_rate() -> bool:
	var w := WeaponState.of("luger")
	w.fire()
	w.tick(0.1)
	check(not w.can_fire(), "0.1 sn sonra ateş edilemez")
	w.tick(0.1)
	check(w.can_fire(), "0.2 sn sonra ateş edilir")
	return true


func test_ammo_reload() -> bool:
	var w := WeaponState.of("luger")
	for i in 10:
		check(w.can_fire(), "mermi %d" % i)
		w.fire()
		w.tick(0.2)
	check(not w.can_fire() and w.reloading(), "şarjör boşalınca doldurma kendiliğinden başlar")
	w.tick(0.5)
	check(not w.can_fire(), "doldururken ateş edilemez")
	w.tick(1.25)
	check(w.ammo == 10 and w.can_fire(), "0.3 sn bekleme + 1.5 sn'de dolar")
	return true


func test_weapon_defs() -> bool:
	check(WeaponDefs.ORDER.size() == 4, "dört silah")
	for id: String in WeaponDefs.ORDER:
		var d: Dictionary = WeaponDefs.WEAPONS[id]
		for k in ["name", "damage", "head_mult", "interval", "mag", "reload", "range", "pellets", "spread", "zoom", "speed"]:
			check(d.has(k), "%s: %s alanı" % [id, k])
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var aim := Vector3(0, 0, -1)
	var one := WeaponDefs.pellet_dirs(aim, 1, 0.0, rng)
	check(one.size() == 1 and one[0].is_equal_approx(aim), "tek mermi nişana gider")
	var many := WeaponDefs.pellet_dirs(aim, 8, 5.5, rng)
	check(many.size() == 8, "pompalı 8 saçma")
	for d: Vector3 in many:
		check(rad_to_deg(d.angle_to(aim)) <= 5.6, "saçma koni içinde (%.2f°)" % rad_to_deg(d.angle_to(aim)))
	return true


func test_weapon_switch() -> bool:
	var w := Weapons.new()
	check(w.current == "luger" and w.pistol == w.guns["luger"], "luger ile başlar")
	w.pistol.ammo = 3
	w.pistol.start_reload()
	w.select("shotgun")
	check(w.current == "shotgun" and w.switch_t > 0.0, "pompalıya geçer, kısa bekleme")
	check(not w.guns["luger"].reloading(), "yarım doldurma iptal")
	w.quick_swap()
	check(w.current == "luger" and w.last == "shotgun", "kısa Q: önceki silaha döner")
	w.quick_swap()
	check(w.current == "shotgun", "kısa Q tekrar: geri gelir")
	w.cycle(1)
	check(w.current == "rifle", "sonraki silah")
	w.cycle(-5)
	check(w.current == "shotgun", "geri sararak döner")
	check(WeaponSelect.slot_at(Vector2(0, -100), 6) == 0, "tekerlek: üst = 1. yuva")
	check(WeaponSelect.slot_at(Vector2(100, 0), 6) == 1 or WeaponSelect.slot_at(Vector2(100, 0), 6) == 2, "tekerlek: sağ")
	check(WeaponSelect.slot_at(Vector2(0, 100), 6) == 3, "tekerlek: alt = 4. yuva")
	check(WeaponSelect.slot_at(Vector2(5, 5), 6) == -1, "tekerlek: orta seçim yok")
	# ateş tamponu: değişim bitmeden basılan ateş, değişim bitince çıkar
	var p0 := PlayerInput.make(Vector2.ZERO, 0, 0.0, 0.0)
	var p1 := PlayerInput.make(Vector2.ZERO, PlayerInput.FIRE, 0.0, 0.0)
	w.select("smg")
	w.process_input(p1, p0, 0.05)
	check(w.pistol.ammo == 30 and w._fire_buf > 0.0, "değişim sürerken ateş bekletilir")
	# otomatik silah: tetik basılı kaldıkça ateş eder; yarı otomatik basılı tutunca tek atar
	check(Weapons.trigger(WeaponDefs.WEAPONS["smg"], p1, p1), "SMG basılı tutunca ateşe devam eder")
	check(not Weapons.trigger(WeaponDefs.WEAPONS["luger"], p1, p1), "tabanca basılı tutunca yeniden atmaz")
	check(Weapons.trigger(WeaponDefs.WEAPONS["luger"], p1, p0), "tabanca yeni basışta atar")
	w.free()
	return true


## Yeniden doğunca silahlar dolu, süreler sıfır; ölünce savuşturma penceresi kapanır.
func test_respawn_reset() -> bool:
	var w := Weapons.new()
	for g: WeaponState in w.guns.values():
		g.ammo = 0
		g.start_reload()
		g.cooldown = 1.0
	w.grenades = 0
	w.grenade_charge = 0.5
	w.melee_cd = 0.8
	w.parry_left = 0.2
	w._melee_hit = 0.1
	w.reset()
	var full := true
	for g: WeaponState in w.guns.values():
		full = full and g.ammo == int(g.def["mag"]) and not g.reloading() and g.cooldown == 0.0
	check(full, "yeniden doğuş: her silah dolu, doldurma yok")
	check(w.grenades == Weapons.GRENADES and w.grenade_charge == 0.0, "yeniden doğuş: bombalar tam")
	check(w.melee_cd == 0.0 and w.parry_left == 0.0 and w._melee_hit < 0.0, "yeniden doğuş: savuruş/savuşturma temiz")
	w.parry_left = 0.2
	w._melee_hit = 0.1
	w.halt()
	check(w.parry_left == 0.0 and w._melee_hit < 0.0, "ölüm: süren savuruş inmez, savuşturma kapanır")
	w.free()
	return true


## Saçma: nişanda da gerçek bir koni (tek çizgi değil), halka deseninde ve koni içinde.
func test_shotgun_pattern() -> bool:
	var def: Dictionary = WeaponDefs.WEAPONS["shotgun"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var sp := WeaponDefs.spread_for(def, 0.0, false, false, true)
	check(sp >= 4.0, "pompalı nişanda da en az 4° açılır (%.1f)" % sp)
	var dirs := WeaponDefs.pellet_dirs(Vector3.FORWARD, int(def["pellets"]), sp, rng, true)
	check(dirs.size() == int(def["pellets"]), "pompalı saçma sayısı")
	var widest := 0.0
	var inside := true
	for d: Vector3 in dirs:
		var a := rad_to_deg(Vector3.FORWARD.angle_to(d))
		widest = maxf(widest, a)
		inside = inside and a <= sp + 0.01
	check(inside, "saçmalar koninin içinde")
	check(widest > sp * 0.7, "dış halka koninin kenarına yakın (%.1f / %.1f)" % [widest, sp])
	return true


## Bot taktikleri: siper ve bastırma kararları.
func test_bot_tactics() -> bool:
	check(BotBrain.wants_cover(true, 100.0, 100.0, 15.0, 0.85), "doldururken uzaktaysa sipere")
	check(not BotBrain.wants_cover(true, 100.0, 100.0, 4.0, 0.85), "dibindeyse doldururken kaçmaz")
	check(BotBrain.wants_cover(false, 25.0, 90.0, 15.0, 0.85), "canı azken ve rakip öndeyse sipere")
	check(not BotBrain.wants_cover(true, 20.0, 90.0, 15.0, 0.3), "Easy siper aramaz")
	check(BotBrain.press_target(true, 100.0, 50.0), "rakip dolduruyorsa bastır")
	check(BotBrain.press_target(false, 30.0, 80.0), "rakibin canı azsa bastır")
	check(not BotBrain.press_target(false, 90.0, 80.0), "eşitken bastırmaz")
	return true


## Nişan yardımı: güç 0 iken hiçbir şey yapmaz.
func test_aim_assist() -> bool:
	var r := AimAssist.pick(Vector3.ZERO, Vector3.FORWARD, 0.0, self, null, [])
	check(r[0] == Vector3.INF, "nişan yardımı kapalıyken hedef seçmez")
	check(AimAssist.FRICTION < 0.6 and AimAssist.CONE_DEG <= 4.0, "nişan yardımı hafif")
	return true


func test_punch_cone() -> bool:
	var o := Vector3.ZERO
	var f := Vector3.FORWARD
	check(Weapons.punch_hits(o, f, Vector3(0, 0, -2)), "2 m önde vurur")
	check(not Weapons.punch_hits(o, f, Vector3(0, 0, -2.5)), "2.5 m'de ıskalar")
	var side := Vector3(sin(deg_to_rad(50)), 0, -cos(deg_to_rad(50))) * 2.0
	check(not Weapons.punch_hits(o, f, side), "50 derece yanda ıskalar")
	return true


func test_parry_window() -> bool:
	check(Weapons.can_parry(0.1) and not Weapons.can_parry(0.2), "parry penceresi 0.15 sn")
	check(Weapons.reflect(Vector3.BACK, Vector3(0, 0, -3)).is_equal_approx(Vector3.FORWARD), "geri savurma nişan yönünde")
	return true


func test_settings_roundtrip() -> bool:
	var path := "user://test_settings.cfg"
	Settings.sensitivity = 0.7
	Settings.save(path)
	Settings.sensitivity = 0.1
	Settings.load_cfg(path)
	check(is_equal_approx(Settings.sensitivity, 0.7), "ayarlar kaydedilip geri okunur")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return true


func test_dash_is_flat() -> bool:
	var s := MoveState.new()
	s.velocity = Vector3(0, 18, 0)
	s = Movement.step(s, PlayerInput.make(Vector2(0, 1), PlayerInput.DASH), null, false, Vector3.ZERO, DT)
	check(s.velocity.y == 0.0, "dash yükselme hızını sıfırlar (%.1f)" % s.velocity.y)
	s = Movement.step(s, PlayerInput.make(Vector2(0, 1)), PlayerInput.make(Vector2(0, 1), PlayerInput.DASH), false, Vector3.ZERO, DT)
	check(s.velocity.y == 0.0, "dash boyunca düz gider")
	return true


func test_slide_boost_no_stack() -> bool:
	var s := MoveState.new()
	s.velocity = Vector3(20, 0, 0)
	s = Movement.step(s, PlayerInput.make(Vector2.ZERO, PlayerInput.CROUCH), null, true, Vector3.ZERO, DT)
	var hs := Vector3(s.velocity.x, 0, s.velocity.z).length()
	check(hs < 20.5, "hızlıyken yeni kayma itki eklemez (%.1f)" % hs)
	return true


func test_aim_dir() -> bool:
	check(Player.aim_dir(0.0, 0.0).is_equal_approx(Vector3.FORWARD), "nişan ileri")
	check(Player.aim_dir(0.0, deg_to_rad(120)).y < 1.0, "nişan dikeyde 89'da kalır")
	check(Player.aim_dir(PI / 2.0, 0.0).is_equal_approx(Vector3.LEFT), "yaw sola döndürür")
	return true




func test_shake_decays() -> bool:
	check(Player.shake_angle(0.0) == 0.0, "sarsıntı yokken kamera kıpırdamaz")
	check(Player.shake_angle(5.0) <= 0.046, "sarsıntı açısı sınırlı")
	check(is_equal_approx(Player.decay_trauma(1.0, 0.5), 0.1) and Player.decay_trauma(0.1, 1.0) == 0.0, "sarsıntı söner")
	return true




func test_punch_bounce() -> bool:
	var s := MoveState.new()
	s.velocity = Vector3(4, -5, -10)
	var wall := Vector3(0, 0, 1)
	var b := Movement.punch_bounce(s, wall)
	check(near(b.velocity.z, Movement.PUNCH_PUSH, 0.01), "duvara doğru hız sıfırlanır, geri fırlatır (%.1f)" % b.velocity.z)
	check(near(b.velocity.x, 4.0 * Movement.PUNCH_KEEP, 0.01), "duvar boyunca momentum korunur (biraz büyür)")
	var aimed := Movement.punch_bounce(s, wall, Vector3(1, 0, -1))
	check(aimed.velocity.x > b.velocity.x + 4.0, "duvara çapraz bakıp tekme: bakış yansıyan yöne fırlatır")
	check(b.velocity.y >= Movement.PUNCH_UP, "en az PUNCH_UP yukarı")
	var c := Movement.punch_bounce(b, wall)
	var d := Movement.punch_bounce(c, wall)
	check(c.punch_bounces == 2 and d.velocity.is_equal_approx(c.velocity), "yere değmeden en fazla iki sekme")
	var landed := Movement.step(d, PlayerInput.make(), null, true, Vector3.ZERO, DT)
	check(landed.punch_bounces == 0, "yere inince sekme hakkı yenilenir")
	return true


func test_bar_hang_and_boost() -> bool:
	var bar := [Vector3(-5, 3.6, 0), Vector3(5, 3.6, 0)]
	var s := MoveState.new()
	s.velocity = Vector3(3, -2, 0)
	var feet := Vector3(1, 3.6 - Movement.HANG_OFFSET + 0.3, 0.2)
	var g := Movement.try_grab(s, feet, [bar], false)
	check(g.hanging and g.velocity.length() < 1.0, "havada bara yakın eller tutunur (bar boyunca hız düşer)")
	check(near(g.hang_point.x, 1.0, 0.01) and near(g.hang_point.y, 3.6, 0.01), "tutunma noktası barın üstünde")
	check(not Movement.try_grab(s, feet, [bar], true).hanging, "yerdeyken tutunmaz")
	check(not Movement.try_grab(s, feet + Vector3(0, -2, 0), [bar], false).hanging, "uzaktayken tutunmaz")
	var still := Movement.step(g, PlayerInput.make(), PlayerInput.make(), false, Vector3.ZERO, DT)
	check(still.hanging and still.velocity.length() < 1.0, "durgun tutunuşta salınım küçük")
	var b := Movement.step(still, PlayerInput.make(Vector2.ZERO, PlayerInput.JUMP, 0.0), PlayerInput.make(), false, Vector3.ZERO, DT)
	var h := Vector3(b.velocity.x, 0, b.velocity.z)
	check(not b.hanging and near(h.length(), Movement.BAR_BOOST_H, 0.01) and near(b.velocity.y, Movement.BAR_BOOST_UP, 0.01), "zıplama bakılan yöne fırlatır")
	check(h.normalized().dot(Movement.forward(0.0)) > 0.99, "fırlama bakış yönünde")
	check(not Movement.try_grab(b, feet, [bar], false).hanging, "bırakınca hemen tekrar tutunmaz")
	return true


func test_rope_swing() -> bool:
	var pos := Vector3(6, 2 - Movement.HOOK_CHEST, 0)
	var anchor := Vector3(0, 10, 0)
	var a := Movement.hook_attach(MoveState.new(), pos, anchor)
	var dir := (anchor - (pos + Vector3.UP * Movement.HOOK_CHEST)).normalized()
	check(a.hook_on and a.velocity.dot(dir) >= Movement.HOOK_YANK - 0.01, "takılınca çapaya ani çekiş")
	check(a.velocity.y >= 4.0, "takılınca havaya kalkar")
	var s := a.copy()
	s.velocity = Vector3.ZERO
	var t := s
	for i in 30:
		t = Movement.rope(t, pos, DT)
		t.velocity.y -= Movement.GRAVITY * DT              # oyunda yerçekimini Movement.step uygular
	check(t.velocity.dot(dir) > 15.0, "yarım saniyede ciddi hız kazanır (%.1f)" % t.velocity.dot(dir))
	check(t.velocity.dot(dir) <= Movement.HOOK_MAX + 0.5, "ip yönünde hız sınırlı")
	s.velocity = dir * -8.0                                  # dışarı doğru
	s.hook_len = 9.0
	var r := Movement.rope(s, pos, DT)
	check(r.velocity.dot(dir) >= -0.001, "gergin ip dışarı doğru hızı siler")
	s.velocity = Vector3(0, 0, 20)                           # teğet: korunur
	check(Movement.rope(s, pos, DT).velocity.z > 19.5, "yanal hız korunur, salınım")
	var arrive := Movement.rope(s, anchor - Vector3.UP * (Movement.HOOK_CHEST + 1.0), DT)
	check(not arrive.hook_on and arrive.velocity.y >= Movement.HOOK_POP, "çapaya varınca sapan gibi fırlatır")
	s.velocity = Vector3(20, 2, 0)
	var j := Movement.hook_release(s, true)
	check(not j.hook_on and j.velocity.x > 20.0 and j.velocity.y > Movement.JUMP, "zıplayarak bırakmak hız ve yükseklik verir")
	return true


func test_graphics_presets() -> bool:
	Settings.use_preset("Low")
	check(Settings.preset == "Low" and not Settings.gfx["fog"], "preset değerleri uygulanır")
	Settings.set_gfx("fog", true)
	check(Settings.preset == "Custom" and Settings.gfx["fog"], "elle değişince Custom olur")
	var path := "user://test_gfx.cfg"
	Settings.save(path)
	Settings.use_preset("Ultra")
	Settings.load_cfg(path)
	check(Settings.preset == "Custom" and Settings.gfx["fog"] and Settings.gfx["render_scale"] == 0.67, "grafik ayarları kaydedilip geri okunur")
	for name: String in Settings.PRESET_NAMES:
		check((Settings.PRESETS[name] as Dictionary).keys().size() == Settings.gfx.keys().size(), "%s preset'i tüm ayarları içerir" % name)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Settings.use_preset("High")
	return true


func test_net_math() -> bool:
	check(near(NetSession.ray_sphere(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, -10), 1.0), 9.0, 0.001), "ışın küreye önden çarpar")
	check(NetSession.ray_sphere(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 3, -10), 1.0) < 0.0, "ıskalayan ışın")
	check(NetSession.ray_sphere(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, 10), 1.0) < 0.0, "arkadaki hedef vurulmaz")
	var a := Vector3(0, 0.35, -8)
	var b := Vector3(0, 1.45, -8)
	var o := Vector3(0, 1.0, 0)
	check(near(NetSession.ray_capsule(o, Vector3.FORWARD, a, b, 0.38, 100.0), 8.0 - 0.38, 0.05), "ışın gövde kapsülüne çarpar")
	check(NetSession.ray_capsule(Vector3(0, 3, 0), Vector3.FORWARD, a, b, 0.38, 100.0) < 0.0, "kapsülün üstünden geçen ışın")
	var hist := [[1.0, Vector3(0, 0, 0)], [2.0, Vector3(10, 0, 0)]]
	check(near((NetSession.position_at(hist, 1.5) as Vector3).x, 5.0, 0.001), "geçmişte ara konum (geri sarma)")
	check((NetSession.position_at(hist, 0.0) as Vector3).x == 0.0 and (NetSession.position_at(hist, 9.0) as Vector3).x == 10.0, "geçmişin dışı uçlara kenetlenir")
	check(NetSession.position_at([], 1.0) == null, "geçmiş yoksa null")
	check(NetSession.plausible_move(Vector3.ZERO, 1.0 / 30.0, Vector3(1.5, 0, 0)), "normal hareket kabul")
	check(not NetSession.plausible_move(Vector3.ZERO, 1.0 / 30.0, Vector3(30, 0, 0)), "ışınlanma reddedilir")
	var buf := [[0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 1, Vector3.ZERO], [1.0, Vector3(4, 0, 0), Vector3.ZERO, PI, 1, Vector3.ZERO]]
	var s := RemotePlayer.sample(buf, 0.5)
	check(near((s[1] as Vector3).x, 2.0, 0.001), "rakip konumu iki paket arasında yumuşak")
	var sp := [NetSession.spawn_point(0), NetSession.spawn_point(1)]
	check(sp[0].distance_to(sp[1]) > 30.0, "ilk iki doğma noktası arenanın iki ucunda")
	return true


func test_lan_packets() -> bool:
	var pkt := LanDiscovery.encode({"n": "Berke", "v": "0.6.0", "c": 1, "m": 4})
	var d := LanDiscovery.decode(pkt)
	check(d.get("n") == "Berke" and int(d.get("c")) == 1, "yayın paketi çözülür")
	check(LanDiscovery.decode("hello".to_utf8_buffer()).is_empty(), "yabancı paket yok sayılır")
	check(LanDiscovery.decode(JSON.stringify({"g": "OtherGame"}).to_utf8_buffer()).is_empty(), "başka oyunun yayını yok sayılır")
	return true


func test_mantle() -> bool:
	check(not Movement.can_mantle(0.3) and Movement.can_mantle(1.2) and Movement.can_mantle(2.2) and not Movement.can_mantle(2.6),
			"tırmanma yüksekliği aralığı")
	var s := MoveState.new()
	s.velocity = Vector3(0, 2, -9)
	s = Movement.mantle_start(s, Vector3(0, 1.8, -0.7))
	check(s.mantling and near(s.mantle_keep, 9.0, 0.01), "tırmanma başlar, yatay hız saklanır")
	var pos := Vector3.ZERO
	var frames := 0
	while s.mantling and frames < 120:
		s = Movement.mantle(s, pos, DT)
		pos += s.velocity * DT
		frames += 1
	check(not s.mantling and frames * DT <= Movement.MANTLE_TIME + DT, "tırmanma kısa sürede biter")
	check(pos.y >= 1.7 and pos.z < -0.4, "kenarın üstüne çıkılır")
	check(Vector2(s.velocity.x, s.velocity.z).length() >= 8.99 and s.velocity.z < 0.0, "tırmanınca momentum geri gelir (ileri)")
	return true


func test_weapon_clips() -> bool:
	# paket klipleri gerçekten oynuyor (Pre-Alpha 16'da dönüştürücü bütün hareketi siliyordu)
	for rig: String in ["Pistol_01", "SMG_01", "Shotgun_01", "Rifle_01"]:
		var lib: AnimationLibrary = load("res://assets/models/retro/anims/%s_arms.res" % rig)
		var clip := "reload_step" if rig == "Shotgun_01" else "reload"
		var a := lib.get_animation(clip)
		var moving := 0
		for t in a.get_track_count():
			if a.track_get_key_count(t) > 1:
				moving += 1
		check(moving >= 20, "%s %s animates (%d moving bone tracks)" % [rig, clip, moving])
		var w := lib.get_animation("walk")
		var wm := 0
		for t in w.get_track_count():
			if w.track_get_key_count(t) > 1:
				wm += 1
		check(wm >= 8, "%s walk animates (%d)" % [rig, wm])
	# ses çeşitlemeleri: atış sesi her seferinde aynı dosya değil
	var seen := {}
	for i in 12:
		seen[Sfx.stream("fire_luger")] = true
	check(seen.size() >= 3, "pistol shot has variations (%d)" % seen.size())
	check(Sfx.stream("p_mag_in") != null and Sfx.stream("casing_9mm") != null, "reload and casing sounds exist")
	return true


func test_maps() -> bool:
	for id: String in Maps.IDS:
		var sp := Maps.spawns(id)
		check(sp.size() == 4, "%s: dört doğma noktası" % id)
		check(sp[0].distance_to(sp[1]) > 30.0, "%s: ilk iki doğma noktası uzak" % id)
		check(Maps.NAMES.has(id) and Maps.DESAT.has(id), "%s: adı ve görünümü var" % id)
	check(Maps.next(Maps.DEFAULT) == Maps.DEFAULT and Maps.IDS == ["spillway"], "tek harita: Spillway")
	check(NetSession.spawn_point(1, "spillway") == SpillwayBuilder.points()[1], "çevrimiçi doğma noktası haritaya göre")
	# parkur: köşe merdiveninin her basamağı ve halkaya son adım zıplayıp tutunarak aşılır (tırmanış gerekmez)
	var tops: Array[float] = [0.0]
	for c: Array in SpillwayBuilder.CORNER_STAIR:
		tops.append((c[1] as Vector3).y + (c[2] as Vector3).y)
	tops.append(SpillwayBuilder.CATWALK_Y)
	var worst := 0.0
	for k in range(1, tops.size()):
		worst = maxf(worst, tops[k] - maxf(tops[k - 1], tops[k] - 9.0))
	check(worst <= Movement.MANTLE_MAX + 1.5, "corner stair steps are jump+mantle sized (max %.1f m)" % worst)
	var yard: Array = SpillwayBuilder.YARD[0]
	check((yard[1] as Vector3).y > 1.1, "raised container leaves a slide gap")
	# yığınlarda havada kalan uç yok: yerden yüksek her kutunun taban köşeleri alttaki bir kutunun üstünde
	for list: Array in [SpillwayBuilder.CORNER_STAIR, SpillwayBuilder.YARD.slice(1)]:
		for c: Array in list:
			var f: Vector3 = c[1]
			var sz: Vector3 = c[2]
			if f.y <= 0.0:
				continue
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var p := Vector2(f.x, f.z) + corner * (Vector2(sz.x, sz.z) / 2.0 - Vector2(0.3, 0.3))
				var held := false
				for d: Array in list:
					var g: Vector3 = d[1]
					var gs: Vector3 = d[2]
					if absf(g.y + gs.y - f.y) < 0.05 and absf(p.x - g.x) <= gs.x / 2.0 and absf(p.y - g.z) <= gs.z / 2.0:
						held = true
				check(held, "%s (%.1f, %.1f): köşesi boşta değil" % [c[0], f.x, f.z])
	return true


func test_viewmodel_motion() -> bool:
	var still := Viewmodel.motion_offset(Vector3.ZERO, Vector2.ZERO, 0.0, 0.0)
	check(still.origin.length() < 1e-4 and still.basis.get_euler().length() < 1e-4, "durunca silah yerinde")
	var right := Viewmodel.motion_offset(Vector3(12, 0, 0), Vector2.ZERO, 0.0, 0.0)
	check(right.basis.get_euler().z < 0.0, "sağa koşarken silah sağa yatar")
	var wild := Viewmodel.motion_offset(Vector3(80, -60, -80), Vector2(5, 5), 1.0, -0.12)
	check(wild.origin.length() < 0.25 and absf(wild.basis.get_euler().x) <= 0.1001, "aşırı hızda bile silah ekrandan kaçmaz")
	var x := Vector3.ZERO
	var v := Vector3.ZERO
	var peak := 0.0
	for i in 120:
		var r := Viewmodel.spring_step(x, v, Vector3(1, 0, 0), 1.0 / 60.0)
		x = r[0]
		v = r[1]
		peak = maxf(peak, x.x)
	check(near(x.x, 1.0, 0.01) and peak > 1.02 and peak < 1.2, "silah yayı hafif taşar ve oturur (tepe %.2f)" % peak)
	var big := Viewmodel.spring_step(Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.5)
	check((big[0] as Vector3).length() < 3.0, "uzun karede yay patlamaz")
	return true


func test_wall_slide() -> bool:
	var wall := Vector3(1, 0, 0)                  # duvar solda, normali +x
	var press := PlayerInput.make(Vector2(-1, 0), 0, 0.0)
	var s := MoveState.new()
	s.velocity = Vector3(0, -20, 0)
	for i in 60:
		s = Movement.step(s, press, press, false, wall, DT)
		s.velocity.x = maxf(s.velocity.x, 0.0)     # oyunda duvar içeri hızı sıfırlar
	check(s.wall_sliding and near(s.velocity.y, -Movement.WALL_SLIDE_SPEED, 0.05), "duvara basınca kayarak iner (%.1f)" % s.velocity.y)
	var free := MoveState.new()
	free.velocity = Vector3(0, -20, 0)
	var idle := PlayerInput.make()
	for i in 30:
		free = Movement.step(free, idle, idle, false, wall, DT)
	check(not free.wall_sliding and free.velocity.y < -25.0, "basmıyorsan duvar kaydırmaz")
	var up := MoveState.new()
	up.velocity = Vector3(0, 8, 0)
	up = Movement.step(up, press, press, false, wall, DT)
	check(not up.wall_sliding, "yükselirken kayma yok")
	var jump := PlayerInput.make(Vector2(-1, 0), PlayerInput.JUMP, 0.0)
	var j := Movement.step(s, jump, press, false, wall, DT)
	check(j.velocity.y > 5.0 and j.velocity.x > 5.0, "kayarken zıplayınca duvardan sekilir")
	return true


func test_wall_climb() -> bool:
	var wall := Vector3(0, 0, 1)                  # duvar önde, normali +z
	var press := PlayerInput.make(Vector2(0, 1), 0, 0.0)
	var s := MoveState.new()
	s.velocity = Vector3(0, 4, 0)
	s.wall_impact = 12.0                          # koşarak çarptı
	var top := 0.0
	var climbed := false
	for i in 40:
		s = Movement.step(s, press, press, false, wall, DT)
		climbed = climbed or s.climbing
		top = maxf(top, s.velocity.y)
		s.velocity.z = maxf(s.velocity.z, 0.0)
	check(climbed and top > 8.0, "ivmeyle duvara koşunca yukarı tırmanır (%.1f)" % top)
	check(not s.climbing and s.climb_used, "tırmanma kısa sürer, yere değmeden bir kez")
	var slow := MoveState.new()
	slow.wall_impact = 2.0
	slow = Movement.step(slow, press, press, false, wall, DT)
	check(not slow.climbing, "yavaş gelince tırmanma yok")
	var c := MoveState.new()
	c.wall_impact = 12.0
	c = Movement.step(c, press, press, false, wall, DT)
	var j := Movement.step(c, PlayerInput.make(Vector2(0, 1), PlayerInput.JUMP, 0.0), press, false, wall, DT)
	check(not j.climbing and j.velocity.z > 5.0, "tırmanırken zıplayınca duvardan geri fırlar")
	var g := Movement.step(s, press, press, true, Vector3.ZERO, DT)
	check(not g.climb_used, "yere inince hak yenilenir")
	return true


func test_kick_boost() -> bool:
	var s := MoveState.new()
	s.velocity = Vector3(8, -12, 0)
	var p := Movement.kick_pogo(s)
	check(near(p.velocity.y, Movement.KICK_POGO, 0.01) and near(p.velocity.x, 8.0, 0.01), "yere tekme: yukarı sıçrar, yatay hız kalır")
	var p2 := Movement.kick_pogo(Movement.kick_pogo(p))
	check(p2.punch_bounces == Movement.PUNCH_BOUNCES, "havada en fazla iki tekme sekmesi")
	var r := Movement.kick_rebound(MoveState.new(), Vector3(0, 0, -1))
	check(r.velocity.z > 6.0 and r.velocity.y > 0.0, "rakibe tekme geri sektirir")
	return true


func test_grenade() -> bool:
	check(near(Grenade.falloff(0.0), 1.0, 1e-4) and Grenade.falloff(Grenade.RADIUS) == 0.0, "patlama merkezde tam, sınırda sıfır")
	check(Grenade.falloff(1.0) > Grenade.falloff(3.0) and Grenade.falloff(3.0) > 0.0, "uzaklaştıkça azalır")
	var v := Grenade.throw_velocity(Vector3(0, 0, -1), Vector3(10, 0, 0))
	check(v.z < -15.0 and v.y > 0.0 and v.x > 5.0, "bakış yönüne atılır, koşu hızı eklenir")
	check(Weapons.parry_hits(Vector3.ZERO, Vector3(0, 0, -1), Vector3(1.5, 0, -2.5)), "yakındaki el bombası tekmeyle savuşturulur")
	check(not Weapons.parry_hits(Vector3.ZERO, Vector3(0, 0, -1), Vector3(0, 0, 4.0)), "arkadaki savuşturulmaz")
	return true


func test_hud_art() -> bool:
	check(Settings.CROSSHAIRS.size() == 19, "klasik + altı çizim + 12 Kenney nişangâhı")
	for i in range(1, Settings.CROSSHAIRS.size()):
		check(ResourceLoader.exists("res://assets/ui/crosshair_%d.png" % i), "nişangâh %d var" % i)
	check(Settings.crosshair >= 0 and Settings.crosshair < Settings.CROSSHAIRS.size(), "varsayılan nişangâh listede")
	# Kenney arayüz kiti: tema dokulu kutular kullanıyor, kontroller sekmesindeki her tuşun ikonu var
	var th := UiTheme.get_theme()
	check(th.get_stylebox("normal", "Button") is StyleBoxTexture, "düğmeler Kenney kitiyle")
	check(th.get_stylebox("panel", "PanelContainer") is StyleBoxTexture, "paneller Kenney kitiyle")
	for row: Array in SettingsMenu.CONTROLS:
		for k: String in row[0]:
			check(ResourceLoader.exists("res://assets/ui/keys/%s.png" % k), "tuş ikonu %s var" % k)
	for snd: String in ["ui_hover", "ui_click", "ui_toggle", "ui_tick", "ui_back", "ui_open", "ui_close", "step", "punch"]:
		check(Sfx.stream(snd) != null, "ses %s var" % snd)
	# efekt sprite'ları: patlama, duman, toz, isabet parlaması
	for fx: Array in [["boom", 6], ["smoke", 6], ["puff", 6], ["flash", 3]]:
		for i in range(1, int(fx[1]) + 1):
			check(ResourceLoader.exists("res://assets/textures/fx/%s_%d.png" % [fx[0], i]), "efekt %s_%d var" % [fx[0], i])
	for n: String in ["hud_portrait", "hud_scroll", "hud_scroll_plain"]:
		check(ResourceLoader.exists("res://assets/ui/%s.png" % n), "%s var" % n)
	check(ResourceLoader.exists("res://assets/fonts/PirataOne-Regular.ttf"), "HUD yazı tipi var")
	return true


func test_shovel() -> bool:
	var d: Dictionary = WeaponDefs.WEAPONS["shovel"]
	var k: Dictionary = WeaponDefs.WEAPONS["knuckles"]
	check(float(d["damage"]) > float(k["damage"]) and float(d["cooldown"]) > float(k["cooldown"]), "kürek tekmeden ağır ve yavaş")
	check(float(d["reach"]) > float(k["reach"]), "kürek daha uzağa yetişir")
	check(Weapons.punch_hits(Vector3.ZERO, Vector3(0, 0, -1), Vector3(0, 0, -2.4), "shovel"), "2.4 m önündekine kürek yetişir")
	check(not Weapons.punch_hits(Vector3.ZERO, Vector3(0, 0, -1), Vector3(0, 0, -2.4)), "tekme yetişmez")
	check(not Weapons.punch_hits(Vector3.ZERO, Vector3(0, 0, -1), Vector3(2, 0, -1), "shovel"), "yandaki hedefe değmez")
	check(float(d["hit_delay"]) < Viewmodel.MELEE_KEYS[2][0] + 0.02, "vuruş savuruşun vuruş karesine denk gelir")
	var a: Array = Viewmodel.melee_pose(0.0)
	var mid: Array = Viewmodel.melee_pose(0.2)
	var end: Array = Viewmodel.melee_pose(Viewmodel.MELEE_TIME)
	check(near(a[2], 0.0, 1e-4) and near(mid[2], 1.0, 1e-4) and near(end[2], 0.0, 1e-4), "kürek girer, savrulur, silaha döner")
	check((Viewmodel.melee_pose(0.3)[0] as Vector3).x < (Viewmodel.melee_pose(0.1)[0] as Vector3).x, "savuruş sağdan sola")
	check(ResourceLoader.exists(Viewmodel.SHOVEL_PATH), "kürek modeli var")
	# balyoz: ayrı yakın dövüş seçeneği, kürekten ağır ve yavaş
	check(ResourceLoader.exists(Viewmodel.SLEDGE_PATH), "balyoz modeli var")
	check(Settings.MELEE_IDS.size() == Settings.MELEE_NAMES.size(), "yakın dövüş adları eşleşir")
	for id: String in Settings.MELEE_IDS:
		check(WeaponDefs.WEAPONS.has(id), "yakın dövüş silahı tanımlı: %s" % id)
	var sl: Dictionary = WeaponDefs.WEAPONS["sledge"]
	var sv: Dictionary = WeaponDefs.WEAPONS["shovel"]
	check(float(sl["damage"]) > float(sv["damage"]) and float(sl["cooldown"]) > float(sv["cooldown"]), "balyoz daha ağır ve yavaş")
	# tüfek: VSSK görünüşü ve dürbün yakınlaştırması
	check(ResourceLoader.exists(Viewmodel.VSSK_PATH), "VSSK modeli var")
	var rf: Dictionary = WeaponDefs.WEAPONS["rifle"]
	check(float(rf.get("scope_zoom", 1.0)) < float(rf["zoom"]), "dürbün nişandan daha çok yakınlaştırır")
	# asker: üst gövde süzgeci için "Spine", eller alt kola bağlı (doldururken kolla gider)
	var sm := GladiatorModel.instantiate(GladiatorModel.CHARACTER)
	var ssk := GladiatorModel.skeleton_of(sm)
	check(ssk != null and ssk.find_bone("Spine") >= 0 and ssk.find_bone("Hips") >= 0, "asker: gövde kemikleri adlandırılmış")
	if ssk:
		var hw := ssk.find_bone("HandWrist.R")
		check(hw >= 0 and ssk.get_bone_name(ssk.get_bone_parent(hw)) == "ArmLower.R", "asker: el alt kola bağlı")
	sm.free()
	return true


func test_mx_clips() -> bool:
	for path: String in [GladiatorModel.PATH, GladiatorModel.CHARACTER]:
		var m := GladiatorModel.instantiate(path)
		var ap := GladiatorModel.player_of(m)
		for n: String in ["MX_Slide", "MX_Flying_Kick", "MX_Shovel_Swing", "MX_Climb_Up", "MX_Wall_Climb_Loop", "MX_Hang_Loop", "MX_Hit_Uppercut"]:
			check(GladiatorModel.clip(ap, n) != "", "%s: %s klibi var" % [path.get_file(), n])
		var loop := GladiatorModel.clip(ap, "MX_Wall_Climb_Loop")
		check(loop != "" and ap.get_animation(loop).loop_mode == Animation.LOOP_LINEAR, "Mixamo döngüleri döner")
		m.free()
	return true


func test_bot_brain() -> bool:
	for d: Vector3 in [Vector3(0, 0, -1), Vector3(1, 0.3, 0.2), Vector3(-0.4, -0.5, 0.8)]:
		var yp := BotBrain.yaw_pitch(d)
		check(Player.aim_dir(yp.x, yp.y).distance_to(d.normalized()) < 1e-3, "bakış açıları yönü geri verir %s" % d)
	var yaw := 0.7
	var world := Vector3(1, 0, 0.5).normalized()
	var mv := BotBrain.local_move(world, yaw)
	var back := Movement.wish_dir(PlayerInput.make(mv, 0, yaw))
	check(back.distance_to(world) < 1e-3, "yerel hareket girdisi dünya yönünü verir")
	check(BotBrain.pick_weapon(4.0, {}) == "shotgun" and BotBrain.pick_weapon(50.0, {}) == "rifle", "uzaklığa göre silah")
	check(BotBrain.pick_weapon(4.0, {"shotgun": 0}) == "smg", "boş silah seçilmez")
	check(BotBrain.on_target(Vector3(0, 0, -1), Vector3(0.2, 0, -10), 0.32, 1.0), "gövdeye oturan nişan ateş eder")
	check(not BotBrain.on_target(Vector3(0, 0, -1), Vector3(2, 0, -10), 0.32, 1.0), "kaçık nişan ateş etmez")
	var lp := BotBrain.lob_pitch(15.0, 0.0)
	check(lp > 0.0 and lp < deg_to_rad(45.0), "bomba lobu düşük yay (%.1f°)" % rad_to_deg(lp))
	check(BotBrain.SKILLS.size() == Settings.BOT_SKILLS.size(), "zorluk adları eşleşir")
	var hx := 0.0
	var hv := -2.4
	var low := 0.0
	for i in 90:
		var r := Player.head_spring(hx, hv, 1.0 / 60.0)
		hx = r.x
		hv = r.y
		low = minf(low, hx)
	check(low < -0.06 and low > -0.2 and absf(hx) < 0.01, "sert inişte baş çöker ve oturur (%.2f m)" % low)
	var nx := 0.0
	var nv := -1.2
	var nod := 0.0
	var over := 0.0
	for i in 90:
		var r := Player.spring(nx, nv, 1.0 / 60.0, Player.NECK_K, Player.NECK_ZETA)
		nx = r.x
		nv = r.y
		nod = minf(nod, nx)
		over = maxf(over, nx)
	check(nod < -0.03 and nod > -0.1 and over < absf(nod) * 0.3 and absf(nx) < 0.002,
			"landing nods the head down and it settles (%.3f rad)" % nod)
	return true


func test_projectiles() -> bool:
	# adım: düşüş yarım adımla integre edilir, tünelleme yok (her kare ışın)
	var nx: Array = Bullet.step(Vector3.ZERO, Vector3(0, 0, -100), 10.0, 0.1)
	check(absf((nx[0] as Vector3).z + 10.0) < 0.001, "bullet moves speed*dt")
	check(absf((nx[0] as Vector3).y + 0.05) < 0.001, "bullet drop 0.5 g t^2")
	check(absf((nx[1] as Vector3).y + 1.0) < 0.001, "bullet velocity gains gravity")
	for id: String in WeaponDefs.ORDER:
		check(float(WeaponDefs.WEAPONS[id].get("speed", 0.0)) > 50.0, "weapon has projectile speed " + id)
		check(float(WeaponDefs.WEAPONS[id].get("zoom", 0.0)) > 0.2, "weapon has zoom " + id)
	check(float(WeaponDefs.WEAPONS["rifle"]["zoom"]) < float(WeaponDefs.WEAPONS["luger"]["zoom"]), "rifle zooms furthest")
	# önü alma: koşan hedefin uçuş süresi kadar önüne
	var def := {"speed": 100.0, "drop": 0.0}
	var at := BotBrain.lead(Vector3.ZERO, Vector3(0, 0, -50), Vector3(10, 0, 0), def, 1.0)
	check(absf(at.x - 5.0) < 0.01, "lead = vel * flight time")
	var ap := BotBrain.approach(Vector3(0, 0, -10), Vector3(0, 0, 100), Vector3(0.5, 0, 0))
	check(absf(ap.x - 0.5) < 0.01 and absf(ap.y - 0.1) < 0.01, "bullet approach distance and time")
	check(BotBrain.approach(Vector3(0, 0, -10), Vector3(0, 0, -100), Vector3.ZERO).y < 0.0, "receding bullet")
	for sk: Dictionary in BotBrain.SKILLS:
		check(sk.has("parkour") and sk.has("parry") and sk.has("lead"), "skill keys " + str(sk["name"]))
	check(float(BotBrain.SKILLS[3]["parkour"]) > float(BotBrain.SKILLS[2]["parkour"]), "brutal moves more")
	# yere tekme: zıplamadan güçlü
	var s := MoveState.new()
	s.velocity = Vector3(5, 0, 0)
	var n := Movement.kick_ground(s)
	check(n.velocity.y >= Movement.KICK_GROUND - 0.01 and n.velocity.y > Movement.JUMP, "ground kick beats a jump")
	return true




## Havada zıplama tepesi: ilk kare yerde, sonra hava; jump tuşu hold kare basılı kalır.
func _apex(hold: int) -> float:
	var s := MoveState.new()
	var prev: PlayerInput = null
	var y := 0.0
	var top := 0.0
	for i in 120:
		var inp := PlayerInput.make(Vector2.ZERO, PlayerInput.JUMP if i < hold else 0)
		s = Movement.step(s, inp, prev, i == 0, Vector3.ZERO, DT)
		y += s.velocity.y * DT
		top = maxf(top, y)
		prev = inp
		if y < 0.0:
			break
	return top


func test_variable_jump() -> bool:
	var full := _apex(60)
	var short := _apex(3)
	check(full > 1.4 and full < 1.8, "tam zıplama ~1.56 m (%.2f)" % full)
	check(short < full * 0.6 and short > 0.4, "erken bırakınca kısa zıplama (%.2f)" % short)
	check(_apex(40) > full - 0.02, "tepeden sonra bırakmak bir şey kesmez")
	# tekme takviyesi kesilmez
	var k := Movement.kick_ground(MoveState.new())
	check(not k.jump_cut, "tekme takviyesi değişken zıplamaya girmez")
	return true


func test_slope_slide() -> bool:
	var ang := deg_to_rad(27.0)
	var downhill_n := Vector3(sin(ang), cos(ang), 0)     # yüzey +x yönüne iner
	var s := MoveState.new()
	s.velocity = Vector3(14, 0, 0)
	s.sliding = true
	var crouch := PlayerInput.make(Vector2.ZERO, PlayerInput.CROUCH)
	var down := s
	var flat := s
	var up := s
	for i in 60:
		down = Movement.step(down, crouch, crouch, true, Vector3.ZERO, DT, downhill_n)
		flat = Movement.step(flat, crouch, crouch, true, Vector3.ZERO, DT, Vector3.UP)
		up = Movement.step(up, crouch, crouch, true, Vector3.ZERO, DT, Vector3(-sin(ang), cos(ang), 0))
	var dv := down.velocity.length()
	var fv := flat.velocity.length()
	check(dv > 14.0, "yokuş aşağı kayma hızlanır (%.1f)" % dv)
	check(fv < 14.0 and fv > 5.0, "düzde kayma yavaşlar (%.1f)" % fv)
	check(not up.sliding or up.velocity.length() < fv - 2.0, "yokuş yukarı daha çabuk söner")
	# uzun yokuşta sınırsız hızlanma yok (sürükleme dengeler)
	for i in 600:
		down = Movement.step(down, crouch, crouch, true, Vector3.ZERO, DT, downhill_n)
	check(down.velocity.length() < 32.0, "yokuşta uç hız sınırlı (%.1f)" % down.velocity.length())
	return true


func test_dash_keeps_speed() -> bool:
	var s := MoveState.new()
	s.velocity = Vector3(0, 0, -35)
	var d := Movement.step(s, PlayerInput.make(Vector2(0, 1), PlayerInput.DASH), null, false, Vector3.ZERO, DT)
	check(Vector3(d.velocity.x, 0, d.velocity.z).length() >= 34.9, "hızlıyken dash yavaşlatmaz")
	var slow := Movement.step(MoveState.new(), PlayerInput.make(Vector2(0, 1), PlayerInput.DASH), null, false, Vector3.ZERO, DT)
	check(near(Vector3(slow.velocity.x, 0, slow.velocity.z).length(), Movement.DASH_SPEED, 0.01), "duruştan dash 26 m/s")
	return true


func test_swing() -> bool:
	var bar := [Vector3(-3, 3, 0), Vector3(3, 3, 0)]     # x ekseni boyunca bar
	var s := MoveState.new()
	s.velocity = Vector3(0, -2, -15)                     # bara dik koşup atlayarak
	var pos := Vector3(0, 3 - Movement.HANG_OFFSET, 0)
	var g := Movement.try_grab(s, pos, [bar], false)
	check(g.hanging, "bara tutunur")
	check(near(g.velocity.length(), 15.0, 0.3), "tutunurken hız kopmaz (%.1f)" % g.velocity.length())
	# pompasız salınım enerjiyi aşmaz, bir süre sonra hâlâ sallanır
	var w := g
	var top := 0.0
	for i in 180:
		w = Movement.step(w, PlayerInput.make(), PlayerInput.make(), false, Vector3.ZERO, DT)
		top = maxf(top, w.velocity.length())
	check(top <= 15.3, "pompasız salınım hızı artmaz (%.1f)" % top)
	check(w.hanging and w.velocity.length() > 3.0 or absf(w.swing_theta) > 0.3, "salınım sürer")
	# bırakış hızı salınım hızını aynen alır
	var vel := w.velocity
	var jump := PlayerInput.make(Vector2.ZERO, PlayerInput.CROUCH)
	var r := Movement.step(w, jump, PlayerInput.make(), false, Vector3.ZERO, DT)
	check(not r.hanging, "çömelince bırakır")
	var drift := r.velocity.distance_to(vel)
	check(drift < 2.0, "bırakınca hız devam eder (fark %.2f)" % drift)
	var j := Movement.step(w, PlayerInput.make(Vector2.ZERO, PlayerInput.JUMP), PlayerInput.make(), false, Vector3.ZERO, DT)
	check(not j.hanging and j.velocity.y >= Movement.BAR_BOOST_UP - 0.01, "zıplayarak bırakış yukarı fırlatır")
	# pompalamak hızı büyütür ama sınırda durur
	var p := g
	var fast := 0.0
	for i in 1200:
		var tan := Movement.swing_tangent(p)
		var fwd := Vector2(0, 1) if p.swing_omega * tan.z <= 0.0 else Vector2(0, -1)   # hareket yönüne bas
		p = Movement.step(p, PlayerInput.make(fwd), PlayerInput.make(fwd), false, Vector3.ZERO, DT)
		fast = maxf(fast, p.velocity.length())
	check(fast > 15.5, "pompalamak salınımı büyütür (%.1f)" % fast)
	check(fast <= Movement.SWING_MAX + 0.01, "salınım hızı sınırlı (%.1f)" % fast)
	# durgun asılıyken zıplama eski bar fırlatmasını verir
	var still := Movement.try_grab(MoveState.new(), pos, [bar], false)
	var v2 := Movement.step(still, PlayerInput.make(Vector2.ZERO, PlayerInput.JUMP), PlayerInput.make(), false, Vector3.ZERO, DT)
	check(Vector3(v2.velocity.x, 0, v2.velocity.z).length() >= Movement.BAR_BOOST_H - 0.1, "durgunken bardan fırlama")
	return true


func test_move_mode() -> bool:
	var s := MoveState.new()
	check(Movement.mode(s, true) == "ground", "yer")
	s.sliding = true
	check(Movement.mode(s, true) == "slide", "kayma")
	s.hook_on = true
	check(Movement.mode(s, true) == "grapple", "kanca kaymayı geçer")
	s.hanging = true
	check(Movement.mode(s, false) == "swing", "salınım kancayı geçer")
	s.mantling = true
	check(Movement.mode(s, false) == "mantle", "tırmanma her şeyi geçer")
	return true


## İstismar araması: düz zeminde 10 sn boyunca kayma-zıplama zinciri, dash ve tekme spam'i
## sınırsız hız üretmemeli.
func test_no_runaway_speed() -> bool:
	var s := MoveState.new()
	var prev: PlayerInput = null
	var on_floor := true
	var y := 0.0
	var top := 0.0
	for i in 600:
		var b := 0
		if on_floor:
			b = PlayerInput.CROUCH if i % 20 < 10 else PlayerInput.JUMP
		elif i % 30 == 0:
			b = PlayerInput.DASH
		var inp := PlayerInput.make(Vector2(0, 1), b)
		s = Movement.step(s, inp, prev, on_floor, Vector3.ZERO, DT)
		y += s.velocity.y * DT
		if y <= 0.0:
			y = 0.0
			s.velocity.y = 0.0
			on_floor = true
		else:
			on_floor = false
		if not on_floor and s.dash_left <= 0.0:
			top = maxf(top, Vector3(s.velocity.x, 0, s.velocity.z).length())
		prev = inp
	check(top < Movement.DASH_SPEED + 2.0, "kayma-zıplama + dash zinciri sınırlı (%.1f)" % top)
	return true


## Denge çerçevesi: tabloyu CI günlüğüne yazar ve sınırları denetler.
func test_weapon_balance() -> bool:
	print("silah      atış  gövde(atış/sn)  kafa(atış/sn)  ani DPS  sürekli DPS  doldurma%  20m uçuş")
	var best_burst := ""
	var best_ttk := ""
	for id: String in WeaponDefs.ORDER:
		var b := WeaponDefs.balance(id)
		print("%-10s %5.0f  %d / %.2f       %d / %.2f      %5.0f     %5.0f       %3.0f%%     %.2f" % [id, b["shot"], b["body_shots"], b["body_ttk"],
			b["head_shots"], b["head_ttk"], b["burst_dps"], b["sustained_dps"], 100.0 * b["reload_down"], b["flight_20m"]])
		check(b["body_ttk"] >= 0.45 and b["body_ttk"] <= 3.2, "gövde TTK makul aralıkta: " + id)
		var d: Dictionary = WeaponDefs.WEAPONS[id]
		if b["head_shots"] == 1:
			check(float(d["interval"]) >= 0.9 and int(d["pellets"]) == 1, "tek atışta kafadan öldüren yavaş ve isabetli: " + id)
		if best_burst == "" or b["burst_dps"] > WeaponDefs.balance(best_burst)["burst_dps"]:
			best_burst = id
		if best_ttk == "" or b["body_ttk"] < WeaponDefs.balance(best_ttk)["body_ttk"]:
			best_ttk = id
	check(WeaponDefs.balance("shotgun")["head_shots"] >= 2, "pompalı kafadan tek atmaz")
	# en hızlı öldüren silah, ani DPS'te de tek başına öne çıkmasın (hepsinin birden en iyisi yok)
	var sustained_best := ""
	for id: String in WeaponDefs.ORDER:
		if sustained_best == "" or WeaponDefs.balance(id)["sustained_dps"] > WeaponDefs.balance(sustained_best)["sustained_dps"]:
			sustained_best = id
	check(not (best_burst == best_ttk and best_ttk == sustained_best), "tek silah her ölçüde en iyi değil (%s/%s/%s)" % [best_burst, best_ttk, sustained_best])
	return true


func test_move_spread() -> bool:
	var rev: Dictionary = WeaponDefs.WEAPONS["luger"]
	check(WeaponDefs.spread_for(rev, 0.0, false, false, false) == 0.0, "duran tabanca tam isabet")
	check(WeaponDefs.spread_for(rev, 12.0, false, false, false) > 0.0, "koşarken biraz sapma")
	var fly := WeaponDefs.spread_for(rev, 30.0, true, false, false)
	check(near(fly, float(rev["move_spread"]), 0.001), "hızlı uçuşta tam sapma")
	check(WeaponDefs.spread_for(rev, 30.0, true, false, true) < fly, "nişan sapmayı azaltır")
	check(WeaponDefs.spread_for(rev, 20.0, false, true, false) < WeaponDefs.spread_for(rev, 20.0, false, false, false), "kayma koşudan isabetli")
	var rifle: Dictionary = WeaponDefs.WEAPONS["rifle"]
	check(WeaponDefs.spread_for(rifle, 0.0, false, false, false) > 1.0 and WeaponDefs.spread_for(rifle, 0.0, false, false, true) == 0.0, "tüfek nişansız sapar, nişanla tam isabet")
	var rng := RandomNumberGenerator.new()
	var d := WeaponDefs.pellet_dirs(Vector3.FORWARD, 1, 2.0, rng)
	check(d.size() == 1 and d[0].angle_to(Vector3.FORWARD) <= deg_to_rad(2.0) + 0.001, "tek mermi koni içinde sapar")
	return true


func test_anim_driver() -> bool:
	check(AnimDriver.sector(Vector3(0, 0, -5), 0) == 0, "ileri sektör")
	check(AnimDriver.sector(Vector3(5, 0, 0), 0) == 1, "sağ sektör")
	check(AnimDriver.sector(Vector3(0, 0, 5), 0) == 2, "geri sektör")
	# 55°: ileriden sağa geçiş sınırı aşıldı ama histerezis içinde → ileri kalır
	var d55 := Vector3(sin(deg_to_rad(55.0)), 0, -cos(deg_to_rad(55.0)))
	check(AnimDriver.sector(d55, 0) == 0, "sınırda yön titremez")
	check(AnimDriver.sector(d55, 1) == 1, "sağdaysa sağda kalır")
	var d70 := Vector3(sin(deg_to_rad(70.0)), 0, -cos(deg_to_rad(70.0)))
	check(AnimDriver.sector(d70, 0) == 1, "histerezis aşılınca geçer")
	check(AnimDriver.landing_clip(5.0) == "" and AnimDriver.landing_clip(12.0) == "Jump_Land" and AnimDriver.landing_clip(25.0) == "MX_Land", "iniş sertliğe göre")
	check(near(AnimDriver.loco_scale("Jog_Fwd_Loop", 10.0), 1.0, 0.001) and AnimDriver.loco_scale("Jog_Fwd_Loop", 13.0) > 1.2, "koşu klibi hıza bağlı")
	check(AnimDriver.loco_scale("MX_Slide", 20.0) == 1.0, "koşu dışı klipler etkilenmez")
	return true


## Havada bakışı çevirerek yana basmak (Quake strafe) hızı sınırsız büyütmemeli.
func test_air_strafe_no_gain() -> bool:
	var s := MoveState.new()
	s.velocity = Vector3(0, 0, -20)
	var yaw := 0.0
	var prev: PlayerInput = null
	for i in 300:
		yaw += 0.03
		var inp := PlayerInput.make(Vector2(1, 0), 0, yaw)       # sağa bas, sağa dön
		s = Movement.step(s, inp, prev, false, Vector3.ZERO, DT)
		s.velocity.y = 0.0
		prev = inp
	var hs := Vector3(s.velocity.x, 0, s.velocity.z).length()
	check(hs <= 20.05, "havada strafe hız kazandırmaz (%.1f)" % hs)
	return true


## Havada hızlıyken yön değiştirebilmek ama hız kazanmamak; yavaşken koşu hızına çıkabilmek.
func test_air_redirect() -> bool:
	var s := MoveState.new()
	s.velocity = Vector3(0, 0, -25)
	var prev: PlayerInput = null
	for i in 60:
		var inp := PlayerInput.make(Vector2(1, 0), 0, 0.0)
		s = Movement.step(s, inp, prev, false, Vector3.ZERO, DT)
		prev = inp
	var h := Vector3(s.velocity.x, 0, s.velocity.z)
	check(h.x > 3.0, "havada yana yön değiştirir (%.1f)" % h.x)
	check(h.length() <= 25.05, "yön değişimi hız eklemez (%.1f)" % h.length())
	var slow := MoveState.new()
	prev = null
	for i in 120:
		var inp := PlayerInput.make(Vector2(0, 1), 0, 0.0)
		slow = Movement.step(slow, inp, prev, false, Vector3.ZERO, DT)
		prev = inp
	check(near(Vector3(slow.velocity.x, 0, slow.velocity.z).length(), Movement.RUN, 0.2), "havada duruştan koşu hızına çıkılır")
	return true


## Kanca + zıplama zinciri: her bırakış hızı büyütür ama sınırda durur.
func test_hook_jump_chain() -> bool:
	var s := MoveState.new()
	s.velocity = Vector3(0, 0, -30)
	for i in 20:
		s.hook_on = true
		s = Movement.hook_release(s, true)
	var hs := Vector3(s.velocity.x, 0, s.velocity.z).length()
	check(hs <= Movement.HOOK_JUMP_CAP + 0.01, "kanca-zıplama zinciri sınırlı (%.1f)" % hs)
	var one := MoveState.new()
	one.velocity = Vector3(0, 0, -15)
	one.hook_on = true
	one = Movement.hook_release(one, true)
	check(Vector3(one.velocity.x, 0, one.velocity.z).length() > 17.0, "tek kanca-zıplaması hız katar")
	return true


## Bot modeline AnimationTree kurulur: yürüme karışımı, hareket geçişleri, üst gövde katmanı.
func test_anim_tree() -> bool:
	var model := GladiatorModel.instantiate(GladiatorModel.CHARACTER)
	check(model != null, "savaşçı modeli yüklenir")
	if model == null:
		return true
	root.add_child(model)
	var ap := GladiatorModel.player_of(model)
	var d := AnimDriver.new()
	check(d.setup(model, ap), "animasyon ağacı kurulur")
	check(d.tree != null and d.tree.active, "ağaç etkin")
	var bs := (d.tree.tree_root as AnimationNodeBlendTree).get_node("loco") as AnimationNodeBlendSpace2D
	check(bs.get_blend_point_count() == AnimDriver.LOCO_POINTS.size(), "yürüme karışımında %d nokta" % AnimDriver.LOCO_POINTS.size())
	var up := (d.tree.tree_root as AnimationNodeBlendTree).get_node("fire") as AnimationNodeOneShot
	check(up.filter_enabled, "ateş katmanı sadece üst gövde")
	# sürüş: kayma girişine geçer, koşuda karışıma döner
	d.update(ap, Vector3(0, 0, -12), 0.0, RemotePlayer.F_FLOOR | RemotePlayer.F_SLIDE, false, DT)
	check(d.cur == "MX_Slide", "kayma girişi (%s)" % d.cur)
	d.update(ap, Vector3(0, 0, -12), 0.0, RemotePlayer.F_FLOOR, false, DT)
	check(d.cur == "loco", "koşuda yürüme karışımı (%s)" % d.cur)
	var bp: Vector2 = d.tree.get("parameters/loco/blend_position")
	check(near(bp.y, 1.0, 0.01), "karışım konumu ileri koşu")
	model.free()
	return true


## Durum karmaşası araması: rastgele girdi, zemin/duvar, kanca, bar ve tırmanma olaylarıyla 20 000 adım.
## Birbirini dışlayan modlar aynı anda açık kalmamalı, hız sonlu ve makul kalmalı.
func test_state_fuzz() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bar := [Vector3(-5, 3, 0), Vector3(5, 3, 0)]
	var s := MoveState.new()
	var prev: PlayerInput = null
	var pos := Vector3.ZERO
	var bad := {}
	var top := 0.0
	for i in 20000:
		var btn := 0
		for b in [PlayerInput.JUMP, PlayerInput.DASH, PlayerInput.CROUCH]:
			if rng.randf() < 0.08:
				btn |= b
		var inp := PlayerInput.make(Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)), btn, rng.randf() * TAU)
		var on_floor := pos.y <= 0.0
		var wall := Vector3(1, 0, 0) if rng.randf() < 0.05 else Vector3.ZERO
		var fn := Vector3.UP.rotated(Vector3.RIGHT, rng.randf_range(-0.4, 0.4)) if on_floor else Vector3.UP
		var ev := rng.randf()
		if ev < 0.01 and not s.hanging:
			s = Movement.hook_attach(s, pos, pos + Vector3(rng.randf_range(-10, 10), 8, rng.randf_range(-10, 10)))
		elif ev < 0.02 and s.hook_on:
			s = Movement.hook_release(s, rng.randf() < 0.5)
		elif ev < 0.03:
			s = Movement.try_grab(s, Vector3(rng.randf_range(-4, 4), 3 - Movement.HANG_OFFSET, rng.randf_range(-0.5, 0.5)), [bar], on_floor)
		elif ev < 0.035 and not on_floor and not s.hanging and not s.hook_on:
			s = Movement.mantle_start(s, pos + Vector3(0, 1.2, 0.8))
		elif ev < 0.045:
			s = Movement.kick_pogo(s) if not on_floor else Movement.kick_ground(s)
		if s.mantling:
			s = Movement.mantle(s, pos, DT)
		else:
			s = Movement.step(s, inp, prev, on_floor, wall, DT, fn)
			s = Movement.rope(s, pos, DT)
		pos += s.velocity * DT
		if pos.y < 0.0:
			pos.y = 0.0
			if s.velocity.y < 0.0:
				s.velocity.y = 0.0
		if pos.y > 60.0:
			pos.y = 60.0
		prev = inp
		var pairs := {"hang+hook": s.hanging and s.hook_on, "hang+slide": s.hanging and s.sliding, "hang+dash": s.hanging and s.dash_left > 0.0,
			"mantle+hook": s.mantling and s.hook_on, "mantle+hang": s.mantling and s.hanging, "dash+slam": s.dash_left > 0.0 and s.slamming,
			"slide+air": s.sliding and not on_floor and pos.y > 0.5, "climb+hook": s.climbing and s.hook_on, "hang+climb": s.hanging and s.climbing}
		for k: String in pairs:
			if pairs[k]:
				bad[k] = int(bad.get(k, 0)) + 1
		top = maxf(top, s.velocity.length())
		check(is_finite(s.velocity.x) and is_finite(s.velocity.y) and is_finite(s.velocity.z), "hız sonlu") if i % 5000 == 0 else null
	check(bad.is_empty(), "dışlayan modlar çakışmaz %s" % str(bad))
	check(top < Movement.SLAM_SPEED + 30.0, "hız makul sınırda (%.1f)" % top)
	return true


## İptal kuralları (tasarim.md'deki tabloyla aynı).
func test_cancel_rules() -> bool:
	var air := PlayerInput.make()
	# zıplama kaymayı keser, hız korunur
	var sl := MoveState.new()
	sl.sliding = true
	sl.velocity = Vector3(0, 0, -16)
	var j := Movement.step(sl, PlayerInput.make(Vector2.ZERO, PlayerInput.JUMP | PlayerInput.CROUCH), PlayerInput.make(Vector2.ZERO, PlayerInput.CROUCH), true, Vector3.ZERO, DT)
	check(not j.sliding and j.velocity.y > 0.0 and absf(j.velocity.z) > 15.0, "zıplama kaymayı keser, hız korunur")
	# dash çakılmayı keser, çakılma dash'i keser
	var sm := MoveState.new()
	sm.slamming = true
	var d := Movement.step(sm, PlayerInput.make(Vector2(0, 1), PlayerInput.DASH), air, false, Vector3.ZERO, DT)
	check(not d.slamming and d.dash_left > 0.0, "dash çakılmayı keser")
	var ds := MoveState.new()
	ds.dash_left = 0.1
	var c := Movement.step(ds, PlayerInput.make(Vector2.ZERO, PlayerInput.CROUCH), air, false, Vector3.ZERO, DT)
	check(c.slamming and c.dash_left <= 0.0, "çakılma dash'i keser")
	# kanca kaymayı, dash'i, çakılmayı keser
	var k := MoveState.new()
	k.sliding = true
	k.dash_left = 0.1
	k.slamming = true
	var h := Movement.hook_attach(k, Vector3.ZERO, Vector3(0, 8, -10))
	check(h.hook_on and not h.sliding and h.dash_left == 0.0 and not h.slamming, "kanca kayma/dash/çakılmayı keser")
	# bara tutunmak kancayı keser; asılıyken kanca atılmaz
	var g := Movement.try_grab(h, Vector3(0, 3 - Movement.HANG_OFFSET, 0), [[Vector3(-3, 3, 0), Vector3(3, 3, 0)]], false)
	check(g.hanging and not g.hook_on, "tutunma kancayı keser")
	check(not Movement.hook_attach(g, Vector3.ZERO, Vector3(0, 8, -10)).hook_on, "asılıyken kanca yok")
	# tırmanma kancayı ve dash'i keser; tırmanırken tutunma yok
	var m := Movement.mantle_start(h, Vector3(0, 1.5, -1))
	check(m.mantling and not m.hook_on, "tırmanma kancayı keser")
	check(not Movement.try_grab(m, Vector3(0, 3 - Movement.HANG_OFFSET, 0), [[Vector3(-3, 3, 0), Vector3(3, 3, 0)]], false).hanging, "tırmanırken tutunma yok")
	# yere değmek kayma dışı hava durumlarını sıfırlar (sekme ve duvar zıplama hakkı yenilenir)
	var w := MoveState.new()
	w.wall_jumps = 3
	w.punch_bounces = 2
	w.climb_used = true
	var land := Movement.step(w, air, air, true, Vector3.ZERO, DT)
	check(land.wall_jumps == 0 and land.punch_bounces == 0 and not land.climb_used, "inişte hava hakları yenilenir")
	return true


func test_combat_rules() -> bool:
	# elle doldurma ateşle kesilir (mermi varsa), boş şarjör doldurması kesilmez
	var w := WeaponState.new()
	w.def = WeaponDefs.WEAPONS["luger"]
	w.ammo = 3
	w.start_reload()
	check(w.reloading() and w.cancel_reload() and not w.reloading() and w.can_fire(), "ateş elle doldurmayı keser")
	w.ammo = 0
	w.start_reload()
	check(not w.cancel_reload() and w.reloading(), "boş şarjör doldurması kesilmez")
	# mermi ömrü menzil kadar
	check(near(Bullet.life_for(WeaponDefs.WEAPONS["shotgun"]), 60.0 / 420.0, 0.001), "pompalı saçması 60 m'de söner")
	# hareketli hedef: 30 m'de koşan (12 m/s) rakibe mermi yolda en fazla bir gövde genişliği (0.6 m) kaçar
	for id: String in WeaponDefs.ORDER:
		var lead := 30.0 / float(WeaponDefs.WEAPONS[id]["speed"]) * Movement.RUN
		check(lead < 0.9, "%s hits a running target at 30 m without huge lead (%.2f m)" % [id, lead])
	# nişan sapması: nişanda ayakta dururken tabanca/tüfek tam isabet
	check(WeaponDefs.spread_for(WeaponDefs.WEAPONS["rifle"], 0.0, false, false, true) == 0.0, "rifle ADS standing is pinpoint")
	check(Bullet.life_for(WeaponDefs.WEAPONS["rifle"]) <= Bullet.LIFE, "ömür üst sınırı")
	# momentum ödülü
	check(WeaponDefs.momentum_mult(0.0) == 1.0 and WeaponDefs.momentum_mult(-20.0) == 1.0, "durgun / uzaklaşırken ödül yok")
	check(near(WeaponDefs.momentum_mult(26.0), 1.5, 0.001) and near(WeaponDefs.momentum_mult(16.0), 1.25, 0.001), "hıza göre +%50'ye kadar")
	return true


const MainScript := preload("res://scripts/main.gd")

func test_rival_fairness() -> bool:
	# doğma: görülmeyen en uzak nokta; hepsi görünürse en uzak
	var sps := [Vector3(10, 0, 0), Vector3(30, 0, 0), Vector3(20, 0, 0)]
	var seen_far := func(sp: Vector3) -> bool: return sp.x > 25.0
	check(MainScript.pick_spawn(sps, Vector3.ZERO, seen_far, Vector3.ZERO) == Vector3(20, 0, 0), "görüş hattındaki en uzak nokta yerine yeterince uzak gizli olan")
	var near_hidden := func(sp: Vector3) -> bool: return sp.x > 15.0
	check(MainScript.pick_spawn(sps, Vector3.ZERO, near_hidden, Vector3.ZERO) == Vector3(30, 0, 0), "yakındaki (10 m) gizli nokta yerine en uzak")
	var all_seen := func(_sp: Vector3) -> bool: return true
	check(MainScript.pick_spawn(sps, Vector3.ZERO, all_seen, Vector3.ZERO) == Vector3(30, 0, 0), "hepsi görünürse en uzak")
	# tek atışta öldüren silahlar uyarı ister
	for id: String in WeaponDefs.ORDER:
		var one_shot: bool = WeaponDefs.balance(id)["head_shots"] == 1
		check(not one_shot or BotBrain.needs_telegraph(id), "tek atış silahı uyarılı: " + id)
	check(BotBrain.TELEGRAPH >= 0.3, "uyarı insan tepki süresinden uzun")
	# vurulma tepkisi kafa ve ağır vuruşta büyür
	var light := BotBrain.stagger_for(18.0, "body")
	var heavy := BotBrain.stagger_for(70.0, "body")
	var head := BotBrain.stagger_for(70.0, "head")
	check(heavy.x > light.x and head.x > heavy.x and head.y > light.y, "sarsıntı hasarla ve kafada büyür")
	return true
