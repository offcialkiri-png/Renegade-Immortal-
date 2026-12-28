extends Node3D
## Streams chunks around a focus point, generating them on worker threads.

const Gen = preload("res://scripts/world/terrain_generator.gd")
const Chunk = preload("res://scripts/world/chunk.gd")
const MeshFactory = preload("res://scripts/world/mesh_factory.gd")

const VIEW_RADIUS: int = 3
const MAX_JOBS: int = 2

var gen: Gen
var loaded: Dictionary = {} # Vector2i -> Node3D
var static_obstacles := PackedVector3Array() # buildings: x, z, radius

var _obstacles: Dictionary = {} # Vector2i -> PackedVector3Array
var _jobs: Dictionary = {} # Vector2i -> task id
var _results: Dictionary = {} # Vector2i -> data
var _mutex := Mutex.new()
var _meshes: Dictionary = {}
var _materials: Dictionary = {}


func setup(generator: Gen) -> void:
	gen = generator
	_meshes = {
		"pine": MeshFactory.new().make_pine(),
		"bamboo": MeshFactory.new().make_bamboo(),
		"rock": MeshFactory.new().make_rock(),
		"dead": MeshFactory.new().make_dead_tree(),
		"grass": MeshFactory.new().make_grass(),
	}
	_materials = _make_materials()


func foliage_material() -> Material:
	return _materials["foliage"]


func _make_materials() -> Dictionary:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.seed = 21
	noise.frequency = 0.06
	var image: Image = noise.get_seamless_image(128, 128)
	image.generate_mipmaps()
	var texture: ImageTexture = ImageTexture.create_from_image(image)

	var terrain := ShaderMaterial.new()
	terrain.shader = load("res://shaders/terrain_splat.gdshader")
	terrain.set_shader_parameter("detail_noise", texture)

	var water := ShaderMaterial.new()
	water.shader = load("res://shaders/water.gdshader")
	water.set_shader_parameter("ripple_noise", texture)

	var miasma := ShaderMaterial.new()
	miasma.shader = water.shader
	miasma.set_shader_parameter("ripple_noise", texture)
	miasma.set_shader_parameter("shallow_color", Color(0.34, 0.42, 0.22))
	miasma.set_shader_parameter("deep_color", Color(0.20, 0.08, 0.26))

	var foliage := ShaderMaterial.new()
	foliage.shader = load("res://shaders/wind_foliage.gdshader")
	return {"terrain": terrain, "water": water, "miasma": miasma, "foliage": foliage}


static func coord_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / Chunk.SIZE), floori(point.z / Chunk.SIZE))


## Blocking load, used at start and after teleports so there is ground to see.
func load_now(focus: Vector3, radius: int) -> void:
	var center: Vector2i = coord_of(focus)
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var coord: Vector2i = center + Vector2i(dx, dz)
			if not loaded.has(coord) and not _jobs.has(coord):
				_add_chunk(Chunk.build_data(gen, coord))


func update_around(focus: Vector3) -> void:
	var center: Vector2i = coord_of(focus)

	# Take at most one finished chunk per frame to avoid hitches.
	for coord in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[coord]):
			WorkerThreadPool.wait_for_task_completion(_jobs[coord])
			_jobs.erase(coord)
			_mutex.lock()
			var data: Dictionary = _results[coord]
			_results.erase(coord)
			_mutex.unlock()
			if not loaded.has(coord) and _ring(coord, center) <= VIEW_RADIUS + 1:
				_add_chunk(data)
			break

	for coord in loaded.keys():
		if _ring(coord, center) > VIEW_RADIUS + 1:
			loaded[coord].queue_free()
			loaded.erase(coord)
			_obstacles.erase(coord)

	while _jobs.size() < MAX_JOBS:
		var next: Variant = _nearest_missing(center)
		if next == null:
			break
		var coord: Vector2i = next
		_jobs[coord] = WorkerThreadPool.add_task(_generate.bind(coord))


func _ring(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _nearest_missing(center: Vector2i) -> Variant:
	var best: Variant = null
	var best_distance: int = 1 << 30
	for dz in range(-VIEW_RADIUS, VIEW_RADIUS + 1):
		for dx in range(-VIEW_RADIUS, VIEW_RADIUS + 1):
			var coord: Vector2i = center + Vector2i(dx, dz)
			var distance: int = dx * dx + dz * dz
			if distance < best_distance and not loaded.has(coord) and not _jobs.has(coord):
				best = coord
				best_distance = distance
	return best


func _generate(coord: Vector2i) -> void:
	var data: Dictionary = Chunk.build_data(gen, coord)
	_mutex.lock()
	_results[coord] = data
	_mutex.unlock()


func _add_chunk(data: Dictionary) -> void:
	var coord: Vector2i = data["coord"]
	var center: Vector3 = Chunk.center_of(coord)
	var node: Node3D = Chunk.instantiate(data, _meshes, _materials, gen.region_at(center.x, center.z))
	add_child(node)
	loaded[coord] = node
	_obstacles[coord] = data["obstacles"]


## Pushes a walking body out of trees, rocks and buildings.
func resolve_obstacles(point: Vector3, radius: float) -> Vector3:
	var result: Vector3 = point
	var center: Vector2i = coord_of(point)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var key: Vector2i = center + Vector2i(dx, dz)
			if _obstacles.has(key):
				result = _push_out(result, radius, _obstacles[key])
	return _push_out(result, radius, static_obstacles)


func _push_out(point: Vector3, radius: float, list: PackedVector3Array) -> Vector3:
	var flat := Vector2(point.x, point.z)
	for obstacle in list:
		var other := Vector2(obstacle.x, obstacle.y)
		var reach: float = obstacle.z + radius
		var gap: float = flat.distance_to(other)
		if gap < reach and gap > 0.001:
			flat = other + (flat - other) / gap * reach
	return Vector3(flat.x, point.y, flat.y)


func _exit_tree() -> void:
	for coord in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[coord])
	_jobs.clear()
