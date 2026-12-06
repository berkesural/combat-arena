class_name PlayerInput
extends RefCounted
## Bir fizik adımının oyuncu girdisi. Oyuncu kodu tuşları değil bu kaydı okur;
## KT2'de aynı kayıt ağdan sunucuya gider (istemci tahmini aynı kayıtla yapılır).

const JUMP := 1
const DASH := 2
const CROUCH := 4
const FIRE := 8
const PUNCH := 16
const RELOAD := 32
const GRAPPLE := 64
const GRENADE := 128
const MELEE := 256
const PARRY := 512          # F: silahla karşılama (mermi / bomba geri savrulur)
const AIM := 1024           # sağ tık: nişan alma

var move := Vector2.ZERO     # x: sağ, y: ileri (-1..1)
var yaw := 0.0               # radyan, Y ekseni etrafında
var pitch := 0.0             # radyan, ±89°
var buttons := 0
var tick := 0


static func make(move_v := Vector2.ZERO, btns := 0, yaw_r := 0.0, pitch_r := 0.0) -> PlayerInput:
	var p := PlayerInput.new()
	p.move = move_v
	p.buttons = btns
	p.yaw = yaw_r
	p.pitch = pitch_r
	return p


func has(b: int) -> bool:
	return buttons & b != 0


## Bu adımda basıldı mı (önceki adımda basılı değildi).
func pressed(b: int, prev: PlayerInput) -> bool:
	return has(b) and (prev == null or not prev.has(b))
