extends RefCounted
## Duman testi ("-- --smoke") ve ekran görüntüleri ("-- --shots").


static func run(main: Node) -> void:
	var tree := main.get_tree()
	await _frames(tree, 10)
	var p: Player = main.player
	var fwd := PlayerInput.make(Vector2(0, 1))
	# 1 sn ileri koş, sonra duvara doğru üç dash: arena dışına çıkmamalı (İnceleme 1)
	p.look(PI, 0.0)
	p.feed(PlayerInput.make(Vector2(0, 1), 0, PI))
	await _physics(tree, 60)
	for i in 3:
		p.feed(PlayerInput.make(Vector2(0, 1), PlayerInput.DASH, PI))
		await _physics(tree, 1)
		p.feed(PlayerInput.make(Vector2(0, 1), 0, PI))
		await _physics(tree, 20)
	if not main.arena_bounds().has_point(p.global_position):
		push_error("SMOKE: oyuncu arena dışına çıktı %s" % p.global_position)
	# hedef mankene 8 m'den üç el ateş
	p.feed(null)
	p.global_position = main.dummy.global_position + Vector3(0, 0.1, 8)
	p.velocity = Vector3.ZERO
	p.state = MoveState.new()
	await _physics(tree, 5)
	for i in 3:
		p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.FIRE, 0.0, -0.03))
		await _physics(tree, 1)
		p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.03))
		await _physics(tree, 12)
	var hp_after_shots: float = main.dummy.health.hp
	if hp_after_shots >= Dummy.HP:
		push_error("SMOKE: tabanca mankene isabet etmedi")
	# 1.5 m'den yumruk
	p.global_position = main.dummy.global_position + Vector3(0, 0.1, 1.5)
	await _physics(tree, 3)
	p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.PUNCH, 0.0, -0.2))
	await _physics(tree, 1)
	p.feed(PlayerInput.make(Vector2.ZERO, 0, 0.0, -0.2))
	await _physics(tree, 3)
	if main.dummy.health.hp > hp_after_shots - 34.0:
		push_error("SMOKE: yumruk mankene isabet etmedi (%.0f -> %.0f)" % [hp_after_shots, main.dummy.health.hp])
	p.feed(null)
	print("SMOKE OK")
	tree.quit(0)


static func screenshots(main: Node) -> void:
	var tree := main.get_tree()
	await _frames(tree, 5)
	print("SHOTS OK")
	tree.quit(0)


static func _frames(tree: SceneTree, n: int) -> void:
	for i in n:
		await tree.process_frame


static func _physics(tree: SceneTree, n: int) -> void:
	for i in n:
		await tree.physics_frame
