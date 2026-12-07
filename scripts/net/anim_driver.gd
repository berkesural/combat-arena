class_name AnimDriver
extends RefCounted
## Üçüncü şahıs karakter animasyonu (rakip oyuncu ve bot ortak):
## - klip seçimi RemotePlayer.choose_clip kuralıyla, yön değişiminde histerezis (sınırda titremez),
## - yürüme/koşu kliplerinin hızı gerçek yatay hıza bağlı (ayak kayması azalır),
## - inişte düşüş hızına göre hafif / sert iniş klibi, kısa süre (koşarken daha kısa),
## - kancalıyken kollar ipte (asılma pozu).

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
	cur = RemotePlayer.drive_anim(ap, want, cur)
	ap.speed_scale = loco_scale(cur, speed)
