extends StaticBody3D
## Procedural train car obstacle. Variants use original generated geometry.

var train_variant := 0

func configure(variant: int) -> void:
	train_variant = clampi(variant, 0, 2)

func _ready() -> void:
	add_to_group("hazards")
	var collision := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(2.0, 2.7, 7.5)
	collision.shape = box_shape
	collision.position.y = 1.35
	add_child(collision)

	var body_colors := [Color(0.10, 0.34, 0.58), Color(0.48, 0.16, 0.12), Color(0.12, 0.40, 0.29)]
	var accent_colors := [Color(1.0, 0.72, 0.10), Color(0.92, 0.90, 0.82), Color(0.95, 0.55, 0.12)]
	_add_box(Vector3(2.0, 2.7, 7.5), Vector3(0, 1.35, 0), body_colors[train_variant])
	_add_box(Vector3(2.02, 0.22, 7.52), Vector3(0, 0.62, 0), accent_colors[train_variant])
	for side in [-1.0, 1.0]:
		for z in [-2.4, -0.8, 0.8, 2.4]:
			_add_box(Vector3(0.04, 0.68, 0.72), Vector3(side * 1.01, 1.78, z), Color(0.55, 0.82, 0.94))
	_add_box(Vector3(1.1, 0.16, 0.08), Vector3(0, 2.0, -3.78), accent_colors[train_variant])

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
