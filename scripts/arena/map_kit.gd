class_name MapKit
extends Node3D
## Harita yapı takımı: kutu/silindir/boru (görüntü + çarpışma), malzemeler, gökyüzü ve ortam.
## Haritalar bundan türer ve build() yazar. Arayüz: spawn, dummy_spot, bounds, bars, ramp_starts, env.

const BAR_Y := 3.6
const HALF := 58.0               # ortamdaki toz bulutunun yarı genişliği
const KIT := "res://assets/models/industrial/Models/IndustrialHorror_PS_like.fbx"
const KIT_TEX := "res://assets/models/industrial/Textures/"

var spawn := Vector3(0, 0.1, 0)
var dummy_spot := Vector3(0, 0, 10)
var bounds := AABB(Vector3(-64, -10, -64), Vector3(128, 100, 128))
var bars: Array = []
var env: Environment
var ramp_starts: Array[Dictionary] = []
var _body: StaticBody3D
var _mats := {}
var _kit := {}                 # endüstriyel paket: parça adı -> Mesh

func build() -> void:
	pass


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
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.5
	env.volumetric_fog_density = 0.0045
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


## PS1 dokusu (endüstriyel paket): düz yüzeylerde dünya-uzayı üç düzlem, en yakın komşu süzme, normal yok.
func _psx(tex: String, uv: Vector3, tint := Color(1, 1, 1)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	if tex != "":
		m.albedo_texture = load(KIT_TEX + tex + ".png")
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 8.0
	m.uv1_scale = uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return m


## PS1 dokusu (itch.io CC0 paketleri, assets/textures/retro): _psx gibi dünya-uzayı üç düzlem.
func _retro(tex: String, uv: Vector3, tint := Color(1, 1, 1)) -> StandardMaterial3D:
	var m := _psx("", uv, tint)
	m.albedo_texture = load("res://assets/textures/retro/%s.png" % tex)
	return m


## Endüstriyel paketin bir parçası (her parça kendi orijininde). İlk çağrıda paket bir kez yüklenir,
## dokuları en yakın komşu süzmeye çevrilir.
func _kit_mesh(part: String) -> Mesh:
	if not _kit.has("Barrel_1"):          # paket henüz yüklenmedi ("fence" gibi başka girdiler olabilir)
		var root: Node = (load(KIT) as PackedScene).instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mesh := (n as MeshInstance3D).mesh
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i) as BaseMaterial3D
				if mat:
					mat = mat.duplicate() as BaseMaterial3D
					mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
					mat.roughness = 1.0
					mat.metallic = 0.0
					mesh.surface_set_material(i, mat)
			_kit[String(n.name)] = mesh
		root.free()
	return _kit[part]


## Parçayı tabanının ortası `foot` olacak biçimde koyar. collide: döndürülmüş sınır kutusu çarpışır.
func _prop(part: String, foot: Vector3, rot := 0.0, size := Vector3.ONE, collide := false) -> MeshInstance3D:
	var mesh := _kit_mesh(part)
	var a := mesh.get_aabb()
	var pivot := a.position + Vector3(a.size.x / 2.0, 0.0, a.size.z / 2.0)
	var b := Basis(Vector3.UP, rot) * Basis.from_scale(size)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = Transform3D(b, foot - b * pivot)
	add_child(mi)
	if collide:
		var bs := BoxShape3D.new()
		bs.size = a.size * size
		_shape(bs, Transform3D(Basis(Vector3.UP, rot), foot + Vector3.UP * bs.size.y / 2.0))
	return mi


## Oyun kutusunu (size, yere oturan) bir paket parçasıyla giydirir: parça kutuya gerilir, uzun ekseni
## kutununkine çevrilir; çarpışma tam olarak eski kutudur (oynanış değişmez).
func _dress_box(part: String, foot: Vector3, size: Vector3, rot: float) -> void:
	var s := _kit_mesh(part).get_aabb().size
	var turn := (s.x > s.z) != (size.x > size.z) and absf(size.x - size.z) > 0.2
	var fit := Vector3(size.z / s.x, size.y / s.y, size.x / s.z) if turn else size / s
	_prop(part, foot, rot + (PI / 2.0 if turn else 0.0), fit)
	var bs := BoxShape3D.new()
	bs.size = size
	_shape(bs, Transform3D(Basis(Vector3.UP, rot), foot + Vector3.UP * size.y / 2.0))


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


# --- Performans: statik görüntüyü toplu çizme ----------------------------------------------------
const BATCH_CELL := 32.0       # aynı hücredeki parçalar birleşir (görüş dışı hücreler yine elenir)


## Harita kurulduktan sonra çağrılır. Aynı malzemeli kutu/silindir/borular hücre başına TEK mesh'e,
## aynı paket parçası / çit örnekleri hücre başına bir MultiMesh'e toplanır: yüzlerce çizim çağrısı ve
## gölge geçişi birkaç düzineye iner. Görüntü birebir aynıdır (malzemeler dünya uzayında üç düzlemli).
## "keep" etiketli düğümlere (harita dışı fabrika silüeti) dokunulmaz.
func _batch_static() -> void:
	var tools := {}          # anahtar -> [SurfaceTool, malzeme, gölge]
	var multi := {}          # anahtar -> [mesh, gölge, [Transform3D...]]
	for c in get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.get_meta("keep", false) or mi.mesh == null or not mi.visible:
			continue
		var cell := Vector2i(floori(mi.position.x / BATCH_CELL), floori(mi.position.z / BATCH_CELL))
		if mi.mesh is PrimitiveMesh and mi.material_override != null and mi.mesh.get_surface_count() == 1:
			var key := "%d|%s|%d" % [mi.material_override.get_instance_id(), cell, mi.cast_shadow]
			if not tools.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[key] = [st, mi.material_override, mi.cast_shadow]
			(tools[key][0] as SurfaceTool).append_from(mi.mesh, 0, mi.transform)
		elif not (mi.mesh is PrimitiveMesh) and mi.material_override == null and mi.material_overlay == null:
			var key := "%d|%s|%d" % [mi.mesh.get_instance_id(), cell, mi.cast_shadow]
			if not multi.has(key):
				multi[key] = [mi.mesh, mi.cast_shadow, []]
			(multi[key][2] as Array).append(mi.transform)
		else:
			continue
		remove_child(mi)
		mi.free()
	for key: String in tools:
		var e: Array = tools[key]
		var out := MeshInstance3D.new()
		out.mesh = (e[0] as SurfaceTool).commit()
		out.material_override = e[1]
		out.cast_shadow = e[2]
		out.name = "Batch"
		add_child(out)
	for key: String in multi:
		var e: Array = multi[key]
		var xs: Array = e[2]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = e[0]
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var out := MultiMeshInstance3D.new()
		out.multimesh = mm
		out.cast_shadow = e[1]
		out.name = "Instances"
		add_child(out)


func _shape(shape: Shape3D, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	_body.add_child(cs)
