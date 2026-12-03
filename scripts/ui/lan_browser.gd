class_name LanBrowser
extends PanelContainer
## LAN oyun listesi: yerel ağdaki odalar kendiliğinden görünür (LanDiscovery). İstersen IP ile doğrudan katıl.

signal join_requested(ip: String)
signal closed

var _disc: LanDiscovery
var _list: VBoxContainer
var _empty: Label
var _name: LineEdit
var _ip: LineEdit


func _ready() -> void:
	theme = UiTheme.get_theme()
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -320.0
	offset_right = 320.0
	offset_top = -260.0
	offset_bottom = 260.0
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)
	var title := Label.new()
	title.text = "JOIN LAN GAME"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UiTheme.GOLD)
	vb.add_child(title)
	var nrow := HBoxContainer.new()
	var nl := Label.new()
	nl.text = "Your name"
	nl.custom_minimum_size = Vector2(140, 0)
	nrow.add_child(nl)
	_name = LineEdit.new()
	_name.text = Settings.player_name
	_name.max_length = 16
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_changed.connect(func(t: String) -> void: Settings.player_name = t)
	nrow.add_child(_name)
	vb.add_child(nrow)
	var head := Label.new()
	head.text = "Games on your network"
	head.modulate = Color(1, 1, 1, 0.7)
	vb.add_child(head)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 230)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	sc.add_child(_list)
	_empty = Label.new()
	_empty.text = "Searching... (the host must press Host LAN)"
	_empty.modulate = Color(1, 1, 1, 0.55)
	_list.add_child(_empty)
	var irow := HBoxContainer.new()
	irow.add_theme_constant_override("separation", 8)
	_ip = LineEdit.new()
	_ip.placeholder_text = "Host IP, e.g. 192.168.1.20"
	_ip.text = Settings.last_join
	_ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	irow.add_child(_ip)
	var jb := Button.new()
	jb.text = "Join IP"
	jb.custom_minimum_size = Vector2(120, 38)
	jb.pressed.connect(func() -> void:
		if _ip.text.strip_edges() != "":
			_join(_ip.text.strip_edges()))
	irow.add_child(jb)
	vb.add_child(irow)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(160, 40)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void:
		Settings.save()
		closed.emit())
	vb.add_child(back)
	_disc = LanDiscovery.new()
	add_child(_disc)
	if not _disc.listen():
		_empty.text = "Can't scan the network on this PC right now. Use Join IP."
	_disc.servers_changed.connect(_refresh)


func _refresh() -> void:
	for c in _list.get_children():
		if c != _empty:
			c.queue_free()
	_empty.visible = _disc.servers.is_empty()
	for ip: String in _disc.servers:
		var d: Dictionary = _disc.servers[ip]
		var b := Button.new()
		var same := str(d.get("v", "")) == Version.number()
		b.text = "%s   ·   %d/%d players   ·   %s%s" % [d.get("n", "?"), int(d.get("c", 0)), int(d.get("m", 0)), ip,
				"" if same else "   (v%s, needs update)" % d.get("v", "?")]
		b.disabled = not same
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 40)
		b.pressed.connect(_join.bind(ip))
		_list.add_child(b)


func _join(ip: String) -> void:
	Settings.last_join = ip
	Settings.save()
	join_requested.emit(ip)
