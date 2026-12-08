class_name Maps
extends RefCounted
## Haritalar: kimlik, ad, kurucu ve doğma noktaları. Çok oyunculuda ev sahibinin haritası katılana gönderilir.
## Colosseum ve Silo Yard kaldırıldı (2026-12-08); tek harita Spillway.

const DEFAULT := "spillway"
const IDS := ["spillway"]
const NAMES := {"spillway": "Spillway"}
const DESAT := {"spillway": 0.2}     # son işlem: renk soldurma


static func make(_id: String) -> Node3D:
	return SpillwayBuilder.new()


static func spawns(_id: String) -> Array[Vector3]:
	return SpillwayBuilder.points()


static func next(id: String) -> String:
	return String(IDS[(IDS.find(id) + 1) % IDS.size()])
