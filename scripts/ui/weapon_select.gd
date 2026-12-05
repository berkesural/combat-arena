class_name WeaponSelect
extends Control
## Silah seçimi iki yolla:
##  - Q'ya kısa bas: bir önceki silaha anında geç (Doom tarzı hızlı değişim).
##  - Q basılı tutulur: ortada silah tekerleği açılır, fare yönüyle seçilir, bırakınca alınır
##    (tek oyunculuda zaman yavaşlar; açıkken bakış dönmez).
##  - 1-6 ya da fare tekerleği: anında değişir, üstte Half-Life tarzı yuva şeridi kısa süre görünür.

const RADIUS_IN := 70.0
const RADIUS_OUT := 190.0
const DEADZONE := 28.0
const BAR_TIME := 1.6
const SLOW := 0.3

var player: Player
var hud: Hud
var wheel_open := false
var _pick := Vector2.ZERO
var _hover := -1
var _bar_t := 0.0
var _open_t := 0                    # tekerleğin açıldığı an (ms): kısa basış = hızlı değişim
const TAP_MS := 180


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


## Fareye göre tekerlekteki yuva (-1: ortada, seçim yok). Yuva 0 en üstte, saat yönünde.
static func slot_at(v: Vector2, count: int) -> int:
	if v.length() < DEADZONE:
		return -1
	var a := fposmod(atan2(v.x, -v.y) + PI / count, TAU)
	return int(a / (TAU / count)) % count


func _input(event: InputEvent) -> void:
	if player == null or get_tree().paused or player.menu_open or (hud != null and hud.blocked):
		if wheel_open:
			_open(false)
		return
	var w := player.weapons
	if event.is_action_pressed("weapon_wheel"):
		_open(true)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_released("weapon_wheel"):
		if wheel_open and _hover >= 0:
			w.select(WeaponDefs.ORDER[_hover])
		elif wheel_open and Time.get_ticks_msec() - _open_t < TAP_MS:
			w.quick_swap()
			_show_bar()
		_open(false)
		get_viewport().set_input_as_handled()
		return
	if wheel_open and event is InputEventMouseMotion:
		_pick = (_pick + (event as InputEventMouseMotion).screen_relative).limit_length(RADIUS_OUT)
		_hover = slot_at(_pick, WeaponDefs.ORDER.size())
		queue_redraw()
		return
	for i in WeaponDefs.ORDER.size():
		if event.is_action_pressed("weapon_%d" % (i + 1)):
			w.select(WeaponDefs.ORDER[i])
			_show_bar()
			return
	if event.is_action_pressed("weapon_next"):
		w.cycle(1)
		_show_bar()
	elif event.is_action_pressed("weapon_prev"):
		w.cycle(-1)
		_show_bar()


func _open(on: bool) -> void:
	if on == wheel_open:
		return
	wheel_open = on
	_open_t = Time.get_ticks_msec()
	player.look_locked = on
	_pick = Vector2.ZERO
	_hover = -1
	var offline := hud == null or not hud.online
	if offline:
		Weapons.time_base = SLOW if on else 1.0
		Engine.time_scale = Weapons.time_base
	queue_redraw()


func _show_bar() -> void:
	_bar_t = BAR_TIME
	queue_redraw()


func _process(dt: float) -> void:
	if _bar_t > 0.0:
		_bar_t -= dt / maxf(Engine.time_scale, 0.05)
		queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var font := get_theme_default_font()
	if wheel_open:
		_draw_wheel(font)
	elif _bar_t > 0.0:
		_draw_bar(font, clampf(_bar_t / 0.4, 0.0, 1.0))


func _draw_wheel(font: Font) -> void:
	var c := size / 2.0
	var n := WeaponDefs.ORDER.size()
	var step := TAU / n
	draw_circle(c, RADIUS_OUT + 14.0, Color(0, 0, 0, 0.35))
	for i in n:
		var id: String = WeaponDefs.ORDER[i]
		var mid := i * step                         # 0 = üst, saat yönünde
		var a0 := mid - step / 2.0 + 0.03
		var a1 := mid + step / 2.0 - 0.03
		var pts := PackedVector2Array()
		for k in 9:
			var a := lerpf(a0, a1, k / 8.0)
			pts.append(c + Vector2(sin(a), -cos(a)) * RADIUS_OUT)
		for k in 9:
			var a := lerpf(a1, a0, k / 8.0)
			pts.append(c + Vector2(sin(a), -cos(a)) * RADIUS_IN)
		var sel := i == _hover
		var cur := id == player.weapons.current
		draw_colored_polygon(pts, Color(UiTheme.BLOOD, 0.85) if sel else Color(UiTheme.INK, 0.8))
		pts.append(pts[0])
		draw_polyline(pts, UiTheme.GOLD if sel or cur else Color(UiTheme.BRONZE, 0.6), 2.0 if sel else 1.0, true)
		var lp := c + Vector2(sin(mid), -cos(mid)) * (RADIUS_IN + RADIUS_OUT) / 2.0
		var g: WeaponState = player.weapons.guns[id]
		_text(font, lp + Vector2(0, -10), "%d" % (i + 1), 13, Color(UiTheme.GOLD, 0.8))
		_text(font, lp + Vector2(0, 8), WeaponDefs.WEAPONS[id]["name"], 15, UiTheme.TEXT)
		_text(font, lp + Vector2(0, 26), "%d / %d" % [g.ammo, int(g.def["mag"])], 12, Color(UiTheme.TEXT, 0.6))
	var label: String = WeaponDefs.WEAPONS[WeaponDefs.ORDER[_hover]]["name"] if _hover >= 0 else ""
	_text(font, c + Vector2(0, 6), label.to_upper(), 16, UiTheme.GOLD)
	if _pick.length() > 4.0:
		draw_line(c, c + _pick.normalized() * RADIUS_IN * 0.8, Color(UiTheme.GOLD, 0.7), 2.0, true)


func _draw_bar(font: Font, alpha: float) -> void:
	var n := WeaponDefs.ORDER.size()
	var w := 128.0
	var gap := 6.0
	var x0 := (size.x - (w * n + gap * (n - 1))) / 2.0
	for i in n:
		var id: String = WeaponDefs.ORDER[i]
		var cur := id == player.weapons.current
		var r := Rect2(x0 + i * (w + gap), 60.0, w, 52.0 if cur else 30.0)
		draw_rect(r, Color(UiTheme.INK, 0.8 * alpha))
		draw_rect(r, Color(UiTheme.GOLD if cur else UiTheme.BRONZE, alpha * (1.0 if cur else 0.5)), false, 1.5 if cur else 1.0)
		_text(font, r.position + Vector2(12, 20), "%d" % (i + 1), 14, Color(UiTheme.GOLD, alpha), false)
		if cur:
			var g: WeaponState = player.weapons.guns[id]
			_text(font, r.position + Vector2(w / 2.0, 20), WeaponDefs.WEAPONS[id]["name"], 14, Color(UiTheme.TEXT, alpha))
			_text(font, r.position + Vector2(w / 2.0, 42), "%d / %d" % [g.ammo, int(g.def["mag"])], 12, Color(UiTheme.TEXT, 0.7 * alpha))


func _text(font: Font, at: Vector2, t: String, fs: int, col: Color, centered := true) -> void:
	var x := at.x - (font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2.0 if centered else 0.0)
	draw_string(font, Vector2(x, at.y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
