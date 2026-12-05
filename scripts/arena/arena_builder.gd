class_name ArenaBuilder
extends Node3D
## Kolezyum'u kodla kurar: kum zemin, kapılı podyum duvarı, 3 kat tribün, en üst katta sütunlu
## galeri, dış duvar (kemerli açıklıklar, sancaklar), zeminden en üst kata çıkan 4 radyal merdiven,
## siper sütunları, meşaleler, gün batımı gökyüzü ve atmosfer. Görünen her sınır çarpışmadır.
##
## Performans ve titreme: bütün geometri malzeme başına TEK bir mesh'te birleşir (birkaç çizim çağrısı).
## Halkalar üst üste binen kutularla değil, kenarları birebir ortak dilimlerle (prizma) kurulur:
## aynı düzlemde çakışan yüz kalmaz, dokular titremez. Çarpışma tek bir statik gövdede.

const D := preload("res://scripts/arena/arena_dims.gd")

var spawn := Vector3(0, 0.1, 10)
var dummy_spot := Vector3(0, 0, -2)
var bounds := AABB()
var bars: Array = []                         # asılınabilen barlar [[a, b], ...]
var ramp_starts: Array[Dictionary] = []     # {"pos": Vector3, "dir": Vector3, "top": float}
var _mats := {}
var _st := {}                                # malzeme -> SurfaceTool (birleşik mesh)
var _body: StaticBody3D


func build() -> void:
	bars = D.bars()
	# kum, taş, tuğla, mermer: SpriteCook dokuları (tools/import_textures.py); ahşap: kodla üretilmiş
	for m: Array in [["sand", 0.22], ["stone", 0.3], ["brick", 0.35], ["wood", 0.5], ["marble", 0.45]]:
		_mats[m[0]] = _mat(m[0], m[1])
	_mats["dark"] = _dark_mat()
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.62, 0.4, 0.18)
	bronze.metallic = 0.9
	bronze.roughness = 0.32
	_mats["bronze"] = bronze
	_mats["cloth"] = _cloth_mat()
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	var ext := D.outer_off() + 1.5
	bounds = AABB(Vector3(-(D.A + ext), -2.0, -(D.B + ext)), Vector3(2 * (D.A + ext), 60.0, 2 * (D.B + ext)))
	_floor()
	_tiers()
	_gallery()
	_stairways()
	_cover()
	_torches()
	_commit()
	_environment()


func _mat(tex: String, scale: float, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load("res://assets/textures/%s.png" % tex)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/%s_n.png" % tex)
	m.normal_scale = 1.3
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 6.0
	m.uv1_scale = Vector3.ONE * scale
	# yumuşak, yüksek kaliteli süzme: yakında keskin piksel yok, uzakta kıpırdama yok
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var rough_path := "res://assets/textures/%s_r.png" % tex
	if ResourceLoader.exists(rough_path):
		m.roughness_texture = load(rough_path)
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness = 1.0
	else:
		m.roughness = 0.92
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return m


## Kemer açıklıklarının karanlık içi (ötesi gölgede).
func _dark_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.025, 0.02)
	m.roughness = 1.0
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
## Malzeme başına birleşik mesh'i arenanın açısal dilimlerine böler: kamera ve her gölge küpü
## yüzü sadece görüş alanındaki dilimleri çizer (tek dev mesh'te bu ayıklama yapılamıyordu).
## Görüntü aynı kalır; çizilen üçgen sayısı ciddi düşer.
const SECTORS := 12


func _commit() -> void:
	for mat: String in _st:
		var st: SurfaceTool = _st[mat]
		st.generate_tangents()
		var base := mat.get_slice("#", 0)
		for mesh: ArrayMesh in _split(st.commit()):
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = _mats[base]
			# zemin ve duvar süsü düzlemler (kemer içleri, pencereler, sancaklar) gölge düşürmez: görünmez fark
			if base in ["sand", "dark", "cloth"]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
	_st.clear()


func _split(mesh: ArrayMesh) -> Array[ArrayMesh]:
	var arr := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var tri_count := (idx.size() if idx.size() > 0 else verts.size()) / 3
	if tri_count < 64:
		return [mesh]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] if arr[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var buckets := {}
	for t in tri_count:
		var ids := [idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]] if idx.size() > 0 else [t * 3, t * 3 + 1, t * 3 + 2]
		var c: Vector3 = (verts[ids[0]] + verts[ids[1]] + verts[ids[2]]) / 3.0
		var key := -1                                   # orta: zemin ve ortadaki sütunlar
		if Vector2(c.x / D.A, c.z / D.B).length() > 0.75:
			key = int(floor((atan2(c.z, c.x) + PI) / TAU * SECTORS)) % SECTORS
		if not buckets.has(key):
			buckets[key] = [PackedVector3Array(), PackedVector3Array(), PackedFloat32Array(), PackedVector2Array()]
		var b: Array = buckets[key]
		for i: int in ids:
			b[0].append(verts[i])
			b[1].append(normals[i])
			if tangents.size() > 0:
				b[2].append_array(tangents.slice(i * 4, i * 4 + 4))
			if uvs.size() > 0:
				b[3].append(uvs[i])
	var out: Array[ArrayMesh] = []
	for key in buckets:
		var b: Array = buckets[key]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = b[0]
		a[Mesh.ARRAY_NORMAL] = b[1]
		if tangents.size() > 0:
			a[Mesh.ARRAY_TANGENT] = b[2]
		if uvs.size() > 0:
			a[Mesh.ARRAY_TEX_UV] = b[3]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.append(m)
	return out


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
func _ring(off_in: float, off_out: float, y0: float, y1: float, mat: String, segs := D.SEGMENTS, collide := true, side_mat := "") -> void:
	# elle eklenen üçgenler ayrı SurfaceTool'a: append_from'un indeksli kutularıyla karışınca kayboluyorlardı
	var st := _tool(mat + "#r")
	var ss := _tool((side_mat if side_mat != "" else mat) + "#r")
	for k in segs:
		var c := ring_corners(k, segs, off_in, off_out)
		var lo: Array[Vector3] = []
		var hi: Array[Vector3] = []
		for p in c:
			lo.append(p + Vector3(0, y0, 0))
			hi.append(p + Vector3(0, y1, 0))
		var radial := ((c[0] + c[3]) / 2.0).normalized()
		_quad(st, hi[0], hi[1], hi[2], hi[3], Vector3.UP)      # üst
		_quad(ss, lo[0], hi[0], hi[3], lo[3], -radial)         # iç yüz (arenaya bakan)
		_quad(ss, lo[2], hi[2], hi[1], lo[1], radial)          # dış yüz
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


## Kum zemin: tek parça, deliksiz. Kenarları podyum duvarının altında kalır.
func _floor() -> void:
	_block(Vector3(0, -0.25, 0), Vector3(2.0 * (D.A + 3.0), 0.5, 2.0 * (D.B + 3.0)), "sand")


## Tribünler + her katın ön kenarında taş korniş (ince, öne taşan şerit).
func _tiers() -> void:
	for i in D.TIERS:
		var o0 := D.tier_off(i) - (D.WALL_T if i == 0 else 0.0)
		_ring(o0, D.tier_off(i) + D.TIER_DEPTH, -0.5, D.tier_top(i), "stone", D.SEGMENTS, true, "stone" if i == 0 else "brick")
		_ring(o0 - 0.25, o0 + 0.05, D.tier_top(i) - 0.35, D.tier_top(i) + 0.08, "marble", D.SEGMENTS, false)
	_ring(-0.2, 0.0, 0.0, 0.9, "marble", D.SEGMENTS, false)          # podyumun dibinde mermer kaide
	# büyük eksenin iki ucunda kapalı kapılar (Porta Triumphalis / Libitinensis)
	for t: float in [0.0, PI]:
		var p := D.ring(t, -0.02)
		var face := -p.normalized()
		var rot := atan2(face.x, face.z)
		var gate := QuadMesh.new()
		gate.size = Vector2(5.0, 4.6)
		_tool("dark").append_from(gate, 0, Transform3D(Basis(Vector3.UP, rot), p + Vector3(0, 2.3, 0)))
		for k in 7:
			var x := -2.2 + k * 0.73
			_block(p + Basis(Vector3.UP, rot) * Vector3(x, 2.3, 0.08), Vector3(0.12, 4.6, 0.12), "wood", rot, 0.0, false)
		_block(p + Basis(Vector3.UP, rot) * Vector3(0, 4.75, 0.05), Vector3(5.6, 0.35, 0.3), "marble", rot, 0.0, false)


## En üst katta sütunlu galeri: sütunlar, üstünde çatı, arkada kemer açıklıklı dış duvar ve
## çatının üstünde yükselen pencereli dış duvar (attika). Hepsi görünür ve çarpışır.
func _gallery() -> void:
	var base := D.tier_top(D.TIERS - 1)
	var off := D.arch_off()
	var roof_y := base + D.ARCH_H
	for k in D.PILLARS:
		var t := TAU * (k + 0.5) / D.PILLARS
		var p := D.ring(t, off)
		var tangent := (D.ring(t + 0.01, off) - p).normalized()
		var rot := atan2(tangent.x, tangent.z)
		_block(p + Vector3(0, base + D.ARCH_H / 2.0, 0), Vector3(1.0, D.ARCH_H, 1.0), "marble", rot)
		_block(p + Vector3(0, base + 0.2, 0), Vector3(1.4, 0.4, 1.4), "marble", rot, 0.0, false)          # kaide
		_block(p + Vector3(0, roof_y - 0.25, 0), Vector3(1.4, 0.5, 1.4), "marble", rot, 0.0, false)        # başlık
	_ring(off - 0.9, D.outer_off(), roof_y, roof_y + 0.7, "stone", D.PILLARS)                          # galeri çatısı
	_ring(D.outer_off(), D.outer_off() + 1.2, -0.5, D.outer_top(), "stone", D.PILLARS)                 # dış duvar
	_ring(D.outer_off() - 0.15, D.outer_off(), D.outer_top() - 0.5, D.outer_top(), "marble", D.PILLARS, false)
	# dış duvarın iç yüzünde: galeri hizasında kemer açıklıkları, attikada pencereler, sancaklar
	for k in D.PILLARS:
		var t := TAU * k / D.PILLARS
		var p := D.ring(t, D.outer_off() - 0.03)
		var face := -Vector3(p.x / pow(D.A + D.outer_off(), 2), 0, p.z / pow(D.B + D.outer_off(), 2)).normalized()
		var rot := atan2(face.x, face.z)
		var arch := QuadMesh.new()
		arch.size = Vector2(2.6, D.ARCH_H - 1.4)
		_tool("dark").append_from(arch, 0, Transform3D(Basis(Vector3.UP, rot), p + Vector3(0, base + (D.ARCH_H - 1.4) / 2.0 + 0.2, 0)))
		var win := QuadMesh.new()
		win.size = Vector2(1.0, 1.4)
		_tool("dark").append_from(win, 0, Transform3D(Basis(Vector3.UP, rot), p + Vector3(0, roof_y + 0.7 + D.ATTIC_H * 0.5, 0)))
		if k % 4 == 2:
			var banner := QuadMesh.new()
			banner.size = Vector2(1.8, 3.2)
			_tool("cloth").append_from(banner, 0, Transform3D(Basis(Vector3.UP, rot), p + face * 0.05 + Vector3(0, roof_y + 0.7 + D.ATTIC_H - 1.7, 0)))


## Radyal merdivenler: zeminden ilk kata, oradan ikinci ve üçüncü kata kesintisiz çıkar.
## Görüntü: gerçek basamaklar (dolu taş kütle); çarpışma: basamak ortalarından geçen düz eğim
## (koşarken takılmasın). Yanları da dolu: görüldüğü gibi çarpışır.
func _stairways() -> void:
	for i in D.STAIRWAYS:
		var t := D.stair_angle(i)
		_stair(t, -D.FLOOR_STAIR_RUN, 0.0, 0.0, D.tier_top(0))
		for tier in D.TIERS - 1:
			_stair(t, D.tier_off(tier), D.tier_off(tier + 1), D.tier_top(tier), D.tier_top(tier + 1))
		var start := D.ring(t, -D.FLOOR_STAIR_RUN - 1.0)
		var dir := (D.ring(t, 0.0) - D.ring(t, -D.FLOOR_STAIR_RUN)).normalized()
		ramp_starts.append({"pos": start + Vector3(0, 0.1, 0), "dir": dir, "top": D.tier_top(D.TIERS - 1)})


func _stair(theta: float, off_a: float, off_b: float, y0: float, y1: float) -> void:
	var a := D.ring(theta, off_a)
	var b := D.ring(theta, off_b)
	var dir := (b - a)
	var run := dir.length()
	dir = dir.normalized()
	var side := Vector3(dir.z, 0, -dir.x) * (D.STAIR_W / 2.0)
	var rot := atan2(dir.x, dir.z)
	var steps := int(round((y1 - y0) / 0.3))
	var rise := (y1 - y0) / steps
	var tread := run / steps
	for k in steps:
		var top := y0 + rise * (k + 1)
		var center := a + dir * (tread * (k + 0.5)) + Vector3(0, (y0 - 0.5 + top) / 2.0, 0)
		_block(center, Vector3(D.STAIR_W, top - (y0 - 0.5), tread + 0.01), "stone", rot, 0.0, false)
	# basamak burunlarına mermer şerit hissi için en üstte ince kenar
	_block(b + Vector3(0, y1 - 0.04, 0) - dir * 0.15, Vector3(D.STAIR_W, 0.08, 0.3), "marble", rot, 0.0, false)
	# çarpışma: zeminden üst kata giden düz eğimli dolu prizma
	var lo_a := a + Vector3(0, y0 - 0.5, 0)
	var lo_b := b + Vector3(0, y0 - 0.5, 0)
	var top_a := a + Vector3(0, y0, 0)              # alt uç zeminle aynı hizada: dudak yok, takılmaz
	var top_b := b + Vector3(0, y1, 0)
	var pts := PackedVector3Array()
	for p in [lo_a, lo_b, top_a, top_b]:
		pts.append(p + side)
		pts.append(p - side)
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	_shape(sh, Transform3D.IDENTITY)


func _cover() -> void:
	for p in D.columns():
		var xf := Transform3D(Basis(), p + Vector3(0, 2.5, 0))
		var cm := CylinderMesh.new()
		cm.top_radius = 0.8
		cm.bottom_radius = 0.95
		cm.height = 5.0
		cm.radial_segments = 16
		cm.rings = 1
		_tool("stone").append_from(cm, 0, xf)
		for y: float in [0.15, 4.85]:
			var cap := CylinderMesh.new()
			cap.top_radius = 1.15
			cap.bottom_radius = 1.15
			cap.height = 0.3
			cap.radial_segments = 16
			cap.rings = 1
			_tool("marble").append_from(cap, 0, Transform3D(Basis(), p + Vector3(0, y, 0)))
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.9
		cyl.height = 5.0
		_shape(cyl, xf)
	# bronz barlar: tutunmak için (çarpışmasız; altından geçilir, havada yakınından tutunulur)
	for bar: Array in D.bars():
		var a: Vector3 = bar[0]
		var b: Vector3 = bar[1]
		var rod := CylinderMesh.new()
		rod.top_radius = 0.07
		rod.bottom_radius = 0.07
		rod.height = a.distance_to(b) + 0.3
		rod.radial_segments = 10
		rod.rings = 1
		var axis := (b - a).normalized()
		_tool("bronze").append_from(rod, 0, Transform3D(Basis(Quaternion(Vector3.UP, axis)), (a + b) / 2.0))
		for e in [a, b]:
			var collar := CylinderMesh.new()
			collar.top_radius = 0.14
			collar.bottom_radius = 0.14
			collar.height = 0.25
			collar.radial_segments = 10
			collar.rings = 1
			_tool("bronze").append_from(collar, 0, Transform3D(Basis(Quaternion(Vector3.UP, axis)), e))


## Meşaleler: tek bir paylaşılan alev malzemesi; ışıklar gölgesiz (performans).
func _torches() -> void:
	var embers := _ember_mesh()
	for i in D.TORCHES:
		var t := TAU * i / D.TORCHES
		var p := D.ring(t, 0.4) + Vector3(0, D.PODIUM_H + 0.9, 0)
		var l := TorchLight.new()
		l.position = p + Vector3(0, 0.15, 0)
		l.light_color = Color(1.0, 0.52, 0.22)
		l.light_energy = 4.0
		l.light_volumetric_fog_energy = 2.5
		l.omni_range = 13.0
		l.omni_attenuation = 1.4
		l.shadow_enabled = false                # gölgeyi sadece ateş çanakları düşürür (performans)
		l.distance_fade_enabled = true          # uzaktaki meşaleler hiç hesaplanmasın
		l.distance_fade_begin = 38.0
		l.distance_fade_length = 10.0
		add_child(l)
		var flame := _fire(0.35)
		flame.position = p - Vector3(0, 0.35, 0)
		add_child(flame)
		var e := embers.duplicate() as CPUParticles3D
		e.position = p - Vector3(0, 0.2, 0)
		add_child(e)
		_block(p - Vector3(0, 0.75, 0), Vector3(0.15, 0.6, 0.15), "wood", 0.0, 0.0, false)
	embers.free()       # sadece kopyalamak için şablondu
	for e in find_children("*", "CPUParticles3D", false, false):
		(e as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_braziers()


## Arena zemininde dört büyük ateş çanağı: sahnenin ana ışığı, gölge düşürür, sisi aydınlatır.
func _braziers() -> void:
	for i in 4:
		var t := TAU * (i + 0.5) / 4.0
		var p := D.ring(t, -11.0)
		var bowl := CylinderMesh.new()
		bowl.top_radius = 0.75
		bowl.bottom_radius = 0.35
		bowl.height = 0.45
		bowl.radial_segments = 16
		_tool("dark").append_from(bowl, 0, Transform3D(Basis(), p + Vector3(0, 1.3, 0)))
		_block(p + Vector3(0, 0.55, 0), Vector3(0.35, 1.1, 0.35), "marble", t, 0.0, true)
		var l := TorchLight.new()
		l.position = p + Vector3(0, 2.2, 0)
		l.light_color = Color(1.0, 0.48, 0.18)
		l.light_energy = 8.0
		l.light_volumetric_fog_energy = 3.0
		l.omni_range = 22.0
		l.omni_attenuation = 1.3
		l.shadow_enabled = true
		l.shadow_bias = 0.05
		l.shadow_blur = 1.0
		l.add_to_group("shadow_light")        # kaliteye göre gölgesi açılır / kapanır
		l.shadow_caster_mask = 0xFFFFF & ~2    # hareketli karakterler (katman 2) bu gölgeyi her kare kirletmesin
		l.distance_fade_enabled = true
		l.distance_fade_begin = 55.0
		l.distance_fade_shadow = 30.0
		l.distance_fade_length = 10.0
		add_child(l)
		var f := _fire(1.0)
		f.position = p + Vector3(0, 1.5, 0)
		add_child(f)


## Parçacıklı alev (GPU'da çalışır): toplamalı, parlak (HDR) dilimler yükselir, küçülür, kızıla döner.
func _fire(size: float) -> GPUParticles3D:
	var f := GPUParticles3D.new()
	f.amount = int(14 * size + 8)
	f.lifetime = 0.7
	f.visibility_aabb = AABB(Vector3(-1, -0.5, -1) * (size + 0.5), Vector3(2, 3, 2) * (size + 0.5))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.12 * size + 0.04
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.gravity = Vector3(0, 1.5, 0)
	pm.initial_velocity_min = 0.6 * size + 0.3
	pm.initial_velocity_max = 1.2 * size + 0.5
	pm.scale_min = 0.7
	pm.scale_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1, 0.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.5, 1.0))
	grad.set_color(1, Color(0.8, 0.12, 0.02, 0.0))
	grad.add_point(0.45, Color(1.0, 0.42, 0.08, 0.8))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	f.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * (0.45 * size + 0.15)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_dot()
	m.albedo_color = Color(3.0, 2.2, 1.6)       # HDR: parıltıyı (glow) tetikler
	q.material = m
	f.draw_pass_1 = q
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return f


## Yumuşak kenarlı yuvarlak leke dokusu (alev parçacığı).
static func _soft_dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	return t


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
var env: Environment


## Karanlık arena: kan kırmızısı son ışık, fırtınalı gece göğü; asıl ışık meşaleler ve mangallar.
## Global aydınlatma (SDFGI), hacimsel sis, ekran-uzayı yansıma/dolaylı ışık; kalite Settings'ten.
func _environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-9), deg_to_rad(-35), 0)
	sun.light_color = Color(1.0, 0.36, 0.2)
	sun.light_energy = 1.1
	sun.light_angular_distance = 1.2               # yumuşak gölge kenarı
	sun.light_volumetric_fog_energy = 1.6
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 80.0
	sun.directional_shadow_blend_splits = true
	sun.add_to_group("sun_light")
	add_child(sun)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://assets/shaders/sky.gdshader")
	sky_mat.set_shader_parameter("top_color", Color(0.015, 0.018, 0.04))
	sky_mat.set_shader_parameter("mid_color", Color(0.16, 0.05, 0.06))
	sky_mat.set_shader_parameter("horizon_color", Color(0.62, 0.15, 0.07))
	sky_mat.set_shader_parameter("hill_color", Color(0.05, 0.03, 0.035))
	sky_mat.set_shader_parameter("ground_color", Color(0.02, 0.015, 0.015))
	sky_mat.set_shader_parameter("cloud_tint", Color(0.62, 0.36, 0.34))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL      # gökyüzü durağan: bir kez hesaplanır
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.45
	env.tonemap_white = 10.0
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = 1.0
	env.glow_strength = 1.1
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	for lv in [1, 3, 5]:
		env.set_glow_level(lv, 1.0)
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.0
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssr_max_steps = 24
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 2.5
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 3
	env.sdfgi_min_cell_size = 0.4
	env.sdfgi_energy = 1.1
	env.sdfgi_bounce_feedback = 0.6
	env.sdfgi_read_sky_light = true
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.9
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.22, 0.09, 0.07)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.25
	env.fog_sun_scatter = 0.4
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.85, 0.75, 0.7)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_detail_spread = 1.5
	env.volumetric_fog_ambient_inject = 0.15
	env.volumetric_fog_sky_affect = 0.3
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.92
	env.adjustment_brightness = 1.0
	Settings.apply_environment(env)
	var we := WorldEnvironment.new()
	we.environment = env
	we.add_to_group("world_env")
	add_child(we)
	# havada süzülen kum tozu (kameraya bağlı değil; arenanın ortasında geniş bir alan)
	var dust := CPUParticles3D.new()
	dust.amount = 90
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
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # hareketli parçacık gölge haritalarını her kare kirletmesin
	add_child(dust)
