class_name WeaponDefs
extends RefCounted
## Silah değerleri: yeni silah = yeni satır + ORDER'a eklemek.
## Elde görünüşü, kol ve mekanizma klipleri: Viewmodel.RIGS (RetroWeaponsPack). auto: basılı tutunca ateş.

const ORDER := ["luger", "smg", "shotgun", "rifle"]

const WEAPONS := {
	"luger": {"name": "Service Pistol", "damage": 18.0, "head_mult": 2.0, "interval": 0.15, "mag": 10, "reload": 1.5,
		"range": 200.0, "pellets": 1, "spread": 0.0, "pitch": 1.15, "kick": 0.015, "shake": 0.1,
		"zoom": 0.85, "speed": 480, "move_spread": 0.8},
	# otomatik: tetik basılı kaldıkça ateş eder
	"smg": {"name": "Trench SMG", "damage": 10.0, "head_mult": 1.6, "interval": 0.085, "mag": 30, "reload": 2.1, "auto": true,
		"range": 160.0, "pellets": 1, "spread": 0.0, "pitch": 1.25, "kick": 0.008, "shake": 0.06,
		"hip_spread": 1.4, "zoom": 0.82, "speed": 450, "move_spread": 1.1},
	# saçma: halka desenli koni (her atış aynı biçim, hafif titrek); nişanda daralır ama tek çizgiye inmez
	"shotgun": {"name": "Pump Shotgun", "damage": 9.0, "head_mult": 1.2, "interval": 0.85, "mag": 5, "reload": 3.2,
		"range": 60.0, "pellets": 9, "spread": 6.0, "ads_spread": 0.75, "pattern": true, "pitch": 0.7, "kick": 0.06,
		"shake": 0.35, "zoom": 0.9, "speed": 420, "move_spread": 1.0},
	"rifle": {"name": "VSSK Vykhlop", "damage": 65.0, "head_mult": 2.5, "interval": 1.0, "mag": 5, "reload": 2.6,
		"range": 400.0, "pellets": 1, "spread": 0.0, "pitch": 0.6, "kick": 0.05, "shake": 0.3,
		"hip_spread": 2.0, "zoom": 0.5, "scope_zoom": 0.3, "speed": 900, "move_spread": 3.5},
	"knuckles": {"name": "Knuckles", "damage": 35.0, "reach": 2.2, "cone_deg": 35.0, "cooldown": 0.45, "knockback": 9.0, "parry_window": 0.15},
	# istihkâm küreği (V): ağır yakın dövüş, vuruş savuruşun ortasında (hit_delay) iner
	"shovel": {"name": "Sapper Shovel", "damage": 60.0, "reach": 2.6, "cone_deg": 40.0, "cooldown": 0.7, "knockback": 13.0, "hit_delay": 0.13},
	# ağır seçenek: daha çok hasar ve itme, daha yavaş (Ayarlar > Gameplay > Melee weapon)
	"sledge": {"name": "Sledgehammer", "damage": 85.0, "reach": 2.5, "cone_deg": 36.0, "cooldown": 0.95, "knockback": 19.0, "hit_delay": 0.17},
}


## Hareket isabeti: hız ve havada olmak sapma ekler (silahın move_spread'i kadar, derece).
## Kayarken ve yerde yavaşken sapma yok; nişan alınca yarıya iner. Tüfek nişansız ek sapma taşır.
const MOVE_SPREAD_FROM := 8.0    # bu yatay hızın altında hareket sapması yok (koşu 12)
const MOVE_SPREAD_FULL := 26.0   # bu hızda tam sapma (dash hızı)
const AIR_SPREAD := 0.5          # havada en az bu oranda sapma

static func spread_for(def: Dictionary, hspeed: float, airborne: bool, sliding: bool, aiming: bool) -> float:
	var k := clampf((hspeed - MOVE_SPREAD_FROM) / (MOVE_SPREAD_FULL - MOVE_SPREAD_FROM), 0.0, 1.0)
	if airborne:
		k = maxf(k, AIR_SPREAD)
	if sliding and not airborne:
		k *= 0.35                    # kayma dengeli bir atış platformu: momentumu korurken isabet
	var sp := float(def["spread"]) + float(def.get("move_spread", 0.0)) * k
	if aiming:
		sp *= float(def.get("ads_spread", 0.35))   # nişan alırken dar: gez-arpacık gerçekten isabet etsin
	else:
		sp += float(def.get("hip_spread", 0.0))
	return sp


## Momentum ödülü: yakın dövüş (kürek, tekme) hedefe doğru hızla orantılı fazladan vurur.
## 6 m/s'nin altında yok, 26 m/s'de (dash) +%50.
const MOMENTUM_FROM := 6.0
const MOMENTUM_FULL := 26.0
const MOMENTUM_BONUS := 0.5

static func momentum_mult(closing_speed: float) -> float:
	return 1.0 + MOMENTUM_BONUS * clampf((closing_speed - MOMENTUM_FROM) / (MOMENTUM_FULL - MOMENTUM_FROM), 0.0, 1.0)


## Denge çerçevesi: rakibin canına (hp) karşı silahın ölçüleri.
## Dönen: shot (tam isabet hasarı), body_shots/head_shots, body_ttk/head_ttk (sn, ilk atış 0'da),
## burst_dps (şarjör içi), sustained_dps (doldurma dahil), reload_down (doldurma payı), flight_20m (sn).
static func balance(id: String, hp := 100.0) -> Dictionary:
	var d: Dictionary = WEAPONS[id]
	var shot := float(d["damage"]) * int(d["pellets"])
	var head := shot * float(d["head_mult"])
	var mag := int(d["mag"])
	var iv := float(d["interval"])
	var cyc := WeaponState.AUTO_DELAY + float(d["reload"])          # şarjör boşalınca bir sonraki atışa kadar
	var gap := func(i: int) -> float: return cyc if i % mag == 0 else iv
	var ttk := func(per: float) -> Array:
		var n := int(ceil(hp / per))
		var t := 0.0
		for i in range(1, n):
			t += gap.call(i)
		return [n, t]
	var b: Array = ttk.call(shot)
	var h: Array = ttk.call(head)
	var mag_time := (mag - 1) * iv + cyc
	return {"shot": shot, "body_shots": b[0], "body_ttk": b[1], "head_shots": h[0], "head_ttk": h[1],
		"burst_dps": shot / iv, "sustained_dps": shot * mag / mag_time, "reload_down": cyc / mag_time,
		"flight_20m": 20.0 / float(d.get("speed", 1000.0))}


## Pompalı gibi saçmalar: n yönü, nişan etrafında rastgele koni (derece). Tek saçmada nişan aynen döner.
## pattern: saçma halka deseni (1 orta + iç halka + dış halka), rastgele dönmüş ve hafif titrek: her
## atış dolu bir koni, rastgele kümelenip boşluk bırakmaz.
static func pellet_dirs(aim: Vector3, pellets: int, spread_deg: float, rng: RandomNumberGenerator, pattern := false) -> Array[Vector3]:
	var out: Array[Vector3] = []
	aim = aim.normalized()
	if spread_deg <= 0.0:
		for i in maxi(pellets, 1):
			out.append(aim)
		return out
	var side := aim.cross(Vector3.UP)
	if side.length() < 0.01:
		side = aim.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(aim).normalized()
	var t := tan(deg_to_rad(spread_deg))
	if pattern and pellets > 2:
		var rot := rng.randf() * TAU
		var inner := maxi(1, (pellets - 1) / 3)
		for i in pellets:
			var r := 0.0
			var a := rot
			if i > 0 and i <= inner:
				r = 0.45
				a += TAU * float(i - 1) / inner
			elif i > inner:
				var k := i - inner - 1
				r = 0.92
				a += TAU * (float(k) + 0.5) / (pellets - 1 - inner)
			r = clampf(r + rng.randf_range(-0.08, 0.08), 0.0, 1.0)
			a += rng.randf_range(-0.2, 0.2)
			out.append((aim + (side * cos(a) + up * sin(a)) * r * t).normalized())
		return out
	for i in maxi(pellets, 1):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * t
		out.append((aim + (side * cos(a) + up * sin(a)) * r).normalized())
	return out
