class_name Viewmodel
extends Node3D
## Birinci şahıs görünüm: FP kollar (DJMaesen) + revolver (Peter Boehm). Modeller yüklenemezse greybox.
## Kollar iskeletli: ateş/yumruk tween'leri "pistol"/"fist" pivotlarını oynatır, kol kökü kemikleri onları izler.
## Fareye göre gecikmeli salınım, yürürken sallanma, ateşte geri tepme, yumrukta ileri atılma.

var pistol: Node3D
var fist: Node3D
var muzzle: Node3D
var _flash: OmniLight3D
var _flash_quad: MeshInstance3D
var _sway := Vector2.ZERO
var _bob_t := 0.0
var _pistol_home := Vector3(0.24, -0.22, -0.48)
var _fist_home := Vector3(-0.27, -0.27, -0.55)
var _skel: Skeleton3D
var _gun_arm := -1             # tabancayı tutan kolun kök kemiği
var _punch_arm := -1           # yumruk atan kolun kök kemiği
var _gun_rest := Vector3.ZERO
var _punch_rest := Vector3.ZERO
var _gun_ref := Vector3.ZERO   # pivotun başlangıç yeri (kol bu farkı izler)
var _punch_ref := Vector3.ZERO

const ARMS := "res://assets/models/fp_arms/scene.gltf"
const REVOLVER := "res://assets/models/revolver/scene.gltf"


func _ready() -> void:
	var metal := _mat(Color(0.16, 0.16, 0.18), 0.4, 0.7)
	var wood := _mat(Color(0.32, 0.2, 0.12), 0.8, 0.0)
	var brass := _mat(Color(0.75, 0.55, 0.22), 0.35, 0.9)
	var skin := _mat(Color(0.45, 0.32, 0.25), 0.8, 0.0)
	pistol = Node3D.new()
	pistol.position = _pistol_home
	add_child(pistol)
	_box(pistol, Vector3(0.05, 0.06, 0.26), Vector3(0, 0, -0.05), metal)        # kızak
	_box(pistol, Vector3(0.045, 0.13, 0.06), Vector3(0, -0.08, 0.05), wood, -0.25)  # kabza
	_box(pistol, Vector3(0.02, 0.02, 0.06), Vector3(0, 0.04, -0.15), metal)     # arpacık
	muzzle = Node3D.new()
	muzzle.position = Vector3(0, 0.01, -0.19)
	pistol.add_child(muzzle)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.7, 0.35)
	_flash.omni_range = 4.0
	_flash.light_energy = 0.0
	muzzle.add_child(_flash)
	# namlu alevi: iki çapraz parlak dörtgen, bir an görünür
	_flash_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	_flash_quad.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.albedo_color = Color(1.0, 0.75, 0.35)
	_flash_quad.material_override = fm
	_flash_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_quad.visible = false
	muzzle.add_child(_flash_quad)
	fist = Node3D.new()
	fist.position = _fist_home
	add_child(fist)
	_box(fist, Vector3(0.1, 0.09, 0.12), Vector3.ZERO, skin)
	_box(fist, Vector3(0.11, 0.035, 0.03), Vector3(0, 0.02, -0.065), brass)     # muşta
	_box(fist, Vector3(0.07, 0.07, 0.1), Vector3(0, -0.01, 0.1), skin)           # bilek
	_use_models()


## Gerçek modeller: kollar kameranın önünde, revolver tabanca pivotunda (sağ el kabzayı tutar).
func _use_models() -> void:
	var arms_scene := load(ARMS) as PackedScene
	var gun_scene := load(REVOLVER) as PackedScene
	if arms_scene == null or gun_scene == null:
		return
	var arms := arms_scene.instantiate() as Node3D
	arms.rotation.y = PI                       # model elleri +Z'ye uzatıyor; kamera -Z'ye bakar
	arms.position = Vector3(0, -0.25, -0.04)     # omuzlar kameranın arkasında kalsın, eller aşağıda
	add_child(arms)
	_no_shadow(arms)
	_skel = arms.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var l := _skel.find_bone("L_arm_01")
	var r := _skel.find_bone("R_arm_024")
	if l < 0 or r < 0:
		_skel = null
		arms.queue_free()
		return
	var lw := _wrist_pos(_skel.find_bone("L_palm_015"))
	var rw := _wrist_pos(_skel.find_bone("R_palm_039"))
	# ekranda solda kalan kol yumruk kolu, sağdaki tabanca kolu
	var left_is_l := lw.x < rw.x
	_punch_arm = l if left_is_l else r
	_gun_arm = r if left_is_l else l
	_gun_rest = _skel.get_bone_rest(_gun_arm).origin
	_punch_rest = _skel.get_bone_rest(_punch_arm).origin
	# tabanca pivotu sağ elin kabza noktasına, yumruk pivotu sol ele taşınır
	_pistol_home = (rw if left_is_l else lw) + Vector3(-0.01, 0.07, -0.09)
	_fist_home = lw if left_is_l else rw
	pistol.position = _pistol_home
	fist.position = _fist_home
	_gun_ref = _pistol_home
	_punch_ref = _fist_home
	for c in pistol.get_children() + fist.get_children():
		if c is MeshInstance3D:
			c.visible = false
	# revolver: namlu modelde -X yönünde; -Z'ye çevir, gerçek boyuna (0.3 m) ölçekle, kabzayı ele oturt
	var holder := Node3D.new()
	pistol.add_child(holder)
	var gun := gun_scene.instantiate() as Node3D
	gun.rotation.y = -PI / 2.0
	holder.add_child(gun)
	_no_shadow(gun)
	var box := _bounds(gun, holder)
	var k := 0.3 / maxf(box.size.z, 0.001)
	holder.scale = Vector3.ONE * k
	var lo := box.position * k
	var hi := box.end * k
	holder.position = -Vector3((lo.x + hi.x) / 2.0, lo.y + 0.11, hi.z - 0.07)
	print("VIEWMODEL gun %s k %.3f palm %s" % [box.size, k, _pistol_home])
	muzzle.position = holder.position + Vector3((lo.x + hi.x) / 2.0, hi.y - 0.035, lo.z)


## Kemiğin (avuç) dinlenme konumu, bu düğümün yerel uzayında.
func _wrist_pos(bone: int) -> Vector3:
	var xf := _skel.transform * _skel.get_bone_global_rest(bone)
	var n: Node = _skel.get_parent()
	while n != self and n is Node3D:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf.origin


## Bir alt ağacın mesh sınırları, "space" düğümünün yerel uzayında.
func _bounds(root: Node3D, space: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != space and n is Node3D:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var b: AABB = xf * (mi as MeshInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func _no_shadow(n: Node) -> void:
	for mi in n.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Kol kökünü pivotun başlangıçtan farkı kadar kaydırır (kemiğin ebeveyn uzayına çevrilerek).
func _follow(bone: int, rest: Vector3, delta_local: Vector3) -> void:
	var parent := _skel.get_bone_parent(bone)
	var pb := _skel.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
	var to_bone := (_skel.global_basis * pb).inverse() * global_basis
	_skel.set_bone_pose_position(bone, rest + to_bone * delta_local)


func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_x := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.rotation.x = rot_x
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func look_delta(d: Vector2) -> void:
	_sway += d * 0.0006


func update(dt: float, speed: float, on_floor: bool) -> void:
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, dt * 10.0))
	if on_floor and speed > 1.0:
		_bob_t += dt * speed * 0.9
	var bob := Vector3(sin(_bob_t) * 0.012, absf(cos(_bob_t)) * 0.014, 0) if on_floor else Vector3.ZERO
	position = Vector3(-_sway.x, _sway.y, 0).limit_length(0.06) + bob
	if _skel:
		_follow(_gun_arm, _gun_rest, pistol.position - _gun_ref)
		_follow(_punch_arm, _punch_rest, fist.position - _punch_ref)


func recoil() -> void:
	_flash.light_energy = 3.0
	_flash_quad.visible = true
	_flash_quad.rotation.z = randf() * TAU
	_flash_quad.scale = Vector3.ONE * randf_range(0.8, 1.3)
	get_tree().create_timer(0.035, true, false, true).timeout.connect(func() -> void: _flash_quad.visible = false)
	var tw := create_tween()
	tw.tween_property(pistol, "position", _pistol_home + Vector3(0, 0.03, 0.07), 0.04)
	tw.parallel().tween_property(pistol, "rotation:x", 0.35, 0.04)
	tw.parallel().tween_property(_flash, "light_energy", 0.0, 0.06)
	tw.tween_property(pistol, "position", _pistol_home, 0.14).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(pistol, "rotation:x", 0.0, 0.14)


func reload_anim(t: float) -> void:
	var tw := create_tween()
	tw.tween_property(pistol, "rotation:z", 0.6, t * 0.3)
	tw.parallel().tween_property(pistol, "position:y", _pistol_home.y - 0.12, t * 0.3)
	tw.tween_interval(t * 0.4)
	tw.tween_property(pistol, "rotation:z", 0.0, t * 0.3)
	tw.parallel().tween_property(pistol, "position:y", _pistol_home.y, t * 0.3)


func punch_anim() -> void:
	var tw := create_tween()
	tw.tween_property(fist, "position", _fist_home + Vector3(0.2, 0.13, -0.32), 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(fist, "position", _fist_home, 0.25).set_trans(Tween.TRANS_QUAD)
