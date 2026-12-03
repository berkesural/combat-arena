class_name WeaponDefs
extends RefCounted
## Silah değerleri: yeni silah = yeni satır + ORDER'a eklemek.
## model: fwd = model uzayında namlu yönü, len = ekrandaki boy (m), grip = avucun arkadan uzaklığı (boyun oranı),
## drop = avucun altındaki kısım (m), muzzle_h = namlu ağzının yüksekliği (alttan oran), lo/hi = görünen parçaların model uzayındaki sınırları (deri bağlama pozunda, tools ile ölçüldü), hide = gizlenecek mesh düğüm adları,
## shoot/reload = modelin kendi animasyon adları.

const ORDER := ["luger", "revolver", "contender", "shotgun", "rifle", "crossbow"]

const WEAPONS := {
	"luger": {"name": "Toggle Pistol", "damage": 18.0, "head_mult": 2.0, "interval": 0.15, "mag": 8, "reload": 1.2,
		"range": 200.0, "pellets": 1, "spread": 0.0, "pitch": 1.15, "kick": 0.015, "shake": 0.1,
		"model": {"path": "res://assets/models/weapons/luger/scene.gltf", "lo": Vector3(-2.79, -13.04, -9.14), "hi": Vector3(2.79, 11.51, 31.78), "fwd": Vector3(0, 0, 1), "len": 0.26,
			"grip": 0.2, "drop": 0.1, "muzzle_h": 0.8, "hide": [], "shoot": "fire reload", "reload": ""}},
	"revolver": {"name": "Steam Revolver", "damage": 34.0, "head_mult": 2.0, "interval": 0.32, "mag": 6, "reload": 1.8,
		"range": 200.0, "pellets": 1, "spread": 0.0, "pitch": 0.95, "kick": 0.025, "shake": 0.16,
		"model": {"path": "res://assets/models/weapons/revolver/scene.gltf", "lo": Vector3(-33.6, -134.6, -143.8), "hi": Vector3(26.7, 55.0, 176.5), "fwd": Vector3(0, 0, 1), "len": 0.34,
			"grip": 0.22, "drop": 0.12, "muzzle_h": 0.82, "hide": [], "shoot": "Shoot_Caliber_1", "reload": "OpenCylinders"}},
	"contender": {"name": "Hand Cannon", "damage": 85.0, "head_mult": 2.0, "interval": 0.9, "mag": 1, "reload": 1.5,
		"range": 250.0, "pellets": 1, "spread": 0.0, "pitch": 0.75, "kick": 0.05, "shake": 0.3,
		"model": {"path": "res://assets/models/weapons/contender/scene.gltf", "lo": Vector3(-0.0217, -0.1034, -0.2592), "hi": Vector3(0.0188, 0.105, 0.2652), "fwd": Vector3(0, 0, -1), "len": 0.4,
			"grip": 0.18, "drop": 0.12, "muzzle_h": 0.85, "hide": [], "shoot": "", "reload": "ContenderReload"}},
	"shotgun": {"name": "Drum Shotgun", "damage": 11.0, "head_mult": 1.5, "interval": 0.75, "mag": 5, "reload": 2.4,
		"range": 60.0, "pellets": 8, "spread": 5.5, "pitch": 0.7, "kick": 0.06, "shake": 0.35,
		"model": {"path": "res://assets/models/weapons/shotgun/scene.gltf", "lo": Vector3(-0.1316, -0.8477, -1.7059), "hi": Vector3(0.1333, 0.197, 1.5206), "fwd": Vector3(0, 0, 1), "len": 0.5,
			"grip": 0.2, "drop": 0.13, "muzzle_h": 0.92, "hide": ["Object_7", "Object_9", "Object_11", "Object_13", "Object_15"], "shoot": "Shoot", "reload": "Unload/Reload"}},
	"rifle": {"name": "Wheellock Rifle", "damage": 70.0, "head_mult": 2.5, "interval": 1.2, "mag": 1, "reload": 2.2,
		"range": 400.0, "pellets": 1, "spread": 0.0, "pitch": 0.6, "kick": 0.06, "shake": 0.32,
		"model": {"path": "res://assets/models/weapons/rifle/scene.gltf", "lo": Vector3(-45.92, -13.94, -4.32), "hi": Vector3(84.96, 11.18, 5.56), "fwd": Vector3(1, 0, 0), "len": 0.95,
			"grip": 0.32, "drop": 0.1, "muzzle_h": 0.75, "hide": [], "shoot": "", "reload": "Armature|ArmatureAction"}},
	"crossbow": {"name": "Crossbow", "damage": 60.0, "head_mult": 2.5, "interval": 1.0, "mag": 1, "reload": 1.6,
		"range": 150.0, "pellets": 1, "spread": 0.0, "pitch": 1.4, "kick": 0.03, "shake": 0.18,
		"model": {"path": "res://assets/models/weapons/crossbow/scene.gltf", "lo": Vector3(-31.35, -10.54, -21.99), "hi": Vector3(31.36, 14.16, 53.66), "fwd": Vector3(0, 0, 1), "len": 0.7,
			"grip": 0.3, "drop": 0.1, "muzzle_h": 0.65, "hide": ["Object_7"], "shoot": "", "reload": "allanimations"}},
	"knuckles": {"name": "Knuckles", "damage": 35.0, "reach": 2.2, "cone_deg": 35.0, "cooldown": 0.45, "knockback": 9.0, "parry_window": 0.15},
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
