class_name Health
extends Node
## Can. regen_delay saniye hasar almazsa tamamen dolar (hedef manken).

signal damaged(d: DamageInfo)

var max_hp := 100.0
var hp := 100.0
var regen_delay := -1.0      # < 0: yenilenmez
var _since := 0.0


func setup(max_v: float, regen := -1.0) -> Health:
	max_hp = max_v
	hp = max_v
	regen_delay = regen
	return self


func take(d: DamageInfo) -> float:
	var applied := minf(d.amount, hp)
	hp -= applied
	_since = 0.0
	damaged.emit(d)
	return applied


func tick(dt: float) -> void:
	_since += dt
	if regen_delay >= 0.0 and _since >= regen_delay and hp < max_hp:
		hp = max_hp


func _process(dt: float) -> void:
	tick(dt)
