extends Node3D
## Hand-placed places: the village, the battlefield, the fen and the isle.

const Gen = preload("res://scripts/world/terrain_generator.gd")
const MeshFactory = preload("res://scripts/world/mesh_factory.gd")

var obstacles := PackedVector3Array()
var chest_position: Vector3 = Vector3.ZERO

var _gen: Gen
var _material: Material
var _lid: Node3D


func setup(generator: Gen, foliage_material: Material) -> void:
	_gen = generator
	_material = foliage_material
	_pavilion(Vector2(0, -13), 1.25)
	_pavilion(Vector2(17, 4), 0.75)
	_pavilion(Vector2(-16, -4), 0.75)
	_gate(Vector2(16, -14))
	_battlefield()
	_fen_totems()
	_isle()


func _spawn(factory: MeshFactory, at: Vector3, yaw: float = 0.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = factory.build()
	instance.material_override = _material
	instance.position = at
	instance.rotation.y = yaw
	add_child(instance)
	return instance


func _on_ground(spot: Vector2) -> Vector3:
	return Vector3(spot.x, _gen.height(spot.x, spot.y), spot.y)


func _pavilion(spot: Vector2, size: float) -> void:
	var factory := MeshFactory.new()
	var wood := Color(0.62, 0.16, 0.12)
	var tile := Color(0.12, 0.33, 0.36)
	var stone := Color(0.72, 0.70, 0.66)
	factory.box(Vector3(0, 0.15, 0) * size, Vector3(8.0, 0.3, 6.0) * size, stone)
	for x in [-3.2, 3.2]:
		for z in [-2.2, 2.2]:
			factory.frustum(Vector3(x, 0.3, z) * size, 0.24 * size, 0.2 * size, 3.4 * size, 6, wood)
			obstacles.append(Vector3(spot.x + x * size, spot.y + z * size, 0.35 * size))
	factory.box(Vector3(0, 3.8, 0) * size, Vector3(7.4, 0.3, 5.4) * size, wood)
	factory.frustum(Vector3(0, 3.95, 0) * size, 5.6 * size, 2.4 * size, 1.2 * size, 4, tile)
	factory.box(Vector3(0, 5.6, 0) * size, Vector3(3.0, 0.9, 2.4) * size, wood)
	factory.frustum(Vector3(0, 6.0, 0) * size, 3.6 * size, 0.0, 1.8 * size, 4, tile)
	factory.frustum(Vector3(0, 7.6, 0) * size, 0.18 * size, 0.0, 1.0 * size, 5, Color(0.9, 0.72, 0.25))
	_spawn(factory, _on_ground(spot))


func _gate(spot: Vector2) -> void:
	var factory := MeshFactory.new()
	var wood := Color(0.62, 0.16, 0.12)
	for x in [-3.4, 3.4]:
		factory.frustum(Vector3(x, 0, 0), 0.35, 0.28, 5.0, 7, wood)
	factory.box(Vector3(0, 4.6, 0), Vector3(8.6, 0.35, 0.5), wood)
	factory.box(Vector3(0, 5.4, 0), Vector3(9.6, 0.4, 0.8), Color(0.12, 0.33, 0.36))
	var yaw: float = -0.75
	_spawn(factory, _on_ground(spot), yaw)
	for x in [-3.4, 3.4]:
		var offset: Vector3 = Vector3(x, 0, 0).rotated(Vector3.UP, yaw)
		obstacles.append(Vector3(spot.x + offset.x, spot.y + offset.z, 0.45))


func _battlefield() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for i in range(34):
		var angle: float = rng.randf() * TAU
		var reach: float = sqrt(rng.randf()) * 32.0
		var spot: Vector2 = Gen.BATTLEFIELD + Vector2(cos(angle), sin(angle)) * reach
		var factory := MeshFactory.new()
		if i % 3 == 0:
			factory.frustum(Vector3.ZERO, 0.09, 0.07, 4.2, 5, Color(0.25, 0.2, 0.18))
			factory.box(Vector3(0.65, 3.4, 0), Vector3(1.3, 1.3, 0.05), Color(0.48, 0.09, 0.09), 0.5)
		else:
			factory.box(Vector3(0, 1.0, 0), Vector3(0.28, 2.2, 0.07), Color(0.42, 0.44, 0.48))
			factory.box(Vector3(0, 1.7, 0), Vector3(0.9, 0.14, 0.14), Color(0.45, 0.33, 0.16))
		var node: MeshInstance3D = _spawn(factory, _on_ground(spot), rng.randf() * TAU)
		node.rotation.z = rng.randf_range(-0.35, 0.35)


func _fen_totems() -> void:
	for i in range(8):
		var angle: float = TAU * float(i) / 8.0
		var spot: Vector2 = Gen.FEN + Vector2(cos(angle), sin(angle)) * 46.0
		var factory := MeshFactory.new()
		factory.frustum(Vector3(0, -1.0, 0), 0.7, 0.4, 5.5, 5, Color(0.22, 0.17, 0.28))
		factory.box(Vector3(0, 4.9, 0), Vector3(0.6, 0.6, 0.6), Color(0.75, 0.3, 0.95))
		_spawn(factory, _on_ground(spot))
		obstacles.append(Vector3(spot.x, spot.y, 0.8))


func _isle() -> void:
	var top: float = Gen.ISLE_HEIGHT
	var radius: float = Gen.ISLE_RADIUS
	var factory := MeshFactory.new()
	factory.frustum(Vector3(0, -8.0, 0), 2.0, radius, 7.4, 12, Color(0.40, 0.38, 0.42))
	factory.frustum(Vector3(0, -0.6, 0), radius, radius, 0.6, 12, Color(0.30, 0.58, 0.34))
	for i in range(6):
		var angle: float = TAU * float(i) / 6.0
		var at := Vector3(cos(angle), 0.0, sin(angle)) * (radius - 2.5)
		factory.frustum(at, 0.35, 0.25, 3.5, 6, Color(0.78, 0.76, 0.70))
		factory.box(at + Vector3(0, 3.7, 0), Vector3(0.8, 0.35, 0.8), Color(0.9, 0.72, 0.25))
	factory.box(Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 1.0), Color(0.45, 0.24, 0.12))
	_spawn(factory, Vector3(Gen.ISLE.x, top, Gen.ISLE.y))

	var lid_factory := MeshFactory.new()
	lid_factory.box(Vector3(0, 0.15, 0.5), Vector3(1.7, 0.3, 1.1), Color(0.9, 0.72, 0.25))
	_lid = _spawn(lid_factory, Vector3(Gen.ISLE.x, top + 0.9, Gen.ISLE.y - 0.5))
	chest_position = Vector3(Gen.ISLE.x, top, Gen.ISLE.y)


func set_chest_open(open: bool) -> void:
	_lid.rotation.x = -1.7 if open else 0.0
