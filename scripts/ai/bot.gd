class_name Bot
extends Player
## Yapay zekâ rakip: oyuncuyla aynı gövde (Player), aynı hareket ve silahlar. Girdiyi BotBrain verir;
## görünüş üçüncü şahıs zırhlı karakter, animasyonlar rakip oyuncuyla aynı kurala göre seçilir.

var brain: BotBrain
var model: Node3D
var _anim: AnimationPlayer
var _cur := ""
var _driver := AnimDriver.new()
var _model_rest := Basis()
var _label: Label3D


func _init() -> void:
	is_bot = true


func _ready() -> void:
	super._ready()
	add_to_group("bot")
	weapons.target_mask = Player.LAYER       # bot oyuncuyu vurur
	model = GladiatorModel.instantiate(GladiatorModel.WARRIOR)
	if model:
		model.rotation.y = PI                  # model +Z'ye bakar; gövdenin önü -Z
		add_child(model)
		_model_rest = model.basis
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).layers = 2
		_anim = GladiatorModel.player_of(model)
		if _driver.setup(model, _anim):
			weapons.fired.connect(_driver.fire)
			weapons.reload_started.connect(_driver.reload)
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
		_driver.update(_anim, local, velocity.y, flags, frozen, dt)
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
	if _label:
		_label.text = "Rival  %d" % int(ceil(health.hp)) if not frozen else ""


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
