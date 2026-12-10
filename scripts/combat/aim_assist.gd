class_name AimAssist
extends RefCounted
## Hafif nişan yardımı (yalnız insan oyuncu; Ayarlar > Gameplay > Aim assist, 0-100 %).
## İki parça: (1) mermi mıknatısı: ateş anında nişan, artının çok yakınındaki kafa/gövde noktasına doğru
## bükülür; (2) sürtünme: artı hedefin üstündeyken fare dönüşü biraz yavaşlar. Duvar arkasına çalışmaz.

const CONE_DEG := 3.5        # %100'de mıknatıs konisi (derece)
const NEAR_MISS := 0.55      # yakın mesafede konu genişletir: hedeften bu kadar metre ıskalama yakalanır
const MAX_RANGE := 80.0
const PULL := 0.8            # %100'de kalan açının ne kadarı kapanır
const FRICTION := 0.45       # %100'de artı hedefteyken fare dönüşü bu oranda yavaşlar


## Canlı hedeflerin nişan noktaları: [kafa, gövde].
static func points(t: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if ("dead" in t and t.dead) or ("frozen" in t and t.frozen):
		return out
	var head := Vector3.INF
	for c in t.get_children():
		if c is CollisionShape3D and c.get_meta("part", "") == "head" and not (c as CollisionShape3D).disabled:
			head = (c as Node3D).global_position
			break
	if head != Vector3.INF:
		out.append(head)
	out.append(t.aim_point() if t.has_method("aim_point") else t.global_position + Vector3(0, 1.2, 0))
	return out


## Artıya en yakın, görünen hedef noktası ve açısı (radyan). Yoksa [Vector3.INF, INF].
static func pick(from: Vector3, aim: Vector3, strength: float, tree: SceneTree, space: PhysicsDirectSpaceState3D,
		exclude: Array[RID]) -> Array:
	var best := Vector3.INF
	var best_ang := INF
	if strength <= 0.0:
		return [best, best_ang]
	for t: Node in tree.get_nodes_in_group("aim_target"):
		var n := t as Node3D
		if n == null or not n.is_inside_tree():
			continue
		for p: Vector3 in points(n):
			var to := p - from
			var dist := to.length()
			if dist < 0.5 or dist > MAX_RANGE:
				continue
			var ang := aim.angle_to(to / dist)
			var allow := maxf(deg_to_rad(CONE_DEG), atan(NEAR_MISS / dist)) * strength
			if ang > allow or ang >= best_ang:
				continue
			var q := PhysicsRayQueryParameters3D.create(from, p, 1, exclude)
			if not space.intersect_ray(q).is_empty():
				continue                                # duvar arkası: yardım yok
			best = p
			best_ang = ang
	return [best, best_ang]


## Ateş yönünü seçilen noktaya doğru büker.
static func bend(from: Vector3, aim: Vector3, strength: float, tree: SceneTree, space: PhysicsDirectSpaceState3D,
		exclude: Array[RID]) -> Vector3:
	var r := pick(from, aim, strength, tree, space, exclude)
	if r[0] == Vector3.INF:
		return aim
	var want := ((r[0] as Vector3) - from).normalized()
	return aim.slerp(want, clampf(PULL * (0.4 + 0.6 * strength), 0.0, 1.0)).normalized()
