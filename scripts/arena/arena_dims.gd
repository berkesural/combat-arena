class_name ArenaDims
extends RefCounted
## Kolezyum ölçüleri (metre). Hepsi tek yerde: ayar burada yapılır.

const A := 35.0                 # kum zeminin x yarı ekseni
const B := 25.0                 # z yarı ekseni
const PODIUM_H := 6.0           # zeminden ilk tribüne duvar
const WALL_T := 1.5             # podyum duvarı kalınlığı
const TIERS := 3
const TIER_RISE := 3.0
const TIER_DEPTH := 4.0
const SEGMENTS := 48            # halkaların parça sayısı
const PILLARS := 32             # kemer sütunları
const ARCH_H := 6.0
const WALKWAY_W := 2.5
const OUTER_H := 42.0           # en dıştaki duvar: yürüme yolundan çakılma+sekmeyle bile aşılamaz
const CELL := 3.0               # zemin ızgarası (kapaklar bir hücre)
const TUNNEL_OFF := -8.0        # tünel halkası, zemin kenarından içeri
const TUNNEL_W := 4.0
const TUNNEL_DEPTH := 4.0
const PITS := 6
const COVER := 8
const TORCHES := 12
const RAMP_SLOPE_DEG := 24.0
const FRAME_TOP := 0.02         # kapak çerçeveleri zeminle aynı hizada (takılma yok)
const PIT_STEP := 1.0           # kapak içindeki basamak yüksekliği (zıplama 1.45 m)


## Elipsin "off" metre dışarı kaydırılmış halkasında θ açısındaki nokta (y=0 düzleminde).
static func ring(theta: float, off: float) -> Vector3:
	return Vector3((A + off) * cos(theta), 0.0, (B + off) * sin(theta))


static func tier_top(i: int) -> float:
	return PODIUM_H + i * TIER_RISE


static func tier_off(i: int) -> float:
	return WALL_T + i * TIER_DEPTH


static func arch_off() -> float:
	return tier_off(TIERS) - 1.0


static func walkway_y() -> float:
	return tier_top(TIERS - 1) + ARCH_H
