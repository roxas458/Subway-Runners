extends StaticBody3D

func _ready() -> void:
	add_to_group("hazards")
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.35, 1.3, 0.9)
	shape_node.shape = shape
	add_child(shape_node)
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = shape.size
	mesh_node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.92, 0.31, 0.12)
	mesh_node.material_override = material
	add_child(mesh_node)
