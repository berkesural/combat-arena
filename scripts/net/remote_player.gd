class_name RemotePlayer
extends StaticBody3D
## Ağdaki rakip: gelen durum paketleri arasında 100 ms geriden yumuşak geçişle (interpolasyon) çizilir.
## Gladyatör modeli hıza ve duruma göre animasyon oynar; kanca ipi de görünür.
## Gövde/kafa çarpışma şekilleri yerel mermi izi ve yumruk hissi içindir: hasara sunucu karar verir.

const INTERP := 0.1
const HEAD_Y := 1.66
const HEAD_R := 0.2
const BODY_R := 0.38
const BODY_LO := 0.35
const BODY_HI := 1.45

# durum bayrakları (NetSession.flags_of ile aynı)
const F_FLOOR := 1
const F_SLIDE := 2
const F_HOOK := 4
const F_HANG := 8
const F_DEAD := 16
const F_KICK := 32         # tekme atıyor
const F_WALL := 64         # duvarda kayıyor
const F_SWING := 128       # kürek savuruyor
const F_CLIMB := 256       # duvara koşup tırmanıyor
const F_MANTLE := 512      # kenara çekiliyor
## Mixamo kliplerinin oyundaki hızı ve başlangıç noktası (klip uzunluğunun oranı): [hız, başlangıç]
const CLIP_TUNE := {"MX_Shovel_Swing": [3.0, 0.18], "MX_Climb_Up": [3.2, 0.55], "MX_Flying_Kick": [1.6, 0.2],
		"MX_Slide": [1.2, 0.1], "MX_Wall_Climb_Loop": [1.4, 0.0], "MX_Run_Back_Loop": [1.2, 0.0]}

var peer_id := 0
var nick := ""
var dead := false
var _buf: Array = []                # [zaman, konum, hız, yaw, bayrak, kanca noktası]
var _model: Node3D
var _anim: AnimationPlayer
var _driver := AnimDriver.new()
var _label: Label3D
var _rope: GrappleRope


func _ready() -> void:
	collision_layer = Dummy.LAYER
	collision_mask = 0
	add_to_group("aim_target")
	var body := CapsuleShape3D.new()
	body.radius = BODY_R
	body.height = (BODY_HI - BODY_LO) + BODY_R * 2.0
	_add_shape("body", body, Vector3(0, (BODY_LO + BODY_HI) / 2.0, 0))
	var head := SphereShape3D.new()
	head.radius = HEAD_R
	_add_shape("head", head, Vector3(0, HEAD_Y, 0))
	_model = GladiatorModel.instantiate(GladiatorModel.CHARACTER)
	if _model:
		_model.rotation.y = PI                 # model +Z'ye bakar; oyuncunun önü -Z
		add_child(_model)
		var rim := ShaderMaterial.new()
		rim.shader = load("res://assets/shaders/rival_rim.gdshader")
		for mi in _model.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).layers = 2  # ateş çanağı gölgelerini her kare kirletmesin
			(mi as MeshInstance3D).material_overlay = rim     # karanlıkta seçilen kırmızı kenar
		_anim = GladiatorModel.player_of(_model)
		_driver.setup(_model, _anim)
	_label = Label3D.new()
	_label.position = Vector3(0, 2.15, 0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = false
	_label.font_size = 40
	_label.outline_size = 10
	_label.modulate = Color(1.0, 0.85, 0.7)
	_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label.text = nick
	add_child(_label)
	_rope = GrappleRope.new()
	add_child(_rope)


func _add_shape(part: String, shape: Shape3D, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	cs.set_meta("part", part)
	add_child(cs)


func set_nick(n: String) -> void:
	nick = n
	if _label:
		_label.text = n


## Yeni durum paketi (alış zamanıyla).
func push(pos: Vector3, vel: Vector3, yaw: float, flags: int, hook: Vector3) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _buf.is_empty():
		global_position = pos
		rotation.y = yaw
	_buf.append([now, pos, vel, yaw, flags, hook])
	while _buf.size() > 2 and now - float(_buf[0][0]) > 1.0:
		_buf.pop_front()


## Zamanda iki paket arasında doğrusal geçiş (yaw: en kısa açı). Testlerde de kullanılır.
static func sample(buf: Array, t: float) -> Array:
	if buf.is_empty():
		return []
	if t <= float(buf[0][0]):
		return buf[0]
	for i in range(buf.size() - 1):
		var a: Array = buf[i]
		var b: Array = buf[i + 1]
		if t <= float(b[0]):
			var f := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-4)
			return [t, (a[1] as Vector3).lerp(b[1], f), (a[2] as Vector3).lerp(b[2], f), lerp_angle(a[3], b[3], f), b[4], b[5]]
	return buf[buf.size() - 1]


func _process(dt: float) -> void:
	var s := sample(_buf, Time.get_ticks_msec() / 1000.0 - INTERP)
	if s.is_empty():
		return
	global_position = s[1]
	rotation.y = s[3]
	var flags: int = s[4]
	_animate(s[2], flags)
	if flags & F_HOOK and not dead:
		var hand := global_transform * Vector3(0.3, 1.45, -0.3)
		_rope.draw(hand, s[5], 0.0, get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else hand, dt)
	else:
		_rope.hide_rope()


func _animate(vel: Vector3, flags: int) -> void:
	if _anim == null:
		return
	var local := global_transform.basis.inverse() * Vector3(vel.x, 0, vel.z)
	_driver.update(_anim, local, vel.y, flags, dead, get_process_delta_time())


## İstenen klibe geçer (gerekirse), oynayan klibin adını döner.
static func drive_anim(ap: AnimationPlayer, want: String, cur: String) -> String:
	var clip := GladiatorModel.clip(ap, want)
	if clip == "" and want.begins_with("MX_"):
		clip = GladiatorModel.clip(ap, "Jump_Loop")      # eski model: yeni klip yoksa
	if clip != "" and clip != cur:
		cur = clip
		play_tuned(ap, clip, 0.15)
	# kayma klibi: kayış bölümünde (klibin %34-%52'si) kal, kayma bitene kadar ayağa kalkmasın
	if cur == "MX_Slide" and ap.current_animation == "MX_Slide":
		var ln := ap.get_animation("MX_Slide").length
		if ap.current_animation_position > ln * 0.52:
			ap.seek(ln * 0.34, false)
	return cur


## Hareket durumuna göre klip (rakip oyuncu ve bot aynı kuralı kullanır). local: gövdeye göre yatay hız.
static func choose_clip(local: Vector3, vy: float, flags: int, is_dead: bool) -> String:
	var speed := local.length()
	if is_dead:
		return "M2M_Death"
	if flags & F_KICK:
		return "M2M_Kick_Front" if flags & F_FLOOR else "MX_Flying_Kick"
	if flags & F_SWING:
		return "MX_Shovel_Swing"
	if flags & F_MANTLE:
		return "MX_Climb_Up"
	if flags & F_CLIMB:
		return "MX_Wall_Climb_Loop"
	if flags & F_WALL:
		return "M2M_Wall_Run_Loop"
	if flags & F_HANG:
		return "MX_Hang_Loop"
	if flags & F_HOOK or not (flags & F_FLOOR):
		return "MX_Fall_Loop" if vy < -4.0 else "Jump_Loop"
	if flags & F_SLIDE:
		return "MX_Slide"
	if speed > 2.0 and local.z > absf(local.x):
		return "MX_Run_Back_Loop"
	if speed > 2.0 and absf(local.x) > absf(local.z) * 1.3:
		return "M2M_Strafe_Right_Loop" if local.x > 0 else "M2M_Strafe_Left_Loop"
	if speed > 14.0:
		return "Sprint_Loop"
	if speed > 2.0:
		return "Jog_Fwd_Loop"
	return "Idle_Loop"


## Klibi oyundaki hızı ve başlangıç noktasıyla oynatır (Mixamo klipleri oyun temposundan yavaş).
static func play_tuned(ap: AnimationPlayer, clip: String, blend: float) -> void:
	var tune: Array = CLIP_TUNE.get(clip, [1.0, 0.0])
	ap.play(clip, blend, float(tune[0]))
	if float(tune[1]) > 0.0:
		ap.seek(ap.get_animation(clip).length * float(tune[1]), false)


func die() -> void:
	dead = true
	collision_layer = 0


func revive() -> void:
	dead = false
	collision_layer = Dummy.LAYER
	_buf.clear()


## Yerel isabet hissi (mermi izi, kıvılcım) için; hasara sunucu karar verir.
func take_hit(_d: DamageInfo) -> void:
	pass


func part_for_shape(shape_idx: int) -> String:
	var owner_id := shape_find_owner(shape_idx)
	var node := shape_owner_get_owner(owner_id) as Node
	return node.get_meta("part", "body") if node else "body"


func aim_point() -> Vector3:
	return global_position + Vector3(0, 1.2, 0)
