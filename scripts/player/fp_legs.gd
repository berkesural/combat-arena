class_name FpLegs
extends Node3D
## Birinci şahısta oyuncunun kendi bacakları (Nullhusk gibi): aşağı bakınca, kayarken ve tekme atarken görünür.
## Gladyatör modelinin göğüsten yukarısı gizlenir (kollar ayrıca görünüm modelinde), bacaklar harekete göre oynar.

const BACK := 0.3              # gövde kameranın biraz arkasında: aşağı bakınca bacaklar görünür, göğüs görünmez
const KICK_TIME := 0.42

var _model: Node3D
var _skel: Skeleton3D
var _ap: AnimationPlayer
var _hide_bone := -1
var _cur := ""
var _kick_t := 0.0
var _clips := {}


func _ready() -> void:
	_model = GladiatorModel.instantiate(GladiatorModel.CHARACTER)
	if _model == null:
		return
	_skel = GladiatorModel.skeleton_of(_model)
	_ap = GladiatorModel.player_of(_model)
	if _skel == null or _ap == null:
		_model.free()
		_model = null
		return
	add_child(_model)
	_model.rotation.y = PI                       # model +Z'ye bakar; oyuncunun önü -Z
	_model.position.z = BACK
	_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_hide_bone = _skel.find_bone("Spine")         # göğüsten yukarısı (kollar ayrıca görünüm modelinde)
	if _hide_bone < 0:
		_hide_bone = _skel.find_bone("spine_02")
	for n: String in ["Idle_Loop", "Jog_Fwd_Loop", "Sprint_Loop", "Jump_Loop", "Slide_Loop", "M2M_Strafe_Left_Loop",
			"M2M_Strafe_Right_Loop", "M2M_Kick_Front", "Walk_Loop"]:
		_clips[n] = GladiatorModel.clip(_ap, n)
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 2.0


## Tekme: bacak öne kalkar (birkaç kare görünür).
func kick() -> void:
	_kick_t = KICK_TIME
	_play("M2M_Kick_Front", 0.03, 1.5, true)
	if _ap and _cur != "":
		_ap.seek(0.22, true)              # kurulma kısmı atlanır: ayak hemen öne fırlar (tepe ~0.15 sn)


## Her kare: oyuncunun yerel hızı ve durumu. Bacak animasyonu buna göre seçilir.
func drive(dt: float, local_vel: Vector3, on_floor: bool, sliding: bool, wall_sliding: bool) -> void:
	if _model == null:
		return
	_kick_t = maxf(0.0, _kick_t - dt)
	if _kick_t <= 0.0:
		var h := Vector2(local_vel.x, -local_vel.z)
		var spd := h.length()
		if sliding:
			_play("Slide_Loop", 0.12)
		elif not on_floor or wall_sliding:
			_play("Jump_Loop", 0.15)
		elif spd < 0.8:
			_play("Idle_Loop", 0.2)
		elif absf(h.x) > absf(h.y) * 1.3:
			_play("M2M_Strafe_Right_Loop" if h.x > 0.0 else "M2M_Strafe_Left_Loop", 0.15, clampf(spd / 6.0, 0.6, 1.8))
		else:
			var run := spd > 8.0
			_play("Sprint_Loop" if run else "Jog_Fwd_Loop", 0.15,
					clampf(spd / (12.0 if run else 6.0), 0.6, 1.8) * (1.0 if h.y >= -0.1 else -1.0))
	_ap.advance(dt)
	if _hide_bone >= 0:
		_skel.set_bone_pose_scale(_hide_bone, Vector3.ONE * 0.001)


func _play(n: String, blend: float, speed := 1.0, restart := false) -> void:
	var real: String = _clips.get(n, "")
	if real == "":
		return
	if real == _cur and not restart:
		_ap.speed_scale = speed
		return
	_cur = real
	_ap.speed_scale = speed
	_ap.play(real, blend)
