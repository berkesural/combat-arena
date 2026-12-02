class_name Settings
extends RefCounted
## Oyuncu ayarları (statik): fare hassasiyeti, görüş açısı, ses, FPS göstergesi.
## user://settings.cfg dosyasına kaydedilir. (Autoload değil: testler autoload'suz derlenir.)

const PATH := "user://settings.cfg"

static var sensitivity := 0.5        # 0.1 - 2.0 (radyan/piksel çarpanı: 0.0044 * değer)
static var fov := 100.0              # 80 - 120
static var volume := 0.8             # 0 - 1
static var show_fps := true
static var quality := 1                # 0 Low, 1 High (varsayılan), 2 Ultra
const QUALITY_NAMES := ["Low", "High", "Ultra"]


static func mouse_scale() -> float:
	return 0.0044 * sensitivity


static func save(path := PATH) -> void:
	var c := ConfigFile.new()
	c.set_value("game", "sensitivity", sensitivity)
	c.set_value("game", "fov", fov)
	c.set_value("game", "volume", volume)
	c.set_value("game", "show_fps", show_fps)
	c.set_value("game", "quality", quality)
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
	quality = clampi(c.get_value("game", "quality", quality), 0, 2)
	apply_volume()


## Grafik kalitesi. Low: en hızlı (çözünürlük %67 + FSR, gölgesiz ateş, efektler kapalı).
## High: dengeli (çözünürlük %85 + FSR, hacimsel sis, SSAO, ateş gölgeleri). Ultra: tam çözünürlük,
## global aydınlatma (SDFGI), ekran-uzayı yansıma ve dolaylı ışık.
static func apply_quality(env: Environment, tree: SceneTree = null) -> void:
	if env:
		env.sdfgi_enabled = quality >= 2
		env.volumetric_fog_enabled = quality >= 1
		env.ssr_enabled = quality >= 2
		env.ssil_enabled = quality >= 2
		env.ssao_enabled = quality >= 1
		env.glow_enabled = true
		env.ambient_light_energy = 0.85 if quality >= 2 else 1.05      # GI yokken ortam ışığı telafi eder
	if tree == null:
		return
	var vp := tree.root
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if quality < 2 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = [0.67, 0.85, 1.0][quality]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if quality >= 1 else Viewport.SCREEN_SPACE_AA_FXAA
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.positional_shadow_atlas_size = [1024, 2048, 4096][quality]
	for l in tree.get_nodes_in_group("shadow_light"):
		(l as Light3D).shadow_enabled = quality >= 1
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][quality], true)
	for p in tree.get_nodes_in_group("post_fx"):
		var m := (p as CanvasItem).material as ShaderMaterial
		if m:
			m.set_shader_parameter("sharpen", 0.35 if quality >= 1 else 0.0)
			m.set_shader_parameter("aberration", 0.0016 if quality >= 1 else 0.0)


## Ortamı bulup kaliteyi her şeye uygular (menüden değişince de çağrılır).
static func apply_all(tree: SceneTree) -> void:
	for we in tree.get_nodes_in_group("world_env"):
		apply_quality((we as WorldEnvironment).environment, tree)


static func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
