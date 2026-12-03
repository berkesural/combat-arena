extends RefCounted
## İki süreçli LAN testi (CI): biri ev sahibi, öteki 127.0.0.1'e katılır. Katılan, ev sahibine nişan alıp
## ateş eder; sunucunun gecikme telafili isabeti ev sahibinin canını düşürmeli, katılana onay gelmeli.


static func host(main: Node) -> void:
	var tree := main.get_tree()
	Settings.player_name = "Host"
	if not main.go_online(true, ""):
		_fail(tree, "NET HOST: could not host")
		return
	if not await _wait(tree, func() -> bool: return main.net.players.size() >= 2, 20.0):
		_fail(tree, "NET HOST: nobody joined")
		return
	print("NET HOST: joined by ", main.net.players)
	if not await _wait(tree, func() -> bool: return main.player.health.hp < 100.0, 25.0):
		_fail(tree, "NET HOST: never got hit (hp %.0f)" % main.player.health.hp)
		return
	print("NET HOST: hit, hp %.0f" % main.player.health.hp)
	await tree.create_timer(2.0).timeout                    # katılan onayı alsın
	print("NET HOST OK")
	tree.quit(0)


static func join(main: Node) -> void:
	var tree := main.get_tree()
	Settings.player_name = "Joiner"
	await tree.create_timer(1.0).timeout
	if not main.go_online(false, "127.0.0.1"):
		_fail(tree, "NET JOIN: could not start client")
		return
	var net: NetSession = main.net
	if not await _wait(tree, func() -> bool: return net.remotes.has(1) and net.players.has(net.my_id()) and not (net.remotes[1] as RemotePlayer)._buf.is_empty(), 20.0):
		_fail(tree, "NET JOIN: never saw the host")
		return
	print("NET JOIN: connected as %d, ping %.0f ms" % [net.my_id(), net.ping_ms])
	var confirmed := [false]
	net.hit_confirmed.connect(func(_h: bool) -> void: confirmed[0] = true)
	await tree.create_timer(0.5).timeout
	var p: Player = main.player
	var r: RemotePlayer = net.remotes[1]
	for i in 16:
		var dir := (r.global_position + Vector3(0, 1.2, 0) - p.aim_origin()).normalized()
		var yaw := atan2(-dir.x, -dir.z)
		var pitch := asin(clampf(dir.y, -1.0, 1.0))
		p.feed(PlayerInput.make(Vector2.ZERO, PlayerInput.FIRE if i % 2 == 0 else 0, yaw, pitch))
		await tree.create_timer(0.25).timeout
		if confirmed[0]:
			break
	p.feed(null)
	if not await _wait(tree, func() -> bool: return confirmed[0], 5.0):
		_fail(tree, "NET JOIN: no hit confirmation")
		return
	print("NET JOIN OK")
	await tree.create_timer(1.0).timeout
	tree.quit(0)


static func _wait(tree: SceneTree, cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await tree.create_timer(0.1).timeout
		t += 0.1
	return cond.call()


static func _fail(tree: SceneTree, msg: String) -> void:
	push_error(msg)
	tree.quit(1)
