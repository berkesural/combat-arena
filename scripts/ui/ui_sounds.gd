class_name UiSounds
extends RefCounted
## Menü sesleri: ağaca giren her düğmeye üzerine gelme / tıklama, kaydırıcıya tık sesi bağlar.
## UiTheme ilk kurulduğunda bir kez devreye girer; çağıran yerlerin bir şey yapması gerekmez.

static var _on := false
static var _player: AudioStreamPlayer
static var _tick_ms := 0


static func install() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if _on or tree == null:
		return
	_on = true
	_player = AudioStreamPlayer.new()
	_player.max_polyphony = 4
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(_player)
	tree.node_added.connect(_hook)


static func _hook(n: Node) -> void:
	if n is BaseButton:
		var b := n as BaseButton
		b.mouse_entered.connect(func() -> void:
			if not b.disabled:
				play("ui_hover", -18.0))
		if n is CheckBox or n is CheckButton:
			b.toggled.connect(func(_on_: bool) -> void: play("ui_toggle", -10.0))
		elif not n is OptionButton:
			b.pressed.connect(func() -> void: play("ui_click", -10.0))
		else:
			(n as OptionButton).item_selected.connect(func(_i: int) -> void: play("ui_click", -10.0))
	elif n is Slider:
		(n as Slider).value_changed.connect(func(_v: float) -> void:
			var now := Time.get_ticks_msec()
			if now - _tick_ms > 60:
				_tick_ms = now
				play("ui_tick", -16.0))


static func play(sound: String, db := -10.0) -> void:
	var st := Sfx.stream(sound)
	if st == null or _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	_player.stream = st
	_player.volume_db = db
	_player.pitch_scale = randf_range(0.97, 1.03)
	_player.play()
