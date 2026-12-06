class_name Maps
extends RefCounted
## Haritalar: kimlik, ad, kurucu ve doğma noktaları. Çok oyunculuda ev sahibinin haritası katılana gönderilir.

const IDS := ["colosseum", "silo", "spillway"]
const NAMES := {"colosseum": "Colosseum", "silo": "Silo Yard", "spillway": "Spillway"}
const DESAT := {"colosseum": 0.0, "silo": 0.35, "spillway": 0.3}     # son işlem: renk soldurma (beton haritası soluk)


static func make(id: String) -> Node3D:
	if id == "spillway":
		return SpillwayBuilder.new()
	if id == "silo":
		return SiloBuilder.new()
	return ArenaBuilder.new()


static func spawns(id: String) -> Array[Vector3]:
	if id == "spillway":
		return SpillwayBuilder.points()
	if id == "silo":
		return SiloBuilder.spawn_points()
	var out: Array[Vector3] = []
	for t: float in [0.0, PI, PI * 0.5, PI * 1.5]:
		out.append(ArenaDims.ring(t, -14.0) + Vector3(0, 0.1, 0))
	return out


static func next(id: String) -> String:
	return String(IDS[(IDS.find(id) + 1) % IDS.size()])
