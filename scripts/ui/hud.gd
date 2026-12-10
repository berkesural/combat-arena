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
var _scope: Control              # dürbün katmanı: siyah çerçeve, ince artı, mil-dot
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
var _cross_tex: Texture2D
var _cross_key := ""
var _ink_font: Font = load("res://assets/fonts/PirataOne-Regular.ttf")
const INK := Color(0.13, 0.08, 0.06)
const BLOOD_INK := Color(0.62, 0.07, 0.05)
var _portrait: TextureRect
var _portrait_home := Vector2.ZERO
var _portrait_shake := 0.0
var _gren: Control
var _wname: Label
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
	_build_scope()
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
func _build_scope() -> void:
	_scope = _canvas(_root, Control.PRESET_FULL_RECT, func(c: Control) -> void:
		var sz := c.size
		var mid := sz / 2.0
		var r := sz.y * 0.46
		var black := Color(0.02, 0.02, 0.02, 1.0)
		# dairenin dışını kapat: dört dikdörtgen + kenarda kalan köşeler için kalın halka
		c.draw_rect(Rect2(0, 0, mid.x - r, sz.y), black)
		c.draw_rect(Rect2(mid.x + r, 0, sz.x - mid.x - r, sz.y), black)
		c.draw_arc(mid, r + sz.y * 0.25, 0.0, TAU, 96, black, sz.y * 0.5)
		c.draw_arc(mid, r, 0.0, TAU, 96, Color(0, 0, 0, 0.7), 6.0)
		var ln := Color(0.05, 0.05, 0.05, 0.95)
		c.draw_line(Vector2(mid.x - r, mid.y), Vector2(mid.x - 14, mid.y), ln, 2.0)
		c.draw_line(Vector2(mid.x + 14, mid.y), Vector2(mid.x + r, mid.y), ln, 2.0)
		c.draw_line(Vector2(mid.x, mid.y + 14), Vector2(mid.x, mid.y + r), ln, 2.0)
		c.draw_line(Vector2(mid.x, mid.y - r), Vector2(mid.x, mid.y - 14), ln, 1.0)
		for i in range(1, 5):
			c.draw_circle(Vector2(mid.x, mid.y + 14 + i * r * 0.12), 2.2, ln)
		c.draw_circle(mid, 1.6, Color(0.9, 0.15, 0.1, 0.9)))
	_scope.visible = false


func _build_crosshair() -> void:
	_cross = _canvas(_root, Control.PRESET_CENTER, func(c: Control) -> void:
		var col := Color(1, 1, 1, 0.92)
		var k := Settings.crosshair_size
		if Settings.crosshair <= 0 or _cross_tex == null:
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				c.draw_line(d * 5.0 * k + Vector2(0.5, 0.5), d * 11.0 * k + Vector2(0.5, 0.5), Color(0, 0, 0, 0.5), 3.0)
				c.draw_line(d * 5.0 * k, d * 11.0 * k, col, 1.6)
		else:
			var side := 44.0 * k
			c.draw_texture_rect(_cross_tex, Rect2(Vector2(-side, -side) / 2.0, Vector2(side, side)), false)
		# orta nokta = erişim geri bildirimi: kanca tutacak yer varsa nokta büyür ve camgöbeği olur,
		# kancalıyken altın; halka yok, göz hep merkezde kalır
		var hooked := player != null and player.state.hook_on
		var dot_col := col.lerp(UiTheme.GOLD if hooked else Color(0.45, 0.95, 1.0), _ring_a)
		var r := 1.5 + 1.6 * _ring_a
		if Settings.crosshair_dot or _ring_a > 0.01:
			c.draw_circle(Vector2.ZERO, r + 1.0, Color(0, 0, 0, 0.55))
			c.draw_circle(Vector2.ZERO, r, dot_col))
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


## Savuşturma: ekran bir anlık beyaz parlar, nişangâh büyüyüp oturur, "PARRY" yazısı.
func parry_flash() -> void:
	var flash := ColorRect.new()
	flash.color = Color(1, 0.97, 0.88, 0.55)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(flash)
	var tw := flash.create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.25).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(flash.queue_free)
	_cross.scale = Vector2.ONE * 2.0
	create_tween().tween_property(_cross, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	center_message("PARRY", 0.6, UiTheme.GOLD)


## Ateşte nişangâh açılıp toplanır.
func fire_bloom() -> void:
	_cross.scale = Vector2.ONE * 1.55
	create_tween().tween_property(_cross, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD)


# --- Can ve stamina (çizim HUD: miğferli kafatası + parşömen) ---------------------------------------
func _build_health() -> void:
	var box := Control.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	box.position = Vector2(14, -172)
	box.custom_minimum_size = Vector2(340, 160)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)
	var scroll := _art("hud_scroll", Vector2(74, 26), Vector2(262, 127))
	box.add_child(scroll)
	_portrait = _art("hud_portrait", Vector2(0, 0), Vector2(90, 156))
	_portrait.pivot_offset = Vector2(45, 120)
	_portrait_home = _portrait.position
	box.add_child(_portrait)
	_hp_label = _ink_label(46)
	_hp_label.position = Vector2(150, 30)
	box.add_child(_hp_label)
	var tag := _ink_label(24)
	tag.text = "HP"
	tag.position = Vector2(252, 50)
	tag.name = "hp_tag"
	box.add_child(tag)
	_hp_bar = Control.new()
	_hp_bar.position = Vector2(152, 100)
	_hp_bar.size = Vector2(158, 11)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.draw.connect(func() -> void:
		var s := _hp_bar.size
		# mürekkeple çizilmiş kan çubuğu: titrek kenar, içi kırmızı mürekkep
		_hp_bar.draw_rect(Rect2(Vector2.ZERO, s), Color(INK, 0.18))
		_hp_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(s.x * _hp_shown, s.y)), Color(0.85, 0.55, 0.4, 0.6))
		_hp_bar.draw_rect(Rect2(Vector2(0, 1), Vector2(s.x * _hp_now, s.y - 2)), BLOOD_INK)
		_ink_frame(_hp_bar, Rect2(Vector2.ZERO, s)))
	box.add_child(_hp_bar)
	_stam = Control.new()
	_stam.position = Vector2(152, 128)
	_stam.size = Vector2(110, 18)
	_stam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stam.draw.connect(func() -> void:
		if player == null:
			return
		for i in 3:
			var fill := clampf(player.state.stamina - i, 0.0, 1.0)
			var c := Vector2(10 + i * 26, 8)
			var pts := PackedVector2Array([c + Vector2(0, -8), c + Vector2(9, 0), c + Vector2(0, 8), c + Vector2(-9, 0)])
			_stam.draw_colored_polygon(pts, Color(0.93, 0.88, 0.74, 0.9))
			if fill > 0.0:
				var f := PackedVector2Array([c + Vector2(0, -8) * fill, c + Vector2(9, 0) * fill, c + Vector2(0, 8) * fill, c + Vector2(-9, 0) * fill])
				_stam.draw_colored_polygon(f, Color(0.2, 0.45, 0.65) if fill >= 1.0 else Color(0.3, 0.5, 0.65, 0.7))
			pts.append(pts[0])
			_stam.draw_polyline(pts, INK, 2.0, true))
	box.add_child(_stam)


# --- Mermi ve el bombası (parşömen) --------------------------------------------------------------
func _build_ammo() -> void:
	var box := Control.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	box.position = Vector2(-286, -150)
	box.custom_minimum_size = Vector2(272, 140)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)
	box.add_child(_art("hud_scroll_plain", Vector2(0, 4), Vector2(272, 132)))
	_ammo_label = _ink_label(48)
	_ammo_label.position = Vector2(28, 10)
	box.add_child(_ammo_label)
	_ammo_max = _ink_label(22)
	_ammo_max.position = Vector2(96, 34)
	box.add_child(_ammo_max)
	_ammo_pips = Control.new()
	_ammo_pips.position = Vector2(30, 66)
	_ammo_pips.size = Vector2(150, 30)
	_ammo_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_pips.draw.connect(func() -> void:
		if player == null:
			return
		var w := player.weapons.pistol
		var mag := int(w.def["mag"])
		var s := _ammo_pips.size
		if w.reloading():
			var t := clampf(1.0 - w.reload_left / float(w.def["reload"]), 0.0, 1.0)
			var r := Rect2(Vector2(0, 8), Vector2(s.x, 10))
			_ammo_pips.draw_rect(Rect2(r.position, Vector2(r.size.x * t, r.size.y)), Color(0.55, 0.38, 0.12))
			_ink_frame(_ammo_pips, r)
			return
		# mürekkep mermiler: dolu = koyu, boş = sadece hat
		var pw := minf(14.0, (s.x - (mag - 1) * 3.0) / mag)
		for i in mag:
			var x := i * (pw + 3.0)
			var r2 := Rect2(Vector2(x, 6), Vector2(pw, 20))
			if i < w.ammo:
				_ammo_pips.draw_rect(Rect2(r2.position + Vector2(0, 5), Vector2(pw, 15)), Color(0.55, 0.38, 0.12))
				_ammo_pips.draw_circle(r2.position + Vector2(pw / 2.0, 5), pw / 2.0, Color(0.7, 0.5, 0.2))
			_ammo_pips.draw_rect(Rect2(r2.position + Vector2(0, 5), Vector2(pw, 15)), INK, false, 1.5)
			_ammo_pips.draw_arc(r2.position + Vector2(pw / 2.0, 5), pw / 2.0, PI, TAU, 8, INK, 1.5, true))
	box.add_child(_ammo_pips)
	_gren = Control.new()
	_gren.position = Vector2(196, 64)
	_gren.size = Vector2(60, 34)
	_gren.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gren.draw.connect(func() -> void:
		if player == null:
			return
		var wp := player.weapons
		for i in Weapons.GRENADES:
			var c := Vector2(12 + i * 28, 18)
			var have := i < wp.grenades
			_gren.draw_circle(c, 10.0, Color(0.28, 0.33, 0.2) if have else Color(0.93, 0.88, 0.74, 0.5))
			if not have and i == wp.grenades:
				_gren.draw_arc(c, 10.0, -PI / 2.0, -PI / 2.0 + TAU * wp.grenade_charge, 20, Color(0.28, 0.33, 0.2), 4.0, true)
			_gren.draw_arc(c, 10.0, 0, TAU, 20, INK, 2.0, true)
			_gren.draw_rect(Rect2(c + Vector2(-3, -15), Vector2(6, 5)), INK)
			_gren.draw_line(c + Vector2(3, -13), c + Vector2(9, -6), INK, 2.0, true))
	box.add_child(_gren)
	_wname = _ink_label(20)
	_wname.position = Vector2(30, 98)
	box.add_child(_wname)


## Kullanıcının çizimlerinden bir parça (assets/ui/<ad>.png), verilen kutuda.
func _art(art_name: String, pos: Vector2, sz: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load("res://assets/ui/%s.png" % art_name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.position = pos
	r.size = sz
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _ink_label(size: int) -> Label:
	var l := Label.new()
	if _ink_font:
		l.add_theme_font_override("font", _ink_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## El çizimi hissi: iki kez, hafif kaydırılmış ince mürekkep çerçeve.
func _ink_frame(c: Control, r: Rect2) -> void:
	c.draw_rect(r, INK, false, 2.0)
	c.draw_line(r.position + Vector2(-2, r.size.y + 1), r.position + Vector2(r.size.x + 3, r.size.y + 1), Color(INK, 0.6), 1.0)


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
func _icon(icon_name: String, side: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load("res://assets/ui/icon_%s.png" % icon_name)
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
	_ink(_hp_label, INK if _hp_now > 0.35 else BLOOD_INK)
	# portre: hasarda sarsılır ve kızarır, can azken kırmızı nabız atar
	_portrait_shake = maxf(0.0, _portrait_shake - dt * 3.0)
	var sh := _portrait_shake * _portrait_shake
	_portrait.position = _portrait_home + Vector2(randf_range(-6, 6), randf_range(-4, 4)) * sh
	_portrait.rotation = randf_range(-0.08, 0.08) * sh
	var low := clampf((0.35 - _hp_now) / 0.35, 0.0, 1.0) * (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.01))
	_portrait.modulate = Color.WHITE.lerp(Color(1.0, 0.45, 0.4), maxf(sh, low * 0.6))
	var key := "%d" % Settings.crosshair
	if key != _cross_key:
		_cross_key = key
		var cp := "res://assets/ui/crosshair_%d.png" % Settings.crosshair
		_cross_tex = load(cp) if Settings.crosshair > 0 and ResourceLoader.exists(cp) else null
	var scoped := player.viewmodel != null and player.viewmodel.scoped
	if scoped != _scope.visible:
		_scope.visible = scoped
		_scope.queue_redraw()
	_cross.visible = not scoped and (player.viewmodel == null or player.viewmodel.aim_w < 0.6 or not player.viewmodel.has_sights())
	_cross.queue_redraw()
	_gren.queue_redraw()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	(_hurt.material as ShaderMaterial).set_shader_parameter("amount", clampf((0.45 - _hp_now) * 2.0, 0.0, 0.8) * (0.75 + 0.25 * pulse))
	_hp_bar.queue_redraw()
	_stam.queue_redraw()
	var w := player.weapons.pistol
	_ammo_label.text = "--" if w.reloading() else str(w.ammo)
	_ink(_ammo_label, BLOOD_INK if w.ammo <= 3 and not w.reloading() else INK)
	_ammo_max.text = "Reloading" if w.reloading() else "/ %d" % int(w.def["mag"])
	_wname.text = String(w.def["name"])
	_ammo_pips.queue_redraw()
	_speed_shown = lerpf(_speed_shown, player.horizontal_speed(), minf(1.0, dt * 12.0))
	_speed_label.text = "%d m/s" % int(round(_speed_shown))
	_speed_bar.queue_redraw()
	var want := 1.0 if (player.hook_target != Vector3.INF or player.state.hook_on) else 0.0
	_ring_a = move_toward(_ring_a, want, dt * 10.0)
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


## Yazı rengi sadece değişince ayarlanır (her kare tema değişikliği bildirimi ve yeniden düzen olmasın).
static func _ink(l: Label, c: Color) -> void:
	if l.get_meta("ink", Color(0, 0, 0, 0)) != c:
		l.set_meta("ink", c)
		l.add_theme_color_override("font_color", c)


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
		Settings.preset, "on" if Settings.vsync else "off", "none" if Settings.max_fps == 0 else str(Settings.max_fps)] + _move_text()


## F3 hareket bölümü: mod, hızlar, ivme, kanca/salınım, zemin/duvar.
func _move_text() -> String:
	if player == null:
		return ""
	var st: MoveState = player.state
	var v: Vector3 = player.velocity
	var grounded: bool = player.is_on_floor()
	var fl := "%.0f°" % rad_to_deg(acos(clampf(player.get_floor_normal().y, -1.0, 1.0))) if grounded else "-"
	var extra := ""
	if st.hook_on:
		extra = "  rope %.1f m" % st.hook_len
	elif st.hanging:
		extra = "  swing ω %.2f rad/s · %.1f m/s" % [st.swing_omega, absf(st.swing_omega) * Movement.HANG_OFFSET]
	return "\n— movement —\nmode %s%s\nh %.1f · v %.1f · total %.1f m/s · accel %+.0f m/s²\nfloor %s (slope %s) · wall %s · dash bars %.1f" % [
		Movement.mode(st, grounded), extra, Vector2(v.x, v.z).length(), v.y, v.length(), player.move_accel,
		"yes" if grounded else "no", fl, "yes" if player.is_on_wall() else "no", st.stamina]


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
	credits.text = "Weapons: DJMaesen, Eduardo Kuhn, edward.alden99, Into Kaataja, denis_cliofas (CC BY 4.0)\nShovel: \"Omoplate De Sapeur\" by TwilightFox (CC BY 4.0)\nWarrior: \"Sci-FI Warrior Armor\" by Vasian-Digital3D (CC BY 4.0)\nCharacter & animations: Quaternius, Mesh2Motion (CC0), Mixamo\nFont: Pirata One (SIL OFL 1.1)\n" + Version.text()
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
		UiSounds.play("ui_back")
		return
	var on := not _pause.visible
	_pause.visible = on
	UiSounds.play("ui_open" if on else "ui_close")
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
	_portrait_shake = clampf(0.5 + amount / 50.0, 0.5, 1.0)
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
