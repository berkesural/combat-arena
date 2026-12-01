class_name ArenaBuilder
extends Node3D
## Kolezyum'u kodla kurar: kum zemin (kapaklı), podyum duvarı, 3 kat tribün, kemerli sütun halkası,
## üstte yürüme yolu, katları bağlayan rampalar, zemin altında tünel halkası, siper sütunları,
## meşaleler, gün batımı ışığı ve atmosfer. Retro: 128 px pikselli dokular; modern ışık.

const D := preload("res://scripts/arena/arena_dims.gd")

var spawn := Vector3(0, 0.1, 10)
var dummy_spot := Vector3(0, 0, -2)
var bounds := AABB()
var ramp_starts: Array[Dictionary] = []     # {"pos": Vector3, "dir": Vector3, "top": float}
var pit_centers: Array[Vector3] = []
var _mats := {}


func build() -> void:
	_mats["sand"] = _mat("sand", 0.3)
	_mats["stone"] = _mat("stone", 0.25)
	_mats["brick"] = _mat("brick", 0.4)
	_mats["wood"] = _mat("wood", 0.5)
	var ext := D.arch_off() + 3.0
	bounds = AABB(Vector3(-(D.A + ext), -D.TUNNEL_DEPTH - 2.0, -(D.B + ext)), Vector3(2 * (D.A + ext), 60.0, 2 * (D.B + ext)))
	_floor_and_pits()
	_tunnel()
	_tiers()
	_arches()
	_ramps()
	_cover()
	_torches()
	_environment()


func _mat(tex: String, scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/%s.png" % tex)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/%s_n.png" % tex)
	m.normal_scale = 0.8
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.92
	return m


## Görsel kutu + statik çarpışma. rot: Y ekseni dönüşü; tilt: yerel X ekseni (rampalar).
func _block(center: Vector3, size: Vector3, mat: String, rot := 0.0, tilt := 0.0, shadows := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var basis := Basis(Vector3.UP, rot) * Basis(Vector3.RIGHT, tilt)
	body.transform = Transform3D(basis, center)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mats[mat]
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)
	add_child(body)
	return body


## Halka parçası: θ1..θ2 arası, iç/dış uzaklık (elipse göre), y0..y1 yüksekliği.
func _ring_seg(t1: float, t2: float, off_in: float, off_out: float, y0: float, y1: float, mat: String) -> void:
	var mid := (off_in + off_out) / 2.0
	var p1 := D.ring(t1, mid)
	var p2 := D.ring(t2, mid)
	var len := p1.distance_to(p2) * 1.06 + 0.2
	var dir := (p2 - p1).normalized()
	var rot := atan2(dir.x, dir.z)
	_block((p1 + p2) / 2.0 + Vector3(0, (y0 + y1) / 2.0, 0), Vector3(off_out - off_in, y1 - y0, len), mat, rot)


func _ring(off_in: float, off_out: float, y0: float, y1: float, mat: String, segs := D.SEGMENTS) -> void:
	for k in segs:
		_ring_seg(TAU * k / segs, TAU * (k + 1) / segs, off_in, off_out, y0, y1, mat)


## Kum zemin: 3 m'lik ızgarada satır satır parçalar; kapak hücreleri boş bırakılır.
func _floor_and_pits() -> void:
	var pit_cells := {}
	for i in D.PITS:
		var p := D.ring(TAU * (i + 0.5) / D.PITS, D.TUNNEL_OFF + D.TUNNEL_W / 2.0)
		var cell := Vector2i(floori(p.x / D.CELL), floori(p.z / D.CELL))
		pit_cells[cell] = true
		pit_centers.append(Vector3((cell.x + 0.5) * D.CELL, 0, (cell.y + 0.5) * D.CELL))
	var rows := int(ceil((D.B + 2.0) / D.CELL))
	for r in range(-rows, rows):
		var z0 := r * D.CELL
		var zc := z0 + D.CELL / 2.0
		var half := (D.A + 2.0) * sqrt(maxf(0.0, 1.0 - pow(minf(absf(zc), D.B) / (D.B + 2.0), 2.0)))
		if half < 0.5:
			continue
		var c0 := floori(-half / D.CELL)
		var c1 := ceili(half / D.CELL)
		var start := c0
		for c in range(c0, c1 + 1):
			var is_pit: bool = pit_cells.has(Vector2i(c, r))
			if is_pit or c == c1:
				var end := c if is_pit else c1
				if end > start:
					var x0 := start * D.CELL
					var x1 := end * D.CELL
					_block(Vector3((x0 + x1) / 2.0, -0.25, zc), Vector3(x1 - x0, 0.5, D.CELL), "sand", 0.0, 0.0, false)
				start = c + 1
	# kapak ağızları: ahşap çerçeve
	for pc in pit_centers:
		for s: Array in [[Vector3(0, 0, -1.6), Vector3(3.4, 0.15, 0.2)], [Vector3(0, 0, 1.6), Vector3(3.4, 0.15, 0.2)],
				[Vector3(-1.6, 0, 0), Vector3(0.2, 0.15, 3.4)], [Vector3(1.6, 0, 0), Vector3(0.2, 0.15, 3.4)]]:
			_block(pc + s[0] + Vector3(0, D.FRAME_TOP - 0.075, 0), s[1], "wood", 0.0, 0.0, false)
		# kapaktan çıkış: tünel tabanından zemine üç basamak
		for k in 3:
			var top := -D.TUNNEL_DEPTH + D.PIT_STEP * (k + 1)
			var h := top + D.TUNNEL_DEPTH
			_block(pc + Vector3(-1.0 + k * 1.0, top - h / 2.0, 0), Vector3(1.0, h, 2.8), "stone", 0.0, 0.0, false)


## Zemin altındaki tünel halkası (Kolezyum'un yeraltı geçitleri). Kapaklardan inilir.
func _tunnel() -> void:
	var y0 := -D.TUNNEL_DEPTH
	var o_in := D.TUNNEL_OFF
	var o_out := D.TUNNEL_OFF + D.TUNNEL_W
	_ring(o_in - 0.4, o_out + 0.4, y0 - 0.5, y0, "stone")          # tünel tabanı
	_ring(o_in - 0.4, o_in, y0, 0.0, "brick")                       # iç duvar
	_ring(o_out, o_out + 0.4, y0, 0.0, "brick")                     # dış duvar
	# tünelin üstü: kapaklar dışında kum zeminin altı; iç ve dış duvar arasını kapatan tavan yok,
	# zemin parçaları tavan işi görür


func _tiers() -> void:
	for i in D.TIERS:
		_ring(D.tier_off(i) - (D.WALL_T if i == 0 else 0.0), D.tier_off(i) + D.TIER_DEPTH, -0.5, D.tier_top(i), "stone" if i == 0 else "brick")


## En üst tribünün dış kenarında kemerli sütunlar; üstlerinde yürüme yolu; arkada dış duvar.
func _arches() -> void:
	var base := D.tier_top(D.TIERS - 1)
	var off := D.arch_off()
	for k in D.PILLARS:
		var t := TAU * k / D.PILLARS
		var p := D.ring(t, off)
		var tangent := (D.ring(t + 0.01, off) - p).normalized()
		_block(p + Vector3(0, base + D.ARCH_H / 2.0, 0), Vector3(1.2, D.ARCH_H, 1.2), "stone", atan2(tangent.x, tangent.z))
	_ring(off - D.WALKWAY_W / 2.0, off + D.WALKWAY_W / 2.0, D.walkway_y(), D.walkway_y() + 0.6, "stone", D.PILLARS)
	_ring(off + D.WALKWAY_W / 2.0, off + D.WALKWAY_W / 2.0 + 1.0, -0.5, D.OUTER_H, "brick")


## Rampalar: zeminden ilk tribüne 4 tane, katlar arası 2'şer, en üst kattan yürüme yoluna 2.
func _ramps() -> void:
	for i in 4:
		_ramp(TAU * (i + 0.125) / 4.0, -1.8, 0.0, D.tier_top(0))
	for tier in range(0, D.TIERS - 1):
		for i in 2:
			_ramp(TAU * (i * 0.5 + 0.3 + tier * 0.1), D.tier_off(tier + 1) - 1.6, D.tier_top(tier), D.tier_top(tier + 1))
	for i in 2:
		_ramp(TAU * (i * 0.5 + 0.05), D.arch_off() - 2.6, D.tier_top(D.TIERS - 1), D.walkway_y() + 0.6)


## θ0 açısından başlayıp halka boyunca yükselen rampa (off: halkaya göre konumu).
func _ramp(theta0: float, off: float, y0: float, y1: float) -> void:
	var rise := y1 - y0
	var slope := deg_to_rad(D.RAMP_SLOPE_DEG)
	var run := rise / tan(slope)
	var p0 := D.ring(theta0, off)
	var dt := run / ((D.A + D.B) / 2.0 + off)
	var p1 := D.ring(theta0 + dt, off)
	var dir := (p1 - p0).normalized()
	var length := sqrt(run * run + rise * rise)
	var center := (p0 + p1) / 2.0 + Vector3(0, (y0 + y1) / 2.0 - 0.15, 0)
	_block(center, Vector3(3.0, 0.3, length), "wood", atan2(dir.x, dir.z) + PI, slope)
	ramp_starts.append({"pos": p0 + Vector3(0, y0 + 0.1, 0) - dir * 1.0, "dir": dir, "top": y1})


func _cover() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var placed := 0
	var tries := 0
	while placed < D.COVER and tries < 200:
		tries += 1
		var p := Vector3(r.randf_range(-D.A + 6, D.A - 6), 0, r.randf_range(-D.B + 6, D.B - 6))
		if p.distance_to(spawn) < 6 or p.distance_to(dummy_spot) < 6:
			continue
		var bad := false
		for pc in pit_centers:
			if p.distance_to(pc) < 4:
				bad = true
		if bad or pow(p.x / (D.A - 4), 2) + pow(p.z / (D.B - 4), 2) > 1.0:
			continue
		var body := StaticBody3D.new()
		body.position = p + Vector3(0, 2.5, 0)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.9
		cyl.height = 5.0
		cs.shape = cyl
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.8
		cm.bottom_radius = 0.95
		cm.height = 5.0
		cm.radial_segments = 10
		mi.mesh = cm
		mi.material_override = _mats["stone"]
		body.add_child(mi)
		add_child(body)
		placed += 1


func _torches() -> void:
	for i in D.TORCHES:
		var t := TAU * i / D.TORCHES
		var p := D.ring(t, 0.4) + Vector3(0, D.PODIUM_H + 0.9, 0)
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(1.0, 0.6, 0.28)
		l.light_energy = 2.2
		l.omni_range = 11.0
		l.shadow_enabled = i % 6 == 0
		add_child(l)
		var flame := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.4
		flame.mesh = sm
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(1.0, 0.7, 0.3)
		fm.emission_enabled = true
		fm.emission = Color(1.0, 0.55, 0.2)
		fm.emission_energy_multiplier = 4.0
		flame.material_override = fm
		flame.position = p - Vector3(0, 0.3, 0)
		add_child(flame)
		_block(p - Vector3(0, 0.75, 0), Vector3(0.15, 0.6, 0.15), "wood", 0.0, 0.0, false)
	for i in 4:
		var l := OmniLight3D.new()
		l.position = D.ring(TAU * i / 4.0, D.TUNNEL_OFF + D.TUNNEL_W / 2.0) + Vector3(0, -1.5, 0)
		l.light_color = Color(1.0, 0.5, 0.25)
		l.light_energy = 1.6
		l.omni_range = 9.0
		add_child(l)


## Gün batımı: alçak, sıcak güneş + gökyüzü ışığı, sis, parlama, SSAO.
func _environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-28), deg_to_rad(-35), 0)
	sun.light_color = Color(1.0, 0.78, 0.55)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.36, 0.52)
	sky_mat.sky_horizon_color = Color(0.95, 0.62, 0.38)
	sky_mat.ground_horizon_color = Color(0.6, 0.42, 0.3)
	sky_mat.ground_bottom_color = Color(0.2, 0.15, 0.12)
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.08
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 1.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.85, 0.6, 0.42)
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.3
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
