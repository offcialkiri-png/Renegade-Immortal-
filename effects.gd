extends RefCounted
## Short-lived spell visuals.


static func glow_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func ring(parent: Node, at: Vector3, color: Color, radius: float, seconds: float) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 6
	var node := MeshInstance3D.new()
	node.mesh = torus
	var material: StandardMaterial3D = glow_material(color)
	node.material_override = material
	parent.add_child(node)
	node.global_position = at
	node.scale = Vector3.ONE * 0.2
	var tween: Tween = node.create_tween()
	tween.set_parallel(true)
	tween.tween_property(node, "scale", Vector3(radius, radius * 0.3, radius), seconds)
	tween.tween_property(material, "albedo_color:a", 0.0, seconds)
	tween.chain().tween_callback(node.queue_free)
