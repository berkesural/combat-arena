class_name FX
extends RefCounted
## Kısa ömürlü efektler: mermi izi, kıvılcım, delik izi. Malzemeler ve mesh'ler paylaşılır
## (her atışta yenisi yaratılmaz: performans).

static var _cache := {}


static func _shared(key: String, make: Callable) -> Resource:
	if not _cache.has(key):
		_cache[key] = make.call()
	return _cache[key]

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
	var seg_len := from.distance_to(to)
	mi.mesh = _shared("tracer_box", func() -> Resource:          # tek birim kutu, boyu ölçekle
		var box := BoxMesh.new()
		box.size = Vector3(0.025, 0.025, 1.0)
		return box)
	mi.material_override = _shared("tracer", func() -> Material: return _emissive(Color(1.0, 0.85, 0.5, 0.9), 4.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = (from + to) / 2.0
	if seg_len > 0.01:
		mi.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	mi.scale = Vector3(1.0, 1.0, maxf(seg_len, 0.001))
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(0.05, 0.05, maxf(seg_len, 0.001)), 0.08)
	tw.tween_callback(mi.queue_free)


static var _impact_ms := 0
const HOLES_MAX := 48
static var _holes: Array = []


## Mermi duvara değdi: kısa sekme sesi (pompalı saçmaları üst üste binmesin: 45 ms'de bir).
static func _impact_sound(parent: Node, point: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if now - _impact_ms < 45 or not parent.is_inside_tree():
		return
	_impact_ms = now
	if not ResourceLoader.exists("res://assets/audio/impact.wav"):
		return
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/impact.wav")
	a.volume_db = -9.0
	a.unit_size = 5.0
	a.max_distance = 70.0
	a.pitch_scale = randf_range(0.9, 1.12)
	parent.add_child(a)
	a.global_position = point
	a.play()
	a.finished.connect(a.queue_free)


static func impact(parent: Node, point: Vector3, normal: Vector3, flesh := false) -> void:
	if not flesh:
		_impact_sound(parent, point)
	var p := CPUParticles3D.new()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	p.mesh = _shared("spark_quad", func() -> Resource:
		var q := QuadMesh.new()
		q.size = Vector2(0.04, 0.04)
		return q)
	p.amount = 22 if flesh else 14
	p.initial_velocity_max = 10.0 if flesh else 8.0
	p.material_override = _shared("flesh" if flesh else "spark", func() -> Material:
		var m := _emissive(Color(0.55, 0.04, 0.02) if flesh else Color(1.0, 0.75, 0.35), 0.4 if flesh else 3.0)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		return m)
	parent.add_child(p)
	p.global_position = point + normal * 0.02
	p.get_tree().create_timer(0.8).timeout.connect(p.queue_free)
	if flesh:
		blood(parent, point, -normal)
		return
	_impact_puff(parent, point, normal)
	# delik izi: yüzeye yapışık koyu leke, 10 sn kalır
	var hole := MeshInstance3D.new()
	hole.mesh = _shared("hole_quad", func() -> Resource:
		var hq := QuadMesh.new()
		hq.size = Vector2(0.09, 0.09)
		return hq)
	hole.material_override = _shared("hole", func() -> Material:
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color(0.05, 0.04, 0.03, 0.85)
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hm.render_priority = 1
		return hm)
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(hole)
	hole.global_position = point + normal * 0.02     # yüzeyle çakışıp titremesin
	var up := Vector3.UP if absf(normal.y) < 0.95 else Vector3.FORWARD
	hole.look_at(point + normal, up)
	hole.rotate_object_local(Vector3.UP, PI)
	hole.get_tree().create_timer(10.0).timeout.connect(hole.queue_free)
	# pompalı/SMG yağmurunda sahne delik izine boğulmasın: en eskiler silinir
	_holes.assign(_holes.filter(func(x: Variant) -> bool: return is_instance_valid(x)))
	_holes.append(hole)
	while _holes.size() > HOLES_MAX:
		var old: Variant = _holes.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()


## Mermi isabeti: anlık parlama yıldızı + yüzeyden kalkıp solan küçük toz bulutu.
static func _impact_puff(parent: Node, point: Vector3, normal: Vector3) -> void:
	var f := MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2.ONE
	f.mesh = fq
	f.material_override = fx_mat("flash", 3, true)
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.scale = Vector3.ONE * randf_range(0.3, 0.45)
	parent.add_child(f)
	f.global_position = point + normal * 0.06
	f.create_tween().tween_property(f, "transparency", 1.0, 0.07)
	f.get_tree().create_timer(0.1).timeout.connect(f.queue_free)
	var p := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2.ONE
	p.mesh = pq
	p.material_override = fx_mat("puff", 6, false)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.scale = Vector3.ONE * 0.15
	p.transparency = 0.45
	p.rotation.z = randf() * TAU
	parent.add_child(p)
	p.global_position = point + normal * 0.1
	var tw := p.create_tween().set_parallel(true)
	tw.tween_property(p, "global_position", point + normal * 0.45 + Vector3.UP * 0.15, 0.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "scale", Vector3.ONE * 0.6, 0.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "transparency", 1.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	p.get_tree().create_timer(0.7).timeout.connect(p.queue_free)


## Patlama: büyüyüp sönen ateş topları (Kenney Smoke Particles), dağılıp solan kara duman, parlama, kıvılcımlar.
static func explosion(parent: Node, pos: Vector3) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos
	for i in 3:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE
		q.mesh = qm
		q.material_override = fx_mat("boom", 6, true)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.scale = Vector3.ONE * 0.3
		q.rotation.z = randf() * TAU
		root.add_child(q)
		q.position = Vector3(randf_range(-0.3, 0.3), randf_range(0.0, 0.5), randf_range(-0.3, 0.3)) * float(i)
		var big := [5.6, 4.2, 3.4][i] as float
		var tw := q.create_tween()
		tw.tween_property(q, "scale", Vector3.ONE * big, 0.1 + i * 0.04).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.06)
		tw.tween_property(q, "transparency", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for i in 9:
		var p := MeshInstance3D.new()
		var pm := QuadMesh.new()
		pm.size = Vector2.ONE
		p.mesh = pm
		p.material_override = fx_mat("smoke", 6, false)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var dir := Vector3(randf_range(-1, 1), randf_range(0.2, 1.0), randf_range(-1, 1)).normalized()
		p.position = dir * 0.4
		p.scale = Vector3.ONE * 0.4
		p.rotation.z = randf() * TAU
		root.add_child(p)
		var s := randf_range(1.6, 2.8)
		var tw := p.create_tween().set_parallel(true)
		tw.tween_property(p, "position", dir * randf_range(1.8, 3.2) + Vector3.UP * 1.2, 1.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).set_delay(0.06)
		tw.tween_property(p, "scale", Vector3.ONE * s, 0.5).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).set_delay(0.06)
		tw.chain().tween_property(p, "transparency", 1.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.light_energy = 9.0
	light.omni_range = 11.0
	light.position = Vector3.UP * 0.5
	root.add_child(light)
	light.create_tween().tween_property(light, "light_energy", 0.0, 0.35)
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 40
	sparks.lifetime = 0.7
	sparks.direction = Vector3.UP
	sparks.spread = 90.0
	sparks.initial_velocity_min = 6.0
	sparks.initial_velocity_max = 15.0
	sparks.gravity = Vector3(0, -18, 0)
	var sm := BoxMesh.new()
	sm.size = Vector3(0.04, 0.04, 0.04)
	sm.material = _shared("spark_y", func() -> Material: return _emissive(Color(1.0, 0.75, 0.3), 5.0))
	sparks.mesh = sm
	root.add_child(sparks)
	sparks.emitting = true
	root.get_tree().create_timer(2.2).timeout.connect(root.queue_free)


const BLOOD_MAX := 48
static var _decals: Array = []


## Ete isabet: koyu kan fışkırması (yerçekimiyle düşen damlalar + ince sis), arkadaki duvara ve
## altındaki zemine kan lekesi (çıkartma). Leke sayısı sınırlı, en eskisi silinir; 25 sn'de solar.
static func blood(parent: Node, point: Vector3, dir: Vector3, amount := 1.0) -> void:
	if not parent.is_inside_tree():
		return
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.DOWN
	var spray := CPUParticles3D.new()
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.one_shot = true
	spray.explosiveness = 0.9
	spray.amount = int(26 * amount)
	spray.lifetime = 0.7
	spray.direction = d
	spray.spread = 28.0
	spray.initial_velocity_min = 4.0
	spray.initial_velocity_max = 11.0
	spray.gravity = Vector3(0, -22, 0)
	spray.scale_amount_min = 0.6
	spray.scale_amount_max = 1.6
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	spray.mesh = q
	spray.material_override = _shared("blood_drop", func() -> Material:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.32, 0.02, 0.02)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		return m)
	parent.add_child(spray)
	spray.global_position = point
	spray.emitting = true
	spray.get_tree().create_timer(1.2).timeout.connect(spray.queue_free)
	var space := (parent as Node3D).get_world_3d().direct_space_state if parent is Node3D else null
	if space == null:
		return
	# arkadaki yüzey (3.5 m) ve altındaki zemin
	var targets: Array[Dictionary] = []
	var behind := space.intersect_ray(PhysicsRayQueryParameters3D.create(point + d * 0.3, point + d * 3.5, 1))
	if not behind.is_empty():
		targets.append(behind)
	var below := space.intersect_ray(PhysicsRayQueryParameters3D.create(point + d * 0.6, point + d * 0.6 + Vector3.DOWN * 4.0, 1))
	if not below.is_empty():
		targets.append(below)
	for h: Dictionary in targets:
		_blood_decal(parent, h["position"], h["normal"], randf_range(0.9, 1.6) * amount)


static func _blood_decal(parent: Node, pos: Vector3, normal: Vector3, size: float) -> void:
	var dc := Decal.new()
	var k := randi() % 3
	dc.texture_albedo = load("res://assets/textures/fx_blood_%d.png" % k)
	dc.size = Vector3(size, 0.6, size)
	dc.upper_fade = 0.2
	dc.lower_fade = 0.2
	dc.cull_mask = 1
	parent.add_child(dc)
	dc.global_position = pos
	# decal -Y yönünde yansıtır: Y ekseni yüzey normaline
	var up := normal.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	dc.global_basis = Basis(side, up, side.cross(up)).rotated(up, randf() * TAU)
	dc.scale = Vector3.ONE * 0.3
	dc.create_tween().tween_property(dc, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var tw := dc.create_tween()
	tw.tween_interval(20.0)
	tw.tween_property(dc, "modulate:a", 0.0, 5.0)
	tw.tween_callback(dc.queue_free)
	_decals.assign(_decals.filter(func(x: Variant) -> bool: return is_instance_valid(x)))   # sönüp silinenler / harita değişimi
	_decals.append(dc)
	while _decals.size() > BLOOD_MAX:
		var old: Variant = _decals.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()


## Tekme boost'u: duvardan halka şeklinde açılan beton tozu (hızlı büyüyüp sönen bulutlar).
static func dust(parent: Node, point: Vector3, normal: Vector3) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = point + normal * 0.1
	var t1 := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	var t2 := normal.cross(t1)
	for i in 7:
		var p := MeshInstance3D.new()
		var pm := QuadMesh.new()
		pm.size = Vector2.ONE
		p.mesh = pm
		p.material_override = fx_mat("puff", 6, false)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.transparency = 0.35
		var a := TAU * i / 7.0 + randf() * 0.4
		var dir := (t1 * cos(a) + t2 * sin(a)) * 0.8 + normal * 0.5
		p.scale = Vector3.ONE * 0.2
		p.rotation.z = randf() * TAU
		root.add_child(p)
		var tw := p.create_tween().set_parallel(true)
		tw.tween_property(p, "position", dir * randf_range(0.9, 1.4), 0.45).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "scale", Vector3.ONE * randf_range(0.7, 1.0), 0.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.chain().tween_property(p, "transparency", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	root.get_tree().create_timer(1.0).timeout.connect(root.queue_free)


## Kenney efekt sprite'ı (assets/textures/fx/<ad>_<n>.png ya da <ad>.png): çeşitlerden rastgele biri.
## glow: ışık saçan (gölgesiz, toplamalı); değilse gölgelenen yarı saydam duman. Malzemeler paylaşılır;
## örnek başına solma GeometryInstance3D.transparency ile yapılır.
static func fx_mat(name: String, variants := 0, glow := false) -> Material:
	var path := "res://assets/textures/fx/%s.png" % name
	if variants > 0:
		path = "res://assets/textures/fx/%s_%d.png" % [name, randi_range(1, variants)]
	return _shared(path + str(glow), func() -> Material:
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(path)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if glow:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		else:
			m.albedo_color = Color(0.85, 0.82, 0.78)
		return m)
