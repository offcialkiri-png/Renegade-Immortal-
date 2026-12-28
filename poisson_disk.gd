extends RefCounted
## Bridson's Poisson disk sampling over a square of side "area".


static func sample(area: float, radius: float, rng: RandomNumberGenerator, tries: int = 16) -> PackedVector2Array:
	var cell: float = radius / sqrt(2.0)
	var columns: int = ceili(area / cell)
	var grid := PackedInt32Array()
	grid.resize(columns * columns)
	grid.fill(-1)

	var points := PackedVector2Array()
	var active: Array[int] = []

	var first := Vector2(rng.randf() * area, rng.randf() * area)
	points.append(first)
	active.append(0)
	grid[mini(int(first.y / cell), columns - 1) * columns + mini(int(first.x / cell), columns - 1)] = 0

	while not active.is_empty():
		var slot: int = rng.randi_range(0, active.size() - 1)
		var origin: Vector2 = points[active[slot]]
		var found: bool = false
		for attempt in range(tries):
			var angle: float = rng.randf() * TAU
			var candidate: Vector2 = origin + Vector2(cos(angle), sin(angle)) * rng.randf_range(radius, radius * 2.0)
			if candidate.x < 0.0 or candidate.y < 0.0 or candidate.x >= area or candidate.y >= area:
				continue
			var cx: int = mini(int(candidate.x / cell), columns - 1)
			var cy: int = mini(int(candidate.y / cell), columns - 1)
			var clear: bool = true
			for y in range(maxi(cy - 2, 0), mini(cy + 3, columns)):
				for x in range(maxi(cx - 2, 0), mini(cx + 3, columns)):
					var other: int = grid[y * columns + x]
					if other >= 0 and points[other].distance_to(candidate) < radius:
						clear = false
			if clear:
				grid[cy * columns + cx] = points.size()
				active.append(points.size())
				points.append(candidate)
				found = true
				break
		if not found:
			active.remove_at(slot)
	return points
