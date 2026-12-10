class_name InputSetup
extends RefCounted
## Tuş haritası kodla kurulur (project.godot'yu sade tutmak için).

const KEYS := {
	"move_forward": [KEY_W], "move_back": [KEY_S], "move_left": [KEY_A], "move_right": [KEY_D],
	"jump": [KEY_SPACE], "dash": [KEY_SHIFT], "crouch": [KEY_CTRL, KEY_C],
	"kick": [KEY_Q], "parry": [KEY_F], "grenade": [KEY_G], "melee": [KEY_V], "reload": [KEY_R], "pause": [KEY_ESCAPE], "perf": [KEY_F3],
	"weapon_wheel": [KEY_TAB], "weapon_1": [KEY_1], "weapon_2": [KEY_2], "weapon_3": [KEY_3],
	"weapon_4": [KEY_4], "weapon_5": [KEY_5], "weapon_6": [KEY_6],
}
const WHEEL := {"weapon_next": MOUSE_BUTTON_WHEEL_DOWN, "weapon_prev": MOUSE_BUTTON_WHEEL_UP}


static func ensure() -> void:
	for action: String in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k: int in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k as Key
			InputMap.action_add_event(action, ev)
	for action: String in WHEEL:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var wb := InputEventMouseButton.new()
			wb.button_index = WHEEL[action]
			InputMap.action_add_event(action, wb)
	if not InputMap.has_action("grapple"):
		InputMap.add_action("grapple")
		var m5 := InputEventMouseButton.new()
		m5.button_index = MOUSE_BUTTON_XBUTTON2          # yan tuş (Mouse 5)
		InputMap.action_add_event("grapple", m5)
		var ek := InputEventKey.new()
		ek.physical_keycode = KEY_E                      # yan tuşu olmayan fare için
		InputMap.action_add_event("grapple", ek)
	if not InputMap.has_action("aim"):
		InputMap.add_action("aim")
		var rc := InputEventMouseButton.new()
		rc.button_index = MOUSE_BUTTON_RIGHT             # nişan alma: gez-arpacık / dürbün
		InputMap.action_add_event("aim", rc)
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("fire", click)
