class_name Bullet
extends Node3D
## Mermi: her fizik karesinde hızı kadar ışın atar (tünelleme yok), hafif düşer, görünür iz bırakır.
## Savuşturan (F) rakip mermiyi nişan yönüne geri yollar; artık sahibi odur ve ilk sahibine çarpabilir.

const LIFE := 3.0
const GRAVITY := 6.0          # oyun hissi için hafif düşüş (tatar yayı kendi değerini verir)
const PARRY_REACH := 2.4
const PARRY_BOOST := 1.25

var velocity := Vector3.ZERO
var gravity := GRAVITY
var shooter: Node3D = null      # vurmayacağı gövde
var owner_weapons: Node = null  # isabet bildirimi (hitmarker, hitstop) buraya gider
var def: Dictionary = {}
var parried := false
var _age := 0.0
var life := LIFE


## Ömür: silahın menzili kadar yol (en fazla LIFE).
static func life_for(d: Dictionary) -> float:
	var sp := float(d.get("speed", 0.0))
	if sp <= 0.0 or not d.has("range"):
		return LIFE
	return minf(LIFE, float(d["range"]) / sp)
var _mesh: MeshInstance3D
var _vis_off := Vector3.ZERO
const VIS_BLEND := 0.07


## vis_off: görüntünün başlangıçta gerçek konumdan farkı (namlu ağzı - göz); VIS_BLEND sürede sıfıra iner.
static func spawn(parent: Node, at: Vector3, vel: Vector3, from_body: Node3D, weapons: Node, d: Dictionary,
		vis_off := Vector3.ZERO) -> Bullet:
	var b := Bullet.new()
	b._vis_off = vis_off
	b.velocity = vel
	b.shooter = from_body
	b.owner_weapons = weapons
	b.def = d
	b.gravity = float(d.get("drop", GRAVITY))
	b.life = life_for(d)
	parent.add_child(b)
	b.global_position = at
	return b


func _ready() -> void:
	add_to_group("projectile")
	_mesh = MeshInstance3D.new()
	var pellet := int(def.get("pellets", 1)) > 1          # saçma: kısa, ince çizgiler (koni olarak açılır)
	var ln := 1.2 if pellet else 0.9
	_mesh.mesh = FX._shared("pellet_box" if pellet else "bullet_box", func() -> Resource:
		var box := BoxMesh.new()
		box.size = Vector3(0.05, 0.05, 1.2) if pellet else Vector3(0.03, 0.03, 0.9)
		return box)
	_mesh.position = Vector3(0, 0, ln / 2.0)
	_mesh.set_meta("rest", _mesh.position)
	_mesh.material_override = FX._shared("bullet", func() -> Material: return FX._emissive(Color(1.0, 0.82, 0.45, 0.95), 5.0))
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_orient()
	_place_mesh()


## Görüntü namlu ağzından başlar, VIS_BLEND sürede merminin gerçek yoluna oturur.
func _place_mesh() -> void:
	var rest: Vector3 = _mesh.get_meta("rest")
	if _vis_off == Vector3.ZERO:
		_mesh.position = rest
		return
	var k := clampf(1.0 - _age / VIS_BLEND, 0.0, 1.0)
	_mesh.position = rest + global_basis.inverse() * (_vis_off * k)
	if k <= 0.0:
		_vis_off = Vector3.ZERO


func _process(_dt: float) -> void:
	if _vis_off != Vector3.ZERO:
		_place_mesh()


func _orient() -> void:
	if velocity.length_squared() > 0.01:
		var up := Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.RIGHT
		look_at(global_position + velocity, up)


## Bir sonraki konum: saf adım (test edilebilir).
static func step(pos: Vector3, vel: Vector3, grav: float, dt: float) -> Array:
	var v := vel + Vector3.DOWN * grav * dt
	return [pos + (vel + v) * 0.5 * dt, v]


func _physics_process(dt: float) -> void:
	_age += dt
	if _age > life:
		queue_free()
		return
	var from := global_position
	var nx: Array = step(from, velocity, gravity, dt)
	var to: Vector3 = nx[0]
	if _try_parry(from, to):
		return
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = []
	if not is_instance_valid(shooter):
		shooter = null
	if shooter is CollisionObject3D:
		ex.append((shooter as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | Player.LAYER | Dummy.LAYER, ex)
	var res := space.intersect_ray(q)
	if not res.is_empty():
		_hit(res)
		return
	velocity = nx[1]
	global_position = to
	_orient()


## Segment boyunca savuşturan biri varsa (pencere açık, yüzü mermiye dönük) mermi geri döner.
func _try_parry(from: Vector3, to: Vector3) -> bool:
	for p in get_tree().get_nodes_in_group("parrying"):
		if p == shooter or not (p is Node3D):
			continue
		var w: Node = p.get("weapons")
		if w == null:
			continue
		var eye: Vector3 = p.aim_origin()
		var c := Geometry3D.get_closest_point_to_segment(eye, from, to)
		if c.distance_to(eye) > PARRY_REACH:
			continue
		var fwd: Vector3 = Player.aim_dir(w.get("_yaw"), w.get("_pitch"))
		if fwd.dot((c - eye).normalized()) < cos(deg_to_rad(70.0)):
			continue
		reflect_to(w.reflect(velocity, fwd), p)
		global_position = c
		w.call("_bullet_parried", c)
		return true
	return false


func reflect_to(dir: Vector3, by: Node = null) -> void:
	parried = true
	velocity = dir.normalized() * velocity.length() * PARRY_BOOST
	if by:
		shooter = by as Node3D
		var w: Node = by.get("weapons")
		if w:
			owner_weapons = w
	_age = 0.0
	life = LIFE
	_orient()


func _hit(res: Dictionary) -> void:
	var col: Object = res["collider"]
	var pos: Vector3 = res["position"]
	var is_target := col.has_method("take_hit")
	FX.impact(get_parent(), pos, res["normal"], is_target)
	if is_target and Net.is_authority(shooter if shooter else self):
		var part: String = col.part_for_shape(res["shape"]) if col.has_method("part_for_shape") else "body"
		var dmg := float(def.get("damage", 10.0)) * (float(def.get("head_mult", 1.0)) if part == "head" else 1.0)
		if parried:
			dmg *= 1.5
		var d := DamageInfo.make(dmg, part, "bullet", shooter)
		d.point = pos
		d.dir = velocity.normalized()
		col.take_hit(d)
		if is_instance_valid(owner_weapons) and owner_weapons.has_method("_bullet_hit"):
			owner_weapons.call("_bullet_hit", part)
	queue_free()
