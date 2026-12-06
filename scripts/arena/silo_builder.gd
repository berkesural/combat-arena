class_name SiloBuilder
extends Node3D
## "Silo Yard": brütalist beton avlu (Nullhusk havası). Kalıp tahtası izli beton, bulutlu gri gök, soluk renkler.
## Katmanlar: zemin (0 m) -> çevre galerisi, kule başlıkları ve köprüler (7 m) -> silo çevresi çıkıntısı (9 m)
## -> silo tepesi (19.5 m). Yukarı rampalar, kanca, kenara tırmanma ve asılma barlarıyla çıkılır.
## Arayüz ArenaBuilder ile aynı: spawn, dummy_spot, bounds, bars, env.

const HALF := 40.0              # avlunun iç yarı genişliği
const WALL_H := 16.0
const DECK_Y := 7.0             # galeri, kule başlıkları ve köprülerin yüksekliği
const DECK_W := 3.5             # çevre galerisinin genişliği
const SILO_R := 6.0
const SILO_H := 18.0
const SILO_CAP_R := 9.0
const LEDGE_Y := 9.0            # silonun çevresindeki çıkıntı
const TOWERS := [Vector2(24, 24), Vector2(-24, 24), Vector2(24, -24), Vector2(-24, -24)]
const TOWER_R := 3.0
const TOWER_CAP_R := 4.5
const BAR_Y := 3.6
const PILLAR_PAIRS := [[Vector2(12, 6), Vector2(12, -6)], [Vector2(-12, 6), Vector2(-12, -6)]]
const MANTLE_BLOCK := [Vector3(6, 0, 24), Vector3(4, 1.8, 2)]     # duman testi bu bloğa tırmanır
## Siperler: [merkez (x, z), boyut (x, y, z), y ekseninde dönüş]
const COVER := [
	[Vector2(-14, 14), Vector3(3, 1.2, 3), 0.0], [Vector2(16, -12), Vector3(3, 2.2, 3), 0.3],
	[Vector2(-18, -16), Vector3(6, 1.5, 1.2), 0.5], [Vector2(20, 8), Vector3(1.2, 1.5, 6), 0.0],
	[Vector2(-6, -22), Vector3(3, 2.0, 3), 0.0], [Vector2(26, -8), Vector3(3, 1.2, 3), 0.7],
	[Vector2(-26, 8), Vector3(3, 2.2, 3), 0.2], [Vector2(10, -30), Vector3(6, 1.5, 1.2), 0.0],
	[Vector2(-10, 30), Vector3(3, 1.8, 3), 0.0], [Vector2(30, 20), Vector3(1.2, 2.4, 5), 0.0],
	[Vector2(-30, -22), Vector3(5, 1.2, 1.2), 0.0], [Vector2(0, -14), Vector3(5, 1.0, 1.2), 0.0],
]

var spawn := Vector3(0, 0.1, 28)
var dummy_spot := Vector3(0, 0, 16)
var bounds := AABB(Vector3(-46, -5, -46), Vector3(92, 80, 92))
var bars: Array = []
var env: Environment
var ramp_starts: Array[Dictionary] = []
var _body: StaticBody3D
var _mats := {}


static func spawn_points() -> Array[Vector3]:
	return [Vector3(0, 0.1, 28), Vector3(0, 0.1, -28), Vector3(29, 0.1, 0), Vector3(-29, 0.1, 0)]


func build() -> void:
	_mats["wall"] = _concrete(0.25, Color(1, 1, 1))
	_mats["floor"] = _concrete(0.25, Color(0.85, 0.84, 0.81), "concrete_floor")
	_mats["dark"] = _flat(Color(0.03, 0.03, 0.035), 1.0)
	_mats["metal"] = _flat(Color(0.2, 0.17, 0.14), 0.55, 0.8)
	_mats["rust"] = _flat(Color(0.36, 0.16, 0.08), 0.8, 0.4)
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_yard()
	_deck()
	_silo()
	_towers()
	_pillars()
	_cover()
	_lights()
	_environment()


# --- Yapı ------------------------------------------------------------------------------------------
func _yard() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(2 * HALF + 4, 1, 2 * HALF + 4), "floor")
	for s: float in [1.0, -1.0]:
		_box(Vector3(0, WALL_H / 2.0, s * (HALF + 1)), Vector3(2 * HALF + 4, WALL_H, 2), "wall")
		_box(Vector3(s * (HALF + 1), WALL_H / 2.0, 0), Vector3(2, WALL_H, 2 * HALF + 4), "wall")
		# duvar ayakları (pilastr): yüzeye ritim verir
		for k in range(-4, 5):
			var p := k * 8.0
			_box(Vector3(p, WALL_H / 2.0, s * (HALF - 0.25)), Vector3(1.2, WALL_H, 0.5), "wall")
			_box(Vector3(s * (HALF - 0.25), WALL_H / 2.0, p), Vector3(0.5, WALL_H, 1.2), "wall")
		# duvar üstünde paslı boru hattı
		_pipe(Vector3(-HALF, 11.5, s * (HALF - 0.7)), Vector3(HALF, 11.5, s * (HALF - 0.7)), 0.35)
		_pipe(Vector3(s * (HALF - 0.7), 12.3, -HALF), Vector3(s * (HALF - 0.7), 12.3, HALF), 0.25)


## Çevre galerisi (7 m), onu taşıyan ince sütunlar, iki rampa ve kulelere köprüler.
func _deck() -> void:
	var c := HALF - DECK_W / 2.0
	for s: float in [1.0, -1.0]:
		_box(Vector3(0, DECK_Y - 0.3, s * c), Vector3(2 * HALF, 0.6, DECK_W), "wall")
		_box(Vector3(s * c, DECK_Y - 0.3, 0), Vector3(DECK_W, 0.6, 2 * HALF), "wall")
		for k in range(-7, 8):
			var p := k * 5.0
			_box(Vector3(p, (DECK_Y - 0.6) / 2.0, s * (HALF - DECK_W)), Vector3(0.5, DECK_Y - 0.6, 0.5), "wall")
			_box(Vector3(s * (HALF - DECK_W), (DECK_Y - 0.6) / 2.0, p), Vector3(0.5, DECK_Y - 0.6, 0.5), "wall")
		# rampa: x boyunca yükselir (kuzeyde +x'e, güneyde -x'e), sonunda galeriye bağlanan sahanlık
		var dir := s
		var z := s * (HALF - DECK_W - 2.5)
		var run := 14.0
		var x0 := -dir * 8.0
		var x1 := x0 + dir * run
		var ang := atan2(DECK_Y, run)
		var mid := Vector3((x0 + x1) / 2.0, DECK_Y / 2.0, z)
		var t := 0.5
		var up := Vector3(-sin(ang) * dir, cos(ang), 0.0)
		_box(mid - up * t / 2.0, Vector3(run / cos(ang), t, 4.0), "wall", 0.0, ang * dir)
		_box(Vector3(x1 + dir * 2.0, DECK_Y - 0.3, s * (HALF - DECK_W / 2.0 - 1.75)), Vector3(4.0, 0.6, 4.0 + DECK_W), "wall")
		ramp_starts.append({"pos": Vector3(x0 - dir * 1.0, 0.1, z), "dir": Vector3(dir, 0, 0), "top": DECK_Y})
	# kule başlıkları arasında uzun köprüler (z = ±24) ve kulelerden galeriye kısa köprüler
	for t2: Vector2 in TOWERS:
		if t2.x > 0.0:
			_box(Vector3(0, DECK_Y - 0.3, t2.y), Vector3(2 * t2.x, 0.6, 2.4), "wall")
		var to_wall := HALF - DECK_W - (absf(t2.x) + TOWER_CAP_R) + 0.6
		_box(Vector3(signf(t2.x) * (absf(t2.x) + TOWER_CAP_R + to_wall / 2.0 - 0.3), DECK_Y - 0.3, t2.y), Vector3(to_wall, 0.6, 2.4), "wall")
		# köprü altında asılma barı yok; kanca için köprü kirişleri
		_box(Vector3(signf(t2.x) * (absf(t2.x) + TOWER_CAP_R + to_wall / 2.0 - 0.3), DECK_Y - 1.0, t2.y), Vector3(to_wall, 0.8, 0.4), "wall")


## Ortadaki büyük silo: mantar başlık, taç, 9 m'de çevre çıkıntısı, karanlık kapı ve dar pencereler.
func _silo() -> void:
	_cyl(Vector3(0, SILO_H / 2.0, 0), SILO_R, SILO_H, "wall", 40)
	_cyl(Vector3(0, LEDGE_Y - 0.25, 0), SILO_R + 1.2, 0.5, "wall", 40)
	_cyl(Vector3(0, SILO_H + 0.75, 0), SILO_CAP_R, 1.5, "wall", 40)
	_cyl(Vector3(0, SILO_H + 1.5 + 1.25, 0), 3.5, 2.5, "wall", 24)
	_cyl(Vector3(0, SILO_H + 4.0 + 0.6, 0), 1.2, 1.2, "metal", 12)
	# başlığın altında kalıp kirişleri (konsollar)
	for k in 12:
		var a := TAU * k / 12.0
		var p := Vector3(cos(a), 0, sin(a)) * (SILO_R + 1.4)
		_box(p + Vector3.UP * (SILO_H - 0.6), Vector3(0.5, 1.2, 2.8), "wall", -a + PI / 2.0, 0.0, false)
	# kapı ve pencere yarıkları (sadece görüntü)
	_deco_box(Vector3(0, 1.7, SILO_R - 0.05), Vector3(2.4, 3.4, 0.2), "dark", 0.0)
	for k in 8:
		var a2 := TAU * (k + 0.5) / 8.0
		var p2 := Vector3(sin(a2), 0, cos(a2)) * (SILO_R - 0.04)
		_deco_box(p2 + Vector3.UP * (12.5 + (k % 2) * 2.0), Vector3(0.5, 2.4, 0.12), "dark", a2)


## Dört kule: başlıkları galeri yüksekliğinde (7 m); köprülerle bağlı.
func _towers() -> void:
	for t: Vector2 in TOWERS:
		var c := Vector3(t.x, 0, t.y)
		_cyl(c + Vector3.UP * (DECK_Y - 0.5) / 2.0, TOWER_R, DECK_Y - 0.5, "wall", 24)
		_cyl(c + Vector3.UP * (DECK_Y - 0.25), TOWER_CAP_R, 0.5, "wall", 32)
		_deco_box(c + Vector3(0, 1.6, TOWER_R - 0.04) * Vector3(1, 1, signf(-t.y)), Vector3(1.6, 3.0, 0.15), "dark", 0.0)
		# kule başlığında paslı korkuluk direkleri
		for k in 6:
			var a := TAU * k / 6.0
			_cyl(c + Vector3(cos(a) * (TOWER_CAP_R - 0.2), DECK_Y + 0.5, sin(a) * (TOWER_CAP_R - 0.2)), 0.06, 1.0, "rust", 6, false)


## Asılma barlı sütun çiftleri (kolezyumdaki gibi): bar 3.6 m'de.
func _pillars() -> void:
	for pair: Array in PILLAR_PAIRS:
		var a := Vector3(pair[0].x, 0, pair[0].y)
		var b := Vector3(pair[1].x, 0, pair[1].y)
		for p: Vector3 in [a, b]:
			_box(p + Vector3.UP * 2.6, Vector3(1.2, 5.2, 1.2), "wall")
		var ya := a + Vector3.UP * BAR_Y
		var yb := b + Vector3.UP * BAR_Y
		var dir := (yb - ya).normalized()
		bars.append([ya + dir * 0.6, yb - dir * 0.6])
		_pipe(ya, yb, 0.07, "metal", false)


func _cover() -> void:
	var mb: Array = MANTLE_BLOCK
	_box(mb[0] + Vector3.UP * mb[1].y / 2.0, mb[1], "wall")
	for c: Array in COVER:
		var size: Vector3 = c[1]
		_box(Vector3(c[0].x, size.y / 2.0, c[0].y), size, "wall", c[2])


## Galerinin altında sodyum lambaları (gri betonda sıcak ışık adaları).
func _lights() -> void:
	for s: float in [1.0, -1.0]:
		for k in range(-2, 3):
			for p: Vector3 in [Vector3(k * 16.0, DECK_Y - 1.0, s * (HALF - 1.0)), Vector3(s * (HALF - 1.0), DECK_Y - 1.0, k * 16.0 + 8.0)]:
				var l := OmniLight3D.new()
				l.position = p
				l.light_color = Color(1.0, 0.62, 0.3)
				l.light_energy = 2.2
				l.omni_range = 10.0
				l.omni_attenuation = 1.4
				l.light_volumetric_fog_energy = 0.6
				add_child(l)
				_deco_box(p + Vector3.UP * 0.35, Vector3(0.5, 0.12, 0.5), "metal", 0.0)


# --- Ortam ---------------------------------------------------------------------------------------
## Bulutlu gri öğleden sonra: yumuşak gölgeler, soluk renkler, hafif pus.
func _environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(-30), 0)
	sun.light_color = Color(0.95, 0.96, 1.0)
	sun.light_energy = 1.3
	sun.light_angular_distance = 3.0
	sun.light_volumetric_fog_energy = 0.8
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 2.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 90.0
	sun.add_to_group("sun_light")
	add_child(sun)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://assets/shaders/sky.gdshader")
	sky_mat.set_shader_parameter("top_color", Color(0.3, 0.33, 0.38))
	sky_mat.set_shader_parameter("mid_color", Color(0.55, 0.57, 0.6))
	sky_mat.set_shader_parameter("horizon_color", Color(0.74, 0.74, 0.72))
	sky_mat.set_shader_parameter("hill_color", Color(0.22, 0.23, 0.25))
	sky_mat.set_shader_parameter("ground_color", Color(0.16, 0.16, 0.16))
	sky_mat.set_shader_parameter("cloud_tint", Color(0.88, 0.88, 0.9))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.tonemap_white = 8.0
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.4
	env.ssao_power = 1.8
	env.ssr_max_steps = 24
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 3
	env.sdfgi_min_cell_size = 0.4
	env.sdfgi_energy = 1.0
	env.sdfgi_read_sky_light = true
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.6, 0.62, 0.65)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.5
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color(0.9, 0.9, 0.92)
	env.volumetric_fog_length = 80.0
	env.volumetric_fog_ambient_inject = 0.25
	env.volumetric_fog_sky_affect = 0.4
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.18
	env.adjustment_saturation = 0.7
	Settings.apply_environment(env)
	var we := WorldEnvironment.new()
	we.environment = env
	we.add_to_group("world_env")
	add_child(we)
	var dust := CPUParticles3D.new()
	dust.amount = 70
	dust.lifetime = 12.0
	dust.preprocess = 12.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(HALF, 7, HALF)
	dust.position = Vector3(0, 7, 0)
	dust.direction = Vector3(1, 0.05, 0.4)
	dust.spread = 30.0
	dust.gravity = Vector3.ZERO
	dust.initial_velocity_min = 0.3
	dust.initial_velocity_max = 0.8
	var dq := QuadMesh.new()
	dq.size = Vector2(0.03, 0.03)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.9, 0.9, 0.88, 0.3)
	dq.material = dm
	dust.mesh = dq
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)


# --- Yardımcılar ---------------------------------------------------------------------------------
func _concrete(scale: float, tint: Color, tex := "concrete") -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load("res://assets/textures/%s.png" % tex)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/%s_n.png" % tex)
	m.normal_scale = 1.2
	m.roughness_texture = load("res://assets/textures/%s_r.png" % tex)
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 8.0
	m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _flat(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


## Kutu: görüntü + çarpışma. rot: y ekseni, tilt: z ekseni (rampalar).
func _box(center: Vector3, size: Vector3, mat: String, rot := 0.0, tilt := 0.0, collide := true) -> void:
	var xf := Transform3D(Basis(Vector3.UP, rot) * Basis(Vector3.BACK, tilt), center)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mats[mat]
	mi.transform = xf
	add_child(mi)
	if collide:
		var bs := BoxShape3D.new()
		bs.size = size
		_shape(bs, xf)


func _deco_box(center: Vector3, size: Vector3, mat: String, rot: float) -> void:
	_box(center, size, mat, rot, 0.0, false)


func _cyl(center: Vector3, r: float, h: float, mat: String, segs := 24, collide := true) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = _mats[mat]
	mi.position = center
	add_child(mi)
	if collide:
		var cs := CylinderShape3D.new()
		cs.radius = r
		cs.height = h
		_shape(cs, Transform3D(Basis(), center))


## a'dan b'ye boru (görüntü + istenirse çarpışma).
func _pipe(a: Vector3, b: Vector3, r: float, mat := "rust", collide := true) -> void:
	var d := b - a
	var y := d.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var xf := Transform3D(Basis(x, y, z), (a + b) / 2.0)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = d.length()
	cm.radial_segments = 10
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = _mats[mat]
	mi.transform = xf
	add_child(mi)
	if collide:
		var cs := CylinderShape3D.new()
		cs.radius = r
		cs.height = d.length()
		_shape(cs, xf)


func _shape(shape: Shape3D, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	_body.add_child(cs)
