class_name Viewmodel
extends Node3D
## Birinci şahıs görünüm: gladyatörün kendi kolları (Quaternius karakteri, kafası gizli) + elde altı silah (WeaponDefs).
## Sağ kol tabanca animasyonlarını, sol kol gard/jab'ı ayrı oynatıcılarla oynatır. Model yoksa greybox.
## Fareye göre gecikmeli salınım, yürürken sallanma, ateşte geri tepme, yumrukta ileri atılma.

var pistol: Node3D
var fist: Node3D
var muzzle: Node3D
var _flash: OmniLight3D
var _flash_quad: MeshInstance3D
var _sway := Vector2.ZERO
var _bob_t := 0.0
var _pistol_home := Vector3(0.24, -0.22, -0.48)
var _fist_home := Vector3(-0.27, -0.27, -0.55)
var _body: Node3D
var _gun_ap: AnimationPlayer   # sağ kol + gövde: nişan, ateş, şarjör
var _fist_ap: AnimationPlayer  # sol kol: gard, jab
var _guns := {}                # kimlik -> {"node": Node3D, "muzzle": Vector3, "ap": AnimationPlayer, "model": Dictionary}
var _shown := "luger"

const EYE := Vector3(0.0, 0.09, 0.14)       # kafa kemiğinden göze (model uzayı, model +Z'ye bakar)
const ARM_SHIFT := Vector3(0.0, 0.05, -0.12)  # kollar omuzdan öne ve biraz yukarı (kamera uzayı): eller ekranın altında rahat dursun


func _ready() -> void:
	var metal := _mat(Color(0.16, 0.16, 0.18), 0.4, 0.7)
	var wood := _mat(Color(0.32, 0.2, 0.12), 0.8, 0.0)
	var brass := _mat(Color(0.75, 0.55, 0.22), 0.35, 0.9)
	var skin := _mat(Color(0.45, 0.32, 0.25), 0.8, 0.0)
	pistol = Node3D.new()
	pistol.position = _pistol_home
	add_child(pistol)
	_box(pistol, Vector3(0.05, 0.06, 0.26), Vector3(0, 0, -0.05), metal)        # kızak
	_box(pistol, Vector3(0.045, 0.13, 0.06), Vector3(0, -0.08, 0.05), wood, -0.25)  # kabza
	_box(pistol, Vector3(0.02, 0.02, 0.06), Vector3(0, 0.04, -0.15), metal)     # arpacık
	muzzle = Node3D.new()
	muzzle.position = Vector3(0, 0.01, -0.19)
	pistol.add_child(muzzle)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.7, 0.35)
	_flash.omni_range = 4.0
	_flash.light_energy = 0.0
	muzzle.add_child(_flash)
	# namlu alevi: iki çapraz parlak dörtgen, bir an görünür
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
	fist = Node3D.new()
	fist.position = _fist_home
	add_child(fist)
	_box(fist, Vector3(0.1, 0.09, 0.12), Vector3.ZERO, skin)
	_box(fist, Vector3(0.11, 0.035, 0.03), Vector3(0, 0.02, -0.065), brass)     # muşta
	_box(fist, Vector3(0.07, 0.07, 0.1), Vector3(0, -0.01, 0.1), skin)           # bilek
	_use_models()


## Gerçek modeller: gövde kameranın arkasında, göz kameraya oturur; revolver sağ ele bağlı.
func _use_models() -> void:
	var body := GladiatorModel.instantiate()
	if body == null:
		return
	var skel := GladiatorModel.skeleton_of(body)
	var src := GladiatorModel.player_of(body)
	if skel == null or src == null or skel.find_bone("hand_r") < 0:
		body.free()
		return
	_body = body
	body.rotation.y = PI                       # model +Z'ye bakıyor, kamera -Z'ye
	add_child(body)
	_no_shadow(body)
	src.stop()
	# kol başına filtreli kütüphaneler, ayrı oynatıcılar (aynı kemiğe iki oynatıcı yazmasın)
	var right := GladiatorModel.chain(skel, "clavicle_r")
	right.append_array(PackedStringArray(["spine_01", "spine_02", "spine_03"]))
	var left := GladiatorModel.chain(skel, "clavicle_l")
	# sağ elin parmakları yumruk pozundan: kabzayı kavrar (nişan animasyonunda el açık kalıyor)
	for f in ["index_01_r", "middle_01_r", "ring_01_r", "pinky_01_r", "thumb_01_r"]:
		for b in GladiatorModel.chain(skel, f):
			var at := right.find(b)
			if at >= 0:
				right.remove_at(at)
			left.append(b)
	_gun_ap = _arm_player(src, right, {"aim": "Pistol_Aim_Neutral", "shoot": "Pistol_Shoot", "reload": "Pistol_Reload"})
	_fist_ap = _arm_player(src, left, {"jab": "Punch_Jab"})
	_gun_ap.play("arm/aim")
	_gun_ap.seek(0.0, true)
	_fist_ap.play("arm/jab")
	_fist_ap.seek(0.0, true)
	_fist_ap.pause()                           # jab'ın ilk karesi = gard
	_gun_ap.animation_finished.connect(func(_n: StringName) -> void: _gun_ap.play("arm/aim", 0.1))
	_fist_ap.animation_finished.connect(func(_n: StringName) -> void:
		_fist_ap.speed_scale = 1.0
		_fist_ap.seek(0.0, true)
		_fist_ap.pause())
	for c in pistol.get_children() + fist.get_children():
		if c is MeshInstance3D:
			c.visible = false
	_calibrate.call_deferred(skel)


## Animasyon pozu iskelete uygulandıktan sonra: göz kameraya, silahlar sağ avuca (namlu ileri).
func _calibrate(skel: Skeleton3D) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(skel):
		return
	var body := _body
	# kafa gizlenir (kameranın içinden görünmesin), göz kameraya oturur
	var head := skel.find_bone("Head")
	skel.set_bone_pose_scale(head, Vector3.ONE * 0.001)
	var head_pos := _xf_of(skel) * skel.get_bone_global_pose(head).origin
	body.position -= head_pos + Basis(Vector3.UP, PI) * EYE
	# kolları omuz kemiğinden kaydır (gövde yerinde kalır, kamera gövdeye girmez)
	var to_skel := _xf_of(skel).basis.inverse()
	for c in ["clavicle_l", "clavicle_r"]:
		var bi := skel.find_bone(c)
		var parent_basis := skel.get_bone_global_pose(skel.get_bone_parent(bi)).basis
		skel.set_bone_pose_position(bi, skel.get_bone_pose_position(bi) + parent_basis.inverse() * (to_skel * ARM_SHIFT))
	# silahlar: nişan pozunda sağ avucun içine, namlu kameranın baktığı yöne
	var hand := skel.find_bone("hand_r")
	var att := BoneAttachment3D.new()
	att.bone_name = "hand_r"
	skel.add_child(att)
	var sx := _xf_of(skel)
	var palm := (sx * skel.get_bone_global_pose(hand).origin + sx * skel.get_bone_global_pose(skel.find_bone("middle_01_r")).origin) / 2.0
	var hand_xf := sx * skel.get_bone_global_pose(hand)
	var want := Transform3D(Basis(), palm + Vector3(0, 0.03, 0))
	remove_child(pistol)
	att.add_child(pistol)
	pistol.transform = hand_xf.affine_inverse() * want
	for id: String in WeaponDefs.ORDER:
		_add_gun(id)
	show_weapon(_shown)


## Bir silah modelini avuca yerleştirir: namlu -Z'ye, boyu "len", avuç arkadan "grip" oranında, alt kısım "drop" kadar aşağıda.
func _add_gun(id: String) -> void:
	var m: Dictionary = WeaponDefs.WEAPONS[id]["model"]
	if not ResourceLoader.exists(m["path"]):
		return
	var scene := load(m["path"]) as PackedScene
	if scene == null:
		return
	var holder := Node3D.new()
	holder.name = id
	pistol.add_child(holder)
	var gun := scene.instantiate() as Node3D
	var fwd: Vector3 = m["fwd"]
	gun.basis = Basis.looking_at(fwd, Vector3.UP).inverse()     # model namlusu -> -Z
	holder.add_child(gun)
	_no_shadow(gun)
	for mi in gun.find_children("*", "MeshInstance3D", true, false):
		if (m["hide"] as Array).has(String(mi.name)):
			(mi as MeshInstance3D).visible = false
	# sınırlar önceden ölçüldü (deri bağlı meshlerin AABB'si düğüm zincirinden doğru çıkmıyor)
	var box := AABB(gun.basis * Vector3(m["lo"]), Vector3.ZERO)
	for i in 8:
		var lo_v: Vector3 = m["lo"]
		var hi_v: Vector3 = m["hi"]
		box = box.expand(gun.basis * Vector3(hi_v.x if i & 1 else lo_v.x, hi_v.y if i & 2 else lo_v.y, hi_v.z if i & 4 else lo_v.z))
	var k := float(m["len"]) / maxf(box.size.z, 0.0001)
	gun.scale = Vector3.ONE * k
	gun.position = Vector3.ZERO
	var lo := box.position * k
	var hi := box.end * k
	var off := Vector3(-(lo.x + hi.x) / 2.0, -float(m["drop"]) - lo.y, float(m["grip"]) * float(m["len"]) - hi.z)
	gun.position = off
	var mz := Vector3((lo.x + hi.x) / 2.0, lo.y + (hi.y - lo.y) * float(m["muzzle_h"]), lo.z) + off
	var ap := GladiatorModel.player_of(gun)
	if ap:
		ap.stop()
	_guns[id] = {"node": holder, "muzzle": mz, "ap": ap, "model": m}
	holder.visible = false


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


## Elde gösterilen silahı değiştirir: kısa bir indir-kaldır hareketi.
func show_weapon(id: String) -> void:
	_shown = id
	for g: String in _guns:
		(_guns[g]["node"] as Node3D).visible = g == id
	if _guns.has(id):
		muzzle.position = _guns[id]["muzzle"]
	if is_inside_tree():
		pistol.rotation.x = -0.9
		create_tween().tween_property(pistol, "rotation:x", 0.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Elde olan silahın kendi animasyonu ("shoot" ya da "reload"), istenen süreye sığdırılarak.
func _gun_anim(kind: String, fit := 0.0) -> void:
	if not _guns.has(_shown):
		return
	var g: Dictionary = _guns[_shown]
	var ap: AnimationPlayer = g["ap"]
	var clip := _clip_name(ap, g["model"][kind])
	if clip == "":
		return
	var length := ap.get_animation(clip).length
	ap.stop()
	ap.play(clip, 0.0, length / fit if fit > 0.0 else 1.0)


func _arm_player(src: AnimationPlayer, bones: PackedStringArray, clips: Dictionary) -> AnimationPlayer:
	var lib := AnimationLibrary.new()
	for key: String in clips:
		if src.has_animation(clips[key]):
			lib.add_animation(key, GladiatorModel.filtered(src.get_animation(clips[key]), bones))
	var ap := AnimationPlayer.new()
	src.get_parent().add_child(ap)
	ap.root_node = ap.get_path_to(src.get_node(src.root_node))
	ap.add_animation_library("arm", lib)
	return ap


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


func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_x := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.rotation.x = rot_x
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func look_delta(d: Vector2) -> void:
	_sway += d * 0.0006


func update(dt: float, speed: float, on_floor: bool) -> void:
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, dt * 10.0))
	if on_floor and speed > 1.0:
		_bob_t += dt * speed * 0.9
	var bob := Vector3(sin(_bob_t) * 0.012, absf(cos(_bob_t)) * 0.014, 0) if on_floor else Vector3.ZERO
	position = Vector3(-_sway.x, _sway.y, 0).limit_length(0.06) + bob


func recoil() -> void:
	_flash.light_energy = 3.0
	_flash_quad.visible = true
	_flash_quad.rotation.z = randf() * TAU
	_flash_quad.scale = Vector3.ONE * randf_range(0.8, 1.3)
	get_tree().create_timer(0.035, true, false, true).timeout.connect(func() -> void: _flash_quad.visible = false)
	_gun_anim("shoot", minf(0.6, float(WeaponDefs.WEAPONS[_shown]["interval"]) * 0.9))
	if _gun_ap:
		_gun_ap.stop()
		_gun_ap.play("arm/shoot", 0.02)
		create_tween().tween_property(_flash, "light_energy", 0.0, 0.06)
		return
	var tw := create_tween()
	tw.tween_property(pistol, "position", _pistol_home + Vector3(0, 0.03, 0.07), 0.04)
	tw.parallel().tween_property(pistol, "rotation:x", 0.35, 0.04)
	tw.parallel().tween_property(_flash, "light_energy", 0.0, 0.06)
	tw.tween_property(pistol, "position", _pistol_home, 0.14).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(pistol, "rotation:x", 0.0, 0.14)


func reload_anim(t: float) -> void:
	_gun_anim("reload", t)
	if _gun_ap and _gun_ap.has_animation("arm/reload"):
		_gun_ap.play("arm/reload", 0.08, _gun_ap.get_animation("arm/reload").length / t)
		return
	var tw := create_tween()
	tw.tween_property(pistol, "rotation:z", 0.6, t * 0.3)
	tw.parallel().tween_property(pistol, "position:y", _pistol_home.y - 0.12, t * 0.3)
	tw.tween_interval(t * 0.4)
	tw.tween_property(pistol, "rotation:z", 0.0, t * 0.3)
	tw.parallel().tween_property(pistol, "position:y", _pistol_home.y, t * 0.3)


func punch_anim() -> void:
	if _fist_ap:
		_fist_ap.speed_scale = 1.6               # jab hızlı ve sert
		_fist_ap.play("arm/jab")
		_fist_ap.seek(0.0, true)
		return
	var tw := create_tween()
	tw.tween_property(fist, "position", _fist_home + Vector3(0.2, 0.13, -0.32), 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(fist, "position", _fist_home, 0.25).set_trans(Tween.TRANS_QUAD)
