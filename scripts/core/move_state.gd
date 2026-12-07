class_name MoveState
extends RefCounted
## Hareketin bütün durumu: Movement.step bunu alır, yenisini döner (saf fonksiyon).

var velocity := Vector3.ZERO
var stamina := 3.0           # dash çubukları (0-3)
var dash_left := 0.0
var dash_dir := Vector3.ZERO
var wall_jumps := 0
var coyote := 0.0
var jump_buffer := 0.0
var sliding := false
var slamming := false
var slam_window := 0.0       # çakılmadan sonra yüksek zıplama penceresi
var punch_bounces := 0       # bu havalanmada yapılan yumruk sekmesi
var hanging := false         # bara asılı
var hang_point := Vector3.ZERO
var regrab := 0.0            # bırakınca kısa süre tekrar tutunma yok
var hook_on := false         # kanca bir yere takılı
var hook_point := Vector3.ZERO
var hook_len := 0.0          # ipin şu anki uzunluğu (sarılınca kısalır)
var wall_sliding := false    # havada duvara bastırıp kayarak iniyor
var wall_n := Vector3.ZERO     # kayılan duvarın normali (görüntü için)
var mantling := false        # kenara tırmanıyor
var mantle_point := Vector3.ZERO   # ayakların varacağı kenar noktası
var mantle_t := 0.0          # tırmanmanın geçen süresi
var mantle_keep := 0.0       # tırmanmadan önceki yatay hız (bitince geri verilir)
var slide_spent := false     # kayma bitti; Ctrl bırakılmadan yeniden kayılmaz (çömelerek yürünür)
var climbing := false        # ivmeyle duvara koşup yukarı tırmanıyor
var climb_left := 0.0        # tırmanmanın kalan süresi
var climb_used := false      # yere değmeden bir kez
var wall_impact := 0.0       # duvara çarpış hızı (oyuncu ölçer; çarpışma bu hızı siler)
var jump_cut := false        # yerden zıplandı: tuş erken bırakılırsa yükseliş kesilir (değişken zıplama)
var dash_speed := 0.0        # bu dash'in hızı (önceki hız daha yüksekse o korunur)
var swing_axis := Vector3.RIGHT   # salınılan barın ekseni
var swing_theta := 0.0       # sarkaç açısı (0: dimdik aşağı)
var swing_omega := 0.0       # açısal hız (rad/sn)


func copy() -> MoveState:
	var c := MoveState.new()
	c.velocity = velocity
	c.stamina = stamina
	c.dash_left = dash_left
	c.dash_dir = dash_dir
	c.wall_jumps = wall_jumps
	c.coyote = coyote
	c.jump_buffer = jump_buffer
	c.sliding = sliding
	c.slamming = slamming
	c.slam_window = slam_window
	c.punch_bounces = punch_bounces
	c.hanging = hanging
	c.hang_point = hang_point
	c.regrab = regrab
	c.hook_on = hook_on
	c.hook_point = hook_point
	c.hook_len = hook_len
	c.mantling = mantling
	c.wall_sliding = wall_sliding
	c.wall_n = wall_n
	c.mantle_point = mantle_point
	c.mantle_t = mantle_t
	c.mantle_keep = mantle_keep
	c.slide_spent = slide_spent
	c.climbing = climbing
	c.climb_left = climb_left
	c.climb_used = climb_used
	c.wall_impact = wall_impact
	c.jump_cut = jump_cut
	c.dash_speed = dash_speed
	c.swing_axis = swing_axis
	c.swing_theta = swing_theta
	c.swing_omega = swing_omega
	return c
