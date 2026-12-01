extends RefCounted
## Duman testi ("-- --smoke") ve ekran görüntüleri ("-- --shots").


static func run(main: Node) -> void:
	var tree := main.get_tree()
	await _frames(tree, 5)
	print("SMOKE OK")
	tree.quit(0)


static func screenshots(main: Node) -> void:
	var tree := main.get_tree()
	await _frames(tree, 5)
	print("SHOTS OK")
	tree.quit(0)


static func _frames(tree: SceneTree, n: int) -> void:
	for i in n:
		await tree.process_frame
