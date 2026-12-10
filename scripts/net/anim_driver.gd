class_name AnimDriver
extends RefCounted
## Üçüncü şahıs karakter animasyonu (rakip oyuncu ve bot ortak):
## - klip seçimi RemotePlayer.choose_clip kuralıyla, yön değişiminde histerezis (sınırda titremez),
## - yürüme/koşu kliplerinin hızı gerçek yatay hıza bağlı (ayak kayması azalır),
## - inişte düşüş hızına göre hafif / sert iniş klibi, kısa süre (koşarken daha kısa),
## - kancalıyken kollar ipte (asılma pozu).
## setup() ile AnimationTree kurulur: yürüme/koşu BlendSpace2D (yöne ve hıza göre karışım, histerezise gerek
## kalmaz), diğer hareketler bir Transition düğümüyle 0.15 sn çapraz geçişli, üst gövdede ateş ve doldurma
## katmanı (OneShot, sadece omurgadan yukarı kemikler). Ağaç kurulamazsa eski AnimationPlayer yolu çalışır.

const LOCO_REF := {"Walk_Loop": 3.5, "Jog_Fwd_Loop": 10.0, "Sprint_Loop": 17.0, "M2M_Strafe_Left_Loop": 10.0,
	"M2M_Strafe_Right_Loop": 10.0, "MX_Run_Back_Loop": 8.0}
const HYST_DEG := 15.0           # yön sektörü değişmesi için sınırı bu kadar aşmak gerekir
const LAND_SOFT := 9.0           # bu düşüş hızının üstünde iniş klibi
const LAND_HARD := 18.0          # bu hızın üstünde sert iniş

var cur := ""
var _was_floor := true
var _air_vy := 0.0
var _land_t := 0.0
var _land_clip := ""


## Yön sektörü: 0 ileri, 1 sağ, -1 sol, 2 geri. prev sektörü sınırda HYST_DEG kadar korunur.
static func sector(local: Vector3, prev: int) -> int:
	var a := rad_to_deg(atan2(local.x, -local.z))      # 0: ileri, +90: sağ
	var bounds := {0: [-50.0, 50.0], 1: [50.0, 130.0], -1: [-130.0, -50.0]}
	if bounds.has(prev):
		var b: Array = bounds[prev]
		if a > b[0] - HYST_DEG and a < b[1] + HYST_DEG:
			return prev
	elif prev == 2 and absf(a) > 130.0 - HYST_DEG:
		return 2
	if absf(a) <= 50.0:
		return 0
	if absf(a) >= 130.0:
		return 2
	return 1 if a > 0.0 else -1


## İniş klibi: düşüş hızına göre ("" = klip yok).
static func landing_clip(fall_speed: float) -> String:
	if fall_speed >= LAND_HARD:
		return "MX_Land"
	if fall_speed >= LAND_SOFT:
		return "Jump_Land"
	return ""


## Kliplerin oynatma hızı çarpanı: yürüme/koşu gerçek hıza göre.
static func loco_scale(clip: String, speed: float) -> float:
	if not LOCO_REF.has(clip):
		return 1.0
	return clampf(speed / float(LOCO_REF[clip]), 0.6, 1.6)


var _sector := 0
var tree: AnimationTree
var _states := {}                 # Transition girişindeki adlar
var _cur_state := ""
var _hit_anim: AnimationNodeAnimation
var _hit_head := ""
var _hit_chest := ""

const ACTIONS := ["MX_Slide", "MX_Fall_Loop", "Jump_Loop", "MX_Hang_Loop", "MX_Climb_Up", "MX_Wall_Climb_Loop",
	"M2M_Wall_Run_Loop", "M2M_Kick_Front", "MX_Flying_Kick", "MX_Shovel_Swing", "M2M_Death", "Jump_Land", "MX_Land"]
## BlendSpace2D noktaları: (sağ, ileri) koşu hızına (12 m/s) göre.
const LOCO_POINTS := {"Idle_Loop": Vector2(0, 0), "Walk_Loop": Vector2(0, 0.3), "Jog_Fwd_Loop": Vector2(0, 1.0),
	"Sprint_Loop": Vector2(0, 1.6), "MX_Run_Back_Loop": Vector2(0, -1.0), "M2M_Strafe_Right_Loop": Vector2(1.0, 0),
	"M2M_Strafe_Left_Loop": Vector2(-1.0, 0)}
const LOCO_REF_SPEED := 12.0


## Modelin altına AnimationTree kurar. Klipler eksikse kurmaz (false).
func setup(model: Node, ap: AnimationPlayer) -> bool:
	if ap == null or model == null:
		return false
	var root := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace2D.new()
	loco.min_space = Vector2(-1.2, -1.2)
	loco.max_space = Vector2(1.2, 1.8)
	for n: String in LOCO_POINTS:
		var c := GladiatorModel.clip(ap, n)
		if c == "":
			return false
		var an := AnimationNodeAnimation.new()
		an.animation = c
		loco.add_blend_point(an, LOCO_POINTS[n], -1, StringName(n))
	root.add_node("loco", loco)
	root.add_node("loco_speed", AnimationNodeTimeScale.new())
	root.connect_node("loco_speed", 0, "loco")
	var trans := AnimationNodeTransition.new()
	trans.xfade_time = 0.15
	trans.add_input("loco")
	root.add_node("state", trans)
	root.connect_node("state", 0, "loco_speed")
	var i := 1
	for n: String in ACTIONS:
		var c := GladiatorModel.clip(ap, n)
		if c == "":
			continue
		var sub := AnimationNodeBlendTree.new()
		var an := AnimationNodeAnimation.new()
		an.animation = c
		var tune: Array = RemotePlayer.CLIP_TUNE.get(c, [1.0, 0.0])
		var ln := ap.get_animation(c).length
		if c == "MX_Slide":
			# kayış bölümü (%34-%52) döngüde: kayma bitene kadar ayağa kalkmaz
			an.use_custom_timeline = true
			an.start_offset = ln * 0.34
			an.timeline_length = ln * 0.18
			an.stretch_time_scale = false
			an.loop_mode = Animation.LOOP_PINGPONG
		elif float(tune[1]) > 0.0:
			an.use_custom_timeline = true
			an.start_offset = ln * float(tune[1])
			an.timeline_length = ln * (1.0 - float(tune[1]))
			an.stretch_time_scale = false
		sub.add_node("a", an)
		var ts := AnimationNodeTimeScale.new()
		sub.add_node("ts", ts)
		sub.connect_node("ts", 0, "a")
		sub.connect_node("output", 0, "ts")
		trans.add_input(c)
		root.add_node("act_" + str(i), sub)
		root.connect_node("state", i, "act_" + str(i))
		_states[c] = float(tune[0])
		i += 1
	# üst gövde katmanı: ateş ve doldurma
	var fire_os := AnimationNodeOneShot.new()
	fire_os.fadein_time = 0.04
	fire_os.fadeout_time = 0.12
	var reload_os := AnimationNodeOneShot.new()
	reload_os.fadein_time = 0.12
	reload_os.fadeout_time = 0.2
	root.add_node("fire", fire_os)
	root.add_node("reload", reload_os)
	var fa := AnimationNodeAnimation.new()
	fa.animation = GladiatorModel.clip(ap, "M2M_Pistol_Fire")
	var ra := AnimationNodeAnimation.new()
	ra.animation = GladiatorModel.clip(ap, "Pistol_Reload")
	root.add_node("fire_anim", fa)
	root.add_node("reload_anim", ra)
	root.connect_node("fire", 0, "state")
	root.connect_node("fire", 1, "fire_anim")
	root.connect_node("reload", 0, "fire")
	root.connect_node("reload", 1, "reload_anim")
	# vurulma tepkisi (üst gövde): göğüs ya da baş
	var hit_os := AnimationNodeOneShot.new()
	hit_os.fadein_time = 0.03
	hit_os.fadeout_time = 0.15
	root.add_node("hit", hit_os)
	_hit_anim = AnimationNodeAnimation.new()
	_hit_anim.animation = GladiatorModel.clip(ap, "Hit_Chest")
	root.add_node("hit_anim", _hit_anim)
	root.connect_node("hit", 0, "reload")
	root.connect_node("hit", 1, "hit_anim")
	root.connect_node("output", 0, "hit")
	tree = AnimationTree.new()
	tree.tree_root = root
	model.add_child(tree)
	tree.anim_player = tree.get_path_to(ap)
	_filter_upper(ap, fire_os)
	_filter_upper(ap, reload_os)
	_filter_upper(ap, hit_os)
	_hit_head = GladiatorModel.clip(ap, "Hit_Head")
	_hit_chest = _hit_anim.animation
	for c: String in _states:
		_set_state_speed(c, float(_states[c]))
	tree.active = true
	return true


func _set_state_speed(clip: String, scale: float) -> void:
	var i := 1
	for c: String in _states:
		if c == clip:
			tree.set("parameters/act_%d/ts/scale" % i, scale)
			return
		i += 1


## Üst gövde süzgeci: omurganın ilk kemiğinden yukarısı (kollar, baş).
func _filter_upper(ap: AnimationPlayer, node: AnimationNode) -> void:
	var sk := GladiatorModel.skeleton_of(ap.get_parent())
	if sk == null:
		return
	var spine := -1
	for b in sk.get_bone_count():
		if sk.get_bone_name(b).to_lower().contains("spine"):
			spine = b
			break
	if spine < 0:
		return
	var base: Node = ap.get_node(ap.root_node)
	var path := str(base.get_path_to(sk))
	node.filter_enabled = true
	var stack := [spine]
	while not stack.is_empty():
		var b: int = stack.pop_back()
		node.set_filter_path(NodePath(path + ":" + sk.get_bone_name(b)), true)
		for ch in sk.get_bone_children(b):
			stack.append(ch)


func fire() -> void:
	if tree:
		tree.set("parameters/fire/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func hit(part: String) -> void:
	if tree and _hit_anim:
		_hit_anim.animation = _hit_head if part == "head" and _hit_head != "" else _hit_chest
		tree.set("parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func reload() -> void:
	if tree:
		tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func update(ap: AnimationPlayer, local: Vector3, vy: float, flags: int, dead: bool, dt: float) -> void:
	if ap == null:
		return
	var on_floor := (flags & RemotePlayer.F_FLOOR) != 0
	var speed := local.length()
	if not on_floor:
		_air_vy = minf(_air_vy, vy)
	elif not _was_floor:
		_land_clip = landing_clip(-_air_vy)
		_land_t = (0.35 if -_air_vy >= LAND_HARD else 0.22) * (0.5 if speed > 6.0 else 1.0)
		_air_vy = 0.0
	_was_floor = on_floor
	_land_t = maxf(0.0, _land_t - dt)
	var want := RemotePlayer.choose_clip(local, vy, flags, dead)
	# yön histerezisi: yerdeki yön kliplerinde sektör sınırda titremesin
	if speed > 2.0 and on_floor and not (flags & (RemotePlayer.F_SLIDE | RemotePlayer.F_KICK | RemotePlayer.F_SWING)):
		_sector = sector(local, _sector)
		if _sector == 2:
			want = "MX_Run_Back_Loop"
		elif _sector != 0:
			want = "M2M_Strafe_Right_Loop" if _sector > 0 else "M2M_Strafe_Left_Loop"
		elif speed > 14.0:
			want = "Sprint_Loop"
		elif speed < 4.0:
			want = "Walk_Loop"
		else:
			want = "Jog_Fwd_Loop"
	if flags & RemotePlayer.F_HOOK and not dead:
		want = "MX_Hang_Loop"
	if _land_t > 0.0 and _land_clip != "" and on_floor and not dead and want in ["Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Sprint_Loop"]:
		want = _land_clip
	if tree:
		_drive_tree(ap, want, local)
		return
	cur = RemotePlayer.drive_anim(ap, want, cur)
	ap.speed_scale = loco_scale(cur, speed)


## Ağaç sürüşü: yürüme/koşu kliplerinin hepsi "loco" karışımına gider; diğerleri kendi girişine.
func _drive_tree(ap: AnimationPlayer, want: String, local: Vector3) -> void:
	var c := GladiatorModel.clip(ap, want)
	var state := "loco"
	if c != "" and _states.has(c):
		state = c
	elif want.begins_with("MX_") and not LOCO_POINTS.has(want) and _states.has("Jump_Loop"):
		state = "Jump_Loop"
	if state != _cur_state:
		_cur_state = state
		tree.set("parameters/state/transition_request", state)
	cur = state
	var bp := Vector2(local.x, -local.z) / LOCO_REF_SPEED
	tree.set("parameters/loco/blend_position", bp.limit_length(1.8))
	# koşu kliplerinin hızı: karışımın temsil ettiği hıza göre (yavaşta yürüme referansı)
	var spd := local.length()
	var ref := lerpf(3.5, 10.0, smoothstep(0.25, 0.9, bp.length()))
	tree.set("parameters/loco_speed/scale", clampf(spd / ref, 0.6, 1.6) if spd > 0.5 else 1.0)
