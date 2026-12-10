class_name SpillwayBuilder
extends MapKit
## "Spillway": dev brütalist baraj savağı. Endüstriyel PS1 dokuları ve eşyaları ile giydirildi.
## Ortada 4 m derin kanal (yan yamaçlardan kayarak inilir, kuzeyde basamaklı savak), iki yanda basamaklı
## beton bloklar (5 / 10 / 15 / 20 m teraslar: duvara koşup tırmanarak ya da kancayla çıkılır), bloklar arasında
## 5 m ve 10 m köprüler, kuzeyde duvardan duvara zıplama koridoru, güneyde çıkıntılı su alma kulesi.
## Arayüz MapKit: spawn, dummy_spot, bounds, bars, ramp_starts, env.

const SIZE := 58.0               # iç yarı genişlik
const OUTER_H := 20.0
const CANAL_W := 7.0             # kanal tabanının yarı genişliği
const CANAL_SLOPE := 15.0        # yamacın üst kenarı (x)
const CANAL_D := 4.0             # kanal derinliği
const CANAL_Z := 44.0            # kanal boyu (yarı)
const LEVELS := [5.0, 10.0, 15.0, 20.0]
## Blok katları (batı bloğu; doğu aynası): [x0, x1, z0, z1], üst = LEVELS[i]
const TIERS := [[-44.0, -24.0, -22.0, 22.0], [-44.0, -30.0, -16.0, 16.0], [-44.0, -36.0, -10.0, 10.0], [-44.0, -40.0, -6.0, 6.0]]
const BRIDGES := [[-10.0, 10.0, 3.0], [12.0, 10.0, 3.0], [0.0, 5.0, 4.0]]    # [z, üst, genişlik]
const INTAKE := Vector3(0, 0, -51)
const INTAKE_R := 4.0
const INTAKE_H := 26.0
const INTAKE_LEDGES := [6.0, 12.0, 18.0]
const CORRIDOR := [49.5, 55.0, 12.0, 12.0]     # duvar z'leri, x yarı boyu, yükseklik
const SPILL_PAIRS := [[Vector2(20, 30), Vector2(20, 38)], [Vector2(-20, -30), Vector2(-20, -38)], [Vector2(46, -8), Vector2(46, 8)]]
const SPILL_COVER := [
	[Vector2(24, 44), Vector3(3, 1.4, 3), 0.2], [Vector2(-24, -44), Vector3(3, 1.4, 3), 0.4],
	[Vector2(-26, 40), Vector3(6, 1.2, 1.2), 0.0], [Vector2(28, -42), Vector3(1.2, 2.0, 5), 0.0],
	[Vector2(50, 30), Vector3(3, 2.2, 3), 0.0], [Vector2(-50, -30), Vector3(3, 2.2, 3), 0.0],
	[Vector2(0, -20), Vector3(5, 1.2, 1.2), 0.0], [Vector2(0, 24), Vector3(1.2, 1.4, 5), 0.0],
	[Vector2(-52, 10), Vector3(2, 3.0, 6), 0.0], [Vector2(52, -14), Vector3(2, 3.0, 6), 0.0],
]
## SPILL_COVER kutularını giydiren paket parçaları (aynı sıra)
const COVER_PROPS := ["Box_wood", "Box_wood", "Cargo_2_full", "Roadblock", "Bags_1", "Bags_2",
		"Cargo_2_full", "Roadblock", "Cargo_1_close", "Cargo_1_open"]
## Duvarların ardındaki silüet: [parça, x, z, dönüş, ölçek]
const SKYLINE := [
	["Building_9", -20.0, 92.0, 0.0, 2.2], ["Cooling_tower", 30.0, 96.0, 0.0, 3.6], ["Building_6", 62.0, 84.0, 0.4, 2.0],
	["Building_10", 94.0, 20.0, PI / 2.0, 2.0], ["Liquid_reservoir_1", 84.0, -30.0, 0.0, 2.0], ["Building_1", 92.0, -70.0, 0.2, 2.4],
	["Cooling_tower", -40.0, -100.0, 0.0, 4.0], ["Building_8", 10.0, -90.0, 0.0, 2.2], ["Cooling_tower", -8.0, -112.0, 0.0, 3.2],
	["Building_11", -92.0, -40.0, PI / 2.0, 2.0], ["Liquid_reservoir_1", -86.0, 22.0, 0.0, 1.8], ["Building_12", -90.0, 70.0, -0.5, 2.0],
	["Building_3", -58.0, 96.0, 0.2, 2.2], ["Liquid_reservoir_2", 70.0, -64.0, 0.0, 2.6], ["Building_2", 74.0, 66.0, 1.1, 2.0],
]
## Duvar diplerindeki eşya yığınları: [parça, x, z, dönüş] (çarpışır)
const CLUTTER := [
	["Barrel_1", 54.0, 24.0, 0.0], ["Barrel_2", 55.0, 25.3, 0.7], ["Palet_stack", 55.0, 19.0, 0.2],
	["Barrel_2", -54.0, -24.0, 0.0], ["Barrel_1", -55.0, -25.3, 0.5], ["Palet_single", -55.0, -19.0, 0.3],
	["Generator", 20.0, 55.6, 0.0], ["Generator", -20.0, -55.6, PI],
	["Metal_cabinet_2", -56.6, 30.0, PI / 2.0], ["Metal_cabinet_1", 56.6, -30.0, -PI / 2.0],
]

# --- parkur katmanı -------------------------------------------------------------------------------------
## 10 m'de dış duvarları dolaşan geçit halkası (yere değmeden tur). Kuzey ve güneyde 3 m'lik atlama boşluğu.
const CATWALK_Y := 10.0
const CATWALK_IN := 55.0                       # iç kenar (dış duvar SIZE'da)
const CATWALK_GAPS := [[Vector2(18.0, 21.0), 1.0], [Vector2(-21.0, -18.0), -1.0]]   # [x aralığı, kuzey(+1)/güney(-1)]
## Halkadan bloklara 10 m köprüleri (z), bloğun 10 m katına (|z| 10..16 açık) iner
const CATWALK_LINKS := [13.0, -13.0]
## Köşe merdivenleri (kuzeydoğu biçimi; dört köşeye aynalanır): [parça, ayak (x, y, z), boyut]
## sandık 1.4 -> konteyner 3 -> sandık 4.5 -> konteyner 6 -> sandık 8.4 -> halka 10: hepsi tırmanmadan aşılır
const CORNER_STAIR := [
	["Box_wood", Vector3(47.5, 0, 50), Vector3(3, 1.4, 3)],
	# üstteki açık konteynerin duvara taşan ucu boşta kalmasın: altında sandık yığını
	["Box_wide_wood", Vector3(53.5, 0, 54.5), Vector3(3, 3, 4)],
	["Cargo_1_close", Vector3(53.5, 0, 48), Vector3(3, 3, 8)],
	["Box_wood", Vector3(53.5, 3, 46), Vector3(3, 1.5, 3)],
	["Cargo_1_open", Vector3(53.5, 3, 53), Vector3(3, 3, 7)],
	["Box_wide_wood", Vector3(53.5, 6, 51), Vector3(3, 2.4, 3)],
]
## Konteyner avlusu (kuzeybatı; güneydoğuya 180° döndürülür): [parça, ayak, boyut]
## A: ayaklı konteyner (altından kayarak geçilir), B: kule (koridor duvarına geçit), sandıklar basamak
const YARD := [
	["Cargo_2_full", Vector3(-22, 1.3, 32), Vector3(8, 2.6, 3)],
	["Box_wood", Vector3(-18, 0, 39), Vector3(3, 1.4, 3)],
	["Cargo_1_close", Vector3(-14, 0, 44), Vector3(3, 3, 8)],
	["Box_wood", Vector3(-14, 3, 42), Vector3(3, 1.5, 3)],
	["Cargo_1_open", Vector3(-14, 3, 45.75), Vector3(3, 3, 4.5)],
]
## Kanal üstünde 15 m'lik denge kirişi: iki 15 m katını bağlar (açık, riskli kısa yol)
const BEAM := [0.0, 15.0, 1.6]                 # z, üst, genişlik


static func points() -> Array[Vector3]:
	return [Vector3(40, 0.1, 40), Vector3(-40, 0.1, -40), Vector3(-40, 0.1, 40), Vector3(40, 0.1, -40)]


func build() -> void:
	spawn = Vector3(40, 0.1, 40)
	dummy_spot = Vector3(24, 0, 30)
	bounds = AABB(Vector3(-64, -10, -64), Vector3(128, 100, 128))
	# PS1 endüstriyel dokular: duvarlar 10 x 5 m'lik beton levha (katlarla hizalı), zemin 6 m'lik asfalt
	_mats["wall"] = _psx("Concrete", Vector3(0.1, 0.2, 0.1), Color(0.92, 0.9, 0.86))
	_mats["floor"] = _psx("Asphalt_1-4", Vector3.ONE / 6.0, Color(0.95, 0.93, 0.9))
	_mats["wet"] = _psx("Asphalt_1-4", Vector3.ONE / 6.0, Color(0.55, 0.58, 0.56))
	(_mats["wet"] as StandardMaterial3D).roughness = 0.5
	_mats["dark"] = _flat(Color(0.03, 0.03, 0.035), 1.0)
	_mats["water"] = _flat(Color(0.07, 0.08, 0.08), 0.08, 0.1)
	_mats["metal"] = _retro("steel", Vector3.ONE / 1.5, Color(0.55, 0.52, 0.5))
	_mats["rust"] = _retro("rust", Vector3.ONE / 2.0, Color(0.85, 0.75, 0.7))
	_mats["plate"] = _retro("plate", Vector3.ONE / 1.5, Color(0.9, 0.86, 0.82))
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_ground()
	_canal()
	for side: float in [-1.0, 1.0]:
		_block(side)
	_bridges()
	_corridor()
	_tower()
	_spill_pillars()
	_parkour()
	for i in SPILL_COVER.size():
		var c: Array = SPILL_COVER[i]
		_dress_box(COVER_PROPS[i], Vector3(c[0].x, 0, c[0].y), c[1], c[2])
	_dressing()
	_spill_lights()
	_environment()
	_batch_static()


# --- Zemin ve kanal --------------------------------------------------------------------------------
func _ground() -> void:
	var side_w := SIZE + 2.0 - CANAL_SLOPE
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * (CANAL_SLOPE + side_w / 2.0), -0.5, 0), Vector3(side_w, 1, 2 * SIZE + 4), "floor")
		# kuzey/güney meydanları kanalın ucunda: 5 m kalın, yüzü kanalın duvarı
		var pz := s * (CANAL_Z + (SIZE + 2.0 - CANAL_Z) / 2.0)
		_box(Vector3(0, -2.5, pz), Vector3(2 * CANAL_SLOPE, 5, SIZE + 2.0 - CANAL_Z), "floor")
		# çevre duvarları (düz yüz: duvarda koşu ve tırmanma takılmasın)
		_box(Vector3(0, OUTER_H / 2.0, s * (SIZE + 1)), Vector3(2 * SIZE + 4, OUTER_H, 2), "wall")
		_box(Vector3(s * (SIZE + 1), OUTER_H / 2.0, 0), Vector3(2, OUTER_H, 2 * SIZE + 4), "wall")
		_pipe(Vector3(-SIZE, 14.5, s * (SIZE - 0.7)), Vector3(SIZE, 14.5, s * (SIZE - 0.7)), 0.4)


## Kanal: düz taban, iki yanda ~27° yamaç (kayarak hız kazanılır), kuzeyde basamaklı savak.
func _canal() -> void:
	_box(Vector3(0, -CANAL_D - 0.5, 0), Vector3(2 * CANAL_W, 1, 2 * CANAL_Z), "wet")
	var run := CANAL_SLOPE - CANAL_W
	var ang := atan2(CANAL_D, run)
	for s: float in [-1.0, 1.0]:
		var rb := Basis(Vector3.UP, 0.0) * Basis(Vector3.BACK, ang * s)
		var up := rb * Vector3.UP
		var mid := Vector3(s * (CANAL_W + run / 2.0), -CANAL_D / 2.0, 0)
		_box(mid - up * 0.3, Vector3(run / cos(ang), 0.6, 2 * CANAL_Z), "wet", 0.0, ang * s)
	for k in range(1, 5):
		var top := -CANAL_D + k
		var depth := 1.5 * (5 - k)
		_box(Vector3(0, (top - CANAL_D - 1.0) / 2.0, CANAL_Z - depth / 2.0), Vector3(2 * CANAL_W, top + CANAL_D + 1.0, depth), "wet")
	# kanal tabanında ince su oluğu (görsel)
	_deco_box(Vector3(0, -CANAL_D + 0.02, -2), Vector3(1.2, 0.04, 2 * CANAL_Z - 12), "water", 0.0)


# --- Bloklar ---------------------------------------------------------------------------------------
## Basamaklı beton blok: her kat 5 m (koşup duvara tırmanarak ya da kancayla çıkılır), cephelerde
## karanlık yarık pencereler, bir yanında birinci kata çıkan rampa.
func _block(side: float) -> void:
	for i in TIERS.size():
		var t: Array = TIERS[i]
		var x0: float = t[0] * -side if side > 0.0 else t[0]
		var x1: float = t[1] * -side if side > 0.0 else t[1]
		var lo := minf(x0, x1)
		var hi := maxf(x0, x1)
		var top: float = LEVELS[i]
		var c := Vector3((lo + hi) / 2.0, top / 2.0, (t[2] + t[3]) / 2.0)
		_box(c, Vector3(hi - lo, top, t[3] - t[2]), "wall")
		# katın iç (kanala bakan) yüzünde yarık pencereler
		var face := hi if side < 0.0 else lo
		var out := -side
		var z: float = t[2] + 3.0
		while z < t[3] - 2.0:
			_deco_box(Vector3(face + out * 0.03, top - 2.2, z), Vector3(0.1, 2.4, 0.5), "dark", 0.0)
			z += 4.0
	# birinci kata rampa: batıda kuzey yüzüne, doğuda güney yüzüne (simetri kırılır)
	var zs := 1.0 if side < 0.0 else -1.0
	var x := side * 34.0
	var run := 14.0
	var rise: float = LEVELS[0]
	var ang := atan2(rise, run)
	var edge: float = TIERS[0][3] * zs
	var rot := PI / 2.0 if zs > 0.0 else -PI / 2.0
	var rb := Basis(Vector3.UP, rot) * Basis(Vector3.BACK, ang)
	var up := rb * Vector3.UP
	var mid := Vector3(x, rise / 2.0, edge + zs * run / 2.0)
	_box(mid - up * 0.25, Vector3(run / cos(ang), 0.5, 4.0), "wall", rot, ang)
	ramp_starts.append({"pos": Vector3(x, 0.1, edge + zs * (run + 1.0)), "dir": Vector3(0, 0, -zs), "top": rise})


## Köprüler: 10 m'de iki yüksek köprü (ikinci katları bağlar), 5 m'de geniş orta köprü. Kanaldan yükselen
## ayaklar tırmanma/kanca noktası.
func _bridges() -> void:
	for b: Array in BRIDGES:
		var z: float = b[0]
		var top: float = b[1]
		var w: float = b[2]
		var half := 30.0 if top > 6.0 else 24.0
		_box(Vector3(0, top - 0.3, z), Vector3(2 * half, 0.6, w), "wall")
		_box(Vector3(0, top - 1.0, z), Vector3(2 * half, 0.8, 0.5), "wall")        # alt kiriş (kanca)
		for s: float in [-1.0, 1.0]:
			var px := s * (CANAL_W - 1.0)
			var h := top - 0.6 + CANAL_D
			_box(Vector3(px, -CANAL_D + h / 2.0, z), Vector3(1.0, h, 1.0), "wall")
			# korkuluk: metal çit panelleri (görsel; köprüden atlamayı engellemez)
			var n := int((half - 5.0) / FENCE_W)
			for k in n:
				var x := s * (4.0 + FENCE_W * (k + 0.5))
				for e: float in [-1.0, 1.0]:
					_fence(Vector3(x, top, z + e * (w / 2.0 - 0.1)))


const FENCE := "res://assets/models/fences/metalfence_both_sides_topbar.glb"
const FENCE_W := 2.7 * 0.75


func _fence(foot: Vector3) -> void:
	if not _kit.has("fence"):
		var root: Node = (load(FENCE) as PackedScene).instantiate()
		var mesh := (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as BaseMaterial3D
			if mat:
				mat = mat.duplicate() as BaseMaterial3D
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				mesh.surface_set_material(i, mat)
		_kit["fence"] = mesh
		root.free()
	var mi := MeshInstance3D.new()
	mi.mesh = _kit["fence"]
	mi.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.75), foot + Vector3.UP * 0.09)
	add_child(mi)


## Parkur katmanı: halka geçit, bloklara köprüler, köşe merdivenleri, konteyner avluları, denge kirişi.
func _parkour() -> void:
	var y := CATWALK_Y - 0.25
	var mid := (CATWALK_IN + SIZE) / 2.0
	var w := SIZE - CATWALK_IN
	for s: float in [-1.0, 1.0]:
		# doğu/batı: boydan boya
		_box(Vector3(s * mid, y, 0), Vector3(w, 0.5, SIZE * 2.0), "plate")
		# kuzey/güney: köşeler arası, boşluklu
		var cuts: Array = [-CATWALK_IN]
		for g: Array in CATWALK_GAPS:
			if float(g[1]) == s:
				cuts.append(g[0].x)
				cuts.append(g[0].y)
		cuts.append(CATWALK_IN)
		for i in range(0, cuts.size(), 2):
			var a: float = cuts[i]
			var b: float = cuts[i + 1]
			_box(Vector3((a + b) / 2.0, y, s * mid), Vector3(b - a, 0.5, w), "plate")
		# taşıyıcı konsollar (görsel)
		var t := -SIZE + 4.0
		while t < SIZE:
			_deco_box(Vector3(s * (SIZE - 0.6), y - 1.0, t), Vector3(1.2, 1.5, 0.3), "rust", 0.0)
			if absf(t) < CATWALK_IN:
				_deco_box(Vector3(t, y - 1.0, s * (SIZE - 0.6)), Vector3(0.3, 1.5, 1.2), "rust", 0.0)
			t += 8.0
		# halkadan 10 m katına köprüler
		for z: float in CATWALK_LINKS:
			var x0: float = -float(TIERS[1][0])          # 44
			_box(Vector3(s * (x0 + CATWALK_IN) / 2.0, y, z), Vector3(CATWALK_IN - x0, 0.5, 3.0), "plate")
	# köşe merdivenleri
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for c: Array in CORNER_STAIR:
				var f: Vector3 = c[1]
				_dress_box(c[0], Vector3(f.x * sx, f.y, f.z * sz), c[2], 0.0)
	# konteyner avluları (180° dönme simetrisi)
	for s: float in [1.0, -1.0]:
		for c: Array in YARD:
			var f: Vector3 = c[1]
			_dress_box(c[0], Vector3(f.x * s, f.y, f.z * s), c[2], 0.0)
		# ayaklı konteynerin ayakları
		var a: Array = YARD[0]
		var af: Vector3 = a[1]
		var asz: Vector3 = a[2]
		for dx: float in [-1.0, 1.0]:
			for dz: float in [-1.0, 1.0]:
				var leg := Vector3(af.x + dx * (asz.x / 2.0 - 0.2), af.y / 2.0, af.z + dz * (asz.z / 2.0 - 0.2))
				_box(Vector3(leg.x * s, leg.y, leg.z * s), Vector3(0.3, af.y, 0.3), "rust")
	# denge kirişi: iki 15 m katı arası
	var bx: float = -float(TIERS[2][1])            # 36
	_box(Vector3(0, float(BEAM[1]) - 0.3, float(BEAM[0])), Vector3(bx * 2.0, 0.6, float(BEAM[2])), "rust")


## Endüstriyel giydirme: duvar tepelerinde boru hatları, teraslarda havalandırma ve jeneratör, köşelerde
## varil/palet yığınları, duvarların ardında fabrika silüeti (çarpışmasız, yalnız yüksekten görünür).
func _dressing() -> void:
	for c: Array in CLUTTER:
		_prop(c[0], Vector3(c[1], 0, c[2]), c[3], Vector3.ONE, true)
	for c: Array in SKYLINE:
		_prop(c[0], Vector3(c[1], -2.0, c[2]), c[3], Vector3.ONE * float(c[4])).set_meta("keep", true)
	# duvar tepesi boru hattı (doğu/batı boyunca, kuzey/güney boyunca)
	var z := -SIZE + 7.0
	while z < SIZE:
		for s: float in [-1.0, 1.0]:
			_prop("Pipes_horizontal_long", Vector3(s * (SIZE + 1.0), OUTER_H, z), 0.0)
			_prop("Pipes_horizontal_long", Vector3(z, OUTER_H, s * (SIZE + 1.0)), PI / 2.0)
		z += 13.75
	for side: float in [-1.0, 1.0]:
		var top: float = LEVELS[3]
		_prop("Ventilation_1", Vector3(side * 42.0, top, -3.5), PI / 2.0 * -side, Vector3.ONE, true)
		_prop("Ventilation_1", Vector3(side * 42.0, top, 3.5), PI / 2.0 * -side, Vector3.ONE, true)
		_prop("Generator", Vector3(side * 38.0, LEVELS[2], -8.0), PI / 2.0, Vector3.ONE, true)
		_prop("Metal_cabinet_1", Vector3(side * 26.0, LEVELS[0], 21.4 * side), PI, Vector3.ONE, true)
		_prop("Pipes_vertical_long", Vector3(side * 23.4, 0.0, -18.0), 0.0)


## Kuzey meydanında iki paralel duvar: aralarında zıplaya zıplaya tepeye çıkılır.
func _corridor() -> void:
	var c: Array = CORRIDOR
	for z: float in [c[0], c[1]]:
		_box(Vector3(0, c[3] / 2.0, z), Vector3(2 * c[2], c[3], 1.0), "wall")
	_pipe(Vector3(-c[2], c[3] + 0.2, (c[0] + c[1]) / 2.0), Vector3(c[2], c[3] + 0.2, (c[0] + c[1]) / 2.0), 0.15, "metal")


## Su alma kulesi: 26 m, 6/12/18 m'de çevre çıkıntıları (bir duvar koşusu + tırmanma her biri).
func _tower() -> void:
	_cyl(INTAKE + Vector3.UP * INTAKE_H / 2.0, INTAKE_R, INTAKE_H, "wall", 32)
	for y: float in INTAKE_LEDGES:
		_cyl(INTAKE + Vector3.UP * (y - 0.25), INTAKE_R + 1.2, 0.5, "wall", 32)
	_cyl(INTAKE + Vector3.UP * (INTAKE_H + 0.3), INTAKE_R + 2.0, 0.6, "wall", 32)
	_deco_box(INTAKE + Vector3(0, 1.8, INTAKE_R - 0.03), Vector3(1.8, 3.2, 0.15), "dark", 0.0)
	for k in 8:
		var a := TAU * k / 8.0
		_deco_box(INTAKE + Vector3(cos(a) * (INTAKE_R - 0.02), 22.0, sin(a) * (INTAKE_R - 0.02)), Vector3(0.4, 2.0, 0.4), "dark", -a)


func _spill_pillars() -> void:
	for pair: Array in SPILL_PAIRS:
		var a := Vector3(pair[0].x, 0, pair[0].y)
		var b := Vector3(pair[1].x, 0, pair[1].y)
		for p: Vector3 in [a, b]:
			_box(p + Vector3.UP * 2.6, Vector3(1.2, 5.2, 1.2), "wall")
		var ya := a + Vector3.UP * BAR_Y
		var yb := b + Vector3.UP * BAR_Y
		var dir := (yb - ya).normalized()
		bars.append([ya + dir * 0.6, yb - dir * 0.6])
		_pipe(ya, yb, 0.07, "metal", false)


## Köprü altlarında ve kanal boyunca sodyum lambaları.
func _spill_lights() -> void:
	var spots: Array[Vector3] = []
	for b: Array in BRIDGES:
		for x: float in [-10.0, 0.0, 10.0]:
			spots.append(Vector3(x, float(b[1]) - 1.6, float(b[0])))
	for z in range(-36, 37, 18):
		spots.append(Vector3(0, -1.0, float(z)))
	for s: float in [-1.0, 1.0]:
		spots.append(Vector3(s * 24.0, 3.5, 24.0 * s))
		spots.append(Vector3(0, 6.0, s * 46.0))
	for p in spots:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(1.0, 0.62, 0.3)
		l.light_energy = 2.4
		l.omni_range = 11.0
		l.omni_attenuation = 1.4
		l.light_volumetric_fog_energy = 0.6
		add_child(l)
