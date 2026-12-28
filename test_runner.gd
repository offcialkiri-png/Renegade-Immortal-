extends Node
## Headless tests:
##   godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn

const Gen = preload("res://scripts/world/terrain_generator.gd")
const Chunk = preload("res://scripts/world/chunk.gd")
const Poisson = preload("res://scripts/world/poisson_disk.gd")
const MeshFactory = preload("res://scripts/world/mesh_factory.gd")
const Enemy = preload("res://scripts/actors/enemy.gd")

var _failures: int = 0
var _checks: int = 0


func _ready() -> void:
	GameState.save_path = "user://test_save.json"
	_remove_save()
	GameState.reset()
	_test_world()
	_test_poisson()
	_test_mesh_winding()
	_test_progression()
	_test_save()
	await _test_gameplay()
	_remove_save()
	if _failures == 0:
		print("ALL TESTS PASSED (%d checks)" % _checks)
	else:
		print("%d of %d checks FAILED" % [_failures, _checks])
	get_tree().quit(0 if _failures == 0 else 1)


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + what)


func _remove_save() -> void:
	if FileAccess.file_exists(GameState.save_path):
		DirAccess.remove_absolute(GameState.save_path)


func _test_world() -> void:
	var gen := Gen.new()
	var again := Gen.new()
	_check(is_equal_approx(gen.height(37.5, -12.0), again.height(37.5, -12.0)), "terrain is deterministic")
	_check(is_equal_approx(gen.height(0.0, 0.0), Gen.VILLAGE_HEIGHT), "village is flat")
	_check(gen.height(Gen.LAKE.x, Gen.LAKE.y) < 0.0, "lake holds water")
	_check(gen.road.distance(Vector2(16, -14)) < 0.1, "road passes through its control point")
	_check(gen.region_at(-150, 20) == "fen", "fen region")

	var data: Dictionary = Chunk.build_data(gen, Vector2i(0, 0))
	var vertices: PackedVector3Array = data["vertices"]
	var indices: PackedInt32Array = data["indices"]
	_check(vertices.size() == 17 * 17, "chunk vertex count")
	_check(indices.size() == 16 * 16 * 6, "chunk index count")
	var a: Vector3 = vertices[indices[0]]
	var b: Vector3 = vertices[indices[1]]
	var c: Vector3 = vertices[indices[2]]
	_check((c - a).cross(b - a).y > 0.0, "terrain faces upward")

	var east: Dictionary = Chunk.build_data(gen, Vector2i(1, 0))
	var east_vertices: PackedVector3Array = east["vertices"]
	_check(is_equal_approx(vertices[16].y, east_vertices[0].y), "neighbouring chunks share an edge")


func _test_poisson() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var points: PackedVector2Array = Poisson.sample(32.0, 4.0, rng)
	_check(points.size() > 20, "poisson fills the area")
	var closest: float = INF
	for i in range(points.size()):
		for j in range(i + 1, points.size()):
			closest = minf(closest, points[i].distance_to(points[j]))
	_check(closest >= 3.999, "poisson keeps its minimum spacing")


func _test_mesh_winding() -> void:
	var factory := MeshFactory.new()
	factory.box(Vector3.ZERO, Vector3.ONE, Color.WHITE)
	var arrays: Array = factory.build().surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var outward: bool = vertices.size() == 36
	for i in range(0, vertices.size(), 3):
		var a: Vector3 = vertices[i]
		var b: Vector3 = vertices[i + 1]
		var c: Vector3 = vertices[i + 2]
		outward = outward and (c - a).cross(b - a).dot(a + b + c) > 0.0
	_check(outward, "box faces point outward")


func _test_progression() -> void:
	GameState.reset()
	_check(not GameState.breakthrough(), "cannot break through with nothing")
	GameState.talk("elder")
	_check(GameState.quest_index == 1, "elder starts the quest line")
	for i in range(5):
		GameState.collect("stone")
	_check(GameState.quest_index == 2, "gathering completes")
	_check(GameState.can_breakthrough(), "first breakthrough is affordable")
	_check(GameState.breakthrough() and GameState.realm_index == 1, "breakthrough advances the realm")
	for i in range(4):
		GameState.notify_event("kill", "wolf")
	_check(GameState.quest_index == 3, "wolf hunt completes")

	GameState.insight = 100000
	GameState.stones = 1000
	GameState.flags["general"] = true
	while GameState.realm_index < GameState.FOUNDATION_REALM:
		GameState.breakthrough()
	_check(GameState.quest_index == 5, "a boss slain early still counts")
	GameState.open_chest("isle_chest")
	_check(GameState.quest_index == GameState.QUESTS.size(), "main quest line can be finished")

	GameState.talk("healer")
	for i in range(3):
		GameState.collect("herb")
	GameState.talk("healer")
	_check(GameState.herb_quest == 2 and GameState.herbs == 0, "side quest completes")


func _test_save() -> void:
	GameState.reset()
	GameState.stones = 17
	GameState.quest_index = 2
	GameState.saved_position = Vector3(3, 5, -4)
	GameState.has_saved_position = true
	_check(GameState.save_game(), "save writes")
	GameState.reset()
	_check(GameState.load_game(), "save loads")
	_check(GameState.stones == 17 and GameState.quest_index == 2, "values survive a round trip")
	_check(GameState.saved_position.is_equal_approx(Vector3(3, 5, -4)), "position survives a round trip")
	_remove_save()


func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().process_frame


func _test_gameplay() -> void:
	GameState.reset()
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(20)
	var player: Node3D = main.player
	var controls: Control = main.controls
	_check(main.chunks.loaded.size() >= 25, "chunks load around the player")
	_check(absf(player.position.y - main.gen.height(player.position.x, player.position.z)) < 0.2, "player stands on the ground")

	var before: Vector3 = player.position
	controls.move_vector = Vector2(0, -1)
	await _frames(60)
	controls.move_vector = Vector2.ZERO
	_check(Vector2(player.position.x - before.x, player.position.z - before.z).length() > 3.0, "joystick walks the player")

	main.do_action("fly")
	controls._held[9] = "jump"
	await _frames(90)
	controls._held.erase(9)
	_check(player.flying and player.position.y > main.gen.height(player.position.x, player.position.z) + 8.0, "flying sword climbs")
	main.do_action("fly")
	await _frames(240)
	_check(not player.flying and player.on_ground, "landing returns to the ground")

	var wolf: Node3D = null
	for node in get_tree().get_nodes_in_group("enemies"):
		if node.kind == "wolf":
			wolf = node
			break
	player.teleport(wolf.position.x, wolf.position.z + 1.8)
	await _frames(2)
	var health: float = wolf.hp
	main.do_action("attack")
	_check(wolf.hp < health, "sword strike damages a wolf")

	var mine: float = GameState.hp
	player.take_hit(10.0)
	_check(GameState.hp < mine, "the player can be hurt")
	player.take_hit(100000.0)
	_check(player.dead, "the player can fall")
	await _frames(200)
	_check(not player.dead and GameState.hp == GameState.max_hp(), "the player revives")

	# Stream far away and confirm old chunks are released.
	player.teleport(-200.0, 200.0)
	# Frames are not tied to real time here, so give the worker threads some.
	for i in range(240):
		OS.delay_msec(4)
		await get_tree().process_frame
	_check(main.chunks.loaded.size() <= 81, "distant chunks are unloaded")
	_check(main.chunks.loaded.has(main.chunks.coord_of(player.position)), "ground exists after travelling")
	main.queue_free()
	await _frames(2)
