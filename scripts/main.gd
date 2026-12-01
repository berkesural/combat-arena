extends Node
## Oyunun kökü: dünya + oyuncu + hedef manken.
## "-- --smoke": duman testi, "-- --shots": ekran görüntüleri.

var world: Node3D
var player: Player
var dummy: Dummy


func _ready() -> void:
	InputSetup.ensure()
	_build()
	if OS.get_cmdline_user_args().has("--smoke"):
		load("res://scripts/smoke_test.gd").run(self)
	elif OS.get_cmdline_user_args().has("--shots"):
		load("res://scripts/smoke_test.gd").screenshots(self)


func _build() -> void:
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	var spawn := _temp_arena()
	dummy = Dummy.new()
	dummy.position = spawn + Vector3(0, 0, -8)
	world.add_child(dummy)
	player = Player.new()
	player.position = spawn
	world.add_child(player)


## Geçici zemin ve duvarlar (Görev 6'da Kolezyum'la değişir). Doğma noktasını döner.
func _temp_arena() -> Vector3:
	for b: Array in [[Vector3(0, -0.5, 0), Vector3(60, 1, 60)], [Vector3(0, 3, -30), Vector3(60, 6, 1)],
			[Vector3(0, 3, 30), Vector3(60, 6, 1)], [Vector3(-30, 3, 0), Vector3(1, 6, 60)], [Vector3(30, 3, 0), Vector3(1, 6, 60)]]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = b[1]
		cs.shape = sh
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = b[1]
		mi.mesh = bm
		body.add_child(mi)
		body.position = b[0]
		world.add_child(body)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(30), 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	return Vector3(0, 0.1, 0)


## Oyuncunun içinde olması gereken alan (smoke testi).
func arena_bounds() -> AABB:
	return AABB(Vector3(-30, -5, -30), Vector3(60, 40, 60))
