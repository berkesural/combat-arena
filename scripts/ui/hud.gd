class_name Hud
extends CanvasLayer
## Oyun ekranı: nişangâh (kanca menzil halkası), çarpı isabet işareti, can (gecikmeli hasar çubuğu),
## stamina, mermi (fişek dizisi + şarjör ilerlemesi), hız göstergesi, düşük can kenar kızarması, FPS.
## Esc: duraklatma menüsü (Resume / Settings / Quit).

var blocked := false   # açılış ekranındayken Esc duraklatma menüsünü açmasın
var online := false    # çok oyunculu: Esc menüsü oyunu durdurmaz
var weapon_select: WeaponSelect

signal reconnect_pressed
signal menu_pressed

var player: Player
var _root: Control
var _cross: Control
var _ring: Control
var _marker: Control
var _marker_head := false
var _hp_bar: Control
var _hp_label: Label
var _hp_shown := 1.0           # gecikmeli (beyaz) hasar çubuğu
var _hp_now := 1.0
var _stam: Control
var _ammo_label: Label
var _ammo_max: Label
var _ammo_pips: Control
var _speed_label: Label
var _speed_bar: Control
var _speed_shown := 0.0
var _hurt: ColorRect
var _fps: Label
var _perf: Label               # F3: ayrıntılı performans paneli
var _perf_t := 0.0
var _logic_ms := 0.0           # bizim betiklerimizin bu karedeki süresi (HUD + oyuncu + silahlar)
var _pause: Control
var _settings: SettingsMenu
var _ring_a := 0.0
var _burst: Control              # isabet patlaması: nişangâhtan dışa beyaz çizgiler
var _burst_a := 0.0
var _burst_rays: Array[float] = []
var _burst_big := false
var _killed: Label               # öldürme etiketi (nişangâhın altında)
var _ink_tw: Tween
var _killed_tw: Tween
var _hurt_tw: Tween


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_hurt = ColorRect.new()
	_hurt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hm := ShaderMaterial.new()
	hm.shader = _vignette_shader()
	_hurt.material = hm
	_root.add_child(_hurt)
	_build_crosshair()
	_build_health()
	_build_ammo()
	_build_speed()
	_perf = Label.new()
	_perf.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_perf.position = Vector2(14, 10)
	_perf.add_theme_font_size_override("font_size", 14)
	_perf.visible = false
	_root.add_child(_perf)
	_fps = Label.new()
	_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_fps.position += Vector2(-120, 12)
	_fps.add_theme_font_size_override("font_size", 15)
	_fps.modulate = Color(1, 1, 1, 0.7)
	_root.add_child(_fps)
	weapon_select = WeaponSelect.new()
	weapon_select.player = player
	weapon_select.hud = self
	_root.add_child(weapon_select)
	_build_pause()
	_build_net()


# --- Nişangâh, kanca halkası, isabet çarpısı -------------------------------------------------
func _build_crosshair() -> void:
	_cross = _canvas(_root, Control.PRESET_CENTER, func(c: Control) -> void:
		var col := Color(1, 1, 1, 0.92)
		c.draw_circle(Vector2.ZERO, 1.6, col)
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			c.draw_line(d * 5.0 + Vector2(0.5, 0.5), d * 11.0 + Vector2(0.5, 0.5), Color(0, 0, 0, 0.5), 3.0)
			c.draw_line(d * 5.0, d * 11.0, col, 1.6))
	_ring = _canvas(_root, Control.PRESET_CENTER, func(c: Control) -> void:
		if _ring_a <= 0.01:
			return
		var hooked := player != null and player.state.hook_on
		var col := (UiTheme.GOLD if hooked else Color(0.6, 0.9, 1.0)) * Color(1, 1, 1, _ring_a)
		for k in 4:
			var a0 := TAU * k / 4.0 + PI / 4.0 - 0.45
			c.draw_arc(Vector2.ZERO, 19.0, a0, a0 + 0.9, 10, col, 2.0, true))
	_marker = _canvas(_root, Control.PRESET_CENTER, func(c: Control) -> void:
		var col := Color(1.0, 0.25, 0.2) if _marker_head else Color(1, 1, 1)
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			c.draw_line(d * 5.0, d * 10.5, Color(0, 0, 0, 0.6), 4.0, true)
			c.draw_line(d * 5.0, d * 10.5, col, 2.2, true))
	_marker.modulate.a = 0.0
	_burst = _canvas(_root, Control.PRESET_CENTER, func(c: Control) -> void:
		if _burst_a <= 0.01:
			return
		var grow := 1.0 - _burst_a
		var r0 := 13.0 + grow * 10.0
		var r1 := r0 + (34.0 if _burst_big else 22.0) * (0.4 + _burst_a)
		for a: float in _burst_rays:
			var d := Vector2.from_angle(a)
			c.draw_line(d * r0, d * r1, Color(1, 1, 1, _burst_a * 0.9), 2.0 if _burst_big else 1.4, true)
		if _burst_big:
			c.draw_circle(Vector2.ZERO, 10.0 + grow * 26.0, Color(1, 0.95, 0.85, _burst_a * 0.35)))
	_killed = Label.new()
	_killed.text = " KILLED "
	_killed.add_theme_font_size_override("font_size", 18)
	_killed.add_theme_color_override("font_color", Color(1, 0.96, 0.92))
	var kb := StyleBoxFlat.new()
	kb.bg_color = Color(0.75, 0.06, 0.05, 0.92)
	kb.set_content_margin_all(3)
	_killed.add_theme_stylebox_override("normal", kb)
	_killed.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_killed.position += Vector2(-38, 34)
	_killed.modulate.a = 0.0
	_killed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_killed)


## İsabet patlaması: kısa beyaz çizgiler (yakın dövüşte daha büyük, ortada parlama).
func hit_burst(big: bool) -> void:
	_burst_big = big
	_burst_rays.clear()
	for i in (12 if big else 7):
		_burst_rays.append(randf() * TAU)
	_burst_a = 1.0


## Öldürme: bir anlık mürekkep (siyah-beyaz manga) karesi, "KILLED" etiketi.
func kill_confirm() -> void:
	var post := get_tree().get_first_node_in_group("post_fx") as CanvasItem
	if post and post.material:
		if _ink_tw:
			_ink_tw.kill()
		_ink_tw = create_tween()
		_ink_tw.tween_method(func(v: float) -> void: (post.material as ShaderMaterial).set_shader_parameter("ink", v), 1.0, 0.0, 0.3).set_delay(0.09)
		(post.material as ShaderMaterial).set_shader_parameter("ink", 1.0)
	_killed.scale = Vector2(1.4, 1.4)
	_killed.pivot_offset = _killed.size / 2.0
	_killed.modulate.a = 1.0
	if _killed_tw:
		_killed_tw.kill()
	_killed_tw = create_tween().set_parallel(true)
	_killed_tw.tween_property(_killed, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK)
	_killed_tw.tween_property(_killed, "modulate:a", 0.0, 0.4).set_delay(0.9)
	hit_burst(true)


## İsabet: küçük çarpı (kafa: kırmızı, daha büyük). Ses main'de çalınır.
func hit_marker(head: bool) -> void:
	_marker_head = head
	_marker.queue_redraw()
	_marker.scale = Vector2.ONE * (1.45 if head else 1.2)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_marker, "modulate:a", 0.0, 0.28 if head else 0.2).from(1.0).set_delay(0.05)
	tw.tween_property(_marker, "scale", Vector2.ONE, 0.1).set_trans(Tween.TRANS_QUAD)


## Ateşte nişangâh açılıp toplanır.
func fire_bloom() -> void:
	_cross.scale = Vector2.ONE * 1.55
	create_tween().tween_property(_cross, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD)


# --- Can ve stamina ----------------------------------------------------------------------------
func _build_health() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	panel.position = Vector2(24, -112)
	panel.custom_minimum_size = Vector2(360, 86)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(panel)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	panel.add_child(hb)
	hb.add_child(_icon("health", 54))
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	hb.add_child(vb)
	var top := HBoxContainer.new()
	vb.add_child(top)
	_hp_label = Label.new()
	_hp_label.add_theme_font_size_override("font_size", 28)
	_hp_label.add_theme_color_override("font_color", UiTheme.TEXT)
	top.add_child(_hp_label)
	var tag := Label.new()
	tag.text = " HP"
	tag.add_theme_font_size_override("font_size", 14)
	tag.modulate = Color(1, 1, 1, 0.6)
	tag.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(tag)
	_hp_bar = Control.new()
	_hp_bar.custom_minimum_size = Vector2(250, 12)
	_hp_bar.draw.connect(func() -> void:
		var s := _hp_bar.size
		_hp_bar.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.6))
		_hp_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(s.x * _hp_shown, s.y)), Color(1, 0.9, 0.8, 0.85))
		var col := UiTheme.BLOOD.lerp(Color(0.95, 0.3, 0.15), clampf(1.0 - _hp_now * 2.0, 0.0, 1.0))
		_hp_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(s.x * _hp_now, s.y)), col)
		_hp_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(s.x * _hp_now, s.y * 0.35)), Color(1, 1, 1, 0.18))
		for k in range(1, 10):
			_hp_bar.draw_line(Vector2(s.x * k / 10.0, 0), Vector2(s.x * k / 10.0, s.y), Color(0, 0, 0, 0.35), 1.0)
		_hp_bar.draw_rect(Rect2(Vector2.ZERO, s), UiTheme.BRONZE.darkened(0.2), false, 1.0))
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_hp_bar)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 6)
	vb.add_child(srow)
	srow.add_child(_icon("stamina", 22))
	_stam = Control.new()
	_stam.custom_minimum_size = Vector2(220, 10)
	_stam.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stam.draw.connect(func() -> void:
		if player == null:
			return
		var w := (_stam.size.x - 12.0) / 3.0
		for i in 3:
			var fill := clampf(player.state.stamina - i, 0.0, 1.0)
			var r := Rect2(Vector2(i * (w + 6.0), 0), Vector2(w, _stam.size.y))
			_stam.draw_rect(r, Color(0, 0, 0, 0.55))
			var col := Color(0.4, 0.8, 1.0) if fill >= 1.0 else Color(0.3, 0.55, 0.75, 0.8)
			_stam.draw_rect(Rect2(r.position, Vector2(r.size.x * fill, r.size.y)), col)
			_stam.draw_rect(r, Color(0.4, 0.8, 1.0, 0.5), false, 1.0))
	srow.add_child(_stam)


# --- Mermi ---------------------------------------------------------------------------------------
func _build_ammo() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.position = Vector2(-264, -112)
	panel.custom_minimum_size = Vector2(240, 86)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(panel)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	panel.add_child(hb)
	hb.add_child(_icon("ammo", 50))
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	var top := HBoxContainer.new()
	vb.add_child(top)
	_ammo_label = Label.new()
	_ammo_label.add_theme_font_size_override("font_size", 34)
	top.add_child(_ammo_label)
	_ammo_max = Label.new()
	_ammo_max.add_theme_font_size_override("font_size", 16)
	_ammo_max.modulate = Color(1, 1, 1, 0.6)
	_ammo_max.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(_ammo_max)
	_ammo_pips = Control.new()
	_ammo_pips.custom_minimum_size = Vector2(160, 10)
	_ammo_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_pips.draw.connect(func() -> void:
		if player == null:
			return
		var w := player.weapons.pistol
		var mag := int(w.def["mag"])
		var s := _ammo_pips.size
		if w.reloading():
			var t := clampf(1.0 - w.reload_left / float(w.def["reload"]), 0.0, 1.0)
			_ammo_pips.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.55))
			_ammo_pips.draw_rect(Rect2(Vector2.ZERO, Vector2(s.x * t, s.y)), UiTheme.GOLD)
			return
		var pw := (s.x - (mag - 1) * 2.0) / mag
		for i in mag:
			var on := i < w.ammo
			_ammo_pips.draw_rect(Rect2(Vector2(i * (pw + 2.0), 0), Vector2(pw, s.y)), UiTheme.GOLD if on else Color(0.2, 0.15, 0.1, 0.7)))
	vb.add_child(_ammo_pips)


# --- Hız -----------------------------------------------------------------------------------------
func _build_speed() -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	vb.position += Vector2(-90, -78)
	vb.custom_minimum_size = Vector2(180, 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(vb)
	_speed_label = Label.new()
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_label.add_theme_font_size_override("font_size", 20)
	vb.add_child(_speed_label)
	_speed_bar = Control.new()
	_speed_bar.custom_minimum_size = Vector2(180, 5)
	_speed_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_bar.draw.connect(func() -> void:
		var s := _speed_bar.size
		var t := clampf(_speed_shown / 40.0, 0.0, 1.0)
		_speed_bar.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.5))
		var col := Color(0.4, 0.8, 1.0).lerp(Color(1.0, 0.55, 0.15), smoothstep(0.3, 0.8, t))
		_speed_bar.draw_rect(Rect2(Vector2(s.x * (1.0 - t) / 2.0, 0), Vector2(s.x * t, s.y)), col))
	vb.add_child(_speed_bar)


# --- Yardımcılar --------------------------------------------------------------------------------
func _canvas(parent: Control, preset: int, painter: Callable) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(preset)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(painter.bind(c))
	parent.add_child(c)
	return c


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


func _vignette_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	vec2 c = UV - 0.5;
	float r = smoothstep(0.25, 0.75, length(c * vec2(1.6, 1.0)));
	COLOR = vec4(0.55, 0.02, 0.0, r * amount);
}"""
	return sh


func _process(dt: float) -> void:
	# menü açıkken imleç her zaman görünür ve serbest (başka bir yer yakalamış olsa bile)
	if (_pause.visible or _settings != null or (_lost != null and _lost.visible)) and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if player == null:
		return
	var t0 := Time.get_ticks_usec()
	_hp_now = clampf(player.health.hp / player.health.max_hp, 0.0, 1.0)
	_hp_shown = _hp_now if _hp_now > _hp_shown else move_toward(_hp_shown, _hp_now, dt * 0.6)
	_hp_label.text = str(int(ceil(player.health.hp)))
	_hp_label.add_theme_color_override("font_color", UiTheme.TEXT if _hp_now > 0.35 else Color(1.0, 0.35, 0.25))
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	(_hurt.material as ShaderMaterial).set_shader_parameter("amount", clampf((0.45 - _hp_now) * 2.0, 0.0, 0.8) * (0.75 + 0.25 * pulse))
	_hp_bar.queue_redraw()
	_stam.queue_redraw()
	var w := player.weapons.pistol
	_ammo_label.text = "--" if w.reloading() else str(w.ammo)
	_ammo_label.add_theme_color_override("font_color", Color(1.0, 0.4, 0.3) if w.ammo <= 3 and not w.reloading() else UiTheme.TEXT)
	_ammo_max.text = (" RELOADING" if w.reloading() else " / %d" % int(w.def["mag"])) + "   " + String(w.def["name"]).to_upper()
	_ammo_pips.queue_redraw()
	_speed_shown = lerpf(_speed_shown, player.horizontal_speed(), minf(1.0, dt * 12.0))
	_speed_label.text = "%d m/s" % int(round(_speed_shown))
	_speed_bar.queue_redraw()
	var want := 1.0 if (player.hook_target != Vector3.INF or player.state.hook_on) else 0.0
	_ring_a = move_toward(_ring_a, want, dt * 8.0)
	_ring.queue_redraw()
	if _burst_a > 0.0:
		_burst_a = maxf(0.0, _burst_a - dt / (0.22 if _burst_big else 0.14))
		_burst.queue_redraw()
	_logic_ms = lerpf(_logic_ms, (Time.get_ticks_usec() - t0) / 1000.0 + player.logic_ms, 0.1)
	_fps.visible = Settings.show_fps and not _perf.visible
	_fps.text = "%d FPS" % Engine.get_frames_per_second()
	if _perf.visible:
		_perf_t -= dt
		if _perf_t <= 0.0:
			_perf_t = 0.25
			_perf.text = _perf_text()


## F3 paneli: darboğazın işlemci mi ekran kartı mı olduğunu gösterir.
func _perf_text() -> String:
	var vp := get_viewport()
	var rid := vp.get_viewport_rid()
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	var frame := 1000.0 / maxf(1.0, Engine.get_frames_per_second())
	var out := Vector2(get_window().size)                 # gerçek pencere pikseli (arayüz ölçeği değil)
	var s3d := out * Settings.render_scale()
	var bound := "GPU-bound" if gpu > frame * 0.8 else ("VSync / FPS cap" if Settings.vsync or Settings.max_fps > 0 else "CPU-bound")
	var up: int = Settings.gfx["upscaler"]
	var mode := "native" if up == 0 else "%s %s" % [Settings.UPSCALERS[up], Settings.FSR_MODES[int(Settings.gfx["fsr_mode"])]]
	return Version.text() + "\n%d FPS  (%.1f ms)   %s\nGPU: %s\nGPU time %.2f ms · CPU render %.2f ms · game logic %.2f ms · physics %.2f ms\n3D %dx%d → %dx%d (%s)\ndraw calls %d · objects %d · triangles %dk · VRAM %d MB\npreset %s · vsync %s · fps cap %s" % [
		Engine.get_frames_per_second(), frame, bound,
		RenderingServer.get_video_adapter_name(),
		gpu, cpu, _logic_ms, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		int(s3d.x), int(s3d.y), int(out.x), int(out.y), mode,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		Settings.preset, "on" if Settings.vsync else "off", "none" if Settings.max_fps == 0 else str(Settings.max_fps)]


# --- Duraklatma ---------------------------------------------------------------------------------
func _build_pause() -> void:
	_pause = PanelContainer.new()
	_pause.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_pause.custom_minimum_size = Vector2(380, 0)
	_pause.position = Vector2(-190, -190)
	_pause.visible = false
	_pause.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_pause)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_pause.add_child(vb)
	var laurel := _icon("laurel", 64)
	laurel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(laurel)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", UiTheme.GOLD)
	vb.add_child(title)
	for pair: Array in [["Resume", toggle_pause], ["Settings", open_settings], ["Quit", func() -> void:
			Settings.save()
			get_tree().quit()]]:
		var b := Button.new()
		b.text = pair[0]
		b.custom_minimum_size = Vector2(0, 44)
		b.pressed.connect(pair[1])
		vb.add_child(b)
	var credits := Label.new()
	credits.text = "Weapons: DJMaesen, Eduardo Kuhn, edward.alden99, Into Kaataja, denis_cliofas (CC BY 4.0)\nWarrior: \"Sci-FI Warrior Armor\" by Vasian-Digital3D (CC BY 4.0)\nCharacter & animations: Quaternius, Mesh2Motion (CC0)\n" + Version.text()
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits.add_theme_font_size_override("font_size", 12)
	credits.modulate = Color(1, 1, 1, 0.55)
	vb.add_child(credits)


func open_settings() -> void:
	_pause.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_settings = SettingsMenu.new()
	_root.add_child(_settings)
	_settings.closed.connect(func() -> void:
		_settings.queue_free()
		_settings = null
		_pause.visible = true)


func toggle_pause() -> void:
	if _settings:
		_settings.queue_free()
		_settings = null
		Settings.save()
		_pause.visible = true
		return
	var on := not _pause.visible
	_pause.visible = on
	if online:
		player.menu_open = on
	else:
		get_tree().paused = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	if not on:
		Settings.save()


func _unhandled_input(event: InputEvent) -> void:
	if blocked:
		return
	if event.is_action_pressed("perf"):
		_perf.visible = not _perf.visible
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), _perf.visible)
		_perf_t = 0.0
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()


# --- Çok oyunculu katman: skor, ping, öldürme akışı, ortada mesaj, bağlantı koptu --------------
var _score: Label
var _feed: VBoxContainer
var _center: Label
var _lost: PanelContainer
var _lost_label: Label
var _center_tw: Tween


func _build_net() -> void:
	_score = Label.new()
	_score.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_score.position += Vector2(-300, 14)
	_score.custom_minimum_size = Vector2(600, 0)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score.add_theme_font_size_override("font_size", 20)
	_score.add_theme_color_override("font_color", UiTheme.GOLD)
	_score.visible = false
	_root.add_child(_score)
	_feed = VBoxContainer.new()
	_feed.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_feed.position += Vector2(-330, 44)
	_feed.custom_minimum_size = Vector2(310, 0)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_feed)
	_center = Label.new()
	_center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_center.position += Vector2(-400, -130)
	_center.custom_minimum_size = Vector2(800, 0)
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.add_theme_font_size_override("font_size", 30)
	_center.modulate.a = 0.0
	_root.add_child(_center)
	_lost = PanelContainer.new()
	_lost.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_lost.position = Vector2(-230, -110)
	_lost.custom_minimum_size = Vector2(460, 0)
	_lost.visible = false
	_lost.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_lost)
	var vb := VBoxContainer.new()
	vb.name = "Box"
	vb.add_theme_constant_override("separation", 12)
	_lost.add_child(vb)
	_lost_label = Label.new()
	_lost_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lost_label.custom_minimum_size = Vector2(420, 0)
	vb.add_child(_lost_label)
	for pair: Array in [["Reconnect", func() -> void: reconnect_pressed.emit()], ["Main Menu", func() -> void: menu_pressed.emit()]]:
		var b := Button.new()
		b.text = pair[0]
		b.custom_minimum_size = Vector2(0, 42)
		b.pressed.connect(pair[1])
		b.name = pair[0].replace(" ", "")
		vb.add_child(b)


func set_scoreboard(text: String, ping_ms: float) -> void:
	_score.visible = text != ""
	_score.text = text + ("      %d ms" % int(ping_ms) if ping_ms > 0.0 else "")


func add_feed(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_font_size_override("font_size", 16)
	_feed.add_child(l)
	if _feed.get_child_count() > 5:
		_feed.get_child(0).queue_free()
	var tw := create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


func center_message(text: String, secs := 2.5, col := UiTheme.TEXT) -> void:
	_center.text = text
	_center.add_theme_color_override("font_color", col)
	if _center_tw:
		_center_tw.kill()
	_center_tw = create_tween()
	_center_tw.tween_property(_center, "modulate:a", 1.0, 0.15)
	_center_tw.tween_interval(secs)
	_center_tw.tween_property(_center, "modulate:a", 0.0, 0.5)


func hurt_flash(amount: float) -> void:
	player.shake(clampf(amount / 100.0, 0.05, 0.3))
	var post := get_tree().get_first_node_in_group("post_fx") as CanvasItem
	if post and post.material:
		if _hurt_tw:
			_hurt_tw.kill()
		_hurt_tw = create_tween()
		_hurt_tw.tween_method(func(v: float) -> void: (post.material as ShaderMaterial).set_shader_parameter("hurt", v),
				clampf(0.35 + amount / 60.0, 0.4, 1.0), 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func connection_lost(reason: String, can_reconnect: bool) -> void:
	_lost_label.text = reason
	(_lost.get_node("Box/Reconnect") as Button).visible = can_reconnect
	_lost.visible = true
	_pause.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func hide_connection_lost() -> void:
	_lost.visible = false
