class_name TorchLight
extends OmniLight3D
## Meşale ışığı: enerjisi gürültüyle titrer.

var _base := 1.0
var _t := 0.0
var _seed := 0.0


func _ready() -> void:
	_base = light_energy
	_seed = randf() * 50.0


func _process(dt: float) -> void:
	_t += dt
	light_energy = _base * (1.0 + 0.1 * sin(_t * 11.0 + _seed) + 0.06 * sin(_t * 27.0 + _seed * 3.0))
