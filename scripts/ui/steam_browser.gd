class_name SteamBrowser
extends PanelContainer
## Steam lobileri (test: Spacewar 480). Oda kur ya da listeden katıl. Arkadaş daveti: Shift+Tab > Invite.

signal host_requested
signal join_requested(owner_steam_id: int)
signal closed

var lobby: SteamLobby
var _list: VBoxContainer
var _info: Label


func _ready() -> void:
	theme = UiTheme.get_theme()
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -320.0
	offset_right = 320.0
	offset_top = -250.0
	offset_bottom = 250.0
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)
	var title := Label.new()
	title.text = "STEAM (TEST)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UiTheme.GOLD)
	vb.add_child(title)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.modulate = Color(1, 1, 1, 0.75)
	vb.add_child(_info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	var host := Button.new()
	host.text = "Create lobby"
	host.custom_minimum_size = Vector2(200, 42)
	host.pressed.connect(func() -> void: host_requested.emit())
	row.add_child(host)
	var ref := Button.new()
	ref.text = "Refresh"
	ref.custom_minimum_size = Vector2(140, 42)
	ref.pressed.connect(_refresh)
	row.add_child(ref)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 240)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(160, 40)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void: closed.emit())
	vb.add_child(back)
	if not SteamTransport.available():
		_info.text = SteamTransport.init_message + "\nSteam games need the GodotSteam add-on and the Steam client running."
		host.disabled = true
		ref.disabled = true
		return
	_info.text = SteamTransport.init_message + " · Test app: Spacewar (480). Invite friends with Shift+Tab."
	lobby.list_ready.connect(_show)
	lobby.joined.connect(func(lobby_owner: int) -> void: join_requested.emit(lobby_owner))
	lobby.failed.connect(func(r: String) -> void: _info.text = r)
	_refresh()


func _refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	var l := Label.new()
	l.text = "Searching..."
	l.modulate = Color(1, 1, 1, 0.55)
	_list.add_child(l)
	lobby.refresh()


func _show(lobbies: Array) -> void:
	for c in _list.get_children():
		c.queue_free()
	if lobbies.is_empty():
		var l := Label.new()
		l.text = "No lobbies yet. Create one, or ask a friend to."
		l.modulate = Color(1, 1, 1, 0.55)
		_list.add_child(l)
	for d: Dictionary in lobbies:
		var b := Button.new()
		var same: bool = d["version"] == Version.number()
		b.text = "%s   ·   %d/%d%s" % [d["name"], d["players"], d["max"], "" if same else "   (v%s)" % d["version"]]
		b.disabled = not same
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 40)
		b.pressed.connect(func() -> void: lobby.join(d["id"]))
		_list.add_child(b)
