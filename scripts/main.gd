extends Node
## Oyunun kökü: Kolezyum + oyuncu + hedef manken + HUD + sesler.
## "-- --smoke": duman testi, "-- --shots": ekran görüntüleri.

var world: Node3D
var arena: ArenaBuilder
var player: Player
var dummy: Dummy
var hud: Hud
var sfx: Sfx


func _ready() -> void:
	InputSetup.ensure()
	Settings.load_cfg()
	if OS.get_cmdline_user_args().has("--shots"):
		Settings.use_preset("High")     # CI yazılımsal çizer: Ultra süreyi aşıyor
	_build()
	if OS.get_cmdline_user_args().has("--smoke"):
		load("res://scripts/smoke_test.gd").run(self)
	elif OS.get_cmdline_user_args().has("--shots"):
		load("res://scripts/smoke_test.gd").screenshots(self)
	else:
		_title()


## Açılış ekranı: arena arkada donuk, logo nabız gibi atar; "Fight" ile oyun başlar.
func _title() -> void:
	get_tree().paused = true
	hud.visible = false
	hud.blocked = true
	var t := TitleScreen.new()
	add_child(t)
	t.start.connect(func() -> void:
		get_tree().paused = false
		hud.visible = true
		hud.blocked = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)


func _build() -> void:
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	arena = ArenaBuilder.new()
	world.add_child(arena)
	arena.build()
	dummy = Dummy.new()
	dummy.position = arena.dummy_spot
	world.add_child(dummy)
	player = Player.new()
	player.bars = ArenaDims.bars()
	player.position = arena.spawn
	world.add_child(player)
	player.look(0.0, 0.0)
	sfx = Sfx.new()
	add_child(sfx)
	_post()
	Settings.apply_all(get_tree())
	hud = Hud.new()
	hud.player = player
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	_wire_sounds()


func _wire_sounds() -> void:
	var w := player.weapons
	w.fired.connect(func() -> void:
		sfx.play("pistol", -4.0)
		hud.fire_bloom())
	w.punched.connect(func(hit: bool) -> void: sfx.play("punch", 0.0 if hit else -8.0))
	w.reload_started.connect(func() -> void: sfx.play("reload", -6.0, 0.0))
	w.hit_landed.connect(func(part: String) -> void:
		sfx.play("hitmark", -3.0, 0.04)
		if part == "head":
			sfx.play("headshot", -8.0)
		hud.hit_marker(part == "head"))
	w.wall_bounced.connect(func() -> void: sfx.play("land", -2.0, 0.1))
	player.dashed.connect(func() -> void: sfx.play("dash", -4.0))
	player.grappled.connect(func(hit: bool) -> void: sfx.play("hook" if hit else "dash", -2.0 if hit else -14.0, 0.1))
	player.hook_released.connect(func() -> void: sfx.play("dash", -10.0, 0.1))
	player.hung.connect(func() -> void: sfx.play("land", -6.0, 0.1))
	player.slid.connect(func() -> void: sfx.play("slide", -8.0))
	player.step.connect(func() -> void: sfx.play("step", -14.0, 0.15))
	player.landed.connect(func(speed: float) -> void:
		if speed > 8.0:
			sfx.play("land", clampf(-20.0 + speed * 0.4, -20.0, 0.0)))


## Haritadan düşen oyuncu doğma noktasına döner (güvenlik ağı).
func _physics_process(_dt: float) -> void:
	if player and player.global_position.y < arena.bounds.position.y:
		respawn()


func respawn() -> void:
	player.feed(null)
	player.global_position = arena.spawn
	player.velocity = Vector3.ZERO
	player.state = MoveState.new()
	player.reset_physics_interpolation()


## Oyuncunun içinde olması gereken alan (duman testi).
func arena_bounds() -> AABB:
	return arena.bounds


## Son işlem katmanı: 3D görüntünün üstünde, HUD'un altında (vinyet, gren, renk ayrımı, keskinlik).
func _post() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/post.gdshader")
	rect.material = m
	rect.add_to_group("post_fx")
	layer.add_child(rect)
	add_child(layer)
