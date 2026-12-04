class_name Weapons
extends Node
## Oyuncunun silahları: altı ateşli silah (anında isabet, pompalıda saçma) ve muşta (yakın dövüş, parry).
## Silah değiştirme: 1-6, fare tekerleği, Q tekerleği (WeaponSelect). Değiştirirken kısa süre ateş edilemez.
## İsabete sadece yetkili süreç (Net.is_authority) karar verir.

signal fired
signal punched(hit: bool)
signal reload_started
signal hit_landed(part: String)
signal wall_bounced
signal switched(id: String)

const MASK := 1 | Dummy.LAYER

var player: Player
var viewmodel: Viewmodel
const SWITCH_TIME := 0.18           # Doom tarzı hızlı değişim
const BUFFER := 0.15                # erken basılan ateş/yumruk bu kadar süre bekletilir, olur olmaz çıkar
var guns := {}                      # kimlik -> WeaponState
var current := "luger"
var last := "revolver"              # hızlı değişim (Q'ya kısa bas) için önceki silah
var _fire_buf := 0.0
var _punch_buf := 0.0
var pistol: WeaponState             # elde olan silah (eski adıyla; HUD okur)
var switch_t := 0.0
var _rng := RandomNumberGenerator.new()
var knuckles: Dictionary = WeaponDefs.WEAPONS["knuckles"]
var net: NetSession                 # çok oyunculu: hasara sunucu karar verir (gecikme telafili)
var punch_cd := 0.0
var punch_age := 99.0          # son yumruktan beri geçen süre (parry penceresi)


## Yumruk konisi: hedef menzilde ve bakış yönünden en fazla cone_deg sapmada mı?
static func punch_hits(origin: Vector3, fwd: Vector3, target: Vector3) -> bool:
	var k: Dictionary = WeaponDefs.WEAPONS["knuckles"]
	var d := target - origin
	if d.length() > float(k["reach"]) or d.length() < 0.001:
		return false
	return rad_to_deg(fwd.normalized().angle_to(d)) <= float(k["cone_deg"])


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
	_fire_buf = BUFFER if inp.pressed(PlayerInput.FIRE, prev) else maxf(0.0, _fire_buf - dt)
	_punch_buf = BUFFER if inp.pressed(PlayerInput.PUNCH, prev) else maxf(0.0, _punch_buf - dt)
	if _fire_buf > 0.0 and pistol.can_fire() and switch_t <= 0.0:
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


func _on_reload(delay := 0.0) -> void:
	reload_started.emit()
	if viewmodel:
		viewmodel.reload_anim(float(pistol.def["reload"]), delay)


func _shoot() -> void:
	fired.emit()
	var def := pistol.def
	var from := player.aim_origin()
	var aim := Player.aim_dir(_yaw, _pitch)
	if viewmodel:
		viewmodel.recoil()
	player.kick(float(def["kick"]))
	player.shake(float(def["shake"]))
	var muzzle := viewmodel.muzzle.global_position if viewmodel else from
	var best := ""
	for dir: Vector3 in WeaponDefs.pellet_dirs(aim, int(def["pellets"]), float(def["spread"]), _rng):
		var part := _ray(from, dir, muzzle, def)
		if part == "head" or (part != "" and best == ""):
			best = part
	if best != "":
		hit_landed.emit(best)
		_hitstop(0.06 if best == "head" else 0.03)


## Tek ışın: iz, çarpma efekti, (çevrimdışı) hasar. Vurulan bölge ya da "".
func _ray(from: Vector3, dir: Vector3, muzzle: Vector3, def: Dictionary) -> String:
	var to := from + dir * float(def["range"])
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, MASK, [player.get_rid()])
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


func _punch() -> void:
	if viewmodel:
		viewmodel.punch_anim()
	var origin := player.aim_origin()
	var fwd := Player.aim_dir(_yaw, _pitch)
	var space := player.get_world_3d().direct_space_state
	var sq := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = float(knuckles["reach"]) + 0.5
	sq.shape = sphere
	sq.transform = Transform3D(Basis(), origin)
	sq.collision_mask = Dummy.LAYER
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
		if Net.is_authority(player) and not _online():
			var d := DamageInfo.make(float(knuckles["damage"]), "body", "melee", player)
			d.point = near_pt
			d.dir = fwd
			col.take_hit(d)
			hit_landed.emit("body")
	# Parry: zamanında yumruk, menzildeki mermiyi nişan yönünde geri savurur (KT1'de mermi atan yok).
	for p in player.get_tree().get_nodes_in_group("projectile"):
		if p.has_method("reflect_to") and punch_hits(origin, fwd, (p as Node3D).global_position):
			p.reflect_to(reflect(p.get("velocity"), fwd))
	if _online():
		net.local_melee(origin, fwd)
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


func _online() -> bool:
	return net != null and net.active


## Duvara/sütuna yumruk: menzildeki dik yüzeyden sekip ivme kazan (yer ve tavan sayılmaz).
func _wall_bounce(origin: Vector3, fwd: Vector3) -> bool:
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * float(knuckles["reach"]), 1, [player.get_rid()])
	var res := space.intersect_ray(q)
	if res.is_empty():
		return false
	var nrm: Vector3 = res["normal"]
	if absf(nrm.y) > 0.7 or player.state.punch_bounces >= Movement.PUNCH_BOUNCES:
		return false
	player.state = Movement.punch_bounce(player.state, nrm)
	player.velocity = player.state.velocity
	FX.impact(player.get_parent(), res["position"], nrm)
	wall_bounced.emit()
	return true


## Vuruş duraksaması: zaman bir anlığına neredeyse durur (gerçek zamanlı sayaçla geri gelir).
## KT2'de sadece yerel görüntüye uygulanacak.
func _hitstop(sec: float) -> void:
	Engine.time_scale = 0.05
	player.get_tree().create_timer(sec, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)
