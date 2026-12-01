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
	check(near(s.velocity.y, 9.0, 0.6), "coyote süresinde zıplanır (%.2f)" % s.velocity.y)
	# 0.12 sn sonra: zıplanmaz
	s = run(MoveState.new(), idle(5), true)["s"]
	s = run(s, idle(7), false)["s"]
	var vy_before: float = s.velocity.y
	s = run(s, [jump], false)["s"]
	check(s.velocity.y < vy_before, "coyote geçince zıplanmaz")
	# inmeden 0.08 sn önce basıp, inince zıplar (tampon)
	s = run(MoveState.new(), [jump] + idle(4), false)["s"]
	s = Movement.step(s, PlayerInput.make(), PlayerInput.make(), true, Vector3.ZERO, DT)
	check(near(s.velocity.y, 9.0, 0.01), "zıplama tamponu iner inmez zıplatır")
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
	check(Vector3(later.velocity.x, 0, later.velocity.z).length() > 12.0, "0.5 sn sonra hâlâ 12'nin üstü")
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
				check(s.velocity.x > 5.0 and near(s.velocity.y, 9.0, 0.01), "duvardan sekme iter ve kaldırır")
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
