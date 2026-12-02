class_name Player
extends CharacterBody3D
## Birinci şahıs oyuncu. Her fizik adımında girdi bir PlayerInput kaydına çevrilir,
## Movement.step yeni hızı hesaplar, move_and_slide çarpışmayı çözer.
## Kamera: hıza göre görüş açısı, yana eğilme, adım sallanması, iniş çöküşü, ateş tepmesi.

signal landed(speed: float)
signal dashed
signal slid
signal step

const EYE := 1.6
const EYE_SLIDE := 0.75
const FOV_BOOST := 10.0
const LAYER := 2

var state := MoveState.new()
var head: Node3D
var cam: Camera3D
var weapons: Weapons
var viewmodel: Viewmodel
var health := Health.new().setup(100.0)
var _trauma := 0.0
var _fov_punch := 0.0
var _fov_base := 100.0
var _shake_t := 0.0
var _step_dist := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _prev: PlayerInput
var _scripted: PlayerInput
var _tick := 0
var _was_floor := true
var _fall_speed := 0.0
var _dip := 0.0
var _roll := 0.0
var _kick := 0.0
var _capsule: CapsuleShape3D
var _shape: CollisionShape3D


static func clamp_pitch(p: float) -> float:
	return clampf(p, -deg_to_rad(89.0), deg_to_rad(89.0))


## Nişan yönü: girdi açılarından (kameranın sarsıntı/tepmesinden bağımsız; KT2'de sunucu da aynısını hesaplar).
static func aim_dir(yaw: float, pitch: float) -> Vector3:
	return Basis.from_euler(Vector3(clamp_pitch(pitch), yaw, 0.0)) * Vector3.FORWARD


func aim_origin() -> Vector3:
	return global_position + Vector3(0, head.position.y, 0)


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 1
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(46.0)
	floor_constant_speed = true
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.4
	_capsule.height = 1.8
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = 0.9
	add_child(_shape)
	head = Node3D.new()
	head.position.y = EYE
	add_child(head)
	cam = Camera3D.new()
	cam.fov = Settings.fov
	cam.near = 0.03
	cam.far = 500.0
	cam.top_level = true                      # her karede ara değerlenmiş konumdan yerleştirilir
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	head.add_child(cam)
	# hafif dolgu ışığı: karanlıkta kollar ve yakın zemin seçilsin (gölgesiz, kısa menzil)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.0, 0.25, 0.1)
	fill.light_color = Color(1.0, 0.78, 0.6)
	fill.light_energy = 0.9
	fill.omni_range = 5.0
	fill.omni_attenuation = 1.6
	fill.light_volumetric_fog_energy = 0.0
	fill.light_specular = 0.3
	cam.add_child(fill)
	cam.current = true
	viewmodel = Viewmodel.new()
	cam.add_child(viewmodel)
	weapons = Weapons.new()
	weapons.player = self
	weapons.viewmodel = viewmodel
	add_child(weapons)
	_yaw = rotation.y
	add_child(health)
	Input.use_accumulated_input = false     # fare hareketi kare kare birikip gecikmesin


## Duman testi ve ileride ağ: girdiyi dışarıdan ver (null = klavye/fare).
func feed(inp: PlayerInput) -> void:
	_scripted = inp


func look(yaw: float, pitch: float) -> void:
	_yaw = yaw
	_pitch = clamp_pitch(pitch)


## Sarsıntı (0-1): kare alınarak açıya çevrilir, saniyede 1.8 söner.
static func shake_angle(trauma: float) -> float:
	return clampf(trauma, 0.0, 1.0) * clampf(trauma, 0.0, 1.0) * 0.045


static func decay_trauma(trauma: float, dt: float) -> float:
	return maxf(0.0, trauma - 1.8 * dt)


func shake(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)


func fov_punch(deg: float) -> void:
	_fov_punch += deg


## Fare: arayüzün hiçbir parçası (nişangâh vb.) olayları yutamasın diye _input'ta okunur.
func _input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var rel: Vector2 = event.screen_relative
		_yaw -= rel.x * Settings.mouse_scale()
		_pitch = clamp_pitch(_pitch - rel.y * Settings.mouse_scale())
		viewmodel.look_delta(rel)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _sample() -> PlayerInput:
	if _scripted:
		var s := PlayerInput.make(_scripted.move, _scripted.buttons, _scripted.yaw, _scripted.pitch)
		_yaw = s.yaw
		_pitch = clamp_pitch(s.pitch)
		return s
	var b := 0
	for pair: Array in [["jump", PlayerInput.JUMP], ["dash", PlayerInput.DASH], ["crouch", PlayerInput.CROUCH],
			["fire", PlayerInput.FIRE], ["punch", PlayerInput.PUNCH], ["reload", PlayerInput.RELOAD]]:
		if Input.is_action_pressed(pair[0]):
			b |= pair[1]
	var mv := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	return PlayerInput.make(mv, b, _yaw, _pitch)


func _physics_process(dt: float) -> void:
	var inp := _sample()
	inp.tick = _tick
	_tick += 1
	var on_floor := is_on_floor()
	var wall := get_wall_normal() if is_on_wall() and not on_floor else Vector3.ZERO
	var before := state
	state = Movement.step(state, inp, _prev, on_floor, wall, dt)
	if state.dash_left > before.dash_left + 0.05:
		dashed.emit()
	if state.sliding and not before.sliding:
		slid.emit()
	velocity = state.velocity
	_fall_speed = minf(_fall_speed, velocity.y)
	move_and_slide()
	state.velocity = velocity          # duvara çarpınca kaybolan hız durumda da kaybolsun
	rotation.y = _yaw
	_capsule.height = 1.0 if state.sliding else 1.8
	_shape.position.y = _capsule.height / 2.0
	weapons.process_input(inp, _prev, dt)
	if is_on_floor() and not _was_floor:
		landed.emit(-_fall_speed)
		_dip = clampf(-_fall_speed * 0.006, 0.0, 0.25)
		_fall_speed = 0.0
	_was_floor = is_on_floor()
	_prev = inp
	_feel(dt, inp)


func kick(amount: float) -> void:
	_kick += amount


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func _feel(dt: float, inp: PlayerInput) -> void:
	var hs := horizontal_speed()
	if is_on_floor() and not state.sliding and hs > 2.0:
		_step_dist += hs * dt
		if _step_dist > 2.6:
			_step_dist = 0.0
			step.emit()
	var target_fov := Settings.fov + clampf((hs - Movement.RUN) / 14.0, 0.0, 1.0) * FOV_BOOST
	_fov_punch = lerpf(_fov_punch, 0.0, minf(1.0, dt * 9.0))
	_fov_base = lerpf(_fov_base, target_fov, minf(1.0, dt * 6.0))
	cam.fov = _fov_base + _fov_punch
	var target_roll := -inp.move.x * deg_to_rad(2.0)
	if is_on_wall() and not is_on_floor():
		target_roll += get_wall_normal().dot(global_basis.x) * deg_to_rad(6.0)
	_roll = lerpf(_roll, target_roll, minf(1.0, dt * 8.0))
	_dip = lerpf(_dip, 0.0, minf(1.0, dt * 10.0))
	_kick = lerpf(_kick, 0.0, minf(1.0, dt * 14.0))
	var eye := EYE_SLIDE if state.sliding else EYE
	head.position.y = lerpf(head.position.y, eye, minf(1.0, dt * 14.0)) - _dip * dt * 10.0
	viewmodel.update(dt, hs, is_on_floor())


## Kamera her görüntü karesinde: fizik ara değerlenmiş konum + farenin en son açısı.
## (Fizik 60 Hz; 144 Hz ekranda bakış ve hızlı hareket takılmasın.)
func _process(dt: float) -> void:
	_trauma = decay_trauma(_trauma, dt)
	_shake_t += dt * 40.0
	var a := shake_angle(_trauma)
	var jitter := Vector3(sin(_shake_t * 1.1) * a, sin(_shake_t * 0.9 + 1.7) * a, sin(_shake_t * 1.3 + 3.1) * a * 0.6)
	var origin := get_global_transform_interpolated().origin + Vector3(0, head.position.y, 0)
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(clamp_pitch(_pitch + _kick) + jitter.x, _yaw + jitter.y, _roll + jitter.z)), origin)
