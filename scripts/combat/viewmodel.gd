class_name Viewmodel
extends Node3D
## Birinci şahıs görünüm: el yapımı animasyonlu kollar + silah (RetroWeaponsPack, CC0 benzeri serbest lisans).
## Her silahın kendi kol klipleri var (nefes, yürüme, koşu, nişan, ateş, doldurma, çekme, saklama, etkileşim);
## silah sağ elin "hand_item_r" kemiğine takılı, mekanizması (sürgü, şarjör, pompa) kendi klipleriyle oynar.
## Klipler tools/retro/convert_anims.gd ile paketin FBX'lerinden assets/models/retro/anims/*.res'e çevrilir.
## Üstüne fizik hissi: hız/bakışa göre gecikmeli yay, iniş çöküşü, kayarken yatma, tekmede gövde kayması.
## Görüş açısı: kollar kameranın FOV'u ne olursa olsun Settings.vm_fov ile çizilir (düğüm x,y'de ölçeklenir).

signal sound(name: String)

const ADS_TIME := 0.16
## Nişan pozu düzeltmesi (kamera uzayı, m): paketin nişan klibi göz hizasını kendi kamerasına göre kuruyor.
## Pompalının gövdesi göze 10 cm'den yakın kalıyordu (ekranı dipçik kaplıyordu): ileri itilir; nişan hattı
## görüş eksenine paralel olduğu için ileri itmek hizayı bozmaz. Tabanca gezi 1 cm aşağıdaydı.
## Pompalı: paketin nişan klibinde dipçik ve sol el kameraya yapışıktı (ekranı kaplıyordu). 30 cm ileri ve
## 5 cm aşağı: göz namlunun üstünden bakar, arpacık artının hemen altında ve elin üstünde görünür.
## Daha ileri itmek kolun kesik ucunu kadraja sokuyor (denendi).
const ADS_FIX := {"luger": Vector3(0, 0.01, 0), "shotgun": Vector3(0, -0.05, -0.3)}
## Paketin nişan klibi kullanılmayan silahlar: silah bel pozunda kalır, nişan tuşu yalnız yakınlaştırır.
const HIP_ADS: Array[String] = []
const ROOT := "res://assets/models/retro/"
## oyun silahı -> paket silahı
## Tüfeğin görünüşü: VSSK Vykhlop (Sketchfab, Diamonddogkz). Rifle_01'in iskeleti ve klipleri aynen kullanılır,
## paketin ağları gizlenir; şarjör ve fişekler Magazine kemiğine bağlanır (doldururken elle birlikte gider).
## Yerleşim: namlu +X, yukarı +Y (ikisi de aynı); tabanca kabzası Rifle_01'in kabzasına, dürbün ekseni
## nişan çizgisine oturur, boy paketin AK'sı ile aynı oranda (%94).
const VSSK_PATH := "res://assets/models/rifle_vssk/scene.gltf"
const VSSK_XF := Transform3D(Vector3(0.94, 0, 0), Vector3(0, 0.94, 0), Vector3(0, 0, 0.94), Vector3(0.15, 0.08, 0.0))
const VSSK_MUZZLE := Vector3(0.724, 0.052, 0.0)        # modelin kendi uzayında
const VSSK_MAG := ["M_Mag", "M_Bullet"]
const RIGS := {"luger": "Pistol_01", "smg": "SMG_01", "shotgun": "Shotgun_01", "rifle": "Rifle_01"}
## namlu ağzı: silah kemik uzayında (x ileri), sınır kutusunun ön yüzünde bu yükseklik oranında
const MUZZLE_H := {"Pistol_01": 0.86, "SMG_01": 0.62, "Shotgun_01": 0.72, "Rifle_01": 0.62}
## doldurma sesleri: [kol klibinin oranı, ses]. Zamanlar silah klibindeki mekanizma hareketinden ölçüldü
## (şarjör kemiği ayrılır / oturur, sürgü / kurma kolu); silah klibi kollarla aynı hızda oynar.
const RELOAD_SFX := {
	"Pistol_01": [[0.28, "p_mag_out"], [0.57, "p_mag_in"], [0.8, "p_slide"]],
	"SMG_01": [[0.21, "smg_mag_out"], [0.5, "smg_mag_in"], [0.71, "smg_cock"]],
	"Rifle_01": [[0.21, "rf_mag_out"], [0.47, "rf_mag_in"], [0.73, "rf_charge"]],
}
## pompalı: fişek adımında fişeğin yatağa girdiği an, bitişte pompanın çekildiği an (klip oranı)
const SHELL_IN_AT := 0.3
const PUMP_AT := 0.28
## kovan sesi (atıştan sonra yere düşer): [ses, gecikme sn]
const CASING := {"Pistol_01": ["casing_9mm", 0.42], "SMG_01": ["casing_9mm", 0.38], "Rifle_01": ["casing_762", 0.5]}
const BLEND := 0.12
const SHOVEL_PATH := "res://assets/models/melee/shovel/scene.gltf"
## Balyoz ("Sledge Hammer Low-poly", MaX3Dd, CC BY 4.0): küreğin elde kapladığı kutuya oturtuldu
## (uzun eksen sap->baş, kafa küreğin ağzıyla aynı düzlemde, boy %90), kemik uzayında.
const SLEDGE_PATH := "res://assets/models/melee/sledge/scene.gltf"
const SLEDGE_XF := Transform3D(Vector3(0.88644, 0.31685, -0.86218), Vector3(-0.63262, 1.07931, -0.25378),
		Vector3(0.66599, 0.60351, 0.90651), Vector3(0.28867, 0.23898, -0.04180))
## kürek: [zaman, sağ el hedefi (görünüm uzayı), dönüş (derece: x eğim, y sapma, z yatış)]
const MELEE_TIME := 0.62
## [zaman, sağ el hedefi (görünüm uzayı), kol düzeninin dönüşü (derece), kürek ağzının avuçtaki açısı (derece)]
const MELEE_KEYS := [
	[0.08, Vector3(0.12, -0.16, -0.34), Vector3(0, 0, -8), -30.0],
	[0.16, Vector3(0.14, -0.12, -0.36), Vector3(0, 4, -12), -40.0],
	[0.26, Vector3(-0.04, -0.18, -0.46), Vector3(-6, -8, 10), 70.0],
	[0.4, Vector3(-0.1, -0.22, -0.44), Vector3(-8, -10, 14), 85.0],
]
const KICK_TIME := 0.42
const HAND_R := Vector3(0.09, -0.22, -0.32)      # sağ avucun dinlenmedeki yeri (görünüm uzayı)
const SHOVEL_XF := [Vector3(0, 90, -15), 0.16, Vector3(0, 0, 0)]   # kemik uzayında: dönüş (derece), ölçek, kayma

var muzzle: Node3D
var aim_on := false
var aim_w := 0.0
var scoped := false               # dürbünle bakılıyor (yalnız VSSK): silah gizlenir, HUD dürbünü çizer

var _ok := false
var _arms: Node3D
var _skel: Skeleton3D
var _ap: AnimationPlayer
var _rig := ""                    # elde olan paket silahı
var _id := "luger"
var _guns := {}                   # oyun kimliği -> {"node", "ap", "rig", "muzzle"}
var _shovel: Node3D
var _has_scope := false                      # tüfek VSSK ise dürbünlü (nişan alınca HUD dürbünü)
var _melee_xf := Transform3D()              # elde dinlenme dönüşümü (kürek ya da balyoz)
var _shovel_at: BoneAttachment3D
var _flash: OmniLight3D
var _flash_quad: MeshInstance3D
var _flash_texs: Array[Texture2D] = []      # paketin parlaması + Kenney yıldızları; her atışta biri
var _cam_bone := -1
var _hand_l := -1
var _cam_rest := Transform3D.IDENTITY
var _skel_in_arms := Transform3D.IDENTITY   # iskelet düğümünün kol kökü uzayındaki yeri
## paketin kamera kemiğinin bakışa uygulanacak dönüşü (oyuncu kamerası bunu ekler)
var view_tilt := Quaternion.IDENTITY
const VIEW_TILT := 0.7

var _base := ""                   # o anki döngü (idle / walk / run, nişanlı halleri)
var _oneshot := ""                # o anki tek seferlik klip (fire, reload, draw ...)
var _oneshot_left := 0.0
var _after: Array = []            # sıradaki tek seferlik klipler [[klip, hız], ...] (pompalı doldurma)
var _reloading := false
var _reload_t := 0.0
var _reload_len := 1.0
var _reload_delay := 0.0
var _reload_started := false
var _reload_sfx: Array = []
var _was_aim := false
var _melee_t := -1.0
var _throw_t := 0.0

var _sway := Vector2.ZERO
var _bob_t := 0.0
var _vel_in := Vector3.ZERO
var _lvel := Vector3.ZERO
var _sliding := false
var _hooked := false
var _mantling := false
var _air_t := 0.0
var _slide_w := 0.0
var _land := 0.0
var _land_v := 0.0
var _kick_t := 0.0
var _speed := 0.0
var _on_floor := true


func _ready() -> void:
	muzzle = Node3D.new()
	muzzle.position = Vector3(0.1, -0.15, -0.6)
	add_child(muzzle)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.7, 0.35)
	_flash.omni_range = 4.0
	_flash.light_energy = 0.0
	muzzle.add_child(_flash)
	_flash_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.2, 0.2)
	_flash_quad.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	fm.albedo_texture = load(ROOT + "MuzzleFlash.png") if ResourceLoader.exists(ROOT + "MuzzleFlash.png") else null
	fm.albedo_color = Color(1.0, 0.8, 0.45)
	_flash_quad.material_override = fm
	if fm.albedo_texture:
		_flash_texs.append(fm.albedo_texture)
	for i in range(1, 4):
		var fp := "res://assets/textures/fx/flash_%d.png" % i
		if ResourceLoader.exists(fp):
			_flash_texs.append(load(fp))
	_flash_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_quad.visible = false
	muzzle.add_child(_flash_quad)
	_build()


# --- kurulum ---------------------------------------------------------------------------------------
func _build() -> void:
	if not ResourceLoader.exists(ROOT + "FP_Arms.fbx"):
		return
	_arms = (load(ROOT + "FP_Arms.fbx") as PackedScene).instantiate()
	# paket: ileri +X, sağ +Z, yukarı +Y -> görünüm: ileri -Z, sağ +X
	_arms.rotation = Vector3(0, PI * 0.5, 0)
	add_child(_arms)
	_skel = _arms.find_children("*", "Skeleton3D", true, false)[0]
	_cam_bone = _skel.find_bone("camera")
	_hand_l = _skel.find_bone("hand_l")
	_cam_rest = _skel.get_bone_global_rest(_cam_bone) if _cam_bone >= 0 else Transform3D.IDENTITY
	var n: Node = _skel
	while n != _arms and n is Node3D:
		_skel_in_arms = (n as Node3D).transform * _skel_in_arms
		n = n.get_parent()
	_material(_arms, ROOT + "FPS_Arms_Albedo.png", Color(0.78, 0.7, 0.64))      # oyunun soluk ışığında ten parlamasın
	_ap = AnimationPlayer.new()
	_arms.add_child(_ap)
	_ap.root_node = _ap.get_path_to(_arms)
	_ap.playback_default_blend_time = BLEND
	for id: String in RIGS:
		_add_gun(id)
	var sledge: bool = Settings.MELEE_IDS[Settings.melee] == "sledge" and ResourceLoader.exists(SLEDGE_PATH)
	if sledge or ResourceLoader.exists(SHOVEL_PATH):
		_shovel_at = BoneAttachment3D.new()
		_shovel_at.bone_name = "hand_item_r"
		_skel.add_child(_shovel_at)
		_shovel = (load(SLEDGE_PATH if sledge else SHOVEL_PATH) as PackedScene).instantiate()
		_shovel.visible = false
		_shovel_at.add_child(_shovel)
		# kabza avuçta, ağız yukarı-ileri (kemik uzayı: x ileri, y yukarı)
		var sx: Array = SHOVEL_XF
		_melee_xf = SLEDGE_XF if sledge else Transform3D(Basis.from_euler(Vector3(sx[0]) * (PI / 180.0)).scaled(Vector3.ONE * float(sx[1])), sx[2])
		_shovel.transform = _melee_xf
	_no_shadow(self)
	_ok = not _guns.is_empty()
	show_weapon(_id)


func _add_gun(id: String) -> void:
	var rig: String = RIGS[id]
	var path := ROOT + "guns/%s.fbx" % rig
	if not ResourceLoader.exists(path):
		return
	var arms_lib := load(ROOT + "anims/%s_arms.res" % rig) as AnimationLibrary
	if arms_lib == null:
		return
	if not _ap.has_animation_library(rig):
		_ap.add_animation_library(rig, arms_lib)
	var at := BoneAttachment3D.new()
	at.bone_name = "hand_item_r"
	_skel.add_child(at)
	var gun := (load(path) as PackedScene).instantiate() as Node3D
	gun.name = "gun_" + id
	at.add_child(gun)
	_material(gun, ROOT + "guns/%s_Albedo.png" % rig)
	gun.visible = false
	var skin: Node3D = null
	if id == "rifle" and ResourceLoader.exists(VSSK_PATH):
		skin = _vssk(gun)
		_has_scope = true
	var gap := AnimationPlayer.new()
	gun.add_child(gap)
	gap.root_node = gap.get_path_to(gun)
	var glib := load(ROOT + "anims/%s_gun.res" % rig) as AnimationLibrary
	if glib:
		gap.add_animation_library("", glib)
		if gap.has_animation("base_pose"):
			gap.play("base_pose")
	# namlu ağzı: silahın kemik uzayındaki sınır kutusunun önü
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = _local_xf(mi, at) * mi.get_aabb()
		box = a if first else box.merge(a)
		first = false
	var mz := Node3D.new()
	mz.position = Vector3(box.end.x, box.position.y + box.size.y * float(MUZZLE_H[rig]), box.get_center().z)
	if skin:
		mz.position = _local_xf(skin, at) * VSSK_MUZZLE
	at.add_child(mz)
	_guns[id] = {"node": gun, "ap": gap, "rig": rig, "muzzle": mz, "at": at}


## Paketin tüfeğini gizleyip VSSK'yi yerine koyar; şarjör ağlarını Magazine kemiğine taşır.
func _vssk(gun: Node3D) -> Node3D:
	for mi: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		mi.visible = false
	var skin := (load(VSSK_PATH) as PackedScene).instantiate() as Node3D
	skin.transform = VSSK_XF
	gun.add_child(skin)
	var gsk := gun.find_children("*", "Skeleton3D", true, false)
	if gsk.is_empty():
		return skin
	var sk := gsk[0] as Skeleton3D
	var bone := sk.find_bone("Magazine")
	if bone < 0:
		return skin
	var mag := BoneAttachment3D.new()
	mag.bone_name = "Magazine"
	sk.add_child(mag)
	var bone_rest := _local_xf(sk, gun) * sk.get_bone_global_rest(bone)
	for mi: MeshInstance3D in skin.find_children("*", "MeshInstance3D", true, false):
		var mat := mi.get_active_material(0)
		if mat and VSSK_MAG.has(mat.resource_name):
			var xf := bone_rest.affine_inverse() * _local_xf(mi, gun)
			mi.get_parent().remove_child(mi)
			mag.add_child(mi)
			mi.transform = xf
	return skin


func _local_xf(n: Node3D, top: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c: Node = n
	while c and c != top:
		xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf


## Paket dokuları küçük: en yakın komşu süzme, pürüzlü ve metal değil (paketin önerisi).
static func _material(n: Node, tex_path: String, tint := Color.WHITE) -> void:
	var tex: Texture2D = load(tex_path) if ResourceLoader.exists(tex_path) else null
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 1.0
	m.metallic_specular = 0.1
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m


func _no_shadow(n: Node) -> void:
	for gi in n.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- klip çalma ------------------------------------------------------------------------------------
func _has(clip: String) -> bool:
	return _ok and _ap.has_animation(_rig + "/" + clip)


func _len(clip: String) -> float:
	return _ap.get_animation(_rig + "/" + clip).length if _has(clip) else 0.0


## Tek seferlik klip: dur süresi verilirse o sürede biter (hız ölçeklenir).
func _play_once(clip: String, dur := -1.0, blend := 0.06) -> void:
	if not _has(clip):
		return
	var ln := _len(clip)
	var speed := 1.0 if dur <= 0.0 else ln / maxf(0.05, dur)
	_ap.speed_scale = 1.0
	_ap.play(_rig + "/" + clip, blend, speed)
	_ap.seek(0.0, true)
	_oneshot = clip
	_oneshot_left = ln / speed


## Silah mekanizması klibi, kol klibiyle AYNI hızda (iki klip aynı zaman çizgisinde çizilmiş; uzunlukları farklı
## çünkü silah klibi mekanizma durunca bitiyor — süreye sığdırmak şarjörü elden koparıyordu).
func _gun_play(clip: String, speed := 1.0) -> void:
	var gd: Dictionary = _guns.get(_id, {})
	if gd.is_empty():
		return
	var gap: AnimationPlayer = gd["ap"]
	if not gap.has_animation(clip):
		return
	gap.play(clip, 0.0, speed)
	gap.seek(0.0, true)


## Döngü seçimi: hız ve nişana göre (koşu / yürüme / nefes); havada ve kayarken nefes.
func _base_clip() -> String:
	var aim := aim_w > 0.5 and not _id in HIP_ADS
	if not _on_floor or _sliding or _hooked:
		return "idle_aim" if aim else "idle"
	if _speed > 13.0 and not aim:
		return "run"
	if _speed > 1.5:
		return "walk_aim" if aim else "walk"
	return "idle_aim" if aim else "idle"


func _update_clips(dt: float) -> void:
	if _oneshot != "":
		_oneshot_left -= dt
		if _oneshot_left > 0.0:
			return
		_oneshot = ""
		if not _after.is_empty():
			var nx: Array = _after.pop_front()
			_play_once(nx[0], nx[1])
			if nx.size() > 2:
				_gun_play(nx[2], _len(nx[0]) / maxf(0.05, float(nx[1])))
			return
		_base = ""
	var want := _base_clip()
	var speed := 1.0
	if want.begins_with("walk"):
		speed = clampf(_speed / 6.0, 0.7, 1.6)
	elif want == "run":
		speed = clampf(_speed / 14.0, 0.85, 1.5)
	if want != _base and _has(want):
		_ap.play(_rig + "/" + want, BLEND * 2.0)
		_base = want
	_ap.speed_scale = speed


# --- dışarıdan çağrılanlar ---------------------------------------------------------------------------
func show_weapon(id: String) -> void:
	if _guns.has(_id):
		(_guns[_id]["node"] as Node3D).visible = false
	_id = id
	_reloading = false
	_after.clear()
	if not _guns.has(id):
		return
	var gd: Dictionary = _guns[id]
	(gd["node"] as Node3D).visible = true
	_rig = gd["rig"]
	if muzzle.get_parent():
		muzzle.get_parent().remove_child(muzzle)
	(gd["muzzle"] as Node3D).add_child(muzzle)
	muzzle.transform = Transform3D.IDENTITY
	_base = ""
	_gun_play("base_pose")
	_play_once("draw", clampf(_len("draw") * 0.6, 0.3, 0.45), 0.0)     # Doom hızında ama klibin akışı korunur
	sound.emit("grab")


## Açılış ısınması: bütün silahları bir kez görünür yapar (çizilsinler diye) ya da geri gizler.
func warm_up(on: bool) -> void:
	for id: String in _guns:
		(_guns[id]["node"] as Node3D).visible = on or id == _id
	_flash_quad.visible = on
	if _shovel:
		_shovel.visible = on


func recoil() -> void:
	_flash.light_energy = 3.0
	_flash_quad.visible = true
	if _flash_texs.size() > 1:
		(_flash_quad.material_override as StandardMaterial3D).albedo_texture = _flash_texs.pick_random()
	_flash_quad.rotation.z = randf() * TAU
	_flash_quad.scale = Vector3.ONE * randf_range(0.8, 1.3)
	get_tree().create_timer(0.04, true, false, true).timeout.connect(func() -> void: _flash_quad.visible = false)
	create_tween().tween_property(_flash, "light_energy", 0.0, 0.06)
	if _reloading:
		cancel_reload()
	_after.clear()
	_play_once("fire_aim" if aim_w > 0.5 and not _id in HIP_ADS else "fire", -1.0, 0.02)
	_gun_play("fire")
	if CASING.has(_rig):
		var c: Array = CASING[_rig]
		get_tree().create_timer(float(c[1]) * randf_range(0.9, 1.2), false).timeout.connect(func() -> void: sound.emit(c[0]))
	# ateşin fiziği: silah geri teper (yaya darbe), ağır silah daha çok
	var heavy := 2.2 if _rig == "Shotgun_01" or _rig == "Rifle_01" else (0.7 if _rig == "SMG_01" else 1.0)
	# paketin ateş klibi tepmeyi zaten çiziyor: yay yalnız ağırlık hissi ekler (yarı güç)
	_sp_pos_v += Vector3(randf_range(-0.03, 0.03), 0.06, 0.3) * heavy * (0.5 if aim_w > 0.5 else 1.0)
	_sp_rot_v += Vector3(0.8, randf_range(-0.25, 0.25), randf_range(-0.35, 0.35)) * heavy * (0.45 if aim_w > 0.5 else 1.0)


## Doldurma ateşle kesildi: kollar döngüye döner, mekanizma boşta duruşuna.
func cancel_reload() -> void:
	if not _reloading:
		return
	_reloading = false
	_after.clear()
	_oneshot = ""
	_oneshot_left = 0.0
	_gun_play("base_pose")


## Doldurma: t saniyede biter; delay kadar sonra başlar (son atışın hareketi bitsin).
func reload_anim(t: float, delay := 0.0) -> void:
	_reloading = true
	_reload_len = maxf(0.2, t)
	_reload_delay = delay
	_reload_t = 0.0
	_reload_started = false
	_reload_sfx = (RELOAD_SFX.get(_rig, []) as Array).duplicate()


func _start_reload() -> void:
	var t := _reload_len
	_after.clear()
	if _rig == "Shotgun_01":
		# fişek fişek: başla + her fişek bir adım + bitiş (toplam süre doldurma süresine sığar)
		var steps := 4
		var ls := _len("reload_start")
		var lp := _len("reload_step")
		var le := _len("reload_end")
		var k := t / maxf(0.1, ls + lp * steps + le)
		_play_once("reload_start", ls * k)
		for i in steps:
			_after.append(["reload_step", lp * k, "reload_step"])
		_after.append(["reload_end", le * k, "reload_end"])
		_reload_sfx = []
		for i in steps:
			_reload_sfx.append([(ls + lp * (i + SHELL_IN_AT)) * k / t, "shell_in"])
		_reload_sfx.append([(ls + lp * steps + le * PUMP_AT) * k / t, "cock"])
	else:
		_play_once("reload", t)
		_gun_play("reload", _len("reload") / t)


## Tekme (Q): bacak öne fırlar (FpLegs), silah bir an aşağı-geri iner.
func punch_anim() -> void:
	_kick_t = KICK_TIME


## Savuşturma (F): silah yana savrularak karşılar (yaya darbe: taşar ve oturur).
func parry_anim() -> void:
	_sp_rot_v += Vector3(-2.0, 7.0, 9.0)
	_sp_pos_v += Vector3(-0.9, 0.35, -0.5)


## Kürek (V): silah iner, sağ el küreği çapraz savurur, sonra silah geri çekilir.
func melee_anim() -> void:
	_melee_t = 0.0
	cancel_reload()


func meleeing() -> bool:
	return _melee_t >= 0.0


## Savuruşta sağ elin görünüm uzayındaki hedefi ve karışım ağırlığı (anahtarlar arası yumuşak geçiş).
## Döner: [konum, dönüş (derece), ağırlık, kürek açısı (derece)]
static func melee_pose(t: float) -> Array:
	var k: Array = MELEE_KEYS
	var w := clampf(t / float(k[0][0]), 0.0, 1.0)
	if t > float(k[-1][0]):
		w = 1.0 - clampf((t - float(k[-1][0])) / (MELEE_TIME - float(k[-1][0])), 0.0, 1.0)
	w = _smooth(w)
	var a: Array = k[0]
	var b: Array = k[0]
	var f := 0.0
	for i in range(k.size() - 1):
		if t >= float(k[i][0]):
			a = k[i]
			b = k[i + 1]
			f = clampf((t - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
	if t >= float(k[-1][0]):
		a = k[-1]
		b = k[-1]
	f = _smooth(f)
	return [Vector3(a[1]).lerp(b[1], f), Vector3(a[2]).lerp(b[2], f), w, lerpf(float(a[3]), float(b[3]), f)]


## El bombası: sol el etkileşim klibiyle öne uzanır.
func throw_anim() -> void:
	_throw_t = 0.32
	cancel_reload()
	_play_once("interact", 0.5)


func look_delta(d: Vector2) -> void:
	_sway += d * 0.0006


## Oyuncunun yerel hızı ve hareket durumu (her fizik karesinde).
func motion(local_vel: Vector3, sliding: bool, hooked: bool, mantling: bool, air_t: float, _wall_local := Vector3.ZERO) -> void:
	_vel_in = local_vel
	_sliding = sliding
	_hooked = hooked
	_mantling = mantling
	_air_t = air_t


## Yere iniş: silah sert inişte aşağı çöküp yaylanarak geri gelir.
func land(speed: float) -> void:
	_land_v -= clampf(speed * 0.012, 0.0, 0.55)
	_sp_rot_v += Vector3(clampf(speed * 0.08, 0.0, 2.5), 0, 0)


## Kenara tırmanma: silah aşağı iner, kollar kenara yüklenir.
func mantle_anim() -> void:
	_land_v -= 0.5
	_sp_rot_v += Vector3(2.5, 0, -1.0)


## Sol avucun dünyadaki yeri (kanca ipi buradan çıkar).
func left_hand_point() -> Vector3:
	if _ok and _hand_l >= 0:
		return (_skel.global_transform * _skel.get_bone_global_pose(_hand_l)).origin
	return global_transform * Vector3(-0.22, -0.24, -0.45)


## Silahın hız, bakış ve inişe göre kayması (görünüm düğümünün kendi dönüşümü).
static func motion_offset(lvel: Vector3, sway: Vector2, slide_w: float, land_off: float) -> Transform3D:
	var roll := clampf(-lvel.x * 0.011, -0.13, 0.13) + 0.24 * slide_w
	var pitch := clampf(-lvel.y * 0.0035, -0.07, 0.07) + sway.y * 0.7
	var yaw := clampf(sway.x * 0.7, -0.07, 0.07)
	var pos := Vector3(clampf(-lvel.x * 0.0016, -0.02, 0.02), clampf(-lvel.y * 0.0022, -0.035, 0.035) + land_off,
			clampf(-lvel.z * 0.0012, -0.015, 0.03))
	pos += Vector3(-sway.x, sway.y, 0).limit_length(0.05)
	pos += Vector3(0.025, -0.03, 0.02) * slide_w
	return Transform3D(Basis.from_euler(Vector3(clampf(pitch, -0.1, 0.1), yaw, roll)), pos)


# silahın ağırlığı: hedef duruşa yay ile gider (az sönümlü: hafif taşar ve oturur, robotik değil)
const SPRING_K := 170.0
const SPRING_ZETA := 0.62
var _sp_pos := Vector3.ZERO
var _sp_pos_v := Vector3.ZERO
var _sp_rot := Vector3.ZERO
var _sp_rot_v := Vector3.ZERO


## Yay adımı (yarı örtük Euler, büyük dt'de patlamasın diye alt adımlı).
static func spring_step(x: Vector3, v: Vector3, target: Vector3, dt: float, k := SPRING_K, zeta := SPRING_ZETA) -> Array:
	var steps := maxi(1, ceili(dt / 0.008))
	var h := dt / steps
	var c := 2.0 * zeta * sqrt(k)
	for i in steps:
		v += (k * (target - x) - c * v) * h
		x += v * h
	return [x, v]


static func _smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func update(dt: float, speed: float, on_floor: bool) -> void:
	_speed = speed
	_on_floor = on_floor
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, dt * 10.0))
	_lvel = _lvel.lerp(_vel_in, minf(1.0, dt * 8.0))
	_slide_w = move_toward(_slide_w, 1.0 if _sliding else 0.0, dt / 0.12)
	# iniş yayı
	_land_v += (-220.0 * _land - 18.0 * _land_v) * dt
	_land = clampf(_land + _land_v * dt, -0.12, 0.05)
	# klipler yürüme salınımını taşıyor: koşuda ek salınım yalnız klibin olmadığı yerde (havada değil)
	if on_floor and speed > 1.0 and not _sliding:
		_bob_t += dt * speed * 0.9
	var amp := clampf((speed - 13.0) / 12.0, 0.0, 1.0)
	# yürüme/koşu klipleri kendi sallanmasını çiziyor: koddaki sallanma hafif (adım ritmi)
	var bob := Vector3(sin(_bob_t) * 0.003, -absf(sin(_bob_t)) * 0.004, 0) * amp if on_floor and not _sliding else Vector3.ZERO
	var off := motion_offset(_lvel, _sway, _slide_w * _slide_w * (3.0 - 2.0 * _slide_w), _land)
	# havada: kollar hafifçe yukarı süzülür (yerçekimine karşı ağırlık hissi), uzun düşüşte aşağı
	var air := clampf(_air_t / 0.4, 0.0, 1.0)
	off.origin += Vector3(0, clampf(-_lvel.y * 0.003, -0.03, 0.03) * air, 0)
	_kick_t = maxf(0.0, _kick_t - dt)
	var kp := sin(PI * (1.0 - _kick_t / KICK_TIME)) if _kick_t > 0.0 else 0.0
	var rp := spring_step(_sp_pos, _sp_pos_v, off.origin, dt)
	_sp_pos = rp[0]
	_sp_pos_v = rp[1]
	var rr := spring_step(_sp_rot, _sp_rot_v, off.basis.get_euler(), dt)
	_sp_rot = rr[0]
	_sp_rot_v = rr[1]
	var aw := 1.0 - 0.9 * _smooth(aim_w)            # nişanda salınım ve yay kayması neredeyse yok (gez-arpacık artıda kalır)
	var smooth := Transform3D(Basis.from_euler(_sp_rot * aw), _sp_pos * aw)
	smooth = smooth * Transform3D(Basis(Vector3.RIGHT, -0.22 * kp), Vector3(0.02, -0.07, 0.05) * kp)
	var ads := ADS_FIX.get(_id, Vector3.ZERO) as Vector3
	position = smooth.origin + bob * aw + ads * _smooth(aim_w)
	rotation = smooth.basis.get_euler()
	var cam := get_parent() as Camera3D
	if cam:
		var s := tan(deg_to_rad(cam.fov) / 2.0) / tan(deg_to_rad(Settings.vm_fov) / 2.0)
		scale = Vector3(s, s, 1.0)


## Bu silahın nişanında gez-arpacık var mı (yoksa HUD artısı nişanda da görünür).
func has_sights() -> bool:
	return not _id in HIP_ADS


# --- her kare ------------------------------------------------------------------------------------------
func _process(dt: float) -> void:
	if not _ok:
		return
	# nişan alma
	var can_aim := aim_on and not _reloading and _melee_t < 0.0 and _oneshot != "draw"
	aim_w = move_toward(aim_w, 1.0 if can_aim else 0.0, dt / ADS_TIME)
	if can_aim != _was_aim and _oneshot == "" and not _id in HIP_ADS:
		_play_once("aim_in" if can_aim else "aim_out", ADS_TIME, 0.04)
	_was_aim = can_aim
	scoped = _has_scope and _id == "rifle" and aim_w > 0.85
	# doldurma
	if _reloading:
		_reload_t += dt
		var u := (_reload_t - _reload_delay) / _reload_len
		if _reload_t >= _reload_delay and not _reload_started:
			_reload_started = true
			_start_reload()
		for ev: Array in _reload_sfx.duplicate():
			if u >= float(ev[0]):
				sound.emit(ev[1])
				_reload_sfx.erase(ev)
		if u >= 1.0:
			_reloading = false
			_gun_play("base_pose")
	# kürek
	if _melee_t >= 0.0:
		_melee_t += dt
		_melee_step()
	_throw_t = maxf(0.0, _throw_t - dt)
	_update_clips(dt)
	_camera_bone()


## Kürek savuruşu: silah gizlenir, kürek sağ ele geçer, bütün kol düzeni anahtarlara göre savrulur.
func _melee_step() -> void:
	var mp := melee_pose(_melee_t)
	var w: float = mp[2]
	var gun: Node3D = _guns[_id]["node"] if _guns.has(_id) else null
	if gun:
		gun.visible = w < 0.5
	if _shovel:
		_shovel.visible = w >= 0.5
	# sağ el kendi etrafında döner ve hedefe taşınır (kamera etrafında değil)
	var r := Basis.from_euler(Vector3(mp[1]) * (PI / 180.0))
	var target := Transform3D(r, Vector3(mp[0]) - r * HAND_R)
	var home := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	_arms.transform = home.interpolate_with(target * home, w)
	if _shovel:
		# savuruş ekran düzleminde (avucun ileri ekseni etrafında) + vuruşta ağız öne yatar
		var ang := deg_to_rad(float(mp[3]) * w)
		var chop := Basis(Vector3(1, 0, 0), ang) * Basis(Vector3(0, 0, 1), -maxf(0.0, ang) * 0.5)
		_shovel.transform = Transform3D(chop) * _melee_xf
	if _melee_t >= MELEE_TIME:
		_melee_t = -1.0
		_arms.transform = home
		if gun:
			gun.visible = true
		if _shovel:
			_shovel.visible = false


## Paketin kamera kemiği (doldurmada, ateşte hafif sarsıntı): kollar ona göre ters kaydırılır.
func _camera_bone() -> void:
	if _cam_bone < 0 or _melee_t >= 0.0:
		view_tilt = Quaternion.IDENTITY
		return
	# Kamera kemiği klipte oynar (doldururken bakış silaha eğilir). Görüntü paketin çizdiği gibi olsun diye
	# kollar, kamera kemiği dinlenmedeki yerinde kalacak şekilde ters taşınır. Kemik pozu iskelet uzayında;
	# iskelet kol düğümünün içinde döndürülmüş (Arms_Armature), o yüzden dönüşüm o uzaya taşınır (K).
	var cur := _skel.get_bone_global_pose(_cam_bone)
	var home := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	var k := _skel_in_arms
	_arms.transform = home * k * _cam_rest * cur.affine_inverse() * k.affine_inverse()
	# paketin kamerası ne kadar döndüyse oyuncunun bakışı da (yumuşatılmış) o kadar döner: doldururken bakış
	# silaha eğilir, çekerken hafif sallanır — kollar paketin çizdiği gibi, dünya hafifçe yatar
	var r := (home * k * cur * _cam_rest.affine_inverse() * k.affine_inverse() * home.affine_inverse()).basis.get_rotation_quaternion()
	view_tilt = Quaternion.IDENTITY.slerp(r, VIEW_TILT)
