class_name Dummy
extends StaticBody3D
## Hedef: gladyatör (Quaternius karakteri, aktarılmış animasyonlar): 400 can, 3 sn vurulmazsa yenilenir. Kafa ve gövde ayrı çarpışma şekilleri
## ("part" meta). Uçan hasar sayıları ve son 3 saniyenin DPS göstergesi.

const LAYER := 4
const HP := 400.0
const REGEN := 3.0

signal died

var health: Health
var dead := false
var _visual: Node3D
var _mat: StandardMaterial3D
var _label: Label3D
var _anim: AnimationPlayer
var _flash: StandardMaterial3D
var _idle := ""

var _tilt_tw: Tween
var _flash_tw: Tween
var _hits: Array = []          # [zaman, hasar]
var _time := 0.0


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 0
	add_to_group("aim_target")
	health = Health.new().setup(HP, REGEN)
	add_child(health)
	_add_shape("body", _capsule(0.3, 1.45), Vector3(0, 0.15 + 1.45 / 2.0, 0))
	_add_shape("head", _sphere(0.17), Vector3(0, 0.15 + 1.71, 0))
	_visual = Node3D.new()
	add_child(_visual)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.62, 0.42, 0.24)
	_mat.metallic = 0.7
	_mat.roughness = 0.45
	if not _use_model():
		_mesh(CapsuleMesh.new(), Vector3(0, 0.9, 0), Vector3(0.84, 1.5, 0.84))
		_mesh(SphereMesh.new(), Vector3(0, 1.66, 0), Vector3.ONE * 0.4)
	var post := StandardMaterial3D.new()
	post.albedo_color = Color(0.3, 0.22, 0.15)
	var base := MeshInstance3D.new()
	base.mesh = CylinderMesh.new()
	base.scale = Vector3(1.0, 0.15, 1.0)
	base.position = Vector3(0, 0.07, 0)
	base.material_override = post
	add_child(base)
	_label = Label3D.new()
	_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label.position = Vector3(0, 2.45, 0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 48
	_label.outline_size = 10
	_label.pixel_size = 0.004
	_label.no_depth_test = true
	add_child(_label)


## Gladyatör: kaidenin üstünde bekler, vurulunca kafa/gövde tepkisi verir. Parlama üst katman malzemesiyle.
func _use_model() -> bool:
	var m := GladiatorModel.instantiate(GladiatorModel.CHARACTER)
	if m == null:
		return false
	m.position.y = 0.15
	_visual.add_child(m)
	_flash = StandardMaterial3D.new()
	_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash.albedo_color = Color.BLACK
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _flash
		(mi as MeshInstance3D).layers = 2      # animasyonlu: ateş çanağı gölgelerine girmez (her kare küp gölge yenilemesin)
	_anim = GladiatorModel.player_of(m)
	_idle = GladiatorModel.clip(_anim, "Idle_Loop") if _anim else ""
	if _idle != "":
		_anim.play(_idle)
	return true


func _add_shape(part: String, shape: Shape3D, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	cs.set_meta("part", part)
	add_child(cs)


func _capsule(r: float, h: float) -> CapsuleShape3D:
	var c := CapsuleShape3D.new()
	c.radius = r
	c.height = h
	return c


func _sphere(r: float) -> SphereShape3D:
	var s := SphereShape3D.new()
	s.radius = r
	return s


func _mesh(m: PrimitiveMesh, pos: Vector3, scl: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.scale = scl if m is SphereMesh else Vector3.ONE
	if m is CapsuleMesh:
		(m as CapsuleMesh).radius = 0.42
		(m as CapsuleMesh).height = 1.5
	mi.material_override = _mat
	_visual.add_child(mi)


## Işın sonucundaki şekil sırasından vurulan bölge ("head"/"body").
func part_for_shape(shape_idx: int) -> String:
	var owner_id := shape_find_owner(shape_idx)
	var node := shape_owner_get_owner(owner_id) as Node
	return node.get_meta("part", "body") if node else "body"


## Yumruk ve nişan için hedef noktası (gövde ortası).
func aim_point() -> Vector3:
	return global_position + Vector3(0, 1.2, 0)


func take_hit(d: DamageInfo) -> void:
	if dead:
		return
	var dealt := health.take(d)
	if health.hp <= 0.0:
		_hits.append([_time, dealt])
		_float_number(d, dealt)
		_die(d)
		return
	var react := "Hit_Head" if d.part == "head" else "Hit_Chest"
	var heavy := d.kind == "melee" and d.amount >= 50.0          # kürek: kafa geriye savrulur
	if heavy and _anim and _anim.has_animation("MX_Hit_Uppercut"):
		react = "MX_Hit_Uppercut"
	if _anim and _anim.has_animation(react):
		_anim.play(react, 0.05, 1.6 if heavy else 1.0)
		if _idle != "":
			_anim.queue(_idle)
	_hits.append([_time, dealt])
	_float_number(d, dealt)
	# isabet parlaması ve sarsılma
	if _flash_tw and _flash_tw.is_valid():
		_flash_tw.kill()
	var tw := create_tween()
	_flash_tw = tw
	if _flash:
		tw.tween_property(_flash, "albedo_color", Color.BLACK, 0.12).from(Color(0.9, 0.75, 0.55))
	else:
		_mat.emission_enabled = true
		_mat.emission = Color(1, 0.9, 0.7)
		tw.tween_property(_mat, "emission_energy_multiplier", 0.0, 0.12).from(1.4)
	# tabanından devrilir gibi sallanır: yumruk sert, mermi hafif
	var local := global_basis.inverse() * (d.dir * Vector3(1, 0, 1)).normalized()
	var ang := deg_to_rad(22.0 if d.kind == "melee" else (6.0 if d.part == "head" else 3.5))
	var tilt := Vector3(-local.z * ang, 0.0, local.x * ang)
	if _tilt_tw and _tilt_tw.is_valid():
		_tilt_tw.kill()                    # üst üste isabetlerde eski sallanma yenisiyle kavga etmesin
	var tw2 := create_tween()
	_tilt_tw = tw2
	tw2.tween_property(_visual, "rotation", tilt, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw2.tween_property(_visual, "rotation", Vector3.ZERO, 0.7 if d.kind == "melee" else 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Ölüm: devrilir, bir süre yerde kalır, sonra canı dolup kalkar (antrenman hedefi).
func _die(d: DamageInfo) -> void:
	dead = true
	died.emit()
	if _tilt_tw and _tilt_tw.is_valid():
		_tilt_tw.kill()
	var death := ""
	if _anim:
		for n: String in ["Death01", "M2M_Death", "Death"]:
			if _anim.has_animation(n):
				death = n
				break
	if death != "":
		_anim.clear_queue()
		_anim.play(death, 0.05)
	else:
		var local := global_basis.inverse() * (d.dir * Vector3(1, 0, 1)).normalized()
		var tw := create_tween()
		tw.tween_property(_visual, "rotation", Vector3(-local.z, 0.0, local.x) * 1.45, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var tm := Timer.new()              # mankenin kendi sayacı: manken silinirse sayaç da gider
	tm.one_shot = true
	tm.wait_time = 1.8
	add_child(tm)
	tm.timeout.connect(func() -> void:
		tm.queue_free()
		_revive())
	tm.start()


func _revive() -> void:
	dead = false
	health.hp = health.max_hp
	_hits.clear()
	if _anim and _idle != "":
		_anim.play(_idle, 0.3)
	create_tween().tween_property(_visual, "rotation", Vector3.ZERO, 0.35).set_trans(Tween.TRANS_QUAD)


func _float_number(d: DamageInfo, dealt: float) -> void:
	var l := Label3D.new()
	l.text = str(int(round(dealt)))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 64 if d.part == "head" else 44
	l.outline_size = 12
	l.pixel_size = 0.004
	l.modulate = Color(1.0, 0.85, 0.2) if d.part == "head" else Color(1, 1, 1)
	add_child(l)
	l.global_position = (d.point if d.point != Vector3.ZERO else aim_point()) + Vector3(randf_range(-0.2, 0.2), 0.2, 0)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 0.9, 0.8).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


func dps() -> float:
	var total := 0.0
	for h: Array in _hits:
		total += h[1]
	return total / 3.0


func _process(dt: float) -> void:
	_time += dt
	while not _hits.is_empty() and _hits[0][0] < _time - 3.0:
		_hits.pop_front()
	var txt := "%d / %d\nDPS %d" % [int(health.hp), int(health.max_hp), int(dps())]
	if txt != _label.text:                 # Label3D her atamada metni yeniden şekillendirir
		_label.text = txt
