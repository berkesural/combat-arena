class_name UiTheme
extends RefCounted
## Ortak arayüz teması: koyu, bronz kenarlı paneller; kızıl-altın vurgular. Menüler ve HUD kullanır.

const BRONZE := Color(0.78, 0.55, 0.28)
const GOLD := Color(0.96, 0.82, 0.52)
const BLOOD := Color(0.78, 0.12, 0.08)
const INK := Color(0.05, 0.035, 0.03, 0.86)
const TEXT := Color(0.94, 0.89, 0.8)

static var _theme: Theme
const KIT := "res://assets/ui/kit/%s.png"


## Kenney arayüz kitinden (koyu demir/bronz boyanmış) dokulu kutu; dokular yoksa null.
static func kit(name: String, margin: float, depth := 0.0, pad := Vector2(12, 8)) -> StyleBoxTexture:
	if not ResourceLoader.exists(KIT % name):
		return null
	var s := StyleBoxTexture.new()
	s.texture = load(KIT % name)
	s.set_texture_margin_all(margin)
	s.texture_margin_bottom = margin + depth
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y + depth
	return s


static func panel(bg := INK, border := BRONZE, radius := 6, width := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(10)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 6
	return s


static func get_theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 18
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.9))
	t.set_constant("outline_size", "Label", 4)
	var kp: StyleBox = kit("panel_panel", 32, 0, Vector2(18, 16))
	t.set_stylebox("panel", "PanelContainer", kp if kp else panel())
	t.set_stylebox("panel", "Panel", kp if kp else panel())
	for st: Array in [["normal", Color(0.12, 0.08, 0.06, 0.95), BRONZE.darkened(0.3)],
			["hover", Color(0.22, 0.12, 0.07, 0.98), GOLD],
			["pressed", Color(0.35, 0.12, 0.06, 1.0), GOLD],
			["focus", Color(0, 0, 0, 0), GOLD],
			["disabled", Color(0.08, 0.07, 0.06, 0.7), Color(0.3, 0.28, 0.25)]]:
		var b: StyleBox = kit("button_" + st[0], 10, 4) if st[0] != "focus" else null
		if b == null:
			var f := panel(st[1], st[2], 4, 2)
			f.shadow_size = 0
			f.set_content_margin_all(8)
			b = f
		for cls: String in ["Button", "OptionButton"]:
			t.set_stylebox(st[0], cls, b)
	for cls: String in ["Button", "OptionButton", "CheckBox", "CheckButton"]:
		t.set_color("font_color", cls, TEXT)
		t.set_color("font_hover_color", cls, GOLD)
		t.set_color("font_pressed_color", cls, GOLD)
		t.set_color("font_focus_color", cls, GOLD)
	var grab := StyleBoxFlat.new()
	grab.bg_color = BRONZE
	grab.set_corner_radius_all(3)
	grab.content_margin_top = 3
	grab.content_margin_bottom = 3
	t.set_stylebox("grabber_area", "HSlider", grab)
	t.set_stylebox("grabber_area_highlight", "HSlider", grab)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0, 0, 0, 0.6)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	var tab_sel: StyleBox = kit("tab_tab_on", 10, 0, Vector2(14, 6))
	var tab_un: StyleBox = kit("tab_tab_off", 10, 0, Vector2(14, 6))
	if tab_sel == null:
		tab_sel = panel(Color(0.22, 0.1, 0.06, 0.98), GOLD, 4, 2)
		tab_un = panel(Color(0.08, 0.06, 0.05, 0.9), BRONZE.darkened(0.4), 4, 1)
		(tab_sel as StyleBoxFlat).shadow_size = 0
		(tab_un as StyleBoxFlat).shadow_size = 0
	t.set_stylebox("tab_selected", "TabContainer", tab_sel)
	t.set_stylebox("tab_unselected", "TabContainer", tab_un)
	t.set_stylebox("tab_hovered", "TabContainer", tab_sel)
	t.set_stylebox("panel", "TabContainer", panel(Color(0.04, 0.03, 0.025, 0.92), BRONZE.darkened(0.2), 4, 1))
	t.set_color("font_selected_color", "TabContainer", GOLD)
	t.set_color("font_unselected_color", "TabContainer", TEXT.darkened(0.25))
	_theme = t
	UiSounds.install()
	if ResourceLoader.exists(KIT % "cursor"):
		Input.set_custom_mouse_cursor(load(KIT % "cursor"), Input.CURSOR_ARROW, Vector2(4, 4))
	return t
