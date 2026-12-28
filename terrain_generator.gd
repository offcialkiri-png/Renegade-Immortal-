extends RefCounted
## Deterministic description of the world: heights, roads and regions.
## Read-only after _init(), so worker threads can share one instance.

const RoadSpline = preload("res://scripts/world/road_spline.gd")

const WATER_LEVEL: float = 0.0
const WORLD_RADIUS: float = 320.0

const VILLAGE := Vector2(0.0, 0.0)
const BATTLEFIELD := Vector2(120.0, -130.0)
const FEN := Vector2(-150.0, 20.0)
const LAKE := Vector2(48.0, 46.0)
const ISLE := Vector2(60.0, -55.0)

const VILLAGE_HEIGHT: float = 5.0
const BATTLEFIELD_HEIGHT: float = 4.0
const ISLE_HEIGHT: float = 46.0
const ISLE_RADIUS: float = 14.0

var road: RoadSpline = RoadSpline.new()
var _hills := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _biome := FastNoiseLite.new()


func _init(world_seed: int = 1337) -> void:
	_hills.noise_type = FastNoiseLite.TYPE_PERLIN
	_hills.seed = world_seed
	_hills.frequency = 0.009
	_hills.fractal_octaves = 4
	_detail.noise_type = FastNoiseLite.TYPE_PERLIN
	_detail.seed = world_seed + 1
	_detail.frequency = 0.07
	_detail.fractal_octaves = 2
	_biome.noise_type = FastNoiseLite.TYPE_PERLIN
	_biome.seed = world_seed + 2
	_biome.frequency = 0.018
	# Road to the battlefield, road to the fen.
	road.add_road(PackedVector2Array([
		Vector2(0, 6), Vector2(16, -14), Vector2(44, -38), Vector2(66, -76), Vector2(96, -104), Vector2(120, -130)]))
	road.add_road(PackedVector2Array([
		Vector2(0, 6), Vector2(-28, 16), Vector2(-62, 2), Vector2(-98, 24), Vector2(-132, 20)]))


func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h: float = _hills.get_noise_2d(x, z) * 18.0 + _detail.get_noise_2d(x, z) * 1.5 + 5.0
	var from_center: float = p.length()
	if from_center > 190.0:
		var ridge: float = absf(_hills.get_noise_2d(x * 1.7 + 911.0, z * 1.7)) * 70.0 + 22.0
		h += smoothstep(190.0, 320.0, from_center) * ridge
	var fen_distance: float = p.distance_to(FEN)
	if fen_distance < 80.0:
		var swamp: float = -0.2 + _detail.get_noise_2d(x * 2.0, z * 2.0) * 1.4
		h = lerpf(swamp, h, smoothstep(45.0, 80.0, fen_distance))
	var lake_distance: float = p.distance_to(LAKE)
	if lake_distance < 30.0:
		h = lerpf(-3.0, h, smoothstep(10.0, 30.0, lake_distance))
	var road_distance: float = road.distance(p)
	if road_distance < 12.0:
		var road_height: float = maxf(_hills.get_noise_2d(x, z) * 11.0 + 5.0, 1.2)
		h = lerpf(road_height, h, smoothstep(3.0, 12.0, road_distance))
	h = _flatten(h, p, VILLAGE, 24.0, VILLAGE_HEIGHT)
	h = _flatten(h, p, BATTLEFIELD, 34.0, BATTLEFIELD_HEIGHT)
	return h


func _flatten(h: float, p: Vector2, center: Vector2, radius: float, level: float) -> float:
	var d: float = p.distance_to(center)
	if d >= radius * 1.7:
		return h
	return lerpf(level, h, smoothstep(radius, radius * 1.7, d))


func biome_value(x: float, z: float) -> float:
	return _biome.get_noise_2d(x, z)


func region_at(x: float, z: float) -> String:
	var p := Vector2(x, z)
	if p.distance_to(FEN) < 55.0:
		return "fen"
	if p.distance_to(BATTLEFIELD) < 48.0:
		return "battlefield"
	if p.distance_to(VILLAGE) < 40.0:
		return "village"
	return "wilds"


func region_title(region: String) -> String:
	match region:
		"fen":
			return "Miasma Fen - Forbidden Land"
		"battlefield":
			return "Broken Banner Field"
		"village":
			return "Cloudrest Valley"
	return "The Verdant Wilds"


## True where trees and rocks must not be placed.
func is_clearing(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	return p.distance_to(VILLAGE) < 24.0 or p.distance_to(BATTLEFIELD) < 22.0
