class_name Player
extends CharacterBody3D
## Birinci şahıs oyuncu. Her fizik adımında girdi bir PlayerInput kaydına çevrilir,
## Movement.step yeni hızı hesaplar, move_and_slide çarpışmayı çözer.
## Kamera: hıza göre görüş açısı, yana eğilme, adım sallanması, iniş çöküşü, ateş tepmesi.

signal landed(speed: float)
signal dashed
signal slid
signal climbed                    # ivmeyle duvara koşup tırmanmaya başladı
signal step
signal grappled(hit: bool)
signal hook_released
signal hung
signal mantled
signal wall_slide_changed(on: bool)
signal hurt(d: DamageInfo)               # çevrimdışı: bot vurdu
signal died(d: DamageInfo)

const EYE := 1.6
const EYE_SLIDE := 0.75
const FOV_BOOST := 10.0
const LAYER := 2

var state := MoveState.new()
var bars: Array = []               # asılınabilen barlar [[a, b], ...] (MapKit.bars)
var rope: GrappleRope
var _hook_cd := 0.0
var hook_target := Vector3.INF     # nişandaki kancalanabilir nokta (HUD için)
var _aim_sphere: SphereShape3D
var look_locked := false           # silah tekerleği açıkken fare bakışı döndürmez
var menu_open := false             # çok oyunculu: menü açıkken oyun durmaz, sadece girdi kesilir
var frozen := false                # çok oyunculu: ölüyken girdi ve hareket yok (yeniden doğmayı bekler)
var move_accel := 0.0               # yatay hızın değişimi (m/s², yumuşatılmış; F3 hareket paneli)
var _last_hs := 0.0
var _swing_t := 0.0
var _zoom := 1.0
var _swing_bump := 0.0                    # nişan yakınlaşması (1: yok)
var logic_ms := 0.0                # son fizik karesinde oyuncu + silah kodunun süresi (F3 paneli)
var head: Node3D
var cam: Camera3D
var weapons: Weapons
var viewmodel: Viewmodel
var health := Health.new().setup(100.0)
var is_bot := false                # yapay zekâ gövdesi: kamera, eller, bacak ve fare yok; girdiyi BotBrain verir
var _head_shape: CollisionShape3D
var _trauma := 0.0
var _fov_punch := 0.0
var _fov_base := 100.0
var _shake_t := 0.0
var _step_dist := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _prev: PlayerInput
var _scripted: PlayerInput
var _tick := 0
var _was_floor := true
var _fall_speed := 0.0
var _dip := 0.0
# gövde ağırlığı: kamera yüksekliği yaylı (iniş ve adımlarda diz bükülür, taşıp oturur) ve ivmeye göre öne/arkaya eğilir
const HEAD_K := 230.0
const HEAD_ZETA := 0.5
var _eye_base := EYE
var _hy := 0.0
var _hy_v := 0.0
var _lean := 0.0
var _prev_vel := Vector3.ZERO
var _roll := 0.0
var _kick := 0.0
# boyun: kamera eğimi ve yatışı ayrı yaylar; iniş başı öne sallar, kalkış geri atar, yanal ivme gövdeyi yatırır
const NECK_K := 140.0
const NECK_ZETA := 0.55
var _np := 0.0
var _np_v := 0.0
var _nr := 0.0
var _nr_v := 0.0
var _capsule: CapsuleShape3D
var _shape: CollisionShape3D
var _stand_shape: CapsuleShape3D     # tırmanma: kenarın üstünde ayakta duracak yer var mı
var _air_t := 0.0
var legs: FpLegs                         # birinci şahısta kendi bacakların
var _scrape: CPUParticles3D              # duvar kayarken toz/kıvılcım


static func clamp_pitch(p: float) -> float:
	return clampf(p, -deg_to_rad(89.0), deg_to_rad(89.0))


## Nişan yönü: girdi açılarından (kameranın sarsıntı/tepmesinden bağımsız; KT2'de sunucu da aynısını hesaplar).
static func aim_dir(yaw: float, pitch: float) -> Vector3:
	return Basis.from_euler(Vector3(clamp_pitch(pitch), yaw, 0.0)) * Vector3.FORWARD


func aim_origin() -> Vector3:
	return global_position + Vector3(0, head.position.y, 0)


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 1
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(46.0)
	floor_constant_speed = true
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.4
	_capsule.height = 1.8
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = 0.9
	add_child(_shape)
	_shape.set_meta("part", "body")
	# kafa: isabet bölgesi (kapsülün içinde; çarpışmayı değiştirmez)
	_head_shape = CollisionShape3D.new()
	var hs := SphereShape3D.new()
	hs.radius = 0.22
	_head_shape.shape = hs
	_head_shape.position.y = 1.62
	_head_shape.set_meta("part", "head")
	add_child(_head_shape)
	head = Node3D.new()
	head.position.y = EYE
	add_child(head)
	cam = Camera3D.new()
	cam.fov = Settings.fov
	cam.near = 0.03
	cam.far = 500.0
	cam.top_level = true                      # her karede ara değerlenmiş konumdan yerleştirilir
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	head.add_child(cam)
	# hafif dolgu ışığı: karanlıkta kollar ve yakın zemin seçilsin (gölgesiz, kısa menzil)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.0, 0.25, 0.1)
	fill.light_color = Color(1.0, 0.78, 0.6)
	fill.light_energy = 0.9
	fill.omni_range = 5.0
	fill.omni_attenuation = 1.6
	fill.light_volumetric_fog_energy = 0.0
	fill.light_specular = 0.3
	if is_bot:
		fill.queue_free()
		collision_layer = Dummy.LAYER          # oyuncunun silahları vurabilsin
	else:
		cam.add_child(fill)
		cam.current = true
		viewmodel = Viewmodel.new()
		cam.add_child(viewmodel)
		legs = FpLegs.new()
		add_child(legs)
	_scrape = CPUParticles3D.new()
	_scrape.emitting = false
	_scrape.amount = 24
	_scrape.lifetime = 0.45
	_scrape.local_coords = false
	_scrape.direction = Vector3.UP
	_scrape.spread = 35.0
	_scrape.initial_velocity_min = 1.0
	_scrape.initial_velocity_max = 3.0
	_scrape.gravity = Vector3(0, -6, 0)
	_scrape.scale_amount_min = 0.5
	_scrape.scale_amount_max = 1.2
	var sm := BoxMesh.new()
	sm.size = Vector3(0.03, 0.03, 0.03)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.85, 0.8, 0.7)
	sm.material = smat
	_scrape.mesh = sm
	_scrape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_scrape)
	weapons = Weapons.new()
	weapons.player = self
	weapons.viewmodel = viewmodel
	if not is_bot:
		weapons.shovel = WeaponDefs.WEAPONS[Settings.MELEE_IDS[Settings.melee]]
	add_child(weapons)
	_yaw = rotation.y
	add_child(health)
	if not is_bot:
		Input.use_accumulated_input = false     # fare hareketi kare kare birikip gecikmesin


## Çevrimdışı hasar (bot ↔ oyuncu). Ölünce durur; yeniden doğmayı main yönetir.
func take_hit(d: DamageInfo) -> void:
	if frozen or health.hp <= 0.0:
		return
	health.take(d)
	hurt.emit(d)
	if health.hp <= 0.0:
		frozen = true
		_stop_effects()
		died.emit(d)


## Ölünce / yeniden doğunca: duvar kayma sesi ve tozu, kanca ipi, savuşturma penceresi kapanır.
func _stop_effects() -> void:
	if _scrape and _scrape.emitting:
		_scrape.emitting = false
		wall_slide_changed.emit(false)
	state.hook_on = false
	if rope:
		rope.hide_rope()
	if weapons:
		weapons.halt()


## Yeniden doğ: hız, hareket durumu, düşüş hızı (iniş sarsıntısı) ve kamera yayları sıfırlanır.
func reset_motion() -> void:
	_stop_effects()
	velocity = Vector3.ZERO
	state = MoveState.new()
	_fall_speed = 0.0
	_air_t = 0.0
	_was_floor = true
	_trauma = 0.0
	_fov_punch = 0.0
	_dip = 0.0
	_hy = 0.0
	_hy_v = 0.0
	_np = 0.0
	_np_v = 0.0
	_nr = 0.0
	_nr_v = 0.0
	_kick = 0.0
	_lean = 0.0
	_roll = 0.0
	_hook_cd = 0.0
	_prev_vel = Vector3.ZERO


## Haritadan düşünce: son sağlam zemine (gezinme ağındaki en yakın yürünebilir noktaya) geri ışınlan;
## can ve silahlar korunur, hız sıfırlanır. Zemin bilinmiyorsa fallback.
func teleport_back(fallback: Vector3) -> void:
	var at := fallback if last_ground == Vector3.INF else last_ground
	var nav_map := get_world_3d().navigation_map
	if last_ground != Vector3.INF and NavigationServer3D.map_get_iteration_id(nav_map) > 0:
		var p := NavigationServer3D.map_get_closest_point(nav_map, last_ground)
		if p.distance_to(last_ground) < 6.0:
			at = p
	global_position = at + Vector3.UP * 0.1
	reset_motion()
	reset_physics_interpolation()
	fov_punch(6.0)


func aim_point() -> Vector3:
	return global_position + Vector3(0, 1.2, 0)


func part_for_shape(shape_idx: int) -> String:
	var node := shape_owner_get_owner(shape_find_owner(shape_idx)) as Node
	return node.get_meta("part", "body") if node else "body"


## Baş yayının bir adımı: [konum, hız] (alt adımlı, büyük karede patlamaz).
static func head_spring(x: float, v: float, dt: float) -> Vector2:
	return spring(x, v, dt, HEAD_K, HEAD_ZETA)


## Sönümlü yay adımı (alt adımlı): [konum, hız].
static func spring(x: float, v: float, dt: float, k: float, zeta: float) -> Vector2:
	var steps := maxi(1, ceili(dt / 0.008))
	var h := dt / steps
	var c := 2.0 * zeta * sqrt(k)
	for i in steps:
		v += (-k * x - c * v) * h
		x += v * h
	return Vector2(x, v)


## Duman testi ve ileride ağ: girdiyi dışarıdan ver (null = klavye/fare).
func feed(inp: PlayerInput) -> void:
	_scripted = inp


func look(yaw: float, pitch: float) -> void:
	_yaw = yaw
	_pitch = clamp_pitch(pitch)


## Sarsıntı (0-1): kare alınarak açıya çevrilir, saniyede 1.8 söner.
static func shake_angle(trauma: float) -> float:
	return clampf(trauma, 0.0, 1.0) * clampf(trauma, 0.0, 1.0) * 0.045


static func decay_trauma(trauma: float, dt: float) -> float:
	return maxf(0.0, trauma - 1.8 * dt)


func shake(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)


func fov_punch(deg: float) -> void:
	_fov_punch += deg


## Fare: arayüzün hiçbir parçası (nişangâh vb.) olayları yutamasın diye _input'ta okunur.
func _input(event: InputEvent) -> void:
	if is_bot:
		return
	if get_tree().paused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not look_locked:
		var rel: Vector2 = event.screen_relative
		# yakınlaşınca fare de yavaşlar (görüş açısıyla orantılı: nişan aynı hissettirir)
		# sadece nişan yakınlaşması (hız FOV'u ve FOV darbeleri duyarlılığı oynatmasın)
		var zs := tan(deg_to_rad(Settings.fov * _zoom) / 2.0) / tan(deg_to_rad(Settings.fov) / 2.0)
		zs *= 1.0 - AimAssist.FRICTION * Settings.aim_assist * _assist_k     # nişan yardımı: hedefin üstünde sürtünme
		_yaw -= rel.x * Settings.mouse_scale() * zs
		_pitch = clamp_pitch(_pitch - rel.y * Settings.mouse_scale() * zs)
		viewmodel.look_delta(rel)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# menü/ayarlar açıkken ya da imleç bir arayüz öğesinin üstündeyken tıklama fareyi yakalamasın
		if not menu_open and get_viewport().gui_get_hovered_control() == null:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _sample() -> PlayerInput:
	if menu_open and not _scripted:
		return PlayerInput.make(Vector2.ZERO, 0, _yaw, _pitch)
	if _scripted:
		var s := PlayerInput.make(_scripted.move, _scripted.buttons, _scripted.yaw, _scripted.pitch)
		_yaw = s.yaw
		_pitch = clamp_pitch(s.pitch)
		return s
	var b := 0
	for pair: Array in [["jump", PlayerInput.JUMP], ["dash", PlayerInput.DASH], ["crouch", PlayerInput.CROUCH],
			["fire", PlayerInput.FIRE], ["kick", PlayerInput.PUNCH], ["reload", PlayerInput.RELOAD],
			["grapple", PlayerInput.GRAPPLE], ["grenade", PlayerInput.GRENADE], ["melee", PlayerInput.MELEE],
			["parry", PlayerInput.PARRY], ["aim", PlayerInput.AIM]]:
		if Input.is_action_pressed(pair[0]):
			b |= pair[1]
	var mv := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	return PlayerInput.make(mv, b, _yaw, _pitch)


func _physics_process(dt: float) -> void:
	if frozen:
		return
	var t0 := Time.get_ticks_usec()
	_physics_body(dt)
	logic_ms = (Time.get_ticks_usec() - t0) / 1000.0


func _physics_body(dt: float) -> void:
	var inp := _sample()
	inp.tick = _tick
	_tick += 1
	var on_floor := is_on_floor()
	var wall := get_wall_normal() if is_on_wall() and not on_floor else Vector3.ZERO
	var before := state
	# alçak tavan altında kayma bittiyse ayağa kalkılamaz: tavan açılana kadar çömelik yürünür
	if _capsule.height < 1.5 and on_floor and not _headroom():
		var t := inp.tick
		inp = PlayerInput.make(inp.move, inp.buttons | PlayerInput.CROUCH, inp.yaw, inp.pitch)   # girdinin kopyası (beslenen nesne değişmesin)
		inp.tick = t
	_hook_cd = maxf(0.0, _hook_cd - dt)
	state = Movement.try_grab(state, global_position, bars, on_floor)
	if state.hanging and not before.hanging:
		hung.emit()
	if not state.mantling:
		_grapple_input(inp)
		_try_mantle(inp, on_floor)
	if state.mantling:
		state = Movement.mantle(state, global_position, dt)
	else:
		state = Movement.step(state, inp, _prev, on_floor, wall, dt, get_floor_normal() if on_floor else Vector3.UP)
		state = Movement.rope(state, global_position, dt)
	if before.hook_on and not state.hook_on:
		hook_released.emit()
	if state.dash_left > before.dash_left + 0.05:
		dashed.emit()
	if state.sliding and not before.sliding:
		slid.emit()
	if state.climbing and not before.climbing:
		climbed.emit()
		_kick -= 0.04
	velocity = state.velocity
	var swing_target := Vector3.INF
	if state.hanging:
		# salınım: gövde sarkacın ucuna gider (ilk karede tutunma noktasına yumuşakça yerleşir)
		swing_target = state.hang_point + Movement.swing_offset(state)
		velocity = ((swing_target - global_position) / dt).limit_length(Movement.SWING_MAX * 1.6)
	_fall_speed = minf(_fall_speed, velocity.y)
	var pre := velocity
	move_and_slide()
	_swing_t = _swing_t + dt if state.hanging else 0.0
	_swing_bump = maxf(0.0, _swing_bump - dt)
	if state.hanging and _swing_t > 0.12 and _swing_bump <= 0.0 and global_position.distance_to(swing_target) > 0.35:
		# salınırken bir yere çarptı: bir kez geri sek (her karede yön değiştirip titremesin)
		state.swing_omega *= -0.25
		_swing_bump = 0.25
	if not state.hanging and not state.mantling:
		state.velocity = velocity      # duvara çarpınca kaybolan hız durumda da kaybolsun
		if is_on_wall():
			# çarpış hızı: duvar tırmanışı bunu kullanır (çarpışma hızı sıfırladığı için önceden ölçülür)
			var wn := get_wall_normal()
			wn = Vector3(wn.x, 0.0, wn.z).normalized()
			state.wall_impact = maxf(state.wall_impact, -Vector3(pre.x, 0.0, pre.z).dot(wn))
	rotation.y = _yaw
	_capsule.height = 1.0 if state.sliding or (is_on_floor() and inp.has(PlayerInput.CROUCH)) else 1.8
	_shape.position.y = _capsule.height / 2.0
	weapons.process_input(inp, _prev, dt)
	if is_on_floor() and not _was_floor:
		landed.emit(-_fall_speed)
		if viewmodel:
			viewmodel.land(-_fall_speed)
		_dip = clampf(-_fall_speed * 0.009, 0.0, 0.35)
		_hy_v -= clampf(-_fall_speed * 0.085, 0.0, 2.4)        # dizler yükü alır
		_np_v -= clampf(-_fall_speed * 0.04, 0.0, 1.2)        # baş öne düşer (kütle), yay geri toplar
		# sert iniş: kısa bir hız kaybı (ağırlık hissi); kayarak inersen momentum korunur
		if -_fall_speed > 14.0 and not state.sliding and not inp.has(PlayerInput.CROUCH):
			state.velocity.x *= 0.85
			state.velocity.z *= 0.85
			velocity = state.velocity
			shake(clampf((-_fall_speed - 14.0) * 0.02, 0.05, 0.3))
		_fall_speed = 0.0
	elif _was_floor and not is_on_floor() and velocity.y > 4.0:
		# kalkış: bacaklar iter, baş hafif geri atılır
		_hy_v += 0.5
		_np_v += 0.35
	_was_floor = is_on_floor()
	if _was_floor and get_floor_normal().y > 0.7:
		last_ground = global_position          # haritadan düşünce geri ışınlanılacak güvenli zemin
	var hs := Vector2(velocity.x, velocity.z).length()
	move_accel = lerpf(move_accel, (hs - _last_hs) / dt, minf(1.0, dt * 10.0))
	_last_hs = hs
	_prev = inp
	_feel(dt, inp)


## Ayakta duracak boşluk var mı (tam boy kapsül başın üstünde bir şeye değmiyor mu).
var _head_q: PhysicsShapeQueryParameters3D


func _headroom() -> bool:
	if _head_q == null:                   # her karede yeni şekil/sorgu yaratılmasın
		_head_q = PhysicsShapeQueryParameters3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.38
		cap.height = 1.8
		_head_q.shape = cap
	var q := _head_q
	q.transform = Transform3D(Basis(), global_position + Vector3.UP * 0.92)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Kanca (Mouse 5 / E): at (ince ışın, ıskalarsa küre taramasıyla nişan affı). Basılı tut: çeker.
## Bırak: momentum korunur. Kancalıyken Space: hızı büyütüp yukarı fırlatır.
func _grapple_input(inp: PlayerInput) -> void:
	if state.hook_on:
		var jumped := inp.pressed(PlayerInput.JUMP, _prev)
		if not inp.has(PlayerInput.GRAPPLE) or jumped or state.hanging:
			state = Movement.hook_release(state, jumped)
			_hook_cd = 0.1            # havada hemen yeni kanca: yön değiştirme
			hook_released.emit()
		return
	hook_target = _hook_probe()
	if not inp.pressed(PlayerInput.GRAPPLE, _prev) or _hook_cd > 0.0 or state.hanging:
		return
	if hook_target == Vector3.INF:
		_hook_cd = 0.2
		grappled.emit(false)
		return
	state = Movement.hook_attach(state, global_position, hook_target)
	if rope:
		rope.shoot()
	grappled.emit(true)


## Kenara tırmanma (Nullhusk/Titanfall tarzı): havadayken ileri basıyorsan ve önündeki duvarın üstü
## ayaklarından MANTLE_MIN..MANTLE_MAX yüksekteyse ve üstünde ayakta duracak yer varsa kendini yukarı çekersin.
func _try_mantle(inp: PlayerInput, on_floor: bool) -> void:
	if on_floor or state.hanging or state.hook_on or inp.move.y < 0.3 or state.velocity.y < -25.0:
		return
	var space := get_world_3d().direct_space_state
	var fwd := Movement.forward(_yaw)
	var chest := global_position + Vector3.UP * 1.0
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + fwd * 0.95, 1, [get_rid()]))
	if wall.is_empty() or absf((wall["normal"] as Vector3).y) > 0.3:
		return
	var into := -Vector3((wall["normal"] as Vector3).x, 0.0, (wall["normal"] as Vector3).z).normalized()
	var top_y := global_position.y + Movement.MANTLE_MAX + 0.3
	var above := Vector3(global_position.x, top_y, global_position.z)
	var probe := (wall["position"] as Vector3) + into * 0.4
	probe.y = top_y
	# başın üstü ve kenarın üstü boş olmalı (tavan altında tırmanma yok)
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(above, probe, 1, [get_rid()])).is_empty():
		return
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe, probe + Vector3.DOWN * (top_y - global_position.y - 0.2), 1, [get_rid()]))
	if down.is_empty() or (down["normal"] as Vector3).y < 0.7:
		return
	var ledge: Vector3 = down["position"]
	if not Movement.can_mantle(ledge.y - global_position.y):
		return
	if _stand_shape == null:
		_stand_shape = CapsuleShape3D.new()
		_stand_shape.radius = 0.38
		_stand_shape.height = 1.7
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = _stand_shape
	sq.transform = Transform3D(Basis(), ledge + Vector3.UP * 0.9)
	sq.collision_mask = 1
	sq.exclude = [get_rid()]
	if not space.intersect_shape(sq, 1).is_empty():
		return
	state = Movement.mantle_start(state, ledge)
	mantled.emit()
	kick(-0.06)
	_dip = 0.18
	_hy_v -= 0.9
	if viewmodel:
		viewmodel.mantle_anim()


var _aim_q: PhysicsShapeQueryParameters3D
var last_ground := Vector3.INF            # son basılan sağlam zemin (düşme güvenlik ağı)
var _assist_k := 0.0                  # 0-1: artı bir hedefin üstünde mi (sürtünme yumuşak girer/çıkar)


## Nişanın kancalanabilir noktası; yoksa Vector3.INF (HUD nişangâhı da bunu gösterir).
func _hook_probe() -> Vector3:
	var space := get_world_3d().direct_space_state
	var from := aim_origin()
	var dir := aim_dir(_yaw, _pitch)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * Movement.HOOK_RANGE, 1 | 4, [get_rid()])
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		return hit["position"]
	if _aim_q == null:                    # her karede yeni sorgu nesnesi yaratılmasın
		_aim_sphere = SphereShape3D.new()
		_aim_sphere.radius = Movement.HOOK_AIM_RADIUS
		_aim_q = PhysicsShapeQueryParameters3D.new()
		_aim_q.shape = _aim_sphere
		_aim_q.collision_mask = 1 | 4
		_aim_q.exclude = [get_rid()]
	var sq := _aim_q
	sq.transform = Transform3D(Basis(), from)
	sq.motion = dir * Movement.HOOK_RANGE
	var frac := space.cast_motion(sq)
	if frac[0] >= 1.0:
		return Vector3.INF
	return from + dir * Movement.HOOK_RANGE * frac[1]


## Kameranın girdi açısına eklediği eğim (tepme, ivme eğilmesi, boyun yayı). Mermiler artı işaretine
## gitsin diye atış yönüne de eklenir (sarsıntı titremesi hariç).
func view_pitch_offset() -> float:
	return 0.0 if is_bot else _kick + _lean + _np


func kick(amount: float) -> void:
	_kick += amount


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func _feel(dt: float, inp: PlayerInput) -> void:
	var hs := horizontal_speed()
	if is_on_floor() and not state.sliding and hs > 2.0:
		_step_dist += hs * dt
		if _step_dist > 2.6:
			_step_dist = 0.0
			step.emit()
			_hy_v -= 0.42 * clampf(hs / Movement.RUN, 0.4, 1.3)     # her adımda ağırlık
	var target_fov := Settings.fov + clampf((hs - Movement.RUN) / 14.0, 0.0, 1.0) * FOV_BOOST
	_fov_punch = lerpf(_fov_punch, 0.0, minf(1.0, dt * 9.0))
	_fov_base = lerpf(_fov_base, target_fov, minf(1.0, dt * 6.0))
	var zoom := 1.0
	if viewmodel and weapons and not is_bot:
		zoom = lerpf(1.0, float(weapons.pistol.def.get("zoom", 1.0)), viewmodel.aim_w * viewmodel.aim_w * (3.0 - 2.0 * viewmodel.aim_w))
		if viewmodel.scoped:
			zoom = float(weapons.pistol.def.get("scope_zoom", zoom))
		viewmodel.visible = not viewmodel.scoped
	_zoom = zoom
	cam.fov = (_fov_base + _fov_punch) * zoom
	_head_shape.position.y = _capsule.height - 0.2
	_kick = lerpf(_kick, 0.0, minf(1.0, dt * 14.0))     # botta da söner (birikip nişanı kaydırmasın)
	if is_bot:
		head.position.y = EYE_SLIDE if _capsule.height < 1.5 else EYE
		return
	_air_t = 0.0 if is_on_floor() else _air_t + dt
	var target_roll := -inp.move.x * deg_to_rad(1.5)
	if state.climbing:
		pass                                   # yukarı koşarken düz bak
	elif is_on_wall() and not is_on_floor() and not state.mantling:
		target_roll += get_wall_normal().dot(global_basis.x) * deg_to_rad(10.0 if state.wall_sliding else 7.0)
	if state.sliding:
		target_roll += deg_to_rad(4.0) * (1.0 if inp.move.x >= 0.0 else -1.0)
	if state.dash_left > 0.0:
		target_roll -= state.dash_dir.dot(global_basis.x) * deg_to_rad(5.0)
	_roll = lerpf(_roll, target_roll, minf(1.0, dt * 8.0))
	_dip = lerpf(_dip, 0.0, minf(1.0, dt * 10.0))
	var eye := EYE_SLIDE if _capsule.height < 1.5 else EYE      # kayma ve çömelme: göz kapsülle iner
	_eye_base = lerpf(_eye_base, eye, minf(1.0, dt * 12.0))
	# baş yayı: adım basışında küçük, inişte büyük çöküş; az sönümlü (tok ve canlı)
	var r := head_spring(_hy, _hy_v, dt)
	_hy = clampf(r.x, -0.3, 0.08)
	_hy_v = r.y
	# ivme eğilmesi: koşmaya başlarken öne, dururken arkaya (gövde kütlesi)
	var acc := (velocity - _prev_vel) / maxf(dt, 1e-4)
	_prev_vel = velocity
	var a_fwd := acc.dot(Player.aim_dir(_yaw, 0.0)) if is_on_floor() else 0.0
	_lean = lerpf(_lean, clampf(-a_fwd * 0.0011, -0.035, 0.035), minf(1.0, dt * 8.0))
	# boyun yayları: yanal ivme gövdeyi ters yöne yatırır (yön değiştirirken ağırlık aktarımı)
	var a_side := acc.dot(global_basis.x) if is_on_floor() else 0.0
	_nr_v += clampf(a_side * 0.0006, -0.05, 0.05)
	var rp := spring(_np, _np_v, dt, NECK_K, NECK_ZETA)
	_np = clampf(rp.x, -0.09, 0.09)
	_np_v = rp.y
	var rr := spring(_nr, _nr_v, dt, NECK_K, NECK_ZETA)
	_nr = clampf(rr.x, -0.05, 0.05)
	_nr_v = rr.y
	# yürürken hafif yanal salınım (adımlar kendi çöküşünü yay ile verir)
	var sway := 0.0
	if is_on_floor() and not state.sliding and hs > 2.0:
		sway = sin(_step_dist / 2.6 * PI) * 0.012 * clampf(hs / Movement.RUN, 0.0, 1.2)
	head.position.y = _eye_base + _hy
	head.position.x = sway
	var lv := global_basis.inverse() * velocity
	viewmodel.motion(lv, state.sliding, state.hook_on, state.mantling, _air_t,
			global_basis.inverse() * _wall_n() if state.wall_sliding or state.climbing else Vector3.ZERO)
	legs.drive(dt, lv, is_on_floor(), state.sliding, state.wall_sliding or state.climbing)
	# duvar kayması: temas noktasında toz/kıvılcım, ses (main dinler)
	if state.wall_sliding != _scrape.emitting:
		_scrape.emitting = state.wall_sliding
		wall_slide_changed.emit(state.wall_sliding)
	if state.wall_sliding:
		_scrape.global_position = global_position + Vector3.UP * 1.2 - state.wall_n * 0.4
	viewmodel.update(dt, hs, is_on_floor())


func _wall_n() -> Vector3:
	if state.wall_sliding:
		return state.wall_n
	return get_wall_normal() if is_on_wall() else Vector3.ZERO


## Kamera her görüntü karesinde: fizik ara değerlenmiş konum + farenin en son açısı.
## (Fizik 60 Hz; 144 Hz ekranda bakış ve hızlı hareket takılmasın.)
func _update_assist(dt: float) -> void:
	var on := false
	if not is_bot and Settings.aim_assist > 0.0 and not frozen:
		var from := aim_origin()
		var r := AimAssist.pick(from, aim_dir(_yaw, _pitch + view_pitch_offset()), 1.0, get_tree(),
				get_world_3d().direct_space_state, [get_rid()])
		on = r[0] != Vector3.INF and float(r[1]) < deg_to_rad(2.0)
	_assist_k = move_toward(_assist_k, 1.0 if on else 0.0, dt * 8.0)


func _process(dt: float) -> void:
	if not is_bot:
		_update_assist(dt)
	_trauma = decay_trauma(_trauma, dt)
	_shake_t += dt * 40.0
	var a := shake_angle(_trauma)
	var jitter := Vector3(sin(_shake_t * 1.1) * a, sin(_shake_t * 0.9 + 1.7) * a, sin(_shake_t * 1.3 + 3.1) * a * 0.6)
	var origin := get_global_transform_interpolated().origin + Vector3(0, head.position.y, 0)
	origin += Basis(Vector3.UP, _yaw) * Vector3(head.position.x, 0, 0)
	var tilt := Basis(viewmodel.view_tilt) if viewmodel else Basis.IDENTITY     # paketin kamera kemiği (doldurma, çekme)
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(clamp_pitch(_pitch + _kick + _lean + _np) + jitter.x, _yaw + jitter.y, _roll + _nr + jitter.z)) * tilt, origin)
	_draw_rope(dt)


func _draw_rope(dt: float) -> void:
	if rope == null:
		rope = GrappleRope.new()
		add_child(rope)
	if not state.hook_on or cam == null:
		rope.hide_rope()
		return
	var hand := viewmodel.left_hand_point() if viewmodel else cam.global_transform * Vector3(-0.22, -0.24, -0.45)
	var chest := global_position + Vector3.UP * Movement.HOOK_CHEST
	var slack := state.hook_len - state.hook_point.distance_to(chest)
	rope.draw(hand, state.hook_point, maxf(slack, 0.0), cam.global_position, dt)
