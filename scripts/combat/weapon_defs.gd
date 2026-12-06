class_name WeaponDefs
extends RefCounted
## Silah değerleri: yeni silah = yeni satır + ORDER'a eklemek.
## model: silah sahnesi. Eldeki yeri, tutuşu, atış/doldurma koreografisi: ViewmodelData (tools/vm/gen_data.py).

const ORDER := ["luger", "revolver", "contender", "shotgun", "rifle", "crossbow"]

const WEAPONS := {
	"luger": {"name": "Toggle Pistol", "damage": 18.0, "head_mult": 2.0, "interval": 0.15, "mag": 8, "reload": 1.6,
		"range": 200.0, "pellets": 1, "spread": 0.0, "pitch": 1.15, "kick": 0.015, "shake": 0.1,
		"zoom": 0.85, "speed": 150, "model": {"path": "res://assets/models/weapons/luger/scene.gltf"}},
	"revolver": {"name": "Steam Revolver", "damage": 34.0, "head_mult": 2.0, "interval": 0.32, "mag": 6, "reload": 2.0,
		"range": 200.0, "pellets": 1, "spread": 0.0, "pitch": 0.95, "kick": 0.025, "shake": 0.16,
		"zoom": 0.82, "speed": 170, "model": {"path": "res://assets/models/weapons/revolver/scene.gltf"}},
	"contender": {"name": "Hand Cannon", "damage": 85.0, "head_mult": 2.0, "interval": 0.9, "mag": 1, "reload": 1.8,
		"range": 250.0, "pellets": 1, "spread": 0.0, "pitch": 0.75, "kick": 0.05, "shake": 0.3,
		"zoom": 0.72, "speed": 230, "model": {"path": "res://assets/models/weapons/contender/scene.gltf"}},
	"shotgun": {"name": "Drum Shotgun", "damage": 11.0, "head_mult": 1.5, "interval": 0.75, "mag": 5, "reload": 3.2,
		"range": 60.0, "pellets": 8, "spread": 5.5, "pitch": 0.7, "kick": 0.06, "shake": 0.35,
		"zoom": 0.9, "speed": 130, "model": {"path": "res://assets/models/weapons/shotgun/scene.gltf"}},
	"rifle": {"name": "Wheellock Rifle", "damage": 70.0, "head_mult": 2.5, "interval": 1.2, "mag": 1, "reload": 2.8,
		"range": 400.0, "pellets": 1, "spread": 0.0, "pitch": 0.6, "kick": 0.06, "shake": 0.32,
		"zoom": 0.28, "scope": true, "speed": 320, "model": {"path": "res://assets/models/weapons/rifle/scene.gltf"}},
	"crossbow": {"name": "Crossbow", "damage": 60.0, "head_mult": 2.5, "interval": 1.0, "mag": 1, "reload": 1.8,
		"range": 150.0, "pellets": 1, "spread": 0.0, "pitch": 1.4, "kick": 0.03, "shake": 0.18,
		"zoom": 0.62, "speed": 75, "drop": 14.0, "model": {"path": "res://assets/models/weapons/crossbow/scene.gltf"}},
	"knuckles": {"name": "Knuckles", "damage": 35.0, "reach": 2.2, "cone_deg": 35.0, "cooldown": 0.45, "knockback": 9.0, "parry_window": 0.15},
	# istihkâm küreği (V): ağır yakın dövüş, vuruş savuruşun ortasında (hit_delay) iner
	"shovel": {"name": "Sapper Shovel", "damage": 60.0, "reach": 2.6, "cone_deg": 40.0, "cooldown": 0.7, "knockback": 13.0, "hit_delay": 0.13},
}


## Pompalı gibi saçmalar: n yönü, nişan etrafında rastgele koni (derece). Tek saçmada nişan aynen döner.
static func pellet_dirs(aim: Vector3, pellets: int, spread_deg: float, rng: RandomNumberGenerator) -> Array[Vector3]:
	var out: Array[Vector3] = []
	aim = aim.normalized()
	if pellets <= 1 or spread_deg <= 0.0:
		out.append(aim)
		return out
	var side := aim.cross(Vector3.UP)
	if side.length() < 0.01:
		side = aim.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(aim).normalized()
	for i in pellets:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * tan(deg_to_rad(spread_deg))
		out.append((aim + (side * cos(a) + up * sin(a)) * r).normalized())
	return out
