extends StaticBody3D
## Decorative train-shaped obstacle with a solid collision volume.

func _ready() -> void:
	add_to_group("hazards")
	var collision := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(2.0, 2.7, 7.5)
	collision.shape = box_shape
	collision.position.y = 1.35
	add_child(collision)

	_add_box(Vector3(2.0, 2.7, 7.5), Vector3(0, 1.35, 0), Color(0.10, 0.34, 0.58))
	_add_box(Vector3(2.02, 0.22, 7.52), Vector3(0, 0.62, 0), Color(1.0, 0.72, 0.10))
	for side in [-1.0, 1.0]:
		for z in [-2.4, -0.8, 0.8, 2.4]:
			_add_box(Vector3(0.04, 0.68, 0.72), Vector3(side * 1.01, 1.78, z), Color(0.55, 0.82, 0.94))

func _add_box(size: Vector3, at: Vector3, tint: Color) -> void:
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	mesh_node.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = 0.12
	mesh_node.material_override = material
	add_child(mesh_node)
