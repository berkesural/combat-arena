class_name Viewmodel
extends Node3D
## Birinci şahıs görünüm: gladyatörün kolları (kafası gizli) + elde silah.
## Silah kamera uzayında tasarlanmış yerde durur; eller ona iki kemikli IK ile uzanır (sağ el kabzada,
## sol el ön tutamakta / tabancada ikinci el). Doldurma: silahın kendi mekanizma animasyonu + kamera uzayında
## silah hareketi + sol elin mekanizma parçalarını (şarjör, silindir, fişek, kurma kolu) takip etmesi.
## Bütün yerleşim ve koreografi tools/vm/ içinde Godot'suz önizlenip ViewmodelData'ya üretilir.
## Görüş açısı: kollar 68° ile çizilir (kamera FOV'u ne olursa olsun): düğüm x,y'de ölçeklenir.

signal sound(name: String)

const SWITCH_TIME := 0.3
const JAB_SPEED := 1.6

var muzzle: Node3D
var pistol: Node3D                 # model yoksa kutu tabanca (greybox)
var _flash: OmniLight3D
var _flash_quad: MeshInstance3D
var _sway := Vector2.ZERO
var _bob_t := 0.0
var _pistol_home := Vector3(0.24, -0.22, -0.48)

var _ok := false
var _body: Node3D
var _skel: Skeleton3D
var _fist_ap: AnimationPlayer
var _bone := {}
var _b_inv := Transform3D.IDENTITY
var _guns := {}                    # kimlik -> {"node", "ap", "keys", "cache", "mech": [anahtar, t]}
var _id := "luger"
var _m := Transform3D.IDENTITY     # elde olan silahın kamera uzayı dönüşümü (bu kare)
var _shoot_t := -1.0
var _reloading := false
var _reload_t := 0.0
var _reload_len := 1.0
var _reload_last_u := -1.0
var _recoil := 0.0
var _switch := 0.0
var _jab := false
var _jab_w := 0.0
# hareket hissi (Nullhusk tarzı): silah hıza göre gecikir/eğilir, sol el hareketin parçası olur
const LEFT_POSES := {            # kamera uzayı: [avuç noktası, parmak yönü, işaret->serçe yönü]
	"air": [Vector3(-0.2, -0.07, -0.5), Vector3(0.2, 0.2, -1.0), Vector3(-1, 0, 0)],          # avuç aşağı, uzanır
	"hook": [Vector3(-0.17, -0.17, -0.5), Vector3(0.15, 0.1, -1.0), Vector3(0, -1, 0)],       # yumruk: ipi tutar
	"mantle": [Vector3(-0.17, -0.16, -0.5), Vector3(0.1, -0.3, -1.0), Vector3(-1, 0, 0)],     # kenara basar
	"slide": [Vector3(-0.27, -0.24, -0.42), Vector3(-0.2, -0.5, -1.0), Vector3(-1, 0, 0)],    # yere uzanır
	"wall": [Vector3(-0.22, -0.02, -0.36), Vector3(0.0, 0.8, -0.6), Vector3(0, 0, -1)],      # soldaki duvara avuç
	"throw": [Vector3(-0.12, -0.02, -0.55), Vector3(0.1, 0.3, -1.0), Vector3(-1, 0, 0)],     # bombayı bırakır
}
var _vel_in := Vector3.ZERO
var _lvel := Vector3.ZERO
var _sliding := false
var _hooked := false
var _mantling := false
var _air_t := 0.0
var _slide_w := 0.0
var _land := 0.0
var _land_v := 0.0
var _mantle_t := 0.0
var _since_shot := 9.0
var _wall_left := false
var _kick_t := 0.0
# nişan alma (sağ tık): silah görüş hattına gelir, gez-arpacık ortada; dürbünlüde yakınlaşınca gizlenir
const ADS_TIME := 0.16
const SIGHT_H := 0.03            # gez-arpacık çizgisinin namlu ekseninin üstündeki yüksekliği (m)
var aim_on := false
var aim_w := 0.0
var scoped := false             # dürbünlü silahta tam nişan: silah gizli, dürbün katmanı görünür
var _throw_t := 0.0
const KICK_TIME := 0.42
# kürek savuruşu (V): sağ elin kamera uzayı anahtar kareleri [zaman, avuç, parmak yönü, işaret->serçe]
const SHOVEL_PATH := "res://assets/models/melee/shovel/scene.gltf"
const SHOVEL_FIX := Transform3D(Basis(Vector3(-0.111121, 0.000191, -0.011295), Vector3(-0.009675, 0.057386, 0.081453), Vector3(0.005735, 0.100517, -0.081453)), Vector3(0.001690, 0.038212, -0.074920))
const MELEE_TIME := 0.62
const MELEE_KEYS := [
	[0.10, Vector3(0.26, -0.08, -0.4), Vector3(-0.6, 0.1, -1), Vector3(-0.4, -0.8, -0.3)],    # kaldır
	[0.17, Vector3(0.12, -0.12, -0.48), Vector3(0.2, 0.6, -1), Vector3(0.7, -0.5, 0.5)],     # vur
	[0.27, Vector3(-0.08, -0.24, -0.45), Vector3(0.3, -0.2, -1), Vector3(0.8, 0.3, 0.4)],    # savur
	[0.42, Vector3(0.18, -0.22, -0.4), Vector3(-0.2, 0.2, -1), Vector3(-0.2, -1, 0.1)],     # toparlan
]
var _melee_t := -1.0
var _shovel: Node3D
var _pose := ""
var _pose_w := 0.0
var _pose_xf := Transform3D.IDENTITY
var _fingers_l: Array = []                    # [kemik, kabza duruşu]: havada/kenarda el açılır
var _open_w := 0.0
var _palm_l := Vector3(-0.22, -0.24, -0.45)   # sol avucun görünüm uzayındaki yeri (kanca ipi buradan çıkar)


func _ready() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.16, 0.16, 0.18)
	metal.metallic = 0.7
	metal.roughness = 0.4
	pistol = Node3D.new()
	pistol.position = _pistol_home
	add_child(pistol)
	_box(pistol, Vector3(0.05, 0.06, 0.26), Vector3(0, 0, -0.05), metal)
	_box(pistol, Vector3(0.045, 0.13, 0.06), Vector3(0, -0.08, 0.05), metal)
	muzzle = Node3D.new()
	muzzle.position = _pistol_home + Vector3(0, 0.01, -0.19)
	add_child(muzzle)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.7, 0.35)
	_flash.omni_range = 4.0
	_flash.light_energy = 0.0
	muzzle.add_child(_flash)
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
	_use_models()


# --- kurulum ---------------------------------------------------------------------------------------
func _use_models() -> void:
	var body := GladiatorModel.instantiate()
	if body == null:
		return
	var skel := GladiatorModel.skeleton_of(body)
	var src := GladiatorModel.player_of(body)
	if skel == null or skel.find_bone("hand_r") < 0:
		body.free()
		return
	add_child(body)
	_body = body
	_skel = skel
	_no_shadow(body)
	if src:
		src.stop()
	# iskelet uzayı -> görünüm uzayı = BODY (iskelet düğümünün gövde içindeki yeri hesaba katılır)
	var inner := _xf_of(skel)
	body.transform = ViewmodelData.BODY * inner.affine_inverse()
	_b_inv = ViewmodelData.BODY.affine_inverse()
	for n: String in ["upperarm_r", "lowerarm_r", "hand_r", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_l", "clavicle_r", "Head"]:
		_bone[n] = skel.find_bone(n)
	for n: String in ViewmodelData.BONES:
		var i := skel.find_bone(n)
		if i >= 0:
			skel.set_bone_pose_position(i, ViewmodelData.BONES[n][0])
			skel.set_bone_pose_rotation(i, ViewmodelData.BONES[n][1])
	skel.set_bone_pose_scale(_bone["Head"], Vector3.ONE * 0.001)
	for f: String in ["index", "middle", "ring", "pinky"]:
		for k: String in ["_01_l", "_02_l", "_03_l"]:
			var fi := skel.find_bone(f + k)
			if fi >= 0:
				_fingers_l.append([fi, skel.get_bone_pose_rotation(fi), skel.get_bone_rest(fi).basis.get_rotation_quaternion()])
	_set_clavicles(false)
	# sol kol: yumruk (jab) animasyonu, elle ilerletilir (IK ile karışabilsin diye)
	if src and src.has_animation(GladiatorModel.clip(src, "Punch_Jab")):
		var lib := AnimationLibrary.new()
		lib.add_animation("jab", GladiatorModel.filtered(src.get_animation(GladiatorModel.clip(src, "Punch_Jab")), GladiatorModel.chain(skel, "clavicle_l")))
		_fist_ap = AnimationPlayer.new()
		src.get_parent().add_child(_fist_ap)
		_fist_ap.root_node = _fist_ap.get_path_to(src.get_node(src.root_node))
		_fist_ap.add_animation_library("arm", lib)
		_fist_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for c in pistol.get_children():
		(c as Node3D).visible = false
	for id: String in WeaponDefs.ORDER:
		_add_gun(id)
	if ResourceLoader.exists(SHOVEL_PATH):
		_shovel = (load(SHOVEL_PATH) as PackedScene).instantiate()
		_shovel.visible = false
		_no_shadow(_shovel)
		add_child(_shovel)
	_ok = true
	show_weapon(_id)
	_switch = 0.0


func _add_gun(id: String) -> void:
	var path: String = WeaponDefs.WEAPONS[id]["model"]["path"]
	if not ResourceLoader.exists(path):
		return
	var scene := load(path) as PackedScene
	if scene == null:
		return
	var g: Dictionary = ViewmodelData.GUNS[id]
	var gun := scene.instantiate() as Node3D
	gun.name = "gun_" + id
	add_child(gun)
	_no_shadow(gun)
	for mi in gun.find_children("*", "MeshInstance3D", true, false):
		if (g["hide"] as Array).has(String(mi.name)):
			(mi as MeshInstance3D).visible = false
	gun.visible = false
	var ap := GladiatorModel.player_of(gun)
	var keys := {}
	if ap:
		ap.stop()
		var lib := AnimationLibrary.new()
		var wanted := {"idle": g["idle"][0], "reload": g["reload"]["clip"]}
		if not (g["shoot"] as Dictionary).is_empty():
			wanted["shoot"] = g["shoot"]["clip"]
		for k: String in wanted:
			var real := _clip_name(ap, wanted[k])
			if real != "":
				lib.add_animation(k, _without(ap.get_animation(real), g["exclude"]))
				keys[k] = "vm/" + k
		ap.add_animation_library("vm", lib)
	_guns[id] = {"node": gun, "ap": ap, "keys": keys, "cache": {}, "mech": ["", -1.0]}
	_mech(id, "idle", float(g["idle"][1]))


## Silahın kendisini oynatan izleri (bütün silahı kaydıran kök düğümler) çıkarılmış kopya.
static func _without(src: Animation, exclude: Array) -> Animation:
	var a := src.duplicate(true) as Animation
	for i in range(a.get_track_count() - 1, -1, -1):
		var p := String(a.track_get_path(i))
		var last := p.get_slice(":", 1) if p.contains(":") else p.get_file()
		if last == "":
			last = p.get_file()
		if exclude.has(last) or exclude.has(p.get_file()):
			a.remove_track(i)
	return a


## İçe aktarma "/" ve "|" gibi karakterleri değiştirebiliyor: harf/rakam olarak karşılaştır.
static func _clip_name(ap: AnimationPlayer, want: String) -> String:
	if ap == null or want == "":
		return ""
	if ap.has_animation(want):
		return want
	var key := _alnum(want)
	for n: StringName in ap.get_animation_list():
		if _alnum(String(n)) == key or _alnum(String(n)).ends_with(key):
			return String(n)
	return ""


static func _alnum(t: String) -> String:
	var out := ""
	for c in t.to_lower():
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
	return out


func _set_clavicles(long: bool) -> void:
	var c: Dictionary = ViewmodelData.CLAVICLE["long" if long else "pistol"]
	for n: String in ["clavicle_l", "clavicle_r"]:
		_skel.set_bone_pose_position(_bone[n], c[n])


## Mekanizma animasyonunu bir zamana oturtur (aynıysa dokunmaz).
func _mech(id: String, key: String, t: float) -> void:
	var gd: Dictionary = _guns.get(id, {})
	if gd.is_empty() or gd["ap"] == null or not (gd["keys"] as Dictionary).has(key):
		return
	var m: Array = gd["mech"]
	if m[0] == key and absf(float(m[1]) - t) < 0.0005:
		return
	var ap: AnimationPlayer = gd["ap"]
	var clip: String = gd["keys"][key]
	if ap.current_animation != clip or m[0] != key:
		ap.play(clip)
		ap.pause()
	ap.seek(t, true)
	gd["mech"] = [key, t]


# --- dışarıdan çağrılanlar ---------------------------------------------------------------------------
func show_weapon(id: String) -> void:
	if _ok and _guns.has(_id):
		(_guns[_id]["node"] as Node3D).visible = false
		if _reloading:
			_mech(_id, "idle", float(ViewmodelData.GUNS[_id]["idle"][1]))
	_id = id
	_reloading = false
	_shoot_t = -1.0
	_recoil = 0.0
	_switch = 1.0
	if _ok and _guns.has(id):
		(_guns[id]["node"] as Node3D).visible = true
		_set_clavicles(bool(ViewmodelData.GUNS[id]["long"]))


## Açılış ısınması: bütün silahları kendi yerlerinde görünür yapar (çizilsinler diye) ya da geri gizler.
func warm_up(on: bool) -> void:
	for id: String in _guns:
		var gun: Node3D = _guns[id]["node"]
		gun.visible = on or id == _id
		if on and id != _id:
			gun.transform = ViewmodelData.GUNS[id]["gun0"]
	_flash_quad.visible = on


func recoil() -> void:
	_flash.light_energy = 3.0
	_flash_quad.visible = true
	_flash_quad.rotation.z = randf() * TAU
	_flash_quad.scale = Vector3.ONE * randf_range(0.8, 1.3)
	get_tree().create_timer(0.035, true, false, true).timeout.connect(func() -> void: _flash_quad.visible = false)
	create_tween().tween_property(_flash, "light_energy", 0.0, 0.06)
	_recoil = 1.0
	_shoot_t = 0.0
	_since_shot = 0.0
	if not _ok:
		var tw := create_tween()
		tw.tween_property(pistol, "position", _pistol_home + Vector3(0, 0.03, 0.07), 0.04)
		tw.tween_property(pistol, "position", _pistol_home, 0.14)


## Doldurma: t saniyede biter; delay kadar sonra başlar (son mermiden sonra atış bitsin).
## Doldurma ateşle kesildi: mekanizma boşta duruşuna döner.
func cancel_reload() -> void:
	if not _reloading:
		return
	_reloading = false
	if _ok and _guns.has(_id):
		_mech(_id, "idle", float(ViewmodelData.GUNS[_id]["idle"][1]))


func reload_anim(t: float, delay := 0.0) -> void:
	_reload_len = maxf(0.1, t)
	_reloading = true
	_reload_t = -delay
	_reload_last_u = -1.0


## Tekme (F): bacak öne fırlar (FpLegs), silah aşağı iner, sol el dengede öne açılır.
func punch_anim() -> void:
	_kick_t = KICK_TIME
	_since_shot = 9.0


## Savuşturma (F): silah yana savrularak karşılar (yay hızına darbe: taşar ve oturur).
func parry_anim() -> void:
	_sp_rot_v += Vector3(-2.0, 7.0, 9.0)
	_sp_pos_v += Vector3(-0.9, 0.35, -0.5)
	_since_shot = 0.0


## Nişan alma dönüşümü: silahın namlusu bakış yönüne, gez-arpacık çizgisi ekranın ortasına.
static func ads_delta(m0: Transform3D, g: Dictionary) -> Transform3D:
	var f := (m0.basis * Vector3(g["fwd"])).normalized()
	var u := (m0.basis * Vector3(g["up"])).normalized()
	u = (u - f * u.dot(f)).normalized()
	var src := Basis(f.cross(u), u, -f)
	var q := src.transposed()
	var muzzle := q * (m0 * Vector3(g["muzzle"]))
	var sight := muzzle + Vector3(0, SIGHT_H, 0)
	return Transform3D(q, Vector3(-sight.x, -sight.y, 0.06))


## Kürek (V): silah iner, sağ el küreği çapraz savurur, sonra silaha döner.
func melee_anim() -> void:
	_melee_t = 0.0
	_since_shot = 9.0


func meleeing() -> bool:
	return _melee_t >= 0.0


## Savuruşta sağ elin hedefi (palm, F, S) ve karışım ağırlığı: anahtarlar arası yumuşak geçiş.
static func melee_pose(t: float) -> Array:
	var k: Array = MELEE_KEYS
	var w := clampf(t / float(k[0][0]), 0.0, 1.0)
	if t > float(k[-1][0]):
		w = 1.0 - clampf((t - float(k[-1][0])) / (MELEE_TIME - float(k[-1][0])), 0.0, 1.0)
	w = _smooth(w)
	var a: Array = k[0]
	var b: Array = k[0]
	var f := 0.0
	for i in range(k.size() - 1):
		if t >= float(k[i][0]):
			a = k[i]
			b = k[i + 1]
			f = clampf((t - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
	if t >= float(k[-1][0]):
		a = k[-1]
		b = k[-1]
	f = _smooth(f)
	var palm: Vector3 = Vector3(a[1]).lerp(b[1], f)
	var fd: Vector3 = Vector3(a[2]).normalized().lerp(Vector3(b[2]).normalized(), f)
	var sd: Vector3 = Vector3(a[3]).normalized().lerp(Vector3(b[3]).normalized(), f)
	return [palm, fd, sd, w]


## El bombası: sol el öne savurur.
func throw_anim() -> void:
	_throw_t = 0.32


func look_delta(d: Vector2) -> void:
	_sway += d * 0.0006


## Oyuncunun yerel hızı ve hareket durumu (her fizik karesinde).
func motion(local_vel: Vector3, sliding: bool, hooked: bool, mantling: bool, air_t: float, wall_local := Vector3.ZERO) -> void:
	_wall_left = wall_local.x > 0.5         # duvar solda (normali sağa bakar)
	_vel_in = local_vel
	_sliding = sliding
	_hooked = hooked
	_mantling = mantling
	_air_t = air_t


## Yere iniş: silah sert inişte aşağı çöküp yaylanarak geri gelir.
func land(speed: float) -> void:
	_land_v -= clampf(speed * 0.012, 0.0, 0.55)


## Kenara tırmanma: sol el kenara basar, silah aşağı iner.
func mantle_anim() -> void:
	_mantle_t = 0.38
	_land_v -= 0.5


## Sol avucun dünyadaki yeri (kanca ipi buradan çıkar).
func left_hand_point() -> Vector3:
	return global_transform * _palm_l


## Silahın hız, bakış ve inişe göre kayması (görünüm düğümünün kendi dönüşümü).
static func motion_offset(lvel: Vector3, sway: Vector2, slide_w: float, land: float) -> Transform3D:
	var roll := clampf(-lvel.x * 0.011, -0.13, 0.13) + 0.24 * slide_w
	var pitch := clampf(-lvel.y * 0.0035, -0.07, 0.07) + sway.y * 0.7
	var yaw := clampf(sway.x * 0.7, -0.07, 0.07)
	var pos := Vector3(clampf(-lvel.x * 0.0016, -0.02, 0.02), clampf(-lvel.y * 0.0022, -0.035, 0.035) + land,
			clampf(-lvel.z * 0.0012, -0.015, 0.03))
	pos += Vector3(-sway.x, sway.y, 0).limit_length(0.05)
	pos += Vector3(0.025, -0.03, 0.02) * slide_w
	return Transform3D(Basis.from_euler(Vector3(clampf(pitch, -0.1, 0.1), yaw, roll)), pos)


# silahın ağırlığı: hedef duruşa yay ile gider (az sönümlü: hafif taşar ve oturur, robotik değil)
const SPRING_K := 170.0
const SPRING_ZETA := 0.62
var _sp_pos := Vector3.ZERO
var _sp_pos_v := Vector3.ZERO
var _sp_rot := Vector3.ZERO
var _sp_rot_v := Vector3.ZERO


## Yay adımı (yarı örtük Euler, büyük dt'de patlamasın diye alt adımlı).
static func spring_step(x: Vector3, v: Vector3, target: Vector3, dt: float, k := SPRING_K, zeta := SPRING_ZETA) -> Array:
	var steps := maxi(1, ceili(dt / 0.008))
	var h := dt / steps
	var c := 2.0 * zeta * sqrt(k)
	for i in steps:
		v += (k * (target - x) - c * v) * h
		x += v * h
	return [x, v]


func update(dt: float, speed: float, on_floor: bool) -> void:
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, dt * 10.0))
	_lvel = _lvel.lerp(_vel_in, minf(1.0, dt * 8.0))
	_slide_w = move_toward(_slide_w, 1.0 if _sliding else 0.0, dt / 0.12)
	# iniş yayı
	_land_v += (-220.0 * _land - 18.0 * _land_v) * dt
	_land = clampf(_land + _land_v * dt, -0.12, 0.05)
	if on_floor and speed > 1.0 and not _sliding:
		_bob_t += dt * speed * 0.9
	# adım: sekiz çizen hafif salınım (yatayda yarım, dikeyde tam periyot), hızla büyür
	var amp := clampf(speed / 12.0, 0.0, 1.3)
	var bob := Vector3(sin(_bob_t) * 0.009, -absf(sin(_bob_t)) * 0.012 + 0.006, 0) * amp if on_floor and not _sliding else Vector3.ZERO
	var off := motion_offset(_lvel, _sway, _slide_w * _slide_w * (3.0 - 2.0 * _slide_w), _land)
	# tekme: silah bir an aşağı-geri iner (bacak öne çıkarken gövde geriye yaslanır)
	_kick_t = maxf(0.0, _kick_t - dt)
	var kp := sin(PI * (1.0 - _kick_t / KICK_TIME)) if _kick_t > 0.0 else 0.0
	var rp := spring_step(_sp_pos, _sp_pos_v, off.origin, dt)
	_sp_pos = rp[0]
	_sp_pos_v = rp[1]
	var rr := spring_step(_sp_rot, _sp_rot_v, off.basis.get_euler(), dt)
	_sp_rot = rr[0]
	_sp_rot_v = rr[1]
	# tekme ve yay sonrası: tekme anlık kalsın diye yaydan geçmez
	var smooth := Transform3D(Basis.from_euler(_sp_rot), _sp_pos)
	smooth = smooth * Transform3D(Basis(Vector3.RIGHT, -0.22 * kp), Vector3(0.02, -0.07, 0.05) * kp)
	position = smooth.origin + bob
	rotation = smooth.basis.get_euler()
	var cam := get_parent() as Camera3D
	if cam:
		var s := tan(deg_to_rad(cam.fov) / 2.0) / tan(deg_to_rad(ViewmodelData.VM_FOV) / 2.0)
		scale = Vector3(s, s, 1.0)


# --- her kare ------------------------------------------------------------------------------------------
func _process(dt: float) -> void:
	if not _ok or not _guns.has(_id):
		return
	var g: Dictionary = ViewmodelData.GUNS[_id]
	_switch = maxf(0.0, _switch - dt / SWITCH_TIME)
	_recoil = maxf(0.0, _recoil - dt * 6.0)
	var u := -1.0
	if _reloading:
		_reload_t += dt
		if _reload_t >= 0.0:
			u = _reload_t / _reload_len
			if u >= 1.0:
				_finish_reload(g)
				u = -1.0
	# silahın kamera uzayı dönüşümü
	var m0: Transform3D = g["gun0"]
	var grip0: Vector3 = m0 * Vector3(g["grip"])
	var e := Transform3D.IDENTITY
	if u >= 0.0:
		e = _reload_extra(g["reload"]["gun"], u, grip0)
	var rk: Array = g["recoil"]
	var a := _recoil * _recoil * (3.0 - 2.0 * _recoil)
	var rb := Basis(Vector3.RIGHT, float(rk[1]) * a) * Basis(Vector3.BACK, float(rk[2]) * a)
	var rec := Transform3D(rb, grip0 + Vector3(0, 0, float(rk[0]) * a) - rb * grip0)
	var sw := _switch * _switch * (3.0 - 2.0 * _switch)
	var sb := Basis(Vector3.RIGHT, -0.9 * sw)
	var swx := Transform3D(sb, grip0 + Vector3(0, -0.28 * sw, 0.1 * sw) - sb * grip0)
	_m = swx * rec * e * m0
	# nişan alma
	var can_aim := aim_on and u < 0.0 and _melee_t < 0.0 and _switch <= 0.0
	aim_w = move_toward(aim_w, 1.0 if can_aim else 0.0, dt / ADS_TIME)
	if aim_w > 0.0:
		var aw := aim_w * aim_w * (3.0 - 2.0 * aim_w)
		_m = Transform3D.IDENTITY.interpolate_with(ads_delta(m0, g), aw) * _m
	scoped = aim_w > 0.85 and bool(WeaponDefs.WEAPONS[_id].get("scope", false))
	var gun: Node3D = _guns[_id]["node"]
	gun.transform = _m
	# mekanizma
	if u >= 0.0:
		_mech(_id, "reload", _clip_time(g["reload"]["map"], u))
		for ev: Array in g["reload"]["events"]:
			if _reload_last_u < float(ev[0]) and u >= float(ev[0]):
				sound.emit(ev[1])
		_reload_last_u = u
	elif _shoot_t >= 0.0:
		_shoot_t += dt
		var sh: Dictionary = g["shoot"]
		if not sh.is_empty():
			var f := minf(1.0, _shoot_t / float(sh["dur"]))
			_mech(_id, "shoot", lerpf(float(sh["c0"]), float(sh["c1"]), f))
			if f >= 1.0:
				_shoot_t = -1.0
				if float(sh["after"]) >= 0.0:
					_mech(_id, "shoot", float(sh["after"]))
		else:
			_shoot_t = -1.0
	_visibility(g)
	# eller
	var t := _targets(g, _m)
	if _melee_t >= 0.0:
		_melee_t += dt
		var mp := melee_pose(_melee_t)
		var w: float = mp[3]
		var rt := _hand_target("r", mp[0], mp[1], mp[2])
		t[0] = (t[0] as Transform3D).interpolate_with(rt, w)
		gun.visible = w < 0.5
		if _shovel:
			_shovel.visible = w >= 0.5
			var fd: Vector3 = (mp[1] as Vector3).normalized()
			var sd: Vector3 = mp[2]
			sd = (sd - fd * sd.dot(fd)).normalized()
			var y := -sd
			_shovel.transform = Transform3D(Basis(y.cross(fd), y, fd), mp[0] - y * 0.1) * SHOVEL_FIX
		if _melee_t >= MELEE_TIME:
			_melee_t = -1.0
			gun.visible = true
			if _shovel:
				_shovel.visible = false
	_reset_arm("r")
	_ik("r", t[0], 1.0)
	var lt: Transform3D = t[1]
	if u >= 0.0:
		lt = _left_reload(g, u, t[1])
	lt = _left_pose(dt, lt, u >= 0.0)
	if _jab and _fist_ap:
		_fist_ap.advance(dt * JAB_SPEED)
		_jab_w = minf(1.0, _jab_w + dt / 0.05)
		var anim := _fist_ap.get_animation("arm/jab")
		if anim == null or _fist_ap.current_animation_position >= anim.length - 0.001 or not _fist_ap.is_playing():
			_jab = false
	else:
		_jab_w = maxf(0.0, _jab_w - dt / 0.12)
		if _jab_w <= 0.0:
			_reset_arm("l")
	_ik("l", lt, 1.0 - _jab_w)
	_palm_l = lt * Vector3(ViewmodelData.HAND["l"][3])
	muzzle.position = _m * Vector3(g["muzzle"])


## Sol elin hareket pozları: havada öne uzanır, kancayı tutar, kenara basar, kayarken yere uzanır.
## Ateş edince (ya da doldururken/yumrukta) silaha geri döner.
func _left_pose(dt: float, support: Transform3D, busy: bool) -> Transform3D:
	_mantle_t = maxf(0.0, _mantle_t - dt)
	_since_shot += dt
	var want := ""
	_throw_t = maxf(0.0, _throw_t - dt)
	if _throw_t > 0.0:
		want = "throw"
	elif _melee_t >= 0.0:
		want = "air"
	elif busy or _jab or _switch > 0.0:
		want = ""
	elif _kick_t > 0.0:
		want = "air"
	elif _wall_left and _air_t > 0.1:
		want = "wall"
	elif _mantle_t > 0.0 or _mantling:
		want = "mantle"
	elif _hooked:
		want = "hook"
	elif _sliding:
		want = "slide"
	elif _air_t > 0.3 and _since_shot > 0.45:
		want = "air"
	if want != "":
		var p: Array = LEFT_POSES[want]
		var pos: Vector3 = p[0]
		if want == "air":
			var k := Time.get_ticks_msec() * 0.001
			pos += Vector3(sin(k * 5.0) * 0.012, sin(k * 7.3) * 0.015 + clampf(-_lvel.y * 0.003, -0.04, 0.05), 0.0)
		var target := _hand_target("l", pos, p[1], p[2])
		if _pose == "":
			_pose_xf = target
		else:
			var f := minf(1.0, dt * (22.0 if want == "mantle" or want == "throw" else 12.0))
			_pose_xf = Transform3D(Basis(_pose_xf.basis.get_rotation_quaternion().slerp(target.basis.get_rotation_quaternion(), f)),
					_pose_xf.origin.lerp(target.origin, f))
		_pose = want
	var rate := 1.0 / (0.06 if want == "mantle" or want == "throw" or _kick_t > 0.0 else 0.14)
	_pose_w = move_toward(_pose_w, 1.0 if want != "" else 0.0, dt * (rate if want != "" else 1.0 / (0.09 if _since_shot < 0.1 else 0.16)))
	_open_hand(dt, want != "" and want != "hook")
	if _pose_w <= 0.0:
		_pose = ""
		return support
	var w := _smooth(_pose_w)
	return Transform3D(Basis(support.basis.get_rotation_quaternion().slerp(_pose_xf.basis.get_rotation_quaternion(), w)),
			support.origin.lerp(_pose_xf.origin, w))


## Sol el parmakları: pozda açılır (yumruk duruşundan modelin açık el duruşuna), silaha dönünce kapanır.
func _open_hand(dt: float, open: bool) -> void:
	var before := _open_w
	_open_w = move_toward(_open_w, 1.0 if open else 0.0, dt / 0.1)
	if _open_w <= 0.0 and before <= 0.0:
		return
	var w := _smooth(_open_w)
	for f: Array in _fingers_l:          # [kemik, kabza (yumruk) duruşu, açık el (bağlama duruşu)]
		_skel.set_bone_pose_rotation(f[0], (f[1] as Quaternion).slerp(f[2], w))


func _finish_reload(g: Dictionary) -> void:
	var mp: Array = g["reload"]["map"]
	_mech(_id, "reload", float(mp[mp.size() - 1][3]))
	_reloading = false


static func _smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## u (0..1) -> mekanizma klibinin zamanı (parça parça doğrusal; ilk parçadan önce ilk başlangıç).
static func _clip_time(mp: Array, u: float) -> float:
	var t := float(mp[0][2])
	for seg: Array in mp:
		if u < float(seg[0]):
			return t
		t = lerpf(float(seg[2]), float(seg[3]), minf(1.0, (u - float(seg[0])) / (float(seg[1]) - float(seg[0]))))
	return t


## Doldurmada silahın kavrama noktası etrafında dönüş + kayma (anahtarlar arası yumuşak geçiş).
static func _reload_extra(keys: Array, u: float, grip: Vector3) -> Transform3D:
	var ang: Vector3 = keys[0][1]
	var off: Vector3 = keys[0][2]
	for i in range(keys.size() - 1):
		var k0: Array = keys[i]
		var k1: Array = keys[i + 1]
		if u <= float(k1[0]):
			var f := _smooth((u - float(k0[0])) / maxf(0.0001, float(k1[0]) - float(k0[0])))
			ang = Vector3(k0[1]).lerp(k1[1], f)
			off = Vector3(k0[2]).lerp(k1[2], f)
			break
		ang = k1[1]
		off = k1[2]
	var r := Basis(Vector3.UP, ang.y) * Basis(Vector3.RIGHT, ang.x) * Basis(Vector3.BACK, ang.z)
	return Transform3D(r, grip + off - r * grip)


func _visibility(g: Dictionary) -> void:
	var gd: Dictionary = _guns[_id]
	var only: String = g["shoot_only"]
	if only != "":
		var n := _find_node(gd, only)
		if n:
			n.visible = _shoot_t >= 0.0
	var hw: Array = g["hide_window"]
	if not hw.is_empty():
		var n := _find_node(gd, hw[0])
		var m: Array = gd["mech"]
		if n:
			n.visible = not (float(m[1]) > float(hw[1]) and float(m[1]) < float(hw[2]))


func _find_node(gd: Dictionary, part: String) -> Node3D:
	var cache: Dictionary = gd["cache"]
	if not cache.has("n:" + part):
		cache["n:" + part] = (gd["node"] as Node).find_child(part, true, false) as Node3D
	return cache["n:" + part]


## Silahtaki bir düğümün ya da kemiğin bu kare görünüm uzayındaki konumu.
func _part_pos(part: String) -> Vector3:
	var gd: Dictionary = _guns[_id]
	var n := _find_node(gd, part)
	if n:
		return to_local(n.global_position)
	var cache: Dictionary = gd["cache"]
	if not cache.has("b:" + part):
		var found := []
		for sk in (gd["node"] as Node).find_children("*", "Skeleton3D", true, false):
			var bi := (sk as Skeleton3D).find_bone(part)
			if bi >= 0:
				found = [sk, bi]
				break
		cache["b:" + part] = found
	var f: Array = cache["b:" + part]
	if f.is_empty():
		return _m * Vector3(ViewmodelData.GUNS[_id]["grip"])
	var sk2: Skeleton3D = f[0]
	return to_local(sk2.to_global(_bone_global(sk2, f[1]).origin))


static func _bone_global(sk: Skeleton3D, i: int) -> Transform3D:
	if i < 0:
		return Transform3D.IDENTITY
	return _bone_global(sk, sk.get_bone_parent(i)) * sk.get_bone_pose(i)


# --- eller --------------------------------------------------------------------------------------------
## [sağ el hedefi, sol el destek hedefi] (görünüm uzayında el kemiği dönüşümleri).
func _targets(g: Dictionary, m: Transform3D) -> Array:
	var fwd := (m.basis * Vector3(g["fwd"])).normalized()
	var up := (m.basis * Vector3(g["up"])).normalized()
	var right := (m.basis * Vector3(g["right"])).normalized()
	var gdir := (m.basis * Vector3(g["grip_dir"])).normalized()
	var gp := m * Vector3(g["grip"])
	var fr := fwd.rotated(right, -float(g["tilt"]) * 0.35)
	var rt := _hand_target("r", gp, fr, gdir)
	var lt: Transform3D
	if g["sup"] == null:
		lt = _hand_target("l", gp + fr * 0.045 + gdir * 0.028, right * 0.85 - fr * 0.35, gdir)
	else:
		lt = _hand_target("l", m * Vector3(g["sup"]), right * cos(0.5) + up * sin(0.5), -fwd)
	return [rt, lt]


func _hand_target(side: String, palm: Vector3, fd: Vector3, sd: Vector3) -> Transform3D:
	var h: Array = ViewmodelData.HAND[side]
	fd = fd.normalized()
	sd = (sd - fd * sd.dot(fd)).normalized()
	var nd := fd.cross(sd)
	var r := Basis(fd, sd, nd) * Basis(h[0], h[1], h[2]).transposed()
	return Transform3D(r, palm - r * Vector3(h[3]))


func _orient(kind: String, fwd: Vector3, up: Vector3, right: Vector3) -> Array:
	if kind == "side":
		return [fwd, -up]
	return [right * cos(0.5) + up * sin(0.5), -fwd]      # "cup": avuç yukarı


func _left_spec(spec: Array, g: Dictionary, sup: Transform3D) -> Transform3D:
	var kind: String = spec[1]
	if kind == "sup":
		return sup
	var fwd := (_m.basis * Vector3(g["fwd"])).normalized()
	var up := (_m.basis * Vector3(g["up"])).normalized()
	var right := (_m.basis * Vector3(g["right"])).normalized()
	if kind == "cam":
		var o := _orient(spec[3], Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
		return _hand_target("l", spec[2], o[0], o[1])
	var base: Vector3
	var off: Vector3
	var how: String
	if kind == "node":
		base = _part_pos(spec[2])
		off = spec[3]
		how = spec[4]
	else:                       # "pt": silah modeli uzayında nokta
		base = _m * Vector3(spec[2])
		off = spec[3]
		how = spec[4]
	var p := base + right * off.x + up * off.y - fwd * off.z
	var o2 := _orient(how, fwd, up, right)
	return _hand_target("l", p, o2[0], o2[1])


func _left_reload(g: Dictionary, u: float, sup: Transform3D) -> Transform3D:
	var keys: Array = g["reload"]["left"]
	if u <= float(keys[0][0]):
		return _left_spec(keys[0], g, sup)
	for i in range(keys.size() - 1):
		var k0: Array = keys[i]
		var k1: Array = keys[i + 1]
		if u <= float(k1[0]):
			var f := _smooth((u - float(k0[0])) / maxf(0.0001, float(k1[0]) - float(k0[0])))
			var a := _left_spec(k0, g, sup)
			var b := _left_spec(k1, g, sup)
			var q := a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), f)
			return Transform3D(Basis(q), a.origin.lerp(b.origin, f))
	return _left_spec(keys[keys.size() - 1], g, sup)


func _reset_arm(side: String) -> void:
	for n: String in ["upperarm_", "lowerarm_", "hand_"]:
		var b: int = _bone[n + side]
		_skel.set_bone_pose_rotation(b, ViewmodelData.BONES[n + side][1])
	if side == "l":
		_skel.set_bone_pose_rotation(_bone["clavicle_l"], ViewmodelData.BONES["clavicle_l"][1])


## İki kemikli IK (iskelet uzayında): omuz-dirsek-bilek; dirsek POLE yönüne kıvrılır, el hedef yönelimini alır.
func _ik(side: String, target: Transform3D, w: float) -> void:
	if w <= 0.0:
		return
	var ui: int = _bone["upperarm_" + side]
	var fi: int = _bone["lowerarm_" + side]
	var hi: int = _bone["hand_" + side]
	var t := _b_inv * target
	var par := _bone_global(_skel, _skel.get_bone_parent(ui))
	var up_g := par * _skel.get_bone_pose(ui)
	var lo_g := up_g * _skel.get_bone_pose(fi)
	var ha_g := lo_g * _skel.get_bone_pose(hi)
	var a := up_g.origin
	var bp := lo_g.origin
	var c := ha_g.origin
	var l1 := a.distance_to(bp)
	var l2 := bp.distance_to(c)
	var d := t.origin - a
	var dist := clampf(d.length(), 0.05, (l1 + l2) * 0.999)
	var dir := d.normalized()
	var pole := _b_inv.basis * Vector3(ViewmodelData.POLE[side])
	var v := (pole - dir * pole.dot(dir)).normalized()
	var ca := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var elbow := a + dir * l1 * ca + v * l1 * sqrt(1.0 - ca * ca)
	var wrist := a + dir * dist
	var ru := Basis(Quaternion((bp - a).normalized(), (elbow - a).normalized())) * up_g.basis.orthonormalized()
	var q_u := (par.basis.orthonormalized().inverse() * ru).get_rotation_quaternion()
	var lo_local := Transform3D(Basis(_skel.get_bone_pose_rotation(fi)), _skel.get_bone_pose_position(fi))
	var lo2 := Transform3D(ru, a) * lo_local
	var h_pos := lo2 * _skel.get_bone_pose_position(hi)
	var rf := Basis(Quaternion((h_pos - lo2.origin).normalized(), (wrist - elbow).normalized())) * lo2.basis.orthonormalized()
	var q_f := (ru.inverse() * rf).get_rotation_quaternion()
	var q_h := (rf.inverse() * t.basis.orthonormalized()).get_rotation_quaternion()
	if w < 1.0:
		q_u = _skel.get_bone_pose_rotation(ui).slerp(q_u, w)
		q_f = _skel.get_bone_pose_rotation(fi).slerp(q_f, w)
		q_h = _skel.get_bone_pose_rotation(hi).slerp(q_h, w)
	_skel.set_bone_pose_rotation(ui, q_u)
	_skel.set_bone_pose_rotation(fi, q_f)
	_skel.set_bone_pose_rotation(hi, q_h)


# --- yardımcılar ----------------------------------------------------------------------------------------
## Bir düğümden bu düğümün yerel uzayına dönüşüm (ağaçtaki transform zinciri).
func _xf_of(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != self and cur is Node3D:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _no_shadow(n: Node) -> void:
	for mi in n.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
