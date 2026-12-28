extends Node3D
## The Jade Crescent projectile. Pierces, hitting each enemy once.

const Effects = preload("res://scripts/actors/effects.gd")
const Enemy = preload("res://scripts/actors/enemy.gd")

const SPEED: float = 30.0
const LIFETIME: float = 0.75

var direction: Vector3 = Vector3.FORWARD
var damage: float = 10.0

var _age: float = 0.0
var _hit: Dictionary = {}


func _ready() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.4, 0.12, 0.35)
	var blade := MeshInstance3D.new()
	blade.mesh = mesh
	blade.material_override = Effects.glow_material(Color(0.45, 1.0, 0.8, 0.85))
	add_child(blade)
	rotation.y = atan2(-direction.x, -direction.z)


func _process(delta: float) -> void:
	_age += delta
	position += direction * SPEED * delta
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.alive or _hit.has(enemy.get_instance_id()):
			continue
		var gap: Vector3 = enemy.global_position + Vector3.UP - global_position
		if Vector2(gap.x, gap.z).length() < enemy.body_radius + 1.2 and absf(gap.y) < 3.0:
			_hit[enemy.get_instance_id()] = true
			enemy.take_damage(damage)
	if _age > LIFETIME:
		queue_free()
