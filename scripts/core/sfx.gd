class_name Sfx
extends Node
## Ses çalar (main sahibidir). sfx("pistol") -> assets/audio/pistol.wav. Küçük bir çalar havuzu kullanır.

const DIR := "res://assets/audio/%s.wav"
## Çeşitlemeler: ad.wav yerine ad_v1.wav, ad_v2.wav ... varsa her çalışta rastgele biri (aynı ses üst üste tekrarlamaz).
const MAX_VARIANTS := 8
static var _streams := {}
static var _last := {}


## Sesin akışı (çeşitlemeler arasından rastgele, bir öncekini tekrarlamadan); yoksa null.
static func stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var list: Array[AudioStream] = []
		for i in range(1, MAX_VARIANTS + 1):
			var vp := DIR % ("%s_v%d" % [sound, i])
			if not ResourceLoader.exists(vp):
				break
			list.append(load(vp))
		if list.is_empty() and ResourceLoader.exists(DIR % sound):
			list.append(load(DIR % sound))
		_streams[sound] = list
	var l: Array = _streams[sound]
	if l.is_empty():
		return null
	var i := randi() % l.size()
	if l.size() > 1 and i == int(_last.get(sound, -1)):
		i = (i + 1) % l.size()
	_last[sound] = i
	return l[i]

var _pool: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)


func play(sound: String, db := 0.0, pitch_var := 0.05, pitch := 1.0) -> void:
	var st := stream(sound)
	if st == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = st
	p.volume_db = db
	p.pitch_scale = pitch * (1.0 + randf_range(-pitch_var, pitch_var))
	p.play()
