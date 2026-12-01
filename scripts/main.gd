extends Node
## Oyunun kökü. KT1: arena + oyuncu + hedef manken (sonraki görevlerde eklenir).
## "-- --smoke": duman testi, "-- --shots": ekran görüntüleri.


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--smoke"):
		load("res://scripts/smoke_test.gd").run(self)
	elif OS.get_cmdline_user_args().has("--shots"):
		load("res://scripts/smoke_test.gd").screenshots(self)
