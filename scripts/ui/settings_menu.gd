class_name SettingsMenu
extends PanelContainer
## Ayarlar penceresi: Graphics (hazır preset + her ayar elle), Display, Controls, Audio.
## Her değişiklik anında uygulanır; kapatınca kaydedilir.

signal closed

var _gfx_controls := {}       # gfx anahtarı -> denetim
var _preset: OptionButton
var _scale_label: Label
var _fsr_row: Control
var _scale_slider: HSlider


func _ready() -> void:
	theme = UiTheme.get_theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	# ortada sabit boyut: çapalar merkezde, kenar uzaklıkları yarım boyut (eklendikten sonra da doğru)
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -380.0
	offset_right = 380.0
	offset_top = -290.0
	offset_bottom = 290.0
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)
	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UiTheme.GOLD)
	vb.add_child(title)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(tabs)
	_graphics(_tab(tabs, "Graphics"))
	_display(_tab(tabs, "Display"))
	_controls(_tab(tabs, "Controls"))
	_audio(_tab(tabs, "Audio"))
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(180, 42)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void:
		Settings.save()
		closed.emit())
	vb.add_child(back)


func _tab(tabs: TabContainer, tab_name: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = tab_name
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(sc)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	sc.add_child(box)
	return box


func _row(parent: Control, label: String, ctrl: Control, hint := "") -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(300, 0)
	l.tooltip_text = hint
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	hb.add_child(l)
	ctrl.custom_minimum_size = Vector2(300, 34)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(ctrl)
	parent.add_child(hb)
	return ctrl


func _option(items: Array, selected: int, on_pick: Callable) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.selected = selected
	o.item_selected.connect(on_pick)
	return o


func _check(on: bool, on_toggle: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = on
	c.toggled.connect(on_toggle)
	return c


func _slider(lo: float, hi: float, step: float, value: float, on_change: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.value_changed.connect(on_change)
	return s


func _graphics(box: VBoxContainer) -> void:
	var names := Settings.PRESET_NAMES.duplicate()
	names.append("Custom")
	_preset = _row(box, "Quality preset", _option(names, names.find(Settings.preset), func(i: int) -> void:
		if i < Settings.PRESET_NAMES.size():
			Settings.use_preset(Settings.PRESET_NAMES[i])
			_apply()
			_sync()), "Low: fastest. Ultra: everything on.") as OptionButton
	box.add_child(HSeparator.new())
	var scale_row := HBoxContainer.new()
	_scale_label = Label.new()
	_scale_label.custom_minimum_size = Vector2(60, 0)
	var sl := _slider(0.33, 1.0, 0.01, Settings.render_scale(), func(v: float) -> void:
		_scale_label.text = "%d%%" % int(round(v * 100))
		Settings.gfx["fsr_mode"] = 5             # elle ölçek = Custom FSR modu
		_change("render_scale", v)
		_sync())
	_scale_slider = sl
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_row.add_child(sl)
	scale_row.add_child(_scale_label)
	_gfx_controls["upscaler"] = _row(box, "Upscaler", _option(Settings.UPSCALERS, Settings.gfx["upscaler"], func(i: int) -> void:
		_change("upscaler", i)
		_sync()), "FSR renders fewer pixels and upscales them. FSR 2.2 is sharper, FSR 1.0 is cheaper.")
	_gfx_controls["fsr_mode"] = _row(box, "FSR mode", _option(Settings.FSR_MODES, Settings.gfx["fsr_mode"], func(i: int) -> void:
		_change("fsr_mode", i)
		_sync()), "Quality 67% · Balanced 59% · Performance 50% · Ultra Performance 33% of your resolution.")
	_fsr_row = _gfx_controls["fsr_mode"].get_parent()
	_row(box, "Render scale", scale_row, "Set by the FSR mode. Drag it to use a custom scale.")
	_gfx_controls["render_scale"] = sl
	_gfx_controls["aa"] = _row(box, "Anti-aliasing", _option(Settings.AA_NAMES, Settings.gfx["aa"], func(i: int) -> void: _change("aa", i)))
	_gfx_controls["msaa"] = _row(box, "MSAA", _option(Settings.MSAA_NAMES, Settings.gfx["msaa"], func(i: int) -> void: _change("msaa", i)), "Expensive. Sharpest geometry edges.")
	_gfx_controls["shadows"] = _row(box, "Shadow quality", _option(Settings.SHADOW_NAMES, Settings.gfx["shadows"], func(i: int) -> void: _change("shadows", i)))
	_gfx_controls["fire_shadows"] = _row(box, "Fire casts shadows", _check(Settings.gfx["fire_shadows"], func(on: bool) -> void: _change("fire_shadows", on)), "Braziers cast real shadows. Big impact on FPS.")
	_gfx_controls["aniso"] = _row(box, "Texture filtering", _option(Settings.ANISO_NAMES, Settings.gfx["aniso"], func(i: int) -> void: _change("aniso", i)))
	_gfx_controls["ssao"] = _row(box, "Ambient occlusion (SSAO)", _check(Settings.gfx["ssao"], func(on: bool) -> void: _change("ssao", on)))
	_gfx_controls["ssil"] = _row(box, "Indirect lighting (SSIL)", _check(Settings.gfx["ssil"], func(on: bool) -> void: _change("ssil", on)))
	_gfx_controls["ssr"] = _row(box, "Reflections (SSR)", _check(Settings.gfx["ssr"], func(on: bool) -> void: _change("ssr", on)))
	_gfx_controls["gi"] = _row(box, "Global illumination (SDFGI)", _check(Settings.gfx["gi"], func(on: bool) -> void: _change("gi", on)), "Light bounces off walls. Heaviest setting.")
	_gfx_controls["fog"] = _row(box, "Volumetric fog", _check(Settings.gfx["fog"], func(on: bool) -> void: _change("fog", on)))
	_gfx_controls["glow"] = _row(box, "Bloom", _check(Settings.gfx["glow"], func(on: bool) -> void: _change("glow", on)))
	_gfx_controls["post_fx"] = _row(box, "Film grain & vignette", _check(Settings.gfx["post_fx"], func(on: bool) -> void: _change("post_fx", on)))
	_row(box, "Retro pixel filter", _option(Settings.PSX_NAMES, Settings.psx, func(i: int) -> void:
		Settings.psx = i
		Settings.apply_post(get_tree())
		Settings.save()), "Retro look: chunky pixels and reduced color, kept crisp and stable in motion. A style choice, not a performance one.")
	_sync.call_deferred()


func _change(key: String, value: Variant) -> void:
	Settings.set_gfx(key, value)
	_preset.set_block_signals(true)
	_preset.selected = Settings.PRESET_NAMES.size()        # Custom
	_preset.set_block_signals(false)
	_apply()


func _apply() -> void:
	if is_inside_tree():
		Settings.apply_all(get_tree())


## Preset seçilince denetimleri yeni değerlere çeker (sinyal tetiklemeden).
func _sync() -> void:
	for key: String in _gfx_controls:
		var c: Control = _gfx_controls[key]
		c.set_block_signals(true)
		if c is OptionButton:
			(c as OptionButton).selected = int(Settings.gfx[key])
		elif c is CheckButton:
			(c as CheckButton).button_pressed = bool(Settings.gfx[key])
		elif c is HSlider:
			pass                                   # ölçek kaydırıcısı aşağıda gerçek ölçekle ayarlanır
		c.set_block_signals(false)
	_scale_label.text = "%d%%" % int(round(Settings.render_scale() * 100))
	_scale_slider.set_block_signals(true)
	_scale_slider.value = Settings.render_scale()
	_scale_slider.set_block_signals(false)
	_fsr_row.visible = int(Settings.gfx["upscaler"]) > 0


func _display(box: VBoxContainer) -> void:
	_row(box, "Window mode", _option(Settings.WINDOW_NAMES, Settings.window_mode, func(i: int) -> void:
		Settings.window_mode = i
		Settings.apply_display()))
	_row(box, "VSync", _check(Settings.vsync, func(on: bool) -> void:
		Settings.vsync = on
		Settings.apply_display()))
	var caps: Array = Settings.FPS_CAPS.map(func(v: int) -> String: return "Unlimited" if v == 0 else str(v))
	_row(box, "Max FPS", _option(caps, maxi(0, Settings.FPS_CAPS.find(Settings.max_fps)), func(i: int) -> void:
		Settings.max_fps = Settings.FPS_CAPS[i]
		Settings.apply_display()))
	_row(box, "Field of view", _slider(80.0, 120.0, 1.0, Settings.fov, func(v: float) -> void: Settings.fov = v))
	_row(box, "Weapon field of view", _slider(55.0, 90.0, 1.0, Settings.vm_fov, func(v: float) -> void: Settings.vm_fov = v))
	_row(box, "Show FPS", _check(Settings.show_fps, func(on: bool) -> void: Settings.show_fps = on))
	_row(box, "Melee weapon", _option(Settings.MELEE_NAMES, Settings.melee, func(i: int) -> void: Settings.melee = i))
	_row(box, "Aim assist", _slider(0.0, 1.0, 0.05, Settings.aim_assist, func(v: float) -> void: Settings.aim_assist = v),
			"Gently pulls shots and slows aiming over enemies. 0 = off.")
	_row(box, "Falling off the map", _option(Settings.FALL_MODES, Settings.fall_mode, func(i: int) -> void: Settings.fall_mode = i),
			"Teleport back: return to the last safe ground with your health. Respawn: start again at the spawn.")
	_row(box, "Crosshair", _option(Settings.CROSSHAIRS, Settings.crosshair, func(i: int) -> void: Settings.crosshair = i))
	_row(box, "Crosshair size", _slider(0.5, 1.8, 0.05, Settings.crosshair_size, func(v: float) -> void: Settings.crosshair_size = v))
	_row(box, "Crosshair center dot", _check(Settings.crosshair_dot, func(on: bool) -> void: Settings.crosshair_dot = on))


func _controls(box: VBoxContainer) -> void:
	var nm := LineEdit.new()
	nm.text = Settings.player_name
	nm.max_length = 16
	nm.text_changed.connect(func(t: String) -> void: Settings.player_name = t)
	_row(box, "Player name", nm, "Shown to other players in LAN and Steam games.")
	_row(box, "Mouse sensitivity", _slider(0.1, 2.0, 0.01, Settings.sensitivity, func(v: float) -> void: Settings.sensitivity = v))
	_row(box, "Training opponent", _option(Settings.OPPONENTS, Settings.opponent, func(i: int) -> void: Settings.opponent = i), "Takes effect when the map loads.")
	_row(box, "AI difficulty", _option(Settings.BOT_SKILLS, Settings.bot_skill, func(i: int) -> void:
		Settings.bot_skill = i
		for b in get_tree().get_nodes_in_group("bot"):
			(b as Bot).brain.set_skill(i)))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 2)
	for row: Array in CONTROLS:
		var keys := HBoxContainer.new()
		keys.add_theme_constant_override("separation", 2)
		for k: String in row[0]:
			keys.add_child(_key_icon(k))
		grid.add_child(keys)
		var l := Label.new()
		l.text = row[1]
		l.add_theme_font_size_override("font_size", 15)
		grid.add_child(l)
	box.add_child(grid)
	var help := Label.new()
	help.text = "Hold the hook key to reel in, release to keep momentum, Space while hooked to launch.\nParry bullets and grenades back at the shooter. Jump into a bar to swing: W/S pumps, Space launches, Ctrl lets go.\nTap jump for a short hop, hold for a full jump. Sliding downhill builds speed."
	help.add_theme_font_size_override("font_size", 14)
	help.modulate = Color(1, 1, 1, 0.7)
	box.add_child(help)


## Kontroller sekmesi: tuş ikonları (Kenney Input Prompts) + açıklama
const CONTROLS := [
	[["w", "a", "s", "d"], "Move"],
	[["space"], "Jump (hold for full height)"],
	[["shift"], "Dash"],
	[["ctrl", "c"], "Slide / ground slam"],
	[["mouse_left"], "Shoot"],
	[["mouse_right"], "Aim down sights"],
	[["r"], "Reload"],
	[["f"], "Parry"],
	[["q"], "Kick (look down to boost)"],
	[["v"], "Shovel"],
	[["g"], "Grenade"],
	[["mouse_side_forward", "e"], "Grappling hook"],
	[["tab", "mouse_scroll"], "Weapon wheel / switch"],
	[["1", "6"], "Weapon slots 1-6"],
	[["escape"], "Pause"],
	[["f3"], "Performance panel"],
]


func _key_icon(k: String) -> Control:
	var path := "res://assets/ui/keys/%s.png" % k
	if not ResourceLoader.exists(path):
		var l := Label.new()
		l.text = k.to_upper()
		return l
	var t := TextureRect.new()
	t.texture = load(path)
	t.custom_minimum_size = Vector2(30, 30)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return t


func _audio(box: VBoxContainer) -> void:
	_row(box, "Master volume", _slider(0.0, 1.0, 0.01, Settings.volume, func(v: float) -> void:
		Settings.volume = v
		Settings.apply_volume()))
