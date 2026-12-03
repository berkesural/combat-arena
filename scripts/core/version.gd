class_name Version
extends RefCounted
## Oyun sürümü: project.godot'taki application/config/version ve version_label'dan.
## Her yayında ikisi de artırılır (Pre-Alpha N  ->  v0.N.x).


static func number() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


static func label() -> String:
	return str(ProjectSettings.get_setting("application/config/version_label", "Pre-Alpha"))


## Ekranda gösterilen tam metin, ör. "Pre-Alpha 5 · v0.5.0".
static func text() -> String:
	return "%s · v%s" % [label(), number()]
