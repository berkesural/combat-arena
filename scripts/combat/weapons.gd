class_name Weapons
extends Node
## Oyuncunun silahları: altı ateşli silah (anında isabet, pompalıda saçma) ve muşta (yakın dövüş, parry).
## Silah değiştirme: 1-6, fare tekerleği, Q tekerleği (WeaponSelect). Değiştirirken kısa süre ateş edilemez.
## İsabete sadece yetkili süreç (Net.is_authority) karar verir.

signal fired
signal punched(hit: bool)
signal parry_swung                         # F: savuşturma hamlesi (isabet olsun olmasın)
signal parried(pos: Vector3)              # tekmeyle bir mermi/el bombası geri savruldu
signal reload_started
signal hit_landed(part: String)
signal wall_bounced
signal switched(id: String)
signal grenade_thrown(g: Grenade)
signal grenade_exploded(pos: Vector3)
signal swung                                  # kürek savruldu
signal shovel_hit(hit: bool, wall: bool)      # vuruş anı: rakibe mi, duvara mı değdi

const GRENADES := 2                 # en fazla taşınan el bombası
const GRENADE_RECHARGE := 7.0       # biri bu sürede geri dolar
const GRENADE_CD := 0.5

const MASK := 1 | Dummy.LAYER
var target_mask := Dummy.LAYER
var aiming := false                       # sağ tık basılı (bot için de: isabet yayılımı)           # vurulabilecek gövdeler (bot: oyuncu katmanı)
static var time_base := 1.0         # duraksama bitince dönülecek zaman ölçeği (silah tekerleği yavaşlatabilir)

var player: Player
var viewmodel: Viewmodel
const SWITCH_TIME := 0.18           # Doom tarzı hızlı değişim
const BUFFER := 0.15                # erken basılan ateş/yumruk bu kadar süre bekletilir, olur olmaz çıkar
var guns := {}                      # kimlik -> WeaponState
var current := "luger"
var last := "smg"              # hızlı değişim (Q'ya kısa bas) için önceki silah
var _fire_buf := 0.0
var _punch_buf := 0.0
var pistol: WeaponState             # elde olan silah (eski adıyla; HUD okur)
var switch_t := 0.0
var _rng := RandomNumberGenerator.new()
var knuckles: Dictionary = WeaponDefs.WEAPONS["knuckles"]
var shovel: Dictionary = WeaponDefs.WEAPONS["shovel"]
var melee_cd := 0.0
const PARRY_WINDOW := 0.2       # F'ye bastıktan sonra bu süre boyunca gelen mermi savrulur
const PARRY_CD := 0.55
var parry_cd := 0.0
var parry_left := 0.0
var _parried_ids := {}          # bu pencerede savrulanlar (bomba her karede yeniden savrulmasın)
const GROUND_BOOST_CD := 0.9
var _ground_boost_cd := 0.0
var _melee_buf := 0.0
var _melee_hit := -1.0          # vuruşa kalan süre (<0: savuruş yok)
var net: NetSession                 # çok oyunculu: hasara sunucu karar verir (gecikme telafili)
var punch_cd := 0.0
var punch_age := 99.0          # son yumruktan beri geçen süre (parry penceresi)
var grenades := GRENADES
var grenade_charge := 0.0      # 0..1: sıradaki bombanın dolumu
var _grenade_cd := 0.0


## Tetik: yarı otomatikte yeni basış, otomatikte (auto) basılı tutmak yeter.
static func trigger(def: Dictionary, inp: PlayerInput, prev: PlayerInput) -> bool:
	return inp.pressed(PlayerInput.FIRE, prev) or (bool(def.get("auto", false)) and inp.has(PlayerInput.FIRE))


## Yumruk konisi: hedef menzilde ve bakış yönünden en fazla cone_deg sapmada mı?
static func punch_hits(origin: Vector3, fwd: Vector3, target: Vector3, weapon := "knuckles") -> bool:
	var k: Dictionary = WeaponDefs.WEAPONS[weapon]
	var d := target - origin
	if d.length() > float(k["reach"]) or d.length() < 0.001:
		return false
	return rad_to_deg(fwd.normalized().angle_to(d)) <= float(k["cone_deg"])


## Savuşturma menzili tekmeden cömert: küçük, hızlı nesneler (el bombası) için 3.2 m ve 55°.
static func parry_hits(origin: Vector3, fwd: Vector3, target: Vector3) -> bool:
	var d := target - origin
	return d.length() <= 3.2 and d.length() > 0.001 and rad_to_deg(fwd.normalized().angle_to(d)) <= 55.0


static func can_parry(age: float) -> bool:
	return age <= float(WeaponDefs.WEAPONS["knuckles"]["parry_window"])


## Geri savrulan mermi nişan yönünde gider.
static func reflect(_incoming: Vector3, aim: Vector3) -> Vector3:
	return aim.normalized()


var _yaw := 0.0
var _pitch := 0.0


func _init() -> void:
	for id: String in WeaponDefs.ORDER:
		guns[id] = WeaponState.of(id)
	pistol = guns[current]


## Silah seç (aynıysa bir şey yapmaz). Yarım kalan doldurma iptal olur.
## Ölünce: süren savuruş inmez, savuşturma penceresi kapanır (ölü gövde mermi sektirmesin).
func halt() -> void:
	_melee_hit = -1.0
	parry_left = 0.0
	_parried_ids.clear()
	_fire_buf = 0.0
	_punch_buf = 0.0
	_melee_buf = 0.0
	if player and player.is_in_group("parrying"):
		player.remove_from_group("parrying")


## Yeniden doğunca: bütün silahlar dolu, doldurma ve bekleme süreleri sıfır, bombalar tam.
func reset() -> void:
	halt()
	for g: WeaponState in guns.values():
		g.ammo = int(g.def["mag"])
		g.reload_left = 0.0
		g.cooldown = 0.0
	grenades = GRENADES
	grenade_charge = 0.0
	_grenade_cd = 0.0
	melee_cd = 0.0
	punch_cd = 0.0
	parry_cd = 0.0
	switch_t = 0.0
	if viewmodel:
		viewmodel.cancel_reload()


func select(id: String) -> void:
	if id == current or not guns.has(id):
		return
	pistol.reload_left = 0.0
	last = current
	current = id
	pistol = guns[id]
	switch_t = SWITCH_TIME
	if viewmodel:
		viewmodel.show_weapon(id)
	switched.emit(id)


func quick_swap() -> void:
	select(last)


func cycle(step: int) -> void:
	var i := WeaponDefs.ORDER.find(current)
	select(WeaponDefs.ORDER[posmod(i + step, WeaponDefs.ORDER.size())])


func process_input(inp: PlayerInput, prev: PlayerInput, dt: float) -> void:
	_yaw = inp.yaw
	_pitch = inp.pitch
	aiming = inp.has(PlayerInput.AIM)
	if viewmodel:
		viewmodel.aim_on = aiming
	switch_t = maxf(0.0, switch_t - dt)
	for g: WeaponState in guns.values():
		if g == pistol:
			g.tick(dt)
		else:
			g.cooldown = maxf(0.0, g.cooldown - dt)
	punch_cd = maxf(0.0, punch_cd - dt)
	punch_age += dt
	if inp.pressed(PlayerInput.RELOAD, prev) and not pistol.reloading() and pistol.ammo < int(pistol.def["mag"]):
		pistol.start_reload()
		_on_reload()
	_fire_buf = BUFFER if trigger(pistol.def, inp, prev) else maxf(0.0, _fire_buf - dt)
	if inp.pressed(PlayerInput.FIRE, prev) and pistol.ammo <= 0 and viewmodel:
		viewmodel.sound.emit("dry")             # boş şarjör tıkı
	_punch_buf = BUFFER if inp.pressed(PlayerInput.PUNCH, prev) else maxf(0.0, _punch_buf - dt)
	if _fire_buf > 0.0 and switch_t <= 0.0 and pistol.cancel_reload() and viewmodel:
		viewmodel.cancel_reload()
	if _fire_buf > 0.0 and pistol.can_fire() and switch_t <= 0.0 and melee_cd < float(shovel["cooldown"]) - 0.45:
		_fire_buf = 0.0
		var was_full := pistol.ammo
		pistol.fire()
		_shoot()
		if was_full == 1:
			_on_reload(WeaponState.AUTO_DELAY)
	if _punch_buf > 0.0 and punch_cd <= 0.0:
		_punch_buf = 0.0
		punch_cd = float(knuckles["cooldown"])
		punch_age = 0.0
		_punch()
	# savuşturma (F): silahla karşıla; pencere boyunca yakındaki mermi / bomba nişan yönüne geri savrulur
	parry_cd = maxf(0.0, parry_cd - dt)
	_ground_boost_cd = maxf(0.0, _ground_boost_cd - dt)
	parry_left = maxf(0.0, parry_left - dt)
	if inp.pressed(PlayerInput.PARRY, prev) and parry_cd <= 0.0 and melee_cd < float(shovel["cooldown"]) - 0.45:
		parry_cd = PARRY_CD
		parry_left = PARRY_WINDOW
		_parried_ids.clear()
		if viewmodel:
			viewmodel.parry_anim()
		parry_swung.emit()
	if parry_left > 0.0 and player:
		if not player.is_in_group("parrying"):
			player.add_to_group("parrying")
		_parry_check()
	elif player and player.is_in_group("parrying"):
		player.remove_from_group("parrying")
	# kürek (V): savuruş başlar, vuruş biraz sonra iner (ağırlık hissi)
	melee_cd = maxf(0.0, melee_cd - dt)
	_melee_buf = BUFFER if inp.pressed(PlayerInput.MELEE, prev) else maxf(0.0, _melee_buf - dt)
	if _melee_buf > 0.0 and melee_cd <= 0.0 and not pistol.reloading():
		_melee_buf = 0.0
		melee_cd = float(shovel["cooldown"])
		_melee_hit = float(shovel["hit_delay"])
		if viewmodel:
			viewmodel.melee_anim()
		swung.emit()
	if _melee_hit >= 0.0:
		_melee_hit -= dt
		if _melee_hit < 0.0:
			_shovel_strike()
	_grenade_cd = maxf(0.0, _grenade_cd - dt)
	if grenades < GRENADES:
		grenade_charge += dt / GRENADE_RECHARGE
		if grenade_charge >= 1.0:
			grenade_charge = 0.0
			grenades += 1
	else:
		grenade_charge = 0.0
	if inp.pressed(PlayerInput.GRENADE, prev) and grenades > 0 and _grenade_cd <= 0.0:
		throw_grenade()


## El bombası at (G): sol elden çıkar, seker, 1.6 sn sonra patlar (sahibinin oyununda gerçek patlama).
func throw_grenade() -> void:
	grenades -= 1
	_grenade_cd = GRENADE_CD
	if viewmodel:
		viewmodel.throw_anim()
	var aim := Player.aim_dir(_yaw, _pitch)
	var eye := player.aim_origin()
	var origin := eye + aim * 0.45 + Player.aim_dir(_yaw + PI / 2.0, 0.0) * 0.15 - Vector3.UP * 0.1
	var space := player.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, origin, 1, [player.get_rid()]))
	if not hit.is_empty():                       # duvara dibinden atınca içinden geçmesin
		origin = (hit["position"] as Vector3) - aim * 0.15
	var vel := Grenade.throw_velocity(aim, player.velocity)
	var g := Grenade.new()
	g.owner_id = net.my_id() if _online() else 0
	player.get_parent().add_child(g)
	g.global_position = origin
	g.linear_velocity = vel
	g.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	g.exploded.connect(func(p: Vector3) -> void: grenade_exploded.emit(p))
	grenade_thrown.emit(g)
	if _online():
		net.local_grenade(origin, vel)


func _on_reload(delay := 0.0) -> void:
	reload_started.emit()
	if viewmodel:
		viewmodel.reload_anim(float(pistol.def["reload"]), delay)


func _shoot() -> void:
	fired.emit()
	var def := pistol.def
	var from := player.aim_origin()
	var aim := Player.aim_dir(_yaw, _pitch + player.view_pitch_offset())    # ekrandaki artı nereyi gösteriyorsa
	if viewmodel:
		viewmodel.recoil()
	player.kick(float(def["kick"]))
	player.shake(float(def["shake"]))
	var muzzle := viewmodel.muzzle.global_position if viewmodel else from + aim * 0.6 + Player.aim_dir(_yaw - PI / 2.0, 0.0) * 0.25 - Vector3.UP * 0.25
	var hs := Vector2(player.velocity.x, player.velocity.z).length()
	var spread := WeaponDefs.spread_for(def, hs, not player.is_on_floor(), player.state.sliding, aiming)
	if not player.is_bot and Settings.aim_assist > 0.0:
		aim = AimAssist.bend(from, aim, Settings.aim_assist, player.get_tree(), player.get_world_3d().direct_space_state,
				[player.get_rid()])
	var pattern := bool(def.get("pattern", false))
	if not _online():
		# çevrimdışı: gerçek mermi göz hizasından çıkar (duvara yapışıkken duvarın içinden başlamasın);
		# görüntüsü namlu ağzından başlayıp ilk metrelerde gerçek yoluna kayar
		var start := from
		for dir: Vector3 in WeaponDefs.pellet_dirs(aim, int(def["pellets"]), spread, _rng, pattern):
			Bullet.spawn(player.get_parent(), start, dir * float(def.get("speed", 150.0)), player, self, def,
					muzzle - start if viewmodel else Vector3.ZERO)
		if viewmodel and int(def["pellets"]) == 1:
			FX.tracer(player.get_parent(), muzzle, start + aim * 1.5)   # namlu ağzı parlaması (saçmada saçmalar çizer)
		return
	var best := ""
	for dir: Vector3 in WeaponDefs.pellet_dirs(aim, int(def["pellets"]), spread, _rng, pattern):
		var part := _ray(from, dir, muzzle, def)
		if part == "head" or (part != "" and best == ""):
			best = part
	if best != "":
		hit_landed.emit(best)
		_hitstop(0.06 if best == "head" else 0.03)


## Mermi isabet bildirimi (kendi mermim ya da savuşturduğum mermi).
func _bullet_hit(part: String) -> void:
	hit_landed.emit(part)
	_hitstop(0.06 if part == "head" else 0.03)


## Savuşturma merminin içinden çağrılır.
func _bullet_parried(pos: Vector3) -> void:
	parried.emit(pos)
	_hitstop(0.12)
	player.fov_punch(-8.0)
	player.shake(0.3)


## Tek ışın: iz, çarpma efekti, (çevrimdışı) hasar. Vurulan bölge ya da "".
func _ray(from: Vector3, dir: Vector3, muzzle: Vector3, def: Dictionary) -> String:
	var to := from + dir * float(def["range"])
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | target_mask, [player.get_rid()])
	var res := space.intersect_ray(q)
	var end: Vector3 = res["position"] if not res.is_empty() else to
	FX.tracer(player.get_parent(), muzzle, end)
	if _online():
		net.local_shot(from, dir, WeaponDefs.ORDER.find(current))
	if res.is_empty():
		return ""
	var col: Object = res["collider"]
	var is_target := col.has_method("take_hit")
	FX.impact(player.get_parent(), end, res["normal"], is_target)
	if not is_target or not Net.is_authority(player) or _online():
		return ""
	var part: String = col.part_for_shape(res["shape"]) if col.has_method("part_for_shape") else "body"
	var dmg := float(def["damage"]) * (float(def["head_mult"]) if part == "head" else 1.0)
	var d := DamageInfo.make(dmg, part, "bullet", player)
	d.point = end
	d.dir = dir
	col.take_hit(d)
	return part


## Tekme (F, kick boost): rakibe hasar + itiş; duvara tekme seni yüzeyden fırlatır, havada yere tekme
## yukarı sıçratır (pogo), havada rakibe tekme geri sektirir. Yere değmeden en fazla iki sekme.
func _punch() -> void:
	if player.legs:
		player.legs.kick()
	var origin := player.aim_origin()
	var fwd := Player.aim_dir(_yaw, _pitch)
	var space := player.get_world_3d().direct_space_state
	var sq := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = float(knuckles["reach"]) + 0.5
	sq.shape = sphere
	sq.transform = Transform3D(Basis(), origin)
	sq.collision_mask = target_mask
	var landed := false
	for r: Dictionary in space.intersect_shape(sq, 8):
		var col: Object = r["collider"]
		if not col.has_method("take_hit"):
			continue
		var aim: Vector3 = col.aim_point() if col.has_method("aim_point") else (col as Node3D).global_position
		# hedefin yüzeyine en yakın nokta için gövde yarıçapı kadar pay
		var near_pt := aim - (aim - origin).normalized() * 0.45
		if not punch_hits(origin, fwd, near_pt):
			continue
		landed = true
		FX.blood(player.get_parent(), near_pt, (fwd + Vector3.UP * 0.2).normalized(), 0.8)
		if Net.is_authority(player) and not _online():
			var d := DamageInfo.make(float(knuckles["damage"]) * WeaponDefs.momentum_mult(player.velocity.dot(fwd)), "body", "melee", player)
			d.point = near_pt
			d.dir = fwd
			col.take_hit(d)
			hit_landed.emit("body")
	if _online():
		net.local_melee(origin, fwd)
	if landed and not player.is_on_floor():
		player.state = Movement.kick_rebound(player.state, fwd)
		player.velocity = player.state.velocity
	if not landed:
		landed = _wall_bounce(origin, fwd)
	punched.emit(landed)
	if landed:
		player.kick(0.03)
		player.shake(0.38)
		player.fov_punch(-5.0)
		_hitstop(0.085)
	else:
		player.shake(0.08)


## Savuşturma penceresi: menzildeki mermi ve bombalar nişan yönüne, sahibi artık savuşturan olarak döner.
func _parry_check() -> void:
	var origin := player.aim_origin()
	var fwd := Player.aim_dir(_yaw, _pitch)
	for p in player.get_tree().get_nodes_in_group("projectile"):
		if not p.has_method("reflect_to") or ("shooter" in p and p.get("shooter") == player):
			continue
		if _parried_ids.has(p.get_instance_id()):
			continue
		if parry_hits(origin, fwd, (p as Node3D).global_position):
			_parried_ids[p.get_instance_id()] = true
			var vin: Variant = p.get("linear_velocity") if p is RigidBody3D else p.get("velocity")
			p.reflect_to(reflect(vin if vin is Vector3 else Vector3.ZERO, fwd), player)
			parried.emit((p as Node3D).global_position)
			_hitstop(0.12)
			player.fov_punch(-8.0)
			player.shake(0.3)


## Kürek vuruşu: konideki ilk hedefe ağır hasar + itiş; yoksa duvara çarpıp kıvılcım.
func _shovel_strike() -> void:
	var origin := player.aim_origin()
	var fwd := Player.aim_dir(_yaw, _pitch)
	var space := player.get_world_3d().direct_space_state
	var sq := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = float(shovel["reach"]) + 0.5
	sq.shape = sphere
	sq.transform = Transform3D(Basis(), origin)
	sq.collision_mask = target_mask
	var landed := false
	for r: Dictionary in space.intersect_shape(sq, 8):
		var col: Object = r["collider"]
		if not col.has_method("take_hit"):
			continue
		var aim: Vector3 = col.aim_point() if col.has_method("aim_point") else (col as Node3D).global_position
		var near_pt := aim - (aim - origin).normalized() * 0.45
		if not punch_hits(origin, fwd, near_pt, "shovel"):
			continue
		landed = true
		FX.blood(player.get_parent(), near_pt, (fwd + Vector3.UP * 0.2).normalized(), 1.6)
		if Net.is_authority(player) and not _online():
			var d := DamageInfo.make(float(shovel["damage"]) * WeaponDefs.momentum_mult(player.velocity.dot(fwd)), "body", "melee", player)
			d.point = near_pt
			d.dir = fwd
			col.take_hit(d)
			hit_landed.emit("body")
	if _online():
		net.local_melee(origin, fwd, 1)
	var wall := false
	if not landed:
		var res := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + fwd * float(shovel["reach"]), 1, [player.get_rid()]))
		if not res.is_empty():
			wall = true
			FX.impact(player.get_parent(), res["position"], res["normal"])
	shovel_hit.emit(landed, wall)
	if landed:
		player.kick(0.04)
		player.shake(0.45)
		player.fov_punch(-6.0)
		_hitstop(0.1)
	elif wall:
		player.shake(0.2)


func _online() -> bool:
	return net != null and net.active


## Duvara/sütuna yumruk: menzildeki dik yüzeyden sekip ivme kazan (yer ve tavan sayılmaz).
func _wall_bounce(origin: Vector3, fwd: Vector3) -> bool:
	var space := player.get_world_3d().direct_space_state
	var reach := float(knuckles["reach"]) + (0.6 if fwd.y < -0.6 else 0.0)   # yere bakarken ayak yere yetişir
	var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * reach, 1, [player.get_rid()])
	var res := space.intersect_ray(q)
	if res.is_empty():
		return false
	var nrm: Vector3 = res["normal"]
	if nrm.y < -0.7 or player.state.punch_bounces >= Movement.PUNCH_BOUNCES:
		return false
	if nrm.y > 0.7:
		if player.is_on_floor():
			# yerdeyken yere tekme: zıplama takviyesi (kısa bekleme ile)
			if _ground_boost_cd > 0.0:
				return false
			_ground_boost_cd = GROUND_BOOST_CD
			player.state = Movement.kick_ground(player.state)
		else:
			player.state = Movement.kick_pogo(player.state)
	else:
		player.state = Movement.punch_bounce(player.state, nrm, fwd)
	player.velocity = player.state.velocity
	FX.impact(player.get_parent(), res["position"], nrm)
	FX.dust(player.get_parent(), res["position"], nrm)
	player.shake(0.32)
	player.fov_punch(9.0)
	_hitstop(0.035)
	wall_bounced.emit()
	return true


## Vuruş duraksaması: zaman bir anlığına neredeyse durur (gerçek zamanlı sayaçla geri gelir).
## KT2'de sadece yerel görüntüye uygulanacak.
func _hitstop(sec: float) -> void:
	if player.is_bot:
		return
	Engine.time_scale = 0.05
	player.get_tree().create_timer(sec, true, false, true).timeout.connect(func() -> void: Engine.time_scale = time_base)
