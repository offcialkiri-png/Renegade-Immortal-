extends Node3D
## Third-person orbit camera that stays above the terrain.

const Gen = preload("res://scripts/world/terrain_generator.gd")

var gen: Gen
var target: Node3D
var yaw: float = -0.6
var pitch: float = 0.28
var distance: float = 7.5
var camera := Camera3D.new()

var _focus: Vector3 = Vector3.ZERO


func _ready() -> void:
	camera.fov = 68.0
	camera.far = 420.0
	add_child(camera)
	camera.make_current()
	snap()


func turn(delta_pixels: Vector2) -> void:
	yaw = wrapf(yaw - delta_pixels.x * 0.006, -PI, PI)
	pitch = clampf(pitch + delta_pixels.y * 0.004, -0.25, 1.15)


func snap() -> void:
	_focus = target.global_position + Vector3.UP * 1.7
	_place()


func _process(delta: float) -> void:
	_focus = _focus.lerp(target.global_position + Vector3.UP * 1.7, minf(delta * 14.0, 1.0))
	_place()


func _place() -> void:
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var spot: Vector3 = _focus + offset * distance
	spot.y = maxf(spot.y, maxf(gen.height(spot.x, spot.z), Gen.WATER_LEVEL) + 0.6)
	camera.global_position = spot
	camera.look_at(_focus, Vector3.UP)
