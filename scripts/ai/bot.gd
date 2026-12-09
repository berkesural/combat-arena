class_name Bot
extends Player
## Yapay zekâ rakip: oyuncuyla aynı gövde (Player), aynı hareket ve silahlar. Girdiyi BotBrain verir;
## görünüş üçüncü şahıs zırhlı karakter, animasyonlar rakip oyuncuyla aynı kurala göre seçilir.

var brain: BotBrain
var model: Node3D
var _anim: AnimationPlayer
var _cur := ""
var _driver := AnimDriver.new()
var _glint: Sprite3D
var _model_rest := Basis()
var _label: Label3D


func _init() -> void:
	is_bot = true


func _ready() -> void:
	super._ready()
	add_to_group("bot")
	weapons.target_mask = Player.LAYER       # bot oyuncuyu vurur
	model = GladiatorModel.instantiate(GladiatorModel.CHARACTER)
	if model:
		model.rotation.y = PI                  # model +Z'ye bakar; gövdenin önü -Z
		add_child(model)
		_model_rest = model.basis
		var rim := ShaderMaterial.new()
		rim.shader = load("res://assets/shaders/rival_rim.gdshader")
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).layers = 2
			(mi as MeshInstance3D).material_overlay = rim          # karanlıkta seçilen kırmızı kenar
		_anim = GladiatorModel.player_of(model)
		if _driver.setup(model, _anim):
			weapons.fired.connect(_driver.fire)
			weapons.reload_started.connect(_driver.reload)
			hurt.connect(func(d: DamageInfo) -> void: _driver.hit(d.part))
	hurt.connect(func(d: DamageInfo) -> void:
		if brain:
			brain.on_hurt(d))
	# ağır silahla nişan tutarken göz hizasında parlama (tek atış uyarısı)
	_glint = Sprite3D.new()
	_glint.texture = _glint_tex()
	_glint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_glint.no_depth_test = false
	_glint.modulate = Color(1.0, 0.25, 0.15, 0.0)
	_glint.pixel_size = 0.012
	_glint.position = Vector3(0.0, 1.62, -0.35)
	_glint.layers = 2
	add_child(_glint)
	_label = Label3D.new()
	_label.position = Vector3(0, 2.15, 0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 36
	_label.outline_size = 10
	_label.modulate = Color(1.0, 0.55, 0.45)
	_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label.text = "Rival"
	add_child(_label)
	brain = BotBrain.new()
	brain.bot = self
	add_child(brain)


func _process(dt: float) -> void:
	super._process(dt)
	if _anim:
		var local := global_transform.basis.inverse() * Vector3(velocity.x, 0, velocity.z)
		var flags := NetSession.flags_of(self)
		_driver.update(_anim, local, velocity.y, flags, frozen and health.hp <= 0.0, dt)
	if model:
		# salınırken gövde bara doğru yatar (eller barda, ayaklar sarkacın ucunda)
		var rest_q := _model_rest.get_rotation_quaternion()
		var want_q := rest_q
		if state.hanging:
			var up := (state.hang_point - global_position).normalized()
			var tilt := Quaternion(Vector3.UP, up)
			want_q = global_basis.get_rotation_quaternion().inverse() * tilt * global_basis.get_rotation_quaternion() * rest_q
		var q := model.basis.get_rotation_quaternion().slerp(want_q, minf(1.0, dt * 18.0))
		model.basis = Basis(q) * Basis.from_scale(_model_rest.get_scale())
	if _glint and brain:
		var w := clampf(brain.aim_hold / BotBrain.TELEGRAPH, 0.0, 1.0) if BotBrain.needs_telegraph(weapons.current) and not frozen else 0.0
		_glint.modulate.a = w
		_glint.scale = Vector3.ONE * (0.6 + 0.8 * w)
	if _label:
		_label.text = "Rival  %d" % int(ceil(health.hp)) if not frozen else ""


## Parlama dokusu: yumuşak kenarlı yıldız (kodla).
static func _glint_tex() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p := Vector2(x - 31.5, y - 31.5) / 32.0
			var core := clampf(1.0 - p.length() * 2.2, 0.0, 1.0)
			var rays := clampf(1.0 - absf(p.x) * 14.0, 0.0, 1.0) * clampf(1.0 - absf(p.y), 0.0, 1.0) + clampf(1.0 - absf(p.y) * 14.0, 0.0, 1.0) * clampf(1.0 - absf(p.x), 0.0, 1.0)
			var a := clampf(core + rays * 0.8, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


## Yeniden doğ: can dolu, durum temiz, beyin sıfırlanır.
func revive(at: Vector3, yaw: float) -> void:
	feed(null)
	global_position = at
	velocity = Vector3.ZERO
	state = MoveState.new()
	health.hp = health.max_hp
	frozen = false
	look(yaw, 0.0)
	weapons.grenades = Weapons.GRENADES
	for g: WeaponState in weapons.guns.values():
		g.ammo = int(g.def["mag"])
		g.reload_left = 0.0
	reset_physics_interpolation()
	if brain:
		brain.reset()
