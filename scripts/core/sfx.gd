class_name Sfx
extends Node
## Ses çalar (main sahibidir). sfx("pistol") -> assets/audio/pistol.wav. Küçük bir çalar havuzu kullanır.

const DIR := "res://assets/audio/%s.wav"

var _pool: Array[AudioStreamPlayer] = []
var _cache := {}
var _next := 0


func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)


func play(sound: String, db := 0.0, pitch_var := 0.05, pitch := 1.0) -> void:
	if not _cache.has(sound):
		var path := DIR % sound
		_cache[sound] = load(path) if ResourceLoader.exists(path) else null
	if _cache[sound] == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _cache[sound]
	p.volume_db = db
	p.pitch_scale = pitch * (1.0 + randf_range(-pitch_var, pitch_var))
	p.play()
