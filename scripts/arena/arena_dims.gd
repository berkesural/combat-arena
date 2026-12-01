class_name ArenaDims
extends RefCounted
## Kolezyum ölçüleri (metre). Hepsi tek yerde: ayar burada yapılır.
## Görünen her sınır aynı zamanda çarpışmadır: görünmez duvar yok.

const A := 35.0                 # kum zeminin x yarı ekseni
const B := 25.0                 # z yarı ekseni
const PODIUM_H := 6.0           # zeminden ilk tribüne duvar
const WALL_T := 1.5             # podyum duvarı kalınlığı
const TIERS := 3
const TIER_RISE := 3.0
const TIER_DEPTH := 4.0
const SEGMENTS := 64            # halkaların dilim sayısı
const PILLARS := 32             # sütunlu galeri
const ARCH_H := 6.0             # galeri yüksekliği (sütun boyu)
const ATTIC_H := 4.0            # galerinin üstünde yükselen dış duvar
const COVER := 8
const TORCHES := 12
const STAIRWAYS := 4            # zeminden en üst kata çıkan radyal merdivenler
const STAIR_W := 3.2
const FLOOR_STAIR_RUN := 8.0    # zeminden ilk kata merdivenin yatay boyu


## Elipsin "off" metre dışarı kaydırılmış halkasında θ açısındaki nokta (y=0 düzleminde).
static func ring(theta: float, off: float) -> Vector3:
	return Vector3((A + off) * cos(theta), 0.0, (B + off) * sin(theta))


static func tier_top(i: int) -> float:
	return PODIUM_H + i * TIER_RISE


static func tier_off(i: int) -> float:
	return WALL_T + i * TIER_DEPTH


## Galeri sütunlarının halkası (en üst tribünün dış kısmı).
static func arch_off() -> float:
	return tier_off(TIERS) - 1.0


## Dış duvarın iç yüzü: oyuncunun gidebileceği en dış nokta.
static func outer_off() -> float:
	return tier_off(TIERS)


static func outer_top() -> float:
	return tier_top(TIERS - 1) + ARCH_H + ATTIC_H


## Radyal merdiven açıları (büyük eksenlerin arasında, köşegenlerde).
static func stair_angle(i: int) -> float:
	return TAU * (i + 0.125) / STAIRWAYS
