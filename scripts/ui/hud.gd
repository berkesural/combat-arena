class_name Hud
extends CanvasLayer
## Oyun ekranı: nişangâh, isabet işareti, can, dash çubukları, mermi, hız, FPS. Esc: duraklatma menüsü.

var blocked := false   # açılış ekranındayken Esc duraklatma menüsünü açmasın

var player: Player
var _hp: ProgressBar
var _pips: Array[ColorRect] = []
var _ammo: Label
var _speed: Label
var _fps: Label
var _marker: Control
var _cross: Control
var _pause: Control


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var cross := Control.new()
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross)
	_cross = cross
	for r: Rect2 in [Rect2(-1, -11, 2, 7), Rect2(-1, 4, 2, 7), Rect2(-11, -1, 7, 2), Rect2(4, -1, 7, 2), Rect2(-1, -1, 2, 2)]:
		var c := ColorRect.new()
		c.position = r.position
		c.size = r.size
		c.color = Color(1, 1, 1, 0.9)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cross.add_child(c)
	_marker = Control.new()
	_marker.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_marker.modulate.a = 0.0
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_marker)
	for r: Rect2 in [Rect2(-13, -13, 6, 2), Rect2(7, -13, 6, 2), Rect2(-13, 11, 6, 2), Rect2(7, 11, 6, 2)]:
		var c := ColorRect.new()
		c.position = r.position
		c.size = r.size
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_marker.add_child(c)
	var bottom := HBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bottom.position = Vector2(28, -70)
	bottom.add_theme_constant_override("separation", 18)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	bottom.add_child(_icon("health", 40))
	_hp = ProgressBar.new()
	_hp.custom_minimum_size = Vector2(220, 22)
	_hp.show_percentage = false
	_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp.add_theme_stylebox_override("fill", _flat(Color(0.75, 0.12, 0.08)))
	_hp.add_theme_stylebox_override("background", _flat(Color(0, 0, 0, 0.55)))
	bottom.add_child(_hp)
	bottom.add_child(_icon("stamina", 34))
	for i in 3:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(34, 10)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bottom.add_child(pip)
		_pips.append(pip)
	_ammo = _label(root, Control.PRESET_BOTTOM_RIGHT, Vector2(-230, -78), 34)
	var ammo_icon := _icon("ammo", 40)
	ammo_icon.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ammo_icon.position = Vector2(-280, -80)
	root.add_child(ammo_icon)
	_speed = _label(root, Control.PRESET_CENTER_BOTTOM, Vector2(-60, -48), 18)
	_fps = _label(root, Control.PRESET_TOP_RIGHT, Vector2(-110, 12), 16)
	_build_pause(root)


## SpriteCook HUD ikonu (assets/ui/icon_<ad>.png), kare kutuda oranı korunarak.
func _icon(name: String, side: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load("res://assets/ui/icon_%s.png" % name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(side, side)
	r.size = Vector2(side, side)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _flat(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	return s


func _label(parent: Control, preset: int, offset: Vector2, size: int) -> Label:
	var l := Label.new()
	l.set_anchors_and_offsets_preset(preset)
	l.position += offset
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l


func hit_marker(head: bool) -> void:
	_marker.modulate = Color(1.0, 0.85, 0.2) if head else Color(1, 1, 1)
	_marker.scale = Vector2.ONE * (1.6 if head else 1.3)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_marker, "modulate:a", 0.0, 0.3).from(1.0)
	tw.tween_property(_marker, "scale", Vector2.ONE, 0.12)


## Ateşte nişangâh açılıp toplanır.
func fire_bloom() -> void:
	_cross.scale = Vector2.ONE * 1.5
	create_tween().tween_property(_cross, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD)


func _process(_dt: float) -> void:
	if player == null:
		return
	_hp.value = player.health.hp / player.health.max_hp * 100.0
	for i in 3:
		var fill := clampf(player.state.stamina - i, 0.0, 1.0)
		_pips[i].color = Color(0.35, 0.75, 1.0) if fill >= 1.0 else Color(0.35, 0.75, 1.0, 0.15 + fill * 0.35)
	var w := player.weapons.pistol
	_ammo.text = "RELOADING" if w.reloading() else "%d / %d" % [w.ammo, int(w.def["mag"])]
	_speed.text = "%d m/s" % int(round(player.horizontal_speed()))
	_fps.visible = Settings.show_fps
	_fps.text = "%d FPS" % Engine.get_frames_per_second()


## Esc: duraklatma (fare serbest), ayarlar ve çıkış.
func _build_pause(root: Control) -> void:
	_pause = PanelContainer.new()
	_pause.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_pause.custom_minimum_size = Vector2(420, 0)
	_pause.position = Vector2(-210, -170)
	_pause.visible = false
	_pause.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(_pause)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_pause.add_child(vb)
	var laurel := _icon("laurel", 56)
	laurel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(laurel)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	vb.add_child(title)
	_slider(vb, "Mouse sensitivity", 0.1, 2.0, Settings.sensitivity, func(v: float) -> void: Settings.sensitivity = v)
	_slider(vb, "Field of view", 80.0, 120.0, Settings.fov, func(v: float) -> void: Settings.fov = v)
	_slider(vb, "Volume", 0.0, 1.0, Settings.volume, func(v: float) -> void:
		Settings.volume = v
		Settings.apply_volume())
	var fps := CheckBox.new()
	var qrow := HBoxContainer.new()
	var ql := Label.new()
	ql.text = "Graphics"
	ql.custom_minimum_size = Vector2(160, 0)
	qrow.add_child(ql)
	var qo := OptionButton.new()
	for n: String in Settings.QUALITY_NAMES:
		qo.add_item(n)
	qo.selected = Settings.quality
	qo.item_selected.connect(func(i: int) -> void:
		Settings.quality = i
		for we in get_tree().get_nodes_in_group("world_env"):
			Settings.apply_quality((we as WorldEnvironment).environment))
	qrow.add_child(qo)
	vb.add_child(qrow)
	fps.text = "Show FPS"
	fps.button_pressed = Settings.show_fps
	fps.toggled.connect(func(on: bool) -> void: Settings.show_fps = on)
	vb.add_child(fps)
	for pair: Array in [["Resume", toggle_pause], ["Quit", func() -> void: get_tree().quit()]]:
		var b := Button.new()
		b.text = pair[0]
		b.pressed.connect(pair[1])
		vb.add_child(b)
	var credits := Label.new()
	credits.text = "Revolver: Peter Boehm (CC BY 4.0)\nCharacter & animations: Quaternius, Mesh2Motion (CC0)"
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits.add_theme_font_size_override("font_size", 12)
	credits.modulate = Color(1, 1, 1, 0.6)
	vb.add_child(credits)


func _slider(parent: Control, label: String, lo: float, hi: float, value: float, on_change: Callable) -> void:
	var l := Label.new()
	l.text = label
	parent.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = (hi - lo) / 100.0
	s.value = value
	s.value_changed.connect(on_change)
	parent.add_child(s)


func toggle_pause() -> void:
	var on := not _pause.visible
	_pause.visible = on
	get_tree().paused = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	if not on:
		Settings.save()


func _unhandled_input(event: InputEvent) -> void:
	if blocked:
		return
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()
