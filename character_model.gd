extends Node3D
## A robed humanoid assembled from primitives and animated in code.
## Faces -Z. Replace with a rigged GLB model when you have one.

var sword: MeshInstance3D

var _body := Node3D.new()
var _arm_left: Node3D
var _arm_right: Node3D
var _leg_left: Node3D
var _leg_right: Node3D
var _phase: float = 0.0


func build(robe: Color, trim: Color, skin: Color, hair: Color, armed: bool) -> void:
	add_child(_body)
	_part(_body, _cylinder(0.23, 0.40, 0.68), robe, Vector3(0, 0.74, 0))
	_part(_body, _cylinder(0.27, 0.22, 0.54), robe, Vector3(0, 1.30, 0))
	_part(_body, _cylinder(0.25, 0.25, 0.12), trim, Vector3(0, 1.06, 0))
	_part(_body, _box(Vector3(0.10, 0.62, 0.04)), trim, Vector3(0, 0.74, -0.33))
	_part(_body, _sphere(0.17), skin, Vector3(0, 1.73, 0))
	_part(_body, _sphere(0.18), hair, Vector3(0, 1.76, 0.045))
	_part(_body, _sphere(0.085), hair, Vector3(0, 1.97, 0.05))
	_part(_body, _box(Vector3(0.22, 0.6, 0.07)), hair, Vector3(0, 1.45, 0.24))

	_arm_left = _limb(_body, Vector3(-0.33, 1.50, 0), _cylinder(0.08, 0.13, 0.66), robe, 0.33)
	_arm_right = _limb(_body, Vector3(0.33, 1.50, 0), _cylinder(0.08, 0.13, 0.66), robe, 0.33)
	_leg_left = _limb(_body, Vector3(-0.13, 0.66, 0), _cylinder(0.09, 0.08, 0.66), trim.darkened(0.5), 0.33)
	_leg_right = _limb(_body, Vector3(0.13, 0.66, 0), _cylinder(0.09, 0.08, 0.66), trim.darkened(0.5), 0.33)
	_part(_arm_left, _sphere(0.07), skin, Vector3(0, -0.70, 0))
	_part(_arm_right, _sphere(0.07), skin, Vector3(0, -0.70, 0))

	if armed:
		sword = _part(_arm_right, _box(Vector3(0.05, 0.05, 1.15)), Color(0.82, 0.92, 1.0), Vector3(0, -0.70, -0.62))
		_part(sword, _box(Vector3(0.22, 0.07, 0.07)), Color(0.80, 0.62, 0.22), Vector3(0, 0, 0.45))


## swing runs 0..1 during an attack and is negative otherwise.
func animate(delta: float, speed_ratio: float, flying: bool, swing: float, meditating: bool) -> void:
	var walking: float = 0.0 if flying or meditating else clampf(speed_ratio, 0.0, 1.0)
	_phase += delta * (4.0 + 8.0 * walking)
	var stride: float = sin(_phase) * 0.75 * walking
	var breathe: float = sin(_phase * 0.5) * 0.015

	var body_height: float = -0.45 if meditating else breathe + absf(sin(_phase)) * 0.06 * walking
	_body.position.y = lerpf(_body.position.y, body_height, minf(delta * 10.0, 1.0))
	_body.rotation.x = -0.18 if flying else 0.0

	_leg_left.rotation.x = 1.5 if meditating else stride
	_leg_right.rotation.x = 1.5 if meditating else -stride
	_leg_left.rotation.z = -0.5 if meditating else 0.0
	_leg_right.rotation.z = 0.5 if meditating else 0.0

	var rest: float = 0.75 if meditating else 0.05
	_arm_left.rotation.x = rest - stride * 0.7
	_arm_right.rotation.x = rest + stride * 0.7
	_arm_left.rotation.z = -0.5 if flying else -0.08
	_arm_right.rotation.z = 0.5 if flying else 0.08
	if swing >= 0.0:
		_arm_right.rotation.x = lerpf(2.7, 0.1, swing)
		_body.rotation.y = lerpf(-0.45, 0.45, swing)
	else:
		_body.rotation.y = 0.0


func _limb(parent: Node3D, at: Vector3, mesh: Mesh, color: Color, drop: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	parent.add_child(pivot)
	_part(pivot, mesh, color, Vector3(0, -drop, 0))
	return pivot


func _part(parent: Node3D, mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	material.rim_enabled = true
	material.rim = 0.3
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.visibility_range_end = 100.0
	parent.add_child(instance)
	return instance


func _cylinder(top: float, bottom: float, h: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = h
	mesh.radial_segments = 8
	mesh.rings = 1
	return mesh


func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	return mesh


func _box(dimensions: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return mesh
