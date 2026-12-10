class_name TitleScreen
extends CanvasLayer
## Açılış ekranı: arena arkada kararmış durur, logo nabız gibi atar, altında başlık ve menü.

## mode: "practice" (tek başına), "host" (LAN ev sahibi), "join" (target: IP)
signal map_changed(id: String)
signal start(mode: String, target: String)

var _root: Control


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.01, 0.01, 0.72)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	var logo_tex := load("res://assets/ui/logo.png") as Texture2D
	var glow := _logo(logo_tex, 330.0, Vector2(640, 215))
	glow.modulate = Color(1.0, 0.25, 0.1, 0.35)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	var logo := _logo(logo_tex, 300.0, Vector2(640, 215))
	var tw := create_tween().set_loops()
	tw.tween_property(logo, "scale", Vector2(1.03, 1.03), 1.6).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(glow, "scale", Vector2(1.12, 1.12), 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(logo, "scale", Vector2.ONE, 1.6).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(glow, "scale", Vector2(1.02, 1.02), 1.6).set_trans(Tween.TRANS_SINE)
	var title := Label.new()
	title.text = "COMBAT ARENA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", Color(0.93, 0.82, 0.6))
	title.add_theme_color_override("font_outline_color", Color(0.15, 0.05, 0.02))
	title.add_theme_constant_override("outline_size", 12)
	title.position = Vector2(0, 385)
	title.size = Vector2(1280, 70)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(title)
	var vb := GridContainer.new()
	vb.columns = 3
	vb.position = Vector2(328, 478)
	vb.size = Vector2(624, 104)
	vb.add_theme_constant_override("h_separation", 12)
	vb.add_theme_constant_override("v_separation", 12)
	_root.add_child(vb)
	_root.theme = UiTheme.get_theme()
	for pair: Array in [["Practice", _go.bind("practice", "")], ["Host LAN", _go.bind("host", "")],
			["Join LAN", _open_browser], ["Steam (test)", _open_steam], ["Settings", _open_settings],
			["Quit", func() -> void: get_tree().quit()]]:
		var b := Button.new()
		b.text = pair[0]
		b.custom_minimum_size = Vector2(200, 46)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(pair[1])
		vb.add_child(b)
	(vb.get_child(0) as Button).grab_focus.call_deferred()
	# harita seçimi: antrenman ve ev sahipliği bu haritada (katılan, ev sahibinin haritasına geçer)
	var mb := Button.new()
	mb.text = "Map: %s" % Maps.NAMES[Settings.map]
	mb.custom_minimum_size = Vector2(300, 40)
	mb.position = Vector2(490, 600)
	mb.add_theme_font_size_override("font_size", 20)
	mb.pressed.connect(func() -> void:
		var id := Maps.next(Settings.map)
		mb.text = "Map: %s" % Maps.NAMES[id]
		map_changed.emit(id))
	_root.add_child(mb)
	var ver := Label.new()
	ver.text = Version.text()
	ver.add_theme_font_size_override("font_size", 14)
	ver.modulate = Color(1, 1, 1, 0.55)
	ver.position = Vector2(1080, 690)
	ver.size = Vector2(190, 24)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(ver)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(black)
	create_tween().tween_property(black, "color:a", 0.0, 1.0)


func _logo(tex: Texture2D, side: float, center: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = Vector2(side, side)
	r.position = center - r.size / 2.0
	r.pivot_offset = r.size / 2.0
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(r)
	return r


func _go(mode: String, target: String) -> void:
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void:
		start.emit(mode, target)
		queue_free())


func _open_steam() -> void:
	var b := SteamBrowser.new()
	b.lobby = get_parent().call("steam_lobby")
	_root.add_child(b)
	b.closed.connect(b.queue_free)
	b.host_requested.connect(func() -> void:
		b.queue_free()
		_go("steam_host", ""))
	b.join_requested.connect(func(lobby_owner: int) -> void:
		b.queue_free()
		_go("steam_join", str(lobby_owner)))


func _open_browser() -> void:
	var b := LanBrowser.new()
	_root.add_child(b)
	b.closed.connect(b.queue_free)
	b.join_requested.connect(func(ip: String) -> void:
		b.queue_free()
		_go("join", ip))


func _open_settings() -> void:
	var menu := SettingsMenu.new()
	_root.add_child(menu)
	menu.closed.connect(menu.queue_free)
