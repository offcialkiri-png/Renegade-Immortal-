extends Node
## Renders a few views to build/ so you can see the world without a phone.


func _ready() -> void:
	GameState.save_path = "user://screenshot_save.json"
	DirAccess.make_dir_recursive_absolute("res://build")
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _shot(main, "village", Vector2(0, 9), -0.3)
	await _shot(main, "lake", Vector2(26, 26), -2.4)
	await _shot(main, "battlefield", Vector2(108, -108), -0.7)
	await _shot(main, "fen", Vector2(-116, 26), 1.6)
	get_tree().quit()


func _shot(main: Node3D, title: String, spot: Vector2, yaw: float) -> void:
	main.player.teleport(spot.x, spot.y)
	main.chunks.load_now(main.player.position, 3)
	main.camera_rig.yaw = yaw
	main.camera_rig.snap()
	for i in range(30):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/%s.png" % title)
