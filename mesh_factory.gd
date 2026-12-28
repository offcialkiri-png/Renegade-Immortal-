extends RefCounted
## Builds the low-poly meshes in code, so the project ships without art files.
## Vertex colour is the surface colour; vertex alpha is how much wind moves it.

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()


## Adds a triangle facing away from "center". Godot treats clockwise as front.
func tri(a: Vector3, b: Vector3, c: Vector3, center: Vector3, color: Color,
		sway_a: float = 0.0, sway_b: float = 0.0, sway_c: float = 0.0) -> void:
	var normal: Vector3 = (c - a).cross(b - a)
	if normal.dot((a + b + c) / 3.0 - center) < 0.0:
		_push(a, -normal, color, sway_a)
		_push(c, -normal, color, sway_c)
		_push(b, -normal, color, sway_b)
	else:
		_push(a, normal, color, sway_a)
		_push(b, normal, color, sway_b)
		_push(c, normal, color, sway_c)


func _push(vertex: Vector3, normal: Vector3, color: Color, sway: float) -> void:
	_vertices.append(vertex)
	_normals.append(normal.normalized())
	_colors.append(Color(color.r, color.g, color.b, sway))


## A tapered tube; r1 = 0 makes a cone.
func frustum(base: Vector3, r0: float, r1: float, h: float, sides: int, color: Color,
		sway0: float = 0.0, sway1: float = 0.0) -> void:
	var center: Vector3 = base + Vector3(0.0, h * 0.5, 0.0)
	var top: Vector3 = base + Vector3(0.0, h, 0.0)
	for i in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		tri(base + d0 * r0, base + d1 * r0, top + d0 * r1, center, color, sway0, sway0, sway1)
		if r1 > 0.0:
			tri(base + d1 * r0, top + d1 * r1, top + d0 * r1, center, color, sway0, sway1, sway1)
			tri(top, top + d0 * r1, top + d1 * r1, center, color, sway1, sway1, sway1)
		tri(base, base + d0 * r0, base + d1 * r0, center, color, sway0, sway0, sway0)


func blob(center: Vector3, size: Vector3, jitter: float, color: Color, rng: RandomNumberGenerator) -> void:
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.LEFT, Vector3.DOWN, Vector3.FORWARD]
	var moved: Dictionary = {}
	for sx in [0, 3]:
		for sy in [1, 4]:
			for sz in [2, 5]:
				var a: Vector3 = axes[sx]
				var b: Vector3 = axes[sy]
				var c: Vector3 = axes[sz]
				var ab: Vector3 = (a + b).normalized()
				var bc: Vector3 = (b + c).normalized()
				var ca: Vector3 = (c + a).normalized()
				for face in [[a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]]:
					var points := PackedVector3Array()
					for dir in face:
						# Shared corners must move together or the rock cracks open.
						var key: Vector3i = Vector3i((dir * 100.0).round())
						if not moved.has(key):
							moved[key] = 1.0 + rng.randf_range(-jitter, jitter)
						points.append(center + dir * size * float(moved[key]))
					var shade: float = rng.randf_range(0.85, 1.1)
					tri(points[0], points[1], points[2], center, color * shade)


func box(center: Vector3, size: Vector3, color: Color, sway: float = 0.0) -> void:
	var h: Vector3 = size * 0.5
	var corners: Array[Vector3] = []
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				corners.append(center + Vector3(x * h.x, y * h.y, z * h.z))
	for face in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		tri(corners[face[0]], corners[face[1]], corners[face[2]], center, color, sway, sway, sway)
		tri(corners[face[0]], corners[face[2]], corners[face[3]], center, color, sway, sway, sway)


func build() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# --- vegetation and props ----------------------------------------------------

func make_pine() -> ArrayMesh:
	frustum(Vector3.ZERO, 0.28, 0.18, 2.0, 5, Color(0.36, 0.24, 0.17))
	frustum(Vector3(0, 1.4, 0), 1.9, 0.0, 2.2, 7, Color(0.10, 0.34, 0.27), 0.1, 0.4)
	frustum(Vector3(0, 2.7, 0), 1.45, 0.0, 2.0, 7, Color(0.13, 0.41, 0.31), 0.25, 0.65)
	frustum(Vector3(0, 3.9, 0), 0.95, 0.0, 1.8, 7, Color(0.18, 0.49, 0.36), 0.45, 1.0)
	return build()


func make_bamboo() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for stalk in range(4):
		var base := Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
		var h: float = rng.randf_range(4.2, 6.4)
		frustum(base, 0.09, 0.05, h, 4, Color(0.42, 0.62, 0.28), 0.0, 0.8)
		for leaf in range(5):
			var y: float = h * rng.randf_range(0.55, 1.0)
			var angle: float = rng.randf() * TAU
			var out := Vector3(cos(angle), 0.0, sin(angle))
			var side := Vector3(-out.z, 0.0, out.x) * 0.18
			var root: Vector3 = base + Vector3(0.0, y, 0.0)
			var tip: Vector3 = root + out * 1.1 + Vector3(0.0, -0.35, 0.0)
			var color := Color(0.33, 0.66, 0.30)
			var mid: Vector3 = root.lerp(tip, 0.5)
			tri(root, mid + side, tip, mid + Vector3.DOWN, color, 0.7, 0.9, 1.0)
			tri(root, tip, mid - side, mid + Vector3.DOWN, color, 0.7, 1.0, 0.9)
			# Undersides, seen when looking up from the ground.
			tri(root, mid + side, tip, mid + Vector3.UP, color, 0.7, 0.9, 1.0)
			tri(root, tip, mid - side, mid + Vector3.UP, color, 0.7, 1.0, 0.9)
	return build()


func make_rock() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	blob(Vector3(0, 0.45, 0), Vector3(1.1, 0.8, 0.95), 0.28, Color(0.46, 0.47, 0.50), rng)
	return build()


func make_dead_tree() -> ArrayMesh:
	var bark := Color(0.23, 0.18, 0.20)
	frustum(Vector3.ZERO, 0.3, 0.12, 3.2, 5, bark)
	frustum(Vector3(0.0, 1.8, 0.0), 0.1, 0.02, 1.7, 4, bark, 0.0, 0.2)
	box(Vector3(0.55, 2.4, 0.0), Vector3(1.1, 0.1, 0.1), bark, 0.1)
	box(Vector3(-0.45, 2.9, 0.1), Vector3(0.9, 0.08, 0.08), bark, 0.15)
	box(Vector3(1.05, 2.75, 0.0), Vector3(0.08, 0.75, 0.08), bark, 0.2)
	return build()


func make_grass() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for blade in range(5):
		var base := Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.3, 0.3))
		var angle: float = rng.randf() * TAU
		var side := Vector3(cos(angle), 0.0, sin(angle)) * 0.06
		var tip: Vector3 = base + Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(0.4, 0.75), rng.randf_range(-0.15, 0.15))
		var face := Vector3(-side.z, 0.0, side.x)
		var color := Color(0.38, 0.62, 0.27)
		# Both faces, because back faces are culled.
		tri(base - side, base + side, tip, base - face, color, 0.0, 0.0, 0.6)
		tri(base - side, base + side, tip, base + face, color, 0.0, 0.0, 0.6)
	return build()
