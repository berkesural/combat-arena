class_name Movement
extends RefCounted
## Ultrakill tarzı hareket, saf fonksiyon olarak: step(durum, girdi, önceki girdi, temaslar, dt) -> yeni durum.
## Çarpışmayı oyuncunun CharacterBody3D'si (move_and_slide) çözer; burası sadece hızı hesaplar.
## Sahneye bağlı olmadığı için birim testle doğrulanır; KT2'de istemci tahmini de bunu kullanır.

const RUN := 12.0
const JUMP := 10.0
const GRAVITY := 32.0          # daha ağır, daha oturaklı düşüş (zıplama tepesi ~1.56 m)
const FALL_MULT := 1.3         # düşerken yerçekimi artar: zıplama çevik, iniş ağır ve net
const GROUND_ACCEL := 76.0     # FRICTION*RUN (72) üstünde olmalı yoksa 12 m/s'ye ulaşılamaz; ~0.5 sn'de tam hız
const FRICTION := 6.0         # gövde kütlesi: hemen durmaz, ayak basarak yavaşlar
const PLANT := 0.75            # geri dönerken (istek hıza ters) ivme bu kadar: ayak diremesi
const STOP_SPEED := 4.0
const AIR_ACCEL := 15.0         # havada az kontrol: zıplayış bir karar, yön ortada değişmez
const CROUCH_SPEED := 5.0      # kayma bitince Ctrl basılıysa çömelerek yürüme hızı
const SLIDE_BOOST := 4.0
const SLIDE_FRICTION := 3.0    # kayma sürtünmesi (m/s²) — sonsuz kayma yok
const SLIDE_DRAG := 0.35       # hızla orantılı sürtünme: hızlı kayma daha çabuk söner
const SLIDE_MIN := 5.0         # bu hızın altına düşünce kayma biter
const SLIDE_STEER := 1.6       # kayarken yön çevirme (rad/s)
const WALL_CLIMB_MIN := 6.0    # duvara en az bu hızla gelirsen yukarı koşarsın
const WALL_CLIMB_SPEED := 9.5  # tırmanırken yükselme hızı
const WALL_CLIMB_TIME := 0.5   # tam hızda tırmanma süresi (çarpış hızıyla ölçeklenir)
const DASH_SPEED := 26.0
const DASH_TIME := 0.15
const STAMINA_MAX := 3.0
const STAMINA_REGEN := 1.0
const WALL_JUMPS := 3
const WALL_PUSH := 9.0
const SLAM_SPEED := 45.0
const SLAM_WINDOW := 0.2
const SLAM_JUMP := 18.0
const SLIDE_SLOPE := 1.0       # eğimde kayarken yerçekiminin yüzey boyunca payı (aşağı hızlanır, yukarı yavaşlar)
const COYOTE := 0.1
const BUFFER := 0.1
const PUNCH_PUSH := 17.0       # duvara/sütuna tekme (kick boost): yüzeyden fırlatma hızı
const PUNCH_UP := 9.5          # en az bu kadar yukarı
const PUNCH_LOOK := 8.0        # bakılan yönün duvardan yansıyan kısmına ek itki (hedefli boost)
const PUNCH_KEEP := 1.1        # duvar boyunca momentum biraz büyür
const PUNCH_BOUNCES := 2       # yere değmeden en fazla iki tekme sekmesi
const KICK_POGO := 15.5        # havada yere tekme: yukarı sıçrama
const KICK_GROUND := 13.0      # yerdeyken yere tekme: zıplamadan (10) güçlü takviye
const KICK_REBOUND := 9.0      # rakibe havada tekme: geri sekme
const WALL_SLIDE_SPEED := 3.5  # duvara bastırırken en fazla bu hızla kayarak inilir
const WALL_SLIDE_GRIP := 70.0  # düşüş hızı bu ivmeyle kayma hızına iner (yapışma değil, sürtünme hissi)
const HANG_OFFSET := 2.05      # asılıyken bar ile ayak arası (eller başın üstünde)
const BAR_REACH := 0.75        # ellerin bara bu kadar yaklaşınca tutunur
const BAR_BOOST_H := 15.0      # bardan zıplama: bakılan yönde en az bu yatay hız (durgun asılıyken eski fırlama)
const BAR_BOOST_UP := 10.0     # ve yukarı ek hız
const SWING_PUMP := 7.0        # W/S ile salınıma eklenen açısal ivme (rad/sn²) ≈ 14 m/s² çizgisel
const SWING_DAMP := 0.12       # salınımda hava/el sürtünmesi (1/sn)
const SWING_MAX := 24.0        # salınımda en fazla çizgisel hız (sonsuz pompa yok)
const JUMP_CUT := 0.5          # zıplama tuşu yükselirken bırakılırsa dikey hız bununla çarpılır
const REGRAB := 0.35
const HOOK_RANGE := 50.0       # kanca menzili
const HOOK_AIM_RADIUS := 0.6   # nişan affı: ince ışın ıskalarsa bu yarıçapta küre taraması
const HOOK_YANK := 9.0         # takıldığı an çapaya doğru ani çekiş
const HOOK_PULL := 62.0        # basılı tutarken çapaya doğru ivme
const HOOK_MAX := 34.0         # ip boyunca bu hızdan sonra çekiş eklenmez (yanal hız sınırsız: salınım)
const HOOK_LIFT := 0.55        # yerçekiminin bu kadarını ip taşır (havada asılı kalma hissi)
const HOOK_REEL := 14.0        # ip saniyede bu kadar sarılır
const HOOK_MIN := 2.5          # çapaya bu kadar yaklaşınca kanca kendiliğinden bırakır (sapan)
const HOOK_CHEST := 1.1        # ipin oyuncuya bağlandığı yükseklik
const HOOK_POP := 6.0          # bırakırken/varırken yukarı ek hız (zıplama takviyesi)
const HOOK_JUMP_BOOST := 1.18  # kancalıyken zıplamak hızı bu kadar büyütür + yukarı fırlatır
const HOOK_JUMP_CAP := 38.0    # kanca-zıplama takviyesi bu yatay hızın üstüne çıkarmaz (zincir sınırsız büyümesin)
const ROPE_DRAG := 0.08        # ipte hafif hava sürtünmesi
const MANTLE_MIN := 0.45       # kenar ayaklardan en az bu kadar yüksekse tırmanılır
const MANTLE_MAX := 2.3        # en fazla bu kadar (eller başın üstüne uzanır)
const MANTLE_UP := 11.0        # tırmanırken yükselme hızı
const MANTLE_FWD := 7.0        # kenarın üstüne geçerken ileri hız
const MANTLE_TIME := 0.5       # takılırsa tırmanma bu sürede biter


static func forward(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## Girdinin dünya uzayındaki yatay yönü (uzunluğu en fazla 1).
static func wish_dir(inp: PlayerInput) -> Vector3:
	var d := Basis(Vector3.UP, inp.yaw) * Vector3(inp.move.x, 0.0, -inp.move.y)
	return d.limit_length(1.0)


static func step(s: MoveState, inp: PlayerInput, prev: PlayerInput, on_floor: bool, wall_normal: Vector3, dt: float, floor_normal := Vector3.UP) -> MoveState:
	var n := s.copy()
	var v := n.velocity
	var wish := wish_dir(inp)
	n.regrab = maxf(0.0, n.regrab - dt)

	# Bara tutunmuş: sarkaç gibi salınır (W/S pompalar). Zıplama salınım hızıyla + takviyeyle bırakır,
	# çömelme salınım hızını aynen koruyarak bırakır.
	if n.hanging:
		n.stamina = minf(STAMINA_MAX, n.stamina + STAMINA_REGEN * dt)
		n.wall_jumps = 0
		n.punch_bounces = 0
		n.climb_used = false
		n.jump_cut = false
		n = swing(n, wish, dt)
		if inp.pressed(PlayerInput.JUMP, prev):
			n.hanging = false
			n.regrab = REGRAB
			n.velocity = swing_release(n.velocity, forward(inp.yaw))
		elif inp.pressed(PlayerInput.CROUCH, prev):
			n.hanging = false
			n.regrab = REGRAB
		return n

	# Zamanlayıcılar
	n.stamina = minf(STAMINA_MAX, n.stamina + STAMINA_REGEN * dt)
	if on_floor:
		n.coyote = COYOTE
		n.wall_jumps = 0
		n.punch_bounces = 0
		n.climb_used = false
		n.climbing = false
	else:
		n.coyote = maxf(0.0, n.coyote - dt)
	n.jump_buffer = BUFFER if inp.pressed(PlayerInput.JUMP, prev) else maxf(0.0, n.jump_buffer - dt)
	# değişken zıplama: yükselirken tuş bırakılırsa kısa zıplama
	if n.jump_cut:
		if v.y <= 0.0:
			n.jump_cut = false
		elif prev and prev.has(PlayerInput.JUMP) and not inp.has(PlayerInput.JUMP):
			v.y *= JUMP_CUT
			n.jump_cut = false
	n.slam_window = maxf(0.0, n.slam_window - dt)
	if on_floor and n.slamming:
		n.slamming = false
		n.slam_window = SLAM_WINDOW

	# Çömelme: yerde kayma, havada çakılma
	if not inp.has(PlayerInput.CROUCH):
		n.slide_spent = false
	if on_floor:
		if inp.has(PlayerInput.CROUCH) and not n.sliding and not n.slide_spent:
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
		# önceki yatay hız dash yönünde dash hızından fazlaysa korunur (dash yavaşlatmaz)
		n.dash_speed = maxf(DASH_SPEED, Vector3(v.x, 0.0, v.z).dot(n.dash_dir))
		n.jump_cut = false
		n.slamming = false
		n.sliding = false
		v.y = 0.0          # dash düz gider: yükselme hızı korunmaz (duvar aşma yok)

	if n.dash_left > 1e-4:
		n.dash_left -= dt
		v.x = n.dash_dir.x * maxf(n.dash_speed, DASH_SPEED)
		v.z = n.dash_dir.z * maxf(n.dash_speed, DASH_SPEED)
		v.y = 0.0
	else:
		n.dash_left = 0.0
		var h := Vector3(v.x, 0.0, v.z)
		if on_floor and n.sliding:
			h = slide_h(h, wish, dt) + slope_pull(floor_normal) * dt
			if h.length() < SLIDE_MIN:
				n.sliding = false
				n.slide_spent = true
		elif on_floor:
			h = _friction(h, dt)
			var top := CROUCH_SPEED if inp.has(PlayerInput.CROUCH) else RUN
			var plant := PLANT if h.length() > 4.0 and wish.dot(h.normalized()) < -0.3 else 1.0
			h = _accelerate(h, wish, top, GROUND_ACCEL * plant, dt)
		else:
			# hava kontrolü: yön değiştirebilir, koşu hızına çıkabilir; ama mevcut hızın üstüne hız eklemez
			var before := maxf(h.length(), RUN)
			h = _accelerate(h, wish, RUN, AIR_ACCEL, dt)
			if h.length() > before:
				h = h.normalized() * before
		v.x = h.x
		v.z = h.z
		if n.slamming:
			v.y = -SLAM_SPEED
		elif not on_floor:
			v.y -= GRAVITY * (FALL_MULT if v.y < 0.0 and not n.hook_on else 1.0) * dt
		elif v.y < 0.0:
			v.y = 0.0
	# Duvara koşma: ivmeyle duvara çarpıp ona doğru basmaya devam edersen kısa süre yukarı koşarsın
	# (sekmezsin). Üstte kenar varsa tırmanma (mantle) devralır. Zıplama duvardan geriye fırlatır.
	var into_wall := wall_normal != Vector3.ZERO and wish.dot(-Vector3(wall_normal.x, 0.0, wall_normal.z).normalized()) > 0.5
	if not n.climbing and not n.climb_used and not on_floor and into_wall and n.wall_impact >= WALL_CLIMB_MIN \
			and not n.slamming and not n.hook_on and n.dash_left <= 0.0:
		n.climbing = true
		n.climb_used = true
		n.climb_left = WALL_CLIMB_TIME * clampf(n.wall_impact / RUN, 0.6, 1.4)
	if n.climbing:
		n.climb_left -= dt
		if not into_wall or n.climb_left <= 0.0 or n.slamming or n.hook_on:
			n.climbing = false
			v.y = minf(v.y, WALL_CLIMB_SPEED * 0.45)   # tepede yumuşak bırakış
		else:
			v.y = move_toward(v.y, WALL_CLIMB_SPEED * clampf(n.climb_left / 0.18, 0.5, 1.0), 120.0 * dt)
			var wn := Vector3(wall_normal.x, 0.0, wall_normal.z).normalized()
			v -= wn * v.dot(wn)                    # duvara yapışık: ne içine ne dışına
			v.x *= 1.0 - minf(1.0, 3.0 * dt)
			v.z *= 1.0 - minf(1.0, 3.0 * dt)
	n.wall_impact = move_toward(n.wall_impact, 0.0, 30.0 * dt)   # çarpış ~0.2 sn hatırlanır (koş, çarp, zıpla)
	# Duvar kayması: havada duvara doğru basıyorsan düşüş yavaşlar (duvardan zıplama / tekmeyle çıkılır)
	n.wall_sliding = wall_slides(on_floor, wall_normal, wish, v.y, n.slamming or n.hook_on or n.dash_left > 0.0 or n.climbing)
	n.wall_n = wall_normal if n.wall_sliding else Vector3.ZERO
	if n.wall_sliding and v.y < -WALL_SLIDE_SPEED:
		v.y = move_toward(v.y, -WALL_SLIDE_SPEED, WALL_SLIDE_GRIP * dt)

	# Zıplama: yer / coyote / çakılma sonrası / duvardan sekme
	if n.jump_buffer > 0.0:
		if on_floor or n.coyote > 0.0:
			v.y = SLAM_JUMP if n.slam_window > 0.0 else JUMP
			n.jump_cut = true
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
			n.climbing = false

	n.velocity = v
	return n


## Eğimde kayarken yerçekiminin yüzey boyuncaki yatay bileşeni (düz zeminde sıfır).
static func slope_pull(floor_normal: Vector3) -> Vector3:
	var nrm := floor_normal.normalized()
	return Vector3(nrm.x, 0.0, nrm.z) * nrm.y * GRAVITY * SLIDE_SLOPE


## Salınım ekseni boyunca dimdik aşağı yön ve onunla dik "ileri" yön.
static func swing_frame(axis: Vector3) -> Array:
	var down := Vector3.DOWN - axis * axis.dot(Vector3.DOWN)
	if down.length() < 0.01:
		down = axis.cross(Vector3.RIGHT)
	down = down.normalized()
	return [down, axis.cross(down).normalized()]


## Gövdenin bara göre konumu (ayaklar), açıya göre.
static func swing_offset(s: MoveState) -> Vector3:
	var fr := swing_frame(s.swing_axis)
	return (fr[0] * cos(s.swing_theta) + fr[1] * sin(s.swing_theta)) * HANG_OFFSET


## Salınımın teğet yönü (θ artarken gidilen yön).
static func swing_tangent(s: MoveState) -> Vector3:
	var fr := swing_frame(s.swing_axis)
	return -fr[0] * sin(s.swing_theta) + fr[1] * cos(s.swing_theta)


## Sarkaç adımı: yerçekimi torku, W/S pompası, sönüm; hız sınırı. velocity = çizgisel salınım hızı.
static func swing(s: MoveState, wish: Vector3, dt: float) -> MoveState:
	var n := s.copy()
	var r := HANG_OFFSET
	var tang := swing_tangent(n)
	var alpha := -GRAVITY / r * sin(n.swing_theta)
	var th := Vector3(tang.x, 0.0, tang.z)
	if wish.length() > 0.1 and th.length() > 0.05:
		alpha += SWING_PUMP * wish.dot(th.normalized())
	n.swing_omega += alpha * dt
	n.swing_omega *= 1.0 - SWING_DAMP * dt
	n.swing_omega = clampf(n.swing_omega, -SWING_MAX / r, SWING_MAX / r)
	n.swing_theta = wrapf(n.swing_theta + n.swing_omega * dt, -PI, PI)
	n.velocity = swing_tangent(n) * n.swing_omega * r
	return n


## Zıplayarak bırakış: salınım hızı aynen + yukarı takviye; bakılan yönde en az BAR_BOOST_H.
static func swing_release(vel: Vector3, look: Vector3) -> Vector3:
	var h := Vector3(vel.x, 0.0, vel.z)
	var along := h.dot(look)
	if along < BAR_BOOST_H:
		h += look * (BAR_BOOST_H - maxf(along, 0.0))
	return Vector3(h.x, maxf(vel.y, 0.0) + BAR_BOOST_UP, h.z)


## Hareket modu (öncelik sırasıyla; ilk tutan kazanır). Hata ayıklama paneli ve animasyon için.
static func mode(s: MoveState, on_floor: bool) -> String:
	if s.mantling:
		return "mantle"
	if s.hanging:
		return "swing"
	if s.hook_on:
		return "grapple"
	if s.dash_left > 0.0:
		return "dash"
	if s.slamming:
		return "slam"
	if s.climbing:
		return "wall_climb"
	if s.sliding and on_floor:
		return "slide"
	if s.wall_sliding:
		return "wall_slide"
	if on_floor:
		return "ground"
	return "rising" if s.velocity.y > 0.0 else "falling"


## Duvar kayması koşulu: havada, düşerken, duvar var ve oyuncu duvara doğru basıyor.
static func wall_slides(on_floor: bool, wall_normal: Vector3, wish: Vector3, vy: float, busy: bool) -> bool:
	if on_floor or busy or wall_normal == Vector3.ZERO or vy > 0.0:
		return false
	var wn := Vector3(wall_normal.x, 0.0, wall_normal.z)
	if wn.length() < 0.5:
		return false
	return wish.dot(-wn.normalized()) > 0.2


## Havada yere tekme (pogo): yukarı sıçrar, yatay hız korunur.
static func kick_pogo(s: MoveState) -> MoveState:
	var n := s.copy()
	n.jump_cut = false
	if n.punch_bounces >= PUNCH_BOUNCES:
		return n
	n.velocity.y = maxf(n.velocity.y, KICK_POGO)
	n.punch_bounces += 1
	n.slamming = false
	n.dash_left = 0.0
	return n


## Yerdeyken yere tekme: güçlü zıplama, yatay hız biraz artar.
static func kick_ground(s: MoveState) -> MoveState:
	var n := s.copy()
	n.jump_cut = false
	n.velocity = Vector3(n.velocity.x * 1.08, maxf(n.velocity.y, KICK_GROUND), n.velocity.z * 1.08)
	n.sliding = false
	n.coyote = 0.0
	n.jump_buffer = 0.0
	return n


## Havada rakibe tekme: tekme yönünün tersine geri sekme.
static func kick_rebound(s: MoveState, fwd: Vector3) -> MoveState:
	var n := s.copy()
	n.jump_cut = false
	if n.punch_bounces >= PUNCH_BOUNCES:
		return n
	var back := -Vector3(fwd.x, 0.0, fwd.z).normalized() * KICK_REBOUND
	n.velocity = Vector3(n.velocity.x * 0.3 + back.x, maxf(n.velocity.y, PUNCH_UP * 0.8), n.velocity.z * 0.3 + back.z)
	n.punch_bounces += 1
	n.slamming = false
	n.dash_left = 0.0
	return n


## Kenar yüksekliği (ayaklardan) tırmanılabilir mi?
static func can_mantle(ledge_h: float) -> bool:
	return ledge_h >= MANTLE_MIN and ledge_h <= MANTLE_MAX


## Tırmanma başlar: ayaklar point'e varacak; önceki yatay hız sonunda geri verilir (akış kesilmez).
static func mantle_start(s: MoveState, point: Vector3) -> MoveState:
	if s.hanging:
		return s
	var n := s.copy()
	n.climbing = false
	n.wall_sliding = false
	n.jump_cut = false
	n.mantling = true
	n.mantle_point = point
	n.mantle_t = 0.0
	n.mantle_keep = Vector2(n.velocity.x, n.velocity.z).length()
	n.dash_left = 0.0
	n.slamming = false
	n.sliding = false
	n.hook_on = false
	return n


## Tırmanma adımı: önce dik yükselir, kenarı aşınca kenarın üstüne ilerler; bitince momentum geri gelir.
static func mantle(s: MoveState, pos: Vector3, dt: float) -> MoveState:
	if not s.mantling:
		return s
	var n := s.copy()
	n.mantle_t += dt
	var d := n.mantle_point - pos
	var h := Vector3(d.x, 0.0, d.z)
	if n.mantle_t >= MANTLE_TIME or (d.y <= 0.1 and h.length() < 0.15):
		n.mantling = false
		var dir := Vector3(n.velocity.x, 0.0, n.velocity.z)
		if dir.length() < 0.1:
			dir = h
		dir = dir.normalized() if dir.length() > 0.01 else Vector3.ZERO
		n.velocity = dir * maxf(n.mantle_keep, MANTLE_FWD)
		n.stamina = minf(STAMINA_MAX, n.stamina + STAMINA_REGEN * dt)
		return n
	if d.y > 0.0:
		n.velocity = Vector3(0.0, minf(MANTLE_UP, (d.y + 0.08) / dt), 0.0) + h.limit_length(1.0) * 1.5
	else:
		n.velocity = h.normalized() * minf(MANTLE_FWD, h.length() / dt)
	n.stamina = minf(STAMINA_MAX, n.stamina + STAMINA_REGEN * dt)
	return n


## Havadayken ellerin (baş üstü) bir bara yeterince yakınsa tutunur. bars: [[a, b], ...] uç noktalar.
static func try_grab(s: MoveState, pos: Vector3, bars: Array, on_floor: bool) -> MoveState:
	if on_floor or s.hanging or s.mantling or s.regrab > 0.0:     # tırmanma en yüksek öncelik: bitmeden tutunma yok
		return s
	var hands := pos + Vector3.UP * HANG_OFFSET
	for bar: Array in bars:
		var p := closest_on_segment(hands, bar[0], bar[1])
		if hands.distance_to(p) <= BAR_REACH:
			var n := s.copy()
			n.hanging = true
			n.hang_point = p
			# hız kopmasın: bara dik düzlemdeki hız salınıma dönüşür (bar boyuncası ve bara doğru olanı düşer)
			n.swing_axis = (bar[1] - bar[0]).normalized()
			var fr := swing_frame(n.swing_axis)
			var off := pos - p
			off -= n.swing_axis * off.dot(n.swing_axis)
			n.swing_theta = atan2(off.dot(fr[1]), off.dot(fr[0])) if off.length() > 0.05 else 0.0
			n.swing_omega = n.velocity.dot(swing_tangent(n)) / HANG_OFFSET
			n.swing_omega = clampf(n.swing_omega, -SWING_MAX / HANG_OFFSET, SWING_MAX / HANG_OFFSET)
			n.velocity = swing_tangent(n) * n.swing_omega * HANG_OFFSET
			n.jump_cut = false
			n.dash_left = 0.0
			n.slamming = false
			n.hook_on = false
			return n
	return s


static func closest_on_segment(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return a + ab * t


## Kanca takıldığı an: çapaya doğru ani çekiş; yerdeysen havaya kaldırır.
static func hook_attach(s: MoveState, pos: Vector3, point: Vector3) -> MoveState:
	if s.mantling or s.hanging:              # tırmanırken / bara asılıyken kanca atılmaz
		return s
	var n := s.copy()
	n.jump_cut = false
	var d := point - (pos + Vector3.UP * HOOK_CHEST)
	n.hook_on = true
	n.hook_point = point
	n.hook_len = d.length()
	n.velocity += d.normalized() * HOOK_YANK
	n.velocity.y = maxf(n.velocity.y, 4.0 if d.y > -1.0 else n.velocity.y)
	n.dash_left = 0.0
	n.slamming = false
	n.sliding = false
	return n


## Kanca bırakılırken: momentum korunur, yukarı küçük takviye (zıplamayla bırakınca güçlü fırlatma).
static func hook_release(s: MoveState, jumped: bool) -> MoveState:
	var n := s.copy()
	n.hook_on = false
	if jumped:
		var h0 := Vector3(n.velocity.x, 0, n.velocity.z)
		var h := h0 * HOOK_JUMP_BOOST
		if h.length() > maxf(HOOK_JUMP_CAP, h0.length()):
			h = h.normalized() * maxf(HOOK_JUMP_CAP, h0.length())
		n.velocity = Vector3(h.x, maxf(n.velocity.y, 0.0) + JUMP, h.z)
	else:
		n.velocity.y = maxf(n.velocity.y, 0.0) + HOOK_POP * 0.5
	return n


## Kanca ipi (yarı gerçekçi): çapaya doğru güçlü çekiş (ip yönünde HOOK_MAX'a kadar), yerçekiminin
## bir kısmını ip taşır, ip sarılır; ip gergin ve dışarı gidiyorsan o bileşen silinir (sarkaç),
## yanal hız korunur (salınımla ivme kazanılır). Çapaya varınca sapan gibi bırakır.
static func rope(s: MoveState, pos: Vector3, dt: float) -> MoveState:
	if not s.hook_on:
		return s
	var n := s.copy()
	var d := n.hook_point - (pos + Vector3.UP * HOOK_CHEST)
	var dist := d.length()
	if dist < HOOK_MIN:
		n.hook_on = false
		n.velocity.y = maxf(n.velocity.y, 0.0) + HOOK_POP
		return n
	var dir := d / dist
	n.hook_len = maxf(HOOK_MIN, minf(n.hook_len, dist) - HOOK_REEL * dt)
	var v := n.velocity
	var along := v.dot(dir)
	if along < HOOK_MAX:
		v += dir * minf(HOOK_PULL * dt, HOOK_MAX - along)
	v.y += GRAVITY * HOOK_LIFT * dt
	if dist > n.hook_len:
		var radial := v.dot(dir)
		if radial < 0.0:
			v -= dir * radial
	v *= 1.0 - ROPE_DRAG * dt
	n.velocity = v
	n.dash_left = 0.0
	n.slamming = false
	return n


## Duvara ya da sütuna yumruk: yüzeyden geri fırlarsın, momentum korunur (yüzeye doğru olan kısım
## sıfırlanır), en az PUNCH_UP yukarı. Havada zincirleme ivme kazanmak için; yerde sınırsız değil.
static func punch_bounce(s: MoveState, normal: Vector3, look := Vector3.ZERO) -> MoveState:
	var n := s.copy()
	n.jump_cut = false
	if n.punch_bounces >= PUNCH_BOUNCES:
		return n
	var v := n.velocity
	var into := v.dot(normal)
	if into < 0.0:
		v -= normal * into
	v = Vector3(v.x * PUNCH_KEEP, v.y, v.z * PUNCH_KEEP)
	v += normal * PUNCH_PUSH
	if look != Vector3.ZERO:
		# bakılan yön duvardan yansır: duvara çapraz bakıp tekme atınca o yöne fırlarsın
		var refl := look.normalized().bounce(normal)
		v += Vector3(refl.x, 0.0, refl.z) * PUNCH_LOOK
	v.y = maxf(v.y, PUNCH_UP)
	n.climbing = false
	n.velocity = v
	n.punch_bounces += 1
	n.slamming = false
	n.dash_left = 0.0
	return n


## Kayma: sürtünmeyle söner, kayarken yön biraz çevrilebilir.
static func slide_h(h: Vector3, wish: Vector3, dt: float) -> Vector3:
	var spd := h.length()
	if spd < 0.01:
		return h
	var dir := h / spd
	if wish.length() > 0.1:
		var ang := dir.signed_angle_to(wish.normalized(), Vector3.UP)
		dir = dir.rotated(Vector3.UP, clampf(ang, -SLIDE_STEER * dt, SLIDE_STEER * dt))
	spd = maxf(0.0, spd - (SLIDE_FRICTION + spd * SLIDE_DRAG) * dt)
	return dir * spd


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
