class_name FX
extends RefCounted
## Kısa ömürlü efektler: mermi izi, kıvılcım, delik izi.

static func _emissive(c: Color, energy := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## İnce parlak çizgi; 0.07 sn'de söner.
static func tracer(parent: Node, from: Vector3, to: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	var len := from.distance_to(to)
	box.size = Vector3(0.025, 0.025, len)
	mi.mesh = box
	var mat := _emissive(Color(1.0, 0.85, 0.5, 0.9), 4.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = (from + to) / 2.0
	if len > 0.01:
		mi.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.07)
	tw.tween_callback(mi.queue_free)


static func impact(parent: Node, point: Vector3, normal: Vector3, flesh := false) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 14
	p.lifetime = 0.35
	p.explosiveness = 1.0
	p.direction = normal
	p.spread = 35.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 8.0
	p.gravity = Vector3(0, -14, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.04, 0.04)
	p.mesh = q
	var col := Color(0.7, 0.05, 0.03) if flesh else Color(1.0, 0.75, 0.35)
	var mat := _emissive(col, 0.5 if flesh else 3.0)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	p.material_override = mat
	parent.add_child(p)
	p.global_position = point + normal * 0.02
	p.get_tree().create_timer(0.8).timeout.connect(p.queue_free)
	if flesh:
		return
	# delik izi: yüzeye yapışık koyu leke, 10 sn kalır
	var hole := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(0.09, 0.09)
	hole.mesh = hq
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.05, 0.04, 0.03, 0.85)
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hole.material_override = hm
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(hole)
	hole.global_position = point + normal * 0.005
	var up := Vector3.UP if absf(normal.y) < 0.95 else Vector3.FORWARD
	hole.look_at(point + normal, up)
	hole.rotate_object_local(Vector3.UP, PI)
	hole.get_tree().create_timer(10.0).timeout.connect(hole.queue_free)
