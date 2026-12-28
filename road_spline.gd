extends RefCounted
## Catmull-Rom spline roads with a grid lookup for fast distance queries.

const CELL: float = 32.0
const REACH: float = 14.0
const SAMPLES_PER_SPAN: int = 12

var _starts := PackedVector2Array()
var _ends := PackedVector2Array()
var _grid: Dictionary = {}


func add_road(controls: PackedVector2Array) -> void:
	var count: int = controls.size()
	if count < 2:
		return
	for i in range(count - 1):
		var p0: Vector2 = controls[maxi(i - 1, 0)]
		var p1: Vector2 = controls[i]
		var p2: Vector2 = controls[i + 1]
		var p3: Vector2 = controls[mini(i + 2, count - 1)]
		var previous: Vector2 = p1
		for s in range(1, SAMPLES_PER_SPAN + 1):
			var t: float = float(s) / float(SAMPLES_PER_SPAN)
			var point: Vector2 = _catmull(p0, p1, p2, p3, t)
			_add_segment(previous, point)
			previous = point


## Distance to the nearest road, or INF when none is within REACH.
func distance(p: Vector2) -> float:
	var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	if not _grid.has(key):
		return INF
	var best: float = INF
	var list: Array = _grid[key]
	for index in list:
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(p, _starts[index], _ends[index])
		best = minf(best, p.distance_to(closest))
	return best if best <= REACH else INF


func _add_segment(a: Vector2, b: Vector2) -> void:
	var index: int = _starts.size()
	_starts.append(a)
	_ends.append(b)
	var low := Vector2i(floori((minf(a.x, b.x) - REACH) / CELL), floori((minf(a.y, b.y) - REACH) / CELL))
	var high := Vector2i(floori((maxf(a.x, b.x) + REACH) / CELL), floori((maxf(a.y, b.y) + REACH) / CELL))
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			var key := Vector2i(x, y)
			if not _grid.has(key):
				_grid[key] = []
			_grid[key].append(index)


func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)
