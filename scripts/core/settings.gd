class_name Settings
extends RefCounted
## Oyuncu ayarları (statik): fare hassasiyeti, görüş açısı, ses, FPS göstergesi.
## user://settings.cfg dosyasına kaydedilir. (Autoload değil: testler autoload'suz derlenir.)

const PATH := "user://settings.cfg"

static var sensitivity := 0.5        # 0.1 - 2.0 (radyan/piksel çarpanı: 0.0044 * değer)
static var fov := 100.0              # 80 - 120
static var volume := 0.8             # 0 - 1
static var show_fps := true


static func mouse_scale() -> float:
	return 0.0044 * sensitivity


static func save(path := PATH) -> void:
	var c := ConfigFile.new()
	c.set_value("game", "sensitivity", sensitivity)
	c.set_value("game", "fov", fov)
	c.set_value("game", "volume", volume)
	c.set_value("game", "show_fps", show_fps)
	c.save(path)


static func load_cfg(path := PATH) -> void:
	var c := ConfigFile.new()
	if c.load(path) != OK:
		apply_volume()
		return
	sensitivity = c.get_value("game", "sensitivity", sensitivity)
	fov = c.get_value("game", "fov", fov)
	volume = c.get_value("game", "volume", volume)
	show_fps = c.get_value("game", "show_fps", show_fps)
	apply_volume()


static func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
