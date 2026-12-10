extends RefCounted
## Duman testi ("-- --smoke") ve ekran görüntüleri ("-- --shots").


static func run(main: Node) -> void:
	var tree := main.get_tree()
	await _frames(tree, 10)
	var p: Player = main.player
	# doğma noktası kumun üstünde (ışın 2 m içinde zemine değer)
	var space := p.get_world_3d().direct_space_state
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP, p.global_position + Vector3.DOWN * 2.0, 1))
	if down.is_empty():
		push_error("SMOKE: doğma noktasının altında zemin yok")
	# İnceleme 1: duvara doğru koşu + üç dash: arena dışına çıkılmaz
	p.feed(PlayerInput.make(Vector2(0, 1), 0, PI))
	await _physics(tree, 60)
	for i in 3:
		p.feed(PlayerInput.make(Vector2(0, 1), PlayerInput.DASH, PI))
		await _physics(tree, 1)
		p.feed(PlayerInput.make(Vector2(0, 1), 0, PI))
		await _physics(tree, 20)
	_inside(main, p, "dash")
	# 300 adım rastgele dash/çakılma/zıplama: arena içinde kalır
	_reset(p, main.arena.spawn)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 300:
		var b := 0
		if i % 17 == 0:
			b |= PlayerInput.DASH
		if i % 23 == 0:
			b |= PlayerInput.JUMP
		if i % 41 == 20:
			b |= PlayerInput.CROUCH
		p.feed(PlayerInput.make(Vector2(r.randf_range(-1, 1), 1), b, r.randf_range(0, TAU)))
		await tree.physics_frame
	_inside(main, p, "rastgele")
	# bar: havada bara yakın tutunur, zıplayınca bakılan yöne fırlar
	var bar0: Array = p.bars[0]
	_reset(p, (bar0[0] + bar0[1]) / 2.0 - Vector3.UP * (Movement.HANG_OFFSET - 0.2))
	p.feed(PlayerInput.make(Vector2.ZERO, 0, PI * 0.5, 0.0))
	await _physics(tree, 4)
	if not p.state.hanging:
		push_error("SMOKE: bara tutunulamadı")
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.JUMP, PI * 0.5, 0.0))
	await _physics(tree, 2)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, PI * 0.5, 0.0))
	if p.state.hanging or Vector2(p.velocity.x, p.velocity.z).length() < 10.0:
		push_error("SMOKE: bardan fırlama olmadı (yatay %.1f)" % Vector2(p.velocity.x, p.velocity.z).length())
	await _physics(tree, 40)
	# salınma: bara hızla gelen oyuncu hızını kaybetmeden sarkaç gibi sallanır, bırakınca hız devam eder
	var bar: Array = p.bars[0]
	var mid: Vector3 = (bar[0] + bar[1]) / 2.0
	var axis: Vector3 = (bar[1] - bar[0]).normalized()
	var perp := axis.cross(Vector3.UP).normalized()
	_reset(p, mid - Vector3.UP * Movement.HANG_OFFSET - perp * 0.3)
	p.state.velocity = perp * 14.0
	p.velocity = p.state.velocity
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, 0.0))
	await _physics(tree, 2)
	var start := p.global_position
	await _physics(tree, 18)
	var moved := p.global_position.distance_to(start)
	if not p.state.hanging or moved < 1.0:
		push_error("SMOKE: salınma olmadı (asılı %s, yol %.1f m, ω %.2f)" % [p.state.hanging, moved, p.state.swing_omega])
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.CROUCH, 0.0, 0.0))
	await _physics(tree, 2)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, 0.0))
	if p.state.hanging or p.velocity.length() < 3.0:
		push_error("SMOKE: salınımdan bırakınca hız gitti (%.1f)" % p.velocity.length())
	await _physics(tree, 40)
	# kanca: sağ tık duvara takılır, oyuncuyu çeker; bırakınca kopar
	_reset(p, Vector3(-18, 0.1, 0))         # batı bloğunun ilk katına bakar (yüz x=-24, 5 m)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, PI * 0.5, 0.35))
	await _physics(tree, 2)
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.GRAPPLE, PI * 0.5, 0.35))
	await _physics(tree, 45)
	if p.global_position.x > -20.0 and p.global_position.y < 1.5:
		push_error("SMOKE: kanca çekmedi (x %.1f y %.1f)" % [p.global_position.x, p.global_position.y])
	p.feed(PlayerInput.make(Vector2.ZERO, 0, PI * 0.5, 0.35))
	await _physics(tree, 2)
	if p.state.hook_on:
		push_error("SMOKE: kanca bırakılınca kopmadı")
	await _physics(tree, 60)
	# duvara yumruk: havada duvardan geri seker
	_reset(p, Vector3(30, 3.0, SpillwayBuilder.SIZE - 1.4))     # güney çevre duvarına bakar
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.PUNCH, PI, 0.0))
	await _physics(tree, 2)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, PI, 0.0))
	if p.velocity.z > -5.0:
		push_error("SMOKE: duvara yumruk sekmedi (vz %.1f)" % p.velocity.z)
	await _physics(tree, 30)
	# Bulgu 1: haritadan düşen oyuncu haritaya geri döner (varsayılan: son sağlam zemine)
	var lg := p.last_ground
	_reset(p, Vector3(0, -40, 0))
	await _physics(tree, 3)
	if p.global_position.y < main.arena.bounds.position.y + 5.0 or (lg != Vector3.INF and p.global_position.distance_to(lg) > 6.0):
		push_error("SMOKE: düşen oyuncu geri dönmedi %s" % p.global_position)
	# alçak tavan: kayma tavan altında biterse oyuncu ayağa kalkıp sıkışmaz, çömelerek çıkar
	var lid := StaticBody3D.new()
	var lid_shape := CollisionShape3D.new()
	var lid_box := BoxShape3D.new()
	lid_box.size = Vector3(60, 0.4, 60)       # geniş: kayma nerede biterse bitsin tavan altında
	lid_shape.shape = lid_box
	lid.add_child(lid_shape)
	main.add_child(lid)
	var lid_at: Vector3 = main.arena.spawn + Vector3(0, 0, -10)
	lid.global_position = lid_at + Vector3(0, 1.45, 0)
	_reset(p, lid_at + Vector3(0, 0.05, 0))
	p.state.sliding = true                       # kayma burada, tavanın altında biter
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.CROUCH, 0.0, 0.0))
	await _physics(tree, 3)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, 0.0))
	await _physics(tree, 200)
	var dy: float = p.global_position.y - lid_at.y
	if absf(dy) > 0.3 or p._capsule.height > 1.5:
		push_error("SMOKE: tavan altında ayağa kalkıp sıkıştı (dy %.2f, boy %.1f)" % [dy, p._capsule.height])
	lid.queue_free()
	await _physics(tree, 2)
	# hedef mankene 8 m'den üç el ateş
	_reset(p, main.dummy.global_position + Vector3(0, 0.1, 8))
	await _physics(tree, 5)
	for i in 3:
		p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.FIRE, 0.0, -0.03))
		await _physics(tree, 1)
		p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.03))
		await _physics(tree, 12)
	var hp_after_shots: float = main.dummy.health.hp
	if hp_after_shots >= Dummy.HP:
		push_error("SMOKE: tabanca mankene isabet etmedi")
	# her silah: seç, bekle, mankene ateş et, can düşsün
	for id: String in WeaponDefs.ORDER:
		p.weapons.select(id)
		var before: float = main.dummy.health.hp
		_reset(p, main.dummy.global_position + Vector3(0, 0.1, 6))
		await _physics(tree, 25)
		var aim_b := PlayerInput.AIM if id == "rifle" else 0      # tüfek nişansız sapar: dürbünle ateş
		p.feed(PlayerInput.make(Vector2.ZERO, aim_b, 0.0, -0.03))
		await _physics(tree, 12)
		# saçılma rastgele: en fazla üç atışta bir isabet yeter
		for shot in 3:
			p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.FIRE | aim_b, 0.0, -0.03))
			await _physics(tree, 1)
			p.feed(PlayerInput.make(Vector2.ZERO, aim_b, 0.0, -0.03))
			await _physics(tree, 10)
			if main.dummy.health.hp < before:
				break
			await _physics(tree, int(WeaponDefs.WEAPONS[id]["interval"] * 60.0) + 2)
		p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.03))
		if main.dummy.health.hp >= before:
			push_error("SMOKE: %s mankene isabet etmedi" % id)
		main.dummy.health.hp = Dummy.HP
	# doldurma kilidi yok: yarı şarjörde R, ardından ateş doldurmayı keser ve atış çıkar
	p.weapons.select("smg")
	_reset(p, main.dummy.global_position + Vector3(0, 0.1, 6))
	await _physics(tree, 25)
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.FIRE, 0.0, -0.03))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.03))
	await _physics(tree, 25)
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.RELOAD, 0.0, -0.03))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.03))
	await _physics(tree, 5)
	var ammo_before: int = p.weapons.pistol.ammo
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.FIRE, 0.0, -0.03))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.03))
	await _physics(tree, 2)
	if p.weapons.pistol.ammo != ammo_before - 1 or p.weapons.pistol.reloading():
		push_error("SMOKE: ateş elle doldurmayı kesmedi (mermi %d -> %d)" % [ammo_before, p.weapons.pistol.ammo])
	main.dummy.health.hp = Dummy.HP
	p.weapons.select("luger")
	hp_after_shots = main.dummy.health.hp
	# 1.5 m'den yumruk
	_reset(p, main.dummy.global_position + Vector3(0, 0.1, 1.5))
	await _physics(tree, 3)
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.PUNCH, 0.0, -0.2))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.2))
	await _physics(tree, 3)
	if main.dummy.health.hp > hp_after_shots - 34.0:
		push_error("SMOKE: yumruk mankene isabet etmedi (%.0f -> %.0f)" % [hp_after_shots, main.dummy.health.hp])
	# 2 m'den kürek (V): vuruş savuruşun ortasında iner
	main.dummy.health.hp = Dummy.HP
	_reset(p, main.dummy.global_position + Vector3(0, 0.1, 2.0))
	await _physics(tree, 3)
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.MELEE, 0.0, -0.2))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.2))
	await _physics(tree, 20)
	if main.dummy.health.hp > Dummy.HP - 55.0:
		push_error("SMOKE: kürek mankene isabet etmedi (%.0f)" % main.dummy.health.hp)
	main.dummy.health.hp = Dummy.HP
	# savuşturma (F): karşıdan gelen mermi geri döner
	_reset(p, main.dummy.global_position + Vector3(0, 0.1, 10))
	await _physics(tree, 30)        # kürek toparlanması bitsin
	var eye: Vector3 = p.aim_origin()
	var got := {"n": 0}
	p.weapons.parried.connect(func(_pos: Vector3) -> void: got["n"] += 1)
	Bullet.spawn(p.get_parent(), eye + Vector3(0, 0, -12), Vector3(0, 0, 150), main.dummy, null, {"damage": 10.0})
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.PARRY, 0.0, 0.0))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, 0.0))
	await _physics(tree, 4)
	if got["n"] == 0:
		push_error("SMOKE: mermi savuşturulamadı (can %.0f)" % p.health.hp)
	# savuşturma: gelen bomba da geri döner (tek kez)
	await _physics(tree, 40)
	var before_n: int = got["n"]
	var gr := Grenade.new()
	p.get_parent().add_child(gr)
	gr.global_position = p.aim_origin() + Vector3(0, 0, -4)
	gr.linear_velocity = Vector3(0, 0, 14)
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.PARRY, 0.0, 0.0))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, 0.0))
	await _physics(tree, 14)
	if got["n"] - before_n != 1:
		push_error("SMOKE: bomba savuşturma %d kez" % (got["n"] - before_n))
	elif is_instance_valid(gr) and gr.linear_velocity.z > 0.0:
		push_error("SMOKE: savuşturulan bomba hâlâ oyuncuya geliyor")
	p.health.hp = p.health.max_hp
	await _physics(tree, 45)
	# öldürme: manken devrilir, öldürme efekti çalışır
	_reset(p, main.dummy.global_position + Vector3(0, 0.1, 6))
	await _physics(tree, 25)
	main.dummy.health.hp = 5.0              # hemen önce: 3 sn vurulmayan manken canını doldurur
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.FIRE, 0.0, -0.03))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.03))
	await _physics(tree, 3)
	if not main.dummy.dead:
		push_error("SMOKE: manken ölmedi")
	# Spillway: doğma noktalarında zemin, rampalardan birinci kata çıkış, kanal yamacından kayarak iniş
	main.set_map("spillway")
	await _physics(tree, 3)
	if not (main.arena is SpillwayBuilder) or p.bars.size() != SpillwayBuilder.SPILL_PAIRS.size():
		push_error("SMOKE: Spillway haritasına geçilemedi")
	space = p.get_world_3d().direct_space_state
	for sp: Vector3 in Maps.spawns("spillway"):
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(sp + Vector3.UP, sp + Vector3.DOWN * 2.0, 1))
		if hit.is_empty() or not space.intersect_ray(PhysicsRayQueryParameters3D.create(sp + Vector3.UP * 0.9, sp + Vector3.UP * 1.0, 1)).is_empty():
			push_error("SMOKE: spillway doğma noktası hatalı %s" % sp)
	for rs: Dictionary in main.arena.ramp_starts:
		_reset(p, rs["pos"])
		var rd: Vector3 = rs["dir"]
		var high := -99.0
		p.feed(PlayerInput.make(Vector2(0, 1), 0, atan2(-rd.x, -rd.z)))
		for i in 150:
			await tree.physics_frame
			high = maxf(high, p.global_position.y)
		if high < float(rs["top"]) - 0.3:
			push_error("SMOKE: spillway rampasından çıkılamadı (en yüksek %.1f)" % high)
	_reset(p, Vector3(SpillwayBuilder.CANAL_SLOPE + 2.0, 0.1, -20))
	p.feed(PlayerInput.make(Vector2(0, 1), PlayerInput.CROUCH, PI * 0.5))
	await _physics(tree, 90)
	if p.global_position.y > -SpillwayBuilder.CANAL_D + 0.5:
		push_error("SMOKE: kanala inilemedi (y %.1f)" % p.global_position.y)
	# kenara tırmanma: alçak siper bloğuna zıplayıp tutunarak çıkılır
	var cv: Array = SpillwayBuilder.SPILL_COVER[0]
	var cv_size: Vector3 = cv[1]
	_reset(p, Vector3(cv[0].x, 0.1, cv[0].y + cv_size.z / 2.0 + 1.2))
	await _physics(tree, 2)
	p.feed(PlayerInput.make(Vector2(0, 1), PlayerInput.JUMP, 0.0))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2(0, 1), 0, 0.0))
	var on_top := false
	for i in 90:
		await tree.physics_frame
		on_top = on_top or (p.is_on_floor() and p.global_position.y > cv_size.y - 0.2)
	if not on_top:
		push_error("SMOKE: kenara tırmanılamadı %s" % p.global_position)
	_inside(main, p, "spillway")
	# duvar kayması: su alma kulesinin yanında duvara bastırarak düş
	var tw: Vector3 = SpillwayBuilder.INTAKE
	_reset(p, tw + Vector3(SpillwayBuilder.INTAKE_R + 0.45, 23.5, 0))
	p.feed(PlayerInput.make(Vector2(-1, 0), 0, 0.0))
	await _physics(tree, 30)
	if not p.state.wall_sliding or p.velocity.y < -Movement.WALL_SLIDE_SPEED - 1.0:
		push_error("SMOKE: duvar kayması yok (vy %.1f)" % p.velocity.y)
	# duvar tırmanışı: siloya havada koşarak çarp, ileri basmaya devam et: sekmeden yukarı koşar
	_reset(p, tw + Vector3(SpillwayBuilder.INTAKE_R + 2.5, 0.5, 0))
	p.state.velocity = Vector3(-12, 3, 0)
	p.velocity = p.state.velocity
	p.feed(PlayerInput.make(Vector2(0, 1), 0, PI * 0.5))
	var y0 := p.global_position.y
	var climbed := false
	var ytop := y0
	for i in 50:
		await tree.physics_frame
		climbed = climbed or p.state.climbing
		ytop = maxf(ytop, p.global_position.y)
	if not climbed or ytop < y0 + 2.5:
		push_error("SMOKE: duvara koşup tırmanılamadı (tırmandı %s, +%.1f m)" % [climbed, ytop - y0])
	if p.global_position.x > tw.x + SpillwayBuilder.INTAKE_R + 3.0:
		push_error("SMOKE: duvardan sekip uzaklaştı (x %.1f)" % p.global_position.x)
	# tekme pogo: havada yere tekme yukarı sıçratır
	_reset(p, Vector3(30, 0.5, 30))
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -1.5))
	await _physics(tree, 2)
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.PUNCH, 0.0, -1.5))
	await _physics(tree, 2)
	if p.velocity.y < Movement.KICK_POGO - 3.0:
		push_error("SMOKE: havada yere tekme sıçratmadı (vy %.1f)" % p.velocity.y)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -1.5))
	await _physics(tree, 60)
	# el bombası: mankene hasar, yakındaki oyuncuyu iter
	_reset(p, main.dummy.global_position + Vector3(0, 0.1, 5))   # doğrudan isabet: sekmeye bağlı kalmasın
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.22))
	await _physics(tree, 20)
	var g_hp: float = main.dummy.health.hp
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.GRENADE, 0.0, -0.22))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.22))
	if p.weapons.grenades != Weapons.GRENADES - 1:
		push_error("SMOKE: el bombası atılmadı")
	var _gpos := Vector3.ZERO
	for gi in int(Grenade.FUSE * 60.0) + 15:
		for gn in tree.get_nodes_in_group("projectile"):
			_gpos = (gn as Node3D).global_position
		await tree.physics_frame
	if main.dummy.health.hp >= g_hp and not main.dummy.dead:
		push_error("SMOKE: el bombası mankene hasar vermedi (%.0f)" % main.dummy.health.hp)
	_reset(p, Vector3(30, 0.1, 34))
	await _physics(tree, 3)
	main.blast(p.global_position + Vector3(1.0, 0.1, 0), false)
	await _physics(tree, 1)
	if p.velocity.y < 2.0:
		push_error("SMOKE: patlama oyuncuyu itmedi (vy %.1f)" % p.velocity.y)
	# yapay zekâ rakip: açıkta duran oyuncuyu bulup vurur, harita dışına çıkmaz; Spillway'de yol bulur
	await _bot_duel(main, tree, p)
	p.feed(null)
	print("SMOKE OK")
	tree.quit(0)


static func _bot_duel(main: Node, tree: SceneTree, p: Player) -> void:
	main.set_map("spillway")
	main._spawn_bot(true)
	var region: NavigationRegion3D = main.arena.get_node_or_null("Nav")
	for i in 600:                                    # gezinme ağı pişsin
		if region and region.navigation_mesh:
			break
		await tree.physics_frame
	await _physics(tree, 5)
	var b: Bot = main.bot
	if b == null:
		push_error("SMOKE: bot doğmadı")
		return
	b.brain.set_skill(2)
	# sabit tohum: botun nişan hatası ve kaçışı her koşuda aynı (ara sıra şanssız tohumla kırmızı yanmasın)
	b.brain.rng.seed = 20261209
	seed(20261209)
	_reset(p, Vector3(30, 0.1, 40))
	p.health.hp = p.health.max_hp
	b.revive(Vector3(42, 0.1, 30), BotBrain.yaw_pitch(Vector3(30, 0, 40) - Vector3(42, 0, 30)).x)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, 0.0))
	var hp0 := p.health.hp
	var moved := 0.0
	var last := b.global_position
	# tek atış silahları uyarısız ateşlenmesin: ateş anında parlama tam görünür olmalı
	var tele := {"heavy": 0, "unwarned": 0}
	b.weapons.fired.connect(func() -> void:
		if BotBrain.needs_telegraph(b.weapons.current):
			tele["heavy"] += 1
			if b._glint.modulate.a < 0.9:
				tele["unwarned"] += 1)
	# bot siper alıp dolaşabilir: 40 sn içinde bir kez vurması yeter (ilk isabette ve en az 10 m yürüyünce biter)
	for i in 2400:
		await tree.physics_frame
		moved += b.global_position.distance_to(last)
		last = b.global_position
		if p.frozen or (p.health.hp < hp0 and moved >= 10.0):
			break
	if p.health.hp >= hp0 and not p.frozen:
		push_error("SMOKE: bot oyuncuya hasar veremedi (40 sn)")
	if moved < 5.0:
		push_error("SMOKE: bot hareket etmedi (%.1f m)" % moved)
	# ikinci tur: bot tüfeğe sabit (değiştirmez), oyuncu görüş hattında durur ve ölmez
	await _physics(tree, 200)                       # ilk turda ölen oyuncunun yeniden doğuşu bitsin
	# görüş hattı açık bir nokta çifti (Spillway'in direkleri araya girmesin)
	var pp := Vector3(30, 0.1, 40)
	var bp := Vector3(42, 0.1, 30)
	var space := p.get_world_3d().direct_space_state
	for cand: Array in [[Vector3(30, 0.1, 40), Vector3(42, 0.1, 30)], [Vector3(30, 0.1, 40), Vector3(30, 0.1, 26)],
			[Vector3(-30, 0.1, 40), Vector3(-30, 0.1, 26)], [Vector3(30, 0.1, -40), Vector3(30, 0.1, -26)], [Vector3(0, 0.1, 44), Vector3(14, 0.1, 44)]]:
		var q := PhysicsRayQueryParameters3D.create(cand[0] + Vector3.UP * 1.5, cand[1] + Vector3.UP * 1.5, 1)
		if space.intersect_ray(q).is_empty():
			pp = cand[0]
			bp = cand[1]
			break
	b.revive(bp, BotBrain.yaw_pitch(pp - bp).x)
	b.brain.rng.seed = 7
	b.weapons.select("rifle")
	tele["heavy"] = 0                                # bu tur: tüfekle en az bir uyarılı atış
	for i in 2400:                                  # en fazla 40 sn; üç uyarılı atış görülünce biter
		if tele["heavy"] >= 3:
			break
		if i % 30 == 0:
			_reset(p, pp)
			b.global_position = bp      # bot da yerinde: görüş hattı sabit
			b.velocity = Vector3.ZERO
			b.state.velocity = Vector3.ZERO
		p.health.hp = p.health.max_hp
		p.frozen = false
		b.brain._switch_cd = 999.0
		await tree.physics_frame
	if tele["heavy"] == 0:
		push_error("SMOKE: tüfekli bot hiç ateş etmedi")
	if tele["unwarned"] > 0:
		push_error("SMOKE: bot ağır silahı uyarısız ateşledi (%d / %d)" % [tele["unwarned"], tele["heavy"]])
	print("SMOKE bot heavy shots %d (all warned)" % tele["heavy"])
	_inside(main, b, "bot")
	# görmediği oyuncuya yol bulur: oyuncu bloğun arkasında, bot karşı tarafta
	main.respawn()
	_reset(p, Vector3(-50, 0.1, 0))
	b.revive(Vector3(45, 0.1, -45), 0.0)
	var nav := b.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(nav, b.global_position, p.global_position, true)
	if path.size() < 2:
		push_error("SMOKE: spillway gezinme ağında yol yok")
	b.brain.last_seen = p.global_position
	b.brain.last_seen_t = b.brain._t
	var d0 := b.global_position.distance_to(p.global_position)
	await _physics(tree, 240)
	if b.global_position.distance_to(p.global_position) > d0 - 15.0:
		push_error("SMOKE: bot oyuncuya yaklaşmadı (%.1f -> %.1f)" % [d0, b.global_position.distance_to(p.global_position)])
	main.bot.queue_free()
	main.bot = null
	main.hud.set_scoreboard("", 0.0)
	main.respawn()
	await _physics(tree, 3)
	# haritadan düşünce yeniden doğ: iniş sarsıntısı yok, şarjör dolu, ölünce duvar sesi kalmaz
	var mode := Settings.fall_mode
	Settings.fall_mode = 1
	p.weapons.pistol.ammo = 0
	p.global_position = Vector3(0, main.arena.bounds.position.y + 1.0, 0)
	p.velocity = Vector3(0, -60, 0)
	await _physics(tree, 30)
	if p._fall_speed < -1.0 or p.weapons.pistol.ammo != int(p.weapons.pistol.def["mag"]):
		push_error("SMOKE: düşüşten doğunca hız/şarjör sıfırlanmadı (%.1f, %d)" % [p._fall_speed, p.weapons.pistol.ammo])
	# "Teleport back": son sağlam zemine döner, can korunur
	Settings.fall_mode = 0
	await _physics(tree, 20)
	var ground := p.last_ground
	p.health.hp = 55.0
	p.global_position = Vector3(0, main.arena.bounds.position.y + 1.0, 0)
	p.velocity = Vector3(0, -60, 0)
	await _physics(tree, 30)
	if ground == Vector3.INF or p.global_position.distance_to(ground) > 6.0 or p.health.hp != 55.0 or p._fall_speed < -1.0:
		push_error("SMOKE: düşünce geri ışınlanma çalışmadı (%s -> %s, can %.0f)" % [ground, p.global_position, p.health.hp])
	p.health.hp = p.health.max_hp
	Settings.fall_mode = mode
	var slid := [false]
	p.wall_slide_changed.connect(func(on: bool) -> void: slid[0] = on)
	p._scrape.emitting = true
	p.take_hit(DamageInfo.make(999.0, "body", "bullet", null))
	if p._scrape.emitting or p.is_in_group("parrying"):
		push_error("SMOKE: ölünce duvar kayma efekti/savuşturma açık kaldı")
	main.respawn()
	await _physics(tree, 3)


static func _reset(p: Player, pos: Vector3) -> void:
	p.feed(null)
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.state = MoveState.new()
	p.reset_physics_interpolation()


static func _inside(main: Node, p: Player, what: String) -> void:
	if not main.arena_bounds().has_point(p.global_position):
		push_error("SMOKE: oyuncu arena dışına çıktı (%s) %s" % [what, p.global_position])


## Görsel kontrol: arena genel görünüş, ateş, kayma, yumruk.
static func screenshots(main: Node) -> void:
	var tree := main.get_tree()
	var dir := ProjectSettings.globalize_path("res://") + "build/shots/"
	DirAccess.make_dir_recursive_absolute(dir)
	var p: Player = main.player
	await _frames(tree, 20)
	# 1) batı bloğunun 10 m terasından kanala bakış
	_reset(p, Vector3(-31.5, 10.1, 14))
	p.feed(PlayerInput.make(Vector2.ZERO, 0, -1.28, -0.22))
	await _shot(tree, dir + "01_arena.png", 40)
	# 2) mankene ateş
	_reset(p, main.dummy.global_position + Vector3(1.5, 0.1, 7))
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.FIRE, 0.2, -0.05))
	await _physics(tree, 2)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.2, -0.05))
	await _shot(tree, dir + "02_ates.png", 2)
	await _physics(tree, 30)
	# 3) kayma
	_reset(p, main.arena.spawn)
	p.feed(PlayerInput.make(Vector2(0, 1), 0, PI * 0.25, -0.05))
	await _physics(tree, 40)
	p.feed(PlayerInput.make(Vector2(0, 1), PlayerInput.CROUCH, PI * 0.25, -0.05))
	await _shot(tree, dir + "03_kayma.png", 12)
	# 4) yumruk
	_reset(p, main.dummy.global_position + Vector3(0, 0.1, 1.8))
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.PUNCH, 0.0, -0.15))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.15))
	await _shot(tree, dir + "04_yumruk.png", 4)
	# 7) her silah elde (mankene bakarak); 9) doldurmanın ortası; 8) Q tekerleği açık
	for i in WeaponDefs.ORDER.size():
		var id: String = WeaponDefs.ORDER[i]
		p.weapons.select(id)
		_reset(p, main.dummy.global_position + Vector3(0.8, 0.1, 4.5))
		p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.15, -0.08))
		await _physics(tree, 30)
		await _shot(tree, dir + "07_silah_%d_%s.png" % [i + 1, id], 4)
		await _physics(tree, 1)          # girdi, bir fizik adımının başında verilmeli (yoksa adım kaçar)
		p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.FIRE, 0.15, -0.08))
		await _physics(tree, 1)
		p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.RELOAD, 0.15, -0.08))
		await _physics(tree, 1)
		p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.15, -0.08))
		var wait := (WeaponState.AUTO_DELAY if int(p.weapons.pistol.def["mag"]) == 1 else 0.0) + float(p.weapons.pistol.def["reload"]) * 0.45
		await _physics(tree, int(wait * 60.0))
		await _shot(tree, dir + "09_doldurma_%d_%s.png" % [i + 1, id], 1)
		await _physics(tree, int(float(p.weapons.pistol.def["reload"]) * 60.0))
	p.weapons.select("luger")
	await _physics(tree, 20)
	# 10-15) Spillway: tepeden genel görünüm, zemin, tırmanma anı, havada el, kanca, öldürme karesi
	_reset(p, Vector3(42, 20.1, 0))
	p.feed(PlayerInput.make(Vector2.ZERO, 0, PI * 0.5, -0.2))
	await _shot(tree, dir + "10_genel.png", 40)
	_reset(p, main.arena.spawn)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, 0.18))
	await _shot(tree, dir + "11_zemin.png", 20)
	var cv: Array = SpillwayBuilder.SPILL_COVER[0]
	var cv_size: Vector3 = cv[1]
	_reset(p, Vector3(cv[0].x, 0.1, cv[0].y + cv_size.z / 2.0 + 1.2))
	await _physics(tree, 2)
	p.feed(PlayerInput.make(Vector2(0, 1), PlayerInput.JUMP, 0.0, -0.25))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2(0, 1), 0, 0.0, -0.25))
	await _physics(tree, 10)
	await _shot(tree, dir + "12_tirmanma.png", 1)
	_reset(p, Vector3(30, 12, 34))
	p.feed(PlayerInput.make(Vector2(0, 1), 0, 0.3, -0.15))
	await _physics(tree, 26)
	await _shot(tree, dir + "13_havada.png", 1)
	_reset(p, Vector3(-18, 0.1, 0))
	await _physics(tree, 2)
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.GRAPPLE, PI * 0.5, 0.35))
	await _physics(tree, 12)
	await _shot(tree, dir + "14_kanca.png", 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, PI * 0.5, 0.35))
	await _physics(tree, 30)
	_reset(p, main.dummy.global_position + Vector3(0.8, 0.1, 6))
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.13, -0.05))
	await _physics(tree, 20)
	main.dummy.health.hp = 5.0
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.FIRE, 0.13, -0.05))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.13, -0.05))
	await _shot(tree, dir + "15_oldurme.png", 0)
	await _physics(tree, 40)
	# 16-20) bacaklar, tekme, patlama, duvar kayması, çizim nişangâh
	_reset(p, Vector3(30, 0.1, 34))
	p.feed(PlayerInput.make(Vector2(0, 0.6), 0, 0.0, -1.05))
	await _shot(tree, dir + "16_bacaklar.png", 30)
	_reset(p, Vector3(34, 0.1, 46))                  # önü boş: tekme kimseye değmez, bacak görünür
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.3))
	await _physics(tree, 20)
	Engine.time_scale = 0.1                          # CI saniyede ~3 kare çizer: tekmenin tepe anı yakalansın
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.PUNCH, 0.0, -0.3))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.3))
	await _physics(tree, 9)
	await _shot(tree, dir + "17_tekme.png", 0)
	Engine.time_scale = 1.0
	_reset(p, Vector3(30, 0.1, 40))
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.05))
	await _physics(tree, 10)
	Engine.time_scale = 0.12                         # CI yavaş çiziyor: patlamanın tepe anı yakalansın
	main.blast(Vector3(31.5, 0.3, 34.5), false)
	await _shot(tree, dir + "18_patlama.png", 2)
	Engine.time_scale = 1.0
	await _physics(tree, 60)
	_reset(p, SpillwayBuilder.INTAKE + Vector3(SpillwayBuilder.INTAKE_R + 0.45, 23.5, 0))
	p.feed(PlayerInput.make(Vector2(-1, 0), 0, 0.0, 0.1))
	await _physics(tree, 25)
	await _shot(tree, dir + "19_duvar_kayma.png", 1)
	# 21-22) kürek: kaldırış ve vuruş anı (savuruş saati elle konur, CI yavaş çizer)
	_reset(p, Vector3(34, 0.1, 46))
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.05))
	await _physics(tree, 10)
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.MELEE, 0.0, -0.05))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.05))
	Engine.time_scale = 0.02
	p.viewmodel._melee_t = 0.1
	await _shot(tree, dir + "21_kurek_kaldir.png", 0)
	p.viewmodel._melee_t = 0.2
	await _shot(tree, dir + "22_kurek_vurus.png", 0)
	Engine.time_scale = 1.0
	await _physics(tree, 40)
	# 25) yapay zekâ rakip: karşıda, oyuncuya nişan almış koşuyor
	main._spawn_bot(true)
	var bt: Bot = main.bot
	_reset(p, Vector3(30, 0.1, 40))
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, 0.0))
	bt.revive(Vector3(28.5, 0.1, 32), 0.0)
	bt.brain.process_mode = Node.PROCESS_MODE_DISABLED
	bt.feed(PlayerInput.make(Vector2(1, 0), 0, PI, 0.0))
	await _physics(tree, 25)
	await _shot(tree, dir + "25_rakip.png", 3)
	bt.queue_free()
	main.bot = null
	main.hud.set_scoreboard("", 0.0)
	await _physics(tree, 2)
	# 23-24) Spillway: doğu terasından endüstriyel çevreye, kanal tabanından bloklara
	_reset(p, Vector3(40, 15.1, 8))
	p.feed(PlayerInput.make(Vector2.ZERO, 0, -0.7, -0.05))
	await _shot(tree, dir + "23_spillway.png", 20)
	_reset(p, Vector3(0, -3.9, 30))
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, 0.08))
	await _shot(tree, dir + "24_spillway_kanal.png", 15)
	Settings.crosshair = 4
	_reset(p, main.arena.spawn)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, 0.05))
	await _shot(tree, dir + "20_nisangah.png", 15)
	Settings.crosshair = 1
	# 26-29) nişan alma: gez-arpacık (dört silah)
	for pair: Array in [["luger", "26_nisan_tabanca"], ["smg", "27_nisan_smg"], ["shotgun", "28_nisan_pompali"], ["rifle", "29_nisan_tufek"]]:
		p.weapons.select(pair[0])
		p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, 0.05))
		await _physics(tree, 40)
		p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.AIM, 0.0, 0.05))
		await _shot(tree, dir + pair[1] + ".png", 30)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, 0.05))
	p.weapons.select("luger")
	await _physics(tree, 30)
	var ws: WeaponSelect = main.hud.weapon_select
	ws._open(true)
	ws._pick = Vector2(80, -40)
	ws._hover = WeaponSelect.slot_at(ws._pick, WeaponDefs.ORDER.size())
	ws.queue_redraw()
	await _shot(tree, dir + "08_tekerlek.png", 6)
	ws._open(false)
	p.feed(null)
	var title := TitleScreen.new()
	main.add_child(title)
	await _shot(tree, dir + "05_baslik.png", 70)
	title.queue_free()
	var layer := CanvasLayer.new()
	layer.layer = 30
	main.add_child(layer)
	layer.add_child(SettingsMenu.new())
	await _shot(tree, dir + "06_ayarlar.png", 10)
	layer.queue_free()
	print("SHOTS OK")
	tree.quit(0)


static func _shot(tree: SceneTree, path: String, frames: int) -> void:
	await _frames(tree, frames)
	await RenderingServer.frame_post_draw
	tree.root.get_viewport().get_texture().get_image().save_png(path)


static func _frames(tree: SceneTree, n: int) -> void:
	for i in n:
		await tree.process_frame


static func _physics(tree: SceneTree, n: int) -> void:
	for i in n:
		await tree.physics_frame
