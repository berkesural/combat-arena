class_name Grenade
extends RigidBody3D
## El bombası: atılır, seker, fitil bitince patlar. Sahibinin oyununda patlama gerçektir (hasar, itiş);
## diğer oyuncularda sadece görüntüdür (patlamayı ev sahibi duyurur).

signal exploded(pos: Vector3)
signal bounced

const FUSE := 1.6
const RADIUS := 5.5            # patlama yarıçapı
const DAMAGE := 95.0           # merkezde hasar (kenara doğru azalır)
const PUSH := 24.0             # merkezde itiş (el bombası zıplaması)
const THROW_SPEED := 21.0
const THROW_UP := 3.5

var visual_only := false
var owner_id := 0
var _t := 0.0
var _light: OmniLight3D
var _blink: MeshInstance3D
var _last_bounce := 0.0


## Patlamanın bir noktaya etkisi: 0 (menzil dışı) .. 1 (merkez). Kenara doğru yumuşak azalır.
static func falloff(dist: float) -> float:
	if dist >= RADIUS:
		return 0.0
	return pow(1.0 - dist / RADIUS, 0.7)


## Atış hızı: bakış yönüne + biraz yukarı + oyuncunun hızının bir kısmı (koşarken daha uzağa).
static func throw_velocity(aim: Vector3, carrier: Vector3) -> Vector3:
	return aim * THROW_SPEED + Vector3.UP * THROW_UP + carrier * 0.6


## Tekmeyle savuşturma (parry): bakış yönüne hızla geri gider, fitil en az 0.35 sn kalır.
const PARRY_SPEED := 32.0
var parried := false


func reflect_to(dir: Vector3, _by: Node = null) -> void:
	parried = true
	linear_velocity = dir.normalized() * PARRY_SPEED + Vector3.UP * 1.5
	angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	_t = minf(_t, FUSE - 0.35)


func _ready() -> void:
	if not visual_only:
		add_to_group("projectile")
	collision_layer = 0
	collision_mask = 1 | Dummy.LAYER           # rakibe/mankene doğrudan isabet: anında patlar
	continuous_cd = true
	mass = 0.4
	contact_monitor = true
	max_contacts_reported = 2
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.35
	pm.friction = 0.9
	physics_material_override = pm
	angular_damp = 1.5
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.08
	cs.shape = sh
	add_child(cs)
	_build_look()
	body_entered.connect(func(b: Node) -> void:
		if b.has_method("take_hit") and _t > 0.05:
			_t = FUSE + 1.0                    # doğrudan isabet: bir sonraki karede patlar
			return
		if _t - _last_bounce > 0.12 and linear_velocity.length() > 2.0:
			_last_bounce = _t
			bounced.emit())


## Görünüş: koyu yeşil gövde, metal başlık, kol ve yanıp sönen kırmızı ışık (geometri, model değil).
func _build_look() -> void:
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.065
	cm.height = 0.14
	cm.radial_segments = 12
	body.mesh = cm
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.2, 0.24, 0.15)
	green.roughness = 0.7
	body.material_override = green
	add_child(body)
	for y: float in [-0.035, 0.0, 0.035]:          # gövde bilezikleri
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.068
		rm.bottom_radius = 0.068
		rm.height = 0.012
		rm.radial_segments = 12
		ring.mesh = rm
		ring.position.y = y
		ring.material_override = _metal()
		add_child(ring)
	var cap := MeshInstance3D.new()
	var cp := CylinderMesh.new()
	cp.top_radius = 0.025
	cp.bottom_radius = 0.035
	cp.height = 0.04
	cp.radial_segments = 8
	cap.mesh = cp
	cap.position.y = 0.09
	cap.material_override = _metal()
	add_child(cap)
	var lever := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.018, 0.12, 0.008)
	lever.mesh = lb
	lever.position = Vector3(0.0, 0.05, 0.07)
	lever.rotation.x = -0.15
	lever.material_override = _metal()
	add_child(lever)
	_blink = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.014
	sp.height = 0.028
	_blink.mesh = sp
	_blink.position = Vector3(0, 0.115, 0)
	var rm2 := StandardMaterial3D.new()
	rm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm2.albedo_color = Color(1, 0.1, 0.05)
	_blink.material_override = rm2
	add_child(_blink)
	_light = OmniLight3D.new()
	_light.light_color = Color(1, 0.15, 0.05)
	_light.omni_range = 1.5
	_light.light_energy = 0.0
	_light.position = _blink.position
	add_child(_light)


func _metal() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.45, 0.42)
	m.metallic = 0.8
	m.roughness = 0.35
	return m


func _physics_process(dt: float) -> void:
	_t += dt
	# fitil bitmeye yaklaştıkça daha hızlı yanıp söner
	var rate := lerpf(4.0, 16.0, clampf(_t / FUSE, 0.0, 1.0))
	var on := fmod(_t * rate, 1.0) < 0.5
	_blink.visible = on
	_light.light_energy = 1.2 if on else 0.0
	if _t >= FUSE + (0.4 if visual_only else 0.0):
		if not visual_only:
			exploded.emit(global_position)
		queue_free()
