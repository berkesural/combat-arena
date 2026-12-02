class_name InputSetup
extends RefCounted
## Tuş haritası kodla kurulur (project.godot'yu sade tutmak için).

const KEYS := {
	"move_forward": [KEY_W], "move_back": [KEY_S], "move_left": [KEY_A], "move_right": [KEY_D],
	"jump": [KEY_SPACE], "dash": [KEY_SHIFT], "crouch": [KEY_CTRL, KEY_C],
	"punch": [KEY_F], "reload": [KEY_R], "pause": [KEY_ESCAPE], "perf": [KEY_F3],
}


static func ensure() -> void:
	for action: String in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k: int in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	if not InputMap.has_action("grapple"):
		InputMap.add_action("grapple")
		var rc := InputEventMouseButton.new()
		rc.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("grapple", rc)
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("fire", click)
