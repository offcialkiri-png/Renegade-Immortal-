extends Node3D
## Spirit stones and spirit herbs. They regrow after a while.

const Effects = preload("res://scripts/actors/effects.gd")

const RESPAWN_SECONDS: float = 60.0

var kind: String = "stone"
var target: Node3D
var available: bool = true

var _gem := MeshInstance3D.new()
var _timer: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	add_to_group("pickups")
	var color: Color = Color(0.35, 0.75, 1.0) if kind == "stone" else Color(0.4, 1.0, 0.45)
	var mesh := SphereMesh.new()
	mesh.radius = 0.28
	mesh.height = 0.85 if kind == "stone" else 0.4
	mesh.radial_segments = 5
	mesh.rings = 2
	_gem.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.9
	_gem.material_override = material
	add_child(_gem)
	_phase = randf() * TAU


func _process(delta: float) -> void:
	if not available:
		_timer -= delta
		if _timer <= 0.0:
			available = true
			visible = true
		return
	_phase += delta * 2.0
	_gem.position.y = 0.8 + sin(_phase) * 0.15
	_gem.rotation.y += delta * 1.5
	var chest: Vector3 = target.global_position + Vector3.UP * 0.8
	if chest.distance_to(global_position + Vector3.UP * 0.8) < 1.7:
		available = false
		visible = false
		_timer = RESPAWN_SECONDS
		Effects.ring(get_parent(), global_position + Vector3.UP * 0.6, Color(0.6, 0.95, 1.0, 0.9), 1.3, 0.35)
		GameState.collect(kind)
