class_name Viewmodel
extends Node3D
## Birinci şahıs görünüm (greybox): sağda tabanca, solda muşta takılı yumruk.
## Fareye göre gecikmeli salınım, yürürken sallanma, ateşte geri tepme, yumrukta ileri atılma.

var pistol: Node3D
var fist: Node3D
var muzzle: Node3D
var _flash: OmniLight3D
var _flash_quad: MeshInstance3D
var _sway := Vector2.ZERO
var _bob_t := 0.0
var _pistol_home := Vector3(0.24, -0.22, -0.48)
var _fist_home := Vector3(-0.27, -0.27, -0.55)


func _ready() -> void:
	var metal := _mat(Color(0.16, 0.16, 0.18), 0.4, 0.7)
	var wood := _mat(Color(0.32, 0.2, 0.12), 0.8, 0.0)
	var brass := _mat(Color(0.75, 0.55, 0.22), 0.35, 0.9)
	var skin := _mat(Color(0.45, 0.32, 0.25), 0.8, 0.0)
	pistol = Node3D.new()
	pistol.position = _pistol_home
	add_child(pistol)
	_box(pistol, Vector3(0.05, 0.06, 0.26), Vector3(0, 0, -0.05), metal)        # kızak
	_box(pistol, Vector3(0.045, 0.13, 0.06), Vector3(0, -0.08, 0.05), wood, -0.25)  # kabza
	_box(pistol, Vector3(0.02, 0.02, 0.06), Vector3(0, 0.04, -0.15), metal)     # arpacık
	muzzle = Node3D.new()
	muzzle.position = Vector3(0, 0.01, -0.19)
	pistol.add_child(muzzle)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.7, 0.35)
	_flash.omni_range = 4.0
	_flash.light_energy = 0.0
	muzzle.add_child(_flash)
	# namlu alevi: iki çapraz parlak dörtgen, bir an görünür
	_flash_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	_flash_quad.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.albedo_color = Color(1.0, 0.75, 0.35)
	_flash_quad.material_override = fm
	_flash_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_quad.visible = false
	muzzle.add_child(_flash_quad)
	fist = Node3D.new()
	fist.position = _fist_home
	add_child(fist)
	_box(fist, Vector3(0.1, 0.09, 0.12), Vector3.ZERO, skin)
	_box(fist, Vector3(0.11, 0.035, 0.03), Vector3(0, 0.02, -0.065), brass)     # muşta
	_box(fist, Vector3(0.07, 0.07, 0.1), Vector3(0, -0.01, 0.1), skin)           # bilek


func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_x := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.rotation.x = rot_x
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func look_delta(d: Vector2) -> void:
	_sway += d * 0.0006


func update(dt: float, speed: float, on_floor: bool) -> void:
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, dt * 10.0))
	if on_floor and speed > 1.0:
		_bob_t += dt * speed * 0.9
	var bob := Vector3(sin(_bob_t) * 0.012, absf(cos(_bob_t)) * 0.014, 0) if on_floor else Vector3.ZERO
	position = Vector3(-_sway.x, _sway.y, 0).limit_length(0.06) + bob


func recoil() -> void:
	_flash.light_energy = 3.0
	_flash_quad.visible = true
	_flash_quad.rotation.z = randf() * TAU
	_flash_quad.scale = Vector3.ONE * randf_range(0.8, 1.3)
	get_tree().create_timer(0.035, true, false, true).timeout.connect(func() -> void: _flash_quad.visible = false)
	var tw := create_tween()
	tw.tween_property(pistol, "position", _pistol_home + Vector3(0, 0.03, 0.07), 0.04)
	tw.parallel().tween_property(pistol, "rotation:x", 0.35, 0.04)
	tw.parallel().tween_property(_flash, "light_energy", 0.0, 0.06)
	tw.tween_property(pistol, "position", _pistol_home, 0.14).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(pistol, "rotation:x", 0.0, 0.14)


func reload_anim(t: float) -> void:
	var tw := create_tween()
	tw.tween_property(pistol, "rotation:z", 0.6, t * 0.3)
	tw.parallel().tween_property(pistol, "position:y", _pistol_home.y - 0.12, t * 0.3)
	tw.tween_interval(t * 0.4)
	tw.tween_property(pistol, "rotation:z", 0.0, t * 0.3)
	tw.parallel().tween_property(pistol, "position:y", _pistol_home.y, t * 0.3)


func punch_anim() -> void:
	var tw := create_tween()
	tw.tween_property(fist, "position", Vector3(-0.05, -0.12, -0.85), 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(fist, "position", _fist_home, 0.25).set_trans(Tween.TRANS_QUAD)
