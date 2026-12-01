class_name WeaponDefs
extends RefCounted
## Silah değerleri: yeni silah = yeni satır. (Tasarım belgesindeki başlangıç değerleri.)

const WEAPONS := {
	"pistol": {"name": "Pistol", "damage": 20.0, "head_mult": 2.0, "interval": 0.18, "mag": 12, "reload": 1.1, "range": 200.0},
	"knuckles": {"name": "Knuckles", "damage": 35.0, "reach": 2.2, "cone_deg": 35.0, "cooldown": 0.45, "knockback": 9.0, "parry_window": 0.15},
}
