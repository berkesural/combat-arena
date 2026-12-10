class_name BotBrain
extends Node
## Botun beyni: her fizik karesinde bir PlayerInput üretir (oyuncunun klavye/faresi yerine).
## Oyuncuyla aynı kurallar: hareket, silah, tekme, kürek, kanca, el bombası, kayma, dash, savuşturma.
##
## İnsan gibi hissettiren parçalar:
## - Algı: görüş konisi + görüş hattı, silah sesini duyma, son görülen yer ve hız hafızası.
## - Tepki süresi: rakip görüş alanına girince nişan ve ateş gecikmeli başlar.
## - Nişan: hedefe yay ile döner (biraz taşar), başta dağınık, takip ettikçe oturan, kendisi ve hedefi
##   hızlandıkça büyüyen hata. Zaman zaman kafaya nişan.
## - Ateş disiplini: nişan gövde genişliğine oturunca, ağır silahlarda daha sıkı; tetik gecikmesi.
## - Silah seçimi uzaklığa göre (bekleme süreli), boşken / güvendeyken doldurma.
## - Hareket: silaha göre tercih edilen mesafe, düzensiz sağ-sol çalımları, nişan alındığında dash/zıplama,
##   kovalarken kayma ve kayarak zıplama, takılınca zıplama, uçurum kenarı kontrolü.
## - Yol bulma: haritadan çalışma anında pişirilen gezinme ağı; görmeyince son görülen yere gider, arar.
## - Dikey: hedef yukarıdaysa kanca atar; yakında tekme / kürek, gelen bombayı tekmeyle geri yollar,
##   siperdeki hedefe bomba lobu.
## - Siper: doldururken / mermisi bitmişken / canı azken rakibin göremediği en yakın noktaya çekilir,
##   bitince tekrar çıkar. Rakip doldururken ya da canı azken üstüne gider. Uzakta nişan alarak (ADS) atar.

const SKILLS := [
	# tepki(sn), nişan yayı, hata(m), oturma(sn), kafa olasılığı, dash/sn, tetik gecikmesi
	# lead: mermi önü alma payı, parry: mermi savuşturma olasılığı, parkour: hareket araçlarını kullanma sıklığı
	# Brutal'ın farkı nişandan değil hareketten gelir: nişanı Hard'a yakın, parkuru çok daha aktif.
	{"name": "Easy", "react": 0.42, "aim_k": 60.0, "err": 1.1, "settle": 1.4, "floor": 0.6, "head": 0.05, "dodge": 0.25, "trigger": 0.16, "smart": 0.3, "spot": 0.6, "lead": 0.3, "parry": 0.0, "parkour": 0.0},
	{"name": "Normal", "react": 0.27, "aim_k": 110.0, "err": 0.8, "settle": 0.9, "floor": 0.42, "head": 0.15, "dodge": 0.55, "trigger": 0.09, "smart": 0.6, "spot": 1.0, "lead": 0.6, "parry": 0.08, "parkour": 0.25},
	{"name": "Hard", "react": 0.19, "aim_k": 170.0, "err": 0.55, "settle": 0.6, "floor": 0.3, "head": 0.28, "dodge": 0.9, "trigger": 0.05, "smart": 0.85, "spot": 1.4, "lead": 0.85, "parry": 0.25, "parkour": 0.6},
	{"name": "Brutal", "react": 0.16, "aim_k": 200.0, "err": 0.48, "settle": 0.5, "floor": 0.26, "head": 0.3, "dodge": 1.2, "trigger": 0.04, "smart": 1.0, "spot": 2.0, "lead": 0.95, "parry": 0.5, "parkour": 1.0},
]
const FOV_COS := -0.2            # ~200° görüş (insan çevresel görüşü + omuz kontrolü)
const PREF_RANGE := {"luger": 14.0, "smg": 11.0, "shotgun": 5.0, "rifle": 32.0}
const NAV_REPATH := 0.5

var bot: Player
var target: Player
var skill: Dictionary = SKILLS[1]
var rng := RandomNumberGenerator.new()

# algı ve hafıza
var visible := false
var last_seen := Vector3.INF
var last_seen_t := -99.0
var target_vel := Vector3.ZERO
var _seen_for := 0.0
var awareness := 0.0             # 0..1: görüş hattındaki rakibi fark etme (uzakta ve kenarda yavaş)
var _react_left := 0.0
var _t := 0.0

# nişan
var _yaw := 0.0
var _pitch := 0.0
var _yaw_v := 0.0
var _pitch_v := 0.0
var _err := Vector3.ZERO           # hedef çevresinde gezinen nişan hatası (metre)
var _err_goal := Vector3.ZERO
var _err_t := 0.0
var _head_aim := false
var _trigger_wait := 0.0

# hareket
var _strafe := 1.0
var _strafe_t := 0.0
var _hold_t := 0.0                 # dur-nişan: kısa süre yana kaymayı bırak
var _slide_t := 0.0
var _stuck_t := 0.0
var _jump_cd := 0.0
var _dodge_cd := 0.0
var _switch_cd := 0.0
var _grenade_cd := 3.0
var _hook_t := 0.0
var _melee_cd := 0.0
var _path: PackedVector3Array = PackedVector3Array()
var _path_i := 0
var _path_goal := Vector3.INF
var _repath_t := 0.0
var _search_goal := Vector3.INF
var _last_hp := 100.0
var _hurt_t := 0.0
# parkur: kısa süreli bakış (duvara / yere tekme için) ve kayma-zıplama
var _look_goal := Vector3.INF
var _look_t := 0.0
var _look_btn := 0
var _parkour_cd := 1.0
var _slidehop_t := 0.0
var _seen_bullets := {}
var _jump_hold := 0.0
const SPAWN_GRACE := 1.2         # doğduktan sonra bu süre ateş yok (doğar doğmaz vurulmak yok)
var spawn_grace := SPAWN_GRACE
const TELEGRAPH := 0.4           # tek atışta öldüren silahla ateşten önce bu kadar nişan tutulur (parlama görünür)
var aim_hold := 0.0
const HEAVY := ["rifle"]
var _bar_cd := 3.0
var _swing_t := 0.0

# basılı tutulan / tek kare basılan tuşlar
var _held := 0
# siper
var _cover := Vector3.INF
var _cover_t := 0.0
var _taps := 0
var _prev_buttons := 0


func _ready() -> void:
	process_physics_priority = -10            # gövdeden önce düşün (girdi aynı karede uygulanır)
	rng.randomize()
	set_skill(Settings.bot_skill)
	reset()


func set_skill(i: int) -> void:
	skill = SKILLS[clampi(i, 0, SKILLS.size() - 1)]


func reset() -> void:
	spawn_grace = SPAWN_GRACE
	aim_hold = 0.0
	visible = false
	awareness = 0.0
	last_seen = Vector3.INF
	_seen_for = 0.0
	_react_left = 0.0
	_path = PackedVector3Array()
	_search_goal = Vector3.INF
	_hook_t = 0.0
	_held = 0
	_cover = Vector3.INF
	_cover_t = 0.0
	_last_hp = bot.health.max_hp if bot else 100.0
	if bot:
		_yaw = bot.rotation.y
		_pitch = 0.0


# --- saf yardımcılar (test edilir) ---------------------------------------------------------------
## Dünya yönünden bakış açıları (Player.aim_dir'in tersi).
static func yaw_pitch(d: Vector3) -> Vector2:
	d = d.normalized()
	return Vector2(atan2(-d.x, -d.z), asin(clampf(d.y, -1.0, 1.0)))


## Saniyede fark etme hızı (1'e ulaşınca görülür): uzaklık, bakış açısı ve hedefin hızına göre.
static func notice_rate(dist: float, facing: float, speed: float) -> float:
	var r := 7.0 / (1.0 + dist / 12.0)
	r *= 2.5 if facing > 0.85 else (1.0 if facing > 0.3 else 0.35)
	r *= 1.0 + clampf(speed / 12.0, 0.0, 1.5) * 0.6
	return r


## Dünya düzlemindeki istek yönünü bakış açısına göre yerel hareket girdisine çevirir.
static func local_move(world: Vector3, yaw: float) -> Vector2:
	var l := Basis(Vector3.UP, yaw).inverse() * Vector3(world.x, 0.0, world.z)
	return Vector2(l.x, -l.z).limit_length(1.0)


## Uzaklığa göre silah: yakında pompalı, orta mesafede tabanca, uzakta tüfek.
static func pick_weapon(dist: float, ammo: Dictionary) -> String:
	var order: Array
	if dist < 7.5:
		order = ["shotgun", "smg", "luger"]
	elif dist < 20.0:
		order = ["smg", "luger", "shotgun", "rifle"]
	elif dist < 34.0:
		order = ["rifle", "luger", "smg"]
	else:
		order = ["rifle", "luger", "smg"]
	for id: String in order:
		if int(ammo.get(id, 1)) > 0:
			return id
	return String(order[0])


## Ateş penceresi: nişan ile hedef arasındaki açı gövde genişliğinin açısına sığıyor mu.
static func on_target(aim: Vector3, to_target: Vector3, radius: float, tight: float) -> bool:
	var dist := to_target.length()
	if dist < 0.01:
		return true
	var allow := atan(radius / dist) * tight
	return aim.normalized().angle_to(to_target) <= allow


## El bombası lobu için yükselme açısı (düz atış hızıyla, düşük yay).
static func lob_pitch(horiz: float, rise: float) -> float:
	var v := Grenade.THROW_SPEED
	var g := ProjectSettings.get_setting("physics/3d/default_gravity", 9.8) as float
	var x := maxf(horiz, 0.5)
	var disc := v * v * v * v - g * (g * x * x + 2.0 * rise * v * v)
	if disc < 0.0:
		return deg_to_rad(40.0)
	return atan((v * v - sqrt(disc)) / (g * x)) - deg_to_rad(6.0)    # atışa eklenen yukarı hız payı


# --- her fizik karesi ----------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	if bot == null or bot.frozen:
		return
	_t += dt
	_taps = 0
	if target == null or not is_instance_valid(target):
		var ps := get_tree().get_nodes_in_group("human")
		target = ps[0] if not ps.is_empty() else null
	_timers(dt)
	_perceive(dt)
	var aim_goal := _aim_goal()
	var wish := _movement(dt)
	_combat(dt)
	_track(aim_goal, dt)
	# zıplama tuşu kısa süre basılı kalır (değişken zıplama: tek kare basış kısa zıplatırdı)
	if _taps & PlayerInput.JUMP:
		_jump_hold = 0.3
	_jump_hold = maxf(0.0, _jump_hold - dt)
	var buttons := (_held | _taps)
	if _jump_hold > 0.0:
		buttons |= PlayerInput.JUMP
	# tek kare basılanlar bir sonraki karede bırakılır (yeniden basılabilsin diye)
	var inp := PlayerInput.make(local_move(wish, _yaw), buttons, _yaw, _pitch)
	bot.feed(inp)
	_prev_buttons = buttons


func _timers(dt: float) -> void:
	_jump_cd = maxf(0.0, _jump_cd - dt)
	_dodge_cd = maxf(0.0, _dodge_cd - dt)
	_switch_cd = maxf(0.0, _switch_cd - dt)
	_grenade_cd = maxf(0.0, _grenade_cd - dt)
	_melee_cd = maxf(0.0, _melee_cd - dt)
	_trigger_wait = maxf(0.0, _trigger_wait - dt)
	_repath_t = maxf(0.0, _repath_t - dt)
	_hurt_t = maxf(0.0, _hurt_t - dt)
	_look_t = maxf(0.0, _look_t - dt)
	_parkour_cd = maxf(0.0, _parkour_cd - dt)
	spawn_grace = maxf(0.0, spawn_grace - dt)
	_bar_cd = maxf(0.0, _bar_cd - dt)
	if bot.health.hp < _last_hp - 0.5:
		_hurt_t = 0.6
		# vurulan insan döner: görmüyorsa saldırganın yönüne bak
		if target and not visible:
			last_seen = target.global_position
			last_seen_t = _t
	_last_hp = bot.health.hp
	if target == null or not visible:
		aim_hold = 0.0


func _tap(b: int) -> void:
	if not (_prev_buttons & b):
		_taps |= b


# --- algı ----------------------------------------------------------------------------------------
func _perceive(dt: float) -> void:
	var was := visible
	visible = false
	if target == null or target.frozen:
		_seen_for = 0.0
		return
	var eye := bot.aim_origin()
	var tp := target.aim_point()
	var to := tp - eye
	var fwd := Player.aim_dir(_yaw, 0.0)
	var facing := fwd.dot(Vector3(to.x, 0, to.z).normalized())
	var in_fov := facing > FOV_COS or to.length() < 4.0
	var los := in_fov and (_clear(eye, tp) or _clear(eye, target.aim_origin()))
	if los:
		# fark etme: yakın, karşıda, hızlı ya da ateş eden rakip hemen; uzak ve kenardaki yavaş
		var rate := notice_rate(to.length(), facing, target.velocity.length()) * float(skill["spot"])
		awareness = 1.0 if was else minf(1.0, awareness + rate * dt)
		visible = awareness >= 1.0
	else:
		awareness = maxf(0.0, awareness - dt * 0.5)
	if visible:
		if not was:
			_react_left = skill["react"] * rng.randf_range(0.8, 1.3) + (0.15 if _t - last_seen_t > 3.0 else 0.0)
			_err = Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 1), rng.randf_range(-1, 1)).normalized() * skill["err"] * 1.6
			_seen_for = 0.0
		_seen_for += dt
		target_vel = target_vel.lerp(target.velocity, minf(1.0, dt * 6.0))
		last_seen = target.global_position
		last_seen_t = _t
		_search_goal = Vector3.INF
	_react_left = maxf(0.0, _react_left - dt)


func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, [bot.get_rid()])
	return bot.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func heard_shot(pos: Vector3) -> void:
	if not visible:
		last_seen = pos
		last_seen_t = _t
	awareness = minf(1.0, awareness + 0.5)


# --- nişan ---------------------------------------------------------------------------------------
func _aim_goal() -> Vector3:
	var eye := bot.aim_origin()
	if _hook_t > 0.0 and bot.state.hook_on:
		return bot.state.hook_point
	if _look_t > 0.0:
		return _look_goal
	var incoming := _incoming_grenade()
	if incoming:
		return incoming.global_position
	if target == null:
		return eye + Player.aim_dir(_yaw, 0.0) * 10.0
	if visible:
		var base := target.aim_origin() if _head_aim else target.aim_point()
		# hata: hedef etrafında gezinir, takip ettikçe küçülür; hızlar büyütür
		_err_t -= get_physics_process_delta_time()
		if _err_t <= 0.0:
			_err_t = rng.randf_range(0.25, 0.6)
			var mag: float = skill["err"] * (1.0 + target.velocity.length() * 0.08 + bot.velocity.length() * 0.04)
			var fl: float = skill["floor"]
			mag *= exp(-_seen_for / float(skill["settle"])) * (1.0 - fl) + fl
			_err_goal = Vector3(rng.randfn(0, 1), rng.randfn(0, 0.6), rng.randfn(0, 1)) * mag
			_head_aim = rng.randf() < float(skill["head"]) and bot.weapons.current != "shotgun"
		_err = _err.lerp(_err_goal, minf(1.0, get_physics_process_delta_time() * 4.0))
		return lead(bot.aim_origin(), base, target_vel, bot.weapons.pistol.def, float(skill["lead"])) + _err
	if last_seen != Vector3.INF and _t - last_seen_t < 4.0:
		# siperin köşesine, hedefin çıkacağı yere bak (biraz önden)
		return last_seen + Vector3.UP * 1.3 + target_vel * 0.3
	# yol boyunca ileri bak
	if _path_i < _path.size():
		var p := _path[_path_i] + Vector3.UP * 1.5
		if p.distance_to(eye) > 1.0:
			return p
	return eye + Player.aim_dir(_yaw, 0.0) * 10.0


## Nişan, açısal yay ile hedefe döner (az sönümlü: flick sonrası küçük taşma). Tepki süresince yavaş.
func _track(goal: Vector3, dt: float) -> void:
	var eye := bot.aim_origin()
	var want := yaw_pitch(goal - eye)
	var k: float = skill["aim_k"]
	if visible and _react_left > 0.0:
		k *= 0.25
	var zeta := 0.78
	var c := 2.0 * zeta * sqrt(k)
	var dy := wrapf(want.x - _yaw, -PI, PI)
	var dp := want.y - _pitch
	var steps := maxi(1, ceili(dt / 0.008))
	var h := dt / steps
	for i in steps:
		_yaw_v += (k * dy - c * _yaw_v) * h
		_pitch_v += (k * dp - c * _pitch_v) * h
		var my := _yaw_v * h
		var mp := _pitch_v * h
		_yaw += my
		_pitch += mp
		dy -= my
		dp -= mp
	_yaw = wrapf(_yaw, -PI, PI)
	_pitch = Player.clamp_pitch(_pitch)


static func needs_telegraph(weapon: String) -> bool:
	return weapon in HEAVY


## Vurulma tepkisi: [nişan sarsıntısı (m), tetik gecikmesi (sn)]. Kafa ve ağır vuruş daha çok sarsar.
static func stagger_for(dmg: float, part: String) -> Vector2:
	var k := clampf(dmg / 60.0, 0.15, 1.5) * (1.5 if part == "head" else 1.0)
	return Vector2(0.5 * k, 0.12 + 0.18 * k)


## Vurulunca: nişan savrulur, ateş gecikir, ağır vuruşta kısa an durur; tutulan ağır atış bozulur.
func on_hurt(d: DamageInfo) -> void:
	var st := stagger_for(d.amount, d.part)
	_err += Vector3(rng.randfn(0, 1), rng.randfn(0, 0.6), rng.randfn(0, 1)).normalized() * st.x
	_trigger_wait = maxf(_trigger_wait, st.y)
	aim_hold = 0.0
	if d.amount >= 50.0:
		_hold_t = maxf(_hold_t, 0.18)


## Mermi önü alma: hedefin uçuş süresi boyunca gideceği yer (+ düşüş telafisi), pay kadar.
static func lead(eye: Vector3, at: Vector3, vel: Vector3, def: Dictionary, amount: float) -> Vector3:
	var speed := float(def.get("speed", 0.0))
	if speed <= 0.0:
		return at
	var t := eye.distance_to(at) / speed
	var g := float(def.get("drop", Bullet.GRAVITY))
	return at + vel * t * amount + Vector3.UP * 0.5 * g * t * t


## Mermi yolu bu noktaya ne kadar yaklaşır ve ne zaman: [mesafe, süre]. Uzaklaşıyorsa süre < 0.
static func approach(pos: Vector3, vel: Vector3, p: Vector3) -> Vector2:
	var v2 := vel.length_squared()
	if v2 < 0.01:
		return Vector2(pos.distance_to(p), -1.0)
	var t := (p - pos).dot(vel) / v2
	return Vector2((pos + vel * t).distance_to(p), t)


# --- dövüş ---------------------------------------------------------------------------------------
func _combat(_dt: float) -> void:
	var w := bot.weapons
	# gelen bombayı tekmeyle geri yolla
	var g := _incoming_grenade()
	if g and Weapons.parry_hits(bot.aim_origin(), Player.aim_dir(_yaw, _pitch), g.global_position) and rng.randf() < float(skill["smart"]):
		_tap(PlayerInput.PARRY)
		return
	# gelen mermi: her mermi için bir kez karar ver (beceri olasılığı), yetişecekse F
	for b in get_tree().get_nodes_in_group("projectile"):
		if not (b is Bullet) or (b as Bullet).shooter == bot:
			continue
		var bb := b as Bullet
		var ap := approach(bb.global_position, bb.velocity, bot.aim_origin())
		if ap.x < 1.4 and ap.y > 0.0 and ap.y < 0.15:
			var id := bb.get_instance_id()
			if not _seen_bullets.has(id):
				_seen_bullets[id] = rng.randf() < float(skill["parry"])
				if _seen_bullets.size() > 64:
					_seen_bullets.clear()
			if _seen_bullets[id]:
				_tap(PlayerInput.PARRY)
				return
	# parkur bakışı hizalandıysa tekmeyi at
	if _look_t > 0.0 and _look_btn != 0:
		if on_target(Player.aim_dir(_yaw, _pitch), _look_goal - bot.aim_origin(), 0.6, 2.0):
			_tap(_look_btn)
			_look_btn = 0
			_look_t = minf(_look_t, 0.08)
	if target == null or target.frozen:
		return
	var dist := bot.global_position.distance_to(target.global_position)
	# silah seçimi (uzaklığa göre, sık değiştirmeden)
	if _switch_cd <= 0.0 and (visible or dist < 25.0):
		var ammo := {}
		for id: String in w.guns:
			ammo[id] = (w.guns[id] as WeaponState).ammo
		var best := pick_weapon(dist, ammo)
		if best != w.current and (w.pistol.ammo == 0 or rng.randf() < 0.7):
			w.select(best)
			_switch_cd = rng.randf_range(1.6, 2.6)
	# yakın dövüş: kürek (can azsa öldürücü) ya da tekme
	if visible and dist < 2.3 and _melee_cd <= 0.0:
		if target.health.hp <= 60.0 or rng.randf() < 0.35:
			_tap(PlayerInput.MELEE)
		else:
			_tap(PlayerInput.PUNCH)
		_melee_cd = rng.randf_range(0.5, 0.9)
		return
	# nişan alarak (ADS) atış: uzakta, akıllı bot; pompalıda orta mesafede
	if visible and _react_left <= 0.0 and float(skill["smart"]) >= 0.6 and not w.pistol.reloading() \
			and (dist > 9.0 if w.current != "shotgun" else dist > 4.0 and dist < 14.0):
		_held |= PlayerInput.AIM
	# ateş
	if visible and _react_left <= 0.0:
		var to := (target.aim_origin() if _head_aim else target.aim_point()) - bot.aim_origin()
		# insan gibi: nişan "aşağı yukarı" oturunca basar (bazen ıskalar); ağır silahta biraz daha sabırlı
		var tight := 1.1 if w.current == "rifle" else 1.6
		var radius := 0.35 if not _head_aim else 0.22
		if w.current == "shotgun":
			radius = 1.0
		to = lead(bot.aim_origin(), bot.aim_origin() + to, target_vel, w.pistol.def, float(skill["lead"])) - bot.aim_origin()
		var aligned := on_target(Player.aim_dir(_yaw, _pitch), to, radius, tight)
		# tek atışta öldürebilen silah: ateşten önce nişanı tutar, bu sürede parlama görünür (uyarı)
		var pdt := get_physics_process_delta_time()
		if needs_telegraph(w.current):
			# nişana yakınken dolar (gevşek tolerans), kayınca yavaş boşalır: nişan titremesi uyarıyı sıfırlamaz
			var near_aim := on_target(Player.aim_dir(_yaw, _pitch), to, radius * 2.5, tight * 2.0)
			aim_hold = minf(TELEGRAPH * 1.5, aim_hold + pdt) if near_aim else maxf(0.0, aim_hold - pdt * 1.5)
		else:
			aim_hold = 0.0
		var ready_heavy := not needs_telegraph(w.current) or aim_hold >= TELEGRAPH
		if aligned and ready_heavy and spawn_grace <= 0.0 and w.pistol.can_fire() and w.switch_t <= 0.0:
			if _trigger_wait <= 0.0:
				aim_hold = 0.0
				_tap(PlayerInput.FIRE)
				_trigger_wait = float(skill["trigger"]) * rng.randf_range(0.5, 1.5) + float(w.pistol.def["interval"]) * 0.2
	# boşken ya da güvendeyken doldur
	if w.pistol.ammo == 0 or (not visible and _t - last_seen_t > 1.5 and w.pistol.ammo < int(w.pistol.def["mag"])):
		_tap(PlayerInput.RELOAD)
	# siperdeki hedefe bomba
	if not visible and w.grenades > 0 and _grenade_cd <= 0.0 and last_seen != Vector3.INF and _t - last_seen_t < 2.5:
		var off := last_seen - bot.global_position
		var horiz := Vector2(off.x, off.z).length()
		if horiz > 8.0 and horiz < 28.0 and rng.randf() < float(skill["smart"]):
			var yp := yaw_pitch(Vector3(off.x, 0, off.z))
			_yaw = yp.x
			_pitch = lob_pitch(horiz, off.y)
			_tap(PlayerInput.GRENADE)
			_grenade_cd = rng.randf_range(5.0, 9.0)


## Siper kararı (saf, test edilir): doldururken / mermisizken (yakın değilse) ya da canı azken ve
## rakip belirgin önde ise. Akıllı olmayan bot (Easy) siper aramaz.
static func wants_cover(reloading: bool, my_hp: float, their_hp: float, dist: float, smart: float) -> bool:
	if smart < 0.5:
		return false
	if reloading and dist > 6.0:
		return true
	return my_hp < 35.0 and their_hp > my_hp + 15.0


## Bastırma kararı (saf): rakip dolduruyorsa ya da canı azsa ve ben daha iyi durumdaysam.
static func press_target(their_reloading: bool, their_hp: float, my_hp: float) -> bool:
	return their_reloading or (their_hp < 40.0 and my_hp > their_hp + 10.0)


## Rakibin göremediği, bana en yakın yürünebilir nokta (yoksa INF).
func _find_cover() -> Vector3:
	var me := bot.global_position
	var eye := target.aim_origin()
	var best := Vector3.INF
	var best_d := INF
	var nav_map := bot.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		return best
	for i in 14:
		var a := TAU * float(i) / 14.0 + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(4.0, 13.0)
		var p := NavigationServer3D.map_get_closest_point(nav_map, me + Vector3(cos(a), 0, sin(a)) * r)
		if absf(p.y - me.y) > 3.0:
			continue
		var d := p.distance_to(me)
		# saklanırken rakibin yanından geçme: nokta rakibe benden daha yakın olmasın
		if d >= best_d or p.distance_to(target.global_position) < me.distance_to(target.global_position) - 1.0:
			continue
		if _clear(eye, p + Vector3.UP * 1.2) or _clear(eye, p + Vector3.UP * 0.5):
			continue
		best = p
		best_d = d
	return best


func _incoming_grenade() -> Node3D:
	for g in get_tree().get_nodes_in_group("projectile"):
		var n := g as Node3D
		if n == null:
			continue
		var rel := n.global_position - bot.aim_origin()
		var v: Vector3 = n.get("linear_velocity") if "linear_velocity" in n else Vector3.ZERO
		if rel.length() < 3.2 and v.dot(-rel) > 0.0:
			return n
	return null


# --- hareket -------------------------------------------------------------------------------------
## Dünya düzleminde istek yönü (uzunluk ≤ 1) döner; zıplama, kayma, dash, kanca tuşlarını ayarlar.
func _movement(dt: float) -> Vector3:
	_held = 0
	# hedefi görmüyorken bara asılı kalmasın
	if bot.state.hanging and not (target and visible):
		_swing_t += dt
		if _swing_t > 0.4:
			_tap(PlayerInput.JUMP)
			_swing_t = 0.0
		return Vector3.ZERO
	var me := bot.global_position
	var grounded := bot.is_on_floor()
	var wish := Vector3.ZERO
	_cover_t -= dt
	if target and visible and wants_cover(bot.weapons.pistol.reloading() or bot.weapons.pistol.ammo == 0,
			bot.health.hp, target.health.hp, me.distance_to(target.global_position), float(skill["smart"])):
		if _cover == Vector3.INF or _cover_t <= 0.0:
			_cover = _find_cover()
			_cover_t = 1.2
		wish = _go(_cover, dt) if _cover != Vector3.INF else _engage(dt)
	elif target and visible:
		wish = _engage(dt)
		_cover = Vector3.INF
	elif _cover != Vector3.INF and bot.weapons.pistol.reloading() and _t - last_seen_t < 4.0:
		# siperde doldurmayı bitir, sonra çık (son görülen yere yürümek kafayı uzatmak olurdu)
		wish = _go(_cover, dt) if me.distance_to(_cover) > 1.2 else Vector3.ZERO
	elif last_seen != Vector3.INF and _t - last_seen_t < 8.0:
		wish = _go(last_seen, dt)
		if me.distance_to(last_seen) < 2.0:
			last_seen_t = -99.0                # vardı, yok: aramaya geç
	else:
		if _search_goal == Vector3.INF or me.distance_to(_search_goal) < 2.5 or _t - last_seen_t > 30.0 and rng.randf() < 0.002:
			_search_goal = _random_nav_point(me, 25.0)
		wish = _go(_search_goal, dt) * 0.8
	wish = _avoid(wish)
	# takılma: hareket isteniyor ama gidemiyor
	if wish.length() > 0.5 and bot.horizontal_speed() < 1.2 and grounded:
		_stuck_t += dt
	else:
		_stuck_t = 0.0
	if _stuck_t > 0.45 and _jump_cd <= 0.0:
		_tap(PlayerInput.JUMP)
		_jump_cd = 0.5
		_strafe = -_strafe
	if _stuck_t > 1.6:
		_path = PackedVector3Array()
		_stuck_t = 0.0
	# kayma: kovalarken hızlıyken kısa kaymalar, kayarken zıplayarak hız korunur
	if _slide_t > 0.0:
		_slide_t -= dt
		_held |= PlayerInput.CROUCH
		if _slide_t <= 0.0 and grounded and rng.randf() < 0.6:
			_tap(PlayerInput.JUMP)
	elif grounded and bot.horizontal_speed() > 10.5 and wish.length() > 0.8 and rng.randf() < dt * 0.6 \
			and not (target and visible and bot.global_position.distance_to(target.global_position) < 8.0):
		_slide_t = rng.randf_range(0.35, 0.8)
	# kanca: hedef yüksekteyse ya da çok uzaktaysa
	_hook(dt)
	return wish


## Görürken: tercih edilen mesafeyi koru, düzensiz çalımlarla yana kay, nişan alınınca kaç.
func _engage(dt: float) -> Vector3:
	var me := bot.global_position
	var to := target.global_position - me
	var flat := Vector3(to.x, 0, to.z)
	var dist := flat.length()
	var dir := flat / maxf(dist, 0.01)
	var side := dir.cross(Vector3.UP)
	var pref: float = PREF_RANGE.get(bot.weapons.current, 14.0)
	# rakip doldururken ya da canı azken bastır: mesafeyi kapat
	if press_target(target.weapons.pistol.reloading() if target.weapons else false, target.health.hp, bot.health.hp):
		pref = minf(pref, 6.0)
	var radial := clampf((dist - pref) / 5.0, -1.0, 1.0)
	_strafe_t -= dt
	if _strafe_t <= 0.0:
		_strafe = -_strafe if rng.randf() < 0.75 else _strafe
		_strafe_t = rng.randf_range(0.3, 1.1)
		# bazen dur-nişan (ağır silahlarda daha sık): insanlar ateşten önce durur
		if bot.weapons.current == "rifle" and rng.randf() < 0.35:
			_hold_t = rng.randf_range(0.25, 0.5)
	_hold_t -= dt
	var wish := dir * radial + side * _strafe * (0.0 if _hold_t > 0.0 else 0.9)
	# arada zıplayarak çalım (orta mesafede, insanların yaptığı gibi)
	if bot.is_on_floor() and _jump_cd <= 0.0 and dist > 6.0 and rng.randf() < dt * 0.5 * float(skill["smart"]):
		_tap(PlayerInput.JUMP)
		_jump_cd = rng.randf_range(0.8, 2.0)
	# yükseklik farkı büyükse ve yol varsa yola göre git
	if absf(to.y) > 2.5 and dist > 4.0:
		var path_dir := _go(target.global_position, dt)
		wish = (path_dir + side * _strafe * 0.4).limit_length(1.0)
	# kaçınma: rakip bana nişan alıyorsa dash ya da zıpla
	var their_aim := Player.aim_dir(target._yaw, target._pitch)
	var to_me := (bot.aim_point() - target.aim_origin()).normalized()
	var aimed := their_aim.dot(to_me) > cos(deg_to_rad(4.0))
	if (aimed or _hurt_t > 0.0) and _dodge_cd <= 0.0 and rng.randf() < float(skill["dodge"]) * dt * 3.0:
		if bot.state.stamina >= 1.0 and rng.randf() < 0.65:
			wish = side * (1.0 if rng.randf() < 0.5 else -1.0)
			_tap(PlayerInput.DASH)
		elif bot.is_on_floor():
			_tap(PlayerInput.JUMP)
		_dodge_cd = rng.randf_range(0.7, 1.6)
	wish = _parkour(wish, to, dist, dt)
	# uzaktaysa ve açık alandaysa dash ile mesafe kapat
	if dist > pref + 12.0 and bot.state.stamina > 2.5 and _dodge_cd <= 0.0 and rng.randf() < dt:
		_tap(PlayerInput.DASH)
		_dodge_cd = 1.0
	return wish.limit_length(1.0)


## Parkur: kayma-zıplama ile hız, yere tekmeyle yükseğe sıçrama, havada duvara tekmeyle yön değiştirme.
## Sıklığı beceri seviyesinin "parkour" değeri belirler; Brutal bunları sürekli kullanır.
func _parkour(wish: Vector3, to: Vector3, dist: float, dt: float) -> Vector3:
	var pk: float = skill["parkour"]
	if pk <= 0.0:
		return wish
	var grounded := bot.is_on_floor()
	# bara asılıyken: hedefe doğru pompala, hız hedefe dönük ve yükselirken zıplayarak bırak
	if bot.state.hanging:
		_swing_t += dt
		_jump_hold = 0.0                         # bara atlayış tuşu bırakılsın: bırakış basışı kayda geçsin
		var to_t := Vector3(to.x, 0.0, to.z).normalized()
		var v := bot.velocity
		var hv2 := Vector3(v.x, 0.0, v.z)
		if _swing_t > 0.15 and ((hv2.dot(to_t) > 7.0 and v.y > -3.0) or _swing_t > 2.2):
			_tap(PlayerInput.JUMP)
			_bar_cd = rng.randf_range(2.0, 4.0)
		var tang := Movement.swing_tangent(bot.state) * signf(bot.state.swing_omega if absf(bot.state.swing_omega) > 0.05 else 1.0)
		return Vector3(tang.x, 0.0, tang.z).normalized() if Vector3(tang.x, 0.0, tang.z).dot(to_t) > -0.2 else -Vector3(tang.x, 0.0, tang.z).normalized()
	_swing_t = 0.0
	# yakında hedef yönünde bir bar varsa koşup atla, tutun (salınarak hız ve yön kazan)
	if grounded and _bar_cd <= 0.0:
		var bar_wish := _bar_approach(to)
		if bar_wish != Vector3.ZERO:
			if rng.randf() > pk:                 # bu seferlik vazgeç (beceri: ne sıklıkla barı kullanır)
				_bar_cd = 2.0
				return wish
			return bar_wish
	var hv := Vector3(bot.velocity.x, 0, bot.velocity.z)
	# kayma-zıplama: koşarken çömel, kısa kaymadan sonra zıpla (hız korunur, hedef zorlaşır)
	if _slidehop_t > 0.0:
		_slidehop_t -= dt
		_held |= PlayerInput.CROUCH
		if _slidehop_t <= 0.0 and grounded:
			_tap(PlayerInput.JUMP)
		return wish
	if _parkour_cd > 0.0 or _look_t > 0.0:
		return wish
	# hedef epey yukarıdaysa ve yakınsa: yere bak, tekmeyle sıçra
	if grounded and to.y > 2.2 and dist < 9.0 and rng.randf() < pk * dt * 4.0:
		_look(bot.global_position + hv.normalized() * 0.4 + Vector3.DOWN * 0.2, PlayerInput.PUNCH, 0.35)
		_parkour_cd = rng.randf_range(1.2, 2.2)
		return wish
	# havada, yana duvar varsa: duvara tekmeyle sekip yön değiştir
	if not grounded and bot.velocity.y < 3.0:
		var side := Vector3(wish.x, 0, wish.z).normalized() if wish.length() > 0.1 else hv.normalized()
		for d: Vector3 in [side, side.cross(Vector3.UP), -side.cross(Vector3.UP)]:
			if d.length() < 0.5:
				continue
			var eye := bot.aim_origin()
			var q := PhysicsRayQueryParameters3D.create(eye, eye + d * 1.6, 1, [bot.get_rid()])
			var r := bot.get_world_3d().direct_space_state.intersect_ray(q)
			if not r.is_empty() and absf((r["normal"] as Vector3).y) < 0.5 and rng.randf() < pk * 0.5:
				_look(r["position"], PlayerInput.PUNCH, 0.25)
				_parkour_cd = rng.randf_range(0.8, 1.6)
				return wish
		# yere yakın düşerken pogo tekmesi (havada kalma, hedefin kafasına doğru)
		if bot.velocity.y < -6.0 and rng.randf() < pk * dt * 2.0:
			_look(bot.global_position + Vector3.DOWN * 0.5 + hv.normalized() * 0.3, PlayerInput.PUNCH, 0.3)
			_parkour_cd = rng.randf_range(1.5, 2.5)
			return wish
	# hızlı koşarken kayma-zıplama
	if grounded and hv.length() > 8.0 and dist > 7.0 and rng.randf() < pk * dt * 1.5:
		_slidehop_t = rng.randf_range(0.25, 0.45)
		_parkour_cd = rng.randf_range(1.0, 2.0)
	return wish


## Hedef yönündeki bara koşu: uygun bar yoksa sıfır. Yeterince yakın ve hızlıyken zıplar.
func _bar_approach(to: Vector3) -> Vector3:
	var me := bot.global_position
	var to_t := Vector3(to.x, 0.0, to.z).normalized()
	for bar: Array in bot.bars:
		var hands := me + Vector3.UP * Movement.HANG_OFFSET
		var p := Movement.closest_on_segment(hands, bar[0], bar[1])
		var d := Vector3(p.x - me.x, 0.0, p.z - me.z)
		var dist := d.length()
		var beyond := Vector3(to.x, 0.0, to.z).length() > dist + 3.0          # hedef barın ötesinde
		if dist < 1.5 or dist > 14.0 or not beyond or absf(p.y - hands.y) > 2.0 or d.normalized().dot(to_t) < 0.4:
			continue
		var hs := Vector2(bot.velocity.x, bot.velocity.z).length()
		if dist < 4.6 and hs > 8.0 and _jump_cd <= 0.0:
			_tap(PlayerInput.JUMP)
			_jump_cd = 0.6
			_bar_cd = 1.0
		return d.normalized()
	return Vector3.ZERO


func _look(at: Vector3, btn: int, t: float) -> void:
	_look_goal = at
	_look_btn = btn
	_look_t = t


## Gezinme ağı üzerinde hedefe yürü. Ağ yoksa düz git.
func _go(goal: Vector3, _dt: float) -> Vector3:
	var me := bot.global_position
	var nav_map := bot.get_world_3d().navigation_map
	if _repath_t <= 0.0 or _path_goal.distance_to(goal) > 2.0 or _path_i >= _path.size():
		_repath_t = NAV_REPATH
		_path_goal = goal
		_path = NavigationServer3D.map_get_path(nav_map, me, goal, true) if NavigationServer3D.map_get_iteration_id(nav_map) > 0 else PackedVector3Array()
		_path_i = 1 if _path.size() > 1 else 0
	while _path_i < _path.size() and Vector2(_path[_path_i].x - me.x, _path[_path_i].z - me.z).length() < 0.8:
		_path_i += 1
	var next := goal if _path_i >= _path.size() else _path[_path_i]
	var d := Vector3(next.x - me.x, 0, next.z - me.z)
	# yol yukarı basamak/kenar istiyorsa ileri basmak tırmanmayı tetikler; yüksek duvar için zıpla
	if next.y > me.y + 0.9 and d.length() < 2.5 and bot.is_on_floor() and _jump_cd <= 0.0:
		_tap(PlayerInput.JUMP)
		_jump_cd = 0.6
	return d.normalized() if d.length() > 0.05 else Vector3.ZERO


func _random_nav_point(around: Vector3, radius: float) -> Vector3:
	var nav_map := bot.get_world_3d().navigation_map
	var p := around + Vector3(rng.randf_range(-radius, radius), 0, rng.randf_range(-radius, radius))
	if NavigationServer3D.map_get_iteration_id(nav_map) > 0:
		return NavigationServer3D.map_get_closest_point(nav_map, p)
	return p


## Önündeki engel ve uçurum: alçak engelde zıpla, duvar / boşlukta yönü saptır.
func _avoid(wish: Vector3) -> Vector3:
	if wish.length() < 0.1:
		return wish
	var space := bot.get_world_3d().direct_space_state
	var me := bot.global_position
	var dir := wish.normalized()
	var knee := space.intersect_ray(PhysicsRayQueryParameters3D.create(me + Vector3.UP * 0.5, me + Vector3.UP * 0.5 + dir * 1.3, 1, [bot.get_rid()]))
	if not knee.is_empty():
		var chest := space.intersect_ray(PhysicsRayQueryParameters3D.create(me + Vector3.UP * 1.9, me + Vector3.UP * 1.9 + dir * 1.5, 1, [bot.get_rid()]))
		if chest.is_empty() and bot.is_on_floor() and _jump_cd <= 0.0:
			_tap(PlayerInput.JUMP)                # alçak siper: üstünden atla (tırmanma devralır)
			_jump_cd = 0.5
		elif not chest.is_empty():
			var n: Vector3 = knee["normal"]
			wish = (wish - Vector3(n.x, 0, n.z) * wish.dot(Vector3(n.x, 0, n.z))).normalized() * wish.length()
	# uçurum: 1.4 m önde 3.5 m içinde zemin yoksa yana kay (hedef aşağıdaysa izin ver)
	if bot.is_on_floor() and not (target and visible and target.global_position.y < me.y - 2.0):
		var ahead := me + dir * 1.4 + Vector3.UP * 0.3
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 3.8, 1, [bot.get_rid()]))
		if ground.is_empty():
			_strafe = -_strafe
			wish = dir.cross(Vector3.UP) * _strafe * wish.length()
	return wish


## Kanca: hedef 3 m'den yüksekte ya da 30 m'den uzakta ve görülüyorsa, hedefin yakınına tutun ve çekil.
func _hook(dt: float) -> void:
	if bot.state.hook_on:
		_hook_t -= dt
		var near := bot.global_position.distance_to(bot.state.hook_point) < 4.5
		if _hook_t > 0.0 and not near:
			_held |= PlayerInput.GRAPPLE
		elif near and _jump_cd <= 0.0:
			_tap(PlayerInput.JUMP)                # varınca zıplayarak bırak (yukarı fırlar)
			_jump_cd = 0.4
		return
	if target == null or not visible or _hook_t > -1.5:
		_hook_t -= dt
		return
	var to := target.global_position - bot.global_position
	var want := (to.y > 3.0 and Vector2(to.x, to.z).length() < 35.0) or to.length() > 32.0
	# tutunma noktası hedefin yakınında olmalı (dış duvarın tepesine çıkıp oyundan kopmasın)
	var ok := bot.hook_target != Vector3.INF and bot.hook_target.distance_to(target.global_position) < 9.0 \
			and bot.hook_target.y < target.global_position.y + 3.0
	if want and ok and rng.randf() < float(skill["smart"]) * dt * 2.0 * (1.0 + 2.0 * float(skill["parkour"])):
		_hook_t = 1.4
		_tap(PlayerInput.GRAPPLE)
		_held |= PlayerInput.GRAPPLE
