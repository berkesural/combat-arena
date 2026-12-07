class_name WeaponState
extends RefCounted
## Atış aralığı, şarjör ve doldurma. Şarjör boşalınca doldurma kendiliğinden başlar.

var def: Dictionary
var ammo := 0
var cooldown := 0.0
var reload_left := 0.0


static func of(id: String) -> WeaponState:
	var w := WeaponState.new()
	w.def = WeaponDefs.WEAPONS[id]
	w.ammo = int(w.def.get("mag", 0))
	return w


func can_fire() -> bool:
	return ammo > 0 and cooldown <= 0.0 and reload_left <= 0.0


const AUTO_DELAY := 0.3       # son mermiden sonra doldurma, atış hareketi bitince başlar


func fire() -> void:
	ammo -= 1
	cooldown = float(def["interval"])
	if ammo <= 0:
		start_reload(AUTO_DELAY)


func start_reload(delay := 0.0) -> void:
	if reload_left <= 0.0 and ammo < int(def["mag"]):
		reload_left = float(def["reload"]) + delay


## Elle başlatılan doldurmayı ateş keser (şarjörde mermi varsa): doldurma kilitlemesin.
func cancel_reload() -> bool:
	if reload_left > 0.0 and ammo > 0:
		reload_left = 0.0
		return true
	return false


func reloading() -> bool:
	return reload_left > 0.0


func tick(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	if reload_left > 0.0:
		reload_left -= dt
		if reload_left <= 0.0:
			reload_left = 0.0
			ammo = int(def["mag"])
