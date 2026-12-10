class_name Settings
extends RefCounted
## Oyuncu ayarları (statik): kontrol, ses, ekran ve ayrıntılı grafik. user://settings.cfg'ye kaydedilir.
## (Autoload değil: testler autoload'suz derlenir.)

const PATH := "user://settings.cfg"

static var sensitivity := 0.5        # 0.1 - 2.0 (radyan/piksel çarpanı: 0.0044 * değer)
static var fov := 100.0              # 80 - 120
static var vm_fov := 72.0            # silah ve kolların çizildiği görüş açısı (55 - 90): büyüdükçe silah küçülür
static var volume := 0.8             # 0 - 1
static var show_fps := true
static var player_name := "Gladiator"
static var last_join := ""            # son girilen IP (LAN listesinde hazır gelir)
static var crosshair := 7               # 0 klasik çizgi, 1-6 çizim, 7-18 Kenney nişangâhları (assets/ui/crosshair_N.png)
static var crosshair_size := 1.0
static var crosshair_dot := true
static var melee := 0                  # yakın dövüş silahı: MELEE_IDS sırası
static var aim_assist := 0.25          # 0 - 1: nişan yardımı gücü (AimAssist)
static var fall_mode := 0              # haritadan düşünce: FALL_MODES sırası
const FALL_MODES := ["Teleport back", "Respawn"]
const CROSSHAIRS := ["Classic", "Thorn Ring", "Filigree", "Daggers", "Crescents", "Scope", "Arrowheads",
		"Cross", "Wide Cross", "Angled", "Angled Wide", "Chevrons", "Ring Dot", "Brackets", "Parentheses",
		"Diagonal", "Split Ring", "Pin", "Circle"]
static var opponent := 1              # antrenman rakibi: 0 manken, 1 yapay zekâ
static var bot_skill := 1             # BotBrain.SKILLS: Easy, Normal, Hard, Brutal
const MELEE_NAMES := ["Sapper Shovel", "Sledgehammer"]
const MELEE_IDS := ["shovel", "sledge"]
const OPPONENTS := ["Training Dummy", "AI Rival"]
const BOT_SKILLS := ["Easy", "Normal", "Hard", "Brutal"]
static var map := "spillway"       # Maps.IDS: antrenman ve ev sahipliği bu haritada

# --- Grafik ---------------------------------------------------------------------------------
const PRESET_NAMES := ["Low", "Medium", "High", "Ultra"]
const UPSCALERS := ["Off (native)", "FSR 1.0", "FSR 2.2"]
## AMD'nin standart FSR kalite modları: render ölçeği moddan gelir. "Custom": elle kaydırıcı.
const FSR_MODES := ["Native AA", "Quality", "Balanced", "Performance", "Ultra Performance", "Custom"]
const FSR_SCALES := [1.0, 0.667, 0.588, 0.5, 0.333]
const AA_NAMES := ["Off", "FXAA", "SMAA", "TAA"]
const MSAA_NAMES := ["Off", "2x", "4x"]
const SHADOW_NAMES := ["Off", "Low", "Medium", "High"]
const ANISO_NAMES := ["Off", "2x", "4x", "8x", "16x"]
const WINDOW_NAMES := ["Windowed", "Borderless", "Fullscreen"]
const FPS_CAPS := [0, 60, 120, 144, 165, 240]
## PS1 süzgeci (sanat tarzı, performans ön ayarlarından bağımsız): sanal dikey çözünürlük
const PSX_NAMES := ["Off", "Clean (540p)", "Retro (400p)", "PS1 (320p)", "Crunchy (240p)"]
const PSX_RES := [0, 540, 400, 320, 240]
## renk basamağı: temiz modlarda daha çok, ham PS1 modlarında 15 bit (32)
const PSX_LEVELS := [0, 64, 48, 32, 32]

## Her ayar: preset'lerdeki değerleri. Elle değişince preset "Custom" olur.
const PRESETS := {
	"Low": {"render_scale": 0.67, "upscaler": 1, "fsr_mode": 3, "aa": 1, "msaa": 0, "shadows": 1, "fire_shadows": false,
			"ssao": false, "ssil": false, "ssr": false, "gi": false, "fog": false, "glow": true,
			"post_fx": false, "aniso": 1},
	"Medium": {"render_scale": 0.8, "upscaler": 2, "fsr_mode": 2, "aa": 2, "msaa": 0, "shadows": 2, "fire_shadows": false,
			"ssao": true, "ssil": false, "ssr": false, "gi": false, "fog": true, "glow": true,
			"post_fx": true, "aniso": 2},
	"High": {"render_scale": 0.9, "upscaler": 2, "fsr_mode": 1, "aa": 2, "msaa": 0, "shadows": 2, "fire_shadows": true,
			"ssao": true, "ssil": false, "ssr": false, "gi": false, "fog": true, "glow": true,
			"post_fx": true, "aniso": 3},
	"Ultra": {"render_scale": 1.0, "upscaler": 0, "fsr_mode": 0, "aa": 2, "msaa": 1, "shadows": 3, "fire_shadows": true,
			"ssao": true, "ssil": true, "ssr": true, "gi": true, "fog": true, "glow": true,
			"post_fx": true, "aniso": 4},
}

static var preset := "High"
static var gfx := (PRESETS["High"] as Dictionary).duplicate()
static var vsync := true
static var max_fps := 0              # 0 = sınırsız
static var window_mode := 2          # WINDOW_NAMES sırası (ilk açılış: tam ekran)
static var psx := 2                  # PSX_NAMES sırası (varsayılan: Retro 400p)


## Gerçek 3D render ölçeği: FSR açıksa seçilen moddan, kapalıysa ya da Custom moddaysa kaydırıcıdan.
static func render_scale() -> float:
	var mode: int = gfx.get("fsr_mode", 5)
	if int(gfx["upscaler"]) > 0 and mode < FSR_SCALES.size():
		return FSR_SCALES[mode]
	return clampf(gfx["render_scale"], 0.33, 1.0)


static func mouse_scale() -> float:
	return 0.0044 * sensitivity


static func use_preset(name: String) -> void:
	if PRESETS.has(name):
		preset = name
		gfx = (PRESETS[name] as Dictionary).duplicate()


## Tek bir grafik ayarını elle değiştirir; preset "Custom" olur (değer bir preset'e denk düşse bile).
static func set_gfx(key: String, value: Variant) -> void:
	gfx[key] = value
	preset = "Custom"


static func save(path := PATH) -> void:
	var c := ConfigFile.new()
	c.set_value("game", "sensitivity", sensitivity)
	c.set_value("game", "fov", fov)
	c.set_value("game", "vm_fov", vm_fov)
	c.set_value("game", "volume", volume)
	c.set_value("game", "show_fps", show_fps)
	c.set_value("game", "player_name", player_name)
	c.set_value("game", "last_join", last_join)
	c.set_value("game", "map", map)
	c.set_value("game", "opponent", opponent)
	c.set_value("game", "bot_skill", bot_skill)
	c.set_value("hud", "crosshair", crosshair)
	c.set_value("hud", "crosshair_size", crosshair_size)
	c.set_value("hud", "crosshair_dot", crosshair_dot)
	c.set_value("game", "melee", melee)
	c.set_value("game", "aim_assist", aim_assist)
	c.set_value("game", "fall_mode", fall_mode)
	c.set_value("graphics", "preset", preset)
	c.set_value("graphics", "values", gfx)
	c.set_value("display", "vsync", vsync)
	c.set_value("display", "max_fps", max_fps)
	c.set_value("display", "window_mode", window_mode)
	c.set_value("style", "psx2", psx)
	c.save(path)


static func load_cfg(path := PATH) -> void:
	var c := ConfigFile.new()
	if c.load(path) != OK:
		apply_volume()
		return
	sensitivity = c.get_value("game", "sensitivity", sensitivity)
	fov = c.get_value("game", "fov", fov)
	vm_fov = clampf(float(c.get_value("game", "vm_fov", vm_fov)), 55.0, 90.0)
	volume = c.get_value("game", "volume", volume)
	show_fps = c.get_value("game", "show_fps", show_fps)
	player_name = c.get_value("game", "player_name", player_name)
	last_join = c.get_value("game", "last_join", last_join)
	map = c.get_value("game", "map", map)
	opponent = clampi(int(c.get_value("game", "opponent", opponent)), 0, 1)
	bot_skill = clampi(int(c.get_value("game", "bot_skill", bot_skill)), 0, 3)
	crosshair = clampi(int(c.get_value("hud", "crosshair", crosshair)), 0, CROSSHAIRS.size() - 1)
	crosshair_size = clampf(float(c.get_value("hud", "crosshair_size", crosshair_size)), 0.5, 1.8)
	crosshair_dot = bool(c.get_value("hud", "crosshair_dot", crosshair_dot))
	melee = clampi(int(c.get_value("game", "melee", melee)), 0, MELEE_IDS.size() - 1)
	aim_assist = clampf(float(c.get_value("game", "aim_assist", aim_assist)), 0.0, 1.0)
	fall_mode = clampi(int(c.get_value("game", "fall_mode", fall_mode)), 0, FALL_MODES.size() - 1)
	if not Maps.IDS.has(map):
		map = Maps.DEFAULT
	preset = c.get_value("graphics", "preset", preset)
	var saved: Dictionary = c.get_value("graphics", "values", {})
	for k in gfx:
		if saved.has(k):
			gfx[k] = saved[k]
	vsync = c.get_value("display", "vsync", vsync)
	max_fps = c.get_value("display", "max_fps", max_fps)
	window_mode = c.get_value("display", "window_mode", window_mode)
	psx = clampi(int(c.get_value("style", "psx2", psx)), 0, PSX_NAMES.size() - 1)   # psx2: seçenek listesi değişti
	apply_volume()


## Grafik ayarlarını ortama, görüntü alanına, ışıklara ve son işleme uygular.
static func apply_environment(env: Environment) -> void:
	if env == null:
		return
	env.sdfgi_enabled = gfx["gi"]
	env.volumetric_fog_enabled = gfx["fog"]
	env.ssr_enabled = gfx["ssr"]
	env.ssil_enabled = gfx["ssil"]
	env.ssao_enabled = gfx["ssao"]
	env.glow_enabled = gfx["glow"]
	env.ambient_light_energy = 0.85 if gfx["gi"] else 1.05      # GI yokken ortam ışığı telafi eder


static func apply_all(tree: SceneTree) -> void:
	for we in tree.get_nodes_in_group("world_env"):
		apply_environment((we as WorldEnvironment).environment)
	var vp := tree.root
	var up: int = gfx["upscaler"]
	vp.scaling_3d_mode = [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR, Viewport.SCALING_3D_MODE_FSR2][up]
	var sc := render_scale()
	vp.scaling_3d_scale = sc
	vp.fsr_sharpness = 0.25
	# düşük iç çözünürlükte dokular bulanıklaşmasın: mipmap seçimi çıkış çözünürlüğüne göre
	vp.texture_mipmap_bias = log(sc) / log(2.0) if up > 0 else 0.0
	var aa: int = gfx["aa"]
	vp.use_taa = aa == 3 and up != 2               # FSR 2 kendi zamansal yumuşatmasını yapar
	vp.screen_space_aa = [Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA,
			Viewport.SCREEN_SPACE_AA_SMAA, Viewport.SCREEN_SPACE_AA_DISABLED][aa]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][gfx["msaa"]]
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X,
			Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][gfx["aniso"]]
	var sh: int = gfx["shadows"]
	var atlas: int = [512, 1024, 2048, 4096][sh]
	vp.positional_shadow_atlas_size = atlas
	RenderingServer.directional_shadow_atlas_set_size(atlas * 2 if sh > 0 else 512, true)
	# yumuşak gölge: High'da "high" (ultra'nın yarısı örnek, gözle fark yok)
	RenderingServer.directional_soft_shadow_filter_set_quality([0, 1, 2, 3][sh])
	RenderingServer.positional_soft_shadow_filter_set_quality([0, 1, 2, 3][sh])
	for l in tree.get_nodes_in_group("sun_light"):
		(l as Light3D).shadow_enabled = sh > 0
	for l in tree.get_nodes_in_group("shadow_light"):
		(l as Light3D).shadow_enabled = sh > 0 and gfx["fire_shadows"]
	apply_post(tree)
	apply_display()


## Son işlem katmanı: gren/vinyet (grafik ayarı) ve PS1 süzgeci (tarz ayarı) aynı gölgelendiricide.
static func apply_post(tree: SceneTree) -> void:
	for p in tree.get_nodes_in_group("post_fx"):
		var ci := p as CanvasItem
		ci.visible = gfx["post_fx"] or psx > 0
		var m := ci.material as ShaderMaterial
		if m:
			m.set_shader_parameter("fx_on", 1.0 if gfx["post_fx"] else 0.0)
			m.set_shader_parameter("psx_h", float(PSX_RES[psx]))
			m.set_shader_parameter("psx_levels", float(PSX_LEVELS[psx]))


static func apply_display() -> void:
	Engine.max_fps = max_fps
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	if window_mode == 1:
		# çerçevesiz: ekranın tamamını kaplayan çerçevesiz pencere (Windows'ta FULLSCREEN modu görev
		# çubuğunu açık bırakabiliyor; elle ekran boyutuna yayılır, görev çubuğunun da üstüne çıkar)
		var scr := DisplayServer.window_get_current_screen()
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(DisplayServer.screen_get_position(scr))
		DisplayServer.window_set_size(DisplayServer.screen_get_size(scr))
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	var mode: int = DisplayServer.WINDOW_MODE_WINDOWED if window_mode == 0 else DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


static func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
