class_name GladiatorModel
extends RefCounted
## Quaternius Superhero erkek karakteri + aktarılmış animasyonlar (tools/bake_character.py).
## Hem kukla (üçüncü şahıs) hem birinci şahıs kollar bunu kullanır; LAN'da rakip de bu olacak.

const PATH := "res://assets/models/gladiator/gladiator.gltf"
## Üçüncü şahıs karakter (kukla, bot, LAN rakibi ve birinci şahıs bacaklar): PS1 gece görüşlü asker,
## animasyonlar gladyatörden aktarıldı (tools/bake_soldier.py).
const CHARACTER := "res://assets/models/soldier/soldier.gltf"
const LOOPS := ["Idle_Loop", "Pistol_Idle_Loop", "Pistol_Aim_Neutral", "Walk_Loop", "Jog_Fwd_Loop", "Sprint_Loop",
		"Jump_Loop", "Slide_Loop", "Idle_FoldArms_Loop", "M2M_Strafe_Left_Loop", "M2M_Strafe_Right_Loop",
		"M2M_Wall_Run_Loop", "M2M_Sprint_Loop", "M2M_Idle_Hurt_Loop",
		"MX_Fall_Loop", "MX_Hang_Loop", "MX_Run_Back_Loop", "MX_Strafe_Loop", "MX_Wall_Climb_Loop"]


## Modeli yükler (yoksa gladyatöre; o da yoksa null: oyun greybox görünüme düşer).
static func instantiate(path: String = PATH) -> Node3D:
	var scene: PackedScene = null
	if ResourceLoader.exists(path):
		scene = load(path) as PackedScene
	if scene == null and path != PATH:
		scene = load(PATH) as PackedScene
	if scene == null:
		return null
	var m := scene.instantiate() as Node3D
	var ap := player_of(m)
	if ap:
		for n: String in LOOPS:
			var real := clip(ap, n)
			if real != "":
				ap.get_animation(real).loop_mode = Animation.LOOP_LINEAR
	return m


## Godot içe aktarırken "_Loop" sonekini silip döngü yapıyor: iki adı da dener, yoksa "".
static func clip(ap: AnimationPlayer, n: String) -> String:
	if ap.has_animation(n):
		return n
	var short := n.trim_suffix("_Loop")
	return short if ap.has_animation(short) else ""


static func player_of(m: Node) -> AnimationPlayer:
	var found := m.find_children("*", "AnimationPlayer", true, false)
	return found[0] if not found.is_empty() else null


static func skeleton_of(m: Node) -> Skeleton3D:
	var found := m.find_children("*", "Skeleton3D", true, false)
	return found[0] if not found.is_empty() else null


## Sadece verilen kemiklerin izlerini içeren animasyon kopyası (kol başına ayrı oynatıcı için).
static func filtered(src: Animation, bones: PackedStringArray) -> Animation:
	var a := src.duplicate(true) as Animation
	for i in range(a.get_track_count() - 1, -1, -1):
		var path := String(a.track_get_path(i))
		var bone := path.get_slice(":", 1)
		if not bones.has(bone):
			a.remove_track(i)
	return a


## Bir kemik ve tüm alt kemiklerinin adları.
static func chain(skel: Skeleton3D, root_bone: String) -> PackedStringArray:
	var out := PackedStringArray()
	var stack := [skel.find_bone(root_bone)]
	while not stack.is_empty():
		var b: int = stack.pop_back()
		if b < 0:
			continue
		out.append(skel.get_bone_name(b))
		for c in skel.get_bone_children(b):
			stack.append(c)
	return out
