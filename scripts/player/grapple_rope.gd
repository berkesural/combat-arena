class_name GrappleRope
extends MeshInstance3D
## Kanca ipinin görüntüsü: elden çapaya, kameraya dönük ince şerit. Atılınca kısa sürede uzar,
## gevşekken sarkar, gerildikçe düzleşir. Ucunda küçük metal kanca.

const SEGMENTS := 18
const WIDTH := 0.022

var _im := ImmediateMesh.new()
var _head: MeshInstance3D
const HOOK_MODEL := "res://assets/models/hook/scene.gltf"
var _t := 1.0


func _ready() -> void:
	top_level = true
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.32, 0.22, 0.14)
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = m
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.55, 0.5, 0.45)
	hm.metallic = 0.9
	hm.roughness = 0.3
	_head = MeshInstance3D.new()
	if ResourceLoader.exists(HOOK_MODEL):
		# "Grappling Hook" (Leafdroid, CC BY 4.0): uçlar modelin +Y'sinde; +Z'ye (ipin tersine) çevrilir,
		# 0.35 m boya ölçeklenir, uç çapa noktasına gelir
		var model := (load(HOOK_MODEL) as PackedScene).instantiate() as Node3D
		model.rotation.x = PI * 0.5
		model.scale = Vector3.ONE * 0.085
		model.position.z = -0.16
		_head.add_child(model)
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = hm
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		var b := PrismMesh.new()
		b.size = Vector3(0.12, 0.18, 0.06)
		_head.mesh = b
		_head.material_override = hm
	_head.top_level = true
	_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_head)
	visible = false


## Yeni atış: ip ucu elden çapaya doğru uçar.
func shoot() -> void:
	_t = 0.0


func draw(start: Vector3, end: Vector3, slack: float, cam_pos: Vector3, dt: float) -> void:
	visible = true
	_head.visible = true
	_t = minf(1.0, _t + dt / 0.09)
	var tip := start.lerp(end, _t)
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var sag := clampf(slack, 0.0, 3.0) * 0.5 + (1.0 - _t) * 0.4
	for i in SEGMENTS + 1:
		var f := float(i) / SEGMENTS
		var p := start.lerp(tip, f) + Vector3.DOWN * sag * 4.0 * f * (1.0 - f)
		var along := (tip - start).normalized()
		var side := along.cross(cam_pos - p).normalized() * WIDTH
		_im.surface_add_vertex(p - side)
		_im.surface_add_vertex(p + side)
	_im.surface_end()
	_head.global_position = tip
	if tip.distance_to(start) > 0.01:
		_head.look_at(start, Vector3.UP if absf((start - tip).normalized().y) < 0.99 else Vector3.RIGHT)


func hide_rope() -> void:
	visible = false
	_head.visible = false
