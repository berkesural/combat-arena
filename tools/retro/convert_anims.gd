extends SceneTree
## Kullanım: paketin kendisi (RetroWeaponsPack) boş bir Godot projesinde res://rw/ altına kopyalanır, içe aktarılır,
## sonra: godot --headless --path <proje> --script res://convert_anims.gd -> res://out/*.res (assets/models/retro/anims/).
## RetroWeaponsPack FBX animasyonlarını sıkı AnimationLibrary .res dosyalarına çevirir.
## Kol kliplerinde anahtarı olmayan kemikler (parmaklar, hand_item) o klibin kendi iskelet dinlenmesinden
## sabit izle doldurulur: paket parmak tutuşunu ve silah soketini her klibin dinlenme pozunda saklıyor.
const OUT := "res://out/"
const ARM_CLIPS := {"idle": "Cycles/FP_Arms_%s_Breathing", "idle_aim": "Cycles/FP_Arms_%s_Breathing_Aiming",
	"walk": "Cycles/FP_Arms_%s_Walk", "walk_aim": "Cycles/FP_Arms_%s_Walk_Aiming", "run": "Cycles/FP_Arms_%s_Run",
	"fire": "OneTimeAnimations/FP_Arms_%s_Fire", "fire_aim": "OneTimeAnimations/FP_Arms_%s_Fire_Aiming",
	"aim_in": "TransitionAnimations/FP_Arms_%s_AimStart", "aim_out": "TransitionAnimations/FP_Arms_%s_AimEnd",
	"draw": "TransitionAnimations/FP_Arms_%s_Draw", "hide": "TransitionAnimations/FP_Arms_%s_Hide"}
const LOOP := ["idle", "idle_aim", "walk", "walk_aim", "run"]

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for g: String in ["Pistol_01", "SMG_01", "Shotgun_01", "Rifle_01"]:
		var clips := ARM_CLIPS.duplicate()
		clips["interact"] = "OneTimeAnimations/FP_Arms_%s_" + ("Interaction" if g == "Shotgun_01" else "Interact")
		if g == "Shotgun_01":
			clips["reload_start"] = "OneTimeAnimations/FP_Arms_%s_ReloadStart"
			clips["reload_step"] = "OneTimeAnimations/FP_Arms_%s_ReloadStep"
			clips["reload_end"] = "OneTimeAnimations/FP_Arms_%s_ReloadEnd"
		else:
			clips["reload"] = "OneTimeAnimations/FP_Arms_%s_Reload"
		var lib := AnimationLibrary.new()
		for k: String in clips:
			var p: String = "res://rw/FP_Arms/FBX_Files/Animations/%s_Animations/" % g + (String(clips[k]) % g) + ".fbx"
			var a := _arm_clip(p)
			if a == null:
				print("MISSING ", p); continue
			if k in LOOP: a.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(k, a)
		ResourceSaver.save(lib, OUT + g + "_arms.res", ResourceSaver.FLAG_COMPRESS)
		var glib := AnimationLibrary.new()
		var fd := "FbxFiles" if g in ["Pistol_01", "Shotgun_01"] else "Fbx_Files"
		for f: String in DirAccess.get_files_at("res://rw/Guns/%s/%s/Animations" % [g, fd]):
			if not f.ends_with(".fbx"): continue
			var key := f.get_basename().trim_prefix(g + "_").to_snake_case()
			var s: Node = (load("res://rw/Guns/%s/%s/Animations/%s" % [g, fd, f]) as PackedScene).instantiate()
			var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
			var a: Animation = ap.get_animation(ap.get_animation_list()[0]).duplicate(true)
			_trim(a)
			glib.add_animation(key, a)
			s.free()
		ResourceSaver.save(glib, OUT + g + "_gun.res", ResourceSaver.FLAG_COMPRESS)
		print(g, " arms=", lib.get_animation_list(), " gun=", glib.get_animation_list())
	quit()

func _arm_clip(p: String) -> Animation:
	if not ResourceLoader.exists(p): return null
	var s: Node = (load(p) as PackedScene).instantiate()
	var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
	var a: Animation = ap.get_animation(ap.get_animation_list()[0]).duplicate(true)
	var has := {}
	for i in a.get_track_count():
		has[String(a.track_get_path(i)) + "#" + str(a.track_get_type(i))] = true
	var base := String(s.get_path_to(sk))
	for b in sk.get_bone_count():
		var bn := sk.get_bone_name(b)
		var path := base + ":" + bn
		var rest := sk.get_bone_rest(b)
		for t: int in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]:
			if has.has(path + "#" + str(t)): continue
			var ti := a.add_track(t)
			a.track_set_path(ti, NodePath(path))
			if t == Animation.TYPE_POSITION_3D: a.position_track_insert_key(ti, 0.0, rest.origin)
			else: a.rotation_track_insert_key(ti, 0.0, rest.basis.get_rotation_quaternion())
	_trim(a)
	s.free()
	return a

## Değişmeyen anahtarları at (varsayılan hata payları). Dikkat: üçüncü parametre ondalık hassasiyetidir
## (tamsayı); 0.01 vermek onu 0'a çevirip bütün hareketi siliyordu (Pre-Alpha 16'daki donuk kollar).
func _trim(a: Animation) -> void:
	a.optimize()
