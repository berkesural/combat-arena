extends SceneTree
## Birinci şahıs kol kliplerini kare kare çizer (inceleme): build/vm/<silah>_<klip>_<i>.png
## xvfb-run godot --path . --script res://tools/retro/review_clips.gd
const CLIPS := {"luger": ["reload"], "smg": ["reload"], "shotgun": ["reload_step", "reload_end"], "rifle": ["reload"]}
const N := 8
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/vm"))
	await process_frame
	var w := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.35, 0.37, 0.4)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.6, 0.6)
	w.environment = env
	root.add_child(w)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.02
	root.add_child(cam)
	var vm: Viewmodel = Viewmodel.new()
	cam.add_child(vm)
	await process_frame
	vm.set_process(false)
	for id: String in CLIPS:
		vm.show_weapon(id)
		await process_frame
		var gd: Dictionary = vm._guns[id]
		var gap: AnimationPlayer = gd["ap"]
		for clip: String in CLIPS[id]:
			var full: String = vm._rig + "/" + clip
			if not vm._ap.has_animation(full):
				print("NO ", full); continue
			var ln: float = vm._ap.get_animation(full).length
			var gclip := clip
			for i in N:
				var t := ln * float(i) / float(N - 1) * 0.999
				vm._ap.play(full, 0.0, 0.0)
				vm._ap.seek(t, true)
				if gap.has_animation(gclip):
					gap.play(gclip, 0.0, 0.0)
					gap.seek(minf(t, gap.get_animation(gclip).length), true)
				vm._camera_bone()
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				img.resize(320, 180)
				img.save_png("res://build/vm/%s_%s_%d.png" % [id, clip, i])
	quit()
