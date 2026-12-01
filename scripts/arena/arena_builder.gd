class_name ArenaBuilder
extends Node3D
## Kolezyum'u kodla kurar: kum zemin (kapaklı), podyum duvarı, 3 kat tribün, kemerli sütun halkası,
## üstte yürüme yolu, katları bağlayan rampalar, zemin altında tünel halkası, siper sütunları,
## meşaleler, sancaklar, gün batımı gökyüzü ve atmosfer.
##
## Performans ve titreme: bütün geometri malzeme başına TEK bir mesh'te birleşir (birkaç çizim çağrısı).
## Halkalar üst üste binen kutularla değil, kenarları birebir ortak dilimlerle (prizma) kurulur:
## aynı düzlemde çakışan yüz kalmaz, dokular titremez. Çarpışma tek bir statik gövdede.

const D := preload("res://scripts/arena/arena_dims.gd")

var spawn := Vector3(0, 0.1, 10)
var dummy_spot := Vector3(0, 0, -2)
var bounds := AABB()
var ramp_starts: Array[Dictionary] = []     # {"pos": Vector3, "dir": Vector3, "top": float}
var pit_centers: Array[Vector3] = []
var _mats := {}
var _st := {}                                # malzeme -> SurfaceTool (birleşik mesh)
var _body: StaticBody3D


func build() -> void:
	for m: Array in [["sand", 0.3], ["stone", 0.25], ["brick", 0.4], ["wood", 0.5]]:
		_mats[m[0]] = _mat(m[0], m[1])
	_mats["cloth"] = _cloth_mat()
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	var ext := D.arch_off() + 3.0
	bounds = AABB(Vector3(-(D.A + ext), -D.TUNNEL_DEPTH - 2.0, -(D.B + ext)), Vector3(2 * (D.A + ext), 60.0, 2 * (D.B + ext)))
	_floor_and_pits()
	_tunnel()
	_tiers()
	_arches()
	_ramps()
	_cover()
	_torches()
	_commit()
	_environment()


func _mat(tex: String, scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/%s.png" % tex)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/%s_n.png" % tex)
	m.normal_scale = 0.8
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE * scale
	# piksel görünüm + uzakta ve yatık açıda kıpırdama yok (anizotropik mip)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.92
	return m


func _cloth_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.48, 0.07, 0.05)
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _tool(mat: String) -> SurfaceTool:
	if not _st.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[mat] = st
	return _st[mat]


## Malzeme başına tek mesh; sadece zemin gölge düşürmez.
func _commit() -> void:
	for mat: String in _st:
		var st: SurfaceTool = _st[mat]
		st.generate_tangents()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _mats[mat]
		if mat == "sand":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_st.clear()


func _shape(shape: Shape3D, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	_body.add_child(cs)


## Kutu: birleşik mesh'e eklenir + çarpışma. rot: Y ekseni, tilt: yerel X (rampalar).
func _block(center: Vector3, size: Vector3, mat: String, rot := 0.0, tilt := 0.0, collide := true) -> void:
	var xf := Transform3D(Basis(Vector3.UP, rot) * Basis(Vector3.RIGHT, tilt), center)
	var bm := BoxMesh.new()
	bm.size = size
	_tool(mat).append_from(bm, 0, xf)
	if collide:
		var sh := BoxShape3D.new()
		sh.size = size
		_shape(sh, xf)


## Halka dilimlerinin köşeleri: dilim k ile k+1 aynı kenarı paylaşır (çakışma yok).
static func ring_corners(k: int, segs: int, off_in: float, off_out: float) -> Array[Vector3]:
	var t1 := TAU * k / segs
	var t2 := TAU * (k + 1) / segs
	return [D.ring(t1, off_in), D.ring(t1, off_out), D.ring(t2, off_out), D.ring(t2, off_in)]


## Halka: dilim dilim prizmalar (üst, iç, dış yüz; alt görünmez). Çarpışma: dışbükey dilimler.
func _ring(off_in: float, off_out: float, y0: float, y1: float, mat: String, segs := D.SEGMENTS, collide := true) -> void:
	var st := _tool(mat)
	for k in segs:
		var c := ring_corners(k, segs, off_in, off_out)
		var lo: Array[Vector3] = []
		var hi: Array[Vector3] = []
		for p in c:
			lo.append(p + Vector3(0, y0, 0))
			hi.append(p + Vector3(0, y1, 0))
		var radial := ((c[0] + c[3]) / 2.0).normalized()
		_quad(st, hi[0], hi[1], hi[2], hi[3], Vector3.UP)      # üst
		_quad(st, lo[0], hi[0], hi[3], lo[3], -radial)         # iç yüz (arenaya bakan)
		_quad(st, lo[2], hi[2], hi[1], lo[1], radial)          # dış yüz
		if collide:
			var sh := ConvexPolygonShape3D.new()
			sh.points = PackedVector3Array(lo + hi)
			_shape(sh, Transform3D.IDENTITY)


## Dörtgen (iki üçgen), "want" yönüne bakar. Godot ön yüzü saat yönünde sayar: sıra buna göre çevrilir.
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, want: Vector3) -> void:
	var cr := (b - a).cross(c - a)
	var pts := [a, b, c, a, c, d] if cr.dot(want) < 0.0 else [a, c, b, a, d, c]
	var n := want.normalized()
	for p in pts:
		st.set_normal(n)
		st.set_uv(Vector2(p.x, p.z))
		st.add_vertex(p)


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
		var zc := r * D.CELL + D.CELL / 2.0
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
					_block(Vector3((x0 + x1) / 2.0, -0.25, zc), Vector3(x1 - x0, 0.5, D.CELL), "sand")
				start = c + 1
	for pc in pit_centers:
		# kapak ağızları: zeminle aynı hizada ahşap çerçeve
		for s: Array in [[Vector3(0, 0, -1.6), Vector3(3.4, 0.15, 0.2)], [Vector3(0, 0, 1.6), Vector3(3.4, 0.15, 0.2)],
				[Vector3(-1.6, 0, 0), Vector3(0.2, 0.15, 3.0)], [Vector3(1.6, 0, 0), Vector3(0.2, 0.15, 3.0)]]:
			_block(pc + s[0] + Vector3(0, D.FRAME_TOP - 0.075, 0), s[1], "wood")
		# kapaktan çıkış: tünel tabanından zemine üç basamak
		for k in 3:
			var top := -D.TUNNEL_DEPTH + D.PIT_STEP * (k + 1)
			var h := top + D.TUNNEL_DEPTH
			_block(pc + Vector3(-1.0 + k * 1.0, top - h / 2.0, 0), Vector3(1.0, h, 2.8), "stone")


## Zemin altındaki tünel halkası. Duvarların üstü kum zeminin ALTINDA biter (aynı düzlemde çakışma yok).
func _tunnel() -> void:
	var y0 := -D.TUNNEL_DEPTH
	var o_in := D.TUNNEL_OFF
	var o_out := D.TUNNEL_OFF + D.TUNNEL_W
	_ring(o_in - 0.4, o_out + 0.4, y0 - 0.5, y0, "stone")
	_ring(o_in - 0.4, o_in, y0, -0.5, "brick")
	_ring(o_out, o_out + 0.4, y0, -0.5, "brick")


## Tribünler + her katın ön kenarında taş korniş (ince, öne taşan şerit).
func _tiers() -> void:
	for i in D.TIERS:
		var o0 := D.tier_off(i) - (D.WALL_T if i == 0 else 0.0)
		_ring(o0, D.tier_off(i) + D.TIER_DEPTH, -0.5, D.tier_top(i), "stone" if i == 0 else "brick")
		_ring(o0 - 0.25, o0 + 0.05, D.tier_top(i) - 0.35, D.tier_top(i) + 0.08, "stone", D.SEGMENTS, false)


## Kemerli sütunlar, üstlerinde yürüme yolu ve alçak korkuluk. Görünür dış duvar yok:
## ötesi gökyüzü; dışarı çıkılamasın diye görünmez yüksek bir çarpışma halkası var.
func _arches() -> void:
	var base := D.tier_top(D.TIERS - 1)
	var off := D.arch_off()
	for k in D.PILLARS:
		var t := TAU * k / D.PILLARS
		var p := D.ring(t, off)
		var tangent := (D.ring(t + 0.01, off) - p).normalized()
		_block(p + Vector3(0, base + D.ARCH_H / 2.0, 0), Vector3(1.2, D.ARCH_H, 1.2), "stone", atan2(tangent.x, tangent.z))
		# her ikinci kemerde sallanan kızıl sancak
		if k % 2 == 0:
			var t2 := TAU * (k + 1) / D.PILLARS
			var mid := (p + D.ring(t2, off)) / 2.0
			var tan2 := (D.ring(t2, off) - p).normalized()
			var bm := QuadMesh.new()
			bm.size = Vector2(2.2, 3.6)
			_tool("cloth").append_from(bm, 0, Transform3D(Basis(Vector3.UP, atan2(tan2.x, tan2.z) + PI / 2.0), mid + Vector3(0, base + D.ARCH_H - 2.0, 0)))
	_ring(off - D.WALKWAY_W / 2.0, off + D.WALKWAY_W / 2.0, D.walkway_y(), D.walkway_y() + 0.6, "stone", D.PILLARS)
	var edge := off + D.WALKWAY_W / 2.0
	_ring(edge - 0.4, edge, D.walkway_y() + 0.6, D.walkway_y() + 1.6, "stone", D.PILLARS)          # korkuluk
	_invisible_rim(edge)


func _invisible_rim(edge: float) -> void:
	for k in D.PILLARS:
		var c := ring_corners(k, D.PILLARS, edge, edge + 1.0)
		var pts := PackedVector3Array()
		for p in c:
			pts.append(p + Vector3(0, -0.5, 0))
			pts.append(p + Vector3(0, D.OUTER_H, 0))
		var sh := ConvexPolygonShape3D.new()
		sh.points = pts
		_shape(sh, Transform3D.IDENTITY)


## Rampalar: zeminden ilk tribüne 4 tane, katlar arası 2'şer, en üst kattan yürüme yoluna 2.
func _ramps() -> void:
	for i in 4:
		_ramp(TAU * (i + 0.125) / 4.0, -1.8, 0.0, D.tier_top(0))
	for tier in range(0, D.TIERS - 1):
		for i in 2:
			_ramp(TAU * (i * 0.5 + 0.3 + tier * 0.1), D.tier_off(tier + 1) - 1.6, D.tier_top(tier), D.tier_top(tier + 1))
	for i in 2:
		_ramp(TAU * (i * 0.5 + 0.05), D.arch_off() - 2.6, D.tier_top(D.TIERS - 1), D.walkway_y() + 0.6)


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
		var xf := Transform3D(Basis(), p + Vector3(0, 2.5, 0))
		var cm := CylinderMesh.new()
		cm.top_radius = 0.8
		cm.bottom_radius = 0.95
		cm.height = 5.0
		cm.radial_segments = 12
		cm.rings = 1
		_tool("stone").append_from(cm, 0, xf)
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.9
		cyl.height = 5.0
		_shape(cyl, xf)
		placed += 1


## Meşaleler: tek bir paylaşılan alev malzemesi; ışıklar gölgesiz (performans).
func _torches() -> void:
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.7, 0.3)
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.16
	flame_mesh.height = 0.42
	flame_mesh.radial_segments = 8
	flame_mesh.rings = 4
	flame_mesh.material = fm
	var embers := _ember_mesh()
	for i in D.TORCHES:
		var t := TAU * i / D.TORCHES
		var p := D.ring(t, 0.4) + Vector3(0, D.PODIUM_H + 0.9, 0)
		var l := TorchLight.new()
		l.position = p
		l.light_color = Color(1.0, 0.58, 0.26)
		l.light_energy = 2.4
		l.omni_range = 11.0
		l.shadow_enabled = false
		add_child(l)
		var flame := MeshInstance3D.new()
		flame.mesh = flame_mesh
		flame.position = p - Vector3(0, 0.3, 0)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(flame)
		var e := embers.duplicate() as CPUParticles3D
		e.position = p - Vector3(0, 0.2, 0)
		add_child(e)
		_block(p - Vector3(0, 0.75, 0), Vector3(0.15, 0.6, 0.15), "wood", 0.0, 0.0, false)
	embers.free()       # sadece kopyalamak için şablondu
	for i in 4:
		var l := OmniLight3D.new()
		l.position = D.ring(TAU * i / 4.0, D.TUNNEL_OFF + D.TUNNEL_W / 2.0) + Vector3(0, -1.5, 0)
		l.light_color = Color(1.0, 0.5, 0.25)
		l.light_energy = 1.6
		l.omni_range = 9.0
		add_child(l)


## Meşale kıvılcımları: birkaç küçük, yükselen, sönen parlak nokta.
func _ember_mesh() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 6
	p.lifetime = 1.4
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.gravity = Vector3(0, 0.4, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1.0, 0.6, 0.2)
	q.material = m
	p.mesh = q
	return p


## Gün batımı: alçak sıcak güneş, kodla çizilen gökyüzü (bulutlar, uzak tepeler), sis, parlama, SSAO.
func _environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-24), deg_to_rad(-35), 0)
	sun.light_color = Color(1.0, 0.76, 0.52)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://assets/shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.1
	env.glow_hdr_threshold = 0.9
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.4
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.6, 0.42)
	env.fog_density = 0.003
	env.fog_sky_affect = 0.15
	env.fog_sun_scatter = 0.25
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# havada süzülen kum tozu (kameraya bağlı değil; arenanın ortasında geniş bir alan)
	var dust := CPUParticles3D.new()
	dust.amount = 160
	dust.lifetime = 12.0
	dust.preprocess = 12.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(D.A, 6, D.B)
	dust.position = Vector3(0, 4, 0)
	dust.direction = Vector3(1, 0.1, 0.3)
	dust.spread = 30.0
	dust.gravity = Vector3.ZERO
	dust.initial_velocity_min = 0.3
	dust.initial_velocity_max = 0.9
	var dq := QuadMesh.new()
	dq.size = Vector2(0.03, 0.03)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(1.0, 0.85, 0.6, 0.35)
	dq.material = dm
	dust.mesh = dq
	add_child(dust)
