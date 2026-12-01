class_name Movement
extends RefCounted
## Ultrakill tarzı hareket, saf fonksiyon olarak: step(durum, girdi, önceki girdi, temaslar, dt) -> yeni durum.
## Çarpışmayı oyuncunun CharacterBody3D'si (move_and_slide) çözer; burası sadece hızı hesaplar.
## Sahneye bağlı olmadığı için birim testle doğrulanır; KT2'de istemci tahmini de bunu kullanır.

const RUN := 12.0
const JUMP := 10.0
const GRAVITY := 32.0          # daha ağır, daha oturaklı düşüş (zıplama tepesi ~1.56 m)
const GROUND_ACCEL := 120.0
const FRICTION := 10.0
const STOP_SPEED := 4.0
const AIR_ACCEL := 24.0
const SLIDE_BOOST := 4.0
const SLIDE_DECAY := 4.0
const DASH_SPEED := 26.0
const DASH_TIME := 0.15
const STAMINA_MAX := 3.0
const STAMINA_REGEN := 1.0
const WALL_JUMPS := 3
const WALL_PUSH := 9.0
const SLAM_SPEED := 45.0
const SLAM_WINDOW := 0.2
const SLAM_JUMP := 18.0
const COYOTE := 0.1
const BUFFER := 0.1
const PUNCH_PUSH := 13.0       # duvara/sütuna yumruk: yüzeyden fırlatma hızı
const PUNCH_UP := 6.5          # en az bu kadar yukarı
const PUNCH_BOUNCES := 2       # yere değmeden en fazla iki yumruk sekmesi


static func forward(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## Girdinin dünya uzayındaki yatay yönü (uzunluğu en fazla 1).
static func wish_dir(inp: PlayerInput) -> Vector3:
	var d := Basis(Vector3.UP, inp.yaw) * Vector3(inp.move.x, 0.0, -inp.move.y)
	return d.limit_length(1.0)


static func step(s: MoveState, inp: PlayerInput, prev: PlayerInput, on_floor: bool, wall_normal: Vector3, dt: float) -> MoveState:
	var n := s.copy()
	var v := n.velocity
	var wish := wish_dir(inp)

	# Zamanlayıcılar
	n.stamina = minf(STAMINA_MAX, n.stamina + STAMINA_REGEN * dt)
	if on_floor:
		n.coyote = COYOTE
		n.wall_jumps = 0
		n.punch_bounces = 0
	else:
		n.coyote = maxf(0.0, n.coyote - dt)
	n.jump_buffer = BUFFER if inp.pressed(PlayerInput.JUMP, prev) else maxf(0.0, n.jump_buffer - dt)
	n.slam_window = maxf(0.0, n.slam_window - dt)
	if on_floor and n.slamming:
		n.slamming = false
		n.slam_window = SLAM_WINDOW

	# Çömelme: yerde kayma, havada çakılma
	if on_floor:
		if inp.has(PlayerInput.CROUCH) and not n.sliding:
			n.sliding = true
			var h := Vector3(v.x, 0.0, v.z)
			var dir := h.normalized() if h.length() > 0.5 else (wish.normalized() if wish.length() > 0.1 else forward(inp.yaw))
			var spd := maxf(h.length(), RUN + SLIDE_BOOST)   # itki üst üste binmez (kayma-zıplama sınırsız hızlanmasın)
			v.x = dir.x * spd
			v.z = dir.z * spd
		elif not inp.has(PlayerInput.CROUCH):
			n.sliding = false
	else:
		n.sliding = false
		if inp.pressed(PlayerInput.CROUCH, prev) and not n.slamming:
			n.slamming = true
			n.dash_left = 0.0
			v = Vector3(0.0, -SLAM_SPEED, 0.0)

	# Dash: havada da çalışır, sürerken yerçekimi askıda
	if inp.pressed(PlayerInput.DASH, prev) and n.stamina >= 1.0:
		n.stamina -= 1.0
		n.dash_left = DASH_TIME
		n.dash_dir = wish.normalized() if wish.length() > 0.1 else forward(inp.yaw)
		n.slamming = false
		n.sliding = false
		v.y = 0.0          # dash düz gider: yükselme hızı korunmaz (duvar aşma yok)

	if n.dash_left > 1e-4:
		n.dash_left -= dt
		v.x = n.dash_dir.x * DASH_SPEED
		v.z = n.dash_dir.z * DASH_SPEED
		v.y = 0.0
	else:
		n.dash_left = 0.0
		var h := Vector3(v.x, 0.0, v.z)
		if on_floor and n.sliding:
			var spd := h.length()
			if spd > RUN:
				h = h.normalized() * maxf(RUN, spd - SLIDE_DECAY * dt)
		elif on_floor:
			h = _friction(h, dt)
			h = _accelerate(h, wish, RUN, GROUND_ACCEL, dt)
		else:
			h = _accelerate(h, wish, RUN, AIR_ACCEL, dt)
		v.x = h.x
		v.z = h.z
		if n.slamming:
			v.y = -SLAM_SPEED
		elif not on_floor:
			v.y -= GRAVITY * dt
		elif v.y < 0.0:
			v.y = 0.0

	# Zıplama: yer / coyote / çakılma sonrası / duvardan sekme
	if n.jump_buffer > 0.0:
		if on_floor or n.coyote > 0.0:
			v.y = SLAM_JUMP if n.slam_window > 0.0 else JUMP
			n.jump_buffer = 0.0
			n.coyote = 0.0
			n.slam_window = 0.0
			n.sliding = false
		elif wall_normal != Vector3.ZERO and n.wall_jumps < WALL_JUMPS:
			var push := Vector3(wall_normal.x, 0.0, wall_normal.z).normalized() * WALL_PUSH
			v.x += push.x
			v.z += push.z
			v.y = JUMP
			n.wall_jumps += 1
			n.jump_buffer = 0.0
			n.slamming = false

	n.velocity = v
	return n


## Duvara ya da sütuna yumruk: yüzeyden geri fırlarsın, momentum korunur (yüzeye doğru olan kısım
## sıfırlanır), en az PUNCH_UP yukarı. Havada zincirleme ivme kazanmak için; yerde sınırsız değil.
static func punch_bounce(s: MoveState, normal: Vector3) -> MoveState:
	var n := s.copy()
	if n.punch_bounces >= PUNCH_BOUNCES:
		return n
	var v := n.velocity
	var into := v.dot(normal)
	if into < 0.0:
		v -= normal * into
	v += normal * PUNCH_PUSH
	v.y = maxf(v.y, PUNCH_UP)
	n.velocity = v
	n.punch_bounces += 1
	n.slamming = false
	n.dash_left = 0.0
	return n


## Quake tarzı sürtünme.
static func _friction(h: Vector3, dt: float) -> Vector3:
	var spd := h.length()
	if spd < 0.01:
		return Vector3.ZERO
	var drop := maxf(spd, STOP_SPEED) * FRICTION * dt
	return h * (maxf(0.0, spd - drop) / spd)


## Quake tarzı ivme: istenen yöndeki hız bileşeni sınıra kadar artar; üstündeki momentum korunur.
static func _accelerate(h: Vector3, wish: Vector3, max_speed: float, accel: float, dt: float) -> Vector3:
	if wish.length() < 0.01:
		return h
	var dir := wish.normalized()
	var want := max_speed * wish.length()
	var add := want - h.dot(dir)
	if add <= 0.0:
		return h
	return h + dir * minf(add, accel * dt)
