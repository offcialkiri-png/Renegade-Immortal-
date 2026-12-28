extends RefCounted
## One square of terrain. build_data() is pure and safe on a worker thread;
## instantiate() creates nodes and must run on the main thread.

const Gen = preload("res://scripts/world/terrain_generator.gd")
const Poisson = preload("res://scripts/world/poisson_disk.gd")

const SIZE: float = 32.0
const CELLS: int = 16
const TREE_SPACING: float = 4.6
const GRASS_PER_CHUNK: int = 170


static func build_data(gen: Gen, coord: Vector2i) -> Dictionary:
	var step: float = SIZE / float(CELLS)
	var origin := Vector2(coord.x * SIZE, coord.y * SIZE)
	var half: float = SIZE * 0.5

	# Heights with a one-vertex border, so normals match across chunk edges.
	var side: int = CELLS + 3
	var heights := PackedFloat32Array()
	heights.resize(side * side)
	for j in range(side):
		for i in range(side):
			heights[j * side + i] = gen.height(origin.x + (i - 1) * step, origin.y + (j - 1) * step)

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var row: int = CELLS + 1
	for j in range(row):
		for i in range(row):
			var k: int = (j + 1) * side + (i + 1)
			var h: float = heights[k]
			var normal: Vector3 = Vector3(heights[k - 1] - heights[k + 1], 2.0 * step, heights[k - side] - heights[k + side]).normalized()
			vertices.append(Vector3(i * step - half, h, j * step - half))
			normals.append(normal)
			colors.append(_splat(gen, origin.x + i * step, origin.y + j * step, h, normal.y))
	for j in range(CELLS):
		for i in range(CELLS):
			var a: int = j * row + i
			var b: int = a + 1
			var c: int = a + row
			var d: int = c + 1
			indices.append_array(PackedInt32Array([a, b, c, b, d, c]))

	var data: Dictionary = {
		"coord": coord, "vertices": vertices, "normals": normals,
		"colors": colors, "indices": indices,
	}
	_build_water(data, heights, side, step, half)
	_scatter(gen, data, coord, origin)
	return data


## Splat weights: r grass, g rock, b road, a sand or mud.
static func _splat(gen: Gen, x: float, z: float, h: float, up: float) -> Color:
	var rock: float = maxf(smoothstep(0.10, 0.30, 1.0 - up), smoothstep(30.0, 45.0, h))
	var road: float = 1.0 - smoothstep(1.8, 3.2, gen.road.distance(Vector2(x, z)))
	var sand: float = 1.0 - smoothstep(0.2, 1.3, h)
	if gen.region_at(x, z) == "battlefield":
		sand = maxf(sand, 0.65)
	rock *= 1.0 - road
	sand *= (1.0 - road) * (1.0 - rock)
	var grass: float = clampf(1.0 - rock - road - sand, 0.0, 1.0)
	return Color(grass, rock, road, sand)


static func _build_water(data: Dictionary, heights: PackedFloat32Array, side: int, step: float, half: float) -> void:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	for j in range(0, CELLS, 2):
		for i in range(0, CELLS, 2):
			var corner_heights: Array[float] = []
			var wet: bool = false
			for offset in [Vector2i(0, 0), Vector2i(2, 0), Vector2i(0, 2), Vector2i(2, 2)]:
				var h: float = heights[(j + offset.y + 1) * side + (i + offset.x + 1)]
				corner_heights.append(h)
				wet = wet or h < Gen.WATER_LEVEL + 0.1
			# Also catch narrow channels that dip only in the middle.
			wet = wet or heights[(j + 2) * side + (i + 2)] < Gen.WATER_LEVEL
			if not wet:
				continue
			var offsets: Array[Vector2i] = [Vector2i(0, 0), Vector2i(2, 0), Vector2i(0, 2), Vector2i(2, 2)]
			for k in [0, 1, 2, 1, 3, 2]:
				var o: Vector2i = offsets[k]
				vertices.append(Vector3((i + o.x) * step - half, Gen.WATER_LEVEL, (j + o.y) * step - half))
				normals.append(Vector3.UP)
				var depth: float = clampf(-corner_heights[k] / 2.5, 0.0, 1.0)
				colors.append(Color(depth, 0.0, 0.0, 1.0))
	data["water_vertices"] = vertices
	data["water_normals"] = normals
	data["water_colors"] = colors


static func _scatter(gen: Gen, data: Dictionary, coord: Vector2i, origin: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(coord.x, coord.y, 7))
	var half: float = SIZE * 0.5
	var props: Dictionary = {"pine": [], "bamboo": [], "rock": [], "dead": [], "grass": []}
	var obstacles := PackedVector3Array() # x, z, radius in world space

	for point in Poisson.sample(SIZE, TREE_SPACING, rng):
		var x: float = origin.x + point.x
		var z: float = origin.y + point.y
		var h: float = gen.height(x, z)
		if h < 0.4 or gen.is_clearing(x, z) or gen.road.distance(Vector2(x, z)) < 4.0:
			continue
		var slope: float = absf(gen.height(x + 1.0, z) - h) + absf(gen.height(x, z + 1.0) - h)
		var region: String = gen.region_at(x, z)
		var biome: float = gen.biome_value(x, z)
		var kind: String = ""
		var radius: float = 0.4
		if slope > 0.9 or h > 30.0:
			kind = "rock" if rng.randf() < 0.45 else ""
			radius = 0.9
		elif region == "fen":
			kind = "dead" if rng.randf() < 0.55 else ""
		elif region == "battlefield":
			kind = "dead" if rng.randf() < 0.15 else ""
		elif biome > 0.14:
			kind = "bamboo" if rng.randf() < 0.75 else ""
			radius = 0.6
		elif biome > -0.2:
			kind = "pine" if rng.randf() < 0.8 else ""
		elif rng.randf() < 0.1:
			kind = "rock"
			radius = 0.9
		if kind.is_empty():
			continue
		var scale: float = rng.randf_range(0.75, 1.3)
		var basis: Basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale)
		props[kind].append(Transform3D(basis, Vector3(point.x - half, h - 0.1, point.y - half)))
		obstacles.append(Vector3(x, z, radius * scale))

	for n in range(GRASS_PER_CHUNK):
		var px: float = rng.randf() * SIZE
		var pz: float = rng.randf() * SIZE
		var x: float = origin.x + px
		var z: float = origin.y + pz
		var h: float = gen.height(x, z)
		if h < 0.6 or h > 28.0 or gen.road.distance(Vector2(x, z)) < 2.6:
			continue
		var region: String = gen.region_at(x, z)
		if region == "fen" or region == "battlefield":
			continue
		var basis: Basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.4))
		props["grass"].append(Transform3D(basis, Vector3(px - half, h - 0.05, pz - half)))

	data["props"] = props
	data["obstacles"] = obstacles


static func center_of(coord: Vector2i) -> Vector3:
	return Vector3((coord.x + 0.5) * SIZE, 0.0, (coord.y + 0.5) * SIZE)


static func instantiate(data: Dictionary, meshes: Dictionary, materials: Dictionary, region: String) -> Node3D:
	var root := Node3D.new()
	root.position = center_of(data["coord"])

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data["vertices"]
	arrays[Mesh.ARRAY_NORMAL] = data["normals"]
	arrays[Mesh.ARRAY_COLOR] = data["colors"]
	arrays[Mesh.ARRAY_INDEX] = data["indices"]
	var ground_mesh := ArrayMesh.new()
	ground_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var ground := MeshInstance3D.new()
	ground.mesh = ground_mesh
	ground.material_override = materials["terrain"]
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ground)

	var water_vertices: PackedVector3Array = data["water_vertices"]
	if not water_vertices.is_empty():
		var water_arrays: Array = []
		water_arrays.resize(Mesh.ARRAY_MAX)
		water_arrays[Mesh.ARRAY_VERTEX] = water_vertices
		water_arrays[Mesh.ARRAY_NORMAL] = data["water_normals"]
		water_arrays[Mesh.ARRAY_COLOR] = data["water_colors"]
		var water_mesh := ArrayMesh.new()
		water_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, water_arrays)
		var water := MeshInstance3D.new()
		water.mesh = water_mesh
		water.material_override = materials["miasma"] if region == "fen" else materials["water"]
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(water)

	var props: Dictionary = data["props"]
	for kind in props:
		var transforms: Array = props[kind]
		if transforms.is_empty():
			continue
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = meshes[kind]
		multi.instance_count = transforms.size()
		for i in range(transforms.size()):
			multi.set_instance_transform(i, transforms[i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multi
		instance.material_override = materials["foliage"]
		if kind == "grass":
			instance.visibility_range_end = 55.0
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			instance.visibility_range_end = 130.0
		root.add_child(instance)
	return root
