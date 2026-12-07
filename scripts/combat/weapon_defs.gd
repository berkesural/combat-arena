class_name WeaponDefs
extends RefCounted
## Silah değerleri: yeni silah = yeni satır + ORDER'a eklemek.
## model: silah sahnesi. Eldeki yeri, tutuşu, atış/doldurma koreografisi: ViewmodelData (tools/vm/gen_data.py).

const ORDER := ["luger", "revolver", "contender", "shotgun", "rifle", "crossbow"]

const WEAPONS := {
	"luger": {"name": "Toggle Pistol", "damage": 18.0, "head_mult": 2.0, "interval": 0.15, "mag": 8, "reload": 1.6,
		"range": 200.0, "pellets": 1, "spread": 0.0, "pitch": 1.15, "kick": 0.015, "shake": 0.1,
		"zoom": 0.85, "speed": 150, "move_spread": 0.8, "model": {"path": "res://assets/models/weapons/luger/scene.gltf"}},
	"revolver": {"name": "Steam Revolver", "damage": 34.0, "head_mult": 2.0, "interval": 0.32, "mag": 6, "reload": 2.0,
		"range": 200.0, "pellets": 1, "spread": 0.0, "pitch": 0.95, "kick": 0.025, "shake": 0.16,
		"zoom": 0.82, "speed": 170, "move_spread": 1.2, "model": {"path": "res://assets/models/weapons/revolver/scene.gltf"}},
	"contender": {"name": "Hand Cannon", "damage": 70.0, "head_mult": 2.0, "interval": 0.9, "mag": 1, "reload": 1.8,
		"range": 250.0, "pellets": 1, "spread": 0.0, "pitch": 0.75, "kick": 0.05, "shake": 0.3,
		"zoom": 0.72, "speed": 230, "move_spread": 2.5, "model": {"path": "res://assets/models/weapons/contender/scene.gltf"}},
	"shotgun": {"name": "Drum Shotgun", "damage": 10.0, "head_mult": 1.2, "interval": 0.75, "mag": 5, "reload": 3.2,
		"range": 60.0, "pellets": 8, "spread": 5.5, "pitch": 0.7, "kick": 0.06, "shake": 0.35,
		"zoom": 0.9, "speed": 130, "move_spread": 1.0, "model": {"path": "res://assets/models/weapons/shotgun/scene.gltf"}},
	"rifle": {"name": "Wheellock Rifle", "damage": 70.0, "head_mult": 2.5, "interval": 1.2, "mag": 1, "reload": 2.8,
		"range": 400.0, "pellets": 1, "spread": 0.0, "pitch": 0.6, "kick": 0.06, "shake": 0.32,
		"hip_spread": 2.0, "zoom": 0.28, "scope": true, "speed": 320, "move_spread": 3.5, "model": {"path": "res://assets/models/weapons/rifle/scene.gltf"}},
	"crossbow": {"name": "Crossbow", "damage": 60.0, "head_mult": 2.5, "interval": 1.0, "mag": 1, "reload": 1.8,
		"range": 150.0, "pellets": 1, "spread": 0.0, "pitch": 1.4, "kick": 0.03, "shake": 0.18,
		"zoom": 0.62, "speed": 75, "drop": 14.0, "move_spread": 1.5, "model": {"path": "res://assets/models/weapons/crossbow/scene.gltf"}},
	"knuckles": {"name": "Knuckles", "damage": 35.0, "reach": 2.2, "cone_deg": 35.0, "cooldown": 0.45, "knockback": 9.0, "parry_window": 0.15},
	# istihkâm küreği (V): ağır yakın dövüş, vuruş savuruşun ortasında (hit_delay) iner
	"shovel": {"name": "Sapper Shovel", "damage": 60.0, "reach": 2.6, "cone_deg": 40.0, "cooldown": 0.7, "knockback": 13.0, "hit_delay": 0.13},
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
		sp *= 0.5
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
static func pellet_dirs(aim: Vector3, pellets: int, spread_deg: float, rng: RandomNumberGenerator) -> Array[Vector3]:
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
	for i in maxi(pellets, 1):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * tan(deg_to_rad(spread_deg))
		out.append((aim + (side * cos(a) + up * sin(a)) * r).normalized())
	return out
